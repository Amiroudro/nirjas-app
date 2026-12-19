/// Phase 4 Area E screenshot shots (Nirjas UI Renovation Guide §15
/// Phase 4, §11.3, §14.11): the gaps Phase 3 §2 / §7 left open.
///
/// 1. G3 XL: Read lists + search (All News, Search, Topics) at 200%
///    text scale (Extra large font), light + dark.
/// 2. The tabs Phase 3 did not screenshot, light + dark at 100%:
///    BangladeshTopics, WorldExplorer, Knowledge Map, Data Stats,
///    English word lists, Library tabs, date-grouped accordion.
/// 3. 360 dp narrow + large phones (480 dp): Today, Story detail,
///    Practice hub, Quiz, Exam desk, Me — at both widths, light +
///    dark, in BOTH languages (Bangla UI + English UI).
///
/// Every shot asserts no overflow exception (tester.takeException
/// isNull) and no widget wider than the viewport outside a
/// horizontal scrollable (chip rows / tab pages are horizontal by
/// design and are exempted). No production code is touched by this
/// file; it only renders.
///
/// Run (from the app dir):
///   flutter test test/phase4_shots_test.dart --update-goldens
/// then copy the PNGs to
/// ~/workspace/goals/sarangsho-plus-engine-and-reader/files/phase4-shots/
/// and READ them before reporting.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/strings.dart';
import 'package:nirjas/main.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/all_news_screen.dart';
import 'package:nirjas/screens/english_screen.dart';
import 'package:nirjas/screens/exam_desk_screen.dart';
import 'package:nirjas/screens/knowledge_data_screen.dart';
import 'package:nirjas/screens/library_screen.dart';
import 'package:nirjas/screens/practice_screen.dart';
import 'package:nirjas/screens/profile_screen.dart';
import 'package:nirjas/screens/quiz_screen.dart';
import 'package:nirjas/screens/search_screen.dart';
import 'package:nirjas/screens/story_detail_screen.dart';
import 'package:nirjas/screens/topics_world_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/nirjas_components.dart';
import 'package:shared_preferences/shared_preferences.dart';

late AppState sharedState;
late List<Edition> bundledEditions;
late List<SyllabusWeights> examTables;
late List<ExamNotice> examNotices;
late List<PastPaperQuestion> examPapers;

Future<void> _loadFonts() async {
  for (final (family, asset) in [
    // Hind Siliguri REMOVED 2026-11-28 (Rudro dislikes it) — body is Noto Sans Bengali now; picker fonts load below.
    ('NotoSerifBengali', 'assets/fonts/NotoSerifBengali-Variable.ttf'),
    ('NotoSerifBengali', 'assets/fonts/NotoSerifBengali-Bold.ttf'),
    ('Lipishree', 'assets/fonts/Lipishree-Regular.ttf'),
    ('Kalpana', 'assets/fonts/Kalpana-Regular.ttf'),
    ('Atma', 'assets/fonts/Atma-Regular.ttf'),
    ('Atma', 'assets/fonts/Atma-Bold.ttf'),
    ('AnekBangla', 'assets/fonts/AnekBangla-SemiBold.ttf'),
    ('Gelasio', 'assets/fonts/Gelasio[wght].ttf'),
    ('AnekBangla', 'assets/fonts/AnekBangla-ExtraBold.ttf'),
    ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Regular.ttf'),
    ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Bold.ttf'),
  ]) {
    final data = await rootBundle.load(asset);
    final loader = FontLoader(family)..addFont(Future.value(data));
    await loader.load();
  }
  // Material Icons, so icons render instead of tofu squares (same
  // guarded load as the phase3 shot files).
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

Future<void> _loadExamData() async {
  final weightsRaw =
      await rootBundle.loadString('assets/syllabus-weights.json');
  final weightsDecoded = jsonDecode(weightsRaw) as Map<String, dynamic>;
  examTables = (weightsDecoded['tables'] as List? ?? const [])
      .whereType<Map<String, dynamic>>()
      .map(SyllabusWeights.fromJson)
      .toList();
  final noticesRaw = await rootBundle.loadString('assets/exam-notices.json');
  final noticesDecoded = jsonDecode(noticesRaw) as Map<String, dynamic>;
  examNotices = (noticesDecoded['notices'] as List? ?? const [])
      .whereType<Map<String, dynamic>>()
      .map(ExamNotice.fromJson)
      .toList();
  final papersRaw =
      await rootBundle.loadString('assets/past-paper-bank.json');
  final papersDecoded = jsonDecode(papersRaw) as Map<String, dynamic>;
  examPapers = (papersDecoded['questions'] as List? ?? const [])
      .whereType<Map<String, dynamic>>()
      .map(PastPaperQuestion.fromJson)
      .where((q) => (q.sourceUrl ?? '').isNotEmpty)
      .toList();
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    sharedState = AppState();
    await sharedState.init();
    await sharedState.loadSyllabusWeights();
    await sharedState.loadFactLedger();
    await sharedState.setLang('bn');
    await _loadFonts();
    await _loadExamData();
    final result = await loadEditions();
    bundledEditions = result.editions;
    await sharedState.setEditions(
      result.editions,
      result.correctConsecutive,
      result.correctRule,
    );
  });

  Future<void> pump(WidgetTester tester, {int steps = 40}) async {
    for (var i = 0; i < steps; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// No widget may stick out past the viewport horizontally, unless
  /// it lives inside a horizontal scrollable (category chip rows,
  /// TabBarView pages — horizontal by design; the off-screen tab
  /// pages sit at x = viewport width and are exempted the same way)
  /// or inside a clipping ancestor (the Today ticker's marquee Row
  /// is wider than the band by design, §7.13, and the band's
  /// Clip.hardEdge cuts the painting).
  void assertNoHorizontalOverflow(WidgetTester tester) {
    final width = tester.view.physicalSize.width; // dpr is 1.0
    final bad = <String>[];
    void visit(Element e, bool clipped) {
      // Overlay follower layers (the TextField's selection-handles
      // overlay, tooltips, menus) are positioned by the framework
      // relative to a target layer; their full-screen transparent
      // containers are not app layout, so skip the whole subtree.
      if (e.widget is CompositedTransformFollower) return;
      final ro = e.renderObject;
      final nowClipped = clipped ||
          ro is RenderClipRect ||
          ro is RenderClipRRect ||
          ro is RenderClipOval ||
          ro is RenderClipPath;
      if (ro is RenderBox && ro.hasSize && !nowClipped) {
        final rect = ro.localToGlobal(Offset.zero) & ro.size;
        final axis = Scrollable.maybeOf(e)?.widget.axis;
        if (axis != Axis.horizontal &&
            (rect.left < -1.0 || rect.right > width + 1.0)) {
          bad.add('${e.widget.runtimeType} $rect');
        }
      }
      e.visitChildren((c) => visit(c, nowClipped));
    }

    visit(tester.element(find.byType(MaterialApp)), false);
    expect(bad, isEmpty,
        reason: 'widgets wider than the ${width.toInt()} dp viewport:\n'
            '${bad.take(8).join('\n')}');
  }

  Future<void> shot(
    WidgetTester tester,
    String name,
    Widget home, {
    Size size = const Size(390, 844),
    bool dark = false,
    double textScale = 1.0,
    String lang = 'bn',
    Future<void> Function(WidgetTester tester)? interact,
  }) async {
    if (sharedState.lang != lang) {
      await sharedState.setLang(lang);
    }
    addTearDown(() async {
      if (sharedState.lang != 'bn') {
        await sharedState.setLang('bn');
      }
    });
    tester.view.physicalSize = size;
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
          home: home,
        ),
      ),
    );
    await pump(tester);
    if (interact != null) {
      await interact(tester);
      await pump(tester, steps: 10);
    }
    await pump(tester, steps: 5);
    expect(tester.takeException(), isNull);
    assertNoHorizontalOverflow(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phase4/$name.png'),
    );
  }

  // The key screens for item 3, as builders so each shot gets a
  // fresh widget.
  Widget keyScreen(String key) {
    final edition = bundledEditions.first;
    final story = edition.stories.first;
    return switch (key) {
      'today' => AppShell(state: sharedState),
      'story' => StoryDetailScreen(
          edition: edition,
          story: story,
          state: sharedState,
        ),
      'practice' => Scaffold(body: PracticeScreen(state: sharedState)),
      'quiz' => QuizScreen(state: sharedState),
      'examdesk' => ExamDeskScreen(
          state: sharedState,
          tables: examTables,
          notices: examNotices,
          pastPapers: examPapers,
        ),
      'me' => Scaffold(body: ProfileScreen(state: sharedState)),
      _ => throw ArgumentError('unknown key screen $key'),
    };
  }

  group('phase4 g3 xl (200%)', () {
    for (final (key, builder) in [
      (
        'all-news',
        () => AllNewsScreen(state: sharedState),
      ),
      (
        'search',
        () => SearchScreen(state: sharedState),
      ),
      (
        'topics',
        () => ExploreHubScreen(state: sharedState),
      ),
    ]) {
      testWidgets('$key xl light', (t) async {
        await shot(t, 'g3xl-$key-light', builder(), textScale: 2.0);
      });
      testWidgets('$key xl dark', (t) async {
        await shot(t, 'g3xl-$key-dark', builder(),
            dark: true, textScale: 2.0);
      });
    }
  });

  group('phase4 unscreenshotted tabs', () {
    testWidgets('bangladesh topics light', (t) async {
      await shot(t, 'bd-topics-light',
          BangladeshTopicsScreen(state: sharedState));
    });
    testWidgets('bangladesh topics dark', (t) async {
      await shot(t, 'bd-topics-dark',
          BangladeshTopicsScreen(state: sharedState),
          dark: true);
    });
    testWidgets('world explorer light', (t) async {
      await shot(t, 'world-explorer-light',
          WorldExplorerScreen(state: sharedState));
    });
    testWidgets('world explorer dark', (t) async {
      await shot(t, 'world-explorer-dark',
          WorldExplorerScreen(state: sharedState),
          dark: true);
    });
    testWidgets('knowledge map light', (t) async {
      final edition = bundledEditions.first;
      await shot(
          t,
          'knowledge-map-light',
          KnowledgeMapScreen(
              edition: edition,
              story: edition.stories.first,
              state: sharedState));
    });
    testWidgets('knowledge map dark', (t) async {
      final edition = bundledEditions.first;
      await shot(
          t,
          'knowledge-map-dark',
          KnowledgeMapScreen(
              edition: edition,
              story: edition.stories.first,
              state: sharedState),
          dark: true);
    });
    testWidgets('data stats light', (t) async {
      final edition = bundledEditions.first;
      await shot(
          t,
          'data-stats-light',
          DataStatsScreen(
              edition: edition,
              story: edition.stories.first,
              state: sharedState));
    });
    testWidgets('data stats dark', (t) async {
      final edition = bundledEditions.first;
      await shot(
          t,
          'data-stats-dark',
          DataStatsScreen(
              edition: edition,
              story: edition.stories.first,
              state: sharedState),
          dark: true);
    });
    // The word lists live on EditionWordsScreen (the tabbed screen
    // a date row on EnglishScreen pushes to) — that is the screen
    // the task names, not the EnglishScreen date list.
    testWidgets('english word lists light', (t) async {
      await shot(
          t,
          'english-words-light',
          EditionWordsScreen(
              edition: bundledEditions.first, state: sharedState));
    });
    testWidgets('english word lists dark', (t) async {
      await shot(
          t,
          'english-words-dark',
          EditionWordsScreen(
              edition: bundledEditions.first, state: sharedState),
          dark: true);
    });
    testWidgets('english phrases tab light', (t) async {
      // TabBar builds its tabs from the Tab objects' fields rather
      // than keeping Tab widgets in the tree, so tap the tab's
      // label text instead of find.byType(Tab).
      final label = storyDigits(
        "${sharedState.t('phraseList')} (${bundledEditions.first.phrases.length})",
        'bn',
      );
      await shot(t, 'english-phrases-light',
          EditionWordsScreen(
              edition: bundledEditions.first, state: sharedState),
          interact: (t) async {
            await t.tap(find.text(label));
          });
    });
    testWidgets('english revision tab light', (t) async {
      final label = storyDigits(
        "${sharedState.t('revisionList')} (${sharedState.dueRevisionWords().length})",
        'bn',
      );
      await shot(t, 'english-revision-light',
          EditionWordsScreen(
              edition: bundledEditions.first, state: sharedState),
          interact: (t) async {
            await t.tap(find.text(label));
          });
    });
    testWidgets('library light', (t) async {
      // LibraryScreen is a tab body: in the app it sits inside
      // AppShell's Scaffold, which supplies the Material ancestor
      // the TabBar needs. The harness provides it here.
      await shot(t, 'library-light',
          Scaffold(body: LibraryScreen(state: sharedState)));
    });
    testWidgets('library dark', (t) async {
      await shot(t, 'library-dark',
          Scaffold(body: LibraryScreen(state: sharedState)),
          dark: true);
    });
    testWidgets('library saved words tab light', (t) async {
      await shot(t, 'library-words-light',
          Scaffold(body: LibraryScreen(state: sharedState)),
          interact: (t) async {
            await t.tap(find.text(sharedState.t('savedWords')));
          });
    });
    // Date-grouped accordion: All News has no separate screen for
    // it — the grouping is a toggle on AllNewsScreen (the calendar
    // icon in its AppBar), one exclusive NirjasAccordion per
    // edition date. That is the closest real screen, rendered here.
    testWidgets('date grouped light', (t) async {
      await shot(t, 'date-grouped-light', AllNewsScreen(state: sharedState),
          interact: (t) async {
            await t.tap(find.byTooltip('তারিখ অনুযায়ী'));
          });
    });
    testWidgets('date grouped dark', (t) async {
      await shot(t, 'date-grouped-dark', AllNewsScreen(state: sharedState),
          dark: true, interact: (t) async {
        await t.tap(find.byTooltip('তারিখ অনুযায়ী'));
      });
    });
    testWidgets('date grouped open light', (t) async {
      await shot(t, 'date-grouped-open-light',
          AllNewsScreen(state: sharedState),
          interact: (t) async {
            await t.tap(find.byTooltip('তারিখ অনুযায়ী'));
            await t.pump(const Duration(milliseconds: 300));
            await t.tap(find.byType(NirjasAccordion).first);
          });
    });
  });

  group('phase4 narrow + large phones, both languages', () {
    const screens = ['today', 'story', 'practice', 'quiz', 'examdesk', 'me'];
    for (final key in screens) {
      for (final (widthLabel, size) in [
        ('360', const Size(360, 800)),
        ('480', const Size(480, 960)),
      ]) {
        for (final lang in ['bn', 'en']) {
          testWidgets('$key $widthLabel $lang light', (t) async {
            await shot(t, '$key-$widthLabel-$lang-light', keyScreen(key),
                size: size, lang: lang);
          });
          testWidgets('$key $widthLabel $lang dark', (t) async {
            await shot(t, '$key-$widthLabel-$lang-dark', keyScreen(key),
                size: size, lang: lang, dark: true);
          });
        }
      }
    }
  });
}
