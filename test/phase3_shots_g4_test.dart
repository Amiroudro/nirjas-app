/// Phase 3 Group 4 screenshot shots: practice hub, quiz runner,
/// flashcards, word garden (vocabulary lab). Light + dark, 390x844.
///
/// First run creates the goldens (run with --update-goldens), then
/// copy them to the goal folder as <screen>-before/after-light.png
/// and <screen>-before/after-dark.png. READ every PNG yourself and
/// fix any overflow, invisible text or clipped label before
/// reporting. Asserts no overflow (takeException null) as well as
/// the golden match.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/screens/flashcard_screen.dart';
import 'package:nirjas/screens/practice_screen.dart';
import 'package:nirjas/screens/quiz_screen.dart';
import 'package:nirjas/screens/vocabulary_lab_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

late AppState sharedState;

/// Loads the bundled fonts so shots render real glyphs (the
/// 'শুভ সকাল' tofu flake in the old goldens came from missing
/// fonts in the test harness).
Future<void> _loadFonts() async {
  for (final (family, asset) in [
    ('AnekBangla', 'assets/fonts/AnekBangla-SemiBold.ttf'),
    ('Gelasio', 'assets/fonts/Gelasio[wght].ttf'),
    ('AnekBangla', 'assets/fonts/AnekBangla-ExtraBold.ttf'),
    // Hind Siliguri REMOVED 2026-11-28 (Rudro dislikes it) — body is Noto Sans Bengali now; picker fonts load below.
    ('NotoSerifBengali', 'assets/fonts/NotoSerifBengali-Variable.ttf'),
    ('NotoSerifBengali', 'assets/fonts/NotoSerifBengali-Bold.ttf'),
    ('Lipishree', 'assets/fonts/Lipishree-Regular.ttf'),
    ('Kalpana', 'assets/fonts/Kalpana-Regular.ttf'),
    ('Atma', 'assets/fonts/Atma-Regular.ttf'),
    ('Atma', 'assets/fonts/Atma-Bold.ttf'),
    ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Regular.ttf'),
    ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Bold.ttf'),
  ]) {
    final data = await rootBundle.load(asset);
    final loader = FontLoader(family)..addFont(Future.value(data));
    await loader.load();
  }
  // Material Icons are NOT a bundle asset, so the harness renders every
  // Icon as an empty square unless the SDK font is loaded (the
  // before-shots showed tofu squares). Load it from the Flutter SDK
  // cache when present; if the path is absent (another machine), skip
  // quietly — the tests still pass, the goldens just show tofu.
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
  // NOTE: IPA text (e.g. /ɪnˈtruːʒən/) still shows tofu in the
  // harness: no bundled font carries IPA Extensions (checked 0/6
  // probe glyphs in every bundled TTF) and the token styles fall
  // back only to NotoSansBengali, which lacks IPA too. On a real
  // phone Flutter falls back to the system Roboto, which covers
  // IPA — so this is a harness-only rendering gap, not an app bug.
  // (Loading the SDK Roboto here was tried and changed nothing,
  // because the styles' fontFamilyFallback does not include it.)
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
    String name,
    Widget home, {
    bool dark = false,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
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
          home: home,
        ),
      ),
    );
    await _pump(tester);
    await _pump(tester, steps: 5);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phase3-g4/$name.png'),
    );
  }

  /// The quiz runner (§9.6) is reached by tapping the edition-quiz
  /// start button on the quiz hub.
  Future<void> shotQuizRunner(
    WidgetTester tester,
    String name, {
    bool dark = false,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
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
          home: QuizScreen(state: sharedState),
        ),
      ),
    );
    await _pump(tester);
    await tester.tap(find.text(sharedState.t('startQuiz')));
    await _pump(tester);
    await _pump(tester, steps: 5);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phase3-g4/$name.png'),
    );
  }

  group('phase3 g4 shots', () {
    testWidgets('practice after light', (t) async {
      await shot(
        t,
        'practice-after-light',
        Scaffold(body: PracticeScreen(state: sharedState)),
      );
    });
    testWidgets('practice after dark', (t) async {
      await shot(
        t,
        'practice-after-dark',
        Scaffold(body: PracticeScreen(state: sharedState)),
        dark: true,
      );
    });
    testWidgets('quiz after light', (t) async {
      await shotQuizRunner(t, 'quiz-after-light');
    });
    testWidgets('quiz after dark', (t) async {
      await shotQuizRunner(t, 'quiz-after-dark', dark: true);
    });
    testWidgets('flashcards after light', (t) async {
      await shot(
        t,
        'flashcards-after-light',
        FlashcardScreen(state: sharedState),
      );
    });
    testWidgets('flashcards after dark', (t) async {
      await shot(
        t,
        'flashcards-after-dark',
        FlashcardScreen(state: sharedState),
        dark: true,
      );
    });
    testWidgets('wordgarden after light', (t) async {
      await shot(
        t,
        'wordgarden-after-light',
        VocabularyLabScreen(state: sharedState),
      );
    });
    testWidgets('wordgarden after dark', (t) async {
      await shot(
        t,
        'wordgarden-after-dark',
        VocabularyLabScreen(state: sharedState),
        dark: true,
      );
    });
  });
}
