/// Phase 3 Group 6 screenshot test: connection-tool screens.
///
/// Pumps timeline, concept chain, memory palace and confusable pairs
/// light + dark at 390x844. Goldens live in test/goldens/phase3-g6/;
/// copies for the report go to
/// ~/workspace/goals/sarangsho-plus-engine-and-reader/files/phase3-shots/g6/
/// First run creates the goldens:
///   flutter test test/phase3_shots_g6_test.dart --update-goldens
/// Then READ every PNG yourself and fix any overflow, invisible text
/// or clipped label before reporting. The tests also assert no
/// exception is thrown while pumping.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/concept_chains.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/concept_chain_screen.dart';
import 'package:nirjas/screens/confusable_pairs_screen.dart';
import 'package:nirjas/screens/event_timeline_screen.dart';
import 'package:nirjas/screens/memory_palace_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

late AppState sharedState;
late Edition timelineEdition;
late Story timelineStory;
late Edition chainEdition;
late Story chainStory;
late ConceptChain chain;

Future<void> _loadFonts() async {
  for (final (family, asset) in [
    // Hind Siliguri REMOVED 2026-11-28 (Rudro dislikes it) — body is Noto Sans Bengali now; picker fonts load below.
    ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Bold.ttf'),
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
  ]) {
    final data = await rootBundle.load(asset);
    final loader = FontLoader(family)..addFont(Future.value(data));
    await loader.load();
  }
  // Material Icons are NOT a bundle asset: load the SDK font when
  // present so icons render instead of tofu squares (Phase 2 pattern).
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
    final editions = result.editions;
    // First story with a verified timeline, for the timeline shot.
    timelineEdition = editions.first;
    timelineStory = editions.first.stories.first;
    outer:
    for (final e in editions) {
      for (final s in e.stories) {
        if (s.timeline.isNotEmpty) {
          timelineEdition = e;
          timelineStory = s;
          break outer;
        }
      }
    }
    // First story with a concept chain, for the chain shot.
    chainEdition = editions.first;
    chainStory = editions.first.stories.first;
    outer2:
    for (final e in editions) {
      for (final s in e.stories) {
        final built = ConceptChainBuilder.buildForStory(
          s,
          e.date,
          editions,
        );
        if (built != null && built.nodes.isNotEmpty) {
          chainEdition = e;
          chainStory = s;
          chain = built;
          break outer2;
        }
      }
    }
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
      matchesGoldenFile('goldens/phase3-g6/$name.png'),
    );
  }

  group('phase3 g6 shots', () {
    testWidgets('timeline light', (t) async {
      await shot(
        t,
        'timeline-light',
        EventTimelineScreen(
          edition: timelineEdition,
          story: timelineStory,
          state: sharedState,
        ),
      );
    });
    testWidgets('timeline dark', (t) async {
      await shot(
        t,
        'timeline-dark',
        EventTimelineScreen(
          edition: timelineEdition,
          story: timelineStory,
          state: sharedState,
        ),
        dark: true,
      );
    });
    testWidgets('conceptchain light', (t) async {
      await shot(
        t,
        'conceptchain-light',
        ConceptChainScreen(
          edition: chainEdition,
          story: chainStory,
          state: sharedState,
          allEditions: sharedState.editions,
          chain: chain,
        ),
      );
    });
    testWidgets('conceptchain dark', (t) async {
      await shot(
        t,
        'conceptchain-dark',
        ConceptChainScreen(
          edition: chainEdition,
          story: chainStory,
          state: sharedState,
          allEditions: sharedState.editions,
          chain: chain,
        ),
        dark: true,
      );
    });
    testWidgets('memorypalace light', (t) async {
      await shot(t, 'memorypalace-light', MemoryPalaceScreen(state: sharedState));
    });
    testWidgets('memorypalace dark', (t) async {
      await shot(t, 'memorypalace-dark', MemoryPalaceScreen(state: sharedState),
          dark: true);
    });
    testWidgets('confusablepairs light', (t) async {
      await shot(
        t,
        'confusablepairs-light',
        ConfusablePairsScreen(state: sharedState),
      );
    });
    testWidgets('confusablepairs dark', (t) async {
      await shot(
        t,
        'confusablepairs-dark',
        ConfusablePairsScreen(state: sharedState),
        dark: true,
      );
    });
  });
}
