/// Cross-edition synonym / word-family linking (Word Garden §3) and
/// the app-wide link system (A).
///
/// For EVERY word in the app, a synonym or word-family value that IS a
/// main word in any edition becomes a tappable teal link opening that
/// word's own detail page (with its own edition); anything else stays
/// plain text — never a dead link. Related words span all editions
/// too (cap 6, same article first, then family/synonym, then most
/// recent edition). One [LinkIndex] also covers stories (by edition +
/// id), people, places, topics/categories, timeline events and
/// knowledge-map nodes, rendered through [LinkedText] / [AppLinkChip]
/// with the same rule: a link only ever appears when its target
/// exists in the index.
///
/// 'provocation' (26 Nov) is the sample test case — with a CORRECTION
/// to the brief: re-counted against the bundled editions, NONE of its
/// synonyms ('incitement', 'instigation', 'goading') is a main word
/// anywhere (they only occur as synonym strings), and neither is any
/// of its family ('provoke', 'provocative', 'provocatively'), so all
/// six values must be plain. The general proof is a second word from
/// a different edition: 'transparency' (1 Nov) links 'accountability'
/// (26 Nov) and 'transparent' (15 Nov), and its related words span
/// editions too.
///
/// The story page itself is SPEC ONLY (the coordinator owns
/// story_detail_screen.dart): these tests cover what this brief
/// implemented — detail chips, related words, LinkedText, timeline
/// links, knowledge-map node links, and the quiz source-story link —
/// and say so where a story-page wire-up is only specified.
///
/// Edition data is loaded once in setUpAll (real async). Each test
/// gets a fresh AppState so SRS marks never leak between tests.
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/link_index.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/word_index.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/event_timeline_screen.dart';
import 'package:nirjas/screens/knowledge_data_screen.dart';
import 'package:nirjas/screens/quiz_screen.dart';
import 'package:nirjas/screens/word_detail_screen.dart';
import 'package:nirjas/services/tts_service.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_links.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/nirjas_components.dart';
import 'package:shared_preferences/shared_preferences.dart';

late List<Edition> allEditions;

Edition edition(String date) =>
    allEditions.firstWhere((e) => e.date == date);

VocabWord wordIn(String date, String headword) =>
    edition(date).words.firstWhere((w) => w.headword == headword);

Story storyIn(String date, String id) =>
    edition(date).stories.firstWhere((s) => s.id == id);

Future<AppState> freshState() async {
  SharedPreferences.setMockInitialValues({});
  final state = AppState();
  await state.init();
  await state.setEditions(allEditions, 0, null);
  // The app default is now English; these tests pin Bengali so the
  // Bengali labels they assert are deterministic.
  await state.setLang('bn');
  return state;
}

Future<void> _pump(WidgetTester tester, {int steps = 20}) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Fake TTS: records what it was asked to speak; [fail] makes
/// [speak] return false, like a phone with no TTS engine.
class FakeTts implements WordTts {
  final List<String> spoken = [];
  bool fail = false;

  @override
  Future<bool> speak(String text) async {
    if (fail) return false;
    spoken.add(text);
    return true;
  }

  @override
  Future<void> stop() async {}
}

Future<void> _pumpDetail(
  WidgetTester tester,
  AppState state,
  Edition ed,
  VocabWord word,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildLightTheme(),
      home: WordDetailScreen(
        edition: ed,
        word: word,
        state: state,
        tts: FakeTts(),
      ),
    ),
  );
  await _pump(tester);
}

/// Taps the word at [start]..[end] inside a pumped [LinkedText]
/// (its spans are separate TextSpans inside one RichText, so
/// find.text cannot address one word — tap its laid-out box).
Future<void> _tapSpanWord(
  WidgetTester tester,
  int start,
  int end,
) async {
  final paragraph =
      tester.renderObject<RenderParagraph>(find.byType(RichText));
  final boxes = paragraph.getBoxesForSelection(
    TextSelection(baseOffset: start, extentOffset: end),
  );
  expect(boxes, isNotEmpty);
  await tester.tapAt(paragraph.localToGlobal(boxes.first.toRect().center));
  await tester.pump();
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    final result = await loadEditions();
    allEditions = result.editions;
  });

  group('WordIndex (unit)', () {
    test('bundle size the index is built from', () {
      expect(allEditions.length, 26);
      expect(
        allEditions.fold<int>(0, (n, e) => n + e.stories.length),
        367,
      );
      // 519 distinct main headwords + 9 that only ever appear as
      // revision words.
      expect(
        WordIndex.fromEditions(allEditions).distinctWordCount,
        528,
      );
    });

    test('provocation correction: none of its synonyms is a main word',
        () {
      final index = WordIndex.fromEditions(allEditions);
      expect(index.lookup('provocation')?.edition.date, '2026-11-26');
      // The brief claimed incitement (4 Nov) and instigation (2 Nov)
      // were main words — they are not, in any bundled edition.
      expect(index.lookup('incitement'), isNull);
      expect(index.lookup('instigation'), isNull);
      expect(index.lookup('goading'), isNull);
      expect(index.lookup('provoke'), isNull);
      expect(index.lookup('provocative'), isNull);
      expect(index.lookup('provocatively'), isNull);
    });

    test('lookup is case-insensitive, trims, and matches exactly only',
        () {
      final index = WordIndex.fromEditions(allEditions);
      expect(index.lookup('accountability')?.edition.date, '2026-11-26');
      expect(index.lookup('ACCOUNTABILITY')?.edition.date, '2026-11-26');
      expect(index.lookup('  accountability  ')?.edition.date, '2026-11-26');
      expect(index.lookup('transparent')?.edition.date, '2026-11-15');
      // A prefix is not a headword; an empty string matches nothing.
      expect(index.lookup('accountab'), isNull);
      expect(index.lookup(''), isNull);
      expect(index.lookup('   '), isNull);
    });

    test('a repeated headword links to its most recent edition', () {
      final index = WordIndex.fromEditions(allEditions);
      // 'postpone' is a main word on both 13 and 17 Nov.
      expect(index.lookup('postpone')?.edition.date, '2026-11-17');
      expect(index.lookup('postpone')?.word.headword, 'postpone');
    });

    test('general links exist: transparency resolves across editions',
        () {
      final index = WordIndex.fromEditions(allEditions);
      expect(index.lookup('accountability')?.edition.date, '2026-11-26');
      expect(index.lookup('transparent')?.edition.date, '2026-11-15');
      expect(index.lookup('openness'), isNull);
      expect(index.lookup('clarity'), isNull);
      expect(index.lookup('honesty'), isNull);
    });
  });

  group('LinkIndex (unit)', () {
    test('people resolve across dates, newest first', () {
      final index = LinkIndex.fromEditions(allEditions);
      // 7 stories name Arief Hossain Khan (timeline people and/or
      // key_people); 10 name Donald Trump. Newest first throughout.
      final arief = index.storiesForPerson('Arief Hossain Khan');
      expect(arief.length, 7);
      expect(arief.first.edition.date, '2026-11-20');
      expect(arief.first.story.id, 'CA10');
      expect(arief.last.edition.date, '2026-11-01');
      final trump = index.storiesForPerson('Donald Trump');
      expect(trump.length, 10);
      expect(trump.first.edition.date, '2026-11-26');
      expect(trump.any((r) => r.key == '2026-11-26:CA03'), isTrue);
      expect(trump.any((r) => r.key == '2026-11-26:CA15'), isTrue);
      expect(index.storiesForPerson('Nobody Here At All'), isEmpty);
      expect(index.storiesForPerson(''), isEmpty);
    });

    test('places and categories resolve; unknown ones are empty', () {
      final index = LinkIndex.fromEditions(allEditions);
      final bangladesh = index.storiesForPlace('বাংলাদেশ');
      expect(bangladesh.isNotEmpty, isTrue);
      expect(bangladesh.first.edition.date, '2026-11-26');
      expect(index.storiesForPlace('Nowhereville'), isEmpty);
      expect(index.storiesForCategory('Economy & Banking').length, 145);
      expect(index.storiesForCategory('No Such Topic'), isEmpty);
    });

    test('storyForKey resolves "date:CA##" and rejects bad keys', () {
      final index = LinkIndex.fromEditions(allEditions);
      final ref = index.storyForKey('2026-11-19:CA04');
      expect(ref, isNotNull);
      expect(ref!.edition.date, '2026-11-19');
      expect(ref.story.id, 'CA04');
      expect(index.storyForKey('2026-11-19:CA99'), isNull);
      expect(index.storyForKey('not-a-key'), isNull);
      expect(index.storyForKey(''), isNull);
    });

    test('keywords resolve to the stories that carry them', () {
      final index = LinkIndex.fromEditions(allEditions);
      final story = storyIn('2026-11-17', 'CA01');
      expect(story.keywords, isNotEmpty);
      final refs = index.storiesForKeyword(story.keywords.first);
      expect(refs.any((r) => r.key == '2026-11-17:CA01'), isTrue);
      expect(index.storiesForKeyword('no-such-keyword'), isEmpty);
    });

    test('knowledge-map vocabulary node resolves to its word', () {
      final index = LinkIndex.fromEditions(allEditions);
      final ed = edition('2026-11-18');
      final story = storyIn('2026-11-18', 'CA06');
      // The data swaps the labels for vocabulary nodes: the English
      // word sits in label_bn ('anarchy'), the Bengali in label_en.
      final node = story.knowledgeMap!.nodes.firstWhere(
        (n) => n.kind == 'vocabulary' && n.labelBn == 'anarchy',
      );
      final entry = index.wordForNode(node);
      expect(entry?.word.headword, 'anarchy');
      expect(entry?.edition.date, '2026-11-18');
      // A node never links to its own story…
      final own = index.storyInEdition(ed, 'CA06')!;
      expect(
        index.storiesForNode(node, exclude: own)
            .any((r) => r.key == own.key),
        isFalse,
      );
      // …but without the exclusion the own story is in the index.
      expect(
        index.storiesForNode(node).any((r) => r.key == own.key),
        isTrue,
      );
      // An institution node is no word anywhere: never a dead link.
      const institution = KnowledgeMapNode(
        id: 'x',
        labelBn: 'Bangladesh Bank',
        kind: 'institution',
      );
      expect(index.wordForNode(institution), isNull);
    });
  });

  group('word detail — linked values (widget, neo-brutalist)', () {
    testWidgets(
        'provocation: every synonym and family value is plain, never a dead link',
        (tester) async {
      final state = await freshState();
      await _pumpDetail(
        tester,
        state,
        edition('2026-11-26'),
        wordIn('2026-11-26', 'provocation'),
      );

      expect(find.text('সমার্থক শব্দ'), findsOneWidget);
      expect(find.text('শব্দপরিবার'), findsOneWidget);
      // Display is Title Case (brief (B)); the keys stay raw.
      for (final item in [
        'incitement',
        'instigation',
        'goading',
        'provoke',
        'provocative',
        'provocatively',
      ]) {
        expect(
          find.byKey(ValueKey('word-text:$item')),
          findsOneWidget,
          reason: '$item must be plain text',
        );
        expect(
          find.byKey(ValueKey('linked-word:$item')),
          findsNothing,
          reason: '$item must never be a link',
        );
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'transparency: accountability and transparent link, the rest stay plain',
        (tester) async {
      final state = await freshState();
      await _pumpDetail(
        tester,
        state,
        edition('2026-11-01'),
        wordIn('2026-11-01', 'transparency'),
      );

      for (final item in ['accountability', 'transparent']) {
        expect(
          find.byKey(ValueKey('linked-word:$item')),
          findsOneWidget,
          reason: '$item must be a linked value',
        );
      }
      for (final item in [
        'openness',
        'clarity',
        'honesty',
        'transparently',
        'transparencies',
      ]) {
        expect(
          find.byKey(ValueKey('word-text:$item')),
          findsOneWidget,
          reason: '$item must be plain text',
        );
        expect(find.byKey(ValueKey('linked-word:$item')), findsNothing);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'tapping accountability opens the 26 Nov word with its own meaning and edition',
        (tester) async {
      final state = await freshState();
      await _pumpDetail(
        tester,
        state,
        edition('2026-11-01'),
        wordIn('2026-11-01', 'transparency'),
      );

      await tester.ensureVisible(
        find.byKey(const ValueKey('linked-word:accountability')),
      );
      await _pump(tester);
      await tester.tap(
        find.byKey(const ValueKey('linked-word:accountability')),
      );
      await _pump(tester);

      // The opened page is the 26 Nov word, not the 1 Nov one: its
      // own Bangla meaning and its ADDED ON row (২৬ নভেম্বর ২০২৬).
      expect(find.text('জবাবদিহি; দায়বদ্ধতা'), findsOneWidget);
      expect(find.text('যোগ করা হয়েছে'), findsOneWidget);
      expect(find.text('২৬ নভেম্বর ২০২৬'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'related words span editions: transparency lists accountability and transparent',
        (tester) async {
      final state = await freshState();
      await _pumpDetail(
        tester,
        state,
        edition('2026-11-01'),
        wordIn('2026-11-01', 'transparency'),
      );

      expect(find.text('সম্পর্কিত শব্দ'), findsOneWidget);
      // Same article (1 Nov): scrutiny. Cross-edition family links:
      // accountability (26 Nov) and transparent (15 Nov).
      expect(
        find.byKey(const ValueKey('related-word-chip:scrutiny')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('related-word-chip:accountability')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('related-word-chip:transparent')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'tapping a cross-edition related word opens it with its own edition',
        (tester) async {
      final state = await freshState();
      await _pumpDetail(
        tester,
        state,
        edition('2026-11-01'),
        wordIn('2026-11-01', 'transparency'),
      );

      await tester.ensureVisible(
        find.byKey(const ValueKey('related-word-chip:transparent')),
      );
      await _pump(tester);
      await tester.tap(
        find.byKey(const ValueKey('related-word-chip:transparent')),
      );
      await _pump(tester);

      expect(find.text('স্বচ্ছ; প্রকাশ্য'), findsOneWidget);
      expect(find.text('যোগ করা হয়েছে'), findsOneWidget);
      expect(find.text('১৫ নভেম্বর ২০২৬'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });

  group('LinkedText (widget)', () {
    testWidgets('a known headword taps through, an unknown word does not',
        (tester) async {
      final index = WordIndex.fromEditions(allEditions);
      expect(index.lookup('calm'), isNull);
      final tapped = <WordIndexEntry>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: Scaffold(
            body: Center(
              child: LinkedText(
                text: 'The provocation caused scrutiny and calm.',
                index: index,
                onWordTap: tapped.add,
              ),
            ),
          ),
        ),
      );
      await _pump(tester);

      // 'provocation' is a headword (26 Nov): tapping it fires.
      await _tapSpanWord(tester, 4, 15);
      expect(tapped.map((e) => e.word.headword), ['provocation']);
      expect(tapped.first.edition.date, '2026-11-26');
      // 'scrutiny' is a headword too (1 Nov): tapping it fires.
      await _tapSpanWord(tester, 24, 32);
      expect(tapped.map((e) => e.word.headword),
          ['provocation', 'scrutiny']);
      // 'calm' is no headword anywhere: tapping it fires nothing.
      await _tapSpanWord(tester, 38, 42);
      expect(tapped.length, 2);
      expect(tester.takeException(), isNull);
    });
  });

  /// Expands the timeline event matching [matches] and opens its
  /// deep view ('গভীরে দেখুন'), where the link rows live. The
  /// displayed title comes from the LOADED event (the Bengali overlay
  /// can replace the data file's title), and the tap uses the LAST
  /// match: the story headline above the list can repeat an event's
  /// title, and the card is the last occurrence.
  Future<void> expandEvent(
    WidgetTester tester,
    Story story,
    bool Function(TimelineEvent event) matches,
  ) async {
    final idx = story.timeline.indexWhere(matches);
    expect(idx, greaterThanOrEqualTo(0));
    final ev = story.timeline[idx];
    final title =
        ev.titleBn.isNotEmpty ? ev.titleBn : (ev.titleEn ?? '');
    expect(title, isNotEmpty);
    // The event list builds lazily: drag until this card exists
    // (its title is otherwise not in the tree at all), and keep
    // dragging until the title sits inside the tappable band — the
    // card can be built by the cache extent while still below the
    // viewport, and ensureVisible does not reliably bring it up on
    // this screen. Tap the LAST match: the story headline above the
    // list can repeat an event's title, and the card is the last
    // occurrence.
    for (var i = 0; i < 20; i++) {
      final found = find.text(title).evaluate();
      if (found.isNotEmpty) {
        final dy = tester.getCenter(find.text(title).last).dy;
        if (dy > 120 && dy < 460) break;
      }
      await tester.drag(
        find.byType(ListView).first,
        const Offset(0, -100),
      );
      await _pump(tester);
    }
    expect(find.text(title), findsWidgets);
    await tester.tap(find.text(title).last);
    await _pump(tester);
    // The expanded card's 'গভীরে দেখুন' button sits at the card's
    // bottom and can be below the fold: drag it into the tappable
    // band the same way before tapping it.
    for (var i = 0; i < 20; i++) {
      final found = find.text('গভীরে দেখুন').evaluate();
      if (found.isNotEmpty) {
        final dy = tester.getCenter(find.text('গভীরে দেখুন')).dy;
        if (dy > 120 && dy < 460) break;
      }
      await tester.drag(
        find.byType(ListView).first,
        const Offset(0, -100),
      );
      await _pump(tester);
    }
    await tester.tap(find.text('গভীরে দেখুন'));
    await _pump(tester);
  }

  /// Drags the timeline list until [finder] sits inside the
  /// tappable band, then taps it. ensureVisible does not reliably
  /// bring an expanded card's deep rows up on this screen (the
  /// expanded card pushes its link rows below the fold).
  Future<void> tapInList(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 20; i++) {
      if (finder.evaluate().isNotEmpty) {
        final dy = tester.getCenter(finder).dy;
        if (dy > 120 && dy < 460) break;
      }
      await tester.drag(
        find.byType(ListView).first,
        const Offset(0, -100),
      );
      await _pump(tester);
    }
    await tester.tap(finder);
    await _pump(tester);
  }

  group('timeline linking (widget)', () {
    testWidgets(
        'a timeline vocab word links to its word detail (17 Nov CA01)',
        (tester) async {
      final state = await freshState();
      final ed = edition('2026-11-17');
      final story = storyIn('2026-11-17', 'CA01');
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: EventTimelineScreen(edition: ed, story: story, state: state),
        ),
      );
      await _pump(tester);

      await expandEvent(
        tester,
        story,
        (e) => e.vocab.contains('auction'),
      );

      // 'auction' IS a main word (13 Nov) → a link; 'reserve' is
      // NOT → plain text, never a dead link.
      expect(
        find.byKey(const ValueKey('timeline-word:auction')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('timeline-word:reserve')),
        findsNothing,
      );
      expect(find.text('Reserve'), findsWidgets);

      await tapInList(
        tester,
        find.byKey(const ValueKey('timeline-word:auction')),
      );

      final auction = wordIn('2026-11-13', 'auction');
      expect(find.text(auction.banglaMeaning!), findsOneWidget);
      expect(find.text('যোগ করা হয়েছে'), findsOneWidget);
      expect(find.text('১৩ নভেম্বর ২০২৬'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'a timeline person links to their most recent other story, and back returns',
        (tester) async {
      final state = await freshState();
      final ed = edition('2026-11-19');
      final story = storyIn('2026-11-19', 'CA11');
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: EventTimelineScreen(edition: ed, story: story, state: state),
        ),
      );
      await _pump(tester);

      await expandEvent(
        tester,
        story,
        (e) => e.people.contains('Arief Hossain Khan'),
      );

      // Arief Hossain Khan appears in 19 Nov CA11 and 20 Nov CA10:
      // the chip links to the most recent one (20 Nov).
      await tapInList(
        tester,
        find.byKey(
          const ValueKey('timeline-person:Arief Hossain Khan'),
        ),
      );

      // The pushed page is the 20 Nov story (Bengali headline in bn
      // mode), not the 19 Nov one.
      final target = storyIn('2026-11-20', 'CA10');
      expect(find.text(target.headlineIn('bn')), findsWidgets);
      await tester.pageBack();
      await _pump(tester);
      expect(find.text(story.headlineIn('bn')), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a linked-story chip opens that story, and back returns',
        (tester) async {
      final state = await freshState();
      final ed = edition('2026-11-17');
      final story = storyIn('2026-11-17', 'CA01');
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: EventTimelineScreen(edition: ed, story: story, state: state),
        ),
      );
      await _pump(tester);

      await expandEvent(
        tester,
        story,
        (e) => e.linkedStoryIds.contains('2026-11-19:CA04'),
      );

      await tapInList(
        tester,
        find.byKey(const ValueKey('timeline-story:2026-11-19:CA04')),
      );

      final target = storyIn('2026-11-19', 'CA04');
      expect(find.text(target.headlineIn('bn')), findsWidgets);
      await tester.pageBack();
      await _pump(tester);
      expect(find.text(story.headlineIn('bn')), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });

  group('knowledge-map linking (widget)', () {
    testWidgets('a vocabulary node links to its word detail',
        (tester) async {
      final state = await freshState();
      final ed = edition('2026-11-18');
      final story = storyIn('2026-11-18', 'CA06');
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: KnowledgeMapScreen(edition: ed, story: story, state: state),
        ),
      );
      await _pump(tester);

      // The node chip shows label_bn — for vocabulary nodes the
      // English word ('anarchy', a main word on 18 Nov).
      //
      // Pump after ensureVisible: tester.ensureVisible is only
      // Scrollable.ensureVisible (a zero-duration jumpTo), so the
      // scroll offset changes but the render tree does not re-lay
      // out until a frame is pumped — and tap() reads the chip's
      // position from the render tree. Since the sweep (2026-11-28)
      // the CA06 map canvas is taller (three labels need 3 lines
      // even at 1.0x), the bottom 'anarchy' node sits 40px below
      // the fold before the scroll; without this pump the tap
      // reads the stale pre-scroll position (400, 640) and hits
      // nothing, so the sheet never opens.
      await tester.ensureVisible(find.text('anarchy').first);
      await tester.pump();
      await tester.tap(find.text('anarchy').first);
      await _pump(tester);

      expect(find.text('সংযুক্ত'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey('km-word:anarchy')),
      );
      await tester.tap(find.byKey(const ValueKey('km-word:anarchy')));
      await _pump(tester);

      final anarchy = wordIn('2026-11-18', 'anarchy');
      expect(find.text(anarchy.banglaMeaning!), findsOneWidget);
      expect(find.text('যোগ করা হয়েছে'), findsOneWidget);
      expect(find.text('১৮ নভেম্বর ২০২৬'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });

  group('quiz source-story link (widget)', () {
    testWidgets('an MCQ links back to its source story, and back returns',
        (tester) async {
      final state = await freshState();
      final ed = edition('2026-11-26');
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: QuizScreen(state: state, edition: ed),
        ),
      );
      await _pump(tester);

      await tester.tap(find.text(state.t('startQuiz')));
      await _pump(tester);

      // Question 1 comes from CA01: the source-story link is shown
      // only AFTER an answer is picked (Phase 3: the link must not
      // reveal the answer before the reader answers). ensureVisible
      // first: a bare tap on the option can be swallowed while the
      // question list is still settling.
      await tester.ensureVisible(find.byType(NirjasAnswerOption).first);
      await tester.tap(find.byType(NirjasAnswerOption).first);
      await _pump(tester);
      expect(find.text('উৎস নিবন্ধটি দেখুন'), findsOneWidget);
      await tester.ensureVisible(find.text('উৎস নিবন্ধটি দেখুন'));
      await tester.tap(find.text('উৎস নিবন্ধটি দেখুন'));
      await _pump(tester);

      // The story page shows the Bengali headline in bn mode.
      final story = storyIn('2026-11-26', 'CA01');
      expect(find.text(story.headlineIn('bn')), findsWidgets);
      await tester.pageBack();
      await _pump(tester);
      expect(find.text('উৎস নিবন্ধটি দেখুন'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
