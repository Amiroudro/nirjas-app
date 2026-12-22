/// v1.7.3 dark screenshots of changed surfaces (2026-12-21):
/// Today due-review count, auto-sync arrival notice, low-data
/// tap-to-load banner. Golden-rendered (no emulator); read the
/// PNGs before reporting.
/// Run: flutter test test/v173_shots_test.dart --update-goldens
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/story_detail_screen.dart';
import 'package:nirjas/services/low_data_service.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/home_sections.dart';
import 'package:nirjas/widgets/new_edition_notice.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loadFonts() async {
  for (final (family, asset) in [
    ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Regular.ttf'),
    ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Bold.ttf'),
    ('NotoSerifBengali', 'assets/fonts/NotoSerifBengali-Variable.ttf'),
    ('NotoSerifBengali', 'assets/fonts/NotoSerifBengali-Bold.ttf'),
    ('AnekBangla', 'assets/fonts/AnekBangla-SemiBold.ttf'),
    ('AnekBangla', 'assets/fonts/AnekBangla-ExtraBold.ttf'),
    ('Gelasio', 'assets/fonts/Gelasio[wght].ttf'),
  ]) {
    final data = await rootBundle.load(asset);
    await (FontLoader(family)..addFont(Future.value(data))).load();
  }
  final icons = File(
      '${Platform.environment['FLUTTER_ROOT'] ?? '/home/hatch/tools/flutter'}'
      '/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    final bytes = icons.readAsBytesSync();
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.view(bytes.buffer))))
        .load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppState state;
  late Edition edition;

  setUpAll(() async {
    await _loadFonts();
    SharedPreferences.setMockInitialValues({});
    state = AppState();
    await state.init();
    await state.setLang('bn');
    final loaded = await loadEditions();
    edition = loaded.editions.first;
    await state.setEditions(loaded.editions, loaded.correctConsecutive,
        loaded.correctRule,
        bundledDates: loaded.bundledDates);
    // Seed due reviews so Today shows a real count.
    for (var i = 0; i < 3; i++) {
      await state.recordMissedStudyCard(
        editionDate: edition.date,
        storyId: edition.stories[i].id,
        headline: edition.stories[i].headline,
        question: 'প্রশ্ন ${i + 1}?',
        answer: 'উত্তর।',
        lang: 'bn',
      );
    }
  });

  Future<void> shot(WidgetTester t, String name, Widget child) async {
    t.view.physicalSize = const Size(390, 780);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: buildDarkTheme(),
      home: Scaffold(
        backgroundColor: AppColors.darkSurface,
        body: SafeArea(child: SingleChildScrollView(child: child)),
      ),
    ));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(t.takeException(), isNull);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/v173/$name.png'));
  }

  testWidgets('dark: Today mission due-review count', (t) async {
    await shot(
      t,
      'today-due-review-dark',
      Padding(
        padding: const EdgeInsets.all(AppSpacing.screen),
        child: HomeTodayMissionCard(
          state: state,
          edition: edition,
          progress: HomeMissionProgress.of(state, edition),
          onStepTap: (_) {},
        ),
      ),
    );
  });

  testWidgets('dark: auto-sync arrival notice', (t) async {
    state.showNewEditionNotice(edition.date, needsDownload: true);
    await shot(t, 'sync-notice-dark', NewEditionNotice(state: state));
    state.dismissNewEditionNotice();
  });

  testWidgets('dark: low-data tap-to-load banner', (t) async {
    await LowDataService.instance.setLowData(true);
    final story = edition.stories.firstWhere(
      (s) => s.bannerImageUrl != null,
      orElse: () => edition.stories.first,
    );
    t.view.physicalSize = const Size(390, 780);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: buildDarkTheme(),
      home: StoryDetailScreen(edition: edition, story: story, state: state),
    ));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(t.takeException(), isNull);
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens/v173/low-data-banner-dark.png'));
    await LowDataService.instance.setLowData(false);
  });
}
