/// UI Directions + Addendum tests (2026-11-26): the full upgrade contract.
/// - Enriched bundle counts (timelines, maps, prompts, case challenges).
/// - Guide §4 palette: terracotta accent #B5452B with WCAG contrast >= 4.5:1
///   (the old deep-teal primary was superseded by the renovation guide).
/// - Syllabus weights + fact ledger + exam notices from data files.
/// - Review ladder (1/7/30), Mistake Bank (3-in-a-row), readiness.
/// - Widget tests: one article page (30s keeps deep content), living
///   timeline + What-changed, knowledge map toggle, mission, Exam Desk.
/// No test touches the network. Guide palette 2026-11-27 (Phase 1):
/// primary is terracotta, not deep teal.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/story_layout.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/event_timeline_screen.dart';
import 'package:nirjas/screens/exam_desk_screen.dart';
import 'package:nirjas/screens/home_screen.dart';
import 'package:nirjas/screens/knowledge_data_screen.dart';
import 'package:nirjas/screens/story_detail_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/nirjas_components.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<String> _readAsset(String path) async {
  try {
    return await rootBundle.loadString(path);
  } catch (_) {
    return File(path).readAsStringSync();
  }
}

Future<List<Map<String, dynamic>>> _loadBundledEditions() async {
  final out = <Map<String, dynamic>>[];
  for (var day = 17; day <= 26; day++) {
    final raw = await _readAsset(
        'assets/editions/data-2026-11-${day.toString().padLeft(2, '0')}.json');
    out.add(jsonDecode(raw) as Map<String, dynamic>);
  }
  return out;
}

double _luminance(Color c) {
  double f(double x) {
    return x <= 0.03928
        ? x / 12.92
        : math.pow((x + 0.055) / 1.055, 2.4) as double;
  }

  return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
}

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  test('enriched bundle: timelines, maps, prompts, case challenges', () async {
    final editions = await _loadBundledEditions();
    var stories = 0;
    var events = 0;
    var multi = 0;
    var anchor = 0;
    var prompts = 0;
    var challenges = 0;
    var mapsThin = 0;
    var nodesNoDetail = 0;
    for (final edition in editions) {
      final challengesJson = edition['case_challenges'] as List? ?? const [];
      challenges += challengesJson.length;
      for (final rawStory in edition['stories'] as List) {
        final story =
            Story.fromJson(Map<String, dynamic>.from(rawStory as Map));
        stories++;
        final tl = story.timeline;
        events += tl.length;
        if (tl.length >= 2) {
          multi++;
        } else {
          anchor++;
        }
        prompts += story.connectionPrompts.length;
        for (final p in story.connectionPrompts) {
          expect(p.pathNodeIds.length, inInclusiveRange(2, 3),
              reason: story.id);
          expect(p.explanationBn.isNotEmpty, isTrue, reason: story.id);
        }
        final km = story.knowledgeMap;
        expect(km, isNotNull, reason: story.id);
        if (km!.nodes.length < 5) mapsThin++;
        for (final n in km.nodes) {
          if (n.detailBn == null || n.detailBn!.isEmpty) nodesNoDetail++;
        }
      }
      for (final raw in challengesJson) {
        final c = CaseChallenge.fromJson(Map<String, dynamic>.from(raw as Map));
        expect(c.options.length, 4, reason: c.id);
        expect(c.correctIndex, inInclusiveRange(0, 3), reason: c.id);
        expect(c.factsBn.isNotEmpty, isTrue, reason: c.id);
        expect(c.sourceUrl, isNotNull, reason: c.id);
        expect(c.sourceUrl, startsWith('http'), reason: c.id);
      }
    }
    expect(stories, 142);
    expect(events, 817);
    expect(multi, 119);
    expect(anchor, 23);
    expect(prompts, 142);
    expect(challenges, 24);
    expect(mapsThin, 0);
    expect(nodesNoDetail, 2);
  });

  test('palette: Figma-kit pink accent fill, black text, contrast >= 4.5:1',
      () {
    // Neobrutalist reskin 2026-11-28: the old terracotta accent
    // (#B5452B, used as TEXT) is gone. The kit accent #FF5C8D is a
    // FILL-only colour — pink text on cream is 2.93:1, so it is
    // never used as text; fills take black text ([onAccent]).
    // Accent TEXT is Primary Dark on light, yellow on dark.
    expect(AppColors.accent, const Color(0xFFFF5C8D));
    expect(AppColors.darkAccent, const Color(0xFFFF5C8D));
    expect(
      _contrast(AppColors.accent, AppColors.onAccent),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrast(AppColors.darkAccent, AppColors.darkOnAccent),
      greaterThanOrEqualTo(4.5),
    );
    expect(AppColors.primaryFor(Brightness.light), AppColors.primaryDark);
    expect(AppColors.primaryFor(Brightness.dark), AppColors.primaryDark);
    expect(AppColors.accentFor(Brightness.light), AppColors.primaryDark);
    expect(AppColors.accentFor(Brightness.dark), AppColors.sand);
  });

  test('syllabus weights: two labelled tables, totals 200, viva 100', () async {
    final raw = await _readAsset('assets/syllabus-weights.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final tables = (decoded['tables'] as List)
        .map((t) =>
            SyllabusWeights.fromJson(Map<String, dynamic>.from(t as Map)))
        .toList();
    expect(tables.length, 2);
    for (final t in tables) {
      expect(t.totalMarks, 200, reason: t.cycle);
      expect(t.vivaMarks, 100, reason: t.cycle);
      expect(t.vivaMarks, isNot(200), reason: t.cycle);
      expect(t.subjects.fold<int>(0, (s, x) => s + x.marks), 200,
          reason: t.cycle);
    }
    final general = tables.firstWhere((t) => t.track == 'general');
    expect(general.cycle, contains('50th'));
    final special =
        tables.firstWhere((t) => t.track == 'special-medical-dental');
    expect(special.cycle, contains('51st'));
    expect(special.subjects.firstWhere((s) => s.id == 'medical-dental').marks,
        100);
  });

  test('fact ledger: constitution has 17 amendments, not 26', () async {
    final raw = await _readAsset('assets/fact-ledger.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final entries = (decoded['entries'] as List)
        .map((e) =>
            FactLedgerEntry.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final amendments =
        entries.firstWhere((e) => e.id == 'const-amendments-count');
    expect(amendments.claimBn, contains('১৭টি'));
    expect(amendments.claimBn, isNot(contains('২৬')));
    expect(amendments.claimEn, isNot(contains('26')));
    expect(amendments.volatile, isTrue);
    expect(amendments.reviewBy, isNotNull);
    expect(amendments.sourceUrl, startsWith('http'));
  });

  test('exam notices: real BPSC notices with dates and PDF links', () async {
    final raw = await _readAsset('assets/exam-notices.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final notices = (decoded['notices'] as List)
        .map((n) => ExamNotice.fromJson(Map<String, dynamic>.from(n as Map)))
        .toList();
    expect(notices.length, greaterThanOrEqualTo(3));
    for (final n in notices) {
      expect(n.issuer, contains('BPSC'));
      expect(n.publishedDate, isNotNull, reason: n.id);
      expect(n.pdfUrl, isNotNull, reason: n.id);
      expect(n.pdfUrl, startsWith('http'), reason: n.id);
    }
  });

  test('review ladder: medium +7d, easy +30d, wrong +1d', () async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState();
    await state.init();
    final now = DateTime(2026, 11, 26);
    await state.recordReviewAnswer('w1',
        kind: 'word', correct: true, difficulty: 'medium', now: now);
    expect(state.reviewSchedule['w1']!.stage, 1);
    expect(state.reviewSchedule['w1']!.due, '2026-12-03');
    await state.recordReviewAnswer('w2',
        kind: 'word', correct: true, difficulty: 'easy', now: now);
    expect(state.reviewSchedule['w2']!.stage, 2);
    expect(state.reviewSchedule['w2']!.due, '2026-12-26');
    await state.recordReviewAnswer('w3',
        kind: 'word', correct: false, now: now);
    expect(state.reviewSchedule['w3']!.stage, 0);
    expect(state.reviewSchedule['w3']!.due, '2026-11-27');
    // w3 is due tomorrow, not today.
    expect(state.dueReviewQueue(now: now).any((i) => i.key == 'w3'), isFalse);
    expect(
        state
            .dueReviewQueue(now: DateTime(2026, 11, 27))
            .any((i) => i.key == 'w3'),
        isTrue);
  });

  test('mistake bank: 3 correct in a row clears, wrong resets', () async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState();
    await state.init();
    final m = Mistake(
      editionDate: '2026-11-26',
      mcqNo: 1,
      question: 'Q?',
      chosen: 'B',
      correct: 'A',
      explanation: 'E',
      section: 'Current Affairs',
    );
    await state.addMistakes([m]);
    expect(state.mistakeStreak(m), 0);
    await state.recordMistakeAnswer(m, true);
    await state.recordMistakeAnswer(m, true);
    expect(state.mistakeStreak(m), 2);
    await state.recordMistakeAnswer(m, false);
    expect(state.mistakeStreak(m), 0);
    await state.recordMistakeAnswer(m, true);
    await state.recordMistakeAnswer(m, true);
    await state.recordMistakeAnswer(m, true);
    expect(
        state.mistakes.any((e) => state.mistakeKey(e) == state.mistakeKey(m)),
        isFalse);
    expect(state.mistakesClearedCount, 1);
  });

  test('readiness: empty before any quiz, null mastery, no 200 viva', () async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState();
    await state.init();
    expect(state.readinessScore, isNull);
    expect(state.weakestHighValueTopic, isNull);
    expect(state.examTrack, 'bcs-general');
  });

  group('article page: one page, 30s keeps deep content', () {
    late AppState widgetState;
    late Edition widgetEdition;
    late Story garment;
    late List<SyllabusWeights> deskTables;
    late List<ExamNotice> deskNotices;
    late List<PastPaperQuestion> deskPapers;

    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      widgetState = AppState();
      await widgetState.init();
      // English is now the app default (Rudro 2026-11-26 23:23); these
      // tests assert the Bengali UI, so pin Bengali explicitly.
      widgetState.lang = 'bn';
      final result = await loadEditions();
      await widgetState.setEditions(
        result.editions,
        result.correctConsecutive,
        result.correctRule,
      );
      widgetEdition =
          widgetState.editions.firstWhere((e) => e.date == '2026-11-26');
      garment = widgetEdition.stories.firstWhere((s) => s.id == 'CA02');
      // Exam Desk data, parsed here (setUpAll, real async) and passed
      // in — the screen's own asset reads do not drain inside a
      // testWidgets body after the editions were loaded in setUpAll.
      final weightsJson =
          jsonDecode(await _readAsset('assets/syllabus-weights.json'))
              as Map<String, dynamic>;
      deskTables = (weightsJson['tables'] as List)
          .map((t) =>
              SyllabusWeights.fromJson(Map<String, dynamic>.from(t as Map)))
          .toList();
      final noticesJson =
          jsonDecode(await _readAsset('assets/exam-notices.json'))
              as Map<String, dynamic>;
      deskNotices = (noticesJson['notices'] as List)
          .map((n) => ExamNotice.fromJson(Map<String, dynamic>.from(n as Map)))
          .toList();
      final papersJson =
          jsonDecode(await _readAsset('assets/past-paper-bank.json'))
              as Map<String, dynamic>;
      deskPapers = (papersJson['questions'] as List)
          .map((q) =>
              PastPaperQuestion.fromJson(Map<String, dynamic>.from(q as Map)))
          .where((q) => (q.sourceUrl ?? '').isNotEmpty)
          .toList();
    });

    testWidgets('compact view shows the summary AND the deep sections',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        home: StoryDetailScreen(
          edition: widgetEdition,
          story: garment,
          state: widgetState,
          initialDepth: ReadingDepth.quick,
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      // Length tiers removed 2026-12-23.
      expect(find.text('৩০ সেকেন্ড'), findsNothing);
      expect(find.text('বিস্তারিত'), findsNothing);
      // Deep content is present on the SAME page in the 30s view:
      // timeline + knowledge-map sections are listed, not hidden.
      expect(find.text('ঘটনার সময়রেখা'), findsWidgets);
      expect(find.text('জ্ঞান মানচিত্র'), findsWidgets);
      // Generic exam-relevance badge hides (2026-12-23): only a
      // specific syllabus/node angle renders it.
      expect(find.text('পরীক্ষার প্রাসঙ্গিকতা'), findsNothing);
      expect(find.text('প্রমাণ দেখুন'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('timeline screen: rail + What-changed button', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        home: EventTimelineScreen(
            edition: widgetEdition, story: garment, state: widgetState),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('ঘটনার সময়রেখা'), findsOneWidget);
      expect(find.text('কী বদলেছে?'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('knowledge map: map/list toggle + Learn the connection',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        home: KnowledgeMapScreen(
            edition: widgetEdition, story: garment, state: widgetState),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('জ্ঞান মানচিত্র'), findsOneWidget);
      expect(find.text('মানচিত্র'), findsWidgets);
      // M4 index-first: সূচি is the default view, মানচিত্র optional.
      expect(find.text('সূচি'), findsWidgets);
      // The prompts section sits below the fold in a lazy ListView —
      // scroll until it is visible. A fixed drag is brittle here: the
      // map canvas height varies with the node layout (the
      // no-overlap fix made the sample map ~340px -> ~497px tall),
      // so a fixed 1400px drag no longer reaches the section.
      await tester.scrollUntilVisible(find.text('সংযোগ শিখুন'), 500);
      expect(find.text('সংযোগ শিখুন'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('home: Today mission + syllabus map', (tester) async {
      // HomeScreen is tab content (no Scaffold of its own) — wrap it,
      // as main.dart does, so InkResponse/ActionChip find Material.
      await tester.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(body: HomeScreen(state: widgetState)),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      // Home is a CustomScrollView (slivers), not a ListView: the
      // mission card sits below the hero, outside the 600px test
      // viewport, and slivers build lazily — a single drag does
      // not reliably bring it into the tree. Scroll until it is
      // visible instead. The scrollable must be named: the hero
      // carousel (2026-11-29) is a PageView with internally
      // scrolling cards, so find.byType(Scrollable) now matches
      // several scrollables and scrollUntilVisible cannot pick one.
      // .first is the Home CustomScrollView's own Scrollable: it is
      // the ancestor of the carousel's, so it comes first in tree
      // order. (find.byType(CustomScrollView) does not work here —
      // CustomScrollView builds a Scrollable, it is not one.)
      await tester.scrollUntilVisible(
        find.text('আজকের মিশন'),
        500,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('আজকের মিশন'), findsOneWidget);
      // No em dash (renovation guide §: no em dashes anywhere):
      // the subtitle joins the two sentences with a দাঁড়ি.
      expect(
          find.text('২০ মিনিটের দৈনিক পরিকল্পনা। আজকের মিশনই সেই পরিকল্পনা।'),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('exam desk: title + official notices section', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        home: ExamDeskScreen(
          state: widgetState,
          tables: deskTables,
          notices: deskNotices,
          pastPapers: deskPapers,
        ),
      ));
      // Only the track/target-date prefs load is async now; pump
      // until the ListView lands.
      for (var i = 0; i < 10 && find.byType(ListView).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('পরীক্ষা ডেস্ক'), findsOneWidget);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
      await tester.pump(const Duration(milliseconds: 100));
      // Section title + the chip on each verified notice card.
      expect(find.text('সরকারি বিজ্ঞপ্তি'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });

  group('fact tiles + এক লাইনে gist + bottom bar (Rudro 2026-11-26)', () {
    late AppState tileState;
    late Edition tileEdition;
    late Story tariff;

    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      tileState = AppState();
      await tileState.init();
      final result = await loadEditions();
      await tileState.setEditions(
        result.editions,
        result.correctConsecutive,
        result.correctRule,
      );
      tileEdition =
          tileState.editions.firstWhere((e) => e.date == '2026-11-26');
      tariff = tileEdition.stories.firstWhere((s) => s.id == 'CA03');
    });

    // Function words are not facts: "the" in both the kicker and the
    // explanation is grammar, not a repeated fact. Only content
    // words count for the no-repeat assertion.
    const _stopwords = {
      'the',
      'a',
      'an',
      'of',
      'to',
      'and',
      'or',
      'in',
      'on',
      'for',
      'with',
      'at',
      'by',
      'from',
      'as',
      'is',
      'are',
      'was',
      'were',
      'এর',
      'ও',
      'এবং',
      'থেকে',
      'জন্য',
      'সঙ্গে',
    };

    Set<String> _words(String text) => text
        .toLowerCase()
        .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}\s]', unicode: true), '')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && !_stopwords.contains(w))
        .toSet();

    test('tiles never repeat themselves; figures carry their units', () async {
      final result = await loadEditions();
      var checked = 0;
      for (final edition in result.editions) {
        for (final story in edition.stories) {
          for (final lang in ['bn', 'en']) {
            final layout = buildStoryLayout(story, lang);
            expect(layout.tiles.length, lessThanOrEqualTo(4));
            for (final tile in layout.tiles) {
              checked++;
              // No dangling truncation or floating unit in the kicker.
              expect(tile.label.endsWith('…'), isFalse,
                  reason: '${edition.date} ${story.id} $lang label');
              expect(tile.label.trim().endsWith('%'), isFalse,
                  reason: '${edition.date} ${story.id} $lang label');
              // A numeric tile shows its figure with the unit attached.
              if (tile.isNumeric) {
                expect(tile.displayValue, contains(RegExp(r'[0-9০-৯]')),
                    reason: '${edition.date} ${story.id} $lang');
              }
              // The explanation adds meaning: none of its words is a
              // word of the kicker or the figure.
              if (tile.explanation != null) {
                final shown =
                    _words(tile.label).union(_words(tile.displayValue));
                final extra = _words(tile.explanation!);
                expect(extra.intersection(shown), isEmpty,
                    reason:
                        '${edition.date} ${story.id} $lang: explanation repeats the tile');
                expect(extra.length, greaterThanOrEqualTo(2));
              }
            }
          }
        }
      }
      expect(checked, greaterThan(1000));
    });

    test('Trump tariff tiles (2026-11-26 CA03): exact figures', () async {
      final bn = buildStoryLayout(tariff, 'bn');
      expect(
        bn.tiles.map((t) => t.displayValue).toList(),
        ['২০%', 'প্রায় ৩০ বিলিয়ন ডলার', 'প্রায় ২৫%', '০.৫%'],
      );
      expect(
        bn.tiles.map((t) => t.label).toList(),
        [
          'চীনের ওপর সর্বোচ্চ',
          'শুল্ক কমানোর বিবেচনায় থাকা চীনের',
          'প্রথম মেয়াদে চীনের ওপর শুল্ক',
          'এমএসসিআই বিশ্ব শেয়ার সূচক কমেছে',
        ],
      );
      // The four facts say nothing beyond kicker + figure, so no
      // third line is forced.
      expect(bn.tiles.every((t) => t.explanation == null), isTrue);
      final en = buildStoryLayout(tariff, 'en');
      expect(
        en.tiles.map((t) => t.displayValue).toList(),
        ['20%', '\$30 billion', '25%', '0.5%'],
      );
      expect(en.tiles[1].explanation, 'for tariff reductions');
    });

    test('এক লাইনে: no fragment is ever shown', () async {
      final result = await loadEditions();
      for (final edition in result.editions) {
        for (final story in edition.stories) {
          for (final lang in ['bn', 'en']) {
            final layout = buildStoryLayout(story, lang);
            if (layout.oneLiner.isEmpty) continue;
            expect(layout.oneLiner.endsWith('…'), isFalse,
                reason: '${edition.date} ${story.id} $lang');
            expect(layout.oneLiner.endsWith(';'), isFalse,
                reason: '${edition.date} ${story.id} $lang');
            expect(layout.oneLiner.endsWith(','), isFalse,
                reason: '${edition.date} ${story.id} $lang');
            final last = layout.oneLiner.trim();
            expect(
              last.endsWith('।') ||
                  last.endsWith('.') ||
                  last.endsWith('?') ||
                  last.endsWith('!'),
              isTrue,
              reason: '${edition.date} ${story.id} $lang',
            );
          }
        }
      }
      // The exact story Rudro flagged: the stored fragment is
      // replaced by a complete gist with a দাঁড়ি. Fixed gist updated
      // 2026-11-29 to the new-rule gist (all-editions rollout).
      final bn = buildStoryLayout(tariff, 'bn');
      expect(
        bn.oneLiner,
        'মার্কিন প্রেসিডেন্ট ডোনাল্ড ট্রাম্প ২৫ নভেম্বর বাংলাদেশ, চীন, ভারত ও ইউরোপীয় ইউনিয়নসহ ১৪টি বাণিজ্য অংশীদারের ওপর নতুন শুল্কের প্রস্তাব দিয়েছেন; অতিরিক্ত শিল্প সক্ষমতার অভিযোগ নিয়ে আট মাস ধরে চলা ধারা ৩০১-এর তদন্তের পর এ প্রস্তাব এল।',
      );
    });

    test('tile kicker contrast >= 4.5:1 in both themes', () {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        final kicker = AppColors.storyTextAccentFor(brightness);
        final surface = AppColors.storySurfaceFor(brightness);
        expect(_contrast(kicker, surface), greaterThanOrEqualTo(4.5),
            reason: '$brightness kicker vs tile surface');
      }
    });

    testWidgets('fact tiles render the figure once; bottom bar has one tick',
        (tester) async {
      tileState.lang = 'bn';
      // Phase 3: the story screen is tiered (default 2min). The
      // 2min layer renders the one-liner gist (Q2, 2026-11-27) but
      // not the fact tiles as separate figure texts (the quick
      // layer merges 'label: value' into one sticker text) — those
      // live in the detailed tier, where each tile's figure is its
      // own text and the gist renders once.
      tileState.setReadingTier('detailed');
      addTearDown(() => tileState.setReadingTier('2min'));
      final layout = buildStoryLayout(tariff, 'bn');
      // Mirror main.dart: the app root rebuilds on AppState changes
      // via AnimatedBuilder. Without it the page never rebuilds
      // after the tap in the harness and the icon stays the outline
      // checkbox (on the phone the root builder rebuilds it).
      await tester.pumpWidget(AnimatedBuilder(
        animation: tileState,
        builder: (_, __) => MaterialApp(
          theme: buildLightTheme(),
          home: StoryDetailScreen(
            edition: tileEdition,
            story: tariff,
            state: tileState,
            initialDepth: ReadingDepth.quick,
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      // The figure appears as its own text; the old repeated
      // sentence (label + figure restated) appears nowhere.
      expect(find.text('২০%'), findsWidgets);
      expect(find.text('চীনের ওপর সর্বোচ্চ ২০%'), findsNothing);
      // The gist is complete, not the cut-off fragment.
      expect(find.text(layout.oneLiner), findsOneWidget);
      // Bottom bar: tapping 'পড়া হয়েছে' shows exactly ONE check
      // icon (the button's Icon) and the label carries no '✓'.
      expect(find.text('পড়া হয়েছে'), findsOneWidget);
      await tester.tap(find.text('পড়া হয়েছে'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tileState.isStoryRead(tileEdition.date, tariff.id), isTrue);
      // Phase 3: the bottom bar is a NirjasButton now (the
      // Phase 2 component library), not a FilledButton — match
      // by `is` instead. The button itself was never broken: the
      // tap above already proved it toggles read with one icon
      // + one label.
      final button = find.ancestor(
        of: find.text('পড়া হয়েছে'),
        matching: find.byWidgetPredicate((w) => w is NirjasButton),
      );
      expect(button, findsOneWidget);
      expect(
        find.descendant(of: button, matching: find.byIcon(Icons.check)),
        findsOneWidget,
      );
      expect(find.textContaining('✓'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('2-minute tier shows the one-liner gist (Q2)', (tester) async {
      tileState.lang = 'bn';
      // Q2 (Rudro 2026-11-27): the 2-minute tier shows the same
      // one-liner gist as the detailed tier (same essence block,
      // above the key facts). The detailed-tier coverage in the
      // test above is kept; this adds the 2-minute coverage.
      tileState.setReadingTier('2min');
      addTearDown(() => tileState.setReadingTier('2min'));
      final layout = buildStoryLayout(tariff, 'bn');
      // Mirror main.dart: the app root rebuilds on AppState changes
      // via AnimatedBuilder.
      await tester.pumpWidget(AnimatedBuilder(
        animation: tileState,
        builder: (_, __) => MaterialApp(
          theme: buildLightTheme(),
          home: StoryDetailScreen(
            edition: tileEdition,
            story: tariff,
            state: tileState,
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      // The gist is complete, not the cut-off fragment, and it
      // renders exactly once on the 2-minute page.
      expect(find.text(layout.oneLiner), findsOneWidget);
      expect(find.text('এক লাইনে'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
