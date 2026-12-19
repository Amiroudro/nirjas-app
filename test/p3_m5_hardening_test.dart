/// P3 M5: security, accessibility, performance hardening.
///
/// Hostile-import matrix across every builder screen (incl. M4
/// types), seeded mutation fuzzing, failure recovery
/// (corrupt files/index, failed-persist rollback, session
/// interruption), builder accessibility (font scale, narrow
/// widths, semantics, touch targets, contrast safe-alternative,
/// reduced motion), and test-level performance evidence.
/// Test-rendered only — no device claims.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/visual_builder_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/ui_engine/ui_engine.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _palettes = {'neobrutalist', 'ink-cobalt', 'rose-pistachio'};
const _fonts = {'NotoSansBengali', 'Lipishree', 'Atma'};

late List<Edition> editions;

Map<String, dynamic> _doc() =>
    jsonDecode(jsonEncode(defaultUiProfile().toJson()))
        as Map<String, dynamic>;

String _envelope(Map<String, dynamic> doc, {int fv = 2}) => jsonEncode({
      'format': kProfileExportFormat,
      'format_version': fv,
      'exported_at': '2026-12-18T00:00:00Z',
      'app': 'nirjas',
      'profile': doc,
      'integrity': {
        'algorithm': 'sha256',
        'digest': sha256Hex(utf8.encode(canonicalJson(doc))),
      },
    });

ProfileImportResult _import(String text) => importDesignProfile(text,
    paletteIds: _palettes, fontFamilies: _fonts);

Map<String, dynamic> _root(Map<String, dynamic> doc, String screen) =>
    ((doc['screens'] as Map)[screen] as Map)['root'] as Map<String, dynamic>;

List<dynamic> _children(Map<String, dynamic> doc, String screen) =>
    _root(doc, screen)['children'] as List<dynamic>;

/// Every imported profile must be builder-valid on every
/// screen, re-parseable, and free of learning/personal keys.
void _expectCleanImport(ProfileImportResult r) {
  expect(r.ok, isTrue, reason: '${r.errorEn} ${r.issues}');
  final p = r.profile!;
  for (final e in p.screens.entries) {
    expect(validateUiTree(e.key, e.value.root), isEmpty,
        reason: '${e.key} must validate after import');
  }
  final reparse = parseUiProfile(jsonDecode(jsonEncode(p.toJson())));
  expect(reparse.ok, isTrue, reason: 'reparse: ${reparse.issues}');
  final exported = exportDesignProfile(p);
  for (final forbidden in [
    'bookmarks',
    'quiz_history',
    'mistakes',
    'streak_days',
    'review_schedule',
    'read_stories',
    'word_known',
    'saved_words',
    'password',
    'account',
  ]) {
    expect(exported.contains('"$forbidden"'), isFalse,
        reason: 'export must not carry $forbidden');
  }
}

class _CountingStore extends MemoryDesignProfileStore {
  int saves = 0;
  int indexSaves = 0;
  int mirrors = 0;
  bool failSaves = false;

  @override
  Future<void> saveProfile(String id, String json) async {
    saves++;
    if (failSaves) throw StateError('disk full (test)');
    return super.saveProfile(id, json);
  }

  @override
  Future<void> saveIndex(
      List<DesignProfileMeta> metas, String? activeId) async {
    indexSaves++;
    return super.saveIndex(metas, activeId);
  }

  @override
  Future<void> writeLegacyMirror(String json) async {
    mirrors++;
    return super.writeLegacyMirror(json);
  }
}

UiProfileController _controller(DesignProfileStore store) {
  var tick = 0;
  final c = UiProfileController(
    profileStore: store,
    clock: () =>
        DateTime.utc(2026, 12, 18, 23).add(Duration(seconds: tick++)),
  );
  c.paletteIds = _palettes;
  c.fontFamilies = _fonts;
  return c;
}

Future<AppState> _state({String lang = 'en'}) async {
  final state = AppState();
  await state.init();
  state.lang = lang;
  state.newsLang = lang;
  await state.setEditions(editions, 0, null);
  return state;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    editions = (await loadEditions()).editions;
    // Real fonts: geometry/overflow checks must measure the
    // shipped Bengali typography, not the test fallback font
    // (which is far wider and false-positives overflows).
    for (final (family, asset) in [
      ('AnekBangla', 'assets/fonts/AnekBangla-SemiBold.ttf'),
      ('AnekBangla', 'assets/fonts/AnekBangla-ExtraBold.ttf'),
      ('Gelasio', 'assets/fonts/Gelasio[wght].ttf'),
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
    final iconsFile = File(home == null
        ? '../../../tools/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
        : '$home/tools/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (iconsFile.existsSync()) {
      final bytes = await iconsFile.readAsBytes();
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.view(bytes.buffer)));
      await loader.load();
    }
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('security: hostile import matrix (all screens)', () {
    test('non-finite numbers reject cleanly, never throw', () {
      final doc = _doc();
      _children(doc, 'home').add({
        'id': 'u.x.1',
        'type': 'ui.spacer',
        'visible': true,
        'props': {'height': 16},
      });
      final text = _envelope(doc).replaceFirst('"height":16', '"height":1e999');
      expect(text.contains('1e999'), isTrue);
      final r = _import(text);
      expect(r.ok, isFalse);
      expect(r.errorEn, contains('invalid number'));
      expect(r.errorBn, isNotEmpty);
      // Bare document form too.
      final bare = jsonEncode(doc).replaceFirst('"height":16', '"height":-1e999');
      expect(_import(bare).ok, isFalse);
    });

    test('deep nesting rejects before recursive parsing', () {
      expect(_import('[' * 60000 + ']' * 60000).ok, isFalse);
      // Built as text: encoding 30k-deep nesting in the test
      // itself would stack-overflow before import sees it.
      final deepMap = '${'{"a":' * 30000}1${'}' * 30000}';
      final text = '{"format":"$kProfileExportFormat","format_version":1,'
          '"profile":{"theme_overrides":$deepMap},'
          '"integrity":{"algorithm":"sha256","digest":"x"}}';
      final r = _import(text);
      expect(r.ok, isFalse);
      expect(r.errorEn, contains('deeply'));
      // Brackets inside strings do not count.
      final doc2 = _doc();
      doc2['name'] = '{{{{[[[[${'x' * 40}';
      _expectCleanImport(_import(_envelope(doc2)));
    });

    test('locked-id impostor renamed; restored profile re-parses', () {
      for (final (screen, lockedId, lockedType) in [
        ('home', 'home.masthead', 'home.masthead'),
        ('exam', 'exam.track', 'exam.track'),
        ('vocab', 'vocab.word_list', 'vocab.word_list'),
        ('english', 'english.date_list', 'english.date_list'),
        ('me', 'me.profile', 'me.profile'),
        ('knowledge', 'knowledge.presentation', 'knowledge.presentation'),
      ]) {
        final doc = _doc();
        _children(doc, screen)
            .removeWhere((c) => (c as Map)['type'] == lockedType);
        _children(doc, screen).add({
          'id': lockedId,
          'type': screen == 'knowledge' ? 'knowledge.presentation' : 'ui.text',
          'visible': true,
          if (screen != 'knowledge') 'props': {'text': 'impostor'},
        });
        if (screen == 'knowledge') {
          // Same type, so no impostor: hidden locked is repaired.
          (_children(doc, screen).last as Map)['visible'] = false;
        }
        final r = _import(_envelope(doc));
        _expectCleanImport(r);
        final root = r.profile!.screen(screen)!.root;
        final ids = [for (final n in root.walk) n.id];
        expect(ids.toSet().length, ids.length,
            reason: '$screen duplicate ids $ids');
        final locked = root.walk.where((n) => n.type == lockedType).toList();
        expect(locked, hasLength(1), reason: screen);
        expect(locked.single.visible, isTrue, reason: screen);
        if (screen != 'knowledge') {
          expect(r.dropped.join(' '), contains('renamed'), reason: screen);
          expect(root.findById(lockedId)!.type, lockedType);
        }
      }
    });

    test('builder node/depth caps enforced on import with report', () {
      final doc = _doc();
      final masthead = _children(doc, 'home').first;
      _root(doc, 'home')['children'] = [
        masthead,
        for (var i = 0; i < 300; i++)
          {
            'id': 'u.t.$i',
            'type': 'ui.text',
            'visible': true,
            'props': {'text': 'x'},
          },
      ];
      final r = _import(_envelope(doc));
      _expectCleanImport(r);
      expect(r.profile!.screen('home')!.root.walk.length,
          lessThanOrEqualTo(kUiBuilderMaxNodesPerScreen));
      expect(r.dropped.join(' '), contains('extra components'));

      final doc2 = _doc();
      Map<String, dynamic> node = {
        'id': 'u.d.9',
        'type': 'ui.text',
        'visible': true,
        'props': {'text': 'deep'},
      };
      for (var i = 8; i >= 0; i--) {
        node = {
          'id': 'u.d.$i',
          'type': 'layout.column',
          'visible': true,
          'children': [node],
        };
      }
      _children(doc2, 'home').add(node);
      final r2 = _import(_envelope(doc2));
      _expectCleanImport(r2);
      expect(r2.dropped.join(' '), contains('nested deeper'));
    });

    test('theme_overrides/nav/meta smuggling stripped and reported', () {
      final doc = _doc();
      doc['theme_overrides'] = {
        'appearance': {'palette': 'ink-cobalt'},
        'bookmarks': ['story-1'],
        'quiz_history': [1, 2, 3],
      };
      doc['nav'] = {'tabs': ['admin']};
      (_children(doc, 'home').first as Map)['meta'] = {
        'locked': false,
        'note': 'hello',
        'bookmarks': ['x'],
        'removed_defaults': ['home.ticker'],
      };
      final r = _import(_envelope(doc));
      _expectCleanImport(r);
      expect(r.profile!.themeOverrides.keys, ['appearance']);
      expect(r.profile!.nav, isEmpty);
      final dropped = r.dropped.join(' | ');
      expect(dropped, contains('theme override "bookmarks"'));
      expect(dropped, contains('navigation structure'));
      expect(dropped, contains('unsupported metadata'));
      // removed_defaults on a non-root node is not honoured.
      final masthead = r.profile!.screen('home')!.root.findById('home.masthead')!;
      expect(masthead.meta, isEmpty);
    });

    test('action/data params allowlisted; unsafe injection dropped', () {
      final doc = _doc();
      _children(doc, 'practice').add({
        'id': 'u.act.1',
        'type': 'practice.item',
        'visible': true,
        'props': {'target': 'quiz'},
        'data_binding': {
          'source': 'practice.itemStatus',
          'params': {'target': '../../etc', 'admin': true},
        },
        'actions': {
          'tap': {
            'id': 'practice.open',
            'params': {'target': 'javascript:alert(1)', 'route': '/admin'},
          },
        },
      });
      _children(doc, 'practice').add({
        'id': 'u.act.2',
        'type': 'practice.item',
        'visible': true,
        'props': {'target': 'revision'},
        'actions': {
          'tap': {
            'id': 'practice.open',
            'params': {'target': 'revision'},
          },
        },
      });
      final r = _import(_envelope(doc));
      _expectCleanImport(r);
      final root = r.profile!.screen('practice')!.root;
      expect(root.findById('u.act.1')!.actions['tap']!.params, isEmpty);
      expect(root.findById('u.act.1')!.dataBinding!.params, isEmpty);
      expect(root.findById('u.act.2')!.actions['tap']!.params,
          {'target': 'revision'});
      expect(r.dropped.join(' '), contains('action parameter'));
    });

    test('wrong-screen, singleton, nesting, locked-hidden per screen', () {
      final doc = _doc();
      // Exam locked type on home; practice item on exam;
      // heading on knowledge; duplicate singletons; leaf children.
      _children(doc, 'home')
          .add({'id': 'u.w.1', 'type': 'exam.track', 'visible': true});
      _children(doc, 'exam').add({
        'id': 'u.w.2',
        'type': 'practice.item',
        'visible': true,
        'props': {'target': 'quiz'},
      });
      _children(doc, 'knowledge').add({
        'id': 'u.w.3',
        'type': 'ui.heading',
        'visible': true,
        'props': {'text': 'hi'},
      });
      _children(doc, 'vocab').add({
        'id': 'u.w.4',
        'type': 'vocab.word_list',
        'visible': false,
      });
      _children(doc, 'me').add({
        'id': 'u.w.5',
        'type': 'me.stats',
        'visible': true,
        'children': [
          {'id': 'u.w.6', 'type': 'ui.text', 'visible': true},
        ],
      });
      for (final c in _children(doc, 'exam')) {
        if ((c as Map)['type'] == 'exam.track') c['visible'] = false;
      }
      final r = _import(_envelope(doc));
      _expectCleanImport(r);
      final dropped = r.dropped.join(' | ');
      expect(dropped, contains('exam.track'));
      expect(dropped, contains('practice.item'));
      expect(dropped, contains('ui.heading'));
      expect(dropped, contains('only one allowed'));
      expect(
          r.profile!
              .screen('exam')!
              .root
              .walk
              .firstWhere((n) => n.type == 'exam.track')
              .visible,
          isTrue);
    });

    test('invalid props clamped/dropped across M4 types', () {
      final doc = _doc();
      _children(doc, 'practice').add({
        'id': 'u.p.1',
        'type': 'practice.item',
        'visible': true,
        'props': {'target': 'rm -rf', 'flex': 9999, 'evil': true},
      });
      _children(doc, 'practice').add({
        'id': 'u.p.2',
        'type': 'practice.group',
        'visible': true,
        'props': {'fill': 'neon', 'initiallyOpen': 'yes', 'title': 'x' * 500},
        'children': <dynamic>[],
      });
      _children(doc, 'home').add({
        'id': 'u.p.3',
        'type': 'ui.action_row',
        'visible': true,
        'props': {'action': 'https://evil.example', 'target': '../../'},
      });
      final r = _import(_envelope(doc));
      _expectCleanImport(r);
      final practice = r.profile!.screen('practice')!.root;
      expect(practice.findById('u.p.1')!.props.containsKey('target'), isFalse);
      expect(practice.findById('u.p.1')!.props['flex'], 12);
      expect(practice.findById('u.p.2')!.props.containsKey('fill'), isFalse);
      expect((practice.findById('u.p.2')!.props['title'] as String).length,
          120);
      final row = r.profile!.screen('home')!.root.findById('u.p.3')!;
      expect(row.props.containsKey('action'), isFalse);
      expect(row.props.containsKey('target'), isFalse);
    });

    test('versions, integrity, reserved ids, Default overwrite', () {
      // Envelope newer / profile newer / schema newer / schema 0.
      expect(_import(_envelope(_doc(), fv: 99)).errorEn, contains('newer'));
      final profNewer = _doc()..['format_version'] = 99;
      expect(_import(_envelope(profNewer)).errorEn, contains('newer'));
      final schemaNewer = _doc()..['schema_version'] = kUiSchemaVersion + 1;
      expect(_import(_envelope(schemaNewer)).errorEn, contains('newer'));
      final schemaZero = _doc()..['schema_version'] = 0;
      expect(_import(_envelope(schemaZero)).ok, isFalse);
      // Integrity mismatch / missing / wrong algorithm.
      final tampered = _envelope(_doc()).replaceFirst('Default', 'Hacked!');
      expect(_import(tampered).errorEn, contains('integrity'));
      final noIntegrity = jsonEncode({
        'format': kProfileExportFormat,
        'format_version': 1,
        'profile': _doc(),
      });
      expect(_import(noIntegrity).ok, isFalse);
      // Reserved / traversal / Default ids never survive import.
      for (final id in ['default', 'index', 'active_profile', '../index', 'a/b', '']) {
        final doc = _doc()..['profile_id'] = id;
        final r = _import(_envelope(doc));
        expect(r.ok, isTrue, reason: id);
        expect(r.profile!.profileId, isNot(id.isEmpty ? '' : id), reason: id);
        expect(isSafeProfileId(r.profile!.profileId) ||
            r.profile!.profileId == 'imported', isTrue, reason: id);
      }
      // Store-level: reserved ids cannot overwrite index/mirror.
      final store = MemoryDesignProfileStore();
      return () async {
        await store.saveProfile('index', 'evil');
        await store.saveProfile('active_profile', 'evil');
        await store.saveProfile('default', 'evil');
        expect(store.profiles, isEmpty);
        expect(isSafeProfileId('index'), isFalse);
        expect(isSafeProfileId('profile-abc-1'), isTrue);
      }();
    });

    test('oversized, malformed, wrong-format files reject bilingually', () {
      for (final bad in [
        'x' * (kProfileImportMaxBytes + 1),
        '{not json',
        '[]',
        '42',
        '{"format":"other","format_version":1,"profile":{}}',
        '{"format":"nirjas-design-profile","format_version":-1,"profile":{}}',
        '{"format":"nirjas-design-profile","format_version":1.5,"profile":{}}',
      ]) {
        final r = _import(bad);
        expect(r.ok, isFalse, reason: bad.substring(0, math.min(40, bad.length)));
        expect(r.errorEn, isNotEmpty);
        expect(r.errorBn, isNotEmpty);
      }
    });

    test('P2 profile imports; conditional format both directions', () {
      // P2 shape: home+remember only, format 1.
      final p2 = _doc();
      (p2['screens'] as Map)
          .removeWhere((k, _) => k != 'home' && k != 'remember');
      p2['format_version'] = 1;
      final r = _import(_envelope(p2, fv: 1));
      _expectCleanImport(r);
      expect(requiredProfileFormatVersion(r.profile!), 1);
      expect(exportDesignProfile(r.profile!),
          contains('"format_version": 1'));
      // Customizing a P3 screen bumps to 2 and round-trips.
      final doc = _doc();
      _children(doc, 'exam')
          .removeWhere((c) => (c as Map)['type'] == 'exam.notices');
      final r2 = _import(_envelope(doc));
      _expectCleanImport(r2);
      expect(requiredProfileFormatVersion(r2.profile!), 2);
      final exported = exportDesignProfile(r2.profile!);
      expect(exported, contains('"format_version": 2'));
      final r3 = _import(exported);
      _expectCleanImport(r3);
      expect(
          r3.profile!
              .screen('exam')!
              .root
              .walk
              .any((n) => n.type == 'exam.notices'),
          isFalse);
    });

    test('seeded mutation fuzz: never throws, clean or rejected', () {
      final rng = math.Random(20261218);
      const junk = <Object?>[
        null, true, 0, -1, 1e308, 'x', '', 'default', '../index',
        <dynamic>[], <String, dynamic>{}, 'home.masthead', 999999,
      ];
      Object? mutate(Object? v, int depth) {
        if (depth > 6) return v;
        final roll = rng.nextDouble();
        if (roll < 0.015) return junk[rng.nextInt(junk.length)];
        if (v is Map) {
          final out = <String, dynamic>{};
          for (final e in v.entries) {
            if (rng.nextDouble() < 0.01) continue; // delete key
            out[e.key as String] = mutate(e.value, depth + 1);
          }
          if (rng.nextDouble() < 0.02) {
            out['bookmarks'] = ['smuggled'];
          }
          return out;
        }
        if (v is List) {
          final out = [for (final e in v) mutate(e, depth + 1)];
          if (out.isNotEmpty && rng.nextDouble() < 0.03) {
            out.add(out[rng.nextInt(out.length)]); // duplicate
          }
          return out;
        }
        return v;
      }

      var accepted = 0;
      var rejected = 0;
      for (var i = 0; i < 300; i++) {
        final mutated = mutate(_doc(), 0);
        final text = mutated is Map<String, dynamic> && rng.nextBool()
            ? _envelope(mutated)
            : jsonEncode(mutated);
        final r = _import(text); // must never throw
        if (r.ok) {
          accepted++;
          _expectCleanImport(r);
        } else {
          rejected++;
          expect(r.errorEn, isNotEmpty);
          expect(r.errorBn, isNotEmpty);
        }
      }
      // ignore: avoid_print
      print('P3-M5-FUZZ accepted=$accepted rejected=$rejected of 300');
      expect(accepted, greaterThan(0));
      expect(rejected, greaterThan(0));
    });
  });

  group('failure recovery', () {
    test('corrupt active profile recovers last-valid mirror', () async {
      final store = MemoryDesignProfileStore(
        legacy: jsonEncode(
            defaultUiProfile().copyWith(profileId: 'custom', name: 'Kept')
                .toJson()),
      );
      store.profiles['profile-broken-1'] = '{corrupt json';
      store.activeId = 'profile-broken-1';
      final c = _controller(store);
      await c.ensureLoaded();
      expect(c.isDefault, isFalse,
          reason: 'mirror recovered instead of stranding on default');
      expect(c.profile.name, 'Kept');
    });

    test('corrupt profile among valid ones: others survive', () async {
      final store = MemoryDesignProfileStore();
      final good = defaultUiProfile()
          .copyWith(profileId: 'profile-good-1', name: 'Good');
      store.profiles['profile-good-1'] = jsonEncode(good.toJson());
      store.profiles['profile-bad-1'] = 'not json at all';
      store.profiles['profile-bad-2'] = jsonEncode({'schema_version': 99});
      store.activeId = 'profile-good-1';
      final c = _controller(store);
      await c.ensureLoaded();
      expect(c.activeId, 'profile-good-1');
      expect(c.profileById('profile-bad-1'), isNull);
      expect(c.loadIssues, isNotEmpty);
    });

    test('failed persist rolls back to last-valid, error surfaced',
        () async {
      final store = _CountingStore();
      final c = _controller(store);
      await c.ensureLoaded();
      final created = c.createProfile(name: 'Stable', activate: true);
      await Future<void>.delayed(Duration.zero);
      expect(store.profiles.containsKey(created.profileId), isTrue);
      final before = c.profile;
      store.failSaves = true;
      c.setVisible('home', 'home.ticker', false);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(c.persistError, isNotNull);
      expect(identical(c.profile, before), isTrue,
          reason: 'in-memory rolled back to last persisted');
      expect(c.screen('home')!.root.findById('home.ticker')!.visible,
          isTrue);
      // Disk still holds the last-valid document.
      final onDisk = parseUiProfile(
          jsonDecode(store.profiles[created.profileId]!));
      expect(onDisk.ok, isTrue);
      // Recovery: next successful write clears the error.
      store.failSaves = false;
      c.setVisible('home', 'home.ticker', false);
      await Future<void>.delayed(Duration.zero);
      expect(c.persistError, isNull);
      expect(c.screen('home')!.root.findById('home.ticker')!.visible,
          isFalse);
    });

    test('failed first persist removes never-saved profile', () async {
      final store = _CountingStore()..failSaves = true;
      final c = _controller(store);
      await c.ensureLoaded();
      final created = c.createProfile(name: 'Ghost');
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(c.profileById(created.profileId), isNull);
      expect(c.persistError, isNotNull);
    });

    test('session interruption (dispose) discards staged edits',
        () async {
      final store = _CountingStore();
      final c = _controller(store);
      await c.ensureLoaded();
      final session = await UiEditingSession.begin(c);
      session.setNodeVisible('home', 'home.ticker', false);
      expect(c.screen('home')!.root.findById('home.ticker')!.visible,
          isFalse, reason: 'staged preview state');
      session.dispose(); // process-death/abandon simulation
      expect(c.screen('home')!.root.findById('home.ticker')!.visible,
          isTrue);
      expect(c.isStaging, isFalse);
      await Future<void>.delayed(Duration.zero);
      expect(store.saves, 0, reason: 'nothing persisted');
    });

    test('remember tile replacement survives load merge', () async {
      // Regression: locked-id impostor rename must not treat a
      // per-kind presentation replacement as an impostor.
      final base = defaultUiProfile()
          .copyWith(profileId: 'profile-remember-1', name: 'Tiles');
      final root = base.screen('remember')!.root;
      final tile = root.walk.firstWhere(
          (n) => n.id.startsWith('remember.kind.'));
      final replaced = root.mapNode(
          tile.id, (n) => n.copyWith(type: 'remember.tile.statement'));
      final stored = base.copyWith(screens: {
        ...base.screens,
        'remember': UiScreenLayout('remember', replaced),
      });
      final store = MemoryDesignProfileStore();
      store.profiles['profile-remember-1'] =
          jsonEncode(stored.toJson());
      store.activeId = 'profile-remember-1';
      final c = _controller(store);
      await c.ensureLoaded();
      expect(
          c.screen('remember')!.root.findById(tile.id)!.type,
          'remember.tile.statement');
    });

    test('invalid staged layout never replaces last valid', () async {
      final store = _CountingStore();
      final c = _controller(store);
      await c.ensureLoaded();
      final created = c.createProfile(name: 'Valid', activate: true);
      await Future<void>.delayed(Duration.zero);
      final session = await UiEditingSession.begin(c);
      // Force an invalid tree through the staging seam
      // (locked masthead hidden) — Apply must reject.
      final root = c.screen('home')!.root;
      final badRoot = root.mapNode(
          'home.masthead', (n) => n.copyWith(visible: false));
      c.stageEdit(c.profile.copyWith(screens: {
        ...c.profile.screens,
        'home': UiScreenLayout('home', badRoot),
      }));
      final result = session.apply();
      expect(result.applied, isFalse);
      expect(result.issues.map((i) => i.code), contains('locked-hidden'));
      session.cancel();
      expect(
          c.screen('home')!.root.findById('home.masthead')!.visible, isTrue);
      expect(c.activeId, created.profileId);
    });
  });

  group('performance (test-level evidence)', () {
    test('staging coalesces persistence: edits write only on apply',
        () async {
      final store = _CountingStore();
      final c = _controller(store);
      await c.ensureLoaded();
      c.createProfile(name: 'Perf', activate: true);
      await Future<void>.delayed(Duration.zero);
      final baseSaves = store.saves;
      final baseIndex = store.indexSaves;
      final session = await UiEditingSession.begin(c);
      for (var i = 0; i < 20; i++) {
        session.setNodeVisible('home', 'home.ticker', i.isEven);
      }
      await Future<void>.delayed(Duration.zero);
      expect(store.saves, baseSaves, reason: 'no writes while staging');
      expect(store.indexSaves, baseIndex);
      expect(session.apply().applied, isTrue);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(store.saves, baseSaves + 1,
          reason: 'one profile write per apply');
      expect(store.indexSaves, baseIndex + 1);
    });

    test('undo history bounded; large-tree ops measured', () async {
      final store = _CountingStore();
      final c = _controller(store);
      await c.ensureLoaded();
      final session = await UiEditingSession.begin(c);
      for (var i = 0; i < 120; i++) {
        session.setNodeVisible('home', 'home.ticker', i.isEven);
      }
      var undos = 0;
      while (session.undo()) {
        undos++;
      }
      expect(undos, lessThanOrEqualTo(UiEditingSession.historyCap));
      session.cancel();

      // Near-cap tree: 119 nodes on home.
      final doc = _doc();
      final masthead = _children(doc, 'home').first;
      _root(doc, 'home')['children'] = [
        masthead,
        for (var i = 0; i < 117; i++)
          {
            'id': 'u.big.$i',
            'type': 'ui.text',
            'visible': true,
            'props': {'text': 'line $i'},
          },
      ];
      final sw = Stopwatch()..start();
      final r = _import(_envelope(doc));
      sw.stop();
      _expectCleanImport(r);
      final nodes = r.profile!.screen('home')!.root.walk.length;
      final sw2 = Stopwatch()..start();
      for (var i = 0; i < 50; i++) {
        validateUiTree('home', r.profile!.screen('home')!.root);
      }
      sw2.stop();
      final sw3 = Stopwatch()..start();
      var bytes = 0;
      for (var i = 0; i < 50; i++) {
        bytes = utf8.encode(exportDesignProfile(r.profile!)).length;
      }
      sw3.stop();
      // ignore: avoid_print
      print('P3-M5-PERF nodes=$nodes importMs=${sw.elapsedMilliseconds} '
          'validate50Ms=${sw2.elapsedMilliseconds} '
          'export50Ms=${sw3.elapsedMilliseconds} exportBytes=$bytes');
      expect(sw.elapsedMilliseconds, lessThan(2000));
      expect(bytes, lessThan(kProfileImportMaxBytes));
    });

    test('profile switch is a single notify (no flicker frame)',
        () async {
      final c = _controller(MemoryDesignProfileStore());
      await c.ensureLoaded();
      final a = c.createProfile(name: 'A');
      final b = c.createProfile(name: 'B');
      var notifies = 0;
      c.addListener(() => notifies++);
      c.activateProfile(a.profileId);
      c.activateProfile(b.profileId);
      c.activateProfile(kUiDefaultProfileId);
      expect(notifies, 3);
    });
  });

  group('accessibility', () {
    Future<void> pumpBuilder(
      WidgetTester tester, {
      required double width,
      required double textScale,
      bool dark = false,
      String lang = 'bn',
      String? initialScreen,
      bool disableAnimations = false,
    }) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final state = await _state(lang: lang);
      await tester.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        darkTheme: buildDarkTheme(),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: disableAnimations,
          ),
          child: child!,
        ),
        home: VisualBuilderScreen(
          state: state,
          controller: _controller(MemoryDesignProfileStore()),
          initialScreen: initialScreen,
        ),
      ));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('builder survives font scale x width x brightness',
        (tester) async {
      for (final scale in [1.0, 1.3, 2.0]) {
        for (final width in [320.0, 360.0]) {
          for (final dark in [false, true]) {
            await pumpBuilder(tester,
                width: width,
                textScale: scale,
                dark: dark,
                initialScreen: 'home');
            final ex = tester.takeException();
            expect(ex, isNull,
                reason: 'scale=$scale width=$width dark=$dark :: $ex');
            // Structure tab reachable at every geometry.
            expect(find.byKey(const ValueKey('builder-structure')),
                findsOneWidget,
                reason: 'scale=$scale width=$width dark=$dark');
          }
        }
      }
      // Selector + a LIMITED screen at the hardest geometry.
      await pumpBuilder(tester, width: 320, textScale: 2.0, dark: true);
      expect(tester.takeException(), isNull);
      await pumpBuilder(tester,
          width: 320, textScale: 2.0, initialScreen: 'practice');
      expect(tester.takeException(), isNull);
      await pumpBuilder(tester,
          width: 320, textScale: 2.0, lang: 'en', initialScreen: 'me');
      expect(tester.takeException(), isNull);
    });

    testWidgets('touch targets >=48 and semantics on builder controls',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pumpBuilder(tester,
          width: 360, textScale: 1.0, lang: 'en', initialScreen: 'home');
      for (final key in [
        'builder-tab-structure',
        'builder-tab-add',
        'builder-preview-light',
        'builder-preview-dark',
        'builder-preview-360',
        'builder-preview-412',
        'builder-undo',
        'builder-redo',
        'builder-cancel',
        'builder-apply',
      ]) {
        final finder = find.byKey(ValueKey(key));
        expect(finder, findsOneWidget, reason: key);
        final size = tester.getSize(finder);
        expect(size.height, greaterThanOrEqualTo(48),
            reason: '$key height ${size.height}');
        expect(size.width, greaterThanOrEqualTo(48),
            reason: '$key width ${size.width}');
      }
      // Selected-state semantics: tab + preview toggle + row.
      final tabNode = tester.getSemantics(
          find.byKey(const ValueKey('builder-tab-structure')));
      expect(tabNode.flagsCollection.isSelected, isTrue);
      expect(tabNode.flagsCollection.isButton, isTrue);
      final rowFinder = find.byKey(const ValueKey('builder-node-home.hero'),
          skipOffstage: false);
      await tester.scrollUntilVisible(rowFinder, 200,
          scrollable: find.byType(Scrollable).last);
      await tester.ensureVisible(rowFinder);
      await tester.pump();
      final rowNode = tester.getSemantics(rowFinder);
      expect(rowNode.flagsCollection.isButton, isTrue);
      expect(rowNode.label, contains('Top stories'));
      final lockedFinder = find.byKey(
          const ValueKey('builder-node-home.masthead'),
          skipOffstage: false);
      await tester.scrollUntilVisible(lockedFinder, -200,
          scrollable: find.byType(Scrollable).last);
      await tester.ensureVisible(lockedFinder);
      await tester.pump();
      expect(tester.getSemantics(lockedFinder).label, contains('locked'));
      handle.dispose();
    });

    testWidgets('contrast warning + safe alternative (one-sided colour)',
        (tester) async {
      StyleSpec? changed;
      // Dark background only: default ink on it is unreadable.
      const spec = StyleSpec(backgroundColor: '#111111');
      await tester.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: UiStyleEditorPanel(
            spec: spec,
            onChanged: (s) => changed = s,
            swatches: const [],
            fontFamilies: const [],
          ),
        ),
      ));
      await tester.pump();
      expect(find.byKey(const ValueKey('style-contrast-fix')),
          findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('style-contrast-fix')));
      await tester.pump();
      expect(changed?.textColor, '#FFFFFF');
      // Readable pair: no warning.
      await tester.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: UiStyleEditorPanel(
            spec: const StyleSpec(
                backgroundColor: '#111111', textColor: '#FFFFFF'),
            onChanged: (_) {},
            swatches: const [],
            fontFamilies: const [],
          ),
        ),
      ));
      await tester.pump();
      expect(find.byKey(const ValueKey('style-contrast-fix')), findsNothing);
    });

    testWidgets('reduced motion: builder renders, durations collapse',
        (tester) async {
      await pumpBuilder(tester,
          width: 360,
          textScale: 1.0,
          initialScreen: 'home',
          disableAnimations: true);
      expect(tester.takeException(), isNull);
      late Duration reduced;
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(builder: (context) {
            reduced = AppMotion.duration(context, AppMotion.press);
            return const SizedBox();
          }),
        ),
      ));
      expect(reduced, Duration.zero);
    });
  });
}
