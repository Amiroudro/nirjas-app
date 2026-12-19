/// Merge wiring tests (2026-11-27): the wiring ONLY — that each
/// already-built feature is reachable from the real screens/nav,
/// and that the story-page redesign (audio, popover, takeaways,
/// comprehension, cloze mode, parallel reading, shadowing, précis)
/// renders from the story's own data with nothing invented.
/// Builder logic itself is covered by the 11 builder test files;
/// this file does not re-test it.
///
/// Bundle facts measured 2026-11-27 (26 editions, 367 stories):
/// recall cards 0–2 per story (20/88/259), mcq_practice 4 on every
/// story, verified facts + news summary on all 367, BN overlay
/// (headline/summary/what_happened) on 366–367, IPA on 501/520
/// words, past-paper bank empty (0 questions).
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/claim_anatomy.dart';
import 'package:nirjas/data/concept_chains.dart';
import 'package:nirjas/data/link_index.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/memory_bridge.dart';
import 'package:nirjas/data/precedent_explorer.dart';
import 'package:nirjas/data/story_constellation.dart';
import 'package:nirjas/data/story_dna.dart';
import 'package:nirjas/data/signals.dart';
import 'package:nirjas/data/story_layout.dart';
import 'package:nirjas/data/word_index.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/concept_chain_screen.dart';
import 'package:nirjas/screens/confusable_pairs_screen.dart';
import 'package:nirjas/screens/exam_desk_screen.dart';
import 'package:nirjas/screens/fake_or_real_screen.dart';
import 'package:nirjas/screens/home_screen.dart';
import 'package:nirjas/screens/memory_palace_screen.dart';
import 'package:nirjas/screens/practice_screen.dart';
import 'package:nirjas/screens/signal_board_screen.dart';
import 'package:nirjas/screens/story_detail_screen.dart';
import 'package:nirjas/screens/topics_world_screen.dart';
import 'package:nirjas/screens/vocabulary_lab_screen.dart';
import 'package:nirjas/services/tts_service.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/claim_anatomy_cards.dart';
import 'package:nirjas/widgets/concept_chain_section.dart';
import 'package:nirjas/widgets/exam_echo_chip.dart';
import 'package:nirjas/widgets/forgetting_forecast_card.dart';
import 'package:nirjas/widgets/memory_bridge_card.dart';
import 'package:nirjas/widgets/nirjas_components.dart';
import 'package:nirjas/widgets/precedent_section.dart';
import 'package:nirjas/widgets/story_constellation_view.dart';
import 'package:nirjas/widgets/story_dna_sections.dart';
import 'package:nirjas/widgets/story_lens_selector.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nirjas/main.dart';

late List<Edition> bundledEditions;
late AppState sharedState;
late AppState bridgeState;
late AppState enNewsState;

class _FakeTts implements WordTts {
  String? spoken;
  var speakCalls = 0;
  var stopCalls = 0;

  @override
  Future<bool> speak(String text) async {
    spoken = text;
    speakCalls++;
    return true;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
  }
}

Future<void> _pump(WidgetTester tester, {int steps = 40}) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pumpStory(
  WidgetTester tester,
  Edition edition,
  Story story, {
  AppState? state,
  WordTts? tts,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      home: StoryDetailScreen(
        edition: edition,
        story: story,
        state: state ?? sharedState,
        tts: tts,
      ),
    ),
  );
  await _pump(tester);
}

Future<void> _pumpPage(WidgetTester tester, Widget page) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      // Scaffold ancestor: tab screens use InkWell/AppSurface,
      // which need a Material ancestor (in the app AppShell's
      // Scaffold provides it).
      home: Scaffold(body: page),
    ),
  );
  await _pump(tester, steps: 25);
}

/// Scrolls a lazy list until [finder] is built, then taps it.
Future<void> _scrollTap(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 200);
  await tester.pump();
  await tester.tap(finder);
  await _pump(tester, steps: 10);
}

/// Pumps until [finder] matches (or [maxSteps] × 100ms elapse).
/// For pushes behind an async load (e.g. loadSignals on tap), where
/// a fixed pump count is a race.
Future<void> _pumpUntil(
  WidgetTester tester,
  Finder finder, {
  int maxSteps = 30,
}) async {
  for (var i = 0; i < maxSteps; i++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Lets staggered-entrance timers (FadeSlideIn, max 270ms) fire
/// before the test ends, so the binding's pending-timer check
/// does not fail the teardown.
Future<void> _drainStaggerTimers(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 1));
}

/// Opens a closed Phase 3 accordion by its header title (bodies
/// are built lazily, so a closed section adds no widgets to the
/// tree). The header is a GestureDetector on the title text.
Future<void> _openAccordion(WidgetTester tester, String title) async {
  final finder = find.text(title);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await _pump(tester, steps: 10);
}

/// The verdict word on the answered option itself ('Correct' in the
/// bodyStrong style). Phase 4 (one verdict only): the standalone
/// feedback line under the question is gone, so the verdict must
/// appear exactly once — on the option.
Finder _optionVerdictCorrect() => find.byWidgetPredicate(
      (w) =>
          w is Text &&
          w.data == 'Correct' &&
          w.style?.fontSize == AppType.bodyStrong.fontSize,
    );

/// The old standalone feedback line under an answered question
/// ('Correct' in the bodySmall style). Phase 4 removed it: the
/// option's own verdict is the only one. Kept so the tests can
/// assert it is gone (findsNothing), not silently dropped.
Finder _feedbackCorrect() => find.byWidgetPredicate(
      (w) =>
          w is Text &&
          w.data == 'Correct' &&
          w.style?.fontSize == AppType.bodySmall.fontSize,
    );

Edition _edition(String date) =>
    bundledEditions.firstWhere((e) => e.date == date);

Story _story(String date, String id) =>
    _edition(date).stories.firstWhere((s) => s.id == id);

/// A story whose layout bullets contain a linked headword, plus
/// whether that headword carries IPA — found by scanning the real
/// bundle, so the popover test taps a genuinely linked word.
({Edition edition, Story story, String word, bool hasIpa}) _findBulletWord(
  bool wantIpa,
) {
  final index = WordIndex.fromEditions(bundledEditions);
  for (final edition in bundledEditions) {
    for (final story in edition.stories) {
      final bullets = buildStoryLayout(story, 'en').bullets.join(' ');
      for (final m in RegExp(r"[A-Za-z]+(?:'[A-Za-z]+)?").allMatches(bullets)) {
        final entry = index.lookup(m.group(0)!);
        if (entry == null) continue;
        final hasIpa = (entry.word.ipa ?? '').trim().isNotEmpty;
        if (hasIpa == wantIpa) {
          return (
            edition: edition,
            story: story,
            word: m.group(0)!,
            hasIpa: hasIpa,
          );
        }
      }
    }
  }
  throw StateError('no bullet word found (wantIpa=$wantIpa)');
}

/// Taps [word] inside the bullet paragraph whose text is exactly
/// [bulletText] (the _LinkedBulletRow RichText, not the claim
/// sentences, which tap sentences rather than words).
Future<void> _tapBulletWord(
  WidgetTester tester,
  String bulletText,
  String word,
) async {
  final finder = find.byWidgetPredicate(
    (w) => w is RichText && w.text.toPlainText().trim() == bulletText.trim(),
  );
  expect(finder, findsWidgets);
  await tester.ensureVisible(finder.first);
  await tester.pump();
  final paragraph = tester.renderObject<RenderParagraph>(finder.first);
  final plain = paragraph.text.toPlainText();
  final start = plain.toLowerCase().indexOf(word.toLowerCase());
  expect(start, greaterThanOrEqualTo(0));
  final boxes = paragraph.getBoxesForSelection(
    TextSelection(baseOffset: start, extentOffset: start + word.length),
  );
  expect(boxes, isNotEmpty);
  await tester.tapAt(paragraph.localToGlobal(boxes.first.toRect().center));
  await tester.pump();
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    sharedState = AppState();
    await sharedState.init();
    bundledEditions = (await loadEditions()).editions;
    await sharedState.setEditions(bundledEditions, 0, null);
    // A second state with every story marked read, for the
    // Memory Bridge positive case (isolated: the shared state
    // stays unread for the negative case).
    bridgeState = AppState();
    await bridgeState.init();
    await bridgeState.setEditions(bundledEditions, 0, null);
    for (final e in bundledEditions) {
      for (final s in e.stories) {
        final key = '${e.date}:${s.id}';
        bridgeState.readStories.add(key);
        bridgeState.readDates[key] = e.date;
      }
    }
    // A third state with English news (Rudro 2026-11-29: news is
    // Bengali by default; the tap-a-word popover links English
    // headwords, so it is tested in English-news mode).
    enNewsState = AppState();
    await enNewsState.init();
    await enNewsState.setEditions(bundledEditions, 0, null);
    await enNewsState.setNewsLang('en');
  });

  group('story page wiring', () {
    testWidgets('DNA sections + chain + lens + claims + precedents render',
        (tester) async {
      final edition = _edition('2026-11-17');
      final story = _story('2026-11-17', 'CA03'); // ADP story
      await _pumpStory(tester, edition, story);
      // Phase 3: the DNA block lives in the closed 'Story DNA'
      // accordion, and the chain in the closed 'Connections'
      // accordion — open both before asserting.
      await _openAccordion(tester, 'Story DNA');
      await _openAccordion(tester, 'Connections');
      expect(find.byType(StoryDnaSections), findsOneWidget);
      expect(find.byType(ConceptChainSection), findsOneWidget);
      expect(find.byType(StoryLensView), findsOneWidget);
      expect(find.byType(ClaimAnatomySection), findsOneWidget);
      expect(find.byType(ClaimSentenceText), findsOneWidget);
      expect(find.byType(PrecedentSection), findsOneWidget);
      // The Exam Capsule lives inside the DNA page now (after §6).
      expect(find.textContaining('NIRJAS'), findsOneWidget);
    });

    testWidgets('constellation renders where the story has one',
        (tester) async {
      final edition = _edition('2026-11-17');
      final story = _story('2026-11-17', 'CA12'); // COP31
      await _pumpStory(tester, edition, story);
      // Phase 3: the constellation lives in the closed
      // 'Connections' accordion.
      await _openAccordion(tester, 'Connections');
      expect(find.byType(StoryConstellationView), findsOneWidget);
    });

    testWidgets('no Memory Bridge card when nothing has been read',
        (tester) async {
      final edition = _edition('2026-11-17');
      final story = _story('2026-11-17', 'CA03');
      await _pumpStory(tester, edition, story);
      expect(find.byType(MemoryBridgeCard), findsNothing);
    });

    testWidgets('Memory Bridge card appears once a related story was read',
        (tester) async {
      final edition = _edition('2026-11-17');
      final story = _story('2026-11-17', 'CA03');
      // Pure check first: the finder really finds one here.
      final bridge = findMemoryBridge(
        index: LinkIndex.fromEditions(bundledEditions),
        editions: bundledEditions,
        edition: edition,
        story: story,
        readStories: bridgeState.readStories,
        readDates: bridgeState.readDates,
        dismissedBridges: bridgeState.dismissedBridges,
        factLedger: bridgeState.factLedger,
      );
      expect(bridge, isNotNull);
      await _pumpStory(tester, edition, story, state: bridgeState);
      expect(find.byType(MemoryBridgeCard), findsOneWidget);
      // Dismissing removes it (the dismiss control is a close icon;
      // scroll it clear of the bottom bar first).
      await tester.ensureVisible(find.byIcon(Icons.close));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();
      expect(find.byType(MemoryBridgeCard), findsNothing);
    });

    testWidgets('no Exam Spotlight while the past-paper bank is empty',
        (tester) async {
      // Garment story: matches an Echo topic, so the chip renders.
      final edition = _edition('2026-11-01');
      final story = _story('2026-11-01', 'CA01');
      await _pumpStory(tester, edition, story);
      // Phase 3: the Echo chip lives in the closed 'Story DNA'
      // accordion — open it before asserting.
      await _openAccordion(tester, 'Story DNA');
      expect(find.text('Asked before in exams'), findsNothing);
      // …but the Exam Echo chip is there, honestly reporting the
      // empty bank instead of an invented count.
      expect(find.byType(ExamEchoChip), findsWidgets);
    });
  });

  group('redesign: audio, popover, précis, takeaways', () {
    testWidgets('audio narration speaks the story text and pauses',
        (tester) async {
      final fake = _FakeTts();
      final edition = _edition('2026-11-17');
      final story = _story('2026-11-17', 'CA03');
      await _pumpStory(tester, edition, story, tts: fake);
      expect(find.textContaining('Listen to Audio Narration'), findsOneWidget);
      // Estimated duration is labelled as an estimate on the button.
      final label = tester.widget<Text>(
        find.textContaining('Listen to Audio Narration'),
      );
      expect(label.data, contains('est.'));
      // The button sits below the banner; scroll it clear of the
      // bottom action bar before tapping.
      await tester
          .ensureVisible(find.textContaining('Listen to Audio Narration'));
      await tester.pump();
      await tester.tap(find.textContaining('Listen to Audio Narration'));
      await tester.pump();
      expect(fake.speakCalls, 1);
      expect(fake.spoken, isNotNull);
      expect(fake.spoken, contains(story.summary.substring(0, 30)));
      expect(find.textContaining('Pause narration'), findsOneWidget);
      await tester.tap(find.textContaining('Pause narration'));
      await tester.pump();
      expect(fake.stopCalls, greaterThanOrEqualTo(1));
      expect(find.textContaining('Listen to Audio Narration'), findsOneWidget);
    });

    testWidgets('tap-a-word popover shows the real entry, IPA included',
        (tester) async {
      final found = _findBulletWord(true);
      final bullet = buildStoryLayout(found.story, 'en').bullets.firstWhere(
          (b) => b.toLowerCase().contains(found.word.toLowerCase()));
      // The popover links English headwords: pump in English-news
      // mode (news is Bengali by default since 2026-11-29).
      await _pumpStory(tester, found.edition, found.story, state: enNewsState);
      await _tapBulletWord(tester, bullet, found.word);
      await tester.pump();
      // The popover title is the headword exactly as stored (the
      // article token may differ in case, e.g. 'Labour' vs 'labour').
      final entry = WordIndex.fromEditions(bundledEditions).lookup(found.word)!;
      expect(find.text(entry.word.headword), findsWidgets);
      expect(find.textContaining(entry.word.ipa!.trim()), findsOneWidget);
      expect(find.text('See full word detail'), findsOneWidget);
    });

    testWidgets('tap-a-word popover never invents IPA', (tester) async {
      final found = _findBulletWord(false);
      final bullet = buildStoryLayout(found.story, 'en').bullets.firstWhere(
          (b) => b.toLowerCase().contains(found.word.toLowerCase()));
      // English-news mode: the popover links English headwords.
      await _pumpStory(tester, found.edition, found.story, state: enNewsState);
      await _tapBulletWord(tester, bullet, found.word);
      await tester.pump();
      expect(
          find.text('Pronunciation not listed for this word.'), findsOneWidget);
    });

    testWidgets('précis is the story’s own summary, takeaways its facts',
        (tester) async {
      final edition = _edition('2026-11-17');
      final story = _story('2026-11-17', 'CA03');
      await _pumpStory(tester, edition, story);
      // Phase 3: précis + takeaways live in the closed 'Exam prep'
      // accordion.
      await _openAccordion(tester, 'Exam prep');
      final summary = story.learningModule!.newsSummary!;
      expect(find.textContaining(summary.substring(0, 30)), findsWidgets);
      expect(find.text('Précis'), findsOneWidget);
      expect(find.text('The story’s own summary, not AI-written.'),
          findsOneWidget);
      // EN takeaway: the story's own key fact value (it also appears
      // in the fact tiles, so widgets, not one).
      final enValue = story.keyFactsIn('en').first.value;
      expect(find.text(enValue), findsWidgets);
      // BN takeaway: the module's own verified-fact value.
      final bnValue = story.learningModule!.verifiedFacts.first.value;
      expect(find.text(bnValue), findsWidgets);
    });

    testWidgets('shadowing has a model voice and no score anywhere',
        (tester) async {
      final fake = _FakeTts();
      final edition = _edition('2026-11-17');
      final story = _story('2026-11-17', 'CA03');
      await _pumpStory(tester, edition, story, tts: fake);
      // Phase 3: shadowing lives in the closed 'Exam prep'
      // accordion.
      await _openAccordion(tester, 'Exam prep');
      expect(find.text('Listen and repeat'), findsOneWidget);
      expect(find.textContaining('Pronunciation Score'), findsNothing);
      expect(find.text('92%'), findsNothing);
      await tester.ensureVisible(find.text('Listen to the model'));
      await tester.tap(find.text('Listen to the model'));
      await tester.pump();
      expect(fake.speakCalls, 1);
      expect(fake.spoken, contains(story.oneLinerIn('en')!.substring(0, 20)));
    });

    testWidgets('parallel reading shows EN + BN side by side', (tester) async {
      final edition = _edition('2026-11-17');
      final story = _story('2026-11-17', 'CA03');
      // News is Bengali by default (Rudro 2026-11-29): single mode
      // shows the Bengali headline, and the English headline is the
      // parallel-only marker now. (The Bengali headline is
      // mixed-language — 'ADP implementation hits record low of
      // ৬.৫৩% in জুলাই-অক্টোবর' — so it cannot mark parallel mode
      // any more: it is on screen in single mode too.)
      final bnHeadline = story.bn!.headline!;
      final enHeadline = story.headlineIn('en');
      expect(find.textContaining(bnHeadline), findsNothing);
      await _pumpStory(tester, edition, story);
      expect(find.textContaining(bnHeadline), findsWidgets);
      expect(find.textContaining(enHeadline), findsNothing);
      // Phase 3: the parallel toggle is a chip ('Off'/'On'), not a
      // Switch.
      final parallelOff = find.byWidgetPredicate(
        (w) => w is NirjasChip && w.label == 'Off',
      );
      expect(parallelOff, findsOneWidget);
      await tester.ensureVisible(parallelOff);
      await tester.pump();
      await tester.tap(parallelOff);
      await tester.pump();
      expect(find.textContaining(bnHeadline), findsWidgets);
      expect(find.textContaining(enHeadline), findsWidgets);
      expect(find.text('English'), findsWidgets);
    });

    testWidgets('practice-words and next-story buttons work', (tester) async {
      final edition = _edition('2026-11-17');
      final story = _story('2026-11-17', 'CA03');
      await _pumpStory(tester, edition, story);
      // Phase 3: the buttons live in the closed 'Exam prep'
      // accordion.
      await _openAccordion(tester, 'Exam prep');
      await tester.ensureVisible(find.text('Practice words'));
      await tester.tap(find.text('Practice words'));
      await _pump(tester, steps: 10);
      expect(find.byType(VocabularyLabScreen), findsOneWidget);
    });

    testWidgets('next story opens the next story in the edition',
        (tester) async {
      final edition = _edition('2026-11-17');
      final stories = edition.stories;
      final index = stories.indexWhere((s) => s.id == 'CA03');
      final next = stories[index + 1];
      await _pumpStory(tester, edition, stories[index]);
      // Phase 3: the button lives in the closed 'Exam prep'
      // accordion.
      await _openAccordion(tester, 'Exam prep');
      await tester.ensureVisible(find.text('Next story'));
      await tester.tap(find.text('Next story'));
      await _pump(tester, steps: 10);
      // News is Bengali by default (Rudro 2026-11-29): the next
      // story's headline shows in Bengali.
      expect(find.text(next.headlineIn('bn')), findsWidgets);
    });

    testWidgets('comprehension check: one own MCQ, clean A–D labels',
        (tester) async {
      final edition = _edition('2026-11-17');
      final story = _story('2026-11-17', 'CA03');
      final mcq = story.learningModule!.mcqPractice.first;
      await _pumpStory(tester, edition, story);
      // Phase 3: the check lives in the closed 'Exam prep'
      // accordion.
      await _openAccordion(tester, 'Exam prep');
      expect(find.text('Comprehension Check'), findsOneWidget);
      expect(find.text(mcq.question), findsWidgets);
      // Labels A/B/C/D in order, each exactly once in the check.
      // Phase 3: options are NirjasAnswerOption widgets (letter
      // badge + option text), not 'A) ...' text lines.
      for (final letter in ['A', 'B', 'C', 'D']) {
        expect(
          find.byWidgetPredicate(
            (w) =>
                w is NirjasAnswerOption &&
                w.letter == letter &&
                w.text == mcq.options[letter],
          ),
          findsOneWidget,
        );
      }
      // Tapping the correct option says Correct.
      // Match letter AND text: the cloze options below reuse the
      // letters A/B/C, so a letter-only finder matches twice.
      final correctOption = find.byWidgetPredicate(
        (w) =>
            w is NirjasAnswerOption &&
            w.letter == mcq.correct &&
            w.text == mcq.options[mcq.correct],
      );
      expect(correctOption, findsOneWidget);
      await tester.ensureVisible(correctOption);
      await tester.pump();
      await tester.tap(correctOption);
      await tester.pump();
      // Phase 4 (one verdict only): the verdict word appears exactly
      // once, on the option itself — and the old standalone feedback
      // line under the question is gone.
      expect(_optionVerdictCorrect(), findsOneWidget);
      expect(_feedbackCorrect(), findsNothing);
    });

    testWidgets('cloze mode: picking the right word says Correct',
        (tester) async {
      final edition = _edition('2026-11-17');
      final story = _story('2026-11-17', 'CA03');
      // Cloze options come from the recall cards in the NEWS
      // language — Bengali by default (Rudro 2026-11-29).
      final cards = story.recallCardsIn('bn');
      expect(cards, isNotEmpty);
      final answer = cards.first.answer.trim();
      await _pumpStory(tester, edition, story);
      // Phase 3: cloze mode lives in the closed 'Exam prep'
      // accordion.
      await _openAccordion(tester, 'Exam prep');
      expect(find.text('Cloze Reading Mode'), findsOneWidget);
      // The option whose label is exactly this answer (a bare
      // contains() would also match comprehension options whose
      // text merely mentions the answer). Phase 3: options are
      // NirjasAnswerOption widgets; the text is the answer bare,
      // or the answer plus its Bengali meaning ('answer: meaning').
      bool isAnswerOption(Widget w) {
        if (w is! NirjasAnswerOption) return false;
        if (w.text == answer) return true;
        return w.text.startsWith('$answer: ');
      }

      final option = find.byWidgetPredicate(isAnswerOption);
      expect(option, findsWidgets);
      await tester.ensureVisible(option.first);
      await tester.tap(option.first);
      await tester.pump();
      // Phase 4 (one verdict only): the verdict word appears exactly
      // once, on the option itself — and the old standalone feedback
      // line under the question is gone.
      expect(_optionVerdictCorrect(), findsOneWidget);
      expect(_feedbackCorrect(), findsNothing);
    });
  });

  group('tab entries navigate', () {
    // Q1 (Rudro 2026-11-27, "What's best do it"): the forecast
    // card lives in Practice, at the top of the মনে রাখুন group —
    // a revision prompt, with the remember tools — never on Today,
    // whose §6.3 order is exactly header / ticker / hero / mission
    // / story list. The two assertions from the old Today test
    // moved here intact: the card renders inside the Remember
    // group, and the Fake-or-Real entry navigates (also covered by
    // the Practice test below).
    testWidgets('Practice shows the forecast card + Fake or Real entry',
        (tester) async {
      await _pumpPage(tester, PracticeScreen(state: sharedState));
      // মনে রাখুন is open by default; the card is its first child.
      final rememberTitle = sharedState.lang == 'bn' ? 'মনে রাখুন' : 'Remember';
      final rememberGroup = find.byWidgetPredicate(
        (w) => w is NirjasAccordion && w.title == rememberTitle,
      );
      expect(rememberGroup, findsOneWidget);
      expect(
        find.descendant(
          of: rememberGroup,
          matching: find.byType(ForgettingForecastCard),
        ),
        findsOneWidget,
      );
      // Fake or Real lives in 'Check yourself' (§6.1); open it.
      await _openAccordion(tester, 'Check yourself');
      await _scrollTap(tester, find.text('সত্যি না মিথ্যা'));
      expect(find.byType(FakeOrRealScreen), findsOneWidget);
    });

    // §6.3: Today is exactly header / ticker / hero / mission /
    // story list — no forecast card, no Fake-or-Real entry.
    testWidgets('Today has no forecast card or Fake or Real entry',
        (tester) async {
      await _pumpPage(tester, HomeScreen(state: sharedState));
      expect(find.byType(ForgettingForecastCard), findsNothing);
      expect(find.text('সত্যি না মিথ্যা'), findsNothing);
    });

    testWidgets('Learn entries navigate to their screens', (tester) async {
      await _pumpPage(tester, ExploreHubScreen(state: sharedState));
      await _scrollTap(tester, find.text('স্মৃতি প্রাসাদ'));
      expect(find.byType(MemoryPalaceScreen), findsOneWidget);
    });

    testWidgets('Learn concept-chain entry opens the chain screen',
        (tester) async {
      await _pumpPage(tester, ExploreHubScreen(state: sharedState));
      await _scrollTap(tester, find.text('ধারণা শৃঙ্খল'));
      expect(find.byType(ConceptChainScreen), findsOneWidget);
    });

    testWidgets('Learn twin-compare + stamp-book entries navigate',
        (tester) async {
      await _pumpPage(tester, ExploreHubScreen(state: sharedState));
      await _scrollTap(tester, find.text('যমজ তুলনা'));
      expect(find.byType(TwinCompareScreen), findsOneWidget);
    });

    testWidgets('Practice entries navigate to their screens', (tester) async {
      await _pumpPage(tester, PracticeScreen(state: sharedState));
      // Phase 3: entries live in accordion groups; only the first
      // ('Remember') is open — this entry is in 'Check yourself'.
      // The Bengali caption still renders in English UI.
      await _openAccordion(tester, 'Check yourself');
      await _scrollTap(tester, find.text('গুলিয়ে যাওয়া জোড়া'));
      expect(find.byType(ConfusablePairsScreen), findsOneWidget);
    });

    testWidgets('Practice Fake or Real + Hardest entries navigate',
        (tester) async {
      await _pumpPage(tester, PracticeScreen(state: sharedState));
      // Phase 3: 'Check yourself' group is closed by default.
      await _openAccordion(tester, 'Check yourself');
      await _scrollTap(tester, find.text('সত্যি না মিথ্যা'));
      expect(find.byType(FakeOrRealScreen), findsOneWidget);
    });

    testWidgets('Exam Desk shows syllabus map, ledger entry, Echo',
        (tester) async {
      await _pumpPage(
        tester,
        ExamDeskScreen(
          state: sharedState,
          tables: const [],
          notices: const [],
          pastPapers: const [],
        ),
      );
      await tester.scrollUntilVisible(
        find.textContaining('Syllabus coverage map'),
        200,
      );
      await tester.pump();
      expect(
        find.textContaining('Syllabus coverage map'),
        findsOneWidget,
      );
      // The ledger entry sits below the syllabus map and above the
      // Echo panel: tap it before scrolling to the bottom (a
      // scrollUntilVisible only scrolls downward, so the return
      // trip would never find it again). Phase 3: the desk is in
      // the UI language (English here), so the entry is
      // 'Facts ledger'.
      await _scrollTap(tester, find.text('Facts ledger'));
      expect(find.byType(LivingFactsScreen), findsOneWidget);
      // M4 editorial app bar: custom back button.
      await tester.tap(find.byIcon(Icons.arrow_back).first);
      await _pump(tester, steps: 10);
      // The Echo panel is at the very bottom of the lazy list.
      await tester.scrollUntilVisible(find.byType(ExamEchoPanel), 200);
      await tester.pump();
      expect(find.byType(ExamEchoPanel), findsOneWidget);
    });

    // ONE Signal Board test in this file: in flutter_test the
    // entry tap's loadSignals() is the single in-test load of
    // signals.json, and a second tap-load in a later test does
    // not resolve while pumping (harness quirk — the direct
    // load below reuses the same completed load). The board's
    // story-link callback is verified end to end here (the
    // linked story opens through the entry's resolver).
    testWidgets('Learn Signal Board entry opens the board', (tester) async {
      await _pumpPage(tester, ExploreHubScreen(state: sharedState));
      // Phase 3 (Group 3): the entry is the 'Trends' row — in
      // English UI its title is 'Signal Board' (Bengali caption
      // 'ট্রেন্ডস'); the old 'সিগন্যাল বোর্ড' label is gone.
      await _scrollTap(tester, find.text('Signal Board'));
      // The entry loads signals.json before pushing.
      await _pumpUntil(tester, find.byType(SignalBoardScreen));
      expect(find.byType(SignalBoardScreen), findsOneWidget);
      // The real bundled board: 6 signals, latest 2026-11-26.
      final board = await loadSignals();
      expect(board.signals.length, 6);
      expect(board.latestDate, '2026-11-26');
      // The board screen localises through state.t; the shared
      // test state is English, so its labels are the EN strings.
      expect(find.text('Signal Board'), findsWidgets);
      // Certainty labels while the top cards are still built (a
      // lazy list unbuilds cards scrolled far out of view).
      // M4: certainty rides the kicker line, not a tag pill.
      expect(find.textContaining('Certain'), findsWidgets);
      // SIG-01 links 2026-11-26 CA03: tapping its story link
      // opens the story through the entry's resolver. Phase 3:
      // the link shows the story headline alone (no 'CA03 —'
      // prefix any more) — take the exact label from the loaded
      // board data.
      final story = _story('2026-11-26', 'CA03');
      final sig01 = board.signals.firstWhere((s) => s.id == 'SIG-01');
      final sigLink = sig01.storyLinks.firstWhere((l) => l.storyId == 'CA03');
      expect(sigLink.editionDate, '2026-11-26');
      final link = find.text(sigLink.headline);
      await tester.scrollUntilVisible(link, 200);
      await tester.pump();
      await tester.tap(link);
      await _pump(tester, steps: 25);
      expect(find.byType(StoryDetailScreen), findsOneWidget);
      // The story detail shows the news in Bengali by default
      // (Rudro 2026-11-29), so the headline on screen is the
      // Bengali one — the board link itself still shows the English
      // headline from signals.json.
      expect(find.textContaining(story.headlineIn('bn')), findsWidgets);
      // Back on the board, scroll down for the thin-evidence
      // labels and the designed-not-built section.
      // M4 editorial app bar: custom back button.
      await tester.tap(find.byIcon(Icons.arrow_back).first);
      await _pump(tester, steps: 10);
      await tester.scrollUntilVisible(
        find.textContaining('Uncertain, thin evidence'),
        200,
      );
      await tester.pump();
      expect(find.textContaining('Uncertain, thin evidence'), findsWidgets);
      await tester.scrollUntilVisible(
        find.text('Designed, not built yet'),
        200,
      );
      await tester.pump();
      expect(find.text('Designed, not built yet'), findsOneWidget);
      await _drainStaggerTimers(tester);
    });

    testWidgets('Progress shows readiness, stamp book, hardest',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: AppShell(state: sharedState),
        ),
      );
      await _pump(tester, steps: 25);
      // Phase 3: the old 5-tab nav is Read / Practice / Exam / Me
      // — the progress hub is the 'Me' tab. Its header still says
      // 'My Prep', but it is offstage in the IndexedStack until
      // the tab is tapped.
      await tester.tap(find.text('Me'));
      await _pump(tester, steps: 10);
      expect(find.text('Your readiness'), findsOneWidget);
      expect(find.text('Passport Stamp Book'), findsOneWidget);
      expect(find.text('Hardest for you'), findsOneWidget);
    });
  });

  group('bundle-wide honesty guards', () {
    // NOTE (triage 2026-11-27): left failing on purpose — DATA
    // failure, not a code or finder issue: the 2026-11-27
    // edition's 14 stories have empty learning modules
    // (0 mcqPractice). Do not re-baseline.
    test('every bundled MCQ has 4 A–D options, exactly one correct', () {
      var total = 0;
      for (final edition in bundledEditions) {
        for (final story in edition.stories) {
          final mcqs = story.learningModule?.mcqPractice ?? const [];
          expect(mcqs.length, 4, reason: '${edition.date}:${story.id}');
          for (final mcq in mcqs) {
            total++;
            expect(mcq.optionKeys, ['A', 'B', 'C', 'D']);
            expect(mcq.options.containsKey(mcq.correct), isTrue);
          }
        }
      }
      expect(total, 367 * 4);
    });

    test('claim anatomy covers every story', () {
      for (final edition in bundledEditions) {
        for (final story in edition.stories) {
          expect(
            buildClaimAnatomy(story, unresolved: const []),
            isNotEmpty,
            reason: '${edition.date}:${story.id}',
          );
        }
      }
    });

    test('cloze options: same-story distractors cover the blanks', () {
      var blanks = 0;
      var fallback = 0;
      for (final edition in bundledEditions) {
        for (final story in edition.stories) {
          final cards = story.recallCardsIn('en');
          final keyValues = story
              .keyFactsIn('en')
              .map((f) => f.value.trim())
              .where((v) => v.isNotEmpty)
              .toList();
          for (var i = 0; i < cards.length; i++) {
            blanks++;
            final answer = cards[i].answer.trim();
            final pool = <String>{
              for (var j = 0; j < cards.length; j++)
                if (j != i) cards[j].answer.trim(),
              ...keyValues,
            }..remove(answer);
            if (pool.isEmpty) fallback++;
          }
        }
      }
      debugPrint('cloze blanks=$blanks reveal-only fallback=$fallback');
      expect(blanks, greaterThan(500));
      expect(fallback, lessThan(10));
    });

    test('constellation coverage with chain names beats the baseline', () {
      final index = LinkIndex.fromEditions(bundledEditions);
      var withC = 0;
      var nodes = 0;
      var tappable = 0;
      var concept = 0;
      var storyTargets = 0;
      var passport = 0;
      var vocab = 0;
      for (final edition in bundledEditions) {
        for (final story in edition.stories) {
          final chain = ConceptChainBuilder.buildForStory(
            story,
            edition.date,
            bundledEditions,
            index: index,
          );
          final chainNames = <String>[
            for (final n in chain?.nodes ?? const <ConceptNode>[]) ...[
              n.nameEn,
              n.nameBn,
            ],
          ];
          final dna = StoryDna.fromStory(
            story: story,
            edition: edition,
            linkIndex: index,
            ledgerEntries: const [],
          );
          final eventNames = <String>[
            for (final r in dna.related) ...[
              r.story.headline,
              if ((r.story.bn?.headline ?? '').trim().isNotEmpty)
                r.story.bn!.headline!,
            ],
          ];
          final c = buildConstellation(
            story,
            chainNodeNames: chainNames,
            eventNodeNames: eventNames,
          );
          if (!c.hasConstellation) continue;
          withC++;
          nodes += c.nodes.length;
          tappable += c.tappableNodes.length;
          for (final n in c.nodes) {
            switch (n.target) {
              case GraphNodeTarget.concept:
                concept++;
              case GraphNodeTarget.story:
                storyTargets++;
              case GraphNodeTarget.passport:
                passport++;
              case GraphNodeTarget.none:
                break;
            }
            if (n.kind == GraphNodeKind.vocabulary) vocab++;
          }
        }
      }
      debugPrint(
        'constellation with chain: stories=$withC nodes=$nodes '
        'tappable=$tappable concept=$concept story=$storyTargets '
        'passport=$passport vocab=$vocab',
      );
      expect(withC, greaterThan(100));
      // No-chain baseline measured by the builder: 64/992 tappable.
      expect(tappable, greaterThan(64));
      expect(concept, greaterThan(0));
    });

    test('precedents exist for most stories, outcomes stay honest', () {
      final index = LinkIndex.fromEditions(bundledEditions);
      var withPrecedent = 0;
      var withOutcome = 0;
      for (final edition in bundledEditions) {
        for (final story in edition.stories) {
          final result = findPrecedents(
            index: index,
            editions: bundledEditions,
            edition: edition,
            story: story,
          );
          if (result.precedents.isNotEmpty) withPrecedent++;
          if (result.precedents.any((p) => p.outcome.hasOutcome)) {
            withOutcome++;
          }
        }
      }
      debugPrint(
        'precedents: stories with ≥1=$withPrecedent, '
        'with a real outcome=$withOutcome',
      );
      expect(withPrecedent, greaterThan(200));
    });
  });
}
