/// Neobrutalist tokens — Figma community kit
/// "140+ Neobrutalist Components - Design System"
/// (https://www.figma.com/design/6Xaxp485HOFM0J6qRyRR7v/ — public
/// community file, view-only; transcribed 2026-11-28, nothing
/// downloaded or copied from it).
///
/// The kit is a COMPONENT LIBRARY, not app screens: this file
/// transcribes its design language (palette, type scale, spacing,
/// borders, hard shadows) into Dart. Screens are reskinned from
/// these tokens by the widget agents; no layout is copied.
///
/// What the kit itself states (token sheet
/// `neobrutalist-figma-tokens.md`):
/// * pale cream canvas; Primary Dark #23318c; Secondary #ffcd29;
///   Accent #ff5c8d; Error #e78151; Info #4cc9f0; black text,
///   borders and shadows; thick 2–3px borders, mostly sharp
///   corners with occasional rounded pills, flat bright fills,
///   hard offset solid-black shadows with NO blur; pressed state
///   drops the shadow.
/// * Type: Display XL 96/800, Display L 72/800, Heading 1 60/700,
///   Heading 4 30, Body Large 18, Body Regular 16, Body Small 14,
///   Caption 12; plus Overline / Button / Link / mono; weights
///   300–900.
///
/// What the kit does NOT expose in guest view (no hexes given):
/// the lighter primary blue, the success green, the warning hue
/// and the grey 100–900 values. Those below are CHOSEN to match
/// the kit's language and to pass WCAG 4.5:1 as text pairings —
/// primary #3556D4 (white on it 6.12:1), success #2FA84F (black
/// on it 6.83:1), warning #FF9F1C (black on it 10.23:1), grey
/// scale 100–900 in Material-style steps. If Rudro ever supplies
/// the kit's exact values, swap these four lines only.
///
/// Contrast (measured 2026-11-28, WCAG; full table in the build
/// report — every shipping text pairing is ≥ 4.5:1):
/// * Light: black ink on cream canvas 19.57:1, on white surface
///   21.00:1; muted #4D4D4D on canvas 7.88:1.
/// * Bright fills take BLACK text in light mode — white fails on
///   every one (secondary 1.50:1, accent 2.93:1, error 2.74:1,
///   info 1.92:1, success 3.07:1). Black passes on all of them
///   (7.17–14.02:1). White text is reserved for Primary Dark
///   #23318C (11.11:1) and the lighter primary #3556D4 (6.12:1).
/// * Accent PINK is therefore fill-only, never text: pink text on
///   cream is 2.93:1. Accent TEXT is Primary Dark on light
///   (10.36:1 on canvas) and Secondary yellow on black in dark
///   (14.02:1). See [NeoColors.textAccentFor].
/// * Dark (M2, 2026-12-18 — softened from AMOLED): warm charcoal
///   canvas #121110, elevated surface #1B1916, soft-cream ink
///   #F2EAD8 (15.75:1 on canvas, 14.65:1 on surface); muted
///   #B8B2A6 (8.94:1 / 8.32:1). Accent/text/state hues are
///   desaturated versions of the light hues (muted gold text
///   accent #E3C878, 11.50:1 on canvas) so dark mode reads as a
///   dark newspaper, not neon on black. Dark category
///   fills are DEEP tones (darkSage #245C36, darkSky #24486B,
///   darkSand #6B5F2E, darkBlush #6E3F3B) so the cream ink text
///   the blocks already use still passes (5.93–8.84:1) — bright
///   fills with cream text would fail (1.4–2.9:1). The bright
///   accents themselves stay bright in dark mode, with black text
///   on them (7.17–14.02:1). Black hard shadows are invisible on
///   a black ground, so dark shadows are cream offset outlines
///   ([NeoColors.darkShadow]).
library;

import 'package:flutter/material.dart';

import 'app_fonts.dart';
import 'theme_palettes.dart';

/// The neobrutalist palette. Every value is a `const` so screens,
/// the theme builders and the shape engine all read the same token.
class NeoColors {
  // --- Light theme ---------------------------------------------------
  /// Pale cream canvas (the kit's background).
  static const Color canvas = Color(0xFFFFF6E5);

  /// Card / dialog / input surface: white, so cards pop off cream.
  static const Color surface = Color(0xFFFFFFFF);

  /// Soft surface: pale cream tint for learning surfaces.
  static const Color surfaceSoft = Color(0xFFFFF3D6);

  /// Text, borders and shadows: pure black (the kit's ink).
  static const Color ink = Color(0xFF000000);

  /// Secondary text: warm dark grey. 7.88:1 on canvas, 8.45:1 on
  /// surface — comfortably above 4.5:1.
  static const Color muted = Color(0xFF4D4D4D);

  /// Primary Dark (kit): deep blue. Primary buttons, links, accent
  /// text. White text on it is 11.11:1; black text is 1.89:1 —
  /// never put black text on it.
  static const Color primaryDark = Color(0xFF23318C);

  /// Lighter primary blue (kit value not exposed — chosen, see file
  /// header). White text on it is 6.12:1.
  static const Color primary = Color(0xFF3556D4);

  /// Secondary (kit): bright yellow. Black text on it 14.02:1;
  /// white text 1.50:1 — black text only.
  static const Color secondary = Color(0xFFFFCD29);

  /// Accent (kit): pink. Black text on it 7.17:1; white 2.93:1 —
  /// black text only, and NEVER pink text on a light ground.
  static const Color accent = Color(0xFFFF5C8D);

  /// Error (kit): orange-red. Black text 7.66:1; white 2.74:1.
  static const Color error = Color(0xFFE78151);

  /// Info (kit): sky blue. Black text 10.92:1; white 1.92:1.
  static const Color info = Color(0xFF4CC9F0);

  /// Success green (kit value not exposed — chosen). Black text
  /// 6.83:1; white 3.07:1.
  static const Color success = Color(0xFF2FA84F);

  /// Warning (kit value not exposed — chosen). Black text 10.23:1.
  static const Color warning = Color(0xFFFF9F1C);

  /// Grey scale 100–900 (kit values not exposed — chosen in
  /// Material-style steps). Grey 700 #616161 is 5.77:1 on canvas,
  /// so it is the lightest grey ever used for text on light.
  static const Color grey100 = Color(0xFFF5F5F5);
  static const Color grey200 = Color(0xFFEEEEEE);
  static const Color grey300 = Color(0xFFE0E0E0);
  static const Color grey400 = Color(0xFFBDBDBD);
  static const Color grey500 = Color(0xFF9E9E9E);
  static const Color grey600 = Color(0xFF757575);
  static const Color grey700 = Color(0xFF616161);
  static const Color grey800 = Color(0xFF424242);
  static const Color grey900 = Color(0xFF212121);

  // --- Text colours that are NOT the fill colours --------------------
  // A fill that is readable with black text is usually unreadable
  // AS text (e.g. pink text on cream is 2.93:1). These are the
  // darker text versions of the same hues.

  /// Accent text, light: Primary Dark on cream 10.36:1.
  static const Color textAccent = primaryDark;

  /// Success text, light: deep green on cream 7.36:1 (also the
  /// dark sage fill — one value, two jobs, like the old guide).
  static const Color textSuccess = Color(0xFF245C36);

  /// Error text, light: deep brick on cream 8.03:1.
  static const Color textError = Color(0xFF6E3F3B);

  /// Info text, light: deep teal-blue on cream 6.76:1.
  static const Color textInfo = Color(0xFF0B5E7A);

  // --- Dark theme (M2 softened charcoal, 2026-12-18) -----------------
  // Was true-black AMOLED (#000000 canvas+surface, cream borders,
  // neon-yellow text accent): contrast passed but every surface
  // shouted at one volume and canvas/surface were indistinguishable.
  // Now canvas < surface < surfaceSoft is a real elevation ladder
  // and the hues are desaturated; every text pairing below was
  // re-measured (WCAG) against BOTH canvas and surface.
  /// Dark canvas: warm charcoal. Soft-cream ink on it 15.75:1.
  static const Color darkCanvas = Color(0xFF121110);

  /// Dark surface (blocks, dialogs, inputs): one step above the
  /// canvas so flat blocks read without a shadow. Ink 14.65:1.
  static const Color darkSurface = Color(0xFF1B1916);

  /// Dark soft/elevated surface (learning surfaces, sheets):
  /// ink on it 13.38:1, muted 7.60:1.
  static const Color darkSurfaceSoft = Color(0xFF24211D);

  /// Dark ink / borders: soft cream (was #FFF6E5 at full shout).
  /// 15.75:1 on canvas, 14.65:1 on surface.
  static const Color darkInk = Color(0xFFF2EAD8);

  /// Dark muted: warm grey. 8.94:1 on canvas, 8.32:1 on surface.
  static const Color darkMuted = Color(0xFFB8B2A6);

  /// Dark category fills are DEEP tones (see file header): the
  /// blocks already put cream ink text on them, and bright fills
  /// with cream text fail. Cream on these is 5.93–8.84:1.
  static const Color darkSage = Color(0xFF245C36);
  static const Color darkSky = Color(0xFF24486B);
  static const Color darkSand = Color(0xFF6B5F2E);
  static const Color darkBlush = Color(0xFF6E3F3B);

  /// Dark accent FILL: the pink, desaturated toward rose so it
  /// stops glowing on charcoal. Black text on it 8.55:1; as a
  /// non-text accent on canvas 7.68:1. (Light accent unchanged.)
  static const Color darkAccent = Color(0xFFE58AAA);

  /// Dark secondary fill: muted gold instead of signal yellow.
  /// Black text on it 12.80:1.
  static const Color darkSecondary = Color(0xFFE3C878);
  static const Color darkInfo = Color(0xFF7FB8CC);
  static const Color darkError = Color(0xFFD98E6A);
  static const Color darkSuccess = Color(0xFF6FBF7F);
  static const Color darkWarning = Color(0xFFE0A458);

  /// Dark accent text: muted gold, 11.50:1 on canvas, 10.69:1 on
  /// surface (was signal yellow #FFCD29 at 14.02:1 on black).
  static const Color darkTextAccent = darkSecondary;

  /// Dark success text: softened green, 8.47:1 on canvas.
  static const Color darkTextSuccess = darkSuccess;

  /// Dark error text: softened terracotta, 7.21:1 on canvas.
  static const Color darkTextError = darkError;

  /// Dark info text: softened sky, 8.65:1 on canvas.
  static const Color darkTextInfo = darkInfo;

  /// Dark hard shadow: warm taupe, not full cream. A black shadow
  /// is invisible on a dark ground; the taupe offset still reads
  /// as an outline (10.94:1 against canvas as a UI element) but
  /// no longer competes with the text ink.
  static const Color darkShadow = Color(0xFFCFC4B0);

  /// Text on a [fill]: black on every bright fill, white on
  /// Primary Dark / deep tones. The 0.25 luminance cut matches
  /// every kit fill (verified: accent 0.31 → black, primaryDark
  /// 0.04 → white, success 0.29 → black). Prefer the explicit
  /// `onX` constants below for the named fills; use this only for
  /// fills a screen builds dynamically.
  static Color textOn(Color fill) =>
      fill.computeLuminance() > 0.25 ? ink : const Color(0xFFFFFFFF);

  /// Explicit on-fill text colours (all ≥ 4.5:1, measured).
  static const Color onPrimaryDark = Color(0xFFFFFFFF);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color onSecondary = Color(0xFF000000);
  static const Color onAccent = Color(0xFF000000);
  static const Color onError = Color(0xFF000000);
  static const Color onInfo = Color(0xFF000000);
  static const Color onSuccess = Color(0xFF000000);
  static const Color onWarning = Color(0xFF000000);

  /// Accent TEXT for the current brightness: Primary Dark on light
  /// (10.36:1 on canvas), muted gold on dark (11.50:1 on canvas).
  /// Pink is fill-only — never text.
  static Color textAccentFor(Brightness b) =>
      b == Brightness.dark ? darkTextAccent : textAccent;

  /// Primary FILL for the current brightness: Primary Dark in both
  /// themes (white text 11.11:1 either way).
  static Color primaryFor(Brightness b) => primaryDark;

  /// Text on a primary fill: white in both themes.
  static Color onPrimaryFor(Brightness b) => onPrimaryDark;

  static Color successTextFor(Brightness b) =>
      b == Brightness.dark ? darkTextSuccess : textSuccess;
  static Color errorTextFor(Brightness b) =>
      b == Brightness.dark ? darkTextError : textError;
  static Color infoTextFor(Brightness b) =>
      b == Brightness.dark ? darkTextInfo : textInfo;

  static Color inkFor(Brightness b) => b == Brightness.dark ? darkInk : ink;
  static Color mutedFor(Brightness b) =>
      b == Brightness.dark ? darkMuted : muted;
  static Color canvasFor(Brightness b) =>
      b == Brightness.dark ? darkCanvas : canvas;
  static Color surfaceFor(Brightness b) =>
      b == Brightness.dark ? darkSurface : surface;
  static Color surfaceSoftFor(Brightness b) =>
      b == Brightness.dark ? darkSurfaceSoft : surfaceSoft;

  /// Border colour for the current brightness: solid black on
  /// light, solid cream on dark (the kit's thick borders).
  static Color borderFor(Brightness b) => b == Brightness.dark ? darkInk : ink;

  /// Hard-shadow colour for the current brightness: black on
  /// light, cream on dark (offset outline — see [darkShadow]).
  static Color shadowFor(Brightness b) =>
      b == Brightness.dark ? darkShadow : ink;
}

/// Light + dark [ColorScheme]s built from a palette.
///
/// Light: primary = the palette's primaryDark (white text),
/// secondary = the palette's sand fill (black text — every sand
/// is light), tertiary = the palette accent (the palette's
/// onAccent text), error = the palette blush fill (black text).
/// Dark: warm-charcoal ground/surface in every palette (M2);
/// primary stays the fixed Primary Dark blue and secondary the
/// muted gold; only tertiary (the accent) follows the palette's
/// darkAccent, with black text on it.
///
/// [light]/[dark] are the neobrutalist-default schemes (kept for
/// callers that do not pass a palette); builders that know the
/// active palette use [lightFor]/[darkFor].
class NeoColorSchemes {
  static ColorScheme lightFor(NirjasPalette palette) => ColorScheme.light(
        primary: palette.primaryDark,
        onPrimary: palette.onPrimary,
        secondary: palette.secondary,
        onSecondary: NeoColors.textOn(palette.secondary),
        tertiary: palette.accent,
        onTertiary: palette.onAccent,
        surface: palette.surface,
        onSurface: palette.ink,
        surfaceContainerLow: palette.surfaceSoft,
        surfaceContainer: palette.ground,
        error: palette.blush,
        onError: NeoColors.textOn(palette.blush),
      );

  static ColorScheme darkFor(NirjasPalette palette) => ColorScheme.dark(
        primary: NeoColors.primaryDark,
        onPrimary: NeoColors.onPrimaryDark,
        secondary: NeoColors.darkSecondary,
        onSecondary: NeoColors.onSecondary,
        tertiary: palette.darkAccent,
        onTertiary: NeoColors.onAccent,
        surface: NeoColors.darkSurface,
        onSurface: NeoColors.darkInk,
        surfaceContainerLow: NeoColors.darkSurfaceSoft,
        surfaceContainer: NeoColors.darkCanvas,
        error: NeoColors.error,
        onError: NeoColors.onError,
      );

  /// The neobrutalist-default schemes.
  static ColorScheme get light => lightFor(nirjasPalettes.first);
  static ColorScheme get dark => darkFor(nirjasPalettes.first);
}

/// Spacing — the kit's 4pt scale, plus the component spacing the
/// kit's buttons / inputs / chips / cards use. The app's existing
/// [AppSpacing] values (4–48) already match this scale; these are
/// the neobrutalist names for the same steps, so either reads the
/// same numbers.
class NeoSpacing {
  /// Micro step: rule gaps, icon-to-label inside a tag. Never a
  /// layout gap between blocks.
  static const double s2 = 2;
  static const double s4 = 4;
  static const double s8 = 8;

  /// Optical half-steps (M2): component-internal padding/gaps only
  /// (tag insets, label-to-rule), where a full 4pt step is visibly
  /// too much or too little. Layout spacing stays on the 4pt scale.
  static const double s6 = 6;
  static const double s10 = 10;
  static const double s14 = 14;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s28 = 28;
  static const double s32 = 32;
  static const double s48 = 48;
  static const double s64 = 64;

  /// Screen side padding / gap between blocks.
  static const double screen = 16;

  /// Gap between sections.
  static const double sectionGap = 24;

  /// Inside a card / block.
  static const double cardPadding = 16;

  /// Button padding: 16 horizontal / 12 vertical, min height 48.
  static const double buttonPaddingH = 16;
  static const double buttonPaddingV = 12;
  static const double buttonMinHeight = 48;

  /// Chip padding: 12 horizontal / 8 vertical.
  static const double chipPaddingH = 12;
  static const double chipPaddingV = 8;

  /// Input padding: 16 horizontal / 14 vertical.
  static const double inputPaddingH = 16;
  static const double inputPaddingV = 14;

  /// The kit's border weights: 2px is the standard stroke,
  /// 3px is the emphasis / focus stroke. Both are inside the
  /// kit's 2–3px range.
  static const double borderWidth = 2;
  static const double borderWidthEmphasis = 3;

  /// Hard-shadow offsets: small 2, default 3, large 5 (hero only).
  static const double shadowSmall = 2;
  static const double shadowDefault = 3;
  static const double shadowLarge = 5;
}

/// Hard offset shadows — the kit's signature. Solid colour, offset
/// down-right, NO blur (`blurRadius` defaults to 0 and must stay
/// 0), no spread. Light shadows are black; dark shadows are cream
/// offset outlines (a black shadow is invisible on black).
class NeoShadows {
  /// One hard shadow at [offset] in [color].
  static List<BoxShadow> hard({
    double offset = NeoSpacing.shadowDefault,
    required Color color,
  }) =>
      [
        BoxShadow(color: color, offset: Offset(offset, offset)),
      ];

  /// The hard shadow for this brightness: black on light, cream on
  /// dark. [offset] 2 = small, 3 = default, 5 = hero only. [color]
  /// overrides the shadow colour — the shape system passes the
  /// active palette's shadow tint on light (see
  /// [AppColors.shadowColorFor]); without it the kit default
  /// (black / cream) is used.
  static List<BoxShadow> hardFor(
    Brightness brightness, {
    double offset = NeoSpacing.shadowDefault,
    Color? color,
  }) =>
      hard(offset: offset, color: color ?? NeoColors.shadowFor(brightness));

  /// Pressed state: the shadow disappears (and the widget
  /// translates down-right by the shadow offset — that half is the
  /// pressing widget's job, 90ms, see AppMotion.press).
  static const List<BoxShadow> pressed = [];

  /// Light const lists (for const contexts that cannot call
  /// [hardFor]).
  static const List<BoxShadow> small = [
    BoxShadow(color: NeoColors.ink, offset: Offset(2, 2)),
  ];
  static const List<BoxShadow> defaults = [
    BoxShadow(color: NeoColors.ink, offset: Offset(3, 3)),
  ];
  static const List<BoxShadow> large = [
    BoxShadow(color: NeoColors.ink, offset: Offset(5, 5)),
  ];

  /// Dark const lists: cream offset outlines.
  static const List<BoxShadow> smallDark = [
    BoxShadow(color: NeoColors.darkShadow, offset: Offset(2, 2)),
  ];
  static const List<BoxShadow> defaultsDark = [
    BoxShadow(color: NeoColors.darkShadow, offset: Offset(3, 3)),
  ];
  static const List<BoxShadow> largeDark = [
    BoxShadow(color: NeoColors.darkShadow, offset: Offset(5, 5)),
  ];
}

/// Type scale — the kit's scale, transcribed verbatim where the kit
/// gives numbers. Display family is AnekBangla (kept as the display
/// font); body family is Noto Sans Bengali (the neutral default —
/// Rudro has NOT confirmed Lipishree as the default, so it stays a
/// picker option only). Bangla line height is 1.7 for body text;
/// display lines are tight (1.05–1.2). No letter-spacing on body
/// text (it breaks Bengali conjuncts); overline/button styles,
/// which are Latin-first, carry the kit's tracking.
///
/// NOTE on sizes: 96/72/60 are HERO sizes — one display line per
/// screen at most. The app's running text keeps its existing sizes
/// (AppType.body 16 etc.); these styles are for the reskin agents
/// to use where the kit intends a display treatment, not a
/// find-replace of every headline.
class NeoType {
  static const String displayFamily = 'AnekBangla';
  static const String bodyFamily = 'NotoSansBengali';
  static const List<String> fontFamilyFallback = ['NotoSansBengali'];

  /// Display XL 96/800 (kit). Hero numbers / splash wordmark only.
  static const TextStyle displayXL = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 96,
    height: 1.05,
    fontWeight: FontWeight.w800,
  );

  /// Display L 72/800 (kit). The one hero figure per screen.
  static const TextStyle displayL = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 72,
    height: 1.05,
    fontWeight: FontWeight.w800,
  );

  /// Heading 1 60/700 (kit).
  static const TextStyle heading1 = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 60,
    height: 1.1,
    fontWeight: FontWeight.w700,
  );

  /// Heading 2 48/700 (kit scale step between H1 and H4).
  static const TextStyle heading2 = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 48,
    height: 1.15,
    fontWeight: FontWeight.w700,
  );

  /// Heading 3 36/700 (kit scale step between H2 and H4).
  static const TextStyle heading3 = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 36,
    height: 1.2,
    fontWeight: FontWeight.w700,
  );

  /// Heading 4 30/700 (kit).
  static const TextStyle heading4 = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 30,
    height: 1.25,
    fontWeight: FontWeight.w700,
  );

  /// Body Large 18/400 (kit). A getter, not a const: the family
  /// resolves through [AppFonts] — English in Gelasio, Bengali in
  /// the reader's chosen face (see `lib/design/app_fonts.dart`).
  /// Display styles below stay const (Anek Bangla, fixed).
  static TextStyle get bodyLarge => TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 18,
        height: 1.7,
        fontWeight: FontWeight.w400,
      );

  /// Body Regular 16/400 (kit).
  static TextStyle get body => TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 16,
        height: 1.7,
        fontWeight: FontWeight.w400,
      );

  /// Body Small 14/400 (kit).
  static TextStyle get bodySmall => TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 14,
        height: 1.6,
        fontWeight: FontWeight.w400,
      );

  /// Caption 12/400 (kit).
  static TextStyle get caption => TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 12,
        height: 1.5,
        fontWeight: FontWeight.w400,
      );

  /// Overline (kit): 12/700, uppercase, tracked. Latin-first —
  /// do not apply to Bengali text (tracking breaks conjuncts).
  static TextStyle get overline => TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 12,
        height: 1.4,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
      );

  /// Button (kit): 15/700.
  static TextStyle get button => TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 15,
        height: 1.4,
        fontWeight: FontWeight.w700,
      );

  /// Link (kit): 16/700, underlined.
  static TextStyle get link => TextStyle(
        fontFamily: AppFonts.englishFamily,
        fontFamilyFallback: AppFonts.bodyFontFamilyFallback,
        fontSize: 16,
        height: 1.7,
        fontWeight: FontWeight.w700,
        decoration: TextDecoration.underline,
      );

  /// Monospace / code (kit): no bundled mono family — the system
  /// monospace renders it. Never carries Bengali.
  static const TextStyle mono = TextStyle(
    fontFamily: 'monospace',
    fontSize: 14,
    height: 1.6,
    fontWeight: FontWeight.w400,
  );

  /// The kit scale as a [TextTheme] (colours resolved per
  /// brightness by the caller — this theme carries sizes only,
  /// exactly like [AppType]).
  static TextTheme textTheme(Brightness brightness) {
    final ink = NeoColors.inkFor(brightness);
    final muted = NeoColors.mutedFor(brightness);
    return TextTheme(
      displayLarge: displayXL.copyWith(color: ink),
      displayMedium: displayL.copyWith(color: ink),
      displaySmall: heading1.copyWith(color: ink),
      headlineLarge: heading2.copyWith(color: ink),
      headlineMedium: heading3.copyWith(color: ink),
      headlineSmall: heading4.copyWith(color: ink),
      titleLarge: heading4.copyWith(color: ink),
      titleMedium: bodyLarge.copyWith(color: ink),
      titleSmall: body.copyWith(color: ink),
      bodyLarge: bodyLarge.copyWith(color: ink),
      bodyMedium: body.copyWith(color: ink),
      bodySmall: bodySmall.copyWith(color: ink),
      labelLarge: button.copyWith(color: ink),
      labelMedium: overline.copyWith(color: ink),
      labelSmall: caption.copyWith(color: muted),
    );
  }
}

/// Fonts — the picker set Rudro chose (2026-11-28), plus the two
/// fixed families. All bundled in `assets/fonts/`, offline-first;
/// no `google_fonts`, no network loading.
///
/// * Display (fixed): AnekBangla 600/800 — headings, wordmark.
/// * Body (fixed default): NotoSansBengali 400/700 — neutral
///   default. Rudro has NOT confirmed Lipishree as the default.
/// * Picker (user-chosen): Lipishree 400, Kalpana 400, Atma
///   400/700, NotoSerifBengali 400 (variable font file, default
///   instance Regular) + 700. The picker UI itself is still to be
///   wired — these families are declared in pubspec.yaml so it can
///   offer them; see [pickerFamilies].
class NeoFonts {
  static const String displayFamily = 'AnekBangla';
  static const String bodyFamily = 'NotoSansBengali';

  /// The four picker families, in picker order.
  static const List<String> pickerFamilies = [
    'Lipishree',
    'Kalpana',
    'Atma',
    'NotoSerifBengali',
  ];

  /// Display labels for the picker.
  static const Map<String, String> pickerLabels = {
    'Lipishree': 'Lipishree',
    'Kalpana': 'Kalpana',
    'Atma': 'Atma',
    'NotoSerifBengali': 'Noto Serif Bengali',
  };

  /// Is [family] one of the offered picker families (or the fixed
  /// body/display families)? Guards the picker against a stale
  /// saved preference naming a removed font (e.g. Hind Siliguri,
  /// removed 2026-11-28 — Rudro dislikes it).
  static bool isOffered(String family) =>
      pickerFamilies.contains(family) ||
      family == displayFamily ||
      family == bodyFamily;
}
