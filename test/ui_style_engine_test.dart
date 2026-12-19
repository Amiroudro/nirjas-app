/// P1 Style Engine tests: schema v2 + migration, StyleSpec
/// validation/resolution, per-node isolation, presentation
/// replacement with semantics guard, staged Apply/Cancel,
/// undo/redo, reset levels, persistence, explanation dedup,
/// dark-mode accent harmony, editor behaviour.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/story_layout.dart';
import 'package:nirjas/ui_engine/ui_engine.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/remember_fact_cards.dart';
import 'package:nirjas/widgets/remember_mosaic.dart';
import 'package:nirjas/widgets/ui_style_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

FactTile _tile({
  required String label,
  required String value,
  String? original,
  bool isNumeric = true,
  String? explanation,
}) =>
    FactTile(
      label: label,
      value: value,
      original: original,
      isNumeric: isNumeric,
      displayValue: value,
      explanation: explanation,
    );

void main() {
  group('schema v2 + style validation', () {
    test('v1 document migrates; invalid style fields drop with issues', () {
      final result = parseUiProfile({
        'schema_version': 1,
        'profile_id': 'custom',
        'name': 'Custom',
        'screens': {
          'home': {
            'root': {
              'id': 'home.root',
              'type': 'layout.column',
              'children': [
                {
                  'id': 'home.hero',
                  'type': 'home.hero',
                  'style': {
                    'background': {'color': '#12AB34'},
                    'textColor': 'not-a-colour',
                    'fontScale': 9,
                    'shape': 'hexagon',
                    'mysteryField': true,
                  },
                },
              ],
            },
          },
        },
      });
      expect(result.ok, isTrue);
      expect(result.profile!.schemaVersion, kUiSchemaVersion);
      final hero =
          result.profile!.screen('home')!.root.findById('home.hero')!;
      expect(hero.styleSpec.backgroundColor, '#12AB34');
      expect(hero.styleSpec.textColor, isNull);
      expect(hero.styleSpec.fontScale, 1.6); // clamped
      expect(hero.styleSpec.shape, isNull);
      expect(result.issues.length, greaterThanOrEqualTo(3));
      expect(result.issues.every((i) => !i.fatal), isTrue);
    });

    test('full StyleSpec round-trips through JSON', () {
      const spec = StyleSpec(
        backgroundColor: 'token:sage',
        gradient: UiGradientSpec(['#FF0000', 'token:sky'], 'diagonal'),
        textColor: '#111111',
        accentColor: 'token:accent',
        chartColor: '#00FF00',
        chartSecondaryColor: '#0000FF',
        fontFamily: 'Kalpana',
        fontScale: 1.2,
        fontWeight: 700,
        textAlign: 'center',
        shape: 'soft',
        border: UiBorderSpec(width: 3, color: '#123456', style: 'solid'),
        shadow: UiShadowSpec(
            enabled: true, offsetX: 5, offsetY: -2, blur: 6, color: '#000000'),
        padding: 20.0,
        margin: [1.0, 2.0, 3.0, 4.0],
        spacing: 10,
        sizePreset: 'large',
        opacity: 0.9,
        decorative: UiDecorativeSpec(visible: true, style: 'dots'),
        chart: UiChartSpec(ringThickness: 18, barHeight: 24),
      );
      final issues = <UiConfigIssue>[];
      final parsed = StyleSpec.parse(spec.toJson(), issues);
      expect(issues, isEmpty);
      expect(jsonEncode(parsed.toJson()), jsonEncode(spec.toJson()));
    });

    test('gradient needs 2+ valid stops; stops capped at 4', () {
      final issues = <UiConfigIssue>[];
      final one = StyleSpec.parse({
        'gradient': {
          'stops': ['#FF0000', 'bogus'],
          'direction': 'sideways',
        },
      }, issues);
      expect(one.gradient, isNull);
      final many = StyleSpec.parse({
        'gradient': {
          'stops': ['#111111', '#222222', '#333333', '#444444', '#555555'],
          'direction': 'horizontal',
        },
      }, []);
      expect(many.gradient!.stops.length, 4);
      expect(many.gradient!.direction, 'horizontal');
    });

    test('colour resolution: hex exact, token via resolver', () {
      const spec = StyleSpec(backgroundColor: '#12AB34', textColor: 'token:ink');
      expect(spec.background(Brightness.light, null),
          const Color(0xFF12AB34));
      expect(spec.text(Brightness.dark, nirjasColorToken),
          AppColors.inkFor(Brightness.dark));
      expect(spec.text(Brightness.dark, null), isNull);
    });
  });

  group('controller: isolation, replacement, history, staging', () {
    test('setNodeStyle touches only that node; screens isolated', () async {
      final controller = UiProfileController(store: MemoryUiProfileStore());
      await controller.ensureLoaded();
      controller.setNodeStyle('remember', 'remember.kind.donutPercent',
          {'background': {'color': '#FF0000'}});
      final donut = controller
          .screen('remember')!
          .root
          .findById('remember.kind.donutPercent')!;
      final poster = controller
          .screen('remember')!
          .root
          .findById('remember.kind.posterFigure')!;
      expect(donut.styleSpec.backgroundColor, '#FF0000');
      expect(poster.style, isEmpty);
      // Home untouched by Remember styling (scoping rule).
      for (final node in controller.screen('home')!.root.walk) {
        expect(node.style, isEmpty, reason: node.id);
      }
    });

    test('replaceNodeType preserves id/props/style/bindings/actions',
        () async {
      final controller = UiProfileController(store: MemoryUiProfileStore());
      await controller.ensureLoaded();
      controller.setNodeStyle(
          'home', 'home.hero', {'background': {'color': '#00FF00'}});
      controller.replaceNodeType('home', 'home.hero', 'home.heroAlt');
      final hero =
          controller.screen('home')!.root.findById('home.hero')!;
      expect(hero.type, 'home.heroAlt');
      expect(hero.styleSpec.backgroundColor, '#00FF00');
      expect(hero.dataBinding!.source, 'edition.today.stories');
      expect(hero.actions['openStory']!.id, 'story.open');
      expect(hero.actions['openStory']!.params['depth'], 'quick');
    });

    test('undo/redo across applied edits', () async {
      final controller = UiProfileController(store: MemoryUiProfileStore());
      await controller.ensureLoaded();
      controller.setNodeStyle(
          'home', 'home.hero', {'background': {'color': '#FF0000'}});
      controller.setVisible('home', 'home.ticker', false);
      expect(controller.canUndo, isTrue);
      controller.undo();
      expect(
          controller.screen('home')!.root.findById('home.ticker')!.visible,
          isTrue);
      controller.undo();
      expect(
          controller
              .screen('home')!
              .root
              .findById('home.hero')!
              .styleSpec
              .backgroundColor,
          isNull);
      controller.redo();
      expect(
          controller
              .screen('home')!
              .root
              .findById('home.hero')!
              .styleSpec
              .backgroundColor,
          '#FF0000');
    });

    test('staging: cancel restores + storage untouched; apply persists',
        () async {
      final store = MemoryUiProfileStore();
      final controller = UiProfileController(store: store);
      await controller.ensureLoaded();

      controller.beginStaging();
      controller.setNodeStyle(
          'home', 'home.hero', {'background': {'color': '#FF0000'}});
      // Live preview sees it; storage does not.
      expect(
          controller
              .screen('home')!
              .root
              .findById('home.hero')!
              .styleSpec
              .backgroundColor,
          '#FF0000');
      expect(store.value, isNull);
      controller.cancelStaging();
      expect(
          controller
              .screen('home')!
              .root
              .findById('home.hero')!
              .styleSpec
              .backgroundColor,
          isNull);
      expect(store.value, isNull);

      controller.beginStaging();
      controller.setNodeStyle(
          'home', 'home.hero', {'background': {'color': '#0000FF'}});
      controller.applyStaging();
      expect(store.value, isNotNull);
      // One undo reverts the whole applied session.
      controller.undo();
      expect(
          controller
              .screen('home')!
              .root
              .findById('home.hero')!
              .styleSpec
              .backgroundColor,
          isNull);
    });

    test('styles persist across restart; reset levels work', () async {
      final store = MemoryUiProfileStore();
      final first = UiProfileController(store: store);
      await first.ensureLoaded();
      first.setNodeStyle('remember', 'remember.kind.donutPercent', {
        'gradient': {
          'stops': ['#FF0000', '#0000FF'],
          'direction': 'vertical',
        },
      });
      first.replaceNodeType('remember', 'remember.kind.donutPercent',
          'remember.tile.progressBar');
      await Future<void>.delayed(Duration.zero);

      final second = UiProfileController(store: store);
      await second.ensureLoaded();
      final donut = second
          .screen('remember')!
          .root
          .findById('remember.kind.donutPercent')!;
      expect(donut.type, 'remember.tile.progressBar');
      expect(donut.styleSpec.gradient!.stops, ['#FF0000', '#0000FF']);

      // Component reset clears style only.
      second.resetNodeStyle('remember', 'remember.kind.donutPercent');
      expect(
          second
              .screen('remember')!
              .root
              .findById('remember.kind.donutPercent')!
              .style,
          isEmpty);
      // Screen reset restores type too, other screens intact.
      second.setNodeStyle(
          'home', 'home.hero', {'background': {'color': '#FF0000'}});
      second.resetScreen('remember');
      expect(
          second
              .screen('remember')!
              .root
              .findById('remember.kind.donutPercent')!
              .type,
          'remember.tile.donutPercent');
      expect(
          second
              .screen('home')!
              .root
              .findById('home.hero')!
              .styleSpec
              .backgroundColor,
          '#FF0000');
      // Global reset.
      await second.reset();
      expect(second.isDefault, isTrue);
      expect(store.value, isNull);
    });
  });

  group('presentation replacement guard', () {
    test('growth/decline can never become a share donut', () {
      final growth = classifyRememberVisual(
          _tile(label: 'আমদানি এলসি কত বেড়েছে?', value: '৪১%'));
      expect(growth.kind, RememberVisualKind.growthPercent);
      expect(supportedPresentationsFor(growth),
          isNot(contains(RememberVisualKind.donutPercent)));
      final decline = classifyRememberVisual(
          _tile(label: 'রেমিট্যান্স কত কমেছে?', value: '৩১%'));
      expect(supportedPresentationsFor(decline),
          isNot(contains(RememberVisualKind.donutPercent)));
    });

    test('share offers donut/progress/poster; comparison bars/poster', () {
      final share = classifyRememberVisual(
          _tile(label: 'মোটে অংশ কত?', value: '৩০.৫%'));
      expect(
          supportedPresentationsFor(share),
          containsAll([
            RememberVisualKind.donutPercent,
            RememberVisualKind.progressBar,
            RememberVisualKind.posterFigure,
          ]));
      final comparison = classifyRememberVisual(_tile(
        label: 'রেমিট্যান্স কত?',
        value: '৫৬৭ মিলিয়ন ডলার',
        original:
            'ইসলামী ব্যাংকগুলো ৫৬৭ মিলিয়ন ডলার রেমিট্যান্স এনেছে; আগের বছর তা ছিল ৮১৮ মিলিয়ন ডলার।',
      ));
      expect(comparison.kind, RememberVisualKind.comparisonBars);
      expect(
          supportedPresentationsFor(comparison),
          containsAll([
            RememberVisualKind.comparisonBars,
            RememberVisualKind.posterFigure,
          ]));
    });
  });

  group('explanation/source dedup', () {
    test('explanation repeating source is dropped; source complete', () {
      final lines = rememberDisplayLines(_tile(
        label: 'কত কমেছে?',
        value: '৩১%',
        original: 'সেপ্টেম্বরে রেমিট্যান্স প্রায় ৩১% কমেছে।',
        explanation: 'রেমিট্যান্স প্রায় ৩১% কমেছে',
      ));
      expect(lines.source, 'সেপ্টেম্বরে রেমিট্যান্স প্রায় ৩১% কমেছে।');
      expect(lines.explanation, isNull);
    });

    test('explanation adding information is kept', () {
      final lines = rememberDisplayLines(_tile(
        label: 'কত কমেছে?',
        value: '৩১%',
        original: 'সেপ্টেম্বরে রেমিট্যান্স প্রায় ৩১% কমেছে।',
        explanation: 'এটি গত তিন বছরের মধ্যে সর্বনিম্ন মাসিক প্রবাহ।',
      ));
      expect(lines.source, isNotNull);
      expect(lines.explanation, isNotNull);
    });

    test('no source → explanation alone', () {
      final lines = rememberDisplayLines(_tile(
        label: 'কে?',
        value: 'বাংলাদেশ ব্যাংক',
        isNumeric: false,
        explanation: 'কেন্দ্রীয় ব্যাংক।',
      ));
      expect(lines.source, isNull);
      expect(lines.explanation, 'কেন্দ্রীয় ব্যাংক।');
    });
  });

  group('dark-mode accent harmony', () {
    test('light colours unchanged (approved originals)', () {
      expect(rememberFactColor(RememberFactType.money, Brightness.light),
          const Color(0xFF177245));
      expect(rememberFactColor(RememberFactType.percent, Brightness.light),
          const Color(0xFFB45309));
    });

    test('dark colours harmonized + contrast ≥4.5 on dark surface', () {
      final surface = AppColors.surfaceFor(Brightness.dark);
      for (final type in RememberFactType.values) {
        final color = rememberFactColor(type, Brightness.dark);
        expect(rememberContrastRatio(color, surface),
            greaterThanOrEqualTo(4.5),
            reason: '$type $color');
      }
    });
  });

  group('widget: styled + replaced tiles', () {
    final shareTile = _tile(
      label: 'মোট রেমিট্যান্সে অংশ কত ছিল?',
      value: '৩০.৫%',
      original: 'মোট রেমিট্যান্সে ইসলামী ব্যাংকের অংশ ছিল প্রায় ৩০.৫%।',
    );

    Future<UiProfileController> pumpSection(
      WidgetTester tester, {
      void Function(UiProfileController)? arrange,
    }) async {
      SharedPreferences.setMockInitialValues({});
      final controller = UiProfileController(store: MemoryUiProfileStore());
      await controller.ensureLoaded();
      arrange?.call(controller);
      tester.view.physicalSize = const Size(390, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: RememberSection(
              tiles: [shareTile],
              lang: 'bn',
              initiallyRevealed: true,
              uiController: controller,
            ),
          ),
        ),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      return controller;
    }

    testWidgets('default donut; replacement to progress bar keeps data',
        (tester) async {
      await pumpSection(tester);
      expect(find.text('মোটের এই অংশ'), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);

      await pumpSection(tester, arrange: (c) {
        c.replaceNodeType('remember', 'remember.kind.donutPercent',
            'remember.tile.progressBar');
      });
      // Same fact, same semantics label, bar presentation.
      expect(find.text('মোটের এই অংশ'), findsOneWidget);
      expect(find.text('৩০.৫%'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('per-kind style applies: background + border + radius',
        (tester) async {
      await pumpSection(tester, arrange: (c) {
        c.setNodeStyle('remember', 'remember.kind.donutPercent', {
          'background': {'color': '#123456'},
          'border': {'width': 5, 'color': '#FF0000', 'style': 'solid'},
          'radius': 20,
          'shadow': {'enabled': false},
          'decorative': {'visible': false},
        });
      });
      final containers = tester.widgetList<Container>(find.byType(Container));
      final styled = containers.where((c) {
        final d = c.decoration;
        return d is BoxDecoration && d.color == const Color(0xFF123456);
      });
      expect(styled, isNotEmpty);
      final decoration = styled.first.decoration! as BoxDecoration;
      expect(decoration.border!.top.width, 5);
      expect(decoration.border!.top.color, const Color(0xFFFF0000));
      expect(decoration.borderRadius, BorderRadius.circular(20));
      expect(decoration.boxShadow, isNull);
    });

    testWidgets('growth fact ignores a donut replacement (guard)',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final controller = UiProfileController(store: MemoryUiProfileStore());
      await controller.ensureLoaded();
      // Hostile/stale config: growth kind replaced with donut.
      controller.replaceNodeType('remember', 'remember.kind.growthPercent',
          'remember.tile.donutPercent');
      tester.view.physicalSize = const Size(390, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: RememberSection(
              tiles: [
                _tile(label: 'আমদানি এলসি কত বেড়েছে?', value: '৪১%'),
              ],
              lang: 'bn',
              initiallyRevealed: true,
              uiController: controller,
            ),
          ),
        ),
      ));
      await tester.pump();
      expect(find.text('বৃদ্ধি'), findsOneWidget);
      expect(find.text('মোটের এই অংশ'), findsNothing);
    });

    testWidgets('editor: change then Cancel restores; Apply persists',
        (tester) async {
      final controller = await pumpSection(tester);
      await tester.tap(find.text('রূপ বদলান'));
      await tester.pumpAndSettle();
      expect(find.text('রূপ বদলান'), findsWidgets);
      // Pick a background swatch (deep green; M2 named swatches
      // carry Bengali labels, no English tooltip).
      await tester.ensureVisible(find.text('আরও রং').first);
      await tester.tap(find.text('আরও রং').first);
      await tester.pumpAndSettle();
      final swatch = find.bySemanticsLabel('গাঢ় সবুজ').first;
      await tester.ensureVisible(swatch);
      await tester.pumpAndSettle();
      await tester.tap(swatch);
      await tester.pump();
      expect(
          controller
              .screen('remember')!
              .root
              .findById('remember.kind.donutPercent')!
              .styleSpec
              .backgroundColor,
          '#177245');
      await tester.tap(find.text('বাতিল'));
      await tester.pumpAndSettle();
      expect(
          controller
              .screen('remember')!
              .root
              .findById('remember.kind.donutPercent')!
              .style,
          isEmpty);

      await tester.tap(find.text('রূপ বদলান'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('আরও রং').first);
      await tester.tap(find.text('আরও রং').first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.bySemanticsLabel('গাঢ় সবুজ').first);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('গাঢ় সবুজ').first);
      await tester.pump();
      await tester.tap(find.text('প্রয়োগ করুন'));
      await tester.pumpAndSettle();
      expect(
          controller
              .screen('remember')!
              .root
              .findById('remember.kind.donutPercent')!
              .styleSpec
              .backgroundColor,
          '#177245');
    });
  });
}
