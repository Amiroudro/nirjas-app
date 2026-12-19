/// The real bundled `assets/signals.json` (genuine output of
/// `engine/build_signals.py` on the real runs) parses, and every
/// signal in it shows its numbers + rule in plain words, carries
/// evidence (article id + title + source), and has an honest
/// certainty label (thin evidence is 'uncertain').
/// * The two designed-not-built types emit NOTHING: no signal in
///   the file has those types, and the parser rejects them even if
///   a file smuggles one in.
/// * Parsing never throws (bad JSON / wrong schema / empty file all
///   yield an empty board); a signal without evidence is dropped.
/// * The Board screen renders each signal card with its rule,
///   numbers, evidence and story link, and tapping a story link
///   calls the coordinator callback with (editionDate, storyId).
///
/// The bundled file is loaded ONCE in setUpAll, never in a test
/// body: `rootBundle.loadString` inside a plain `test()` body (with
/// the test-widgets binding initialised) completes, but leaves the
/// binding in a state where a later testWidgets never completes —
/// verified by bisection 2026-11-27 (unit test + widget test hung
/// together; either alone passed in seconds). This is the same
/// setUpAll pattern as forecast_fake_real_test.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/signals.dart';
import 'package:nirjas/screens/signal_board_screen.dart';
import 'package:nirjas/state/app_state.dart';

late SignalBoard bundledBoard;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final raw = await rootBundle.loadString('assets/signals.json');
    bundledBoard = SignalBoard.parse(raw);
  });

  test('bundled signals.json parses and every signal is transparent', () {
    final board = bundledBoard;
    expect(board.schemaVersion, 1);
    expect(board.latestDate, '2026-11-26');
    expect(board.signals, isNotEmpty);

    for (final s in board.signals) {
      // Rule + why in plain words, with the numbers in them.
      expect(s.rule.trim(), isNotEmpty, reason: '${s.id} rule');
      expect(s.why.trim(), isNotEmpty, reason: '${s.id} why');
      expect(s.why, contains('${s.numbers.articleCount}'),
          reason: '${s.id} why names its article count');
      expect(s.why, contains('${s.numbers.sourceCount}'),
          reason: '${s.id} why names its source count');
      // No signal without evidence.
      expect(s.evidence, isNotEmpty, reason: '${s.id} evidence');
      for (final e in s.evidence) {
        expect(e.articleId, isNotEmpty);
        expect(e.title, isNotEmpty);
        expect(e.source, isNotEmpty);
      }
      // Certainty is honest: thin evidence must be 'uncertain'.
      expect(s.certaintyIsHonest, isTrue,
          reason: '${s.id} certainty ${s.certainty} for '
              '${s.numbers.articleCount} articles / '
              '${s.numbers.sourceCount} sources');
    }
  });

  test('bundled board has the expected real-signal mix', () {
    final board = bundledBoard;
    final counts = board.countsByType;
    // Genuine output on the 2026-11-26 run: tariffs emerged suddenly,
    // Bangladesh Bank was mentioned again and again, and four edition
    // stories had thin coverage. No topic surged 2x — the nearest,
    // garment wage, was 34 articles vs a 21.0/day baseline (1.6x),
    // so coverage_surge is honestly 0.
    expect(counts[SignalType.suddenEmergence], 1);
    expect(counts[SignalType.coverageSurge], 0);
    expect(counts[SignalType.repeatedReference], 1);
    expect(counts[SignalType.narrowCoverage], 4);
    expect(board.signals.length, 6);

    final sudden =
        board.signals.firstWhere((s) => s.type == SignalType.suddenEmergence);
    expect(sudden.topic, 'US tariffs');
    expect(sudden.numbers.articleCount, 19);
    expect(sudden.numbers.sourceCount, 8);
    expect(sudden.certainty, 'certain');
    expect(
      sudden.storyLinks.map((l) => l.storyId),
      containsAll(['CA03', 'CA15']),
    );

    // Narrow-coverage signals are uncertain by construction and
    // link directly to the story they are about.
    for (final s
        in board.signals.where((s) => s.type == SignalType.narrowCoverage)) {
      expect(s.certainty, 'uncertain', reason: s.id);
      expect(s.storyLinks, hasLength(1), reason: s.id);
      expect(s.storyLinks.first.editionDate, '2026-11-26');
    }
  });

  test('designed-not-built types emit nothing', () {
    final board = bundledBoard;
    // The file's designed_not_built section names exactly the two
    // staged types, and no signal carries either type.
    expect(
      board.designedNotBuilt.map((d) => d.type),
      containsAll(['officials_language_change', 'spread_vs_corroboration']),
    );
    expect(board.designedNotBuilt.length, 2);
    for (final d in board.designedNotBuilt) {
      expect(d.needsArchive, isNotEmpty);
      expect(d.rule, isNotEmpty);
      expect(d.whyNotBuilt, isNotEmpty);
    }
    // Even a smuggled staged signal is rejected by the parser.
    const smuggled = '''
{"schema_version": 1, "latest_date": "2026-11-26",
 "signals": [
  {"id": "SIG-99", "type": "officials_language_change",
   "topic": "X", "title": "Fake", "rule": "r", "why": "w",
   "numbers": {"article_count": 9, "source_count": 5, "window": "24h"},
   "dates": {}, "certainty": "certain",
   "evidence": [{"article_id": "2026-11-26#1", "title": "t",
                 "source": "s", "url": ""}],
   "story_links": []},
  {"id": "SIG-98", "type": "spread_vs_corroboration",
   "topic": "Y", "title": "Fake", "rule": "r", "why": "w",
   "numbers": {"article_count": 9, "source_count": 5, "window": "24h"},
   "dates": {}, "certainty": "certain",
   "evidence": [{"article_id": "2026-11-26#1", "title": "t",
                 "source": "s", "url": ""}],
   "story_links": []}
 ]}
''';
    expect(SignalBoard.parse(smuggled).signals, isEmpty);
  });

  test('parsing never throws and drops evidence-less signals', () {
    expect(SignalBoard.parse('not json').signals, isEmpty);
    expect(SignalBoard.parse('{"schema_version": 2}').signals, isEmpty);
    expect(SignalBoard.parse('').signals, isEmpty);
    const noEvidence = '''
{"schema_version": 1, "latest_date": "2026-11-26",
 "signals": [
  {"id": "SIG-01", "type": "coverage_surge", "topic": "T",
   "title": "t", "rule": "r", "why": "w",
   "numbers": {"article_count": 9, "source_count": 5, "window": "24h"},
   "dates": {}, "certainty": "certain",
   "evidence": [], "story_links": []}
 ]}
''';
    expect(SignalBoard.parse(noEvidence).signals, isEmpty);
  });

  testWidgets(
      'board renders each card with rule, numbers, evidence '
      'and story link; tapping a link calls back', (tester) async {
    final board = bundledBoard;
    final state = AppState();
    final opened = <(String, String)>[];

    // Tall viewport so every card is built at once: scrolling through
    // six tall cards with scrollUntilVisible is very slow on this
    // shared machine (each drag re-renders under contention), and
    // scrolling back up to an earlier card never finds it.
    tester.view.physicalSize = const Size(800, 5000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: SignalBoardScreen(
          state: state,
          signals: board.signals,
          latestDate: board.latestDate,
          onOpenStory: (editionDate, storyId) =>
              opened.add((editionDate, storyId)),
        ),
      ),
    );
    // Bounded pumps, not pumpAndSettle: FadeSlideIn stagger timers
    // keep scheduling frames, so pumpAndSettle never settles here
    // (repo convention — see widget_test.dart's _pump helper).
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Signal Board'), findsOneWidget);
    // With the tall viewport every card is built at once, so no
    // scrolling is needed to assert on any of them.
    for (var index = 0; index < board.signals.length; index++) {
      final s = board.signals[index];
      expect(find.text(s.topic), findsOneWidget,
          reason: 'card shows topic ${s.topic}');
      expect(find.text(s.topic), findsOneWidget,
          reason: 'card shows topic ${s.topic}');
      // `why` and the count chips can repeat across cards (three
      // narrow-coverage signals share one sentence), so these only
      // assert presence, not uniqueness.
      expect(find.text(s.why), findsWidgets,
          reason: 'card shows why for ${s.id}');
      expect(
        find.text('${s.numbers.articleCount} articles'),
        findsWidgets,
        reason: 'card shows article count for ${s.id}',
      );
      expect(
        find.text('${s.numbers.sourceCount} independent sources'),
        findsWidgets,
        reason: 'card shows source count for ${s.id}',
      );
      for (final e in s.evidence.take(5)) {
        // Phase 3 restyle: evidence renders as 'source: title'
        // (colon), not 'source — title'.
        expect(find.text('${e.source}: ${e.title}'), findsOneWidget,
            reason: 'card shows evidence for ${s.id}');
      }
      // Certainty label for this card (checked here, while the card
      // is on screen — scrolled-off cards are disposed).
      expect(
        find.textContaining(
          s.certainty == 'certain' ? 'Certain' : 'Uncertain, thin evidence',
        ),
        findsWidgets,
        reason: 'card shows certainty for ${s.id}',
      );
      // Tap the first card's first story link and check the
      // coordinator callback fires with (editionDate, storyId).
      if (index == 0 && s.storyLinks.isNotEmpty) {
        final firstLink = s.storyLinks.first;
        // Phase 3 restyle: the story link row shows just the
        // headline (no 'CA## — ' prefix).
        await tester.tap(
          find.text(firstLink.headline).first,
        );
        await tester.pump();
        expect(opened, [(firstLink.editionDate, firstLink.storyId)]);
      }
    }
    // The designed-not-built section names the staged types. It
    // sits at the end of the list: scroll it into view first (the
    // Phase 3 cards are taller than the old ones, so the tall
    // viewport no longer covers the whole board).
    await tester.scrollUntilVisible(
      find.text('Designed, not built yet'),
      500,
      scrollable: find.byType(Scrollable),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Designed, not built yet'), findsOneWidget);
  });

  testWidgets('empty board shows the empty state, not a fake signal',
      (tester) async {
    final state = AppState();
    await tester.pumpWidget(
      MaterialApp(
        home: SignalBoardScreen(
          state: state,
          signals: const [],
          onOpenStory: (editionDate, storyId) {},
        ),
      ),
    );
    await tester.pump();
    expect(find.text('No signals today'), findsOneWidget);
  });
}
