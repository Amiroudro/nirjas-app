/// P3 M4 visual QA capture harness (2026-12-18).
///
/// Test-rendered screenshots (NO device/emulator) of the newly
/// integrated screens in the Visual Builder — Practice/Exam FULL,
/// Vocabulary/English/Me/Knowledge LIMITED — light + dark,
/// Bengali-first, real bundled edition data, plus customized
/// arrangements staged through the builder UI itself. PNGs land
/// in ~/workspace/nirjas-p3-visual-qa/; rendering exceptions are
/// collected and asserted empty.
///
/// Skipped in normal runs: P3_M4_QA=1 flutter test
/// test/p3_m4_visual_qa_test.dart
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/screens/exam_desk_screen.dart';
import 'package:nirjas/screens/me_hub_screen.dart';
import 'package:nirjas/screens/practice_screen.dart';
import 'package:nirjas/screens/visual_builder_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/ui_engine/ui_engine.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _outDir = '/home/hatch/workspace/nirjas-p3-visual-qa';
final _run = Platform.environment['P3_M4_QA'] == '1';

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
  final finder = find.byKey(ValueKey(key), skipOffstage: false);
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 240,
        scrollable: find.byType(Scrollable).last);
  }
  await tester.ensureVisible(finder);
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
    await preloadExamDeskData();
    Directory(_outDir).createSync(recursive: true);
  });

  tearDownAll(() {
    if (!_run) return;
    File('$_outDir/manifest-m4.tsv')
        .writeAsStringSync('${manifest.join('\n')}\n');
    // ignore: avoid_print
    print('P3-M4-QA exceptions (${exceptions.length}):');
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
    Widget Function(UiProfileController)? home,
    Future<void> Function(WidgetTester)? interact,
  }) async {
    state.lang = 'bn';
    state.newsLang = 'bn';
    final label = '$slug-${dark ? 'dark' : 'light'}';
    final key = GlobalKey();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final controller = _controller();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          debugShowCheckedModeBanner: false,
          home: home?.call(controller) ??
              VisualBuilderScreen(
                state: state,
                controller: controller,
                initialScreen: initialScreen,
              ),
        ),
      ),
    );
    // Let real async asset loads (exam tables) complete.
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)));
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (interact != null) await interact(tester);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final ex = tester.takeException();
    if (ex != null) exceptions.add('$label :: $ex');
    manifest.add('$label.png\t${dark ? 'dark' : 'light'}\tbn');
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$_outDir/$label.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
    });
  }

  group('p3 m4 visual qa', () {
    testWidgets(
        '09 selector all screens light', (t) => shot(t, '09-selector-all'),
        skip: !_run);
    testWidgets('09 selector all screens dark',
        (t) => shot(t, '09-selector-all', dark: true),
        skip: !_run);
    testWidgets('10 practice editor light',
        (t) => shot(t, '10-practice-editor', initialScreen: 'practice'),
        skip: !_run);
    testWidgets(
        '10 practice editor dark',
        (t) => shot(t, '10-practice-editor',
            dark: true, initialScreen: 'practice'),
        skip: !_run);
    testWidgets(
        '11 practice customized',
        (t) => shot(t, '11-practice-customized', initialScreen: 'practice',
                interact: (t) async {
              await _tap(t, 'builder-node-practice.challenge');
              await _tap(t, 'builder-toggle-visible');
              await _tap(t, 'builder-tab-add');
              await _tap(t, 'builder-add-search.entry');
            }),
        skip: !_run);
    testWidgets(
        '12 practice browser',
        (t) => shot(t, '12-practice-browser',
            initialScreen: 'practice',
            interact: (t) => _tap(t, 'builder-tab-add')),
        skip: !_run);
    testWidgets('13 exam editor light',
        (t) => shot(t, '13-exam-editor', initialScreen: 'exam'),
        skip: !_run);
    testWidgets('13 exam editor dark',
        (t) => shot(t, '13-exam-editor', dark: true, initialScreen: 'exam'),
        skip: !_run);
    testWidgets(
        '14 exam customized',
        (t) => shot(t, '14-exam-customized', initialScreen: 'exam',
                interact: (t) async {
              await _tap(t, 'builder-node-exam.notices');
              await _tap(t, 'builder-toggle-visible');
            }),
        skip: !_run);
    testWidgets('15 vocab editor light',
        (t) => shot(t, '15-vocab-editor', initialScreen: 'vocab'),
        skip: !_run);
    testWidgets('15 vocab editor dark',
        (t) => shot(t, '15-vocab-editor', dark: true, initialScreen: 'vocab'),
        skip: !_run);
    testWidgets('16 english editor light',
        (t) => shot(t, '16-english-editor', initialScreen: 'english'),
        skip: !_run);
    testWidgets(
        '16 english editor dark',
        (t) =>
            shot(t, '16-english-editor', dark: true, initialScreen: 'english'),
        skip: !_run);
    testWidgets('17 me editor light',
        (t) => shot(t, '17-me-editor', initialScreen: 'me'),
        skip: !_run);
    testWidgets('17 me editor dark',
        (t) => shot(t, '17-me-editor', dark: true, initialScreen: 'me'),
        skip: !_run);
    testWidgets('18 knowledge editor light',
        (t) => shot(t, '18-knowledge-editor', initialScreen: 'knowledge'),
        skip: !_run);
    testWidgets(
        '18 knowledge editor dark',
        (t) => shot(t, '18-knowledge-editor',
            dark: true, initialScreen: 'knowledge'),
        skip: !_run);
    testWidgets(
        '19 real practice default',
        (t) => shot(t, '19-real-practice',
            home: (c) => Scaffold(
                body: SafeArea(
                    child: PracticeScreen(state: state, uiController: c)))),
        skip: !_run);
    testWidgets(
        '20 real exam default',
        (t) => shot(t, '20-real-exam',
            home: (c) => ExamDeskScreen(state: state, uiController: c)),
        skip: !_run);
    testWidgets(
        '21 real me default',
        (t) => shot(t, '21-real-me',
            home: (c) => Scaffold(
                body: SafeArea(
                    child: ProgressHub(state: state, uiController: c)))),
        skip: !_run);
    testWidgets('no rendering exceptions', (t) async {
      expect(exceptions, isEmpty, reason: exceptions.join('\n'));
    }, skip: !_run);
  });
}
