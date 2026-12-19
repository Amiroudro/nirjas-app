/// Phase 3 Group 1 screenshot test: Home (Today) + 4-tab shell nav.
/// BEFORE shots used golden names `home-before-*` (captured
/// 2026-11-27 before the rebuild); AFTER shots use `home-after-*`.
/// Run with --update-goldens to (re)generate, then copy the PNGs to
/// ~/workspace/goals/sarangsho-plus-engine-and-reader/files/phase3-shots/g1/
/// and READ them before reporting. Asserts no overflow exception.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/main.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

late AppState sharedState;

Future<void> _loadFonts() async {
  for (final (family, asset) in [
    // Hind Siliguri REMOVED 2026-11-28 (Rudro dislikes it) — body is Noto Sans Bengali now; picker fonts load below.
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
  // Material Icons (Phase 2 §1.4.5): without this every icon in the
  // goldens is a tofu square. Guarded — if the SDK path is absent
  // the tests still pass, the goldens just show tofu squares.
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
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    sharedState = AppState();
    await sharedState.init();
    await sharedState.setLang('bn');
    await _loadFonts();
    final result = await loadEditions();
    await sharedState.setEditions(
      result.editions,
      result.correctConsecutive,
      result.correctRule,
    );
  });

  Future<void> shot(
    WidgetTester tester,
    String name, {
    Size size = const Size(390, 844),
    bool dark = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          textScaler: TextScaler.linear(1.0),
        ),
        child: MaterialApp(
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          debugShowCheckedModeBanner: false,
          home: AppShell(state: sharedState),
        ),
      ),
    );
    await _pump(tester);
    await _pump(tester, steps: 5);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phase3-g1/$name.png'),
    );
  }

  group('phase3 g1 shots', () {
    testWidgets('home after light', (t) async {
      await shot(t, 'home-after-light');
      // 4-tab nav (§6.1): exactly four items, Learn gone. 'পড়ুন'
      // appears twice by design (nav label + mission step).
      expect(find.text('পড়ুন'), findsWidgets);
      expect(find.text('অনুশীলন'), findsOneWidget);
      expect(find.text('পরীক্ষা'), findsOneWidget);
      expect(find.text('আমি'), findsOneWidget);
      expect(find.text('শিখুন'), findsNothing);
      // §9.2 order markers on Today.
      expect(find.text('নির্যাস'), findsOneWidget);
      expect(find.text('৩০ সেকেন্ডে পড়ুন'), findsOneWidget);
      expect(find.text('আজকের মিশন'), findsOneWidget);
      // The Explore entry sits below the story list (§6.3), so
      // scroll it into view before asserting it exists.
      await t.drag(find.byType(CustomScrollView), const Offset(0, -800));
      await t.pump(const Duration(milliseconds: 300));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('অন্বেষণ'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
    testWidgets('home after dark', (t) async {
      await shot(t, 'home-after-dark', dark: true);
    });
  });

  group('phase3 g1 me tab', () {
    testWidgets('me hub builds with stats and rows', (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            textScaler: TextScaler.linear(1.0),
          ),
          child: MaterialApp(
            theme: buildLightTheme(),
            darkTheme: buildDarkTheme(),
            themeMode: ThemeMode.light,
            debugShowCheckedModeBanner: false,
            home: AppShell(state: sharedState),
          ),
        ),
      );
      await _pump(t);
      await t.tap(find.text('আমি'));
      await _pump(t);
      expect(find.text('আমার প্রস্তুতি'), findsOneWidget);
      expect(find.text('পাসপোর্ট স্ট্যাম্প বই'), findsOneWidget);
      expect(find.text('আপনার সবচেয়ে কঠিন'), findsOneWidget);
      expect(find.text('সংরক্ষিত'), findsOneWidget);
      expect(find.text('প্রোফাইল'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });

  group('phase3 g1 app state api', () {
    // NOTE: SharedPreferences.getInstance() caches one instance per
    // test run, so these tests clear the exact keys they use
    // instead of re-seeding mock values (setMockInitialValues only
    // affects instances created after it).
    test('theme mode defaults to system and persists', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('theme_mode');
      await prefs.remove('dark_mode');
      final state = AppState();
      await state.init();
      expect(state.themeMode, ThemeMode.system);
      state.setThemeMode(ThemeMode.dark);
      expect(state.themeMode, ThemeMode.dark);
      expect(state.darkMode, isTrue);
      final again = AppState();
      await again.init();
      expect(again.themeMode, ThemeMode.dark);
      expect(again.darkMode, isTrue);
      again.setThemeMode(ThemeMode.system);
      expect(again.themeMode, ThemeMode.system);
    });

    test('legacy dark_mode bool migrates to an explicit theme', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('theme_mode');
      await prefs.setBool('dark_mode', true);
      final state = AppState();
      await state.init();
      expect(state.themeMode, ThemeMode.dark);
    });

    test('reading tier defaults to 2min, validates, persists', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('reading_tier');
      final state = AppState();
      await state.init();
      expect(state.readingTier, '2min');
      state.setReadingTier('30s');
      expect(state.readingTier, '30s');
      state.setReadingTier('bogus');
      expect(state.readingTier, '30s');
      final again = AppState();
      await again.init();
      expect(again.readingTier, '30s');
    });

    test('compact density defaults false and persists', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('compact_density');
      final state = AppState();
      await state.init();
      expect(state.compactDensity, isFalse);
      state.setCompactDensity(true);
      expect(state.compactDensity, isTrue);
      final again = AppState();
      await again.init();
      expect(again.compactDensity, isTrue);
    });
  });
}
