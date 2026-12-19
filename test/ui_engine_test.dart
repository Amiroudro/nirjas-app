/// Dynamic UI Engine P0 tests: schema, validation, registries,
/// renderer, controller persistence/reset/fallback, editor, and
/// home integration (default order, reorder, hide/restore, action
/// preservation).
library;

import 'dart:convert';

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/home_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/ui_engine/ui_engine.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<String> _homeOrder(UiProfileController c) => [
      for (final n in c.screen('home')!.root.children) n.id,
    ];

void main() {
  group('schema', () {
    test('default profile round-trips through JSON', () {
      final profile = defaultUiProfile();
      final result = parseUiProfile(jsonDecode(jsonEncode(profile.toJson())));
      expect(result.ok, isTrue, reason: '${result.issues}');
      expect(
        [for (final n in result.profile!.screen('home')!.root.children) n.id],
        [
          'home.masthead',
          'home.notices',
          'home.ticker',
          'home.hero',
          'home.mission',
          'home.story_list',
          'home.explore',
        ],
      );
      final hero = result.profile!.screen('home')!.root.findById('home.hero')!;
      expect(hero.dataBinding?.source, 'edition.today.stories');
      expect(hero.actions['openStory']?.id, 'story.open');
      expect(hero.actions['openStory']?.params['depth'], 'quick');
    });

    test('invalid documents are rejected, never throw', () {
      expect(parseUiProfile(null).ok, isFalse);
      expect(parseUiProfile('junk').ok, isFalse);
      expect(parseUiProfile({'screens': {}}).ok, isFalse);
      // Future schema version.
      final future = defaultUiProfile().toJson()
        ..['schema_version'] = kUiSchemaVersion + 1;
      expect(parseUiProfile(future).ok, isFalse);
      // Duplicate node ids.
      final dup = defaultUiProfile().toJson();
      final children = (((dup['screens'] as Map)['home'] as Map)['root']
          as Map)['children'] as List;
      children
          .add(Map<String, Object?>.of(children.first as Map<String, Object?>));
      expect(parseUiProfile(dup).ok, isFalse);
    });

    test('depth limit rejects pathological nesting', () {
      Map<String, Object?> nest(int depth) => {
            'id': 'n$depth',
            'type': 'layout.column',
            if (depth > 0) 'children': [nest(depth - 1)],
          };
      final doc = {
        'schema_version': 1,
        'profile_id': 'x',
        'name': 'x',
        'screens': {
          'home': {'root': nest(kUiMaxDepth + 5)}
        },
      };
      expect(parseUiProfile(doc).ok, isFalse);
    });
  });

  group('controller', () {
    test('reorder + hide persist across restart (new controller)', () async {
      final store = MemoryUiProfileStore();
      final c1 = UiProfileController(store: store);
      await c1.ensureLoaded();
      // Move explore (last) to just after masthead.
      c1.reorder('home', 'home.root', 6, 1);
      c1.setVisible('home', 'home.ticker', false);
      // Persist is fire-and-forget; let it land.
      await Future<void>.delayed(Duration.zero);
      expect(store.value, isNotNull);

      final c2 = UiProfileController(store: store);
      await c2.ensureLoaded();
      expect(_homeOrder(c2).sublist(0, 3),
          ['home.masthead', 'home.explore', 'home.notices']);
      expect(c2.screen('home')!.root.findById('home.ticker')!.visible, isFalse);
      expect(c2.isDefault, isFalse);
    });

    test('reset restores default and clears storage', () async {
      final store = MemoryUiProfileStore();
      final c = UiProfileController(store: store);
      await c.ensureLoaded();
      c.setVisible('home', 'home.hero', false);
      await Future<void>.delayed(Duration.zero);
      expect(store.value, isNotNull);
      await c.reset();
      expect(store.value, isNull);
      expect(c.isDefault, isTrue);
      expect(c.screen('home')!.root.findById('home.hero')!.visible, isTrue);
    });

    test('invalid stored config falls back to default', () async {
      final store = MemoryUiProfileStore('{"schema_version": 99}');
      final c = UiProfileController(store: store);
      await c.ensureLoaded();
      expect(c.isDefault, isTrue);
      expect(c.loadIssues, isNotEmpty);
      expect(_homeOrder(c).first, 'home.masthead');

      final garbage =
          UiProfileController(store: MemoryUiProfileStore('not json at all'));
      await garbage.ensureLoaded();
      expect(garbage.isDefault, isTrue);
      expect(garbage.loadIssues, isNotEmpty);
    });

    test('missing default sections are merged back on load', () async {
      // Stored profile from before a section existed.
      final doc = defaultUiProfile().toJson();
      final children = (((doc['screens'] as Map)['home'] as Map)['root']
          as Map)['children'] as List;
      children.removeWhere((n) => (n as Map)['id'] == 'home.explore');
      doc['profile_id'] = 'custom';
      final c =
          UiProfileController(store: MemoryUiProfileStore(jsonEncode(doc)));
      await c.ensureLoaded();
      expect(_homeOrder(c), contains('home.explore'));
    });

    test('applyProfileJson rejects invalid, keeps current', () async {
      final c = UiProfileController(store: MemoryUiProfileStore());
      await c.ensureLoaded();
      final issues = c.applyProfileJson({'nope': true});
      expect(issues.any((i) => i.fatal), isTrue);
      expect(c.isDefault, isTrue);
    });
  });

  group('renderer + registries', () {
    testWidgets('containers, unknown type placeholder, action dispatch',
        (tester) async {
      final registries = UiEngineRegistries();
      var tapped = 0;
      registries.actions.register('test.tap', (_, params) {
        tapped += (params['amount'] as num).toInt();
      });
      registries.components.register(
        'test.card',
        (context, ctx) => GestureDetector(
          onTap: () => ctx.dispatch('tap', {'amount': 2}),
          child: Text('card:${ctx.node.id}'),
        ),
      );
      const root = UiNode(
        id: 'root',
        type: UiTypes.column,
        children: [
          UiNode(
            id: 'a',
            type: 'test.card',
            actions: {
              'tap': UiActionBinding('test.tap', {'amount': 1}),
            },
          ),
          UiNode(id: 'b', type: 'no.such.type'),
          UiNode(id: 'c', type: UiTypes.text, props: {'text': 'hello'}),
          UiNode(
              id: 'd',
              type: UiTypes.text,
              props: {'text': 'hidden'},
              visible: false),
        ],
      );
      final renderer = UiRenderer(registries);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(builder: (context) => renderer.render(context, root)),
        ),
      ));
      expect(find.text('card:a'), findsOneWidget);
      expect(find.text('hello'), findsOneWidget);
      expect(find.text('hidden'), findsNothing);
      expect(find.byKey(const ValueKey('ui-unknown-b')), findsOneWidget);
      expect(renderer.issues.single, contains('no.such.type'));

      await tester.tap(find.text('card:a'));
      // Runtime params merge over static params.
      expect(tapped, 2);
    });

    testWidgets('unknown action dispatch is recorded, not fatal',
        (tester) async {
      final registries = UiEngineRegistries();
      await tester.pumpWidget(MaterialApp(
        home: Builder(builder: (context) {
          registries.actions
              .dispatch(context, const UiActionBinding('no.such.action'));
          return const SizedBox();
        }),
      ));
      expect(registries.actions.unknownDispatches, ['no.such.action']);
    });
  });

  group('editor', () {
    testWidgets('hide/restore switch + reset', (tester) async {
      final store = MemoryUiProfileStore();
      final controller = UiProfileController(store: store);
      await controller.ensureLoaded();
      await tester.pumpWidget(MaterialApp(
        home: UiSectionEditorScreen(
          controller: controller,
          screenId: 'home',
          labels: {
            for (final m in homeSectionMeta) m.nodeId: m.labelEn,
          },
          hideableIds: {
            for (final m in homeSectionMeta)
              if (m.hideable) m.nodeId,
          },
          copy: const UiEditorCopy(
            title: 'Home layout',
            hint: 'Drag to reorder',
            reset: 'Reset',
            resetConfirmTitle: 'Restore?',
            resetConfirmBody: 'Original arrangement',
            cancel: 'Cancel',
            alwaysVisible: 'Always visible',
          ),
        ),
      ));
      await tester.pump();
      expect(find.text('Ticker'), findsOneWidget);
      // Masthead switch is locked (essential navigation).
      final mastheadTile =
          find.byKey(const ValueKey('ui-editor-home.masthead'));
      final mastheadSwitch = tester.widget<Switch>(
          find.descendant(of: mastheadTile, matching: find.byType(Switch)));
      expect(mastheadSwitch.onChanged, isNull);

      final tickerTile = find.byKey(const ValueKey('ui-editor-home.ticker'));
      await tester
          .tap(find.descendant(of: tickerTile, matching: find.byType(Switch)));
      await tester.pump();
      expect(controller.screen('home')!.root.findById('home.ticker')!.visible,
          isFalse);

      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset').last);
      await tester.pumpAndSettle();
      // P1 staging: reset previews live, persists on Apply.
      expect(controller.screen('home')!.root.findById('home.ticker')!.visible,
          isTrue);
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(controller.screen('home')!.root.findById('home.ticker')!.visible,
          isTrue);
      expect(store.value, isNotNull);
    });
  });

  group('home integration', () {
    late AppState state;
    late List<Edition> editions;

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      // Real font metrics, as in the existing home render tests;
      // without them Bengali text overflows in the test font.
      for (final (family, asset) in [
        ('AnekBangla', 'assets/fonts/AnekBangla-SemiBold.ttf'),
        ('AnekBangla', 'assets/fonts/AnekBangla-ExtraBold.ttf'),
        ('Gelasio', 'assets/fonts/Gelasio[wght].ttf'),
        ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Regular.ttf'),
        ('NotoSansBengali', 'assets/fonts/NotoSansBengali-Bold.ttf'),
      ]) {
        final data = await rootBundle.load(asset);
        await (FontLoader(family)..addFont(Future.value(data))).load();
      }
      final icons = File(
          '${Platform.environment['HOME']}/tools/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
      if (icons.existsSync()) {
        final bytes = await icons.readAsBytes();
        await (FontLoader('MaterialIcons')
              ..addFont(Future.value(ByteData.view(bytes.buffer))))
            .load();
      }
      SharedPreferences.setMockInitialValues({});
      state = AppState();
      await state.init();
      editions = (await loadEditions()).editions;
      await state.setEditions(editions, 0, null);
    });

    Future<void> pumpHome(
        WidgetTester tester, UiProfileController controller) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: buildLightTheme(),
        darkTheme: buildDarkTheme(),
        home: Scaffold(
          body: HomeScreen(state: state, uiController: controller),
        ),
      ));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('default profile renders home sections in shipped order',
        (tester) async {
      final controller = UiProfileController(store: MemoryUiProfileStore());
      await pumpHome(tester, controller);
      // Masthead + mission + story list header present.
      expect(find.textContaining('streak'), findsWidgets);
      expect(find.textContaining('mission'), findsWidgets);
      // Section order in the tree matches the default profile.
      final order = _homeOrder(controller);
      expect(order.first, 'home.masthead');
      expect(order.last, 'home.explore');
      // Explore entry exists below the fold; scroll to it.
      for (var i = 0; i < 6 && find.text('Explore').evaluate().isEmpty; i++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(find.text('Explore'), findsOneWidget);
    });

    testWidgets('hide + reorder apply live without restart', (tester) async {
      final controller = UiProfileController(store: MemoryUiProfileStore());
      await pumpHome(tester, controller);
      expect(find.textContaining('mission'), findsWidgets);

      controller.setVisible('home', 'home.mission', false);
      await tester.pump();
      expect(find.textContaining("Today's mission"), findsNothing);

      controller.setVisible('home', 'home.mission', true);
      await tester.pump();
      expect(find.textContaining("Today's mission"), findsWidgets);

      // Move explore above the story list: it becomes reachable
      // without scrolling past all stories.
      final before = _homeOrder(controller);
      controller.reorder(
          'home', 'home.root', before.indexOf('home.explore'), 1);
      await tester.pump();
      expect(_homeOrder(controller)[1], 'home.explore');
    });

    testWidgets('story open action still navigates', (tester) async {
      final controller = UiProfileController(store: MemoryUiProfileStore());
      await pumpHome(tester, controller);
      // Hero CTA dispatches story.open (quick depth).
      final cta = find.text('Read in 30 seconds');
      if (cta.evaluate().isEmpty) {
        // Bengali UI: use the Bengali label.
        await tester.tap(find.text('৩০ সেকেন্ডে পড়ুন').first);
      } else {
        await tester.tap(cta.first);
      }
      for (var i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      // Story detail pushed: home masthead no longer on top.
      expect(find.text('Read in 30 seconds'), findsNothing);
      expect(find.text('৩০ সেকেন্ডে পড়ুন'), findsNothing);
    });
  });
}
