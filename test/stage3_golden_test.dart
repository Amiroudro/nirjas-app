/// Stage 3 golden screenshots: Home, Words, Quiz home, Profile.
///
/// Light + dark, small phone (390x844) + large (768x1024), and 200%
/// text scale at the small size. First run creates the goldens:
///   flutter test test/stage3_golden_test.dart --update-goldens
/// Then READ every PNG in test/goldens/stage3/ yourself and fix any
/// overflow, invisible text or clipped label before reporting.
/// These tests assert no overflow (takeException null) as well as the
/// golden match, so a later visual regression fails loudly.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/main.dart';
import 'package:nirjas/screens/english_screen.dart';
import 'package:nirjas/screens/profile_screen.dart';
import 'package:nirjas/screens/quiz_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

late AppState sharedState;

/// Loads the bundled Bengali fonts so goldens render real glyphs:
/// without this, flutter_test draws every glyph as a block (the
/// 'শুভ সকাল' glyph flake in the old goldens — the whole Bengali
/// Home was tofu). Verified 2026-11-27: 'শুভ সকাল' renders correctly
/// with NotoSansBengali loaded. AnekBangla + NotoSansBengali are loaded
/// too: mastheadSerif uses AnekBangla (displayFamily) with
/// NotoSansBengali as its fallback, and without them the NIRJAS
/// wordmark renders as a solid bar of test-font blocks (found
/// 2026-11-27 in the story goldens — a harness gap, not a layout
/// bug; the phase3-shots tests already load these two families).
Future<void> _loadFonts() async {
  for (final (family, asset) in [
    // Hind Siliguri REMOVED 2026-11-28 (Rudro dislikes it) — body is Noto Sans Bengali now; picker fonts load below.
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
  // Material Icons (same guarded load as the phase3 shot files):
  // without this every icon in the goldens is a tofu square.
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

Future<void> _pumpUntilHome(WidgetTester tester) async {
  for (var i = 0; i < 100; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (find.text('প্রধান খবর').evaluate().isNotEmpty) return;
  }
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    sharedState = AppState();
    await sharedState.init();
    // Goldens document the Bengali UI (as the old ones did); the
    // English default (fresh install → 'en', Rudro 2026-11-26) is
    // covered by english_default_test, not by these goldens.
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
    Size size = const Size(390, 844),
    bool dark = false,
    double textScale = 1.0,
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
    if (home is AppShell) {
      await _pumpUntilHome(tester);
    } else {
      await _pump(tester);
    }
    await _pump(tester, steps: 5);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/stage3/$name.png'),
    );
  }

  group('stage3 goldens', () {
    testWidgets('home light small', (t) async {
      await shot(t, 'home_light_small', AppShell(state: sharedState));
    });
    testWidgets('home dark small', (t) async {
      await shot(
        t,
        'home_dark_small',
        AppShell(state: sharedState),
        dark: true,
      );
    });
    testWidgets('home light large', (t) async {
      await shot(
        t,
        'home_light_large',
        AppShell(state: sharedState),
        size: const Size(768, 1024),
      );
    });
    testWidgets('home light 200pct', (t) async {
      await shot(
        t,
        'home_light_200pct',
        AppShell(state: sharedState),
        textScale: 2.0,
      );
    });

    testWidgets('words light small', (t) async {
      await shot(
        t,
        'words_light_small',
        EditionWordsScreen(
          edition: sharedState.selectedEdition!,
          state: sharedState,
        ),
      );
    });
    testWidgets('words dark small', (t) async {
      await shot(
        t,
        'words_dark_small',
        EditionWordsScreen(
          edition: sharedState.selectedEdition!,
          state: sharedState,
        ),
        dark: true,
      );
    });
    testWidgets('words light large', (t) async {
      await shot(
        t,
        'words_light_large',
        EditionWordsScreen(
          edition: sharedState.selectedEdition!,
          state: sharedState,
        ),
        size: const Size(768, 1024),
      );
    });
    testWidgets('words light 200pct', (t) async {
      await shot(
        t,
        'words_light_200pct',
        EditionWordsScreen(
          edition: sharedState.selectedEdition!,
          state: sharedState,
        ),
        textScale: 2.0,
      );
    });

    testWidgets('quiz home light small', (t) async {
      await shot(
        t,
        'quiz_light_small',
        QuizScreen(state: sharedState),
      );
    });
    testWidgets('quiz home dark small', (t) async {
      await shot(
        t,
        'quiz_dark_small',
        QuizScreen(state: sharedState),
        dark: true,
      );
    });
    testWidgets('quiz home light 200pct', (t) async {
      await shot(
        t,
        'quiz_light_200pct',
        QuizScreen(state: sharedState),
        textScale: 2.0,
      );
    });

    testWidgets('profile light small', (t) async {
      await shot(
        t,
        'profile_light_small',
        Scaffold(body: ProfileScreen(state: sharedState)),
      );
    });
    testWidgets('profile dark small', (t) async {
      await shot(
        t,
        'profile_dark_small',
        Scaffold(body: ProfileScreen(state: sharedState)),
        dark: true,
      );
    });
    testWidgets('profile light 200pct', (t) async {
      await shot(
        t,
        'profile_light_200pct',
        Scaffold(body: ProfileScreen(state: sharedState)),
        textScale: 2.0,
      );
    });
  });
}
