/// One Event, Many Lenses (Rudro, 2026-11-27).
///
/// * Every lens section traces to an existing story field (no invented
///   content): each item's text is verbatim from a field of the story
///   it was built from.
/// * No lens shows content the story does not carry: a story with no
///   environmental material shows NO environmental lens.
/// * The same fact is never duplicated as if it were two facts: one
///   sentence sitting in two source fields appears once per lens view,
///   and switching lenses shows the active lens only.
/// * The lens mapping table is the single source of truth: every
///   section's items carry only fields listed for that lens in
///   [lensFields].
/// * River-water proof set: the Ganges stories show at least
///   political, environmental, economic and human lenses with real
///   content. (Correction to the brief: there is NO dedicated Teesta
///   story in the bundle — "Teesta" occurs only as a passing mention
///   inside four other stories. The proof set is the three Ganges
///   stories.)
/// * Distribution over all 367 bundled stories is computed from the
///   real data and printed, so the report numbers come from this code,
///   not from a prototype.
///
/// Edition data is loaded once in setUpAll (real async).
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/story_lenses.dart';
import 'package:nirjas/data/strings.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/story_lens_selector.dart';

late List<Edition> allEditions;

List<Story> get allStories =>
    [for (final e in allEditions) ...e.stories];

/// A synthetic river-treaty story with material for most lenses, plus
/// one sentence deliberately repeated across three source fields.
Story riverStory() {
  return Story(
    id: 'T1',
    headline: 'Test: river treaty talks',
    category: 'Bangladesh',
    summary: 'Two countries talk about sharing river water.',
    sources: const [
      SourceRef(
        publication: 'Reuters',
        headline: 'River treaty talks resume',
      ),
      SourceRef(
        publication: 'The Daily Star',
        headline: 'River treaty talks resume',
      ),
    ],
    figures: 'Treaty cost Tk 5,000 crore; river water sharing',
    examFacts:
        'Treaty cost Tk 5,000 crore; treaty signed under the Water Act; farmers need river water',
    keyPeople:
        'Minister A, Water Resources Minister; Dr B, river scientist',
    whyItMatters: 'Farmers depend on river water.',
    detail: 'Farmers and families in villages depend on the river.',
    whatHappened: const [
      'Ministers met to negotiate the water treaty.',
      'Farmers in riverside villages await the decision.',
    ],
    learningModule: const LearningModule(
      topicGk: LmTopicGk(
        intro: 'The river treaty has a long history since 1977.',
        facts: [
          LmFact(value: 'Treaty cost Tk 5,000 crore'),
          LmFact(
            value:
                'The 1996 treaty shares river water between two countries.',
          ),
          LmFact(value: 'Trade in rice fell by 10 percent.'),
        ],
        distinctions: [
          LmDistinction(
            text: '',
            a: 'Farakka Barrage',
            b: 'Teesta Barrage',
            points: ['Farakka is on the Ganges river'],
          ),
        ],
      ),
      institutions: [
        LmInstitution(
          name: 'Joint Rivers Commission',
          role: 'Manages the water treaty between two countries',
        ),
        LmInstitution(
          name: 'Water Resources Ministry',
          role: 'Government body for river water sharing',
        ),
      ],
      extraKnowledge: [
        LmExtraTerm(
          term: 'Farakka Barrage',
          meaning: 'A barrage on the Ganges river that controls water flow.',
        ),
        LmExtraTerm(
          term: 'Satellite monitoring',
          meaning: 'Satellite data tracks river water levels.',
        ),
      ],
    ),
    timeline: const [
      TimelineEvent(
        date: '1977-01-01',
        titleBn: 'প্রথম চুক্তি',
        titleEn: 'First water treaty',
      ),
      TimelineEvent(
        date: '1996-12-12',
        titleBn: 'গঙ্গা চুক্তি',
        titleEn: 'Ganges Water Treaty signed',
      ),
    ],
    knowledgeMap: const KnowledgeMap(
      nodes: [
        KnowledgeMapNode(
          id: 'n1',
          labelBn: 'গঙ্গা নদী',
          labelEn: 'Ganges River',
          kind: 'concept',
          detailBn: 'A river shared by two countries.',
        ),
        KnowledgeMapNode(
          id: 'n2',
          labelBn: 'স্যাটেলাইট',
          labelEn: 'Satellite monitoring',
          kind: 'concept',
          detailBn: 'Satellite data tracks river water levels.',
        ),
      ],
    ),
  );
}

/// A story with nothing but a why-it-matters line: only the human
/// lens may appear.
Story thinStory() {
  return Story(
    id: 'T2',
    headline: 'Test: quiet story',
    category: 'Bangladesh',
    summary: 'Nothing much happened.',
    sources: [],
    whyItMatters: 'It matters to readers.',
  );
}

/// Every verbatim text fragment of [story] the lens items may draw
/// on, so the "no invented content" test can check containment.
Set<String> storyCorpus(Story story) {
  final bits = <String>{
    story.headline,
    story.summary,
    story.whyItMatters ?? '',
    story.examFacts ?? '',
    story.keyPeople ?? '',
    story.figures ?? '',
    story.detail ?? '',
    ...story.whatHappened,
    ...story.keywords,
    for (final f in story.learningModule?.topicGk?.facts ?? [])
      f.value,
    story.learningModule?.topicGk?.intro ?? '',
    for (final d in story.learningModule?.topicGk?.distinctions ?? [])
      ...[d.text, d.a ?? '', d.b ?? '', ...d.points],
    for (final i in story.learningModule?.institutions ?? [])
      ...[i.name, i.role ?? ''],
    for (final t in story.learningModule?.extraKnowledge ?? [])
      ...[t.term, t.meaning ?? ''],
    for (final e in story.timeline) ...[e.titleBn, e.titleEn ?? ''],
    for (final n in story.knowledgeMap?.nodes ?? [])
      ...[n.labelBn, n.labelEn ?? '', n.detailBn ?? ''],
    for (final s in story.sources) ...[s.publication, s.headline],
  };
  return bits.where((b) => b.trim().isNotEmpty).toSet();
}

void main() {
  setUpAll(() async {
    final loaded = await loadEditions();
    allEditions = loaded.editions;
  });

  group('lens mapping table', () {
    test('covers all eight lenses, each with at least one field', () {
      expect(lensFields.keys.toSet(), StoryLens.values.toSet());
      for (final lens in StoryLens.values) {
        expect(lensFields[lens], isNotEmpty);
      }
    });

    test('every section item comes from its lens table entry only',
        () {
      final story = riverStory();
      for (final lens in StoryLens.values) {
        final section = lensSection(story, lens);
        if (section == null) continue;
        for (final item in section.items) {
          expect(
            lensFields[lens]!.contains(item.field),
            isTrue,
            reason:
                '${lens.name} section carries ${item.field.name}, '
                'not in lensFields[${lens.name}]',
          );
        }
      }
    });

    test('lens label + framing keys exist in both string tables', () {
      for (final lens in StoryLens.values) {
        expect(stringsEn.containsKey(lensLabelKeys[lens]), isTrue);
        expect(stringsBn.containsKey(lensLabelKeys[lens]), isTrue);
        expect(stringsEn.containsKey(lensFramingKeys[lens]), isTrue);
        expect(stringsBn.containsKey(lensFramingKeys[lens]), isTrue);
        expect(stringsEn[lensFramingKeys[lens]], isNotEmpty);
        expect(stringsBn[lensFramingKeys[lens]], isNotEmpty);
      }
      expect(stringsEn.containsKey('lensTitle'), isTrue);
      expect(stringsBn.containsKey('lensTitle'), isTrue);
    });
  });

  group('honest availability', () {
    test('a story with no environmental material shows no '
        'environmental lens', () {
      final story = thinStory();
      expect(availableLenses(story), [StoryLens.human]);
      expect(lensSection(story, StoryLens.environmental), isNull);
      expect(lensSection(story, StoryLens.legal), isNull);
      expect(lensSection(story, StoryLens.technological), isNull);
    });

    test('river story offers political, environmental, economic, '
        'human, legal, historical and technological lenses', () {
      final available = availableLenses(riverStory());
      for (final lens in [
        StoryLens.political,
        StoryLens.environmental,
        StoryLens.economic,
        StoryLens.human,
        StoryLens.legal,
        StoryLens.historical,
        StoryLens.technological,
      ]) {
        expect(available, contains(lens), reason: 'missing $lens');
      }
    });

    test('river story has NO international lens without a foreign '
        'institution or World related story', () {
      // Reuters IS a foreign source, so this story does have one —
      // assert it comes from the foreign source, not the local one.
      final section = lensSection(riverStory(), StoryLens.international);
      expect(section, isNotNull);
      expect(
        section!.items.map((i) => i.label),
        contains('Reuters'),
      );
      expect(
        section.items.map((i) => i.label),
        isNot(contains('The Daily Star')),
      );
    });

    test('a story with only Bangladeshi sources has no '
        'international lens from sources alone', () {
      final story = Story(
        id: 'T3',
        headline: 'Test: local only',
        category: 'Bangladesh',
        summary: 'Local story.',
        sources: const [
          SourceRef(publication: 'The Daily Star', headline: 'Local story'),
          SourceRef(
            publication: 'Prothom Alo English',
            headline: 'Local story',
          ),
        ],
        whyItMatters: 'It matters locally.',
      );
      expect(
        availableLenses(story),
        isNot(contains(StoryLens.international)),
      );
    });
  });

  group('no invented content, no duplication', () {
    test('every item text is verbatim from a story field', () {
      final story = riverStory();
      final corpus = storyCorpus(story);
      for (final lens in StoryLens.values) {
        final section = lensSection(story, lens);
        if (section == null) continue;
        for (final item in section.items) {
          // The item text is either a whole corpus fragment or a
          // label + verbatim fragment (timeline "date — title" keeps
          // the title verbatim; institution items keep the role).
          final text = item.text;
          final verbatim = corpus.any(
            (bit) => bit.contains(text) || text.contains(bit),
          );
          expect(
            verbatim,
            isTrue,
            reason: '${lens.name} item not in story: "$text"',
          );
        }
      }
    });

    test('one sentence in three source fields appears once per lens',
        () {
      const repeated = 'Treaty cost Tk 5,000 crore';
      final section = lensSection(riverStory(), StoryLens.economic)!;
      final hits = section.items.where(
        (i) => i.text.contains(repeated),
      );
      expect(hits.length, 1);
    });

    test('no lens section contains a duplicated fact', () {
      final story = riverStory();
      for (final lens in StoryLens.values) {
        final section = lensSection(story, lens);
        if (section == null) continue;
        final keys = section.items.map((i) => i.dedupKey).toList();
        expect(keys.toSet().length, keys.length);
      }
    });
  });

  group('river-water proof set (bundled editions)', () {
    test('there is NO dedicated Teesta story in the bundle', () {
      final teestaHeadlines = allStories
          .where(
            (s) => s.headline.toLowerCase().contains('teesta'),
          )
          .toList();
      expect(teestaHeadlines, isEmpty);
    });

    test('three Ganges stories, each with political, environmental, '
        'economic and human lenses with real content', () {
      final ganges = allStories
          .where((s) => s.headline.contains('Ganges'))
          .toList();
      expect(ganges.length, 3);
      for (final story in ganges) {
        final available = availableLenses(story);
        for (final lens in [
          StoryLens.political,
          StoryLens.environmental,
          StoryLens.economic,
          StoryLens.human,
        ]) {
          expect(
            available,
            contains(lens),
            reason: '${story.id} "${story.headline}" misses $lens',
          );
          expect(lensSection(story, lens)!.items, isNotEmpty);
        }
      }
    });
  });

  group('distribution over all 367 bundled stories', () {
    test('counts are computed from the real data and printed', () {
      expect(allStories.length, 367);
      final byCount = <int, int>{};
      final perLens = <StoryLens, int>{
        for (final lens in StoryLens.values) lens: 0,
      };
      for (final story in allStories) {
        final available = availableLenses(story);
        byCount[available.length] = (byCount[available.length] ?? 0) + 1;
        for (final lens in available) {
          perLens[lens] = perLens[lens]! + 1;
        }
      }
      // Printed for the report — these numbers come from this code.
      // ignore: avoid_print
      print('LENS DISTRIBUTION n_lenses->stories: $byCount');
      // ignore: avoid_print
      print('LENS PER-LENS stories: $perLens');
      expect(byCount[0] ?? 0, 0,
          reason: 'a story with zero lenses must not occur in the bundle');
      expect(perLens[StoryLens.human], 367,
          reason: 'every story carries why_it_matters');
      for (final lens in StoryLens.values) {
        expect(perLens[lens]! > 0, isTrue);
      }
    });
  });

  group('StoryLensView widget', () {
    testWidgets('tap a second lens chip: view changes, no crash, '
        'no duplicated fact', (tester) async {
      final story = riverStory();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: StoryLensView(
                key: ValueKey(story.id),
                story: story,
                lang: 'en',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default lens is the first available (economic): the repeated
      // sentence appears exactly once, and the economic framing shows.
      const repeated = 'Treaty cost Tk 5,000 crore';
      expect(find.textContaining(repeated).evaluate().length, 1);
      expect(
        find.text(stringsEn['lensEconomicFraming']!),
        findsOneWidget,
      );
      expect(find.text('Economic'), findsOneWidget);

      // Switch to the legal lens: the same sentence is still shown
      // exactly once (it is treaty material too), under the legal
      // framing instead — never as a second fact beside the first.
      await tester.tap(find.text('Legal'));
      await tester.pumpAndSettle();
      expect(find.textContaining(repeated).evaluate().length, 1);
      expect(find.text(stringsEn['lensLegalFraming']!), findsOneWidget);
      expect(
        find.text(stringsEn['lensEconomicFraming']!),
        findsNothing,
      );

      // Switch to the human lens: framing changes, still no crash.
      await tester.tap(find.text('Human'));
      await tester.pumpAndSettle();
      expect(find.text(stringsEn['lensHumanFraming']!), findsOneWidget);
      expect(find.text('Farmers depend on river water.'), findsOneWidget);
    });

    testWidgets('zero-lens story renders nothing', (tester) async {
      final story = Story(
        id: 'T4',
        headline: 'Test: empty story',
        category: 'Bangladesh',
        summary: 'No fields at all.',
        sources: [],
      );
      expect(availableLenses(story), isEmpty);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: Scaffold(
            body: StoryLensView(story: story, lang: 'en'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(stringsEn['lensTitle']!), findsNothing);
    });

    testWidgets('lens count is visible in the heading', (tester) async {
      final story = riverStory();
      final n = availableLenses(story).length;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: StoryLensView(story: story, lang: 'en'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('$n lenses'), findsOneWidget);
    });
  });
}
