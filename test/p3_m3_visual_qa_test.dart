/// P3 M3 visual QA capture harness (2026-12-18).
///
/// Test-rendered screenshots (NO device/emulator) of the Visual
/// Builder: selector, Home editor, component browser, properties
/// sheet, Remember limited editor, customized arrangement —
/// light + dark, Bengali-first, real bundled edition data.
/// PNGs land in ~/workspace/nirjas-p3-visual-qa/; rendering
/// exceptions are collected and asserted empty, so a visual
/// defect fails this suite instead of passing silently.
///
/// Skipped in normal runs: P3_M3_QA=1 flutter test
/// test/p3_m3_visual_qa_test.dart
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/screens/visual_builder_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/ui_engine/ui_engine.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _outDir = '/home/hatch/workspace/nirjas-p3-visual-qa';
final _run = Platform.environment['P3_M3_QA'] == '1';

late AppState state;
final List<String> exceptions = [];
final List<String> manifest = [];

Future<void> _loadFonts() async {
  for (final (family, asset) in [
    ('AnekBangla', 'assets/fonts/AnekBangla-SemiBold.ttf'),
    ('Gelasio', 'assets/fonts/Gelasio[wght].ttf'),
    ('AnekBangla', 'assets/fonts/AnekBangla-ExtraBold.ttf'),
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

UiProfileController _controller() =>
    UiProfileController(profileStore: MemoryDesignProfileStore());

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(ValueKey(key), skipOffstage: false));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.byKey(ValueKey(key)));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    state = AppState();
    await state.init();
    state.lang = 'bn';
    state.newsLang = 'bn';
    await _loadFonts();
    final result = await loadEditions();
    await state.setEditions(
        result.editions, result.correctConsecutive, result.correctRule,
        bundledDates: result.bundledDates);
    Directory(_outDir).createSync(recursive: true);
  });

  tearDownAll(() {
    if (!_run) return;
    File('$_outDir/manifest.tsv').writeAsStringSync('${manifest.join('\n')}\n');
    // ignore: avoid_print
    print('P3-M3-QA exceptions (${exceptions.length}):');
    for (final e in exceptions) {
      // ignore: avoid_print
      print('  $e');
    }
  });

  Future<void> shot(
    WidgetTester tester,
    String slug, {
    bool dark = false,
    String? initialScreen,
    String lang = 'bn',
    Future<void> Function(WidgetTester)? interact,
  }) async {
    state.lang = lang;
    state.newsLang = lang;
    final label = '$slug-${dark ? 'dark' : 'light'}';
    final key = GlobalKey();
    const size = Size(390, 844);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          debugShowCheckedModeBanner: false,
          home: VisualBuilderScreen(
            state: state,
            controller: _controller(),
            initialScreen: initialScreen,
          ),
        ),
      ),
    );
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (interact != null) await interact(tester);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final ex = tester.takeException();
    if (ex != null) exceptions.add('$label :: $ex');
    manifest.add('$label.png\t${dark ? 'dark' : 'light'}\t$lang');
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$_outDir/$label.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
    });
  }

  group('p3 m3 visual qa', () {
    testWidgets('01 selector light', (t) => shot(t, '01-selector'),
        skip: !_run);
    testWidgets('01 selector dark', (t) => shot(t, '01-selector', dark: true),
        skip: !_run);
    testWidgets(
        '02 selector english', (t) => shot(t, '02-selector-en', lang: 'en'),
        skip: !_run);
    testWidgets('03 home editor light',
        (t) => shot(t, '03-home-editor', initialScreen: 'home'),
        skip: !_run);
    testWidgets('03 home editor dark',
        (t) => shot(t, '03-home-editor', dark: true, initialScreen: 'home'),
        skip: !_run);
    testWidgets(
        '04 component browser',
        (t) => shot(t, '04-component-browser',
            initialScreen: 'home', interact: (t) => _tap(t, 'builder-tab-add')),
        skip: !_run);
    testWidgets(
        '05 properties sheet',
        (t) => shot(t, '05-properties-sheet', initialScreen: 'home',
                interact: (t) async {
              await _tap(t, 'builder-node-home.hero');
              await _tap(t, 'builder-properties');
            }),
        skip: !_run);
    testWidgets('06 remember editor light',
        (t) => shot(t, '06-remember-editor', initialScreen: 'remember'),
        skip: !_run);
    testWidgets(
        '06 remember editor dark',
        (t) => shot(t, '06-remember-editor',
            dark: true, initialScreen: 'remember'),
        skip: !_run);
    testWidgets(
        '07 customized home',
        (t) => shot(t, '07-customized-home', initialScreen: 'home',
                interact: (t) async {
              await _tap(t, 'builder-node-home.ticker');
              await _tap(t, 'builder-toggle-visible');
              await _tap(t, 'builder-tab-add');
              await _tap(t, 'builder-add-ui.heading');
            }),
        skip: !_run);
    testWidgets(
        '08 move-to sheet invalid reasons',
        (t) =>
            shot(t, '08-move-to', initialScreen: 'home', interact: (t) async {
              await _tap(t, 'builder-tab-add');
              await _tap(t, 'builder-add-layout.row');
              await _tap(t, 'builder-node-home.story_list');
              await _tap(t, 'builder-move-to');
            }),
        skip: !_run);
    testWidgets('no rendering exceptions', (t) async {
      expect(exceptions, isEmpty, reason: exceptions.join('\n'));
    }, skip: !_run);
  });
}
