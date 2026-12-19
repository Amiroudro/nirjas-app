/// Headword capitalisation (B) and word-list row fixes (C), in the
/// neo-brutalist Words section (reference, Rudro 2026-11-26 23:30).
///
/// (B) Every displayed headword is Title Case — detail headline,
/// lists, Vocabulary Lab, Revision Deck, search results, quiz
/// options/answers, related-word chips, linked synonym chips,
/// word-of-the-day, word trail — through the one existing
/// [titleCase] in lib/data/word_display.dart. Data stays lowercase
/// in JSON; all matching stays case-insensitive; example sentences
/// are NEVER capitalised — only the standalone headword display.
///
/// (C) A long headword never breaks mid-word (FittedBox shrinks it
/// onto one line); the Bengali meaning gets two full lines before
/// ellipsising; the POS tag sits clear of the word column.
///
/// Edition data is loaded once in setUpAll (real async). Each test
/// gets a fresh AppState so SRS marks never leak between tests.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/word_display.dart';
import 'package:nirjas/data/word_index.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/english_screen.dart';
import 'package:nirjas/screens/word_detail_screen.dart';
import 'package:nirjas/services/tts_service.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/highlight_text.dart';
import 'package:nirjas/widgets/nirjas_components.dart';
import 'package:shared_preferences/shared_preferences.dart';

late List<Edition> allEditions;

Edition edition(String date) =>
    allEditions.firstWhere((e) => e.date == date);

VocabWord wordIn(String date, String headword) =>
    edition(date).words.firstWhere((w) => w.headword == headword);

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

class FakeTts implements WordTts {
  @override
  Future<bool> speak(String text) async => true;
  @override
  Future<void> stop() async {}
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    final result = await loadEditions();
    allEditions = result.editions;
  });

  group('titleCase (unit)', () {
    test('capitalises each word, lowercases the rest', () {
      expect(titleCase('provocation'), 'Provocation');
      expect(titleCase('exchange rate'), 'Exchange Rate');
      expect(titleCase('undeterred'), 'Undeterred');
      expect(titleCase('PROVOCATION'), 'Provocation');
      expect(titleCase(''), '');
      // Surrounding whitespace is preserved (callers trim first;
      // WordIndex.normalize trims before lookup).
      expect(titleCase('  protectionism  '), '  Protectionism  ');
    });

    test('every bundled headword title-cases to an uppercase initial',
        () {
      var checked = 0;
      for (final ed in allEditions) {
        for (final word in [...ed.words, ...ed.revisionWords]) {
          final hw = word.headword;
          if (hw.isEmpty) continue;
          final titled = titleCase(hw);
          expect(
            titled[0],
            titled[0].toUpperCase(),
            reason: '$hw must display with an uppercase initial',
          );
          checked++;
        }
      }
      // 520 main + 130 revision entries across the bundle.
      expect(checked, 650);
    });

    test('case-insensitive matching still works on the capitalised form',
        () {
      final index = WordIndex.fromEditions(allEditions);
      for (final hw in ['provocation', 'transparency', 'accountability']) {
        expect(index.lookup(titleCase(hw))?.word.headword, hw);
        expect(index.lookup(hw.toUpperCase())?.word.headword, hw);
      }
    });

    test('example sentences keep their original case', () {
      // The stored sentence is never rewritten: a sentence that
      // contains its headword contains it in the stored (lowercase)
      // form, and titleCase(headword) differs from it.
      final word = wordIn('2026-11-01', 'transparency');
      expect(word.example, isNotNull);
      expect(word.example!, contains(word.headword));
      expect(titleCase(word.headword), isNot(word.headword));
      var withHeadword = 0;
      var keptCase = 0;
      for (final ed in allEditions) {
        for (final w in ed.words) {
          final sentence = w.example;
          if (sentence == null || sentence.isEmpty) continue;
          if (!sentence.toLowerCase().contains(w.headword.toLowerCase())) {
            continue;
          }
          withHeadword++;
          // The headword appears in its stored case — or capitalised
          // only because it starts the sentence, or in full caps
          // (a quoted headline inside the raw source text). The
          // sentence itself is never rewritten to Title Case.
          final capFirst = w.headword.isEmpty
              ? w.headword
              : w.headword[0].toUpperCase() + w.headword.substring(1);
          if (sentence.contains(w.headword) ||
              sentence.contains(capFirst) ||
              sentence.contains(w.headword.toUpperCase())) {
            keptCase++;
          }
        }
      }
      expect(withHeadword, greaterThan(100));
      expect(keptCase, withHeadword);
    });
  });

  group('HighlightText with a Title Case headword (widget)', () {
    testWidgets('a lowercase query still highlights the capitalised text',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: HighlightText(text: 'Provocation', query: 'provoc'),
          ),
        ),
      );
      await tester.pump();
      final rich = tester.widget<RichText>(find.byType(RichText));
      final root = rich.text as TextSpan;
      final highlighted = (root.children ?? const <InlineSpan>[])
          .whereType<TextSpan>()
          .where((s) => s.style?.fontWeight == FontWeight.w700)
          .toList();
      expect(highlighted, isNotEmpty);
      expect(highlighted.first.text, 'Provoc');
      expect(tester.takeException(), isNull);
    });
  });

  group('brutal words list (widget)', () {
    testWidgets(
        'long headwords never split mid-word; meanings get two lines',
        (tester) async {
      final state = await freshState();
      final ed = edition('2026-11-26');
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: EditionWordsScreen(edition: ed, state: state),
        ),
      );
      await _pump(tester);

      // Reference header lines (Bengali mode): 'যোগ করা শব্দ' +
      // '২০ / ২০' + the full date.
      expect(find.text('যোগ করা শব্দ'), findsOneWidget);
      expect(find.text('২০ / ২০'), findsOneWidget);
      expect(find.text('২৬ নভেম্বর ২০২৬'), findsWidgets);
      // The row may sit below the fold: drag the list until it is
      // built (ListView.builder only builds visible rows).
      // scrollUntilVisible is NOT used here: it throws 'Too many
      // elements' on this screen even though the row renders once
      // (verified by counting after manual drags).
      const rowKey = const ValueKey('word-row:protectionism');
      for (var i = 0;
          i < 5 && find.byKey(rowKey).evaluate().isEmpty;
          i++) {
        await tester.drag(
          find.byType(ListView).first,
          const Offset(0, -300),
        );
        await _pump(tester);
      }
      // The long headword renders Title Case, on one line, inside a
      // FittedBox that shrinks it instead of splitting it mid-word.
      expect(
        find.byKey(const ValueKey('word-row:protectionism')),
        findsOneWidget,
      );
      expect(find.text('Protectionism'), findsWidgets);
      expect(
        find.descendant(
          of: find.byKey(
            const ValueKey('word-row:protectionism'),
          ),
          matching: find.byType(FittedBox),
        ),
        findsOneWidget,
      );
      expect(find.text('Postponement'), findsWidgets);
      // The Bengali meaning shows in full (two lines before any
      // ellipsis) and the POS tag sits on the right.
      final meaning = tester.widget<Text>(
        find.text('সংরক্ষণবাদ; দেশীয় শিল্প রক্ষার নীতি').first,
      );
      expect(meaning.maxLines, 2);
      expect(meaning.overflow, TextOverflow.ellipsis);
      expect(find.text('বিশেষ্য'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping a row opens its word detail page',
        (tester) async {
      final state = await freshState();
      final ed = edition('2026-11-26');
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: EditionWordsScreen(edition: ed, state: state),
        ),
      );
      await _pump(tester);

      // Drag the list until the row is built (see the note in the
      // test above: no scrollUntilVisible on this screen).
      const rowKey = const ValueKey('word-row:protectionism');
      for (var i = 0;
          i < 5 && find.byKey(rowKey).evaluate().isEmpty;
          i++) {
        await tester.drag(
          find.byType(ListView).first,
          const Offset(0, -300),
        );
        await _pump(tester);
      }
      await tester.tap(find.byKey(rowKey));
      await _pump(tester);
      expect(find.text('সংরক্ষণবাদ; দেশীয় শিল্প রক্ষার নীতি'),
          findsOneWidget);
      expect(find.text('যোগ করা হয়েছে'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('word detail sections (widget)', () {
    testWidgets(
        'MEANING block, DETAILS rows, YOUR PROGRESS, ADDED ON all render',
        (tester) async {
      final state = await freshState();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: WordDetailScreen(
            edition: edition('2026-11-01'),
            word: wordIn('2026-11-01', 'transparency'),
            state: state,
            tts: FakeTts(),
          ),
        ),
      );
      await _pump(tester);

      // Title Case headline; the Bengali meaning sits in the
      // guide-token MEANING block (NirjasBlock, sage fill).
      expect(find.text('Transparency'), findsOneWidget);
      expect(find.text('স্বচ্ছতা; জবাবদিহির স্পষ্টতা'), findsOneWidget);
      expect(find.byType(NirjasBlock), findsWidgets);
      expect(find.text('বাংলা অর্থ'), findsOneWidget);
      expect(find.text('বিস্তারিত'), findsOneWidget);
      expect(find.text('সমার্থক শব্দ'), findsOneWidget);
      expect(find.text('আপনার অগ্রগতি'), findsOneWidget);
      expect(find.text('যোগ করা হয়েছে'), findsOneWidget);
      expect(find.text('১ নভেম্বর ২০২৬'), findsWidgets);
      // The example sentence keeps its lowercase headword — it is
      // not capitalised inside the sentence.
      final sentenceRich = tester.widget<RichText>(
        find.byKey(const ValueKey('word-example')),
      );
      final sentencePlain = sentenceRich.text.toPlainText();
      expect(
        sentencePlain,
        contains('greater transparency in future examinations'),
      );
      expect(sentencePlain, contains('transparency'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a fresh word shows 0 correct and 0 wrong in a row',
        (tester) async {
      final state = await freshState();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: WordDetailScreen(
            edition: edition('2026-11-01'),
            word: wordIn('2026-11-01', 'transparency'),
            state: state,
            tts: FakeTts(),
          ),
        ),
      );
      await _pump(tester);

      // YOUR PROGRESS boxes (fresh word, never answered): both 0,
      // as in the reference design — Bengali digits in Bengali mode
      // (phase4 storyDigits fix, 2026-11-27); this test pins bn.
      expect(find.text('০'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}
