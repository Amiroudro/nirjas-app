/// Palette + font picker render harness (verification only,
/// 2026-11-29).
///
/// Renders Home/Today in EACH of the 8 palettes (light) + default
/// light + dark, the Profile picker section light + dark (+ 200%
/// text for the overflow check), and Home in each of the 4 Bengali
/// fonts (light) + the font picker light + dark (+ 200%). Writes
/// PNGs to
/// ~/workspace/goals/sarangsho-plus-engine-and-reader/files/neobrutalist-reskin/
/// via a RepaintBoundary capture — no golden comparison, no app
/// code. Run: flutter test test/palette_font_renders_test.dart
/// Prints a per-shot exception report at the end; a non-empty
/// exception list means that shot threw (overflow or other).
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/design/app_fonts.dart';
import 'package:nirjas/screens/home_screen.dart';
import 'package:nirjas/screens/profile_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _outDir =
    '/home/hatch/workspace/goals/sarangsho-plus-engine-and-reader/files/neobrutalist-reskin';

late AppState sharedState;
final List<String> exceptions = [];

Future<void> _loadFonts() async {
  for (final (family, asset) in [
    ('AnekBangla', 'assets/fonts/AnekBangla-SemiBold.ttf'),
    ('AnekBangla', 'assets/fonts/AnekBangla-ExtraBold.ttf'),
    ('Gelasio', 'assets/fonts/Gelasio[wght].ttf'),
    ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Regular.ttf'),
    ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Bold.ttf'),
    ('NotoSerifBengali', 'assets/fonts/NotoSerifBengali-Variable.ttf'),
    ('NotoSerifBengali', 'assets/fonts/NotoSerifBengali-Bold.ttf'),
    ('Lipishree', 'assets/fonts/Lipishree-Regular.ttf'),
    ('Kalpana', 'assets/fonts/Kalpana-Regular.ttf'),
    ('Atma', 'assets/fonts/Atma-Regular.ttf'),
    ('Atma', 'assets/fonts/Atma-Bold.ttf'),
  ]) {
    final data = await rootBundle.load(asset);
    final loader = FontLoader(family)..addFont(Future.value(data));
    await loader.load();
  }
  final home = Platform.environment['HOME'];
  final iconsFile = File(
    home == null
        ? '../../../tools/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
        : '$home/tools/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (iconsFile.existsSync()) {
    final bytes = await iconsFile.readAsBytes();
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
}

Future<void> _pump(WidgetTester tester, {int steps = 40}) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    sharedState = AppState();
    await sharedState.init();
    await _loadFonts();
    final result = await loadEditions();
    await sharedState.setEditions(
      result.editions,
      result.correctConsecutive,
      result.correctRule,
    );
    Directory(_outDir).createSync(recursive: true);
  });

  tearDown(() {
    AppColors.resetPalette();
    AppFonts.resetBengaliFamily();
  });

  tearDownAll(() {
    // ignore: avoid_print
    print('PICKER-RENDER-EXCEPTIONS (${exceptions.length}):');
    for (final e in exceptions) {
      // ignore: avoid_print
      print('  $e');
    }
  });

  Future<void> shot(
    WidgetTester tester,
    String label,
    Widget screen, {
    bool dark = false,
    double textScale = 1.0,
    String? scrollTo,
  }) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: MaterialApp(
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          debugShowCheckedModeBanner: false,
          home: RepaintBoundary(
            key: key,
            child: Material(color: Colors.transparent, child: screen),
          ),
        ),
      ),
    );
    await _pump(tester);
    if (scrollTo != null) {
      final finder = find.text(scrollTo);
      // Deterministic scroll: jumpTo the page Scrollable in 600 px
      // steps until the target is in the upper half. (tester.drag
      // flings past the target — a 600 px drag can jump the target
      // from below the viewport to above it in one step, so the
      // loop never sees it in frame; scrollUntilVisible has the
      // same centre-drag problem at 2.0x.)
      final scrollable = find.byType(Scrollable).first;
      for (var i = 0; i < 60; i++) {
        if (finder.evaluate().isNotEmpty) {
          final top = tester.getTopLeft(finder).dy;
          // Stop with the target in the UPPER half, so the rows
          // below it are in the frame too (the 200% check needs
          // to SEE the picker rows, not just their header).
          if (top >= 0 && top < 400) break;
        }
        // 300 px steps: smaller than the 400 px window above, so
        // the target's top cannot jump over the window in one
        // step (600 px steps skipped it entirely at 2.0x).
        final state = tester.state<ScrollableState>(scrollable);
        state.position.jumpTo(state.position.pixels + 300);
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await _pump(tester, steps: 5);
    final ex = tester.takeException();
    if (ex != null) exceptions.add('$label :: $ex');
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        '$_outDir/$label.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    });
  }

  group('Home in every palette (light) + default dark', () {
    testWidgets('palette renders', (tester) async {
      const names = {
        'acid-study': 'palette-acid-study-light',
        'ink-cobalt': 'palette-ink-cobalt-light',
        'rose-pistachio': 'palette-rose-pistachio-light',
        'clay-slate': 'palette-clay-slate-light',
        'blueprint': 'palette-blueprint-light',
        'marker-red': 'palette-marker-red-light',
        'violet-press': 'palette-violet-press-light',
        'carbon': 'palette-carbon-light',
      };
      for (final entry in names.entries) {
        AppColors.setCurrentPaletteById(entry.key);
        await shot(
          tester,
          entry.value,
          Scaffold(body: HomeScreen(state: sharedState)),
        );
        AppColors.resetPalette();
      }
      await shot(tester, 'palette-default-light',
          Scaffold(body: HomeScreen(state: sharedState)));
      await shot(tester, 'palette-default-dark',
          Scaffold(body: HomeScreen(state: sharedState)),
          dark: true);
    });
  });

  group('Profile picker section', () {
    testWidgets('palette picker light + dark + 200%', (tester) async {
      await shot(tester, 'palette-picker-light',
          ProfileScreen(state: sharedState),
          scrollTo: 'Colour Theme');
      await shot(tester, 'palette-picker-dark',
          ProfileScreen(state: sharedState),
          dark: true, scrollTo: 'Colour Theme');
      await shot(tester, 'palette-picker-200pct',
          ProfileScreen(state: sharedState),
          textScale: 2.0, scrollTo: 'Colour Theme');
    });

    testWidgets('font picker light + dark + 200%', (tester) async {
      await shot(tester, 'font-picker-light', ProfileScreen(state: sharedState),
          scrollTo: 'Bengali Font');
      await shot(tester, 'font-picker-dark', ProfileScreen(state: sharedState),
          dark: true, scrollTo: 'Bengali Font');
      await shot(tester, 'font-picker-200pct',
          ProfileScreen(state: sharedState),
          textScale: 2.0, scrollTo: 'Bengali Font');
    });
  });

  group('Home in every Bengali font (light)', () {
    testWidgets('font renders', (tester) async {
      // Bengali mode: the English Home shows no Bengali glyphs,
      // so a font switch would render byte-identically there.
      // The Bengali Home is full of Bengali body text.
      final previousLang = sharedState.lang;
      sharedState.lang = 'bn';
      const names = {
        'Lipishree': 'font-lipishree-light',
        'Kalpana': 'font-kalpana-light',
        'Atma': 'font-atma-light',
        'NotoSerifBengali': 'font-noto-serif-bengali-light',
      };
      for (final entry in names.entries) {
        AppFonts.setBengaliFamily(entry.key);
        await shot(
          tester,
          entry.value,
          Scaffold(body: HomeScreen(state: sharedState)),
        );
        AppFonts.resetBengaliFamily();
      }
      sharedState.lang = previousLang;
    });
  });
}
