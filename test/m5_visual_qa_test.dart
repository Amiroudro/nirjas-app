/// M5 visual QA capture harness (2026-12-18).
///
/// Test-rendered screenshots (NO device/emulator) of every major
/// screen in light + dark, font-scale samples (1.3x / 2.0x),
/// empty/error/loading states, and three profile designs
/// (default, customized palette+Classic, imported profile).
/// Real bundled edition data only (newest edition; longest
/// headline story for the story shots). PNGs land in
/// ~/workspace/nirjas-p2-visual-qa/; exceptions (overflow etc.)
/// are collected and asserted empty at the end, so a defect
/// fails this suite instead of passing silently.
///
/// Skipped in normal runs (capture harness, like the reskin and
/// remember-review harnesses): run explicitly with
///   M5_QA=1 flutter test test/m5_visual_qa_test.dart
/// after removing the skip via the define check below.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/story_layout.dart';
import 'package:nirjas/design/theme_palettes.dart';
import 'package:nirjas/main.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/all_news_screen.dart';
import 'package:nirjas/screens/current_affairs_screen.dart';
import 'package:nirjas/screens/english_screen.dart';
import 'package:nirjas/screens/exam_desk_screen.dart';
import 'package:nirjas/screens/flashcard_screen.dart';
import 'package:nirjas/screens/home_screen.dart';
import 'package:nirjas/screens/knowledge_data_screen.dart';
import 'package:nirjas/screens/library_screen.dart';
import 'package:nirjas/screens/onboarding_screen.dart';
import 'package:nirjas/screens/practice_screen.dart';
import 'package:nirjas/screens/profile_manager_screen.dart';
import 'package:nirjas/screens/profile_screen.dart';
import 'package:nirjas/screens/quiz_screen.dart';
import 'package:nirjas/screens/revision_deck_screen.dart';
import 'package:nirjas/screens/search_screen.dart';
import 'package:nirjas/screens/splash_screen.dart';
import 'package:nirjas/screens/story_detail_screen.dart';
import 'package:nirjas/screens/topics_world_screen.dart';
import 'package:nirjas/screens/vocabulary_lab_screen.dart';
import 'package:nirjas/screens/word_detail_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/ui_engine/ui_engine.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/nirjas_components.dart';
import 'package:nirjas/widgets/remember_mosaic.dart';
import 'package:nirjas/widgets/remember_style_editor.dart';
import 'package:nirjas/widgets/ui_style_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _outDir = '/home/hatch/workspace/nirjas-p2-visual-qa';
final _run = Platform.environment['M5_QA'] == '1';

late AppState state;
late Edition edition;
late Story longStory;
late VocabWord word;
late UiProfileController managerController;
final List<String> exceptions = [];
final List<String> manifest = [];

Future<void> _loadFonts() async {
  for (final (family, asset) in [
    ('AnekBangla', 'assets/fonts/AnekBangla-SemiBold.ttf'),
    ('Gelasio', 'assets/fonts/Gelasio[wght].ttf'),
    ('AnekBangla', 'assets/fonts/AnekBangla-ExtraBold.ttf'),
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

UiProfileController _qaController(MemoryDesignProfileStore store) {
  var tick = 0;
  final c = UiProfileController(
    profileStore: store,
    clock: () => DateTime.utc(2026, 12, 18, 12).add(Duration(seconds: tick++)),
  );
  c.paletteIds = {for (final p in nirjasPalettes) p.id};
  c.fontFamilies = {'NotoSansBengali', 'Lipishree', 'Kalpana', 'Atma',
    'NotoSerifBengali'};
  c.defaultAppearance = const UiAppearance(
    paletteId: 'neobrutalist',
    banglaFont: 'NotoSansBengali',
    themeMode: 'system',
    fontScale: 1.0,
    compactDensity: false,
    rememberPresentation: 'mosaic',
  );
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    state = AppState();
    await state.init();
    await _loadFonts();
    final result = await loadEditions();
    await state.setEditions(result.editions, result.correctConsecutive,
        result.correctRule,
        bundledDates: result.bundledDates);
    edition = result.editions.first;
    // Longest headline in the newest edition = the stress case.
    longStory = edition.stories.reduce((a, b) =>
        a.headline.length >= b.headline.length ? a : b);
    word = edition.words.first;
    Directory(_outDir).createSync(recursive: true);

    // Manager gallery fixture: default + customized + imported.
    final store = MemoryDesignProfileStore();
    managerController = _qaController(store);
    await managerController.ensureLoaded();
    final custom = managerController.createProfile(
        name: 'Study desk', description: 'Ink cobalt, Classic cards');
    managerController.activateProfile(custom.profileId);
    managerController.updateAppearanceField(
        paletteId: 'ink-cobalt', rememberPresentation: 'classic');
    // Imported-style profile: export a donor, import it back
    // through the real sanitizer, add it (not active).
    final donorStore = MemoryDesignProfileStore();
    final donor = _qaController(donorStore);
    await donor.ensureLoaded();
    final donorProfile = donor.createProfile(
        name: 'Imported rose', description: 'Arrived from a file');
    donor.activateProfile(donorProfile.profileId);
    donor.updateAppearanceField(paletteId: 'rose-pistachio');
    final exported = exportDesignProfile(donor.profile);
    final imported = importDesignProfile(exported,
        paletteIds: managerController.paletteIds,
        fontFamilies: managerController.fontFamilies);
    assert(imported.ok, imported.errorEn);
    managerController.addImportedProfile(imported.profile!);
    managerController.activateProfile(custom.profileId);
    await Future<void>.delayed(Duration.zero);
  });

  tearDownAll(() {
    File('$_outDir/manifest.tsv')
        .writeAsStringSync('${manifest.join('\n')}\n');
    // ignore: avoid_print
    print('M5-QA exceptions (${exceptions.length}):');
    for (final e in exceptions) {
      // ignore: avoid_print
      print('  $e');
    }
  });

  Future<void> shot(
    WidgetTester tester,
    String slug,
    Widget Function() build, {
    bool dark = false,
    double textScale = 1.0,
    String source = '',
    Future<void> Function(WidgetTester)? interact,
    void Function()? arrange,
    Size size = const Size(390, 844),
  }) async {
    arrange?.call();
    final label = textScale != 1.0
        ? '$slug-${textScale}x'
        : '$slug-${dark ? 'dark' : 'light'}';
    final key = GlobalKey();
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
            size: size, textScaler: TextScaler.linear(textScale)),
        // Boundary wraps the whole app so modal sheets/dialogs
        // (Navigator overlay) are captured too.
        child: RepaintBoundary(
          key: key,
          child: MaterialApp(
            theme: buildLightTheme(),
            darkTheme: buildDarkTheme(),
            themeMode: dark ? ThemeMode.dark : ThemeMode.light,
            debugShowCheckedModeBanner: false,
            home: Material(color: Colors.transparent, child: build()),
          ),
        ),
      ),
    );
    for (var i = 0; i < 45; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (interact != null) {
      await interact(tester);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }
    // Let real-async asset loads (exam desk) complete.
    await tester.runAsync(() => Future<void>.delayed(
        Duration(milliseconds: slug.contains('exam') ? 4000 : 300)));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final ex = tester.takeException();
    if (ex != null) exceptions.add('$label :: $ex');
    manifest.add('$label.png\t${dark ? 'dark' : 'light'}\t$textScale\t$source');
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$_outDir/$label.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
    });
    resetActivePalette();
  }

  List<FactTile> tiles() => buildStoryLayout(longStory, 'bn').tiles;

  Widget remember({bool classic = false, UiProfileController? c}) {
    SharedPreferences.setMockInitialValues(
        classic ? {RememberSection.presentationKey: 'classic'} : {});
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: RememberSection(
              tiles: tiles(), lang: 'bn', initiallyRevealed: true,
              uiController: c),
        ),
      ),
    );
  }

  final screens = <(String, Widget Function(), String)>[
    ('01-shell-home-tab', () => AppShell(state: state), 'tab shell, home'),
    ('02-home', () => HomeScreen(state: state), 'home sections'),
    ('03-practice-tab', () => PracticeScreen(state: state), 'practice hub'),
    ('04-exam-tab', () => ExamDeskScreen(state: state), 'exam desk'),
    ('05-words-tab', () => VocabularyLabScreen(state: state), 'vocabulary'),
    ('06-english', () => EnglishScreen(state: state), 'english hub'),
    ('07-story-detail',
        () => StoryDetailScreen(
            edition: edition, story: longStory, state: state),
        'longest headline story'),
    ('08-remember-mosaic', () => remember(), 'mosaic revealed'),
    ('09-remember-classic', () => remember(classic: true), 'classic cards'),
    ('10-quiz', () => QuizScreen(state: state), 'quiz runner'),
    ('11-flashcards', () => FlashcardScreen(state: state), 'flashcards'),
    ('12-revision', () => RevisionDeckScreen(state: state), 'revision deck'),
    ('13-word-detail',
        () => WordDetailScreen(edition: edition, word: word, state: state),
        'word detail'),
    ('14-search', () => SearchScreen(state: state), 'search'),
    ('15-library', () => LibraryScreen(state: state), 'library/editions'),
    ('16-topics-bangladesh',
        () => BangladeshTopicsScreen(state: state), 'topics BD'),
    ('17-topics-world', () => WorldExplorerScreen(state: state), 'world'),
    ('18-knowledge-index',
        () => KnowledgeMapScreen(
            edition: edition, story: longStory, state: state),
        'knowledge index-first'),
    ('19-profile-settings', () => ProfileScreen(state: state),
        'profile + settings'),
    ('20-profile-manager',
        () => ProfileManagerScreen(
            state: state, controller: managerController),
        'gallery: default+custom+imported'),
    ('21-onboarding',
        () => OnboardingScreen(state: state, onNext: () {}), 'onboarding'),
    ('22-goal-pick', () => GoalPickScreen(state: state, onDone: () {}),
        'goal pick'),
    ('23-all-news', () => AllNewsScreen(state: state), 'all news'),
    ('24-current-affairs', () => CurrentAffairsScreen(state: state),
        'current affairs'),
    ('25-splash-loading', () => SplashScreen(state: state), 'loading/splash'),
  ];

  group('m5 visual qa', () {
    for (final (slug, build, source) in screens) {
      testWidgets('$slug light',
          (t) async => shot(t, slug, build, source: source),
          skip: !_run);
      testWidgets('$slug dark',
          (t) async => shot(t, slug, build, dark: true, source: source),
          skip: !_run);
    }

    // Editors + preview (interaction shots).
    for (final dark in [false, true]) {
      testWidgets('26-profile-preview ${dark ? 'dark' : 'light'}',
          (t) async {
        await shot(
          t,
          '26-profile-preview',
          () => ProfileManagerScreen(
              state: state, controller: managerController),
          dark: dark,
          source: 'preview sheet (real Remember miniature)',
          interact: (tester) async {
            final preview = find.text('Preview');
            if (preview.evaluate().isNotEmpty) {
              await tester.tap(preview.first, warnIfMissed: false);
              for (var i = 0; i < 20; i++) {
                await tester.pump(const Duration(milliseconds: 100));
              }
            }
          },
        );
      }, skip: !_run);

      testWidgets('27-style-editor ${dark ? 'dark' : 'light'}', (t) async {
        final c = _qaController(MemoryDesignProfileStore());
        await c.ensureLoaded();
        await shot(
          t,
          '27-style-editor',
          () => RememberStyleEditorScreen(
              tiles: tiles(), lang: 'bn', controller: c),
          dark: dark,
          source: 'remember style editor, Bengali copy',
          size: const Size(390, 1400),
        );
      }, skip: !_run);

      testWidgets('28-home-layout-editor ${dark ? 'dark' : 'light'}',
          (t) async {
        final c = _qaController(MemoryDesignProfileStore());
        await c.ensureLoaded();
        await shot(
          t,
          '28-home-layout-editor',
          () => UiSectionEditorScreen(
            controller: c,
            screenId: 'home',
            labels: {
              for (final m in homeSectionMeta) m.nodeId: m.labelBn
            },
            hideableIds: {
              for (final m in homeSectionMeta)
                if (m.hideable) m.nodeId
            },
            swatches: nirjasStyleSwatchesFor('bn'),
            fontFamilies: nirjasStyleFonts,
            colorResolver: nirjasColorToken,
            styleCopy: const UiStyleEditorCopy.bengali(),
            copy: const UiEditorCopy(
              apply: 'প্রয়োগ করুন',
              style: 'রূপ',
              title: 'হোম লেআউট',
              hint: 'টেনে অংশগুলোর ক্রম বদলান।',
              reset: 'রিসেট',
              resetConfirmTitle: 'আগের লেআউটে ফিরবেন?',
              resetConfirmBody: 'হোম স্ক্রিন আগের সাজানো অবস্থায় ফিরে যাবে।',
              cancel: 'বাতিল',
              alwaysVisible: 'সবসময় দেখা যায়',
            ),
          ),
          dark: dark,
          source: 'home layout editor',
        );
      }, skip: !_run);
    }

    // States.
    for (final dark in [false, true]) {
      testWidgets('29-empty-state ${dark ? 'dark' : 'light'}', (t) async {
        await shot(
            t,
            '29-empty-state',
            () => Scaffold(
                body: Center(
                    child: NirjasEmptyState(
                        sentence: 'এখানে এখনো কিছু সংরক্ষণ করা হয়নি।',
                        actionLabel: 'খবর পড়ুন',
                        onAction: () {}))),
            dark: dark,
            source: 'NirjasEmptyState');
      }, skip: !_run);
      testWidgets('30-error-state ${dark ? 'dark' : 'light'}', (t) async {
        await shot(
            t,
            '30-error-state',
            () => Scaffold(
                body: Center(
                    child: NirjasErrorState(
                        whatHappened: 'সংস্করণটি লোড করা যায়নি।',
                        whatToDo: 'ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।',
                        actionLabel: 'আবার চেষ্টা করুন',
                        onAction: () {}))),
            dark: dark,
            source: 'NirjasErrorState');
      }, skip: !_run);
    }

    // Profile designs: customized palette home + imported profile
    // Remember (sanitized import activated in its own controller).
    testWidgets('31-home-customized-profile', (t) async {
      await shot(t, '31-home-customized-profile',
          () => HomeScreen(state: state),
          source: 'ink-cobalt palette (customized profile look)',
          arrange: () => setActivePaletteById('ink-cobalt'));
    }, skip: !_run);
    testWidgets('32-home-customized-profile dark', (t) async {
      await shot(t, '32-home-customized-profile',
          () => HomeScreen(state: state),
          dark: true,
          source: 'ink-cobalt dark',
          arrange: () => setActivePaletteById('ink-cobalt'));
    }, skip: !_run);
    testWidgets('33-remember-imported-profile', (t) async {
      final importedMeta = managerController.profileMetas
          .firstWhere((m) => m.name == 'Imported rose');
      final c = managerController;
      final wasActive = c.activeId;
      c.activateProfile(importedMeta.id);
      await shot(t, '33-remember-imported-profile',
          () => remember(c: c),
          source: 'imported profile active, Remember mosaic',
          arrange: () => setActivePaletteById('rose-pistachio'));
      c.activateProfile(wasActive);
    }, skip: !_run);

    // Font-scale samples.
    final scaleScreens = <(String, Widget Function())>[
      ('02-home', () => HomeScreen(state: state)),
      ('03-practice-tab', () => PracticeScreen(state: state)),
      ('07-story-detail',
          () => StoryDetailScreen(
              edition: edition, story: longStory, state: state)),
      ('10-quiz', () => QuizScreen(state: state)),
      ('19-profile-settings', () => ProfileScreen(state: state)),
      ('20-profile-manager',
          () => ProfileManagerScreen(
              state: state, controller: managerController)),
    ];
    for (final (slug, build) in scaleScreens) {
      for (final scale in [1.3, 2.0]) {
        testWidgets('$slug ${scale}x',
            (t) async => shot(t, slug, build,
                textScale: scale, source: 'font scale $scale'),
            skip: !_run);
      }
    }

    // Rudro's phone geometry (360dp) at 2.0x — the remember_box
    // harness reported a 19px right overflow here.
    for (final (slug, build) in <(String, Widget Function())>[
      ('34-home-360dp', () => HomeScreen(state: state)),
      ('35-profile-360dp', () => ProfileScreen(state: state)),
    ]) {
      testWidgets('$slug 2.0x', (t) async {
        await shot(t, slug, build,
            textScale: 2.0,
            size: const Size(360, 800),
            source: '360dp phone geometry, font scale 2.0');
      }, skip: !_run);
    }

    testWidgets('no exceptions across QA renders', (t) async {
      expect(exceptions, isEmpty,
          reason: exceptions.join('\n'));
    }, skip: !_run);
  });
}
