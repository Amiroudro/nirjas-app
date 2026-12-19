/// Tests for the hidden shape engine (lib/design/) and banner art.
/// Defaults must reproduce the shipped look exactly; overrides must
/// change only the role they name.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/design/banner_art.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/day_tile.dart';

Widget _host(Widget child) => MaterialApp(
      theme: buildLightTheme(),
      home: Scaffold(body: Center(child: child)),
    );

ShapeBorder _shapeOf(WidgetTester tester) {
  final material = tester.widget<Material>(
    find
        .descendant(
          of: find.byType(AppSurface),
          matching: find.byType(Material),
        )
        .first,
  );
  return material.shape!;
}

void main() {
  dayTileTests();
  group('ShapeConfig defaults = shipped look', () {
    test('role defaults', () {
      const c = ShapeConfig.standard;
      expect(c.styleFor(SurfaceRole.card), ShapeStyle.box);
      expect(c.styleFor(SurfaceRole.cardSoft), ShapeStyle.soft);
      expect(c.styleFor(SurfaceRole.button), ShapeStyle.medium);
      expect(c.styleFor(SurfaceRole.chip), ShapeStyle.round);
      expect(c.styleFor(SurfaceRole.input), ShapeStyle.small);
      expect(c.styleFor(SurfaceRole.banner), ShapeStyle.box);
    });

    test('style radii match the AppRadii tokens', () {
      expect(ShapeStyle.box.radius, BorderRadius.zero);
      expect(ShapeStyle.soft.radius, AppShapes.soft);
      expect(ShapeStyle.medium.radius, AppShapes.medium);
      expect(ShapeStyle.small.radius, AppShapes.small);
      expect(ShapeStyle.round.radius, AppShapes.round);
    });

    test('override changes only the named role', () {
      const c = ShapeConfig({SurfaceRole.card: ShapeStyle.soft});
      expect(c.styleFor(SurfaceRole.card), ShapeStyle.soft);
      expect(c.styleFor(SurfaceRole.button), ShapeStyle.medium);
    });

    test('merge layers the second config on top', () {
      const a = ShapeConfig({SurfaceRole.card: ShapeStyle.soft});
      const b = ShapeConfig({SurfaceRole.card: ShapeStyle.cut});
      expect(a.merge(b).styleFor(SurfaceRole.card), ShapeStyle.cut);
    });

    test('every style yields an outline', () {
      for (final s in ShapeStyle.values) {
        expect(s.border(), isA<OutlinedBorder>());
      }
    });
  });

  group('AppSurface', () {
    testWidgets('card is a square box by default', (tester) async {
      await tester.pumpWidget(
        _host(const AppSurface(role: SurfaceRole.card, child: Text('x'))),
      );
      final shape = _shapeOf(tester) as RoundedRectangleBorder;
      expect(shape.borderRadius, BorderRadius.zero);
    });

    testWidgets('ShapeScope overrides a subtree only', (tester) async {
      await tester.pumpWidget(
        _host(
          const ShapeScope(
            config: ShapeConfig({SurfaceRole.card: ShapeStyle.round}),
            child: AppSurface(role: SurfaceRole.card, child: Text('x')),
          ),
        ),
      );
      final shape = _shapeOf(tester) as RoundedRectangleBorder;
      expect(shape.borderRadius, AppShapes.round);
    });

    testWidgets('per-widget style wins over scope and config', (tester) async {
      await tester.pumpWidget(
        _host(
          const AppSurface(
            role: SurfaceRole.card,
            style: ShapeStyle.cut,
            child: Text('x'),
          ),
        ),
      );
      expect(_shapeOf(tester), isA<BeveledRectangleBorder>());
    });

    testWidgets('tappable surface fires onTap', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          AppSurface(
            role: SurfaceRole.chip,
            onTap: () => taps++,
            child: const Text('tap'),
          ),
        ),
      );
      await tester.tap(find.text('tap'));
      expect(taps, 1);
    });

    testWidgets('no overflow at 200% text with a long Bangla label', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: const MediaQuery(
            data: MediaQueryData(
              size: Size(360, 640),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: AppSurface(
                role: SurfaceRole.cardSoft,
                child: Text(
                  'বাংলাদেশের অর্থনীতি ও ব্যাংকিং খাতের গুরুত্বপূর্ণ তথ্য ও বিশ্লেষণ',
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('Banner art', () {
    test('section -> motif', () {
      expect(motifForSection('Economy & Banking'), BannerMotif.bars);
      expect(motifForSection('World'), BannerMotif.globe);
      expect(motifForSection('Politics'), BannerMotif.columns);
      expect(motifForSection('Technology'), BannerMotif.circuit);
      expect(motifForSection('Jobs & Education'), BannerMotif.book);
      expect(motifForSection('Bangladesh'), BannerMotif.delta);
      expect(motifForSection('something unknown'), BannerMotif.delta);
    });

    test('stableSeed is deterministic and spreads', () {
      expect(stableSeed('CA01'), stableSeed('CA01'));
      expect(stableSeed('CA01'), isNot(stableSeed('CA02')));
    });

    testWidgets('BannerArt paints for every section in both themes', (
      tester,
    ) async {
      for (final cat in [
        'Economy & Banking',
        'World',
        'Politics',
        'Technology',
        'Jobs & Education',
        'Bangladesh',
      ]) {
        for (final theme in [buildLightTheme(), buildDarkTheme()]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: SizedBox(
                width: 360,
                height: 200,
                child: BannerArt(category: cat, storyId: 'CA01'),
              ),
            ),
          );
          expect(tester.takeException(), isNull);
        }
      }
    });
  });
}

// --- DayTile (shared by Current Affairs and English) -----------------
// Kept in this file so one command runs every 2.1 design test.
void dayTileTests() {
  group('DayTile', () {
    test('day text: Bangla digits in bn, plain in en, empty if malformed', () {
      expect(dayOfMonthText('2026-11-20', 'bn'), '২০');
      expect(dayOfMonthText('2026-11-05', 'bn'), '৫');
      expect(dayOfMonthText('2026-11-20', 'en'), '20');
      expect(dayOfMonthText('not-a-date', 'bn'), '');
      expect(dayOfMonthText('2026-11-xx', 'en'), '');
    });

    testWidgets('renders the day and survives both states', (tester) async {
      for (final filled in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildLightTheme(),
            home: Scaffold(
              body: DayTile(isoDate: '2026-11-20', lang: 'bn', filled: filled),
            ),
          ),
        );
        expect(find.text('২০'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
