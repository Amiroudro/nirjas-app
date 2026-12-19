// M5: hostile import files beyond M3 coverage, migration
// rollback procedure, accessibility samples (touch targets,
// semantics, contrast, reduced motion), and performance/storage
// sanity. No device: widget-level evidence only.
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/design/theme_palettes.dart';
import 'package:nirjas/ui_engine/ui_engine.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/nirjas_components.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _palettes = {'neobrutalist', 'ink-cobalt', 'rose-pistachio'};
const _fonts = {'NotoSansBengali', 'Lipishree', 'Atma'};

UiProfileController _controller(MemoryDesignProfileStore store) {
  var tick = 0;
  final c = UiProfileController(
    profileStore: store,
    clock: () => DateTime.utc(2026, 12, 18, 12).add(Duration(seconds: tick++)),
  );
  c.paletteIds = _palettes;
  c.fontFamilies = _fonts;
  c.defaultAppearance = const UiAppearance(
    paletteId: 'neobrutalist',
    banglaFont: 'NotoSansBengali',
    themeMode: 'system',
    fontScale: 1.0,
    compactDensity: false,
    rememberPresentation: 'mosaic',
  );
  return c;
}

Map<String, dynamic> _doc() =>
    jsonDecode(jsonEncode(defaultUiProfile().toJson()))
        as Map<String, dynamic>;

ProfileImportResult _import(Object doc) => importDesignProfile(
      doc is String ? doc : jsonEncode(doc),
      paletteIds: _palettes,
      fontFamilies: _fonts,
    );

double _contrast(Color a, Color b) {
  double lum(Color c) {
    double f(double v) =>
        v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
  }

  final (hi, lo) = lum(a) >= lum(b) ? (lum(a), lum(b)) : (lum(b), lum(a));
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('hostile imports (M5 additions)', () {
    test('deep nesting is rejected/sanitized, never crashes', () {
      final doc = _doc();
      var node = <String, dynamic>{
        'id': 'deep.0',
        'type': 'home.explore',
        'visible': true,
      };
      for (var i = 1; i < 60; i++) {
        node = {
          'id': 'deep.$i',
          'type': 'layout.column',
          'visible': true,
          'children': [node],
        };
      }
      ((doc['screens'] as Map)['home'] as Map)['root'] = node;
      final r = _import(doc);
      // Either rejected with a bilingual error, or sanitized to
      // the depth bound — never a throw, never unbounded.
      if (r.ok) {
        int depth(UiNode n) =>
            n.children.isEmpty ? 1 : 1 + n.children.map(depth).reduce(math.max);
        expect(depth(r.profile!.screen('home')!.root), lessThanOrEqualTo(13));
      } else {
        expect(r.errorEn, isNotEmpty);
        expect(r.errorBn, isNotEmpty);
      }
    });

    test('duplicate node ids are fatal, not silently merged', () {
      final doc = _doc();
      final root = ((doc['screens'] as Map)['home'] as Map)['root'] as Map;
      final children = root['children'] as List;
      children.add(Map<String, dynamic>.from(children.first as Map));
      final r = _import(doc);
      expect(r.ok, isFalse);
      expect(r.errorEn, isNotEmpty);
    });

    test('node-count bomb is bounded', () {
      final doc = _doc();
      final root = ((doc['screens'] as Map)['home'] as Map)['root'] as Map;
      root['children'] = [
        for (var i = 0; i < 5000; i++)
          {'id': 'bomb.$i', 'type': 'home.explore', 'visible': true},
      ];
      final r = _import(doc);
      if (r.ok) {
        expect(r.profile!.screen('home')!.root.children.length,
            lessThanOrEqualTo(500));
      } else {
        expect(r.errorEn, isNotEmpty);
      }
    });

    test('future schema version with valid digest is refused clearly', () {
      final doc = _doc();
      doc['schema_version'] = kUiSchemaVersion + 1;
      final envelope = {
        'format': kProfileExportFormat,
        'format_version': kUiProfileFormatVersion,
        'profile': doc,
        'integrity': {
          'algorithm': 'sha256',
          'digest': sha256Hex(utf8.encode(canonicalJson(doc))),
        },
      };
      final r = _import(envelope);
      expect(r.ok, isFalse);
      expect(r.errorEn!.toLowerCase(), contains('newer'));
    });

    test('oversized name/description are capped, markup stays inert text',
        () {
      final doc = _doc();
      doc['name'] = '<script>alert(1)</script>${'x' * 500}';
      doc['description'] = 'y' * 5000;
      final r = _import(doc);
      expect(r.ok, isTrue, reason: '${r.issues}');
      expect(r.profile!.name.length, lessThanOrEqualTo(80));
      expect(r.profile!.description.length, lessThanOrEqualTo(280));
    });

    test('wrong-typed fields never throw', () {
      for (final bad in [
        '{"format":"nirjas-design-profile","profile":42}',
        '{"format":"nirjas-design-profile","profile":{"screens":[]}}',
        '{"format":"nirjas-design-profile","profile":{"screens":{"home":{"root":"x"}}}}',
        '{"format":"nirjas-design-profile","format_version":"one","profile":{}}',
        '',
        'null',
        '{"format":"nirjas-design-profile","profile":{"theme_overrides":{"appearance":{"font_scale":"huge"}}}}',
      ]) {
        final r = _import(bad);
        expect(r.ok, isFalse, reason: bad);
        expect(r.errorBn, isNotEmpty, reason: bad);
      }
    });

    test('export size is compact and re-importable', () async {
      SharedPreferences.setMockInitialValues({});
      final c = _controller(MemoryDesignProfileStore());
      await c.ensureLoaded();
      final p = c.createProfile(name: 'Compact', activate: true);
      c.updateAppearanceField(paletteId: 'ink-cobalt');
      final text = exportDesignProfile(c.profileById(p.profileId)!);
      expect(utf8.encode(text).length, lessThan(32 * 1024));
      expect(_import(text).ok, isTrue);
    });
  });

  group('migration rollback procedure', () {
    test('deleting index+profiles, keeping mirror, restores safely',
        () async {
      SharedPreferences.setMockInitialValues({});
      final store = MemoryDesignProfileStore();
      final c = _controller(store);
      await c.ensureLoaded();
      final p = c.createProfile(name: 'Rollback me', activate: true);
      c.setVisible('home', 'home.ticker', false);
      await Future<void>.delayed(Duration.zero);
      expect(store.legacyMirror, isNotNull,
          reason: 'active profile mirrored for older builds');
      expect(store.profiles.keys, contains(p.profileId));

      // Documented manual rollback: remove index + per-profile
      // files, keep/restore active_profile.json (the mirror).
      final rolled = MemoryDesignProfileStore(legacy: store.legacyMirror);
      final c2 = _controller(rolled);
      await c2.ensureLoaded();
      // The mirror migrates back as a preserved profile with the
      // same layout — no crash, no learning data involved.
      expect(c2.isDefault, isFalse);
      expect(
          c2.screen('home')!.root.findById('home.ticker')!.visible, isFalse);
    });

    test('P0-shape document (no appearance/nav/metadata) migrates',
        () async {
      final doc = _doc()
        ..remove('theme_overrides')
        ..remove('nav')
        ..remove('description')
        ..remove('created_at')
        ..remove('modified_at')
        ..remove('format_version');
      doc['profile_id'] = 'custom';
      doc['name'] = 'Custom';
      SharedPreferences.setMockInitialValues({});
      final store = MemoryDesignProfileStore(legacy: jsonEncode(doc));
      final c = _controller(store);
      await c.ensureLoaded();
      expect(c.migratedLegacy, isTrue);
      expect(store.backup, isNotNull);
      expect(c.screen('home'), isNotNull);
      expect(c.screen('remember'), isNotNull);
    });
  });

  group('accessibility samples', () {
    test('text contrast pairs pass 4.5:1 in light and dark', () {
      for (final b in Brightness.values) {
        final bg = AppColors.backgroundFor(b);
        final surface = AppColors.surfaceFor(b);
        for (final fg in [
          AppColors.textPrimaryFor(b),
          AppColors.textSecondaryFor(b),
          AppColors.accentFor(b),
        ]) {
          expect(_contrast(fg, bg), greaterThanOrEqualTo(4.5),
              reason: '$b on background');
          expect(_contrast(fg, surface), greaterThanOrEqualTo(4.5),
              reason: '$b on surface');
        }
        // Selected-chip/tab pairing: black on sand fill.
        expect(
            _contrast(AppColors.onBrightFill,
                AppColors.secondaryFillFor(b)),
            greaterThanOrEqualTo(4.5),
            reason: '$b selected fill');
      }
    });

    testWidgets('touch targets and semantics on key controls',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: Column(children: [
            NirjasChip(label: 'Preview', selected: false, onSelected: (_) {}),
            NirjasButton(label: 'Start quiz', onPressed: () {}),
            NirjasIconButton(
                icon: Icons.arrow_back,
                tooltip: 'Back',
                semanticLabel: 'Back',
                onPressed: () {}),
          ]),
        ),
      ));
      for (final label in ['Preview', 'Start quiz', 'Back']) {
        final finder = find.bySemanticsLabel(label);
        expect(finder, findsWidgets, reason: label);
        final size = tester.getSize(finder.first);
        expect(size.height, greaterThanOrEqualTo(48),
            reason: '$label target height ${size.height}');
      }
      handle.dispose();
    });

    testWidgets('reduced motion collapses durations to zero',
        (tester) async {
      late Duration normal, reduced;
      await tester.pumpWidget(MaterialApp(
        home: Builder(builder: (context) {
          normal = AppMotion.duration(context, AppMotion.press);
          return const SizedBox();
        }),
      ));
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(builder: (context) {
            reduced = AppMotion.duration(context, AppMotion.press);
            return const SizedBox();
          }),
        ),
      ));
      expect(normal, AppMotion.press);
      expect(reduced, Duration.zero);
    });
  });

  group('performance / storage sanity (test-level)', () {
    test('profile switch is one notify, no repeated work', () async {
      SharedPreferences.setMockInitialValues({});
      final store = MemoryDesignProfileStore();
      final c = _controller(store);
      await c.ensureLoaded();
      final a = c.createProfile(name: 'A');
      final b = c.createProfile(name: 'B');
      var notifies = 0;
      c.addListener(() => notifies++);
      c.activateProfile(a.profileId);
      c.activateProfile(b.profileId);
      c.activateProfile(kUiDefaultProfileId);
      expect(notifies, 3, reason: 'one notify per switch (scoped rebuild)');
      // Storage stays compact: one small JSON per profile.
      await Future<void>.delayed(Duration.zero);
      for (final entry in store.profiles.entries) {
        expect(utf8.encode(entry.value).length, lessThan(32 * 1024),
            reason: entry.key);
      }
    });

    test('all palettes keep a readable selected-fill pairing', () {
      for (final palette in nirjasPalettes) {
        setActivePalette(palette);
        for (final b in Brightness.values) {
          expect(
              _contrast(AppColors.onBrightFill,
                  AppColors.secondaryFillFor(b)),
              greaterThanOrEqualTo(4.5),
              reason: '${palette.id} $b');
          expect(
              _contrast(AppColors.textPrimaryFor(b),
                  AppColors.backgroundFor(b)),
              greaterThanOrEqualTo(4.5),
              reason: '${palette.id} $b ink');
        }
      }
      resetActivePalette();
    });
  });
}
