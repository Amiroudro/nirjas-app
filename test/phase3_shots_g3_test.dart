/// Phase 3 Group 3 screenshot shots: Read lists + search.
///
/// Pumps the three Group 3 screens (All News list, Search,
/// Explore hub / topics) in light + dark at phone size and records
/// golden screenshots. Before-shots were captured before the
/// Phase 3 rewrite; after-shots regenerate the same goldens.
///
/// Run (from the app dir):
///   flutter test test/phase3_shots_g3_test.dart --update-goldens
/// then read every PNG in test/goldens/phase3-g3/ yourself before
/// reporting. The test also asserts no overflow exception.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/screens/all_news_screen.dart';
import 'package:nirjas/screens/search_screen.dart';
import 'package:nirjas/screens/topics_world_screen.dart';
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
  // Material icons, so the search field and chevrons render instead
  // of tofu squares (same guarded load as component_gallery_test).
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
      MaterialApp(
        theme: buildLightTheme(),
        darkTheme: buildDarkTheme(),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        home: home,
      ),
    );
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phase3-g3/$name.png'),
    );
  }

  group('phase3 g3 shots', () {
    testWidgets('all-news light', (t) async {
      await shot(t, 'all-news-light', AllNewsScreen(state: sharedState));
    });
    testWidgets('all-news dark', (t) async {
      await shot(
        t,
        'all-news-dark',
        AllNewsScreen(state: sharedState),
        dark: true,
      );
    });
    testWidgets('search light', (t) async {
      await shot(t, 'search-light', SearchScreen(state: sharedState));
    });
    testWidgets('search dark', (t) async {
      await shot(
        t,
        'search-dark',
        SearchScreen(state: sharedState),
        dark: true,
      );
    });
    testWidgets('topics light', (t) async {
      await shot(t, 'topics-light', ExploreHubScreen(state: sharedState));
    });
    testWidgets('topics dark', (t) async {
      await shot(
        t,
        'topics-dark',
        ExploreHubScreen(state: sharedState),
        dark: true,
      );
    });
  });
}
