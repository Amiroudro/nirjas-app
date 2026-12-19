/// P3 M6 final visual QA sweep (2026-12-18).
///
/// Test-rendered screenshots (NO device/emulator) filling the
/// final-sweep gaps: customized arrangements in dark mode, real
/// screens under a customized profile (light + dark) vs default,
/// editing state with selection, properties/browser in dark,
/// narrow geometry and large font scale on customized screens.
/// Real bundled edition data + real fonts, Bengali-first.
/// PNGs land in ~/workspace/nirjas-p3-visual-qa/ (29-42);
/// rendering exceptions are collected and asserted empty.
///
/// Skipped in normal runs: P3_M6_QA=1 flutter test
/// test/p3_m6_visual_qa_test.dart
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/screens/exam_desk_screen.dart';
import 'package:nirjas/screens/home_screen.dart';
import 'package:nirjas/screens/me_hub_screen.dart';
import 'package:nirjas/screens/practice_screen.dart';
import 'package:nirjas/screens/visual_builder_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/ui_engine/ui_engine.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _outDir = '/home/hatch/workspace/nirjas-p3-visual-qa';
final _run = Platform.environment['P3_M6_QA'] == '1';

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

/// A visibly customized profile built through the real structural
/// ops: home ticker+notices hidden, hero capped at 2, practice
/// search entry added + challenge hidden, exam notices hidden,
/// Me saved hidden.
UiProfile _customized() {
  final ops = UiStructuralOps(clock: () => DateTime.utc(2026, 12, 18, 23));
  var p = defaultUiProfile();
  UiProfile must(UiEditOutcome out) {
    expect(out.ok, isTrue, reason: '${out.rejection}');
    return out.profile!;
  }

  p = must(ops.setNodeVisible(p, 'home', 'home.ticker', false));
  p = must(ops.setNodeVisible(p, 'home', 'home.notices', false));
  p = must(ops.setNodeProps(p, 'home', 'home.hero', {'count': 2}));
  p = must(ops.addNode(p, 'practice',
      parentId: 'practice.root', type: 'search.entry', index: 0));
  p = must(ops.setNodeVisible(p, 'practice', 'practice.challenge', false));
  p = must(ops.setNodeVisible(p, 'exam', 'exam.notices', false));
  p = must(ops.setNodeVisible(p, 'me', 'me.saved', false));
  return p;
}

Future<UiProfileController> _customController() async {
  final c = _controller();
  await c.ensureLoaded();
  final created = c.createProfile(name: 'M6 QA', source: _customized());
  c.activateProfile(created.profileId);
  return c;
}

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
    File('$_outDir/manifest-m6.tsv')
        .writeAsStringSync('${manifest.join('\n')}\n');
    // ignore: avoid_print
    print('P3-M6-QA exceptions (${exceptions.length}):');
    for (final e in exceptions) {
      // ignore: avoid_print
      print('  $e');
    }
  });

  Future<void> shot(
    WidgetTester tester,
    String slug, {
    bool dark = false,
    double width = 390,
    double textScale = 1.0,
    String? initialScreen,
    bool customized = false,
    Widget Function(UiProfileController)? home,
    Future<void> Function(WidgetTester)? interact,
  }) async {
    state.lang = 'bn';
    state.newsLang = 'bn';
    final label = '$slug-${dark ? 'dark' : 'light'}';
    final key = GlobalKey();
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final controller =
        customized ? await _customController() : _controller();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          debugShowCheckedModeBanner: false,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: home?.call(controller) ??
              VisualBuilderScreen(
                state: state,
                controller: controller,
                initialScreen: initialScreen,
              ),
        ),
      ),
    );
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
    manifest.add(
        '$label.png\t${dark ? 'dark' : 'light'}\tbn\t${width.toInt()}dp\t${textScale}x\t${customized ? 'customized' : 'default'}');
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$_outDir/$label.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
    });
  }

  group('p3 m6 final visual qa', () {
    testWidgets(
        '29 customized home editor dark',
        (t) => shot(t, '29-custom-home-editor',
            dark: true, initialScreen: 'home', customized: true),
        skip: !_run);
    testWidgets(
        '30 customized practice editor dark',
        (t) => shot(t, '30-custom-practice-editor',
            dark: true, initialScreen: 'practice', customized: true),
        skip: !_run);
    testWidgets(
        '31 customized exam editor dark',
        (t) => shot(t, '31-custom-exam-editor',
            dark: true, initialScreen: 'exam', customized: true),
        skip: !_run);
    testWidgets(
        '32 real home default light',
        (t) => shot(t, '32-real-home-default',
            home: (c) => Scaffold(body: SafeArea(child: HomeScreen(state: state, uiController: c)))),
        skip: !_run);
    testWidgets(
        '33 real home customized light',
        (t) => shot(t, '33-real-home-custom',
            customized: true,
            home: (c) => Scaffold(body: SafeArea(child: HomeScreen(state: state, uiController: c)))),
        skip: !_run);
    testWidgets(
        '34 real home customized dark',
        (t) => shot(t, '34-real-home-custom',
            dark: true,
            customized: true,
            home: (c) => Scaffold(body: SafeArea(child: HomeScreen(state: state, uiController: c)))),
        skip: !_run);
    testWidgets(
        '35 real practice customized dark',
        (t) => shot(t, '35-real-practice-custom',
            dark: true,
            customized: true,
            home: (c) => Scaffold(
                body: SafeArea(
                    child: PracticeScreen(state: state, uiController: c)))),
        skip: !_run);
    testWidgets(
        '36 real me customized light',
        (t) => shot(t, '36-real-me-custom',
            customized: true,
            home: (c) => Scaffold(
                body: SafeArea(
                    child: ProgressHub(state: state, uiController: c)))),
        skip: !_run);
    testWidgets(
        '37 editing state selected node dark',
        (t) => shot(t, '37-editing-selected',
            dark: true,
            initialScreen: 'home',
            interact: (t) async {
              await _tap(t, 'builder-node-home.hero');
              await _tap(t, 'builder-toggle-visible');
            }),
        skip: !_run);
    testWidgets(
        '38 component browser home dark',
        (t) => shot(t, '38-home-browser',
            dark: true,
            initialScreen: 'home',
            interact: (t) => _tap(t, 'builder-tab-add')),
        skip: !_run);
    testWidgets(
        '39 properties sheet dark',
        (t) => shot(t, '39-properties',
            dark: true,
            initialScreen: 'home',
            interact: (t) async {
              await _tap(t, 'builder-node-home.hero');
              await _tap(t, 'builder-properties');
            }),
        skip: !_run);
    testWidgets(
        '40 narrow customized home editor 320 1.3x',
        (t) => shot(t, '40-narrow-custom-home-editor',
            width: 320,
            textScale: 1.3,
            initialScreen: 'home',
            customized: true),
        skip: !_run);
    testWidgets(
        '41 font 2x customized practice editor dark 360',
        (t) => shot(t, '41-font2-custom-practice-editor',
            dark: true,
            width: 360,
            textScale: 2.0,
            initialScreen: 'practice',
            customized: true),
        skip: !_run);
    testWidgets(
        '42 customized vocab editor dark',
        (t) => shot(t, '42-custom-vocab-editor',
            dark: true, initialScreen: 'vocab', customized: true),
        skip: !_run);
    testWidgets('no rendering exceptions', (t) async {
      expect(exceptions, isEmpty, reason: exceptions.join('\n'));
    }, skip: !_run);
  });
}
