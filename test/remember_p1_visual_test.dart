/// P1 visual review capture: styled Remember tiles, presentation
/// replacement, dark-mode harmony, font scaling under custom
/// styles, and the style editor — all with REAL Dec 16–17
/// edition facts (test-rendered, not device screenshots).
/// Run with --update-goldens, copy test/goldens/remember-p1/*.png
/// to ~/workspace/nirjas-visual-review-2026-12-18/p1/ and READ
/// them. Skipped in normal runs.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/story_layout.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/ui_engine/ui_engine.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/remember_mosaic.dart';
import 'package:nirjas/widgets/remember_style_editor.dart';
import 'package:shared_preferences/shared_preferences.dart';

late List<Edition> editions;

Future<void> _loadFonts() async {
  for (final (family, asset) in [
    ('NotoSerifBengali', 'assets/fonts/NotoSerifBengali-Variable.ttf'),
    ('NotoSerifBengali', 'assets/fonts/NotoSerifBengali-Bold.ttf'),
    ('Lipishree', 'assets/fonts/Lipishree-Regular.ttf'),
    ('Kalpana', 'assets/fonts/Kalpana-Regular.ttf'),
    ('Atma', 'assets/fonts/Atma-Regular.ttf'),
    ('Atma', 'assets/fonts/Atma-Bold.ttf'),
    ('AnekBangla', 'assets/fonts/AnekBangla-SemiBold.ttf'),
    ('Gelasio', 'assets/fonts/Gelasio[wght].ttf'),
    ('AnekBangla', 'assets/fonts/AnekBangla-ExtraBold.ttf'),
    ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Regular.ttf'),
    ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Bold.ttf'),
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

List<FactTile> _tiles(String date, String storyId, String lang) {
  final edition = editions.firstWhere((e) => e.date == date);
  final story = edition.stories.firstWhere((s) => s.id == storyId);
  return buildStoryLayout(story, lang).tiles;
}

/// A deliberately varied per-kind styling, as a user might make:
/// gradient donut, hex poster, rounded growth, borderless
/// statement, thick-ring chart colours.
void _applyDemoStyles(UiProfileController c) {
  c.setNodeStyle('remember', 'remember.kind.donutPercent', {
    'gradient': {
      'stops': ['token:sky', 'token:blush'],
      'direction': 'diagonal',
    },
    'radius': 20,
    'chart': {'ringThickness': 18},
    'border': {'width': 3, 'color': 'token:primary', 'style': 'solid'},
  });
  c.setNodeStyle('remember', 'remember.kind.posterFigure', {
    'background': {'color': '#FFF3D6'},
    'accentColor': '#B45309',
    'shape': 'leaf',
    'decorative': {'visible': true, 'style': 'dots'},
  });
  c.setNodeStyle('remember', 'remember.kind.growthPercent', {
    'background': {'color': 'token:sage'},
    'radius': 16,
    'shadow': {'enabled': true, 'offsetX': 6, 'offsetY': 6, 'blur': 0},
  });
  c.setNodeStyle('remember', 'remember.kind.changePercent', {
    'background': {'color': 'token:blush'},
    'radius': 16,
    'chartColor': '#C21856',
  });
  c.setNodeStyle('remember', 'remember.kind.comparisonBars', {
    'background': {'color': 'token:surfaceSoft'},
    'chartColor': '#0F766E',
    'chartSecondaryColor': '#F59E0B',
    'chart': {'barHeight': 26},
    'radius': 12,
  });
  c.setNodeStyle('remember', 'remember.kind.statement', {
    'border': {'width': 0, 'style': 'none'},
    'shadow': {'enabled': false},
    'fontFamily': 'Kalpana',
  });
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState();
    await state.init();
    await _loadFonts();
    editions = (await loadEditions()).editions;
    await state.setEditions(editions, 0, null);
  });

  Future<void> shot(
    WidgetTester tester,
    String name,
    List<FactTile> tiles, {
    bool dark = false,
    double textScale = 1.0,
    Size size = const Size(390, 1800),
    void Function(UiProfileController)? arrange,
    String source = '',
  }) async {
    SharedPreferences.setMockInitialValues({});
    final controller = UiProfileController(store: MemoryUiProfileStore());
    await controller.ensureLoaded();
    arrange?.call(controller);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: TextScaler.linear(textScale),
        ),
        child: MaterialApp(
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: RememberSection(
                  tiles: tiles,
                  lang: 'bn',
                  initiallyRevealed: true,
                  uiController: controller,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull, reason: name);
    // ignore: avoid_print
    print('P1-SHOT $name source=$source tiles=${tiles.length} '
        'kinds=${tiles.map((t) => classifyRememberVisual(t).kind.name).toList()}');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/remember-p1/$name.png'),
    );
  }

  group('p1 visual review', () {
    testWidgets('01 styled light', (t) async {
      await shot(t, '01-styled-light', _tiles('2026-12-16', 'CA02', 'bn'),
          arrange: _applyDemoStyles, source: '2026-12-16 CA02 bn styled');
    }, skip: true);

    testWidgets('02 styled dark (harmony)', (t) async {
      await shot(t, '02-styled-dark', _tiles('2026-12-16', 'CA02', 'bn'),
          dark: true,
          arrange: _applyDemoStyles,
          source: '2026-12-16 CA02 bn styled dark');
    }, skip: true);

    testWidgets('03 dark default harmony', (t) async {
      await shot(t, '03-dark-default', _tiles('2026-12-17', 'CA01', 'bn'),
          dark: true, source: '2026-12-17 CA01 bn dark unstyled');
    }, skip: true);

    testWidgets('04 replacement donut to progress bar', (t) async {
      await shot(t, '04-replacement', _tiles('2026-12-16', 'CA02', 'bn'),
          arrange: (c) {
            c.replaceNodeType('remember', 'remember.kind.donutPercent',
                'remember.tile.progressBar');
            c.replaceNodeType('remember', 'remember.kind.statement',
                'remember.tile.editorialQuote');
          },
          source: '2026-12-16 CA02 bn donut->bar statement->quote');
    }, skip: true);

    testWidgets('05 styled font 1.3', (t) async {
      await shot(t, '05-styled-font-1.3', _tiles('2026-12-16', 'CA02', 'bn'),
          textScale: 1.3,
          size: const Size(390, 2400),
          arrange: _applyDemoStyles,
          source: '2026-12-16 CA02 bn styled @1.3x');
    }, skip: true);

    testWidgets('06 styled font 2.0', (t) async {
      await shot(t, '06-styled-font-2.0', _tiles('2026-12-16', 'CA02', 'bn'),
          textScale: 2.0,
          size: const Size(390, 3800),
          arrange: _applyDemoStyles,
          source: '2026-12-16 CA02 bn styled @2.0x');
    }, skip: true);

    testWidgets('07 style editor', (t) async {
      SharedPreferences.setMockInitialValues({});
      final controller = UiProfileController(store: MemoryUiProfileStore());
      await controller.ensureLoaded();
      const size = Size(390, 1600);
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        debugShowCheckedModeBanner: false,
        home: RememberStyleEditorScreen(
          tiles: _tiles('2026-12-16', 'CA02', 'bn'),
          lang: 'bn',
          controller: controller,
        ),
      ));
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      expect(t.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/remember-p1/07-style-editor.png'),
      );
    }, skip: true);
  });
}
