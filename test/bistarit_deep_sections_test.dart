/// বিস্তারিত redesign verification (2026-11-28).
///
/// Regression tests for the deep-layer accordion grouping in
/// [StoryDetailScreen]: the post-lead body is grouped into
/// [NirjasAccordion] sections (first rendered section open, rest
/// closed, independent toggles), with ALL content kept. Also
/// captures the three renders the redesign is verified from
/// (light / dark / 200% text) into
/// ~/workspace/goals/sarangsho-plus-engine-and-reader/files/neobrutalist-reskin/
/// as bistarit-fixed-*.png — read them yourself before reporting.
///
/// Run: flutter test test/bistarit_deep_sections_test.dart
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/story_layout.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/story_detail_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _outDir =
    '/home/hatch/workspace/goals/sarangsho-plus-engine-and-reader/files/neobrutalist-reskin';

late AppState sharedState;
late Edition firstEdition;
late Story firstStory;

Future<void> _loadFonts() async {
  for (final (family, asset) in [
    ('NotoSerifBengali', 'assets/fonts/NotoSerifBengali-Variable.ttf'),
    ('Lipishree', 'assets/fonts/Lipishree-Regular.ttf'),
    ('Kalpana', 'assets/fonts/Kalpana-Regular.ttf'),
    ('Atma', 'assets/fonts/Atma-Regular.ttf'),
    ('Atma', 'assets/fonts/Atma-Bold.ttf'),
    ('NotoSerifBengali', 'assets/fonts/NotoSerifBengali-Bold.ttf'),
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

Future<void> _pump(WidgetTester tester, {int steps = 40}) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pumpDeep(
  WidgetTester tester, {
  bool dark = false,
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  sharedState.setReadingTier('detailed');
  addTearDown(() => sharedState.setReadingTier('2min'));
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: MaterialApp(
        theme: buildLightTheme(),
        darkTheme: buildDarkTheme(),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        home: StoryDetailScreen(
          edition: firstEdition,
          story: firstStory,
          state: sharedState,
        ),
      ),
    ),
  );
  await _pump(tester);
}

/// Taps an accordion header by its title text.
Future<void> _tapSection(WidgetTester tester, String title) async {
  await tester.ensureVisible(find.text(title).first);
  await tester.tap(find.text(title).first);
  await _pump(tester, steps: 10);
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
    // The বিস্তারিত section titles are asserted in Bengali; the app
    // defaults to English (Rudro 2026-11-26 23:23).
    await sharedState.setLang('bn');
    firstEdition = result.editions.first;
    firstStory = firstEdition.stories.first;
  });

  group('bistarit deep sections', () {
    testWidgets('deep layer groups content into accordions', (t) async {
      final layout = buildStoryLayout(firstStory, 'bn');
      await _pumpDeep(t);
      // Section headers are present, in order, as accordion titles.
      final expected = <String>[
        if (layout.tiles.isNotEmpty) 'মনে রাখুন',
        if (layout.bullets.isNotEmpty) 'কী ঘটেছে',
        if (layout.whySentence != null) 'কেন গুরুত্বপূর্ণ',
        if (layout.qa.isNotEmpty) 'পরীক্ষায় যেভাবে আসে',
        if (layout.cloze.isNotEmpty) 'নিজেকে যাচাই করুন',
        'গল্পের ডিএনএ',
        'পুরো সারাংশ ও সূত্র দেখুন',
        'আরও দেখুন',
        if (firstStory.learningModule != null) 'শেখার মডিউল',
        'পরীক্ষার প্রস্তুতি',
      ];
      expect(expected.length, greaterThan(4),
          reason: 'fixture story has too little deep content to test');
      double lastY = -1;
      for (final title in expected) {
        expect(find.text(title), findsWidgets, reason: title);
        final y = t.getTopLeft(find.text(title).first).dy;
        expect(y, greaterThan(lastY), reason: '$title out of order');
        lastY = y;
      }
      // Lead stays above the sections, always visible.
      expect(find.text('এক লাইনে'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('first section open, rest closed, toggles independent',
        (t) async {
      final layout = buildStoryLayout(firstStory, 'bn');
      await _pumpDeep(t);
      // First rendered section's body is visible …
      if (layout.tiles.isNotEmpty) {
        expect(
          find.text(layout.tiles.first.displayValue, findRichText: true),
          findsWidgets,
          reason: 'first section (key facts) should start open',
        );
      }
      // … while a later section's body is NOT in the tree (lazy).
      if (layout.bullets.isNotEmpty) {
        expect(
          find.text(layout.bullets.first, findRichText: true),
          findsNothing,
          reason: 'bullets section should start closed',
        );
        // … until the reader opens it …
        await _tapSection(t, 'কী ঘটেছে');
        expect(
          find.text(layout.bullets.first, findRichText: true),
          findsWidgets,
          reason: 'bullets should appear after opening the section',
        );
        // … and opening it does not close the first section.
        if (layout.tiles.isNotEmpty) {
          expect(
            find.text(layout.tiles.first.displayValue, findRichText: true),
            findsWidgets,
            reason: 'accordions are independent',
          );
        }
        // … and tapping again closes it.
        await _tapSection(t, 'কী ঘটেছে');
        expect(
          find.text(layout.bullets.first, findRichText: true),
          findsNothing,
          reason: 'bullets should hide after closing the section',
        );
      }
      if (layout.qa.isNotEmpty) {
        expect(find.text(layout.qa.first.question, findRichText: true),
            findsNothing,
            reason: 'exam Q&A section should start closed');
      }
      expect(t.takeException(), isNull);
    });

    testWidgets('deep layer at 200% text has no overflow', (t) async {
      await _pumpDeep(t, textScale: 2.0);
      // Open every section at 200% so all bodies lay out.
      for (final title in [
        'কী ঘটেছে',
        'কেন গুরুত্বপূর্ণ',
        'পরীক্ষায় যেভাবে আসে',
        'নিজেকে যাচাই করুন',
        'গল্পের ডিএনএ',
        'পুরো সারাংশ ও সূত্র দেখুন',
        'আরও দেখুন',
        'পরীক্ষার প্রস্তুতি',
      ]) {
        final found = find.text(title);
        if (found.evaluate().isEmpty) continue;
        await t.scrollUntilVisible(found.first, 500);
        await _pump(t, steps: 5);
        await t.tap(found.first);
        await _pump(t, steps: 5);
      }
      await t.scrollUntilVisible(find.text('পরীক্ষার প্রস্তুতি').first, 500);
      await _pump(t, steps: 5);
      expect(t.takeException(), isNull);
    });
  });

  group('bistarit renders', () {
    Future<void> capture(
      WidgetTester tester,
      String name, {
      bool dark = false,
      double textScale = 1.0,
    }) async {
      final key = GlobalKey();
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      sharedState.setReadingTier('detailed');
      addTearDown(() => sharedState.setReadingTier('2min'));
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
              child: Material(
                color: Colors.transparent,
                child: StoryDetailScreen(
                  edition: firstEdition,
                  story: firstStory,
                  state: sharedState,
                ),
              ),
            ),
          ),
        ),
      );
      await _pump(tester);
      // Scroll the accordion stack into view so the capture shows
      // the open first section AND the closed headers below it:
      // the first header pinned at the top edge (alignment 0.0).
      // No duration: a timed scroll animation awaited here would
      // deadlock the fake-async test zone (nothing pumps it).
      await Scrollable.ensureVisible(
        tester.element(find.text('মনে রাখুন').first),
        alignment: 0.0,
      );
      await _pump(tester, steps: 5);
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2.0);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('$_outDir/$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
      });
    }

    testWidgets('bistarit fixed light', (t) async {
      await capture(t, 'bistarit-fixed-light');
    });
    testWidgets('bistarit fixed dark', (t) async {
      await capture(t, 'bistarit-fixed-dark', dark: true);
    });
    testWidgets('bistarit fixed 200pct', (t) async {
      await capture(t, 'bistarit-fixed-200pct', textScale: 2.0);
    });
  });
}
