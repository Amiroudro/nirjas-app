/// P3 M3: Visual Builder interface widget tests.
///
/// Selector tiers/honesty, preview reflecting staged edits,
/// component browser placeability, structure ops through the UI,
/// invalid-destination feedback, locked protection, properties
/// editing, Apply/Cancel/Back, reset, Remember LIMITED +
/// semantics guard, screen-switch preservation, and learning
/// data untouched. Real bundled editions drive the preview.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/visual_builder_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/ui_engine/ui_engine.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

late List<Edition> editions;

Future<AppState> _state({bool withEditions = true}) async {
  final state = AppState();
  await state.init();
  state.lang = 'en';
  state.newsLang = 'en';
  if (withEditions) await state.setEditions(editions, 0, null);
  return state;
}

UiProfileController _controller() =>
    UiProfileController(profileStore: MemoryDesignProfileStore());

Future<void> _pump(
  WidgetTester tester, {
  required AppState state,
  required UiProfileController controller,
  String? initialScreen,
  bool dark = false,
}) async {
  tester.view.physicalSize = const Size(412, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? buildDarkTheme() : buildLightTheme(),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: FilledButton(
              key: const ValueKey('host-open'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => VisualBuilderScreen(
                    state: state,
                    controller: controller,
                    initialScreen: initialScreen,
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey('host-open')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(find.byKey(ValueKey(key), skipOffstage: false));
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump();
}

Future<void> _reveal(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(ValueKey(key), skipOffstage: false));
  await tester.pump();
}

List<String> _homeIds(UiProfileController c) =>
    [for (final n in c.screen('home')!.root.children) n.id];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    editions = (await loadEditions()).editions;
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('selector: tiers honest, all screens selectable (M4)',
      (tester) async {
    final state = await _state();
    final controller = _controller();
    await _pump(tester, state: state, controller: controller);

    expect(find.byKey(const ValueKey('builder-selector')), findsOneWidget);
    expect(find.text('FULL'), findsWidgets);
    expect(find.text('LIMITED'), findsWidgets);
    for (final id in [
      'home',
      'practice',
      'exam',
      'vocab',
      'english',
      'remember',
      'knowledge',
      'me',
    ]) {
      await _reveal(tester, 'builder-screen-$id');
      expect(find.byKey(ValueKey('builder-screen-$id')), findsOneWidget,
          reason: id);
    }
    // M4: every listed screen is implemented; nothing is
    // stamped coming-later any more.
    expect(find.textContaining('Coming later'), findsNothing);
    // NONE screens absent.
    expect(find.text('Quiz'), findsNothing);

    // Scroll back to the top for the tap checks.
    await _reveal(tester, 'builder-screen-practice');
    // M4: Practice opens its editor.
    await _tapKey(tester, 'builder-screen-practice');
    expect(find.byKey(const ValueKey('builder-preview')), findsOneWidget);
    await _tapKey(tester, 'builder-screens');

    // Home opens too.
    await _reveal(tester, 'builder-screen-home');
    await _tapKey(tester, 'builder-screen-home');
    expect(find.byKey(const ValueKey('builder-preview')), findsOneWidget);
    expect(find.byKey(const ValueKey('builder-structure')), findsOneWidget);
  });

  testWidgets('preview reflects staged hide; undo restores', (tester) async {
    final state = await _state();
    final controller = _controller();
    await _pump(tester,
        state: state, controller: controller, initialScreen: 'home');
    expect(find.byKey(const ValueKey('builder-sample-marker')), findsNothing);

    await _tapKey(tester, 'builder-node-home.ticker');
    await _tapKey(tester, 'builder-toggle-visible');
    expect(
        find.textContaining('hidden (not shown in the app)'), findsOneWidget);
    // Staged only: committed profile still default until Apply,
    // but the staged tree is what the controller shows.
    expect(controller.screen('home')!.root.findById('home.ticker')!.visible,
        isFalse);

    await _tapKey(tester, 'builder-undo');
    expect(find.textContaining('hidden (not shown in the app)'), findsNothing);
    await _tapKey(tester, 'builder-redo');
    expect(
        find.textContaining('hidden (not shown in the app)'), findsOneWidget);
  });

  testWidgets('browser offers only placeable components', (tester) async {
    final state = await _state();
    final controller = _controller();
    await _pump(tester,
        state: state, controller: controller, initialScreen: 'home');
    await _tapKey(tester, 'builder-tab-add');
    expect(find.byKey(const ValueKey('builder-browser')), findsOneWidget);
    expect(find.textContaining('Adding into:'), findsOneWidget);

    // Placeable into the home root.
    for (final type in [
      'ui.heading',
      'ui.text',
      'ui.divider',
      'ui.spacer',
      'home.ticker',
      'home.hero',
      'home.story_list',
      'home.explore',
      'layout.column',
      'layout.row',
      'layout.grid',
      'layout.accordion',
      'search.entry', // M4
      'ui.action_row', // M4
    ]) {
      await _reveal(tester, 'builder-add-$type');
      expect(find.byKey(ValueKey('builder-add-$type')), findsOneWidget,
          reason: type);
    }
    // Not placeable / singleton-present / planned: absent.
    for (final type in [
      'home.masthead', // locked, not placeable
      'home.mission', // singleton already present
      'home.notices', // singleton already present
      'layout.stack', // restricted container
      'layout.tabs', // restricted container
      'practice.item', // belongs to Practice, not Home
      'remember.tile.statement',
    ]) {
      expect(find.byKey(ValueKey('builder-add-$type')), findsNothing,
          reason: type);
    }
  });

  testWidgets('structure ops via UI: add, duplicate, reorder, remove',
      (tester) async {
    final state = await _state();
    final controller = _controller();
    await _pump(tester,
        state: state, controller: controller, initialScreen: 'home');
    final before = _homeIds(controller).length;

    await _tapKey(tester, 'builder-tab-add');
    await _reveal(tester, 'builder-add-ui.heading');
    await _tapKey(tester, 'builder-add-ui.heading');
    expect(_homeIds(controller).length, before + 1);
    expect(_homeIds(controller).last, startsWith('u.home.'));

    // Duplicate the ticker.
    await _tapKey(tester, 'builder-node-home.ticker');
    await _tapKey(tester, 'builder-duplicate');
    final tickers = controller
        .screen('home')!
        .root
        .children
        .where((n) => n.type == 'home.ticker')
        .length;
    expect(tickers, 2);

    // Reorder: move explore up.
    final idsBefore = _homeIds(controller);
    await _reveal(tester, 'builder-node-home.explore');
    await _tapKey(tester, 'builder-node-home.explore');
    await _tapKey(tester, 'builder-move-up');
    final idsAfter = _homeIds(controller);
    expect(idsAfter.indexOf('home.explore'),
        idsBefore.indexOf('home.explore') - 1);

    // Remove the added heading (with confirmation).
    final headingId =
        _homeIds(controller).firstWhere((id) => id.startsWith('u.home.'));
    await _reveal(tester, 'builder-node-$headingId');
    await _tapKey(tester, 'builder-node-$headingId');
    await _tapKey(tester, 'builder-remove');
    await _tapKey(tester, 'builder-confirm-action');
    expect(_homeIds(controller), isNot(contains(headingId)));
  });

  testWidgets('invalid destination explained; locked masthead protected',
      (tester) async {
    final state = await _state();
    final controller = _controller();
    await _pump(tester,
        state: state, controller: controller, initialScreen: 'home');

    // Add a row container, then try to move the story list in.
    await _tapKey(tester, 'builder-tab-add');
    await _reveal(tester, 'builder-add-layout.row');
    await _tapKey(tester, 'builder-add-layout.row');
    final rowId =
        _homeIds(controller).firstWhere((id) => id.startsWith('u.home.'));

    await _tapKey(tester, 'builder-node-home.story_list');
    await _tapKey(tester, 'builder-move-to');
    final target = find.byKey(ValueKey('builder-move-target-$rowId'));
    expect(target, findsOneWidget);
    expect(find.textContaining('cannot go in that container'), findsWidgets);
    final row = tester.widget<InkWell>(target);
    expect(row.onTap, isNull);
    // Dismiss sheet.
    await tester.tapAt(const Offset(200, 60));
    await tester.pump(const Duration(milliseconds: 350));

    // Locked masthead: no hide/remove/duplicate actions.
    await _tapKey(tester, 'builder-node-home.masthead');
    expect(find.byKey(const ValueKey('builder-toggle-visible')), findsNothing);
    expect(find.byKey(const ValueKey('builder-remove')), findsNothing);
    expect(find.byKey(const ValueKey('builder-duplicate')), findsNothing);
    expect(find.byIcon(Icons.lock_outline), findsWidgets);

    // Properties explain the restriction instead of fake controls.
    await _tapKey(tester, 'builder-properties');
    expect(
        find.byKey(const ValueKey('builder-properties-sheet')), findsOneWidget);
    expect(find.textContaining('Essential app infrastructure'), findsOneWidget);
    expect(find.textContaining('Scope: this component only'), findsOneWidget);
    expect(find.byKey(const ValueKey('builder-prop-visible')), findsNothing);
  });

  testWidgets('properties editing: heading text reaches preview',
      (tester) async {
    final state = await _state();
    final controller = _controller();
    await _pump(tester,
        state: state, controller: controller, initialScreen: 'home');
    await _tapKey(tester, 'builder-tab-add');
    await _reveal(tester, 'builder-add-ui.heading');
    await _tapKey(tester, 'builder-add-ui.heading');
    final headingId =
        _homeIds(controller).firstWhere((id) => id.startsWith('u.home.'));
    await _tapKey(tester, 'builder-properties');
    final field = find.byKey(ValueKey('builder-prop-text-$headingId'));
    expect(field, findsOneWidget);
    await tester.enterText(
        find.descendant(of: field, matching: find.byType(TextField)),
        'My study corner');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    final node = controller.screen('home')!.root.findById(headingId)!;
    expect(node.props['text'], 'My study corner');
    // Style panel embedded with reset.
    expect(find.byKey(const ValueKey('builder-reset-style')), findsOneWidget);
  });

  testWidgets('cancel discards; apply commits into profile', (tester) async {
    final state = await _state();
    final controller = _controller();
    await _pump(tester,
        state: state, controller: controller, initialScreen: 'home');
    await _tapKey(tester, 'builder-node-home.ticker');
    await _tapKey(tester, 'builder-toggle-visible');
    await _tapKey(tester, 'builder-cancel');
    expect(find.text('Discard changes?'), findsOneWidget);
    await _tapKey(tester, 'builder-discard-confirm');
    expect(find.byKey(const ValueKey('host-open')), findsOneWidget);
    expect(controller.isDefault, isTrue);
    expect(controller.screen('home')!.root.findById('home.ticker')!.visible,
        isTrue);

    // Apply path.
    await tester.tap(find.byKey(const ValueKey('host-open')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _tapKey(tester, 'builder-node-home.ticker');
    await _tapKey(tester, 'builder-toggle-visible');
    await _tapKey(tester, 'builder-apply');
    expect(find.byKey(const ValueKey('host-open')), findsOneWidget);
    expect(controller.isDefault, isFalse); // forked My design
    expect(controller.screen('home')!.root.findById('home.ticker')!.visible,
        isFalse);
  });

  testWidgets('back: clean exits, dirty asks Apply/Discard/Stay',
      (tester) async {
    final state = await _state();
    final controller = _controller();
    await _pump(tester,
        state: state, controller: controller, initialScreen: 'home');
    // Clean back exits without a dialog.
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('host-open')), findsOneWidget);
    expect(find.textContaining('Apply your changes'), findsNothing);

    // Dirty back: Stay keeps editing, Discard exits clean.
    await tester.tap(find.byKey(const ValueKey('host-open')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _tapKey(tester, 'builder-node-home.ticker');
    await _tapKey(tester, 'builder-toggle-visible');
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('Apply your changes'), findsOneWidget);
    await _tapKey(tester, 'builder-back-stay');
    expect(find.byKey(const ValueKey('builder-preview')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 400));
    await _tapKey(tester, 'builder-back-discard');
    expect(find.byKey(const ValueKey('host-open')), findsOneWidget);
    expect(controller.screen('home')!.root.findById('home.ticker')!.visible,
        isTrue);
  });

  testWidgets('reset screen and profile; screen switch preserves edits',
      (tester) async {
    final state = await _state();
    final controller = _controller();
    await _pump(tester, state: state, controller: controller);
    await _tapKey(tester, 'builder-screen-home');
    await _tapKey(tester, 'builder-node-home.ticker');
    await _tapKey(tester, 'builder-toggle-visible');

    // Switch away and back: edits preserved, dirty marker shown.
    await _tapKey(tester, 'builder-screens');
    expect(find.byKey(const ValueKey('builder-dirty-home')), findsOneWidget);
    await _tapKey(tester, 'builder-screen-remember');
    expect(find.byKey(const ValueKey('builder-remember')), findsOneWidget);
    await _tapKey(tester, 'builder-screens');
    await _tapKey(tester, 'builder-screen-home');
    expect(
        find.textContaining('hidden (not shown in the app)'), findsOneWidget);

    // Reset screen restores the ticker.
    await _tapKey(tester, 'builder-reset-screen');
    await _tapKey(tester, 'builder-confirm-action');
    expect(find.textContaining('hidden (not shown in the app)'), findsNothing);
    expect(controller.screen('home')!.root.findById('home.ticker')!.visible,
        isTrue);
  });

  testWidgets('remember LIMITED: presentation, kinds, semantics guard',
      (tester) async {
    final state = await _state();
    final controller = _controller();
    await _pump(tester,
        state: state, controller: controller, initialScreen: 'remember');
    expect(find.byKey(const ValueKey('builder-remember')), findsOneWidget);
    // No structure/add tabs in the limited editor.
    expect(find.byKey(const ValueKey('builder-tab-add')), findsNothing);
    expect(find.byKey(const ValueKey('builder-tab-structure')), findsNothing);
    expect(find.textContaining('growth rate never becomes a share donut'),
        findsOneWidget);

    await _tapKey(tester, 'builder-remember-classic');
    expect(controller.appearance.rememberPresentation, 'classic');
    await _tapKey(tester, 'builder-remember-mosaic');
    expect(controller.appearance.rememberPresentation, 'mosaic');

    // Donut kind: only meaning-preserving replacements offered.
    await _tapKey(tester, 'builder-kind-donutPercent');
    expect(find.byKey(const ValueKey('builder-replacement-donutPercent')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('builder-replacement-progressBar')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('builder-replacement-posterFigure')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('builder-replacement-growthPercent')),
        findsNothing);
    await _tapKey(tester, 'builder-replacement-progressBar');
    final kindNode = controller
        .screen('remember')!
        .root
        .findById('remember.kind.donutPercent')!;
    expect(kindNode.type, 'remember.tile.progressBar');
  });

  testWidgets('preview inert + learning data untouched; sample labelled',
      (tester) async {
    final state = await _state(withEditions: false);
    final controller = _controller();
    final quizBefore = state.quizHistory.length;
    final streakBefore = state.quizStreakDays;
    await _pump(tester,
        state: state, controller: controller, initialScreen: 'home');
    expect(find.byKey(const ValueKey('builder-sample-marker')), findsOneWidget);
    expect(find.textContaining('Sample headline'), findsWidgets);

    // Tapping preview content selects it; never navigates.
    await tester
        .tap(find.byKey(const ValueKey('builder-preview-node-home.masthead')));
    await tester.pump();
    expect(find.byKey(const ValueKey('builder-preview')), findsOneWidget);

    // Dark + width preview toggles work.
    await _tapKey(tester, 'builder-preview-dark');
    await _tapKey(tester, 'builder-preview-412');
    await _tapKey(tester, 'builder-preview-light');
    await _tapKey(tester, 'builder-preview-360');

    await _tapKey(tester, 'builder-node-home.ticker');
    await _tapKey(tester, 'builder-toggle-visible');
    await _tapKey(tester, 'builder-apply');
    expect(state.quizHistory.length, quizBefore);
    expect(state.quizStreakDays, streakBefore);
  });

  testWidgets('drag reorder: long-press drag moves a section', (tester) async {
    final state = await _state();
    final controller = _controller();
    await _pump(tester,
        state: state, controller: controller, initialScreen: 'home');
    final before = _homeIds(controller);
    final from = find.byKey(const ValueKey('builder-node-home.explore'));
    final to = find.byKey(const ValueKey('builder-node-home.ticker'));
    await tester.ensureVisible(find.byKey(
        const ValueKey('builder-node-home.explore'),
        skipOffstage: false));
    await tester.pump(const Duration(milliseconds: 350));
    final gesture = await tester.startGesture(tester.getCenter(from));
    await tester.pump(const Duration(milliseconds: 600)); // long-press
    await gesture.moveTo(tester.getCenter(to));
    await tester.pump(const Duration(milliseconds: 300));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 400));
    final after = _homeIds(controller);
    expect(after.indexOf('home.explore'),
        lessThan(before.indexOf('home.explore')));
  });
}
