/// Bengali font picker tests (2026-11-29).
///
/// * Unit: the Bengali family resolves dynamically (default
///   'NotoSansBengali', never Lipishree until the reader picks
///   one); the body styles render English in Gelasio with the
///   chosen Bengali family as fallback; English headlines stay
///   Anek Bangla.
/// * Persistence: setBanglaFont persists and reloads; unknown
///   values are ignored.
/// * Widget: switching the font changes the fallback list a
///   pumped screen's body text resolves through.
///
/// Tests that switch the font reset it in tearDown.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/strings.dart';
import 'package:nirjas/design/app_fonts.dart';
import 'package:nirjas/design/neobrutalist_tokens.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    AppFonts.resetBengaliFamily();
  });

  group('font resolution', () {
    test('default Bengali family is NotoSansBengali (not Lipishree)', () {
      expect(AppFonts.defaultBengaliFamily, 'NotoSansBengali');
      expect(AppFonts.currentBengaliFamily, 'NotoSansBengali');
      expect(AppType.bodyFamily, 'NotoSansBengali');
      expect(AppFonts.bodyFontFamilyFallback, ['NotoSansBengali']);
    });

    test('picker lists the 4 fonts in order', () {
      expect(NeoFonts.pickerFamilies,
          ['Lipishree', 'Kalpana', 'Atma', 'NotoSerifBengali']);
      for (final f in NeoFonts.pickerFamilies) {
        expect(NeoFonts.isOffered(f), isTrue);
      }
      // Hind Siliguri stays out completely.
      expect(NeoFonts.isOffered('HindSiliguri'), isFalse);
      expect(NeoFonts.isOffered('Mahin'), isFalse);
    });

    test('setting a Bengali family changes the fallback list', () {
      AppFonts.setBengaliFamily('Lipishree');
      expect(AppFonts.currentBengaliFamily, 'Lipishree');
      expect(AppType.bodyFamily, 'Lipishree');
      expect(AppFonts.bodyFontFamilyFallback,
          ['Lipishree', 'NotoSansBengali']);
      AppFonts.setBengaliFamily('Atma');
      expect(AppFonts.bodyFontFamilyFallback,
          ['Atma', 'NotoSansBengali']);
      AppFonts.resetBengaliFamily();
      expect(AppFonts.currentBengaliFamily, 'NotoSansBengali');
    });

    test('body styles render English in Gelasio, Bengali in the choice',
        () {
      AppFonts.setBengaliFamily('Kalpana');
      expect(AppType.body.fontFamily, 'Gelasio');
      expect(AppType.body.fontFamilyFallback,
          ['Kalpana', 'NotoSansBengali']);
      expect(AppType.bodyStrong.fontFamily, 'Gelasio');
      expect(NeoType.body.fontFamily, 'Gelasio');
      expect(NeoType.body.fontFamilyFallback,
          ['Kalpana', 'NotoSansBengali']);
      // ThemeData carries no fontFamily getter — its text theme
      // does: body text resolves through the same families.
      final light = buildLightTheme();
      expect(light.textTheme.bodyMedium?.fontFamily, 'Gelasio');
      expect(light.textTheme.bodyMedium?.fontFamilyFallback,
          ['Kalpana', 'NotoSansBengali']);
    });

    test('English headlines stay Anek Bangla', () {
      AppFonts.setBengaliFamily('Lipishree');
      expect(AppType.display.fontFamily, 'AnekBangla');
      expect(AppType.headline.fontFamily, 'AnekBangla');
      expect(AppType.title.fontFamily, 'AnekBangla');
      expect(AppType.masthead.fontFamily, 'AnekBangla');
      expect(AppType.rowHeadline.fontFamily, 'AnekBangla');
      expect(AppType.heroHeadline.fontFamily, 'AnekBangla');
      expect(AppType.storyHeadline.fontFamily, 'AnekBangla');
      expect(NeoType.displayXL.fontFamily, 'AnekBangla');
    });

    test('picker strings exist in both languages', () {
      for (final lang in ['en', 'bn']) {
        final m = stringsFor(lang);
        expect(m['banglaFont'], isNotNull);
        // No fontPreview key: the specimen line is Bengali by
        // definition, so it lives as a literal in profile_screen
        // (_kFontPreview) — the English table carries no Bengali.
        for (final k in [
          'fontLipishree',
          'fontLipishreeDesc',
          'fontKalpana',
          'fontKalpanaDesc',
          'fontAtma',
          'fontAtmaDesc',
          'fontNotoSerifBengali',
          'fontNotoSerifBengaliDesc',
        ]) {
          expect(m[k], isNotNull, reason: '$lang $k');
          expect(m[k]!.isNotEmpty, isTrue, reason: '$lang $k');
        }
        for (final k in [
          'colorTheme',
          'paletteNeobrutalist',
          'paletteAcidStudy',
          'paletteInkCobalt',
          'paletteRosePistachio',
          'paletteClaySlate',
          'paletteBlueprint',
          'paletteMarkerRed',
          'paletteVioletPress',
          'paletteCarbon',
        ]) {
          expect(m[k], isNotNull, reason: '$lang $k');
        }
      }
    });
  });

  group('persistence round-trip', () {
    late AppState state;

    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      state = AppState();
      await state.init();
    });

    test('setBanglaFont persists and reloads', () async {
      expect(state.banglaFont, 'NotoSansBengali');
      state.setBanglaFont('Lipishree');
      expect(state.banglaFont, 'Lipishree');
      expect(AppFonts.currentBengaliFamily, 'Lipishree');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final reloaded = AppState();
      await reloaded.init();
      expect(reloaded.banglaFont, 'Lipishree');
      expect(AppFonts.currentBengaliFamily, 'Lipishree');
      // Back to the default for the other tests (on the shared
      // state too — the reloaded instance is a different object).
      state.setBanglaFont('NotoSansBengali');
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });

    test('unknown stored family falls back to the default', () async {
      // Write the stale value through the prefs instance itself:
      // setMockInitialValues mid-file does NOT reset the cached
      // SharedPreferences instance, so it cannot stage a value.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('bangla_font', 'Mahin');
      final fresh = AppState();
      await fresh.init();
      expect(fresh.banglaFont, 'NotoSansBengali');
      expect(AppFonts.currentBengaliFamily, 'NotoSansBengali');
      await prefs.setString('bangla_font', 'NotoSansBengali');
    });

    test('unknown setBanglaFont family is ignored, never stored', () async {
      final fresh = AppState();
      await fresh.init();
      expect(fresh.banglaFont, 'NotoSansBengali');
      fresh.setBanglaFont('HindSiliguri');
      expect(fresh.banglaFont, 'NotoSansBengali');
      fresh.setBanglaFont('NotAFont');
      expect(fresh.banglaFont, 'NotoSansBengali');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('bangla_font'), 'NotoSansBengali');
      final reloaded = AppState();
      await reloaded.init();
      expect(reloaded.banglaFont, 'NotoSansBengali');
    });
  });

  group('widget: font switch changes pumped body text', () {
    testWidgets('picking Lipishree changes the body fallback', (tester) async {
      for (final (family, asset) in [
        ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Regular.ttf'),
        ('Lipishree', 'assets/fonts/Lipishree-Regular.ttf'),
        ('Gelasio', 'assets/fonts/Gelasio[wght].ttf'),
      ]) {
        final data = await rootBundle.load(asset);
        final loader = FontLoader(family)..addFont(Future.value(data));
        await loader.load();
      }
      final state = AppState();
      await tester.pumpWidget(
        AnimatedBuilder(
          animation: state,
          builder: (context, _) => MaterialApp(
            theme: buildLightTheme(),
            home: Scaffold(
              body: Builder(
                builder: (context) => Text(
                  'সততাই সর্বোৎকৃষ্ট নীতি',
                  style: AppType.body,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      Text text() => tester.widget<Text>(find.byType(Text).first);
      expect(text().style?.fontFamily, 'Gelasio');
      expect(text().style?.fontFamilyFallback, ['NotoSansBengali']);

      state.setBanglaFont('Lipishree');
      await tester.pump();
      expect(text().style?.fontFamily, 'Gelasio');
      expect(text().style?.fontFamilyFallback,
          ['Lipishree', 'NotoSansBengali']);

      state.setBanglaFont('NotoSansBengali');
      await tester.pump();
      expect(text().style?.fontFamilyFallback, ['NotoSansBengali']);
    });
  });
}
