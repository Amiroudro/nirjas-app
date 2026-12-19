/// STORY DNA tests (Rudro, 2026-11-27 01:22).
///
/// * Pure-model tests with hand-built stories: every section traces
///   to an existing field or a verified new field; a story with no
///   unresolved item / no consequence / no related story says so
///   plainly (empty lists) instead of inventing one.
/// * Bundle coverage test over the real 26 bundled editions (367
///   stories): per-section coverage counts, exact where the data
///   was verified by hand (unresolved 5, consequences 19,
///   Living-Facts-touched 5), plus the rule that every shown
///   source link has a URL and related stories exclude the story
///   itself and run most-recent-first.
/// * Widget tests: the seven sections render in order, the
///   plain-language empty lines appear, and a linked involved item
///   renders as a link chip while an unlinked one renders plain.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/link_index.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/story_dna.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/story_dna_sections.dart';

Story _story({
  String id = 'CA01',
  String summary = 'The government raised the minimum wage.',
  String? oneLiner,
  String? keyPeople,
  String? figures,
  List<String> whatHappened = const [],
  List<String> keywords = const [],
  String? detail,
  String? whyItMatters,
  List<SourceRef> sources = const [],
  LearningModule? learningModule,
  List<TimelineEvent> timeline = const [],
  KnowledgeMap? knowledgeMap,
}) {
  return Story(
    id: id,
    headline: 'Test headline',
    category: 'Economy & Banking',
    summary: summary,
    keyPeople: keyPeople,
    figures: figures,
    sources: sources,
    oneLiner: oneLiner,
    whatHappened: whatHappened,
    keywords: keywords,
    detail: detail,
    whyItMatters: whyItMatters,
    learningModule: learningModule,
    timeline: timeline,
    knowledgeMap: knowledgeMap,
  );
}

SourceRef _src(String publication, [String? url]) => SourceRef(
      publication: publication,
      headline: 'Test report',
      url: url ?? 'https://example.com/article',
    );

Edition _edition(String date, List<Story> stories) => Edition(
      date: date,
      stories: stories,
      words: const [],
      revisionWords: const [],
      phrases: const [],
      mcqs: const [],
      sources: const [],
      counts: const {},
    );

void main() {
  group('StoryDna derivation', () {
    test('§1 one-liner passes through; missing one-liner is null', () {
      final withOne = _story(
        oneLiner: 'The wage board raised the minimum wage.',
      );
      final dna = StoryDna.fromStory(
        story: withOne,
        edition: _edition('2026-11-26', [withOne]),
      );
      expect(dna.oneLiner, 'The wage board raised the minimum wage.');
      expect(dna.hasOneLiner, isTrue);

      final withoutOne = _story();
      final dna2 = StoryDna.fromStory(
        story: withoutOne,
        edition: _edition('2026-11-26', [withoutOne]),
      );
      expect(dna2.oneLiner, isNull);
      expect(dna2.hasOneLiner, isFalse);
    });

    test('§2 involved contains only entities present in source fields',
        () {
      final story = _story(
        keyPeople: 'Ayesha Khan, Finance Minister; Rahim Uddin, labour leader',
        figures: 'Tk 12,500; 32.8%',
        learningModule: LearningModule.fromJson({
          'institutions': [
            {'name': 'Bangladesh Bank', 'role': 'Central bank'},
          ],
          'verified_facts': [
            {'label': 'Wage', 'value': 'Tk 12,500 a month.'},
          ],
        }),
        timeline: [
          TimelineEvent.fromJson({
            'date': '2026-11-01',
            'title_bn': 'Wage board formed',
            'people': ['Ayesha Khan'],
            'places': ['Gazipur'],
          }),
        ],
        knowledgeMap: KnowledgeMap.fromJson({
          'nodes': [
            {
              'id': 'n1',
              'label_bn': 'minimum wage',
              'kind': 'concept',
            },
            {
              'id': 'n2',
              'label_bn': 'Bangladesh Bank',
              'kind': 'institution',
            },
          ],
          'edges': [],
        }),
      );
      final dna = StoryDna.fromStory(
        story: story,
        edition: _edition('2026-11-26', [story]),
      );
      final labels = dna.involved.map((i) => i.label).toSet();
      expect(labels, contains('Ayesha Khan'));
      expect(labels, contains('Rahim Uddin'));
      expect(labels, contains('Bangladesh Bank'));
      expect(labels, contains('Gazipur'));
      expect(labels, contains('minimum wage'));
      expect(labels, contains('Tk 12,500'));
      expect(labels, contains('32.8%'));
      // No document item is invented: there is no structured
      // documents field, so nothing document-like appears.
      expect(
        dna.involved.any((i) => i.label.toLowerCase().contains('document')),
        isFalse,
      );
      // Deduped: Bangladesh Bank appears once (module + map node).
      expect(
        dna.involved.where((i) => i.label == 'Bangladesh Bank').length,
        1,
      );
      // The person's role travels with the item.
      final ayesha = dna.involved.firstWhere((i) => i.label == 'Ayesha Khan');
      expect(ayesha.detail, contains('Finance Minister'));
      // Figures never link anywhere.
      final figure =
          dna.involved.firstWhere((i) => i.kind == DnaInvolvedKind.figure);
      expect(figure.target, isNull);
    });

    test('§2 with no source fields the involved list is empty, not faked',
        () {
      final story = _story();
      final dna = StoryDna.fromStory(
        story: story,
        edition: _edition('2026-11-26', [story]),
      );
      expect(dna.involved, isEmpty);
      expect(dna.hasInvolved, isFalse);
    });

    test('§3 sequence: first bullet first, rest next, timeline dated',
        () {
      final story = _story(
        whatHappened: [
          'The board was formed on 1 November.',
          'Workers protested in Gazipur.',
          'The wage was announced on 25 November.',
        ],
        timeline: [
          TimelineEvent.fromJson({
            'date': '2026-10-20',
            'title_bn': 'Demand raised',
          }),
        ],
      );
      final dna = StoryDna.fromStory(
        story: story,
        edition: _edition('2026-11-26', [story]),
      );
      expect(dna.firstSteps, ['The board was formed on 1 November.']);
      expect(dna.nextSteps.length, 3);
      expect(dna.nextSteps[0], 'Workers protested in Gazipur.');
      expect(dna.nextSteps[2], contains('2026-10-20'));
    });

    test('§3 unresolved: marker sentence quoted verbatim; none → empty',
        () {
      final pending = _story(
        summary:
            'A draft amendment to the Bangladesh Bank Order 1972 remains pending, and dual control continues.',
      );
      final dna = StoryDna.fromStory(
        story: pending,
        edition: _edition('2026-11-01', [pending]),
      );
      expect(dna.unresolved.length, 1);
      expect(
        dna.unresolved.first.sentence,
        contains('remains pending'),
      );

      final plain = _story(
        summary: 'The government raised the minimum wage to Tk 17,000.',
      );
      final dna2 = StoryDna.fromStory(
        story: plain,
        edition: _edition('2026-11-26', [plain]),
      );
      expect(dna2.unresolved, isEmpty);
      expect(dna2.hasUnresolved, isFalse);
    });

    test('§6 consequences: source-stated effect quoted; bare modal is not',
        () {
      final effect = _story(
        summary:
            'Exporters warned that rising costs and unrest could undermine growth.',
      );
      final dna = StoryDna.fromStory(
        story: effect,
        edition: _edition('2026-11-02', [effect]),
      );
      expect(dna.consequences.length, 1);
      expect(dna.consequences.first.sentence, contains('could undermine'));

      // "would not be repeated" is a warning about the past, not a
      // consequence — a bare modal with no effect verb must not
      // count.
      final warning = _story(
        summary:
            'The chair warned the extension was exceptional and would not be repeated.',
      );
      final dna2 = StoryDna.fromStory(
        story: warning,
        edition: _edition('2026-11-01', [warning]),
      );
      expect(dna2.consequences, isEmpty);

      final plain = _story(summary: 'The wage is Tk 17,000 a month.');
      final dna3 = StoryDna.fromStory(
        story: plain,
        edition: _edition('2026-11-26', [plain]),
      );
      expect(dna3.consequences, isEmpty);
      expect(dna3.hasConsequences, isFalse);
    });

    test('§5 evidence keeps every source; a source without URL has no link',
        () {
      final story = _story(sources: [
        _src('Daily Star'),
        const SourceRef(publication: 'Prothom Alo', headline: 'Report'),
      ]);
      final dna = StoryDna.fromStory(
        story: story,
        edition: _edition('2026-11-26', [story]),
      );
      expect(dna.evidence.length, 2);
      expect(dna.evidence[0].hasUrl, isTrue);
      expect(dna.evidence[1].hasUrl, isFalse);
    });

    test('§7 last-updated defaults to the edition date', () {
      final story = _story();
      final dna = StoryDna.fromStory(
        story: story,
        edition: _edition('2026-11-26', [story]),
      );
      expect(dna.lastUpdated.date, '2026-11-26');
      expect(dna.lastUpdated.isLivingFactsUpdate, isFalse);
      expect(dna.lastUpdated.oldEntry, isNull);
      expect(dna.lastUpdated.newEntry, isNull);
    });

    test('§7 last-updated changes only with a real Living Facts update',
        () {
      final oldEntry = FactLedgerEntry.fromJson({
        'id': 'garment-min-wage-v1',
        'topic': 'Garment minimum wage',
        'claim_bn': 'পোশাক শ্রমিকদের ন্যূনতম মজুরি মাসে ১২,৫০০ টাকা।',
        'claim_en':
            "The garment workers' minimum wage is Tk 12,500 a month.",
        'as_of': '2026-11-04',
        'source': 'https://example.com/old',
        'volatile': true,
        'superseded': true,
        'replaced_by': 'garment-min-wage-v2',
        'match_tokens': ['12500', '12,500', '১২,৫০০'],
      });
      final newEntry = FactLedgerEntry.fromJson({
        'id': 'garment-min-wage-v2',
        'topic': 'Garment minimum wage',
        'claim_bn': 'পোশাক শ্রমিকদের ন্যূনতম মজুরি মাসে ১৭,০০০ টাকা।',
        'claim_en':
            "The garment workers' minimum wage is Tk 17,000 a month.",
        'as_of': '2026-11-25',
        'source': 'https://example.com/new',
        'volatile': true,
        'version': 2,
        'match_tokens': ['17000'],
      });
      final ledger = [oldEntry, newEntry];

      final touched = _story(
        summary: 'The garment minimum wage is Tk 12,500 a month.',
      );
      final dna = StoryDna.fromStory(
        story: touched,
        edition: _edition('2026-11-03', [touched]),
        ledgerEntries: ledger,
      );
      expect(dna.lastUpdated.date, '2026-11-25');
      expect(dna.lastUpdated.isLivingFactsUpdate, isTrue);
      expect(dna.lastUpdated.oldEntry?.id, 'garment-min-wage-v1');
      expect(dna.lastUpdated.newEntry?.id, 'garment-min-wage-v2');

      // Same ledger, story without the old value: edition date.
      final untouched = _story(
        summary: 'The garment minimum wage is Tk 17,000 a month.',
      );
      final dna2 = StoryDna.fromStory(
        story: untouched,
        edition: _edition('2026-11-26', [untouched]),
        ledgerEntries: ledger,
      );
      expect(dna2.lastUpdated.date, '2026-11-26');
      expect(dna2.lastUpdated.isLivingFactsUpdate, isFalse);
    });

    test('§4 related excludes the story itself and runs newest first',
        () {
      final oldStory = _story(
        id: 'CA01',
        summary: 'Old wage story.',
        keywords: ['wage'],
      );
      final midStory = _story(
        id: 'CA02',
        summary: 'Mid wage story.',
        keywords: ['wage'],
      );
      final current = _story(
        id: 'CA01',
        summary: 'New wage story.',
        keywords: ['wage'],
      );
      final editions = [
        _edition('2026-11-01', [oldStory]),
        _edition('2026-11-10', [midStory]),
        _edition('2026-11-26', [current]),
      ];
      final index = LinkIndex.fromEditions(editions);
      final dna = StoryDna.fromStory(
        story: current,
        edition: editions[2],
        linkIndex: index,
      );
      expect(dna.related, isNotEmpty);
      expect(
        dna.related.any((r) =>
            r.edition.date == '2026-11-26' && r.story.id == 'CA01'),
        isFalse,
      );
      final dates = dna.related.map((r) => r.edition.date).toList();
      expect(dates, orderedEquals(dates.toList()..sort((a, b) => b.compareTo(a))));
      expect(dna.related.length, lessThanOrEqualTo(5));
    });

    test('§4 without an index there are no related stories, not guesses',
        () {
      final story = _story(keywords: ['wage']);
      final dna = StoryDna.fromStory(
        story: story,
        edition: _edition('2026-11-26', [story]),
      );
      expect(dna.related, isEmpty);
    });

    test('slot entry points: chain needs topic-GK, capsule needs fields',
        () {
      final withGk = Story.fromJson({
        'id': 'CA01',
        'headline': 'Test headline',
        'category': 'Economy & Banking',
        'summary': 'The government raised the minimum wage.',
        'sources': [],
        'syllabus_topic': 'Bangladesh Affairs',
        'learning_module': {
          'topic_gk': {
            'intro': 'The wage board sets pay.',
            'facts': [],
          },
        },
      });
      final dna = StoryDna.fromStory(
        story: withGk,
        edition: _edition('2026-11-26', [withGk]),
      );
      expect(dna.chainAvailable, isTrue);
      expect(dna.capsuleAvailable, isTrue);

      final bare = _story();
      final dna2 = StoryDna.fromStory(
        story: bare,
        edition: _edition('2026-11-26', [bare]),
      );
      expect(dna2.chainAvailable, isFalse);
      expect(dna2.capsuleAvailable, isFalse);
    });
  });

  group('StoryDna bundle coverage (26 editions, 367 stories)', () {
    late List<Edition> editions;
    late LinkIndex index;
    late List<FactLedgerEntry> ledger;

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final result = await loadEditions();
      editions = result.editions;
      index = LinkIndex.fromEditions(editions);
      final ledgerRaw = await rootBundle.loadString('assets/fact-ledger.json');
      final ledgerJson = jsonDecode(ledgerRaw) as Map<String, dynamic>;
      ledger = [
        for (final e in (ledgerJson['entries'] as List))
          FactLedgerEntry.fromJson(e as Map<String, dynamic>),
      ];
    });

    test('every section traces to a field; counts are as verified', () {
      var total = 0;
      var oneLiner = 0;
      var involved = 0;
      var sequence = 0;
      var related = 0;
      var evidenceWithUrl = 0;
      var evidenceTotal = 0;
      var unresolved = 0;
      var consequences = 0;
      var livingFactsTouched = 0;
      var complete = 0;
      var chainAvailable = 0;
      var capsuleAvailable = 0;
      final unresolvedKeys = <String>[];
      final consequenceKeys = <String>[];
      final touchedKeys = <String>[];

      for (final edition in editions) {
        for (final story in edition.stories) {
          total++;
          final dna = StoryDna.fromStory(
            story: story,
            edition: edition,
            linkIndex: index,
            ledgerEntries: ledger,
          );
          if (dna.hasOneLiner) oneLiner++;
          if (dna.hasInvolved) involved++;
          if (dna.hasSequence) sequence++;
          if (dna.hasRelated) related++;
          if (dna.hasUnresolved) {
            unresolved++;
            unresolvedKeys.add('${edition.date}:${story.id}');
          }
          if (dna.hasConsequences) {
            consequences++;
            consequenceKeys.add('${edition.date}:${story.id}');
          }
          if (dna.lastUpdated.isLivingFactsUpdate) {
            livingFactsTouched++;
            touchedKeys.add('${edition.date}:${story.id}');
          }
          if (dna.isComplete) complete++;
          if (dna.chainAvailable) chainAvailable++;
          if (dna.capsuleAvailable) capsuleAvailable++;
          for (final e in dna.evidence) {
            evidenceTotal++;
            if (e.hasUrl) evidenceWithUrl++;
          }
          // Related stories never include the story itself.
          expect(
            dna.related.any((r) =>
                r.edition.date == edition.date && r.story.id == story.id),
            isFalse,
          );
          // Related stories run most-recent-first.
          final dates = dna.related.map((r) => r.edition.date).toList();
          expect(
            dates,
            orderedEquals(dates.toList()..sort((a, b) => b.compareTo(a))),
          );
        }
      }

      // Coverage report (printed for the builder's report-back).
      // ignore: avoid_print
      print('DNA COVERAGE total=$total oneLiner=$oneLiner '
          'involved=$involved sequence=$sequence related=$related '
          'evidence=$evidenceWithUrl/$evidenceTotal '
          'unresolved=$unresolved consequences=$consequences '
          'livingFactsTouched=$livingFactsTouched complete=$complete '
          'chainAvailable=$chainAvailable capsuleAvailable=$capsuleAvailable');
      // ignore: avoid_print
      print('DNA UNRESOLVED $unresolvedKeys');
      // ignore: avoid_print
      print('DNA CONSEQUENCES $consequenceKeys');
      // ignore: avoid_print
      print('DNA LIVING-FACTS-TOUCHED $touchedKeys');

      expect(total, 367);
      expect(oneLiner, 367);
      // Every story has a `figures` field, so §2 is never empty.
      expect(involved, 367);
      expect(sequence, 366);
      expect(related, greaterThan(300));
      expect(evidenceWithUrl, evidenceTotal);
      expect(evidenceTotal, greaterThan(0));
      expect(unresolved, 5);
      // 19 from the story text + 3 from timeline titles the
      // first count missed (e.g. "winter chill likely to
      // increase", "TCB set to boost…") — all three verified as
      // genuine source-stated expectations.
      expect(consequences, 22);
      expect(livingFactsTouched, 5);
      // Complete DNA is strict: it needs an unresolved item AND a
      // consequence AND related stories — and no story has both
      // an unresolved item and a consequence, so complete is 0.
      // That is the honest result, not a bug: most DNA is thin.
      expect(complete, 0);
      // 323 stories have topic-GK material a chain can use; no
      // bundled story carries Exam Capsule fields yet.
      expect(chainAvailable, 323);
      expect(capsuleAvailable, 0);
    });
  });

  group('StoryDna widgets', () {
    testWidgets('seven sections render in order; empty lines say so plainly',
        (tester) async {
      final story = _story(
        oneLiner: 'The wage board raised the minimum wage.',
        summary: 'The government raised the minimum wage to Tk 17,000.',
        keyPeople: 'Ayesha Khan, Finance Minister',
        figures: 'Tk 17,000',
        whatHappened: ['The board was formed on 1 November.'],
        sources: [_src('Daily Star')],
      );
      final edition = _edition('2026-11-26', [story]);
      final dna = StoryDna.fromStory(story: story, edition: edition);
      final state = AppState();
      await tester.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: StoryDnaSections(
              dna: dna,
              edition: edition,
              story: story,
              state: state,
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      final titles = [
        'The event in one sentence',
        'Who and what is involved',
        'What happened: first, next, still unresolved',
        'Related previous stories',
        'Direct evidence and source links',
        'Likely consequences',
        'Last updated',
      ];
      var lastOffset = -1.0;
      for (final title in titles) {
        final finder = find.text(title);
        expect(finder, findsOneWidget);
        final offset = tester.getTopLeft(finder).dy;
        expect(offset, greaterThan(lastOffset));
        lastOffset = offset;
      }
      expect(find.text('The wage board raised the minimum wage.'),
          findsOneWidget);
      // No unresolved item and no consequence in this story: the
      // plain-language lines appear, nothing invented.
      expect(find.text('The sources state nothing unresolved.'),
          findsOneWidget);
      expect(find.text('No source states a consequence.'), findsOneWidget);
      expect(find.text('No related previous stories in the bundled editions.'),
          findsOneWidget);
      // Edition date is the last-updated value — formatted, never
      // the raw ISO date (phase4 date fix, 2026-11-27). This test
      // uses a fresh AppState, which defaults to English.
      expect(find.text('26 November 2026'), findsWidgets);
      expect(find.text('Edition date'), findsOneWidget);
    });

    testWidgets('linked involved item is a chip; unlinked item is plain',
        (tester) async {
      final other = _story(
        id: 'CA02',
        summary: 'Older wage story.',
        keyPeople: 'Ayesha Khan, Finance Minister',
      );
      final story = _story(
        keyPeople: 'Ayesha Khan, Finance Minister',
        figures: 'Tk 17,000',
        sources: [_src('Daily Star')],
      );
      final editions = [
        _edition('2026-11-01', [other]),
        _edition('2026-11-26', [story]),
      ];
      final index = LinkIndex.fromEditions(editions);
      final dna = StoryDna.fromStory(
        story: story,
        edition: editions[1],
        linkIndex: index,
      );
      final ayesha =
          dna.involved.firstWhere((i) => i.label == 'Ayesha Khan');
      expect(ayesha.target, isNotNull);
      final figure =
          dna.involved.firstWhere((i) => i.kind == DnaInvolvedKind.figure);
      expect(figure.target, isNull);

      final state = AppState();
      await tester.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: StoryDnaSections(
              dna: dna,
              edition: editions[1],
              story: story,
              state: state,
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Ayesha Khan'), findsOneWidget);
      expect(find.text('Tk 17,000'), findsOneWidget);
    });

    testWidgets('Living Facts update shows the badge, not just a date',
        (tester) async {
      final oldEntry = FactLedgerEntry.fromJson({
        'id': 'garment-min-wage-v1',
        'topic': 'Garment minimum wage',
        'claim_bn': 'পোশাক শ্রমিকদের ন্যূনতম মজুরি মাসে ১২,৫০০ টাকা।',
        'claim_en':
            "The garment workers' minimum wage is Tk 12,500 a month.",
        'as_of': '2026-11-04',
        'source': 'https://example.com/old',
        'volatile': true,
        'superseded': true,
        'replaced_by': 'garment-min-wage-v2',
        'match_tokens': ['12500'],
      });
      final newEntry = FactLedgerEntry.fromJson({
        'id': 'garment-min-wage-v2',
        'topic': 'Garment minimum wage',
        'claim_bn': 'পোশাক শ্রমিকদের ন্যূনতম মজুরি মাসে ১৭,০০০ টাকা।',
        'claim_en':
            "The garment workers' minimum wage is Tk 17,000 a month.",
        'as_of': '2026-11-25',
        'source': 'https://example.com/new',
        'volatile': true,
        'version': 2,
        'match_tokens': ['17000'],
      });
      final story = _story(
        summary: 'The garment minimum wage is Tk 12,500 a month.',
        sources: [_src('Daily Star')],
      );
      final edition = _edition('2026-11-03', [story]);
      final dna = StoryDna.fromStory(
        story: story,
        edition: edition,
        ledgerEntries: [oldEntry, newEntry],
      );
      final state = AppState();
      await tester.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: StoryDnaSections(
              dna: dna,
              edition: edition,
              story: story,
              state: state,
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      // The replacement's as-of date, formatted, never raw ISO
      // (phase4 date fix, 2026-11-27); fresh AppState is English.
      // The badge embeds the same date in a longer line, so the
      // exact-match finder sees only the section date here.
      expect(find.text('25 November 2026'), findsOneWidget);
      expect(find.text('Updated by a Living Facts correction'),
          findsOneWidget);
      expect(find.text('Updated'), findsOneWidget);
    });
  });
}
