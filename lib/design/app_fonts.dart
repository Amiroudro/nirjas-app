/// Font resolution for Nirjas (2026-11-29) — the single source of
/// truth for which families the app renders in.
///
/// ENGLISH (default): Gelasio — Georgia's lawful stand-in
/// (Google Fonts, SIL OFL 1.1; the repo carries only the variable
/// font `Gelasio[wght].ttf`, declared in pubspec.yaml). Latin
/// letters, digits and punctuation render in Gelasio; Gelasio is
/// Latin-only, so Bengali glyphs fall through to the Bengali
/// fallback list. English HEADLINES stay Anek Bangla — the display
/// family is untouched by this file.
///
/// BENGALI (body): the reader's picker choice, default
/// 'NotoSansBengali' (the neutral default since the 2026-11-28
/// reskin — Rudro has NOT confirmed Lipishree as the default, so
/// the default stays put until he picks one). The picker offers
/// the 4 families in [NeoFonts.pickerFamilies] (Lipishree, Kalpana,
/// Atma, Noto Serif Bengali); [AppState.setBanglaFont] validates
/// against that list before calling [setBengaliFamily].
///
/// WHY a mutable resolver instead of a const: [AppType]/[NeoType]
/// body TextStyles used to carry an explicit
/// `fontFamily: 'NotoSansBengali'`, and an explicit family on a
/// TextStyle beats the theme family — changing ThemeData.fontFamily
/// alone would never have applied the Bengali choice. Body styles
/// now resolve through this file: their fontFamily is
/// [englishFamily] ('Gelasio') with
/// [bodyFontFamilyFallback] = [chosen Bengali family,
/// 'NotoSansBengali'], so Latin renders in Gelasio and Bengali in
/// the chosen face, per glyph, everywhere — without touching
/// every screen. Hind Siliguri stays OUT completely.
library;

/// Font families, resolved dynamically from the reader's Bengali
/// picker choice. [currentBengaliFamily] is mutable on purpose —
/// it is the font equivalent of [AppColors]'s active palette.
/// Tests reset it with [resetBengaliFamily] (and [AppState]
/// resets it on init when the stored value is unknown).
class AppFonts {
  /// English default family (Gelasio variable font, OFL).
  static const String englishFamily = 'Gelasio';

  /// Default Bengali body family (unchanged until the reader
  /// picks one in Settings).
  static const String defaultBengaliFamily = 'NotoSansBengali';

  static String _currentBengaliFamily = defaultBengaliFamily;

  /// The Bengali family body text renders in right now.
  static String get currentBengaliFamily => _currentBengaliFamily;

  /// Sets the Bengali body family. Callers validate [family]
  /// first ([AppState.setBanglaFont] checks [NeoFonts.isOffered]
  /// or the default); an unknown family is ignored, never stored.
  static void setBengaliFamily(String family) {
    if (family.isEmpty) return;
    _currentBengaliFamily = family;
  }

  /// Back to the default (test tearDown + unknown stored values).
  static void resetBengaliFamily() {
    _currentBengaliFamily = defaultBengaliFamily;
  }

  /// Fallback list for body TextStyles: the chosen Bengali family
  /// first, then the default (deduped when they are the same).
  /// Gelasio has no Bengali glyphs, so Bengali text falls through
  /// to this list; Latin stays in Gelasio.
  static List<String> get bodyFontFamilyFallback {
    if (_currentBengaliFamily == defaultBengaliFamily) {
      return const [defaultBengaliFamily];
    }
    return [_currentBengaliFamily, defaultBengaliFamily];
  }

  /// Fallback list for ThemeData: same list as the body styles.
  static List<String> get themeFontFamilyFallback =>
      bodyFontFamilyFallback;
}
