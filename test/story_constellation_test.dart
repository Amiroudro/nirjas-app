/// Story Constellation tests (Rudro, 2026-11-27 01:27).
///
/// * Pure-model: every node traces to a knowledge-map node, a chain
///   node, or topic_gk; every typed connection's type is supported
///   by the data (an unsupported kind falls back to `related`);
///   every explanation traces to a node detail, an edge label, or
///   a topic_gk fact; no dead nodes (every tappable node has an
///   openable target via its callback kind).
/// * Widget: the list view matches the map view (same nodes, same
///   explanations, same order); tapping a node fires the right
///   callback with the right id; non-tappable nodes do nothing.
/// * Bundle coverage over the real 26 bundled editions (367
///   stories): how many stories have a constellation, nodes per
///   story, typed + explained vs plain `related` connections.
/// * COP31 proof set: 17 Nov CA12 contains the UNFCCC / Fossil
///   fuels / EU / Petrostates nodes with types + explanations or
///   honest `related` labels.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/story_constellation.dart';
import 'package:nirjas/data/strings.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/widgets/story_constellation_view.dart';

Story _story({
  String id = 'CA01',
  KnowledgeMap? knowledgeMap,
  LearningModule? learningModule,
}) {
  return Story(
    id: id,
    headline: 'Test headline',
    category: 'Economy & Banking',
    summary: 'Test summary.',
    sources: const [],
    knowledgeMap: knowledgeMap,
    learningModule: learningModule,
  );
}

KnowledgeMapNode _node(
  String id,
  String labelEn,
  String kind, {
  String? detail,
  String? labelBn,
}) {
  return KnowledgeMapNode(
    id: id,
    labelBn: labelBn ?? labelEn,
    labelEn: labelEn,
    kind: kind,
    detailBn: detail,
  );
}

KnowledgeMap _km(List<KnowledgeMapNode> nodes,
        [List<KnowledgeMapEdge> edges = const []]) =>
    KnowledgeMap(nodes: nodes, edges: edges);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('graphLinkTypeForEdgeKind — honest typing only', () {
    test('supported kinds map to real types', () {
      expect(graphLinkTypeForEdgeKind('causes'), GraphLinkType.causal);
      expect(graphLinkTypeForEdgeKind('influences'), GraphLinkType.direct);
      expect(
          graphLinkTypeForEdgeKind('happened_in'), GraphLinkType.geographic);
    });

    test('unsupported / unknown kinds fall back to related, never a guess',
        () {
      expect(graphLinkTypeForEdgeKind('related_term'),
          GraphLinkType.related);
      expect(graphLinkTypeForEdgeKind('caused_by'), GraphLinkType.related);
      expect(graphLinkTypeForEdgeKind(''), GraphLinkType.related);
      expect(graphLinkTypeForEdgeKind(null), GraphLinkType.related);
      // Historical / economic have no supporting edge kind in the
      // bundled data, so the mapper never emits them.
      expect(GraphLinkType.historical.isTyped, isTrue);
      expect(GraphLinkType.economic.isTyped, isTrue);
    });
  });

  group('buildConstellation — pure model', () {
    test('every node traces to a knowledge-map node', () {
      final c = buildConstellation(_story(
        knowledgeMap: _km([
          _node('a', 'Alpha', 'concept', detail: 'Alpha is a concept.'),
          _node('b', 'Beta Bank', 'institution'),
        ], [
          const KnowledgeMapEdge(
              from: 'a', to: 'b', labelBn: 'Alpha funds Beta', kind: 'causes'),
        ]),
      ));
      expect(c.hasConstellation, isTrue);
      expect(c.nodes.length, 2);
      expect(c.nodes.map((n) => n.id), ['a', 'b']);
      // The strongest incident edge (causes) types the centre edge.
      final edgeA = c.centreEdges.firstWhere((e) => e.toId == 'a');
      expect(edgeA.type, GraphLinkType.causal);
      expect(edgeA.explanation, 'Alpha funds Beta');
      expect(edgeA.explanationSource, GraphExplanationSource.edgeLabel);
    });

    test('no explanation in the data means plain link, label + source only',
        () {
      final c = buildConstellation(_story(
        knowledgeMap: _km([
          _node('x', 'Xray', 'concept'),
        ]),
      ));
      expect(c.nodes.length, 1);
      final edge = c.centreEdges.single;
      expect(edge.type, GraphLinkType.related);
      expect(edge.explanation, isNull);
      expect(edge.explanationSource, GraphExplanationSource.none);
      expect(c.nodes.single.target, GraphNodeTarget.none);
    });

    test('node detail is the explanation when the edge has no label', () {
      final c = buildConstellation(_story(
        knowledgeMap: _km([
          _node('d', 'Delta', 'concept', detail: 'Delta matters here.'),
        ], [
          const KnowledgeMapEdge(
              from: 'd', to: 'd', labelBn: '', kind: 'related_term'),
        ]),
      ));
      // The self-edge is dropped from node edges; the centre edge
      // still falls back to the node detail.
      final edge = c.centreEdges.single;
      expect(edge.explanation, 'Delta matters here.');
      expect(edge.explanationSource, GraphExplanationSource.nodeDetail);
    });

    test('topic_gk fact is the explanation when node + edge have none',
        () {
      final c = buildConstellation(_story(
        knowledgeMap: _km([_node('g', 'Gamma', 'concept')]),
        learningModule: const LearningModule(
          topicGk: LmTopicGk(
            intro: 'Gamma is the topic of this story.',
            facts: [LmFact(value: 'Gamma was agreed in 2015.')],
          ),
        ),
      ));
      final edge = c.centreEdges.single;
      expect(edge.explanation, isNotNull);
      expect(edge.explanationSource, GraphExplanationSource.topicGkFact);
      expect(edge.explanation, contains('Gamma'));
    });

    test('no dead nodes: targets follow the rules', () {
      final c = buildConstellation(
        _story(
          knowledgeMap: _km([
            // Passport exists (id match + label match).
            _node('unfccc', 'UNFCCC', 'institution'),
            // No passport for this institution.
            _node('eu', 'European Union', 'institution'),
            // Concept in the chain → concept card + quiz.
            _node('paris', 'Paris Agreement', 'concept'),
            // Concept outside the chain → no target.
            _node('petro', 'Petrostates', 'concept'),
            // Vocabulary never has a target.
            _node('v1', 'Mitigation', 'vocabulary'),
          ]),
        ),
        chainNodeNames: const ['Paris Agreement'],
        eventNodeNames: const ['Petrostates'],
      );
      final byId = {for (final n in c.nodes) n.id: n};
      expect(byId['unfccc']!.target, GraphNodeTarget.passport);
      expect(byId['unfccc']!.targetId, 'unfccc');
      expect(byId['eu']!.target, GraphNodeTarget.none);
      expect(byId['paris']!.target, GraphNodeTarget.concept);
      expect(byId['paris']!.targetId, 'Paris Agreement');
      expect(byId['petro']!.target, GraphNodeTarget.story);
      expect(byId['petro']!.targetId, 'petro');
      expect(byId['v1']!.target, GraphNodeTarget.none);
      // Every tappable node carries its callback payload.
      for (final n in c.tappableNodes) {
        expect(n.targetId, isNotNull, reason: n.id);
        expect(n.targetId!.trim(), isNotEmpty, reason: n.id);
      }
    });

    test('chain-only names join the graph; direct only with an explanation',
        () {
      final c = buildConstellation(
        _story(
          knowledgeMap: _km([_node('a', 'Alpha', 'concept')]),
          learningModule: const LearningModule(
            topicGk: LmTopicGk(
              facts: [LmFact(value: 'Loss and Damage pays for harm.')],
            ),
          ),
        ),
        chainNodeNames: const ['Alpha', 'Loss and Damage', 'No Such Thing'],
      );
      expect(c.nodes.length, 3);
      final chainOnly = c.nodes.where((n) => n.id.startsWith('chain:'));
      expect(chainOnly.length, 2);
      final loss = c.nodes.firstWhere((n) => n.labelEn == 'Loss and Damage');
      expect(loss.target, GraphNodeTarget.concept);
      expect(loss.fromChain, isTrue);
      expect(loss.chainPosition, 1);
      final lossEdge =
          c.centreEdges.firstWhere((e) => e.toId == loss.id);
      expect(lossEdge.type, GraphLinkType.direct);
      expect(lossEdge.explanation, contains('Loss and Damage'));
      final missing =
          c.nodes.firstWhere((n) => n.labelEn == 'No Such Thing');
      final missingEdge =
          c.centreEdges.firstWhere((e) => e.toId == missing.id);
      expect(missingEdge.type, GraphLinkType.related);
      expect(missingEdge.explanation, isNull);
      // The chain path is the chain nodes in supplied order.
      expect(
          c.chainPath.map((n) => n.labelEn),
          ['Alpha', 'Loss and Damage', 'No Such Thing']);
      // The clusters are the same nodes grouped by kind.
      expect(
          c.clusters.values.expand((v) => v).length, c.nodes.length);
    });

    test('a story with no knowledge map has no constellation', () {
      final c = buildConstellation(_story());
      expect(c.hasConstellation, isFalse);
      expect(c.nodes, isEmpty);
      expect(c.centreEdges, isEmpty);
    });
  });

  group('widget — map and list agree; taps go to the right callback', () {
    late StoryConstellation constellation;

    setUp(() {
      constellation = buildConstellation(
        _story(
          knowledgeMap: _km([
            _node('unfccc', 'UNFCCC', 'institution',
                detail: 'The climate convention.'),
            _node('fossil', 'Fossil fuels', 'cause',
                detail: 'Coal, oil and gas.'),
            _node('eu', 'European Union', 'institution'),
          ], [
            const KnowledgeMapEdge(
                from: 'fossil',
                to: 'unfccc',
                labelBn: 'The main obstacle',
                kind: 'causes'),
          ]),
        ),
        chainNodeNames: const ['Fossil fuels'],
      );
    });

    Future<void> pump(
      WidgetTester tester, {
      List<String> concepts = const [],
      List<String> stories = const [],
      List<String> passports = const [],
    }) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StoryConstellationView(
              constellation: constellation,
              lang: 'en',
              onOpenConcept: concepts.add,
              onOpenStory: stories.add,
              onOpenPassport: passports.add,
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('map shows every node; list shows the same nodes, '
        'same explanations, same order', (tester) async {
      final concepts = <String>[];
      await pump(tester, concepts: concepts);
      // Map view is the default.
      expect(find.text('Story Constellation'), findsOneWidget);
      expect(find.text('UNFCCC'), findsOneWidget);
      expect(find.text('Fossil fuels'), findsOneWidget);
      expect(find.text('European Union'), findsOneWidget);
      // The typed connection shows its type label on the map.
      expect(find.text('Causal'), findsWidgets);

      // Switch to the list view.
      await tester.tap(find.text('List'));
      await tester.pumpAndSettle();
      final labels = ['UNFCCC', 'Fossil fuels', 'European Union'];
      for (final label in labels) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      // Same explanations as the map's data. The edge label 'The
      // main obstacle' explains BOTH rows it touches (UNFCCC and
      // Fossil fuels); the node detail is shadowed by the edge
      // label on the UNFCCC row, so it appears nowhere here.
      expect(find.text('The main obstacle'), findsNWidgets(2));
      // Same order: top-to-bottom positions increase in node order.
      var prevDy = -1.0;
      for (final label in labels) {
        final dy = tester.getTopLeft(find.text(label)).dy;
        expect(dy, greaterThan(prevDy), reason: label);
        prevDy = dy;
      }
      // The non-tappable node says so in the list.
      expect(find.text('No page yet'), findsOneWidget);
    });

    testWidgets('tapping a node fires its callback; plain nodes do nothing',
        (tester) async {
      final concepts = <String>[];
      final stories = <String>[];
      final passports = <String>[];
      await pump(tester,
          concepts: concepts, stories: stories, passports: passports);
      await tester.tap(find.text('UNFCCC'));
      await tester.pump();
      expect(passports, ['unfccc']);
      await tester.tap(find.text('Fossil fuels'));
      await tester.pump();
      expect(concepts, ['Fossil fuels']);
      expect(stories, isEmpty);
      // European Union has no passport and is not in the chain:
      // tapping it fires nothing.
      await tester.tap(find.text('European Union'));
      await tester.pump();
      expect(passports, ['unfccc']);
      expect(concepts, ['Fossil fuels']);
    });

    testWidgets('empty constellation states so plainly', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: StoryConstellationView(
            constellation: StoryConstellation(
              storyId: 'CA99',
              storyHeadline: 'Empty story',
              centre: GraphNode(
                id: 'centre:CA99',
                labelEn: 'Empty story',
                labelBn: '',
                kind: GraphNodeKind.centre,
                target: GraphNodeTarget.none,
              ),
              nodes: [],
              edges: [],
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Story Constellation'), findsOneWidget);
      expect(find.textContaining('no knowledge map'), findsOneWidget);
    });
  });

  group('strings — both tables carry the constellation keys', () {
    test('en + bn', () {
      const keys = [
        'constellationTitle',
        'constellationCount',
        'constellationMap',
        'constellationList',
        'constellationNoData',
        'constellationRelated',
        'constellationTypeDirect',
        'constellationTypeHistorical',
        'constellationTypeGeographic',
        'constellationTypeEconomic',
        'constellationTypeCausal',
        'constellationNoPage',
        'constellationSource',
      ];
      for (final key in keys) {
        expect(stringsEn[key], isNotNull, reason: 'en $key');
        expect(stringsEn[key]!.trim(), isNotEmpty, reason: 'en $key');
        expect(stringsBn[key], isNotNull, reason: 'bn $key');
        expect(stringsBn[key]!.trim(), isNotEmpty, reason: 'bn $key');
        expect(stringsEn[key], isNot(key), reason: 'en $key real text');
        expect(stringsBn[key], isNot(key), reason: 'bn $key real text');
      }
      expect(stringsEn['constellationTitle'], 'Story Constellation');
    });
  });

  group('COP31 proof set + bundle coverage (real editions)', () {
    late List<Edition> editions;

    setUpAll(() async {
      final loaded = await loadEditions();
      editions = loaded.editions;
    });

    test('bundle has 367 stories', () {
      final stories = editions.expand((e) => e.stories).toList();
      expect(stories.length, 367);
    });

    test('17 Nov CA12 has the hand-checked nodes', () {
      final edition =
          editions.firstWhere((e) => e.date == '2026-11-17');
      final ca12 = edition.stories.firstWhere((s) => s.id == 'CA12');
      final c = buildConstellation(ca12);
      expect(c.hasConstellation, isTrue);
      expect(c.nodes.length, 7);
      final byId = {for (final n in c.nodes) n.id: n};
      for (final id in [
        'unfccc',
        'fossil',
        'eu',
        'petro',
        'finance',
        'bd',
        'paris',
      ]) {
        expect(byId.containsKey(id), isTrue, reason: id);
      }
      expect(byId['unfccc']!.labelEn, 'UN Climate Conference (COP)');
      expect(byId['fossil']!.labelEn, 'Fossil fuels');
      expect(byId['eu']!.labelEn, 'European Union');
      expect(byId['petro']!.labelEn, 'Petrostates');
      // UNFCCC opens its passport (node id == passport id); the
      // EU has no passport card, so it is shown, not tappable.
      expect(byId['unfccc']!.target, GraphNodeTarget.passport);
      expect(byId['unfccc']!.targetId, 'unfccc');
      expect(byId['eu']!.target, GraphNodeTarget.none);
      // Every CA12 connection carries a type + explanation or an
      // honest plain link — and every explanation is real data.
      for (final e in c.centreEdges) {
        if (e.explanation != null) {
          expect(e.explanation!.trim(), isNotEmpty);
        } else {
          expect(e.type, GraphLinkType.related,
              reason: 'unexplained edge ${e.toId} must be a plain link');
        }
      }
      // With the chain input, Paris Agreement joins the chain path
      // as a concept target; the other two chain names join as
      // chain-only nodes (label + source, no invented explanation).
      final chained = buildConstellation(
        ca12,
        chainNodeNames: const [
          'Paris Agreement',
          'Bangladesh NDC',
          'Loss & Damage',
        ],
      );
      expect(chained.nodes.length, 9);
      final paris = chained.nodes
          .firstWhere((n) => n.labelEn.startsWith('Paris Agreement'));
      expect(paris.target, GraphNodeTarget.concept);
      expect(paris.fromChain, isTrue);
      expect(
          chained.chainPath.map((n) => n.labelEn),
          [
            'Paris Agreement (1.5C goal)',
            'Bangladesh NDC',
            'Loss & Damage',
          ]);
    });

    test('coverage counts over all 367 stories', () {
      final stories = editions.expand((e) => e.stories).toList();
      final cov = constellationCoverage(stories);
      // The coordinator needs the real Dart-computed numbers.
      // ignore: avoid_print
      print('CONSTELLATION COVERAGE total=${cov.totalStories} '
          'with=${cov.withConstellation} without=${cov.withoutConstellation} '
          'nodes=${cov.totalNodes} mean=${cov.nodesPerStory.toStringAsFixed(2)} '
          'typed=${cov.typedCentre} plain=${cov.plainCentre} '
          'explained=${cov.explainedCentre} '
          'unexplained=${cov.unexplainedCentre} '
          'tappable=${cov.tappableNodes} '
          'nonTappable=${cov.nonTappableNodes} '
          'passport=${cov.passportTargets} '
          'concept=${cov.conceptTargets} story=${cov.storyTargets} '
          'vocab=${cov.vocabularyNodes}');
      expect(cov.totalStories, 367);
      expect(cov.withConstellation, 142);
      expect(cov.withoutConstellation, 225);
      expect(cov.totalNodes, 992);
      // 6–8 nodes per constellation story.
      for (final s in stories) {
        final c = buildConstellation(s);
        if (c.hasConstellation) {
          expect(c.nodes.length, inInclusiveRange(6, 8), reason: s.id);
        }
      }
      // Typed + plain == every centre connection; explained +
      // unexplained == every centre connection.
      expect(cov.typedCentre + cov.plainCentre, cov.totalCentreEdges);
      expect(
          cov.explainedCentre + cov.unexplainedCentre, cov.totalCentreEdges);
      expect(cov.totalCentreEdges, cov.totalNodes);
      // No chain input was passed, so no concept targets exist yet:
      // concept targets come only from the coordinator's chain names.
      expect(cov.conceptTargets, 0);
      expect(cov.storyTargets, 0);
      // Vocabulary nodes (42) never have a target.
      expect(cov.vocabularyNodes, 42);
      expect(cov.tappableNodes + cov.nonTappableNodes, cov.totalNodes);
    });

    test('every node / type / explanation traces to the data', () {
      final stories = editions.expand((e) => e.stories).toList();
      for (final s in stories) {
        final c = buildConstellation(s);
        final kmIds = {
          for (final n in s.knowledgeMap?.nodes ?? const []) n.id,
        };
        final kmById = {
          for (final n in s.knowledgeMap?.nodes ?? const []) n.id: n,
        };
        final gk = s.learningModule?.topicGk;
        final gkTexts = <String>[
          if (gk?.intro != null) gk!.intro!,
          for (final f in gk?.facts ?? const <LmFact>[]) f.value,
          for (final d in gk?.distinctions ?? const <LmDistinction>[])
            d.text,
        ];
        for (final n in c.nodes) {
          // Every node is a knowledge-map node (no chain input here).
          expect(kmIds.contains(n.id), isTrue, reason: '${s.id} ${n.id}');
        }
        for (final e in c.centreEdges) {
          final kmNode = kmById[e.toId]!;
          // A typed connection must be backed by an incident
          // knowledge-map edge of the matching kind.
          if (e.type.isTyped) {
            final incident = [
              for (final ke in s.knowledgeMap?.edges ?? const [])
                if (ke.from == e.toId || ke.to == e.toId) ke,
            ];
            expect(
              incident.any((ke) =>
                  graphLinkTypeForEdgeKind(ke.kind) == e.type),
              isTrue,
              reason: '${s.id} ${e.toId} typed ${e.type} with no '
                  'supporting edge',
            );
          }
          // Historical / economic are never assigned by this data.
          expect(e.type, isNot(GraphLinkType.historical));
          expect(e.type, isNot(GraphLinkType.economic));
          // An explanation traces to the edge label, the node
          // detail, or a topic_gk text — never invented.
          if (e.explanation != null) {
            final edgeLabels = {
              for (final ke in s.knowledgeMap?.edges ?? const [])
                if (ke.from == e.toId || ke.to == e.toId) ke.labelBn,
            };
            final traced = edgeLabels.contains(e.explanation) ||
                e.explanation == kmNode.detailBn ||
                gkTexts.contains(e.explanation);
            expect(traced, isTrue,
                reason: '${s.id} ${e.toId} explanation not traced: '
                    '${e.explanation}');
          }
        }
      }
    });
  });
}
