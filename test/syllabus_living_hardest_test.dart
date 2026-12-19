/// Features 7–9 tests (2026-11-27): marks-weighted syllabus map,
/// Living Facts, and Hardest-for-YOU-this-week.
///
/// * Feature 7: weights come from assets/syllabus-weights.json (never
///   hardcoded); coverage math is hand-computed against the 50th
///   table; no 51st general table is invented; the runtime mapper is
///   audited against all 367 bundled stories (0 carry a
///   syllabusTopic field); uncovered subjects are "not yet
///   verified/tested", never 0% mastery.
/// * Feature 8: a superseded fact shows the Updated badge with
///   old → new + new source + date; the card re-enters revision as
///   due; nothing shows "Updated" without a real newer value; a
///   non-volatile fact never gets a badge.
/// * Feature 9: the board shows ONLY the reader's own misses from
///   their own Mistake Bank — counts match their answer history,
///   nothing claims other users' results, and an empty history shows
///   an honest empty state, never invented percentages.
///
/// loadEditions() runs in setUpAll, never in a test body.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/hardest_week_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/living_facts_badge.dart';
import 'package:shared_preferences/shared_preferences.dart';

late List<Edition> bundledEditions;
late List<SyllabusWeights> bundledTables;
late List<FactLedgerEntry> bundledLedger;

Future<void> _loadJsonFixtures() async {
  final weightsRaw =
      await rootBundle.loadString('assets/syllabus-weights.json');
  final weightsJson = jsonDecode(weightsRaw) as Map<String, dynamic>;
  bundledTables = (weightsJson['tables'] as List)
      .map((t) => SyllabusWeights.fromJson(
          t is Map<String, dynamic> ? t : Map<String, dynamic>.from(t)))
      .toList();
  final ledgerRaw = await rootBundle.loadString('assets/fact-ledger.json');
  final ledgerJson = jsonDecode(ledgerRaw) as Map<String, dynamic>;
  bundledLedger = (ledgerJson['entries'] as List)
      .map((e) => FactLedgerEntry.fromJson(
          e is Map<String, dynamic> ? e : Map<String, dynamic>.from(e)))
      .toList();
}

SyllabusWeights _table(String needle) =>
    bundledTables.firstWhere((t) => t.cycle.contains(needle));

/// The 50th-table subject ids, from the file (never hardcoded here
/// either — the test reads the same file the app reads).
Set<String> get _fiftyIds =>
    _table('50th').subjects.map((s) => s.id).toSet();

Edition _syntheticEdition() {
  Story story(String id, String category) => Story(
        id: id,
        headline: 'Story $id',
        category: category,
        summary: 'Summary $id.',
        sources: const [],
      );
  Mcq mcq(int no, String section) => Mcq(
        no: no,
        section: section,
        question: 'Question $no ($section)?',
        options: const {'A': 'a', 'B': 'b'},
        correct: 'A',
      );
  return Edition(
    date: '2026-11-27',
    stories: [
      story('S1', 'Bangladesh'),
      story('S2', 'Bangladesh'),
      story('S3', 'World'),
    ],
    words: const [],
    revisionWords: const [],
    phrases: const [],
    mcqs: [
      mcq(1, 'Current Affairs'),
      mcq(2, 'Current Affairs'),
      mcq(3, 'Vocabulary'),
    ],
    sources: const [],
    counts: const {},
  );
}

/// A fresh state wired for the hand-computed coverage case:
/// S1 read; quiz answered 2 Current Affairs (1 right, 1 wrong) and
/// 1 Vocabulary (right).
AppState _coverageState() {
  final state = AppState();
  state.syllabusTables = [_table('50th')];
  state.editions = [_syntheticEdition()];
  state.readStories.add('2026-11-27:S1');
  state.quizHistory.add(const QuizResult(
    editionDate: '2026-11-27',
    mode: 'edition',
    score: 2,
    total: 3,
    timestamp: '2026-11-27T10:00:00',
    topicResults: const ['current-affairs:1', 'current-affairs:0', 'english:1'],
  ));
  return state;
}

Mistake _miss({
  required String question,
  required String at,
  int mcqNo = 1,
  String section = 'Current Affairs',
}) =>
    Mistake(
      editionDate: '2026-11-26',
      mcqNo: mcqNo,
      question: question,
      chosen: 'wrong answer',
      correct: 'right answer',
      explanation: 'Because the source says so.',
      section: section,
      at: at,
    );

void main() {
  setUpAll(() async {
    final result = await loadEditions();
    bundledEditions = result.editions;
    await _loadJsonFixtures();
  });

  group('Feature 7 — weights come from the file', () {
    test('50th table totals 200 with the file\'s own subject marks', () {
      final t = _table('50th');
      expect(t.totalMarks, 200);
      expect(t.vivaMarks, 100);
      final marks = {for (final s in t.subjects) s.id: s.marks};
      expect(marks, {
        'bangla': 30,
        'english': 30,
        'bangladesh-affairs': 25,
        'international-affairs': 25,
        'geography': 10,
        'science': 15,
        'ict': 15,
        'math': 20,
        'mental-ability': 15,
        'ethics': 15,
      });
    });

    test('no 51st general table is invented', () {
      // Exactly two tables exist: the 50th general and the 51st
      // SPECIAL (medical/dental). The 51st table has NO general
      // subjects (no geography, science, ICT or ethics) and its
      // medical/dental subject alone is worth 100 marks.
      expect(bundledTables.length, 2);
      final special = _table('51st');
      expect(special.track, 'special-medical-dental');
      expect(special.totalMarks, 200);
      expect(special.vivaMarks, 100);
      final ids = special.subjects.map((s) => s.id).toSet();
      expect(ids.contains('medical-dental'), isTrue);
      expect(ids.contains('geography'), isFalse);
      expect(ids.contains('science'), isFalse);
      expect(ids.contains('ict'), isFalse);
      expect(ids.contains('ethics'), isFalse);
      expect(
        special.subjects
            .firstWhere((s) => s.id == 'medical-dental')
            .marks,
        100,
      );
    });

    test('AppState loads the same tables from the file', () async {
      SharedPreferences.setMockInitialValues({});
      final state = AppState();
      await state.init();
      await state.loadSyllabusWeights();
      expect(state.syllabusTables.length, 2);
      expect(state.activeSyllabusWeights?.cycle, contains('50th'));
      expect(state.activeSyllabusWeights?.totalMarks, 200);
    });

    test('track behaviour: 51st special uses its own table, bank '
        'falls back to the 50th with an explicit note', () async {
      SharedPreferences.setMockInitialValues({});
      final state = AppState();
      await state.init();
      await state.loadSyllabusWeights();

      await state.setExamTrack('bcs-51st-special');
      expect(state.activeSyllabusWeights?.cycle, contains('51st'));
      expect(state.activeSyllabusWeights?.track, 'special-medical-dental');
      expect(state.weightsFallbackNote, isNull);

      await state.setExamTrack('bank');
      expect(state.activeSyllabusWeights?.cycle, contains('50th'));
      expect(state.weightsFallbackNote, isNotNull);
      expect(state.weightsFallbackNote, contains('ব্যাংক'));
    });
  });

  group('Feature 7 — runtime mapping audit (real editions)', () {
    test('no bundled story carries a syllabusTopic field', () {
      var withTopic = 0;
      var total = 0;
      for (final edition in bundledEditions) {
        for (final story in edition.stories) {
          total++;
          if (story.syllabusTopic != null &&
              story.syllabusTopic!.trim().isNotEmpty) {
            withTopic++;
          }
        }
      }
      expect(total, 367);
      expect(withTopic, 0,
          reason: 'the runtime mapper is the coverage; '
              'edition data was not rewritten');
    });

    test('the runtime mapper maps every story, none unmapped', () {
      final counts = <String, int>{};
      var unmapped = 0;
      for (final edition in bundledEditions) {
        for (final story in edition.stories) {
          final subject =
              AppState.syllabusSubjectForStory(story, _fiftyIds);
          if (subject == null) {
            unmapped++;
          } else {
            counts[subject] = (counts[subject] ?? 0) + 1;
          }
        }
      }
      expect(unmapped, 0);
      expect(counts['bangladesh-affairs'], 285);
      expect(counts['geography'], 13);
      expect(counts['international-affairs'], 47);
      expect(counts['science'], 20);
      expect(counts['ict'], 2);
      // Bangla, English, Math, Mental Ability and Ethics have no
      // news stories — they honestly map to nothing here.
      expect(counts.containsKey('bangla'), isFalse);
      expect(counts.containsKey('english'), isFalse);
      expect(counts.containsKey('math'), isFalse);
    });

    test('every MCQ maps to a syllabus subject', () {
      var total = 0;
      var english = 0;
      var affairs = 0;
      for (final edition in bundledEditions) {
        for (final mcq in edition.mcqs) {
          total++;
          final subjects =
              AppState.syllabusSubjectsForMcqSection(mcq.section);
          expect(subjects, isNotEmpty);
          if (subjects.contains('english')) english++;
          if (subjects.contains('bangladesh-affairs')) affairs++;
        }
      }
      expect(total, 650);
      expect(english, 312);
      expect(affairs, 338);
    });
  });

  group('Feature 7 — marks-weighted coverage math (hand-computed)', () {
    test('a 30-mark subject counts double a 15-mark one, and only '
        'studied items count', () {
      // Linked: BD = 2 stories + 2 CA MCQs = 4; studied = 1 read +
      // 2 attempted = 3 → 0.75 → 25 × 0.75 = 18.75 marks.
      // Intl = 1 story + 2 CA MCQs = 3; studied = 0 + 2 = 2 → 2/3
      // → 25 × 2/3 = 16.67 marks.
      // English = 0 stories + 1 vocab MCQ = 1; studied = 1 → 1.0
      // → 30 marks. All other subjects: nothing linked.
      // Overall = (18.75 + 16.666… + 30) / 200 = 32.71%.
      final state = _coverageState();
      final result = state.marksWeightedCoverage();
      final rows = {for (final r in result.rows) r.subjectId: r};

      expect(rows['bangladesh-affairs']!.storiesLinked, 2);
      expect(rows['bangladesh-affairs']!.storiesRead, 1);
      expect(rows['bangladesh-affairs']!.quizLinked, 2);
      expect(rows['bangladesh-affairs']!.quizAttempted, 2);
      expect(rows['bangladesh-affairs']!.coverage, closeTo(0.75, 0.001));
      expect(rows['bangladesh-affairs']!.marksCovered,
          closeTo(18.75, 0.001));

      expect(rows['international-affairs']!.coverage,
          closeTo(2 / 3, 0.001));
      expect(rows['international-affairs']!.marksCovered,
          closeTo(25 * 2 / 3, 0.001));

      expect(rows['english']!.coverage, 1.0);
      expect(rows['english']!.marksCovered, 30);

      // Unlinked subjects are "not yet verified/tested": coverage
      // null, never 0% mastery.
      expect(rows['bangla']!.coverage, isNull);
      expect(rows['bangla']!.linked, 0);
      expect(rows['bangla']!.marksCovered, 0);
      expect(rows['math']!.coverage, isNull);
      expect(rows['ethics']!.coverage, isNull);

      expect(result.totalMarks, 200);
      expect(result.marksCovered, closeTo(18.75 + 25 * 2 / 3 + 30, 0.001));
      expect(result.percent, closeTo(32.708, 0.01));
    });

    test('merely existing stories count for nothing', () {
      final state = _coverageState();
      // Unread everything, answer nothing.
      state.readStories.clear();
      state.quizHistory.clear();
      final result = state.marksWeightedCoverage();
      expect(result.marksCovered, 0);
      expect(result.percent, 0);
      final rows = {for (final r in result.rows) r.subjectId: r};
      expect(rows['bangladesh-affairs']!.coverage, 0);
      expect(rows['bangladesh-affairs']!.studied, 0);
    });

    test('quiz retakes cannot count one question twice', () {
      final state = _coverageState();
      // Answer the same 3 questions 10 more times.
      for (var i = 0; i < 10; i++) {
        state.quizHistory.add(const QuizResult(
          editionDate: '2026-11-27',
          mode: 'edition',
          score: 3,
          total: 3,
          timestamp: '2026-11-27T11:00:00',
          topicResults: const [
            'current-affairs:1',
            'current-affairs:1',
            'english:1',
          ],
        ));
      }
      final rows = {
        for (final r in state.marksWeightedCoverage().rows) r.subjectId: r,
      };
      expect(rows['bangladesh-affairs']!.studied, lessThanOrEqualTo(4));
      expect(rows['bangladesh-affairs']!.coverage, lessThanOrEqualTo(1.0));
      expect(rows['english']!.coverage, 1.0);
    });
  });

  group('Feature 8 — Living Facts ledger model', () {
    test('the garment wage has a real superseded pair in the ledger', () {
      expect(bundledLedger.length, 3);
      final old = bundledLedger
          .firstWhere((e) => e.id == 'garment-min-wage-v1');
      final replacement = bundledLedger
          .firstWhere((e) => e.id == 'garment-min-wage-v2');
      expect(old.version, 1);
      expect(old.superseded, isTrue);
      expect(old.replacedBy, 'garment-min-wage-v2');
      expect(old.hasReplacement, isTrue);
      expect(old.claimEn, contains('12,500'));
      expect(replacement.version, 2);
      expect(replacement.superseded, isFalse);
      expect(replacement.hasReplacement, isFalse);
      expect(replacement.claimEn, contains('17,000'));
      expect(replacement.asOf, '2026-11-25');
      expect(replacement.sourceUrl, contains('tbsnews.net'));
    });

    test('the constitution entry is un-superseded and never badged', () {
      final entry = bundledLedger
          .firstWhere((e) => e.id == 'const-amendments-count');
      expect(entry.version, 1);
      expect(entry.superseded, isFalse);
      expect(entry.hasReplacement, isFalse);
      expect(findLivingFactsReplacement(bundledLedger, entry), isNull);
    });

    test('no replacement exists when replaced_by points nowhere', () {
      const entry = FactLedgerEntry(
        id: 'ghost',
        topic: 'bangladesh-affairs/ghost',
        claimBn: 'পুরনো মান।',
        asOf: '2026-11-01',
        sourceUrl: 'https://example.com',
        volatile: true,
        superseded: true,
        replacedBy: 'no-such-entry',
      );
      expect(entry.hasReplacement, isTrue);
      expect(findLivingFactsReplacement(bundledLedger, entry), isNull);
    });

    test('a non-volatile fact never gets a replacement, even when '
        'flagged superseded', () {
      const entry = FactLedgerEntry(
        id: 'static-fact',
        topic: 'bangladesh-affairs/static',
        claimBn: 'একটি স্থির তথ্য।',
        asOf: '2026-11-01',
        sourceUrl: 'https://example.com',
        volatile: false,
        superseded: true,
        replacedBy: 'garment-min-wage-v2',
      );
      expect(entry.hasReplacement, isFalse);
      expect(findLivingFactsReplacement(bundledLedger, entry), isNull);
      expect(
        supersededEntriesForFact('স্থির তথ্য 17,000', [entry]),
        isEmpty,
      );
    });

    test('Bengali digits match the old value token', () {
      expect(normalizeFactDigits('১২,৫০০ টাকা'), contains('12500'));
      final hits = supersededEntriesForFact(
        'আগের মজুরি ১২,৫০০ টাকা',
        bundledLedger,
      );
      expect(hits.map((e) => e.id), ['garment-min-wage-v1']);
      // A fact showing the NEW value does not match the OLD entry.
      expect(
        supersededEntriesForFact('নতুন মজুরি ১৭,০০০ টাকা', bundledLedger),
        isEmpty,
      );
      // The constitution text matches nothing superseded.
      expect(
        supersededEntriesForFact(
            'সংবিধানে ১৭টি সংশোধনী হয়েছে।', bundledLedger),
        isEmpty,
      );
    });
  });

  group('Feature 8 — badge widget + re-queue', () {
    testWidgets('superseded fact shows the badge with old → new, '
        'new source and date', (tester) async {
      final old = bundledLedger
          .firstWhere((e) => e.id == 'garment-min-wage-v1');
      final replacement = bundledLedger
          .firstWhere((e) => e.id == 'garment-min-wage-v2');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LivingFactsBadge(
              oldEntry: old,
              newEntry: replacement,
              lang: 'en',
            ),
          ),
        ),
      );
      expect(find.text('Updated'), findsOneWidget);
      expect(find.textContaining('Tk 12,500'), findsOneWidget);
      expect(find.textContaining('Tk 17,000'), findsOneWidget);
      expect(find.textContaining('The Business Standard'), findsOneWidget);
      // The badge's as-of date is formatted, never raw ISO
      // (phase4 date fix, 2026-11-27); this badge is pumped in English.
      expect(find.textContaining('25 November 2026'), findsOneWidget);
    });

    testWidgets('badge in Bengali mode uses Bengali copy', (tester) async {
      final old = bundledLedger
          .firstWhere((e) => e.id == 'garment-min-wage-v1');
      final replacement = bundledLedger
          .firstWhere((e) => e.id == 'garment-min-wage-v2');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LivingFactsBadge(
              oldEntry: old,
              newEntry: replacement,
              lang: 'bn',
            ),
          ),
        ),
      );
      expect(find.text('হালনাগাদ হয়েছে'), findsOneWidget);
      expect(find.text('Updated'), findsNothing);
    });

    test('a superseded fact re-enters the revision queue as due',
        () async {
      SharedPreferences.setMockInitialValues({});
      final state = AppState();
      await state.init();
      await state.loadFactLedger();
      expect(state.factLedger.length, 3);
      final queue = state.dueReviewQueue();
      final facts = queue.where((q) => q.kind == 'fact').toList();
      expect(facts.map((q) => q.key), contains('fact:garment-min-wage-v1'));
      final today =
          DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
      final due = DateTime.parse(facts
          .firstWhere((q) => q.key == 'fact:garment-min-wage-v1')
          .due);
      expect(due, today);
      // The current constitution entry is NOT re-queued.
      expect(facts.map((q) => q.key),
          isNot(contains('fact:const-amendments-count')));
    });

    test('re-queue is idempotent and survives a second load', () async {
      SharedPreferences.setMockInitialValues({});
      final state = AppState();
      await state.init();
      await state.loadFactLedger();
      await state.loadFactLedger();
      final facts = state
          .dueReviewQueue()
          .where((q) => q.kind == 'fact')
          .toList();
      expect(
        facts.where((q) => q.key == 'fact:garment-min-wage-v1').length,
        1,
      );
    });
  });

  group('Feature 9 — Hardest for YOU this week (own answers only)', () {
    test('board shows only this week\'s misses, most-missed first, '
        'with counts matching history', () {
      final state = AppState();
      final now = DateTime(2026, 11, 27, 12);
      const q1 = 'What is the garment minimum wage?';
      const q2 = 'Which river flows through Dhaka?';
      const q3 = 'Old question from last month?';
      state.mistakes.addAll([
        _miss(question: q1, at: '2026-11-26T09:00:00'),
        _miss(question: q1, at: '2026-11-25T09:00:00'),
        _miss(question: q1, at: '2026-11-24T09:00:00'),
        // One older miss of the same question: total 4, this week 3.
        _miss(question: q1, at: '2026-11-01T09:00:00'),
        _miss(question: q2, at: '2026-11-26T10:00:00'),
        // Older than 7 days: excluded from the week board.
        _miss(question: q3, at: '2026-11-10T09:00:00'),
        _miss(question: q3, at: '2026-11-11T09:00:00'),
        // No timestamp (pre-feature mistake): excluded, never
        // presented as this week's miss.
        const Mistake(
          editionDate: '2026-11-26',
          mcqNo: 9,
          question: 'Legacy question with no timestamp?',
          chosen: 'a',
          correct: 'b',
          section: 'Current Affairs',
        ),
      ]);
      final board = state.hardestThisWeek(now: now);
      expect(board.length, 2);
      expect(board[0].question, q1);
      expect(board[0].missCount, 3);
      expect(board[0].totalMissCount, 4);
      expect(board[1].question, q2);
      expect(board[1].missCount, 1);
      expect(board.map((e) => e.question), isNot(contains(q3)));
    });

    test('missed-before counts the reader\'s own past misses', () {
      final state = AppState();
      state.mistakes.addAll([
        _miss(question: 'Q?', at: '2026-11-26T09:00:00', mcqNo: 5),
        _miss(question: 'Q?', at: '2026-11-25T09:00:00', mcqNo: 5),
        _miss(question: 'Other?', at: '2026-11-26T09:00:00', mcqNo: 7),
      ]);
      expect(
        state.missedBeforeCount(
          editionDate: '2026-11-26',
          mcqNo: 5,
          question: 'Q?',
        ),
        2,
      );
      expect(
        state.missedBeforeCount(
          editionDate: '2026-11-26',
          mcqNo: 7,
          question: 'Other?',
        ),
        1,
      );
      // A different edition's same MCQ number is a different miss.
      expect(
        state.missedBeforeCount(
          editionDate: '2026-11-25',
          mcqNo: 5,
          question: 'Q?',
        ),
        0,
      );
      // Practice questions (mcqNo 0) match by question text.
      expect(
        state.missedBeforeCount(
          editionDate: '2026-11-26',
          mcqNo: 0,
          question: 'Q?',
        ),
        2,
      );
    });

    test('empty history gives an empty board, never percentages', () {
      final state = AppState();
      expect(state.hardestThisWeek(now: DateTime(2026, 11, 27)), isEmpty);
      expect(state.missedBeforeCount(
        editionDate: '2026-11-26',
        mcqNo: 1,
        question: 'Anything?',
      ), 0);
    });

    testWidgets('empty board shows an honest empty state and no '
        'other-users claim', (tester) async {
      final state = AppState();
      await tester.pumpWidget(
        MaterialApp(home: HardestWeekScreen(state: state)),
      );
      expect(find.text('Hardest for you this week'), findsOneWidget);
      expect(find.textContaining('Nothing missed this week yet'),
          findsOneWidget);
      expect(find.textContaining('No other users'), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
      expect(find.textContaining('users who'), findsNothing);
    });

    testWidgets('board lists the reader\'s own misses with counts',
        (tester) async {
      final state = AppState();
      // Dates relative to today, so this test stays in the 7-day
      // window whenever it runs.
      final yesterday =
          DateTime.now().subtract(const Duration(days: 1)).toIso8601String();
      final twoDaysAgo =
          DateTime.now().subtract(const Duration(days: 2)).toIso8601String();
      state.mistakes.addAll([
        _miss(
            question: 'What is the garment minimum wage?',
            at: yesterday),
        _miss(
            question: 'What is the garment minimum wage?',
            at: twoDaysAgo),
      ]);
      await tester.pumpWidget(
        MaterialApp(home: HardestWeekScreen(state: state)),
      );
      await tester.pump();
      expect(find.textContaining('What is the garment minimum wage?'),
          findsOneWidget);
      expect(find.textContaining('2 times'), findsOneWidget);
      expect(find.textContaining('right answer'), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
    });
  });
}
