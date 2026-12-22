/// Reference cards (2026-11-27): Number Ladder, Entity Passport,
/// Exam Echo.
///
/// Every ladder rung / passport field / echo count traces to a
/// verified source; nothing is shown without one. A wrong game
/// answer lands in the Mistake Bank via the existing AppState API.
/// Echo shows "not enough past papers yet" against the current
/// 0-question bank and never a count.
///
/// Edition data is loaded once in setUpAll (real async). Each test
/// gets a fresh AppState (no init() needed — the Mistake Bank API is
/// null-safe without prefs) so marks never leak between tests.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/entity_passports.dart';
import 'package:nirjas/data/exam_echo.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/number_ladders.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/entity_passport_card.dart';
import 'package:nirjas/widgets/exam_echo_chip.dart';
import 'package:nirjas/widgets/number_ladder_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

late List<Edition> allEditions;
late List<PastPaperQuestion> bankQuestions;

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    final result = await loadEditions();
    allEditions = result.editions;
    bankQuestions = await loadPastPaperBank();
  });

  group('Number Ladder (data)', () {
    test('exactly one ladder is built: the LDC graduation ladder', () {
      expect(allNumberLadders.length, 1);
      expect(allNumberLadders.first.id, 'ldc-graduation');
    });

    test('LDC rungs: GNI 2684 vs threshold 1306, HAI 77.5 vs 66, '
        'EVI 21.9 vs 32 — all pass', () {
      const ladder = ldcGraduationLadder;
      expect(ladder.rungs.length, 4);
      final gni = ladder.rungs[0];
      expect(gni.currentValue, 2684);
      expect(gni.thresholdValue, 1306);
      expect(gni.passes, isTrue);
      final hai = ladder.rungs[1];
      expect(hai.currentValue, 77.5);
      expect(hai.thresholdValue, 66);
      expect(hai.passes, isTrue);
      final evi = ladder.rungs[2];
      expect(evi.currentValue, 21.9);
      expect(evi.thresholdValue, 32);
      expect(evi.passes, isTrue);
    });

    test('income-only rung does NOT pass: 2684 < 3918', () {
      final rung = ldcGraduationLadder.rungs[3];
      expect(rung.thresholdValue, 3918);
      expect(rung.currentValue, 2684);
      expect(rung.passes, isFalse);
    });

    test('every rung source is complete: name + http URL + as-of', () {
      expect(ldcGraduationLadder.sourcesComplete, isTrue);
      for (final rung in ldcGraduationLadder.rungs) {
        expect(rung.source.isComplete, isTrue,
            reason: 'rung ${rung.id} source incomplete');
        expect(rung.source.url.startsWith('https://'), isTrue);
        expect(rung.source.asOf.trim(), isNotEmpty);
        for (final peer in rung.peers) {
          expect(peer.source.isComplete, isTrue);
        }
      }
    });

    test('history runs 2021 -> 2024 only; 2018 omitted (sources conflict)',
        () {
      for (final rung in ldcGraduationLadder.rungs) {
        expect(rung.history.length, 2);
        expect(rung.history.first.label, '2021 review');
        expect(rung.history.last.label, '2024 review');
      }
      expect(ldcGraduationLadder.rungs[0].history.first.value, 1827);
    });

    test('the ladder anchors to a real story (11 Nov 2026, CA01)', () {
      final edition =
          allEditions.firstWhere((e) => e.date == '2026-11-11');
      expect(
        edition.stories.any((s) => s.id == 'CA01'),
        isTrue,
      );
      expect(ldcGraduationLadder.storyDate, '2026-11-11');
      expect(ldcGraduationLadder.storyId, 'CA01');
    });

    test('stats without a verified threshold get NO ladder, with reasons',
        () {
      expect(noLadderStats.length, 6);
      for (final entry in noLadderStats) {
        expect(entry['stat']!.trim(), isNotEmpty);
        expect(entry['why']!.trim(), isNotEmpty);
      }
      expect(
        noLadderStats.any((e) => e['stat']!.contains('GDP growth')),
        isTrue,
      );
      expect(
        noLadderStats.any((e) => e['stat']!.contains('17,000')),
        isTrue,
      );
    });
  });

  group('Higher-or-lower game', () {
    test('rounds: 4 threshold rounds + 3 peer rounds = 7', () {
      final rounds = buildHigherLowerRounds(ldcGraduationLadder);
      expect(rounds.length, 7);
    });

    test('check() is right: GNI vs threshold is Higher, EVI is Lower',
        () {
      final rounds = buildHigherLowerRounds(ldcGraduationLadder);
      final gniThreshold = rounds.firstWhere((r) => r.rungId == 'gni');
      expect(gniThreshold.correctIsHigher, isTrue);
      expect(gniThreshold.check(true), isTrue);
      expect(gniThreshold.check(false), isFalse);
      final eviThreshold = rounds.firstWhere((r) => r.rungId == 'evi');
      expect(eviThreshold.correctIsHigher, isFalse);
      expect(eviThreshold.check(false), isTrue);
      expect(eviThreshold.check(true), isFalse);
    });

    test('a wrong guess builds a Mistake Bank entry (mcqNo 900+)', () {
      final rounds = buildHigherLowerRounds(ldcGraduationLadder);
      final round = rounds.first;
      final rung = ldcGraduationLadder.rungs.first;
      final mistake = ladderMistakeForRound(
        ladder: ldcGraduationLadder,
        rung: rung,
        round: round,
        guessedHigher: false,
        roundIndex: 0,
      );
      expect(mistake.mcqNo, greaterThanOrEqualTo(900));
      expect(mistake.editionDate, '2026-11-11');
      expect(mistake.section, 'number-ladder');
      expect(mistake.chosen, 'Lower');
      expect(mistake.correct, 'Higher');
      expect(mistake.explanation, contains('UN DESA'));
    });

    testWidgets('wrong answer files the mistake and shows the filing line',
        (tester) async {
      // Tall viewport so the whole sheet (rungs + game) is visible
      // without scrolling.
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = AppState();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NumberLadderSheet(
              state: state,
              ladder: ldcGraduationLadder,
            ),
          ),
        ),
      );
      await tester.pump();
      // First round: GNI vs the $1,306 threshold — "Lower" is wrong.
      expect(find.textContaining('higher or lower than'), findsOneWidget);
      await tester.tap(find.text('Lower'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(state.mistakes.length, 1);
      expect(state.mistakes.first.section, 'number-ladder');
      expect(find.textContaining('Mistake Bank'), findsOneWidget);
    });

    testWidgets('right answer shows Correct! and files nothing',
        (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = AppState();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NumberLadderSheet(
              state: state,
              ladder: ldcGraduationLadder,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Higher'));
      await tester.pump();
      expect(state.mistakes, isEmpty);
      expect(find.text('Correct!'), findsOneWidget);
    });
  });

  group('Entity Passport (data)', () {
    test('28 distinct passports built', () {
      expect(allEntityPassports.length, 28);
      expect(allEntityPassports.map((p) => p.id).toSet(), hasLength(28));
    });

    test('every passport has at least one verified field with a named '
        'source; each also carries a web source', () {
      for (final p in allEntityPassports) {
        expect(
          p.fields.any((f) => f.verified && f.sourceName.trim().isNotEmpty),
          isTrue,
          reason: 'passport ${p.id}',
        );
      }
      expect(allEntityPassports.every((p) => p.hasWebSource), isTrue);
    });

    test('every verified field names its source', () {
      for (final p in allEntityPassports) {
        for (final f in p.fields) {
          if (f.verified) {
            expect(f.sourceName.trim(), isNotEmpty,
                reason: '${p.id} / ${f.labelEn}');
          }
        }
      }
    });

    test('formerly missing fields are backed by institutional sources', () {
      expect(totalUnverifiedPassportFields, 0);
      final byId = {for (final p in allEntityPassports) p.id: p};
      final checks = {
        byId['unfccc']!.membersOrRole: 'unfccc.int',
        byId['icj']!.bangladeshLink: 'api.icj-cij.org',
        byId['bgmea']!.founded: 'www.bgmea.com.bd',
        byId['ugc']!.headquarters: 'upms.ugc.gov.bd',
        byId['nbr']!.headquarters: 'nbr.gov.bd',
        byId['dse']!.headquarters: 'www.dse.com.bd',
      };
      for (final entry in checks.entries) {
        expect(entry.key.verified, isTrue);
        expect(Uri.parse(entry.key.sourceUrl!).host, entry.value);
      }
      expect(byId['bgmea']!.founded.labelEn, contains('reported by BGMEA'));
    });

    test('membership milestones, institutional roles and composition', () {
      final byId = {for (final p in allEntityPassports) p.id: p};
      expect(byId['imf']!.membersOrRole.valueEn, contains('191st'));
      expect(byId['imf']!.membersOrRole.valueEn, contains('2024'));
      expect(byId['who']!.membersOrRole.labelEn, 'Role');
      expect(byId['adb']!.membersOrRole.valueEn, contains('69 members'));
      expect(byId['icj']!.membersOrRole.valueEn, contains('15 judges'));
    });

    test('findPassport matches Bengali and English institution names',
        () {
      expect(findPassport('বিশ্বব্যাংক')?.id, 'world-bank');
      expect(findPassport('World Bank')?.id, 'world-bank');
      expect(findPassport('বিপিএসসি')?.id, 'bpsc');
      expect(findPassport('no such entity'), isNull);
      expect(findPassport(''), isNull);
    });

    test('stamp book: a stamp earned appears, twice stamps once', () {
      final book = PassportStampBook();
      expect(book.count, 0);
      expect(book.stamp('imf'), isTrue);
      expect(book.stamp('imf'), isFalse);
      expect(book.count, 1);
      expect(book.isStamped('imf'), isTrue);
      expect(book.isStamped('wto'), isFalse);
      expect(
        book.stampedPassports().map((p) => p.id).toList(),
        ['imf'],
      );
    });
  });

  group('Entity Passport (widget)', () {
    testWidgets('unverified field shows the marker, never a guessed year',
        (tester) async {
      final book = PassportStampBook();
      // Keep the unknown-field UI under test independently of live data.
      final known = allEntityPassports.first;
      final incomplete = EntityPassport(
        id: 'fixture', nameEn: 'Example', nameBn: 'উদাহরণ',
        kind: 'organisation', checkedOn: '2026-12-22',
        founded: const PassportField(labelEn: 'Founded', labelBn: 'প্রতিষ্ঠা'),
        headquarters: known.fields.first, membersOrRole: known.fields.first,
        bangladeshLink: known.fields.first,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: EntityPassportCard(
                passport: incomplete,
                book: book,
                lang: 'en',
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Not verified'), findsOneWidget);
      expect(find.textContaining('1977'), findsNothing);
      expect(find.textContaining('1983'), findsNothing);
    });

    testWidgets('collecting a stamp marks the card and fills the book',
        (tester) async {
      final book = PassportStampBook();
      final wto = allEntityPassports.firstWhere((p) => p.id == 'wto');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  EntityPassportCard(
                    passport: wto,
                    book: book,
                    lang: 'en',
                  ),
                  StampBookView(book: book, lang: 'en'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining('No stamps yet'), findsOneWidget);
      await tester.tap(find.text('Collect stamp'));
      await tester.pump();
      expect(book.count, 1);
      expect(find.text('Stamped'), findsWidgets);
      // The book view is a separate subtree: re-pump it to see the
      // stamped card listed in the revision list.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: StampBookView(book: book, lang: 'en'),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining('No stamps yet'), findsNothing);
      expect(find.textContaining('World Trade Organization'), findsOneWidget);
    });
  });

  group('Exam Echo', () {
    test('the bank today holds 0 questions (structure only)', () {
      expect(bankQuestions, isEmpty);
      final summary = summarizePastPaperBank(bankQuestions);
      expect(summary.totalQuestions, 0);
      expect(summary.verifiedQuestions, 0);
      expect(summary.distinctPapers, 0);
      expect(summary.hasEnoughData, isFalse);
    });

    test('against the empty bank every topic says not enough — no count',
        () {
      for (final result in computeAllEchoes(bankQuestions)) {
        expect(result.hasEnoughData, isFalse);
        expect(result.bankTooThin, isTrue);
        expect(result.appearances, 0);
      }
      expect(computeAllEchoes(bankQuestions).length,
          examEchoTopics.length);
    });

    test('a question without a source URL is never counted', () {
      final questions = [
        ..._fakeBankQuestions(),
        const PastPaperQuestion(
          id: 'x-1',
          exam: 'BCS',
          year: 2024,
          subject: 'bangladesh-affairs',
          questionBn: 'সূত্রহীন প্রশ্ন',
          options: ['ক', 'খ'],
          correctIndex: 0,
        ),
      ];
      final summary = summarizePastPaperBank(questions);
      expect(summary.totalQuestions, 13);
      expect(summary.verifiedQuestions, 12);
      final result = computeEcho(
        examEchoTopics.firstWhere((t) => t.id == 'garment-economy'),
        questions,
      );
      expect(result.appearances, 6);
    });

    test('counting works on a fabricated bank: 6 of the last 10 papers',
        () {
      final questions = _fakeBankQuestions();
      final result = computeEcho(
        examEchoTopics.firstWhere((t) => t.id == 'garment-economy'),
        questions,
      );
      expect(result.hasEnoughData, isTrue);
      expect(result.verifiedQuestions, 12);
      expect(result.papersChecked, 10);
      expect(result.appearances, 6);
      expect(result.countLineEn(), 'Appeared in 6 of the last 10 papers');
    });

    test('a thin bank (9 verified) still shows no count', () {
      final thin = _fakeBankQuestions().take(9).toList();
      final result = computeEcho(
        examEchoTopics.firstWhere((t) => t.id == 'garment-economy'),
        thin,
      );
      expect(result.hasEnoughData, isFalse);
      expect(result.bankTooThin, isTrue);
    });

    testWidgets('chip shows "not enough past papers yet" on the empty bank',
        (tester) async {
      final result = computeEcho(examEchoTopics.first, bankQuestions);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExamEchoChip(result: result, lang: 'en'),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Not enough past papers yet'), findsOneWidget);
      expect(find.textContaining('Appeared in'), findsNothing);
    });

    testWidgets('chip shows the count once the bank is big enough',
        (tester) async {
      final result = computeEcho(
        examEchoTopics.firstWhere((t) => t.id == 'garment-economy'),
        _fakeBankQuestions(),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExamEchoChip(result: result, lang: 'en'),
          ),
        ),
      );
      await tester.pump();
      expect(
        find.text('Appeared in 6 of the last 10 papers'),
        findsOneWidget,
      );
      expect(find.text('Not enough past papers yet'), findsNothing);
    });

    testWidgets('panel footer says 0 questions checked on the empty bank',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ExamEchoPanel(
                results: computeAllEchoes(bankQuestions),
                summary: summarizePastPaperBank(bankQuestions),
                lang: 'en',
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('0 questions checked'), findsOneWidget);
      expect(find.text('Not enough past papers yet'),
          findsNWidgets(examEchoTopics.length));
    });
  });
}

/// 12 verified fake questions across 10 distinct (exam, year)
/// papers: 6 on 'bangladesh-affairs', 6 on 'english'. In-memory
/// only — never written into the bank.
List<PastPaperQuestion> _fakeBankQuestions() {
  final out = <PastPaperQuestion>[];
  for (var i = 0; i < 10; i++) {
    out.add(PastPaperQuestion(
      id: 'fake-$i',
      exam: 'BCS',
      year: 2015 + i,
      subject: i < 4 ? 'bangladesh-affairs' : 'english',
      questionBn: 'নকল প্রশ্ন $i',
      options: const ['ক', 'খ', 'গ', 'ঘ'],
      correctIndex: 0,
      sourceUrl: 'https://example.test/papers/bcs-${2015 + i}',
    ));
  }
  // Two more on the same 2024 paper: 12 questions, still 10 papers.
  out.add(const PastPaperQuestion(
    id: 'fake-10',
    exam: 'BCS',
    year: 2024,
    subject: 'bangladesh-affairs',
    questionBn: 'নকল প্রশ্ন ১০',
    options: ['ক', 'খ', 'গ', 'ঘ'],
    correctIndex: 1,
    sourceUrl: 'https://example.test/papers/bcs-2024',
  ));
  out.add(const PastPaperQuestion(
    id: 'fake-11',
    exam: 'BCS',
    year: 2024,
    subject: 'bangladesh-affairs',
    questionBn: 'নকল প্রশ্ন ১১',
    options: ['ক', 'খ', 'গ', 'ঘ'],
    correctIndex: 2,
    sourceUrl: 'https://example.test/papers/bcs-2024',
  ));
  return out;
}
