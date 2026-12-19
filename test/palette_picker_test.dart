/// Colour theme picker tests (2026-11-29).
///
/// * Unit: every palette resolves its tokens (light ground /
///   surface / ink / accent + dark accent) as specified in
///   theme-font-feasibility-2026-11-28.md §3/§4; unknown ids fall
///   back to the neobrutalist default; accent-as-text contrast is
///   measured (Rose & Clay need their darker textAccent).
/// * Persistence: setColorTheme persists and reloads.
/// * Widget: switching the palette re-themes a pumped Home/Today
///   screen (scaffold background + primary colour change).
///
/// Tests that switch the active palette reset it in tearDown —
/// the static default must always be neobrutalist so existing
/// tests are unaffected.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/design/neobrutalist_tokens.dart';
import 'package:nirjas/design/theme_palettes.dart';
import 'package:nirjas/screens/home_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    AppColors.resetPalette();
  });

  group('palette data', () {
    test('9 palettes, neobrutalist first and default', () {
      expect(nirjasPalettes.length, 9);
      expect(nirjasPalettes.first.id, 'neobrutalist');
      expect(defaultPaletteId, 'neobrutalist');
      expect(paletteById(null).id, 'neobrutalist');
      expect(paletteById('no-such-palette').id, 'neobrutalist');
      expect(isKnownPaletteId('rose-pistachio'), isTrue);
      expect(isKnownPaletteId('no-such-palette'), isFalse);
      final ids = nirjasPalettes.map((p) => p.id).toSet();
      expect(ids.length, 9, reason: 'palette ids must be unique');
    });

    test('neobrutalist entry references NeoColors (one source of truth)', () {
      final p = paletteById('neobrutalist');
      expect(p.ground, NeoColors.canvas);
      expect(p.surface, NeoColors.surface);
      expect(p.surfaceSoft, NeoColors.surfaceSoft);
      expect(p.ink, NeoColors.ink);
      expect(p.muted, NeoColors.muted);
      expect(p.primaryDark, NeoColors.primaryDark);
      expect(p.primary, NeoColors.primary);
      expect(p.secondary, NeoColors.secondary);
      expect(p.accent, NeoColors.accent);
      expect(p.onAccent, NeoColors.onAccent);
      expect(p.sage, NeoColors.success);
      expect(p.sky, NeoColors.info);
      expect(p.sand, NeoColors.secondary);
      expect(p.blush, NeoColors.error);
      expect(p.shadowTint, NeoColors.ink);
      expect(p.darkAccent, NeoColors.darkAccent);
      expect(p.darkTextAccent, NeoColors.darkTextAccent);
      // The default active palette resolves to the same tokens.
      expect(AppColors.ground, NeoColors.canvas);
      expect(AppColors.surface, NeoColors.surface);
      expect(AppColors.ink, NeoColors.ink);
      expect(AppColors.accent, NeoColors.accent);
      expect(AppColors.primaryDark, NeoColors.primaryDark);
      expect(AppColors.sand, NeoColors.secondary);
    });

    test('drafted palettes carry the doc §3 hexes', () {
      const expected = {
        'acid-study': {
          'ground': 0xFFF1EDDB,
          'surface': 0xFFFBF8EE,
          'ink': 0xFF16211B,
          'accent': 0xFF1F4D2C,
          'sage': 0xFFA8C6A4,
          'sky': 0xFFA9C4D6,
          'sand': 0xFFE4E94B,
          'blush': 0xFFEFC9C0,
          'shadow': 0xFFDDEB4E,
        },
        'ink-cobalt': {
          'ground': 0xFFE8EBEF,
          'surface': 0xFFF7F9FB,
          'ink': 0xFF14181F,
          'accent': 0xFF204ECF,
          'sage': 0xFFA9C6B8,
          'sky': 0xFF7FA8E0,
          'sand': 0xFFF0D9A0,
          'blush': 0xFFEFC4B8,
          'shadow': 0xFFC65A1E,
        },
        'rose-pistachio': {
          'ground': 0xFFF7EBDD,
          'surface': 0xFFFDF8F0,
          'ink': 0xFF211A17,
          'accent': 0xFFD81B60,
          'sage': 0xFFBFD8A8,
          'sky': 0xFFB7D2E4,
          'sand': 0xFFF0DCA6,
          'blush': 0xFFF2B8C6,
          'shadow': 0xFFA8C686,
        },
        'clay-slate': {
          'ground': 0xFFECE7E0,
          'surface': 0xFFF8F5F0,
          'ink': 0xFF1E1B18,
          'accent': 0xFFA65D3F,
          'sage': 0xFFB3C0AC,
          'sky': 0xFFA8B8C4,
          'sand': 0xFFE3D3AC,
          'blush': 0xFFDDBDB2,
          'shadow': 0xFF5A6B7A,
        },
        'blueprint': {
          'ground': 0xFFE3E9EF,
          'surface': 0xFFF4F7FA,
          'ink': 0xFF101820,
          'accent': 0xFF14335C,
          'sage': 0xFFA9C2B2,
          'sky': 0xFF9FBEDD,
          'sand': 0xFFEFE0AC,
          'blush': 0xFFEFC6BC,
          'shadow': 0xFFE8EEF2,
        },
        'marker-red': {
          'ground': 0xFFF4F1EA,
          'surface': 0xFFFCFAF5,
          'ink': 0xFF1C1A18,
          'accent': 0xFFA31621,
          'sage': 0xFF9FC2B8,
          'sky': 0xFFA8C6D8,
          'sand': 0xFFEFDFA8,
          'blush': 0xFFEFC0B8,
          'shadow': 0xFF1E7A6E,
        },
        'violet-press': {
          'ground': 0xFFEDE6F2,
          'surface': 0xFFF8F5FB,
          'ink': 0xFF1B1620,
          'accent': 0xFF5B2D8E,
          'sage': 0xFFB4D2A4,
          'sky': 0xFFA9BEE0,
          'sand': 0xFFEEDFA8,
          'blush': 0xFFEFC2C8,
          'shadow': 0xFF7FB069,
        },
        'carbon': {
          'ground': 0xFFE3E3E3,
          'surface': 0xFFF5F5F5,
          'ink': 0xFF111111,
          'accent': 0xFF1A1A1A,
          'sage': 0xFFCFCFCF,
          'sky': 0xFFC4C4C4,
          'sand': 0xFFDDEB4E,
          'blush': 0xFFD8D8D8,
          'shadow': 0xFFDDEB4E,
        },
      };
      for (final entry in expected.entries) {
        final p = paletteById(entry.key);
        final e = entry.value;
        expect(p.ground.toARGB32(), e['ground'], reason: entry.key);
        expect(p.surface.toARGB32(), e['surface'], reason: entry.key);
        expect(p.ink.toARGB32(), e['ink'], reason: entry.key);
        expect(p.accent.toARGB32(), e['accent'], reason: entry.key);
        expect(p.primaryDark.toARGB32(), e['accent'],
            reason: '${entry.key}: primaryDark is the accent');
        expect(p.sage.toARGB32(), e['sage'], reason: entry.key);
        expect(p.sky.toARGB32(), e['sky'], reason: entry.key);
        expect(p.sand.toARGB32(), e['sand'], reason: entry.key);
        expect(p.secondary.toARGB32(), e['sand'],
            reason: '${entry.key}: secondary is the sand fill');
        expect(p.blush.toARGB32(), e['blush'], reason: entry.key);
        expect(p.shadowTint.toARGB32(), e['shadow'], reason: entry.key);
        // onAccent is white for the 8 drafted palettes.
        expect(p.onAccent, const Color(0xFFFFFFFF), reason: entry.key);
        expect(p.onPrimary, const Color(0xFFFFFFFF), reason: entry.key);
      }
    });

    test('dark accent per palette matches the doc §4 table', () {
      const expected = {
        'neobrutalist': 0xFFE58AAA, // M2 softened rose
        'acid-study': 0xFF7FBF8A,
        'ink-cobalt': 0xFF7FA8F0,
        'rose-pistachio': 0xFFF27BA8,
        'clay-slate': 0xFFD89A7C,
        'blueprint': 0xFF6E97C4,
        'marker-red': 0xFFE06A6E,
        'violet-press': 0xFFA67FD0,
        // Carbon's acid becomes the accent — near-black vanishes.
        'carbon': 0xFFC4CF7A, // M2 softened acid
      };
      for (final entry in expected.entries) {
        expect(paletteById(entry.key).darkAccent.toARGB32(), entry.value,
            reason: entry.key);
      }
      // Dark accent TEXT is the darkAccent itself for the 8, and
      // muted gold for the neobrutalist default (M2).
      for (final p in nirjasPalettes) {
        if (p.id == 'neobrutalist') {
          expect(p.darkTextAccent, NeoColors.darkTextAccent);
        } else {
          expect(p.darkTextAccent, p.darkAccent, reason: p.id);
        }
      }
    });

    test('Rose & Clay accents are NOT lightened; their textAccent is darker',
        () {
      expect(paletteById('rose-pistachio').accent,
          const Color(0xFFD81B60));
      expect(paletteById('rose-pistachio').primary,
          const Color(0xFFD81B60));
      expect(paletteById('clay-slate').accent, const Color(0xFFA65D3F));
      expect(paletteById('clay-slate').primary, const Color(0xFFA65D3F));
      expect(paletteById('rose-pistachio').textAccent,
          const Color(0xFFC21856));
      expect(
          paletteById('clay-slate').textAccent, const Color(0xFF955439));
    });

    test('state text colours stay the neobrutalist dark tones', () {
      for (final p in nirjasPalettes) {
        expect(p.successText, NeoColors.textSuccess, reason: p.id);
        expect(p.errorText, NeoColors.textError, reason: p.id);
        expect(p.infoText, NeoColors.textInfo, reason: p.id);
      }
    });
  });

  group('accent-as-text contrast (WCAG, measured in-test)', () {
    double ratio(Color a, Color b) {
      final la = a.computeLuminance();
      final lb = b.computeLuminance();
      final hi = la > lb ? la : lb;
      final lo = la > lb ? lb : la;
      return (hi + 0.05) / (lo + 0.05);
    }

    test('accent text passes on ground AND surface in every palette', () {
      for (final p in nirjasPalettes) {
        expect(ratio(p.textAccent, p.ground), greaterThanOrEqualTo(4.5),
            reason: '${p.id} textAccent/ground');
        expect(ratio(p.textAccent, p.surface), greaterThanOrEqualTo(4.5),
            reason: '${p.id} textAccent/surface');
      }
    });

    test('white text on primaryDark passes in every palette', () {
      for (final p in nirjasPalettes) {
        expect(
            ratio(const Color(0xFFFFFFFF), p.primaryDark),
            greaterThanOrEqualTo(4.5),
            reason: '${p.id} white/primaryDark');
      }
      // Rose & Clay are the tightest — the doc's 4.95 / 4.93.
      expect(
          ratio(const Color(0xFFFFFFFF),
              paletteById('rose-pistachio').primaryDark),
          closeTo(4.95, 0.02));
      expect(
          ratio(const Color(0xFFFFFFFF),
              paletteById('clay-slate').primaryDark),
          closeTo(4.93, 0.02));
    });

    test('the raw accent FAILS as text on ground for Rose & Clay', () {
      // This is why those two palettes carry a darker textAccent.
      expect(
          ratio(paletteById('rose-pistachio').accent,
              paletteById('rose-pistachio').ground),
          lessThan(4.5));
      expect(
          ratio(paletteById('clay-slate').accent,
              paletteById('clay-slate').ground),
          lessThan(4.5));
    });

    test('dark accent text passes on charcoal canvas+surface', () {
      for (final p in nirjasPalettes) {
        for (final bg in [NeoColors.darkCanvas, NeoColors.darkSurface]) {
          expect(ratio(p.darkTextAccent, bg), greaterThanOrEqualTo(4.5),
              reason: '${p.id} darkTextAccent/$bg');
        }
      }
    });

    test('ink and muted text pass on ground, surface and surfaceSoft', () {
      for (final p in nirjasPalettes) {
        for (final bg in [p.ground, p.surface, p.surfaceSoft]) {
          expect(ratio(p.ink, bg), greaterThanOrEqualTo(4.5),
              reason: '${p.id} ink/bg');
          expect(ratio(p.muted, bg), greaterThanOrEqualTo(4.5),
              reason: '${p.id} muted/bg');
        }
      }
    });
  });

  group('AppColors follows the active palette', () {
    test('switching the active palette changes the tokens', () {
      expect(AppColors.ground, NeoColors.canvas);
      AppColors.setCurrentPaletteById('rose-pistachio');
      expect(AppColors.ground, const Color(0xFFF7EBDD));
      expect(AppColors.accent, const Color(0xFFD81B60));
      expect(AppColors.sand, const Color(0xFFF0DCA6));
      expect(AppColors.darkAccent, const Color(0xFFF27BA8));
      expect(AppColors.textAccent, const Color(0xFFC21856));
      expect(AppColors.shadowColorFor(Brightness.light),
          const Color(0xFFA8C686));
      expect(AppColors.accentFor(Brightness.light),
          const Color(0xFFC21856));
      expect(AppColors.accentFor(Brightness.dark),
          const Color(0xFFF27BA8));
      // Dark ground/surface stay warm charcoal in every palette.
      expect(AppColors.darkGround, NeoColors.darkCanvas);
      expect(AppColors.darkSurface, NeoColors.darkSurface);
      // Unknown id falls back to the default.
      AppColors.setCurrentPaletteById('no-such-palette');
      expect(AppColors.currentPalette.id, 'neobrutalist');
      expect(AppColors.ground, NeoColors.canvas);
    });

    test('theme builders follow the active palette', () {
      final light = buildLightTheme(palette: paletteById('blueprint'));
      expect(light.scaffoldBackgroundColor, const Color(0xFFE3E9EF));
      expect(light.colorScheme.primary, const Color(0xFF14335C));
      expect(light.colorScheme.tertiary, const Color(0xFF14335C));
      final dark = buildDarkTheme(palette: paletteById('blueprint'));
      expect(dark.scaffoldBackgroundColor, NeoColors.darkCanvas);
      expect(dark.colorScheme.tertiary, const Color(0xFF6E97C4));
      expect(dark.colorScheme.primary, NeoColors.primaryDark);
    });

    test('default light + dark themes are the neobrutalist ones', () {
      AppColors.resetPalette();
      final light = buildLightTheme();
      expect(light.scaffoldBackgroundColor, NeoColors.canvas);
      expect(light.colorScheme.primary, NeoColors.primaryDark);
      final dark = buildDarkTheme();
      expect(dark.scaffoldBackgroundColor, NeoColors.darkCanvas);
      expect(dark.colorScheme.tertiary, NeoColors.darkAccent);
    });
  });

  group('persistence round-trip', () {
    late AppState state;

    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      state = AppState();
      await state.init();
    });

    test('setColorTheme persists and reloads', () async {
      expect(state.colorTheme, 'neobrutalist');
      state.setColorTheme('violet-press');
      expect(state.colorTheme, 'violet-press');
      expect(AppColors.currentPalette.id, 'violet-press');
      // Let the unawaited prefs write land, then reload fresh.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final reloaded = AppState();
      await reloaded.init();
      expect(reloaded.colorTheme, 'violet-press');
      expect(AppColors.currentPalette.id, 'violet-press');
      // Back to the default for the other tests (on the shared
      // state too — the reloaded instance is a different object).
      state.setColorTheme('neobrutalist');
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });

    test('unknown stored id falls back to neobrutalist', () async {
      // Write the stale value through the prefs instance itself:
      // setMockInitialValues mid-file does NOT reset the cached
      // SharedPreferences instance, so it cannot stage a value.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('color_theme', 'stale-id');
      final fresh = AppState();
      await fresh.init();
      expect(fresh.colorTheme, 'neobrutalist');
      expect(AppColors.currentPalette.id, 'neobrutalist');
      await prefs.setString('color_theme', 'neobrutalist');
    });

    test('unknown setColorTheme id is ignored, never stored', () async {
      final fresh = AppState();
      await fresh.init();
      expect(fresh.colorTheme, 'neobrutalist');
      fresh.setColorTheme('no-such-palette');
      expect(fresh.colorTheme, 'neobrutalist');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('color_theme'), 'neobrutalist');
      final reloaded = AppState();
      await reloaded.init();
      expect(reloaded.colorTheme, 'neobrutalist');
    });
  });

  group('widget: palette switch re-themes Home', () {
    late AppState state;

    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      state = AppState();
      await state.init();
      final result = await loadEditions();
      await state.setEditions(
        result.editions,
        result.correctConsecutive,
        result.correctRule,
      );
      for (final (family, asset) in [
        ('AnekBangla', 'assets/fonts/AnekBangla-SemiBold.ttf'),
        ('AnekBangla', 'assets/fonts/AnekBangla-ExtraBold.ttf'),
        ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Regular.ttf'),
        ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Bold.ttf'),
        ('Gelasio', 'assets/fonts/Gelasio[wght].ttf'),
      ]) {
        final data = await rootBundle.load(asset);
        final loader = FontLoader(family)..addFont(Future.value(data));
        await loader.load();
      }
    });

    testWidgets('switching palette changes scaffold + primary colour',
        (tester) async {
      // Mirror main.dart: the AnimatedBuilder rebuilds the whole
      // app (and its themes) whenever the state notifies. Home is
      // a tab screen, so it sits in a Scaffold like AppShell does.
      await tester.pumpWidget(
        AnimatedBuilder(
          animation: state,
          builder: (context, _) => MaterialApp(
            theme: buildLightTheme(),
            darkTheme: buildDarkTheme(),
            themeMode: ThemeMode.light,
            home: Scaffold(body: HomeScreen(state: state)),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      ThemeData theme() =>
          Theme.of(tester.element(find.byType(Scaffold).first));
      // The Scaffold's own background Material paints the theme's
      // scaffold colour (the Scaffold widget itself leaves
      // backgroundColor null, i.e. "use the theme").
      Color scaffoldPaint() => tester
          .widget<Material>(
            find
                .descendant(
                  of: find.byType(Scaffold),
                  matching: find.byType(Material),
                )
                .first,
          )
          .color!;
      expect(scaffoldPaint(), NeoColors.canvas);
      expect(theme().scaffoldBackgroundColor, NeoColors.canvas);
      expect(theme().colorScheme.primary, NeoColors.primaryDark);

      state.setColorTheme('rose-pistachio');
      // MaterialApp animates between themes (AnimatedTheme, 200ms)
      // — pump past the animation so the PAINTED colours reach
      // the new palette, not a mid-fade blend.
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }

      expect(scaffoldPaint(), const Color(0xFFF7EBDD));
      expect(theme().scaffoldBackgroundColor, const Color(0xFFF7EBDD));
      expect(theme().colorScheme.primary, const Color(0xFFD81B60));
      expect(theme().colorScheme.tertiary, const Color(0xFFD81B60));
      // The primary button theme follows the palette too.
      final filledBg = theme().filledButtonTheme.style?.backgroundColor
          ?.resolve(<WidgetState>{});
      expect(filledBg, const Color(0xFFD81B60));

      state.setColorTheme('neobrutalist');
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(scaffoldPaint(), NeoColors.canvas);
    });
  });
}
