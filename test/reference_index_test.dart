import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nirjas/data/claim_anatomy.dart';
import 'package:nirjas/data/concept_chains.dart';
import 'package:nirjas/data/entity_passports.dart';
import 'package:nirjas/data/reference_index.dart' as ref;
import 'package:nirjas/data/story_constellation.dart';
import 'package:nirjas/data/story_dna.dart';
import 'package:nirjas/data/twin_compare.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/story_detail_screen.dart';
import 'package:nirjas/screens/knowledge_data_screen.dart';
import 'package:nirjas/screens/topics_world_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/compare_view.dart';
import 'package:nirjas/widgets/passport_stamp_book.dart';

Story story(String text) => Story.fromJson({
      'id': 'A',
      'headline': text,
      'summary': '',
      'article_date': '2026-12-22',
      'sources': [
        {'publication': 'Example', 'url': 'https://example.org/'}
      ]
    });

void main() {
  test('boundaries, compounds, overlays and ambiguous abbreviations', () {
    final s = story('Who can help us with a depositary receipt?');
    expect(s.references.matched, isEmpty);
    expect(s.references.regions, isEmpty);
    expect(relatedPassports(s.references), isEmpty);
    expect(s.knowledgeMap, isNull);
    expect(s.timeline, isEmpty);
    s.bn = BnStory.fromJson(
        {'headline': 'বাংলাদেশ ব্যাংকের নির্দেশনায় কেওয়াইসি'});
    expect(s.references.matched.map((t) => t['id']),
        containsAll(['kyc', 'central']));
    expect(s.knowledgeMap!.nodes.length, 4);
    expect(
        story('Australia and China').references.regions, {'Oceania', 'Asia'});
    expect(story('US and UK').references.regions, {'Americas', 'Europe'});
    expect(ref.ReferenceIndex(['Congress', 'Trump veto']).matched, isEmpty);
    expect(story('EU and India sign trade pact').references.matched.first['id'],
        'eu');
    expect(story('WHO').references.matched, isEmpty);
    expect(relatedPassports(story('WHO').references).single.id, 'who');
  });
  test('every comparison has cited nodes, quizzes and a bridge', () {
    for (final t in ref.topics) {
      final trigger = (t['triggers'].first as String).replaceAll('+', ' ');
      final s = story(trigger);
      expect(s.references.matched, contains(t), reason: t['id']);
      final c = ConceptChainBuilder.buildForStory(s, '2026-12-22', [])!;
      expect(c.nodes.length, 2);
      expect(c.quizzes.values.expand((v) => v).length, 4);
      expect(c.bridges, hasLength(1));
      for (final node in s.knowledgeMap!.nodes) {
        expect(Uri.parse(node.sourceUrl!).scheme, 'https');
        expect(node.detailBn, isNotEmpty);
      }
      expect(s.connectionPrompts, isNotEmpty);
      expect(buildConstellation(s).hasConstellation, isTrue);
      expect(referenceTwin(t).content.b.facts, hasLength(2));
      if (t['entity'] != '') {
        expect(allEntityPassports.any((p) => p.id == t['entity']), isTrue);
      }
    }
  });
  test('timeline is chronological background, never claim evidence', () {
    final s = story('Rooppur nuclear power');
    expect(s.timeline.map((e) => e.date),
        ['1957-07-29', '2017-11-30', '2026-12-22']);
    expect(s.reportedTimeline, isEmpty);
    expect(StoryDna.collectSentences(s).toString(), isNot(contains('রূপপুর')));
    expect(story('Nuclear fusion').timeline.map((x) => x.date),
        isNot(contains('2017-11-30')));
    final authored = Story.fromJson({
      'headline': 'Measles',
      'knowledge_map': {
        'nodes': [
          {'id': 'original', 'label_bn': 'মূল'}
        ]
      },
      'timeline': [
        {'date': '2020-01-01', 'title_bn': 'মূল'}
      ]
    });
    expect(authored.knowledgeMap!.nodes.single.id, 'original');
    expect(authored.timeline.single.date, '2020-01-01');
    expect(authored.connectionPrompts, isEmpty);
  });
  test('restore local stamps without duplicates or unknown IDs', () async {
    SharedPreferences.setMockInitialValues({});
    final b = PassportStampBook();
    await restoreStampBook(book: b);
    expect(b.stamp('bfiu', now: DateTime(2026, 12, 22)), isTrue);
    expect(b.stamp('bfiu'), isFalse);
    final next = PassportStampBook();
    await restoreStampBook(book: next);
    next.restore({'missing': '2026-12-21', 'un': '2026-02-31'});
    expect(next.stampedOn, {'bfiu': '2026-12-22'});
  });
  testWidgets('narrow bilingual comparison shows both citations',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: SizedBox(
                    width: 320,
                    child: CompareView(
                        content: referenceTwin(ref.topics.first).content))))));
    expect(find.byIcon(Icons.open_in_new), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'article opens a cited comparison and map, world filters by place',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final edition = Edition.fromJson({
      'edition_date': '2026-12-22',
      'stories': [
        {
          'id': 'A',
          'headline': 'India and EU sign a trade pact',
          'summary': 'India and the European Union sign an agreement.',
          'category': 'World',
          'article_date': '2026-12-22',
          'sources': [
            {'publication': 'Example', 'url': 'https://example.org/'}
          ]
        },
        {'id': 'B', 'headline': 'Sudan news', 'category': 'World'},
      ],
    });
    final state = AppState();
    await state.init();
    await state.setEditions([edition], 0, null);
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        home: StoryDetailScreen(
            edition: edition, story: edition.stories.first, state: state)));
    await tester.pumpAndSettle();
    final compare = find.byIcon(Icons.compare_arrows).first;
    await tester.scrollUntilVisible(compare, 250,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(compare);
    await tester.pumpAndSettle();
    expect(find.byType(CompareView), findsWidgets);
    final map = find.text('Knowledge Map').first;
    await tester.ensureVisible(map);
    await tester.pumpAndSettle();
    await tester.tap(map);
    await tester.pumpAndSettle();
    expect(find.byType(KnowledgeMapScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(MaterialApp(
        key: const ValueKey('world'),
        theme: buildLightTheme(),
        home: WorldExplorerScreen(state: state)));
    await tester.pumpAndSettle();
    final india = find.text('India · 1');
    await tester.ensureVisible(india);
    await tester.pumpAndSettle();
    await tester.tap(india);
    await tester.pumpAndSettle();
    final chip = find.ancestor(of: india, matching: find.byType(FilterChip));
    expect(tester.widget<FilterChip>(chip).selected, isTrue);
    expect(find.text('Sudan news'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  // Optional paired edition replay. No network or test data required for CI.
  final dir = Platform.environment['NIRJAS_REPLAY'];
  if (dir != null) {
    test('replay paired editions', () {
      final counts = <String, int>{};
      final results = <String, List<String>>{};
      void inc(String k) => counts[k] = (counts[k] ?? 0) + 1;
      final editions = <Edition>[];
      for (final file in Directory(dir)
          .listSync()
          .whereType<File>()
          .where((f) => f.path.contains('/data-'))) {
        final ed = Edition.fromJson(jsonDecode(file.readAsStringSync()));
        final bn = jsonDecode(File(file.path.replaceFirst('/data-', '/bn-'))
            .readAsStringSync())['stories'];
        for (final s in ed.stories) {
          s.bn = BnStory.fromJson(bn[s.id]);
        }
        editions.add(ed);
      }
      expect(editions, isNotEmpty);
      for (final e in editions) {
        for (final s in e.stories) {
          inc('all');
          results['${e.date}${s.id}'] =
              s.references.matched.map((t) => t['id'] as String).toList();
          if (s.references.international) inc('world');
          if (relatedPassports(s.references).isNotEmpty) inc('passport');
          if (s.references.matched.isEmpty) continue;
          inc('linked');
          if (s.timeline.isNotEmpty) inc('timeline');
          if (s.knowledgeMap!.nodes.isNotEmpty) inc('map');
          if (buildConstellation(s).hasConstellation) inc('constellation');
          if (StoryDna.fromStory(story: s, edition: e).involved.isNotEmpty) {
            inc('dna');
          }
          if (buildClaimAnatomy(s).any((c) => c.background != null)) {
            inc('claims');
          }
          if (ConceptChainBuilder.buildForStory(s, e.date, editions) != null) {
            inc('chains');
          }
        }
      }
      debugPrint('Replay $counts');
      final out = Platform.environment['NIRJAS_RESULTS'];
      if (out != null) File(out).writeAsStringSync(jsonEncode(results));
    });
  }
}
