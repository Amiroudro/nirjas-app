/// Memory Bridge (Rudro, 2026-11-27 01:30).
///
/// Data tests run the pure finder over synthetic editions (exact,
/// deterministic) and over the bundled archive (26 editions, 367
/// stories) with a two-week sample read history, and check the
/// honest invariants: a bridge appears only when a previously-read
/// related story exists; every named reason names its shared
/// value; every contradiction carries its source; no read history
/// leaves the device (only SharedPreferences keys); dismissing
/// hides the card for that story on reopen, across AppState
/// instances; the bridge works in both directions; the read date
/// is recorded on mark-read and shown relatively, with "you read
/// this before" when no date exists. Widget tests pump the card
/// for a bridge with a date, one without, and a dismissed one.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/link_index.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/memory_bridge.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/memory_bridge_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

late List<Edition> allEditions;
late LinkIndex index;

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

KnowledgeMapNode _node(String label, String kind) => KnowledgeMapNode(
      id: label,
      labelBn: label,
      labelEn: label,
      kind: kind,
    );

TimelineEvent _event(
  String date, {
  String title = 'Event',
  List<String> places = const [],
  List<String> linkedStoryIds = const [],
}) =>
    TimelineEvent(
      date: date,
      titleBn: title,
      titleEn: title,
      places: places,
      linkedStoryIds: linkedStoryIds,
    );

Story _fakeStory({
  required String id,
  required String headline,
  String category = 'Economy & Banking',
  String summary = '',
  List<String> keywords = const [],
  String? figures,
  List<String> whatHappened = const [],
  String? oneLiner,
  List<TimelineEvent> timeline = const [],
  List<StoryViewpoint> viewpoints = const [],
  OpinionComparison? opinionComparison,
  KnowledgeMap? knowledgeMap,
}) {
  return Story(
    id: id,
    headline: headline,
    category: category,
    summary: summary,
    sources: const [],
    keywords: keywords,
    figures: figures,
    whatHappened: whatHappened,
    oneLiner: oneLiner,
    timeline: timeline,
    viewpoints: viewpoints,
    opinionComparison: opinionComparison,
    knowledgeMap: knowledgeMap,
  );
}

Edition _fakeEdition(String date, List<Story> stories) {
  return Edition(
    date: date,
    stories: stories,
    words: const [],
    revisionWords: const [],
    phrases: const [],
    mcqs: const [],
    sources: const [],
    counts: const {},
  );
}

StoryViewpoint _viewpoint(String publication, String stance) =>
    StoryViewpoint(
      publication: publication,
      stanceBn: stance,
      summaryBn: stance,
    );

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    final result = await loadEditions();
    allEditions = result.editions;
    index = LinkIndex.fromEditions(allEditions);
  });

  group('no bridge without a previously-read related story', () {
    test('empty read history -> null', () {
      final editions = [
        _fakeEdition('2026-11-01', [
          _fakeStory(
            id: 'CA01',
            headline: 'Wage board meets',
            keywords: ['garment'],
          ),
        ]),
      ];
      final finder = MemoryBridgeFinder(
        index: LinkIndex.fromEditions(editions),
        editions: editions,
      );
      expect(
        finder.find(
          edition: editions.first,
          story: editions.first.stories.first,
          readStories: const {},
          readDates: const {},
        ),
        isNull,
      );
    });

    test('read stories exist but nothing related -> null', () {
      final old = _fakeStory(
        id: 'CA01',
        headline: 'Dengue cases rise in Dhaka',
        keywords: ['dengue'],
      );
      final current = _fakeStory(
        id: 'CA02',
        headline: 'COP31 talks open',
        keywords: ['climate'],
      );
      final editions = [
        _fakeEdition('2026-11-01', [old]),
        _fakeEdition('2026-11-02', [current]),
      ];
      final finder = MemoryBridgeFinder(
        index: LinkIndex.fromEditions(editions),
        editions: editions,
      );
      expect(
        finder.find(
          edition: editions[1],
          story: current,
          readStories: {'2026-11-01:CA01'},
          readDates: const {},
        ),
        isNull,
      );
    });

    test('a story never bridges to itself', () {
      final story = _fakeStory(
        id: 'CA01',
        headline: 'Wage board meets',
        keywords: ['garment'],
      );
      final editions = [_fakeEdition('2026-11-01', [story])];
      final finder = MemoryBridgeFinder(
        index: LinkIndex.fromEditions(editions),
        editions: editions,
      );
      expect(
        finder.find(
          edition: editions.first,
          story: story,
          readStories: {'2026-11-01:CA01'},
          readDates: const {},
        ),
        isNull,
      );
    });

    test('a dismissed bridge stays hidden', () async {
      final state = await freshState();
      final old = _fakeStory(
        id: 'CA01',
        headline: 'Wage board meets',
        keywords: ['garment'],
      );
      final current = _fakeStory(
        id: 'CA02',
        headline: 'Wage board sets new pay',
        keywords: ['garment'],
      );
      final editions = [
        _fakeEdition('2026-11-01', [old]),
        _fakeEdition('2026-11-02', [current]),
      ];
      final finder = MemoryBridgeFinder(
        index: LinkIndex.fromEditions(editions),
        editions: editions,
      );
      final before = finder.find(
        edition: editions[1],
        story: current,
        readStories: {'2026-11-01:CA01'},
        readDates: const {},
      );
      expect(before, isNotNull);
      await state.dismissBridge('2026-11-02', 'CA02');
      expect(state.isBridgeDismissed('2026-11-02', 'CA02'), isTrue);
      expect(
        finder.find(
          edition: editions[1],
          story: current,
          readStories: {'2026-11-01:CA01'},
          readDates: const {},
          dismissedBridges: state.dismissedBridges,
        ),
        isNull,
      );
    });
  });

  group('named link reasons', () {
    test('same institution names the institution', () {
      final km = KnowledgeMap(nodes: [
        _node('Bangladesh Bank', 'institution'),
      ]);
      final old = _fakeStory(
        id: 'CA01',
        headline: 'Bangladesh Bank tightens policy',
        knowledgeMap: km,
      );
      final current = _fakeStory(
        id: 'CA02',
        headline: 'Bangladesh Bank cuts rate',
        knowledgeMap: km,
      );
      final editions = [
        _fakeEdition('2026-11-01', [old]),
        _fakeEdition('2026-11-02', [current]),
      ];
      final bridge = MemoryBridgeFinder(
        index: LinkIndex.fromEditions(editions),
        editions: editions,
      ).find(
        edition: editions[1],
        story: current,
        readStories: {'2026-11-01:CA01'},
        readDates: const {},
      );
      expect(bridge, isNotNull);
      expect(bridge!.reason, MemoryBridgeReason.institution);
      expect(bridge.sharedValue, 'Bangladesh Bank');
      expect(bridge.oldStory.key, '2026-11-01:CA01');
    });

    test('same country names the country', () {
      final old = _fakeStory(
        id: 'CA01',
        headline: 'India signs trade deal',
        timeline: [_event('2026-11-01', places: ['ভারত'])],
      );
      final current = _fakeStory(
        id: 'CA02',
        headline: 'India elections loom',
        timeline: [_event('2026-11-02', places: ['ভারত'])],
      );
      final editions = [
        _fakeEdition('2026-11-01', [old]),
        _fakeEdition('2026-11-02', [current]),
      ];
      final bridge = MemoryBridgeFinder(
        index: LinkIndex.fromEditions(editions),
        editions: editions,
      ).find(
        edition: editions[1],
        story: current,
        readStories: {'2026-11-01:CA01'},
        readDates: const {},
      );
      expect(bridge, isNotNull);
      expect(bridge!.reason, MemoryBridgeReason.country);
      expect(bridge.sharedValue, 'ভারত');
    });

    test('same policy names the shared topic', () {
      final old = _fakeStory(
        id: 'CA01',
        headline: 'Garment orders rebound',
        keywords: ['garment'],
      );
      final current = _fakeStory(
        id: 'CA02',
        headline: 'Garment exports rise',
        keywords: ['garment'],
      );
      final editions = [
        _fakeEdition('2026-11-01', [old]),
        _fakeEdition('2026-11-02', [current]),
      ];
      final bridge = MemoryBridgeFinder(
        index: LinkIndex.fromEditions(editions),
        editions: editions,
      ).find(
        edition: editions[1],
        story: current,
        readStories: {'2026-11-01:CA01'},
        readDates: const {},
      );
      expect(bridge, isNotNull);
      expect(bridge!.reason, MemoryBridgeReason.policy);
      expect(bridge.sharedValue, 'garment');
    });

    test('a shared concept node is a policy link, not a bare category',
        () {
      final km = KnowledgeMap(nodes: [_node('Living wage', 'concept')]);
      final old = _fakeStory(
        id: 'CA01',
        headline: 'Living wage debate grows',
        knowledgeMap: km,
      );
      final current = _fakeStory(
        id: 'CA02',
        headline: 'Living wage talks stall',
        knowledgeMap: km,
      );
      final editions = [
        _fakeEdition('2026-11-01', [old]),
        _fakeEdition('2026-11-02', [current]),
      ];
      final bridge = MemoryBridgeFinder(
        index: LinkIndex.fromEditions(editions),
        editions: editions,
      ).find(
        edition: editions[1],
        story: current,
        readStories: {'2026-11-01:CA01'},
        readDates: const {},
      );
      expect(bridge, isNotNull);
      expect(bridge!.reason, MemoryBridgeReason.policy);
      expect(bridge.sharedValue, 'Living wage');
    });

    test('too-broad links never bridge: shared "bangladesh" alone',
        () {
      // 'bangladesh' is a stopword AND over the 20-story cap, so
      // two stories sharing only it must not bridge.
      final old = _fakeStory(
        id: 'CA01',
        headline: 'Something happens in Bangladesh',
        keywords: ['bangladesh'],
      );
      final current = _fakeStory(
        id: 'CA02',
        headline: 'Something else happens in Bangladesh',
        keywords: ['bangladesh'],
      );
      final editions = [
        _fakeEdition('2026-11-01', [old]),
        _fakeEdition('2026-11-02', [current]),
      ];
      final bridge = MemoryBridgeFinder(
        index: LinkIndex.fromEditions(editions),
        editions: editions,
      ).find(
        edition: editions[1],
        story: current,
        readStories: {'2026-11-01:CA01'},
        readDates: const {},
      );
      expect(bridge, isNull);
    });
  });

  group('continuation and consequence', () {
    test('continuation: timeline names the old story; change is verbatim',
        () {
      final old = _fakeStory(
        id: 'CA01',
        headline: 'Wage board meets workers',
        keywords: ['garment'],
      );
      final current = _fakeStory(
        id: 'CA02',
        headline: 'Wage board sets Tk 17,000',
        keywords: ['garment'],
        oneLiner: 'The board set the wage at Tk 17,000.',
        timeline: [
          _event(
            '2026-11-02',
            title: 'Wage board decision',
            linkedStoryIds: ['2026-11-01:CA01'],
          ),
        ],
      );
      final editions = [
        _fakeEdition('2026-11-01', [old]),
        _fakeEdition('2026-11-02', [current]),
      ];
      final bridge = MemoryBridgeFinder(
        index: LinkIndex.fromEditions(editions),
        editions: editions,
      ).find(
        edition: editions[1],
        story: current,
        readStories: {'2026-11-01:CA01'},
        readDates: const {},
      );
      expect(bridge, isNotNull);
      expect(bridge!.reason, MemoryBridgeReason.continuation);
      expect(bridge.sharedValue, 'Wage board decision');
      expect(bridge.detail, 'The board set the wage at Tk 17,000.');
    });

    test('consequence: an intervening story shares the link', () {
      final old = _fakeStory(
        id: 'CA01',
        headline: 'Wage talks begin',
        keywords: ['garment'],
      );
      final middle = _fakeStory(
        id: 'CA01',
        headline: 'Workers reject the offer',
        keywords: ['garment'],
      );
      final current = _fakeStory(
        id: 'CA01',
        headline: 'Wage board sets Tk 17,000',
        keywords: ['garment'],
      );
      final editions = [
        _fakeEdition('2026-11-01', [old]),
        _fakeEdition('2026-11-02', [middle]),
        _fakeEdition('2026-11-03', [current]),
      ];
      final bridge = MemoryBridgeFinder(
        index: LinkIndex.fromEditions(editions),
        editions: editions,
      ).find(
        edition: editions[2],
        story: current,
        readStories: {'2026-11-01:CA01', '2026-11-02:CA01'},
        readDates: const {},
      );
      expect(bridge, isNotNull);
      expect(bridge!.reason, MemoryBridgeReason.consequence);
      expect(bridge.oldStory.key, '2026-11-01:CA01');
      expect(bridge.detail, 'Workers reject the offer');
      expect(bridge.evidence, '2026-11-02:CA01');
    });

    test('no intervening story -> plain named link, not consequence', () {
      final old = _fakeStory(
        id: 'CA01',
        headline: 'Wage talks begin',
        keywords: ['garment'],
      );
      final current = _fakeStory(
        id: 'CA02',
        headline: 'Wage board sets Tk 17,000',
        keywords: ['garment'],
      );
      final editions = [
        _fakeEdition('2026-11-01', [old]),
        _fakeEdition('2026-11-02', [current]),
      ];
      final bridge = MemoryBridgeFinder(
        index: LinkIndex.fromEditions(editions),
        editions: editions,
      ).find(
        edition: editions[1],
        story: current,
        readStories: {'2026-11-01:CA01'},
        readDates: const {},
      );
      expect(bridge, isNotNull);
      expect(bridge!.reason, MemoryBridgeReason.policy);
    });
  });

  group('contradiction honesty', () {
    test('Living Facts: old 12,500 -> new 17,000, with both claims',
        () async {
      final state = await freshState();
      await state.loadFactLedger();
      expect(state.factLedger.length, greaterThanOrEqualTo(2));
      final old = _fakeStory(
        id: 'CA01',
        headline: 'Garment wage stays at Tk 12,500',
        keywords: ['garment'],
        figures: 'Minimum wage: Tk 12,500 a month.',
      );
      final current = _fakeStory(
        id: 'CA02',
        headline: 'Garment wage rises to Tk 17,000',
        keywords: ['garment'],
        figures: 'Minimum wage: Tk 17,000 a month.',
      );
      final editions = [
        _fakeEdition('2026-11-01', [old]),
        _fakeEdition('2026-11-25', [current]),
      ];
      final bridge = MemoryBridgeFinder(
        index: LinkIndex.fromEditions(editions),
        editions: editions,
        factLedger: state.factLedger,
      ).find(
        edition: editions[1],
        story: current,
        readStories: {'2026-11-01:CA01'},
        readDates: const {},
      );
      expect(bridge, isNotNull);
      expect(bridge!.reason, MemoryBridgeReason.contradiction);
      expect(bridge.contradictionKind, ContradictionKind.ledger);
      expect(bridge.oldClaim, contains('12,500'));
      expect(bridge.newClaim, contains('17,000'));
      expect(bridge.contradictionHasEvidence, isTrue);
      expect(bridge.evidence, isNotNull);
    });

    test('no ledger match -> no contradiction is guessed', () {
      final km = KnowledgeMap(nodes: [
        _node('Bangladesh Bank', 'institution'),
      ]);
      final old = _fakeStory(
        id: 'CA01',
        headline: 'Bangladesh Bank holds rate',
        figures: 'Rate: 10%.',
        knowledgeMap: km,
      );
      final current = _fakeStory(
        id: 'CA02',
        headline: 'Bangladesh Bank holds rate again',
        figures: 'Rate: 10%.',
        knowledgeMap: km,
      );
      final editions = [
        _fakeEdition('2026-11-01', [old]),
        _fakeEdition('2026-11-02', [current]),
      ];
      final bridge = MemoryBridgeFinder(
        index: LinkIndex.fromEditions(editions),
        editions: editions,
        factLedger: const [],
      ).find(
        edition: editions[1],
        story: current,
        readStories: {'2026-11-01:CA01'},
        readDates: const {},
      );
      expect(bridge, isNotNull);
      expect(bridge!.reason, isNot(MemoryBridgeReason.contradiction));
      expect(bridge.reason, MemoryBridgeReason.institution);
    });

    test('explicit reversal in the current story, quoted', () {
      final old = _fakeStory(
        id: 'CA01',
        headline: 'Government bans onion exports',
        keywords: ['onion'],
      );
      final current = _fakeStory(
        id: 'CA02',
        headline: 'Government reverses onion export ban',
        keywords: ['onion'],
        summary: 'The ban was reversed after protests.',
      );
      final editions = [
        _fakeEdition('2026-11-01', [old]),
        _fakeEdition('2026-11-02', [current]),
      ];
      final bridge = MemoryBridgeFinder(
        index: LinkIndex.fromEditions(editions),
        editions: editions,
      ).find(
        edition: editions[1],
        story: current,
        readStories: {'2026-11-01:CA01'},
        readDates: const {},
      );
      expect(bridge, isNotNull);
      expect(bridge!.reason, MemoryBridgeReason.contradiction);
      expect(bridge.contradictionKind, ContradictionKind.reversal);
      expect(bridge.detail, 'Government reverses onion export ban');
      expect(bridge.contradictionHasEvidence, isTrue);
    });

    test('a reversal with NO shared link is not a contradiction', () {
      final old = _fakeStory(
        id: 'CA01',
        headline: 'Dengue cases rise',
        keywords: ['dengue'],
      );
      final current = _fakeStory(
        id: 'CA02',
        headline: 'Government reverses onion export ban',
        keywords: ['onion'],
        summary: 'The ban was reversed after protests.',
      );
      final editions = [
        _fakeEdition('2026-11-01', [old]),
        _fakeEdition('2026-11-02', [current]),
      ];
      final bridge = MemoryBridgeFinder(
        index: LinkIndex.fromEditions(editions),
        editions: editions,
      ).find(
        edition: editions[1],
        story: current,
        readStories: {'2026-11-01:CA01'},
        readDates: const {},
      );
      expect(bridge, isNull);
    });

    test('viewpoints disagreement: two publications + differs', () {
      final old = _fakeStory(
        id: 'CA01',
        headline: 'Wage talks open',
        keywords: ['garment'],
      );
      final current = _fakeStory(
        id: 'CA02',
        headline: 'Wage figure disputed',
        keywords: ['garment'],
        viewpoints: [
          _viewpoint('The Daily Star', 'The wage is too low'),
          _viewpoint('Prothom Alo', 'The wage is fair'),
        ],
        opinionComparison: const OpinionComparison(
          differs: ['They differ on whether the wage is fair'],
        ),
      );
      final editions = [
        _fakeEdition('2026-11-01', [old]),
        _fakeEdition('2026-11-02', [current]),
      ];
      final bridge = MemoryBridgeFinder(
        index: LinkIndex.fromEditions(editions),
        editions: editions,
      ).find(
        edition: editions[1],
        story: current,
        readStories: {'2026-11-01:CA01'},
        readDates: const {},
      );
      expect(bridge, isNotNull);
      expect(bridge!.reason, MemoryBridgeReason.contradiction);
      expect(bridge.contradictionKind, ContradictionKind.dispute);
      expect(bridge.detail, 'They differ on whether the wage is fair');
      expect(bridge.evidence, contains('The Daily Star'));
      expect(bridge.evidence, contains('Prothom Alo'));
      expect(bridge.contradictionHasEvidence, isTrue);
    });

    test('differs but only one publication -> no contradiction', () {
      final old = _fakeStory(
        id: 'CA01',
        headline: 'Wage talks open',
        keywords: ['garment'],
      );
      final current = _fakeStory(
        id: 'CA02',
        headline: 'Wage figure disputed',
        keywords: ['garment'],
        viewpoints: [_viewpoint('The Daily Star', 'The wage is too low')],
        opinionComparison: const OpinionComparison(
          differs: ['They differ on whether the wage is fair'],
        ),
      );
      final editions = [
        _fakeEdition('2026-11-01', [old]),
        _fakeEdition('2026-11-02', [current]),
      ];
      final bridge = MemoryBridgeFinder(
        index: LinkIndex.fromEditions(editions),
        editions: editions,
      ).find(
        edition: editions[1],
        story: current,
        readStories: {'2026-11-01:CA01'},
        readDates: const {},
      );
      expect(bridge, isNotNull);
      expect(bridge!.reason, isNot(MemoryBridgeReason.contradiction));
    });
  });

  group('read dates', () {
    test('mark-read records today; earliest date is kept', () async {
      final state = await freshState();
      await state.toggleStoryRead('2026-11-20', 'CA01');
      expect(state.isStoryRead('2026-11-20', 'CA01'), isTrue);
      final today = DateTime.now();
      final recorded = state.readDateFor('2026-11-20', 'CA01');
      expect(recorded, isNotNull);
      expect(recorded!.year, today.year);
      expect(recorded.month, today.month);
      expect(recorded.day, today.day);
      // An earlier date wins; a later date does not overwrite.
      await state.setStoryReadDate(
          '2026-11-20', 'CA01', DateTime(2026, 11, 18));
      expect(state.readDateFor('2026-11-20', 'CA01'),
          DateTime(2026, 11, 18));
      await state.setStoryReadDate(
          '2026-11-20', 'CA01', DateTime(2026, 11, 25));
      expect(state.readDateFor('2026-11-20', 'CA01'),
          DateTime(2026, 11, 18));
      // Untoggling keeps the first-read date (re-read keeps it).
      await state.toggleStoryRead('2026-11-20', 'CA01');
      expect(state.isStoryRead('2026-11-20', 'CA01'), isFalse);
      expect(state.readDateFor('2026-11-20', 'CA01'),
          DateTime(2026, 11, 18));
      await state.toggleStoryRead('2026-11-20', 'CA01');
      expect(state.readDateFor('2026-11-20', 'CA01'),
          DateTime(2026, 11, 18));
    });

    test('relative buckets', () {
      final now = DateTime(2026, 11, 27);
      expect(relativeReadBucket(DateTime(2026, 11, 27), now).key, 'mbToday');
      expect(
          relativeReadBucket(DateTime(2026, 11, 26), now).key, 'mbYesterday');
      final three = relativeReadBucket(DateTime(2026, 11, 24), now);
      expect(three.key, 'mbDaysAgo');
      expect(three.count, 3);
      expect(
          relativeReadBucket(DateTime(2026, 11, 20), now).key, 'mbLastWeek');
      final twoWeeks = relativeReadBucket(DateTime(2026, 11, 13), now);
      expect(twoWeeks.key, 'mbWeeksAgo');
      expect(twoWeeks.count, 2);
      expect(
          relativeReadBucket(DateTime(2026, 10, 28), now).key, 'mbLastMonth');
      final threeMonths =
          relativeReadBucket(DateTime(2026, 8, 27), now);
      expect(threeMonths.key, 'mbMonthsAgo');
      expect(threeMonths.count, 3);
    });

    test('bridge carries the read date; null when none recorded', () {
      final old = _fakeStory(
        id: 'CA01',
        headline: 'Wage talks open',
        keywords: ['garment'],
      );
      final current = _fakeStory(
        id: 'CA02',
        headline: 'Wage talks continue',
        keywords: ['garment'],
      );
      final editions = [
        _fakeEdition('2026-11-01', [old]),
        _fakeEdition('2026-11-20', [current]),
      ];
      final finder = MemoryBridgeFinder(
        index: LinkIndex.fromEditions(editions),
        editions: editions,
      );
      final withDate = finder.find(
        edition: editions[1],
        story: current,
        readStories: {'2026-11-01:CA01'},
        readDates: {'2026-11-01:CA01': '2026-11-05'},
      );
      expect(withDate, isNotNull);
      expect(withDate!.readDate, DateTime(2026, 11, 5));
      final withoutDate = finder.find(
        edition: editions[1],
        story: current,
        readStories: {'2026-11-01:CA01'},
        readDates: const {},
      );
      expect(withoutDate, isNotNull);
      expect(withoutDate!.readDate, isNull);
    });
  });

  group('both directions', () {
    test('after the new story is marked read, the old one links back',
        () {
      final a = _fakeStory(
        id: 'CA01',
        headline: 'Wage talks open',
        keywords: ['garment'],
      );
      final b = _fakeStory(
        id: 'CA02',
        headline: 'Wage talks continue',
        keywords: ['garment'],
      );
      final editions = [
        _fakeEdition('2026-11-01', [a]),
        _fakeEdition('2026-11-02', [b]),
      ];
      final finder = MemoryBridgeFinder(
        index: LinkIndex.fromEditions(editions),
        editions: editions,
      );
      final forward = finder.find(
        edition: editions[1],
        story: b,
        readStories: {'2026-11-01:CA01'},
        readDates: const {},
      );
      expect(forward, isNotNull);
      expect(forward!.oldStory.key, '2026-11-01:CA01');
      // Opening B alone does not mark it read, so the reverse
      // bridge needs the explicit mark-read first.
      expect(
        finder.find(
          edition: editions[0],
          story: a,
          readStories: {'2026-11-01:CA01'},
          readDates: const {},
        ),
        isNull,
      );
      final back = finder.find(
        edition: editions[0],
        story: a,
        readStories: {'2026-11-01:CA01', '2026-11-02:CA02'},
        readDates: const {},
      );
      expect(back, isNotNull);
      expect(back!.oldStory.key, '2026-11-02:CA02');
    });
  });

  group('privacy: only local persistence', () {
    test('mark-read + dismiss add no new keys beyond SharedPreferences',
        () async {
      final state = await freshState();
      final prefs = await SharedPreferences.getInstance();
      final before = prefs.getKeys().toSet();
      await state.toggleStoryRead('2026-11-20', 'CA01');
      await state.dismissBridge('2026-11-20', 'CA02');
      final added = prefs.getKeys().toSet().difference(before);
      expect(
        added,
        everyElement(isIn([
          'read_stories',
          'read_dates_v1',
          'dismissed_bridges_v1',
        ])),
      );
      expect(added, contains('read_dates_v1'));
      expect(added, contains('dismissed_bridges_v1'));
    });

    test('dismissal survives a fresh AppState on the same device',
        () async {
      SharedPreferences.setMockInitialValues({});
      final first = AppState();
      await first.init();
      await first.setEditions(allEditions, 0, null);
      await first.dismissBridge('2026-11-20', 'CA02');
      final second = AppState();
      await second.init();
      expect(second.isBridgeDismissed('2026-11-20', 'CA02'), isTrue);
      expect(second.dismissedBridges, contains('2026-11-20:CA02'));
    });
  });

  group('bundled archive distribution', () {
    test('two-week read history: how many stories get a bridge', () async {
      final state = await freshState();
      await state.loadFactLedger();
      // Sample history: everything the reader could have read in
      // the first two weeks, read on its edition day.
      final readStories = <String>{};
      final readDates = <String, String>{};
      for (final e in allEditions) {
        if (e.date.compareTo('2026-11-15') >= 0) continue;
        for (final s in e.stories) {
          final key = '${e.date}:${s.id}';
          readStories.add(key);
          readDates[key] = e.date;
        }
      }
      final finder = MemoryBridgeFinder(
        index: index,
        editions: allEditions,
        factLedger: state.factLedger,
      );
      final dist = finder.distribution(
        readStories: readStories,
        readDates: readDates,
      );
      // Printed for the report — the exact counts, not a guess.
      // ignore: avoid_print
      print(
          'MEMORY BRIDGE distribution: ${dist.storiesWithBridge}/${dist.storyCount} stories get a bridge; '
          'reasons=${dist.reasonCounts}; '
          'contradictions=${dist.contradictionCount} '
          '(with evidence ${dist.contradictionsWithEvidence})');
      expect(dist.storyCount, 367);
      expect(dist.storiesWithBridge, 327);
      expect(dist.reasonCounts[MemoryBridgeReason.consequence], 162);
      expect(dist.reasonCounts[MemoryBridgeReason.contradiction], 17);
      expect(dist.reasonCounts[MemoryBridgeReason.policy], 148);
      expect(dist.reasonCounts[MemoryBridgeReason.institution] ?? 0, 0);
      expect(dist.reasonCounts[MemoryBridgeReason.country] ?? 0, 0);
      expect(dist.reasonCounts[MemoryBridgeReason.continuation] ?? 0, 0);
      expect(dist.storiesWithBridge, lessThan(dist.storyCount));
      expect(dist.contradictionsWithEvidence, dist.contradictionCount);
      // Contradiction sources in this window (ledger / dispute /
      // reversal), printed for the report.
      final kinds1 = <ContradictionKind, int>{};
      for (final e in allEditions) {
        for (final s in e.stories) {
          final bridge = finder.find(
            edition: e,
            story: s,
            readStories: readStories,
            readDates: readDates,
          );
          if (bridge == null) continue;
          if (bridge.reason == MemoryBridgeReason.contradiction) {
            final k = bridge.contradictionKind!;
            kinds1[k] = (kinds1[k] ?? 0) + 1;
          }
        }
      }
      // ignore: avoid_print
      print('MEMORY BRIDGE window 1 contradiction kinds: $kinds1');
      expect(kinds1[ContradictionKind.ledger], 2);
      expect(kinds1[ContradictionKind.dispute], 12);
      expect(kinds1[ContradictionKind.reversal], 3);
      // Second window: read editions 15–24 Nov (the window the
      // bundle's timeline links actually point into — timeline
      // `linked_story_ids` never name a 1–14 Nov story, so
      // continuation is 0 in window 1 by data construction, not
      // by code). All six reasons appear here.
      final readStories2 = <String>{};
      final readDates2 = <String, String>{};
      for (final e in allEditions) {
        if (e.date.compareTo('2026-11-15') < 0) continue;
        if (e.date.compareTo('2026-11-25') >= 0) continue;
        for (final s in e.stories) {
          final key = '${e.date}:${s.id}';
          readStories2.add(key);
          readDates2[key] = e.date;
        }
      }
      final finder2 = MemoryBridgeFinder(
        index: index,
        editions: allEditions,
        factLedger: state.factLedger,
      );
      final dist2 = finder2.distribution(
        readStories: readStories2,
        readDates: readDates2,
      );
      final kinds2 = <ContradictionKind, int>{};
      for (final e in allEditions) {
        for (final s in e.stories) {
          final bridge = finder2.find(
            edition: e,
            story: s,
            readStories: readStories2,
            readDates: readDates2,
          );
          if (bridge == null) continue;
          if (bridge.reason == MemoryBridgeReason.contradiction) {
            final k = bridge.contradictionKind!;
            kinds2[k] = (kinds2[k] ?? 0) + 1;
          }
        }
      }
      // ignore: avoid_print
      print(
          'MEMORY BRIDGE distribution window 2 (read 15–24 Nov, '
          '${readStories2.length} stories): '
          '${dist2.storiesWithBridge}/${dist2.storyCount} stories get '
          'a bridge; reasons=${dist2.reasonCounts}; '
          'contradiction kinds=$kinds2');
      expect(dist2.storiesWithBridge, 311);
      expect(dist2.reasonCounts[MemoryBridgeReason.consequence], 21);
      expect(dist2.reasonCounts[MemoryBridgeReason.contradiction], 59);
      expect(dist2.reasonCounts[MemoryBridgeReason.continuation], 37);
      expect(dist2.reasonCounts[MemoryBridgeReason.policy], 182);
      expect(dist2.reasonCounts[MemoryBridgeReason.country], 8);
      expect(dist2.reasonCounts[MemoryBridgeReason.institution], 4);
      expect(kinds2[ContradictionKind.ledger], 2);
      expect(kinds2[ContradictionKind.dispute], 56);
      expect(kinds2[ContradictionKind.reversal], 1);
      // Every named bridge names its shared value.
      var checked = 0;
      for (final e in allEditions) {
        for (final s in e.stories) {
          final bridge = finder.find(
            edition: e,
            story: s,
            readStories: readStories,
            readDates: readDates,
          );
          if (bridge == null) continue;
          checked++;
          expect(bridge.sharedValue.trim(), isNotEmpty);
          if (bridge.reason == MemoryBridgeReason.contradiction) {
            expect(bridge.contradictionHasEvidence, isTrue);
          }
        }
      }
      expect(checked, dist.storiesWithBridge);
    });
  });

  group('MemoryBridgeCard widget', () {
    testWidgets('shows headline, reason, relative date, privacy line',
        (tester) async {
      final state = await freshState();
      final oldEdition = edition('2026-11-01');
      final oldStory = storyIn('2026-11-01', 'CA01');
      final currentEdition = edition('2026-11-20');
      final currentStory = storyIn('2026-11-20', 'CA01');
      var opened = false;
      var dismissed = false;
      final bridge = MemoryBridge(
        current: StoryRef(edition: currentEdition, story: currentStory),
        oldStory: StoryRef(edition: oldEdition, story: oldStory),
        reason: MemoryBridgeReason.policy,
        sharedValue: 'garment',
        readDate: DateTime.now().subtract(const Duration(days: 7)),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: Scaffold(
            body: MemoryBridgeCard(
              bridge: bridge,
              state: state,
              onOpenOld: () => opened = true,
              onDismissed: () => dismissed = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('You read this before'), findsOneWidget);
      expect(find.text(oldStory.headline), findsOneWidget);
      expect(find.text('Same policy: garment'), findsOneWidget);
      expect(find.text('Read last week'), findsOneWidget);
      expect(
        find.text(
            'Kept on this phone only. Your reading history never leaves this device.'),
        findsOneWidget,
      );
      await tester.tap(find.text(oldStory.headline));
      await tester.pumpAndSettle();
      expect(opened, isTrue);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(dismissed, isTrue);
      expect(
        state.isBridgeDismissed('2026-11-20', 'CA01'),
        isTrue,
      );
    });

    testWidgets('no read date -> "you read this before", no fake date',
        (tester) async {
      final state = await freshState();
      final bridge = MemoryBridge(
        current: StoryRef(
            edition: edition('2026-11-20'),
            story: storyIn('2026-11-20', 'CA01')),
        oldStory: StoryRef(
            edition: edition('2026-11-01'),
            story: storyIn('2026-11-01', 'CA01')),
        reason: MemoryBridgeReason.policy,
        sharedValue: 'garment',
        readDate: null,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: Scaffold(
            body: MemoryBridgeCard(bridge: bridge, state: state),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Title + read line both say it; no date is invented.
      expect(find.text('you read this before'), findsOneWidget);
      expect(find.textContaining('Read '), findsNothing);
    });

    testWidgets('dispute contradiction says "disagree", not "changed"',
        (tester) async {
      final state = await freshState();
      final bridge = MemoryBridge(
        current: StoryRef(
            edition: edition('2026-11-20'),
            story: storyIn('2026-11-20', 'CA01')),
        oldStory: StoryRef(
            edition: edition('2026-11-01'),
            story: storyIn('2026-11-01', 'CA01')),
        reason: MemoryBridgeReason.contradiction,
        sharedValue: 'garment',
        detail: 'They differ on whether the wage is fair',
        evidence: 'Disputed: The Daily Star vs Prothom Alo',
        contradictionKind: ContradictionKind.dispute,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: Scaffold(
            body: MemoryBridgeCard(bridge: bridge, state: state),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('People disagree about this'), findsOneWidget);
      expect(find.text('They differ on whether the wage is fair'),
          findsOneWidget);
      expect(
          find.text('Source: Disputed: The Daily Star vs Prothom Alo'),
          findsOneWidget);
      expect(find.text('This changes what the earlier story said'),
          findsNothing);
    });

    testWidgets('dismissed bridge renders nothing', (tester) async {
      final state = await freshState();
      await state.dismissBridge('2026-11-20', 'CA01');
      final bridge = MemoryBridge(
        current: StoryRef(
            edition: edition('2026-11-20'),
            story: storyIn('2026-11-20', 'CA01')),
        oldStory: StoryRef(
            edition: edition('2026-11-01'),
            story: storyIn('2026-11-01', 'CA01')),
        reason: MemoryBridgeReason.policy,
        sharedValue: 'garment',
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: Scaffold(
            body: MemoryBridgeCard(bridge: bridge, state: state),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('You read this before'), findsNothing);
    });
  });
}
