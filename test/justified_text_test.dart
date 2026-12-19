/// Justified running text (Rudro 2026-11-28: "like MS Word justified").
///
/// Regression tests: genuine running paragraphs render with
/// [TextAlign.justify] — story précis / why-it-matters / one-liner /
/// full summary / exam Q→A, word definitions + examples + context
/// notes, MCQ explanations — while list items (bullets) stay
/// left-aligned. Also captures the renders the justification is
/// verified from (light / dark / 200% text) into
/// ~/workspace/goals/sarangsho-plus-engine-and-reader/files/neobrutalist-reskin/
/// as justified-*.png — read them yourself before reporting.
///
/// Run: flutter test test/justified_text_test.dart
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/story_layout.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/explanation_screen.dart';
import 'package:nirjas/screens/story_detail_screen.dart';
import 'package:nirjas/screens/word_detail_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_links.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _outDir =
    '/home/hatch/workspace/goals/sarangsho-plus-engine-and-reader/files/neobrutalist-reskin';

late AppState sharedState;
late Edition firstEdition;
late Story firstStory;
late Mcq firstMcq;
late VocabWord firstWord;

/// First story carrying a learning-module precis (the first bundled
/// story has no module).
late Edition precisEdition;
late Story precisStory;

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

Future<void> _pump(WidgetTester tester, {int steps = 40}) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Digits are Bengali-converted in Bengali UI, so matching ignores
/// all digits on both sides.
String _stripDigits(String s) =>
    s.replaceAll(RegExp(r'[0-9০-৯]'), '');

/// All [Text] widgets whose data contains the (digit-stripped)
/// prefix of [raw]. A paragraph string can also appear in a
/// short-value display (e.g. a fact tile), so callers assert on the
/// justified one rather than assuming the first match is the
/// paragraph.
List<Text> _textsContaining(WidgetTester t, String raw, {int prefix = 30}) {
  final clean = _stripDigits(raw.trim());
  final needle =
      clean.substring(0, clean.length < prefix ? clean.length : prefix);
  final found = find.byWidgetPredicate(
    (w) => w is Text && w.data != null && _stripDigits(w.data!).contains(needle),
  );
  expect(found, findsWidgets, reason: 'no Text contains: $needle');
  return found.evaluate().map((e) => e.widget as Text).toList();
}

/// Asserts at least one [Text] containing [raw] is justified.
void _expectJustified(WidgetTester t, String raw, String reason) {
  final matches = _textsContaining(t, raw);
  expect(
    matches.any((w) => w.textAlign == TextAlign.justify),
    isTrue,
    reason: '$reason — ${matches.length} Text(s) contain it, none justified',
  );
}

/// The first [RichText] whose plain text contains the prefix of [raw].
RichText _richTextContaining(WidgetTester t, String raw, {int prefix = 30}) {
  final clean = _stripDigits(raw.trim());
  final needle = clean.substring(0, clean.length < prefix ? clean.length : prefix);
  final found = find.byWidgetPredicate(
    (w) => w is RichText && _stripDigits(w.text.toPlainText()).contains(needle),
  );
  expect(found, findsWidgets, reason: 'no RichText contains: $needle');
  return found.evaluate().first.widget as RichText;
}

Future<void> _pumpScreen(
  WidgetTester tester,
  Widget screen, {
  bool dark = false,
  double textScale = 1.0,
  GlobalKey? boundaryKey,
}) async {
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
        home: boundaryKey == null
            ? screen
            : RepaintBoundary(
                key: boundaryKey,
                child: Material(color: Colors.transparent, child: screen),
              ),
      ),
    ),
  );
  await _pump(tester);
}

Future<void> _pumpDeep(
  WidgetTester tester, {
  bool dark = false,
  double textScale = 1.0,
  GlobalKey? boundaryKey,
}) async {
  sharedState.setReadingTier('detailed');
  addTearDown(() => sharedState.setReadingTier('2min'));
  await _pumpScreen(
    tester,
    StoryDetailScreen(
      edition: firstEdition,
      story: firstStory,
      state: sharedState,
    ),
    dark: dark,
    textScale: textScale,
    boundaryKey: boundaryKey,
  );
}

/// Taps an accordion header by its title text.
Future<void> _tapSection(WidgetTester tester, String title) async {
  await tester.ensureVisible(find.text(title).first);
  await tester.tap(find.text(title).first);
  await _pump(tester, steps: 10);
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
    );
    await sharedState.setLang('bn');
    firstEdition = result.editions.first;
    firstStory = firstEdition.stories.first;
    firstMcq = firstEdition.mcqs.first;
    firstWord = firstEdition.words.first;
    outer:
    for (final e in result.editions) {
      for (final s in e.stories) {
        final ns = s.learningModule?.newsSummary;
        if (ns != null && ns.trim().isNotEmpty) {
          precisEdition = e;
          precisStory = s;
          break outer;
        }
      }
    }
  });

  group('justified paragraphs', () {
    testWidgets('story lead: one-liner is justified', (t) async {
      final layout = buildStoryLayout(firstStory, 'bn');
      await _pumpDeep(t);
      expect(layout.oneLiner.trim(), isNotEmpty,
          reason: 'fixture story needs a one-liner to test');
      _expectJustified(t, layout.oneLiner, 'one-liner');
      expect(t.takeException(), isNull);
    });

    testWidgets('deep accordion: why-it-matters is justified', (t) async {
      final layout = buildStoryLayout(firstStory, 'bn');
      await _pumpDeep(t);
      expect(layout.whySentence, isNotNull,
          reason: 'fixture story needs a why sentence to test');
      await _tapSection(t, 'কেন গুরুত্বপূর্ণ');
      _expectJustified(t, layout.whySentence!, 'why sentence');
      expect(t.takeException(), isNull);
    });

    testWidgets('deep accordion: full summary LinkedText is justified',
        (t) async {
      final layout = buildStoryLayout(firstStory, 'bn');
      await _pumpDeep(t);
      expect(layout.fullSummary.trim(), isNotEmpty,
          reason: 'fixture story needs a full summary to test');
      await _tapSection(t, 'পুরো সারাংশ ও সূত্র দেখুন');
      final linked = find.byType(LinkedText);
      expect(linked, findsOneWidget, reason: 'full summary is the only linked paragraph open');
      final widget = linked.evaluate().first.widget as LinkedText;
      expect(widget.textAlign, TextAlign.justify, reason: 'full summary');
      // The rendered RichText carries the same alignment.
      final rich = _richTextContaining(t, layout.fullSummary);
      expect(rich.textAlign, TextAlign.justify, reason: 'full summary RichText');
      expect(t.takeException(), isNull);
    });

    testWidgets('deep accordion: exam Q&A rows are justified', (t) async {
      final layout = buildStoryLayout(firstStory, 'bn');
      await _pumpDeep(t);
      expect(layout.qa, isNotEmpty,
          reason: 'fixture story needs exam Q&A to test');
      await _tapSection(t, 'পরীক্ষায় যেভাবে আসে');
      _expectJustified(t, layout.qa.first.question, 'Q&A question');
      _expectJustified(t, layout.qa.first.answer, 'Q&A answer');
      expect(t.takeException(), isNull);
    });

    testWidgets('deep accordion: precis is justified', (t) async {
      // The first bundled story has no learning module; use the
      // first story that carries a precis.
      final precis = precisStory.learningModule!.newsSummary!;
      expect(precis.trim(), isNotEmpty,
          reason: 'fixture needs a story with a precis to test');
      sharedState.setReadingTier('detailed');
      addTearDown(() => sharedState.setReadingTier('2min'));
      await _pumpScreen(
        t,
        StoryDetailScreen(
          edition: precisEdition,
          story: precisStory,
          state: sharedState,
        ),
      );
      await _tapSection(t, 'পরীক্ষার প্রস্তুতি');
      _expectJustified(t, precis, 'precis');
      expect(t.takeException(), isNull);
    });

    testWidgets('bullets stay left-aligned (list items)', (t) async {
      final layout = buildStoryLayout(firstStory, 'bn');
      await _pumpDeep(t);
      expect(layout.bullets, isNotEmpty,
          reason: 'fixture story needs bullets to test');
      await _tapSection(t, 'কী ঘটেছে');
      final linked = find.byType(LinkedText);
      expect(linked, findsWidgets, reason: 'bullets render as LinkedText');
      for (final e in linked.evaluate()) {
        final widget = e.widget as LinkedText;
        expect(widget.textAlign, TextAlign.start,
            reason: 'bullet rows stay left-aligned');
      }
      expect(t.takeException(), isNull);
    });

    testWidgets('word detail: definition, example and context note are justified',
        (t) async {
      await _pumpScreen(
        t,
        WordDetailScreen(
          edition: firstEdition,
          word: firstWord,
          state: sharedState,
        ),
      );
      if ((firstWord.englishDefinition ?? '').trim().isNotEmpty) {
        _expectJustified(t, firstWord.englishDefinition!, 'definition');
      }
      if ((firstWord.example ?? '').trim().isNotEmpty) {
        final example =
            find.byKey(const ValueKey('word-example')).evaluate().first.widget
                as RichText;
        expect(example.textAlign, TextAlign.justify, reason: 'example');
      }
      if ((firstWord.contextNote ?? '').trim().isNotEmpty) {
        final note = _richTextContaining(t, firstWord.contextNote!);
        expect(note.textAlign, TextAlign.justify, reason: 'context note');
      }
      expect(t.takeException(), isNull);
    });

    testWidgets('explanation screen: question and explanation are justified',
        (t) async {
      await _pumpScreen(
        t,
        ExplanationScreen(
          edition: firstEdition,
          mcq: firstMcq,
          state: sharedState,
        ),
      );
      _expectJustified(t, firstMcq.questionIn('bn'), 'MCQ question');
      final explanation = firstMcq.explanationIn('bn');
      expect(explanation != null && explanation.trim().isNotEmpty, isTrue,
          reason: 'fixture MCQ needs an explanation to test');
      _expectJustified(t, explanation!, 'explanation');
      expect(t.takeException(), isNull);
    });
  });

  group('justified renders', () {
    Future<void> captureStory(
      WidgetTester tester,
      String name, {
      bool dark = false,
      double textScale = 1.0,
    }) async {
      final key = GlobalKey();
      await _pumpDeep(tester,
          dark: dark, textScale: textScale, boundaryKey: key);
      // Open the justified paragraph sections so the capture shows
      // them: why-it-matters + full summary, scrolled to the top.
      for (final title in ['কেন গুরুত্বপূর্ণ', 'পুরো সারাংশ ও সূত্র দেখুন']) {
        final found = find.text(title);
        if (found.evaluate().isEmpty) continue;
        await tester.ensureVisible(found.first);
        await _pump(tester, steps: 5);
        await tester.tap(found.first);
        await _pump(tester, steps: 5);
      }
      await Scrollable.ensureVisible(
        tester.element(find.text('কেন গুরুত্বপূর্ণ').first),
        alignment: 0.0,
      );
      await _pump(tester, steps: 5);
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2.0);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('$_outDir/$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
      });
    }

    Future<void> captureScreen(
      WidgetTester tester,
      String name,
      Widget screen, {
      bool dark = false,
      double textScale = 1.0,
    }) async {
      final key = GlobalKey();
      await _pumpScreen(tester, screen,
          dark: dark, textScale: textScale, boundaryKey: key);
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2.0);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('$_outDir/$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
      });
    }

    testWidgets('justified story light', (t) async {
      await captureStory(t, 'justified-story-light');
    });
    testWidgets('justified story dark', (t) async {
      await captureStory(t, 'justified-story-dark', dark: true);
    });
    testWidgets('justified story 200pct', (t) async {
      await captureStory(t, 'justified-story-200pct', textScale: 2.0);
    });
    testWidgets('justified words light', (t) async {
      await captureScreen(
        t,
        'justified-words-light',
        WordDetailScreen(
          edition: firstEdition,
          word: firstWord,
          state: sharedState,
        ),
      );
    });
    testWidgets('justified words 200pct', (t) async {
      await captureScreen(
        t,
        'justified-words-200pct',
        WordDetailScreen(
          edition: firstEdition,
          word: firstWord,
          state: sharedState,
        ),
        textScale: 2.0,
      );
    });
    testWidgets('justified explanation light', (t) async {
      await captureScreen(
        t,
        'justified-explanation-light',
        ExplanationScreen(
          edition: firstEdition,
          mcq: firstMcq,
          state: sharedState,
        ),
      );
    });
  });
}
