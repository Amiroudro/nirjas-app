/// Brand art + app icon tests (2026-11-27).
///
/// Rudro's own NIRJAS artworks are the brand face: the wide banner on
/// the splash screen, the square on the About page. The app icon is
/// option D (simplified N from his artwork). No test touches the
/// network. The icon files live under android/res (not Flutter
/// assets), so they are checked with host-side file reads — the tests
/// run from the app package directory.
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/screens/profile_screen.dart';
import 'package:nirjas/screens/splash_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

late AppState sharedState;

Widget _host(Widget child) => MaterialApp(
      theme: buildLightTheme(),
      home: child,
    );

Future<void> _pump(WidgetTester tester, {int steps = 20}) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// PNG width/height from the IHDR chunk (bytes 16-23, big-endian).
({int width, int height}) _pngSize(String path) {
  final bytes = File(path).readAsBytesSync();
  final data = ByteData.sublistView(bytes);
  return (width: data.getUint32(16), height: data.getUint32(20));
}

double _luminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  // `c.r`/`c.g`/`c.b` are the non-deprecated component getters.
  final r = channel(c.r);
  final g = channel(c.g);
  final b = channel(c.b);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

Finder _brandImage(String assetName) => find.byWidgetPredicate(
      (w) =>
          w is Image &&
          w.image is AssetImage &&
          (w.image as AssetImage).assetName == assetName,
    );

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    sharedState = AppState();
    await sharedState.init();
    final result = await loadEditions();
    await sharedState.setEditions(
      result.editions,
      result.correctConsecutive,
      result.correctRule,
    );
  });

  group('brand artwork assets', () {
    test('the About artwork is bundled and non-empty', () async {
      // Slimming 2026-11-28: the wide banner (nirjas-splash-wide.jpg)
      // was removed — it was bundled but shown nowhere since Phase 3
      // made the splash a typographic cover (§9.1); the square art on
      // About is the only brand image in production. The file is kept
      // in slim-backup-2026-11-28 if it is ever wanted back.
      const path = 'assets/brand/nirjas-about-square.jpg';
      final data = await rootBundle.load(path);
      expect(data.lengthInBytes, greaterThan(10000), reason: path);
    });

    testWidgets(
        'splash shows the typographic cover, no old wordmark',
        (tester) async {
      await tester.pumpWidget(_host(SplashScreen(state: sharedState)));
      await _pump(tester);
      // Phase 3 (guide §9.1): the splash is the typographic cover —
      // the নির্যাস wordmark as a black sticker on a sand block —
      // not the wide banner artwork (that art lives on About now).
      expect(find.text('নির্যাস'), findsOneWidget);
      expect(find.text('NIRJAS'), findsOneWidget);
      expect(_brandImage('assets/brand/nirjas-splash-wide.jpg'),
          findsNothing);
      expect(find.text('সারাংশ'), findsNothing);
      expect(find.text('জানুন • শিখুন • এগিয়ে যান'), findsNothing);
      // Fresh-install default language is English.
      expect(find.text('Loading…'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('splash error state offers retry', (tester) async {
      var retried = false;
      await tester.pumpWidget(_host(SplashScreen(
        state: sharedState,
        error: 'Could not load.',
        onRetry: () => retried = true,
      )));
      await _pump(tester);
      // The new splash has no banner art; the error text and the
      // retry button are below the typographic cover.
      expect(find.text('Could not load.'), findsOneWidget);
      expect(_brandImage('assets/brand/nirjas-splash-wide.jpg'),
          findsNothing);
      await tester.tap(find.text('Try again'));
      expect(retried, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('About page shows the square artwork whole', (tester) async {
      await tester.pumpWidget(
          _host(Scaffold(body: ProfileScreen(state: sharedState))));
      await _pump(tester);
      // ProfileScreen is a lazily-built ListView: the About section
      // does not exist in the tree until it is scrolled into view.
      // scrollUntilVisible cannot be used here: its default
      // find.byType(Scrollable) matches more than one Scrollable
      // in this tree and throws "Too many elements". Drag manually
      // until the key is built, as in word_links_test.
      final finder = find.byKey(const ValueKey('aboutBrandArt'));
      var found = false;
      for (var i = 0; i < 12 && !found; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -600));
        await _pump(tester);
        found = finder.evaluate().isNotEmpty;
      }
      expect(found, isTrue);
      final image = tester.widget<Image>(finder);
      expect(image.fit, BoxFit.contain);
      expect(tester.takeException(), isNull);
    });

    test('splash text stays readable on the brand paper', () {
      // Progress/primary, near-black ink, secondary ink — on cream.
      // (Legacy teal deleted in M2; splash spinner is primaryDark.)
      expect(_contrast(AppColors.primaryDark, AppColors.brandPaper),
          greaterThanOrEqualTo(4.5));
      expect(_contrast(AppColors.ink, AppColors.brandPaper),
          greaterThanOrEqualTo(4.5));
      expect(_contrast(AppColors.inkSecondary, AppColors.brandPaper),
          greaterThanOrEqualTo(4.5));
    });
  });

  group('app icon wiring (option D, simplified N)', () {
    const densities = ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi'];
    const launcherSizes = {
      'mdpi': 48,
      'hdpi': 72,
      'xhdpi': 96,
      'xxhdpi': 144,
      'xxxhdpi': 192,
    };
    const layerSizes = {
      'mdpi': 108,
      'hdpi': 162,
      'xhdpi': 216,
      'xxhdpi': 324,
      'xxxhdpi': 432,
    };

    test('legacy launcher + round icons exist at the right size', () {
      for (final d in densities) {
        for (final name in ['ic_launcher.png', 'ic_launcher_round.png']) {
          final path =
              'android/app/src/main/res/mipmap-$d/$name';
          expect(File(path).existsSync(), isTrue, reason: path);
          final size = _pngSize(path);
          expect(size.width, launcherSizes[d], reason: path);
          expect(size.height, launcherSizes[d], reason: path);
        }
      }
    });

    test('adaptive foreground + background exist at the right size', () {
      for (final d in densities) {
        for (final name in [
          'ic_launcher_foreground.png',
          'ic_launcher_background.png',
        ]) {
          final path =
              'android/app/src/main/res/mipmap-$d/$name';
          expect(File(path).existsSync(), isTrue, reason: path);
          final size = _pngSize(path);
          expect(size.width, layerSizes[d], reason: path);
          expect(size.height, layerSizes[d], reason: path);
        }
      }
    });

    test('adaptive XML points at the mipmap background layer', () {
      for (final name in ['ic_launcher.xml', 'ic_launcher_round.xml']) {
        final path =
            'android/app/src/main/res/mipmap-anydpi-v26/$name';
        final text = File(path).readAsStringSync();
        expect(text, contains('@mipmap/ic_launcher_background'));
        expect(text, contains('@mipmap/ic_launcher_foreground'));
        expect(text, isNot(contains('@color/ic_launcher_background')));
      }
      // The old red background colour is gone entirely.
      expect(
          File('android/app/src/main/res/values/colors.xml').existsSync(),
          isFalse);
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(manifest, contains('android:icon="@mipmap/ic_launcher"'));
    });

    test('Play Store 512 icon exists at the right size', () {
      // The release asset lives in Trisha's verified icon build dir,
      // outside the app package (it is uploaded to the Play Console,
      // not bundled in the APK). This test runs from app/, so the
      // workspace-relative path is two levels up.
      const path = '../../nirjas-logo/final/nirjas-play-icon-512.png';
      expect(File(path).existsSync(), isTrue, reason: path);
      final size = _pngSize(path);
      expect(size.width, 512);
      expect(size.height, 512);
    });
  });
}
