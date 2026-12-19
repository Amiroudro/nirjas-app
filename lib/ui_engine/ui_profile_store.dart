/// Multi-profile storage for design profiles (M3).
///
/// Layout under app documents:
/// ```
/// ui_profiles/
///   index.json                  gallery metadata + active id
///   <profileId>.json            one file per custom profile
///   active_profile.json         legacy P0/P1 mirror of the
///                               active profile (rollback: an
///                               older build reads exactly this)
///   backup-pre-m3/              pre-migration copies, written
///     active_profile.json       once, never overwritten
/// ```
/// The permanent default profile is virtual — synthesized in
/// code, never stored — so it cannot be corrupted, renamed, or
/// deleted. Every write is atomic (temp file + rename); one
/// corrupt profile file cannot take down the others. Only
/// appearance data lives here: bookmarks, history, streaks,
/// quiz/mistake/flashcard/review/vocab data are never read or
/// written by this store (isolation, proven by test).
library;

import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'design_profile.dart';
import 'ui_node.dart';

/// Storage seam for the multi-profile controller.
abstract interface class DesignProfileStore {
  /// All stored profile documents (id → JSON text) + index.
  Future<({Map<String, String> profiles, String? activeId})> loadAll();

  Future<void> saveProfile(String id, String json);
  Future<void> deleteProfile(String id);
  Future<void> saveIndex(List<DesignProfileMeta> metas, String? activeId);

  /// Legacy P0/P1 single document, if present (migration input).
  Future<String?> readLegacy();

  /// Mirrors the active profile to the legacy document so an
  /// older build (rollback) sees the same home/Remember layout.
  Future<void> writeLegacyMirror(String json);

  /// One-time pre-migration backup; no-op if already taken.
  Future<void> backupLegacy(String? legacyJson);
}

final RegExp _safeId = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]*$');

/// A profile id is safe only if it can never collide with the
/// store's own files (`index.json`, `active_profile.json`) or
/// the virtual default (P3 M5: previously `saveProfile('index')`
/// would have overwritten the index).
bool isSafeProfileId(String id) =>
    id.length <= 64 &&
    _safeId.hasMatch(id) &&
    !id.contains('..') &&
    id != kUiDefaultProfileId &&
    !kUiReservedProfileIds.contains(id);

/// Stored-profile read cap: a corrupt/hostile file in the
/// profile directory must not be read unboundedly into memory.
/// Legit profiles are a few KB (import cap is 256 KB).
const int kStoredProfileMaxBytes = 1024 * 1024;

class FileDesignProfileStore implements DesignProfileStore {
  static const String pointerKey = 'ui_engine_active_profile';

  Future<Directory> _dir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/ui_profiles');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static int _tmpSequence = 0;

  Future<void> _atomicWrite(File file, String contents) async {
    // Unique temp per write: concurrent writers must never rename
    // each other's temp file or persist an older document last.
    final tmp = File(
        '${file.path}.${DateTime.now().microsecondsSinceEpoch}.${_tmpSequence++}.tmp');
    await tmp.writeAsString(contents, flush: true);
    await tmp.rename(file.path);
  }

  @override
  Future<({Map<String, String> profiles, String? activeId})> loadAll() async {
    final dir = await _dir();
    final profiles = <String, String>{};
    String? activeId;
    final indexFile = File('${dir.path}/index.json');
    final hasIndex = await indexFile.exists();
    if (hasIndex) {
      try {
        final decoded = jsonDecode(await indexFile.readAsString());
        if (decoded is Map && decoded['active_id'] is String) {
          activeId = decoded['active_id'] as String;
        }
      } catch (_) {
        // Corrupt index: fall through to directory scan; the
        // per-profile files are the truth.
      }
    }
    await for (final entity in dir.list()) {
      if (entity is! File || !entity.path.endsWith('.json')) continue;
      final name = entity.uri.pathSegments.last;
      if (name == 'index.json' || name == 'active_profile.json') continue;
      final id = name.substring(0, name.length - 5);
      if (!isSafeProfileId(id)) continue;
      try {
        if (await entity.length() > kStoredProfileMaxBytes) continue;
        profiles[id] = await entity.readAsString();
      } catch (_) {
        // Unreadable profile file: skip it, keep the rest.
      }
    }
    if (activeId == null && !hasIndex) {
      // Pointer is only a pre-index fallback. If index.json exists
      // with active_id null, the reader chose the default; a stale
      // pointer must not resurrect the previous custom profile.
      final prefs = await SharedPreferences.getInstance();
      final pointer = prefs.getString(pointerKey);
      if (pointer != null && profiles.containsKey(pointer)) {
        activeId = pointer;
      }
    }
    return (profiles: profiles, activeId: activeId);
  }

  @override
  Future<void> saveProfile(String id, String json) async {
    if (!isSafeProfileId(id)) return;
    final dir = await _dir();
    await _atomicWrite(File('${dir.path}/$id.json'), json);
  }

  @override
  Future<void> deleteProfile(String id) async {
    if (!isSafeProfileId(id)) return;
    final dir = await _dir();
    final file = File('${dir.path}/$id.json');
    if (await file.exists()) await file.delete();
  }

  @override
  Future<void> saveIndex(
      List<DesignProfileMeta> metas, String? activeId) async {
    final dir = await _dir();
    await _atomicWrite(
      File('${dir.path}/index.json'),
      jsonEncode({
        'format_version': kUiProfileFormatVersion,
        'active_id': activeId,
        'profiles': [for (final m in metas) m.toJson()],
      }),
    );
    final prefs = await SharedPreferences.getInstance();
    if (activeId == null) {
      await prefs.remove(pointerKey);
    } else {
      await prefs.setString(pointerKey, activeId);
    }
  }

  @override
  Future<String?> readLegacy() async {
    final dir = await _dir();
    final file = File('${dir.path}/active_profile.json');
    if (!await file.exists()) return null;
    try {
      return await file.readAsString();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> writeLegacyMirror(String json) async {
    final dir = await _dir();
    await _atomicWrite(File('${dir.path}/active_profile.json'), json);
  }

  @override
  Future<void> backupLegacy(String? legacyJson) async {
    final dir = await _dir();
    final backupDir = Directory('${dir.path}/backup-pre-m3');
    if (await backupDir.exists()) return;
    await backupDir.create(recursive: true);
    if (legacyJson != null) {
      await _atomicWrite(
          File('${backupDir.path}/active_profile.json'), legacyJson);
    }
    await _atomicWrite(
      File('${backupDir.path}/README.txt'),
      'Pre-M3 backup taken ${DateTime.now().toUtc().toIso8601String()}.\n'
      'Rollback: delete index.json and the per-profile *.json files '
      'in ui_profiles/ (keep active_profile.json), or restore '
      'active_profile.json from this folder. Learning data is '
      'never stored here.\n',
    );
  }
}

/// In-memory store for tests. [legacy] seeds the P0/P1 document;
/// [backup] records the one-time migration backup.
class MemoryDesignProfileStore implements DesignProfileStore {
  final Map<String, String> profiles = {};
  String? activeId;
  String? legacy;
  String? legacyMirror;
  String? backup;
  bool backupTaken = false;

  MemoryDesignProfileStore({this.legacy});

  @override
  Future<({Map<String, String> profiles, String? activeId})> loadAll() async =>
      (profiles: Map.of(profiles), activeId: activeId);

  @override
  Future<void> saveProfile(String id, String json) async {
    if (isSafeProfileId(id)) profiles[id] = json;
  }

  @override
  Future<void> deleteProfile(String id) async {
    if (isSafeProfileId(id)) profiles.remove(id);
  }

  @override
  Future<void> saveIndex(
      List<DesignProfileMeta> metas, String? activeId) async {
    this.activeId = activeId;
  }

  @override
  Future<String?> readLegacy() async => legacy;

  @override
  Future<void> writeLegacyMirror(String json) async => legacyMirror = json;

  @override
  Future<void> backupLegacy(String? legacyJson) async {
    if (backupTaken) return;
    backupTaken = true;
    backup = legacyJson;
  }
}
