/// Precedent Explorer (Rudro, 2026-11-27 01:26).
///
/// Data tests run the Dart matcher over the bundled editions
/// (26 editions, 367 stories) and check the honest invariants:
/// every precedent links to a real earlier story, every outcome
/// traces to a follow-up story or timeline event, no outcome
/// without a source, a match reason on every precedent, the
/// garment-wage proof set, and the export-restriction empty case.
/// Widget tests pump the section for a story with precedents, a
/// story with none, and a synthetic no-follow-up precedent.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/link_index.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/precedent_explorer.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/precedent_section.dart';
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

Story _fakeStory({
  required String id,
  required String headline,
  String category = 'Economy & Banking',
  String summary = '',
  List<String> keywords = const [],
  String? figures,
  List<String> whatHappened = const [],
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

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    final result = await loadEditions();
    allEditions = result.editions;
    index = LinkIndex.fromEditions(allEditions);
  });

  group('Precedent Explorer — distribution over all 367 stories', () {
    test('distribution: most stories have a precedent; outcomes are honest',
        () {
      final dist = precedentDistribution(index: index, editions: allEditions);
      // Printed for the report — the exact counts on the bundled
      // archive (26 editions, 1–26 Nov 2026).
      // ignore: avoid_print
      print('PRECEDENT DISTRIBUTION stories=${dist.storyCount} '
          'withPrecedent=${dist.storiesWithPrecedent} '
          'without=${dist.storiesWithoutPrecedent} '
          'precedents=${dist.precedentCount} '
          'withOutcome=${dist.precedentsWithOutcome} '
          'notYetKnown=${dist.precedentsNotYetKnown}');
      expect(dist.storyCount, 367);
      expect(dist.storiesWithPrecedent, greaterThan(200));
      expect(dist.storiesWithoutPrecedent, greaterThan(0));
      expect(dist.precedentCount, greaterThan(0));
      // Both kinds exist: real outcomes AND honest "not yet known".
      expect(dist.precedentsWithOutcome, greaterThan(0));
      expect(dist.precedentsNotYetKnown, greaterThan(0));
      expect(
        dist.precedentsWithOutcome + dist.precedentsNotYetKnown,
        dist.precedentCount,
      );
    });

    test('every precedent links to a real earlier story, newest first',
        () {
      for (final ed in allEditions) {
        for (final story in ed.stories) {
          final result = findPrecedents(
            index: index,
            editions: allEditions,
            edition: ed,
            story: story,
          );
          expect(result.precedents.length, lessThanOrEqualTo(5));
          String? prevDate;
          for (final p in result.precedents) {
            // Real: the key resolves in the index.
            expect(index.storyForKey(p.ref.key), isNotNull);
            // Earlier: strictly before the current edition.
            expect(
              p.ref.edition.date.compareTo(ed.date),
              lessThan(0),
              reason: '${p.ref.key} is not earlier than ${ed.date}',
            );
            // Not the story itself.
            expect(p.ref.key, isNot('${ed.date}:${story.id}'));
            // A visible match reason on every precedent.
            expect(p.reasons, isNotEmpty);
            expect(
              p.reasons.any((r) => r.kind != PrecedentMatchKind.topic),
              isTrue,
              reason: '${p.ref.key} matches only on category',
            );
            // Newest first.
            if (prevDate != null) {
              expect(
                p.ref.edition.date.compareTo(prevDate),
                lessThanOrEqualTo(0),
              );
            }
            prevDate = p.ref.edition.date;
          }
        }
      }
    });

    test('every outcome traces to a follow-up; no outcome without a source',
        () {
      var reversedCount = 0;
      final reversedKeys = <String>[];
      for (final ed in allEditions) {
        for (final story in ed.stories) {
          final result = findPrecedents(
            index: index,
            editions: allEditions,
            edition: ed,
            story: story,
          );
          for (final p in result.precedents) {
            final o = p.outcome;
            if (!o.hasOutcome) {
              // The honest empty outcome: nothing stated.
              expect(o.followUps, isEmpty);
              expect(o.whatHappened, isEmpty);
              expect(o.figures, isEmpty);
              expect(o.places, isEmpty);
              expect(o.firstMentionDate, isNull);
              expect(o.lastMentionDate, isNull);
              expect(o.spanDays, isNull);
              expect(o.reversed, isNull);
              expect(o.reversalEvidence, isNull);
              continue;
            }
            if (o.reversed == true) {
              reversedCount++;
              reversedKeys.add(
                  '${ed.date}:${story.id} precedent ${p.ref.key} '
                  'reversal: ${o.reversalEvidence!.text} '
                  '(source ${o.reversalEvidence!.source.key})');
            }
            expect(o.followUps, isNotEmpty);
            // Every follow-up is strictly between precedent and current.
            for (final f in o.followUps) {
              expect(index.storyForKey(f.key), isNotNull);
              expect(
                f.edition.date.compareTo(p.ref.edition.date),
                greaterThan(0),
              );
              expect(f.edition.date.compareTo(ed.date), lessThan(0));
            }
            // Every evidence line cites a real follow-up story.
            for (final ev in [...o.whatHappened, ...o.figures]) {
              expect(index.storyForKey(ev.source.key), isNotNull);
              expect(o.followUps.map((f) => f.key),
                  contains(ev.source.key));
              expect(ev.text.trim(), isNotEmpty);
            }
            for (final place in o.places) {
              expect(index.storyForKey(place.source.key), isNotNull);
              expect(o.followUps.map((f) => f.key),
                  contains(place.source.key));
            }
            // Duration is a real span of coverage.
            expect(o.firstMentionDate, p.ref.edition.date);
            expect(o.lastMentionDate, isNotNull);
            expect(o.spanDays, isNotNull);
            expect(o.spanDays, greaterThanOrEqualTo(1));
            // A claimed reversal always carries its evidence.
            if (o.reversed == true) {
              expect(o.reversalEvidence, isNotNull);
              expect(
                o.followUps.map((f) => f.key),
                contains(o.reversalEvidence!.source.key),
              );
            }
          }
        }
      }
      // ignore: avoid_print
      print('PRECEDENT REVERSED precedents=$reversedCount');
      for (final k in reversedKeys) {
        // ignore: avoid_print
        print('PRECEDENT REVERSED $k');
      }
    });
  });

  group('Garment-wage proof set', () {
    test('latest garment story has real precedents with real outcomes',
        () {
      final ed = edition('2026-11-26');
      final story = storyIn('2026-11-26', 'CA02');
      expect(story.headline, contains('minimum wage'));
      final result = findPrecedents(
        index: index,
        editions: allEditions,
        edition: ed,
        story: story,
        maxPrecedents: 50,
      );
      // ignore: avoid_print
      print('GARMENT 2026-11-26 CA02 precedents=${result.precedents.length} '
          'withOutcome=${result.precedents.where((p) => p.hasOutcome).length} '
          'notYetKnown=${result.precedents.where((p) => !p.hasOutcome).length}');
      for (final p in result.precedents) {
        // ignore: avoid_print
        print('GARMENT precedent ${p.ref.key} '
            'reasons=${p.reasons.map((r) => '${r.kind.name}:${r.label}').join(', ')} '
            'followUps=${p.outcome.followUps.length} '
            'figures=${p.outcome.figures.map((e) => e.text).join(' | ')}');
      }
      // The garment thread: 17 keyword-'garment' stories plus
      // wage/worker/person links — well over 10 precedents.
      expect(result.precedents.length, greaterThanOrEqualTo(10));
      // The 25 Nov wage-setting story is a precedent — but it has
      // no intervening follow-up yet, so it is honestly "not yet
      // known" (the story being read is not its own evidence).
      final nov25 = result.precedents
          .where((p) => p.ref.key == '2026-11-25:CA15')
          .toList();
      expect(nov25, hasLength(1));
      expect(nov25.first.hasOutcome, isFalse);
      // An older precedent (23 Nov) has a real outcome: the 25 Nov
      // follow-up sets the wage at Tk 17,000.
      final nov23 = result.precedents
          .where((p) => p.ref.key == '2026-11-23:CA04')
          .toList();
      expect(nov23, hasLength(1));
      expect(nov23.first.hasOutcome, isTrue);
      expect(
        nov23.first.outcome.figures.any((e) => e.text.contains('17,000')),
        isTrue,
      );
      expect(
        nov23.first.outcome.whatHappened
            .any((e) => e.text.contains('17,000')),
        isTrue,
      );
      expect(nov23.first.outcome.spanDays, greaterThanOrEqualTo(1));
      // No garment precedent claims a reversal.
      expect(
        result.precedents.any((p) => p.outcome.reversed == true),
        isFalse,
      );
    });

    test('garment wage stories exist across 17 days', () {
      final dates = <String>{};
      var count = 0;
      for (final ed in allEditions) {
        for (final story in ed.stories) {
          if (story.keywords.map((k) => k.toLowerCase()).contains('garment')) {
            count++;
            dates.add(ed.date);
          }
        }
      }
      expect(count, 17);
      expect(dates.length, 13);
    });
  });

  group('Export restrictions — the zero-match example', () {
    test('no story in the archive carries restriction / curb / ban / rice / onion keywords',
        () {
      final keywords = <String>{};
      for (final ed in allEditions) {
        for (final story in ed.stories) {
          keywords.addAll(story.keywords.map((k) => k.toLowerCase().trim()));
        }
      }
      for (final w in ['restriction', 'curb', 'curbs', 'ban', 'rice', 'onion']) {
        expect(keywords.contains(w), isFalse, reason: 'keyword $w found');
      }
    });

    test('a story about export restrictions has no precedent', () {
      final ed = edition('2026-11-26');
      final story = _fakeStory(
        id: 'CA99',
        headline: 'Government imposes curbs on rice exports',
        summary: 'Export restrictions on rice and onions take effect.',
        keywords: ['restriction', 'curbs'],
      );
      final result = findPrecedents(
        index: index,
        editions: allEditions,
        edition: ed,
        story: story,
      );
      expect(result.hasPrecedents, isFalse);
      expect(result.precedents, isEmpty);
    });
  });

  group('Synthetic archive — reversal and no-follow-up', () {
    test('a follow-up stating a reversal is reported with its source',
        () {
      final precedent = _fakeStory(
        id: 'CA01',
        headline: 'Garment wage set at Tk 12,500',
        keywords: ['garment', 'wage'],
        figures: 'Minimum wage Tk 12,500',
      );
      final followUp = _fakeStory(
        id: 'CA02',
        headline: 'Government reverses the wage decision',
        summary: 'The wage board decision was reversed after protests.',
        keywords: ['garment', 'wage'],
        figures: 'Minimum wage Tk 12,500 reversed',
      );
      final current = _fakeStory(
        id: 'CA03',
        headline: 'Garment wage talks resume',
        keywords: ['garment', 'wage'],
      );
      final editions = [
        _fakeEdition('2026-11-03', [current]),
        _fakeEdition('2026-11-02', [followUp]),
        _fakeEdition('2026-11-01', [precedent]),
      ];
      final fakeIndex = LinkIndex.fromEditions(editions);
      final result = findPrecedents(
        index: fakeIndex,
        editions: editions,
        edition: editions[0],
        story: current,
      );
      // Two precedents: the 1 Nov story AND the 2 Nov follow-up
      // itself (it is also earlier than the current story and shares
      // the same links). The 1 Nov precedent's outcome is the
      // reversal, told by the 2 Nov follow-up.
      expect(result.precedents.length, 2);
      final p = result.precedents
          .firstWhere((x) => x.ref.key == '2026-11-01:CA01');
      expect(p.hasOutcome, isTrue);
      expect(p.outcome.reversed, isTrue);
      expect(p.outcome.reversalEvidence, isNotNull);
      expect(p.outcome.reversalEvidence!.source.key, '2026-11-02:CA02');
      expect(p.outcome.spanDays, 1);
      // The 2 Nov story has no intervening follow-up of its own.
      final followUpAsPrecedent = result.precedents
          .firstWhere((x) => x.ref.key == '2026-11-02:CA02');
      expect(followUpAsPrecedent.hasOutcome, isFalse);
    });

    test('a precedent with no intervening story is not yet known', () {
      final precedent = _fakeStory(
        id: 'CA01',
        headline: 'Garment wage set at Tk 12,500',
        keywords: ['garment', 'wage'],
      );
      final current = _fakeStory(
        id: 'CA03',
        headline: 'Garment wage talks resume',
        keywords: ['garment', 'wage'],
      );
      final editions = [
        _fakeEdition('2026-11-03', [current]),
        _fakeEdition('2026-11-01', [precedent]),
      ];
      final fakeIndex = LinkIndex.fromEditions(editions);
      final result = findPrecedents(
        index: fakeIndex,
        editions: editions,
        edition: editions[0],
        story: current,
      );
      expect(result.precedents.length, 1);
      expect(result.precedents.first.hasOutcome, isFalse);
      expect(result.precedents.first.outcome, PrecedentOutcome.empty);
    });
  });

  group('PrecedentSection widget', () {
    testWidgets('shows precedents with reasons and outcomes', (tester) async {
      final state = await freshState();
      final ed = edition('2026-11-26');
      final story = storyIn('2026-11-26', 'CA02');
      await tester.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: PrecedentSection(
              edition: ed,
              story: story,
              state: state,
              index: index,
              allEditions: allEditions,
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Similar past events'), findsOneWidget);
      // Match reason visible on a precedent card.
      expect(find.textContaining('same keyword: garment'), findsWidgets);
      // An outcome block and an honest not-yet-known card.
      expect(find.text('What happened afterward'), findsWidgets);
      expect(find.text('Not yet known'), findsWidgets);
      // The 25 Nov precedent headline is shown (as a card, and
      // again as a cited follow-up line for older precedents).
      expect(
        find.textContaining('Minimum garment wage set at Tk 17,000'),
        findsWidgets,
      );
    });

    testWidgets('shows the no-precedent empty state for the first story',
        (tester) async {
      final state = await freshState();
      final ed = edition('2026-11-01');
      final story = ed.stories.first;
      await tester.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: PrecedentSection(
              edition: ed,
              story: story,
              state: state,
              index: index,
              allEditions: allEditions,
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Similar past events'), findsOneWidget);
      expect(
        find.text('No precedent in our archive yet'),
        findsOneWidget,
      );
    });

    testWidgets('tapping a precedent opens it via the callback',
        (tester) async {
      final state = await freshState();
      final ed = edition('2026-11-26');
      final story = storyIn('2026-11-26', 'CA02');
      StoryRef? opened;
      await tester.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: PrecedentSection(
              edition: ed,
              story: story,
              state: state,
              index: index,
              allEditions: allEditions,
              onOpenPrecedent: (ref) => opened = ref,
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(
        find.textContaining('Minimum garment wage set at Tk 17,000').first,
      );
      await tester.pump();
      expect(opened, isNotNull);
      expect(opened!.key, '2026-11-25:CA15');
    });
  });
}
