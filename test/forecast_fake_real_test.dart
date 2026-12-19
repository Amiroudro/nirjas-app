/// Forgetting Forecast + Fake or Real tests (2026-11-27).
///
/// * Forecast: the count equals the actual due-today items, verified
///   against a hand-computed case built from AppState's own queues
///   (SRS words + scheduled recall + Mistake Bank); overdue items
///   are included and marked; every listed item opens its review.
/// * Fake or Real: every claim has a named source + http URL; every
///   false claim is a labelled distortion of a verified fact and the
///   source fact is asserted to exist in the bundle; the verdict
///   always shows the real fact; sharing builds the verdict text
///   (share service mocked via the screen's seam); wrong answers
///   land in the Mistake Bank via the existing record API.
///
/// loadEditions() runs in setUpAll, never in a test body.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/fake_or_real.dart';
import 'package:nirjas/data/forgetting_forecast.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/fake_or_real_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/forgetting_forecast_card.dart';

late List<Edition> bundledEditions;

void main() {
  setUpAll(() async {
    final loaded = await loadEditions();
    bundledEditions = loaded.editions;
  });

  // --- Hand-computed forecast case -------------------------------------
  //
  // now = 2026-11-27. One synthetic edition (2026-11-27) with four
  // words and one story, plus one scheduled recall and one mistake:
  //   alpha — "don't know", due 2026-11-25 → OVERDUE (counts)
  //   beta  — "don't know", due 2026-11-27 → due today (counts)
  //   gamma — "don't know", due 2026-11-30 → future (excluded)
  //   delta — known → never in the queue (excluded)
  //   recall0 — scheduled, due 2026-11-27 → due today (counts)
  //   recall1 — scheduled, due 2026-12-05 → future (excluded)
  //   mistake — active, no schedule → due today (counts)
  // Expected: total 4, overdue 1, due today 3,
  // kinds {word: 2, recall: 1, mistake: 1}.

  AppState handComputedState() {
    final state = AppState();
    state.editions = [
      Edition(
        date: '2026-11-27',
        stories: [
          Story(
            id: 'CA01',
            headline: 'Hand-computed story',
            category: 'Bangladesh',
            summary: 'Summary.',
            sources: const [],
          ),
        ],
        words: const [
          VocabWord(headword: 'alpha'),
          VocabWord(headword: 'beta'),
          VocabWord(headword: 'gamma'),
          VocabWord(headword: 'delta'),
        ],
        revisionWords: const [],
        phrases: const [],
        mcqs: const [],
        sources: const [],
        counts: const {},
      ),
    ];
    state.wordDueDates['2026-11-27:alpha'] = '2026-11-25';
    state.wordDueDates['2026-11-27:beta'] = '2026-11-27';
    state.wordDueDates['2026-11-27:gamma'] = '2026-11-30';
    state.wordKnown.add('2026-11-27:delta');
    state.reviewSchedule['2026-11-27:CA01:recall0'] =
        const ReviewScheduleEntry(due: '2026-11-27', stage: 0, kind: 'recall');
    state.reviewSchedule['2026-11-27:CA01:recall1'] =
        const ReviewScheduleEntry(due: '2026-12-05', stage: 0, kind: 'recall');
    state.mistakes.add(const Mistake(
      editionDate: '2026-11-27',
      mcqNo: 1,
      question: 'Mistake question?',
      chosen: 'a',
      correct: 'b',
      section: 'Current Affairs',
    ));
    return state;
  }

  final fixedNow = DateTime(2026, 11, 27);

  group('Forgetting Forecast', () {
    test('count equals the actual due-today items (hand-computed)', () {
      final state = handComputedState();
      final queue = state.dueReviewQueue(now: fixedNow);
      // The queue itself is the ground truth: 4 items.
      expect(queue.length, 4);
      final forecast = buildForgettingForecast(state, now: fixedNow);
      expect(forecast.total, 4);
      expect(forecast.total, queue.length);
      expect(forecast.overdueCount, 1);
      expect(forecast.dueTodayCount, 3);
      expect(forecast.countsByKind, {'word': 2, 'recall': 1, 'mistake': 1});
      expect(forecast.date, '2026-11-27');
      // Same items, same order as the queue — the forecast adds
      // labels, never items.
      expect(
        forecast.items.map((i) => i.key).toList(),
        queue.map((q) => q.key).toList(),
      );
    });

    test('overdue items are included and marked so', () {
      final state = handComputedState();
      final forecast = buildForgettingForecast(state, now: fixedNow);
      final overdue = forecast.items.where((i) => i.isOverdue).toList();
      expect(overdue.length, 1);
      expect(overdue.single.key, '2026-11-27:alpha');
      expect(overdue.single.title, 'Alpha');
      expect(
        forecast.items.where((i) => !i.isOverdue).length,
        3,
      );
    });

    test('empty state forecasts a clear morning', () {
      final forecast = buildForgettingForecast(AppState(), now: fixedNow);
      expect(forecast.total, 0);
      expect(forecast.isClear, true);
      expect(forecast.riskLevel, 'clear');
      expect(forecast.overdueCount, 0);
      expect(forecast.dueTodayCount, 0);
    });

    test('risk levels are display bands on the due count', () {
      expect(forecastRiskLevel(0), 'clear');
      expect(forecastRiskLevel(1), 'low');
      expect(forecastRiskLevel(4), 'low');
      expect(forecastRiskLevel(5), 'moderate');
      expect(forecastRiskLevel(9), 'moderate');
      expect(forecastRiskLevel(10), 'high');
      expect(forecastRiskLevel(40), 'high');
    });

    testWidgets('card shows the count and every item opens its review',
        (tester) async {
      final state = handComputedState();
      ReviewQueueItem? opened;
      var deckOpened = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ForgettingForecastCard(
              state: state,
              now: fixedNow,
              onOpenItem: (item) => opened = item,
              onOpenDeck: () => deckOpened = true,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Forgetting Forecast'), findsOneWidget);
      // Honest label: due for review today, not a prediction.
      expect(
        find.textContaining('due for review today', findRichText: true),
        findsWidgets,
      );
      expect(find.textContaining('Not a prediction'), findsOneWidget);
      // Overdue row is marked.
      expect(find.text('Overdue'), findsOneWidget);
      // Tapping the overdue word opens its review.
      await tester.tap(
        find.byKey(const ValueKey('forecast-item-2026-11-27:alpha')),
      );
      await tester.pump();
      expect(opened, isNotNull);
      expect(opened!.key, '2026-11-27:alpha');
      expect(opened!.kind, 'word');
      // Tapping the deck button opens the deck.
      await tester.tap(find.byKey(const ValueKey('forecast-open-deck')));
      await tester.pump();
      expect(deckOpened, isTrue);
    });

    testWidgets('card shows an honest empty state when nothing is due',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ForgettingForecastCard(
              state: AppState(),
              now: fixedNow,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Nothing due today'), findsOneWidget);
    });
  });

  group('Fake or Real — bank', () {
    test('14 claims: 7 true, 7 false', () {
      expect(fakeOrRealBank.length, 14);
      expect(fakeOrRealBank.where((c) => c.isTrue).length, 7);
      expect(fakeOrRealBank.where((c) => !c.isTrue).length, 7);
      expect(fakeOrRealBank.map((c) => c.id).toSet().length, 14);
    });

    test('every claim has a named source with an http URL', () {
      for (final claim in fakeOrRealBank) {
        expect(claim.sourceName.trim(), isNotEmpty, reason: claim.id);
        expect(claim.sourceUrl.startsWith('http'), isTrue, reason: claim.id);
        expect(claim.claim.trim(), isNotEmpty, reason: claim.id);
        expect(claim.realFact.trim(), isNotEmpty, reason: claim.id);
        expect(claim.explanation.trim(), isNotEmpty, reason: claim.id);
      }
    });

    test('every false claim is a labelled distortion of a verified fact',
        () {
      for (final claim in fakeOrRealBank.where((c) => !c.isTrue)) {
        expect(claim.kind, 'distortion', reason: claim.id);
        expect(claim.distortedFrom, isNotNull, reason: claim.id);
        expect(claim.distortedFrom!.trim(), isNotEmpty, reason: claim.id);
      }
      for (final claim in fakeOrRealBank.where((c) => c.isTrue)) {
        expect(claim.kind, 'true', reason: claim.id);
        expect(claim.distortedFrom, isNull, reason: claim.id);
      }
      // No claim in this bank is a documented viral falsehood (type
      // a) — nothing here is presented as having circulated.
      expect(
        fakeOrRealBank.where((c) => c.kind == 'documented-viral'),
        isEmpty,
      );
    });

    test('every story-based source fact exists in the bundle', () {
      for (final claim in fakeOrRealBank) {
        if (claim.sourceEditionDate == 'fact-ledger' ||
            claim.sourceEditionDate == 'syllabus-weights') {
          continue;
        }
        final edition = bundledEditions.firstWhere(
          (e) => e.date == claim.sourceEditionDate,
          orElse: () => throw StateError(
              '${claim.id}: edition ${claim.sourceEditionDate} missing'),
        );
        final story = edition.stories.firstWhere(
          (s) => s.id == claim.sourceStoryId,
          orElse: () => throw StateError(
              '${claim.id}: story ${claim.sourceStoryId} missing'),
        );
        final haystack = [
          story.headline,
          story.summary,
          story.figures,
          story.examFacts,
          story.whyItMatters,
        ].whereType<String>().join('\n');
        expect(
          haystack.contains(claim.sourceNeedle),
          isTrue,
          reason:
              '${claim.id}: "${claim.sourceNeedle}" not in ${claim.sourceEditionDate} ${claim.sourceStoryId}',
        );
      }
    });

    test('ledger + weights source facts exist in the app data files',
        () async {
      final ledgerRaw =
          await rootBundle.loadString('assets/fact-ledger.json');
      final ledger = jsonDecode(ledgerRaw) as Map<String, dynamic>;
      final entries = (ledger['entries'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      final amendments = entries.firstWhere(
        (e) => e['id'] == 'const-amendments-count',
      );
      expect(
        (amendments['claim_en'] as String).contains('17 amendments'),
        isTrue,
      );
      final weightsRaw =
          await rootBundle.loadString('assets/syllabus-weights.json');
      final weights = jsonDecode(weightsRaw) as Map<String, dynamic>;
      expect((weights['tables'] as List).first['total_marks'], 200);
      expect(
        (weights['note'] as String).contains('Viva is 100'),
        isTrue,
      );
    });

    test('rotation: day-of-year modulo 14, one claim per day', () {
      expect(claimForDate(DateTime(2026, 1, 1)), fakeOrRealBank[1]);
      expect(claimForDate(DateTime(2026, 1, 15)), fakeOrRealBank[1]);
      expect(claimForDate(DateTime(2026, 1, 2)), fakeOrRealBank[2]);
      expect(
        claimForDate(DateTime(2026, 1, 2)),
        isNot(claimForDate(DateTime(2026, 1, 1))),
      );
      expect(claimForDate(DateTime(2026, 12, 31)), fakeOrRealBank[365 % 14]);
    });

    test('share text names the verdict honestly', () {
      final fake = fakeOrRealBank.firstWhere((c) => c.id == 'FR08');
      expect(
        buildShareText(fake, true).contains('I spotted the fake'),
        isTrue,
      );
      expect(
        buildShareText(fake, false).contains('I missed the fake'),
        isTrue,
      );
      expect(buildShareText(fake, true).contains(fake.realFact), isTrue);
      final real = fakeOrRealBank.firstWhere((c) => c.id == 'FR01');
      expect(buildShareText(real, true).contains('TRUE'), isTrue);
      expect(buildShareText(real, false).contains('TRUE'), isTrue);
    });

    test('wrong answers map to a Mistake Bank entry', () {
      final fake = fakeOrRealBank.firstWhere((c) => c.id == 'FR08');
      final mistake = fakeOrRealMistake(fake, true);
      expect(mistake.section, 'Fake or Real');
      expect(mistake.isPractice, isTrue);
      expect(mistake.correct, 'Fake');
      expect(mistake.chosen, 'Real');
      expect(mistake.question.contains('[FR08]'), isTrue);
      expect(mistake.explanation, fake.realFact);
    });
  });

  group('Fake or Real — screen', () {
    // 7 January 2026 → day-of-year 7 → bank index 7 → FR08 (false:
    // wage raised to Tk 30,000).
    final fr08Day = DateTime(2026, 1, 7);

    testWidgets('verdict always shows the real fact; share carries it',
        (tester) async {
      final state = AppState();
      String? shared;
      await tester.pumpWidget(
        MaterialApp(
          home: FakeOrRealScreen(
            state: state,
            dateOverride: fr08Day,
            shareText: (text) async {
              shared = text;
              return true;
            },
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('fake-or-real-claim')), findsOneWidget);
      // Correct answer: it is Fake.
      await tester.tap(find.byKey(const ValueKey('fake-or-real-fake')));
      await tester.pump();
      expect(find.byKey(const ValueKey('fake-or-real-verdict')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('fake-or-real-real-fact')),
        findsOneWidget,
      );
      expect(find.textContaining('Tk 17,000'), findsWidgets);
      // No Mistake Bank entry for a correct answer.
      expect(state.mistakes, isEmpty);
      // Share the verdict (scroll it into view first — it sits
      // below the verdict panel in the scroll view).
      await tester.ensureVisible(find.byKey(const ValueKey('share-verdict')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('share-verdict')));
      await tester.pump();
      expect(shared, isNotNull);
      expect(shared!.contains('I spotted the fake'), isTrue);
      expect(shared!.contains('Tk 17,000'), isTrue);
    });

    testWidgets('wrong answer lands in the Mistake Bank', (tester) async {
      final state = AppState();
      String? shared;
      await tester.pumpWidget(
        MaterialApp(
          home: FakeOrRealScreen(
            state: state,
            dateOverride: fr08Day,
            shareText: (text) async {
              shared = text;
              return true;
            },
          ),
        ),
      );
      await tester.pump();
      // Wrong answer: FR08 is fake, the reader says Real.
      await tester.tap(find.byKey(const ValueKey('fake-or-real-real')));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('fake-or-real-verdict')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('fake-or-real-real-fact')),
        findsOneWidget,
      );
      expect(state.mistakes.length, 1);
      expect(state.mistakes.single.section, 'Fake or Real');
      expect(state.mistakes.single.question.contains('[FR08]'), isTrue);
      await tester.ensureVisible(find.byKey(const ValueKey('share-verdict')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('share-verdict')));
      await tester.pump();
      expect(shared, isNotNull);
      expect(shared!.contains('I missed the fake'), isTrue);
    });
  });
}
