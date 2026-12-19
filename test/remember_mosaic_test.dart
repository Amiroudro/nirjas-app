/// Knowledge Mosaic tests: mapping rules, conservative comparison
/// extraction, real Dec 16–18 edition data, tap-reveal, classic
/// fallback + persistence, narrow-screen fallback.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/story_layout.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/remember_mosaic.dart';
import 'package:shared_preferences/shared_preferences.dart';

FactTile _tile({
  required String label,
  required String value,
  String? original,
  bool isNumeric = true,
  String? explanation,
}) =>
    FactTile(
      label: label,
      value: value,
      original: original,
      isNumeric: isNumeric,
      displayValue: value,
      explanation: explanation,
    );

void main() {
  group('mapping', () {
    test('share percent 0-100 → donut; >100 and ranges → poster', () {
      expect(
        classifyRememberVisual(
                _tile(label: 'মোট রপ্তানিতে অংশ কত?', value: '৪১%'))
            .kind,
        RememberVisualKind.donutPercent,
      );
      expect(
        classifyRememberVisual(_tile(label: 'বৃদ্ধি কত?', value: '১৫০%')).kind,
        RememberVisualKind.growthPercent,
      );
      expect(
        classifyRememberVisual(_tile(label: 'হার কত?', value: '২০–৪০%')).kind,
        RememberVisualKind.posterFigure,
      );
    });

    test('money → poster, date → badge, statement → statement', () {
      expect(
        classifyRememberVisual(
                _tile(label: 'কত টাকা?', value: '৫,০০০ কোটি টাকা'))
            .kind,
        RememberVisualKind.posterFigure,
      );
      expect(
        classifyRememberVisual(_tile(label: 'কবে?', value: '১ ডিসেম্বর ২০২৬'))
            .kind,
        RememberVisualKind.dateBadge,
      );
      expect(
        classifyRememberVisual(
                _tile(label: 'কে?', value: 'বাংলাদেশ ব্যাংক', isNumeric: false))
            .kind,
        RememberVisualKind.statement,
      );
    });
  });

  group('percentage semantics (regression)', () {
    test('share-of-total → donut (bn + en, label and source)', () {
      final bn = _tile(
        label: 'মোট রেমিট্যান্সে ইসলামী ব্যাংকের অংশ কত ছিল?',
        value: '৩০.৫%',
        original: 'মোট রেমিট্যান্সে ইসলামী ব্যাংকের অংশ ছিল প্রায় ৩০.৫%।',
      );
      expect(classifyPercentSemantics(bn), PercentSemantics.share);
      expect(classifyRememberVisual(bn).kind,
          RememberVisualKind.donutPercent);
      final en = _tile(
        label: 'What was the share of total remittances?',
        value: '30.5%',
      );
      expect(classifyRememberVisual(en).kind,
          RememberVisualKind.donutPercent);
      // Neutral label, single-figure source with "% of".
      final src = _tile(
        label: 'কত শতাংশ?',
        value: '66%',
        original: 'Three categories accounted for 66% of apparel exports.',
      );
      expect(classifyPercentSemantics(src), PercentSemantics.share);
    });

    test('growth rate → growth viz, never donut/share', () {
      for (final tile in [
        _tile(
          label: 'আমদানি এলসি কত বেড়েছে?',
          value: '৪১%',
          original: 'নভেম্বরে আমদানি এলসি ৪১% বেড়েছে।',
        ),
        _tile(label: 'রপ্তানি প্রবৃদ্ধি কত?', value: 'প্রায় ৫.৬%'),
        _tile(label: 'By how much did exports grow?', value: '4.61%'),
        _tile(label: 'কত বাড়বে?', value: '৫৪%'),
      ]) {
        expect(classifyPercentSemantics(tile), PercentSemantics.growth,
            reason: tile.label);
        final spec = classifyRememberVisual(tile);
        expect(spec.kind, RememberVisualKind.growthPercent);
        expect(spec.kind, isNot(RememberVisualKind.donutPercent));
      }
    });

    test('decline → change viz, never donut/share', () {
      for (final tile in [
        _tile(
          label: 'রেমিট্যান্স কত কমেছে?',
          value: '৩১%',
          original: 'রেমিট্যান্স প্রায় ৩১% কমেছে।',
        ),
        _tile(label: 'By how much did remittances fall?', value: '31%'),
      ]) {
        expect(classifyPercentSemantics(tile), PercentSemantics.decline,
            reason: tile.label);
        expect(classifyRememberVisual(tile).kind,
            RememberVisualKind.changePercent);
      }
    });

    test('unclassified → typographic poster', () {
      for (final tile in [
        // Tariff rate: not a share, not a change.
        _tile(
          label: 'যোগ্য ভারতীয় পণ্যের ওপর কত মার্কিন শুল্ক বসবে?',
          value: '১৭%',
          original: 'যোগ্য ভারতীয় পণ্যের ওপর ১৭% মার্কিন শুল্ক বসবে।',
        ),
        // Level that fell TO a value, not BY it.
        _tile(
          label: 'প্রভিশন সংরক্ষণের অনুপাত কত ছিল?',
          value: '৫৪%',
          original: 'প্রভিশন সংরক্ষণের অনুপাত কমে ৫৪%-এ নেমেছে।',
        ),
        _tile(
          label: 'Provision maintenance ratio?',
          value: '54%',
          original: 'The ratio fell to 54% of the required level.',
        ),
        // No cues at all.
        _tile(label: 'হার কত?', value: '৪১%'),
        // Multi-fact sentence: other facts' cues must not leak.
        _tile(
          label: 'যোগ্য ভারতীয় পণ্যে মার্কিন শুল্ক কত?',
          value: '১৭%',
          original:
              'ভারতীয় পণ্যের ওপর ১৭% শুল্ক বসবে। যুক্তরাষ্ট্রে বাংলাদেশের রপ্তানির ৮৬% হলো তৈরি পোশাক।',
        ),
        // Conflicting label cues.
        _tile(label: 'অংশ কত বেড়েছে?', value: '৬০%'),
      ]) {
        expect(classifyPercentSemantics(tile),
            PercentSemantics.unclassified,
            reason: tile.label);
        expect(classifyRememberVisual(tile).kind,
            RememberVisualKind.posterFigure,
            reason: tile.label);
      }
    });

    test('share >100% → poster, never fake whole', () {
      final tile = _tile(label: 'মোটের অংশ কত?', value: '১৫০%');
      expect(classifyPercentSemantics(tile), PercentSemantics.share);
      expect(classifyRememberVisual(tile).kind,
          RememberVisualKind.posterFigure);
    });

    testWidgets('growth tile shows no share-of-whole label',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(390, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: RememberSection(
              tiles: [
                _tile(
                  label: 'আমদানি এলসি কত বেড়েছে?',
                  value: '৪১%',
                  original: 'নভেম্বরে আমদানি এলসি ৪১% বেড়েছে।',
                ),
              ],
              lang: 'bn',
            ),
          ),
        ),
      ));
      await tester.pump();
      await tester.tap(find.textContaining('আমদানি এলসি'));
      await tester.pump();
      expect(find.text('৪১%'), findsOneWidget);
      expect(find.text('বৃদ্ধি'), findsOneWidget);
      expect(find.text('মোটের এই অংশ'), findsNothing);
      expect(find.byIcon(Icons.trending_up), findsOneWidget);
    });
  });

  group('comparison extraction (conservative)', () {
    test('true case: both values + same unit + period cue', () {
      final tile = _tile(
        label: 'রপ্তানি কত?',
        value: '৫৬৭ মিলিয়ন ডলার',
        original:
            'রপ্তানি দাঁড়িয়েছে ৫৬৭ মিলিয়ন ডলারে, আগের বছর তা ছিল ৮১৮ মিলিয়ন ডলার।',
      );
      final c = extractComparison(tile);
      expect(c, isNotNull);
      expect(c!.currentValue, 567);
      expect(c.previousValue, 818);
      expect(c.periodCue, 'আগের বছর');
      expect(
          classifyRememberVisual(tile).kind, RememberVisualKind.comparisonBars);
    });

    test('false: no period cue → no comparison', () {
      final tile = _tile(
        label: 'রপ্তানি কত?',
        value: '৫৬৭ মিলিয়ন ডলার',
        original: 'রপ্তানি ৫৬৭ মিলিয়ন ডলার, আমদানি ৮১৮ মিলিয়ন ডলার।',
      );
      expect(extractComparison(tile), isNull);
    });

    test('false: different units → no comparison', () {
      final tile = _tile(
        label: 'রপ্তানি কত?',
        value: '৫৬৭ মিলিয়ন ডলার',
        original: 'রপ্তানি ৫৬৭ মিলিয়ন ডলার, আগের বছর তা ছিল ৮১৮ কোটি টাকা।',
      );
      expect(extractComparison(tile), isNull);
    });

    test('false: answer figure not in sentence → no comparison', () {
      final tile = _tile(
        label: 'রপ্তানি কত?',
        value: '৯৯৯ মিলিয়ন ডলার',
        original: 'রপ্তানি ৫৬৭ মিলিয়ন ডলার, আগের বছর তা ছিল ৮১৮ মিলিয়ন ডলার।',
      );
      expect(extractComparison(tile), isNull);
    });

    test('false: three same-unit amounts → ambiguous, no comparison', () {
      final tile = _tile(
        label: 'রপ্তানি কত?',
        value: '৫৬৭ মিলিয়ন ডলার',
        original:
            'রপ্তানি ৫৬৭ মিলিয়ন ডলার, আগের বছর ৮১৮ মিলিয়ন ডলার, লক্ষ্য ৯০০ মিলিয়ন ডলার।',
      );
      expect(extractComparison(tile), isNull);
    });

    test('false: no source sentence → no comparison', () {
      expect(
        extractComparison(_tile(label: 'কত?', value: '৫৬৭ মিলিয়ন ডলার')),
        isNull,
      );
    });
  });

  group('real edition data (Dec 16-18)', () {
    test('every tile maps; comparisons only with period cue', () async {
      SharedPreferences.setMockInitialValues({});
      final state = AppState();
      await state.init();
      final editions = (await loadEditions()).editions;
      await state.setEditions(editions, 0, null);

      final counts = <RememberVisualKind, int>{};
      final semanticsCounts = <PercentSemantics, int>{};
      var total = 0;
      final examples = <String>[];
      for (final date in ['2026-12-16', '2026-12-17', '2026-12-18']) {
        final edition = editions.where((e) => e.date == date).firstOrNull;
        expect(edition, isNotNull, reason: 'edition $date bundled');
        for (final lang in ['bn', 'en']) {
          for (final story in edition!.stories) {
            final layout = buildStoryLayout(story, lang);
            for (final tile in layout.tiles) {
              total++;
              final spec = classifyRememberVisual(tile);
              counts[spec.kind] = (counts[spec.kind] ?? 0) + 1;
              if (spec.semantics != null) {
                semanticsCounts[spec.semantics!] =
                    (semanticsCounts[spec.semantics!] ?? 0) + 1;
              }
              if (spec.kind == RememberVisualKind.comparisonBars) {
                // Honesty invariant on real data.
                expect(tile.original, isNotNull);
                expect(
                  [
                    'আগের',
                    'গত বছর',
                    'গত মাসে',
                    'last year',
                    'previous',
                    'year earlier',
                    'last month',
                    'last quarter',
                  ].any(tile.original!.toLowerCase().contains),
                  isTrue,
                  reason: tile.original,
                );
                if (examples.length < 3) {
                  examples.add(
                      '$date/$lang ${story.id}: ${spec.comparison!.currentText} vs ${spec.comparison!.previousText} (${spec.comparison!.periodCue})');
                }
              }
              if (spec.kind == RememberVisualKind.donutPercent) {
                expect(spec.percent, inInclusiveRange(0, 100));
                // Semantics invariant: donut only for true shares.
                expect(spec.semantics, PercentSemantics.share,
                    reason: '${tile.label} | ${tile.displayValue}');
              }
              if (spec.semantics == PercentSemantics.growth ||
                  spec.semantics == PercentSemantics.decline ||
                  spec.semantics == PercentSemantics.unclassified) {
                expect(spec.kind, isNot(RememberVisualKind.donutPercent),
                    reason: '${tile.label} | ${tile.displayValue}');
              }
            }
          }
        }
      }
      // ignore: avoid_print
      print('MOSAIC-REAL-DATA total=$total counts=$counts');
      // ignore: avoid_print
      print('MOSAIC-PERCENT-SEMANTICS $semanticsCounts');
      for (final e in examples) {
        // ignore: avoid_print
        print('MOSAIC-COMPARISON-EXAMPLE $e');
      }
      expect(total, greaterThan(100));
    });
  });

  group('widget', () {
    final tiles = [
      _tile(
        label: 'আমদানি এলসি কত বেড়েছে?',
        value: '৪১%',
        original: 'নভেম্বরে আমদানি এলসি ৪১% বেড়েছে।',
        explanation: 'আগের বছরের তুলনায়।',
      ),
      _tile(
        label: 'রপ্তানি কত?',
        value: '৫৬৭ মিলিয়ন ডলার',
        original:
            'রপ্তানি দাঁড়িয়েছে ৫৬৭ মিলিয়ন ডলারে, আগের বছর তা ছিল ৮১৮ মিলিয়ন ডলার।',
      ),
      _tile(
          label: 'কে সিদ্ধান্ত নিয়েছে?',
          value: 'বাংলাদেশ ব্যাংক',
          isNumeric: false),
    ];

    Future<void> pump(WidgetTester tester, {double width = 390}) async {
      tester.view.physicalSize = Size(width, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: RememberSection(tiles: tiles, lang: 'bn'),
          ),
        ),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('mosaic default, tap reveals answer + source', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await pump(tester);
      expect(find.text('মোজাইক'), findsOneWidget);
      expect(find.textContaining('আমদানি এলসি'), findsOneWidget);
      // Answer hidden before tap.
      expect(find.text('৪১%'), findsNothing);

      await tester.tap(find.textContaining('আমদানি এলসি'));
      await tester.pump();
      expect(find.text('৪১%'), findsOneWidget);
      expect(find.textContaining('নভেম্বরে আমদানি এলসি'), findsOneWidget);
    });

    testWidgets('classic presentation selectable and persists', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await pump(tester);
      await tester.tap(find.text('কার্ড'));
      await tester.pump();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(RememberSection.presentationKey), 'classic');
      // Classic cards still tap-reveal.
      expect(find.textContaining('আমদানি এলসি'), findsOneWidget);
    });

    testWidgets('saved classic choice loads on start', (tester) async {
      SharedPreferences.setMockInitialValues(
          {RememberSection.presentationKey: 'classic'});
      await pump(tester);
      // Classic grid reveals answer + explanation, not the
      // mosaic's source sentence.
      await tester.tap(find.textContaining('আমদানি এলসি'));
      await tester.pump();
      expect(find.text('৪১%'), findsOneWidget);
      expect(find.textContaining('নভেম্বরে আমদানি এলসি'), findsNothing);
    });

    testWidgets(
        'switching presentation preserves facts, bookmarks, review, prefs',
        (tester) async {
      const seed = <String, Object>{
        'bookmarks_stories': ['2026-12-16:CA02'],
        'bookmarks_words': ['2026-12-16:remittance'],
        'review_schedule_v1': ['{"k":"2026-12-16:CA02","due":1,"stage":2}'],
        'mistakes': <String>[],
        'quiz_history': <String>[],
        'lang': 'bn',
      };
      SharedPreferences.setMockInitialValues(seed);
      final state = AppState();
      await state.init();
      final bookmarksBefore = {...state.bookmarkedStories};
      final wordBookmarksBefore = {...state.bookmarkedWords};
      final tilesBefore = [
        for (final t in tiles) '${t.label}|${t.displayValue}|${t.original}'
      ];

      await pump(tester);
      // Mosaic → Classic → Mosaic round trip.
      await tester.tap(find.text('কার্ড'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('মোজাইক'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final prefs = await SharedPreferences.getInstance();
      // Every seeded key untouched; only the presentation key added.
      for (final entry in seed.entries) {
        expect(prefs.get(entry.key), entry.value, reason: entry.key);
      }
      expect(prefs.getKeys(),
          {...seed.keys, RememberSection.presentationKey});
      expect(prefs.getString(RememberSection.presentationKey), 'mosaic');
      // AppState user data untouched.
      expect(state.bookmarkedStories, bookmarksBefore);
      expect(state.bookmarkedWords, wordBookmarksBefore);
      // Fact tiles untouched and still rendered.
      expect(
        [for (final t in tiles) '${t.label}|${t.displayValue}|${t.original}'],
        tilesBefore,
      );
      expect(find.textContaining('আমদানি এলসি'), findsOneWidget);
    });

    testWidgets('tile decoration has fill (shadow must not swallow text)',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      await pump(tester);
      final decorated = find.byWidgetPredicate((w) =>
          w is Container &&
          w.decoration is BoxDecoration &&
          (w.decoration! as BoxDecoration).boxShadow != null &&
          (w.decoration! as BoxDecoration).boxShadow!.isNotEmpty);
      expect(decorated, findsWidgets);
      for (final element in decorated.evaluate()) {
        final decoration =
            (element.widget as Container).decoration! as BoxDecoration;
        expect(decoration.color, isNotNull,
            reason: 'opaque hard shadow needs an opaque fill above it');
      }
    });

    testWidgets('narrow screen single column, no overflow', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await pump(tester, width: 320);
      await tester.tap(find.textContaining('রপ্তানি কত'));
      await tester.pump();
      expect(find.textContaining('৮১৮'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}
