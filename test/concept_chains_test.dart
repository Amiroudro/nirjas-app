/// Concept Chains + Bridge Questions (Rudro, 2026-11-27).
///
/// Data tests run the Dart builder over the bundled editions and
/// check the same counts the engine staged run produced; widget
/// tests pump the section for the curated COP31 chain.
///
/// Edition data is loaded once in setUpAll (real async). Each test
/// gets a fresh AppState so marks never leak between tests.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/concept_chains.dart';
import 'package:nirjas/data/link_index.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/concept_chain_section.dart';
import 'package:shared_preferences/shared_preferences.dart';

late List<Edition> allEditions;

Edition edition(String date) =>
    allEditions.firstWhere((e) => e.date == date);

Story storyIn(String date, String id) =>
    edition(date).stories.firstWhere((s) => s.id == id);

Future<AppState> freshState() async {
  SharedPreferences.setMockInitialValues({});
  final state = AppState();
  await state.init();
  await state.setEditions(allEditions, 0, null);
  await state.setLang('en');
  return state;
}

bool _mentionsCop31(Story story) {
  // Whole-story scan, matching the engine's json.dumps check: COP31
  // also shows up in exam_facts / why_it_matters / exam_relevance,
  // topic_gk source URLs, extra_knowledge and institutions — not
  // just the headline, summary and topic_gk facts.
  final gk = story.learningModule?.topicGk;
  final bits = <String>[
    story.headline,
    story.summary,
    story.whyItMatters ?? '',
    story.examFacts ?? '',
    story.examRelevance ?? '',
    ...story.keywords,
    gk?.intro ?? '',
    for (final f in gk?.facts ?? []) f.value,
    for (final d in gk?.distinctions ?? []) [d.text, d.a ?? '', d.b ?? ''].join(' '),
    for (final s in gk?.sources ?? []) '${s.name} ${s.url ?? ''}',
    for (final t in story.learningModule?.extraKnowledge ?? [])
      '${t.term} ${t.meaning ?? ''}',
    for (final i in story.learningModule?.institutions ?? [])
      '${i.name} ${i.fullName ?? ''} ${i.role ?? ''}',
    for (final n in story.knowledgeMap?.nodes ?? [])
      '${n.labelEn ?? ''} ${n.labelBn}',
    // The two Bengali-only mentions (2026-11-15 CA11, 2026-11-21
    // CA15) sit in an mcq_practice option — 'কপ৩১' with no Latin
    // 'COP31' anywhere else in the story.
    for (final q in story.learningModule?.mcqPractice ?? [])
      '${q.question} ${q.options.values.join(' ')} ${q.explanation ?? ''}',
  ];
  final hay = bits.join(' ').toLowerCase();
  // 'কপ৩১' too: two stories (2026-11-15 CA11, 2026-11-21 CA15)
  // mention COP31 only in Bengali digits.
  return hay.contains('cop31') ||
      hay.contains('cop 31') ||
      hay.contains('কপ৩১');
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    final result = await loadEditions();
    allEditions = result.editions;
  });

  group('coverage (mirrors the engine staged run)', () {
    test('249 of 367 stories get a chain; 529 nodes; 1058 quizzes', () {
      final chains = ConceptChainBuilder.buildChains(allEditions);
      var stories = 0;
      for (final e in allEditions) {
        stories += e.stories.length;
      }
      expect(stories, 367);
      expect(chains.length, 249);
      final nodes =
          chains.values.fold(0, (sum, c) => sum + c.nodes.length);
      expect(nodes, 529);
      final quizQuestions = chains.values
          .fold(0, (sum, c) => sum + c.quizQuestionCount);
      expect(quizQuestions, 1058);
    });

    test('every chain has 2-4 nodes', () {
      final chains = ConceptChainBuilder.buildChains(allEditions);
      for (final chain in chains.values) {
        expect(chain.nodes.length, inInclusiveRange(2, 4),
            reason: chain.storyKey);
      }
    });

    test('no-chain reasons cover every story without a chain', () {
      final chains = ConceptChainBuilder.buildChains(allEditions);
      var noChain = 0;
      final reasons = <String, int>{};
      for (final edition in allEditions) {
        for (final story in edition.stories) {
          final key = '${edition.date}:${story.id}';
          if (!chains.containsKey(key)) {
            noChain++;
            final reason = ConceptChainBuilder.noChainReason(story);
            expect(reason, isNotNull, reason: key);
            reasons[reason!] = (reasons[reason] ?? 0) + 1;
          }
        }
      }
      expect(noChain, 118);
      // 44 no topic_gk, 25 only 3 facts, 49 too few candidate
      // concepts (42 with one, 7 with none). No story fails on 'no
      // intro' any more: Edition 2026-11-05 stores the intro under
      // 'text', and the parser falls back to it.
      expect(reasons['no topic_gk'], 44);
      expect(reasons['only 3 facts'], 25);
      expect(reasons.containsKey('no intro'), isFalse);
      expect(
        (reasons['only 1 candidate concepts'] ?? 0) +
            (reasons['only 0 candidate concepts'] ?? 0),
        49,
      );
    });
  });

  group('node and quiz quality', () {
    test('every node has facts + a source, or the unverified marker',
        () {
      final chains = ConceptChainBuilder.buildChains(allEditions);
      for (final chain in chains.values) {
        for (final node in chain.nodes) {
          if (node.unverified) {
            expect(node.facts, isEmpty, reason: node.id);
          } else {
            expect(node.facts.length, greaterThanOrEqualTo(2),
                reason: node.id);
            expect(node.sourceName.trim(), isNotEmpty, reason: node.id);
            for (final fact in node.facts) {
              expect(fact.text.trim(), isNotEmpty, reason: node.id);
            }
          }
        }
      }
    });

    test('every quiz question is well-formed and correct letters vary',
        () {
      final chains = ConceptChainBuilder.buildChains(allEditions);
      final letters = <int>{};
      var count = 0;
      for (final chain in chains.values) {
        for (final questions in chain.quizzes.values) {
          for (final q in questions) {
            expect(q.isWellFormed, isTrue,
                reason: '${chain.storyKey} ${q.question}');
            letters.add(q.correctIndex);
            count++;
          }
        }
      }
      expect(count, 1058);
      expect(letters.length, greaterThan(1),
          reason: 'correct letter must not always be the same');
    });

    test('no dead links: related stories and words resolve', () {
      final index = LinkIndex.fromEditions(allEditions);
      final chains =
          ConceptChainBuilder.buildChains(allEditions, index: index);
      for (final chain in chains.values) {
        for (final node in chain.nodes) {
          for (final key in node.relatedStoryKeys) {
            expect(index.storyForKey(key), isNotNull,
                reason: '$key from ${node.id}');
          }
          for (final word in node.relatedWords) {
            expect(index.words.lookup(word), isNotNull,
                reason: '$word from ${node.id}');
          }
        }
      }
    });
  });

  group('COP31 proof set', () {
    test('21 stories mention COP31; 10 in the headline', () {
      var any = 0;
      var headline = 0;
      for (final edition in allEditions) {
        for (final story in edition.stories) {
          if (_mentionsCop31(story)) any++;
          if (story.headline.toLowerCase().contains('cop31')) headline++;
        }
      }
      expect(any, 21);
      expect(headline, 10);
    });

    test('curated chain is Paris Agreement -> NDC -> Loss & Damage',
        () {
      final chain = ConceptChainBuilder.buildForStory(
        storyIn('2026-11-22', 'CA04'),
        '2026-11-22',
        allEditions,
      );
      expect(chain, isNotNull);
      expect(chain!.curated, isTrue);
      expect(
        chain.nodes.map((n) => n.nameEn).toList(),
        [
          'Paris Agreement',
          "NDC (Bangladesh's pledge under Paris)",
          'Loss & Damage',
        ],
      );
      for (final node in chain.nodes) {
        expect(node.facts.length, 3, reason: node.id);
        for (final fact in node.facts) {
          expect(fact.sourceName, isNotNull, reason: node.id);
          expect(fact.sourceName!.trim(), isNotEmpty);
        }
      }
    });

    test('15 of the 21 COP31 stories get a chain', () {
      final chains = ConceptChainBuilder.buildChains(allEditions);
      var chained = 0;
      for (final edition in allEditions) {
        for (final story in edition.stories) {
          if (_mentionsCop31(story) &&
              chains.containsKey('${edition.date}:${story.id}')) {
            chained++;
          }
        }
      }
      expect(chained, 15);
    });
  });

  group('bridge questions', () {
    test('280 bridge questions across all 249 chains', () {
      final chains = ConceptChainBuilder.buildChains(allEditions);
      final total = chains.values
          .fold(0, (sum, c) => sum + c.bridges.length);
      expect(total, 280);
      expect(
        chains.values.where((c) => c.bridges.isNotEmpty).length,
        249,
      );
    });

    test('every bridge needs two different nodes of the same chain',
        () {
      final chains = ConceptChainBuilder.buildChains(allEditions);
      for (final chain in chains.values) {
        for (final bridge in chain.bridges) {
          expect(bridge.isWellFormed, isTrue,
              reason: '${chain.storyKey} ${bridge.nodeIdA}');
          final a = chain.nodeById(bridge.nodeIdA);
          final b = chain.nodeById(bridge.nodeIdB);
          expect(a, isNotNull, reason: bridge.nodeIdA);
          expect(b, isNotNull, reason: bridge.nodeIdB);
          expect(a, isNot(b));
          // The correct option contains a verified fact from EACH
          // node, and so does the explanation: the question cannot
          // be answered from one link alone.
          final correct = bridge.options[bridge.correctIndex];
          expect(
            a!.facts.any((f) => correct.contains(f.text)),
            isTrue,
            reason: '${chain.storyKey} bridge A fact',
          );
          expect(
            b!.facts.any((f) => correct.contains(f.text)),
            isTrue,
            reason: '${chain.storyKey} bridge B fact',
          );
          expect(
            a.facts.any((f) => bridge.explanation.contains(f.text)),
            isTrue,
            reason: '${chain.storyKey} bridge explanation A',
          );
          expect(
            b.facts.any((f) => bridge.explanation.contains(f.text)),
            isTrue,
            reason: '${chain.storyKey} bridge explanation B',
          );
        }
      }
    });

    test('bridge correct letters vary', () {
      final chains = ConceptChainBuilder.buildChains(allEditions);
      final letters = <int>{
        for (final c in chains.values)
          for (final b in c.bridges) b.correctIndex,
      };
      expect(letters.length, greaterThan(1));
    });

    test('curated chain has 2 hand-written bridges (n1+n2, n2+n3)',
        () {
      final chain = ConceptChainBuilder.buildForStory(
        storyIn('2026-11-22', 'CA04'),
        '2026-11-22',
        allEditions,
      )!;
      expect(chain.bridges.length, 2);
      expect(chain.bridges[0].nodeIdA, '2026-11-22:CA04:n1');
      expect(chain.bridges[0].nodeIdB, '2026-11-22:CA04:n2');
      expect(chain.bridges[1].nodeIdA, '2026-11-22:CA04:n2');
      expect(chain.bridges[1].nodeIdB, '2026-11-22:CA04:n3');
      expect(chain.bridges[0].correctIndex, 2);
      expect(chain.bridges[1].correctIndex, 1);
    });

    test('no bridge question exists for a thin / unchained story', () {
      // 2026-11-06 CA13 has a thin topic_gk: no chain at all, so no
      // bridge can exist for it either.
      final chain = ConceptChainBuilder.buildForStory(
        storyIn('2026-11-06', 'CA13'),
        '2026-11-06',
        allEditions,
      );
      expect(chain, isNull);
      expect(
        ConceptChainBuilder.noChainReason(storyIn('2026-11-06', 'CA13')),
        isNotNull,
      );
    });
  });

  group('section widget', () {
    testWidgets('node tap opens its quiz; bridges unlock after the '
        'node quizzes are done', (tester) async {
      final state = await freshState();
      final index = LinkIndex.fromEditions(allEditions);
      final story = storyIn('2026-11-22', 'CA04');
      final chain = ConceptChainBuilder.buildForStory(
        story,
        '2026-11-22',
        allEditions,
        index: index,
      )!;

      tester.view.physicalSize = const Size(800, 6000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: ConceptChainSection(
                edition: edition('2026-11-22'),
                story: story,
                state: state,
                index: index,
                allEditions: allEditions,
                chain: chain,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Concept Chain'), findsOneWidget);
      expect(find.text('Paris Agreement'), findsOneWidget);
      // Bridges start locked.
      expect(find.byKey(const ValueKey('bridge-locked')), findsOneWidget);
      expect(find.byKey(const ValueKey('bridge-unlocked')), findsNothing);

      // Answer every node quiz question correctly.
      for (var ni = 0; ni < chain.nodes.length; ni++) {
        final node = chain.nodes[ni];
        await tester.tap(find.text(
          node.nameEn,
        ));
        await tester.pump();
        final questions = chain.quizzes[node.id]!;
        for (final q in questions) {
          final correct = q.options[q.correctIndex];
          final optionFinder = find.descendant(
            of: find.byKey(ValueKey('node-quiz-${node.id}')),
            matching: find.text(correct),
          );
          await tester.tap(optionFinder.first);
          await tester.pump();
        }
        if (ni == 0) {
          // Phase 4: one verdict only — checked while the first
          // node is still open (the set is exclusive, so its quiz
          // leaves the tree once the next node opens). Each
          // answered question shows 'Correct' exactly once — on
          // its correct option (§7.9). Before the fix the feedback
          // line below repeated it, so the block showed one extra
          // 'Correct' per question. The explanation still follows
          // each answer.
          final firstQuiz = find.byKey(
            ValueKey('node-quiz-${node.id}'),
          );
          expect(
            find.descendant(
              of: firstQuiz,
              matching: find.text('Correct'),
            ),
            findsNWidgets(questions.length),
          );
          expect(
            find.descendant(
              of: firstQuiz,
              matching: find.text(questions.first.explanation),
            ),
            findsOneWidget,
          );
        }
      }

      // All node quizzes done: the bridge section unlocks.
      expect(find.byKey(const ValueKey('bridge-locked')), findsNothing);
      expect(find.byKey(const ValueKey('bridge-unlocked')), findsOneWidget);
      expect(find.text(chain.bridges[0].question), findsOneWidget);
    });

    testWidgets('a story with no chain renders nothing', (tester) async {
      final state = await freshState();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: ConceptChainSection(
                edition: edition('2026-11-06'),
                story: storyIn('2026-11-06', 'CA13'),
                state: state,
                allEditions: allEditions,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Concept Chain'), findsNothing);
    });
  });
}
