// M3 design profiles: model, storage, manager operations,
// appearance ownership, import/export security, migration,
// learning-data isolation, and the spec §16 workflow proof.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/screens/profile_manager_screen.dart';
import 'package:nirjas/services/design_profile_host.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/ui_engine/ui_engine.dart';
import 'package:nirjas/widgets/remember_mosaic.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _palettes = {'neobrutalist', 'ink-cobalt', 'carbon'};
const _fonts = {'NotoSansBengali', 'Lipishree', 'Atma'};

UiProfileController _controller(
  MemoryDesignProfileStore store, {
  DateTime Function()? clock,
}) {
  var tick = 0;
  final c = UiProfileController(
    profileStore: store,
    clock: clock ??
        () => DateTime.utc(2026, 12, 18, 12).add(Duration(seconds: tick++)),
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

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('model + storage', () {
    test('metadata round-trips; default is permanent and unstored', () async {
      SharedPreferences.setMockInitialValues({});
      final store = MemoryDesignProfileStore();
      final c = _controller(store);
      await c.ensureLoaded();
      expect(c.isDefault, isTrue);
      expect(c.profileMetas.single.isDefault, isTrue);
      expect(store.profiles, isEmpty);

      final created = c.createProfile(
          name: 'Study desk', description: 'Calm ink', activate: true);
      await _settle();
      expect(store.profiles.keys, [created.profileId]);
      expect(store.activeId, created.profileId);
      final stored =
          parseUiProfile(jsonDecode(store.profiles[created.profileId]!))
              .profile!;
      expect(stored.name, 'Study desk');
      expect(stored.description, 'Calm ink');
      expect(stored.createdAt, isNotNull);
      expect(stored.modifiedAt, isNotNull);
      expect(stored.formatVersion, kUiProfileFormatVersion);
      expect(stored.schemaVersion, kUiSchemaVersion);

      // Restart: same library, same active profile.
      final c2 = _controller(store);
      await c2.ensureLoaded();
      expect(c2.activeId, created.profileId);
      expect(c2.profile.name, 'Study desk');
    });

    test('editing the default forks; default never mutates', () async {
      SharedPreferences.setMockInitialValues({});
      final store = MemoryDesignProfileStore();
      final c = _controller(store);
      await c.ensureLoaded();
      c.setVisible('home', 'home.ticker', false);
      await _settle();
      expect(c.isDefault, isFalse);
      expect(c.profile.name, 'My design');
      final forkId = c.activeId;
      // Default still pristine.
      final def = c.profileById(kUiDefaultProfileId)!;
      expect(def.screen('home')!.root.findById('home.ticker')!.visible,
          isTrue);
      expect(store.profiles.containsKey(kUiDefaultProfileId), isFalse);
      // Rename/delete of default are refused.
      expect(c.renameProfile(kUiDefaultProfileId, 'Hacked'), isFalse);
      expect(await c.deleteProfile(kUiDefaultProfileId), isFalse);
      // Switching back restores the exact original.
      expect(c.activateProfile(kUiDefaultProfileId), isTrue);
      expect(c.screen('home')!.root.findById('home.ticker')!.visible, isTrue);
      expect(c.activateProfile(forkId), isTrue);
      expect(c.screen('home')!.root.findById('home.ticker')!.visible, isFalse);
    });

    test('duplicate is fully independent; rename keeps config', () async {
      SharedPreferences.setMockInitialValues({});
      final store = MemoryDesignProfileStore();
      final c = _controller(store);
      await c.ensureLoaded();
      final a = c.createProfile(name: 'A', activate: true);
      c.setNodeStyle('remember', rememberKindNodeId('donutPercent'),
          {'textColor': '#112233'});
      final b = c.duplicateProfile(a.profileId)!;
      expect(b.profileId, isNot(a.profileId));
      c.activateProfile(b.profileId);
      c.setNodeStyle('remember', rememberKindNodeId('donutPercent'),
          {'textColor': '#445566'});
      final aNode = c
          .profileById(a.profileId)!
          .screen('remember')!
          .root
          .findById(rememberKindNodeId('donutPercent'))!;
      expect(aNode.style['textColor'], '#112233');
      final before = jsonEncode(c.profileById(a.profileId)!.toJson());
      expect(c.renameProfile(a.profileId, 'A renamed',
          description: 'new desc'), isTrue);
      final after = c.profileById(a.profileId)!;
      expect(after.name, 'A renamed');
      expect(after.screens.keys, containsAll(['home', 'remember']));
      expect(jsonEncode(after.toJson()), isNot(before)); // name changed
      expect(
          after
              .screen('remember')!
              .root
              .findById(rememberKindNodeId('donutPercent'))!
              .style['textColor'],
          '#112233');
    });

    test('delete active falls back to default; unknown ids refused',
        () async {
      SharedPreferences.setMockInitialValues({});
      final store = MemoryDesignProfileStore();
      final c = _controller(store);
      await c.ensureLoaded();
      final a = c.createProfile(name: 'A', activate: true);
      await _settle();
      expect(await c.deleteProfile(a.profileId), isTrue);
      expect(c.isDefault, isTrue);
      expect(store.profiles, isEmpty);
      expect(c.activateProfile('nope'), isFalse);
      expect(c.duplicateProfile('nope'), isNull);
    });

    test('staging cancel after forking default restores exactly', () async {
      SharedPreferences.setMockInitialValues({});
      final store = MemoryDesignProfileStore();
      final c = _controller(store);
      await c.ensureLoaded();
      c.beginStaging();
      c.setVisible('home', 'home.hero', false);
      expect(c.isDefault, isFalse); // forked for preview
      c.cancelStaging();
      await _settle();
      expect(c.isDefault, isTrue);
      expect(c.profileMetas.length, 1);
      expect(store.profiles, isEmpty);
      expect(c.screen('home')!.root.findById('home.hero')!.visible, isTrue);
    });
  });

  group('appearance ownership', () {
    test('picker edits write into active profile; switch restores exact',
        () async {
      SharedPreferences.setMockInitialValues({});
      final store = MemoryDesignProfileStore();
      final c = _controller(store);
      final applied = <UiAppearance>[];
      c.onAppearanceActivated = applied.add;
      await c.ensureLoaded();

      // Palette change on default forks with the snapshot.
      c.updateAppearanceField(paletteId: 'ink-cobalt', themeMode: 'dark');
      expect(c.isDefault, isFalse);
      final dark = c.activeId;
      expect(c.appearance.paletteId, 'ink-cobalt');
      expect(c.appearance.themeMode, 'dark');

      final light = c.createProfile(name: 'Light', activate: true);
      c.updateAppearanceField(
          paletteId: 'carbon', rememberPresentation: 'classic');
      expect(c.appearance.rememberPresentation, 'classic');

      applied.clear();
      c.activateProfile(dark);
      expect(applied.single.paletteId, 'ink-cobalt');
      expect(applied.single.themeMode, 'dark');
      expect(applied.single.rememberPresentation, 'mosaic');
      c.activateProfile(light.profileId);
      expect(applied.last.paletteId, 'carbon');
      expect(applied.last.rememberPresentation, 'classic');
      c.activateProfile(kUiDefaultProfileId);
      expect(applied.last.paletteId, 'neobrutalist');
      expect(applied.last.themeMode, 'system');
      expect(applied.last.fontScale, 1.0);
    });

    test('returning pickers to shipped values stores no snapshot', () async {
      SharedPreferences.setMockInitialValues({});
      final c = _controller(MemoryDesignProfileStore());
      await c.ensureLoaded();
      c.updateAppearanceField(paletteId: 'neobrutalist');
      expect(c.isDefault, isTrue); // no fork for a default choice
      final a = c.createProfile(name: 'A', activate: true);
      c.updateAppearanceField(paletteId: 'carbon');
      expect(c.appearance.paletteId, 'carbon');
      c.updateAppearanceField(paletteId: 'neobrutalist');
      expect(c.appearance.isDefault, isTrue);
      expect(c.activeId, a.profileId);
    });
  });

  group('spec §16 workflow proof', () {
    test('create → customize Remember → replace → Apply → save → '
        'second profile → switch → return → exact appearance', () async {
      SharedPreferences.setMockInitialValues({});
      final store = MemoryDesignProfileStore();
      final c = _controller(store);
      await c.ensureLoaded();

      // 2-3. Create + open Remember customization (staged).
      final first = c.createProfile(name: 'Editorial', activate: true);
      c.beginStaging();
      // 4. Change appearance.
      c.setNodeStyle('remember', rememberKindNodeId('donutPercent'), {
        'background': {'color': '#FFF3D6'},
        'shape': 'soft',
      });
      // 5. Replace a supported visualization (donut → progress bar).
      c.replaceNodeType('remember', rememberKindNodeId('donutPercent'),
          'remember.tile.progressBar');
      // 6-7. Apply + save.
      c.applyStaging();
      await _settle();
      final savedJson = store.profiles[first.profileId]!;
      expect(savedJson, contains('remember.tile.progressBar'));
      final exactAppearance = jsonEncode(c.profile.toJson());

      // 8-9. Second profile, completely different design.
      final second = c.createProfile(name: 'Night', activate: true);
      c.updateAppearanceField(
          paletteId: 'carbon', themeMode: 'dark',
          rememberPresentation: 'classic');
      c.setVisible('home', 'home.mission', false);
      await _settle();

      // 10-12. Switch and return: exact previous appearance.
      c.activateProfile(first.profileId);
      expect(jsonEncode(c.profile.toJson()), exactAppearance);
      final node = c
          .screen('remember')!
          .root
          .findById(rememberKindNodeId('donutPercent'))!;
      expect(node.type, 'remember.tile.progressBar');
      expect(node.style['shape'], 'soft');
      c.activateProfile(second.profileId);
      expect(c.appearance.paletteId, 'carbon');
      expect(c.screen('home')!.root.findById('home.mission')!.visible,
          isFalse);
    });
  });

  group('export / import security', () {
    UiProfile sampleProfile() {
      final c = _controller(MemoryDesignProfileStore());
      final p = c.createProfile(name: 'Shared look', description: 'For you');
      return p
          .withAppearance(const UiAppearance(
              paletteId: 'ink-cobalt', rememberPresentation: 'classic'))
          .copyWith(modifiedAt: DateTime.utc(2026, 12, 18));
    }

    test('sha256 known vectors', () {
      expect(sha256Hex(utf8.encode('')),
          'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855');
      expect(sha256Hex(utf8.encode('abc')),
          'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
    });

    test('export contains appearance only — no personal/learning data', () {
      final text = exportDesignProfile(sampleProfile());
      final decoded = jsonDecode(text) as Map;
      expect(decoded['format'], kProfileExportFormat);
      expect((decoded['integrity'] as Map)['algorithm'], 'sha256');
      // M4: component type/target names (vocab.word_list,
      // practice target "quiz"…) legitimately appear in layout
      // data; what must never appear is learning-data *keys*.
      for (final forbidden in [
        '"bookmarks"', '"quiz_history"', '"mistakes"', '"streak_days"',
        '"history"', '"review_schedule"', '"account"', '"password"',
        '"read_stories"', '"word_known"', '"saved_words"',
      ]) {
        expect(text.toLowerCase(), isNot(contains(forbidden)),
            reason: 'export leaked "$forbidden"');
      }
      // Round-trip.
      final result = importDesignProfile(text,
          paletteIds: _palettes, fontFamilies: _fonts);
      expect(result.ok, isTrue, reason: '${result.issues}');
      expect(result.profile!.name, 'Shared look');
      expect(
          result.profile!
              .appearance(paletteIds: _palettes, fontFamilies: _fonts)
              .paletteId,
          'ink-cobalt');
    });

    test('tampered export fails integrity', () {
      final text = exportDesignProfile(sampleProfile())
          .replaceAll('Shared look', 'Evil look!!');
      final result = importDesignProfile(text,
          paletteIds: _palettes, fontFamilies: _fonts);
      expect(result.ok, isFalse);
      expect(result.errorEn, contains('integrity'));
      expect(result.errorBn, isNotEmpty);
    });

    test('malformed / wrong format / newer versions rejected gracefully',
        () {
      for (final bad in ['not json', '[]', '{"format":"other"}', '42']) {
        final r = importDesignProfile(bad,
            paletteIds: _palettes, fontFamilies: _fonts);
        expect(r.ok, isFalse, reason: bad);
        expect(r.errorEn, isNotEmpty);
        expect(r.errorBn, isNotEmpty);
      }
      final newer = jsonEncode({
        'format': kProfileExportFormat,
        'format_version': 99,
        'profile': sampleProfile().toJson(),
      });
      expect(
          importDesignProfile(newer, paletteIds: _palettes, fontFamilies: _fonts)
              .errorEn,
          contains('newer'));
      final huge = 'x' * (kProfileImportMaxBytes + 1);
      expect(
          importDesignProfile(huge, paletteIds: _palettes, fontFamilies: _fonts)
              .ok,
          isFalse);
    });

    test('hostile profile is sanitized to allowlists', () {
      final doc = sampleProfile().toJson();
      final screens = doc['screens'] as Map;
      // Unknown screen, unknown component, arbitrary action,
      // unknown data source, growth→donut semantic violation,
      // unknown palette/font, nav injection.
      screens['evil'] = {
        'root': {'id': 'evil.root', 'type': 'evil.widget', 'visible': true}
      };
      final homeRoot = (screens['home'] as Map)['root'] as Map;
      (homeRoot['children'] as List).add({
        'id': 'home.evil',
        'type': 'evil.widget',
        'visible': true,
        'actions': {
          'tap': {'id': 'account.delete', 'params': {}}
        },
        'data_binding': {'source': 'user.passwords', 'params': {}},
      });
      (homeRoot['children'] as List).add({
        'id': 'home.extra',
        'type': 'home.explore',
        'visible': true,
        'actions': {
          'tap': {'id': 'shell.exec', 'params': {'cmd': 'rm'}}
        },
        'data_binding': {'source': 'secrets.all', 'params': {}},
        'style': {'background': {'color': 'javascript:alert(1)'}, 'shape': 'soft'},
      });
      final rememberRoot = (screens['remember'] as Map)['root'] as Map;
      for (final child in rememberRoot['children'] as List) {
        final node = child as Map;
        if (node['id'] == 'remember.kind.growthPercent') {
          node['type'] = 'remember.tile.donutPercent'; // forbidden
        }
      }
      doc['theme_overrides'] = {
        'appearance': {
          'palette': 'not-a-palette',
          'bangla_font': 'ComicSans',
          'theme_mode': 'dark',
          'font_scale': 99,
          'remember_presentation': 'classic',
        }
      };
      doc['nav'] = {'tabs': ['evil']};
      doc['profile_id'] = 'default'; // attempt to become default

      final result = importDesignProfile(jsonEncode(doc),
          paletteIds: _palettes, fontFamilies: _fonts);
      expect(result.ok, isTrue, reason: '${result.issues}');
      final p = result.profile!;
      expect(p.profileId, isNot(kUiDefaultProfileId));
      expect(p.screens.keys, isNot(contains('evil')));
      final home = p.screen('home')!.root;
      expect(home.findById('home.evil'), isNull);
      final extra = home.findById('home.extra')!;
      expect(extra.actions, isEmpty);
      expect(extra.dataBinding, isNull);
      expect(extra.style['shape'], 'soft'); // valid style kept
      expect(jsonEncode(extra.style), isNot(contains('javascript')));
      final growth = p
          .screen('remember')!
          .root
          .findById('remember.kind.growthPercent')!;
      expect(growth.type, 'remember.tile.growthPercent');
      final appearance =
          p.appearance(paletteIds: _palettes, fontFamilies: _fonts);
      expect(appearance.paletteId, isNull);
      expect(appearance.banglaFont, isNull);
      expect(appearance.themeMode, 'dark');
      expect(appearance.fontScale, isNull);
      expect(appearance.rememberPresentation, 'classic');
      expect(p.nav, isEmpty);
      expect(result.dropped.join(' '), contains('evil'));
      expect(result.dropped.join(' '), contains('donutPercent'));
    });

    test('imported profile gets fresh id, never overwrites', () async {
      SharedPreferences.setMockInitialValues({});
      final c = _controller(MemoryDesignProfileStore());
      await c.ensureLoaded();
      final existing = c.createProfile(name: 'Mine', activate: true);
      final imported = importDesignProfile(
              exportDesignProfile(sampleProfile()),
              paletteIds: _palettes,
              fontFamilies: _fonts)
          .profile!;
      final stored = c.addImportedProfile(imported);
      expect(stored.profileId, isNot(existing.profileId));
      expect(stored.profileId, isNot(imported.profileId));
      expect(c.profileById(existing.profileId)!.name, 'Mine');
      expect(c.activeId, existing.profileId); // not auto-activated
    });

    test('semantic table stays in sync with Remember guard', () {
      for (final kind in RememberVisualKind.values) {
        final spec = RememberVisualSpec(kind);
        final allowed = supportedPresentationsFor(spec)
            .map((k) => k.name)
            .toList();
        expect(rememberReplacementAllowed[kind.name], allowed,
            reason: kind.name);
      }
    });

    test('host allowlists match real palettes/fonts', () {
      expect(designPaletteIds, containsAll(_palettes));
      expect(designFontFamilies, containsAll(_fonts));
      expect(shippedDefaultAppearance.paletteId, 'neobrutalist');
    });
  });

  group('migration', () {
    test('P0/P1 document + appearance prefs migrate, backup taken',
        () async {
      // Construct actual-shape P0/P1 config: custom home order +
      // remember style, id 'custom' (what P0/P1 wrote).
      final legacy = defaultUiProfile().copyWith(
        profileId: 'custom',
        name: 'Custom',
        screens: {
          ...defaultUiProfile().screens,
          'remember': UiScreenLayout(
            'remember',
            defaultUiProfile().screen('remember')!.root.copyWith(children: [
              for (final child
                  in defaultUiProfile().screen('remember')!.root.children)
                child.id == rememberKindNodeId('statement')
                    ? child.copyWith(
                        type: 'remember.tile.editorialQuote',
                        style: {'shape': 'leaf'})
                    : child,
            ]),
          ),
        },
      );
      final legacyJson = jsonEncode(legacy.toJson());
      SharedPreferences.setMockInitialValues({
        'color_theme': 'ink-cobalt',
        'bangla_font': 'Lipishree',
        'theme_mode': 'dark',
        'font_scale': 1.15,
        'compact_density': true,
        'remember_presentation': 'classic',
        'bookmarks_stories': ['2026-12-18:CA01'],
      });
      final store = MemoryDesignProfileStore(legacy: legacyJson);
      final c = _controller(store);
      final applied = <UiAppearance>[];
      c.onAppearanceActivated = applied.add;
      await c.ensureLoaded();

      expect(c.migratedLegacy, isTrue);
      expect(c.isDefault, isFalse);
      expect(c.profile.name, 'My design');
      expect(c.appearance.paletteId, 'ink-cobalt');
      expect(c.appearance.banglaFont, 'Lipishree');
      expect(c.appearance.themeMode, 'dark');
      expect(c.appearance.fontScale, 1.15);
      expect(c.appearance.compactDensity, isTrue);
      expect(c.appearance.rememberPresentation, 'classic');
      final statement = c
          .screen('remember')!
          .root
          .findById(rememberKindNodeId('statement'))!;
      expect(statement.type, 'remember.tile.editorialQuote');
      expect(statement.style['shape'], 'leaf');
      // Backup + rollback mirror; legacy input untouched.
      expect(store.backup, legacyJson);
      expect(store.legacy, legacyJson);
      expect(store.legacyMirror, isNotNull);
      expect(applied.single.paletteId, 'ink-cobalt');
      // Second launch: no re-migration, profile preserved.
      final c2 = _controller(store);
      await c2.ensureLoaded();
      expect(c2.migratedLegacy, isFalse);
      expect(c2.activeId, c.activeId);
    });

    test('appearance-only customization migrates; pure default does not',
        () async {
      SharedPreferences.setMockInitialValues({'color_theme': 'carbon'});
      final store = MemoryDesignProfileStore();
      final c = _controller(store);
      await c.ensureLoaded();
      expect(c.migratedLegacy, isTrue);
      expect(c.appearance.paletteId, 'carbon');

      SharedPreferences.setMockInitialValues({
        'color_theme': 'neobrutalist',
        'theme_mode': 'system',
        'remember_presentation': 'mosaic',
      });
      final store2 = MemoryDesignProfileStore();
      final c2 = _controller(store2);
      await c2.ensureLoaded();
      expect(c2.migratedLegacy, isFalse);
      expect(c2.isDefault, isTrue);
      expect(store2.profiles, isEmpty);
    });

    test('corrupt legacy document does not block migration of appearance',
        () async {
      SharedPreferences.setMockInitialValues({'color_theme': 'carbon'});
      final store = MemoryDesignProfileStore(legacy: '{broken');
      final c = _controller(store);
      await c.ensureLoaded();
      expect(c.migratedLegacy, isTrue);
      expect(c.appearance.paletteId, 'carbon');
      expect(store.backup, '{broken');
    });
  });

  group('learning-data isolation', () {
    test('switch/edit/export/import never touch learning prefs', () async {
      final learning = <String, Object>{
        'bookmarks_stories': ['2026-12-18:CA01', '2026-12-17:CA03'],
        'bookmarks_words': ['integrity'],
        'quiz_history': ['{"score":18}'],
        'mistakes': ['{"q":"x"}'],
        'review_schedule_v1': ['word:2026-12-20'],
        'word_known': ['alliance'],
        'read_stories': ['2026-12-18:CA01'],
        'mission_done': ['2026-12-18:read'],
        'recall_known': ['tile1'],
        'mistake_streaks_v1': ['m:2'],
      };
      SharedPreferences.setMockInitialValues({...learning});
      final prefs = await SharedPreferences.getInstance();
      Map<String, String> snapshot() => {
            for (final k in learning.keys)
              k: jsonEncode(prefs.get(k)),
          };
      final before = snapshot();

      final store = MemoryDesignProfileStore();
      final c = _controller(store);
      await c.ensureLoaded();
      final a = c.createProfile(name: 'A', activate: true);
      c.updateAppearanceField(paletteId: 'carbon', themeMode: 'dark');
      c.setVisible('home', 'home.ticker', false);
      final b = c.duplicateProfile(a.profileId)!;
      c.activateProfile(b.profileId);
      c.renameProfile(b.profileId, 'B');
      final exported = exportDesignProfile(c.profile);
      final imported = importDesignProfile(exported,
              paletteIds: _palettes, fontFamilies: _fonts)
          .profile!;
      c.addImportedProfile(imported, activate: true);
      await c.deleteProfile(a.profileId);
      c.activateProfile(kUiDefaultProfileId);
      await c.reset();
      await _settle();

      expect(snapshot(), before);
    });
  });

  group('manager widget', () {
    testWidgets('gallery shows default + customs, activate works',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final store = MemoryDesignProfileStore();
      final c = _controller(store);
      await c.ensureLoaded();
      final mine = c.createProfile(name: 'Study desk');
      final state = AppState();
      await tester.pumpWidget(MaterialApp(
        home: ProfileManagerScreen(state: state, controller: c),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Design profiles'), findsOneWidget);
      expect(find.text('Nirjas Original'), findsOneWidget);
      expect(find.text('Study desk'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Permanent'), findsOneWidget);

      await tester.tap(find.text('Use this').first);
      await tester.pumpAndSettle();
      expect(c.activeId, mine.profileId);

      // Preview opens with real Remember miniature + sample label.
      await tester.tap(find.text('Preview').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('sample facts'), findsOneWidget);
      expect(find.byType(RememberSection), findsOneWidget);
    });

    testWidgets('manager renders in Bengali', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final c = _controller(MemoryDesignProfileStore());
      await c.ensureLoaded();
      final state = AppState()..lang = 'bn';
      await tester.pumpWidget(MaterialApp(
        home: ProfileManagerScreen(state: state, controller: c),
      ));
      await tester.pumpAndSettle();
      expect(find.text('ডিজাইন প্রোফাইল'), findsOneWidget);
      expect(find.text('নির্যাস আসল'), findsOneWidget);
    });
  });

  group('P3 metadata representable', () {
    test('node meta round-trips bounded', () {
      final doc = defaultUiProfile().toJson();
      final homeRoot = ((doc['screens'] as Map)['home'] as Map)['root'] as Map;
      (homeRoot['children'] as List).first['meta'] = {
        'inserted_by': 'builder',
        'duplicate_of': 'home.hero',
        'preset': 'wide',
        'responsive': {'compact': 'stack', 'wide': 'row'},
        'evil': 'x' * 5000,
      };
      final parsed = parseUiProfile(doc).profile!;
      final meta = parsed.screen('home')!.root.children.first.meta;
      expect(meta['preset'], 'wide');
      expect((meta['responsive'] as Map)['wide'], 'row');
      expect((meta['evil'] as String).length, kUiMaxStringLength);
      expect(jsonEncode(parsed.toJson()), contains('duplicate_of'));
    });
  });
}
