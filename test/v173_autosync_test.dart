/// v1.7.3 auto-sync (2026-12-21): coordinator single-flight /
/// throttle / morning window / backoff / low-data plan, index-ETag
/// fast path, notify-only discovery, deferred apply, due-review
/// count on Today, arrival notice, low-data banner placeholder,
/// morning-check Dhaka arithmetic.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/story_detail_screen.dart';
import 'package:nirjas/services/edition_download_service.dart';
import 'package:nirjas/services/low_data_service.dart';
import 'package:nirjas/services/morning_check_service.dart';
import 'package:nirjas/services/sync_coordinator.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/home_sections.dart';
import 'package:nirjas/widgets/new_edition_notice.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _editionJson(String date) => {
      'edition_date': date,
      'stories': [
        {
          'id': 'S01',
          'headline': 'Headline $date',
          'category': 'Bangladesh',
          'summary': 'Summary.',
          'sources': [],
        },
      ],
      'words': [],
      'phrases': [],
      'mcqs': [],
    };

Edition _edition(String date) => Edition.fromJson(_editionJson(date));

Widget _wrap(Widget child, {bool dark = false}) => MaterialApp(
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('coordinator', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('concurrent triggers join one check (single-flight)', () async {
      var calls = 0;
      final gate = Completer<void>();
      final coord = SyncCoordinator(runner: (plan) async {
        calls++;
        await gate.future;
        return const EditionDownloadResult();
      });
      final a = coord.sync(reason: SyncReason.resume);
      final b = coord.sync(reason: SyncReason.periodic);
      final c = coord.sync(reason: SyncReason.pullRefresh);
      gate.complete();
      await Future.wait([a, b, c]);
      expect(calls, 1);
    });

    test('automatic throttled 15 min, manual always runs', () async {
      var now = DateTime.utc(2026, 12, 21, 12); // 18:00 Dhaka
      var calls = 0;
      final coord = SyncCoordinator(
        now: () => now,
        newestHeldDate: () => '2026-12-21',
        runner: (plan) async {
          calls++;
          return const EditionDownloadResult();
        },
      );
      expect(await coord.sync(reason: SyncReason.resume), isNotNull);
      now = now.add(const Duration(minutes: 10));
      expect(await coord.sync(reason: SyncReason.resume), isNull);
      expect(calls, 1);
      expect(await coord.sync(reason: SyncReason.pullRefresh), isNotNull);
      expect(calls, 2);
      now = now.add(const Duration(minutes: 16));
      expect(await coord.sync(reason: SyncReason.periodic), isNotNull);
      expect(calls, 3);
    });

    test('morning window: 5-min throttle while today missing', () async {
      // 03:00 UTC = 09:00 Dhaka, newest held is yesterday.
      var now = DateTime.utc(2026, 12, 21, 3);
      var calls = 0;
      final coord = SyncCoordinator(
        now: () => now,
        newestHeldDate: () => '2026-12-20',
        runner: (plan) async {
          calls++;
          return const EditionDownloadResult();
        },
      );
      await coord.sync(reason: SyncReason.resume);
      now = now.add(const Duration(minutes: 3));
      expect(await coord.sync(reason: SyncReason.periodic), isNull);
      now = now.add(const Duration(minutes: 3)); // 6 min after attempt
      expect(await coord.sync(reason: SyncReason.periodic), isNotNull);
      expect(calls, 2);
      // Once today is held the window closes.
      expect(
        SyncCoordinator.inMorningWindow(now, '2026-12-21'),
        isFalse,
      );
      expect(
        SyncCoordinator.throttleFor(
            instant: now,
            newestHeld: '2026-12-20',
            consecutiveFailures: 0),
        const Duration(minutes: 5),
      );
    });

    test('failure backoff doubles and caps at 60', () {
      final instant = DateTime.utc(2026, 12, 21, 12);
      Duration t(int f) => SyncCoordinator.throttleFor(
          instant: instant, newestHeld: '2026-12-21', consecutiveFailures: f);
      expect(t(0), const Duration(minutes: 15));
      expect(t(1), const Duration(minutes: 30));
      expect(t(2), const Duration(minutes: 60));
      expect(t(5), const Duration(minutes: 60));
    });

    test('fast path after first full walk of the day; low-data plan',
        () async {
      final now = DateTime.utc(2026, 12, 21, 12);
      SharedPreferences.setMockInitialValues({
        SyncCoordinator.kLastFullWalkDay: '2026-12-21',
      });
      final plans = <SyncPlan>[];
      final coord = SyncCoordinator(
        now: () => now,
        lowDataOn: () async => true,
        newestHeldDate: () => '2026-12-21',
        runner: (plan) async {
          plans.add(plan);
          return const EditionDownloadResult();
        },
      );
      await coord.sync(reason: SyncReason.resume);
      expect(plans.single.fastPath, isTrue);
      expect(plans.single.downloadNew, isFalse); // low-data automatic
      await coord.sync(reason: SyncReason.manualProfile);
      expect(plans.last.fastPath, isFalse);
      expect(plans.last.downloadNew, isTrue); // manual unchanged
    });

    test('first automatic check of a day full-walks', () async {
      final plans = <SyncPlan>[];
      final coord = SyncCoordinator(
        now: () => DateTime.utc(2026, 12, 21, 12),
        runner: (plan) async {
          plans.add(plan);
          return const EditionDownloadResult();
        },
      );
      await coord.sync(reason: SyncReason.periodic);
      expect(plans.single.fastPath, isFalse);
    });
  });

  group('index-ETag fast path + notify-only', () {
    late Directory tmp;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tmp = await Directory.systemTemp.createTemp('nirjas_v173');
    });
    tearDown(() async {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });

    test('304 on index = one conditional request, nothing else fetched',
        () async {
      final fetches = <String>[];
      String? sentEtag;
      final service = EditionDownloadService(
        documentsDir: () async => tmp,
        fetcher: (url, {ifNoneMatch}) async {
          fetches.add(url.path);
          if (url.path.endsWith('index.json')) {
            sentEtag = ifNoneMatch;
            if (ifNoneMatch == '"idx1"') {
              return const FetchResult(statusCode: 304, body: '');
            }
            return FetchResult(
              statusCode: 200,
              etag: '"idx1"',
              body: jsonEncode({
                'editions': [
                  {
                    'edition_date': '2026-12-21',
                    'file': 'data-2026-12-21.json',
                  },
                ],
              }),
            );
          }
          if (url.path.contains('bn-')) {
            return const FetchResult(statusCode: 404, body: '');
          }
          return FetchResult(
              statusCode: 200, body: jsonEncode(_editionJson('2026-12-21')));
        },
      );
      final first =
          await service.checkForUpdates(bundledDates: {'2026-12-21'});
      expect(first.ok, isTrue);
      fetches.clear();
      final second = await service.checkForUpdates(
          bundledDates: {'2026-12-21'}, fastPath: true);
      expect(second.unchangedFastPath, isTrue);
      expect(second.newestRemoteDate, '2026-12-21');
      expect(sentEtag, '"idx1"');
      expect(fetches.length, 1); // index only — no ~100 edition GETs
    });

    test('notify-only discovers newer, downloads nothing', () async {
      var editionFetches = 0;
      final service = EditionDownloadService(
        documentsDir: () async => tmp,
        fetcher: (url, {ifNoneMatch}) async {
          if (url.path.endsWith('index.json')) {
            return FetchResult(
              statusCode: 200,
              etag: '"idx2"',
              body: jsonEncode({
                'editions': [
                  {
                    'edition_date': '2026-12-20',
                    'file': 'data-2026-12-20.json',
                  },
                  {
                    'edition_date': '2026-12-21',
                    'file': 'data-2026-12-21.json',
                  },
                ],
              }),
            );
          }
          editionFetches++;
          return FetchResult(
              statusCode: 200, body: jsonEncode(_editionJson('2026-12-21')));
        },
      );
      final result = await service.checkForUpdates(
          bundledDates: {'2026-12-20'}, downloadNew: false);
      expect(result.availableNewer, ['2026-12-21']);
      expect(result.downloaded, isEmpty);
      expect(editionFetches, 0);
      // Notify-only must not mark the index seen: a following
      // fast-path check still gets a 200 walk, not a 304 past the
      // undownloaded edition.
      final walk = await service.checkForUpdates(
          bundledDates: {'2026-12-20'}, fastPath: true);
      expect(walk.unchangedFastPath, isFalse);
      expect(walk.downloaded, contains('2026-12-21'));
    });
  });

  group('deferred apply + selection', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('autoSelectNewest false keeps browsing an older edition',
        () async {
      final state = AppState();
      await state.init();
      await state.setEditions([_edition('2026-12-20')], 0, null);
      await state.selectEdition('2026-12-20');
      await state.setEditions(
        [_edition('2026-12-21'), _edition('2026-12-20')],
        0,
        null,
        autoSelectNewest: false,
      );
      expect(state.selectedEditionDate, '2026-12-20');
      expect(state.editions.first.date, '2026-12-21');
    });

    test('deferred load applies on return, Read selects newest', () async {
      final state = AppState();
      await state.init();
      await state.setEditions([_edition('2026-12-20')], 0, null);
      state.deferEditionLoad(PendingEditionLoad(
        editions: [_edition('2026-12-21'), _edition('2026-12-20')],
        correctConsecutive: 0,
        correctRule: null,
        bundledDates: const {'2026-12-20'},
      ));
      // Still on yesterday until applied — reader not yanked.
      expect(state.editions.first.date, '2026-12-20');
      await state.applyPendingEditionLoad();
      expect(state.editions.first.date, '2026-12-21');
      expect(state.selectedEditionDate, '2026-12-20');
    });
  });

  group('due-review count on Today', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('mission progress carries the unified due count', () async {
      final state = AppState();
      await state.init();
      final edition = _edition('2026-12-21');
      await state.setEditions([edition], 0, null);
      await state.recordMissedStudyCard(
        editionDate: '2026-12-21',
        storyId: 'S01',
        headline: 'Headline',
        question: 'প্রশ্ন?',
        answer: 'উত্তর।',
        lang: 'bn',
      );
      expect(state.dueReviewCount, greaterThanOrEqualTo(1));
      final progress = HomeMissionProgress.of(state, edition);
      expect(progress.dueReviewCount, state.dueReviewCount);
      expect(progress.revisionDone, isFalse);
      expect(homeTickerText(state, edition, progress),
          contains('Due review: ${progress.dueReviewCount}'));
    });

    testWidgets('mission card shows due count + start entry (dark)',
        (t) async {
      final state = AppState();
      await state.init();
      final edition = _edition('2026-12-21');
      await state.setEditions([edition], 0, null);
      await state.recordMissedStudyCard(
        editionDate: '2026-12-21',
        storyId: 'S01',
        headline: 'Headline',
        question: 'প্রশ্ন?',
        answer: 'উত্তর।',
        lang: 'bn',
      );
      var step = -1;
      await t.pumpWidget(_wrap(
        HomeTodayMissionCard(
          state: state,
          edition: edition,
          progress: HomeMissionProgress.of(state, edition),
          onStepTap: (i) => step = i,
        ),
        dark: true,
      ));
      expect(find.byKey(const ValueKey('today-due-review')), findsOneWidget);
      expect(find.textContaining('Due review today:'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('today-due-review')));
      expect(step, 3);
    });
  });

  group('arrival notice + low-data', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    testWidgets('notice shows Bengali, dismisses, never navigates',
        (t) async {
      final state = AppState();
      await state.init();
      state.showNewEditionNotice('2026-12-21', needsDownload: true);
      await t.pumpWidget(_wrap(NewEditionNotice(state: state), dark: true));
      expect(find.text('আজকের সংবাদপত্র এসেছে'), findsOneWidget);
      expect(find.text('পড়ুন'), findsOneWidget);
      expect(find.textContaining('কম ডেটা মোড'), findsOneWidget);
      await t.tap(find.byIcon(Icons.close));
      await t.pump();
      expect(state.newEditionNoticeDate, isNull);
    });

    test('low-data toggle persists through the service', () async {
      await LowDataService.instance.setLowData(true);
      expect(LowDataService.instance.isLowData, isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(LowDataService.prefsKey), isTrue);
      await LowDataService.instance.setLowData(false);
      expect(LowDataService.instance.isLowData, isFalse);
    });

    testWidgets('low-data story: tap-to-load placeholder, no image fetch',
        (t) async {
      await LowDataService.instance.setLowData(true);
      final state = AppState();
      await state.init();
      final edition = Edition.fromJson({
        'edition_date': '2026-12-21',
        'stories': [
          {
            'id': 'S01',
            'headline': 'Headline',
            'category': 'Bangladesh',
            'summary': 'Summary sentence one. Sentence two here.',
            'why_it_matters': 'Why this matters for the exam.',
            'exam_facts': 'Old fact one; Old fact two.',
            'exam_qa': [
              {'q': 'Question?', 'a': 'Answer.'},
            ],
            'one_liner': 'One liner.',
            'what_happened': ['Bullet one.', 'Bullet two.'],
            'key_facts': [
              {'label': 'Fact', 'value': '৫০০ কোটি টাকা'},
            ],
            'sources': [],
            'image_url': 'https://example.org/banner.jpg',
          },
        ],
        'words': [],
        'phrases': [],
        'mcqs': [],
      });
      await state.setEditions([edition], 0, null);
      await t.pumpWidget(MaterialApp(
        theme: buildDarkTheme(),
        home: StoryDetailScreen(
            edition: edition, story: edition.stories.first, state: state),
      ));
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(find.byKey(const ValueKey('banner-tap-to-load')), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      await LowDataService.instance.setLowData(false);
    });
  });

  group('morning check Dhaka arithmetic', () {
    test('next 08:15 Dhaka across timezones and boundaries', () {
      // 2026-12-21 00:00 UTC = 06:00 Dhaka -> today 08:15 Dhaka.
      expect(
        MorningCheckService.nextMorningCheckUtc(DateTime.utc(2026, 12, 21)),
        DateTime.utc(2026, 12, 21, 2, 15),
      );
      // 03:00 UTC = 09:00 Dhaka, past 08:15 -> tomorrow.
      expect(
        MorningCheckService.nextMorningCheckUtc(
            DateTime.utc(2026, 12, 21, 3)),
        DateTime.utc(2026, 12, 22, 2, 15),
      );
      // Month boundary: 2026-12-31 20:00 UTC = 2027-01-01 02:00 Dhaka.
      expect(
        MorningCheckService.nextMorningCheckUtc(
            DateTime.utc(2026, 12, 31, 20)),
        DateTime.utc(2027, 1, 1, 2, 15),
      );
    });
  });
}
