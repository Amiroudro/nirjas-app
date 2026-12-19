/// Story-page linking (Rudro 2026-11-26 23:23): the app-wide link
/// index wired into the story page — words in the story text link
/// to word detail, related stories open across dates, the topic and
/// the people/places named in a story link only when a target
/// exists, and back always returns. Never a dead link.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/link_index.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/sections.dart';
import 'package:nirjas/data/story_layout.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/story_detail_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_links.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/story_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

late List<Edition> allEditions;
late AppState linkState;
late Edition tariffEdition;
late Story tariff;

Future<void> _pump(WidgetTester tester, {int steps = 10}) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pumpStory(WidgetTester tester) async {
  // Phase 3: the story screen is tiered (default 2min). The
  // 2min layer does not render the tappable meta-line topic —
  // it lives in the detailed tier (same content, expanded).
  // The one-liner gist renders in BOTH tiers (Q2, 2026-11-27),
  // and is the marker these tests use for "this story is
  // showing". Pump the detailed tier here.
  linkState.setReadingTier('detailed');
  addTearDown(() => linkState.setReadingTier('2min'));
  await tester.pumpWidget(MaterialApp(
    theme: buildLightTheme(),
    home: StoryDetailScreen(
      edition: tariffEdition,
      story: tariff,
      state: linkState,
    ),
  ));
  await _pump(tester);
}

/// Q2 (Rudro 2026-11-27): the 2-minute tier shows the same
/// one-liner gist the detailed tier shows. Pump the default 2min
/// tier as-is for the gist assertion.
Future<void> _pumpStoryTwoMin(WidgetTester tester) async {
  linkState.setReadingTier('2min');
  addTearDown(() => linkState.setReadingTier('2min'));
  await tester.pumpWidget(MaterialApp(
    theme: buildLightTheme(),
    home: StoryDetailScreen(
      edition: tariffEdition,
      story: tariff,
      state: linkState,
    ),
  ));
  await _pump(tester);
}

/// বিস্তারিত redesign (2026-11-28): the deep layer groups content
/// into accordions (first open, rest closed) — open [title] first,
/// the way a reader would, before asserting on its body.
Future<void> _openDeepSection(WidgetTester tester, String title) async {
  await tester.ensureVisible(find.text(title).first);
  await tester.tap(find.text(title).first);
  await _pump(tester);
}

/// Drag the page's main scrollable until [finder] is inside the
/// tappable band (scrollUntilVisible is unreliable on lazy lists).
/// The band is the visible viewport minus the bottom bar — stopping
/// at a fixed 700px left the chip below the 600px-high test
/// viewport, where a tap misses it entirely. The drag step (500px)
/// is SMALLER than the band (viewport − 60) on purpose: an 800px
/// step jumped the chip straight over the band (it ended at
/// dy −7394, 20 drags past the target), so the loop never stopped.
/// The cap is 80 drags: the redesigned story page is ~20,000px
/// tall (DNA + chains + lenses + constellation + bottom cluster),
/// so 40 drags no longer reach the related-stories section.
Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  final viewH =
      tester.view.physicalSize.height / tester.view.devicePixelRatio;
  final bandBottom = viewH - 60;
  for (var i = 0; i < 80; i++) {
    if (finder.evaluate().isNotEmpty) {
      final center = tester.getCenter(finder);
      if (center.dy > 0 && center.dy < bandBottom) return;
    }
    await tester.drag(
        find.byType(Scrollable).first, const Offset(0, -500));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    linkState = AppState();
    await linkState.init();
    final result = await loadEditions();
    allEditions = result.editions;
    await linkState.setEditions(
      allEditions,
      result.correctConsecutive,
      result.correctRule,
    );
    linkState.lang = 'bn';
    tariffEdition =
        linkState.editions.firstWhere((e) => e.date == '2026-11-26');
    tariff = tariffEdition.stories.firstWhere((s) => s.id == 'CA03');
  });

  group('LinkIndex on the story page', () {
    test('category list is newest-first and holds other stories', () {
      final index = LinkIndex.fromEditions(allEditions);
      final refs = index.storiesForCategory(tariff.category);
      expect(refs.length, greaterThan(1));
      // Newest edition first.
      for (var i = 0; i < refs.length - 1; i++) {
        expect(
          refs[i].edition.date.compareTo(refs[i + 1].edition.date),
          greaterThanOrEqualTo(0),
        );
      }
      expect(
        refs.any((r) => r.key != '2026-11-26:CA03'),
        isTrue,
      );
    });

    test('a person links only when another story names them', () {
      final index = LinkIndex.fromEditions(allEditions);
      String? linked;
      String? unlinked;
      for (final edition in allEditions) {
        for (final story in edition.stories) {
          for (final person in LinkIndex.peopleOf(story)) {
            final count = index.storiesForPerson(person).length;
            if (count >= 2) {
              linked ??= person;
            } else if (count == 1) {
              unlinked ??= person;
            }
          }
        }
      }
      // The bundle has both kinds: a name that recurs across
      // stories (a real link) and a name that appears once (plain
      // text, never a dead link).
      expect(linked, isNotNull);
      expect(unlinked, isNotNull);
      expect(index.storiesForPerson(linked!).length, greaterThan(1));
      expect(index.storiesForPerson(unlinked!).length, 1);
    });

    test('words resolve, or stay plain when they are not headwords',
        () {
      final index = LinkIndex.fromEditions(allEditions);
      // Corrected provocation facts (verified 2026-11-26): the word
      // itself IS a main word (26 Nov); its synonyms incitement /
      // instigation / goading are NOT main words anywhere.
      final provocation = index.words.lookup('provocation');
      expect(provocation, isNotNull);
      expect(provocation!.edition.date, '2026-11-26');
      expect(index.words.lookup('incitement'), isNull);
      expect(index.words.lookup('instigation'), isNull);
      expect(index.words.lookup('goading'), isNull);
    });
  });

  group('story page widgets', () {
    testWidgets('words in the story text are links (LinkedText)',
        (tester) async {
      await _pumpStory(tester);
      // Bullets live behind the closed 'কী ঘটেছে' accordion in the
      // detailed tier (বিস্তারিত redesign, 2026-11-28) — open it
      // first, the way a reader would.
      await _openDeepSection(tester, 'কী ঘটেছে');
      // Bullets and the full summary render as LinkedText, not
      // plain Text: known headwords inside them are tappable.
      expect(find.byType(LinkedText), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('related stories open a different story; back returns',
        (tester) async {
      await _pumpStory(tester);
      // Related stories live behind the closed 'আরও দেখুন'
      // accordion in the detailed tier (বিস্তারিত redesign,
      // 2026-11-28) — open it first, the way a reader would.
      await _openDeepSection(tester, 'আরও দেখুন');
      // The page's own related-stories section (keyed): the DNA
      // block and the concept chain render the same heading for
      // their own lists, so scope to this section, not the page.
      final section = find.byKey(
        const ValueKey('related-stories-section'),
      );
      expect(
        find.descendant(
          of: section,
          matching: find.text('সম্পর্কিত খবর'),
        ),
        findsOneWidget,
      );
      final index = LinkIndex.fromEditions(allEditions);
      final first = index
          .storiesForCategory(tariff.category)
          .firstWhere((r) => r.key != '2026-11-26:CA03');
      final firstHeadline = first.story.headlineIn('bn');
      final firstGist =
          buildStoryLayout(first.story, 'bn').oneLiner;
      final tariffGist = buildStoryLayout(tariff, 'bn').oneLiner;
      final row = find.descendant(
        of: section,
        matching: find.text(firstHeadline),
      );
      await _scrollTo(tester, row);
      expect(row, findsWidgets);
      await tester.tap(row.first);
      await _pump(tester);
      // The new story's own gist is on its page; the tariff
      // story's gist is not.
      expect(find.text(firstGist), findsOneWidget);
      expect(find.text(tariffGist), findsNothing);
      await tester.pageBack();
      await _pump(tester);
      expect(find.text(tariffGist), findsOneWidget);
      expect(find.text(firstGist), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('2-minute tier shows the one-liner gist (Q2)',
        (tester) async {
      // Q2 (Rudro 2026-11-27): the 2-minute tier shows the same
      // one-liner gist the detailed tier shows, in the same
      // essence-block style, above the key facts. The detailed-tier
      // gist coverage above is kept; this adds the 2-minute one.
      await _pumpStoryTwoMin(tester);
      final gist = buildStoryLayout(tariff, 'bn').oneLiner;
      expect(find.text(gist), findsOneWidget);
      expect(find.text('এক লাইনে'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping the topic opens its stories across dates',
        (tester) async {
      await _pumpStory(tester);
      final section = sectionFor(tariff.category);
      final label = sectionName(section, 'bn');
      // The category in the meta line is the tappable one (teal,
      // underlined); other occurrences of the same label are plain.
      final tappable = find.ancestor(
        of: find.text(label),
        matching: find.byType(InkWell),
      );
      expect(tappable, findsWidgets);
      // The redesign pushes the meta line below the 600px test
      // viewport (banner + masthead + layered control + audio
      // row sit above it), so scroll it into view before tapping
      // — the tap itself is unchanged.
      await _scrollTo(tester, tappable.first);
      await tester.tap(tappable.first);
      await _pump(tester);
      // A list of story cards for the topic, newest first.
      expect(find.byType(StoryCard), findsWidgets);
      await tester.pageBack();
      await _pump(tester);
      expect(find.text(buildStoryLayout(tariff, 'bn').oneLiner),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('people/places link only when another story has them',
        (tester) async {
      final index = LinkIndex.fromEditions(allEditions);
      const selfKey = '2026-11-26:CA03';
      final linkedPeople = LinkIndex.peopleOf(tariff)
          .where((p) => index
              .storiesForPerson(p)
              .any((r) => r.key != selfKey))
          .toList();
      await _pumpStory(tester);
      // Mentioned chips live behind the closed 'আরও দেখুন'
      // accordion in the detailed tier (বিস্তারিত redesign,
      // 2026-11-28) — open it first, the way a reader would.
      await _openDeepSection(tester, 'আরও দেখুন');
      if (linkedPeople.isEmpty) {
        expect(find.text('এই খবরে উল্লিখিত'), findsNothing);
      } else {
        expect(find.text('এই খবরে উল্লিখিত'), findsOneWidget);
        // Tap the chip itself, not any other occurrence of the
        // name on the page (the name can also appear as plain text
        // — and the DNA "involved" section renders the same person
        // as a chip too, so scope to the mentioned-people section).
        final section = find.byKey(const ValueKey('mentioned-chips'));
        final chip = find.descendant(
          of: section,
          matching: find.ancestor(
            of: find.text(linkedPeople.first),
            matching: find.byType(AppLinkChip),
          ),
        );
        expect(chip, findsOneWidget);
        await _scrollTo(tester, chip);
        await tester.tap(chip);
        await _pump(tester);
        // The person's stories list opens (titled with the name).
        expect(find.byType(StoryCard), findsWidgets);
        await tester.pageBack();
        await _pump(tester);
        expect(find.text(buildStoryLayout(tariff, 'bn').oneLiner),
            findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  });
}
