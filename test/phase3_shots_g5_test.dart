/// Phase 3 Group 5 screenshot harness: Exam desk, Me (Profile),
/// Onboarding (step 1 + Goal Pick steps 2-3), Splash.
///
/// Light + dark at 390x844. First run creates the goldens:
///   flutter test test/phase3_shots_g5_test.dart --update-goldens
/// Then READ every PNG in test/goldens/phase3-g5/ yourself and fix
/// any overflow, invisible text or clipped label before reporting.
///
/// Overflow exceptions are PRINTED, not asserted, so a before-shot
/// run still writes its goldens even when the old screen overflows;
/// the log line "G5-EXCEPTION" names the screen. The after-state
/// must print no G5-EXCEPTION line for any shot.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/bcs_challenge_screen.dart';
import 'package:nirjas/screens/exam_desk_screen.dart';
import 'package:nirjas/screens/hardest_week_screen.dart';
import 'package:nirjas/screens/onboarding_screen.dart';
import 'package:nirjas/screens/profile_screen.dart';
import 'package:nirjas/screens/splash_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

late AppState sharedState;

/// Pre-parsed exam-desk data. The screen's own comment says
/// rootBundle loads started from initState do not drain inside a
/// testWidgets body that already loaded the editions in setUpAll, so
/// the constructor seam (tables/notices/pastPapers) is used here to
/// show the loaded desk instead of its spinner.
late List<SyllabusWeights> examTables;
late List<ExamNotice> examNotices;
late List<PastPaperQuestion> examPapers;

/// Loads the bundled fonts so shots render real glyphs (the same
/// reason as stage3_golden_test.dart: without this, Bengali renders
/// as tofu blocks).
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
  // Material Icons (Phase 2 report §1.4.5): the test harness does
  // not load the icon font, so every icon renders as an empty
  // square. Load it from the Flutter SDK cache when present;
  // guarded, so the tests still run without it.
  final iconPath =
      '${Platform.environment['HOME']}/tools/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  final iconFile = File(iconPath);
  if (iconFile.existsSync()) {
    final iconData = await iconFile.readAsBytes();
    final iconLoader = FontLoader('MaterialIcons')
      ..addFont(Future.value(
          ByteData.view(iconData.buffer)));
    await iconLoader.load();
  }
}

/// Parses the exam-desk asset files the same way the screen does,
/// so the test can pass pre-parsed data through its constructor seam.
Future<void> _loadExamData() async {
  final weightsRaw =
      await rootBundle.loadString('assets/syllabus-weights.json');
  final weightsDecoded = jsonDecode(weightsRaw) as Map<String, dynamic>;
  examTables = (weightsDecoded['tables'] as List? ?? const [])
      .whereType<Map<String, dynamic>>()
      .map(SyllabusWeights.fromJson)
      .toList();
  final noticesRaw = await rootBundle.loadString('assets/exam-notices.json');
  final noticesDecoded = jsonDecode(noticesRaw) as Map<String, dynamic>;
  examNotices = (noticesDecoded['notices'] as List? ?? const [])
      .whereType<Map<String, dynamic>>()
      .map(ExamNotice.fromJson)
      .toList();
  final papersRaw =
      await rootBundle.loadString('assets/past-paper-bank.json');
  final papersDecoded = jsonDecode(papersRaw) as Map<String, dynamic>;
  examPapers = (papersDecoded['questions'] as List? ?? const [])
      .whereType<Map<String, dynamic>>()
      .map(PastPaperQuestion.fromJson)
      .where((q) => (q.sourceUrl ?? '').isNotEmpty)
      .toList();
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
    // init() fires the syllabus-weights and fact-ledger loads
    // without awaiting them (they hang testWidgets bodies); await
    // them here so the desk's coverage map and the Living Facts
    // entry render their real data in the shots.
    await sharedState.loadSyllabusWeights();
    await sharedState.loadFactLedger();
    // Shots document the Bengali UI (as stage3 does); the English
    // default is covered by english_default_test, not here.
    await sharedState.setLang('bn');
    await _loadFonts();
    await _loadExamData();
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
    Size size = const Size(390, 844),
    bool dark = false,
    double textScale = 1.0,
    Future<void> Function(WidgetTester tester)? interact,
  }) async {
    tester.view.physicalSize = size;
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
          home: home,
        ),
      ),
    );
    await _pump(tester);
    if (interact != null) {
      await interact(tester);
      await _pump(tester, steps: 10);
    }
    await _pump(tester, steps: 5);
    final err = tester.takeException();
    if (err != null) {
      // Printed, not failed: the before-state is expected to
      // overflow in places (§13.1). The after-state must not.
      // ignore: avoid_print
      print('G5-EXCEPTION $name: $err');
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phase3-g5/$name.png'),
    );
  }

  group('phase3 g5 shots', () {
    testWidgets('examdesk light', (t) async {
      await shot(
        t,
        'examdesk-light',
        ExamDeskScreen(
          state: sharedState,
          tables: examTables,
          notices: examNotices,
          pastPapers: examPapers,
        ),
      );
    });
    testWidgets('examdesk dark', (t) async {
      await shot(
        t,
        'examdesk-dark',
        ExamDeskScreen(
          state: sharedState,
          tables: examTables,
          notices: examNotices,
          pastPapers: examPapers,
        ),
        dark: true,
      );
    });
    testWidgets('me light', (t) async {
      // ProfileScreen is a tab body: in the app it sits inside
      // AppShell's Scaffold, which supplies the Material ancestor
      // the download TextField needs. The harness provides it here.
      await shot(
        t,
        'me-light',
        Scaffold(body: ProfileScreen(state: sharedState)),
      );
    });
    testWidgets('me dark', (t) async {
      await shot(
        t,
        'me-dark',
        Scaffold(body: ProfileScreen(state: sharedState)),
        dark: true,
      );
    });
    testWidgets('me stats light', (t) async {
      await shot(
        t,
        'me-stats-light',
        Scaffold(body: ProfileScreen(state: sharedState)),
        interact: (tester) async {
          await tester.drag(
            find.byType(ListView).first,
            const Offset(0, -900),
          );
        },
      );
    });
    testWidgets('me stats dark', (t) async {
      await shot(
        t,
        'me-stats-dark',
        Scaffold(body: ProfileScreen(state: sharedState)),
        dark: true,
        interact: (tester) async {
          await tester.drag(
            find.byType(ListView).first,
            const Offset(0, -900),
          );
        },
      );
    });
    testWidgets('onboarding light', (t) async {
      await shot(
        t,
        'onboarding-light',
        OnboardingScreen(state: sharedState, onNext: () {}),
      );
    });
    testWidgets('onboarding dark', (t) async {
      await shot(
        t,
        'onboarding-dark',
        OnboardingScreen(state: sharedState, onNext: () {}),
        dark: true,
      );
    });
    testWidgets('goalpick light', (t) async {
      await shot(
        t,
        'goalpick-light',
        GoalPickScreen(state: sharedState, onDone: () {}),
      );
    });
    testWidgets('goalpick dark', (t) async {
      await shot(
        t,
        'goalpick-dark',
        GoalPickScreen(state: sharedState, onDone: () {}),
        dark: true,
      );
    });
    testWidgets('splash light', (t) async {
      await shot(t, 'splash-light', SplashScreen(state: sharedState));
    });
    testWidgets('splash dark', (t) async {
      await shot(
        t,
        'splash-dark',
        SplashScreen(state: sharedState),
        dark: true,
      );
    });
    testWidgets('challenge light', (t) async {
      await shot(
        t,
        'challenge-light',
        BcsChallengeScreen(state: sharedState),
      );
    });
    testWidgets('hardest light', (t) async {
      await shot(
        t,
        'hardest-light',
        HardestWeekScreen(state: sharedState),
      );
    });
    testWidgets('me xlarge', (t) async {
      await shot(
        t,
        'me-xlarge',
        Scaffold(body: ProfileScreen(state: sharedState)),
        textScale: 1.3,
      );
    });
    testWidgets('examdesk xlarge', (t) async {
      await shot(
        t,
        'examdesk-xlarge',
        ExamDeskScreen(
          state: sharedState,
          tables: examTables,
          notices: examNotices,
          pastPapers: examPapers,
        ),
        textScale: 1.3,
      );
    });
    testWidgets('examdesk interactions', (t) async {
      await shot(
        t,
        'examdesk-open-light',
        ExamDeskScreen(
          state: sharedState,
          tables: examTables,
          notices: examNotices,
          pastPapers: examPapers,
        ),
        interact: (tester) async {
          // Open the top about accordion: its long paragraph must
          // appear exactly once, behind the chevron.
          await tester.tap(find.text('এই ডেস্ক কীভাবে কাজ করে'));
          await tester.pump(const Duration(milliseconds: 300));
          expect(
            find.textContaining('ভাইভা ১০০ নম্বর'),
            findsOneWidget,
          );
          // Scroll to the syllabus map first. Since P3 the exam
          // tree renders as one column, so both the weights
          // card's row and the map's block (same subject name)
          // are in the tree; the map block is the last match.
          await tester.scrollUntilVisible(
            find.text('সিলেবাসের নম্বরভিত্তিক মানচিত্র'),
            500,
          );
          await tester.pump(const Duration(milliseconds: 300));
          final subject = find.text('বাংলা ভাষা ও সাহিত্য').last;
          await tester.ensureVisible(subject);
          await tester.pump(const Duration(milliseconds: 300));
          await tester.tap(subject);
          await tester.pump(const Duration(milliseconds: 300));
          expect(
            find.textContaining('গল্প:').evaluate().isNotEmpty ||
                find.text('এখনো যাচাই হয়নি').evaluate().isNotEmpty,
            isTrue,
          );
          // Expand every "see more" row that is visible.
          for (var i = 0; i < 3; i++) {
            final more = find.textContaining('আরও দেখুন');
            if (more.evaluate().isEmpty) break;
            await tester.ensureVisible(more.first);
            await tester.pump(const Duration(milliseconds: 300));
            await tester.tap(more.first);
            await tester.pump(const Duration(milliseconds: 300));
          }
        },
      );
    });
  });

  group('phase3 g5 contract', () {
    test('theme and density contract round-trips', () async {
      // The real AppState members (Phase 3 merge: the profile
      // extension bridge is deleted). Setting the theme must also
      // move darkMode, which is what the shell reads to change every
      // screen immediately (§13.8). The setters are sync (void).
      sharedState.setThemeMode(ThemeMode.dark);
      expect(sharedState.themeMode, ThemeMode.dark);
      expect(sharedState.darkMode, isTrue);
      sharedState.setThemeMode(ThemeMode.light);
      expect(sharedState.themeMode, ThemeMode.light);
      expect(sharedState.darkMode, isFalse);
      sharedState.setThemeMode(ThemeMode.system);
      expect(sharedState.themeMode, ThemeMode.system);
      expect(sharedState.compactDensity, isFalse);
      sharedState.setCompactDensity(true);
      expect(sharedState.compactDensity, isTrue);
      sharedState.setCompactDensity(false);
      expect(sharedState.compactDensity, isFalse);
    });
  });
}
