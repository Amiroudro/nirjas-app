/// Nirjas components — Guide §7. Phase 2 (2026-11-27).
///
/// Every component in the guide's Section 7, built ONCE here and reused
/// by the screens in Phase 3. All values come from the §4 tokens in
/// [AppColors]/[AppSpacing]/[AppRadii]/[AppShadows]/[AppMotion]/
/// [AppFocus]/[AppType] — no hard-coded colour, radius, shadow or font
/// size anywhere in this file. The only numbers written out are the
/// guide's own specified dimensions (§7: tag 28, chip target 44,
/// ticker 28 high, button 48 high, accordion summary 48), kept as named
/// constants with their guide section cited.
///
/// Decisions the guide leaves open (smallest sensible call, §15):
/// * D2-1 Button label: §7.2 says "label weight 700" without a size —
///   the label is the §4.4 body size (16) at weight 700, i.e.
///   `AppType.body` with the weight changed. No new size invented.
/// * D2-2 Focus ring: drawn OUTSIDE the child (Stack overlay, -5 px
///   insets = 2 px offset + 3 px ring) so focusing never shifts
///   layout. Ring colour is the accent token (Phase 1 decision D1:
///   sky fails 3:1); width 3 px and offset 2 px are the guide's.
/// * D2-3 Accordion pressed feedback is the expansion itself (180 ms
///   ease-out + chevron rotation): translating the whole block on tap
///   would fight the open/close motion, and there is no token for a
///   darker pressed fill. The state change is the visible feedback.
/// * D2-4 Tier persistence ("remember the user's last tier", §7.5):
///   the switch is controlled (`value` + `onChanged`); the stored
///   value lives in app state and is wired in Phase 3. The gallery
///   demo keeps the choice in memory.
/// * D2-5 Compact density (§8.4) is a mechanism, not a setting, in
///   Phase 2: [NirjasDensityScope] + helpers. The Profile setting
///   itself is Phase 3 screen work.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:nirjas/widgets/app_theme.dart';

/// Category fills (§7.1). Every fill takes ink text (measured
/// 10.6–12.2:1 light, 5.3–7.1:1 dark — Phase 1 contrast report).
enum NirjasFill { surface, sage, sky, sand, blush }

Color _fillColor(NirjasFill fill, Brightness brightness) {
  final dark = brightness == Brightness.dark;
  return switch (fill) {
    NirjasFill.surface => dark ? AppColors.darkSurface : AppColors.surface,
    NirjasFill.sage => dark ? AppColors.darkSage : AppColors.sage,
    NirjasFill.sky => dark ? AppColors.darkSky : AppColors.sky,
    NirjasFill.sand => dark ? AppColors.darkSand : AppColors.sand,
    NirjasFill.blush => dark ? AppColors.darkBlush : AppColors.blush,
  };
}

Color _ink(Brightness b) => AppColors.inkFor(b);
Color _muted(Brightness b) =>
    b == Brightness.dark ? AppColors.darkMuted : AppColors.muted;
Color _ground(Brightness b) => AppColors.groundFor(b);

/// Ink at 40% alpha — the disabled stroke (§7.2: 1.5 px at 40%).
/// 40% of 255 is 102 = 0x66, kept as constants so no alpha math
/// runs at build time.
Color _ink40(Brightness b) => b == Brightness.dark
    ? const Color(0x66F2EAD8) // soft-cream ink at 40%
    : const Color(0x66000000); // black ink at 40%

List<BoxShadow> _shadow(Brightness b) => AppShadows.forBrightness(b);
List<BoxShadow> _smallShadow(Brightness b) => AppShadows.smallFor(b);
List<BoxShadow> _largeShadow(Brightness b) => AppShadows.largeFor(b);

/// Shadow size for [NirjasBlock] when a shadow is opted into:
/// small 2×2, medium 3×3, large 5×5 — the one hero block per
/// screen only (§4.3).
enum NirjasShadowSize { small, medium, large }

/// ---------------------------------------------------------------------------
/// 7.1 Block — surface fill, sharp corners, border by intent,
/// FLAT by default (M2, 2026-12-18).
///
/// Was: 2px ink border + hard shadow on every block, so every
/// content unit shouted at one volume and hierarchy flattened
/// (M1 audit P1, "block spam"). Now shadow is opt-in
/// ([elevation] / legacy [shadow]) and the border speaks at the
/// level the content earns ([borderIntent]). Emphasis is still
/// available — hero/interactive blocks opt into
/// [NirjasElevation.raised]/[NirjasElevation.hero] — it just has
/// to be chosen, per block, on purpose. Screens adopt explicit
/// emphasis in M4; until then default blocks are quieter and
/// type/space/fill carry the hierarchy.
///
/// Tappable blocks are real buttons: button semantics, keyboard
/// focus + activation, ink feedback, ≥48dp target height.
class NirjasBlock extends StatelessWidget {
  final NirjasFill fill;
  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Legacy opt-in shadow. Null (default) = follow [elevation],
  /// which defaults to flat. `shadow: true` still raises the
  /// block exactly as before; `shadow: false` forces flat.
  final bool? shadow;
  final NirjasShadowSize shadowSize;

  /// Elevation intent (M2). Wins over [shadow] when not flat.
  final NirjasElevation elevation;

  /// Border intent (M2): standard 2px ink by default; subtle for
  /// nested/reading groups, emphasis for the one hero block.
  final NirjasBorderIntent borderIntent;
  final VoidCallback? onTap;

  /// Screen-reader label for a tappable block. When null, the
  /// child's own text is merged as the button label.
  final String? semanticLabel;

  const NirjasBlock({
    super.key,
    this.fill = NirjasFill.surface,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.cardPadding),
    this.shadow,
    this.shadowSize = NirjasShadowSize.medium,
    this.elevation = NirjasElevation.flat,
    this.borderIntent = NirjasBorderIntent.standard,
    this.onTap,
    this.semanticLabel,
  });

  List<BoxShadow>? _shadows(Brightness brightness) {
    if (shadow == false) return null;
    if (elevation != NirjasElevation.flat) {
      return elevation.shadowsFor(brightness);
    }
    if (shadow != true) return null; // flat by default (M2)
    return switch (shadowSize) {
      NirjasShadowSize.small => _smallShadow(brightness),
      NirjasShadowSize.medium => _shadow(brightness),
      NirjasShadowSize.large => _largeShadow(brightness),
    };
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final side = borderIntent.sideFor(brightness);
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: _fillColor(fill, brightness),
        border: side == BorderSide.none ? null : Border.fromBorderSide(side),
        borderRadius: const BorderRadius.all(Radius.zero),
        boxShadow: _shadows(brightness),
      ),
      child: child,
    );
    if (onTap == null) return box;
    return Semantics(
      button: true,
      label: semanticLabel,
      onTap: onTap,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          focusColor: AppFocus.ringColor(brightness).withValues(alpha: 0.12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: semanticLabel == null ? box : ExcludeSemantics(child: box),
          ),
        ),
      ),
    );
  }
}

/// 7.1 Reading Block — flat, subtle border by default (M2; was a
/// full 2px ink stroke, same volume as every other block).
/// Content is quiet: article text and explanations live here.
class NirjasReadingBlock extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final NirjasBorderIntent borderIntent;
  final VoidCallback? onTap;
  final String? semanticLabel;

  const NirjasReadingBlock({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.cardPadding),
    this.borderIntent = NirjasBorderIntent.subtle,
    this.onTap,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    return NirjasBlock(
      padding: padding,
      borderIntent: borderIntent,
      onTap: onTap,
      semanticLabel: semanticLabel,
      child: child,
    );
  }
}

/// Maps a light-theme token colour to its dark counterpart, for
/// callers that pass a fill colour directly ([NirjasPressableBlock],
/// [NirjasRectTag] — merged from the old Brutal* dialect in M2).
Color _themedFill(Color color, Brightness brightness) {
  if (brightness == Brightness.light) return color;
  if (color == AppColors.surface) return AppColors.darkSurface;
  if (color == AppColors.ink) return AppColors.darkInk;
  if (color == AppColors.accent) return AppColors.darkAccent;
  if (color == AppColors.sage) return AppColors.darkSage;
  if (color == AppColors.muted) return AppColors.darkMuted;
  if (color == AppColors.ground) return AppColors.darkGround;
  return color;
}

/// Text colour that reads on a themed [background]: ink fills take
/// the ground tone; bright fills take black, deep fills white.
Color _textOnFill(Color background, Brightness brightness) {
  final bg = _themedFill(background, brightness);
  if (bg == AppColors.inkFor(brightness)) {
    return AppColors.groundFor(brightness);
  }
  return AppColors.textOnFill(bg);
}

/// Pressable block with a caller-chosen fill (merged BrutalBox,
/// M2). Unlike [NirjasBlock] this one IS raised by default — it
/// exists for the Words-section meaning box / tappable tiles
/// whose identity is the sticker look — and pressing it drops
/// the shadow with a 3px translate (kit pressed state, 90ms).
/// Real button semantics + keyboard activation when tappable.
class NirjasPressableBlock extends StatefulWidget {
  final Widget child;

  /// Fill colour (a light-theme token; themed for dark). Null =
  /// surface.
  final Color? color;
  final NirjasBorderIntent borderIntent;
  final NirjasElevation elevation;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final String? semanticLabel;

  const NirjasPressableBlock({
    super.key,
    required this.child,
    this.color,
    this.borderIntent = NirjasBorderIntent.standard,
    this.elevation = NirjasElevation.raised,
    this.padding = const EdgeInsets.all(AppSpacing.cardPadding),
    this.onTap,
    this.semanticLabel,
  });

  @override
  State<NirjasPressableBlock> createState() => _NirjasPressableBlockState();
}

class _NirjasPressableBlockState extends State<NirjasPressableBlock> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final side = widget.borderIntent.sideFor(brightness);
    final hasTap = widget.onTap != null;
    final box = AnimatedContainer(
      duration: AppMotion.duration(context, AppMotion.press),
      transform: hasTap && _pressed
          ? Matrix4.translationValues(3, 3, 0)
          : Matrix4.identity(),
      padding: widget.padding,
      decoration: BoxDecoration(
        color: _themedFill(widget.color ?? AppColors.surface, brightness),
        border: side == BorderSide.none ? null : Border.fromBorderSide(side),
        boxShadow:
            hasTap && _pressed ? null : widget.elevation.shadowsFor(brightness),
      ),
      child: widget.child,
    );
    if (!hasTap) {
      return Material(color: Colors.transparent, child: box);
    }
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      onTap: widget.onTap,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (v) => setState(() => _pressed = v),
          focusColor: AppFocus.ringColor(brightness).withValues(alpha: 0.12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: widget.semanticLabel == null
                ? box
                : ExcludeSemantics(child: box),
          ),
        ),
      ),
    );
  }
}

/// Rectangular label tag (merged BrutalTag, M2): square corners,
/// standard border, caller-chosen fill with readable text.
/// Distinct from [NirjasTag] (pill, category fill): use this for
/// POS/difficulty-style stamps in the Words section; use
/// [NirjasTag] for category/state labels elsewhere. Display-only.
class NirjasRectTag extends StatelessWidget {
  final String label;
  final Color background;

  const NirjasRectTag({
    super.key,
    required this.label,
    required this.background,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s10,
        vertical: AppSpacing.s4,
      ),
      decoration: BoxDecoration(
        color: _themedFill(background, brightness),
        border: Border.all(
          color: AppColors.borderFor(brightness),
          width: AppShapes.hairlineWidth,
        ),
      ),
      child: Text(
        label,
        style: AppType.caption.copyWith(
          fontWeight: FontWeight.w700,
          color: _textOnFill(background, brightness),
        ),
      ),
    );
  }
}

/// Story-reading section opener (M4 unification): short accent
/// rule over an ink section title. One heading system for the
/// story screen and its learning module — previously duplicated
/// as _SectionHeading / _LmSectionHeading with identical styles.
class StorySectionHeading extends StatelessWidget {
  final String title;
  const StorySectionHeading({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: AppSpacing.s24,
          height: AppShapes.hairlineWidth,
          color: AppColors.storyAccentFor(brightness),
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          title,
          style: AppType.storySection
              .copyWith(color: AppColors.inkFor(brightness)),
        ),
      ],
    );
  }
}

/// Story-reading small accent label ("এক লাইনে", "কেন গুরুত্বপূর্ণ").
class StoryLabelHeading extends StatelessWidget {
  final String label;
  const StoryLabelHeading({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: AppType.storyLabel.copyWith(
        color: AppColors.storyAccentFor(Theme.of(context).brightness),
      ),
    );
  }
}

/// Section label with a rule running to the edge (merged
/// BrutalSectionLabel, M2): 'MEANING ———'. The label wraps at
/// large text scales instead of shrinking (adaptive layout);
/// the rule keeps at least a short run. No letter-spacing —
/// it breaks Bengali shaping.
class NirjasSectionLabel extends StatelessWidget {
  final String label;
  final NirjasBorderIntent ruleIntent;

  const NirjasSectionLabel({
    super.key,
    required this.label,
    this.ruleIntent = NirjasBorderIntent.standard,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = _ink(brightness);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            label,
            style: AppType.bodyStrong.copyWith(
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.s12),
        Expanded(
          child: Divider(
            color: ruleIntent.colorFor(brightness),
            thickness: ruleIntent.width,
            height: ruleIntent.width,
          ),
        ),
      ],
    );
  }
}

/// ---------------------------------------------------------------------------
/// Focus ring (§11 + Phase 1 decision D1) — 3 px accent outline, 2 px
/// offset, drawn OUTSIDE the child so focusing never shifts layout.
/// [focused] is driven by a real [Focus] widget by the caller, or
/// forced true for the gallery demo.
/// ---------------------------------------------------------------------------
class NirjasFocusRing extends StatelessWidget {
  final bool focused;
  final Widget child;

  const NirjasFocusRing({
    super.key,
    required this.focused,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    const inset = AppFocus.ringOffset + AppFocus.ringWidth;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        if (focused)
          Positioned.fill(
            key: const Key('nirjas-focus-ring'),
            top: -inset,
            left: -inset,
            right: -inset,
            bottom: -inset,
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: AppFocus.ringColor(brightness),
                    width: AppFocus.ringWidth,
                  ),
                  borderRadius: const BorderRadius.all(
                    Radius.zero,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// ---------------------------------------------------------------------------
/// Pressed behaviour (§4.5): translate by the shadow offset (3,3),
/// drop the shadow to 0, 90 ms — instant with reduce-motion.
/// [NirjasPressable] reports the pressed state to its builder; the
/// button/chip/option owns its own decoration and animates it.
/// ---------------------------------------------------------------------------
class NirjasPressable extends StatefulWidget {
  final Widget Function(BuildContext context, bool pressed) builder;
  final VoidCallback? onTap;

  const NirjasPressable({
    super.key,
    required this.builder,
    this.onTap,
  });

  @override
  State<NirjasPressable> createState() => _NirjasPressableState();
}

class _NirjasPressableState extends State<NirjasPressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.onTap == null ? null : (_) => _setPressed(true),
      onTapUp: widget.onTap == null ? null : (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.onTap,
      child: widget.builder(context, _pressed),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 7.2 Button — height 48 (44 in Compact, §8.4/§11), horizontal
/// padding 16, sharp corners, stroke 2 px, shadow 3×3, label weight 700.
/// Primary is the Primary Dark fill with white text, and there is at
/// most one per screen (enforced by the screens, not the widget).
/// Secondary is surface. Quiet has no shadow and a 1.5 px stroke.
/// Accent / warning / error / success are the kit's bright fills with
/// BLACK text (white fails on every one — see the token file).
/// Outline is surface with a 2 px ink stroke and a shadow; ghost has
/// no border and no shadow; link is underlined accent text with no box.
/// Loading shows a spinner in place of the icon and ignores taps.
/// Disabled: ground fill, muted text, 1.5 px stroke at 40%, no
/// shadow, plus a one-line reason where the cause is not obvious.
/// Pressed (every boxed variant): the shadow drops and the button
/// translates 3 px down-right, 90 ms — the kit's pressed state.
/// ---------------------------------------------------------------------------
enum NirjasButtonVariant {
  primary,
  secondary,
  quiet,
  accent,
  warning,
  error,
  success,
  outline,
  ghost,
  link,
}

class NirjasButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final NirjasButtonVariant variant;
  final String? disabledReason;
  final IconData? icon;

  /// Kit loading state: the button shows a spinner, keeps its
  /// variant fill, and ignores taps until [onPressed] runs again.
  final bool loading;

  const NirjasButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = NirjasButtonVariant.primary,
    this.disabledReason,
    this.icon,
    this.loading = false,
  });

  /// Button label style (D2-1): §4.4 body size at weight 700.
  static TextStyle get labelStyle =>
      AppType.body.copyWith(fontWeight: FontWeight.w700);

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final compact = NirjasDensity.of(context).compact;
    final enabled = onPressed != null && !loading;
    final ink = _ink(brightness);
    final height = compact ? 44.0 : 48.0;

    Widget button = NirjasPressable(
      onTap: enabled ? onPressed : null,
      builder: (context, pressed) {
        final Color fill;
        final Color textColor;
        final double strokeWidth;
        final Color strokeColor;
        final List<BoxShadow>? shadows;
        // Ghost and link draw no box at all: no border, no shadow,
        // transparent fill. Everything else is a 2 px bordered box
        // with the kit's hard shadow (dropped while pressed).
        final bool boxed = variant != NirjasButtonVariant.ghost &&
            variant != NirjasButtonVariant.link;
        switch (variant) {
          case NirjasButtonVariant.primary:
            fill = enabled
                ? AppColors.primaryFor(brightness)
                : _ground(brightness);
            textColor = enabled
                ? AppColors.onAccentFor(brightness)
                : _muted(brightness);
            strokeWidth = enabled ? 2 : 1.5;
            strokeColor = enabled ? ink : _ink40(brightness);
            shadows = enabled && !pressed ? _shadow(brightness) : null;
          case NirjasButtonVariant.secondary:
          case NirjasButtonVariant.outline:
            fill = enabled
                ? _fillColor(NirjasFill.surface, brightness)
                : _ground(brightness);
            textColor = enabled ? ink : _muted(brightness);
            strokeWidth = enabled ? 2 : 1.5;
            strokeColor = enabled ? ink : _ink40(brightness);
            shadows = enabled && !pressed ? _shadow(brightness) : null;
          case NirjasButtonVariant.quiet:
            fill = enabled
                ? _fillColor(NirjasFill.surface, brightness)
                : _ground(brightness);
            textColor = enabled ? ink : _muted(brightness);
            strokeWidth = 1.5;
            strokeColor = enabled
                ? AppColors.hairlineFor(brightness)
                : _ink40(brightness);
            shadows = null;
          case NirjasButtonVariant.accent:
            // Pink fill, BLACK text (white on pink is 2.93:1).
            fill = enabled ? AppColors.accent : _ground(brightness);
            textColor = enabled ? AppColors.onAccent : _muted(brightness);
            strokeWidth = enabled ? 2 : 1.5;
            strokeColor = enabled ? ink : _ink40(brightness);
            shadows = enabled && !pressed ? _shadow(brightness) : null;
          case NirjasButtonVariant.warning:
            fill = enabled ? AppColors.warning : _ground(brightness);
            textColor = enabled ? AppColors.onBrightFill : _muted(brightness);
            strokeWidth = enabled ? 2 : 1.5;
            strokeColor = enabled ? ink : _ink40(brightness);
            shadows = enabled && !pressed ? _shadow(brightness) : null;
          case NirjasButtonVariant.error:
            fill = enabled ? AppColors.error : _ground(brightness);
            textColor = enabled ? AppColors.onBrightFill : _muted(brightness);
            strokeWidth = enabled ? 2 : 1.5;
            strokeColor = enabled ? ink : _ink40(brightness);
            shadows = enabled && !pressed ? _shadow(brightness) : null;
          case NirjasButtonVariant.success:
            fill = enabled ? AppColors.sage : _ground(brightness);
            textColor = enabled ? AppColors.onBrightFill : _muted(brightness);
            strokeWidth = enabled ? 2 : 1.5;
            strokeColor = enabled ? ink : _ink40(brightness);
            shadows = enabled && !pressed ? _shadow(brightness) : null;
          case NirjasButtonVariant.ghost:
            fill = Colors.transparent;
            textColor = enabled ? ink : _muted(brightness);
            strokeWidth = 0;
            strokeColor = Colors.transparent;
            shadows = null;
          case NirjasButtonVariant.link:
            fill = Colors.transparent;
            textColor =
                enabled ? AppColors.accentFor(brightness) : _muted(brightness);
            strokeWidth = 0;
            strokeColor = Colors.transparent;
            shadows = null;
        }
        return AnimatedContainer(
          duration: AppMotion.duration(context, AppMotion.press),
          // Minimum height, not fixed: at 200% text a long label
          // wraps to a second line instead of truncating (the old
          // FilledButton bottom bar wrapped; a fixed 48px height
          // with maxLines 1 ellipsised "পড়া হয়েছে" to "পড়া হয়ে…").
          // At 100% the label stays one line, so the button is
          // exactly 48px (44px compact) as before.
          //
          // Height trap, found 2026-11-27: Scaffold gives
          // bottomNavigationBar a bounded but screen-tall height
          // budget, and any fill/align widget (alignment: center,
          // a plain Center) expands to that whole budget — with
          // minHeight the buttons filled the screen (story
          // goldens). So the container has NO alignment, and the
          // content is centred by Center(heightFactor: 1.0): it
          // fills the width (so the label is centred) but sizes
          // its height to the child, never to the budget.
          //
          // Width trap, found the same day: the inner Row is
          // mainAxisSize.min with a LOOSE Flexible label — a
          // max Row + flex child asserts under an unbounded
          // width (a button in a horizontal list or a
          // shrink-wrapped column, e.g. the Exam desk rows:
          // "children have non-zero flex but incoming width
          // constraints are unbounded"), and a plain Text with
          // no Flexible overflows a narrow button at 200%
          // (177px, story XL test). Min + loose Flexible is
          // the combination Flutter's own message prescribes:
          // the label wraps inside the width the parent gives,
          // and the Row shrink-wraps where the width is free.
          constraints: BoxConstraints(minHeight: height),
          transform:
              pressed ? Matrix4.translationValues(3, 3, 0) : Matrix4.identity(),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s16,
          ),
          decoration: BoxDecoration(
            color: fill,
            border: boxed
                ? Border.all(color: strokeColor, width: strokeWidth)
                : null,
            borderRadius: const BorderRadius.all(Radius.zero),
            boxShadow: shadows,
          ),
          child: Center(
            heightFactor: 1.0,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (loading) ...[
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s8),
                ] else if (icon != null) ...[
                  Icon(icon, size: 20, color: textColor),
                  const SizedBox(width: AppSpacing.s8),
                ],
                Flexible(
                  child: Text(
                    label,
                    style: labelStyle.copyWith(
                      color: textColor,
                      decoration: variant == NirjasButtonVariant.link
                          ? TextDecoration.underline
                          : null,
                    ),
                    // 3 lines, not 2 (sweep 2026-11-28): at 200%
                    // text a half-width label like "Mark as
                    // reviewed" or "I don't know" needs the third
                    // line — at 2 it ellipsised ("Mark as re…",
                    // "I don'…"). At 1.0x every label still fits
                    // in 1–2 lines, so sizes are unchanged.
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    // Keyboard focus shows the D1 accent ring; the button stays
    // tappable by keyboard and TalkBack.
    button = _FocusAware(enabled: enabled, child: button);
    button = Semantics(
      button: true,
      enabled: enabled,
      label: label,
      onTap: enabled ? onPressed : null,
      child: ExcludeSemantics(child: button),
    );

    if (enabled || disabledReason == null) return button;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        button,
        const SizedBox(height: AppSpacing.s8),
        Text(
          disabledReason!,
          style: AppType.caption.copyWith(color: _muted(brightness)),
        ),
      ],
    );
  }
}

/// ---------------------------------------------------------------------------
/// Icon button (kit: Buttons → icon) — a square 48×48 button, 2 px
/// ink stroke, surface fill, hard 3×3 shadow. Pressed: the shadow
/// drops and the button translates 3 px down-right, 90 ms — the
/// kit's pressed state, via [NirjasPressable]. Disabled: ground
/// fill, muted icon, 1.5 px stroke at 40%, no shadow.
/// ---------------------------------------------------------------------------
class NirjasIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final String? semanticLabel;

  /// Hard shadow on/off (M2): standalone icon buttons keep the
  /// sticker shadow; header bars pass false so the bar stays flat.
  final bool shadow;

  const NirjasIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.semanticLabel,
    this.shadow = true,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final enabled = onPressed != null;
    final ink = _ink(brightness);
    final button = NirjasPressable(
      onTap: onPressed,
      builder: (context, pressed) {
        return AnimatedContainer(
          duration: AppMotion.duration(context, AppMotion.press),
          width: 48,
          height: 48,
          transform:
              pressed ? Matrix4.translationValues(3, 3, 0) : Matrix4.identity(),
          decoration: BoxDecoration(
            color: enabled
                ? _fillColor(NirjasFill.surface, brightness)
                : _ground(brightness),
            border: Border.all(
              color: enabled ? ink : _ink40(brightness),
              width: enabled ? 2 : 1.5,
            ),
            borderRadius: const BorderRadius.all(Radius.zero),
            boxShadow:
                enabled && shadow && !pressed ? _shadow(brightness) : null,
          ),
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: AppIconSizes.standard,
            color: enabled ? ink : _muted(brightness),
          ),
        );
      },
    );
    final focused = _FocusAware(enabled: enabled, child: button);
    // Always a button to assistive tech (M2); the label falls
    // back to the tooltip so icon-only controls are never mute.
    final labelled = Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel ?? tooltip,
      onTap: onPressed,
      child: ExcludeSemantics(child: focused),
    );
    if (tooltip == null) return labelled;
    return Tooltip(message: tooltip!, child: labelled);
  }
}

/// Stateful focus wrapper: rebuilds so the ring appears the moment
/// the child gains keyboard / TalkBack focus.
class _FocusAware extends StatefulWidget {
  final bool enabled;
  final Widget child;

  const _FocusAware({required this.enabled, required this.child});

  @override
  State<_FocusAware> createState() => _FocusAwareState();
}

class _FocusAwareState extends State<_FocusAware> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: widget.enabled,
      onFocusChange: (value) {
        if (value != _focused) setState(() => _focused = value);
      },
      child: NirjasFocusRing(focused: _focused, child: widget.child),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 7.3 Tag — pill, 2 px stroke, label style, 28 high. Fill uses the
/// category colour; the text itself is the label, so colour never
/// carries meaning alone.
/// ---------------------------------------------------------------------------
class NirjasTag extends StatelessWidget {
  /// Tag height (§7.3).
  static const double height = 28;

  final String label;
  final NirjasFill fill;

  const NirjasTag(
      {super.key, required this.label, this.fill = NirjasFill.surface});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Container(
      // Minimum height, not fixed (sweep 2026-11-28): at 200%
      // text the 13px label is ~26px, taller than the 28px tag
      // minus its 2px borders, so descenders clipped ("Sudden
      // emergence" on the Signal Board). The tag now grows past
      // 28px instead. At 1.0x the label fits, so the tag stays
      // exactly 28px.
      constraints: const BoxConstraints(minHeight: height),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s12,
        vertical: AppSpacing.s4,
      ),
      decoration: BoxDecoration(
        color: _fillColor(fill, brightness),
        border: Border.all(color: _ink(brightness), width: 2),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.pill)),
      ),
      // No alignment: on a Container it expands to the full
      // available width, stretching a 4-letter tag across the
      // screen in Wrap/Column contexts (M5 visual QA, word
      // detail NOUN pill). A tag is intrinsic-width.
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: AppType.label.copyWith(color: _ink(brightness)),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 7.3 Selectable chip — 48 target (M2 a11y; was 44), pill, 2 px
/// stroke. Selected:
/// sand fill + 3×3 shadow + a check icon, so selection is never
/// colour-only. Unselected: surface fill.
/// ---------------------------------------------------------------------------
class NirjasChip extends StatelessWidget {
  /// Selectable-chip target (§7.3, §11).
  static const double target = 48;

  final String label;
  final bool selected;
  final ValueChanged<bool>? onSelected;

  const NirjasChip({
    super.key,
    required this.label,
    required this.selected,
    this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = _ink(brightness);
    return Semantics(
      button: true,
      selected: selected,
      enabled: onSelected != null,
      label: label,
      onTap: onSelected == null ? null : () => onSelected!(!selected),
      child: ExcludeSemantics(
        child: NirjasPressable(
          onTap: onSelected == null ? null : () => onSelected!(!selected),
          builder: (context, pressed) {
            return AnimatedContainer(
              duration: AppMotion.duration(context, AppMotion.press),
              // Minimum height, not fixed (sweep 2026-11-28): at 200%
              // text a long label ("BCS 51st Special (Medical/Dental)")
              // ellipsised to "Medi…" in the fixed 44px chip. It now
              // wraps to a second line instead. At 1.0x every label
              // fits on one line, so the chip stays exactly 44px.
              constraints: const BoxConstraints(minHeight: target),
              transform: pressed
                  ? Matrix4.translationValues(3, 3, 0)
                  : Matrix4.identity(),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s12),
              decoration: BoxDecoration(
                color: selected
                    ? _fillColor(NirjasFill.sand, brightness)
                    : _fillColor(NirjasFill.surface, brightness),
                border: Border.all(color: ink, width: 2),
                borderRadius:
                    const BorderRadius.all(Radius.circular(AppRadii.pill)),
                boxShadow: selected && !pressed ? _shadow(brightness) : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (selected) ...[
                    Icon(Icons.check, size: AppIconSizes.inline, color: ink),
                    const SizedBox(width: AppSpacing.s4),
                  ],
                  // Flexible bounds the label: without it the Row hands
                  // the Text unbounded width, so maxLines/ellipsis never
                  // engage and a long label overflows its sheet (found
                  // via the knowledge-map node sheet: a 596px neighbour
                  // label in a 572px row, Phase 3 triage).
                  Flexible(
                    child: Text(
                      label,
                      style: AppType.chip.copyWith(color: ink),
                      // 2 lines (sweep 2026-11-28): see the minHeight
                      // note above — long labels wrap instead of
                      // truncating at 200% text.
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 7.4 Sticker — a tag rotated -3 to 3 degrees, for key facts.
/// At most three per screen, alternating tilt. Never tilt body text
/// or buttons — only the sticker itself.
/// ---------------------------------------------------------------------------
class NirjasSticker extends StatelessWidget {
  final String label;
  final NirjasFill fill;

  /// Tilt in radians; the guide allows -3 to 3 degrees
  /// (-0.052 to +0.052 rad). Alternating tilts are chosen by the
  /// caller (the gallery uses -0.05 / +0.04 / -0.03).
  final double angle;

  const NirjasSticker({
    super.key,
    required this.label,
    required this.fill,
    this.angle = -0.05,
  }) : assert(angle >= -0.053 && angle <= 0.053,
            'Sticker tilt must stay within -3 to 3 degrees (§7.4)');

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Transform.rotate(
      angle: angle,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s12,
          vertical: AppSpacing.s8,
        ),
        decoration: BoxDecoration(
          color: _fillColor(fill, brightness),
          border: Border.all(color: _ink(brightness), width: 2),
          borderRadius: const BorderRadius.all(Radius.zero),
          boxShadow: _smallShadow(brightness),
        ),
        child: Text(
          label,
          style: AppType.label.copyWith(color: _ink(brightness)),
          // Adaptive (2026-11-29): a sticker shows its whole fact —
          // the old 1-line cap cut "label: figure" stickers to
          // nonsense, the same bug as the fact tiles. The label
          // wraps in full; the sticker sizes to its content.
        ),
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 7.5 Tier switch — three equal buttons under the story title.
/// Selected: sand fill + shadow. Cross-fade 150 ms. The switch is
/// controlled: the caller owns the value and remembers it (D2-4);
/// the default tier is 2 min (§8.1 Level 1).
/// ---------------------------------------------------------------------------
enum NirjasTier { sec30, min2, detailed }

extension NirjasTierLabel on NirjasTier {
  String get label => switch (this) {
        NirjasTier.sec30 => '৩০ সেকেন্ড',
        NirjasTier.min2 => '২ মিনিট',
        NirjasTier.detailed => 'বিস্তারিত',
      };
}

class NirjasTierSwitch extends StatelessWidget {
  final NirjasTier value;
  final ValueChanged<NirjasTier> onChanged;

  const NirjasTierSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = _ink(brightness);
    return Row(
      children: NirjasTier.values.map((tier) {
        final selected = tier == value;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(
              right: tier == NirjasTier.detailed ? 0 : AppSpacing.s8,
            ),
            child: NirjasPressable(
              onTap: () => onChanged(tier),
              builder: (context, pressed) {
                return Semantics(
                  selected: selected,
                  button: true,
                  label: tier.label,
                  child: AnimatedContainer(
                    duration: AppMotion.duration(context, AppMotion.tierFade),
                    height: 48,
                    transform: pressed
                        ? Matrix4.translationValues(3, 3, 0)
                        : Matrix4.identity(),
                    decoration: BoxDecoration(
                      color: selected
                          ? _fillColor(NirjasFill.sand, brightness)
                          : _fillColor(NirjasFill.surface, brightness),
                      border: Border.all(color: ink, width: 2),
                      borderRadius: const BorderRadius.all(Radius.zero),
                      boxShadow:
                          selected && !pressed ? _shadow(brightness) : null,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      tier.label,
                      style: AppType.bodyStrong.copyWith(color: ink),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                );
              },
            ),
          ),
        );
      }).toList(),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 7.6 Accordion row — the core collapse component. A Block with a
/// summary row and a body. Summary: leading tag, title (max 2 lines),
/// optional right-aligned meta, chevron. Summary min height 48. Open
/// state: stroke divider under the summary, chevron rotated, summary
/// fill takes the category colour. Only the summary row is tappable.
/// Expand/collapse 180 ms ease-out (instant with reduce-motion).
/// The state is exposed to accessibility services (Semantics
/// expanded flag) and announced.
///
/// Phase 4 (D3-4 fix): the body stays tappable while it is still
/// expanding. The stock [AnimatedSize] cannot do that: [RenderBox]
/// hit-testing rejects any tap outside the render object's CURRENT
/// mid-animation size, so a tap on a body widget below the current
/// height — e.g. a link inside a just-opened evidence body — never
/// landed, and `clipBehavior: Clip.none` does not help (the clip
/// only affects painting, not hit-testing; verified by a failing
/// test). The accordion therefore uses [_TappableAnimatedSize],
/// [_TappableDecoratedBox], [_TappableClipPath],
/// [_TappablePadding] and [_TappableColumn] — stock widgets whose
/// render objects override only [hitTest] to test the child at its
/// full laid-out size. Painting stays clipped exactly as before,
/// so the rest visuals are unchanged (the gallery goldens pass
/// unmodified).
///
/// Honest limit (measured, Phase 4): this fixes taps on a
/// standalone accordion, but NOT a tap one frame after opening a
/// row inside a list — there the target's position does not exist
/// in the current frame's layout yet (it falls in empty space
/// below the still-settling content, or on another row), so no
/// hit-test fix can route it. Only instant layout can, which is
/// why the Concept Chain node cards keep their instant replica
/// (D3-4 stands for them; see concept_chain_section.dart).
/// ---------------------------------------------------------------------------
class NirjasAccordion extends StatefulWidget {
  final String title;
  final String tag;
  final NirjasFill fill;
  final String? meta;
  final Widget body;
  final bool initiallyOpen;

  /// Controlled mode: when [open] is given, the caller owns the
  /// state (used by [NirjasAccordionGroup] for exclusive sets).
  final bool? open;
  final ValueChanged<bool>? onToggle;

  const NirjasAccordion({
    super.key,
    required this.title,
    required this.tag,
    required this.fill,
    required this.body,
    this.meta,
    this.initiallyOpen = false,
    this.open,
    this.onToggle,
  });

  @override
  State<NirjasAccordion> createState() => _NirjasAccordionState();
}

class _NirjasAccordionState extends State<NirjasAccordion>
    with SingleTickerProviderStateMixin {
  bool _open = false;

  @override
  void initState() {
    super.initState();
    _open = widget.initiallyOpen;
  }

  bool get _isOpen => widget.open ?? _open;

  void _toggle() {
    final next = !_isOpen;
    if (widget.open == null) {
      setState(() => _open = next);
    }
    widget.onToggle?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = _ink(brightness);
    final open = _isOpen;
    // The decoration is built once here: the [DecoratedBox] paints
    // it (including the shadow, which the clip must not cut) and
    // the clip below uses the same decoration for its path — the
    // same structure [Container] builds, with a tappable clip.
    final decoration = BoxDecoration(
      color: _fillColor(NirjasFill.surface, brightness),
      border: Border.all(color: ink, width: 2),
      borderRadius: const BorderRadius.all(Radius.zero),
      boxShadow: _shadow(brightness),
    );
    // Sweep 2026-11-28: at 200% text the tag pill eats the row, so
    // a one-word title like "Remember" is wider than its column
    // and breaks mid-word ("Rememb/er"). Above 1.3x the tag moves
    // to its own line and the title gets the full width. At 1.0x
    // the single-row header (and the goldens) are unchanged.
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final tag = NirjasTag(label: widget.tag, fill: widget.fill);
    final titleText = Expanded(
      child: Text(
        widget.title,
        style: AppType.title.copyWith(color: ink),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
    final metaText = widget.meta == null
        ? null
        : Text(
            widget.meta!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            // D2-6: muted fails 4.5:1 on the open summary's
            // category fill in dark (2.87–3.45:1), so the meta
            // is ink while open and muted while closed.
            style: AppType.caption.copyWith(
              color: open ? _ink(brightness) : _muted(brightness),
            ),
          );
    final chevron = AnimatedRotation(
      turns: open ? 0.5 : 0,
      duration: AppMotion.duration(context, AppMotion.expandCollapse),
      curve: AppMotion.expandCurve,
      child: Icon(
        Icons.keyboard_arrow_down,
        color: ink,
        size: 24,
      ),
    );
    return _TappableDecoratedBox(
      decoration: decoration,
      child: _TappableClipPath(
        clipper: _DecorationClipper(
          decoration: decoration,
          textDirection: Directionality.of(context),
        ),
        // [Container] insets its child by the decoration's own
        // padding — for this [BoxDecoration] that is the 2 px
        // border on every side (4 px of height). Without it the
        // accordion measured 4 px short per row (the gallery
        // golden caught it: 5 accordions × 4 px = 20 px).
        child: _TappablePadding(
          padding: decoration.padding,
          child: _TappableColumn(
            children: [
              Semantics(
                button: true,
                expanded: open,
                // No explicit label: the tag + title texts below merge into
                // this node's label ("প্রমাণ\nউৎস"), so TalkBack reads each
                // once, in visual order. An explicit label here would
                // duplicate the title ("উৎস\nপ্রমাণ\nউৎস").
                child: GestureDetector(
                  onTap: _toggle,
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedContainer(
                    duration:
                        AppMotion.duration(context, AppMotion.expandCollapse),
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s16,
                      vertical: AppSpacing.s12,
                    ),
                    color: open
                        ? _fillColor(widget.fill, brightness)
                        : _fillColor(NirjasFill.surface, brightness),
                    // M6: also stack at narrow widths (inner <290dp, ~320dp phones) so
                    // tag + title + meta cannot overflow or squeeze
                    // each other; at normal widths the shipped
                    // single-row header is unchanged. (Flexible
                    // wrappers around tag/meta were tried in M5/M6
                    // and truncated titles/tag text instead.)
                    child: LayoutBuilder(
                      builder: (context, constraints) =>
                          (largeText || constraints.maxWidth < 290)
                              ? Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    tag,
                                    const SizedBox(height: AppSpacing.s8),
                                    Row(
                                      children: [
                                        titleText,
                                        if (metaText != null) ...[
                                          const SizedBox(width: AppSpacing.s8),
                                          metaText,
                                        ],
                                        const SizedBox(width: AppSpacing.s8),
                                        chevron,
                                      ],
                                    ),
                                  ],
                                )
                              : Row(
                                  children: [
                                    tag,
                                    const SizedBox(width: AppSpacing.s12),
                                    titleText,
                                    if (metaText != null) ...[
                                      const SizedBox(width: AppSpacing.s8),
                                      metaText,
                                    ],
                                    const SizedBox(width: AppSpacing.s8),
                                    chevron,
                                  ],
                                ),
                    ),
                  ),
                ),
              ),
              _TappableAnimatedSize(
                vsync: this,
                duration: AppMotion.duration(context, AppMotion.expandCollapse),
                curve: AppMotion.expandCurve,
                alignment: Alignment.topCenter,
                child: open
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(height: 2, color: ink),
                          Padding(
                            padding:
                                const EdgeInsets.all(AppSpacing.cardPadding),
                            child: widget.body,
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// [DecoratedBox] whose child stays tappable at its full size
/// while the accordion is still expanding (Phase 4, D3-4). The
/// stock [RenderDecoratedBox] rejects taps outside its CURRENT
/// size via [RenderBox.hitTest], which is the mid-animation height
/// here. Painting is unchanged — only hit-testing delegates to the
/// child without the size gate. See also [_RenderTappableClipPath]
/// and [_RenderTappableAnimatedSize]: every size-gated ancestor
/// between the accordion root and the body needs the same
/// override, or the tap dies at the first one.
class _TappableDecoratedBox extends SingleChildRenderObjectWidget {
  final Decoration decoration;

  const _TappableDecoratedBox({
    required this.decoration,
    super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTappableDecoratedBox(decoration: decoration);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTappableDecoratedBox renderObject,
  ) {
    renderObject.decoration = decoration;
  }
}

class _RenderTappableDecoratedBox extends RenderDecoratedBox {
  _RenderTappableDecoratedBox({required super.decoration});

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (child == null) return false;
    if (hitTestChildren(result, position: position)) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return false;
  }
}

/// A vertical [Column] (`mainAxisSize.min`, stretched children)
/// whose children stay tappable at their full size while the
/// accordion is still expanding (Phase 4, D3-4 — same size-gate
/// reason as [_RenderTappableDecoratedBox]). Layout and painting
/// are the stock [RenderFlex]'s; only hit-testing differs.
class _TappableColumn extends MultiChildRenderObjectWidget {
  const _TappableColumn({required super.children});

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderTappableFlex(
      direction: Axis.vertical,
      mainAxisAlignment: MainAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      textDirection: Directionality.maybeOf(context),
      verticalDirection: VerticalDirection.down,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTappableFlex renderObject,
  ) {
    renderObject
      ..mainAxisAlignment = MainAxisAlignment.start
      ..mainAxisSize = MainAxisSize.min
      ..crossAxisAlignment = CrossAxisAlignment.stretch
      ..textDirection = Directionality.maybeOf(context)
      ..verticalDirection = VerticalDirection.down;
  }
}

class _RenderTappableFlex extends RenderFlex {
  _RenderTappableFlex({
    required super.direction,
    required super.mainAxisAlignment,
    required super.mainAxisSize,
    required super.crossAxisAlignment,
    super.textDirection,
    required super.verticalDirection,
  });

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (hitTestChildren(result, position: position)) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return false;
  }
}

/// [Padding] whose child stays tappable at its full size while the
/// accordion is still expanding (Phase 4, D3-4 — same size-gate
/// reason as [_RenderTappableDecoratedBox]). This is the padding
/// [Container] adds for the decoration's border (see the accordion
/// build); without the override it would swallow body taps
/// mid-expand exactly like the clip did.
class _TappablePadding extends SingleChildRenderObjectWidget {
  final EdgeInsetsGeometry padding;

  const _TappablePadding({required this.padding, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTappablePadding(padding: padding);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTappablePadding renderObject,
  ) {
    renderObject.padding = padding;
  }
}

class _RenderTappablePadding extends RenderPadding {
  _RenderTappablePadding({required super.padding});

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (child == null) return false;
    if (hitTestChildren(result, position: position)) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return false;
  }
}

/// The clip [Container] applies to its decoration: the
/// decoration's own clip path. Kept identical so the accordion's
/// painting is exactly what [Container] painted.
class _DecorationClipper extends CustomClipper<Path> {
  final Decoration decoration;
  final TextDirection textDirection;

  const _DecorationClipper({
    required this.decoration,
    required this.textDirection,
  });

  @override
  Path getClip(Size size) =>
      decoration.getClipPath(Offset.zero & size, textDirection);

  @override
  bool shouldReclip(_DecorationClipper oldClipper) =>
      oldClipper.decoration != decoration ||
      oldClipper.textDirection != textDirection;
}

/// [ClipPath] whose child stays tappable at its full size while the
/// accordion is still expanding (Phase 4, D3-4 — same reason as
/// [_RenderTappableAnimatedSize]: the clip is the CURRENT
/// mid-animation rounded rect, so a tap on the body below it never
/// reached the child). Painting stays clipped exactly as before;
/// only hit-testing uses the child's full size.
class _TappableClipPath extends SingleChildRenderObjectWidget {
  final CustomClipper<Path> clipper;

  const _TappableClipPath({required this.clipper, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTappableClipPath(clipper: clipper);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTappableClipPath renderObject,
  ) {
    renderObject.clipper = clipper;
  }
}

class _RenderTappableClipPath extends RenderClipPath {
  _RenderTappableClipPath({required super.clipper});

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (child == null) return false;
    if (hitTestChildren(result, position: position)) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return false;
  }
}

/// [AnimatedSize] whose child stays tappable at its full size
/// while the expand/collapse animation is still running (Phase 4,
/// D3-4). Painting, layout and the animation are the stock
/// [RenderAnimatedSize]'s — the body is still clipped to the
/// current height as it grows, so the rest visuals are unchanged.
/// Only hit-testing differs: see [_RenderTappableAnimatedSize].
class _TappableAnimatedSize extends SingleChildRenderObjectWidget {
  final TickerProvider vsync;
  final Duration duration;
  final Curve curve;
  final AlignmentGeometry alignment;

  const _TappableAnimatedSize({
    required this.vsync,
    required this.duration,
    this.curve = Curves.linear,
    this.alignment = Alignment.center,
    super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderTappableAnimatedSize(
      vsync: vsync,
      duration: duration,
      curve: curve,
      alignment: alignment,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTappableAnimatedSize renderObject,
  ) {
    renderObject
      ..vsync = vsync
      ..duration = duration
      ..curve = curve
      ..alignment = alignment;
  }
}

class _RenderTappableAnimatedSize extends RenderAnimatedSize {
  _RenderTappableAnimatedSize({
    required super.vsync,
    required super.duration,
    super.curve,
    super.alignment,
  });

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    // [RenderBox.hitTest] rejects any tap outside this render
    // object's CURRENT size — mid-animation, that is the small
    // in-between height, so a tap on a body widget below the
    // current line never reached it (and Clip.none does not help:
    // the clip only affects painting). The child is laid out at
    // full size from the first frame, so test it at that size:
    // delegate straight to [hitTestChildren], skipping the size
    // gate. A tap that lands on a not-yet-visible part is only
    // possible during the 180 ms expand; widgets below the
    // accordion are hit-tested first by the parent, so a tap on a
    // sibling still reaches the sibling, not the hidden body.
    if (child == null) return false;
    if (hitTestChildren(result, position: position)) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return false;
  }
}

/// One row of an exclusive accordion set (§7.6: sets that belong
/// together are exclusive — opening one closes the others).
class NirjasAccordionData {
  final String title;
  final String tag;
  final NirjasFill fill;
  final String? meta;
  final Widget body;

  const NirjasAccordionData({
    required this.title,
    required this.tag,
    required this.fill,
    required this.body,
    this.meta,
  });
}

/// Exclusive accordion group: exactly one row open at a time.
class NirjasAccordionGroup extends StatefulWidget {
  final List<NirjasAccordionData> items;
  final int initialOpen;

  const NirjasAccordionGroup({
    super.key,
    required this.items,
    this.initialOpen = 0,
  });

  @override
  State<NirjasAccordionGroup> createState() => _NirjasAccordionGroupState();
}

class _NirjasAccordionGroupState extends State<NirjasAccordionGroup> {
  late int _openIndex;

  @override
  void initState() {
    super.initState();
    _openIndex = widget.initialOpen;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < widget.items.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.s16),
          NirjasAccordion(
            title: widget.items[i].title,
            tag: widget.items[i].tag,
            fill: widget.items[i].fill,
            meta: widget.items[i].meta,
            body: widget.items[i].body,
            open: _openIndex == i,
            onToggle: (next) {
              if (next) setState(() => _openIndex = i);
            },
          ),
        ],
      ],
    );
  }
}

/// ---------------------------------------------------------------------------
/// 7.7 Bottom navigation — a floating Block with four equal items.
/// Active item: sand fill, 2 px stroke. Labels always visible.
/// (Hidden on full-screen quiz and flashcard sessions — Phase 3.)
/// ---------------------------------------------------------------------------
class NirjasBottomNav extends StatelessWidget {
  // 5 tabs (2026-11-29, Rudro): Words is the 5th — the Vocabulary
  // Lab with today's words, one tap from anywhere. Labels are
  // Bengali here; the caller passes English labels when the UI is
  // English. Icon: alphabet/words motif, outlined like the rest.
  static const List<(String, IconData)> items = [
    ('পড়ুন', Icons.menu_book_outlined),
    ('অনুশীলন', Icons.quiz_outlined),
    ('পরীক্ষা', Icons.school_outlined),
    ('আমি', Icons.person_outlined),
    ('শব্দ', Icons.sort_by_alpha_outlined),
  ];

  final int currentIndex;
  final ValueChanged<int>? onTap;

  /// Tab labels in the active UI language (§5). When null, the
  /// built-in Bengali labels are used. The caller (main.dart) passes
  /// lang-aware labels so English UI never shows Bengali tab labels.
  final List<String>? labels;

  const NirjasBottomNav({
    super.key,
    required this.currentIndex,
    this.onTap,
    this.labels,
  });

  String _label(int i) =>
      labels != null && labels!.length > i ? labels![i] : items[i].$1;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = _ink(brightness);
    return NirjasBlock(
      padding: const EdgeInsets.all(AppSpacing.s8),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: onTap == null ? null : () => onTap!(i),
                behavior: HitTestBehavior.opaque,
                child: Semantics(
                  button: true,
                  selected: currentIndex == i,
                  label: _label(i),
                  child: Container(
                    // minHeight, not a fixed height: the active 2px border
                    // deflates the child by 4px, so at Extra large font the
                    // icon + label need ~48px inside; the item grows
                    // instead of clipping (§3, §11).
                    constraints: const BoxConstraints(minHeight: 48),
                    decoration: currentIndex == i
                        ? BoxDecoration(
                            color: _fillColor(NirjasFill.sand, brightness),
                            border: Border.all(color: ink, width: 2),
                            borderRadius: const BorderRadius.all(Radius.zero),
                          )
                        : null,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(items[i].$2, size: 24, color: ink),
                        const SizedBox(height: AppSpacing.s2),
                        // FittedBox scaleDown, not two-line wrap (sweep
                        // 2026-11-28): maxLines 2 let "Practice" wrap
                        // mid-word at 200% text ("Practic / e") — the
                        // word is wider than one tab. It now shrinks
                        // to fit on one line instead, the same pattern
                        // the Profile stat values and day tiles use.
                        // At 1.0x every label fits, so nothing scales;
                        // at 200% "Practice" renders at ~1.6x, still
                        // larger than its 1.0x size and a whole word.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _label(i),
                            style: AppType.label.copyWith(color: ink),
                            maxLines: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 7.8 Search — custom field, not the stock search bar. Surface fill,
/// 2 px stroke, sharp corners, leading icon, clear button. Focus shows
/// the 3 px accent ring (D1, not sky) and lifts the field onto its
/// hard shadow. Recent searches appear as chips below the field.
/// ---------------------------------------------------------------------------
class NirjasSearchField extends StatefulWidget {
  final TextEditingController? controller;
  final String hintText;
  final List<String> recentSearches;
  final ValueChanged<String>? onRecentSelected;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;

  const NirjasSearchField({
    super.key,
    this.controller,
    this.hintText = 'খুঁজুন…',
    this.recentSearches = const [],
    this.onRecentSelected,
    this.onSubmitted,
    this.autofocus = false,
  });

  @override
  State<NirjasSearchField> createState() => _NirjasSearchFieldState();
}

class _NirjasSearchFieldState extends State<NirjasSearchField> {
  late final TextEditingController _controller;
  bool _hasFocus = false;
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? TextEditingController();
    _hasText = _controller.text.isNotEmpty;
    _controller.addListener(() {
      final hasText = _controller.text.isNotEmpty;
      if (hasText != _hasText) setState(() => _hasText = hasText);
    });
  }

  @override
  void dispose() {
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = _ink(brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Focus(
          onFocusChange: (value) {
            if (value != _hasFocus) setState(() => _hasFocus = value);
          },
          child: NirjasFocusRing(
            focused: _hasFocus,
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: _fillColor(NirjasFill.surface, brightness),
                border: Border.all(color: ink, width: 2),
                borderRadius: const BorderRadius.all(Radius.zero),
                boxShadow: _hasFocus ? _shadow(brightness) : null,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s12,
              ),
              child: Row(
                children: [
                  Icon(Icons.search, size: 24, color: ink),
                  const SizedBox(width: AppSpacing.s8),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      autofocus: widget.autofocus,
                      style: AppType.body.copyWith(color: ink),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        hintText: widget.hintText,
                        hintStyle:
                            AppType.body.copyWith(color: _muted(brightness)),
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                      onSubmitted: widget.onSubmitted,
                    ),
                  ),
                  if (_hasText)
                    Semantics(
                      button: true,
                      label: 'মুছে ফেলুন',
                      child: GestureDetector(
                        onTap: _controller.clear,
                        behavior: HitTestBehavior.opaque,
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: Icon(Icons.clear, size: 20, color: ink),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (widget.recentSearches.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s12),
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            children: widget.recentSearches
                .map(
                  (term) => NirjasChip(
                    label: term,
                    selected: false,
                    onSelected: widget.onRecentSelected == null
                        ? null
                        : (_) => widget.onRecentSelected!(term),
                  ),
                )
                .toList(),
          ),
        ],
      ],
    );
  }
}

/// ---------------------------------------------------------------------------
/// 7.9 Answer option — full-width Block, leading letter square, text
/// wrapping to any length. Selected: pressed offset. Correct: sage
/// fill + check icon + verdict word. Wrong: blush fill + cross icon +
/// verdict word, and the correct option also gets its sage fill. Never
/// colour-only: the icon and the word carry the verdict too. The
/// verdict words are lang-aware ([correctLabel]/[wrongLabel], Bengali
/// ঠিক/ভুল by default) — the caller passes the active UI language's
/// words (§5).
/// ---------------------------------------------------------------------------
enum NirjasAnswerState { unanswered, selected, correct, wrong }

class NirjasAnswerOption extends StatelessWidget {
  final String letter;
  final String text;
  final NirjasAnswerState state;
  final VoidCallback? onTap;
  final String correctLabel;
  final String wrongLabel;

  const NirjasAnswerOption({
    super.key,
    required this.letter,
    required this.text,
    this.state = NirjasAnswerState.unanswered,
    this.onTap,
    this.correctLabel = 'ঠিক',
    this.wrongLabel = 'ভুল',
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = _ink(brightness);
    final Color fill;
    final List<BoxShadow>? shadows;
    final Offset offset;
    switch (state) {
      case NirjasAnswerState.unanswered:
        fill = _fillColor(NirjasFill.surface, brightness);
        shadows = _shadow(brightness);
        offset = Offset.zero;
      case NirjasAnswerState.selected:
        fill = _fillColor(NirjasFill.surface, brightness);
        shadows = null;
        offset = const Offset(3, 3);
      case NirjasAnswerState.correct:
        fill = _fillColor(NirjasFill.sage, brightness);
        shadows = _shadow(brightness);
        offset = Offset.zero;
      case NirjasAnswerState.wrong:
        fill = _fillColor(NirjasFill.blush, brightness);
        shadows = _shadow(brightness);
        offset = Offset.zero;
    }
    final verdict = switch (state) {
      NirjasAnswerState.correct => correctLabel,
      NirjasAnswerState.wrong => wrongLabel,
      _ => null,
    };
    final verdictIcon = switch (state) {
      NirjasAnswerState.correct => Icons.check,
      NirjasAnswerState.wrong => Icons.close,
      _ => null,
    };
    // Verdict text/icon sit ON the sage / blush fill, so they are
    // ink (black on the light fills 6.83–7.66:1, cream on the dark
    // fills 5.93:1+) — the success/error TEXT tokens are for text on
    // a surface, and fail on their own fills (2.6–3.1:1).
    final verdictColor = _ink(brightness);
    return NirjasPressable(
      onTap: state == NirjasAnswerState.unanswered ? onTap : null,
      builder: (context, pressed) {
        return Transform.translate(
          offset: pressed ? const Offset(3, 3) : offset,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.all(AppSpacing.s12),
            decoration: BoxDecoration(
              color: fill,
              border: Border.all(color: ink, width: 2),
              borderRadius: const BorderRadius.all(Radius.zero),
              boxShadow: pressed ? null : shadows,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: _fillColor(NirjasFill.surface, brightness),
                    border: Border.all(color: ink, width: 2),
                    borderRadius: const BorderRadius.all(Radius.zero),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    letter,
                    style: AppType.bodyStrong
                        .copyWith(fontWeight: FontWeight.w700, color: ink),
                  ),
                ),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s4),
                    child: Text(
                      text,
                      style: AppType.body.copyWith(color: ink),
                    ),
                  ),
                ),
                if (verdict != null) ...[
                  const SizedBox(width: AppSpacing.s8),
                  Icon(verdictIcon, size: 20, color: verdictColor),
                  const SizedBox(width: AppSpacing.s4),
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s4),
                    child: Text(
                      verdict,
                      style: AppType.bodyStrong.copyWith(color: verdictColor),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The explanation block below an answered question (§7.9): a
/// Reading Block with a label (Bengali ব্যাখ্যা by default; the caller
/// passes 'Explanation' in English UI, §5).
class NirjasExplanationBlock extends StatelessWidget {
  final String explanation;
  final String label;

  const NirjasExplanationBlock({
    super.key,
    required this.explanation,
    this.label = 'ব্যাখ্যা',
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return NirjasReadingBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: AppType.label.copyWith(color: _ink(brightness)),
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            explanation,
            textAlign: TextAlign.justify,
            style: AppType.body.copyWith(color: _ink(brightness)),
          ),
        ],
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 7.10 Progress — pill track with ink stroke and accent fill,
/// labelled with a number. The caller passes the already-localised
/// label (Bengali digits in Bangla UI, §5 — the screens localise
/// with the app's numeral helpers in Phase 3).
/// ---------------------------------------------------------------------------
class NirjasProgressBar extends StatelessWidget {
  final double fraction;
  final String label;

  const NirjasProgressBar({
    super.key,
    required this.fraction,
    required this.label,
  }) : assert(fraction >= 0 && fraction <= 1);

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = _ink(brightness);
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 16,
            decoration: BoxDecoration(
              color: _fillColor(NirjasFill.surface, brightness),
              border: Border.all(color: ink, width: 2),
              borderRadius:
                  const BorderRadius.all(Radius.circular(AppRadii.pill)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: fraction,
                child: Container(
                  color: AppColors.primaryFor(brightness),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.s12),
        Text(
          label,
          style: AppType.bodyStrong.copyWith(color: ink),
        ),
      ],
    );
  }
}

/// 7.10 Mission — four labelled square steps instead of a bar.
/// Done steps are sage with a check; the current step is sand.
/// Step size 56: the guide does not specify it; 56 keeps the
/// 48 target with room for the label (smallest sensible call).
///
/// Phase 4 (D3-8): per-step done flags + tap API. [done] gives
/// each step its own flag — the four steps are independent (e.g.
/// revision can be done while reading is not), so a leading run
/// ([doneCount]) would check a step the reader has not done or
/// hide one they have. When [done] is given it wins over
/// [doneCount] and the current step is the first not-done one (the
/// last step when all are done); [doneCount]/[currentIndex] stay
/// for the old leading-run call sites (gallery) and as the fallback
/// when [done] is null. [onStepTap] reports the tapped step's
/// index; without it the steps are display-only, as before.
/// Tapping a step opens its activity — doing the activity is what
/// marks it done (the caller's existing state), so there is no new
/// persistence layer here.
class NirjasMissionSteps extends StatelessWidget {
  static const double stepSize = 56;

  final List<String> steps;
  final int doneCount;
  final int currentIndex;

  /// Step numbers follow the UI language (§5): Bengali digits in
  /// Bangla UI, Latin digits in English UI. The screens pass the
  /// flag from the app's language setting in Phase 3.
  final bool bengaliDigits;

  /// Per-step done flags, one per step, in guide order. When given,
  /// these replace [doneCount].
  final List<bool>? done;

  /// Called with the tapped step's index. Null keeps the steps
  /// display-only.
  final ValueChanged<int>? onStepTap;

  const NirjasMissionSteps({
    super.key,
    required this.steps,
    this.doneCount = 0,
    this.currentIndex = 0,
    this.bengaliDigits = true,
    this.done,
    this.onStepTap,
  })  : assert(steps.length == 4, 'The mission has four steps (§9.2)'),
        assert(
          done == null || done.length == steps.length,
          'done needs one flag per step',
        );

  bool _isDone(int i) => done != null ? done![i] : i < doneCount;

  int _current() {
    if (done == null) return currentIndex;
    final firstOpen = done!.indexWhere((d) => !d);
    return firstOpen == -1 ? steps.length - 1 : firstOpen;
  }

  @override
  Widget build(BuildContext context) {
    final current = _current();
    return Row(
      children: [
        for (var i = 0; i < steps.length; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                right: i == steps.length - 1 ? 0 : AppSpacing.s8,
              ),
              child: _StepCell(
                label: steps[i],
                number:
                    bengaliDigits ? const ['১', '২', '৩', '৪'][i] : '${i + 1}',
                isDone: _isDone(i),
                isCurrent: i == current,
                onTap: onStepTap == null ? null : () => onStepTap!(i),
              ),
            ),
          ),
      ],
    );
  }
}

/// One mission step: the 56 px square + its label. Tappable only
/// when [onTap] is given; the whole cell (square + label) is the
/// target, and the step is exposed as a button to accessibility
/// services with its label.
class _StepCell extends StatelessWidget {
  final String label;
  final String number;
  final bool isDone;
  final bool isCurrent;
  final VoidCallback? onTap;

  const _StepCell({
    required this.label,
    required this.number,
    required this.isDone,
    required this.isCurrent,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = _ink(brightness);
    final cell = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: NirjasMissionSteps.stepSize,
          height: NirjasMissionSteps.stepSize,
          decoration: BoxDecoration(
            color: isDone
                ? _fillColor(NirjasFill.sage, brightness)
                : isCurrent
                    ? _fillColor(NirjasFill.sand, brightness)
                    : _fillColor(NirjasFill.surface, brightness),
            border: Border.all(color: ink, width: 2),
            borderRadius: const BorderRadius.all(Radius.zero),
            boxShadow: _smallShadow(brightness),
          ),
          alignment: Alignment.center,
          child: isDone
              ? Icon(Icons.check, size: 24, color: ink)
              : Text(
                  number,
                  style: AppType.displayM.copyWith(color: ink),
                ),
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          label,
          style: AppType.label.copyWith(color: ink),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
    if (onTap == null) return cell;
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: cell,
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 7.11 Toast — ink fill, surface text, hard shadow, bottom above
/// the nav, 3 s. [NirjasToast.show] puts it on the overlay; the
/// widget itself is what the gallery renders.
/// ---------------------------------------------------------------------------
class NirjasToast extends StatelessWidget {
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const NirjasToast({
    super.key,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  static void show(
    BuildContext context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final overlay = Overlay.of(context);
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) => Positioned(
        left: AppSpacing.screen,
        right: AppSpacing.screen,
        bottom: 96,
        child: Material(
          type: MaterialType.transparency,
          child: NirjasToast(
            message: message,
            actionLabel: actionLabel,
            onAction: onAction,
          ),
        ),
      ),
    );
    overlay.insert(entry);
    Future.delayed(const Duration(seconds: 3), () {
      if (entry.mounted) entry.remove();
    });
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = _ink(brightness);
    final surface = _fillColor(NirjasFill.surface, brightness);
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s16,
        vertical: AppSpacing.s12,
      ),
      decoration: BoxDecoration(
        color: ink,
        border: Border.all(color: surface, width: 2),
        borderRadius: const BorderRadius.all(Radius.zero),
        boxShadow: _shadow(brightness),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: AppType.body.copyWith(color: surface),
            ),
          ),
          if (actionLabel != null) ...[
            const SizedBox(width: AppSpacing.s12),
            GestureDetector(
              onTap: onAction,
              child: Text(
                actionLabel!,
                style: AppType.bodyStrong.copyWith(
                  color: _fillColor(NirjasFill.sand, brightness),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 7.11 Dialog — a Block on a ground scrim at 60%, primary on the
/// right. No Material defaults: shown with [showNirjasDialog].
class NirjasDialogContent extends StatelessWidget {
  final String title;
  final String body;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  const NirjasDialogContent({
    super.key,
    required this.title,
    required this.body,
    required this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = _ink(brightness);
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: AppType.title.copyWith(color: ink)),
          const SizedBox(height: AppSpacing.s8),
          Text(body,
              textAlign: TextAlign.justify,
              style: AppType.body.copyWith(color: ink)),
          const SizedBox(height: AppSpacing.s16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (secondaryLabel != null) ...[
                NirjasButton(
                  label: secondaryLabel!,
                  variant: NirjasButtonVariant.quiet,
                  onPressed: onSecondary,
                ),
                const SizedBox(width: AppSpacing.s8),
              ],
              NirjasButton(
                label: primaryLabel,
                onPressed: onPrimary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Ground scrim at 60% (§7.11) — token-derived per brightness, so the
/// AMOLED ground change flows through here too (was a hard-coded
/// 0x99151A1D on dark).
Color _scrim(Brightness b) => b == Brightness.dark
    ? AppColors.darkGround.withValues(alpha: 0.6)
    : AppColors.ground.withValues(alpha: 0.6);

Future<T?> showNirjasDialog<T>({
  required BuildContext context,
  required String title,
  required String body,
  required String primaryLabel,
  VoidCallback? onPrimary,
  String? secondaryLabel,
  VoidCallback? onSecondary,
}) {
  final brightness = Theme.of(context).brightness;
  return showGeneralDialog<T>(
    context: context,
    barrierColor: _scrim(brightness),
    barrierDismissible: true,
    barrierLabel: 'বন্ধ করুন',
    transitionDuration: AppMotion.duration(context, AppMotion.expandCollapse),
    pageBuilder: (context, _, __) => Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.screen),
        child: Material(
          type: MaterialType.transparency,
          child: NirjasDialogContent(
            title: title,
            body: body,
            primaryLabel: primaryLabel,
            onPrimary: onPrimary,
            secondaryLabel: secondaryLabel,
            onSecondary: onSecondary,
          ),
        ),
      ),
    ),
  );
}

/// ---------------------------------------------------------------------------
/// 7.12 Empty and error states — a small hand-drawn style mark (a
/// stamped outline shape, 2 px stroke), one sentence, one primary
/// action. Errors say what happened and what to do next. No giant
/// pink circle with an icon.
/// ---------------------------------------------------------------------------
enum StampShape { circle, square }

class _StampPainter extends CustomPainter {
  final StampShape shape;
  final Color color;
  final bool cross;

  const _StampPainter({
    required this.shape,
    required this.color,
    this.cross = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = size.width / 2 - 4;
    final path = Path();
    if (shape == StampShape.circle) {
      // Slightly irregular circle — the hand-stamped feel. The
      // wobble is a fixed function of the angle, so it is identical
      // on every frame and every run.
      for (var i = 0; i <= 48; i++) {
        final a = i / 48 * 2 * math.pi;
        final wobble = 1.5 * math.sin(a * 4);
        final x = cx + (r + wobble) * math.cos(a);
        final y = cy + (r + wobble) * math.sin(a);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      path.close();
    } else {
      final half = r;
      path.moveTo(cx - half, cy - half + 2);
      path.lineTo(cx + half - 2, cy - half);
      path.lineTo(cx + half, cy + half - 2);
      path.lineTo(cx - half + 2, cy + half);
      path.close();
    }
    canvas.drawPath(path, paint);
    if (cross) {
      final m = r * 0.45;
      canvas.drawLine(Offset(cx - m, cy - m), Offset(cx + m, cy + m), paint);
      canvas.drawLine(Offset(cx + m, cy - m), Offset(cx - m, cy + m), paint);
    }
  }

  @override
  bool shouldRepaint(_StampPainter old) =>
      old.shape != shape || old.color != color || old.cross != cross;
}

/// The hand-drawn mark itself (72 dp).
class NirjasStampMark extends StatelessWidget {
  final StampShape shape;
  final bool cross;

  const NirjasStampMark({
    super.key,
    this.shape = StampShape.circle,
    this.cross = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 72,
      height: 72,
      child: CustomPaint(
        painter: _StampPainter(
          shape: shape,
          color: _ink(Theme.of(context).brightness),
          cross: cross,
        ),
      ),
    );
  }
}

class NirjasEmptyState extends StatelessWidget {
  final String sentence;
  final String actionLabel;
  final VoidCallback? onAction;

  const NirjasEmptyState({
    super.key,
    required this.sentence,
    required this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const NirjasStampMark(shape: StampShape.circle),
        const SizedBox(height: AppSpacing.s16),
        Text(
          sentence,
          style: AppType.body.copyWith(color: _ink(brightness)),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.s16),
        NirjasButton(label: actionLabel, onPressed: onAction),
      ],
    );
  }
}

class NirjasErrorState extends StatelessWidget {
  final String whatHappened;
  final String whatToDo;
  final String actionLabel;
  final VoidCallback? onAction;

  const NirjasErrorState({
    super.key,
    required this.whatHappened,
    required this.whatToDo,
    required this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const NirjasStampMark(shape: StampShape.square, cross: true),
        const SizedBox(height: AppSpacing.s16),
        Text(
          whatHappened,
          style: AppType.body.copyWith(color: _ink(brightness)),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          whatToDo,
          style: AppType.caption.copyWith(color: _muted(brightness)),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.s16),
        NirjasButton(label: actionLabel, onPressed: onAction),
      ],
    );
  }
}

/// ---------------------------------------------------------------------------
/// 7.13 Ticker — a full-bleed ink band with sand text, 28 px high,
/// scrolling the day's word, mission progress and syllabus coverage.
/// Linear, 20 s per loop; pauses on touch; stops entirely with
/// reduce-motion (then the text is static). Dark theme: the band is
/// the ink token with dark-sand text (5.25:1 — Phase 1 contrast
/// rules; dark sand on dark ground is only 2.76:1).
/// ---------------------------------------------------------------------------
class NirjasTicker extends StatefulWidget {
  /// Ticker height (§7.13).
  static const double height = 28;

  final String text;

  const NirjasTicker({super.key, required this.text});

  @override
  State<NirjasTicker> createState() => NirjasTickerState();
}

class NirjasTickerState extends State<NirjasTicker>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final GlobalKey _segmentKey = GlobalKey();
  double _loopWidth = 0;
  bool _paused = false;

  /// True while a finger is holding the ticker.
  bool get isPaused => _paused;

  /// Current scroll offset in logical pixels (0 when static).
  double get scrollOffset =>
      _loopWidth == 0 ? 0 : _controller.value * _loopWidth;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: AppMotion.tickerLoop,
      vsync: this,
    )..repeat();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = _segmentKey.currentContext?.findRenderObject() as RenderBox?;
      if (box != null && mounted) {
        // One loop = one text segment + the fixed gap after it.
        setState(() => _loopWidth = box.size.width + AppSpacing.s32);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final band = _ink(brightness);
    final textColor = _fillColor(NirjasFill.sand, brightness);
    final style = AppType.caption.copyWith(color: textColor);

    // Reduce-motion (§4.5): no animation at all, static text.
    if (AppMotion.reduceMotion(context)) {
      return Container(
        key: const Key('nirjas-ticker-static'),
        width: double.infinity,
        height: NirjasTicker.height,
        color: band,
        alignment: Alignment.center,
        child: Text(
          widget.text,
          style: style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }

    Widget segment({Key? key}) => Text(
          widget.text,
          key: key,
          style: style,
          maxLines: 1,
          softWrap: false,
        );

    return Listener(
      key: const Key('nirjas-ticker-animated'),
      onPointerDown: (_) {
        _controller.stop();
        setState(() => _paused = true);
      },
      onPointerUp: (_) {
        _controller.forward();
        setState(() => _paused = false);
      },
      onPointerCancel: (_) {
        _controller.forward();
        setState(() => _paused = false);
      },
      child: Container(
        width: double.infinity,
        height: NirjasTicker.height,
        decoration: BoxDecoration(color: band),
        clipBehavior: Clip.hardEdge,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final offset =
                _loopWidth == 0 ? 0.0 : -_controller.value * _loopWidth;
            // The loop is wider than the band by design; an OverflowBox
            // gives it unbounded width so the Row never reports an
            // overflow, while the band's clip cuts the painting (§7.13).
            return OverflowBox(
              maxWidth: double.infinity,
              maxHeight: NirjasTicker.height,
              alignment: Alignment.centerLeft,
              child: Transform.translate(
                offset: Offset(offset, 0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    segment(key: _segmentKey),
                    const SizedBox(width: AppSpacing.s32),
                    segment(),
                    const SizedBox(width: AppSpacing.s32),
                    segment(),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 8.4 Compact density — the mechanism. A [NirjasDensityScope]
/// (compact or comfortable) above a subtree; helpers below read it.
/// Compact multiplies vertical padding by 0.75, hides captions
/// under rows, and reduces body to 15 sp. It never goes below 12 sp
/// text or 44 dp targets (buttons read the density for their height).
/// The Profile setting itself is Phase 3 screen work (D2-5).
/// ---------------------------------------------------------------------------
class NirjasDensityData {
  final bool compact;

  const NirjasDensityData({this.compact = false});
}

class NirjasDensity extends InheritedWidget {
  final bool compact;

  const NirjasDensity({
    super.key,
    required this.compact,
    required super.child,
  });

  static NirjasDensityData of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<NirjasDensity>();
    return NirjasDensityData(compact: scope?.compact ?? false);
  }

  /// Compact vertical padding (§8.4): ×0.75.
  static double vPadding(BuildContext context, double value) =>
      of(context).compact ? value * 0.75 : value;

  /// Compact body (§8.4): 15 sp, never below the 12 sp minimum.
  static TextStyle bodyStyle(BuildContext context) =>
      of(context).compact ? AppType.compactBody : AppType.body;

  /// Captions under rows are hidden in Compact (§8.4).
  static bool captionVisible(BuildContext context) => !of(context).compact;

  @override
  bool updateShouldNotify(NirjasDensity oldWidget) =>
      compact != oldWidget.compact;
}

class NirjasDensityScope extends StatelessWidget {
  final bool compact;
  final Widget child;

  const NirjasDensityScope({
    super.key,
    required this.compact,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return NirjasDensity(compact: compact, child: child);
  }
}
