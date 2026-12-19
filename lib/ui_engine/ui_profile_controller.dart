/// Profile controller + persistence for the Dynamic UI Engine.
///
/// P0/P1: single active profile, staged editing, undo/redo.
/// M3: a library of independent design profiles over the same
/// document model — create / duplicate / rename / delete /
/// activate / import, a permanent immutable default (editing it
/// forks a custom profile), appearance snapshots, migration
/// from the P0/P1 single document, and a legacy mirror for
/// rollback. No competing renderer or config system.
///
/// The controller is a standalone [ChangeNotifier]: layout edits
/// rebuild only widgets listening to it. Profile switching only
/// ever writes appearance data (profile files + appearance
/// mirror prefs via the host callback) — bookmarks, history,
/// streaks, quiz/mistake/flashcard/review/vocab data are never
/// touched (isolation, proven by test). Any load failure falls
/// back to the default profile and records why; never throws.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';

import 'default_profile.dart';
import 'design_profile.dart';
import 'ui_component_spec.dart' show renameLockedIdImpostors;
import 'ui_node.dart';
import 'ui_profile_store.dart';

/// Legacy single-document storage seam (P0/P1). Kept so tests
/// and older call sites keep working; the app uses
/// [DesignProfileStore] via [FileDesignProfileStore].
abstract interface class UiProfileStore {
  Future<String?> read();
  Future<void> write(String json);
  Future<void> clear();
}

/// File-backed legacy store: `ui_profiles/active_profile.json`.
class FileUiProfileStore implements UiProfileStore {
  static const String pointerKey = 'ui_engine_active_profile';

  Future<File> _file() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/ui_profiles');
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/active_profile.json');
  }

  @override
  Future<String?> read() async {
    final file = await _file();
    if (!await file.exists()) return null;
    return file.readAsString();
  }

  @override
  Future<void> write(String json) async {
    final file = await _file();
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(json, flush: true);
    await tmp.rename(file.path);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(pointerKey, 'custom');
  }

  @override
  Future<void> clear() async {
    final file = await _file();
    if (await file.exists()) await file.delete();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(pointerKey);
  }
}

/// In-memory legacy store for tests.
class MemoryUiProfileStore implements UiProfileStore {
  String? value;
  MemoryUiProfileStore([this.value]);

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String json) async => value = json;

  @override
  Future<void> clear() async => value = null;
}

class UiProfileController extends ChangeNotifier {
  final UiProfileStore? _legacyStore;
  final DesignProfileStore? _store;
  final UiProfile _defaultProfile;
  final DateTime Function() _clock;

  /// All custom profiles by id (default is virtual, not stored).
  final Map<String, UiProfile> _profiles = {};
  String _activeId = kUiDefaultProfileId;
  UiProfile _profile;
  bool _loaded = false;
  int _idSequence = 0;

  final List<UiProfile> _undoStack = [];
  final List<UiProfile> _redoStack = [];
  static const int _historyCap = 50;

  /// Staging is a stack: a style editor opened from the layout
  /// editor stages inside the layout session. Cancelling the
  /// inner session restores only its snapshot; cancelling the
  /// outer session still restores the exact pre-editor profile.
  /// [forkId] is the fork created by editing the default during
  /// that session; Cancel deletes it when it is not the snapshot.
  final List<({UiProfile snapshot, String? forkId})> _stagingStack = [];

  Future<void>? _loadFuture;

  /// Serializes every profile-store write. Without this, rapid
  /// edit/activate/delete operations can finish out of order and
  /// a late save can resurrect a deleted profile on next launch.
  Future<void> _persistQueue = Future<void>.value();
  bool _persistBusy = false;
  Future<void>? _persistTail;

  /// Host callback: apply an activated profile's appearance
  /// snapshot to AppState (palette/font/theme/density/scale/
  /// Remember presentation) + mirror prefs. Set by the app
  /// shell; null in engine-only tests.
  void Function(UiAppearance appearance)? onAppearanceActivated;

  /// Host allowlists for appearance validation. The app shell
  /// sets these from the real palettes/fonts; defaults accept
  /// the shipped sets by name pattern only in tests that pass
  /// explicit sets — the shell always overrides.
  Set<String> paletteIds = const {};
  Set<String> fontFamilies = const {};

  /// Shipped-default appearance values (host-supplied). Fields
  /// equal to these normalize to null ("default"), so a profile
  /// that matches the shipped experience stores no snapshot and
  /// migration does not invent a profile for default choices.
  UiAppearance defaultAppearance = UiAppearance.defaults;

  UiAppearance _normalize(UiAppearance a) => UiAppearance(
        paletteId:
            a.paletteId == defaultAppearance.paletteId ? null : a.paletteId,
        banglaFont:
            a.banglaFont == defaultAppearance.banglaFont ? null : a.banglaFont,
        themeMode:
            a.themeMode == defaultAppearance.themeMode ? null : a.themeMode,
        fontScale:
            a.fontScale == defaultAppearance.fontScale ? null : a.fontScale,
        compactDensity: a.compactDensity == defaultAppearance.compactDensity
            ? null
            : a.compactDensity,
        rememberPresentation:
            a.rememberPresentation == defaultAppearance.rememberPresentation
                ? null
                : a.rememberPresentation,
      );

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;
  bool get isStaging => _stagingStack.isNotEmpty;
  int get stagingDepth => _stagingStack.length;

  /// P3 editing-session guard: while a builder session is open
  /// it installs this so profile activation / reset / deleting
  /// the active profile are refused instead of silently
  /// cancelling the session and discarding staged edits. Null
  /// (no session) preserves the P2.1 behaviour exactly.
  bool Function()? profileSwitchGuard;

  bool get _switchBlocked =>
      profileSwitchGuard != null && !profileSwitchGuard!();

  List<UiConfigIssue> loadIssues = const [];

  /// Last profile documents known to be on disk, by id. A
  /// failed write rolls the in-memory entry back to this
  /// last-valid state instead of silently diverging (P3 M5).
  final Map<String, UiProfile> _lastPersisted = {};

  /// Most recent persistence failure, for diagnostics/UI.
  /// Cleared by the next successful write. The on-disk
  /// last-valid profile is never damaged by a failed write
  /// (atomic temp+rename in the store).
  String? persistError;

  /// True when P0/P1 data was migrated into a profile on load.
  bool migratedLegacy = false;

  UiProfileController({
    UiProfileStore? store,
    DesignProfileStore? profileStore,
    UiProfile? defaultProfile,
    DateTime Function()? clock,
  })  : _legacyStore = store,
        _store =
            profileStore ?? (store == null ? FileDesignProfileStore() : null),
        _defaultProfile = defaultProfile ?? defaultUiProfile(),
        _profile = defaultProfile ?? defaultUiProfile(),
        _clock = clock ?? DateTime.now;

  static final UiProfileController shared = UiProfileController();

  UiProfile get profile => _profile;
  bool get loaded => _loaded;
  bool get isDefault => _activeId == kUiDefaultProfileId;
  String get activeId => _activeId;

  /// Gallery metadata: default first, then customs by name.
  List<DesignProfileMeta> get profileMetas {
    final customs = _profiles.values.map(DesignProfileMeta.of).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return [DesignProfileMeta.of(_defaultProfile), ...customs];
  }

  /// Full profile by id (default synthesized), for preview.
  UiProfile? profileById(String id) =>
      id == kUiDefaultProfileId ? _defaultProfile : _profiles[id];

  UiScreenLayout? screen(String screenId) => _profile.screen(screenId);

  UiAppearance get appearance {
    if (paletteIds.isEmpty && fontFamilies.isEmpty) {
      // No host allowlists yet (engine-only use): read raw.
      final raw = _profile.appearanceJson;
      return UiAppearance(
        paletteId: raw['palette'] as String?,
        banglaFont: raw['bangla_font'] as String?,
        themeMode: raw['theme_mode'] as String?,
        fontScale: (raw['font_scale'] as num?)?.toDouble(),
        compactDensity: raw['compact_density'] as bool?,
        rememberPresentation: raw['remember_presentation'] as String?,
      );
    }
    return _profile.appearance(
        paletteIds: paletteIds, fontFamilies: fontFamilies);
  }

  // --- Loading + migration -------------------------------------

  /// Loads once, sharing the in-flight future with every caller.
  /// Callers that edit must await this before staging/mutating;
  /// returning early while a load is still running used to let
  /// editors snapshot the default and then be overwritten by (or
  /// overwrite) the loaded active profile. A failed load clears
  /// the future so a later call can retry.
  Future<void> ensureLoaded() {
    if (_loaded) return Future<void>.value();
    return _loadFuture ??= _loadOnce();
  }

  Future<void> _loadOnce() async {
    try {
      if (_store != null) {
        await _loadMulti();
      } else {
        await _loadLegacy();
      }
      _loaded = true;
    } catch (e) {
      loadIssues = [UiConfigIssue('stored profiles unreadable: $e')];
      _loadFuture = null;
    }
    notifyListeners();
  }

  Future<void> _loadLegacy() async {
    final raw = await _legacyStore!.read();
    if (raw == null || raw.isEmpty) return;
    final result = parseUiProfile(jsonDecode(raw));
    loadIssues = result.issues;
    final parsed = result.profile;
    if (parsed == null) return;
    final merged = _mergeMissingDefaults(parsed);
    if (merged.profileId == kUiDefaultProfileId) {
      _profile = _defaultProfile;
      _activeId = kUiDefaultProfileId;
    } else {
      _profiles[merged.profileId] = merged;
      _profile = merged;
      _activeId = merged.profileId;
    }
  }

  Future<void> _loadMulti() async {
    final store = _store!;
    final loaded = await store.loadAll();
    final issues = <UiConfigIssue>[];
    for (final entry in loaded.profiles.entries) {
      try {
        final result = parseUiProfile(jsonDecode(entry.value));
        issues.addAll(result.issues);
        final parsed = result.profile;
        if (parsed == null || parsed.isDefaultProfile) continue;
        // Filename is the storage identity. If the document's
        // internal id diverged, adopt the filename so save/delete
        // target the same file and duplicates cannot collapse.
        final identified = parsed.profileId == entry.key
            ? parsed
            : parsed.copyWith(profileId: entry.key);
        _profiles[entry.key] = _mergeMissingDefaults(identified);
        _lastPersisted[entry.key] = _profiles[entry.key]!;
      } catch (e) {
        issues.add(UiConfigIssue('profile ${entry.key} unreadable: $e'));
      }
    }
    loadIssues = issues;

    if (_profiles.isEmpty) {
      // First M3 launch, or every stored profile is corrupt /
      // the active one is unreadable: recover the last-valid
      // legacy mirror instead of stranding the reader on the
      // default while a good mirror exists (P3 M5).
      final migrated = await _migrateLegacy(store);
      if (migrated != null) {
        _profiles[migrated.profileId] = migrated;
        _profile = migrated;
        _activeId = migrated.profileId;
        migratedLegacy = true;
        await _persistProfile(migrated);
        await _persistIndex();
        await store.writeLegacyMirror(jsonEncode(migrated.toJson()));
        _fireAppearance(migrated);
        return;
      }
      _profile = _defaultProfile;
      _activeId = kUiDefaultProfileId;
      return;
    }

    final active = loaded.activeId;
    if (active != null && _profiles.containsKey(active)) {
      _activeId = active;
      _profile = _profiles[active]!;
      _fireAppearance(_profile);
    } else {
      _activeId = kUiDefaultProfileId;
      _profile = _defaultProfile;
    }
  }

  /// Builds a preserved profile from P0/P1 state: the legacy
  /// document (home layout + Remember styles) plus the
  /// appearance prefs (palette/font/theme/density/scale +
  /// Mosaic/Classic). Returns null when the reader never
  /// customized anything (pure default — nothing to migrate).
  /// The legacy file is backed up first and left in place as
  /// the rollback mirror; learning data is never read.
  Future<UiProfile?> _migrateLegacy(DesignProfileStore store) async {
    final legacyRaw = await store.readLegacy();
    final prefs = await SharedPreferences.getInstance();
    final appearance = UiAppearance(
      paletteId: prefs.getString('color_theme'),
      banglaFont: prefs.getString('bangla_font'),
      themeMode: prefs.getString('theme_mode'),
      fontScale: prefs.getDouble('font_scale'),
      compactDensity: prefs.getBool('compact_density'),
      rememberPresentation: prefs.getString('remember_presentation'),
    );
    // Validate against host allowlists when the shell provided
    // them; unknown values drop instead of migrating garbage.
    final cleanAppearance = _normalize(
        (paletteIds.isEmpty && fontFamilies.isEmpty)
            ? appearance
            : UiAppearance.parse(appearance.toJson(), [],
                paletteIds: paletteIds, fontFamilies: fontFamilies));

    UiProfile? legacyProfile;
    if (legacyRaw != null && legacyRaw.isNotEmpty) {
      try {
        final result = parseUiProfile(jsonDecode(legacyRaw));
        loadIssues = [...loadIssues, ...result.issues];
        legacyProfile = result.profile;
      } catch (e) {
        loadIssues = [
          ...loadIssues,
          UiConfigIssue('legacy profile unreadable: $e')
        ];
      }
    }
    final customizedLayout =
        legacyProfile != null && !legacyProfile.isDefaultProfile;
    if (!customizedLayout && cleanAppearance.isDefault) return null;

    await store.backupLegacy(legacyRaw);
    final now = _clock().toUtc();
    final base = customizedLayout
        ? _mergeMissingDefaults(legacyProfile)
        : _defaultProfile;
    return base
        .copyWith(
          profileId: customizedLayout &&
                  base.profileId != 'custom' &&
                  !kUiReservedProfileIds.contains(base.profileId)
              ? base.profileId
              : _nextId(),
          name: customizedLayout && base.name != 'Custom'
              ? base.name
              : 'My design',
          description: 'Migrated from your earlier customization.',
          createdAt: base.createdAt ?? now,
          modifiedAt: now,
        )
        .withAppearance(cleanAppearance);
  }

  UiProfile _mergeMissingDefaults(UiProfile stored) {
    // A stored node squatting on a locked singleton's id would
    // block restoration of the real locked section; rename it
    // off the reserved id first (P3 M5 recovery).
    final screens = <String, UiScreenLayout>{
      for (final e in stored.screens.entries)
        e.key: UiScreenLayout(
            e.key, renameLockedIdImpostors(e.key, e.value.root)),
    };
    for (final entry in _defaultProfile.screens.entries) {
      final storedScreen = screens[entry.key];
      if (storedScreen == null) {
        screens[entry.key] = entry.value;
        continue;
      }
      final present = {for (final n in storedScreen.root.walk) n.id};
      // P3 tombstones: shipped root children the user removed in
      // the builder stay removed across reloads. Profiles without
      // tombstones merge exactly as before.
      final removedRaw = storedScreen.root.meta['removed_defaults'];
      final removed = <String>{
        if (removedRaw is List)
          for (final v in removedRaw)
            if (v is String) v,
      };
      final missing = [
        for (final child in entry.value.root.children)
          if (!present.contains(child.id) && !removed.contains(child.id)) child,
      ];
      if (missing.isNotEmpty) {
        screens[entry.key] = UiScreenLayout(
          entry.key,
          storedScreen.root.copyWith(
            children: [...storedScreen.root.children, ...missing],
          ),
        );
      }
    }
    return stored.copyWith(screens: screens);
  }

  String _nextId() {
    var id = newDesignProfileId(_clock(), ++_idSequence);
    while (_profiles.containsKey(id)) {
      id = newDesignProfileId(_clock(), ++_idSequence);
    }
    return id;
  }

  // --- Persistence ----------------------------------------------

  Future<void> _enqueuePersist(Future<void> Function() op) {
    // Start immediately when idle (preserves the old synchronous
    // start for in-memory/legacy stores); queue only behind an
    // in-flight write so ordering is still guaranteed.
    final run = _persistBusy ? _persistQueue.then((_) => op()) : op();
    _persistBusy = true;
    // Keep the chain alive after a failed write; callers that
    // await [run] still see the original outcome via their own
    // try/catch in the persist helpers below.
    _persistQueue = run.then((_) {}, onError: (_) {}).whenComplete(() {
      // A newer queued write may already have replaced the tail;
      // only clear busy when this run is still the tail.
      if (identical(_persistTail, run)) _persistBusy = false;
    });
    _persistTail = run;
    return run;
  }

  Future<void> _persistProfile(UiProfile p) {
    return _enqueuePersist(() async {
      try {
        if (_store != null) {
          if (!p.isDefaultProfile) {
            await _store.saveProfile(p.profileId, jsonEncode(p.toJson()));
          }
          if (p.profileId == _activeId) {
            await _store.writeLegacyMirror(jsonEncode(p.toJson()));
          }
        } else if (_legacyStore != null && p.profileId == _activeId) {
          await _legacyStore.write(jsonEncode(p.toJson()));
        }
        if (!p.isDefaultProfile) _lastPersisted[p.profileId] = p;
        persistError = null;
      } catch (e) {
        // A failed save must not break the live UI, and must
        // not silently diverge from disk: roll this profile
        // back to its last persisted (last-valid) state when
        // nothing newer has replaced it in memory (P3 M5).
        persistError = 'profile save failed: $e';
        _rollbackFailedPersist(p);
      }
    });
  }

  void _rollbackFailedPersist(UiProfile failed) {
    if (failed.isDefaultProfile) return;
    if (!identical(_profiles[failed.profileId], failed)) {
      return; // a newer edit superseded it; its own write decides
    }
    final lastValid = _lastPersisted[failed.profileId];
    if (identical(lastValid, failed)) return; // mirror-only failure
    if (lastValid == null) {
      // Never reached disk: remove rather than keep a profile
      // that would vanish on restart.
      _profiles.remove(failed.profileId);
      if (_activeId == failed.profileId) {
        _profile = _defaultProfile;
        _activeId = kUiDefaultProfileId;
        _fireAppearance(_defaultProfile);
      }
    } else {
      _profiles[failed.profileId] = lastValid;
      if (_activeId == failed.profileId &&
          identical(_profile, failed)) {
        _profile = lastValid;
        _fireAppearance(lastValid);
      }
    }
    notifyListeners();
  }

  Future<void> _persistIndex() {
    // Capture the index contents now: queued writes must persist
    // the state at call time, not whatever is current when the
    // queue reaches them (delete-then-save resurrection guard).
    final metas = [for (final p in _profiles.values) DesignProfileMeta.of(p)];
    final activeId = _activeId == kUiDefaultProfileId ? null : _activeId;
    return _enqueuePersist(() async {
      try {
        await _store?.saveIndex(metas, activeId);
      } catch (e) {
        // Index is a cache; per-profile files are the truth and
        // load rescans the directory, so no rollback is needed.
        persistError = 'profile index save failed: $e';
      }
    });
  }

  Future<void> _deleteStoredProfile(String id) {
    return _enqueuePersist(() async {
      try {
        await _store?.deleteProfile(id);
      } catch (_) {}
    });
  }

  void _fireAppearance(UiProfile p) {
    final callback = onAppearanceActivated;
    if (callback == null) return;
    final stored =
        p.appearance(paletteIds: paletteIds, fontFamilies: fontFamilies);
    callback(UiAppearance(
      paletteId: stored.paletteId ?? defaultAppearance.paletteId,
      banglaFont: stored.banglaFont ?? defaultAppearance.banglaFont,
      themeMode: stored.themeMode ?? defaultAppearance.themeMode,
      fontScale: stored.fontScale ?? defaultAppearance.fontScale,
      compactDensity: stored.compactDensity ?? defaultAppearance.compactDensity,
      rememberPresentation:
          stored.rememberPresentation ?? defaultAppearance.rememberPresentation,
    ));
  }

  // --- Core apply (edits) ----------------------------------------

  /// Applies an edit to the active profile. Editing the
  /// immutable default forks a new custom profile (named
  /// "My design") and activates it; the default never mutates.
  void _apply(UiProfile next, {bool recordHistory = true}) {
    if (recordHistory && !isStaging) {
      _undoStack.add(_profile);
      if (_undoStack.length > _historyCap) _undoStack.removeAt(0);
      _redoStack.clear();
    }
    var applied = next;
    if (_activeId != kUiDefaultProfileId &&
        next.profileId != _activeId &&
        !next.isDefaultProfile) {
      // Whole-document replacement (legacy applyProfileJson):
      // adopt the incoming identity as the active profile.
      _activeId = next.profileId;
    }
    if (_activeId == kUiDefaultProfileId) {
      final now = _clock().toUtc();
      applied = next.copyWith(
        profileId: _nextId(),
        name: next.name == _defaultProfile.name ? 'My design' : next.name,
        createdAt: now,
        modifiedAt: now,
      );
      if (isStaging) {
        final top = _stagingStack.last;
        _stagingStack[_stagingStack.length - 1] =
            (snapshot: top.snapshot, forkId: applied.profileId);
      }
      _activeId = applied.profileId;
    } else {
      applied = next.copyWith(modifiedAt: _clock().toUtc());
    }
    _profile = applied;
    _profiles[applied.profileId] = applied;
    notifyListeners();
    if (!isStaging) {
      _persistProfile(applied);
      _persistIndex();
    }
  }

  void beginStaging() {
    _stagingStack.add((snapshot: _profile, forkId: null));
  }

  void applyStaging() {
    if (_stagingStack.isEmpty) return;
    final session = _stagingStack.removeLast();
    if (_stagingStack.isNotEmpty) {
      // Inner editor applied inside an outer session: keep the
      // edits live, but persistence/history wait for the outer
      // Apply so outer Cancel can still discard everything.
      notifyListeners();
      return;
    }
    if (!identical(session.snapshot, _profile)) {
      _undoStack.add(session.snapshot);
      if (_undoStack.length > _historyCap) _undoStack.removeAt(0);
      _redoStack.clear();
    }
    notifyListeners();
    _persistProfile(_profile);
    _persistIndex();
  }

  void cancelStaging() {
    if (_stagingStack.isEmpty) return;
    final session = _stagingStack.removeLast();
    final forkId = session.forkId;
    if (forkId != null && forkId != session.snapshot.profileId) {
      // A fork created inside staging was never persisted (inner
      // Apply defers persistence to the outer session), so there
      // is no stored file or index entry to delete. Enqueueing
      // deletes here would also delay the next Apply's save
      // behind pointless writes.
      _profiles.remove(forkId);
    }
    _profile = session.snapshot;
    _activeId = session.snapshot.profileId;
    notifyListeners();
  }

  /// P3 session seam: replaces the staged profile through the
  /// normal apply path (fork-on-edit, notify) without recording
  /// history or persisting — both wait for the outer Apply.
  /// Returns false outside staging so a stray session edit can
  /// never leak into the committed profile.
  bool stageEdit(UiProfile next) {
    if (!isStaging) return false;
    _apply(next);
    return true;
  }

  /// P3 session seam: restores a session undo/redo snapshot
  /// inside staging. Identity is preserved when the snapshot is
  /// the pre-fork default but staging already forked: content
  /// rolls back, the fork (and its Cancel bookkeeping) stays.
  bool restoreStaged(UiProfile snapshot) {
    if (!isStaging) return false;
    var restored = snapshot;
    if (snapshot.isDefaultProfile && !_profile.isDefaultProfile) {
      restored = snapshot.copyWith(
        profileId: _profile.profileId,
        name: _profile.name,
        createdAt: _profile.createdAt,
      );
    }
    _profile = restored;
    _activeId = restored.profileId;
    if (!restored.isDefaultProfile) {
      _profiles[restored.profileId] = restored;
    }
    notifyListeners();
    return true;
  }

  void applySnapshot(UiProfile snapshot) {
    _profile = snapshot;
    _activeId = snapshot.profileId;
    if (!snapshot.isDefaultProfile) _profiles[snapshot.profileId] = snapshot;
    notifyListeners();
  }

  void undo() {
    if (_undoStack.isEmpty || isStaging) return;
    _redoStack.add(_profile);
    _profile = _undoStack.removeLast();
    _activeId = _profile.profileId;
    notifyListeners();
    _persistProfile(_profile);
    _persistIndex();
  }

  void redo() {
    if (_redoStack.isEmpty || isStaging) return;
    _undoStack.add(_profile);
    _profile = _redoStack.removeLast();
    _activeId = _profile.profileId;
    notifyListeners();
    _persistProfile(_profile);
    _persistIndex();
  }

  // --- Node edits (P0/P1 API, unchanged) -------------------------

  void updateNode(
    String screenId,
    String nodeId,
    UiNode Function(UiNode node) transform,
  ) {
    final layout = _profile.screen(screenId);
    if (layout == null) return;
    final root = layout.root.mapNode(nodeId, transform);
    if (identical(root, layout.root)) return;
    _apply(_profile.copyWith(screens: {
      ..._profile.screens,
      screenId: UiScreenLayout(screenId, root),
    }));
  }

  void setNodeStyle(
      String screenId, String nodeId, Map<String, Object?> style) {
    updateNode(screenId, nodeId, (node) => node.copyWith(style: style));
  }

  void replaceNodeType(String screenId, String nodeId, String newType) {
    updateNode(screenId, nodeId, (node) => node.copyWith(type: newType));
  }

  void resetNodeStyle(String screenId, String nodeId) =>
      setNodeStyle(screenId, nodeId, const {});

  void resetScreen(String screenId) {
    final fallback = _defaultProfile.screen(screenId);
    if (fallback == null) return;
    _apply(_profile.copyWith(screens: {
      ..._profile.screens,
      screenId: fallback,
    }));
  }

  void reorder(String screenId, String parentId, int oldIndex, int newIndex) {
    final layout = _profile.screen(screenId);
    if (layout == null) return;
    final root = layout.root.mapNode(parentId, (parent) {
      final children = List<UiNode>.of(parent.children);
      if (oldIndex < 0 || oldIndex >= children.length) return parent;
      var target = newIndex;
      if (target > oldIndex) target -= 1;
      target = target.clamp(0, children.length - 1);
      final moved = children.removeAt(oldIndex);
      children.insert(target, moved);
      return parent.copyWith(children: children);
    });
    if (identical(root, layout.root)) return;
    _apply(_profile.copyWith(screens: {
      ..._profile.screens,
      screenId: UiScreenLayout(screenId, root),
    }));
  }

  void setVisible(String screenId, String nodeId, bool visible) {
    final layout = _profile.screen(screenId);
    if (layout == null) return;
    final root = layout.root.mapNode(
      nodeId,
      (node) => node.copyWith(visible: visible),
    );
    _apply(_profile.copyWith(screens: {
      ..._profile.screens,
      screenId: UiScreenLayout(screenId, root),
    }));
  }

  /// Legacy import seam (P1): applies a profile document as an
  /// edit of the active profile. M3 import goes through
  /// [addImportedProfile] after preview + confirmation instead.
  List<UiConfigIssue> applyProfileJson(Object? raw) {
    final result = parseUiProfile(raw);
    if (result.profile == null) return result.issues;
    _apply(_mergeMissingDefaults(result.profile!));
    return result.issues;
  }

  /// Restores the shipped default interface. Custom profiles are
  /// kept (M3); in legacy single-store mode storage is cleared
  /// exactly as P0/P1 did.
  Future<void> reset() async {
    if (_switchBlocked) return;
    _stagingStack.clear();
    _undoStack.add(_profile);
    if (_undoStack.length > _historyCap) _undoStack.removeAt(0);
    _redoStack.clear();
    _profile = _defaultProfile;
    _activeId = kUiDefaultProfileId;
    loadIssues = const [];
    notifyListeners();
    _fireAppearance(_defaultProfile);
    try {
      if (_store != null) {
        await _persistIndex();
        await _store.writeLegacyMirror(jsonEncode(_defaultProfile.toJson()));
      } else {
        await _legacyStore?.clear();
      }
    } catch (_) {}
  }

  // --- M3 profile management --------------------------------------

  /// Creates a profile. [source] null = blank (shipped default
  /// design); otherwise copies that profile (current or any
  /// existing). The copy is fully independent. Does not
  /// activate unless [activate] is true.
  UiProfile createProfile({
    required String name,
    String description = '',
    UiProfile? source,
    bool activate = false,
  }) {
    final now = _clock().toUtc();
    final base = source ?? _defaultProfile;
    final created = base.copyWith(
      profileId: _nextId(),
      name: name.trim().isEmpty ? 'My design' : name.trim(),
      description: description.trim(),
      createdAt: now,
      modifiedAt: now,
    );
    _profiles[created.profileId] = created;
    _persistProfile(created);
    _persistIndex();
    notifyListeners();
    if (activate) activateProfile(created.profileId);
    return created;
  }

  /// Duplicates [id] as a fully independent profile.
  UiProfile? duplicateProfile(String id, {String? name}) {
    final source = profileById(id);
    if (source == null) return null;
    return createProfile(
      name: name ?? '${source.name} copy',
      description: source.description,
      source: source,
    );
  }

  /// Renames without altering the configuration.
  bool renameProfile(String id, String name, {String? description}) {
    if (id == kUiDefaultProfileId) return false;
    final existing = _profiles[id];
    if (existing == null || name.trim().isEmpty) return false;
    final renamed = existing.copyWith(
      name: name.trim(),
      description: description?.trim() ?? existing.description,
      modifiedAt: _clock().toUtc(),
    );
    _profiles[id] = renamed;
    if (_activeId == id) _profile = renamed;
    _persistProfile(renamed);
    _persistIndex();
    notifyListeners();
    return true;
  }

  /// Deletes a custom profile. The default is protected;
  /// deleting the active profile activates the default first.
  Future<bool> deleteProfile(String id) async {
    if (id == kUiDefaultProfileId || !_profiles.containsKey(id)) {
      return false;
    }
    if (id == _activeId && _switchBlocked) return false;
    if (_activeId == id) {
      _profile = _defaultProfile;
      _activeId = kUiDefaultProfileId;
      _undoStack.clear();
      _redoStack.clear();
      _fireAppearance(_defaultProfile);
    }
    _profiles.remove(id);
    notifyListeners();
    await _deleteStoredProfile(id);
    await _persistIndex();
    if (_store != null) {
      final mirror = jsonEncode(_profile.toJson());
      await _enqueuePersist(() => _store.writeLegacyMirror(mirror));
    }
    return true;
  }

  /// Activates [id] live, without restart: layout, Remember
  /// presentation/styles and the appearance snapshot apply in
  /// one notify + host callback, so there is no intermediate
  /// half-switched frame. Returns false for unknown ids.
  bool activateProfile(String id) {
    final target = profileById(id);
    if (target == null) return false;
    // An open editing session blocks switching (its staged edits
    // must be applied or discarded first, never silently lost).
    if (_switchBlocked) return false;
    while (isStaging) {
      cancelStaging();
    }
    _undoStack.clear();
    _redoStack.clear();
    _activeId = id;
    _profile = target;
    notifyListeners();
    _fireAppearance(target);
    _persistProfile(target);
    _persistIndex();
    return true;
  }

  /// Adds a validated imported profile (fresh local id; never
  /// overwrites an existing profile or the default).
  UiProfile addImportedProfile(UiProfile imported, {bool activate = false}) {
    final now = _clock().toUtc();
    final stored = _mergeMissingDefaults(imported).copyWith(
      profileId: _nextId(),
      createdAt: imported.createdAt ?? now,
      modifiedAt: now,
    );
    _profiles[stored.profileId] = stored;
    _persistProfile(stored);
    _persistIndex();
    notifyListeners();
    if (activate) activateProfile(stored.profileId);
    return stored;
  }

  /// Writes an appearance change from a global picker into the
  /// active profile (forking the default first). The host has
  /// already applied the value live + mirrored prefs; this only
  /// records it in the profile so switching restores it exactly.
  void updateAppearance(UiAppearance appearance) {
    final normalized = _normalize(appearance);
    if (normalized == this.appearance) return;
    // Picker edits on the default fork only when they actually
    // depart from the shipped appearance.
    if (_activeId == kUiDefaultProfileId && normalized.isDefault) return;
    _apply(_profile.withAppearance(normalized), recordHistory: false);
  }

  /// Merges one appearance field (picker granularity).
  void updateAppearanceField({
    String? paletteId,
    String? banglaFont,
    String? themeMode,
    double? fontScale,
    bool? compactDensity,
    String? rememberPresentation,
  }) {
    updateAppearance(appearance.copyWith(
      paletteId: paletteId,
      banglaFont: banglaFont,
      themeMode: themeMode,
      fontScale: fontScale,
      compactDensity: compactDensity,
      rememberPresentation: rememberPresentation,
    ));
  }
}
