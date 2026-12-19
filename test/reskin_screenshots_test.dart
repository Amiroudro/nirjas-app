/// Neobrutalist reskin screenshot harness (verification only, 2026-11-28).
///
/// Renders EVERY screen light + dark (+ 200% text light for the overflow
/// check) and writes PNGs to
/// ~/workspace/goals/sarangsho-plus-engine-and-reader/files/neobrutalist-reskin/
/// via a RepaintBoundary capture — no golden comparison, no app code.
/// Run: flutter test test/reskin_screenshots_test.dart
/// Prints a per-screen exception report at the end; a non-empty
/// exception list means that screen threw (overflow or other) at that
/// theme/scale.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/signals.dart';
import 'package:nirjas/main.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/all_news_screen.dart';
import 'package:nirjas/screens/bcs_challenge_screen.dart';
import 'package:nirjas/screens/concept_chain_screen.dart';
import 'package:nirjas/screens/confusable_pairs_screen.dart';
import 'package:nirjas/screens/current_affairs_screen.dart';
import 'package:nirjas/screens/editorial_screen.dart';
import 'package:nirjas/screens/english_screen.dart';
import 'package:nirjas/screens/event_timeline_screen.dart';
import 'package:nirjas/screens/exam_desk_screen.dart';
import 'package:nirjas/screens/explanation_screen.dart';
import 'package:nirjas/screens/fake_or_real_screen.dart';
import 'package:nirjas/screens/flashcard_screen.dart';
import 'package:nirjas/screens/hardest_week_screen.dart';
import 'package:nirjas/screens/home_screen.dart';
import 'package:nirjas/screens/knowledge_data_screen.dart';
import 'package:nirjas/screens/library_screen.dart';
import 'package:nirjas/screens/memory_palace_screen.dart';
import 'package:nirjas/screens/newspaper_opinion_screen.dart';
import 'package:nirjas/screens/onboarding_screen.dart';
import 'package:nirjas/screens/practice_screen.dart';
import 'package:nirjas/screens/profile_screen.dart';
import 'package:nirjas/screens/quiz_screen.dart';
import 'package:nirjas/screens/research_sources_screen.dart';
import 'package:nirjas/screens/revision_deck_screen.dart';
import 'package:nirjas/screens/search_screen.dart';
import 'package:nirjas/screens/signal_board_screen.dart';
import 'package:nirjas/screens/splash_screen.dart';
import 'package:nirjas/screens/story_detail_screen.dart';
import 'package:nirjas/screens/topics_world_screen.dart';
import 'package:nirjas/screens/vocabulary_lab_screen.dart';
import 'package:nirjas/screens/word_detail_screen.dart';
import 'package:nirjas/screens/written_practice_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _outDir =
    '/home/hatch/workspace/nirjas-dark-screens-2026-12-15';

late AppState sharedState;
late Edition firstEdition;
late Story firstStory;
late Mcq firstMcq;
late VocabWord firstWord;
late SignalBoard board;
final List<String> exceptions = [];

Future<void> _loadFonts() async {
  for (final (family, asset) in [
    ('AnekBangla', 'assets/fonts/AnekBangla-SemiBold.ttf'),
    ('Gelasio', 'assets/fonts/Gelasio[wght].ttf'),
    ('AnekBangla', 'assets/fonts/AnekBangla-ExtraBold.ttf'),
    // Hind Siliguri REMOVED 2026-11-28 — body is Noto Sans Bengali now.
    ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Regular.ttf'),
    ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Bold.ttf'),
    ('NotoSerifBengali', 'assets/fonts/NotoSerifBengali-Variable.ttf'),
    ('NotoSerifBengali', 'assets/fonts/NotoSerifBengali-Bold.ttf'),
    ('Lipishree', 'assets/fonts/Lipishree-Regular.ttf'),
    ('Kalpana', 'assets/fonts/Kalpana-Regular.ttf'),
    ('Atma', 'assets/fonts/Atma-Regular.ttf'),
    ('Atma', 'assets/fonts/Atma-Bold.ttf'),
  ]) {
    final data = await rootBundle.load(asset);
    final loader = FontLoader(family)..addFont(Future.value(data));
    await loader.load();
  }
  final home = Platform.environment['HOME'];
  final iconsFile = File(
    home == null
        ? '../../../tools/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
        : '$home/tools/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (iconsFile.existsSync()) {
    final bytes = await iconsFile.readAsBytes();
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
}

Future<void> _pump(WidgetTester tester, {int steps = 40}) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    sharedState = AppState();
    await sharedState.init();
    await _loadFonts();
    final result = await loadEditions();
    await sharedState.setEditions(
      result.editions,
      result.correctConsecutive,
      result.correctRule,
      bundledDates: result.bundledDates,
    );
    firstEdition = result.editions.first;
    firstStory = firstEdition.stories.first;
    firstMcq = firstEdition.mcqs.first;
    firstWord = firstEdition.words.first;
    final raw = await rootBundle.loadString('assets/signals.json');
    board = SignalBoard.parse(raw);
    Directory(_outDir).createSync(recursive: true);
  });

  tearDownAll(() {
    // ignore: avoid_print
    print('RESKIN-SCREENSHOT-EXCEPTIONS (${exceptions.length}):');
    for (final e in exceptions) {
      // ignore: avoid_print
      print('  $e');
    }
  });

  Future<void> shot(
    WidgetTester tester,
    String slug,
    Widget screen, {
    bool dark = false,
    double textScale = 1.0,
  }) async {
    final label = textScale == 2.0
        ? '$slug-200pct'
        : '$slug-${dark ? 'dark' : 'light'}';
    final key = GlobalKey();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: MaterialApp(
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          debugShowCheckedModeBanner: false,
          // Material wrapper: tab screens (e.g. PracticeScreen) return
          // a bare Column and rely on the AppShell Scaffold for their
          // Material ancestor; standalone pumping must supply it, or
          // every InkWell inside throws "No Material widget found".
          // The wrapper is transparent — it adds no chrome.
          home: RepaintBoundary(
            key: key,
            child: Material(color: Colors.transparent, child: screen),
          ),
        ),
      ),
    );
    await _pump(tester);
    await _pump(tester, steps: 5);
    final ex = tester.takeException();
    if (ex != null) exceptions.add('$label :: $ex');
    // Image capture/encoding needs real async: without runAsync the
    // fake-async test zone never lets toImage/toByteData complete.
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        '$_outDir/$label.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    });
  }

  // (slug, screen builder) — every screen in lib/screens/.
  late final List<(String, Widget Function())> screens = [
    ('shell', () => AppShell(state: sharedState)),
    ('home', () => HomeScreen(state: sharedState)),
    ('all-news', () => AllNewsScreen(state: sharedState)),
    ('search', () => SearchScreen(state: sharedState)),
    ('topics-bangladesh', () => BangladeshTopicsScreen(state: sharedState)),
    ('topics-world', () => WorldExplorerScreen(state: sharedState)),
    (
      'story-detail',
      () => StoryDetailScreen(
        edition: firstEdition,
        story: firstStory,
        state: sharedState,
      ),
    ),
    (
      'summary-levels',
      () => StoryDetailScreen(
        edition: firstEdition,
        story: firstStory,
        state: sharedState,
        initialDepth: ReadingDepth.twoMin,
      ),
    ),
    (
      'explanation',
      () => ExplanationScreen(
        edition: firstEdition,
        mcq: firstMcq,
        state: sharedState,
      ),
    ),
    ('english', () => EnglishScreen(state: sharedState)),
    (
      'edition-words',
      () => EditionWordsScreen(edition: firstEdition, state: sharedState),
    ),
    ('quiz', () => QuizScreen(state: sharedState)),
    ('flashcards', () => FlashcardScreen(state: sharedState)),
    ('practice', () => PracticeScreen(state: sharedState)),
    ('vocabulary-lab', () => VocabularyLabScreen(state: sharedState)),
    ('revision-deck', () => RevisionDeckScreen(state: sharedState)),
    ('confusable-pairs', () => ConfusablePairsScreen(state: sharedState)),
    (
      'twin-compare',
      () => TwinCompareScreen(
        state: sharedState,
        entityA: 'IMF',
        entityB: 'World Bank',
      ),
    ),
    ('memory-palace', () => MemoryPalaceScreen(state: sharedState)),
    (
      'concept-chain',
      () => ConceptChainScreen(
        edition: firstEdition,
        story: firstStory,
        state: sharedState,
      ),
    ),
    (
      'event-timeline',
      () => EventTimelineScreen(
        edition: firstEdition,
        story: firstStory,
        state: sharedState,
      ),
    ),
    ('timeline-hub', () => TimelineHubScreen(state: sharedState)),
    (
      'knowledge-map',
      () => KnowledgeMapScreen(
        edition: firstEdition,
        story: firstStory,
        state: sharedState,
      ),
    ),
    (
      'data-stats',
      () => DataStatsScreen(
        edition: firstEdition,
        story: firstStory,
        state: sharedState,
      ),
    ),
    ('current-affairs', () => CurrentAffairsScreen(state: sharedState)),
    ('editorial', () => EditorialScreen(state: sharedState)),
    ('newspaper-opinion', () => NewspaperOpinionScreen(state: sharedState)),
    ('exam-desk', () => ExamDeskScreen(state: sharedState)),
    ('living-facts', () => LivingFactsScreen(state: sharedState)),
    ('bcs-challenge', () => BcsChallengeScreen(state: sharedState)),
    (
      'fake-or-real',
      () => FakeOrRealScreen(
        state: sharedState,
        dateOverride: DateTime(2026, 1, 7),
      ),
    ),
    ('hardest-week', () => HardestWeekScreen(state: sharedState)),
    (
      'signal-board',
      () => SignalBoardScreen(
        state: sharedState,
        signals: board.signals,
        latestDate: board.latestDate,
        onOpenStory: (a, b) {},
      ),
    ),
    ('library', () => LibraryScreen(state: sharedState)),
    ('profile', () => ProfileScreen(state: sharedState)),
    ('onboarding', () => OnboardingScreen(state: sharedState, onNext: () {})),
    ('goal-pick', () => GoalPickScreen(state: sharedState, onDone: () {})),
    ('splash', () => SplashScreen(state: sharedState)),
    (
      'word-detail',
      () => WordDetailScreen(
        edition: firstEdition,
        word: firstWord,
        state: sharedState,
      ),
    ),
    (
      'written-practice',
      () => WrittenPracticeScreen(
        edition: firstEdition,
        story: firstStory,
        state: sharedState,
      ),
    ),
    ('research-sources', () => ResearchSourcesScreen(state: sharedState)),
    ('context-recall', () => ContextRecallScreen(state: sharedState)),
  ];

  group('reskin screenshots', () {
    for (final (slug, build) in screens) {
      testWidgets('$slug light', (t) async => shot(t, slug, build()));
      testWidgets('$slug dark', (t) async => shot(t, slug, build(), dark: true));
      testWidgets(
        '$slug 200pct',
        (t) async => shot(t, slug, build(), textScale: 2.0),
      );
    }
  });
}
