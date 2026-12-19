/// P3 M2: component spec registry + editing-session engine.
///
/// Covers spec/builder sync, nesting matrix, structural ops
/// (valid + invalid), session undo/redo across structural and
/// style edits, cancel/apply exactness, nested-session
/// isolation, abandoned-change leak, invalid-commit rejection,
/// profile-switch guard, Back contract, import hostile cases +
/// P2 compatibility, conditional format version, and locked
/// metadata never living in profile JSON.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/ui_engine/ui_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

UiProfileController _controller([MemoryDesignProfileStore? store]) =>
    UiProfileController(profileStore: store ?? MemoryDesignProfileStore());

UiStructuralOps _ops() =>
    UiStructuralOps(clock: () => DateTime.utc(2026, 12, 18, 22, 30));

List<String> _homeIds(UiProfile p) =>
    [for (final c in p.screen('home')!.root.children) c.id];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('spec registry sync', () {
    test('derived allowlists match legacy constants', () {
      expect(uiSpecRegistry.knownComponentTypes, kUiKnownComponentTypes);
      expect(uiSpecRegistry.knownActionIds, kUiKnownActionIds);
      expect(uiSpecRegistry.knownDataSources, kUiKnownDataSources);
      expect(uiSpecRegistry.knownScreens, kUiKnownScreens);
    });

    test('every legacy type has an implemented spec; ui.* joined', () {
      for (final type in kUiLegacyComponentTypes) {
        expect(uiSpecRegistry.specFor(type)?.implemented, isTrue, reason: type);
      }
      for (final type in ['ui.text', 'ui.heading', 'ui.divider', 'ui.spacer']) {
        expect(kUiKnownComponentTypes.contains(type), isTrue, reason: type);
        expect(uiSpecRegistry.specFor(type)?.placeable, isTrue, reason: type);
      }
    });

    test('builder agreement: all screens + renderer built-ins', () {
      // M4: mirror every real registration site from independent
      // sources: homeSectionMeta, rememberKindNames, and the
      // shipped default trees of the M4 screens plus the
      // addable utility/search/action-row types.
      final defaults = defaultUiProfile();
      final registered = <String>{
        for (final m in homeSectionMeta) m.nodeId,
        'remember.presentation.mosaic',
        'remember.presentation.classic',
        for (final kind in rememberKindNames) 'remember.tile.$kind',
        for (final screen in defaults.screens.values)
          for (final n in screen.root.walk) n.type,
        'search.entry',
        'ui.action_row',
        'english.flashcard_entry',
      };
      expect(
        uiSpecRegistry.verifyBuilderAgreement(registered,
            rendererBuiltIns: kUiRendererBuiltInTypes),
        isEmpty,
      );
      // A missing builder and an unspecced builder are reported.
      final broken = uiSpecRegistry.verifyBuilderAgreement(
        {...registered}
          ..remove('home.hero')
          ..add('home.bogus'),
        rendererBuiltIns: kUiRendererBuiltInTypes,
      );
      expect(broken.length, 2);
    });

    test('renderer built-ins match UiTypes constants', () {
      expect(kUiRendererBuiltInTypes, {
        UiTypes.column,
        UiTypes.row,
        UiTypes.stack,
        UiTypes.grid,
        UiTypes.list,
        UiTypes.accordion,
        UiTypes.tabs,
        UiTypes.text,
        UiTypes.heading,
        UiTypes.divider,
        UiTypes.spacer,
      });
    });

    test('M4 types are implemented and allowlisted; none planned', () {
      // P3 M4 flipped every planned type to a real builder.
      expect(uiSpecRegistry.all.where((s) => s.isPlanned), isEmpty);
      for (final type in [
        'practice.group',
        'practice.item',
        'exam.track',
        'search.entry',
        'ui.action_row',
      ]) {
        expect(uiSpecRegistry.specFor(type)?.implemented, isTrue,
            reason: type);
        expect(kUiKnownComponentTypes.contains(type), isTrue, reason: type);
      }
      expect(kUiKnownActionIds.contains('practice.open'), isTrue);
      expect(kUiKnownActionIds.contains('search.open'), isTrue);
      expect(kUiKnownScreens.contains('practice'), isTrue);
    });

    test('coverage tiers match the approved M1 audit', () {
      UiScreenTier tier(String id) => screenSpecFor(id)!.tier;
      expect(tier('home'), UiScreenTier.full);
      expect(tier('practice'), UiScreenTier.full);
      expect(tier('exam'), UiScreenTier.full);
      for (final id in ['vocab', 'english', 'remember', 'knowledge', 'me']) {
        expect(tier(id), UiScreenTier.limited, reason: id);
      }
      expect(screenSpecFor('home')!.implemented, isTrue);
      for (final spec in nirjasScreenSpecs) {
        expect(spec.implemented, isTrue, reason: spec.id);
      }
    });

    test('default profile trees validate clean', () {
      final p = defaultUiProfile();
      for (final e in p.screens.entries) {
        expect(validateUiTree(e.key, e.value.root), isEmpty, reason: e.key);
      }
    });

    test('locked metadata is not in default profile JSON', () {
      final json = jsonEncode(defaultUiProfile().toJson());
      for (final key in kUiHostAuthorityMetaKeys) {
        expect(json.contains('"$key"'), isFalse, reason: key);
      }
      expect(uiSpecRegistry.specFor('home.masthead')!.locked, isTrue);
      expect(uiSpecRegistry.specFor('exam.track')!.locked, isTrue);
    });
  });

  group('nesting matrix', () {
    test('column accepts sections; row/grid reject them', () {
      final reg = uiSpecRegistry;
      expect(reg.canNest('home', 'layout.column', 'home.hero'), isTrue);
      expect(reg.canNest('home', 'layout.row', 'home.hero'), isFalse);
      expect(reg.canNest('home', 'layout.grid', 'home.story_list'), isFalse);
      expect(reg.canNest('home', 'layout.row', 'ui.heading'), isTrue);
      expect(reg.canNest('home', 'layout.grid', 'ui.heading'), isTrue);
      expect(reg.canNest('practice', 'layout.grid', 'practice.item'), isTrue);
      expect(
          reg.canNest('practice', 'practice.group', 'practice.item'), isTrue);
      expect(reg.canNest('practice', 'practice.group', 'home.hero'), isFalse);
      // Leaves contain nothing; remember tiles only under presentation.
      expect(reg.canNest('home', 'home.hero', 'ui.text'), isFalse);
      expect(
          reg.canNest('remember', 'layout.column', 'remember.tile.statement'),
          isFalse);
      expect(
          reg.canNest('remember', 'remember.presentation.mosaic',
              'remember.tile.statement'),
          isTrue);
      // Screen restriction: home sections do not belong on practice.
      expect(reg.canNest('practice', 'layout.column', 'home.hero'), isFalse);
    });

    test('validateUiTree flags root, singleton, locked-hidden, props', () {
      const bad = UiNode(id: 'home.root', type: 'layout.row', children: [
        UiNode(id: 'home.masthead', type: 'home.masthead', visible: false),
        UiNode(id: 'a', type: 'home.mission', props: {'bogus': 1}),
        UiNode(id: 'b', type: 'home.mission'),
      ]);
      final codes = validateUiTree('home', bad).map((i) => i.code).toSet();
      expect(codes,
          containsAll(['root-type', 'locked-hidden', 'singleton', 'prop']));
    });
  });

  group('structural ops', () {
    test('add heading + spacer with user ids and defaults', () {
      final ops = _ops();
      var p = defaultUiProfile();
      final added = ops.addNode(p, 'home',
          parentId: 'home.root',
          type: 'ui.heading',
          index: 1,
          props: {'text': 'আমার অংশ'});
      expect(added.ok, isTrue);
      expect(isUserNodeId(added.nodeId!), isTrue);
      expect(added.nodeId, startsWith('u.home.'));
      p = added.profile!;
      expect(_homeIds(p)[1], added.nodeId);
      expect(p.screen('home')!.root.findById(added.nodeId!)!.props['text'],
          'আমার অংশ');
      expect(p.screen('home')!.root.findById(added.nodeId!)!.meta['origin'],
          'user');
    });

    test('add rejects wrong-screen, locked-placeable, singleton, nesting',
        () {
      final ops = _ops();
      final p = defaultUiProfile();
      // M4: practice.item is implemented but belongs to Practice.
      expect(
          ops
              .addNode(p, 'home', parentId: 'home.root', type: 'practice.item')
              .rejection!
              .code,
          UiEditRejectionCode.nesting);
      expect(
          ops
              .addNode(p, 'home', parentId: 'home.root', type: 'home.masthead')
              .rejection!
              .code,
          UiEditRejectionCode.notPlaceable);
      expect(
          ops
              .addNode(p, 'home', parentId: 'home.root', type: 'home.mission')
              .rejection!
              .code,
          UiEditRejectionCode.singleton);
      expect(
          ops
              .addNode(p, 'home', parentId: 'home.hero', type: 'ui.text')
              .rejection!
              .code,
          UiEditRejectionCode.nesting);
      expect(
          ops
              .addNode(p, 'home', parentId: 'home.root', type: 'nope.nope')
              .rejection!
              .code,
          UiEditRejectionCode.unknownType);
    });

    test('remove shipped section tombstones it; locked refuses', () {
      final ops = _ops();
      final p = defaultUiProfile();
      expect(ops.removeNode(p, 'home', 'home.masthead').rejection!.code,
          UiEditRejectionCode.locked);
      expect(ops.removeNode(p, 'home', 'home.root').rejection!.code,
          UiEditRejectionCode.rootProtected);
      final removed = ops.removeNode(p, 'home', 'home.hero');
      expect(removed.ok, isTrue);
      expect(_homeIds(removed.profile!), isNot(contains('home.hero')));
      expect(removed.profile!.screen('home')!.root.meta['removed_defaults'],
          ['home.hero']);
    });

    test('duplicate ticker deep-copies with duplicate_of; mission refuses', () {
      final ops = _ops();
      final p = defaultUiProfile();
      expect(ops.duplicateNode(p, 'home', 'home.mission').rejection!.code,
          UiEditRejectionCode.notDuplicable);
      expect(ops.duplicateNode(p, 'home', 'home.masthead').rejection!.code,
          UiEditRejectionCode.notDuplicable);
      final dup = ops.duplicateNode(p, 'home', 'home.ticker');
      expect(dup.ok, isTrue);
      final node = dup.profile!.screen('home')!.root.findById(dup.nodeId!)!;
      expect(node.type, 'home.ticker');
      expect(node.meta['duplicate_of'], 'home.ticker');
      expect(node.dataBinding!.source, 'edition.today.summary');
      // Inserted right after the original.
      final ids = _homeIds(dup.profile!);
      expect(ids[ids.indexOf('home.ticker') + 1], dup.nodeId);
    });

    test('move between containers + own-subtree + nesting refusal', () {
      final ops = _ops();
      var p = defaultUiProfile();
      final row =
          ops.addNode(p, 'home', parentId: 'home.root', type: 'layout.row');
      p = row.profile!;
      final heading =
          ops.addNode(p, 'home', parentId: 'home.root', type: 'ui.heading');
      p = heading.profile!;
      final moved = ops.moveNode(p, 'home',
          nodeId: heading.nodeId!, newParentId: row.nodeId!);
      expect(moved.ok, isTrue);
      expect(
          moved.profile!
              .screen('home')!
              .root
              .findById(row.nodeId!)!
              .children
              .single
              .id,
          heading.nodeId);
      // Story list into a row: nesting refusal.
      expect(
          ops
              .moveNode(p, 'home',
                  nodeId: 'home.story_list', newParentId: row.nodeId!)
              .rejection!
              .code,
          UiEditRejectionCode.nesting);
      // Container into itself.
      expect(
          ops
              .moveNode(p, 'home',
                  nodeId: row.nodeId!, newParentId: row.nodeId!)
              .rejection!
              .code,
          UiEditRejectionCode.ownSubtree);
    });

    test('reorder, hide/restore, props clamp + unknown drop', () {
      final ops = _ops();
      var p = defaultUiProfile();
      final reordered = ops.reorderNode(p, 'home',
          parentId: 'home.root', oldIndex: 6, newIndex: 0);
      expect(_homeIds(reordered.profile!).first, 'home.explore');
      expect(
          ops.setNodeVisible(p, 'home', 'home.masthead', false).rejection!.code,
          UiEditRejectionCode.notHideable);
      final hidden = ops.setNodeVisible(p, 'home', 'home.ticker', false);
      expect(
          hidden.profile!.screen('home')!.root.findById('home.ticker')!.visible,
          isFalse);
      final spacer =
          ops.addNode(p, 'home', parentId: 'home.root', type: 'ui.spacer');
      p = spacer.profile!;
      final props = ops.setNodeProps(
          p, 'home', spacer.nodeId!, {'height': 9999, 'evil': 'x'});
      final node =
          props.profile!.screen('home')!.root.findById(spacer.nodeId!)!;
      expect(node.props['height'], 240);
      expect(node.props.containsKey('evil'), isFalse);
      expect(props.warnings, isNotEmpty);
    });

    test('depth cap enforced on add', () {
      final ops = _ops();
      var p = defaultUiProfile();
      var parentId = 'home.root';
      // Root depth 0; columns nest to depth 6, next add must refuse.
      for (var i = 0; i < kUiBuilderMaxDepth; i++) {
        final added =
            ops.addNode(p, 'home', parentId: parentId, type: 'layout.column');
        expect(added.ok, isTrue, reason: 'level $i');
        p = added.profile!;
        parentId = added.nodeId!;
      }
      final tooDeep =
          ops.addNode(p, 'home', parentId: parentId, type: 'ui.text');
      expect(tooDeep.rejection!.code, UiEditRejectionCode.depthCap);
    });
  });

  group('editing session', () {
    test('apply commits once; controller undo restores pre-session', () async {
      final store = MemoryDesignProfileStore();
      final c = _controller(store);
      await c.ensureLoaded();
      final session = await UiEditingSession.begin(c, ops: _ops());
      expect(session.isDirty, isFalse);
      session.addNode('home',
          parentId: 'home.root', type: 'ui.heading', props: {'text': 'Hi'});
      session.setNodeVisible('home', 'home.ticker', false);
      expect(session.isDirty, isTrue);
      expect(session.dirtyScreens, {'home'});
      // Nothing persisted while staging.
      expect(store.profiles, isEmpty);
      final result = session.apply();
      expect(result.applied, isTrue);
      expect(session.isOpen, isFalse);
      expect(c.isStaging, isFalse);
      expect(c.canUndo, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(store.profiles.length, 1);
      c.undo();
      expect(_homeIds(c.profile), _homeIds(defaultUiProfile()));
    });

    test('cancel restores exact profile and deletes in-session fork', () async {
      final c = _controller();
      await c.ensureLoaded();
      final before = c.profile;
      final session = await UiEditingSession.begin(c, ops: _ops());
      session.addNode('home', parentId: 'home.root', type: 'ui.divider');
      expect(c.isDefault, isFalse); // forked while staging
      session.cancel();
      expect(identical(c.profile, before), isTrue);
      expect(c.isDefault, isTrue);
      expect(c.profileMetas.length, 1); // fork gone
    });

    test('undo/redo across structural + style, redo cleared on edit', () async {
      final c = _controller();
      await c.ensureLoaded();
      final session = await UiEditingSession.begin(c, ops: _ops());
      final added = session.addNode('home',
          parentId: 'home.root', type: 'ui.heading', props: {'text': 'A'});
      session.setNodeStyle('home', added.nodeId!, {'background': '#112233'});
      session.setNodeVisible('home', 'home.notices', false);
      expect(session.changes.length, 3);

      expect(session.undo(), isTrue); // notices visible again
      expect(c.profile.screen('home')!.root.findById('home.notices')!.visible,
          isTrue);
      expect(session.undo(), isTrue); // style gone
      expect(c.profile.screen('home')!.root.findById(added.nodeId!)!.style,
          isEmpty);
      expect(session.redo(), isTrue); // style back
      expect(c.profile.screen('home')!.root.findById(added.nodeId!)!.style,
          isNotEmpty);
      session.removeNode('home', added.nodeId!); // clears redo
      expect(session.canRedo, isFalse);
      expect(session.undo(), isTrue); // heading restored
      expect(c.profile.screen('home')!.root.findById(added.nodeId!), isNotNull);
      session.cancel();
      expect(_homeIds(c.profile), _homeIds(defaultUiProfile()));
    });

    test('style coalescing: one undo for a slider drag', () async {
      final c = _controller();
      await c.ensureLoaded();
      final session = await UiEditingSession.begin(c, ops: _ops());
      for (final scale in [1.1, 1.2, 1.3]) {
        session.setNodeStyle('home', 'home.hero', {'fontScale': scale},
            coalesceKey: 'hero-fontScale');
      }
      expect(session.undo(), isTrue);
      expect(
          c.profile.screen('home')!.root.findById('home.hero')!.style, isEmpty);
      expect(session.canUndo, isFalse);
      session.cancel();
    });

    test('nested session: inner cancel isolated, outer cancel discards all',
        () async {
      final c = _controller();
      await c.ensureLoaded();
      final outer = await UiEditingSession.begin(c, ops: _ops());
      outer.setNodeVisible('home', 'home.ticker', false);
      final inner = await UiEditingSession.begin(c, ops: _ops());
      inner.setNodeVisible('home', 'home.notices', false);
      inner.cancel();
      // Inner edit gone, outer edit intact.
      expect(c.profile.screen('home')!.root.findById('home.notices')!.visible,
          isTrue);
      expect(c.profile.screen('home')!.root.findById('home.ticker')!.visible,
          isFalse);
      final inner2 = await UiEditingSession.begin(c, ops: _ops());
      inner2.setNodeVisible('home', 'home.notices', false);
      expect(inner2.apply().applied, isTrue);
      expect(c.isStaging, isTrue); // outer still staging
      outer.cancel(); // discards inner-applied edit too
      expect(c.profile.screen('home')!.root.findById('home.notices')!.visible,
          isTrue);
      expect(c.profile.screen('home')!.root.findById('home.ticker')!.visible,
          isTrue);
      expect(c.isDefault, isTrue);
    });

    test('abandoned session (dispose) leaks nothing', () async {
      final store = MemoryDesignProfileStore();
      final c = _controller(store);
      await c.ensureLoaded();
      final session = await UiEditingSession.begin(c, ops: _ops());
      session.removeNode('home', 'home.hero');
      session.dispose();
      expect(c.isStaging, isFalse);
      expect(_homeIds(c.profile), contains('home.hero'));
      await Future<void>.delayed(Duration.zero);
      expect(store.profiles, isEmpty);
    });

    test('invalid staged tree cannot commit; last valid recoverable', () async {
      final store = MemoryDesignProfileStore();
      final c = _controller(store);
      await c.ensureLoaded();
      final session = await UiEditingSession.begin(c, ops: _ops());
      // Stage a hostile tree directly (bypassing ops validation):
      // hidden masthead + duplicate mission.
      final bad = c.profile.copyWith(screens: {
        ...c.profile.screens,
        'home': const UiScreenLayout(
            'home',
            UiNode(id: 'home.root', type: 'layout.column', children: [
              UiNode(
                  id: 'home.masthead', type: 'home.masthead', visible: false),
              UiNode(id: 'm1', type: 'home.mission'),
              UiNode(id: 'm2', type: 'home.mission'),
            ])),
      });
      session.stageProfile(bad);
      final result = session.apply();
      expect(result.applied, isFalse);
      expect(result.issues.map((i) => i.code),
          containsAll(['locked-hidden', 'singleton']));
      expect(session.isOpen, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(store.profiles, isEmpty); // nothing persisted
      session.cancel();
      expect(_homeIds(c.profile), _homeIds(defaultUiProfile()));
    });

    test('profile switch blocked during session, allowed after', () async {
      final c = _controller();
      await c.ensureLoaded();
      final other = c.createProfile(name: 'Other');
      final session = await UiEditingSession.begin(c, ops: _ops());
      expect(c.activateProfile(other.profileId), isFalse);
      expect(c.isStaging, isTrue);
      session.setNodeVisible('home', 'home.ticker', false);
      expect(c.activateProfile(other.profileId), isFalse);
      expect(session.apply().applied, isTrue);
      expect(c.activateProfile(other.profileId), isTrue);
    });

    test('screen switch preserves edits + dirty markers', () async {
      final c = _controller();
      await c.ensureLoaded();
      final session = await UiEditingSession.begin(c, ops: _ops());
      session.setNodeVisible('home', 'home.ticker', false);
      final dirty = session.switchScreen('remember');
      expect(dirty, {'home'});
      expect(session.currentScreen, 'remember');
      session.switchScreen('home');
      expect(c.profile.screen('home')!.root.findById('home.ticker')!.visible,
          isFalse);
      session.cancel();
    });

    test('Back contract: clean exits, dirty asks, choices resolve', () async {
      final c = _controller();
      await c.ensureLoaded();
      var session = await UiEditingSession.begin(c, ops: _ops());
      expect(session.backDecision(), UiBackDecision.exit);
      expect(session.resolveBack(UiBackChoice.stay), UiBackOutcome.exited);
      expect(session.isOpen, isFalse);

      session = await UiEditingSession.begin(c, ops: _ops());
      session.setNodeVisible('home', 'home.ticker', false);
      expect(session.backDecision(), UiBackDecision.confirmDiscard);
      expect(session.resolveBack(UiBackChoice.stay), UiBackOutcome.stayed);
      expect(session.isOpen, isTrue);
      expect(session.resolveBack(UiBackChoice.discard), UiBackOutcome.exited);
      expect(c.profile.screen('home')!.root.findById('home.ticker')!.visible,
          isTrue);

      session = await UiEditingSession.begin(c, ops: _ops());
      session.setNodeVisible('home', 'home.ticker', false);
      expect(session.resolveBack(UiBackChoice.apply), UiBackOutcome.exited);
      expect(c.profile.screen('home')!.root.findById('home.ticker')!.visible,
          isFalse);
    });

    test('removed shipped section stays removed after reload', () async {
      final store = MemoryDesignProfileStore();
      final c = _controller(store);
      await c.ensureLoaded();
      final session = await UiEditingSession.begin(c, ops: _ops());
      session.removeNode('home', 'home.hero');
      expect(session.apply().applied, isTrue);
      await Future<void>.delayed(Duration.zero);

      final reloaded = _controller(store);
      await reloaded.ensureLoaded();
      expect(_homeIds(reloaded.profile), isNot(contains('home.hero')));
      // Other shipped sections still present exactly once.
      expect(_homeIds(reloaded.profile).toSet().length,
          _homeIds(reloaded.profile).length);
    });

    test('ops after close are rejected, not leaked', () async {
      final c = _controller();
      await c.ensureLoaded();
      final session = await UiEditingSession.begin(c, ops: _ops());
      session.cancel();
      final outcome =
          session.addNode('home', parentId: 'home.root', type: 'ui.text');
      expect(outcome.ok, isFalse);
      expect(outcome.rejection!.code, UiEditRejectionCode.sessionClosed);
      expect(c.isStaging, isFalse);
    });
  });

  group('import extensions + format version', () {
    ProfileImportResult importDoc(Map<String, Object?> profileDoc) {
      final envelope = {
        'format': kProfileExportFormat,
        'format_version': profileDoc['format_version'] ?? 1,
        'exported_at': '2026-12-18T00:00:00Z',
        'app': 'nirjas',
        'profile': profileDoc,
        'integrity': {
          'algorithm': 'sha256',
          'digest': sha256Hex(utf8.encode(canonicalJson(profileDoc))),
        },
      };
      return importDesignProfile(jsonEncode(envelope),
          paletteIds: const {}, fontFamilies: const {});
    }

    Map<String, Object?> docWithHomeChildren(List<Object?> children) => {
          'schema_version': 2,
          'format_version': 1,
          'profile_id': 'hostile',
          'name': 'Hostile',
          'screens': {
            'home': {
              'root': {
                'id': 'home.root',
                'type': 'layout.column',
                'children': children,
              },
            },
          },
        };

    test('P2 profile (default export) imports clean, format 1', () {
      final exported = exportDesignProfile(
          defaultUiProfile().copyWith(profileId: 'p2', name: 'P2 design'));
      final envelope = jsonDecode(exported) as Map;
      expect(envelope['format_version'], 1);
      final result = importDesignProfile(exported,
          paletteIds: const {}, fontFamilies: const {});
      expect(result.ok, isTrue);
      expect(result.dropped, isEmpty);
      expect(_homeIds(result.profile!), _homeIds(defaultUiProfile()));
    });

    test('hostile: hidden masthead repaired, lock claims stripped', () {
      final result = importDoc(docWithHomeChildren([
        {
          'id': 'home.masthead',
          'type': 'home.masthead',
          'visible': false,
          'meta': {'locked': false, 'hideable': true},
        },
        {
          'id': 'home.hero',
          'type': 'home.hero',
          'meta': {'locked': true}
        },
      ]));
      expect(result.ok, isTrue);
      final root = result.profile!.screen('home')!.root;
      expect(root.findById('home.masthead')!.visible, isTrue);
      expect(root.findById('home.masthead')!.meta, isEmpty);
      expect(root.findById('home.hero')!.meta, isEmpty);
      expect(result.dropped.join(' '), contains('locked'));
    });

    test('hostile: singleton extras, bad nesting, props, actions dropped', () {
      final result = importDoc(docWithHomeChildren([
        {'id': 'm1', 'type': 'home.mission'},
        {'id': 'm2', 'type': 'home.mission'},
        {
          'id': 'row1',
          'type': 'layout.row',
          'children': [
            {'id': 's1', 'type': 'home.story_list'},
            {
              'id': 'h1',
              'type': 'ui.heading',
              'props': {'text': 'ok', 'onclick': 'evil()'},
              'actions': {
                'tap': {'id': 'story.open', 'params': {}}
              },
              'data_binding': {'source': 'edition.today.stories'},
            },
          ],
        },
        {
          'id': 'x1',
          'type': 'practice.item',
          'props': {'target': 'quiz'}
        },
      ]));
      expect(result.ok, isTrue);
      final root = result.profile!.screen('home')!.root;
      expect(root.walk.where((n) => n.type == 'home.mission').length, 1);
      expect(root.findById('s1'), isNull); // story list in row dropped
      final heading = root.findById('h1')!;
      expect(heading.props, {'text': 'ok'});
      expect(heading.actions, isEmpty);
      expect(heading.dataBinding, isNull);
      expect(root.findById('x1'), isNull); // wrong-screen type dropped
      expect(result.dropped.length, greaterThanOrEqualTo(5));
    });

    test('hostile: wrong root type drops the screen', () {
      final result = importDoc({
        'schema_version': 2,
        'format_version': 1,
        'profile_id': 'hostile',
        'name': 'Hostile',
        'screens': {
          'home': {
            'root': {'id': 'home.root', 'type': 'layout.row', 'children': []},
          },
          'remember': defaultUiProfile().screen('remember')!.toJson(),
        },
      });
      expect(result.ok, isTrue);
      expect(result.profile!.screen('home'), isNull);
      expect(result.profile!.screen('remember'), isNotNull);
    });

    test('conditional format: ui.* content exports format 2', () {
      final ops = _ops();
      final withHeading = ops
          .addNode(
              defaultUiProfile().copyWith(profileId: 'x', name: 'X'), 'home',
              parentId: 'home.root', type: 'ui.heading')
          .profile!;
      expect(requiredProfileFormatVersion(withHeading), 2);
      final envelope = jsonDecode(exportDesignProfile(withHeading)) as Map;
      expect(envelope['format_version'], 2);
      expect((envelope['profile'] as Map)['format_version'], 2);
      // This build imports format 2 fine.
      final result = importDesignProfile(exportDesignProfile(withHeading),
          paletteIds: const {}, fontFamilies: const {});
      expect(result.ok, isTrue);
      // Format 3 is rejected with the update message.
      final doc = withHeading.copyWith(formatVersion: 3).toJson();
      final rejected = importDoc(doc);
      expect(rejected.ok, isFalse);
      expect(rejected.errorEn, contains('newer version'));
    });

    test('parse accepts format 2, rejects format 3', () {
      final doc = defaultUiProfile().copyWith(formatVersion: 2).toJson();
      final parsed = parseUiProfile(doc);
      expect(parsed.ok, isTrue);
      expect(parsed.profile!.formatVersion, 2);
      final doc3 = defaultUiProfile().copyWith(formatVersion: 3).toJson();
      expect(parseUiProfile(doc3).ok, isFalse);
    });

    test('user node ids and duplicate_of survive import', () {
      final ops = _ops();
      var p = defaultUiProfile().copyWith(profileId: 'x', name: 'X');
      p = ops.duplicateNode(p, 'home', 'home.ticker').profile!;
      final result = importDesignProfile(exportDesignProfile(p),
          paletteIds: const {}, fontFamilies: const {});
      expect(result.ok, isTrue);
      final dup = result.profile!
          .screen('home')!
          .root
          .walk
          .where((n) => n.meta['duplicate_of'] == 'home.ticker')
          .single;
      expect(isUserNodeId(dup.id), isTrue);
    });
  });
}
