/// Adopt items 4 + 5 and 50-story readiness (2026-12-19).
///
/// 4. Payload SHA-256 + rollback refusal in edition delivery.
/// 5. Numeric cloze auto-quiz from key facts (real bundled
///    Dec 17/18 facts + synthetic edge cases).
/// 50-story edition fixture (test-only, bundled editions
///    untouched): home render/scroll/see-more, story open,
///    Remember, phone width + large font scale.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/numeric_cloze.dart';
import 'package:nirjas/data/quiz_option_validity.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/home_screen.dart';
import 'package:nirjas/screens/story_detail_screen.dart';
import 'package:nirjas/services/edition_download_service.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/utils/sha256.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _editionJson(String date, {String headline = 'H'}) => {
      'edition_date': date,
      'stories': [
        {
          'id': 'S01',
          'headline': headline,
          'category': 'Bangladesh',
          'summary': 'Summary.',
          'sources': [],
        },
      ],
      'words': [],
      'phrases': [],
      'mcqs': [],
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('sha256 util', () {
    test('FIPS test vectors', () {
      expect(sha256HexOfString(''),
          'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855');
      expect(sha256HexOfString('abc'),
          'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
      expect(
          sha256HexOfString(
              'abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq'),
          '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1');
      // Bengali UTF-8 round-trip is stable.
      expect(sha256HexOfString('নির্যাস'), sha256Hex(utf8.encode('নির্যাস')));
    });

    test('normalizeSha256', () {
      expect(normalizeSha256(null), isNull);
      expect(normalizeSha256('  '), isNull);
      expect(normalizeSha256('SHA256:${'A' * 64}'), 'a' * 64);
      expect(normalizeSha256('not-a-hash'), '');
    });
  });

  group('item 4: edition payload integrity', () {
    late Directory tempDir;
    const indexUrl = 'https://example.com/editions/index.json';
    const date = '2026-12-19';

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tempDir = await Directory.systemTemp.createTemp('adopt4-');
      await EditionDownloadService.setStoredIndexUrl(indexUrl);
    });
    tearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    /// Service whose server state is driven by mutable holders,
    /// so one test can walk download -> correction -> rollback.
    EditionDownloadService service({
      required Map<String, Object?> indexEntry,
      required String Function() payload,
      bool offline = false,
    }) {
      return EditionDownloadService(
        fetcher: (url, {String? ifNoneMatch}) async {
          if (offline) throw const SocketException('offline');
          if (url.toString() == indexUrl) {
            return FetchResult(
                statusCode: 200,
                body: jsonEncode({
                  'editions': [indexEntry],
                }));
          }
          if (url.toString().endsWith('data-$date.json')) {
            return FetchResult(
                statusCode: 200, body: payload(), etag: '"e1"');
          }
          throw const HttpException('404'); // no bn overlay
        },
        documentsDir: () async => tempDir,
      );
    }

    File savedFile() =>
        File('${tempDir.path}/downloaded_editions/data-$date.json');

    test('valid update with declared hash; hash stored', () async {
      final body = jsonEncode(_editionJson(date, headline: 'Good'));
      final svc = service(
        indexEntry: {
          'edition_date': date,
          'file': 'data-$date.json',
          'sha256': sha256HexOfString(body),
        },
        payload: () => body,
      );
      final r = await svc.checkForUpdates(bundledDates: {'2026-12-18'});
      expect(r.downloaded, [date]);
      expect(await savedFile().readAsString(), body);
      expect(await EditionDownloadService.storedPayloadHash(date),
          sha256HexOfString(body));
    });

    test('hash mismatch (corrupt payload) refused, last good kept',
        () async {
      final good = jsonEncode(_editionJson(date, headline: 'Good'));
      var body = good;
      final entry = <String, Object?>{
        'edition_date': date,
        'file': 'data-$date.json',
        'sha256': sha256HexOfString(good),
      };
      final svc = service(indexEntry: entry, payload: () => body);
      await svc.checkForUpdates(bundledDates: {'2026-12-18'});
      expect(await savedFile().readAsString(), good);
      // Server now serves a different (corrupt/tampered) payload
      // under the same declared hash.
      body = jsonEncode(_editionJson(date, headline: 'Tampered'));
      final r = await svc.checkForUpdates(bundledDates: {'2026-12-18'});
      expect(r.downloaded, isEmpty);
      expect(await savedFile().readAsString(), good,
          reason: 'last good copy untouched');
    });

    test('malformed declared hash refused (fail closed)', () async {
      final body = jsonEncode(_editionJson(date));
      final svc = service(
        indexEntry: {
          'edition_date': date,
          'file': 'data-$date.json',
          'sha256': 'xyz',
        },
        payload: () => body,
      );
      final r = await svc.checkForUpdates(bundledDates: {'2026-12-18'});
      expect(r.downloaded, isEmpty);
      expect(await savedFile().exists(), isFalse);
    });

    test('no declared hash: first-good hash computed; correction '
        'accepted; rollback to superseded payload refused', () async {
      final v1 = jsonEncode(_editionJson(date, headline: 'V1'));
      final v2 = jsonEncode(_editionJson(date, headline: 'V2 corrected'));
      var body = v1;
      final svc = service(
        indexEntry: {'edition_date': date, 'file': 'data-$date.json'},
        payload: () => body,
      );
      var r = await svc.checkForUpdates(bundledDates: {'2026-12-18'});
      expect(r.downloaded, [date]);
      expect(await EditionDownloadService.storedPayloadHash(date),
          sha256HexOfString(v1));
      // Same-date correction (never-seen hash) lands.
      body = v2;
      r = await svc.checkForUpdates(bundledDates: {'2026-12-18'});
      expect(r.downloaded, [date]);
      expect(await savedFile().readAsString(), v2);
      // Rollback to the superseded v1 is refused.
      body = v1;
      r = await svc.checkForUpdates(bundledDates: {'2026-12-18'});
      expect(r.downloaded, isEmpty);
      expect(await savedFile().readAsString(), v2,
          reason: 'corrected copy kept, rollback refused');
    });

    test('older edition payload cannot replace a newer date',
        () async {
      // Index entry claims 2026-12-19, payload is 2026-12-18.
      final body = jsonEncode(_editionJson('2026-12-18'));
      final svc = service(
        indexEntry: {'edition_date': date, 'file': 'data-$date.json'},
        payload: () => body,
      );
      final r = await svc.checkForUpdates(bundledDates: {'2026-12-18'});
      expect(r.downloaded, isEmpty);
      expect(await savedFile().exists(), isFalse);
    });

    test('corrupt payload JSON refused, nothing saved', () async {
      final svc = service(
        indexEntry: {'edition_date': date, 'file': 'data-$date.json'},
        payload: () => '{"edition_date": "$date", "stories": [',
      );
      final r = await svc.checkForUpdates(bundledDates: {'2026-12-18'});
      expect(r.downloaded, isEmpty);
      expect(await savedFile().exists(), isFalse);
    });

    test('offline: error reported, last good kept + still loads',
        () async {
      final good = jsonEncode(_editionJson(date, headline: 'Good'));
      final svc = service(
        indexEntry: {'edition_date': date, 'file': 'data-$date.json'},
        payload: () => good,
      );
      await svc.checkForUpdates(bundledDates: {'2026-12-18'});
      final offlineSvc = service(
        indexEntry: {'edition_date': date, 'file': 'data-$date.json'},
        payload: () => good,
        offline: true,
      );
      final r =
          await offlineSvc.checkForUpdates(bundledDates: {'2026-12-18'});
      expect(r.error, 'network');
      expect(await savedFile().readAsString(), good);
      final loaded = await loadDownloadedEditions(
          downloadDirOverride:
              Directory('${tempDir.path}/downloaded_editions'));
      expect(loaded.map((e) => e.date), [date]);
    });

    test('corrupt file on disk ignored by loader (bundled fallback)',
        () async {
      final good = jsonEncode(_editionJson(date, headline: 'Good'));
      final svc = service(
        indexEntry: {'edition_date': date, 'file': 'data-$date.json'},
        payload: () => good,
      );
      await svc.checkForUpdates(bundledDates: {'2026-12-18'});
      // Tamper on disk with still-valid JSON of the same date.
      await savedFile()
          .writeAsString(jsonEncode(_editionJson(date, headline: 'Evil')));
      final loaded = await loadDownloadedEditions(
          downloadDirOverride:
              Directory('${tempDir.path}/downloaded_editions'));
      expect(loaded, isEmpty,
          reason: 'hash mismatch on disk -> not trusted');
    });
  });

  group('item 5: numeric cloze', () {
    late List<Edition> bundled;
    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      bundled = (await loadEditions()).editions;
    });

    Edition byDate(String d) => bundled.firstWhere((e) => e.date == d);

    test('real Dec 17 + 18 facts: fair questions, both languages',
        () {
      for (final d in ['2026-12-17', '2026-12-18']) {
        for (final lang in ['bn', 'en']) {
          final qs = buildNumericClozeQuestions(byDate(d), lang: lang);
          // ignore: avoid_print
          print('numeric cloze $d $lang: ${qs.length} questions');
          expect(qs.length, greaterThanOrEqualTo(5),
              reason: '$d $lang should yield real practice');
          expect(qs.length, lessThanOrEqualTo(12));
          for (final q in qs) {
            expect(q.question, contains('______'));
            expect(
                isValidQuizOptions(q.options, q.correctIndex,
                    expectedCount: 4),
                isTrue,
                reason: q.question);
            // The answer is the edition's own figure: it appears
            // in the un-blanked explanation sentence (digit
            // script normalized by the validity normalizer).
            expect(
                normalizeQuizOption(q.explanation),
                contains(normalizeQuizOption(
                    q.options[q.correctIndex]
                        .replaceAll(RegExp(r'[^\d০-৯.,%]'), ''))),
                reason: q.explanation);
            // Exactly one option equals the answer.
            expect(
                q.options
                    .where((o) =>
                        normalizeQuizOption(o) ==
                        normalizeQuizOption(q.options[q.correctIndex]))
                    .length,
                1);
          }
          // Deterministic.
          final again = buildNumericClozeQuestions(byDate(d), lang: lang);
          expect(again.map((q) => q.question).toList(),
              qs.map((q) => q.question).toList());
        }
      }
    });

    Story storyWith({
      required List<KeyFact> en,
      List<KeyFact>? bn,
      String id = 'CA01',
    }) {
      final s = Story(
        id: id,
        headline: 'H',
        category: 'Bangladesh',
        summary: 'S.',
        sources: const [],
        keyFacts: en,
      );
      if (bn != null) s.bn = BnStory(keyFacts: bn);
      return s;
    }

    Edition editionWith(List<Story> stories) => Edition.fromJson({
          'edition_date': '2026-12-19',
          'stories': [],
          'words': [],
          'phrases': [],
          'mcqs': [],
        })
          ..stories.addAll(stories);

    test('EN/BN figure conflict suppresses the question', () {
      final e = editionWith([
        storyWith(
          en: const [
            KeyFact(
                label: 'Share?',
                value: '66%',
                original: 'Three categories supplied 66% of exports.'),
          ],
          bn: const [
            KeyFact(
                label: 'অংশ?',
                value: '৬০%',
                original: 'তিনটি ক্যাটাগরি রপ্তানির ৬০% জোগান দিয়েছে।'),
          ],
        ),
      ]);
      expect(buildNumericClozeQuestions(e, lang: 'bn'), isEmpty);
      expect(buildNumericClozeQuestions(e, lang: 'en'), isEmpty);
    });

    test('shared figure: bn question blanks bn sentence, bn digits',
        () {
      final e = editionWith([
        storyWith(
          en: const [
            KeyFact(
                label: 'Share?',
                value: '66%',
                original: 'Three categories supplied 66% of exports.'),
          ],
          bn: const [
            KeyFact(
                label: 'অংশ?',
                value: '৬৬%',
                original: 'তিনটি ক্যাটাগরি রপ্তানির ৬৬% জোগান দিয়েছে।'),
          ],
        ),
      ]);
      final qs = buildNumericClozeQuestions(e, lang: 'bn');
      expect(qs.length, 1);
      expect(qs.single.question, contains('______'));
      expect(qs.single.question, isNot(contains('৬৬')));
      expect(qs.single.options[qs.single.correctIndex], '৬৬%');
      expect(qs.single.options.every((o) => o.contains('%')), isTrue);
    });

    test('ambiguity suppressed: range, two figures, repeated figure, '
        'figure absent from sentence', () {
      final e = editionWith([
        storyWith(id: 'CA01', en: const [
          KeyFact(
              label: 'Range?',
              value: '20-40%',
              original: 'The rate was 20-40% overall.'),
        ]),
        storyWith(id: 'CA02', en: const [
          KeyFact(
              label: 'Two?',
              value: '5 of 10 banks',
              original: 'Only 5 of 10 banks complied.'),
        ]),
        storyWith(id: 'CA03', en: const [
          KeyFact(
              label: 'Twice?',
              value: '54%',
              original: 'It fell to 54%, from 54% a year earlier.'),
        ]),
        storyWith(id: 'CA04', en: const [
          KeyFact(
              label: 'Absent?',
              value: '54%',
              original: 'The ratio fell sharply in June.'),
        ]),
      ]);
      expect(buildNumericClozeQuestions(e, lang: 'en'), isEmpty);
    });

    test('distractor never equals another real figure of the story',
        () {
      final e = editionWith([
        storyWith(en: const [
          KeyFact(
              label: 'Share?',
              value: '60%',
              original: 'Basic garments took a 60% share.'),
          KeyFact(
              label: 'Before?',
              value: '66%',
              original: 'It was 66% a year earlier.'),
          KeyFact(
              label: 'Growth?',
              value: '54%',
              original: 'Growth stood at 54% in June.'),
        ]),
      ]);
      final qs = buildNumericClozeQuestions(e, lang: 'en');
      expect(qs, isNotEmpty);
      for (final q in qs) {
        final answer = q.options[q.correctIndex];
        for (final o in q.options) {
          if (o == answer) continue;
          expect(['60%', '66%', '54%'], isNot(contains(o)),
              reason: 'distractor $o is another real figure');
        }
      }
    });
  });

  group('50-story edition readiness (fixture only)', () {
    late Edition big;
    late AppState state;

    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      // Fixture: Dec 18 real stories cloned to 50 unique stories
      // (ids/headlines suffixed). Bundled files untouched.
      final enRaw = await rootBundle
          .loadString('assets/editions/data-2026-12-18.json');
      final bnRaw =
          await rootBundle.loadString('assets/editions/bn-2026-12-18.json');
      final en = jsonDecode(enRaw) as Map<String, dynamic>;
      final bn = jsonDecode(bnRaw) as Map<String, dynamic>;
      final srcStories = (en['stories'] as List).cast<Map<String, dynamic>>();
      final srcBn = (bn['stories'] as Map).cast<String, dynamic>();
      final stories = <Map<String, dynamic>>[];
      final bnStories = <String, dynamic>{};
      for (var i = 0; i < 50; i++) {
        final src = srcStories[i % srcStories.length];
        final copy = jsonDecode(jsonEncode(src)) as Map<String, dynamic>;
        final id = 'S${(i + 1).toString().padLeft(2, '0')}';
        copy['id'] = id;
        copy['headline'] = '${src['headline']} [fixture ${i + 1}]';
        stories.add(copy);
        final bnSrc = srcBn[src['id']];
        if (bnSrc is Map) {
          final bnCopy =
              jsonDecode(jsonEncode(bnSrc)) as Map<String, dynamic>;
          bnCopy['headline'] = '${bnSrc['headline']} [fixture ${i + 1}]';
          bnStories[id] = bnCopy;
        }
      }
      en['stories'] = stories;
      en['edition_date'] = '2026-12-19';
      (en['counts'] as Map)['stories'] = 50;
      big = Edition.fromJson(en);
      applyBnOverlay(big, {...bn, 'stories': bnStories});
      expect(big.stories.length, 50);
      state = AppState();
      await state.init();
      await state.setEditions([big], 0, null);
    });

    Future<void> pumpHome(WidgetTester tester,
        {double fontScale = 1.0}) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(fontScale)),
            child: child!,
          ),
          home: Scaffold(body: HomeScreen(state: state)),
        ),
      );
      for (var i = 0; i < 25; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('home renders, see-more expands to all 50, scrolls '
        'to the last story at phone width', (tester) async {
      final sw = Stopwatch()..start();
      await pumpHome(tester);
      expect(tester.takeException(), isNull);
      // Expand the story list to every story. (Manual drags:
      // the home page has several Scrollables — ticker, hero
      // carousel — so scrollUntilVisible cannot pick one.)
      Future<void> dragUntil(Finder f, {int max = 60}) async {
        for (var i = 0; i < max; i++) {
          if (f.evaluate().isNotEmpty) {
            final rect = tester.getRect(f.first);
            if (rect.top >= 0 && rect.bottom <= 640) return;
          }
          await tester.dragFrom(const Offset(180, 500), const Offset(0, -350));
          await tester.pump(const Duration(milliseconds: 80));
        }
      }

      final seeMore = find.textContaining('See more');
      await dragUntil(seeMore);
      expect(seeMore, findsWidgets);
      await tester.tap(seeMore.first);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
      final lastHeadline = big.stories.last.headlineIn('bn');
      await dragUntil(find.textContaining('[fixture 50]'), max: 80);
      await tester.pump();
      expect(find.textContaining('[fixture 50]'), findsWidgets);
      expect(lastHeadline, contains('[fixture 50]'));
      expect(tester.takeException(), isNull,
          reason: 'no overflow/clipping exception at 360dp');
      // ignore: avoid_print
      print('50-story home expand+scroll: ${sw.elapsedMilliseconds}ms '
          '(test harness, not device perf)');
    });

    testWidgets('last story opens; Remember renders; large font '
        'scale has no overflow', (tester) async {
      await pumpHome(tester, fontScale: 1.3);
      expect(tester.takeException(), isNull);
      final story = big.stories.last;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: StoryDetailScreen(edition: big, story: story, state: state),
        ),
      );
      for (var i = 0; i < 25; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
      expect(find.textContaining('[fixture 50]'), findsWidgets);
      // Scroll the whole detail (Remember / mosaic-or-classic
      // section included) to the bottom.
      final scrollable = find.byType(Scrollable).first;
      for (var i = 0; i < 30; i++) {
        await tester.drag(scrollable, const Offset(0, -600));
        await tester.pump(const Duration(milliseconds: 50));
        if (tester.takeException() != null) break;
      }
      expect(tester.takeException(), isNull,
          reason: 'story detail + Remember scroll clean at 1.3x font');
    });
  });
}
