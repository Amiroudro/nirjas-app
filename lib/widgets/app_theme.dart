/// Neobrutalist design system for Nirjas — the Figma community
/// kit "140+ Neobrutalist Components - Design System", transcribed
/// 2026-11-28 (tokens: `lib/design/neobrutalist_tokens.dart`).
///
/// The kit's language: pale cream canvas, Primary Dark #23318c,
/// Secondary #ffcd29, Accent #ff5c8d, Error #e78151, Info #4cc9f0,
/// black text / borders / shadows, thick 2–3px borders, mostly
/// sharp corners with occasional rounded pills, flat bright fills,
/// hard offset solid shadows with NO blur, pressed state drops the
/// shadow. The kit is a component library, not app screens — the
/// look is translated, not copied.
///
/// This file REPLACES the "Calm Brutal" guide §4 palette
/// (2026-11-27: misty green-grey ground, sage/sky/sand/blush,
/// terracotta accent). The legacy Deep Teal / Oat / Flamingo Pink
/// constants were deleted in M2 (2026-12-18) after verifying zero
/// call sites in lib/ (one stale test reference updated).
///
/// Contrast, measured 2026-11-28 (WCAG, script in the build
/// report — every shipping text pairing ≥ 4.5:1):
/// * Light: black ink on cream canvas 19.57:1, on white surface
///   21.00:1; muted #4D4D4D on canvas 7.88:1, on surface 8.45:1.
/// * Bright fills take BLACK text only — white fails on all of
///   them (secondary 1.50:1, accent 2.93:1, error 2.74:1, info
///   1.92:1, success 3.07:1). Black passes on all (7.17–14.02:1).
///   White text is reserved for Primary Dark #23318c (11.11:1)
///   and the lighter primary #3556D4 (6.12:1).
/// * Accent PINK is fill-only, never text (pink on cream 2.93:1).
///   Accent TEXT is Primary Dark on light (10.36:1 on canvas)
///   and Secondary yellow on dark (14.02:1 on black) — see
///   [AppColors.accentFor]. Same rule for the story accent.
/// * Category fills take ink text in both themes (NirjasBlock /
///   tags): light fills with black text 6.83–14.02:1. Dark fills
///   are therefore DEEP tones (darkSage #245C36, darkSky #24486B,
///   darkSand #6B5F2E, darkBlush #6E3F3B) so cream ink text still
///   passes (5.93–8.84:1); bright fills with cream text would
///   fail (1.4–2.9:1). The bright accents stay bright in dark
///   mode, with black text on them.
/// * Success / error / info TEXT use the darker text versions
///   (light: #245C36 7.36:1, #6E3F3B 8.03:1, #0B5E7A 6.76:1;
///   dark: #34C759 9.46:1, #E78151 7.66:1, #4CC9F0 10.92:1).
/// * Focus ring: Primary Dark on light (10.36:1 on canvas, vs
///   the 3:1 UI bar), Secondary yellow on dark (14.02:1) — see
///   [AppFocus]. Pink as a ring would fail 3:1 on cream.
/// * Dark mode (M2, 2026-12-18 — supersedes the D5-1 AMOLED
///   decision): warm charcoal canvas #121110, surface #1B1916,
///   elevated #24211D, soft-cream ink, desaturated accent/state
///   hues and taupe offset shadows. Contrast re-measured against
///   canvas AND surface (see neobrutalist_tokens.dart); every
///   text pairing still ≥4.5:1, most ≥7:1.
/// * One stroke weight (2px, 3px for focus/emphasis), one
///   hard-shadow style (2×2 / 3×3 / 5×5, no blur), sharp corners
///   by default with pills for chips ([ShapeStyle.brutal]).
/// * Typography: Anek Bangla 600/800 for display and headings,
///   Noto Sans Bengali 400/700 for body and UI (Hind Siliguri
///   REMOVED 2026-11-28 — Rudro dislikes it), Noto Serif Bengali
///   400/700 for the picker. Picker fonts: Lipishree, Kalpana,
///   Atma, Noto Serif Bengali (declared in pubspec.yaml; the
///   picker UI itself is still to be wired). All bundled;
///   nothing is fetched at runtime.
/// * Motion: press 90ms, expand/collapse 180ms ease-out, tier
///   cross-fade 150ms, ticker 20s/loop, reduce-motion → instant.
/// * Remote UI config (`assets/ui-config.json`, fetched at launch
///   by `AppState.loadUiConfig`, bundled fallback) is untouched
///   by this reskin: the theme still honours its text overrides
///   through [AppStateStrings.t]; only the colours/shapes around
///   those strings changed.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/strings.dart';
import '../design/app_fonts.dart';
import '../design/neobrutalist_tokens.dart';
import '../design/shape_style.dart';
import '../design/theme_palettes.dart';
import '../state/app_state.dart';

export '../design/shape_style.dart';

/// ---------------------------------------------------------------------------
/// Colours — NEXUS tokens (§2.1 of REDESIGN_PLAN.md)
/// ---------------------------------------------------------------------------
class AppColors {
  // --- Active palette (2026-11-29, colour theme picker) -----------
  // The palette the app renders in right now, held in
  // `lib/design/theme_palettes.dart` ([activePalette] — the holder
  // lives there so AppState can write it without importing the
  // widget layer). Default is the neobrutalist palette —
  // pixel-identical to the app before this change.
  // [AppState.setColorTheme] sets it (persisted) and notifies, so
  // the shell rebuilds and every screen re-themes live, no
  // restart. Tests set it directly and MUST reset it in tearDown
  // ([resetPalette]) — the static default must always be
  // neobrutalist so existing tests are unaffected.

  /// The active palette.
  static NirjasPalette get currentPalette => activePalette;

  /// Sets the active palette (no notify — the caller notifies,
  /// e.g. [AppState.setColorTheme], or rebuilds the theme).
  /// Unknown ids fall back to the neobrutalist default.
  static void setCurrentPalette(NirjasPalette palette) {
    setActivePalette(palette);
  }

  /// Sets the active palette by id (unknown → default).
  static void setCurrentPaletteById(String id) {
    setActivePaletteById(id);
  }

  /// Back to the neobrutalist default (test tearDown).
  static void resetPalette() {
    resetActivePalette();
  }

  // --- Neobrutalist tokens (2026-11-28, Figma kit) --------------
  // Single source of truth for the VALUES is
  // `lib/design/neobrutalist_tokens.dart` ([NeoColors]); these
  // fields are the app's historic names reading the ACTIVE palette
  // ([currentPalette]), so the 100+ existing uses keep compiling
  // and follow the reader's palette choice. They are getters, not
  // consts, because the active palette can change at runtime.
  // Light theme. Names are the historic names.
  static Color get ink => activePalette.ink; // text/borders
  static Color get ground => activePalette.ground; // canvas
  static Color get surface => activePalette.surface; // cards
  static Color get surfaceSoft => activePalette.surfaceSoft;
  static Color get muted => activePalette.muted;
  static Color get sage => activePalette.sage; // success fill
  static Color get sky => activePalette.sky; // info fill
  static Color get sand => activePalette.sand; // secondary fill
  static Color get blush => activePalette.blush; // error fill
  static Color get accent => activePalette.accent; // accent FILL
  static Color get onAccent => activePalette.onAccent;
  // Primary blue (the kit's Primary Dark + lighter primary).
  // Primary buttons / links / accent TEXT. White text on both.
  static Color get primaryDark => activePalette.primaryDark;
  static Color get primary => activePalette.primary;
  static Color get onPrimary => activePalette.onPrimary;
  static const warning = NeoColors.warning;
  // Accent TEXT on light (Rose & Clay use a darker textAccent —
  // their accent as text fails on the ground; see
  // `lib/design/theme_palettes.dart`).
  static Color get textAccent => activePalette.textAccent;
  // Text versions of the state hues (fills are unreadable as
  // text — see the file header for the measured ratios). These
  // stay the neobrutalist dark tones in EVERY palette (they pass
  // on every light ground).
  static const successText = NeoColors.textSuccess;
  static const errorText = NeoColors.textError;
  static const infoText = NeoColors.textInfo;
  // Dark theme. Ground + surface stay true black #000000 (AMOLED,
  // D5-1) in every palette; only the accent changes per palette.
  // Dark category fills are DEEP tones so cream ink text
  // still passes on them (see the file header); the bright
  // accents stay bright, with black text on them.
  static const darkInk = NeoColors.darkInk; // warm cream
  static const darkGround = NeoColors.darkCanvas;
  static const darkSurface = NeoColors.darkSurface;
  static const darkSurfaceSoft = NeoColors.darkSurfaceSoft;
  static const darkMuted = NeoColors.darkMuted;
  static const darkSage = NeoColors.darkSage;
  static const darkSky = NeoColors.darkSky;
  static const darkSand = NeoColors.darkSand;
  static const darkBlush = NeoColors.darkBlush;
  static Color get darkAccent => activePalette.darkAccent;
  static const darkOnAccent = NeoColors.onAccent; // black on accent
  static const darkPrimaryDark = NeoColors.primaryDark;
  static Color get darkTextAccent => activePalette.darkTextAccent;
  static const darkSuccessText = NeoColors.darkTextSuccess;
  static const darkErrorText = NeoColors.darkTextError;
  static const darkInfoText = NeoColors.darkTextInfo;
  // Dark hard shadow: CREAM, not black — a black shadow is
  // invisible on a black ground; cream reads as an offset outline.
  static const darkShadow = NeoColors.darkShadow;

  // Nirjas brand-art paper (2026-11-27): Rudro's own NIRJAS artworks
  // are painted on warm cream paper; sampled from the artwork corners
  // (#F3DEC3–#FDECD2). Splash and About sit on this so the image edges
  // blend instead of showing a rectangle seam. It is the artwork's own
  // paper, not a palette hue — profiles must not recolour it silently
  // (M1 audit). The legacy teal/oat/pink constants that used to sit
  // here were deleted in M2: verified 0 call sites in lib/.
  static const brandPaper = Color(0xFFF6E7C9);

  // Semantic aliases — the names screens already use, now reading
  // the active palette. `paper` is the app background (ground).
  static Color get paper => ground;
  static Color get inkSecondary => muted;
  static Color get inkFaint => muted;
  // Hairline: SOLID ink on light, SOLID cream on dark (the
  // kit's thick borders — the old 60%-ink hairline is gone, so
  // every 2px border is now a full-strength stroke).
  static Color get hairline => ink;
  // `error` is the wrong-answer FILL (orange-red). Text uses [errorFor].
  static Color get error => blush;

  /// Success is a STATE colour only (correct answers, reviewed
  /// check, >=80% quiz ring) — the success FILL. Text uses [successFor].
  static Color get success => sage;
  static const successLight = darkSage; // dark-mode success fill

  // Dark-mode semantic aliases.
  static const darkPaper = darkGround;
  static const darkInkSecondary = darkMuted;
  static const darkInkFaint = darkMuted;
  static const darkHairline = NeoColors.darkInk; // solid cream
  static const darkError = darkBlush; // dark-mode wrong-answer fill

  /// Text accent for the current brightness. The pink accent is
  /// FILL-only (pink text on cream is 2.93:1), so accent TEXT is
  /// the palette's textAccent on light (Rose #C21856 / Clay
  /// #955439 are darker than their accents — their accent as text
  /// fails on the ground) and the palette's darkTextAccent on dark
  /// (a light colour on black; neobrutalist default: secondary
  /// yellow, 14.02:1). Use for accent TEXT (numerals, category
  /// labels, active tab, search highlight, quiz mode label). For
  /// an accent FILL use [accent] / [darkAccent] with black text
  /// ([onAccent]) on light, black text ([darkOnAccent]) on dark.
  static Color accentFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkTextAccent : textAccent;

  /// Primary fill for the current brightness: the palette's
  /// primaryDark on light; the fixed Primary Dark blue on dark
  /// (dark themes recolour the accent only — the blue stays).
  /// Text on it is [onAccentFor] (white, 11.11:1).
  /// Use for the logo block, numeral block, square arrow buttons,
  /// icon tiles, primary buttons.
  static Color primaryFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkPrimaryDark : primaryDark;

  /// Text/icon colour on a primary fill: white in both themes.
  /// (Black text on Primary Dark is 1.89:1 — never use it.)
  /// NOTE: this is text on the PRIMARY (blue) fill, not on the
  /// pink accent fill — pink fills take [onAccent] (black).
  static Color onAccentFor(Brightness brightness) => onPrimary;

  /// Accent pop (non-text only): dots, indicator bars, progress
  /// value, switch track, selected-option border. Never text.
  static Color get pop => accent;

  /// Success TEXT / icon colour: deep green on light (7.36:1 on
  /// canvas), bright green on dark (9.46:1 on black).
  static Color successFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkSuccessText : successText;

  /// Wrong-answer TEXT / icon colour: deep brick on light
  /// (8.03:1 on canvas), orange-red on dark (7.66:1 on black).
  static Color errorFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkErrorText : errorText;

  /// Info TEXT / icon colour: deep teal-blue on light (6.76:1 on
  /// canvas), sky blue on dark (10.92:1 on black).
  static Color infoFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkInfoText : infoText;

  static Color inkFor(Brightness b) => b == Brightness.dark ? darkInk : ink;
  static Color secondaryFor(Brightness b) =>
      b == Brightness.dark ? darkInkSecondary : inkSecondary;
  static Color faintFor(Brightness b) =>
      b == Brightness.dark ? darkInkFaint : inkFaint;
  static Color groundFor(Brightness b) =>
      b == Brightness.dark ? darkGround : ground;
  static Color paperFor(Brightness b) =>
      b == Brightness.dark ? darkPaper : paper;
  static Color surfaceFor(Brightness b) =>
      b == Brightness.dark ? darkSurface : surface;
  static Color surfaceSoftFor(Brightness b) =>
      b == Brightness.dark ? darkSurfaceSoft : surfaceSoft;
  static Color hairlineFor(Brightness b) =>
      b == Brightness.dark ? darkHairline : hairline;
  static Color sageFor(Brightness b) => b == Brightness.dark ? darkSage : sage;
  static Color skyFor(Brightness b) => b == Brightness.dark ? darkSky : sky;
  static Color sandFor(Brightness b) => b == Brightness.dark ? darkSand : sand;
  static Color blushFor(Brightness b) =>
      b == Brightness.dark ? darkBlush : blush;

  /// Hard-shadow colour: the palette's shadowTint on light
  /// (the doc §3 shadow colour per palette; black ink for the
  /// neobrutalist default), CREAM on dark (a black shadow is
  /// invisible on a black ground — the cream shadow reads as an
  /// offset outline).
  static Color shadowColorFor(Brightness b) =>
      b == Brightness.dark ? darkShadow : activePalette.shadowTint;

  // --- Semantic facade (M2) -----------------------------------------
  // The Directive Part 3 colour vocabulary, as brightness-aware
  // accessors over the historic names above. New code (and M3
  // profiles) should use THESE names; the historic names stay so
  // existing screens keep compiling unchanged. One system, two
  // vocabularies — never a second palette.
  //
  //   primary          primaryFor      (fill; white text on it)
  //   secondary        secondaryFillFor (sand/gold fill; black text)
  //   accent           accentFillFor   (fill; black text) /
  //                    accentFor       (accent TEXT — different colour)
  //   background       backgroundFor   (canvas/ground)
  //   surface          surfaceFor
  //   elevatedSurface  elevatedSurfaceFor (surfaceSoft step)
  //   textPrimary      textPrimaryFor
  //   textSecondary    textSecondaryFor
  //   textMuted        textMutedFor    (same token today; kept
  //                    distinct so M3 profiles can split them)
  //   border           borderFor       (full-strength ink/cream)
  //   borderSubtle     borderSubtleFor (muted; reading rules)
  //   success/warning/error/info: *FillFor (black text) and
  //                    successFor/warningFor/errorFor/infoFor (text)

  /// Secondary FILL (sand on light, muted gold on dark). Black
  /// text on it in both themes.
  static Color secondaryFillFor(Brightness b) =>
      b == Brightness.dark ? NeoColors.darkSecondary : activePalette.secondary;

  /// Accent FILL. Black text on it; never use as text on a ground
  /// (that is [accentFor]).
  static Color accentFillFor(Brightness b) =>
      b == Brightness.dark ? darkAccent : accent;

  static Color backgroundFor(Brightness b) => groundFor(b);
  static Color elevatedSurfaceFor(Brightness b) => surfaceSoftFor(b);
  static Color textPrimaryFor(Brightness b) => inkFor(b);
  static Color textSecondaryFor(Brightness b) => secondaryFor(b);
  static Color textMutedFor(Brightness b) => faintFor(b);
  static Color borderFor(Brightness b) => hairlineFor(b);

  /// Subtle border/rule colour: the muted token. For reading
  /// rules and dividers that must not compete with content.
  /// (Muted on canvas is 7.88:1 light / 8.94:1 dark — it is a
  /// visible rule, just quieter than full ink.)
  static Color borderSubtleFor(Brightness b) => secondaryFor(b);

  static Color successFillFor(Brightness b) => sageFor(b);
  static Color warningFillFor(Brightness b) =>
      b == Brightness.dark ? NeoColors.darkWarning : warning;
  static Color errorFillFor(Brightness b) => blushFor(b);
  static Color infoFillFor(Brightness b) => skyFor(b);

  /// Text on bright state fills (warning/error/success/accent
  /// fills): always black — white fails on every bright fill.
  static const onBrightFill = Color(0xFF000000);

  /// Readable text colour on an arbitrary fill (dynamic fills
  /// only; named fills have explicit on* tokens).
  static Color textOnFill(Color fill) => NeoColors.textOn(fill);

  /// Warning TEXT: dark amber on light (chosen #7A4A00, 6.97:1 on
  /// canvas), softened amber on dark (8.64:1 on canvas).
  static Color warningFor(Brightness b) =>
      b == Brightness.dark ? NeoColors.darkWarning : const Color(0xFF7A4A00);

  // --- Story screen tokens -------------------------------------------
  // Aliases to the neobrutalist tokens. The story screen is rebuilt
  // in Phase 3; these aliases keep its uses compiling and let it
  // follow the new palette now. The reading area is the `surface`
  // with a solid 2px ink border — there is no separate warm story
  // paper any more.
  static Color get storyAccent => accent; // accent FILL
  static Color get storyAccentDark => darkAccent;

  /// Text accent for the Story screen ONLY: small labels, tile
  /// values, Q→A answers and cloze text. Same rule as
  /// [accentFor]: the palette's textAccent on light, its
  /// darkTextAccent on dark.
  static Color get storyTextAccent => textAccent;
  static Color get storyTextAccentDark => darkTextAccent;

  static Color storyTextAccentFor(Brightness b) =>
      b == Brightness.dark ? storyTextAccentDark : storyTextAccent;
  static Color get storyPaper => surface;
  static const storyPaperDark = darkSurface;
  static Color get storySurface => surface;
  static const storySurfaceDark = darkSurface;
  static const storyHairlineDark = darkHairline;

  static Color storyAccentFor(Brightness b) =>
      b == Brightness.dark ? storyAccentDark : storyAccent;
  static Color storyPaperFor(Brightness b) =>
      b == Brightness.dark ? storyPaperDark : storyPaper;
  static Color storySurfaceFor(Brightness b) =>
      b == Brightness.dark ? storySurfaceDark : storySurface;
  static Color storyHairlineFor(Brightness b) =>
      b == Brightness.dark ? storyHairlineDark : hairline;
}

/// ---------------------------------------------------------------------------
/// Spacing — guide §4.3 scale (4, 8, 12, 16, 20, 24, 32, 48).
/// Screen side padding 16. Gap between blocks 16. Inside a block 16.
/// ---------------------------------------------------------------------------
class AppSpacing {
  /// Micro step: rule gaps, icon-to-label inside a tag. Never a
  /// layout gap between blocks.
  static const double s2 = 2;
  static const double s4 = 4;

  /// Optical half-steps (M2): component-internal padding/gaps only
  /// (tag insets, label-to-rule), where a full 4pt step is visibly
  /// too much or too little. Layout spacing stays on the 4pt scale.
  static const double s6 = 6;
  static const double s8 = 8;
  static const double s10 = 10;
  static const double s12 = 12;
  static const double s14 = 14;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s28 = 28;
  static const double s32 = 32;
  static const double s48 = 48;
  static const double s64 = 64;

  // Semantic aliases — prefer these at call sites so M3 profiles
  // can retune rhythm without hunting numbers.
  static const double screen = 16; // screen side padding
  static const double sectionGap = 24; // between major sections
  static const double blockGap = 16; // between sibling blocks
  static const double cardPadding = 16; // inside a block
  static const double inlineGap = 8; // icon↔label, chip↔chip
  static const double stackGap = 12; // title↔body inside a block
}

/// Icon sizes (M2). One family (Material outlined where a choice
/// exists), one visual weight; size by ROLE, not by eye:
/// inline icons sit in text, control icons sit in 48dp targets,
/// hero icons are the one large mark on a state screen. An icon
/// must communicate (action, state, category) — never decorate a
/// label that already says it (M1 audit P5).
class AppIconSizes {
  static const double inline = 16; // inside a text line / tag
  static const double small = 18; // dense rows, meta lines
  static const double control = 20; // buttons with labels
  static const double standard = 24; // icon buttons, nav
  static const double hero = 34; // empty/error state mark
}

/// Border intent (M2): how loudly a surface's edge speaks.
/// The default block is [standard]; reading surfaces use
/// [subtle] or [none] so hierarchy comes from type and space,
/// not from every box shouting (M1 audit P1).
enum NirjasBorderIntent {
  /// No border; separation by space/fill only.
  none,

  /// 1.5px muted rule — reading surfaces, nested groups.
  subtle,

  /// 2px full ink/cream — the standard block edge.
  standard,

  /// 3px full ink/cream — hero/emphasis, one per screen.
  emphasis,
}

extension NirjasBorderIntentSpec on NirjasBorderIntent {
  double get width => switch (this) {
        NirjasBorderIntent.none => 0,
        NirjasBorderIntent.subtle => AppShapes.strongBorderWidth,
        NirjasBorderIntent.standard => AppShapes.hairlineWidth,
        NirjasBorderIntent.emphasis => AppShapes.brutalBorderWidth,
      };

  Color colorFor(Brightness b) => switch (this) {
        NirjasBorderIntent.subtle => AppColors.borderSubtleFor(b),
        _ => AppColors.borderFor(b),
      };

  BorderSide sideFor(Brightness b) => width == 0
      ? BorderSide.none
      : BorderSide(color: colorFor(b), width: width);
}

/// Elevation intent (M2): flat editorial surfaces, subtle borders
/// and controlled hard shadows coexist. Shadow is OPT-IN:
/// [flat] is the default for content; [raised] marks the one
/// interactive/emphasised block; [hero] is once per screen.
enum NirjasElevation { flat, raised, hero }

extension NirjasElevationSpec on NirjasElevation {
  List<BoxShadow> shadowsFor(Brightness b) => switch (this) {
        NirjasElevation.flat => const [],
        NirjasElevation.raised => AppShadows.forBrightness(b),
        NirjasElevation.hero => AppShadows.largeFor(b),
      };
}

/// ---------------------------------------------------------------------------
/// Radii — guide §4.3: exactly three (sm 8, md 14, pill 999).
/// ---------------------------------------------------------------------------
class AppRadii {
  static const double news = 0;
  static const double sm = 8;
  static const double md = 14;
  static const double pill = 999;
  static const double learn = md; // learning surfaces, dialogs
  static const double button = md; // buttons
  static const double sheet = md; // bottom sheets
  static const double chip = pill;
  static const double small = sm; // inputs, small tags
}

/// Hard offset shadows — no blur, ever. Small 2×2, default
/// 3×3, large 5×5 (the one hero block per screen only). Light shadows
/// are black; dark shadows are CREAM offset outlines (a black
/// shadow is invisible on a black ground). [NeoShadows.hardFor] is
/// the brightness-aware helper; these const lists are the same
/// values for const contexts.
class AppShadows {
  /// News system: shadows deleted entirely.
  static const List<BoxShadow> none = [];

  /// Small 2×2 hard shadow. Const lists for const contexts
  /// (ShapeRole declarations): they carry the neobrutalist
  /// default palette's values (black ink / cream). Runtime code
  /// that knows the brightness must use [forBrightness] /
  /// [smallFor] / [largeFor] instead, so the active palette's
  /// shadowTint applies.
  static const List<BoxShadow> small = [
    BoxShadow(color: NeoColors.ink, offset: Offset(2, 2)),
  ];
  static const List<BoxShadow> smallDark = [
    BoxShadow(color: NeoColors.darkShadow, offset: Offset(2, 2)),
  ];

  /// Default 3×3 hard shadow — the Block and Button shadow.
  static const List<BoxShadow> defaults = [
    BoxShadow(color: NeoColors.ink, offset: Offset(3, 3)),
  ];
  static const List<BoxShadow> defaultsDark = [
    BoxShadow(color: NeoColors.darkShadow, offset: Offset(3, 3)),
  ];

  /// Large 5×5 hard shadow — the one hero block per screen only.
  static const List<BoxShadow> large = [
    BoxShadow(color: NeoColors.ink, offset: Offset(5, 5)),
  ];
  static const List<BoxShadow> largeDark = [
    BoxShadow(color: NeoColors.darkShadow, offset: Offset(5, 5)),
  ];

  /// Legacy blurred shadow (flashcard, story detail) — re-pointed at
  /// the hard default shadow. The kit forbids blurred shadows;
  /// these names are Phase 3 cleanup.
  static const List<BoxShadow> learn = defaults;
  static const List<BoxShadow> learnDark = defaultsDark;

  /// The hard shadow for this brightness: the active palette's
  /// shadowTint 3×3 on light, cream 3×3 offset outline on dark.
  /// Prefer this over the const lists when the brightness is
  /// known at build time.
  static List<BoxShadow> forBrightness(Brightness b) => [
        BoxShadow(
          color: AppColors.shadowColorFor(b),
          offset: const Offset(3, 3),
        ),
      ];

  /// Small 2×2 hard shadow for this brightness (palette-aware).
  static List<BoxShadow> smallFor(Brightness b) => [
        BoxShadow(
          color: AppColors.shadowColorFor(b),
          offset: const Offset(2, 2),
        ),
      ];

  /// Large 5×5 hard shadow for this brightness (palette-aware).
  static List<BoxShadow> largeFor(Brightness b) => [
        BoxShadow(
          color: AppColors.shadowColorFor(b),
          offset: const Offset(5, 5),
        ),
      ];
}

/// ---------------------------------------------------------------------------
/// Shapes — ONE centralized shape system (MASTER.md §3.4).
///
/// Every box, round, corner, button and shape in the app comes from
/// here. [AppShapes] is the semantic layer on top of the raw
/// [AppRadii] numbers: the NEXUS radii ARE the shape tokens' values,
/// so the two can never drift apart.
///
/// * The default shape is the **box** (radius 0), used most of the
///   time: every news surface, row, tile, the masthead logo block,
///   the numeral block, the square arrow button, the bottom nav.
/// * Variants ([box]/[small]/[medium]/[soft]/[round]/[sheet]) are
///   used on demand only, via a [ShapeRole].
/// * A screen that needs a shape it does not have asks [AppShapes]
///   for a variant — it never invents a radius inline. If no existing
///   role fits, add a role; do not reuse a wrong role.
///
/// One-line change test: editing one value in [AppShapes] changes
/// every use of that role across all five tabs with no other file
/// edited. Theme-level widgets ([buildLightTheme]/[buildDarkTheme])
/// and components ([LearnSurface], [MetaPill]) read their shapes
/// from here too, so theme and components agree by construction.
///
/// The roles hold theme-independent geometry only (radius, padding,
/// border width, min height, shadows). Colours are resolved per
/// brightness through [ShapeRole.borderFor]/[ShapeRole.decoration],
/// which read [AppColors] — never a literal colour or number in a
/// role. The three dimensions with no [AppSpacing] token
/// ([inputVerticalPadding], [metaPillRadius]) are named constants
/// owned here, so the roles themselves contain no literals.
/// ---------------------------------------------------------------------------
class ShapeRole {
  /// Corner radii for this role.
  final BorderRadius radius;

  /// Inner padding for this role.
  final EdgeInsets padding;

  /// Border width in logical pixels; 0 means no border.
  final double borderWidth;

  /// Minimum height (buttons), or null when the role has none.
  final double? minHeight;

  /// Shadows for this role (news roles: [AppShadows.none]).
  final List<BoxShadow> shadows;

  const ShapeRole({
    required this.radius,
    required this.padding,
    this.borderWidth = 0,
    this.minHeight,
    this.shadows = const [],
  });

  /// The role's border in the current brightness. The colour is the
  /// solid ink / cream border token (or [color] when a caller needs
  /// the accent, e.g. a focused input); the width comes from the role.
  BorderSide borderFor(Brightness brightness, {Color? color}) {
    if (borderWidth == 0) return BorderSide.none;
    return BorderSide(
      color: color ?? AppColors.hairlineFor(brightness),
      width: borderWidth,
    );
  }

  /// The role's hard shadow in the current brightness: a 3×3 hard
  /// offset shadow (the active palette's shadowTint on light,
  /// cream outline on dark) when the role carries a shadow, empty
  /// when it does not. The size is always the default 3×3 — no
  /// role carries a small or large shadow today; if one ever does,
  /// this is the place to map it.
  List<BoxShadow> shadowsFor(Brightness brightness) {
    if (shadows.isEmpty) return const [];
    return NeoShadows.hardFor(
      brightness,
      color: AppColors.shadowColorFor(brightness),
    );
  }

  /// A full [BoxDecoration] for this role: radius + border +
  /// shadow, filled with [color]. The shadow resolves through
  /// [shadowsFor] so the active palette's shadowTint applies —
  /// the stored const list is only the "has a shadow" flag.
  BoxDecoration decoration(
    Brightness brightness, {
    required Color color,
    Color? borderColor,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: radius,
      border: borderWidth == 0
          ? null
          : Border.all(
              color: borderColor ?? AppColors.hairlineFor(brightness),
              width: borderWidth,
            ),
      boxShadow: shadowsFor(brightness),
    );
  }
}

class AppShapes {
  /// 2px stroke width (the ONE stroke weight, for cards,
  /// chips, inputs, buttons, blocks).
  static const double hairlineWidth = 2;

  /// 3px emphasis stroke — the kit's upper border weight, for the
  /// focus ring ([AppFocus]) and hero emphasis only. Standard
  /// surfaces stay at 2px.
  static const double brutalBorderWidth = 3;

  /// 1.5px border width — the guide's READING stroke (1.5px at 60%
  /// ink, §4.3) for reading areas. Selected options use the 2px
  /// stroke; focused inputs use the 3px focus ring ([AppFocus]).
  static const double strongBorderWidth = 1.5;

  /// Input vertical padding — 14px; no [AppSpacing] token exists
  /// for 14, so the shape system owns this value.
  static const double inputVerticalPadding = 14;

  /// MetaPill corner radius — sharp 0 (neobrutalist, 2026-11-28;
  /// was sm 8).
  static const double metaPillRadius = 0;

  /// Dots and avatars: a circle (indicator dots, icon buttons).
  static const BoxShape dot = BoxShape.circle;
  static const OutlinedBorder dotBorder = CircleBorder();

  // --- Variants (on demand only) -------------------------------------
  /// Default shape: box, square corners. Used most of the time.
  static BorderRadius get box => BorderRadius.circular(AppRadii.news);

  /// 8px (sm): search field, rendered share card.
  static BorderRadius get small => BorderRadius.circular(AppRadii.small);

  /// 14px (md): buttons.
  static BorderRadius get medium => BorderRadius.circular(AppRadii.button);

  /// 14px (md): learning surfaces (LearnSurface, flashcard).
  static BorderRadius get soft => BorderRadius.circular(AppRadii.learn);

  /// 999px: chips — the one round element, learning contexts only.
  static BorderRadius get round => BorderRadius.circular(AppRadii.chip);

  /// Sharp corners (0): bottom sheets are brutal boxes now (was
  /// 14px top corners, 2026-11-28).
  static BorderRadius get sheet => BorderRadius.zero;

  /// 2px: MetaPill.
  static BorderRadius get metaPill => BorderRadius.circular(metaPillRadius);

  // --- Semantic roles --------------------------------------------------
  /// News rows, story rows, saved-story rows: a "card" here is a
  /// ruled row, not a rounded card. Box, 16px padding, 2px ink
  /// border, no shadow.
  static const ShapeRole card = ShapeRole(
    radius: BorderRadius.zero,
    padding: EdgeInsets.all(AppSpacing.s16),
    borderWidth: hairlineWidth,
  );

  /// Learning surfaces: LearnSurface, collapsed word rows, phrase
  /// cards, revision rows, quiz mode/review/mistake items, Profile
  /// cards. Sharp corners (radius 0, neobrutalist 2026-11-28 — the
  /// old md 14px left LearnSurface rounded with no border/shadow),
  /// 16px padding, 2px ink stroke, default 3×3 hard shadow (the
  /// §7.1 Block). NOTE: [AppSurface] renders elevation 0 today, so
  /// the shadow becomes visible only with the Phase 2 Block
  /// component; the border applies now.
  static const ShapeRole cardSoft = ShapeRole(
    radius: BorderRadius.zero,
    padding: EdgeInsets.all(AppSpacing.s16),
    borderWidth: hairlineWidth,
    shadows: AppShadows.defaults,
  );

  /// Primary / secondary / text buttons: always md 14px, min height
  /// 48px, horizontal 16px / vertical 12px padding, 2px ink stroke,
  /// default 3×3 hard shadow (§7.2). The pressed state (translate by
  /// the shadow offset, shadow 0, 90ms) is a Phase 2 component
  /// behaviour, not a role value.
  static const ShapeRole button = ShapeRole(
    radius: BorderRadius.all(Radius.circular(AppRadii.button)),
    padding: EdgeInsets.symmetric(
      horizontal: AppSpacing.s16,
      vertical: AppSpacing.s12,
    ),
    borderWidth: hairlineWidth,
    minHeight: AppSpacing.s48,
    shadows: AppShadows.defaults,
  );

  /// Font-size chips, search-recents ActionChips, word-form /
  /// exam-type chips: always round, horizontal 12px / vertical 8px,
  /// 2px ink border.
  static const ShapeRole chip = ShapeRole(
    radius: BorderRadius.all(Radius.circular(AppRadii.chip)),
    padding: EdgeInsets.symmetric(
      horizontal: AppSpacing.s12,
      vertical: AppSpacing.s8,
    ),
    borderWidth: hairlineWidth,
  );

  /// Masthead block, TopStoryHero, story banner/hero image area:
  /// box, full-bleed, 16px padding. (The 1px hairline *below* a
  /// banner is a layout rule, not a box border.)
  static const ShapeRole banner = ShapeRole(
    radius: BorderRadius.zero,
    padding: EdgeInsets.all(AppSpacing.s16),
  );

  /// Share-preview dialog, alerts: md 14px, 16px padding, 2px ink
  /// stroke, default 3×3 hard shadow (§7.11).
  /// Use [sheet] when the dialog is a bottom sheet.
  static const ShapeRole dialog = ShapeRole(
    radius: BorderRadius.all(Radius.circular(AppRadii.learn)),
    padding: EdgeInsets.all(AppSpacing.s16),
    borderWidth: hairlineWidth,
    shadows: AppShadows.defaults,
  );

  /// Search field: always sm 8px, horizontal 16px / vertical 14px,
  /// 2px ink border (focused: 3px accent focus ring — applied by the
  /// input theme, not the role).
  static const ShapeRole input = ShapeRole(
    radius: BorderRadius.all(Radius.circular(AppRadii.small)),
    padding: EdgeInsets.symmetric(
      horizontal: AppSpacing.s16,
      vertical: inputVerticalPadding,
    ),
    borderWidth: hairlineWidth,
  );

  // --- Shape hierarchy by component family (M2) ---------------------
  // Not one radius for everything: containers are square editorial
  // boxes, controls that invite touch are softer, infographics are
  // square data frames, navigation is a ruled bar. Aliases over the
  // roles above so geometry can never drift between vocabularies.
  /// Content containers / blocks: square, standard border, flat
  /// by default (shadow is opt-in via NirjasElevation).
  static const ShapeRole container = card;

  /// Reading containers: square, subtle presence, never shadowed.
  static const ShapeRole readingContainer = ShapeRole(
    radius: BorderRadius.zero,
    padding: EdgeInsets.all(AppSpacing.s16),
    borderWidth: strongBorderWidth,
  );

  /// Infographic frames (mosaic tiles, charts): square data frame,
  /// standard border; the data inside carries the emphasis.
  static const ShapeRole infographic = card;

  /// Navigation bar / tab strip: square ruled bar, no shadow.
  static const ShapeRole navigation = ShapeRole(
    radius: BorderRadius.zero,
    padding: EdgeInsets.symmetric(
      horizontal: AppSpacing.s8,
      vertical: AppSpacing.s4,
    ),
    borderWidth: hairlineWidth,
  );

  /// Small interactive controls (chips, tier switch): pill.
  static const ShapeRole control = chip;
}

/// ---------------------------------------------------------------------------
/// Motion — guide §4.5.
/// ---------------------------------------------------------------------------
class AppMotion {
  /// Legacy curve + durations (page transitions, staggered lists).
  /// The guide defines press / expand / tier / ticker below; the page
  /// transition keeps the old curve until Phase 2 revisits it.
  static const Curve curve = Cubic(0.16, 1, 0.3, 1);
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration standard = Duration(milliseconds: 320);
  static const Duration page = Duration(milliseconds: 360);
  static const Duration staggerStep = Duration(milliseconds: 45);
  static const int maxStaggerItems = 6;

  /// Press: 90ms (§4.5). The pressed element translates by its
  /// shadow offset and drops the shadow to 0.
  static const Duration press = Duration(milliseconds: 90);

  /// Expand / collapse: 180ms ease-out on height and chevron
  /// (§4.5, §8.3).
  static const Duration expandCollapse = Duration(milliseconds: 180);
  static const Curve expandCurve = Curves.easeOut;

  /// Tier switch cross-fade: 150ms (§4.5).
  static const Duration tierFade = Duration(milliseconds: 150);

  /// Ticker: linear, 20s per loop (§4.5, §7.13).
  static const Duration tickerLoop = Duration(seconds: 20);

  // Semantic motion intents (M2). Motion is purposeful only:
  // navigation, expansion, reveal, profile switch, preview.
  // Nothing loops except the ticker; nothing bounces; every
  // duration collapses to zero under reduce-motion via
  // [duration]. Lightweight: transform/opacity/height only.
  static const Duration reveal = tierFade; // tap-to-reveal flip/fade
  static const Duration profileSwitch = tierFade; // M3 appearance swap
  static const Duration preview = fast; // editor live-preview settle

  static Duration staggerDelay(int index) {
    final i = index.clamp(0, maxStaggerItems);
    return staggerStep * i;
  }

  /// Whether the system asked to reduce motion (§4.5): every
  /// transition becomes instant. No parallax, no bouncing.
  static bool reduceMotion(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  /// The duration to actually use: zero when reduce-motion is on.
  static Duration duration(BuildContext context, Duration d) =>
      reduceMotion(context) ? Duration.zero : d;
}

/// Focus ring — the visible keyboard / TalkBack focus state.
///
/// The kit's pink accent FAILS the 3:1 UI-component bar as a ring
/// on cream (2.93:1), so the ring uses Primary Dark on light
/// (10.36:1 on canvas, 11.11:1 on surface) and Secondary yellow
/// on dark (14.02:1 on black) — accessibility beats style. The
/// width (3px) and offset (2px) are the kit's emphasis stroke.
/// The shared focus-ring widget that applies this is Phase 2 work;
/// the input theme already uses it below.
class AppFocus {
  static const double ringWidth = 3;
  static const double ringOffset = 2;
  static Color ringColor(Brightness b) =>
      b == Brightness.dark ? AppColors.darkTextAccent : AppColors.textAccent;
}

/// ---------------------------------------------------------------------------
/// Typography — neobrutalist kit scale (2026-11-28).
///
/// Display and headings: Anek Bangla 600/800. Body and UI: Noto
/// Sans Bengali 400/700 (Hind Siliguri REMOVED 2026-11-28 — Rudro
/// dislikes it; Noto Sans Bengali is the neutral default — Rudro
/// has NOT confirmed Lipishree as the default). Fallback: Noto
/// Sans Bengali, then the system font. Picker families (Lipishree,
/// Kalpana, Atma, Noto Serif Bengali) are declared in pubspec.yaml
/// — see [NeoFonts]; the picker UI itself is still to be wired.
/// All families are bundled (pubspec.yaml); nothing is fetched at
/// runtime. Bangla line height is 1.7; Latin 1.6 — one [TextStyle]
/// cannot carry both, so body styles use 1.7 (Bangla first). No
/// letter-spacing anywhere except the Latin-first overline: negative
/// tracking breaks Bengali conjuncts. No faux bold: Noto Sans
/// Bengali ships 400/700 only, so w500/w600 body styles resolve to
/// the nearest bundled weight.
///
/// The kit's full display scale lives in [NeoType] (Display XL 96,
/// Display L 72, Heading 1 60, Heading 4 30, Body Large 18…).
/// [AppType] keeps the app's running sizes (display 28, headline
/// 22, title 18, body 16) so existing layouts do not blow up; the
/// kit's hero sizes are exposed below as [displayXL], [displayL]
/// and [heading1] for screens that want a display treatment.
/// ---------------------------------------------------------------------------
class AppType {
  /// Display / headings family.
  static const String displayFamily = 'AnekBangla';

  /// Body / UI family: the reader's Bengali picker choice,
  /// resolved through [AppFonts] (default 'NotoSansBengali' —
  /// Rudro has NOT confirmed Lipishree as the default). Body
  /// TextStyles below use Gelasio as their family with this as
  /// the fallback (see `lib/design/app_fonts.dart`): Latin renders
  /// in Gelasio, Bengali in the chosen face.
  static String get bodyFamily => AppFonts.currentBengaliFamily;

  /// Fallback: Noto Sans Bengali, then the system font.
  static const List<String> fontFamilyFallback = ['NotoSansBengali'];

  /// Kit Display XL 96/800 — hero numbers / splash wordmark only.
  static const TextStyle displayXL = NeoType.displayXL;

  /// Kit Display L 72/800 — the one hero figure per screen.
  static const TextStyle displayLKit = NeoType.displayL;

  /// Kit Heading 1 60/700.
  static const TextStyle heading1 = NeoType.heading1;

  /// Kit Heading 4 30/700.
  static const TextStyle heading4 = NeoType.heading4;

  /// Kit Body Large 18/400.
  static TextStyle get bodyLarge => NeoType.bodyLarge;

  /// Kit Overline 12/700, uppercase (Latin-first — never on
  /// Bengali text).
  static TextStyle get overline => NeoType.overline;

  /// Kit Link 16/700, underlined.
  static TextStyle get link => NeoType.link;

  /// Kit mono / code 14 (system monospace; never Bengali).
  static const TextStyle mono = NeoType.mono;

  /// Wordmark: Anek 800, 30/1.1.
  static const TextStyle masthead = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 30,
    height: 1.1,
    fontWeight: FontWeight.w800,
  );

  /// display-l (§4.4): 28/1.3, Anek 800.
  static const TextStyle display = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 28,
    height: 1.3,
    fontWeight: FontWeight.w800,
  );

  /// display-l, guide name.
  static const TextStyle displayL = display;

  /// display-m (§4.4): 22/1.35, Anek 800.
  static const TextStyle headline = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 22,
    height: 1.35,
    fontWeight: FontWeight.w800,
  );

  /// display-m, guide name.
  static const TextStyle displayM = headline;

  /// title (§4.4): 18/1.45, Anek 600.
  static const TextStyle title = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 18,
    height: 1.45,
    fontWeight: FontWeight.w600,
  );

  /// Section heading — the title style.
  static const TextStyle section = title;

  /// body (§4.4): 16/1.7. A getter, not a const: the family
  /// resolves through [AppFonts] — English in Gelasio, Bengali in
  /// the reader's chosen face. Display styles stay const (Anek
  /// Bangla, fixed).
  static TextStyle get body => TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 16,
        height: 1.7,
        fontWeight: FontWeight.w400,
      );

  /// body-strong (§4.4): 16/1.7, w500.
  static TextStyle get bodyStrong => TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 16,
        height: 1.7,
        fontWeight: FontWeight.w500,
      );

  /// compact body (§8.4): 15/1.7 — the body size in
  /// Compact density, never below the 12 sp minimum.
  static TextStyle get compactBody => TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 15,
        height: 1.7,
        fontWeight: FontWeight.w400,
      );

  static TextStyle get bodySmall => TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 14,
        height: 1.6,
        fontWeight: FontWeight.w400,
      );

  /// caption (§4.4): 13/1.5, muted. (Colour is applied by
  /// the caller / theme — this style carries no colour.)
  static TextStyle get caption => TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 13,
        height: 1.5,
        fontWeight: FontWeight.w400,
      );

  /// label (§4.4): 12/1.4, w700.
  static TextStyle get label => TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 12,
        height: 1.4,
        fontWeight: FontWeight.w700,
      );
  static TextStyle get chip => TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 13,
        height: 1.3,
        fontWeight: FontWeight.w700,
      );

  /// hero-number (§4.4): 72/1.05, Anek 800. The one hero number per
  /// screen (e.g. the Today hero figure).
  static const TextStyle heroNumber = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 72,
    height: 1.05,
    fontWeight: FontWeight.w800,
  );

  /// Stat numerals (quiz / challenge tiles). Kept at 40 — the 72sp
  /// hero-number is for hero blocks only.
  static const TextStyle numeral = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 40,
    height: 1.05,
    fontWeight: FontWeight.w800,
  );
  static const TextStyle headword = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 22,
    height: 1.3,
    fontWeight: FontWeight.w800,
  );
  static const TextStyle headwordLarge = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 34,
    height: 1.2,
    fontWeight: FontWeight.w800,
  );

  /// IPA pronunciation: no family — IPA glyphs are not in Hind or
  /// Anek, so the system font renders them.
  static const TextStyle ipa = TextStyle(
    fontSize: 15,
    height: 1.5,
    fontWeight: FontWeight.w400,
  );

  // --- Editorial list type ------------------------------------------------
  // Headlines in lists and the hero use the display family (Anek 800),
  // so the Hero transition from a row to the story keeps the same
  // letterforms. Fallback is Hind, then Noto Sans Bengali.
  static const TextStyle mastheadSerif = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 30,
    height: 1.25,
    fontWeight: FontWeight.w800,
  );
  static const TextStyle rowHeadline = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 20,
    height: 1.5,
    fontWeight: FontWeight.w800,
  );
  static const TextStyle heroHeadline = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 26,
    height: 1.45,
    fontWeight: FontWeight.w800,
  );
  static TextStyle get rowSummary => TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 15,
        height: 1.6,
        fontWeight: FontWeight.w400,
      );
  static TextStyle get meta => TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 12,
        height: 1.4,
        fontWeight: FontWeight.w400,
      );
  static TextStyle get kicker => TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 12,
        height: 1.4,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4,
      );

  // Story screen: Anek headlines, Gelasio body with the Bengali
  // fallback (§4.4). Body is the guide body (16/1.7); the
  // one-liner is body-strong (16/1.7/500).
  static const TextStyle storyHeadline = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 26,
    height: 1.4,
    fontWeight: FontWeight.w800,
  );
  static TextStyle get storyBody => TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 16,
        height: 1.7,
        fontWeight: FontWeight.w400,
      );
  static TextStyle get storyOneLiner => bodyStrong;
  static const TextStyle storySection = title;
  static TextStyle get storyLabel => TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 13,
        height: 1.4,
        fontWeight: FontWeight.w700,
      );

  // --- Semantic type roles (M2) --------------------------------------
  // Directive Part 3 vocabulary over the historic styles. Bengali
  // readability first: body leading 1.7, no letter-spacing on
  // Bengali (breaks conjuncts), no faux bold beyond bundled
  // weights, minimum running size 12 (metadata) / 13 (caption).
  /// Display: masthead + one hero line per screen.
  static const TextStyle displayRole = display;

  /// Headline: story/section headlines (Anek 800).
  static const TextStyle headlineRole = headline;

  /// Body: reading text, Bengali-first leading.
  static TextStyle get bodyRole => body;

  /// Caption: supporting explanation under a figure/block.
  static TextStyle get captionRole => caption;

  /// Metadata: dates, sources, counts — never essential content
  /// at this size alone.
  static TextStyle get metadata => meta;

  /// Numerical: tabular-feeling figures (Anek 800); use
  /// [numeral] for the one hero figure, this for inline stats.
  static const TextStyle numerical = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 20,
    height: 1.2,
    fontWeight: FontWeight.w800,
  );
}

/// 2px ink hairline under an AppBar (AppBarTheme cannot draw it).
PreferredSize appBarHairline(BuildContext context) {
  final brightness = Theme.of(context).brightness;
  return PreferredSize(
    preferredSize: const Size.fromHeight(AppShapes.hairlineWidth),
    child: Container(
      height: AppShapes.hairlineWidth,
      color: AppColors.borderFor(brightness),
    ),
  );
}

/// ---------------------------------------------------------------------------
/// ThemeData builders — light + dark (Material 3).
/// ---------------------------------------------------------------------------
ThemeData buildLightTheme({NirjasPalette? palette}) {
  // [palette] makes that palette the active one, so the AppColors
  // reads below agree with the scheme; with no palette the active
  // palette (default neobrutalist) is used. Callers that switch
  // palettes normally set AppColors via AppState.setColorTheme and
  // call this with no argument.
  final activePalette = palette ?? AppColors.currentPalette;
  if (palette != null) AppColors.setCurrentPalette(palette);
  // Kit palette (see NeoColorSchemes): primary = Primary Dark
  // (white text), secondary = yellow (black text), tertiary =
  // pink accent (black text), error = orange-red (black text).
  final scheme = NeoColorSchemes.lightFor(activePalette);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.paper,
    useMaterial3: true,
    fontFamily: AppFonts.englishFamily,
    fontFamilyFallback: AppFonts.themeFontFamilyFallback,
    focusColor: AppColors.primaryDark.withValues(alpha: 0.12),
    // Every entry carries an explicit colour (2026-11-28 root-cause
    // fix): without one, DefaultTextStyle resolved to black in dark
    // mode — invisible text on the true-black canvas. Ink here;
    // bodySmall/labelSmall take the muted caption colour.
    textTheme: TextTheme(
      displayLarge: AppType.display.copyWith(color: AppColors.ink),
      displayMedium: AppType.headline.copyWith(color: AppColors.ink),
      displaySmall: AppType.title.copyWith(color: AppColors.ink),
      headlineLarge: AppType.headline.copyWith(color: AppColors.ink),
      headlineMedium: AppType.title.copyWith(color: AppColors.ink),
      headlineSmall: AppType.section.copyWith(color: AppColors.ink),
      titleLarge: AppType.title.copyWith(color: AppColors.ink),
      titleMedium: AppType.headline.copyWith(color: AppColors.ink),
      titleSmall: AppType.section.copyWith(color: AppColors.ink),
      bodyLarge: AppType.body.copyWith(color: AppColors.ink),
      bodyMedium: AppType.bodySmall.copyWith(color: AppColors.ink),
      bodySmall: AppType.caption.copyWith(color: AppColors.muted),
      labelLarge: AppType.label.copyWith(color: AppColors.ink),
      labelMedium: AppType.label.copyWith(color: AppColors.ink),
      labelSmall: AppType.caption.copyWith(color: AppColors.muted),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.paper,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: AppType.title.copyWith(color: AppColors.ink),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.sand,
      checkmarkColor: AppColors.ink,
      side: BorderSide(
        color: AppColors.ink,
        width: AppShapes.hairlineWidth,
      ),
      shape: ShapeConfig.active
          .styleFor(SurfaceRole.chip)
          .border(side: AppShapes.chip.borderFor(Brightness.light)),
      labelStyle: AppType.chip.copyWith(color: AppColors.ink),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) {
            if (states.contains(WidgetState.disabled)) {
              return AppColors.ground;
            }
            return states.contains(WidgetState.selected)
                ? AppColors.sand
                : AppColors.surface;
          },
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) {
            if (states.contains(WidgetState.disabled)) {
              return AppColors.muted;
            }
            return AppColors.ink;
          },
        ),
        side: WidgetStateProperty.all(
          BorderSide(
            color: AppColors.hairline,
            width: AppShapes.hairlineWidth,
          ),
        ),
        shape: WidgetStateProperty.all(
          ShapeConfig.active.styleFor(SurfaceRole.button).border(),
        ),
        textStyle: WidgetStateProperty.all(
          TextStyle(
            fontFamily: AppFonts.englishFamily,
            fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      shape: ShapeConfig.active.styleFor(SurfaceRole.dialog).border(),
      titleTextStyle: AppType.title.copyWith(color: AppColors.ink),
      contentTextStyle: AppType.body.copyWith(color: AppColors.ink),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      modalBackgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: AppShapes.sheet),
      dragHandleColor: AppColors.inkFaint,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primaryDark,
        foregroundColor: AppColors.onPrimary,
        disabledBackgroundColor: AppColors.ground,
        disabledForegroundColor: AppColors.muted,
        minimumSize: const Size(0, 48),
        shape: ShapeConfig.active.styleFor(SurfaceRole.button).border(),
        elevation: 0,
        shadowColor: Colors.transparent,
        textStyle: TextStyle(
          fontFamily: AppFonts.englishFamily,
          fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        disabledForegroundColor: AppColors.muted,
        minimumSize: const Size(0, 48),
        side: BorderSide(
          color: AppColors.ink,
          width: AppShapes.hairlineWidth,
        ),
        shape: ShapeConfig.active.styleFor(SurfaceRole.button).border(),
        elevation: 0,
        shadowColor: Colors.transparent,
        textStyle: TextStyle(
          fontFamily: AppFonts.englishFamily,
          fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.textAccent,
        textStyle: TextStyle(
          fontFamily: AppFonts.englishFamily,
          fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.primaryDark
            : AppColors.hairline,
      ),
      trackOutlineColor: WidgetStateProperty.all(AppColors.ink),
      trackOutlineWidth: WidgetStateProperty.all(AppShapes.hairlineWidth),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: AppColors.surface,
      selectedItemColor: AppColors.textAccent,
      unselectedItemColor: AppColors.muted,
      selectedLabelStyle: TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
      unselectedLabelStyle: TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 12,
      ),
      elevation: 0,
    ),
    tabBarTheme: TabBarThemeData(
      // Boxed indicator (kit tabs are boxed, not underlined):
      // yellow fill, 2px ink border, sharp corners. Selected label
      // is black ink on the yellow fill (14.02:1). indicatorColor
      // is gone — it only fed the old underline indicator.
      labelColor: AppColors.ink,
      unselectedLabelColor: AppColors.muted,
      indicator: BoxDecoration(
        color: AppColors.sand,
        border: Border.fromBorderSide(
          BorderSide(
            color: AppColors.ink,
            width: AppShapes.hairlineWidth,
          ),
        ),
      ),
      indicatorSize: TabBarIndicatorSize.tab,
      labelStyle: TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
      unselectedLabelStyle: TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 14,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: AppColors.hairline,
      thickness: 2,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: AppShapes.input.padding,
      hintStyle: TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 16,
        color: AppColors.muted,
      ),
      border: OutlineInputBorder(
        borderRadius: ShapeConfig.active.styleFor(SurfaceRole.input).radius,
        borderSide: AppShapes.input.borderFor(Brightness.light),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: ShapeConfig.active.styleFor(SurfaceRole.input).radius,
        borderSide: AppShapes.input.borderFor(Brightness.light),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: ShapeConfig.active.styleFor(SurfaceRole.input).radius,
        borderSide: BorderSide(
          color: AppFocus.ringColor(Brightness.light),
          width: AppFocus.ringWidth,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: ShapeConfig.active.styleFor(SurfaceRole.input).radius,
        borderSide: BorderSide(
          color: AppColors.errorFor(Brightness.light),
          width: AppShapes.hairlineWidth,
        ),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: ShapeConfig.active.styleFor(SurfaceRole.input).radius,
        borderSide: BorderSide(
          color: AppFocus.ringColor(Brightness.light),
          width: AppFocus.ringWidth,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.ink,
      contentTextStyle: TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 14,
        height: 1.6,
        color: AppColors.surface,
      ),
      actionTextColor: AppColors.sand,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: AppColors.primaryDark,
      linearTrackColor: AppColors.ground,
      circularTrackColor: AppColors.ground,
    ),
    iconTheme: IconThemeData(color: AppColors.ink),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: _PremiumPageTransitionsBuilder(),
        TargetPlatform.iOS: _PremiumPageTransitionsBuilder(),
      },
    ),
  );
}

ThemeData buildDarkTheme({NirjasPalette? palette}) {
  // Same palette contract as buildLightTheme. Dark ground/surface
  // stay true black in every palette; only the accent follows the
  // palette (see NeoColorSchemes.darkFor).
  final activePalette = palette ?? AppColors.currentPalette;
  if (palette != null) AppColors.setCurrentPalette(palette);
  // Kit palette on true black (see NeoColorSchemes): primary =
  // Primary Dark (white text), secondary = yellow (black text),
  // tertiary = pink accent (black text). Borders are cream, hard
  // shadows are cream offset outlines.
  final scheme = NeoColorSchemes.darkFor(activePalette);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.darkPaper,
    useMaterial3: true,
    fontFamily: AppFonts.englishFamily,
    fontFamilyFallback: AppFonts.themeFontFamilyFallback,
    focusColor: AppColors.darkTextAccent.withValues(alpha: 0.12),
    // Every entry carries an explicit colour (2026-11-28 root-cause
    // fix — see the light theme): warm cream here, so bare Text
    // never resolves to black on the true-black canvas.
    // bodySmall/labelSmall take the dark muted caption colour.
    textTheme: TextTheme(
      displayLarge: AppType.display.copyWith(color: AppColors.darkInk),
      displayMedium: AppType.headline.copyWith(color: AppColors.darkInk),
      displaySmall: AppType.title.copyWith(color: AppColors.darkInk),
      headlineLarge: AppType.headline.copyWith(color: AppColors.darkInk),
      headlineMedium: AppType.title.copyWith(color: AppColors.darkInk),
      headlineSmall: AppType.section.copyWith(color: AppColors.darkInk),
      titleLarge: AppType.title.copyWith(color: AppColors.darkInk),
      titleMedium: AppType.headline.copyWith(color: AppColors.darkInk),
      titleSmall: AppType.section.copyWith(color: AppColors.darkInk),
      bodyLarge: AppType.body.copyWith(color: AppColors.darkInk),
      bodyMedium: AppType.bodySmall.copyWith(color: AppColors.darkInk),
      bodySmall: AppType.caption.copyWith(color: AppColors.darkMuted),
      labelLarge: AppType.label.copyWith(color: AppColors.darkInk),
      labelMedium: AppType.label.copyWith(color: AppColors.darkInk),
      labelSmall: AppType.caption.copyWith(color: AppColors.darkMuted),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.darkPaper,
      foregroundColor: AppColors.darkInk,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: AppType.title.copyWith(color: AppColors.darkInk),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.darkSurface,
      selectedColor: AppColors.darkSand,
      checkmarkColor: AppColors.darkInk,
      side: const BorderSide(
        color: AppColors.darkInk,
        width: AppShapes.hairlineWidth,
      ),
      shape: ShapeConfig.active
          .styleFor(SurfaceRole.chip)
          .border(side: AppShapes.chip.borderFor(Brightness.dark)),
      labelStyle: AppType.chip.copyWith(color: AppColors.darkInk),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) {
            if (states.contains(WidgetState.disabled)) {
              return AppColors.darkGround;
            }
            return states.contains(WidgetState.selected)
                ? AppColors.darkSand
                : AppColors.darkSurface;
          },
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) {
            if (states.contains(WidgetState.disabled)) {
              return AppColors.darkMuted;
            }
            return AppColors.darkInk;
          },
        ),
        side: WidgetStateProperty.all(
          const BorderSide(
            color: AppColors.darkHairline,
            width: AppShapes.hairlineWidth,
          ),
        ),
        shape: WidgetStateProperty.all(
          ShapeConfig.active.styleFor(SurfaceRole.button).border(),
        ),
        textStyle: WidgetStateProperty.all(
          TextStyle(
            fontFamily: AppFonts.englishFamily,
            fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      // Elevated step above the charcoal canvas (M2 ladder).
      backgroundColor: AppColors.darkSurfaceSoft,
      shape: ShapeConfig.active.styleFor(SurfaceRole.dialog).border(),
      titleTextStyle: AppType.title.copyWith(color: AppColors.darkInk),
      contentTextStyle: AppType.body.copyWith(color: AppColors.darkInk),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AppColors.darkSurfaceSoft,
      modalBackgroundColor: AppColors.darkSurfaceSoft,
      shape: RoundedRectangleBorder(borderRadius: AppShapes.sheet),
      dragHandleColor: AppColors.darkInkFaint,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.darkPrimaryDark,
        foregroundColor: AppColors.onPrimary,
        disabledBackgroundColor: AppColors.darkGround,
        disabledForegroundColor: AppColors.darkMuted,
        minimumSize: const Size(0, 48),
        shape: ShapeConfig.active.styleFor(SurfaceRole.button).border(),
        elevation: 0,
        shadowColor: Colors.transparent,
        textStyle: TextStyle(
          fontFamily: AppFonts.englishFamily,
          fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: AppColors.darkSurface,
        foregroundColor: AppColors.darkInk,
        disabledForegroundColor: AppColors.darkMuted,
        minimumSize: const Size(0, 48),
        side: const BorderSide(
          color: AppColors.darkInk,
          width: AppShapes.hairlineWidth,
        ),
        shape: ShapeConfig.active.styleFor(SurfaceRole.button).border(),
        elevation: 0,
        shadowColor: Colors.transparent,
        textStyle: TextStyle(
          fontFamily: AppFonts.englishFamily,
          fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.darkTextAccent,
        textStyle: TextStyle(
          fontFamily: AppFonts.englishFamily,
          fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(Colors.white),
      // M2: selected track is the dark accent-text colour — the
      // Primary Dark blue is ~1.9:1 against charcoal as a UI
      // element; muted gold is >10:1.
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.darkTextAccent
            : AppColors.darkHairline,
      ),
      trackOutlineColor: WidgetStateProperty.all(AppColors.darkInk),
      trackOutlineWidth: WidgetStateProperty.all(AppShapes.hairlineWidth),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: AppColors.darkSurface,
      selectedItemColor: AppColors.darkTextAccent,
      unselectedItemColor: AppColors.darkMuted,
      selectedLabelStyle: TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
      unselectedLabelStyle: TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 12,
      ),
      elevation: 0,
    ),
    tabBarTheme: TabBarThemeData(
      // Boxed indicator (kit tabs are boxed, not underlined):
      // the bright yellow fill stays bright in dark mode, black
      // label text on it (14.02:1), 2px cream border, sharp
      // corners. indicatorColor is gone — it only fed the old
      // underline indicator.
      // M2: selected tab fill is the palette's dark accent-text
      // colour (muted gold by default), not signal yellow; black
      // label text on it passes in every palette.
      labelColor: Colors.black,
      unselectedLabelColor: AppColors.darkMuted,
      indicator: BoxDecoration(
        color: AppColors.darkTextAccent,
        border: const Border.fromBorderSide(
          BorderSide(
            color: AppColors.darkInk,
            width: AppShapes.hairlineWidth,
          ),
        ),
      ),
      indicatorSize: TabBarIndicatorSize.tab,
      labelStyle: TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
      unselectedLabelStyle: TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 14,
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.darkHairline,
      thickness: 2,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.darkSurface,
      contentPadding: AppShapes.input.padding,
      hintStyle: TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 16,
        color: AppColors.darkMuted,
      ),
      border: OutlineInputBorder(
        borderRadius: ShapeConfig.active.styleFor(SurfaceRole.input).radius,
        borderSide: AppShapes.input.borderFor(Brightness.dark),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: ShapeConfig.active.styleFor(SurfaceRole.input).radius,
        borderSide: AppShapes.input.borderFor(Brightness.dark),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: ShapeConfig.active.styleFor(SurfaceRole.input).radius,
        borderSide: BorderSide(
          color: AppFocus.ringColor(Brightness.dark),
          width: AppFocus.ringWidth,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: ShapeConfig.active.styleFor(SurfaceRole.input).radius,
        borderSide: BorderSide(
          color: AppColors.errorFor(Brightness.dark),
          width: AppShapes.hairlineWidth,
        ),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: ShapeConfig.active.styleFor(SurfaceRole.input).radius,
        borderSide: BorderSide(
          color: AppFocus.ringColor(Brightness.dark),
          width: AppFocus.ringWidth,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.darkInk,
      contentTextStyle: TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 14,
        height: 1.6,
        color: AppColors.darkSurface,
      ),
      // Gold on the cream snackbar would fail — the action is
      // Primary Dark on cream instead (10.36:1).
      actionTextColor: AppColors.darkPrimaryDark,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: AppColors.darkAccent,
      linearTrackColor: AppColors.darkGround,
      circularTrackColor: AppColors.darkGround,
    ),
    iconTheme: const IconThemeData(color: AppColors.darkInk),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: _PremiumPageTransitionsBuilder(),
        TargetPlatform.iOS: _PremiumPageTransitionsBuilder(),
      },
    ),
  );
}

/// One page transition everywhere: soft fade + small upward slide.
class _PremiumPageTransitionsBuilder extends PageTransitionsBuilder {
  const _PremiumPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(parent: animation, curve: AppMotion.curve);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.03),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// Shared widgets
/// ---------------------------------------------------------------------------

/// Learning surface: surface fill, sharp corners (cardSoft radius
/// 0, neobrutalist). No border today —
/// the cardSoft role's 2px stroke reaches it only through AppSurface
/// (Phase 2); LearnSurface draws its own decoration.
/// Used on learning screens only — never on news screens.
///
/// The [Material] wrapper is load-bearing, not decorative: without a
/// [Material] ancestor, [Text] widgets fall back to Flutter's error
/// text style (red, monospace, yellow double underline). LearnSurface
/// is used on Scaffold-less routes and inside bottom sheets, so it
/// must supply a proper [DefaultTextStyle] itself.
class LearnSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;

  /// Default padding mirrors [AppShapes.cardSoft] padding (16px);
  /// it is spelled out here because a const constructor default
  /// cannot read a field off another const object.
  const LearnSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.s16),
    this.margin = const EdgeInsets.symmetric(
      horizontal: AppSpacing.screen,
      vertical: AppSpacing.s4,
    ),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final box = Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: dark ? AppColors.darkSurfaceSoft : AppColors.surfaceSoft,
        borderRadius: AppShapes.cardSoft.radius,
      ),
      child: child,
    );
    // Material supplies the ambient DefaultTextStyle (theme body text,
    // ink colour). Without it, text inside falls back to Flutter's
    // red-monospace-yellow-underline error style.
    final surfaced = Material(
      color: Colors.transparent,
      child: box,
    );
    if (onTap == null) return surfaced;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppShapes.cardSoft.radius,
        child: box,
      ),
    );
  }
}

/// Status pill, restyled as [MetaPill] (replaces the old green
/// `StatusPill`): sharp corners (radius 0, neobrutalist), 2px ink border, surface
/// background, ink 12px w700 text, optional 13px icon. No tint fill.
/// Display-only — not a button, so it has no 44px touch target.
class MetaPill extends StatelessWidget {
  final String text;
  final IconData? icon;

  const MetaPill({super.key, required this.text, this.icon});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s8,
        vertical: AppSpacing.s4,
      ),
      decoration: BoxDecoration(
        color: dark ? AppColors.darkSurface : AppColors.surface,
        border: Border.all(
          color: dark ? AppColors.darkHairline : AppColors.hairline,
          width: AppShapes.hairlineWidth,
        ),
        borderRadius: AppShapes.metaPill,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: AppIconSizes.inline,
              color: dark ? AppColors.darkInk : AppColors.ink,
            ),
            const SizedBox(width: AppSpacing.s4),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: dark ? AppColors.darkInk : AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// One designed empty state for every screen: a square stamped
/// icon tile (editorial grammar, M4 — was a soft round tile),
/// optional title, one body line, optional action. Coheres with
/// NirjasEmptyState/NirjasErrorState in nirjas_components.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String? title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    required this.icon,
    this.title,
    required this.body,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accentFor(brightness);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.surfaceFor(brightness),
                border: Border.all(
                  color: AppColors.borderFor(brightness),
                  width: AppShapes.hairlineWidth,
                ),
              ),
              child: Icon(icon, size: AppIconSizes.hero, color: accent),
            ),
            if (title != null) ...[
              const SizedBox(height: AppSpacing.s20),
              Text(
                title!,
                textAlign: TextAlign.center,
                style: AppType.headline.copyWith(
                    color: AppColors.inkFor(brightness)),
              ),
            ],
            SizedBox(height: title != null ? AppSpacing.s6 : AppSpacing.s16),
            Text(
              body,
              textAlign: TextAlign.center,
              style: AppType.body.copyWith(
                color: AppColors.secondaryFor(brightness),
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.s16),
              OutlinedButton(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// News section label: small accent label above an ink heading, hairline
/// below the pair. News screens only.
class NewsSectionLabel extends StatelessWidget {
  final String label;
  final String heading;
  final Widget? trailing;

  const NewsSectionLabel({
    super.key,
    required this.label,
    required this.heading,
    this.trailing,
  });

  /// Heading-only variant (no red label line).
  const NewsSectionLabel.heading(this.heading, {super.key, this.trailing})
      : label = '';

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentFor(Theme.of(context).brightness);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label.isNotEmpty) ...[
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: accent,
            ),
          ),
          const SizedBox(height: AppSpacing.s2),
        ],
        Row(
          children: [
            Expanded(
              child: Text(heading, style: AppType.section),
            ),
            if (trailing != null) trailing!,
          ],
        ),
        const SizedBox(height: AppSpacing.s8),
        Container(
          height: 1,
          color: dark ? AppColors.darkHairline : AppColors.hairline,
        ),
      ],
    );
  }
}

/// Learning section label: plain ink 13px w800. Learning screens only.
class LearnSectionLabel extends StatelessWidget {
  final String text;
  final Widget? trailing;

  const LearnSectionLabel(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Staggered list entry: soft fade + 12px rise on the single motion
/// curve. Animate on first build only — callers pass index < 6 for the
/// stagger; rows beyond that render immediately.
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final int index;

  const FadeSlideIn({super.key, required this.child, this.index = 0});

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _a;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: AppMotion.standard);
    _a = CurvedAnimation(parent: _c, curve: AppMotion.curve);
    final delay = AppMotion.staggerDelay(widget.index);
    if (delay == Duration.zero) {
      _c.forward();
    } else {
      Timer(delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _a,
      builder: (context, child) => Opacity(
        opacity: _a.value,
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - _a.value)),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}

/// Skeleton placeholder — pulsing blocks, not a spinner.
class SkeletonBox extends StatefulWidget {
  final double height;
  final double? width;
  final double radius;

  const SkeletonBox({
    super.key,
    required this.height,
    this.width,
    this.radius = AppRadii.small,
  });

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Container(
        height: widget.height,
        width: widget.width,
        decoration: BoxDecoration(
          color: (dark ? AppColors.darkSurfaceSoft : AppColors.surfaceSoft)
              .withValues(alpha: 0.55 + 0.35 * _c.value),
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

extension AppStateStrings on AppState {
  Map<String, String> get strings => stringsFor(lang);
  // Remote-config text overrides (allowlisted keys only) win over
  // the bundled strings; an empty override means bundled.
  String t(String key) => uiConfig.textFor(key, lang) ?? strings[key] ?? key;
}

/// Opens a URL in the external browser. Returns false when the URL is
/// missing or cannot be launched.
Future<bool> openExternalUrl(String? url) async {
  if (url == null || url.trim().isEmpty) return false;
  final uri = Uri.tryParse(url.trim());
  if (uri == null) return false;
  if (!await canLaunchUrl(uri)) return false;
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}
