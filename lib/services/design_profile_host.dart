/// Host wiring between AppState appearance and design profiles
/// (M3). The engine stays decoupled from palettes/fonts; this
/// file supplies the real allowlists, the shipped-default
/// appearance, and the two directions of the ownership rule:
///
/// * picker edit → active profile (fork if default), prefs
///   remain the rollback mirror;
/// * profile activation → AppState applies the snapshot exact.
library;

import '../design/app_fonts.dart';
import '../design/neobrutalist_tokens.dart';
import '../design/theme_palettes.dart';
import '../state/app_state.dart';
import '../ui_engine/ui_engine.dart';

/// Palette ids a profile may name.
Set<String> get designPaletteIds => {for (final p in nirjasPalettes) p.id};

/// Bengali font families a profile may name (default + picker).
Set<String> get designFontFamilies => {
      AppFonts.defaultBengaliFamily,
      ...NeoFonts.pickerFamilies,
    };

/// The shipped-default appearance (approved original).
const UiAppearance shippedDefaultAppearance = UiAppearance(
  paletteId: defaultPaletteId,
  banglaFont: AppFonts.defaultBengaliFamily,
  themeMode: 'system',
  fontScale: 1.0,
  compactDensity: false,
  rememberPresentation: 'mosaic',
);

/// Wires [controller] to [state]. Call once at boot, before
/// `controller.ensureLoaded()`, so migration validates against
/// the real allowlists and activation applies immediately.
void wireDesignProfiles(AppState state, UiProfileController controller) {
  controller.paletteIds = designPaletteIds;
  controller.fontFamilies = designFontFamilies;
  controller.defaultAppearance = shippedDefaultAppearance;
  controller.onAppearanceActivated = state.applyDesignAppearance;
  state.onAppearanceEdited = (edit) => controller.updateAppearanceField(
        paletteId: edit.paletteId,
        banglaFont: edit.banglaFont,
        themeMode: edit.themeMode,
        fontScale: edit.fontScale,
        compactDensity: edit.compactDensity,
        rememberPresentation: edit.rememberPresentation,
      );
}
