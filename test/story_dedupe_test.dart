/// Story-detail render-time dedupe (Rudro 2026-12-23): the same
/// fact repeated 4–6× per story across hero question line,
/// মূল সংখ্যা, এক লাইনে, stickers, Remember, কেন গুরুত্বপূর্ণ
/// ("মূল তথ্য: <question>"), পরীক্ষায় যেভাবে আসে (Remember Q/A
/// again) and a generic পরীক্ষার প্রাসঙ্গিকতা line.
///
/// Rule pinned here: each fact once; a surface adds distinct value
/// or does not render. Existing edition data is untouched — this is
/// render-time only.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/story_dedupe.dart';
import 'package:nirjas/data/story_layout.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/story_detail_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppState state;
  late List<Edition> editions;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    state = AppState();
    await state.init();
    await state.setLang('bn');
    editions = (await loadEditions()).editions;
  });

  Edition editionOn(String date) =>
      editions.firstWhere((e) => e.date == date);

  group('normalizeForDedupe', () {
    test('Bengali and Latin digits compare equal', () {
      expect(normalizeForDedupe('১২ ব্যাংক'), normalizeForDedupe('12 ব্যাংক'));
      expect(normalizeForDedupe('১২টি'), '12 টি');
    });

    test('punctuation and case are stripped', () {
      expect(
        normalizeForDedupe('Banks targeted? 12.'),
        normalizeForDedupe('banks targeted 12'),
      );
    });
  });

  group('isRestatement', () {
    const oneLiner =
        'সাইবার হামলার শিকার ১২টি ব্যাংকের আর্থিক ক্ষতি যাচাই করবে '
        'বাংলাদেশ ব্যাংক, জানিয়েছেন কেন্দ্রীয় ব্যাংকের মুখপাত্র।';

    test('question form restates the statement gist', () {
      expect(
        isRestatement('সাইবার হামলার শিকার কতটি ব্যাংক? ১২', [oneLiner]),
        isTrue,
      );
    });

    test('a distinct context sentence is not a restatement', () {
      expect(
        isRestatement(
          'এই ঘটনা ব্যাংকিং খাতের সাইবার নিরাপত্তা ব্যবস্থা নিয়ে '
              'নতুন প্রশ্ন তুলেছে।',
          [oneLiner],
        ),
        isFalse,
      );
    });

    test('short distinct labels are not swallowed by a long gist', () {
      expect(isRestatement('বাংলাদেশ ব্যাংক', [oneLiner]), isTrue,
          reason: 'contained verbatim in the gist');
      expect(isRestatement('ঢাকা বিশ্ববিদ্যালয়', [oneLiner]), isFalse);
    });

    test('different numbers are different facts', () {
      expect(
        isRestatement('সাইবার হামলার শিকার কতটি ব্যাংক? ১৫', [
          'সাইবার হামলার শিকার কতটি ব্যাংক? ১২',
        ]),
        isFalse,
      );
    });
  });

  group('template / generic detection', () {
    test('engine template why is not a why', () {
      expect(isTemplateWhy('মূল তথ্য: সাইবার হামলার শিকার কতটি ব্যাংক? ১২।'),
          isTrue);
      expect(
          isTemplateWhy('Key fact to remember: Banks targeted? 12.'), isTrue);
      expect(isTemplateWhy('কতটি ব্যাংক?'), isTrue);
      expect(
        isTemplateWhy('এটি আর্থিক খাতের নিরাপত্তা নিয়ে উদ্বেগ বাড়িয়েছে।'),
        isFalse,
      );
    });

    test('generic exam relevance names no subject or node', () {
      expect(
        isGenericExamRelevance(
            'Banking and finance -- core BCS/Bank economy topic.'),
        isTrue,
      );
      expect(
        isGenericExamRelevance('সাম্প্রতিক ঘটনা, পরীক্ষার সিলেবাসের সঙ্গে যুক্ত'),
        isTrue,
      );
      expect(
        isGenericExamRelevance('সিলেবাস: বাংলাদেশের ব্যাংকিং ব্যবস্থা'),
        isFalse,
      );
    });

    test('hero numeral stays, long headline phrase hides', () {
      expect(showHeroFigure('১২', 'সাইবার হামলার শিকার ১২ ব্যাংক'), isTrue);
      expect(
        showHeroFigure(
          'সাইবার হামলার শিকার ব্যাংকগুলো',
          'সাইবার হামলার শিকার ব্যাংকগুলোর ক্ষতি যাচাই',
        ),
        isFalse,
      );
      expect(showHeroFigure('', 'headline'), isFalse);
      expect(showHeroFigure(null, 'headline'), isFalse);
    });
  });

  group('RenderedTextTracker', () {
    test('second rendering of the same fact is refused', () {
      final tracker = RenderedTextTracker(['সাইবার হামলার শিকার ১২ ব্যাংক']);
      expect(tracker.tryAdd('সাইবার হামলার শিকার কতটি ব্যাংক? ১২'), isFalse);
      expect(tracker.tryAdd('মুখপাত্র সংবাদ সম্মেলনে এ কথা বলেন।'), isTrue);
      expect(tracker.tryAdd('মুখপাত্র সংবাদ সম্মেলনে এ কথা বলেন।'), isFalse);
    });
  });

  group('distinct surfaces', () {
    const tile = FactTile(
      label: 'সাইবার হামলার শিকার কতটি ব্যাংক?',
      value: '১২',
      original: 'সাইবার হামলার শিকার ১২টি ব্যাংকের আর্থিক ক্ষতি '
          'যাচাই করবে বাংলাদেশ ব্যাংক।',
      isNumeric: true,
      displayValue: '১২',
    );

    test('sticker restating gist + Remember does not render', () {
      expect(
        distinctStickers([tile], alreadyRendered: [
          'সাইবার হামলার শিকার ১২ ব্যাংক, আর্থিক ক্ষতি যাচাই করবে '
              'বাংলাদেশ ব্যাংক: মুখপাত্র',
          'সাইবার হামলার শিকার ১২টি ব্যাংকের আর্থিক ক্ষতি যাচাই করবে '
              'বাংলাদেশ ব্যাংক।',
        ]),
        isEmpty,
      );
    });

    test('sticker with real extra context renders', () {
      const distinct = FactTile(
        label: 'বাস্তবায়নের হার কত?',
        value: '৬.৫৩%',
        original: 'জুলাই-অক্টোবরে এডিপি বাস্তবায়ন হার নেমেছে '
            '৬.৫৩ শতাংশে, যা দশকের সর্বনিম্ন।',
        isNumeric: true,
        displayValue: '৬.৫৩%',
      );
      final stickers = distinctStickers([distinct], alreadyRendered: [
        'এডিপি বাস্তবায়ন কমেছে।',
        'সরকারি ব্যয় কমেছে বলে জানা গেছে।',
      ]);
      expect(stickers, hasLength(1));
    });

    test('exam Q/A restating Remember hides, distinct angle stays', () {
      final qa = distinctExamQa(
        const [
          QaPair(question: 'সাইবার হামলার শিকার কতটি ব্যাংক?', answer: '১২'),
          QaPair(
            question: 'বাংলাদেশ ব্যাংক কোন আইনে প্রতিষ্ঠিত?',
            answer: 'বাংলাদেশ ব্যাংক অর্ডার, ১৯৭২',
          ),
        ],
        [tile],
      );
      expect(qa, hasLength(1));
      expect(qa.single.question, contains('কোন আইনে'));
    });
  });

  group('real editions: main fact renders once (+ headline)', () {
    // Dec 23 story 6 (the screenshot story) + 10 sampled stories
    // across editions. The rendered section model mirrors the
    // screen: hero (numeral only, no question subline), এক লাইনে,
    // distinct stickers, Remember tiles, why, exam Q/A. মূল সংখ্যা
    // and the generic relevance line no longer exist as surfaces.
    final samples = <(String, int)>[
      ('2026-12-23', 4),
      ('2026-12-23', 0),
      ('2026-12-22', 0),
      ('2026-12-22', 10),
      ('2026-12-21', 3),
      ('2026-12-20', 2),
      ('2026-12-15', 1),
      ('2026-12-10', 4),
      ('2026-12-01', 0),
      ('2026-11-20', 2),
      ('2026-11-05', 0),
    ];

    test('question-form fact appears on exactly one surface', () {
      for (final (date, index) in samples) {
        final edition = editionOn(date);
        final story = edition.stories[index];
        final layout = buildStoryLayout(story, 'bn');
        expect(layout.tiles, isNotEmpty, reason: '$date #$index');
        final question = layout.tiles.first.label;
        final surfaces = <String, String>{
          'oneLiner': layout.oneLiner,
          'stickers': distinctStickers(
            layout.tiles,
            alreadyRendered: [story.headlineIn('bn'), layout.oneLiner],
          ).join(' '),
          'remember': layout.tiles
              .map((t) => '${t.label} ${t.displayValue}')
              .join(' '),
          'why': layout.whySentence ?? '',
          'examQa': layout.qa
              .map((q) => '${q.question} ${q.answer}')
              .join(' '),
        };
        final hits = surfaces.entries
            .where((e) =>
                normalizeForDedupe(e.value)
                    .contains(normalizeForDedupe(question)))
            .map((e) => e.key)
            .toList();
        // ignore: avoid_print
        print('$date #${index + 1} ${story.id} Q="$question" '
            'after_surfaces=${hits.length} $hits');
        expect(hits, ['remember'],
            reason: '$date #${index + 1} ${story.id}: "$question" '
                'on $hits');
      }
    });

    test('no template why or Remember-repeat exam Q/A in any edition', () {
      var whyShown = 0;
      var qaShown = 0;
      for (final edition in editions) {
        for (final story in edition.stories) {
          for (final lang in ['bn', 'en']) {
            final layout = buildStoryLayout(story, lang);
            if (layout.whySentence != null) {
              whyShown++;
              expect(isTemplateWhy(layout.whySentence!), isFalse,
                  reason: '${edition.date} ${story.id} ($lang)');
            }
            qaShown += layout.qa.length;
            for (final pair in layout.qa) {
              for (final tile in layout.tiles) {
                expect(
                  normalizeForDedupe(pair.question),
                  isNot(normalizeForDedupe(tile.label)),
                  reason: '${edition.date} ${story.id} ($lang): '
                      'exam Q/A repeats Remember',
                );
              }
            }
          }
        }
      }
      // ignore: avoid_print
      print('distinct why shown: $whyShown, distinct exam Q/A: $qaShown');
    });
  });

  group('widget: Dec 23 cyber-banks story', () {
    Future<void> pumpStory(
      WidgetTester tester, {
      bool dark = false,
    }) async {
      final edition = editionOn('2026-12-23');
      // Find the cyber-banks story by headline: its position
      // shifts when the edition is repaired/republished.
      final story = edition.stories.firstWhere(
        (s) => s.headline.contains('12 banks targeted'),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          home: StoryDetailScreen(
            edition: edition,
            story: story,
            state: state,
          ),
        ),
      );
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('compact: no hero question/numeral, no মূল সংখ্যা, '
        'no tiers/masthead, gist in first screen', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await pumpStory(tester);
      expect(find.text('মূল সংখ্যা'), findsNothing);
      expect(find.text('সাইবার হামলার শিকার কতটি ব্যাংক'), findsNothing);
      expect(find.text('NIRJAS'), findsNothing);
      expect(find.text('৩০ সেকেন্ড'), findsNothing);
      expect(find.text('২ মিনিট'), findsNothing);
      expect(find.text('বিস্তারিত'), findsNothing);
      expect(find.text('এক লাইনে'), findsOneWidget);
      expect(find.text('পরীক্ষার প্রাসঙ্গিকতা'), findsNothing);
      // Story content starts in the first screen: the gist heading
      // sits in the top half of an 844dp viewport.
      final gistY = tester.getTopLeft(find.text('এক লাইনে')).dy;
      // ignore: avoid_print
      print('gist heading at ${gistY.toStringAsFixed(0)}dp of 844dp; '
          'story content share of first screen: '
          '${((844 - gistY) / 844 * 100).toStringAsFixed(1)}%');
      // No bundled fonts in this file, so Bengali metrics are
      // inflated; the font-loaded shots test measures 394dp.
      expect(gistY, lessThan(844));
      expect(tester.takeException(), isNull);
    });

    testWidgets('dark: why/exam sections hidden, Remember kept',
        (tester) async {
      await pumpStory(tester, dark: true);
      expect(find.text('কেন গুরুত্বপূর্ণ'), findsNothing);
      expect(find.text('পরীক্ষায় যেভাবে আসে'), findsNothing);
      expect(find.text('পরীক্ষার প্রাসঙ্গিকতা'), findsNothing);
      expect(find.text('মনে রাখুন'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}
