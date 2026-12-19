/// Remember-box fix render harness (verification only, 2026-11-29).
///
/// Renders the Edition 20 CA02 story detail screen (Remember fact
/// tiles + gist box) and the word detail screen for "preserve"
/// (data-2026-11-18, Verb / Intermediate / unanswered) in light +
/// dark, at 1.0x and 2.0x text, plus a stress render of the
/// longest-`original` tiles in the bundle (2026-11-28 CA09).
/// Writes PNGs to
/// ~/workspace/goals/sarangsho-plus-engine-and-reader/files/remember-box-fix-render/
/// via a RepaintBoundary capture — no golden comparison, no app
/// code. Run before the fix with the default suffix, then after
/// the fix with --dart-define=SHOT_SUFFIX=after.
/// Prints a per-shot exception report at the end; a non-empty
/// exception list means that shot threw (overflow or other).
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/main.dart' show AppShell;
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/story_detail_screen.dart';
import 'package:nirjas/screens/word_detail_screen.dart';
import 'package:nirjas/services/tts_service.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/nirjas_components.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _outDir =
    '/home/hatch/workspace/goals/sarangsho-plus-engine-and-reader/files/remember-box-fix-render';

/// Which render set to write, via --dart-define=SHOT_SUFFIX=after
/// (or =before). Empty by default: a plain `flutter test` run (the
/// full suite) must NOT write files — the suite used to overwrite
/// the *-before-*.png shots with current renders on every run,
/// because the old default was 'before'.
const _suffix = String.fromEnvironment('SHOT_SUFFIX', defaultValue: '');

late AppState sharedState;
late List<Edition> bundledEditions;
final List<String> exceptions = [];

Future<void> _loadFonts() async {
  for (final (family, asset) in [
    ('AnekBangla', 'assets/fonts/AnekBangla-SemiBold.ttf'),
    ('AnekBangla', 'assets/fonts/AnekBangla-ExtraBold.ttf'),
    ('Gelasio', 'assets/fonts/Gelasio[wght].ttf'),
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

class _FakeTts implements WordTts {
  @override
  Future<bool> speak(String text) async => true;

  @override
  Future<void> stop() async {}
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
    bundledEditions = result.editions;
    await sharedState.setEditions(
      result.editions,
      result.correctConsecutive,
      result.correctRule,
    );
    Directory(_outDir).createSync(recursive: true);
  });

  tearDownAll(() {
    // ignore: avoid_print
    print('REMEMBER-RENDER-EXCEPTIONS (${exceptions.length}):');
    for (final e in exceptions) {
      // ignore: avoid_print
      print('  $e');
    }
  });

  Future<void> _capture(
    WidgetTester tester,
    String label,
    Widget screen, {
    bool dark = false,
    double textScale = 1.0,
    String? scrollTo,
    Future<void> Function(WidgetTester)? beforeShot,
  }) async {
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
          home: RepaintBoundary(
            key: key,
            child: Material(color: Colors.transparent, child: screen),
          ),
        ),
      ),
    );
    await _pump(tester);
    if (beforeShot != null) {
      await beforeShot(tester);
      await _pump(tester, steps: 10);
    }
    if (scrollTo != null) {
      final finder = find.text(scrollTo);
      final scrollable = find.byType(Scrollable).first;
      for (var i = 0; i < 60; i++) {
        if (finder.evaluate().isNotEmpty) {
          final top = tester.getTopLeft(finder).dy;
          if (top >= 0 && top < 400) break;
        }
        final state = tester.state<ScrollableState>(scrollable);
        state.position.jumpTo(state.position.pixels + 300);
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await _pump(tester, steps: 5);
    final ex = tester.takeException();
    if (ex != null) exceptions.add('$label :: $ex');
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      // Write only on an explicit --dart-define=SHOT_SUFFIX=...
      // run; a plain suite run must not touch the shot files.
      if (_suffix.isNotEmpty) {
        await File(
          '$_outDir/$label.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
      }
    });
  }

  /// Phone-geometry capture: 360x800 with a 24 dp status bar and a
  /// 48 dp 3-button system nav (Rudro's phone). Same as [_capture]
  /// otherwise. No scrolling: these shots assert the scroll-0 fit.
  Future<void> _capturePhone(
    WidgetTester tester,
    String label,
    Widget screen, {
    bool dark = false,
    double textScale = 1.0,
    Future<void> Function(WidgetTester)? beforeShot,
  }) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(360, 800);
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
            viewPadding: const EdgeInsets.only(top: 24, bottom: 48),
            padding: const EdgeInsets.only(top: 24, bottom: 48),
          ),
          child: child!,
        ),
        home: RepaintBoundary(
          key: key,
          child: Material(color: Colors.transparent, child: screen),
        ),
      ),
    );
    await _pump(tester);
    if (beforeShot != null) {
      await beforeShot(tester);
      await _pump(tester, steps: 10);
    }
    await _pump(tester, steps: 5);
    final ex = tester.takeException();
    if (ex != null) exceptions.add('$label :: $ex');
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      // Write only on an explicit --dart-define=SHOT_SUFFIX=...
      // run; a plain suite run must not touch the shot files.
      if (_suffix.isNotEmpty) {
        await File(
          '$_outDir/$label.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
      }
    });
  }

  Edition edition(String date) =>
      bundledEditions.firstWhere((e) => e.date == date);

  Story story(String date, String id) =>
      edition(date).stories.firstWhere((s) => s.id == id);

  group('CA02 Remember + gist', () {
    testWidgets('remember light + dark + 200pct', (tester) async {
      final ed = edition('2026-11-26');
      final st = story('2026-11-26', 'CA02');
      await _capture(
        tester,
        'story-ca02-remember-$_suffix-light',
        StoryDetailScreen(edition: ed, story: st, state: sharedState),
        scrollTo: 'ন্যূনতম মজুরি ১২,৫০০ টাকা থেকে ১৭,০০০ টাকা',
      );
      await _capture(
        tester,
        'story-ca02-remember-$_suffix-dark',
        StoryDetailScreen(edition: ed, story: st, state: sharedState),
        dark: true,
        scrollTo: 'ন্যূনতম মজুরি ১২,৫০০ টাকা থেকে ১৭,০০০ টাকা',
      );
      await _capture(
        tester,
        'story-ca02-remember-$_suffix-200pct',
        StoryDetailScreen(edition: ed, story: st, state: sharedState),
        textScale: 2.0,
        scrollTo: 'ন্যূনতম মজুরি ১২,৫০০ টাকা থেকে ১৭,০০০ টাকা',
      );
    });

    testWidgets('gist light + dark', (tester) async {
      final ed = edition('2026-11-26');
      final st = story('2026-11-26', 'CA02');
      await _capture(
        tester,
        'story-ca02-gist-$_suffix-light',
        StoryDetailScreen(edition: ed, story: st, state: sharedState),
        scrollTo: 'In one line',
      );
      await _capture(
        tester,
        'story-ca02-gist-$_suffix-dark',
        StoryDetailScreen(edition: ed, story: st, state: sharedState),
        dark: true,
        scrollTo: 'In one line',
      );
    });

    testWidgets('remember BN light', (tester) async {
      await sharedState.setLang('bn');
      addTearDown(() => sharedState.setLang('en'));
      final ed = edition('2026-11-26');
      final st = story('2026-11-26', 'CA02');
      await _capture(
        tester,
        'story-ca02-remember-$_suffix-bn-light',
        StoryDetailScreen(edition: ed, story: st, state: sharedState),
        scrollTo: 'ন্যূনতম মজুরি ১২,৫০০ টাকা থেকে ১৭,০০০ টাকা',
      );
    });

    testWidgets('remember detailed tier light', (tester) async {
      // Deep tier: Remember is the first accordion, open by default.
      sharedState.setReadingTier('detailed');
      addTearDown(() => sharedState.setReadingTier('2min'));
      final ed = edition('2026-11-26');
      final st = story('2026-11-26', 'CA02');
      await _capture(
        tester,
        'story-ca02-remember-$_suffix-detailed-light',
        StoryDetailScreen(edition: ed, story: st, state: sharedState),
        scrollTo: 'ন্যূনতম মজুরি ১২,৫০০ টাকা থেকে ১৭,০০০ টাকা',
      );
    });
  });

  group('longest-original stress (2026-11-28 CA09)', () {
    testWidgets('stress light + 200pct', (tester) async {
      // Deep tier: Remember accordion open by default, tiles visible.
      sharedState.setReadingTier('detailed');
      addTearDown(() => sharedState.setReadingTier('2min'));
      final ed = edition('2026-11-28');
      final st = story('2026-11-28', 'CA09');
      await _capture(
        tester,
        'stress-ca09-remember-$_suffix-light',
        StoryDetailScreen(edition: ed, story: st, state: sharedState),
        scrollTo: 'Remember',
      );
      await _capture(
        tester,
        'stress-ca09-remember-$_suffix-200pct',
        StoryDetailScreen(edition: ed, story: st, state: sharedState),
        textScale: 2.0,
        scrollTo: 'Remember',
      );
    });
  });

  group('word preserve pills + exam section', () {
    testWidgets('preserve light + dark + exam section', (tester) async {
      final ed = edition('2026-11-18');
      final word =
          ed.words.firstWhere((w) => w.headword.toLowerCase() == 'preserve');
      await _capture(
        tester,
        'word-preserve-$_suffix-light',
        WordDetailScreen(
          edition: ed,
          word: word,
          state: sharedState,
          tts: _FakeTts(),
        ),
      );
      await _capture(
        tester,
        'word-preserve-$_suffix-dark',
        WordDetailScreen(
          edition: ed,
          word: word,
          state: sharedState,
          tts: _FakeTts(),
        ),
        dark: true,
      );
      // Exam info accordion open, scrolled to the exam-appearance
      // subsection (before) / the Source subsection (after — the
      // exam-appearance subsection is removed, so it is gone).
      // The accordion sits below the fold: ensureVisible first, or
      // the tap misses (hit-test warning) and it stays closed.
      final examScrollTarget =
          _suffix == 'after' ? 'Source' : 'How it appears in exams';
      await _capture(
        tester,
        'word-preserve-exam-$_suffix-light',
        WordDetailScreen(
          edition: ed,
          word: word,
          state: sharedState,
          tts: _FakeTts(),
        ),
        beforeShot: (t) async {
          final title = find.text('Exam info & sources');
          await t.ensureVisible(title);
          await t.pump(const Duration(milliseconds: 100));
          await t.tap(title);
          await t.pump(const Duration(milliseconds: 300));
        },
        scrollTo: examScrollTarget,
      );
      await _capture(
        tester,
        'word-preserve-exam-$_suffix-dark',
        WordDetailScreen(
          edition: ed,
          word: word,
          state: sharedState,
          tts: _FakeTts(),
        ),
        dark: true,
        beforeShot: (t) async {
          final title = find.text('Exam info & sources');
          await t.ensureVisible(title);
          await t.pump(const Duration(milliseconds: 100));
          await t.tap(title);
          await t.pump(const Duration(milliseconds: 300));
        },
        scrollTo: examScrollTarget,
      );
    });
  });

  group('Words tab (5th bottom tab)', () {
    testWidgets('nav + words screen light + dark + 200pct',
        (tester) async {
      await _capture(
        tester,
        'words-tab-nav-$_suffix-light',
        AppShell(state: sharedState),
      );
      await _capture(
        tester,
        'words-tab-nav-$_suffix-dark',
        AppShell(state: sharedState),
        dark: true,
      );
      await _capture(
        tester,
        'words-tab-nav-$_suffix-200pct',
        AppShell(state: sharedState),
        textScale: 2.0,
      );
      // The screen shots tap the Words tab: they fail on the before
      // run (no 5th tab yet) and pass after the fix.
      await _capture(
        tester,
        'words-tab-screen-$_suffix-light',
        AppShell(state: sharedState),
        beforeShot: (t) async {
          await t.tap(find.descendant(
            of: find.byType(NirjasBottomNav),
            matching: find.text('Words'),
          ));
          await t.pump(const Duration(milliseconds: 300));
        },
      );
      await _capture(
        tester,
        'words-tab-screen-$_suffix-dark',
        AppShell(state: sharedState),
        dark: true,
        beforeShot: (t) async {
          await t.tap(find.descendant(
            of: find.byType(NirjasBottomNav),
            matching: find.text('Words'),
          ));
          await t.pump(const Duration(milliseconds: 300));
        },
      );
    });
  });

  group('Home carousel + mission (phone geometry)', () {
    testWidgets('carousel page 1 + mission light + dark', (tester) async {
      await _capturePhone(
        tester,
        'home-carousel-$_suffix-light',
        AppShell(state: sharedState),
      );
      await _capturePhone(
        tester,
        'home-carousel-$_suffix-dark',
        AppShell(state: sharedState),
        dark: true,
      );
    });

    testWidgets('carousel page 1 + mission 200pct', (tester) async {
      await _capturePhone(
        tester,
        'home-carousel-$_suffix-200pct',
        AppShell(state: sharedState),
        textScale: 2.0,
      );
    });

    testWidgets('carousel pages 2 and 3 light + dark', (tester) async {
      // Swipe to page 2 (sky) and page 3 (blush): different fills,
      // indicator "2 / 14" / "3 / 14", mission in the same place.
      // Fixed pumps, not pumpAndSettle: the Home ticker animates
      // forever, so the frame queue never settles.
      await _capturePhone(
        tester,
        'home-carousel-p2-$_suffix-light',
        AppShell(state: sharedState),
        beforeShot: (t) async {
          await t.fling(
            find.byType(PageView),
            const Offset(-320, 0),
            1000,
          );
          for (var i = 0; i < 10; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          expect(find.text('2 / 14'), findsOneWidget);
        },
      );
      await _capturePhone(
        tester,
        'home-carousel-p3-$_suffix-dark',
        AppShell(state: sharedState),
        dark: true,
        beforeShot: (t) async {
          await t.fling(
            find.byType(PageView),
            const Offset(-320, 0),
            1000,
          );
          for (var i = 0; i < 10; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          await t.fling(
            find.byType(PageView),
            const Offset(-320, 0),
            1000,
          );
          for (var i = 0; i < 10; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          expect(find.text('3 / 14'), findsOneWidget);
        },
      );
    });
  });

  group('Me tab Settings gear', () {
    testWidgets('me light + dark + 200pct', (tester) async {
      Future<void> openMe(WidgetTester t) async {
        await t.tap(find.descendant(
          of: find.byType(NirjasBottomNav),
          matching: find.text('Me'),
        ));
        await t.pump(const Duration(milliseconds: 300));
      }

      await _capturePhone(
        tester,
        'me-gear-$_suffix-light',
        AppShell(state: sharedState),
        beforeShot: openMe,
      );
      await _capturePhone(
        tester,
        'me-gear-$_suffix-dark',
        AppShell(state: sharedState),
        dark: true,
        beforeShot: openMe,
      );
      await _capturePhone(
        tester,
        'me-gear-$_suffix-200pct',
        AppShell(state: sharedState),
        textScale: 2.0,
        beforeShot: openMe,
      );
    });
  });
}
