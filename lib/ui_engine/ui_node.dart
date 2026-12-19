/// Versioned layout-configuration schema for the Dynamic UI Engine.
///
/// A [UiProfile] is pure data: it describes *which* registered
/// components appear on a screen, in what order, with what props,
/// style overrides, data bindings and action bindings. It never
/// contains executable code and never contains essential app data
/// (progress, bookmarks, editions) — those stay in AppState.
///
/// Schema v1:
/// ```json
/// {
///   "schema_version": 1,
///   "profile_id": "default",
///   "name": "Default",
///   "screens": {
///     "home": {"root": { ...node... }}
///   },
///   "theme_overrides": {},
///   "nav": {}
/// }
/// ```
/// Node:
/// ```json
/// {
///   "id": "home.hero",            // stable, unique in profile
///   "type": "home.hero",          // registered component type
///   "props": {},                  // component-specific config
///   "style": {},                  // style overrides (P1 consumes)
///   "children": [ ...nodes... ],  // containers only
///   "data_binding": {"source": "edition.today.stories", "params": {}},
///   "actions": {"openStory": {"id": "story.open", "params": {}}},
///   "visible": true
/// }
/// ```
library;

import 'ui_style.dart';

/// Current schema version written by this build.
/// v1: layout + props + unvalidated style seam.
/// v2 (P1): style maps are validated into a typed StyleSpec
/// (see ui_style.dart); invalid fields drop with a warning.
const int kUiSchemaVersion = 2;

/// Profile *format* version (M3): version of the profile
/// document envelope/metadata (description, timestamps,
/// appearance snapshot). Independent of [kUiSchemaVersion],
/// which versions the node-tree schema. Older documents without
/// a format version are format 0 and migrate on load.
/// P3: format 2 exists but is written only when a profile uses
/// P3-only content (see requiredProfileFormatVersion in
/// ui_component_spec.dart); this build reads up to format 2.
const int kUiProfileFormatVersion = 1;
const int kUiMaxReadableFormatVersion = 2;

/// The permanent, immutable default profile id. Editing while
/// it is active forks a custom profile; it is never stored,
/// renamed, or deleted.
const String kUiDefaultProfileId = 'default';

/// Ids that collide with profile-store filenames
/// (`index.json`, `active_profile.json`) or path traversal.
/// A stored/imported profile carrying one is re-identified on
/// parse/migration instead of overwriting store metadata.
const Set<String> kUiReservedProfileIds = {'index', 'active_profile'};

/// Hard limits so a malformed or hostile imported config can never
/// make the renderer do unbounded work (Phase 6).
const int kUiMaxNodes = 500;
const int kUiMaxDepth = 12;
const int kUiMaxStringLength = 512;

final RegExp _idPattern = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]*$');

/// One validation finding. [fatal] issues reject the whole profile
/// (caller falls back to the default); non-fatal issues are
/// repaired/skipped and reported.
class UiConfigIssue {
  final String message;
  final bool fatal;
  const UiConfigIssue(this.message, {this.fatal = false});
  @override
  String toString() => '${fatal ? 'FATAL' : 'warn'}: $message';
}

/// A data-binding descriptor: *what* data a component shows,
/// resolved at render time against app state by a registered
/// resolver. The binding is data, not a closure, so replacing the
/// visual component keeps the same data flowing in.
class UiDataBinding {
  final String source;
  final Map<String, Object?> params;
  const UiDataBinding(this.source, [this.params = const {}]);

  Map<String, Object?> toJson() => {'source': source, 'params': params};

  static UiDataBinding? fromJson(Object? raw, List<UiConfigIssue> issues) {
    if (raw == null) return null;
    if (raw is! Map) {
      issues.add(const UiConfigIssue('data_binding is not an object'));
      return null;
    }
    final source = raw['source'];
    if (source is! String || source.isEmpty) {
      issues.add(const UiConfigIssue('data_binding.source missing'));
      return null;
    }
    return UiDataBinding(
        source, sanitizeUiDataMap(raw['params'], issues, 'data params'));
  }
}

/// An action binding: *what happens* when a component event fires,
/// named by a stable action id (e.g. `story.open`) plus static
/// params. Runtime params (which story, which step) are merged in
/// at dispatch time. Appearance can change freely; the binding —
/// and therefore the functionality — stays.
class UiActionBinding {
  final String id;
  final Map<String, Object?> params;
  const UiActionBinding(this.id, [this.params = const {}]);

  Map<String, Object?> toJson() => {'id': id, 'params': params};

  static UiActionBinding? fromJson(Object? raw, List<UiConfigIssue> issues) {
    if (raw is! Map) {
      issues.add(const UiConfigIssue('action binding is not an object'));
      return null;
    }
    final id = raw['id'];
    if (id is! String || id.isEmpty) {
      issues.add(const UiConfigIssue('action binding id missing'));
      return null;
    }
    return UiActionBinding(
        id, sanitizeUiDataMap(raw['params'], issues, 'action params'));
  }
}

Map<String, Object?> _stringKeyedMap(Object? raw) {
  if (raw is! Map) return const {};
  final out = <String, Object?>{};
  for (final e in raw.entries) {
    if (e.key is String) out[e.key as String] = e.value;
  }
  return out;
}

/// One node in a layout tree.
class UiNode {
  final String id;
  final String type;
  final Map<String, Object?> props;
  final Map<String, Object?> style;
  final List<UiNode> children;
  final UiDataBinding? dataBinding;

  /// event name → action binding (e.g. `tap` → `explore.open`).
  final Map<String, UiActionBinding> actions;
  final bool visible;

  /// P3 hierarchy metadata (M3): insertion origin, duplicate-of,
  /// replacement history, width/height presets, responsive
  /// variants, user preset name. Pure bounded data (sanitized on
  /// parse/import); the renderer ignores it today, so P3 can add
  /// a builder over the same serialization without a format
  /// break. Ordering = children order; visibility = [visible];
  /// duplication/replacement = new id / new [type] on this node.
  final Map<String, Object?> meta;

  const UiNode({
    required this.id,
    required this.type,
    this.props = const {},
    this.style = const {},
    this.children = const [],
    this.dataBinding,
    this.actions = const {},
    this.visible = true,
    this.meta = const {},
  });

  UiNode copyWith({
    String? type,
    List<UiNode>? children,
    bool? visible,
    Map<String, Object?>? props,
    Map<String, Object?>? style,
    Map<String, Object?>? meta,
  }) =>
      UiNode(
        id: id,
        type: type ?? this.type,
        props: props ?? this.props,
        style: style ?? this.style,
        children: children ?? this.children,
        dataBinding: dataBinding,
        actions: actions,
        visible: visible ?? this.visible,
        meta: meta ?? this.meta,
      );

  /// Validated typed view of [style] (P1). Parsing is cheap and
  /// total: invalid fields are dropped, never thrown. The raw
  /// map stays the persisted form so round-trips are lossless
  /// for fields this build understands.
  StyleSpec get styleSpec => StyleSpec.parse(style, [], nodeId: id);

  Map<String, Object?> toJson() => {
        'id': id,
        'type': type,
        if (props.isNotEmpty) 'props': props,
        if (style.isNotEmpty) 'style': style,
        if (children.isNotEmpty)
          'children': [for (final c in children) c.toJson()],
        if (dataBinding != null) 'data_binding': dataBinding!.toJson(),
        if (actions.isNotEmpty)
          'actions': {for (final e in actions.entries) e.key: e.value.toJson()},
        'visible': visible,
        if (meta.isNotEmpty) 'meta': meta,
      };

  /// Depth-first walk including this node.
  Iterable<UiNode> get walk sync* {
    yield this;
    for (final c in children) {
      yield* c.walk;
    }
  }

  UiNode? findById(String target) {
    for (final n in walk) {
      if (n.id == target) return n;
    }
    return null;
  }

  /// Returns a copy of this tree with [transform] applied to the
  /// node with [targetId] (identity if absent). Pure: the original
  /// tree is never mutated, which is what makes undo/redo and
  /// save/discard straightforward in later phases.
  UiNode mapNode(String targetId, UiNode Function(UiNode) transform) {
    if (id == targetId) return transform(this);
    if (children.isEmpty) return this;
    var changed = false;
    final next = <UiNode>[];
    for (final c in children) {
      final mapped = c.mapNode(targetId, transform);
      if (!identical(mapped, c)) changed = true;
      next.add(mapped);
    }
    return changed ? copyWith(children: next) : this;
  }
}

/// One screen's layout: a root node (usually a container).
class UiScreenLayout {
  final String screenId;
  final UiNode root;
  const UiScreenLayout(this.screenId, this.root);

  Map<String, Object?> toJson() => {'root': root.toJson()};
}

/// A complete, versioned user UI profile.
class UiProfile {
  final int schemaVersion;

  /// Document format version (see [kUiProfileFormatVersion]).
  final int formatVersion;
  final String profileId;
  final String name;

  /// Reader-facing description ('' when unset).
  final String description;

  /// ISO-8601 UTC timestamps; null for the shipped default and
  /// for pre-M3 documents until first saved by M3 code.
  final DateTime? createdAt;
  final DateTime? modifiedAt;
  final Map<String, UiScreenLayout> screens;

  /// Reserved for P1 (per-profile theme overrides) and P5 (nav
  /// structure). Carried through round-trips untouched so older
  /// builds never silently drop newer fields within a schema.
  final Map<String, Object?> themeOverrides;
  final Map<String, Object?> nav;

  const UiProfile({
    this.schemaVersion = kUiSchemaVersion,
    this.formatVersion = kUiProfileFormatVersion,
    required this.profileId,
    required this.name,
    this.description = '',
    this.createdAt,
    this.modifiedAt,
    required this.screens,
    this.themeOverrides = const {},
    this.nav = const {},
  });

  bool get isDefaultProfile => profileId == kUiDefaultProfileId;

  UiScreenLayout? screen(String screenId) => screens[screenId];

  UiProfile copyWith({
    int? formatVersion,
    Map<String, UiScreenLayout>? screens,
    String? profileId,
    String? name,
    String? description,
    DateTime? createdAt,
    DateTime? modifiedAt,
    Map<String, Object?>? themeOverrides,
    Map<String, Object?>? nav,
  }) =>
      UiProfile(
        schemaVersion: schemaVersion,
        formatVersion: formatVersion ?? this.formatVersion,
        profileId: profileId ?? this.profileId,
        name: name ?? this.name,
        description: description ?? this.description,
        createdAt: createdAt ?? this.createdAt,
        modifiedAt: modifiedAt ?? this.modifiedAt,
        screens: screens ?? this.screens,
        themeOverrides: themeOverrides ?? this.themeOverrides,
        nav: nav ?? this.nav,
      );

  Map<String, Object?> toJson() => {
        'schema_version': schemaVersion,
        'format_version': formatVersion,
        'profile_id': profileId,
        'name': name,
        if (description.isNotEmpty) 'description': description,
        if (createdAt != null)
          'created_at': createdAt!.toUtc().toIso8601String(),
        if (modifiedAt != null)
          'modified_at': modifiedAt!.toUtc().toIso8601String(),
        'screens': {for (final e in screens.entries) e.key: e.value.toJson()},
        if (themeOverrides.isNotEmpty) 'theme_overrides': themeOverrides,
        if (nav.isNotEmpty) 'nav': nav,
      };
}

/// Bounds a free-form data map (props/meta/theme_overrides/nav):
/// string keys ≤64 chars, nesting depth ≤4, ≤64 entries per map,
/// ≤32 items per list, strings ≤[kUiMaxStringLength]. Anything
/// beyond is dropped and reported — imported data can never make
/// the renderer or storage do unbounded work, and no value here
/// is ever executed or treated as an action.
Map<String, Object?> sanitizeUiDataMap(
    Object? raw, List<UiConfigIssue> issues, String what) {
  if (raw == null) return const {};
  if (raw is! Map) {
    issues.add(UiConfigIssue('$what is not an object; ignored'));
    return const {};
  }
  Object? clean(Object? v, int depth) {
    if (v == null || v is bool) return v;
    if (v is num) return v.isFinite ? v : null;
    if (v is String) {
      return v.length <= kUiMaxStringLength
          ? v
          : v.substring(0, kUiMaxStringLength);
    }
    if (depth >= 4) return null;
    if (v is List) {
      return [for (final e in v.take(32)) clean(e, depth + 1)];
    }
    if (v is Map) {
      final out = <String, Object?>{};
      for (final e in v.entries.take(64)) {
        if (e.key is String && (e.key as String).length <= 64) {
          out[e.key as String] = clean(e.value, depth + 1);
        }
      }
      return out;
    }
    return null;
  }

  return clean(raw, 0) as Map<String, Object?>;
}

/// Result of parsing + validating a profile document.
class UiParseResult {
  final UiProfile? profile;
  final List<UiConfigIssue> issues;
  const UiParseResult(this.profile, this.issues);
  bool get ok => profile != null;
}

/// Parses and validates a decoded JSON profile. Never throws.
///
/// Fatal (whole profile rejected → caller uses default):
/// not an object, missing/unsupported schema_version, no screens,
/// node/depth limits exceeded, duplicate node ids.
/// Non-fatal (repaired + reported): malformed optional fields,
/// unknown component types / actions are *kept* here and handled
/// by the renderer/registries, which know what is registered.
UiParseResult parseUiProfile(Object? raw) {
  final issues = <UiConfigIssue>[];
  if (raw is! Map) {
    return const UiParseResult(
        null, [UiConfigIssue('profile is not an object', fatal: true)]);
  }
  final version = raw['schema_version'];
  if (version is! int) {
    return const UiParseResult(
        null, [UiConfigIssue('schema_version missing', fatal: true)]);
  }
  if (version < 1) {
    return const UiParseResult(
        null, [UiConfigIssue('schema_version invalid', fatal: true)]);
  }
  if (version > kUiSchemaVersion) {
    return UiParseResult(null, [
      UiConfigIssue(
          'schema_version $version is newer than supported '
          '$kUiSchemaVersion',
          fatal: true)
    ]);
  }
  // Migration: v1 → v2. The document shape is unchanged; the
  // upgrade is that style maps are now validated field-by-field
  // during node parsing below (invalid v1 style values, which
  // were previously carried blindly, drop with warnings instead
  // of reaching the renderer). The migrated profile is stamped
  // with the current version when next persisted.
  final profileId = raw['profile_id'];
  final name = raw['name'];
  final rawScreens = raw['screens'];
  if (rawScreens is! Map || rawScreens.isEmpty) {
    return const UiParseResult(
        null, [UiConfigIssue('screens missing/empty', fatal: true)]);
  }

  final seenIds = <String>{};
  var nodeCount = 0;

  UiNode? parseNode(Object? rawNode, int depth) {
    if (depth > kUiMaxDepth) {
      issues.add(const UiConfigIssue('max depth exceeded', fatal: true));
      return null;
    }
    if (++nodeCount > kUiMaxNodes) {
      issues.add(const UiConfigIssue('max node count exceeded', fatal: true));
      return null;
    }
    if (rawNode is! Map) {
      issues.add(const UiConfigIssue('node is not an object', fatal: true));
      return null;
    }
    final id = rawNode['id'];
    final type = rawNode['type'];
    if (id is! String ||
        id.length > kUiMaxStringLength ||
        !_idPattern.hasMatch(id)) {
      issues.add(UiConfigIssue('invalid node id: $id', fatal: true));
      return null;
    }
    if (!seenIds.add(id)) {
      issues.add(UiConfigIssue('duplicate node id: $id', fatal: true));
      return null;
    }
    if (type is! String || type.isEmpty || type.length > kUiMaxStringLength) {
      issues.add(UiConfigIssue('invalid node type for $id', fatal: true));
      return null;
    }
    final children = <UiNode>[];
    final rawChildren = rawNode['children'];
    if (rawChildren != null) {
      if (rawChildren is! List) {
        issues.add(UiConfigIssue('children of $id is not a list'));
      } else {
        for (final c in rawChildren) {
          final parsed = parseNode(c, depth + 1);
          if (parsed != null) children.add(parsed);
        }
      }
    }
    final actions = <String, UiActionBinding>{};
    final rawActions = rawNode['actions'];
    if (rawActions is Map) {
      for (final e in rawActions.entries) {
        if (e.key is! String) continue;
        final binding = UiActionBinding.fromJson(e.value, issues);
        if (binding != null) actions[e.key as String] = binding;
      }
    }
    final rawStyle = _stringKeyedMap(rawNode['style']);
    // Validate style now (v2): keep only fields the StyleSpec
    // accepts, report the rest. Rendering can then trust style.
    final cleanStyle = StyleSpec.parse(rawStyle, issues, nodeId: id).toJson();
    return UiNode(
      id: id,
      type: type,
      props: sanitizeUiDataMap(rawNode['props'], issues, 'props of $id'),
      style: cleanStyle,
      children: children,
      dataBinding: UiDataBinding.fromJson(rawNode['data_binding'], issues),
      actions: actions,
      visible: rawNode['visible'] != false,
      meta: sanitizeUiDataMap(rawNode['meta'], issues, 'meta of $id'),
    );
  }

  final screens = <String, UiScreenLayout>{};
  for (final e in rawScreens.entries) {
    if (e.key is! String || e.value is! Map) continue;
    final root = parseNode((e.value as Map)['root'], 0);
    if (root != null) {
      screens[e.key as String] = UiScreenLayout(e.key as String, root);
    }
  }
  if (issues.any((i) => i.fatal) || screens.isEmpty) {
    return UiParseResult(null, issues);
  }
  DateTime? stamp(Object? v) =>
      v is String ? DateTime.tryParse(v)?.toUtc() : null;
  final rawFormat = raw['format_version'];
  if (rawFormat != null && (rawFormat is! int || rawFormat < 0)) {
    return const UiParseResult(
        null, [UiConfigIssue('format_version invalid', fatal: true)]);
  }
  if (rawFormat is int && rawFormat > kUiMaxReadableFormatVersion) {
    return UiParseResult(null, [
      UiConfigIssue(
          'format_version $rawFormat is newer than supported '
          '$kUiMaxReadableFormatVersion',
          fatal: true)
    ]);
  }
  final rawDescription = raw['description'];
  return UiParseResult(
    UiProfile(
      schemaVersion: kUiSchemaVersion,
      // Preserve a format-2 stamp; older/absent stamps migrate
      // to the base format. Export re-derives the conditional
      // version from content either way.
      formatVersion: rawFormat is int && rawFormat > kUiProfileFormatVersion
          ? rawFormat
          : kUiProfileFormatVersion,
      profileId: profileId is String &&
              profileId.isNotEmpty &&
              profileId.length <= 64 &&
              _idPattern.hasMatch(profileId) &&
              !profileId.contains('..') &&
              !kUiReservedProfileIds.contains(profileId)
          ? profileId
          : 'imported',
      name: name is String && name.isNotEmpty
          ? (name.length > 80 ? name.substring(0, 80) : name)
          : 'Custom',
      description: rawDescription is String
          ? (rawDescription.length > 280
              ? rawDescription.substring(0, 280)
              : rawDescription)
          : '',
      createdAt: stamp(raw['created_at']),
      modifiedAt: stamp(raw['modified_at']),
      screens: screens,
      themeOverrides:
          sanitizeUiDataMap(raw['theme_overrides'], issues, 'theme_overrides'),
      nav: sanitizeUiDataMap(raw['nav'], issues, 'nav'),
    ),
    issues,
  );
}
