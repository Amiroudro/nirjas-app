/// M3 design-profile appearance snapshot + gallery metadata.
///
/// A design profile is a *complete* supported appearance, not
/// just a layout: besides the engine screens (home layout,
/// Remember presentation/styles) it snapshots the app-wide
/// appearance choices that historically lived in AppState prefs
/// — palette, Bengali font, theme mode, font scale, density and
/// the Mosaic/Classic choice. The snapshot lives in the reserved
/// `theme_overrides.appearance` map so the P0/P1 document shape
/// is unchanged and older builds ignore it safely.
///
/// Ownership rule (no split-brain): **the active profile is the
/// source of truth.** Global pickers (Settings palette/font/
/// theme/density/font-size, Remember Mosaic/Classic chips) edit
/// the active profile — forking a custom profile first when the
/// immutable default is active — and AppState prefs are written
/// as a mirror for rollback to older builds. Activating a
/// profile applies its snapshot through the host callback.
library;

import 'ui_node.dart';

/// App-wide appearance captured by a design profile. Every
/// field is optional: null means "the shipped default", so the
/// default profile (no snapshot) is the approved original
/// experience exactly.
class UiAppearance {
  /// Palette id (host allowlist, e.g. `neobrutalist`).
  final String? paletteId;

  /// Bengali body font family (host allowlist).
  final String? banglaFont;

  /// `system` | `light` | `dark`.
  final String? themeMode;

  /// In-app font-size multiplier (0.9 / 1.0 / 1.15 / 1.3).
  final double? fontScale;

  /// Compact density on/off.
  final bool? compactDensity;

  /// Remember presentation: `mosaic` | `classic`.
  final String? rememberPresentation;

  const UiAppearance({
    this.paletteId,
    this.banglaFont,
    this.themeMode,
    this.fontScale,
    this.compactDensity,
    this.rememberPresentation,
  });

  static const UiAppearance defaults = UiAppearance();

  bool get isDefault => toJson().isEmpty;

  Map<String, Object?> toJson() => {
        if (paletteId != null) 'palette': paletteId,
        if (banglaFont != null) 'bangla_font': banglaFont,
        if (themeMode != null) 'theme_mode': themeMode,
        if (fontScale != null) 'font_scale': fontScale,
        if (compactDensity != null) 'compact_density': compactDensity,
        if (rememberPresentation != null)
          'remember_presentation': rememberPresentation,
      };

  UiAppearance copyWith({
    String? paletteId,
    String? banglaFont,
    String? themeMode,
    double? fontScale,
    bool? compactDensity,
    String? rememberPresentation,
  }) =>
      UiAppearance(
        paletteId: paletteId ?? this.paletteId,
        banglaFont: banglaFont ?? this.banglaFont,
        themeMode: themeMode ?? this.themeMode,
        fontScale: fontScale ?? this.fontScale,
        compactDensity: compactDensity ?? this.compactDensity,
        rememberPresentation:
            rememberPresentation ?? this.rememberPresentation,
      );

  /// Validates a raw appearance map against host allowlists.
  /// Unknown palette/font ids, bad enum values and out-of-range
  /// scales are dropped and reported, never fatal — an imported
  /// profile degrades to defaults for those fields only.
  static UiAppearance parse(
    Object? raw,
    List<UiConfigIssue> issues, {
    required Set<String> paletteIds,
    required Set<String> fontFamilies,
  }) {
    if (raw == null) return defaults;
    if (raw is! Map) {
      issues.add(const UiConfigIssue('appearance is not an object; ignored'));
      return defaults;
    }
    String? allowed(String field, Object? v, Set<String> set) {
      if (v == null) return null;
      if (v is String && set.contains(v)) return v;
      issues.add(UiConfigIssue('appearance.$field unsupported; ignored'));
      return null;
    }

    double? scale;
    final rawScale = raw['font_scale'];
    if (rawScale != null) {
      if (rawScale is num && rawScale >= 0.8 && rawScale <= 1.6) {
        scale = rawScale.toDouble();
      } else {
        issues.add(
            const UiConfigIssue('appearance.font_scale invalid; ignored'));
      }
    }
    final compact = raw['compact_density'];
    if (compact != null && compact is! bool) {
      issues.add(
          const UiConfigIssue('appearance.compact_density invalid; ignored'));
    }
    const known = {
      'palette',
      'bangla_font',
      'theme_mode',
      'font_scale',
      'compact_density',
      'remember_presentation',
    };
    for (final k in raw.keys) {
      if (!known.contains(k)) {
        issues.add(UiConfigIssue('unknown appearance field "$k"; ignored'));
      }
    }
    return UiAppearance(
      paletteId: allowed('palette', raw['palette'], paletteIds),
      banglaFont: allowed('bangla_font', raw['bangla_font'], fontFamilies),
      themeMode: allowed(
          'theme_mode', raw['theme_mode'], const {'system', 'light', 'dark'}),
      fontScale: scale,
      compactDensity: compact is bool ? compact : null,
      rememberPresentation: allowed('remember_presentation',
          raw['remember_presentation'], const {'mosaic', 'classic'}),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is UiAppearance &&
      other.paletteId == paletteId &&
      other.banglaFont == banglaFont &&
      other.themeMode == themeMode &&
      other.fontScale == fontScale &&
      other.compactDensity == compactDensity &&
      other.rememberPresentation == rememberPresentation;

  @override
  int get hashCode => Object.hash(paletteId, banglaFont, themeMode, fontScale,
      compactDensity, rememberPresentation);
}

/// Appearance accessors on [UiProfile] (stored under
/// `theme_overrides.appearance`; other theme override keys are
/// carried untouched for forward compatibility).
extension UiProfileAppearance on UiProfile {
  UiAppearance appearance({
    required Set<String> paletteIds,
    required Set<String> fontFamilies,
    List<UiConfigIssue>? issues,
  }) =>
      UiAppearance.parse(themeOverrides['appearance'], issues ?? [],
          paletteIds: paletteIds, fontFamilies: fontFamilies);

  /// Raw appearance map without validation (host applies its own
  /// allowlists when reading values out).
  Map<String, Object?> get appearanceJson {
    final raw = themeOverrides['appearance'];
    return raw is Map
        ? {for (final e in raw.entries) if (e.key is String) e.key as String: e.value}
        : const {};
  }

  UiProfile withAppearance(UiAppearance appearance) => copyWith(
        themeOverrides: {
          ...themeOverrides,
          if (appearance.isDefault)
            // Keep the key absent rather than empty: default
            // appearance serializes to nothing.
            ...const {}
          else
            'appearance': appearance.toJson(),
        }..removeWhere(
            (k, v) => k == 'appearance' && appearance.isDefault),
      );
}

/// Gallery/index metadata for one stored profile. The index is
/// a cache of these; the per-profile file is the truth.
class DesignProfileMeta {
  final String id;
  final String name;
  final String description;
  final DateTime? createdAt;
  final DateTime? modifiedAt;
  final int schemaVersion;
  final int formatVersion;

  const DesignProfileMeta({
    required this.id,
    required this.name,
    this.description = '',
    this.createdAt,
    this.modifiedAt,
    this.schemaVersion = kUiSchemaVersion,
    this.formatVersion = kUiProfileFormatVersion,
  });

  bool get isDefault => id == kUiDefaultProfileId;

  factory DesignProfileMeta.of(UiProfile p) => DesignProfileMeta(
        id: p.profileId,
        name: p.name,
        description: p.description,
        createdAt: p.createdAt,
        modifiedAt: p.modifiedAt,
        schemaVersion: p.schemaVersion,
        formatVersion: p.formatVersion,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        if (description.isNotEmpty) 'description': description,
        if (createdAt != null)
          'created_at': createdAt!.toUtc().toIso8601String(),
        if (modifiedAt != null)
          'modified_at': modifiedAt!.toUtc().toIso8601String(),
        'schema_version': schemaVersion,
        'format_version': formatVersion,
      };

  static DesignProfileMeta? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    if (id is! String || id.isEmpty) return null;
    DateTime? stamp(Object? v) =>
        v is String ? DateTime.tryParse(v)?.toUtc() : null;
    return DesignProfileMeta(
      id: id,
      name: raw['name'] is String ? raw['name'] as String : 'Custom',
      description:
          raw['description'] is String ? raw['description'] as String : '',
      createdAt: stamp(raw['created_at']),
      modifiedAt: stamp(raw['modified_at']),
      schemaVersion:
          raw['schema_version'] is int ? raw['schema_version'] as int : 0,
      formatVersion:
          raw['format_version'] is int ? raw['format_version'] as int : 0,
    );
  }
}

/// Generates a unique, filename-safe profile id. Deterministic
/// under an injected clock/counter for tests.
String newDesignProfileId(DateTime now, int sequence) {
  final stamp = now.toUtc().millisecondsSinceEpoch.toRadixString(36);
  return 'profile-$stamp-$sequence';
}
