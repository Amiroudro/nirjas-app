/// M2 design-system tests (2026-12-18): semantic tokens, block
/// shadow opt-in + border intent + tap semantics, merged
/// components, header grammar, editor grammar, dark contrast.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/design/neobrutalist_tokens.dart';
import 'package:nirjas/ui_engine/ui_style.dart';
import 'package:nirjas/ui_engine/ui_style_editor.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/nirjas_components.dart';
import 'package:nirjas/widgets/nirjas_header.dart';
import 'package:nirjas/widgets/ui_style_tokens.dart';

double _ratio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

Widget _host(Widget child, {Brightness brightness = Brightness.light}) {
  return MaterialApp(
    theme: brightness == Brightness.dark
        ? buildDarkTheme()
        : buildLightTheme(),
    home: Scaffold(body: child),
  );
}

BoxDecoration _decorationOf(WidgetTester tester, Finder finder) {
  final container = tester.widget<Container>(
    find.descendant(of: finder, matching: find.byType(Container)).first,
  );
  return container.decoration! as BoxDecoration;
}

void main() {
  group('semantic tokens', () {
    test('facade resolves light + dark', () {
      expect(AppColors.backgroundFor(Brightness.light), AppColors.ground);
      expect(AppColors.backgroundFor(Brightness.dark), NeoColors.darkCanvas);
      expect(AppColors.elevatedSurfaceFor(Brightness.dark),
          NeoColors.darkSurfaceSoft);
      expect(AppColors.textPrimaryFor(Brightness.dark), NeoColors.darkInk);
      expect(AppColors.borderFor(Brightness.light), AppColors.ink);
      expect(AppColors.secondaryFillFor(Brightness.dark),
          NeoColors.darkSecondary);
      expect(AppColors.accentFillFor(Brightness.dark), NeoColors.darkAccent);
      // Accent fill and accent text are different colours by design.
      expect(AppColors.accentFillFor(Brightness.light),
          isNot(AppColors.accentFor(Brightness.light)));
    });

    test('spacing/icon/shape/motion tokens', () {
      expect(AppSpacing.s2, 2);
      expect(AppSpacing.s6, 6);
      expect(AppSpacing.sectionGap, NeoSpacing.sectionGap);
      expect(AppIconSizes.standard, 24);
      expect(AppShapes.container, AppShapes.card);
      expect(AppShapes.control, AppShapes.chip);
      expect(AppShapes.readingContainer.borderWidth,
          AppShapes.strongBorderWidth);
      expect(AppMotion.reveal, AppMotion.tierFade);
    });

    test('dark text pairings pass 4.5:1 on canvas AND surface', () {
      for (final bg in [NeoColors.darkCanvas, NeoColors.darkSurface]) {
        for (final fg in [
          NeoColors.darkInk,
          NeoColors.darkMuted,
          NeoColors.darkTextAccent,
          NeoColors.darkTextSuccess,
          NeoColors.darkTextError,
          NeoColors.darkTextInfo,
          NeoColors.darkWarning,
        ]) {
          expect(_ratio(fg, bg), greaterThanOrEqualTo(4.5),
              reason: '$fg on $bg');
        }
      }
      // Black text on dark accent/secondary fills.
      expect(_ratio(Colors.black, NeoColors.darkAccent),
          greaterThanOrEqualTo(4.5));
      expect(_ratio(Colors.black, NeoColors.darkSecondary),
          greaterThanOrEqualTo(4.5));
      // Warning text on light.
      expect(
          _ratio(AppColors.warningFor(Brightness.light), AppColors.ground),
          greaterThanOrEqualTo(4.5));
    });
  });

  group('NirjasBlock', () {
    testWidgets('flat by default, standard border', (tester) async {
      await tester.pumpWidget(_host(
        const NirjasBlock(child: Text('quiet')),
      ));
      final deco = _decorationOf(tester, find.byType(NirjasBlock));
      expect(deco.boxShadow, isNull);
      expect(deco.border!.top.width, AppShapes.hairlineWidth);
    });

    testWidgets('shadow opt-in via elevation and legacy shadow',
        (tester) async {
      await tester.pumpWidget(_host(
        const Column(children: [
          NirjasBlock(
              elevation: NirjasElevation.raised, child: Text('raised')),
          NirjasBlock(shadow: true, child: Text('legacy')),
          NirjasBlock(
              elevation: NirjasElevation.hero,
              shadow: false,
              child: Text('forced flat')),
        ]),
      ));
      final blocks = find.byType(NirjasBlock);
      expect(_decorationOf(tester, blocks.at(0)).boxShadow, isNotEmpty);
      expect(_decorationOf(tester, blocks.at(1)).boxShadow, isNotEmpty);
      expect(_decorationOf(tester, blocks.at(2)).boxShadow, isNull);
    });

    testWidgets('border intent levels', (tester) async {
      await tester.pumpWidget(_host(
        const Column(children: [
          NirjasBlock(
              borderIntent: NirjasBorderIntent.subtle, child: Text('a')),
          NirjasBlock(
              borderIntent: NirjasBorderIntent.emphasis, child: Text('b')),
          NirjasBlock(
              borderIntent: NirjasBorderIntent.none, child: Text('c')),
        ]),
      ));
      final blocks = find.byType(NirjasBlock);
      expect(_decorationOf(tester, blocks.at(0)).border!.top.width, 1.5);
      expect(_decorationOf(tester, blocks.at(1)).border!.top.width, 3);
      expect(_decorationOf(tester, blocks.at(2)).border, isNull);
    });

    testWidgets('tappable block is a button and fires', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_host(
        NirjasBlock(
          onTap: () => taps++,
          semanticLabel: 'খবর খুলুন',
          child: const Text('headline'),
        ),
      ));
      expect(find.bySemanticsLabel('খবর খুলুন'), findsOneWidget);
      await tester.tap(find.byType(NirjasBlock));
      expect(taps, 1);
      final size = tester.getSize(find.byType(NirjasBlock));
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets('reading block is subtle and flat', (tester) async {
      await tester.pumpWidget(_host(
        const NirjasReadingBlock(child: Text('article')),
      ));
      final deco = _decorationOf(tester, find.byType(NirjasReadingBlock));
      expect(deco.boxShadow, isNull);
      expect(deco.border!.top.width, 1.5);
    });
  });

  group('merged components', () {
    testWidgets('pressable block, rect tag, section label render',
        (tester) async {
      var taps = 0;
      await tester.pumpWidget(_host(
        Column(children: [
          NirjasPressableBlock(
            color: AppColors.sage,
            onTap: () => taps++,
            semanticLabel: 'অর্থ',
            child: const Text('meaning'),
          ),
          NirjasRectTag(label: 'NOUN', background: AppColors.accent),
          const NirjasSectionLabel(label: 'বাংলা অর্থ'),
        ]),
      ));
      expect(find.text('NOUN'), findsOneWidget);
      expect(find.text('বাংলা অর্থ'), findsOneWidget);
      await tester.tap(find.byType(NirjasPressableBlock));
      expect(taps, 1);
    });

    testWidgets('chip target is 48 and selected semantics exist',
        (tester) async {
      await tester.pumpWidget(_host(
        NirjasChip(label: 'BCS', selected: true, onSelected: (_) {}),
      ));
      expect(tester.getSize(find.byType(NirjasChip)).height,
          greaterThanOrEqualTo(48));
      final node = tester.getSemantics(find.byType(NirjasChip));
      expect(node.label, 'BCS');
    });
  });

  group('header grammar', () {
    testWidgets('NirjasAppBar shows kicker, title, rule', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        home: const Scaffold(
          appBar: NirjasAppBar(title: 'শব্দ', kicker: 'আজকের সংস্করণ'),
          body: Text('body'),
        ),
      ));
      expect(find.text('শব্দ'), findsOneWidget);
      expect(find.text('আজকের সংস্করণ'), findsOneWidget);
    });

    testWidgets('NirjasHeader with subtitle and rule', (tester) async {
      await tester.pumpWidget(_host(
        const NirjasHeader(title: 'অনুশীলন', subtitle: 'প্রতিদিনের কাজ', rule: true),
      ));
      expect(find.text('অনুশীলন'), findsOneWidget);
      expect(find.text('প্রতিদিনের কাজ'), findsOneWidget);
    });
  });

  group('editor grammar', () {
    test('Bengali copy labels every raw value', () {
      const copy = UiStyleEditorCopy.bengali();
      for (final s in kUiShapeNames) {
        expect(copy.shapeLabel(s), isNot(s), reason: s);
      }
      for (final s in kUiSizePresets) {
        expect(copy.sizeLabel(s), isNot(s), reason: s);
      }
      for (final s in kUiDecorativeStyles) {
        expect(copy.decorativeLabel(s), isNot(s), reason: s);
      }
      for (final s in kUiGradientDirections) {
        expect(copy.directionLabel(s), isNot(s), reason: s);
      }
      expect(copy.fontLabel('AnekBangla'), 'অনেক বাংলা');
      expect(copy.hexHint, isNot('#RRGGBB'));
    });

    testWidgets('panel shows human labels, grouped swatches, hex hidden',
        (tester) async {
      await tester.pumpWidget(_host(
        UiStyleEditorPanel(
          spec: StyleSpec.empty,
          onChanged: (_) {},
          swatches: nirjasStyleSwatchesFor('bn'),
          fontFamilies: nirjasStyleFonts,
          colorResolver: nirjasColorToken,
          copy: const UiStyleEditorCopy.bengali(),
        ),
      ));
      await tester.pumpAndSettle();
      // Human Bengali labels, no raw enum chips.
      expect(find.text('চারকোনা'), findsOneWidget);
      expect(find.text('box'), findsNothing);
      expect(find.text('compact'), findsNothing);
      // Semantic swatch groups with named swatches.
      expect(find.text('থিমের রং'), findsWidgets);
      expect(find.text('প্রধান রং'), findsWidgets);
      // Hex field is advanced-only: toggle visible, field hidden.
      expect(find.text('নিজের রঙের কোড (উন্নত)'), findsWidgets);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('low-contrast pair warns, does not block', (tester) async {
      const spec = StyleSpec(
        backgroundColor: '#FFFFFF',
        textColor: '#EEEEEE',
      );
      await tester.pumpWidget(_host(
        UiStyleEditorPanel(
          spec: spec,
          onChanged: (_) {},
          swatches: nirjasStyleSwatches,
          fontFamilies: nirjasStyleFonts,
          colorResolver: nirjasColorToken,
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.textContaining('hard to read'), findsOneWidget);
    });
  });
}
