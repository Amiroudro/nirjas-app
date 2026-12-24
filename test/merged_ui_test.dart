/// Widget tests for the merged 22-screen UI (2026-11-26).
/// Each new screen renders from the real bundled editions; sample-only
/// screens carry the "নমুনা" badge. No test touches the network.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/all_news_screen.dart';
import 'package:nirjas/screens/bcs_challenge_screen.dart';
import 'package:nirjas/screens/event_timeline_screen.dart';
import 'package:nirjas/screens/explanation_screen.dart';
import 'package:nirjas/screens/knowledge_data_screen.dart';
import 'package:nirjas/screens/newspaper_opinion_screen.dart';
import 'package:nirjas/screens/onboarding_screen.dart';
import 'package:nirjas/screens/practice_screen.dart';
import 'package:nirjas/screens/research_sources_screen.dart';
import 'package:nirjas/screens/revision_deck_screen.dart';
import 'package:nirjas/screens/splash_screen.dart';
import 'package:nirjas/screens/story_detail_screen.dart';
import 'package:nirjas/screens/topics_world_screen.dart';
import 'package:nirjas/screens/vocabulary_lab_screen.dart';
import 'package:nirjas/screens/written_practice_screen.dart';
import 'package:nirjas/services/ui_config_service.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/story_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

late AppState sharedState;

/// Scaffold ancestor: tab screens sit inside the AppShell Scaffold
/// in the app, and widgets such as the forecast card's InkWell rows
/// need a Material ancestor (merge_wiring_test's _pumpPage does the
/// same). Without it the Practice hub throws "No Material widget
/// found" once the card is mounted in the মনে রাখুন group.
Widget _host(Widget child) => MaterialApp(
      theme: buildLightTheme(),
      home: Scaffold(body: child),
    );

Future<void> _pump(WidgetTester tester, {int steps = 20}) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    sharedState = AppState();
    await sharedState.init();
    // These tests assert Bengali screen strings; the app default is
    // now English (Rudro 2026-11-26), so pin this file to Bengali.
    await sharedState.setLang('bn');
    final result = await loadEditions();
    await sharedState.setEditions(
      result.editions,
      result.correctConsecutive,
      result.correctRule,
    );
  });

  testWidgets('splash renders the typographic cover (guide §9.1)',
      (tester) async {
    await tester.pumpWidget(_host(SplashScreen(state: sharedState)));
    await _pump(tester);
    // Phase 3 (§9.1): the splash is the typographic cover — the
    // wordmark নির্যাস as a black sticker on a sand block
    // (NirjasWordmarkCover) — not the old brand-artwork poster.
    // No image asset at all, and no 'সারাংশ' copy.
    expect(find.text('নির্যাস'), findsOneWidget);
    expect(find.text('NIRJAS'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName ==
                'assets/brand/nirjas-splash-wide.jpg',
      ),
      findsNothing,
    );
    expect(find.byType(Image), findsNothing);
    expect(find.text('সারাংশ'), findsNothing);
    expect(find.text('জানুন • শিখুন • এগিয়ে যান'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('onboarding renders once, then goal pick stores the goal',
      (tester) async {
    var next = false;
    await tester.pumpWidget(_host(
      OnboardingScreen(state: sharedState, onNext: () => next = true),
    ));
    await _pump(tester);
    // Phase 3 (§9.1): step 1 is the typographic cover + one
    // sentence + the language blocks — the old 'স্বাগতম নির্যাসে'
    // welcome line is hidden, and the button is 'এগিয়ে যান'
    // (no arrow).
    expect(
        find.text('প্রতিদিনের খবর থেকে পরীক্ষার প্রস্তুতি।'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('বাংলা'), findsOneWidget);
    await tester.tap(find.text('এগিয়ে যান'));
    expect(next, isTrue);

    await tester.pumpWidget(_host(
      GoalPickScreen(state: sharedState, onDone: () {}),
    ));
    await _pump(tester);
    expect(find.text('আপনার লক্ষ্য কী?'), findsOneWidget);
    expect(find.text('BCS প্রস্তুতি'), findsOneWidget);
    expect(find.text('ব্যাংক প্রস্তুতি'), findsOneWidget);
    expect(find.text('সাম্প্রতিক বিষয়'), findsOneWidget);
    await tester.tap(find.text('ব্যাংক প্রস্তুতি'));
    await tester.pump();
    // Bank has a track step after the goal step: 'এগিয়ে যান'
    // advances to it, 'শুরু করুন' finishes and stores the goal.
    await tester.tap(find.text('এগিয়ে যান'));
    await _pump(tester);
    expect(find.text('শুরু করুন'), findsOneWidget);
    await tester.tap(find.text('শুরু করুন'));
    await _pump(tester);
    expect(sharedState.userGoal, 'bank');
    expect(sharedState.onboardingDone, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('all news renders filter pills and real stories', (tester) async {
    await tester.pumpWidget(_host(AllNewsScreen(state: sharedState)));
    await _pump(tester);
    // The 'All' filter pill is t('all'): 'সবগুলো' in Bengali
    // (the old 'সকল' label is gone).
    expect(find.text('সবগুলো'), findsOneWidget);
    expect(find.text('বাংলাদেশ'), findsWidgets);
    expect(find.text('বিশ্ব'), findsWidgets);
    // Real story rows render (StoryCard), newest edition first.
    expect(find.byType(StoryCard), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('compact story page shows the real one-liner, no tiers',
      (tester) async {
    final edition = sharedState.selectedEdition!;
    final story = edition.stories.first;
    await tester.pumpWidget(_host(
      StoryDetailScreen(
          edition: edition,
          story: story,
          state: sharedState,
          initialDepth: ReadingDepth.twoMin),
    ));
    await _pump(tester);
    // Length tiers removed 2026-12-23 (compact story-first layout).
    expect(find.text('৩০ সেকেন্ড'), findsNothing);
    expect(find.text('২ মিনিট'), findsNothing);
    expect(find.text('বিস্তারিত'), findsNothing);
    final one = story.oneLinerIn('bn');
    if (one != null) expect(find.text(one), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('vocabulary lab renders word of the day', (tester) async {
    await tester.pumpWidget(_host(VocabularyLabScreen(state: sharedState)));
    await _pump(tester);
    expect(find.text('আজকের শব্দ'), findsOneWidget);
    expect(find.text('BCS'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('challenge opens the runner with counter and timer',
      (tester) async {
    await tester.pumpWidget(_host(BcsChallengeScreen(state: sharedState)));
    await _pump(tester);
    expect(find.text('BCS ও ব্যাংক চ্যালেঞ্জ'), findsOneWidget);
    await tester.tap(find.text(sharedState.t('startQuiz')));
    await _pump(tester);
    expect(find.textContaining('প্রশ্ন ১/২৫'), findsOneWidget);
    expect(find.textContaining('০০:'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('explanation shows the real correct answer', (tester) async {
    final edition = sharedState.selectedEdition!;
    final mcq = edition.mcqs.first;
    await tester.pumpWidget(_host(
      ExplanationScreen(edition: edition, mcq: mcq, state: sharedState),
    ));
    await _pump(tester);
    expect(find.text('সঠিক উত্তর'), findsOneWidget);
    expect(find.textContaining(mcq.correct), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('written practice shows word count 0 / 300', (tester) async {
    final edition = sharedState.selectedEdition!;
    final story = edition.stories.first;
    await tester.pumpWidget(_host(
      WrittenPracticeScreen(edition: edition, story: story, state: sharedState),
    ));
    await _pump(tester);
    expect(find.text('লিখিত অনুশীলন'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await _pump(tester);
    expect(find.textContaining('০ / ৩০০'), findsOneWidget);
    expect(find.text('সংরক্ষণ করুন'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('revision deck shows the due changed fact, not empty state',
      (tester) async {
    // P2.1: the superseded garment-wage fact is due on a fresh
    // install and must be answerable here; the old empty state
    // contradicted the Due 1 header/forecast.
    await tester.pumpWidget(_host(RevisionDeckScreen(state: sharedState)));
    await _pump(tester);
    expect(find.text('পুনরালোচনা'), findsWidgets);
    expect(find.textContaining('১২,৫০০'), findsOneWidget);
    expect(find.textContaining('১৭,০০০'), findsOneWidget);
    expect(find.textContaining('পুনরালোচনার জন্য কোনো শব্দ নেই'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('research sources aggregates real publications', (tester) async {
    await tester.pumpWidget(_host(ResearchSourcesScreen(state: sharedState)));
    await _pump(tester);
    expect(find.text('বিশ্বস্ত উৎসসমূহ'), findsOneWidget);
    expect(find.textContaining('বার উদ্ধৃত'), findsWidgets);
    expect(find.text('নমুনা'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('knowledge map and data stats render with sample labels',
      (tester) async {
    // Use the 26 Nov edition's first story (CA01): it carries a
    // real sourced knowledge map (7 nodes in
    // assets/editions/data-2026-11-26.json) and no chart series,
    // so the map shows no sample badge while the stats board still
    // shows its sample series. The newest edition (27 Nov) no
    // longer works for the map half — its first story has neither
    // a knowledge map nor a learning module, so the sample badge
    // correctly appears there.
    final edition =
        sharedState.editions.firstWhere((e) => e.date == '2026-11-26');
    final story = edition.stories.firstWhere((s) => s.id == 'CA01');
    await tester.pumpWidget(_host(
      KnowledgeMapScreen(edition: edition, story: story, state: sharedState),
    ));
    await _pump(tester);
    expect(find.text('জ্ঞান মানচিত্র'), findsOneWidget);
    // Renovation 2026-11-26: this story has a real sourced
    // knowledge map, so the sample badge is gone here.
    expect(find.text('নমুনা'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(_host(
      DataStatsScreen(edition: edition, story: story, state: sharedState),
    ));
    await _pump(tester);
    expect(find.text('তথ্য ও পরিসংখ্যান'), findsOneWidget);
    // This story has no verified chart series, so the board sample
    // series (and its sample label) still show.
    expect(find.text('নমুনা'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('timeline, opinion, topics and world render', (tester) async {
    // Phase 3 (Group 6): the timeline is rebuilt on the guide §7
    // components — same AppBar title, plus the What-changed chip
    // (§9.11, in the AppBar) and the Timeline gloss caption (§6.2).
    // Use a story with a multi-step timeline so the chip renders.
    Edition? timelineEdition;
    Story? timelineStory;
    for (final e in sharedState.editions) {
      for (final s in e.stories) {
        if (s.timeline.length >= 2) {
          timelineEdition = e;
          timelineStory = s;
          break;
        }
      }
      if (timelineStory != null) break;
    }
    expect(timelineStory, isNotNull);
    await tester.pumpWidget(_host(
      EventTimelineScreen(
        edition: timelineEdition!,
        story: timelineStory!,
        state: sharedState,
      ),
    ));
    await _pump(tester);
    expect(find.text('ঘটনার সময়রেখা'), findsOneWidget);
    expect(find.text('Timeline'), findsOneWidget);
    expect(find.text('কী বদলেছে?'), findsOneWidget);
    // The related section ('একই বিষয়ের আগের খবর') is NOT asserted
    // here: it sits below the event list in a lazily-built ListView,
    // so it is not in the tree until the list is scrolled to it.
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(_host(NewspaperOpinionScreen(state: sharedState)));
    await _pump(tester);
    expect(find.text('সংবাদপত্রের মতামত'), findsOneWidget);
    expect(find.text('কী মিলে? কী ভিন্ন?'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(_host(BangladeshTopicsScreen(state: sharedState)));
    await _pump(tester);
    expect(find.text('বাংলাদেশের বিষয়'), findsWidgets);
    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await _pump(tester);
    expect(find.textContaining('সর্বশেষ আপডেট'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(_host(WorldExplorerScreen(state: sharedState)));
    await _pump(tester);
    expect(find.text('বিশ্ব অন্বেষণ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('practice hub lists all practice entries', (tester) async {
    await tester.pumpWidget(_host(PracticeScreen(state: sharedState)));
    await _pump(tester);
    expect(find.text('অনুশীলন'), findsOneWidget);
    // Group 1 (মনে রাখুন) is open by default: Revision and Word
    // Garden are visible without tapping. Group 2 (যাচাই করুন) is
    // closed: the BCS challenge entry appears only after opening it.
    // The old 'শব্দভান্ডার' row is the Word Garden entry now (§6).
    expect(find.text('পুনরালোচনা'), findsOneWidget);
    expect(find.text('শব্দের বাগান'), findsOneWidget);
    // Group 2's header sits below the fold in the 800×600 test
    // viewport — drag the list up before tapping, or the tap lands
    // outside the viewport and misses. scrollUntilVisible does NOT
    // work here: this ListView builds all children eagerly, so its
    // finder is never empty and no drag ever happens (the trailing
    // ensureVisible animation never gets pumped either). A direct
    // drag — the pattern the written-practice test in this file
    // already uses — moves the header into view (y 770 → 471).
    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await _pump(tester, steps: 5);
    await tester.tap(find.text('যাচাই করুন'));
    await _pump(tester);
    expect(find.text('BCS ও ব্যাংক চ্যালেঞ্জ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bundled ui-config parses and resolves the featured story',
      (tester) async {
    final raw = await rootBundle.loadString('assets/ui-config.json');
    final cfg = UiConfig.parse(raw);
    expect(cfg, isNotNull);
    expect(cfg!.featuredStoryId, 'CA02');
    expect(cfg.featuredEditionDate, '2026-11-26');
    expect(cfg.vocabHeadword, 'undeterred');
    sharedState.setUiConfig(cfg);
    final featured = sharedState.featuredStory;
    expect(featured, isNotNull);
    expect(featured!.story.id, 'CA02');
    final word = sharedState.featuredWord;
    expect(word, isNotNull);
    expect(word!.word.headword, 'undeterred');
    // A missing story falls back to null (caller uses first story).
    sharedState.setUiConfig(UiConfig.parse(
      '{"schema_version":1,"featured_story":{"edition_date":"2026-11-26","story_id":"CA99"}}',
    )!);
    expect(sharedState.featuredStory, isNull);
    sharedState.setUiConfig(UiConfig.defaults());
  });
}
