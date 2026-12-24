/// Phase-7 shadow prototype tests: mastery / coverage / delayed
/// retention computed from synthetic fixtures shaped like real
/// AppState data. No live wiring — see learner_metrics_shadow.dart.
library;

import 'package:flutter_test/flutter_test.dart';

import 'learner_metrics_shadow.dart';

void main() {
  final now = DateTime(2026, 12, 20, 12);

  // Taxonomy slice: stable ids + bank-profile weights, as in
  // nirjas-engine-next/docs/taxonomy/bank.json.
  const nodes = [
    ShadowNode(
        id: 'BD-BANK',
        label: 'Bangladesh Bank and monetary policy',
        weight: 0.1031),
    ShadowNode(id: 'BD-FIN', label: 'Budget, taxation, revenue', weight: 0.08),
    ShadowNode(
        id: 'INT-ORG', label: 'International organisations', weight: 0.05),
    ShadowNode(id: 'SPORT', label: 'Sport', weight: 0.02),
  ];

  ShadowQuizAttempt attempt(String node, bool correct, int daysAgo,
          {String? confidence}) =>
      ShadowQuizAttempt(
        nodeId: node,
        correct: correct,
        at: now.subtract(Duration(days: daysAgo)),
        confidence: confidence,
      );

  group('node mastery', () {
    test('abstains below the minimum sample, never prints 0%', () {
      final metrics = computeNodeMetrics(
        nodes: nodes,
        attempts: [attempt('SPORT', false, 1), attempt('SPORT', false, 1)],
        stories: const [],
        missedCards: const [],
        now: now,
      );
      final sport = metrics.firstWhere((m) => m.nodeId == 'SPORT');
      expect(sport.attempted, 2);
      expect(sport.mastery, isNull);
      expect(sport.measured, isFalse);
    });

    test('shrinkage keeps a perfect tiny sample below 100%', () {
      final metrics = computeNodeMetrics(
        nodes: nodes,
        attempts: [
          attempt('BD-BANK', true, 1),
          attempt('BD-BANK', true, 2),
          attempt('BD-BANK', true, 3),
        ],
        stories: const [],
        missedCards: const [],
        now: now,
      );
      final bank = metrics.firstWhere((m) => m.nodeId == 'BD-BANK');
      // (3 + 1) / (3 + 2) = 0.8, not 1.0.
      expect(bank.mastery, closeTo(0.8, 1e-9));
      expect(bank.accuracyInterval.low, lessThan(0.5));
    });

    test('guess-marked correct answers earn half credit; recency fades', () {
      final metrics = computeNodeMetrics(
        nodes: nodes,
        attempts: [
          attempt('BD-FIN', true, 1, confidence: 'guess'), // 0.5 credit
          attempt('BD-FIN', true, 1, confidence: 'know'), // 1.0
          attempt('BD-FIN', false, 40), // old, weight 0.7, 0 credit
          attempt('BD-FIN', true, 40), // old, weight 0.7, 0.7 credit
        ],
        stories: const [],
        missedCards: const [],
        now: now,
      );
      final fin = metrics.firstWhere((m) => m.nodeId == 'BD-FIN');
      // credit 0.5+1+0+0.7 = 2.2; total weight 1+1+0.7+0.7 = 3.4
      // mastery = (2.2+1)/(3.4+2) = 3.2/5.4
      expect(fin.mastery, closeTo(3.2 / 5.4, 1e-9));
      expect(fin.correct, 3);
      expect(fin.attempted, 4);
    });
  });

  group('coverage + missed cards', () {
    test('story coverage is read/linked; unlinked node is null', () {
      final metrics = computeNodeMetrics(
        nodes: nodes,
        attempts: const [],
        stories: const [
          ShadowStoryLink(
              storyKey: '2026-12-20:CA01', nodeIds: ['BD-BANK'], read: true),
          ShadowStoryLink(
              storyKey: '2026-12-20:CA02',
              nodeIds: ['BD-BANK', 'BD-FIN'],
              read: false),
          ShadowStoryLink(
              storyKey: '2026-12-19:CA03', nodeIds: ['BD-BANK'], read: true),
        ],
        missedCards: [
          ShadowMissedCard(
              key: 'missed:a',
              nodeId: 'BD-BANK',
              stage: 0,
              misses: 2,
              due: now.subtract(const Duration(days: 1))),
          ShadowMissedCard(
              key: 'missed:b',
              nodeId: 'BD-BANK',
              stage: 1,
              misses: 1,
              due: now.add(const Duration(days: 6))),
          ShadowMissedCard(
              key: 'missed:c', nodeId: null, stage: 0, misses: 1, due: now),
        ],
        now: now,
      );
      final bank = metrics.firstWhere((m) => m.nodeId == 'BD-BANK');
      expect(bank.storiesLinked, 3);
      expect(bank.storiesRead, 2);
      expect(bank.storyCoverage, closeTo(2 / 3, 1e-9));
      expect(bank.openMissedCards, 2);
      expect(bank.dueMissedCards, 1);
      final sport = metrics.firstWhere((m) => m.nodeId == 'SPORT');
      expect(sport.storyCoverage, isNull);
    });
  });

  group('overall', () {
    test('renormalises over measured nodes and reports weight share', () {
      final metrics = computeNodeMetrics(
        nodes: nodes,
        attempts: [
          for (var i = 0; i < 4; i++) attempt('BD-BANK', true, 1),
          attempt('SPORT', true, 1), // below minimum: unmeasured
        ],
        stories: const [],
        missedCards: const [],
        now: now,
      );
      final overall = computeOverall(nodes, metrics);
      expect(overall.measuredNodes, 1);
      expect(overall.totalNodes, 4);
      // Only BD-BANK measured: (4+1)/(4+2) = 5/6.
      expect(overall.weightedMastery, closeTo(5 / 6, 1e-9));
      // 0.1031 / (0.1031+0.08+0.05+0.02)
      expect(overall.measuredWeightShare, closeTo(0.1031 / 0.2531, 1e-9));
    });

    test('no data at all is null, not zero', () {
      final metrics = computeNodeMetrics(
        nodes: nodes,
        attempts: const [],
        stories: const [],
        missedCards: const [],
        now: now,
      );
      final overall = computeOverall(nodes, metrics);
      expect(overall.weightedMastery, isNull);
      expect(overall.measuredWeightShare, 0);
    });
  });

  group('delayed retention', () {
    ShadowRetentionCheck check(int interval, bool correct,
            {required int answeredDaysAfterDue}) =>
        ShadowRetentionCheck(
          key: 'k$interval-$correct-$answeredDaysAfterDue',
          nodeId: 'BD-BANK',
          intervalDays: interval,
          correct: correct,
          due: now.subtract(Duration(days: answeredDaysAfterDue)),
          answeredAt: now,
        );

    test('early answers do not count as delayed retention', () {
      final buckets = computeRetention([
        // 30-day check answered 27 days BEFORE due (day 3): excluded.
        ShadowRetentionCheck(
          key: 'early',
          nodeId: 'BD-BANK',
          intervalDays: 30,
          correct: true,
          due: now.add(const Duration(days: 27)),
          answeredAt: now,
        ),
        check(30, true, answeredDaysAfterDue: 0),
        check(30, false, answeredDaysAfterDue: 2), // late still counts
        check(7, true, answeredDaysAfterDue: 0),
        check(1, false, answeredDaysAfterDue: 0),
      ]);
      final d30 = buckets.firstWhere((b) => b.intervalDays == 30);
      expect(d30.attempted, 2);
      expect(d30.correct, 1);
      expect(d30.rate, 0.5);
      expect(d30.answeredEarly, 1);
      expect(d30.reliable, isFalse); // n=2 < 5: show n, flag unreliable
      final d7 = buckets.firstWhere((b) => b.intervalDays == 7);
      expect(d7.rate, 1.0);
      final d1 = buckets.firstWhere((b) => b.intervalDays == 1);
      expect(d1.rate, 0.0);
    });

    test('empty bucket rate is null', () {
      final buckets = computeRetention(const []);
      expect(buckets.map((b) => b.rate), everyElement(isNull));
    });
  });

  group('words + event pruning', () {
    test('learned needs known plus a second review', () {
      final words = computeWords(const [
        ShadowWord(key: 'a', known: true, reviewCount: 3, unknownStage: 0),
        ShadowWord(key: 'b', known: true, reviewCount: 1, unknownStage: 0),
        ShadowWord(key: 'c', known: false, reviewCount: 4, unknownStage: 3),
        ShadowWord(key: 'd', known: false, reviewCount: 1, unknownStage: 1),
      ]);
      expect(words.total, 4);
      expect(words.known, 2);
      expect(words.learned, 1);
      expect(words.struggling, 1);
    });

    test('prune keeps newest cap and reports the drop', () {
      final events = [
        for (var i = 0; i < 10; i++) <String, Object?>{'seq': i}
      ];
      final (kept, dropped) = pruneEvents(events, 4);
      expect(dropped, 6);
      expect(kept.map((e) => e['seq']), [6, 7, 8, 9]);
      final (keptAll, droppedNone) = pruneEvents(events, 5000);
      expect(keptAll.length, 10);
      expect(droppedNone, 0);
    });
  });
}
