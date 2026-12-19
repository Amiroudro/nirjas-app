/// P3 M5 accessibility visual QA capture harness (2026-12-18).
///
/// Test-rendered screenshots (NO device/emulator) of the Visual
/// Builder at accessibility geometries: 320/360dp widths,
/// 1.3x/2.0x font scale, light + dark, Bengali-first with real
/// bundled edition data and real fonts. PNGs land in
/// ~/workspace/nirjas-p3-visual-qa/ (22-28 a11y set);
/// rendering exceptions are collected and asserted empty.
///
/// Skipped in normal runs: P3_M5_QA=1 flutter test
/// test/p3_m5_visual_qa_test.dart
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/screens/exam_desk_screen.dart';
import 'package:nirjas/screens/visual_builder_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/ui_engine/ui_engine.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _outDir = '/home/hatch/workspace/nirjas-p3-visual-qa';
final _run = Platform.environment['P3_M5_QA'] == '1';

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
    File('$_outDir/manifest-m5.tsv')
        .writeAsStringSync('${manifest.join('\n')}\n');
    // ignore: avoid_print
    print('P3-M5-QA exceptions (${exceptions.length}):');
    for (final e in exceptions) {
      // ignore: avoid_print
      print('  $e');
    }
  });

  Future<void> shot(
    WidgetTester tester,
    String slug, {
    bool dark = false,
    double width = 360,
    double textScale = 1.0,
    String lang = 'bn',
    String? initialScreen,
  }) async {
    state.lang = lang;
    state.newsLang = lang;
    final label = '$slug-${dark ? 'dark' : 'light'}';
    final key = GlobalKey();
    tester.view.physicalSize = Size(width, 844);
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
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: VisualBuilderScreen(
            state: state,
            controller:
                UiProfileController(profileStore: MemoryDesignProfileStore()),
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
    final ex = tester.takeException();
    if (ex != null) exceptions.add('$label :: $ex');
    manifest.add(
        '$label.png\t${dark ? 'dark' : 'light'}\t$lang\t${width.toInt()}dp\t${textScale}x');
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$_outDir/$label.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
    });
    expect(ex, isNull, reason: label);
  }

  group('p3 m5 a11y visual qa', () {
    testWidgets('22 selector 320 2.0x dark',
        (t) => shot(t, '22-a11y-selector-320-2x', dark: true, width: 320, textScale: 2.0),
        skip: !_run);
    testWidgets('23 home editor 320 2.0x light',
        (t) => shot(t, '23-a11y-home-320-2x', width: 320, textScale: 2.0, initialScreen: 'home'),
        skip: !_run);
    testWidgets('24 home editor 360 1.3x dark',
        (t) => shot(t, '24-a11y-home-360-13x', dark: true, width: 360, textScale: 1.3, initialScreen: 'home'),
        skip: !_run);
    testWidgets('25 practice editor 320 2.0x light',
        (t) => shot(t, '25-a11y-practice-320-2x', width: 320, textScale: 2.0, initialScreen: 'practice'),
        skip: !_run);
    testWidgets('26 me editor 360 2.0x dark en',
        (t) => shot(t, '26-a11y-me-360-2x-en', dark: true, width: 360, textScale: 2.0, lang: 'en', initialScreen: 'me'),
        skip: !_run);
    testWidgets('27 home editor 320 1.3x light',
        (t) => shot(t, '27-a11y-home-320-13x', width: 320, textScale: 1.3, initialScreen: 'home'),
        skip: !_run);
    testWidgets('28 exam editor 360 1.0x light',
        (t) => shot(t, '28-a11y-exam-360-1x', width: 360, textScale: 1.0, initialScreen: 'exam'),
        skip: !_run);
  });
}
