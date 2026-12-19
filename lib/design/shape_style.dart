/// Shape engine — the hidden system behind every box, round, corner,
/// button and shape in the app.
///
/// Think of three layers:
///   1. [ShapeStyle]  — a named outline (box, soft, round, leaf, cut…).
///   2. [SurfaceRole] — what a surface IS (card, button, chip, banner…).
///      Each role has a default style, padding and border width.
///   3. [ShapeConfig] — which style each role uses. One global config in
///      `shape_config.dart`; optional per-subtree overrides via
///      [ShapeScope]; optional per-widget override via `AppSurface(style:)`.
///
/// Screens never write a radius. They write
/// `AppSurface(role: SurfaceRole.card, child: ...)`. Changing a shape is
/// then a one-line config edit, not a hunt through screens.
///
/// The defaults reproduce the shipped look exactly (news = box,
/// learning = soft 14, buttons = 14, chips = round, inputs = 8).
library;

import 'package:flutter/material.dart';

import '../widgets/app_theme.dart';
import 'neobrutalist_tokens.dart';
import 'shape_config.dart';

/// A named outline. Add a new shape by adding a value and a case in
/// [border] and [radius]; nothing else in the app needs to change.
enum ShapeStyle {
  /// Square corners. The default for news surfaces.
  box,

  /// 8px (sm) — tags and badges.
  tag,

  /// 8px (sm) — inputs.
  small,

  /// 14px (md) — buttons.
  medium,

  /// 14px (md) — learning surfaces, dialogs.
  soft,

  /// Fully round ends (999px) — chips, pills.
  round,

  /// Two opposite corners rounded, two square — an editorial "leaf".
  leaf,

  /// Chamfered (cut) corners.
  cut,

  /// A circle (dots, avatars, icon buttons). Needs a square box.
  circle,

  /// NEOBRUTALIST (2026-11-28, Figma kit): sharp corners
  /// (radius 0), a 2px solid border in the theme ink, and a hard
  /// offset shadow with NO blur — the kit's signature. The
  /// app-wide config ([appShapeConfig]) maps nearly every role to
  /// this style; chips stay [round] (the kit's occasional pill).
  /// Pressed state = no shadow (see [NeoShadows.pressed]).
  brutal,
}

extension ShapeStyleGeometry on ShapeStyle {
  /// Corner radii for this style. For [ShapeStyle.cut] and
  /// [ShapeStyle.circle] this is an approximation used only for ink
  /// splashes and clipping; the real outline comes from [border].
  BorderRadius get radius {
    switch (this) {
      case ShapeStyle.box:
        return BorderRadius.zero;
      case ShapeStyle.brutal:
        return BorderRadius.zero;
      case ShapeStyle.tag:
        return BorderRadius.circular(AppShapes.metaPillRadius);
      case ShapeStyle.small:
        return BorderRadius.circular(AppRadii.small);
      case ShapeStyle.medium:
        return BorderRadius.circular(AppRadii.button);
      case ShapeStyle.soft:
        return BorderRadius.circular(AppRadii.learn);
      case ShapeStyle.round:
        return BorderRadius.circular(AppRadii.chip);
      case ShapeStyle.leaf:
        return const BorderRadius.only(
          topLeft: Radius.circular(AppRadii.sheet),
          bottomRight: Radius.circular(AppRadii.sheet),
        );
      case ShapeStyle.cut:
        return BorderRadius.circular(AppRadii.md);
      case ShapeStyle.circle:
        return BorderRadius.circular(AppRadii.chip);
    }
  }

  /// The real outline, with an optional border [side].
  OutlinedBorder border({BorderSide side = BorderSide.none}) {
    switch (this) {
      case ShapeStyle.cut:
        return BeveledRectangleBorder(borderRadius: radius, side: side);
      case ShapeStyle.circle:
        return CircleBorder(side: side);
      default:
        return RoundedRectangleBorder(borderRadius: radius, side: side);
    }
  }
}

/// What a surface IS. Pick the role by meaning, not by looks.
enum SurfaceRole {
  /// News row / ruled card (default: box, hairline border).
  card,

  /// Learning surface (default: soft 12, no border).
  cardSoft,

  /// Button-like surfaces (default: medium 8).
  button,

  /// Chips and filters (default: round, hairline border).
  chip,

  /// Story banner / hero area (default: box, full-bleed).
  banner,

  /// Dialogs and alerts (default: soft 12).
  dialog,

  /// Text inputs (default: small 4, hairline border).
  input,

  /// Images and media frames (default: box).
  media,

  /// Tiny status tags (default: tag 2px, hairline border).
  badge,
}

/// Geometry that is not part of the outline: padding, border width, etc.
const ShapeRole _mediaSpec = ShapeRole(
  radius: BorderRadius.zero,
  padding: EdgeInsets.zero,
);

const ShapeRole _badgeSpec = ShapeRole(
  radius: BorderRadius.all(Radius.circular(AppShapes.metaPillRadius)),
  padding: EdgeInsets.symmetric(
    horizontal: AppSpacing.s8,
    vertical: AppSpacing.s4,
  ),
  borderWidth: AppShapes.hairlineWidth,
);

extension SurfaceRoleSpec on SurfaceRole {
  /// Padding / border width / min height for this role.
  ShapeRole get spec {
    switch (this) {
      case SurfaceRole.card:
        return AppShapes.card;
      case SurfaceRole.cardSoft:
        return AppShapes.cardSoft;
      case SurfaceRole.button:
        return AppShapes.button;
      case SurfaceRole.chip:
        return AppShapes.chip;
      case SurfaceRole.banner:
        return AppShapes.banner;
      case SurfaceRole.dialog:
        return AppShapes.dialog;
      case SurfaceRole.input:
        return AppShapes.input;
      case SurfaceRole.media:
        return _mediaSpec;
      case SurfaceRole.badge:
        return _badgeSpec;
    }
  }

  /// The outline this role uses when nothing overrides it.
  ShapeStyle get defaultStyle {
    switch (this) {
      case SurfaceRole.card:
        return ShapeStyle.box;
      case SurfaceRole.cardSoft:
        return ShapeStyle.soft;
      case SurfaceRole.button:
        return ShapeStyle.medium;
      case SurfaceRole.chip:
        return ShapeStyle.round;
      case SurfaceRole.banner:
        return ShapeStyle.box;
      case SurfaceRole.dialog:
        return ShapeStyle.soft;
      case SurfaceRole.input:
        return ShapeStyle.small;
      case SurfaceRole.media:
        return ShapeStyle.box;
      case SurfaceRole.badge:
        return ShapeStyle.tag;
    }
  }
}

/// Which roles get a hard offset shadow under the neobrutalist
/// [ShapeStyle.brutal] style: cards, learning surfaces, buttons,
/// dialogs, inputs and badges. Chips keep the kit's pill look
/// without a shadow, and banners / media are full-bleed frames —
/// a shadow under a full-bleed banner reads as a mistake, not a
/// sticker. Non-brutal styles ignore this and use the role's own
/// [ShapeRole.shadows] (via [ShapeRole.shadowsFor]).
extension SurfaceRoleBrutal on SurfaceRole {
  bool get brutalShadow => switch (this) {
    SurfaceRole.card ||
    SurfaceRole.cardSoft ||
    SurfaceRole.button ||
    SurfaceRole.dialog ||
    SurfaceRole.input ||
    SurfaceRole.badge => true,
    SurfaceRole.chip || SurfaceRole.banner || SurfaceRole.media => false,
  };
}

/// Which style each role uses. Empty map = every role's default.
@immutable
class ShapeConfig {
  final Map<SurfaceRole, ShapeStyle> overrides;

  const ShapeConfig([this.overrides = const {}]);

  /// The shipped look.
  static const ShapeConfig standard = ShapeConfig();

  /// The app-wide config, read by theme builders (Material buttons,
  /// dialogs, sheets, inputs) that have no BuildContext. Comes from
  /// `shape_config.dart`.
  static const ShapeConfig active = appShapeConfig;

  ShapeStyle styleFor(SurfaceRole role) => overrides[role] ?? role.defaultStyle;

  /// This config with [other]'s overrides layered on top.
  ShapeConfig merge(ShapeConfig other) =>
      ShapeConfig({...overrides, ...other.overrides});
}

/// Overrides shapes for one subtree (a promo block, one screen).
/// Layers on top of the app-wide config; roles it does not mention keep
/// their global style.
class ShapeScope extends InheritedWidget {
  final ShapeConfig config;

  const ShapeScope({super.key, required this.config, required super.child});

  /// The effective config here: app-wide config + any scopes above.
  static ShapeConfig of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ShapeScope>();
    return scope?.config ?? ShapeConfig.active;
  }

  /// The effective style for [role] here, or [override] if given.
  static ShapeStyle styleOf(
    BuildContext context,
    SurfaceRole role, {
    ShapeStyle? override,
  }) =>
      override ?? of(context).styleFor(role);

  /// Wraps [child] so [config] layers on top of whatever is above.
  static Widget layered({
    Key? key,
    required BuildContext context,
    required ShapeConfig config,
    required Widget child,
  }) =>
      ShapeScope(key: key, config: of(context).merge(config), child: child);

  @override
  bool updateShouldNotify(ShapeScope oldWidget) => oldWidget.config != config;
}

/// Hard-shadow size for an [AppSurface]. Normal is the kit's
/// default 3×3; large is the 5×5 hero shadow — the one hero block
/// per screen only. Only brutal surfaces take a hard shadow, so
/// this affects brutal surfaces only; other styles keep the role's
/// own shadows ([ShapeRole.shadowsFor]).
enum AppShadowSize { normal, large }

/// THE box. Use it for any card, row, tile, panel, banner frame, chip
/// or button-like surface. It resolves its outline from the role (and
/// config), draws the hairline border from the role, supplies a
/// Material ancestor for text styles, and handles taps with a matching
/// ink shape.
///
/// ```dart
/// AppSurface(role: SurfaceRole.cardSoft, child: Text('…'))
/// AppSurface(role: SurfaceRole.chip, onTap: _pick, child: Text('Economy'))
/// AppSurface(role: SurfaceRole.card, style: ShapeStyle.leaf, child: …) // rare
/// ```
class AppSurface extends StatelessWidget {
  final SurfaceRole role;

  /// Rare: force a style for this one widget.
  final ShapeStyle? style;

  /// Hard-shadow size: [AppShadowSize.normal] (3×3, the default)
  /// or [AppShadowSize.large] (5×5, hero blocks only — the splash
  /// wordmark sticker). Brutal surfaces only.
  final AppShadowSize shadow;

  /// Fill. Defaults per role (see [_defaultFill]).
  final Color? color;

  /// Border colour. Defaults to the hairline token.
  final Color? borderColor;

  /// Inner padding. Defaults to the role's padding.
  final EdgeInsetsGeometry? padding;

  /// Outer margin.
  final EdgeInsetsGeometry? margin;

  /// Makes the surface tappable (44px ink, matching shape).
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Clip the child to the outline (images, banners). Default false.
  final bool clip;

  final Widget child;

  const AppSurface({
    super.key,
    required this.role,
    required this.child,
    this.style,
    this.shadow = AppShadowSize.normal,
    this.color,
    this.borderColor,
    this.padding,
    this.margin,
    this.onTap,
    this.onLongPress,
    this.clip = false,
  });

  Color _defaultFill(Brightness b) {
    switch (role) {
      case SurfaceRole.cardSoft:
      case SurfaceRole.dialog:
        return AppColors.surfaceSoftFor(b);
      case SurfaceRole.banner:
        return AppColors.primaryFor(b);
      case SurfaceRole.media:
      case SurfaceRole.button:
        return Colors.transparent;
      case SurfaceRole.card:
      case SurfaceRole.chip:
      case SurfaceRole.input:
      case SurfaceRole.badge:
        return AppColors.surfaceFor(b);
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final spec = role.spec;
    final resolved = ShapeScope.styleOf(context, role, override: style);
    final side = spec.borderFor(brightness, color: borderColor);
    final shape = resolved.border(side: side);

    // Hard offset shadow (neobrutalist, 2026-11-28): brutal
    // surfaces get the kit's hard shadow — black on light,
    // a cream offset outline on dark (black is invisible on
    // black) — at the [shadow] size (3×3 normal, 5×5 hero).
    // Other styles keep the role's own shadows, resolved
    // per brightness. Pressed state drops the shadow (90ms
    // translate) — that animation is the pressing widget's job;
    // [NeoShadows.pressed] is the empty list it swaps to.
    final shadows = resolved == ShapeStyle.brutal
        ? (role.brutalShadow
              ? NeoShadows.hardFor(
                  brightness,
                  color: AppColors.shadowColorFor(brightness),
                  offset: shadow == AppShadowSize.large
                      ? NeoSpacing.shadowLarge
                      : NeoSpacing.shadowDefault,
                )
              : const <BoxShadow>[])
        : spec.shadowsFor(brightness);

    Widget content = Padding(padding: padding ?? spec.padding, child: child);
    if (spec.minHeight != null) {
      content = ConstrainedBox(
        constraints: BoxConstraints(minHeight: spec.minHeight!),
        child: content,
      );
    }

    Widget surface = Material(
      color: color ?? _defaultFill(brightness),
      shape: shape,
      clipBehavior: clip ? Clip.antiAlias : Clip.none,
      shadowColor: Colors.transparent,
      elevation: 0,
      child: (onTap != null || onLongPress != null)
          ? InkWell(
              onTap: onTap,
              onLongPress: onLongPress,
              customBorder: shape,
              child: content,
            )
          : content,
    );
    // The Material draws fill + border; the hard shadow is painted
    // by an outer transparent Container, because Material elevation
    // shadows are blurred and the kit forbids blur. The shadow
    // follows the resolved outline.
    if (shadows.isNotEmpty) {
      surface = Container(
        decoration: BoxDecoration(
          borderRadius: resolved.radius,
          boxShadow: shadows,
        ),
        child: surface,
      );
    }
    if (margin != null) {
      surface = Padding(padding: margin!, child: surface);
    }
    return surface;
  }
}
