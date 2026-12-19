/// Visual review capture harness for the Remember Knowledge
/// Mosaic (2026-12-18). Renders REAL Dec 16–18 edition facts —
/// no mock content — via golden capture (test-rendered, not
/// device screenshots). Run with --update-goldens, then copy
/// test/goldens/remember-review/*.png to
/// ~/workspace/nirjas-visual-review-2026-12-18/ and READ them.
///
/// Skipped in normal runs so missing goldens never fail the
/// suite; remove `skip` to regenerate.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/story_layout.dart';
import 'package:nirjas/data/strings.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/remember_mosaic.dart';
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
    String lang = 'bn',
    bool dark = false,
    double textScale = 1.0,
    Size size = const Size(390, 1800),
    bool classic = false,
    String source = '',
  }) async {
    SharedPreferences.setMockInitialValues(
        classic ? {RememberSection.presentationKey: 'classic'} : {});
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
                child: RememberSection(tiles: tiles, lang: lang),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    // Reveal every tile so visualizations are visible.
    for (final tile in tiles) {
      final label = storyDigits(tile.label.trim(), lang);
      if (label.isEmpty) continue;
      final finder = find.text(label);
      if (finder.evaluate().isEmpty) continue;
      await tester.ensureVisible(finder.first);
      await tester.pump();
      await tester.tap(finder.first, warnIfMissed: false);
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 200));
    // Back to top for capture.
    final scrollable = find.byType(Scrollable).first;
    tester.state<ScrollableState>(scrollable).position.jumpTo(0);
    await tester.pump();
    expect(tester.takeException(), isNull, reason: name);
    // ignore: avoid_print
    print('REVIEW-SHOT $name source=$source tiles=${tiles.length} '
        'kinds=${tiles.map((t) => classifyRememberVisual(t).kind.name).toList()}');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/remember-review/$name.png'),
    );
  }

  group('remember visual review', () {
    testWidgets('01 mosaic light', (t) async {
      await shot(t, '01-mosaic-light', _tiles('2026-12-17', 'CA01', 'bn'),
          source: '2026-12-17 CA01 bn');
    }, skip: true);

    testWidgets('02 mosaic dark', (t) async {
      await shot(t, '02-mosaic-dark', _tiles('2026-12-17', 'CA01', 'bn'),
          dark: true, source: '2026-12-17 CA01 bn');
    }, skip: true);

    testWidgets('03 long bengali questions', (t) async {
      // Story (bn, Dec 16-18) with the longest total question text.
      var bestDate = '', bestId = '';
      var bestLen = -1;
      List<FactTile> best = const [];
      for (final date in ['2026-12-16', '2026-12-17', '2026-12-18']) {
        final edition = editions.firstWhere((e) => e.date == date);
        for (final story in edition.stories) {
          final tiles = buildStoryLayout(story, 'bn').tiles;
          final len =
              tiles.fold<int>(0, (a, tile) => a + tile.label.length);
          if (tiles.length >= 3 && len > bestLen) {
            bestLen = len;
            bestDate = date;
            bestId = story.id;
            best = tiles;
          }
        }
      }
      await shot(t, '03-long-bengali-questions', best,
          size: const Size(390, 2200), source: '$bestDate $bestId bn');
    }, skip: true);

    testWidgets('04 font scale 1.3', (t) async {
      await shot(t, '04-font-scale-1.3', _tiles('2026-12-17', 'CA01', 'bn'),
          textScale: 1.3,
          size: const Size(390, 2200),
          source: '2026-12-17 CA01 bn @1.3x');
    }, skip: true);

    testWidgets('05 font scale 2.0', (t) async {
      await shot(t, '05-font-scale-2.0', _tiles('2026-12-17', 'CA01', 'bn'),
          textScale: 2.0,
          size: const Size(390, 3500),
          source: '2026-12-17 CA01 bn @2.0x');
    }, skip: true);

    testWidgets('06 comparison bars', (t) async {
      await shot(t, '06-comparison-bars', _tiles('2026-12-16', 'CA02', 'bn'),
          source: '2026-12-16 CA02 bn');
    }, skip: true);

    testWidgets('07 date and people', (t) async {
      // First real dateBadge + peopleDots tiles (bn, Dec 16-18).
      final picked = <FactTile>[];
      final pickedKeys = <String>{};
      final sources = <String>[];
      for (final kind in [
        RememberVisualKind.dateBadge,
        RememberVisualKind.peopleDots,
        RememberVisualKind.dateBadge,
        RememberVisualKind.peopleDots,
      ]) {
        outer:
        for (final date in ['2026-12-16', '2026-12-17', '2026-12-18']) {
          final edition = editions.firstWhere((e) => e.date == date);
          for (final story in edition.stories) {
            for (final tile in buildStoryLayout(story, 'bn').tiles) {
              if (classifyRememberVisual(tile).kind == kind &&
                  pickedKeys.add('${tile.label}|${tile.displayValue}')) {
                picked.add(tile);
                sources.add('$date ${story.id}');
                break outer;
              }
            }
          }
        }
      }
      await shot(t, '07-date-and-people', picked,
          source: sources.join(', '));
    }, skip: true);

    testWidgets('08a classic cards', (t) async {
      await shot(t, '08a-classic-cards', _tiles('2026-12-16', 'CA02', 'bn'),
          classic: true, source: '2026-12-16 CA02 bn classic');
    }, skip: true);

    testWidgets('08b mosaic same facts', (t) async {
      await shot(t, '08b-mosaic-same-facts',
          _tiles('2026-12-16', 'CA02', 'bn'),
          source: '2026-12-16 CA02 bn mosaic');
    }, skip: true);
  });
}
