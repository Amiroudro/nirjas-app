/// Colour palettes for Nirjas (2026-11-29) — the single source of
/// truth for the Colour Theme picker in Profile / Settings.
///
/// 9 palettes: the neobrutalist default (the live app since the
/// 2026-11-28 reskin — it stays pixel-identical until the reader
/// picks another palette) plus the 8 palettes drafted in
/// `theme-font-feasibility-2026-11-28.md` §3 (hexes copied verbatim
/// from the doc's table; the doc's "Calm Brutal (control, current)"
/// is NOT the current app and is not listed here).
///
/// MAPPING — doc vocabulary → neobrutalist vocabulary (the doc
/// predates the reskin, so the two vocabularies are reconciled
/// here, once, instead of per screen):
/// * ground → canvas, surface → surface, ink → ink, muted → muted.
/// * sage → success fill, sky → info fill, sand → secondary fill,
///   blush → error fill. Correct is always the palette's sage fill
///   + ✓ + word; wrong is always the palette's blush fill + ✗ +
///   word, in every palette — never colour alone, never swapped.
/// * accent → the accent fill AND primaryDark (the palette's
///   signature colour; white text on it is ≥ 4.93:1 in every
///   palette — Rose 4.95:1 and Clay 4.93:1 are the tightest, do NOT
///   lighten those two accents).
/// * onAccent → white for the 8 drafted palettes, black for the
///   neobrutalist default (pink takes black text only, 7.17:1;
///   white on pink is 2.93:1).
/// * primary → the accent lightened toward white by the largest
///   multiple of 5% (capped at 20%) that keeps white text on it
///   ≥ 4.5:1. That gives 20% for Acid / Blueprint / Marker /
///   Violet / Carbon, 15% for Ink & cobalt, and 0% (= the accent
///   itself) for Rose & Clay, where any lightening breaks white
///   text. The neobrutalist entry keeps its own lighter primary
///   blue #3556D4 (white on it 6.12:1) — it is not derived.
/// * surfaceSoft → the ground mixed 6% toward black (a slightly
///   deeper tint of the ground; muted text on it stays ≥ 5.08:1
///   in every palette). The neobrutalist entry keeps its own
///   surfaceSoft #FFF3D6 — it is not derived.
/// * shadowTint → the doc §3 shadow column (the light hard shadow
///   is that tint, not ink-black). Neobrutalist default shadowTint
///   is black ink. Dark shadows stay cream offset outlines in all
///   palettes (a dark shadow is invisible on black).
/// * textAccent → the colour for accent TEXT on light. It is the
///   accent itself in 6 palettes — EXCEPT Rose & pistachio and
///   Clay & slate: the accent as text FAILS on the ground there
///   (Rose 4.21:1, Clay 4.01:1 — the doc measured accent/surface
///   only, where both pass: 4.68 / 4.53). Those two get a darker
///   textAccent: the accent darkened 10% toward black — Rose
///   #C21856 (5.02:1 on ground, 5.58:1 on surface), Clay #955439
///   (4.74:1 on ground, 5.36:1 on surface). Measured 2026-11-29
///   with a WCAG script; all other palettes' accent/ground:
///   Acid 8.29, Ink 5.75, Blueprint 10.36, Marker 6.91,
///   Violet 7.78, Carbon 13.56, neobrutalist 10.36.
/// * warning stays constant #FF9F1C (semantic amber) in every
///   palette. State TEXT colours (successText / errorText /
///   infoText) stay the neobrutalist dark tones (#245C36 /
///   #6E3F3B / #0B5E7A) in every palette — they pass on every
///   light ground. Dark category fills (darkSage / darkSky /
///   darkSand / darkBlush) stay the current deep tones in all
///   palettes (see [NeoColors]).
/// * DARK MODE (hard rule): themes recolour LIGHT only. Dark
///   ground/surface stay warm charcoal (M2: #121110 / #1B1916,
///   was AMOLED #000000); only the accent changes per palette,
///   using the doc §4 darkAccent values. Dark accent TEXT is
///   [darkTextAccent]: for the 8 palettes that IS the darkAccent
///   value (a light colour on charcoal); the neobrutalist default
///   keeps darkTextAccent = muted gold #E3C878 (11.50:1 on the
///   dark canvas) while its darkAccent is softened rose #E58AAA.
///   Carbon's darkAccent is a softened acid #C4CF7A (M2; was neon
///   #DDEB4E) — its near-black light accent would vanish on dark.
///
/// The neobrutalist entry references [NeoColors] constants
/// directly — one source of truth, no duplicated hexes. The 8
/// drafted palettes carry their doc hexes literally.
library;

import 'package:flutter/material.dart';

import 'neobrutalist_tokens.dart';

/// One colour palette: every token a screen or the theme builders
/// need, light + the dark accent. All `const` so the list below is
/// a compile-time constant.
class NirjasPalette {
  /// Stable id, persisted in SharedPreferences ('color_theme').
  final String id;

  /// Light tokens.
  final Color ground;
  final Color surface;
  final Color surfaceSoft;
  final Color ink;
  final Color muted;
  final Color primaryDark;
  final Color primary;
  final Color onPrimary;
  final Color secondary;
  final Color accent;
  final Color onAccent;
  final Color sage;
  final Color sky;
  final Color sand;
  final Color blush;

  /// Accent TEXT on light (see the file header: Rose & Clay are
  /// darker than their accent; the rest equal their accent).
  final Color textAccent;

  /// State text colours (constant dark tones in every palette).
  final Color successText;
  final Color errorText;
  final Color infoText;

  /// Light hard-shadow tint (doc §3 shadow column).
  final Color shadowTint;

  /// Dark mode: the accent fill on black, and accent TEXT on black.
  final Color darkAccent;
  final Color darkTextAccent;

  const NirjasPalette({
    required this.id,
    required this.ground,
    required this.surface,
    required this.surfaceSoft,
    required this.ink,
    required this.muted,
    required this.primaryDark,
    required this.primary,
    required this.onPrimary,
    required this.secondary,
    required this.accent,
    required this.onAccent,
    required this.sage,
    required this.sky,
    required this.sand,
    required this.blush,
    required this.textAccent,
    required this.successText,
    required this.errorText,
    required this.infoText,
    required this.shadowTint,
    required this.darkAccent,
    required this.darkTextAccent,
  });
}

/// The 9 palettes, neobrutalist default first. The default entry
/// references [NeoColors] directly; the other 8 use the doc §3/§4
/// hexes verbatim (see the file header for how `primary`,
/// `surfaceSoft` and `textAccent` were derived).
const List<NirjasPalette> nirjasPalettes = [
  NirjasPalette(
    id: 'neobrutalist',
    ground: NeoColors.canvas,
    surface: NeoColors.surface,
    surfaceSoft: NeoColors.surfaceSoft,
    ink: NeoColors.ink,
    muted: NeoColors.muted,
    primaryDark: NeoColors.primaryDark,
    primary: NeoColors.primary,
    onPrimary: NeoColors.onPrimaryDark,
    secondary: NeoColors.secondary,
    accent: NeoColors.accent,
    onAccent: NeoColors.onAccent,
    sage: NeoColors.success,
    sky: NeoColors.info,
    sand: NeoColors.secondary,
    blush: NeoColors.error,
    textAccent: NeoColors.primaryDark,
    successText: NeoColors.textSuccess,
    errorText: NeoColors.textError,
    infoText: NeoColors.textInfo,
    shadowTint: NeoColors.ink,
    darkAccent: NeoColors.darkAccent,
    darkTextAccent: NeoColors.darkTextAccent,
  ),
  NirjasPalette(
    id: 'acid-study',
    ground: Color(0xFFF1EDDB),
    surface: Color(0xFFFBF8EE),
    surfaceSoft: Color(0xFFE3DFCE),
    ink: Color(0xFF16211B),
    muted: Color(0xFF4C5A51),
    primaryDark: Color(0xFF1F4D2C),
    primary: Color(0xFF4C7156),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFFE4E94B),
    accent: Color(0xFF1F4D2C),
    onAccent: Color(0xFFFFFFFF),
    sage: Color(0xFFA8C6A4),
    sky: Color(0xFFA9C4D6),
    sand: Color(0xFFE4E94B),
    blush: Color(0xFFEFC9C0),
    textAccent: Color(0xFF1F4D2C),
    successText: NeoColors.textSuccess,
    errorText: NeoColors.textError,
    infoText: NeoColors.textInfo,
    shadowTint: Color(0xFFDDEB4E),
    darkAccent: Color(0xFF7FBF8A),
    darkTextAccent: Color(0xFF7FBF8A),
  ),
  NirjasPalette(
    id: 'ink-cobalt',
    ground: Color(0xFFE8EBEF),
    surface: Color(0xFFF7F9FB),
    surfaceSoft: Color(0xFFDADDE1),
    ink: Color(0xFF14181F),
    muted: Color(0xFF4B5563),
    primaryDark: Color(0xFF204ECF),
    primary: Color(0xFF4169D6),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFFF0D9A0),
    accent: Color(0xFF204ECF),
    onAccent: Color(0xFFFFFFFF),
    sage: Color(0xFFA9C6B8),
    sky: Color(0xFF7FA8E0),
    sand: Color(0xFFF0D9A0),
    blush: Color(0xFFEFC4B8),
    textAccent: Color(0xFF204ECF),
    successText: NeoColors.textSuccess,
    errorText: NeoColors.textError,
    infoText: NeoColors.textInfo,
    shadowTint: Color(0xFFC65A1E),
    darkAccent: Color(0xFF7FA8F0),
    darkTextAccent: Color(0xFF7FA8F0),
  ),
  NirjasPalette(
    id: 'rose-pistachio',
    ground: Color(0xFFF7EBDD),
    surface: Color(0xFFFDF8F0),
    surfaceSoft: Color(0xFFE8DDD0),
    ink: Color(0xFF211A17),
    muted: Color(0xFF5A4E46),
    primaryDark: Color(0xFFD81B60),
    // NOT lightened: white on the accent is 4.95:1 — any
    // lightening breaks white text (see the file header).
    primary: Color(0xFFD81B60),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFFF0DCA6),
    accent: Color(0xFFD81B60),
    onAccent: Color(0xFFFFFFFF),
    sage: Color(0xFFBFD8A8),
    sky: Color(0xFFB7D2E4),
    sand: Color(0xFFF0DCA6),
    blush: Color(0xFFF2B8C6),
    // Darker than the accent: #D81B60 as text is 4.21:1 on the
    // ground (fails); #C21856 is 5.02:1 on ground, 5.58:1 on
    // surface. Do NOT lighten the accent itself.
    textAccent: Color(0xFFC21856),
    successText: NeoColors.textSuccess,
    errorText: NeoColors.textError,
    infoText: NeoColors.textInfo,
    shadowTint: Color(0xFFA8C686),
    darkAccent: Color(0xFFF27BA8),
    darkTextAccent: Color(0xFFF27BA8),
  ),
  NirjasPalette(
    id: 'clay-slate',
    ground: Color(0xFFECE7E0),
    surface: Color(0xFFF8F5F0),
    surfaceSoft: Color(0xFFDED9D3),
    ink: Color(0xFF1E1B18),
    muted: Color(0xFF55504A),
    primaryDark: Color(0xFFA65D3F),
    // NOT lightened: white on the accent is 4.93:1 — any
    // lightening breaks white text (see the file header).
    primary: Color(0xFFA65D3F),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFFE3D3AC),
    accent: Color(0xFFA65D3F),
    onAccent: Color(0xFFFFFFFF),
    sage: Color(0xFFB3C0AC),
    sky: Color(0xFFA8B8C4),
    sand: Color(0xFFE3D3AC),
    blush: Color(0xFFDDBDB2),
    // Darker than the accent: #A65D3F as text is 4.01:1 on the
    // ground (fails); #955439 is 4.74:1 on ground, 5.36:1 on
    // surface. Do NOT lighten the accent itself.
    textAccent: Color(0xFF955439),
    successText: NeoColors.textSuccess,
    errorText: NeoColors.textError,
    infoText: NeoColors.textInfo,
    shadowTint: Color(0xFF5A6B7A),
    darkAccent: Color(0xFFD89A7C),
    darkTextAccent: Color(0xFFD89A7C),
  ),
  NirjasPalette(
    id: 'blueprint',
    ground: Color(0xFFE3E9EF),
    surface: Color(0xFFF4F7FA),
    surfaceSoft: Color(0xFFD5DBE1),
    ink: Color(0xFF101820),
    muted: Color(0xFF47525E),
    primaryDark: Color(0xFF14335C),
    primary: Color(0xFF435C7D),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFFEFE0AC),
    accent: Color(0xFF14335C),
    onAccent: Color(0xFFFFFFFF),
    sage: Color(0xFFA9C2B2),
    sky: Color(0xFF9FBEDD),
    sand: Color(0xFFEFE0AC),
    blush: Color(0xFFEFC6BC),
    textAccent: Color(0xFF14335C),
    successText: NeoColors.textSuccess,
    errorText: NeoColors.textError,
    infoText: NeoColors.textInfo,
    shadowTint: Color(0xFFE8EEF2),
    darkAccent: Color(0xFF6E97C4),
    darkTextAccent: Color(0xFF6E97C4),
  ),
  NirjasPalette(
    id: 'marker-red',
    ground: Color(0xFFF4F1EA),
    surface: Color(0xFFFCFAF5),
    surfaceSoft: Color(0xFFE5E3DC),
    ink: Color(0xFF1C1A18),
    muted: Color(0xFF524E48),
    primaryDark: Color(0xFFA31621),
    primary: Color(0xFFB5454D),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFFEFDFA8),
    accent: Color(0xFFA31621),
    onAccent: Color(0xFFFFFFFF),
    sage: Color(0xFF9FC2B8),
    sky: Color(0xFFA8C6D8),
    sand: Color(0xFFEFDFA8),
    blush: Color(0xFFEFC0B8),
    textAccent: Color(0xFFA31621),
    successText: NeoColors.textSuccess,
    errorText: NeoColors.textError,
    infoText: NeoColors.textInfo,
    shadowTint: Color(0xFF1E7A6E),
    darkAccent: Color(0xFFE06A6E),
    darkTextAccent: Color(0xFFE06A6E),
  ),
  NirjasPalette(
    id: 'violet-press',
    ground: Color(0xFFEDE6F2),
    surface: Color(0xFFF8F5FB),
    surfaceSoft: Color(0xFFDFD8E3),
    ink: Color(0xFF1B1620),
    muted: Color(0xFF504A58),
    primaryDark: Color(0xFF5B2D8E),
    primary: Color(0xFF7C57A5),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFFEEDFA8),
    accent: Color(0xFF5B2D8E),
    onAccent: Color(0xFFFFFFFF),
    sage: Color(0xFFB4D2A4),
    sky: Color(0xFFA9BEE0),
    sand: Color(0xFFEEDFA8),
    blush: Color(0xFFEFC2C8),
    textAccent: Color(0xFF5B2D8E),
    successText: NeoColors.textSuccess,
    errorText: NeoColors.textError,
    infoText: NeoColors.textInfo,
    shadowTint: Color(0xFF7FB069),
    darkAccent: Color(0xFFA67FD0),
    darkTextAccent: Color(0xFFA67FD0),
  ),
  NirjasPalette(
    id: 'carbon',
    ground: Color(0xFFE3E3E3),
    surface: Color(0xFFF5F5F5),
    surfaceSoft: Color(0xFFD5D5D5),
    ink: Color(0xFF111111),
    muted: Color(0xFF555555),
    primaryDark: Color(0xFF1A1A1A),
    primary: Color(0xFF484848),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFFDDEB4E),
    accent: Color(0xFF1A1A1A),
    onAccent: Color(0xFFFFFFFF),
    sage: Color(0xFFCFCFCF),
    sky: Color(0xFFC4C4C4),
    sand: Color(0xFFDDEB4E),
    blush: Color(0xFFD8D8D8),
    textAccent: Color(0xFF1A1A1A),
    successText: NeoColors.textSuccess,
    errorText: NeoColors.textError,
    infoText: NeoColors.textInfo,
    shadowTint: Color(0xFFDDEB4E),
    // The acid becomes the accent in dark mode — the near-black
    // light accent would vanish on charcoal (doc §4). M2:
    // softened from neon #DDEB4E; 11.27:1 on the dark canvas,
    // black text on it 12.55:1.
    darkAccent: Color(0xFFC4CF7A),
    darkTextAccent: Color(0xFFC4CF7A),
  ),
];

/// The default palette id (the neobrutalist default).
const String defaultPaletteId = 'neobrutalist';

/// Lookup by id; unknown / stale ids fall back to the neobrutalist
/// default (a stored id from an older build must never break the
/// theme).
NirjasPalette paletteById(String? id) {
  for (final p in nirjasPalettes) {
    if (p.id == id) return p;
  }
  return nirjasPalettes.first;
}

/// True when [id] names one of the 9 palettes.
bool isKnownPaletteId(String? id) =>
    nirjasPalettes.any((p) => p.id == id);

// --- Active palette (mutable, app-wide) ---------------------------
/// The palette the app renders in right now. Default is the
/// neobrutalist palette. [AppState.setColorTheme] writes it
/// (persisted) and notifies, so the shell rebuilds and every
/// screen re-themes live; [AppColors] reads it for every token.
/// Tests that switch it MUST reset it in tearDown
/// ([resetActivePalette]) — the static default must always be
/// neobrutalist so existing tests are unaffected. This holder
/// lives here (not in [AppColors]) so [AppState] can write it
/// without importing the widget layer.
NirjasPalette _activePalette = nirjasPalettes.first;

/// The active palette.
NirjasPalette get activePalette => _activePalette;

/// Sets the active palette (no notify — the caller notifies).
void setActivePalette(NirjasPalette palette) {
  _activePalette = palette;
}

/// Sets the active palette by id (unknown → default).
void setActivePaletteById(String id) {
  _activePalette = paletteById(id);
}

/// Back to the neobrutalist default (test tearDown).
void resetActivePalette() {
  _activePalette = nirjasPalettes.first;
}
