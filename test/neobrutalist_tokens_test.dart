/// Neobrutalist token tests (2026-11-28, Figma kit).
///
/// Pins the transcribed palette, the `brutal` shape style, the
/// app-wide config, and — most importantly — the WCAG contrast of
/// every text pairing the reskin introduces, computed here in Dart
/// from the same constants the theme reads (so a token edit that
/// breaks a pairing fails this test, not a user's eyes). Nothing
/// below 4.5:1 may ship as a text pairing; UI-component rings are
/// held to 3:1.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/design/neobrutalist_tokens.dart';
import 'package:nirjas/widgets/app_theme.dart';

/// WCAG contrast ratio between two colours.
double _ratio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void _expectText(Color text, Color bg, [String? label]) {
  expect(
    _ratio(text, bg),
    greaterThanOrEqualTo(4.5),
    reason: '${label ?? '$text on $bg'} must be ≥ 4.5:1',
  );
}

void main() {
  group('transcribed palette', () {
    test('kit values verbatim', () {
      expect(NeoColors.primaryDark, const Color(0xFF23318C));
      expect(NeoColors.secondary, const Color(0xFFFFCD29));
      expect(NeoColors.accent, const Color(0xFFFF5C8D));
      expect(NeoColors.error, const Color(0xFFE78151));
      expect(NeoColors.info, const Color(0xFF4CC9F0));
      expect(NeoColors.canvas, const Color(0xFFFFF6E5));
      expect(NeoColors.ink, const Color(0xFF000000));
    });

    test('dark canvas is warm charcoal, surface elevated (M2)', () {
      expect(NeoColors.darkCanvas, const Color(0xFF121110));
      expect(NeoColors.darkSurface, const Color(0xFF1B1916));
      expect(NeoColors.darkSurfaceSoft, const Color(0xFF24211D));
      expect(AppColors.darkGround, NeoColors.darkCanvas);
      expect(AppColors.darkSurface, NeoColors.darkSurface);
    });

    test('type scale verbatim from the kit', () {
      expect(NeoType.displayXL.fontSize, 96);
      expect(NeoType.displayXL.fontWeight, FontWeight.w800);
      expect(NeoType.displayL.fontSize, 72);
      expect(NeoType.heading1.fontSize, 60);
      expect(NeoType.heading1.fontWeight, FontWeight.w700);
      expect(NeoType.heading4.fontSize, 30);
      expect(NeoType.bodyLarge.fontSize, 18);
      expect(NeoType.body.fontSize, 16);
      expect(NeoType.bodySmall.fontSize, 14);
      expect(NeoType.caption.fontSize, 12);
    });

    test('spacing scale', () {
      expect(NeoSpacing.s4, 4);
      expect(NeoSpacing.s16, 16);
      expect(NeoSpacing.s48, 48);
      expect(NeoSpacing.borderWidth, 2);
      expect(NeoSpacing.borderWidthEmphasis, 3);
      expect(NeoSpacing.shadowDefault, 3);
    });

    test('picker offers exactly the four chosen families', () {
      expect(NeoFonts.pickerFamilies, [
        'Lipishree',
        'Kalpana',
        'Atma',
        'NotoSerifBengali',
      ]);
      expect(NeoFonts.isOffered('HindSiliguri'), isFalse);
      expect(NeoFonts.isOffered('Lipishree'), isTrue);
      expect(AppType.bodyFamily, 'NotoSansBengali');
      expect(AppType.displayFamily, 'AnekBangla');
    });
  });

  group('light contrast — every shipping text pairing ≥ 4.5:1', () {
    test('body text', () {
      _expectText(NeoColors.ink, NeoColors.canvas, 'ink on canvas');
      _expectText(NeoColors.ink, NeoColors.surface, 'ink on surface');
      _expectText(
        NeoColors.ink,
        NeoColors.surfaceSoft,
        'ink on surfaceSoft',
      );
      _expectText(NeoColors.muted, NeoColors.canvas, 'muted on canvas');
      _expectText(NeoColors.muted, NeoColors.surface, 'muted on surface');
      _expectText(
        NeoColors.grey700,
        NeoColors.canvas,
        'grey700 on canvas',
      );
    });

    test('white text only on the blues', () {
      _expectText(
        NeoColors.onPrimaryDark,
        NeoColors.primaryDark,
        'white on primaryDark',
      );
      _expectText(
        NeoColors.onPrimary,
        NeoColors.primary,
        'white on primary',
      );
      _expectText(
        NeoColors.textAccent,
        NeoColors.canvas,
        'primaryDark text on canvas',
      );
      _expectText(
        NeoColors.textAccent,
        NeoColors.surface,
        'primaryDark text on surface',
      );
    });

    test('black text on every bright fill', () {
      for (final (fill, name) in [
        (NeoColors.secondary, 'secondary'),
        (NeoColors.accent, 'accent'),
        (NeoColors.error, 'error'),
        (NeoColors.info, 'info'),
        (NeoColors.success, 'success'),
        (NeoColors.warning, 'warning'),
      ]) {
        _expectText(NeoColors.ink, fill, 'black on $name');
      }
    });

    test('state text colours', () {
      _expectText(
        NeoColors.textSuccess,
        NeoColors.canvas,
        'success text on canvas',
      );
      _expectText(
        NeoColors.textError,
        NeoColors.canvas,
        'error text on canvas',
      );
      _expectText(
        NeoColors.textInfo,
        NeoColors.canvas,
        'info text on canvas',
      );
    });

    test('known failures stay failures (do-not-use pairings)', () {
      // White on any bright fill fails — that is why the fills
      // take black text. These guard the rule, not the colours.
      expect(_ratio(Colors.white, NeoColors.secondary), lessThan(4.5));
      expect(_ratio(Colors.white, NeoColors.accent), lessThan(4.5));
      expect(_ratio(Colors.white, NeoColors.error), lessThan(4.5));
      expect(_ratio(Colors.white, NeoColors.info), lessThan(4.5));
      expect(_ratio(Colors.white, NeoColors.success), lessThan(4.5));
      expect(_ratio(NeoColors.accent, NeoColors.canvas), lessThan(4.5),
          reason: 'pink text on cream fails — pink is fill-only');
      expect(_ratio(NeoColors.ink, NeoColors.primaryDark), lessThan(4.5),
          reason: 'black text on Primary Dark fails — white only');
    });

    test('textOn helper agrees with the explicit pairings', () {
      expect(NeoColors.textOn(NeoColors.secondary), NeoColors.ink);
      expect(NeoColors.textOn(NeoColors.accent), NeoColors.ink);
      expect(NeoColors.textOn(NeoColors.error), NeoColors.ink);
      expect(NeoColors.textOn(NeoColors.info), NeoColors.ink);
      expect(NeoColors.textOn(NeoColors.success), NeoColors.ink);
      expect(NeoColors.textOn(NeoColors.warning), NeoColors.ink);
      expect(NeoColors.textOn(NeoColors.primaryDark), Colors.white);
      expect(NeoColors.textOn(NeoColors.primary), Colors.white);
    });
  });

  group('dark contrast — every shipping text pairing ≥ 4.5:1', () {
    test('body text on true black', () {
      _expectText(NeoColors.darkInk, NeoColors.darkCanvas, 'ink on charcoal');
      _expectText(
        NeoColors.darkInk,
        NeoColors.darkSurfaceSoft,
        'ink on surfaceSoft',
      );
      _expectText(
        NeoColors.darkMuted,
        NeoColors.darkCanvas,
        'muted on black',
      );
      _expectText(
        NeoColors.darkMuted,
        NeoColors.darkSurfaceSoft,
        'muted on surfaceSoft',
      );
    });

    test('bright accents keep black text in dark mode', () {
      for (final (fill, name) in [
        (NeoColors.darkSecondary, 'secondary'),
        (NeoColors.darkAccent, 'accent'),
        (NeoColors.darkError, 'error'),
        (NeoColors.darkInfo, 'info'),
        (NeoColors.darkSuccess, 'success'),
        (NeoColors.darkWarning, 'warning'),
      ]) {
        _expectText(NeoColors.ink, fill, 'black on dark $name');
      }
      _expectText(
        NeoColors.onPrimaryDark,
        NeoColors.primaryDark,
        'white on primaryDark (dark)',
      );
    });

    test('cream ink text on the deep dark category fills', () {
      for (final (fill, name) in [
        (NeoColors.darkSage, 'darkSage'),
        (NeoColors.darkSky, 'darkSky'),
        (NeoColors.darkSand, 'darkSand'),
        (NeoColors.darkBlush, 'darkBlush'),
      ]) {
        _expectText(NeoColors.darkInk, fill, 'cream on $name');
      }
    });

    test('dark accent / state text on black', () {
      _expectText(
        NeoColors.darkTextAccent,
        NeoColors.darkCanvas,
        'secondary text on black',
      );
      _expectText(
        NeoColors.darkTextSuccess,
        NeoColors.darkCanvas,
        'success text on black',
      );
      _expectText(
        NeoColors.darkTextError,
        NeoColors.darkCanvas,
        'error text on black',
      );
      _expectText(
        NeoColors.darkTextInfo,
        NeoColors.darkCanvas,
        'info text on black',
      );
    });
  });

  group('focus ring ≥ 3:1 (UI-component bar)', () {
    test('light ring on canvas and surface', () {
      expect(
        _ratio(AppFocus.ringColor(Brightness.light), NeoColors.canvas),
        greaterThanOrEqualTo(3.0),
      );
      expect(
        _ratio(AppFocus.ringColor(Brightness.light), NeoColors.surface),
        greaterThanOrEqualTo(3.0),
      );
    });

    test('dark ring on black and soft surface', () {
      expect(
        _ratio(AppFocus.ringColor(Brightness.dark), NeoColors.darkCanvas),
        greaterThanOrEqualTo(3.0),
      );
      expect(
        _ratio(
          AppFocus.ringColor(Brightness.dark),
          NeoColors.darkSurfaceSoft,
        ),
        greaterThanOrEqualTo(3.0),
      );
    });
  });

  group('brutal shape + config', () {
    test('brutal is sharp with a real outline', () {
      expect(ShapeStyle.brutal.radius, BorderRadius.zero);
      expect(ShapeStyle.brutal.border(), isA<RoundedRectangleBorder>());
    });

    test('app-wide config maps roles to brutal, chips to round', () {
      const c = ShapeConfig.active;
      expect(c.styleFor(SurfaceRole.card), ShapeStyle.brutal);
      expect(c.styleFor(SurfaceRole.cardSoft), ShapeStyle.brutal);
      expect(c.styleFor(SurfaceRole.button), ShapeStyle.brutal);
      expect(c.styleFor(SurfaceRole.banner), ShapeStyle.brutal);
      expect(c.styleFor(SurfaceRole.dialog), ShapeStyle.brutal);
      expect(c.styleFor(SurfaceRole.input), ShapeStyle.brutal);
      expect(c.styleFor(SurfaceRole.media), ShapeStyle.brutal);
      expect(c.styleFor(SurfaceRole.badge), ShapeStyle.brutal);
      expect(c.styleFor(SurfaceRole.chip), ShapeStyle.round);
    });

    test('hard shadows have no blur; pressed has none', () {
      final light = NeoShadows.hardFor(Brightness.light);
      expect(light, hasLength(1));
      expect(light.first.blurRadius, 0);
      expect(light.first.offset, const Offset(3, 3));
      expect(light.first.color, NeoColors.ink);
      final dark = NeoShadows.hardFor(Brightness.dark);
      expect(dark.first.color, NeoColors.darkShadow);
      expect(dark.first.blurRadius, 0);
      expect(NeoShadows.pressed, isEmpty);
    });

    test('role shadows resolve per brightness', () {
      expect(
        AppShapes.cardSoft.shadowsFor(Brightness.light).first.color,
        NeoColors.ink,
      );
      expect(
        AppShapes.cardSoft.shadowsFor(Brightness.dark).first.color,
        NeoColors.darkShadow,
      );
      expect(AppShapes.card.shadowsFor(Brightness.light), isEmpty);
    });

    test('theme builders use the kit palette', () {
      final light = buildLightTheme();
      final dark = buildDarkTheme();
      expect(light.scaffoldBackgroundColor, NeoColors.canvas);
      expect(dark.scaffoldBackgroundColor, NeoColors.darkCanvas);
      expect(light.colorScheme.primary, NeoColors.primaryDark);
      expect(dark.colorScheme.primary, NeoColors.primaryDark);
      expect(light.colorScheme.secondary, NeoColors.secondary);
      expect(light.colorScheme.tertiary, NeoColors.accent);
      expect(light.colorScheme.error, NeoColors.error);
      Color? resolve(ButtonStyle? s, Set<WidgetState> states) =>
          s?.backgroundColor?.resolve(states);
      expect(resolve(light.filledButtonTheme.style, {}), NeoColors.primaryDark);
      expect(resolve(dark.filledButtonTheme.style, {}), NeoColors.primaryDark);
      expect(
        light.inputDecorationTheme.focusedBorder?.borderSide.color,
        AppFocus.ringColor(Brightness.light),
      );
      expect(
        dark.inputDecorationTheme.focusedBorder?.borderSide.color,
        AppFocus.ringColor(Brightness.dark),
      );
    });
  });
}
