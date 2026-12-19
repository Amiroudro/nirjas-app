/// Bottom safe area regression (Rudro 2026-11-28).
///
/// On phones with a 3-button navigation bar (~48 dp) the bottom of
/// several pushed screens ended under the nav buttons: their
/// scrollables ran to the very bottom of the screen with only a
/// fixed 16 dp of padding. The fix wraps every pushed route's body
/// (and every bottom sheet's scrollable) in a bottom SafeArea, so
/// the inset comes from the live MediaQuery padding, never a magic
/// constant.
///
/// Each test pumps a fixed screen with a simulated 48 dp bottom
/// inset, jumps its scrollable to the end, and asserts the
/// scrollable's bottom edge clears the inset. The shell test also
/// asserts the bottom-nav labels are fully visible at 200% text
/// (no ellipsis — "Practice" used to render as "Pract…").
///
/// Screenshots for the report go to
/// ~/workspace/goals/sarangsho-plus-engine-and-reader/files/neobrutalist-reskin/bottom-safe-*.png
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/concept_chains.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/number_ladders.dart';
import 'package:nirjas/data/signals.dart';
import 'package:nirjas/main.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/bcs_challenge_screen.dart';
import 'package:nirjas/screens/concept_chain_screen.dart';
import 'package:nirjas/screens/confusable_pairs_screen.dart';
import 'package:nirjas/screens/english_screen.dart';
import 'package:nirjas/screens/event_timeline_screen.dart';
import 'package:nirjas/screens/exam_desk_screen.dart';
import 'package:nirjas/screens/hardest_week_screen.dart';
import 'package:nirjas/screens/memory_palace_screen.dart';
import 'package:nirjas/screens/signal_board_screen.dart';
import 'package:nirjas/screens/story_detail_screen.dart';
import 'package:nirjas/screens/topics_world_screen.dart';
import 'package:nirjas/screens/word_detail_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/claim_anatomy_cards.dart';
import 'package:nirjas/widgets/nirjas_components.dart';
import 'package:nirjas/widgets/number_ladder_sheet.dart';
import 'package:nirjas/widgets/passport_stamp_book.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Simulated 3-button navigation bar height (dp).
const double _navInset = 48;
const Size _phone = Size(390, 844);
const String _outDir =
    '/home/hatch/workspace/goals/sarangsho-plus-engine-and-reader/files/neobrutalist-reskin';

late AppState sharedState;
late AppState sharedStateBn;
late Edition firstEdition;
late Story firstStory;
late VocabWord firstWord;
late Edition timelineEdition;
late Story timelineStory;
late Edition chainEdition;
late Story chainStory;
late ConceptChain chain;
late SignalBoard board;

Future<void> _loadFonts() async {
  for (final (family, asset) in [
    ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Bold.ttf'),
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    sharedState = AppState();
    await sharedState.init();
    await sharedState.setLang('en');
    await _loadFonts();
    final result = await loadEditions();
    await sharedState.setEditions(
      result.editions,
      result.correctConsecutive,
      result.correctRule,
    );
    firstEdition = result.editions.first;
    firstStory = firstEdition.stories.first;
    firstWord = firstEdition.words.first;
    sharedStateBn = AppState();
    await sharedStateBn.init();
    await sharedStateBn.setLang('bn');
    await sharedStateBn.setEditions(
      result.editions,
      result.correctConsecutive,
      result.correctRule,
    );
    final raw = await rootBundle.loadString('assets/signals.json');
    board = SignalBoard.parse(raw);
    timelineEdition = result.editions.first;
    timelineStory = result.editions.first.stories.first;
    outer:
    for (final e in result.editions) {
      for (final s in e.stories) {
        if (s.timeline.isNotEmpty) {
          timelineEdition = e;
          timelineStory = s;
          break outer;
        }
      }
    }
    chainEdition = result.editions.first;
    chainStory = result.editions.first.stories.first;
    outer2:
    for (final e in result.editions) {
      for (final s in e.stories) {
        final built = ConceptChainBuilder.buildForStory(s, e.date, result.editions);
        if (built != null && built.nodes.isNotEmpty) {
          chainEdition = e;
          chainStory = s;
          chain = built;
          break outer2;
        }
      }
    }
    Directory(_outDir).createSync(recursive: true);
  });

  /// Pump [screen] on a 390x844 phone with a simulated 48 dp
  /// bottom navigation bar (viewPadding + padding, as Android
  /// reports it). The inset is injected through the MediaQuery the
  /// screens read — the same value a real phone reports. Returns
  /// the repaint boundary key for screenshots.
  Future<GlobalKey> pumpNav(
    WidgetTester tester,
    Widget screen, {
    bool dark = false,
    double textScale = 1.0,
  }) async {
    final boundaryKey = GlobalKey();
    tester.view.physicalSize = _phone;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        darkTheme: buildDarkTheme(),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            viewPadding: const EdgeInsets.only(bottom: _navInset),
            padding: const EdgeInsets.only(bottom: _navInset),
          ),
          child: child!,
        ),
        home: RepaintBoundary(
          key: boundaryKey,
          child: Material(color: Colors.transparent, child: screen),
        ),
      ),
    );
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    return boundaryKey;
  }

  /// Jump the screen's primary scrollable to its end and assert its
  /// viewport bottom clears the nav bar. Without the SafeArea fix
  /// the viewport bottom is 844 (under the buttons); with it, 796.
  Future<void> expectScrollableClearsNavBar(
    WidgetTester tester,
    Finder scrollable,
    String what,
  ) async {
    // ListView / SingleChildScrollView are stateless: the
    // ScrollableState lives on the Scrollable they build.
    final scrollState = tester.state<ScrollableState>(
      find
          .descendant(of: scrollable, matching: find.byType(Scrollable))
          .first,
    );
    scrollState.position.jumpTo(scrollState.position.maxScrollExtent);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
    final bottom = tester.getBottomRight(scrollable).dy;
    expect(
      bottom,
      lessThanOrEqualTo(_phone.height - _navInset + 0.5),
      reason: '$what viewport bottom $bottom must clear the '
          '${_navInset}dp nav bar',
    );
    // Flush any one-shot stagger timer the scroll created (the
    // signal board's FadeSlideIn arms a 225 ms timer in initState;
    // a pending timer at test end fails the test).
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> captureShot(
    WidgetTester tester,
    String label,
    GlobalKey key,
  ) async {
    await tester.runAsync(() async {
      final context = key.currentContext;
      if (context == null) return;
      final boundary =
          context.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$_outDir/$label.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
    });
  }

  group('bottom safe area', () {
    testWidgets('concept chain clears the nav bar', (t) async {
      await pumpNav(
        t,
        ConceptChainScreen(
          edition: chainEdition,
          story: chainStory,
          state: sharedState,
          allEditions: sharedState.editions,
          chain: chain,
        ),
      );
      await expectScrollableClearsNavBar(
        t,
        find.byType(SingleChildScrollView).first,
        'concept chain',
      );
    });

    testWidgets('confusable pairs clears the nav bar', (t) async {
      final key =
          await pumpNav(t, ConfusablePairsScreen(state: sharedState));
      await expectScrollableClearsNavBar(
        t,
        find.byType(ListView).first,
        'confusable pairs',
      );
      await captureShot(t, 'bottom-safe-confusable-light', key);
    });

    testWidgets('timeline hub clears the nav bar', (t) async {
      await pumpNav(t, TimelineHubScreen(state: sharedState));
      await expectScrollableClearsNavBar(
        t,
        find.byType(ListView).first,
        'timeline hub',
      );
    });

    testWidgets('hardest week clears the nav bar', (t) async {
      await pumpNav(t, HardestWeekScreen(state: sharedState));
      await expectScrollableClearsNavBar(
        t,
        find.byType(ListView).first,
        'hardest week',
      );
    });

    testWidgets('memory palace clears the nav bar', (t) async {
      await pumpNav(t, MemoryPalaceScreen(state: sharedState));
      await expectScrollableClearsNavBar(
        t,
        find.byType(ListView).first,
        'memory palace',
      );
    });

    testWidgets('signal board clears the nav bar', (t) async {
      await pumpNav(
        t,
        SignalBoardScreen(
          state: sharedState,
          signals: board.signals,
          latestDate: board.latestDate,
          onOpenStory: (_, __) {},
        ),
      );
      await expectScrollableClearsNavBar(
        t,
        find.byType(ListView).first,
        'signal board',
      );
    });

    testWidgets('explore hub clears the nav bar', (t) async {
      await pumpNav(t, ExploreHubScreen(state: sharedState));
      await expectScrollableClearsNavBar(
        t,
        find.byType(ListView).first,
        'explore hub',
      );
    });

    testWidgets('stamp book clears the nav bar', (t) async {
      await pumpNav(t, StampBookScreen(state: sharedState));
      await expectScrollableClearsNavBar(
        t,
        find.byType(ListView).first,
        'stamp book',
      );
    });

    testWidgets('living facts clears the nav bar', (t) async {
      await pumpNav(t, LivingFactsScreen(state: sharedState));
      await expectScrollableClearsNavBar(
        t,
        find.byType(ListView).first,
        'living facts',
      );
    });

    testWidgets('story detail viewport clears the nav bar', (t) async {
      final key = await pumpNav(
        t,
        StoryDetailScreen(
          edition: firstEdition,
          story: firstStory,
          state: sharedState,
        ),
      );
      // The story's own bottom bar sits in a SafeArea; the reading
      // scroll view must end above it (<= 796), never under the
      // system bar.
      await expectScrollableClearsNavBar(
        t,
        find.byType(SingleChildScrollView).first,
        'story detail',
      );
      await captureShot(t, 'bottom-safe-story-light', key);
    });

    testWidgets('word detail viewport clears the nav bar', (t) async {
      final key = await pumpNav(
        t,
        WordDetailScreen(
          edition: firstEdition,
          word: firstWord,
          state: sharedState,
        ),
      );
      await expectScrollableClearsNavBar(
        t,
        find.byType(SingleChildScrollView).first,
        'word detail',
      );
      await captureShot(t, 'bottom-safe-word-detail-light', key);
    });

    testWidgets('english empty state clears the nav bar', (t) async {
      final empty = AppState();
      await empty.init();
      await pumpNav(t, EnglishScreen(state: empty));
      final bottom = testerBottom(t, find.byType(EmptyState).first);
      expect(
        bottom,
        lessThanOrEqualTo(_phone.height - _navInset + 0.5),
        reason: 'english empty state bottom $bottom must clear the nav bar',
      );
    });

    testWidgets('bcs challenge empty state clears the nav bar',
        (t) async {
      final empty = AppState();
      await empty.init();
      await pumpNav(t, BcsChallengeScreen(state: empty));
      final bottom =
          testerBottom(t, find.byType(NirjasEmptyState).first);
      expect(
        bottom,
        lessThanOrEqualTo(_phone.height - _navInset + 0.5),
        reason: 'bcs empty state bottom $bottom must clear the nav bar',
      );
    });

    testWidgets('number ladder sheet clears the nav bar', (t) async {
      await pumpNav(
        t,
        _SheetOpener(
          onOpen: (context) => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            builder: (_) => NumberLadderSheet(
              state: sharedState,
              ladder: ldcGraduationLadder,
            ),
          ),
        ),
      );
      await t.tap(find.text('Open sheet'));
      await t.pump(const Duration(milliseconds: 300));
      await t.pump(const Duration(milliseconds: 300));
      await expectScrollableClearsNavBar(
        t,
        find.byType(SingleChildScrollView).first,
        'number ladder sheet',
      );
    });

    testWidgets('claim anatomy sheet clears the nav bar', (t) async {
      await pumpNav(
        t,
        _SheetOpener(
          onOpen: (context) => showClaimSentenceSheet(
            context,
            sentence: 'Test sentence for the claim sheet.',
            matchedClaims: const [],
          ),
        ),
      );
      await t.tap(find.text('Open sheet'));
      await t.pump(const Duration(milliseconds: 300));
      await t.pump(const Duration(milliseconds: 300));
      await expectScrollableClearsNavBar(
        t,
        find.byType(ListView).first,
        'claim anatomy sheet',
      );
    });

    testWidgets('shell nav labels fully visible at 200% text',
        (t) async {
      final key =
          await pumpNav(t, AppShell(state: sharedState), textScale: 2.0);
      for (final label in ['Read', 'Practice', 'Exam', 'Me']) {
        final finder = find.descendant(
          of: find.byType(NirjasBottomNav),
          matching: find.text(label),
        );
        expect(finder, findsOneWidget, reason: 'nav label $label');
        final paragraph = t.renderObject<RenderParagraph>(finder);
        expect(
          paragraph.didExceedMaxLines,
          isFalse,
          reason: 'nav label "$label" must not ellipsize at 200%',
        );
        final bottom = t.getBottomRight(finder).dy;
        expect(
          bottom,
          lessThanOrEqualTo(_phone.height - _navInset + 0.5),
          reason: 'nav label "$label" bottom $bottom must clear the nav bar',
        );
      }
      await captureShot(t, 'bottom-safe-home-200pct', key);
    });

    testWidgets('shell nav labels fully visible at 200% text (bn)',
        (t) async {
      final key = await pumpNav(
        t,
        AppShell(state: sharedStateBn),
        textScale: 2.0,
      );
      for (final label in ['পড়ুন', 'অনুশীলন', 'পরীক্ষা', 'আমি']) {
        final finder = find.descendant(
          of: find.byType(NirjasBottomNav),
          matching: find.text(label),
        );
        expect(finder, findsOneWidget, reason: 'nav label $label');
        final paragraph = t.renderObject<RenderParagraph>(finder);
        expect(
          paragraph.didExceedMaxLines,
          isFalse,
          reason: 'nav label "$label" must not ellipsize at 200%',
        );
      }
      await captureShot(t, 'bottom-safe-home-bn-200pct', key);
    });

    testWidgets('shell renders with the nav bar inset (light/dark)',
        (t) async {
      final lightKey = await pumpNav(t, AppShell(state: sharedState));
      await captureShot(t, 'bottom-safe-home-light', lightKey);
      final darkKey = await pumpNav(
        t,
        AppShell(state: sharedState),
        dark: true,
      );
      await captureShot(t, 'bottom-safe-home-dark', darkKey);
    });
  });
}

double testerBottom(WidgetTester tester, Finder finder) =>
    tester.getBottomRight(finder).dy;

/// A bare Scaffold with one button that opens a bottom sheet, so
/// sheet tests can drive the real showModalBottomSheet path.
class _SheetOpener extends StatelessWidget {
  final Future<void> Function(BuildContext context) onOpen;

  const _SheetOpener({required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: NirjasButton(
          label: 'Open sheet',
          onPressed: () => onOpen(context),
        ),
      ),
    );
  }
}
