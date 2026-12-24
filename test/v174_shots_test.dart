/// v1.7.4 story-detail dedupe + compact-layout screenshots
/// (2026-12-23). Golden-rendered (no emulator, no device):
/// Dec 22 story 6 after the fix, light + dark; the Dec 23
/// cyber-banks story after, dark; plus a labelled RECONSTRUCTION
/// of the old chrome stack for Dec 22 story 6 (giant hero with
/// numeral + question + art strip, NIRJAS masthead, length tiers,
/// সহজ chip, audio box, parallel row, meta + duplicate pills)
/// at the old layout's heights, since the pre-fix build is not on
/// this machine to photograph. The test prints what share of the
/// first 844dp screen is story content (from the এক লাইনে heading
/// down) before (reconstruction) and after (real screen).
/// Run: flutter test test/v174_shots_test.dart --update-goldens
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/story_detail_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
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
  late Edition dec22;
  late Story dec22Story6;
  late Edition dec23;
  late Story cyber;

  setUpAll(() async {
    await _loadFonts();
    SharedPreferences.setMockInitialValues({});
    state = AppState();
    await state.init();
    await state.setLang('bn');
    final loaded = await loadEditions();
    dec22 = loaded.editions.firstWhere((e) => e.date == '2026-12-22');
    dec22Story6 = dec22.stories[5];
    dec23 = loaded.editions.firstWhere((e) => e.date == '2026-12-23');
    cyber = dec23.stories
        .firstWhere((s) => s.headline.contains('12 banks targeted'));
    await state.setEditions(loaded.editions, loaded.correctConsecutive,
        loaded.correctRule,
        bundledDates: loaded.bundledDates);
  });

  Future<void> shot(
    WidgetTester t,
    String name,
    Widget child, {
    required bool dark,
  }) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      home: child,
    ));
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(t.takeException(), isNull);
    final gist = find.text('এক লাইনে');
    if (gist.evaluate().isNotEmpty) {
      final y = t.getTopLeft(gist.first).dy;
      final share = y >= 844 ? 0.0 : (844 - y) / 844 * 100;
      // ignore: avoid_print
      print('$name: এক লাইনে at ${y.toStringAsFixed(0)}dp/844dp, '
          'story-content share of first screen '
          '${share.toStringAsFixed(1)}%');
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('after: Dec22 story6 light', (t) async {
    await shot(
      t,
      'v174_after_dec22s6_light',
      StoryDetailScreen(edition: dec22, story: dec22Story6, state: state),
      dark: false,
    );
  });

  testWidgets('after: Dec22 story6 dark', (t) async {
    await shot(
      t,
      'v174_after_dec22s6_dark',
      StoryDetailScreen(edition: dec22, story: dec22Story6, state: state),
      dark: true,
    );
  });

  testWidgets('after: cyber story dark', (t) async {
    await shot(
      t,
      'v174_after_cyber_dark',
      StoryDetailScreen(edition: dec23, story: cyber, state: state),
      dark: true,
    );
  });

  testWidgets('before reconstruction: Dec22 story6 old chrome', (t) async {
    final bn = dec22Story6.bn;
    final label = bn?.keyFacts?.first.label ?? '';
    final value = bn?.keyFacts?.first.value ?? '';
    Widget chrome(String text, double height, {double size = 14}) =>
        Container(
          height: height,
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          child: Text(text,
              style: TextStyle(fontSize: size, height: 1.4),
              overflow: TextOverflow.clip),
        );
    await shot(
      t,
      'v174_before_reconstruction_dec22s6',
      Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                chrome('আগের রূপ (পুনর্গঠন) · ${dec22Story6.id}', 32,
                    size: 16),
                // Old hero: category + giant numeral + question
                // subline + headline + 96dp art strip.
                chrome('বাংলাদেশ', 28),
                chrome(value, 76, size: 56),
                chrome(label.replaceAll('?', ''), 28),
                chrome(dec22Story6.headlineIn('bn'), 96, size: 26),
                chrome('[art strip]', 96),
                // Masthead + edition line + category badge.
                chrome('NIRJAS            [বাংলাদেশ]', 52, size: 24),
                chrome('সংস্করণ • ২২ ডিসেম্বর ২০২৬', 28),
                // Length tiers + সহজ chip.
                chrome('[ ৩০ সেকেন্ড | ২ মিনিট | বিস্তারিত ]', 64),
                chrome('[ সহজ করে বুঝিয়ে দিন ]', 56),
                // Audio box + note, parallel row.
                chrome('[ ▶ শুনুন • ০:৫৮ ]', 56),
                chrome('ডিভাইসের ভয়েসে পড়া হবে', 28),
                chrome('সমান্তরাল পাঠ          [ বন্ধ ]', 64),
                // Meta line + duplicate category/source pills +
                // headline again (image-banner path) / মূল সংখ্যা.
                chrome('বাংলাদেশ · ২২ ডিসেম্বর · সূত্র', 32),
                chrome('[বাংলাদেশ] [সূত্র]', 48),
                chrome('মূল সংখ্যা', 32, size: 16),
                chrome('$label $value', 56, size: 18),
                chrome('এক লাইনে', 32, size: 16),
                chrome(bn?.oneLiner ?? '', 96, size: 17),
                chrome('কেন গুরুত্বপূর্ণ', 32, size: 16),
                chrome(bn?.whyItMatters ?? '', 64),
                chrome('পরীক্ষায় যেভাবে আসে', 32, size: 16),
                chrome('$label → $value', 48),
              ],
            ),
          ),
        ),
      ),
      dark: false,
    );
  });
}
