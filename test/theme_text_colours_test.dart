/// Theme text-colour regression test (2026-11-28).
///
/// Root cause: the theme TextTheme carried no colours, so
/// DefaultTextStyle resolved to black in dark mode — invisible text
/// on the true-black canvas. The screens agent worked around it
/// with explicit colours on ~200 Text widgets, but the fix belongs
/// here: every TextTheme entry now carries an explicit colour (ink
/// in light, warm cream #FFF6E5 in dark). This test pins that, both
/// at the theme level and at the rendered-widget level (a bare Text
/// with the colourless [AppType.body] style), plus the theme
/// one-liners from the same touch-up pass (sharp cardSoft/MetaPill/
/// sheet/snackbar, 2px dividers, boxed tab indicator, large hero
/// shadow on AppSurface).
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/design/neobrutalist_tokens.dart';
import 'package:nirjas/widgets/app_theme.dart';

/// All 15 TextTheme slots, in slot order.
List<TextStyle?> _allEntries(TextTheme t) => [
  t.displayLarge,
  t.displayMedium,
  t.displaySmall,
  t.headlineLarge,
  t.headlineMedium,
  t.headlineSmall,
  t.titleLarge,
  t.titleMedium,
  t.titleSmall,
  t.bodyLarge,
  t.bodyMedium,
  t.bodySmall,
  t.labelLarge,
  t.labelMedium,
  t.labelSmall,
];

void main() {
  group('theme TextTheme carries explicit colours', () {
    test('light theme: every entry coloured, ink (caption slots muted)',
        () {
      final theme = buildLightTheme().textTheme;
      for (final entry in _allEntries(theme)) {
        expect(entry, isNotNull, reason: 'every TextTheme slot must be set');
        expect(
          entry!.color,
          isNotNull,
          reason: 'every TextTheme slot must carry a colour',
        );
      }
      for (final entry in [
        theme.displayLarge,
        theme.displayMedium,
        theme.displaySmall,
        theme.headlineLarge,
        theme.headlineMedium,
        theme.headlineSmall,
        theme.titleLarge,
        theme.titleMedium,
        theme.titleSmall,
        theme.bodyLarge,
        theme.bodyMedium,
        theme.labelLarge,
        theme.labelMedium,
      ]) {
        expect(entry!.color, AppColors.ink);
      }
      expect(theme.bodySmall!.color, AppColors.muted);
      expect(theme.labelSmall!.color, AppColors.muted);
    });

    test('dark theme: every entry coloured, cream (caption slots muted)',
        () {
      final theme = buildDarkTheme().textTheme;
      for (final entry in _allEntries(theme)) {
        expect(entry, isNotNull, reason: 'every TextTheme slot must be set');
        expect(
          entry!.color,
          isNotNull,
          reason: 'every TextTheme slot must carry a colour',
        );
      }
      for (final entry in [
        theme.displayLarge,
        theme.displayMedium,
        theme.displaySmall,
        theme.headlineLarge,
        theme.headlineMedium,
        theme.headlineSmall,
        theme.titleLarge,
        theme.titleMedium,
        theme.titleSmall,
        theme.bodyLarge,
        theme.bodyMedium,
        theme.labelLarge,
        theme.labelMedium,
      ]) {
        expect(entry!.color, AppColors.darkInk);
      }
      expect(theme.bodySmall!.color, AppColors.darkMuted);
      expect(theme.labelSmall!.color, AppColors.darkMuted);
      // The dark ink IS the soft cream #F2EAD8 (M2), not black.
      expect(AppColors.darkInk, NeoColors.darkInk);
      expect(AppColors.darkInk, const Color(0xFFF2EAD8));
    });

    testWidgets('bare Text with AppType.body is cream in dark mode',
        (tester) async {
      Color? ambient;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: ThemeMode.dark,
          home: Scaffold(
            body: Builder(
              builder: (context) {
                ambient = DefaultTextStyle.of(context).style.color;
                return Text('hello', style: AppType.body);
              },
            ),
          ),
        ),
      );
      // The ambient DefaultTextStyle (from theme bodyMedium) is cream.
      expect(ambient, AppColors.darkInk);
      // And the rendered text resolves to cream, not black.
      final rich = tester.widget<RichText>(find.byType(RichText));
      expect(rich.text.style?.color, AppColors.darkInk);
    });

    testWidgets('bare Text with AppType.body is ink in light mode',
        (tester) async {
      Color? ambient;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: Scaffold(
            body: Builder(
              builder: (context) {
                ambient = DefaultTextStyle.of(context).style.color;
                return Text('hello', style: AppType.body);
              },
            ),
          ),
        ),
      );
      expect(ambient, AppColors.ink);
      final rich = tester.widget<RichText>(find.byType(RichText));
      expect(rich.text.style?.color, AppColors.ink);
    });

    testWidgets('bare Text with the theme bodyMedium is cream in dark',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: ThemeMode.dark,
          home: Scaffold(
            body: Builder(
              builder: (context) => Text(
                'hello',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ),
        ),
      );
      final rich = tester.widget<RichText>(find.byType(RichText));
      expect(rich.text.style?.color, AppColors.darkInk);
    });
  });

  group('theme one-liners (2026-11-28 touch-up)', () {
    test('cardSoft + MetaPill + sheet + snackbar are sharp (radius 0)',
        () {
      expect(AppShapes.cardSoft.radius, BorderRadius.zero);
      expect(AppShapes.metaPillRadius, 0);
      expect(AppShapes.metaPill, BorderRadius.zero);
      expect(AppShapes.sheet, BorderRadius.zero);
      expect(
        buildLightTheme().snackBarTheme.shape,
        const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      );
      expect(
        buildDarkTheme().snackBarTheme.shape,
        const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      );
      // The bottom-sheet theme reads the sharp sheet shape too.
      expect(
        buildLightTheme().bottomSheetTheme.shape,
        const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      );
      expect(
        buildDarkTheme().bottomSheetTheme.shape,
        const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      );
    });

    test('dividers are 2px in both themes', () {
      expect(buildLightTheme().dividerTheme.thickness, 2);
      expect(buildDarkTheme().dividerTheme.thickness, 2);
    });

    test('tab indicator is a boxed decoration, not an underline', () {
      final light = buildLightTheme().tabBarTheme;
      final dark = buildDarkTheme().tabBarTheme;
      // No underline indicator colour any more.
      expect(light.indicatorColor, isNull);
      expect(dark.indicatorColor, isNull);
      final lightBox = light.indicator as BoxDecoration;
      expect(lightBox.color, AppColors.sand);
      expect(lightBox.border, isA<Border>());
      expect((lightBox.border as Border).top.color, AppColors.ink);
      expect((lightBox.border as Border).top.width, 2);
      expect(lightBox.borderRadius, isNull); // sharp corners
      final darkBox = dark.indicator as BoxDecoration;
      expect(darkBox.color, AppColors.darkTextAccent); // M2 muted gold
      expect((darkBox.border as Border).top.color, AppColors.darkInk);
      expect((darkBox.border as Border).top.width, 2);
      // Selected-tab label is black on the sand/gold box in both
      // themes (14.02:1 light, 12.80:1 dark).
      expect(light.labelColor, AppColors.ink);
      expect(dark.labelColor, AppColors.ink);
    });

    testWidgets('AppSurface large shadow is the 5x5 hero shadow',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: const Scaffold(
            body: AppSurface(
              role: SurfaceRole.card,
              shadow: AppShadowSize.large,
              child: Text('hero'),
            ),
          ),
        ),
      );
      final heroShadow = find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).boxShadow?.any(
                  (s) => s.offset == const Offset(5, 5),
                ) ==
                true,
      );
      expect(heroShadow, findsOneWidget);
    });

    testWidgets('AppSurface default shadow stays 3x3', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: const Scaffold(
            body: AppSurface(
              role: SurfaceRole.card,
              child: Text('normal'),
            ),
          ),
        ),
      );
      final normalShadow = find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).boxShadow?.any(
                  (s) => s.offset == const Offset(3, 3),
                ) ==
                true,
      );
      expect(normalShadow, findsOneWidget);
    });
  });
}
