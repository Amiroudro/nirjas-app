/// Style specification for the Dynamic UI Engine (P1).
///
/// A node's `style` map is validated into a typed [StyleSpec].
/// Every field is optional: absent means "use the component's
/// token default", so the default profile (no style anywhere)
/// renders exactly as the shipped interface — zero regression by
/// construction. Invalid values are dropped and reported, never
/// fatal: a malformed imported style degrades to defaults for
/// the affected fields only.
///
/// Colour references are strings, either:
/// * hex — `#RRGGBB` or `#AARRGGBB` (custom colours beyond the
///   palettes), or
/// * token — `token:accent`, `token:surface`, … resolved at
///   render time against the active palette by a host-supplied
///   [UiColorTokenResolver] (see [UiStyleScope]), so token styles
///   follow palette/brightness changes while hex styles stay
///   exactly as the user picked them.
///
/// The same StyleSpec is used by every component type and screen,
/// and is the styling foundation future user-created component
/// compositions (P3+ builder) will reuse — no P1-only shortcuts.
library;

import 'package:flutter/material.dart';

import 'ui_node.dart' show UiConfigIssue;

/// Resolves a colour token name (e.g. `accent`) for a brightness.
/// Hosts supply a palette-aware resolver; the engine default maps
/// tokens onto the Material theme.
typedef UiColorTokenResolver = Color? Function(
    String token, Brightness brightness);

/// Colour tokens a style may reference. The host resolver decides
/// the actual colour per palette/brightness.
const Set<String> kUiColorTokens = {
  'accent',
  'primary',
  'ink',
  'muted',
  'surface',
  'surfaceSoft',
  'ground',
  'sage',
  'sky',
  'sand',
  'blush',
  'success',
  'error',
  'info',
  'shadow',
  'transparent',
};

/// Bundled font families a style may name (offline, OFL).
const Set<String> kUiFontFamilies = {
  'AnekBangla',
  'NotoSansBengali',
  'NotoSerifBengali',
  'Lipishree',
  'Kalpana',
  'Atma',
  'Gelasio',
};

/// Shape names mirror the app's ShapeStyle vocabulary; geometry
/// values below match `design/shape_style.dart` so a styled node
/// and a token-styled surface agree.
const Set<String> kUiShapeNames = {
  'box',
  'tag',
  'small',
  'medium',
  'soft',
  'round',
  'leaf',
  'cut',
  'circle',
  'brutal',
};

const Set<String> kUiGradientDirections = {
  'vertical',
  'horizontal',
  'diagonal',
  'diagonalUp',
};

const Set<String> kUiSizePresets = {'compact', 'regular', 'large', 'full'};

const Set<String> kUiDecorativeStyles = {'motif', 'dots', 'lines', 'none'};

const Set<String> kUiTextAligns = {'left', 'center', 'right'};

final RegExp _hexPattern = RegExp(r'^#(?:[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$');

bool isValidUiColorRef(Object? raw) {
  if (raw is! String) return false;
  if (_hexPattern.hasMatch(raw)) return true;
  if (raw.startsWith('token:')) {
    return kUiColorTokens.contains(raw.substring(6));
  }
  return false;
}

/// Parses a hex colour ref; null for tokens/invalid.
Color? parseUiHexColor(String ref) {
  if (!_hexPattern.hasMatch(ref)) return null;
  final hex = ref.substring(1);
  final value = int.parse(hex, radix: 16);
  return Color(hex.length == 6 ? 0xFF000000 | value : value);
}

String uiColorToHex(Color color) {
  final argb = color.toARGB32();
  final rgb = argb & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

/// A user-editable gradient: 2–4 colour stops + direction.
class UiGradientSpec {
  final List<String> stops;
  final String direction;
  const UiGradientSpec(this.stops, this.direction);

  Map<String, Object?> toJson() => {'stops': stops, 'direction': direction};
}

class UiBorderSpec {
  final double? width;
  final String? color;
  final String? style; // solid | none
  const UiBorderSpec({this.width, this.color, this.style});

  bool get isEmpty => width == null && color == null && style == null;

  Map<String, Object?> toJson() => {
        if (width != null) 'width': width,
        if (color != null) 'color': color,
        if (style != null) 'style': style,
      };
}

class UiShadowSpec {
  final bool? enabled;
  final double? offsetX;
  final double? offsetY;
  final double? blur;
  final String? color;
  const UiShadowSpec({
    this.enabled,
    this.offsetX,
    this.offsetY,
    this.blur,
    this.color,
  });

  bool get isEmpty =>
      enabled == null &&
      offsetX == null &&
      offsetY == null &&
      blur == null &&
      color == null;

  Map<String, Object?> toJson() => {
        if (enabled != null) 'enabled': enabled,
        if (offsetX != null) 'offsetX': offsetX,
        if (offsetY != null) 'offsetY': offsetY,
        if (blur != null) 'blur': blur,
        if (color != null) 'color': color,
      };
}

class UiDecorativeSpec {
  final bool? visible;
  final String? style; // motif | dots | lines | none
  const UiDecorativeSpec({this.visible, this.style});

  bool get isEmpty => visible == null && style == null;

  Map<String, Object?> toJson() => {
        if (visible != null) 'visible': visible,
        if (style != null) 'style': style,
      };
}

/// Component-specific chart/visual properties (donut ring, bars).
class UiChartSpec {
  final double? ringThickness;
  final double? barHeight;
  final double? trackOpacity;
  const UiChartSpec({this.ringThickness, this.barHeight, this.trackOpacity});

  bool get isEmpty =>
      ringThickness == null && barHeight == null && trackOpacity == null;

  Map<String, Object?> toJson() => {
        if (ringThickness != null) 'ringThickness': ringThickness,
        if (barHeight != null) 'barHeight': barHeight,
        if (trackOpacity != null) 'trackOpacity': trackOpacity,
      };
}

const Object _unset = Object();

/// Typed, validated style overrides for one node. All fields
/// optional; null = component token default.
class StyleSpec {
  final String? backgroundColor;
  final UiGradientSpec? gradient;
  final String? textColor;
  final String? accentColor;
  final String? chartColor;
  final String? chartSecondaryColor;
  final String? fontFamily;

  /// Multiplier over the component's type sizes (0.8–1.6). A
  /// multiplier, never an absolute size, so system font scaling
  /// and Bengali line heights keep working (readability rule).
  final double? fontScale;
  final int? fontWeight; // 400–900
  final String? textAlign;
  final String? shape;
  final double? radius;
  final UiBorderSpec? border;
  final UiShadowSpec? shadow;

  /// num (all sides) or [left, top, right, bottom].
  final Object? padding;
  final Object? margin;
  final double? spacing;
  final double? widthFraction;
  final String? sizePreset;
  final double? opacity;
  final UiDecorativeSpec? decorative;
  final UiChartSpec? chart;

  const StyleSpec({
    this.backgroundColor,
    this.gradient,
    this.textColor,
    this.accentColor,
    this.chartColor,
    this.chartSecondaryColor,
    this.fontFamily,
    this.fontScale,
    this.fontWeight,
    this.textAlign,
    this.shape,
    this.radius,
    this.border,
    this.shadow,
    this.padding,
    this.margin,
    this.spacing,
    this.widthFraction,
    this.sizePreset,
    this.opacity,
    this.decorative,
    this.chart,
  });

  static const StyleSpec empty = StyleSpec();

  bool get isEmpty => toJson().isEmpty;

  StyleSpec copyWith({
    Object? backgroundColor = _unset,
    Object? gradient = _unset,
    Object? textColor = _unset,
    Object? accentColor = _unset,
    Object? chartColor = _unset,
    Object? chartSecondaryColor = _unset,
    Object? fontFamily = _unset,
    Object? fontScale = _unset,
    Object? fontWeight = _unset,
    Object? textAlign = _unset,
    Object? shape = _unset,
    Object? radius = _unset,
    Object? border = _unset,
    Object? shadow = _unset,
    Object? padding = _unset,
    Object? margin = _unset,
    Object? spacing = _unset,
    Object? widthFraction = _unset,
    Object? sizePreset = _unset,
    Object? opacity = _unset,
    Object? decorative = _unset,
    Object? chart = _unset,
  }) {
    T? pick<T>(Object? v, T? current) =>
        identical(v, _unset) ? current : v as T?;
    return StyleSpec(
      backgroundColor: pick(backgroundColor, this.backgroundColor),
      gradient: pick(gradient, this.gradient),
      textColor: pick(textColor, this.textColor),
      accentColor: pick(accentColor, this.accentColor),
      chartColor: pick(chartColor, this.chartColor),
      chartSecondaryColor: pick(chartSecondaryColor, this.chartSecondaryColor),
      fontFamily: pick(fontFamily, this.fontFamily),
      fontScale: pick(fontScale, this.fontScale),
      fontWeight: pick(fontWeight, this.fontWeight),
      textAlign: pick(textAlign, this.textAlign),
      shape: pick(shape, this.shape),
      radius: pick(radius, this.radius),
      border: pick(border, this.border),
      shadow: pick(shadow, this.shadow),
      padding: pick(padding, this.padding),
      margin: pick(margin, this.margin),
      spacing: pick(spacing, this.spacing),
      widthFraction: pick(widthFraction, this.widthFraction),
      sizePreset: pick(sizePreset, this.sizePreset),
      opacity: pick(opacity, this.opacity),
      decorative: pick(decorative, this.decorative),
      chart: pick(chart, this.chart),
    );
  }

  Map<String, Object?> toJson() => {
        if (backgroundColor != null) 'background': {'color': backgroundColor},
        if (gradient != null) 'gradient': gradient!.toJson(),
        if (textColor != null) 'textColor': textColor,
        if (accentColor != null) 'accentColor': accentColor,
        if (chartColor != null) 'chartColor': chartColor,
        if (chartSecondaryColor != null)
          'chartSecondaryColor': chartSecondaryColor,
        if (fontFamily != null) 'fontFamily': fontFamily,
        if (fontScale != null) 'fontScale': fontScale,
        if (fontWeight != null) 'fontWeight': fontWeight,
        if (textAlign != null) 'textAlign': textAlign,
        if (shape != null) 'shape': shape,
        if (radius != null) 'radius': radius,
        if (border != null && !border!.isEmpty) 'border': border!.toJson(),
        if (shadow != null && !shadow!.isEmpty) 'shadow': shadow!.toJson(),
        if (padding != null) 'padding': padding,
        if (margin != null) 'margin': margin,
        if (spacing != null) 'spacing': spacing,
        if (widthFraction != null) 'widthFraction': widthFraction,
        if (sizePreset != null) 'sizePreset': sizePreset,
        if (opacity != null) 'opacity': opacity,
        if (decorative != null && !decorative!.isEmpty)
          'decorative': decorative!.toJson(),
        if (chart != null && !chart!.isEmpty) 'chart': chart!.toJson(),
      };

  /// Validates a raw style map. Never throws; invalid fields are
  /// dropped and reported in [issues] (non-fatal).
  static StyleSpec parse(Map<String, Object?> raw, List<UiConfigIssue> issues,
      {String nodeId = '?'}) {
    void bad(String field) =>
        issues.add(UiConfigIssue('style.$field invalid on $nodeId; ignored'));

    String? colorRef(String field, Object? v) {
      if (v == null) return null;
      if (isValidUiColorRef(v)) return v as String;
      bad(field);
      return null;
    }

    double? numIn(String field, Object? v, double min, double max) {
      if (v == null) return null;
      if (v is num && v.isFinite) return v.toDouble().clamp(min, max);
      bad(field);
      return null;
    }

    String? oneOf(String field, Object? v, Set<String> allowed) {
      if (v == null) return null;
      if (v is String && allowed.contains(v)) return v;
      bad(field);
      return null;
    }

    Object? edges(String field, Object? v) {
      if (v == null) return null;
      if (v is num && v.isFinite) return v.toDouble().clamp(0, 96);
      if (v is List &&
          v.length == 4 &&
          v.every((e) => e is num && e.isFinite)) {
        return [for (final e in v) (e as num).toDouble().clamp(0, 96)];
      }
      bad(field);
      return null;
    }

    // background: {"color": ref} (a bare ref string is accepted
    // too, for hand-written configs).
    String? backgroundColor;
    final rawBg = raw['background'];
    if (rawBg is Map) {
      backgroundColor = colorRef('background.color', rawBg['color']);
    } else if (rawBg != null) {
      backgroundColor = colorRef('background', rawBg);
    }

    UiGradientSpec? gradient;
    final rawGrad = raw['gradient'];
    if (rawGrad != null) {
      if (rawGrad is Map && rawGrad['stops'] is List) {
        final stops = <String>[];
        for (final s in rawGrad['stops'] as List) {
          if (isValidUiColorRef(s)) {
            stops.add(s as String);
          } else {
            bad('gradient.stops');
          }
        }
        final direction = oneOf('gradient.direction', rawGrad['direction'],
                kUiGradientDirections) ??
            'vertical';
        if (stops.length >= 2) {
          gradient = UiGradientSpec(stops.take(4).toList(), direction);
        } else {
          bad('gradient (needs 2+ valid stops)');
        }
      } else {
        bad('gradient');
      }
    }

    UiBorderSpec? border;
    final rawBorder = raw['border'];
    if (rawBorder is Map) {
      border = UiBorderSpec(
        width: numIn('border.width', rawBorder['width'], 0, 12),
        color: colorRef('border.color', rawBorder['color']),
        style: oneOf('border.style', rawBorder['style'], {'solid', 'none'}),
      );
      if (border.isEmpty) border = null;
    } else if (rawBorder != null) {
      bad('border');
    }

    UiShadowSpec? shadow;
    final rawShadow = raw['shadow'];
    if (rawShadow is Map) {
      final enabled = rawShadow['enabled'];
      if (enabled != null && enabled is! bool) bad('shadow.enabled');
      shadow = UiShadowSpec(
        enabled: enabled is bool ? enabled : null,
        offsetX: numIn('shadow.offsetX', rawShadow['offsetX'], -24, 24),
        offsetY: numIn('shadow.offsetY', rawShadow['offsetY'], -24, 24),
        blur: numIn('shadow.blur', rawShadow['blur'], 0, 48),
        color: colorRef('shadow.color', rawShadow['color']),
      );
      if (shadow.isEmpty) shadow = null;
    } else if (rawShadow != null) {
      bad('shadow');
    }

    UiDecorativeSpec? decorative;
    final rawDeco = raw['decorative'];
    if (rawDeco is Map) {
      final visible = rawDeco['visible'];
      if (visible != null && visible is! bool) bad('decorative.visible');
      decorative = UiDecorativeSpec(
        visible: visible is bool ? visible : null,
        style: oneOf('decorative.style', rawDeco['style'], kUiDecorativeStyles),
      );
      if (decorative.isEmpty) decorative = null;
    } else if (rawDeco != null) {
      bad('decorative');
    }

    UiChartSpec? chart;
    final rawChart = raw['chart'];
    if (rawChart is Map) {
      chart = UiChartSpec(
        ringThickness:
            numIn('chart.ringThickness', rawChart['ringThickness'], 2, 32),
        barHeight: numIn('chart.barHeight', rawChart['barHeight'], 4, 64),
        trackOpacity:
            numIn('chart.trackOpacity', rawChart['trackOpacity'], 0, 1),
      );
      if (chart.isEmpty) chart = null;
    } else if (rawChart != null) {
      bad('chart');
    }

    final rawWeight = raw['fontWeight'];
    int? fontWeight;
    if (rawWeight != null) {
      if (rawWeight is num && rawWeight.isFinite) {
        fontWeight = (rawWeight.toInt() ~/ 100 * 100).clamp(400, 900);
      } else {
        bad('fontWeight');
      }
    }

    // Unknown keys are reported, not fatal (forward compatibility:
    // a newer build's style fields degrade gracefully here).
    const known = {
      'background',
      'gradient',
      'textColor',
      'accentColor',
      'chartColor',
      'chartSecondaryColor',
      'fontFamily',
      'fontScale',
      'fontWeight',
      'textAlign',
      'shape',
      'radius',
      'border',
      'shadow',
      'padding',
      'margin',
      'spacing',
      'widthFraction',
      'sizePreset',
      'opacity',
      'decorative',
      'chart',
    };
    for (final key in raw.keys) {
      if (!known.contains(key)) {
        issues.add(
            UiConfigIssue('unknown style field "$key" on $nodeId; ignored'));
      }
    }

    return StyleSpec(
      backgroundColor: backgroundColor,
      gradient: gradient,
      textColor: colorRef('textColor', raw['textColor']),
      accentColor: colorRef('accentColor', raw['accentColor']),
      chartColor: colorRef('chartColor', raw['chartColor']),
      chartSecondaryColor:
          colorRef('chartSecondaryColor', raw['chartSecondaryColor']),
      fontFamily: oneOf('fontFamily', raw['fontFamily'], kUiFontFamilies),
      fontScale: numIn('fontScale', raw['fontScale'], 0.8, 1.6),
      fontWeight: fontWeight,
      textAlign: oneOf('textAlign', raw['textAlign'], kUiTextAligns),
      shape: oneOf('shape', raw['shape'], kUiShapeNames),
      radius: numIn('radius', raw['radius'], 0, 999),
      border: border,
      shadow: shadow,
      padding: edges('padding', raw['padding']),
      margin: edges('margin', raw['margin']),
      spacing: numIn('spacing', raw['spacing'], 0, 96),
      widthFraction: numIn('widthFraction', raw['widthFraction'], 0.1, 1),
      sizePreset: oneOf('sizePreset', raw['sizePreset'], kUiSizePresets),
      opacity: numIn('opacity', raw['opacity'], 0, 1),
      decorative: decorative,
      chart: chart,
    );
  }

  // --- Resolution helpers (render time) -------------------------

  /// Resolves a colour ref to a [Color], or null when unset /
  /// unresolvable (caller keeps its token default).
  Color? resolveColor(
      String? ref, Brightness brightness, UiColorTokenResolver? resolver) {
    if (ref == null) return null;
    final hex = parseUiHexColor(ref);
    if (hex != null) return hex;
    if (ref.startsWith('token:')) {
      final token = ref.substring(6);
      if (token == 'transparent') return Colors.transparent;
      return resolver?.call(token, brightness);
    }
    return null;
  }

  Color? background(Brightness b, UiColorTokenResolver? r) =>
      resolveColor(backgroundColor, b, r);
  Color? text(Brightness b, UiColorTokenResolver? r) =>
      resolveColor(textColor, b, r);
  Color? accent(Brightness b, UiColorTokenResolver? r) =>
      resolveColor(accentColor, b, r);
  Color? chartPrimary(Brightness b, UiColorTokenResolver? r) =>
      resolveColor(chartColor ?? accentColor, b, r);
  Color? chartSecondary(Brightness b, UiColorTokenResolver? r) =>
      resolveColor(chartSecondaryColor, b, r);

  LinearGradient? linearGradient(Brightness b, UiColorTokenResolver? r) {
    final g = gradient;
    if (g == null) return null;
    final colors = <Color>[];
    for (final stop in g.stops) {
      final c = resolveColor(stop, b, r);
      if (c == null) return null;
      colors.add(c);
    }
    final (begin, end) = switch (g.direction) {
      'horizontal' => (Alignment.centerLeft, Alignment.centerRight),
      'diagonal' => (Alignment.topLeft, Alignment.bottomRight),
      'diagonalUp' => (Alignment.bottomLeft, Alignment.topRight),
      _ => (Alignment.topCenter, Alignment.bottomCenter),
    };
    return LinearGradient(begin: begin, end: end, colors: colors);
  }

  /// Corner radius from explicit radius, else shape name, else
  /// null (component default).
  BorderRadius? get borderRadius {
    if (radius != null) return BorderRadius.circular(radius!);
    return switch (shape) {
      'box' || 'brutal' => BorderRadius.zero,
      'tag' || 'small' => BorderRadius.circular(8),
      'medium' || 'soft' => BorderRadius.circular(14),
      'round' || 'circle' => BorderRadius.circular(999),
      'leaf' => const BorderRadius.only(
          topLeft: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
      'cut' => BorderRadius.circular(12),
      _ => null,
    };
  }

  EdgeInsets? get paddingInsets => _insets(padding);
  EdgeInsets? get marginInsets => _insets(margin);

  static EdgeInsets? _insets(Object? raw) {
    if (raw is num) return EdgeInsets.all(raw.toDouble());
    if (raw is List && raw.length == 4) {
      return EdgeInsets.fromLTRB(
        (raw[0] as num).toDouble(),
        (raw[1] as num).toDouble(),
        (raw[2] as num).toDouble(),
        (raw[3] as num).toDouble(),
      );
    }
    return null;
  }

  /// Effective width fraction: explicit value wins, else the
  /// size preset's fraction.
  double? get effectiveWidthFraction =>
      widthFraction ??
      switch (sizePreset) {
        'compact' => 0.5,
        'large' => 0.85,
        'full' => 1.0,
        _ => null, // regular = component default
      };

  FontWeight? get fontWeightValue => fontWeight == null
      ? null
      : FontWeight.values[(fontWeight! ~/ 100 - 1).clamp(0, 8)];

  TextAlign? get textAlignValue => switch (textAlign) {
        'left' => TextAlign.left,
        'center' => TextAlign.center,
        'right' => TextAlign.right,
        _ => null,
      };

  bool get decorativeVisible =>
      decorative?.visible != false && decorative?.style != 'none';
}

/// Host-provided style environment: palette token resolver.
/// Wrap engine-rendered subtrees so token colour refs resolve
/// against the active palette; hex refs need no scope.
class UiStyleScope extends InheritedWidget {
  final UiColorTokenResolver? colorResolver;
  const UiStyleScope({super.key, this.colorResolver, required super.child});

  static UiColorTokenResolver? resolverOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<UiStyleScope>()?.colorResolver;

  @override
  bool updateShouldNotify(UiStyleScope old) =>
      old.colorResolver != colorResolver;
}

/// Multiplies a parent [TextScaler] by a style fontScale, so a
/// component's typography scale composes with (never replaces)
/// the user's system font scaling.
class UiScaledTextScaler extends TextScaler {
  final TextScaler parent;
  final double factor;
  const UiScaledTextScaler(this.parent, this.factor);

  @override
  double scale(double fontSize) => parent.scale(fontSize) * factor;

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => parent.textScaleFactor * factor;
}
