/// Renovation tests (2026-11-26): Editions 17-26 carry the 11-section
/// learning module on every story, plus the new real-data fields
/// (timeline, viewpoints, knowledge map, chart) where a verified
/// source exists. Counts are the contract — if a count drops, a
/// story lost its renovation. No test touches the network.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/event_timeline_screen.dart';
import 'package:nirjas/screens/knowledge_data_screen.dart';
import 'package:nirjas/screens/newspaper_opinion_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<String> _readAsset(String path) async {
  try {
    return await rootBundle.loadString(path);
  } catch (_) {
    return File(path).readAsStringSync();
  }
}

const _lmKeys = [
  'hero',
  'news_summary',
  'verified_facts',
  'topic_gk',
  'institutions',
  'extra_knowledge',
  'mcq_practice',
  'written_prep',
  'vocabulary',
  'revision',
  'deep_prep',
];

Future<List<Map<String, dynamic>>> _loadEditions() async {
  final out = <Map<String, dynamic>>[];
  for (var day = 17; day <= 26; day++) {
    final raw = await _readAsset(
        'assets/editions/data-2026-11-${day.toString().padLeft(2, '0')}.json');
    out.add(jsonDecode(raw) as Map<String, dynamic>);
  }
  return out;
}

void main() {
  test('editions 17-26: every story has the 11-section learning module',
      () async {
    final editions = await _loadEditions();
    var stories = 0;
    var mcqs = 0;
    var vocab = 0;
    for (final edition in editions) {
      expect(edition['renovation_format'], 'learning-module-v2');
      final storiesJson = edition['stories'] as List;
      for (final rawStory in storiesJson) {
        stories++;
        final storyMap = Map<String, dynamic>.from(rawStory as Map);
        final story = Story.fromJson(storyMap);
        final lm = story.learningModule;
        expect(lm, isNotNull, reason: '${story.id} has no learning_module');
        final lmJson = storyMap['learning_module'] as Map<String, dynamic>;
        expect(lmJson.keys.toList(), _lmKeys, reason: story.id);
        final mcq = lmJson['mcq_practice'] as List;
        expect(mcq.length, 4, reason: story.id);
        mcqs += mcq.length;
        // Correct letters: exactly one A, one B, one C, one D per story.
        final letters =
            mcq.map((q) => q['correct'] as int).toList()..sort();
        expect(letters, [0, 1, 2, 3], reason: story.id);
        final words = lmJson['vocabulary'] as List;
        expect(words.length, 5, reason: story.id);
        vocab += words.length;
        final revision = lmJson['revision'] as Map<String, dynamic>;
        final cards = revision['flashcards'] as List;
        expect(cards.length, inInclusiveRange(3, 5), reason: story.id);
        expect((revision['next_revision'] as List).length, 2,
            reason: story.id);
        final deep = lmJson['deep_prep'] as List;
        expect(deep.length, inInclusiveRange(4, 6), reason: story.id);
      }
    }
    expect(stories, 142);
    expect(mcqs, 568);
    expect(vocab, 710);
  });

  test('editions 17-26: real-data field counts', () async {
    final editions = await _loadEditions();
    var timeline = 0;
    var timelineMulti = 0;
    var viewpoints = 0;
    var comparisons = 0;
    var knowledgeMap = 0;
    var chart = 0;
    for (final edition in editions) {
      for (final rawStory in edition['stories'] as List) {
        final story =
            Story.fromJson(Map<String, dynamic>.from(rawStory as Map));
        if (story.timeline.isNotEmpty) {
          timeline++;
          if (story.timeline.length > 1) timelineMulti++;
          // Chronological order.
          final dates = story.timeline.map((e) => e.date).toList();
          final sorted = List<String>.from(dates)..sort();
          expect(dates, sorted, reason: story.id);
          for (final event in story.timeline) {
            expect(event.sourceUrl, isNotNull, reason: story.id);
            expect(event.sourceUrl, startsWith('http'), reason: story.id);
          }
        }
        if (story.viewpoints.isNotEmpty) {
          viewpoints++;
          for (final viewpoint in story.viewpoints) {
            expect(viewpoint.sourceUrl, isNotNull, reason: story.id);
            expect(viewpoint.sourceUrl, startsWith('http'),
                reason: story.id);
          }
        }
        if (story.opinionComparison != null) {
          comparisons++;
          // A comparison is only kept where 2+ papers are present.
          final pubs =
              story.viewpoints.map((v) => v.publication).toSet();
          expect(pubs.length, greaterThanOrEqualTo(2), reason: story.id);
        }
        if (story.knowledgeMap != null &&
            story.knowledgeMap!.nodes.isNotEmpty) {
          knowledgeMap++;
          expect(story.knowledgeMap!.nodes.length, greaterThanOrEqualTo(5),
              reason: story.id);
        }
        if (story.chart != null) {
          chart++;
          expect(story.chart!.series.isNotEmpty, isTrue, reason: story.id);
          expect(story.chart!.sourceName, isNotNull, reason: story.id);
        }
      }
    }
    expect(timeline, 142);
    // UI Directions enrichment (2026-11-26) deepened 60 anchor-only
    // timelines to 3+ events and 8 more to 2 events: multi-event
    // timelines went 51 -> 119 (111 with 3+ events, 8 with exactly 2).
    // 23 stories stay anchor-only (see ui-directions-enriched-17-26).
    expect(timelineMulti, 119);
    expect(viewpoints, 25);
    expect(comparisons, 15);
    expect(knowledgeMap, 142);
    expect(chart, 33);
  });

  test('26 Nov CA11: the GDP figure is a forecast, not realised growth',
      () async {
    final raw = await _readAsset('assets/editions/data-2026-11-26.json');
    final edition = jsonDecode(raw) as Map<String, dynamic>;
    final storyJson = (edition['stories'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((s) => s['id'] == 'CA11');
    final story = Story.fromJson(storyJson);
    final hero = story.learningModule!.heroLabel ?? '';
    expect(hero, contains('পূর্বাভাস'));
    expect(hero, contains('প্রকৃত প্রবৃদ্ধি নয়'));
  });

  // NOTE: editions must be loaded in setUpAll, exactly like
  // merged_ui_test.dart. Loading them inside the testWidgets body hangs:
  // rootBundle.loadString never completes before the first pumpWidget.
  late AppState widgetState;
  late Edition widgetEdition;
  late Story garment;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    widgetState = AppState();
    await widgetState.init();
    // These tests assert Bengali screen labels; the app default is
    // now English, so pin Bengali (as when the test was written).
    await widgetState.setLang('bn');
    final result = await loadEditions();
    await widgetState.setEditions(
      result.editions,
      result.correctConsecutive,
      result.correctRule,
    );
    widgetEdition =
        widgetState.editions.firstWhere((e) => e.date == '2026-11-26');
    garment = widgetEdition.stories.firstWhere((s) => s.id == 'CA02');
  });

  testWidgets('renovated screens show real data, not the sample badge',
      (tester) async {
    final state = widgetState;
    final edition = widgetEdition;
    expect(garment.timeline.length, greaterThan(1));
    expect(garment.viewpoints.length, 3);
    expect(garment.chart, isNotNull);

    await tester.pumpWidget(MaterialApp(
      theme: buildLightTheme(),
      home: EventTimelineScreen(
          edition: edition, story: garment, state: state),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('ঘটনার সময়রেখা'), findsOneWidget);
    expect(find.text('নমুনা'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(MaterialApp(
      theme: buildLightTheme(),
      home: DataStatsScreen(edition: edition, story: garment, state: state),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('তথ্য ও পরিসংখ্যান'), findsOneWidget);
    // Real chart present: the board sample series must be gone.
    expect(find.text('নমুনা'), findsNothing);
    expect(find.textContaining('উৎস:'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(MaterialApp(
      theme: buildLightTheme(),
      home: NewspaperOpinionScreen(state: state),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('সংবাদপত্রের মতামত'), findsOneWidget);
    // The comparison footer is the last item of a lazy ListView:
    // drag it into view before asserting on it.
    for (var i = 0;
        i < 20 && find.text('পত্রিকার অবস্থান').evaluate().isEmpty;
        i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('পত্রিকার অবস্থান'), findsOneWidget);
    expect(find.text('কী মিলে? কী ভিন্ন?'), findsOneWidget);
    // Drain any pending FadeSlideIn stagger timers from the
    // newly-built footer cards before teardown: the binding fails
    // the test if a Timer is still pending when the tree disposes.
    await tester.pump(const Duration(milliseconds: 1500));
    expect(tester.takeException(), isNull);
  });
}
