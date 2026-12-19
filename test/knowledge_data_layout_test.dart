/// Regression tests for the two Data Stats / Knowledge Map layout
/// defects fixed 2026-11-28 (neobrutalist reskin follow-up):
///
/// 1. Data Stats overflow — the key-fact value was a bare Row child
///    (unbounded width), so it ran off the right edge (98px @1.0x,
///    540px @2.0x in the 390px harness) and squeezed the label to a
///    letter-wide column.
/// 2. Knowledge Map node collision — the fixed ellipse could not fit
///    124px chips around a 124px centre chip at 390px wide
///    ("প্রস্তুতি ও ব্যবস্থাপনা" overlapped "উপকূলীয় জেলা", and
///    "আবহাওয়া অধিদপ্তর" overlapped the centre "World" chip).
///
/// The unit tests prove [layoutKnowledgeMap] never overlaps for any
/// node count (0–7, the cap) at 1.0x and 2.0x text. The widget tests
/// pump both screens light + dark + 200% and fail on any overflow
/// exception, and write the fixed renders to
/// ~/workspace/goals/sarangsho-plus-engine-and-reader/files/neobrutalist-reskin/
/// as *-fixed-*.png (the original broken renders stay untouched).
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/knowledge_data_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _outDir =
    '/home/hatch/workspace/goals/sarangsho-plus-engine-and-reader/files/neobrutalist-reskin';

// Chip heights the way _MapCanvas measures them: text height +
// vertical padding + 2px border. Branch chips use AppType.chip
// (13px, height 1.3, padding 10+10); centre chips use
// AppType.bodySmall bold (14px, height 1.6, padding 12+12).
double _branchH(double scale, {required bool twoLines}) =>
    (twoLines ? 2 : 1) * 13 * 1.3 * scale + 24;
double _centreH(double scale, {required bool twoLines}) =>
    (twoLines ? 2 : 1) * 14 * 1.6 * scale + 28;

bool _separated(Rect a, Rect b, double gap) =>
    a.left >= b.right + gap ||
    b.left >= a.right + gap ||
    a.top >= b.bottom + gap ||
    b.top >= a.bottom + gap;

void main() {
  group('layoutKnowledgeMap never overlaps', () {
    for (final scale in [1.0, 2.0]) {
      for (var n = 0; n <= 7; n++) {
        for (final width in [358.0, 448.0]) {
          test('n=$n width=${width.toInt()} scale=$scale', () {
            // Worst-case mix: alternate two-line / one-line branch
            // chips, two-line centre chip.
            final nodeHeights = [
              for (var i = 0; i < n; i++)
                _branchH(scale, twoLines: i.isEven),
            ];
            final layout = layoutKnowledgeMap(
              width: width,
              nodeHeights: nodeHeights,
              centreHeight: _centreH(scale, twoLines: true),
            );
            final all = [layout.centreRect, ...layout.nodeRects];
            for (final r in all) {
              expect(r.left, greaterThanOrEqualTo(0),
                  reason: 'rect $r left of canvas');
              expect(r.right, lessThanOrEqualTo(width + 0.01),
                  reason: 'rect $r right of canvas');
              expect(r.top, greaterThanOrEqualTo(0),
                  reason: 'rect $r above canvas');
              expect(r.bottom, lessThanOrEqualTo(layout.height + 0.01),
                  reason: 'rect $r below canvas');
            }
            for (var i = 0; i < all.length; i++) {
              for (var j = i + 1; j < all.length; j++) {
                expect(_separated(all[i], all[j], kKnowledgeMapChipGap),
                    isTrue,
                    reason: 'rects $i and $j overlap: '
                        '${all[i]} vs ${all[j]}');
              }
            }
            expect(layout.nodeRects.length, n);
          });
        }
      }
    }
  });

  group('fixed screens render without overflow', () {
    late AppState sharedState;
    late Edition firstEdition;
    late Story firstStory;

    Future<void> loadFonts() async {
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

    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      sharedState = AppState();
      await sharedState.init();
      await loadFonts();
      final result = await loadEditions();
      await sharedState.setEditions(
        result.editions,
        result.correctConsecutive,
        result.correctRule,
      );
      firstEdition = result.editions.first;
      firstStory = firstEdition.stories.first;
      Directory(_outDir).createSync(recursive: true);
    });

    Future<void> shot(
      WidgetTester tester,
      String label,
      Widget screen, {
      bool dark = false,
      double textScale = 1.0,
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
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      // Any overflow (RenderFlex, etc.) surfaces here — fail loudly.
      final exceptions = <Object>[];
      Object? ex;
      while ((ex = tester.takeException()) != null) {
        exceptions.add(ex!);
      }
      expect(exceptions, isEmpty,
          reason: 'overflow/exception rendering $label: '
              '${exceptions.join('; ')}');
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2.0);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('$_outDir/$label.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
      });
    }

    testWidgets('data stats fixed light', (t) async {
      await shot(t, 'data-stats-fixed-light',
          DataStatsScreen(edition: firstEdition, story: firstStory, state: sharedState));
    });
    testWidgets('data stats fixed dark', (t) async {
      await shot(t, 'data-stats-fixed-dark',
          DataStatsScreen(edition: firstEdition, story: firstStory, state: sharedState),
          dark: true);
    });
    testWidgets('data stats fixed 200pct', (t) async {
      await shot(t, 'data-stats-fixed-200pct',
          DataStatsScreen(edition: firstEdition, story: firstStory, state: sharedState),
          textScale: 2.0);
    });
    testWidgets('knowledge map fixed light', (t) async {
      await shot(t, 'knowledge-map-fixed-light',
          KnowledgeMapScreen(edition: firstEdition, story: firstStory, state: sharedState));
    });
    testWidgets('knowledge map fixed dark', (t) async {
      await shot(t, 'knowledge-map-fixed-dark',
          KnowledgeMapScreen(edition: firstEdition, story: firstStory, state: sharedState),
          dark: true);
    });
    testWidgets('knowledge map fixed 200pct', (t) async {
      await shot(t, 'knowledge-map-fixed-200pct',
          KnowledgeMapScreen(edition: firstEdition, story: firstStory, state: sharedState),
          textScale: 2.0);
    });
  });
}
