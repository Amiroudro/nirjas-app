/// P2.1 real-device stabilization regressions (2026-12-18).
///
/// Covers defects found from Rudro's v1.6.0 phone screenshots and
/// the functional audit: orphaned due fact, mission/revision due
/// definition drift, review-queue double counting, nested editor
/// staging leaks, edit-before-load race, persistence ordering,
/// hostile profile values, and the clipped Remember style title.
library;

import 'dart:async';
import 'dart:math';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/concept_chains.dart';
import 'package:nirjas/data/exam_patterns.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/quiz_option_validity.dart';
import 'package:nirjas/data/story_layout.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/revision_deck_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/ui_engine/ui_engine.dart';
import 'package:nirjas/widgets/remember_style_editor.dart';
import 'package:shared_preferences/shared_preferences.dart';

Edition _edition(List<String> words) => Edition(
      date: '2026-12-18',
      stories: const [],
      words: [for (final w in words) VocabWord(headword: w)],
      revisionWords: const [],
      phrases: const [],
      mcqs: const [],
      sources: const [],
      counts: const {},
    );

class _DelayedStore extends MemoryDesignProfileStore {
  final Completer<void> gate = Completer<void>();
  int loadCalls = 0;

  @override
  Future<({Map<String, String> profiles, String? activeId})> loadAll() async {
    loadCalls++;
    await gate.future;
    return super.loadAll();
  }
}

class _SlowSaveStore extends MemoryDesignProfileStore {
  final Completer<void> saveGate = Completer<void>();
  bool saveStarted = false;

  @override
  Future<void> saveProfile(String id, String json) async {
    saveStarted = true;
    await saveGate.future;
    await super.saveProfile(id, json);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // Real Bengali metrics: without them the test font renders
    // every Bengali glyph as a wide box and titles always clip.
    for (final (family, asset) in [
      ('AnekBangla', 'assets/fonts/AnekBangla-SemiBold.ttf'),
      ('AnekBangla', 'assets/fonts/AnekBangla-ExtraBold.ttf'),
      ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Regular.ttf'),
      ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Bold.ttf'),
    ]) {
      final data = await rootBundle.load(asset);
      await (FontLoader(family)..addFont(Future.value(data))).load();
    }
  });

  group('review queue definitions', () {
    test('future-scheduled SRS word is upcoming only, never due', () {
      final state = AppState()
        ..editions = [
          _edition(['alpha'])
        ];
      state.wordDueDates['2026-12-18:alpha'] = '2026-12-17';
      state.reviewSchedule['2026-12-18:alpha'] =
          const ReviewScheduleEntry(due: '2026-12-25', stage: 1, kind: 'word');
      final now = DateTime(2026, 12, 18);
      expect(state.dueReviewQueue(now: now), isEmpty);
      expect(
        state.upcomingReviewQueue(now: now).map((i) => i.key),
        ['2026-12-18:alpha'],
      );
    });

    test('scheduled mistake due again is in due queue; future in next', () {
      final state = AppState();
      const mistake = Mistake(
        editionDate: '2026-12-18',
        mcqNo: 1,
        question: 'Q?',
        chosen: 'a',
        correct: 'b',
        section: 'Current Affairs',
      );
      state.mistakes.add(mistake);
      final key = state.mistakeKey(mistake);
      state.reviewSchedule[key] = const ReviewScheduleEntry(
          due: '2026-12-18', stage: 0, kind: 'mistake');
      expect(
        state.dueReviewQueue(now: DateTime(2026, 12, 18)).single.kind,
        'mistake',
      );
      state.reviewSchedule[key] = const ReviewScheduleEntry(
          due: '2026-12-20', stage: 0, kind: 'mistake');
      expect(state.dueReviewQueue(now: DateTime(2026, 12, 18)), isEmpty);
      expect(
        state.upcomingReviewQueue(now: DateTime(2026, 12, 18)).single.kind,
        'mistake',
      );
    });

    testWidgets('fact-only due queue is visible and clearable in Revision',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = AppState();
      await state.init();
      await state.loadFactLedger();
      expect(state.dueRevisionWords(), isEmpty);
      expect(
          state.dueReviewQueue().where((i) => i.kind == 'fact'), hasLength(1));

      await tester.pumpWidget(
        MaterialApp(home: RevisionDeckScreen(state: state)),
      );
      await tester.pump();
      expect(find.textContaining('Due 1'), findsOneWidget);
      expect(find.text('This fact changed'), findsOneWidget);
      expect(find.textContaining('Tk 12,500'), findsOneWidget);
      expect(find.textContaining('Tk 17,000'), findsOneWidget);
      expect(find.textContaining('No words due'), findsNothing);

      await tester.tap(find.text('Got it'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(state.dueReviewQueue(), isEmpty);
      expect(find.textContaining('No words due'), findsOneWidget);
    });
  });

  group('profile staging + loading', () {
    test('nested staging: inner cancel keeps outer, outer cancel restores',
        () async {
      SharedPreferences.setMockInitialValues({});
      final store = MemoryDesignProfileStore();
      final c = UiProfileController(profileStore: store);
      await c.ensureLoaded();

      c.beginStaging(); // layout editor
      c.setVisible('home', 'home.ticker', false);
      c.beginStaging(); // style editor inside it
      c.setVisible('home', 'home.hero', false);
      c.cancelStaging(); // style cancel
      expect(c.screen('home')!.root.findById('home.ticker')!.visible, isFalse);
      expect(c.screen('home')!.root.findById('home.hero')!.visible, isTrue);
      expect(c.isStaging, isTrue);
      c.cancelStaging(); // layout cancel
      expect(c.isDefault, isTrue);
      expect(c.screen('home')!.root.findById('home.ticker')!.visible, isTrue);
      expect(store.profiles, isEmpty);
    });

    test('nested staging: inner apply does not persist before outer apply',
        () async {
      SharedPreferences.setMockInitialValues({});
      final store = MemoryDesignProfileStore();
      final c = UiProfileController(profileStore: store);
      await c.ensureLoaded();
      c.beginStaging();
      c.setVisible('home', 'home.ticker', false);
      c.beginStaging();
      c.setVisible('home', 'home.hero', false);
      c.applyStaging();
      await Future<void>.delayed(Duration.zero);
      expect(store.profiles, isEmpty);
      c.cancelStaging();
      expect(c.isDefault, isTrue);
      expect(store.profiles, isEmpty);
    });

    test('ensureLoaded shares one in-flight load', () async {
      SharedPreferences.setMockInitialValues({});
      final store = _DelayedStore();
      final c = UiProfileController(profileStore: store);
      final first = c.ensureLoaded();
      final second = c.ensureLoaded();
      expect(identical(first, second), isTrue);
      expect(c.loaded, isFalse);
      store.gate.complete();
      await first;
      expect(c.loaded, isTrue);
      expect(store.loadCalls, 1);
    });

    test('delete cannot be undone by an earlier slow save', () async {
      SharedPreferences.setMockInitialValues({});
      final store = _SlowSaveStore();
      final c = UiProfileController(profileStore: store);
      await c.ensureLoaded();
      final created = c.createProfile(name: 'Slow', activate: true);
      await Future<void>.delayed(Duration.zero);
      expect(store.saveStarted, isTrue);
      final deleted = c.deleteProfile(created.profileId);
      store.saveGate.complete();
      expect(await deleted, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(store.profiles.containsKey(created.profileId), isFalse);
      final restarted = UiProfileController(profileStore: store);
      await restarted.ensureLoaded();
      expect(restarted.profileById(created.profileId), isNull);
    });
  });

  group('hostile profile values', () {
    test('reserved ids and invalid versions cannot overwrite store files', () {
      final doc = defaultUiProfile().toJson()
        ..['profile_id'] = 'index'
        ..['format_version'] = '99';
      final parsed = parseUiProfile(doc);
      expect(parsed.profile, isNull);

      final reserved = defaultUiProfile().toJson()
        ..['profile_id'] = 'active_profile';
      expect(parseUiProfile(reserved).profile!.profileId, 'imported');

      final negative = defaultUiProfile().toJson()..['schema_version'] = -1;
      expect(parseUiProfile(negative).profile, isNull);
    });

    test('action/data params are bounded and non-finite numbers drop', () {
      final doc = defaultUiProfile().toJson();
      final screens = doc['screens']! as Map<String, Object?>;
      final home = screens['home']! as Map<String, Object?>;
      final root = home['root']! as Map<String, Object?>;
      final children = root['children']! as List<Object?>;
      final first = children.first! as Map<String, Object?>;
      first['actions'] = {
        'tap': {
          'id': 'story.open',
          'params': {
            'bad': double.infinity,
            'nested': {
              'a': {
                'b': {
                  'c': {
                    'd': {'e': 'too deep'}
                  }
                }
              }
            },
          },
        },
      };
      final parsed = parseUiProfile(doc).profile!;
      final params =
          parsed.screen('home')!.root.children.first.actions['tap']!.params;
      expect(params['bad'], isNull);
      expect(jsonEncode(params), isNot(contains('too deep')));
    });

    test('envelope import requires sha256 integrity', () {
      final exported = exportDesignProfile(defaultUiProfile());
      final decoded = jsonDecode(exported) as Map<String, dynamic>
        ..remove('integrity');
      final result = importDesignProfile(
        jsonEncode(decoded),
        paletteIds: const {},
        fontFamilies: const {},
      );
      expect(result.ok, isFalse);
      expect(result.errorEn, contains('integrity'));
    });

    testWidgets('renderer survives wrong-typed numeric props', (tester) async {
      const node = UiNode(
        id: 'root',
        type: UiTypes.column,
        children: [
          UiNode(
            id: 'grid',
            type: UiTypes.grid,
            props: {'columns': 'x', 'spacing': 'wide'},
            children: [
              UiNode(id: 't', type: UiTypes.text, props: {'text': 'A'})
            ],
          ),
          UiNode(
            id: 'spacer',
            type: UiTypes.spacer,
            props: {'height': 'tall', 'width': double.infinity},
          ),
          UiNode(
            id: 'tabs',
            type: UiTypes.tabs,
            props: {'height': 'high'},
            children: [
              UiNode(id: 'tab', type: UiTypes.text, props: {'text': 'B'})
            ],
          ),
        ],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
                child: Builder(
              builder: (context) =>
                  UiRenderer(UiEngineRegistries()).render(context, node),
            )),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('A'), findsOneWidget);
    });
  });

  testWidgets('Remember style title fits beside actions at phone width',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final controller = UiProfileController(
      profileStore: MemoryDesignProfileStore(),
    );
    await controller.ensureLoaded();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: RememberStyleEditorScreen(
          tiles: const [
            FactTile(
              label: 'অংশ কত?',
              value: '42%',
              displayValue: '42%',
              isNumeric: true,
              original: 'মোটের ৪২% এই খাতে গেছে।',
            ),
          ],
          lang: 'bn',
          controller: controller,
        ),
      ),
    );
    await tester.pump();
    expect(find.text('রূপ বদলান'), findsOneWidget);
    final paragraph = tester.renderObject<RenderParagraph>(
      find.text('রূপ বদলান'),
    );
    expect(paragraph.didExceedMaxLines, isFalse);
    // Leave via Cancel so staging does not leak into other tests.
    await tester.tap(find.text('বাতিল'));
    await tester.pump();
  });
  group('quiz option validity', () {
    test('normalization folds reader-indistinguishable variants', () {
      expect(normalizeQuizOption(' Genocide '), 'genocide');
      expect(normalizeQuizOption('GENOCIDE'), 'genocide');
      expect(normalizeQuizOption('১৭,০০০ টাকা'), '17000 টাকা');
      expect(normalizeQuizOption('17,000 টাকা'), '17000 টাকা');
      expect(
          normalizeQuizOption('well-known'), normalizeQuizOption('well known'));
      expect(normalizeQuizOption('3.2%'), isNot(normalizeQuizOption('32%')));
      expect(normalizeQuizOption('৪.৪'), normalizeQuizOption('৪.৪%'));
      // Nukta precomposed vs decomposed render identically.
      expect(normalizeQuizOption('মিলিয়ন'), normalizeQuizOption('মিলিয়ন'));
      expect(
        isValidQuizOptions(['Genocide', ' genocide ', 'Gencide'], 0),
        isFalse,
      );
      expect(
        selectDistinctDistractors(
          ['Genocide', 'GENOCIDE', 'Gencide', 'gencide', 'Genoicde'],
          correct: 'genocide',
        ),
        ['Gencide', 'Genoicde'],
      );
    });

    test('genocide spelling has exactly one correct option', () {
      for (var seed = 0; seed < 50; seed++) {
        final bad = misspellings('genocide', Random(seed));
        expect(bad, hasLength(3));
        expect(
          bad.where((o) => normalizeQuizOption(o) == 'genocide'),
          isEmpty,
        );
        expect(hasDistinctQuizOptions(['genocide', ...bad]), isTrue);
      }
    });

    test('synthetic collisions cannot create a second correct answer', () {
      VocabWord word(String h, String syn, String ant) => VocabWord(
            headword: h,
            banglaMeaning: 'অর্থ',
            synonymsRaw: syn,
            antonymsRaw: ant,
          );
      final edition = Edition(
        date: '2026-12-18',
        stories: const [],
        words: [
          word('coalition', 'alignment; alliance', 'division; split'),
          word('genocide', 'massacre; slaughter', 'peace; harmony'),
          word('Genocide', 'massacre; slaughter', 'peace; harmony'),
          word('facilitation', 'assistance; support', 'hindrance; obstruction'),
          word('commencement', 'beginning; opening', 'ending; conclusion'),
          word('irregularities', 'anomalies; deviations',
              'regularity; compliance'),
          word('alpha', 'alliance; union', 'compliance; obedience'),
          word('bravo', 'support; aid', 'opening; start'),
          word('charlie', 'opening; launch', 'regularity; order'),
          word('delta', 'compliance; conformity', 'alliance; pact'),
          word('echo', 'union; league', 'support; backing'),
          word('foxtrot', 'aid; help', 'launch; debut'),
        ],
        revisionWords: const [],
        phrases: const [],
        mcqs: const [],
        sources: const [],
        counts: const {},
      );
      for (final lang in ['en', 'bn']) {
        final questions = buildPracticeQuestions(edition, lang);
        expect(questions, isNotEmpty);
        for (final q in questions) {
          expect(
            isValidQuizOptions(q.options, q.correctIndex, expectedCount: 4),
            isTrue,
            reason: '${q.type} ${q.sourceWord}: ${q.options}',
          );
          final normalized = q.options.map(normalizeQuizOption).toList();
          expect(normalized.toSet(), hasLength(4));
          if (q.sourceWord == 'coalition' && q.type == 'synonym') {
            expect(normalized, isNot(contains('alliance')));
          }
          if (q.sourceWord == 'facilitation' && q.type == 'synonym') {
            expect(normalized, isNot(contains('support')));
          }
          if (q.sourceWord == 'commencement' && q.type == 'synonym') {
            expect(normalized, isNot(contains('opening')));
          }
          if (q.sourceWord == 'irregularities' && q.type == 'antonym') {
            expect(normalized, isNot(contains('compliance')));
          }
          if (q.type == 'spelling' &&
              normalizeQuizOption(q.sourceWord) == 'genocide') {
            expect(normalized.where((o) => o == 'genocide'), hasLength(1));
          }
        }
      }
    });

    test('all bundled editions: MCQs and generated practice are valid',
        () async {
      final index = jsonDecode(
        await rootBundle.loadString('assets/editions/index.json'),
      ) as Map<String, dynamic>;
      final entries = (index['editions'] as List)
          .whereType<Map>()
          .map((e) => EditionIndexEntry.fromJson(
              e is Map<String, dynamic> ? e : Map<String, dynamic>.from(e)))
          .toList();
      expect(entries, hasLength(48));
      var mcqCount = 0;
      var practiceCount = 0;
      for (final entry in entries) {
        final edition = Edition.fromJson(
          jsonDecode(
                  await rootBundle.loadString('assets/editions/${entry.file}'))
              as Map<String, dynamic>,
          statusOverride: entry.status,
        );
        try {
          applyBnOverlay(
            edition,
            jsonDecode(await rootBundle.loadString(
                'assets/editions/${entry.bnFile}')) as Map<String, dynamic>,
          );
        } catch (_) {}
        for (final lang in ['en', 'bn']) {
          for (final mcq in edition.mcqs) {
            mcqCount++;
            final options = [
              for (final k in mcq.optionKeys) mcq.optionIn(lang, k)
            ];
            expect(
              isValidQuizOptions(options, mcq.optionKeys.indexOf(mcq.correct)),
              isTrue,
              reason: '${entry.date} $lang MCQ ${mcq.no}: $options',
            );
          }
          final byHeadword = {
            for (final w in edition.words) normalizeQuizOption(w.headword): w,
          };
          for (final q in buildPracticeQuestions(edition, lang)) {
            practiceCount++;
            expect(
              isValidQuizOptions(q.options, q.correctIndex, expectedCount: 4),
              isTrue,
              reason: '${entry.date} $lang ${q.type} ${q.sourceWord}: '
                  '${q.options}',
            );
            final source = byHeadword[normalizeQuizOption(q.sourceWord)];
            if (source != null && q.type == 'synonym') {
              final distractors = [
                for (var i = 0; i < q.options.length; i++)
                  if (i != q.correctIndex) normalizeQuizOption(q.options[i]),
              ];
              for (final syn in source.synonyms) {
                expect(distractors, isNot(contains(normalizeQuizOption(syn))),
                    reason: '${entry.date} ${q.sourceWord} synonym $syn '
                        'offered as distractor');
              }
            }
            if (source != null && q.type == 'antonym') {
              final distractors = [
                for (var i = 0; i < q.options.length; i++)
                  if (i != q.correctIndex) normalizeQuizOption(q.options[i]),
              ];
              for (final ant in source.antonyms) {
                expect(distractors, isNot(contains(normalizeQuizOption(ant))),
                    reason: '${entry.date} ${q.sourceWord} antonym $ant '
                        'offered as distractor');
              }
            }
          }
        }
        // Learning-module and case-challenge source questions, when
        // present, must also be normalized-distinct to be shown.
        for (final story in edition.stories) {
          for (final m
              in story.learningModule?.mcqPractice ?? const <LmMcq>[]) {
            final options = [for (final k in m.optionKeys) m.options[k] ?? ''];
            if (isValidQuizOptions(options, m.optionKeys.indexOf(m.correct))) {
              expect(hasDistinctQuizOptions(options), isTrue);
            }
          }
        }
        for (final c in edition.caseChallenges) {
          if (isValidQuizOptions(c.options, c.correctIndex)) {
            expect(hasDistinctQuizOptions(c.options), isTrue);
          }
        }
      }
      expect(mcqCount, 48 * 25 * 2);
      expect(practiceCount, greaterThan(1000));
    });

    test('parsers normalize correct keys and reject bad indexes', () {
      final mcq = Mcq.fromJson({
        'no': 1,
        'section': 'Vocabulary',
        'question': 'Q?',
        'options': {'a': 'one', 'b': 'two', 'c': 'three', 'd': 'four'},
        'correct': 2,
      });
      expect(mcq.correct, 'C');
      expect(mcq.optionKeys, ['A', 'B', 'C', 'D']);
      final lm = LmMcq.fromJson({
        'question': 'Q?',
        'options': {'1': 'one', '2': 'two', '3': 'three', '4': 'four'},
        'correct': 3,
      });
      expect(lm.options['C'], 'three');
      expect(lm.correct, 'C');
      final badCase = CaseChallenge.fromJson({
        'id': 'c1',
        'story_id': 'CA01',
        'situation_bn': 'S',
        'options': ['a', 'b', 'c', 'd'],
        'correct_index': 9,
        'facts_bn': 'F',
      });
      expect(badCase.correctIndex, -1);
      expect(
          isValidQuizOptions(badCase.options, badCase.correctIndex), isFalse);
      // enrolment -> enrollment is a correct variant, never a
      // spelling distractor.
      for (var seed = 0; seed < 50; seed++) {
        final bad = misspellings('enrolment', Random(seed),
            forbiddenNormalized: {'enrollment'});
        expect(bad.map(normalizeQuizOption), isNot(contains('enrollment')));
      }
    });

    test('concept quiz and bridge validity reject normalized duplicates', () {
      const quiz = ConceptQuizQuestion(
        question: 'Q',
        questionEn: 'Q',
        options: ['১৭,০০০ টাকা', '17,000 টাকা', 'x', 'y'],
        correctIndex: 0,
        explanation: 'E',
        sourceStoryKey: '2026-12-18:CA01',
        conceptId: 'c1',
      );
      expect(quiz.isWellFormed, isFalse);
      const bridge = BridgeQuestion(
        question: 'Q',
        questionEn: 'Q',
        options: ['A / B', 'a / b', 'C / D', 'E / F'],
        correctIndex: 0,
        explanation: 'E',
        nodeIdA: 'a',
        nodeIdB: 'b',
        sourceStoryKey: '2026-12-18:CA01',
      );
      expect(bridge.isWellFormed, isFalse);
    });
  });
}
