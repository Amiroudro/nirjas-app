/// Rudro's four decisions, 2026-12-19 (v1.7.2):
/// 1. Practice box everywhere, incl. old editions.
/// 2. Missed cards persist into revision/SRS.
/// 3. Single-source label hidden; মিল/অমিল only.
/// (4. APK/bundle verified at build time, not here.)
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/revision_deck_screen.dart';
import 'package:nirjas/screens/story_detail_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/study_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

Story _story({String? status, bool old = true}) => Story.fromJson({
      'id': 'CA01',
      'headline': 'পুরোনো খবর',
      'summary': 'সারাংশ।',
      if (old)
        'exam_qa': [
          {'q': 'প্রশ্নটি কী?', 'a': 'উত্তরটি এই।'},
        ],
      if (status != null)
        'study_brief': {
          'version': 1,
          'status': status,
          'reports': [
            {
              'url': 'https://example.org/report',
              'reason': status == 'conflict' ? 'figures' : 'shared_figures',
              'anchor': 'lead',
            },
          ],
        },
    });

Widget _wrap(Widget child, {bool dark = false}) => MaterialApp(
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('decision 3: source label', () {
    for (final status in ['single-source', 'unconfirmed']) {
      testWidgets('$status hidden, practice still shown', (t) async {
        await t.pumpWidget(_wrap(StudySession(
            story: _story(status: status), lang: 'bn')));
        expect(find.textContaining('একটি উৎস'), findsNothing);
        expect(find.textContaining('যথেষ্ট তথ্য'), findsNothing);
        expect(find.textContaining('নিজেকে যাচাই করুন'), findsOneWidget);
      });
    }
    testWidgets('corroborated (মিল) shown', (t) async {
      await t.pumpWidget(_wrap(
          StudySession(story: _story(status: 'corroborated'), lang: 'bn')));
      expect(find.textContaining('মিল আছে'), findsOneWidget);
    });
    testWidgets('conflict (অমিল) shown', (t) async {
      await t.pumpWidget(_wrap(
          StudySession(story: _story(status: 'conflict'), lang: 'bn')));
      expect(find.textContaining('অমিল'), findsOneWidget);
    });
  });

  group('decision 2: missed cards persist into revision', () {
    late AppState state;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      state = AppState();
      await state.init();
    });

    Future<void> miss({DateTime? now, String q = 'প্রশ্নটি কী?'}) =>
        state.recordMissedStudyCard(
          editionDate: '2026-11-03',
          storyId: 'CA01',
          headline: 'পুরোনো খবর',
          question: q,
          answer: 'উত্তরটি এই।',
          lang: 'bn',
          now: now,
        );

    test('missed card due today, in due queue, deduped', () async {
      final now = DateTime(2026, 12, 19);
      await miss(now: now);
      await miss(now: now); // same story+question
      expect(state.missedStudyCards.length, 1);
      final card = state.missedStudyCards.values.single;
      expect(card.misses, 2);
      expect(card.due, '2026-12-19');
      final queue = state.dueReviewQueue(now: now);
      expect(queue.where((i) => i.kind == 'missed').length, 1);
      expect(queue.where((i) => i.kind == 'missed').single.missedCard!.question,
          'প্রশ্নটি কী?');
      // Word SRS untouched; missed cards use their own storage,
      // never the review_schedule ladder (fact-ledger entries
      // from init are pre-existing, unrelated).
      expect(state.reviewSchedule.keys
          .where((k) => k.startsWith('missed:')), isEmpty);
      expect(state.wordDueDates, isEmpty);
    });

    test('persists across reload (new storage key only)', () async {
      await miss(now: DateTime(2026, 12, 19));
      final reloaded = AppState();
      await reloaded.init();
      expect(reloaded.missedStudyCards.length, 1);
      expect(reloaded.missedStudyCards.values.single.answer, 'উত্তরটি এই।');
    });

    test('মনে ছিল reschedules 7 then 30 days, then clears', () async {
      var now = DateTime(2026, 12, 19);
      await miss(now: now);
      final key = state.missedStudyCards.keys.single;
      await state.recordMissedStudyCardReview(key,
          remembered: true, now: now);
      expect(state.missedStudyCards[key]!.due, '2026-12-26');
      expect(state.dueReviewQueue(now: now)
          .where((i) => i.kind == 'missed'), isEmpty);
      expect(state.upcomingReviewQueue(now: now)
          .where((i) => i.kind == 'missed').length, 1);
      now = DateTime(2026, 12, 26);
      await state.recordMissedStudyCardReview(key,
          remembered: true, now: now);
      expect(state.missedStudyCards[key]!.due, '2027-01-25');
      await state.recordMissedStudyCardReview(key,
          remembered: true, now: DateTime(2027, 1, 25));
      expect(state.missedStudyCards, isEmpty);
    });

    test('আবার পড়ব in review returns tomorrow, stage reset', () async {
      final now = DateTime(2026, 12, 19);
      await miss(now: now);
      final key = state.missedStudyCards.keys.single;
      await state.recordMissedStudyCardReview(key,
          remembered: true, now: now);
      await state.recordMissedStudyCardReview(key,
          remembered: false, now: now);
      final card = state.missedStudyCards[key]!;
      expect(card.due, '2026-12-20');
      expect(card.stage, 0);
    });

    test('remembering a never-missed card records nothing', () async {
      await state.recordMissedStudyCardReview('missed:x:y:1',
          remembered: true);
      expect(state.missedStudyCards, isEmpty);
    });

    test('cap 200, oldest evicted', () async {
      for (var i = 0; i < 205; i++) {
        await miss(
            now: DateTime(2026, 12, 1).add(Duration(days: i % 18)),
            q: 'প্রশ্ন $i?');
      }
      expect(state.missedStudyCards.length, 200);
    });

    testWidgets('revision deck shows missed card, মনে ছিল clears due',
        (t) async {
      await miss();
      await t.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        darkTheme: buildDarkTheme(),
        themeMode: ThemeMode.dark,
        home: RevisionDeckScreen(state: state),
      ));
      await t.pumpAndSettle();
      expect(find.text('আবার পড়ার কার্ড'), findsOneWidget);
      expect(find.text('প্রশ্নটি কী?'), findsOneWidget);
      await t.ensureVisible(find.text('উত্তর দেখুন'));
      await t.tap(find.text('উত্তর দেখুন'));
      await t.pumpAndSettle();
      expect(find.text('উত্তরটি এই।'), findsOneWidget);
      await t.ensureVisible(find.text('মনে ছিল'));
      await t.tap(find.text('মনে ছিল'));
      await t.pumpAndSettle();
      expect(state.dueMissedStudyCards, isEmpty);
      expect(state.missedStudyCards.length, 1,
          reason: 'rescheduled, not deleted on first success');
      expect(t.takeException(), isNull);
    });
  });

  group('decision 1: practice everywhere incl. old editions', () {
    late AppState state;
    late Edition oldest;
    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      state = AppState();
      await state.init();
      final result = await loadEditions();
      await state.setEditions(
          result.editions, result.correctConsecutive, result.correctRule);
      oldest = result.editions
          .reduce((a, b) => a.date.compareTo(b.date) < 0 ? a : b);
    });

    testWidgets('oldest bundled edition story shows practice box',
        (t) async {
      // Find a story in the oldest edition with practice material.
      Story? target;
      for (final story in oldest.stories) {
        if (story.examQaIn('bn').isNotEmpty ||
            story.recallCardsIn('bn').isNotEmpty ||
            story.studyBrief != null) {
          target = story;
          break;
        }
      }
      expect(target, isNotNull,
          reason: 'oldest edition ${oldest.date} has a practicable story');
      state.setReadingTier('detailed');
      await t.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        darkTheme: buildDarkTheme(),
        themeMode: ThemeMode.dark,
        home: StoryDetailScreen(
            edition: oldest, story: target!, state: state),
      ));
      for (var i = 0; i < 25; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      // Scroll until the practice box appears.
      var found = false;
      for (var i = 0; i < 40 && !found; i++) {
        if (find.textContaining('নিজেকে যাচাই করুন').evaluate().isNotEmpty) {
          found = true;
          break;
        }
        await t.drag(find.byType(Scrollable).first, const Offset(0, -500));
        await t.pump(const Duration(milliseconds: 80));
      }
      expect(found, isTrue,
          reason:
              'practice box on ${oldest.date} story ${target.id}');
      expect(find.textContaining('একটি উৎস'), findsNothing);
    });
  });
}
