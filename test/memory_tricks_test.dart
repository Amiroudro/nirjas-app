/// Memory Tricks — Confusable Pairs drill, Twin Compare (same shared
/// [CompareView]) and Bangla Memory Palace.
///
/// Verified-only: every pair's decisive difference is checked against the
/// distinction text of its own story in the bundle; every palace fact is
/// checked against the `verified_facts` of its own story; every stored
/// URL must be a well-formed http(s) URL and every linked story must
/// resolve in the bundle.
///
/// Edition data is loaded once in setUpAll (real async). Each widget test
/// gets a fresh AppState so Mistake Bank / review-schedule marks never
/// leak between tests.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/confusable_pairs.dart';
import 'package:nirjas/data/link_index.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/memory_palace.dart';
import 'package:nirjas/data/twin_compare.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/confusable_pairs_screen.dart';
import 'package:nirjas/screens/memory_palace_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/compare_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

late List<Edition> allEditions;

Edition edition(String date) =>
    allEditions.firstWhere((e) => e.date == date);

Story storyIn(String date, String storyId) =>
    edition(date).stories.firstWhere((s) => s.id == storyId);

List<String> distinctionTexts(String date, String storyId) {
  final lm = storyIn(date, storyId).learningModule;
  final gk = lm?.topicGk;
  if (gk == null) return const [];
  return gk.distinctions.map((d) => d.text).toList();
}

List<String> verifiedFactTexts(String date, String storyId) {
  final lm = storyIn(date, storyId).learningModule;
  if (lm == null) return const [];
  return lm.verifiedFacts.map((f) {
    final label = f.label;
    return label != null && label.trim().isNotEmpty
        ? '${label.trim()}: ${f.value.trim()}'
        : f.value.trim();
  }).toList();
}

/// Trailing danda / full stop / whitespace do not change a fact: the
/// bundle sometimes carries a distinction with and sometimes without
/// its final '।'.
///
/// The Phase 4 em-dash pass (guide §3) replaced the bundle's ' — '
/// separator in authored copy with ',' or ':'; that punctuation does
/// not change a fact either, so the dash and both replacements
/// normalise to ',' before the verbatim trace check.
String _norm(String s) => s
    .trim()
    .replaceAll(' — ', ', ')
    .replaceAll('—', ', ')
    .replaceAll(': ', ', ')
    .replaceAll(RegExp(r'[।.\s]+$'), '');

bool _matchesText(String bundleText, String authored) {
  final b = _norm(bundleText);
  final a = _norm(authored);
  return b == a || b.contains(a) || a.contains(b);
}

bool isHttpUrl(String url) {
  final uri = Uri.tryParse(url);
  return uri != null &&
      uri.isAbsolute &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty;
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    final loaded = await loadEditions();
    allEditions = loaded.editions;
  });

  group('confusable pairs — data', () {
    test('27 pairs: 24 from edition distinctions, 3 fresh-researched', () {
      expect(kConfusablePairs.length, 27);
      expect(editionPairs.length, 24);
      expect(freshResearchPairs.length, 3);
      expect(
        freshResearchPairs.map((p) => p.id),
        containsAll([
          'rooppur-vs-rampal',
          'saarc-vs-bimstec',
          'imf-vs-world-bank',
        ]),
      );
    });

    test('every pair has a source (name + http URL) and 2 questions', () {
      for (final pair in kConfusablePairs) {
        expect(pair.sourceName.trim(), isNotEmpty, reason: pair.id);
        expect(isHttpUrl(pair.sourceUrl), isTrue, reason: pair.id);
        expect(pair.a.nameBn.trim(), isNotEmpty, reason: pair.id);
        expect(pair.b.nameBn.trim(), isNotEmpty, reason: pair.id);
        expect(pair.a.fact.trim(), isNotEmpty, reason: pair.id);
        expect(pair.b.fact.trim(), isNotEmpty, reason: pair.id);
        expect(pair.decisiveDifference.trim(), isNotEmpty, reason: pair.id);
        expect(pair.whyMixedUp.trim(), isNotEmpty, reason: pair.id);
        expect(pair.questions.length, 2, reason: pair.id);
      }
    });

    test('every drill question has exactly one correct answer', () {
      for (final pair in kConfusablePairs) {
        for (final q in pair.questions) {
          expect(q.correctSide, isIn([0, 1]), reason: pair.id);
          expect(q.prompt.trim(), isNotEmpty, reason: pair.id);
        }
        // The two questions must not both point at the same side.
        expect(
          pair.questions.map((q) => q.correctSide).toSet(),
          {0, 1},
          reason: '${pair.id}: drill must test both sides',
        );
      }
    });

    test('every edition pair traces to a distinction in its own story', () {
      for (final pair in editionPairs) {
        final texts = distinctionTexts(pair.editionDate, pair.storyId);
        expect(texts, isNotEmpty, reason: pair.id);
        expect(
          texts.any((t) => _matchesText(t, pair.decisiveDifference)),
          isTrue,
          reason:
              '${pair.id}: decisive difference not found in ${pair.editionDate} ${pair.storyId}',
        );
      }
    });
  });

  group('twin compare — one shared view, two entries', () {
    test('3 twins, every side verified with a source', () {
      expect(kTwinCompares.length, 3);
      for (final twin in kTwinCompares) {
        for (final side in [twin.content.a, twin.content.b]) {
          expect(side.facts, isNotEmpty, reason: twin.id);
          for (final fact in side.facts) {
            expect(fact.trim(), isNotEmpty, reason: twin.id);
          }
          expect(side.sourceName.trim(), isNotEmpty, reason: twin.id);
          expect(isHttpUrl(side.sourceUrl), isTrue, reason: twin.id);
        }
        expect(twin.content.decisiveDifference.trim(), isNotEmpty,
            reason: twin.id);
      }
    });

    test('each twin decisive difference is one stated difference, '
        'not a restated side fact', () {
      for (final twin in kTwinCompares) {
        final decisive = twin.content.decisiveDifference;
        for (final side in [twin.content.a, twin.content.b]) {
          for (final fact in side.facts) {
            expect(decisive, isNot(fact), reason: twin.id);
          }
        }
      }
    });

    test('IMF vs World Bank twin is the same content as its pair', () {
      final pair = kConfusablePairs.firstWhere(
        (p) => p.id == 'imf-vs-world-bank',
      );
      final twin = kTwinCompares.firstWhere(
        (t) => t.id == 'imf-vs-world-bank',
      );
      expect(twin.content.a.facts, compareContentOfPair(pair).a.facts);
      expect(twin.content.b.facts, compareContentOfPair(pair).b.facts);
      expect(twin.content.decisiveDifference, pair.decisiveDifference);
      expect(twin.content.whyMixedUp, pair.whyMixedUp);
    });

    test('LDC twins trace to their edition distinctions', () {
      for (final id in ['ldc-vs-lmic', 'ldc-vs-developing-country']) {
        final twin =
            kTwinCompares.firstWhere((t) => t.id == id);
        final date = twin.content.a.editionDate;
        final storyId = twin.content.a.storyId;
        final texts = distinctionTexts(date, storyId);
        expect(
          texts.any((t) => _matchesText(t, twin.content.decisiveDifference)),
          isTrue,
          reason: '$id: decisive difference not in $date $storyId',
        );
      }
    });

    test('resolver: aliases in either order, null for unknown or '
        'unresolvable twins', () {
      final index = LinkIndex.fromEditions(allEditions);
      final imf = resolveTwin(index, 'imf', 'world bank');
      expect(imf, isNotNull);
      expect(imf!.id, 'imf-vs-world-bank');
      // Swapped order swaps the sides: side A is always the first entity.
      final swapped = resolveTwin(index, 'বিশ্বব্যাংক', 'আইএমএফ');
      expect(swapped, isNotNull);
      expect(swapped!.content.a.nameBn, contains('বিশ্বব্যাংক'));
      expect(swapped.content.b.nameBn, contains('আইএমএফ'));
      expect(resolveTwin(index, 'ldc', 'lmic'), isNotNull);
      expect(resolveTwin(index, 'এলডিসি', 'উন্নয়নশীল দেশ'), isNotNull);
      expect(resolveTwin(index, 'imf', 'saarc'), isNull);
      expect(resolveTwin(index, 'rooppur', 'rampal'), isNull);
      // An index with no stories cannot resolve edition-backed twins.
      final empty = LinkIndex.fromEditions([]);
      expect(resolveTwin(empty, 'ldc', 'lmic'), isNull);
      // ...but the fresh-researched IMF twin resolves on its source alone.
      expect(resolveTwin(empty, 'imf', 'world bank'), isNotNull);
    });

    testWidgets('pairs drill and twin entry render the SAME CompareView',
        (tester) async {
      final pairContent =
          compareContentOfPair(kConfusablePairs.first);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: CompareView(content: pairContent)),
        ),
      );
      expect(find.byType(CompareView), findsOneWidget);
      expect(find.text(pairContent.a.nameBn), findsOneWidget);
      expect(find.text(pairContent.decisiveDifference), findsOneWidget);

      final twinContent = kTwinCompares.first.content;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: CompareView(content: twinContent)),
        ),
      );
      expect(find.byType(CompareView), findsOneWidget);
      expect(find.text(twinContent.a.nameBn), findsOneWidget);
      expect(find.text(twinContent.decisiveDifference), findsOneWidget);
    });

    testWidgets('TwinCompareScreen resolves through the linking index',
        (tester) async {
      final state = AppState();
      await state.setEditions(allEditions, 0, null);
      await tester.pumpWidget(
        MaterialApp(
          home: TwinCompareScreen(
            state: state,
            entityA: 'imf',
            entityB: 'world bank',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CompareView), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: TwinCompareScreen(
            state: state,
            entityA: 'imf',
            entityB: 'saarc',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('মেলানো যায়নি'), findsNothing);
      expect(
        find.text('These two cannot be compared. No verified facts.'),
        findsOneWidget,
      );
    });
  });

  group('memory palace — data', () {
    test('3 palaces, 29 spots, 2 empty for lack of verified facts', () {
      expect(kMemoryPalaces.length, 3);
      expect(
        kMemoryPalaces.map((p) => p.id),
        ['village', 'haor', 'dhaka-street'],
      );
      var spots = 0;
      var empty = 0;
      for (final palace in kMemoryPalaces) {
        expect(palace.spots.length, inInclusiveRange(8, 10));
        spots += palace.spots.length;
        empty += palace.emptyCount;
      }
      expect(spots, 29);
      expect(empty, 2);
      expect(
        kMemoryPalaces
            .firstWhere((p) => p.id == 'haor')
            .spots
            .where((s) => s.fact == null)
            .map((s) => s.nameBn),
        ['হাওরের স্কুল'],
      );
      expect(
        kMemoryPalaces
            .firstWhere((p) => p.id == 'dhaka-street')
            .spots
            .where((s) => s.fact == null)
            .map((s) => s.nameBn),
        ['রিকশাস্ট্যান্ড'],
      );
    });

    test('every palace fact traces to a verified edition fact', () {
      for (final palace in kMemoryPalaces) {
        for (final spot in palace.spots) {
          final fact = spot.fact;
          if (fact == null) continue;
          final texts = verifiedFactTexts(fact.editionDate, fact.storyId);
          expect(
            texts,
            contains(fact.text),
            reason:
                '${palace.id}/${spot.nameBn}: fact not in ${fact.editionDate} ${fact.storyId}',
          );
          expect(isHttpUrl(fact.sourceUrl), isTrue,
              reason: '${palace.id}/${spot.nameBn}');
          expect(fact.sourceName.trim(), isNotEmpty);
        }
      }
    });

    test('no dead links: every stored URL is a well-formed http(s) URL '
        'and every linked story resolves', () {
      for (final pair in kConfusablePairs) {
        expect(isHttpUrl(pair.sourceUrl), isTrue, reason: pair.id);
        if (pair.editionDate.isNotEmpty) {
          expect(
            () => storyIn(pair.editionDate, pair.storyId),
            returnsNormally,
            reason: pair.id,
          );
        }
      }
      for (final twin in kTwinCompares) {
        for (final side in [twin.content.a, twin.content.b]) {
          expect(isHttpUrl(side.sourceUrl), isTrue, reason: twin.id);
          if (side.editionDate.isNotEmpty) {
            expect(
              () => storyIn(side.editionDate, side.storyId),
              returnsNormally,
              reason: twin.id,
            );
          }
        }
      }
    });
  });

  group('mistake bank + review loop wiring', () {
    test('a wrong drill answer lands in the Mistake Bank', () async {
      final state = AppState();
      final pair = kConfusablePairs.first;
      final q = pair.questions.first;
      final wrongSide = q.correctSide == 0 ? 1 : 0;
      await state.addMistakes([
        Mistake(
          editionDate:
              pair.editionDate.isNotEmpty ? pair.editionDate : 'memory-tricks',
          mcqNo: 1,
          question: q.prompt,
          chosen: wrongSide == 0 ? pair.a.nameBn : pair.b.nameBn,
          correct:
              q.correctSide == 0 ? pair.a.nameBn : pair.b.nameBn,
          explanation: pair.decisiveDifference,
          section: 'confusable-pairs',
          isPractice: true,
        ),
      ]);
      expect(state.mistakes.length, 1);
      expect(state.activeMistakes.length, 1);
      expect(state.mistakes.first.question, q.prompt);
      expect(state.mistakes.first.section, 'confusable-pairs');
      // 3 correct retries in a row clear it (existing Mistake Bank rule).
      final m = state.mistakes.first;
      await state.recordMistakeAnswer(m, true);
      await state.recordMistakeAnswer(m, true);
      await state.recordMistakeAnswer(m, true);
      expect(state.activeMistakes, isEmpty);
      expect(state.mistakesClearedCount, 1);
    });

    test('a missed palace spot returns through the review loop', () async {
      final state = AppState();
      final key = palaceSpotKey('village', 0);
      await state.recordReviewAnswer(key, kind: 'recall', correct: false);
      final entry = state.reviewSchedule[key];
      expect(entry, isNotNull);
      expect(entry!.stage, 0);
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      final due = '${tomorrow.year.toString().padLeft(4, '0')}-'
          '${tomorrow.month.toString().padLeft(2, '0')}-'
          '${tomorrow.day.toString().padLeft(2, '0')}';
      expect(entry.due, due);
      // A correct recall advances the ladder instead of resetting it.
      await state.recordReviewAnswer(key, kind: 'recall', correct: true);
      expect(state.reviewSchedule[key]!.stage, 1);
    });

    testWidgets('wrong drill tap in the pairs screen adds a mistake',
        (tester) async {
      final state = AppState();
      await tester.pumpWidget(
        MaterialApp(home: ConfusablePairsScreen(state: state)),
      );
      await tester.pumpAndSettle();
      // The first pair (wage board vs labour court) sits under its
      // category; drag the list manually until its row is visible.
      final row = find.text('মজুরি বোর্ড  বনাম  শ্রম আদালত');
      for (var i = 0; i < 12 && row.evaluate().isEmpty; i++) {
        await tester.drag(find.byType(ListView).first,
            const Offset(0, -600));
        await tester.pump();
      }
      expect(row, findsWidgets);
      await tester.tap(row.first);
      await tester.pumpAndSettle();
      // The drill sits below the compare view: drag the detail list
      // manually until the answer button is on screen, then tap it.
      final answer = find.textContaining('B: শ্রম আদালত');
      for (var i = 0;
          i < 8 &&
              (answer.evaluate().isEmpty ||
                  tester.getCenter(answer).dy > 560);
          i++) {
        await tester.drag(find.byType(ListView).first,
            const Offset(0, -400));
        await tester.pump();
      }
      // First question: the wage board recommends, the court judges —
      // tapping B (labour court) is wrong.
      await tester.tap(answer);
      await tester.pumpAndSettle();
      expect(find.text('Wrong. Sent to the Mistake Bank.'), findsOneWidget);
      expect(state.mistakes.length, 1);
      expect(state.mistakes.first.section, 'confusable-pairs');
    });

    testWidgets('palace recall: a forgotten spot is scheduled for review',
        (tester) async {
      final state = AppState();
      await tester.pumpWidget(
        MaterialApp(home: MemoryPalaceScreen(state: state)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('গ্রামের বাড়ি'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Walk & recall'));
      await tester.pumpAndSettle();
      expect(find.text('1/10: উঠান'), findsOneWidget);
      await tester.tap(find.text('Show the answer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Forgot it'));
      await tester.pumpAndSettle();
      expect(
        state.reviewSchedule.containsKey(palaceSpotKey('village', 0)),
        isTrue,
      );
    });
  });
}
