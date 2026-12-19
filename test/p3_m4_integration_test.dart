/// P3 M4: full integration tests.
///
/// Practice/Exam FULL, Vocabulary/English/Me/Knowledge LIMITED,
/// shared Home builders + props + per-instance story-list state,
/// Remember chip deep-link, Design Profile independence /
/// switching / reset, P2 backward compatibility + conditional
/// format_version per screen, locked-core import restoration,
/// learning data untouched, navigation regression. Real bundled
/// editions drive the widget tests.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/english_screen.dart';
import 'package:nirjas/screens/exam_desk_screen.dart';
import 'package:nirjas/screens/home_screen.dart';
import 'package:nirjas/screens/knowledge_data_screen.dart';
import 'package:nirjas/screens/me_hub_screen.dart';
import 'package:nirjas/screens/practice_screen.dart';
import 'package:nirjas/screens/profile_screen.dart';
import 'package:nirjas/screens/visual_builder_screen.dart';
import 'package:nirjas/screens/vocabulary_lab_screen.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/ui_engine/ui_engine.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:nirjas/widgets/builder_preview.dart';
import 'package:nirjas/widgets/home_sections.dart';
import 'package:nirjas/widgets/remember_mosaic.dart';
import 'package:shared_preferences/shared_preferences.dart';

late List<Edition> editions;

Future<AppState> _state() async {
  final state = AppState();
  await state.init();
  state.lang = 'en';
  state.newsLang = 'en';
  await state.setEditions(editions, 0, null);
  return state;
}

UiProfileController _controller() =>
    UiProfileController(profileStore: MemoryDesignProfileStore());

UiStructuralOps _ops() =>
    UiStructuralOps(clock: () => DateTime.utc(2026, 12, 18, 23));

/// JSON with numbers normalized (16 vs 16.0 after sanitization).
String _treeJson(UiNode root) => jsonEncode(root.toJson())
    .replaceAllMapped(RegExp(r'(\d+)\.0(?=[,}\]])'), (m) => m.group(1)!);

List<String> _childIds(UiProfile p, String screen) =>
    [for (final n in p.screen(screen)!.root.children) n.id];

/// Controller whose active profile is [profile] (forked copy).
Future<UiProfileController> _activeWith(UiProfile profile) async {
  final c = _controller();
  await c.ensureLoaded();
  final created = c.createProfile(name: 'M4 test', source: profile);
  c.activateProfile(created.profileId);
  return c;
}

Future<void> _pump(WidgetTester tester, Widget child,
    {bool dark = false}) async {
  tester.view.physicalSize = const Size(412, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: dark ? buildDarkTheme() : buildLightTheme(),
    home: Scaffold(body: SafeArea(child: child)),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    editions = (await loadEditions()).editions;
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('default trees = shipped UI', () {
    test('section order and composition per screen', () {
      final p = defaultUiProfile();
      expect(_childIds(p, 'practice'), [
        'practice.challenge',
        'practice.group.remember',
        'practice.group.check',
        'practice.group.connect',
      ]);
      final remember =
          p.screen('practice')!.root.findById('practice.group.remember')!;
      expect([
        for (final n in remember.children) n.id
      ], [
        'practice.forecast',
        'practice.item.flashcards',
        'practice.item.word_garden',
        'practice.item.memory_palace',
        'practice.item.revision',
        'practice.item.todays_review',
        'practice.item.english',
      ]);
      final check =
          p.screen('practice')!.root.findById('practice.group.check')!;
      expect(check.children.length, 10);
      expect(_childIds(p, 'exam'), [
        'exam.track',
        'exam.about',
        'exam.pathway',
        'exam.weights',
        'exam.bank',
        'exam.notices',
        'exam.papers',
        'exam.map',
        'exam.living',
        'exam.echo',
      ]);
      expect(_childIds(p, 'vocab'), [
        'vocab.word_of_day',
        'vocab.flashcard_entry',
        'vocab.drills_entry',
        'vocab.garden',
        'vocab.word_list',
      ]);
      expect(_childIds(p, 'english'), ['english.date_list']);
      expect(_childIds(p, 'knowledge'), ['knowledge.presentation']);
      expect(_childIds(p, 'me'), [
        'me.stats',
        'me.readiness',
        'me.stamp_book',
        'me.hardest',
        'me.saved',
        'me.profile',
      ]);
      for (final e in p.screens.entries) {
        expect(validateUiTree(e.key, e.value.root), isEmpty, reason: e.key);
      }
      // Every implemented spec has a builder somewhere: default
      // trees + addable utility/search/action/flashcard types.
      final registered = <String>{
        for (final screen in p.screens.values)
          for (final n in screen.root.walk) n.type,
        'search.entry',
        'ui.action_row',
        'english.flashcard_entry',
        'remember.presentation.classic',
        for (final kind in rememberKindNames) 'remember.tile.$kind',
      };
      expect(
          uiSpecRegistry.verifyBuilderAgreement(registered,
              rendererBuiltIns: kUiRendererBuiltInTypes),
          isEmpty);
    });
  });

  group('builder ops per new screen', () {
    test('practice FULL: add/remove/reorder/move/duplicate/hide/props/style',
        () {
      final ops = _ops();
      var p = defaultUiProfile();
      // Add search entry + action row at root.
      var out = ops.addNode(p, 'practice',
          parentId: 'practice.root', type: 'search.entry');
      expect(out.ok, isTrue, reason: '${out.rejection}');
      p = out.profile!;
      out = ops.addNode(p, 'practice',
          parentId: 'practice.root',
          type: 'ui.action_row',
          props: {'label': 'Quiz now', 'action': 'practice.open'});
      expect(out.ok, isTrue);
      p = out.profile!;
      // Duplicate a practice item (shortcut) inside its group.
      out = ops.duplicateNode(p, 'practice', 'practice.item.quiz');
      expect(out.ok, isTrue, reason: '${out.rejection}');
      p = out.profile!;
      final check =
          p.screen('practice')!.root.findById('practice.group.check')!;
      expect(
          check.children.where((n) => n.props['target'] == 'quiz').length, 2);
      // Move english item from remember to check group.
      out = ops.moveNode(p, 'practice',
          nodeId: 'practice.item.english', newParentId: 'practice.group.check');
      expect(out.ok, isTrue, reason: '${out.rejection}');
      p = out.profile!;
      // Reorder groups: connect first after challenge.
      out = ops.reorderNode(p, 'practice',
          parentId: 'practice.root', oldIndex: 3, newIndex: 1);
      expect(out.ok, isTrue);
      p = out.profile!;
      expect(_childIds(p, 'practice')[1], 'practice.group.connect');
      // Hide forecast, edit group props + item target + style.
      out = ops.setNodeVisible(p, 'practice', 'practice.forecast', false);
      expect(out.ok, isTrue);
      p = out.profile!;
      out = ops.setNodeProps(p, 'practice', 'practice.group.check',
          {'title': 'Verify', 'fill': 'blush'});
      expect(out.ok, isTrue);
      p = out.profile!;
      expect(
          p
              .screen('practice')!
              .root
              .findById('practice.group.check')!
              .props['title'],
          'Verify');
      out = ops
          .setNodeStyle(p, 'practice', 'practice.challenge', {'opacity': 0.9});
      expect(out.ok, isTrue);
      p = out.profile!;
      // Remove challenge (tombstoned), re-add it from the palette.
      out = ops.removeNode(p, 'practice', 'practice.challenge');
      expect(out.ok, isTrue);
      p = out.profile!;
      expect(_childIds(p, 'practice'), isNot(contains('practice.challenge')));
      out = ops.addNode(p, 'practice',
          parentId: 'practice.root', type: 'practice.challenge', index: 0);
      expect(out.ok, isTrue);
      p = out.profile!;
      expect(validateUiTree('practice', p.screen('practice')!.root), isEmpty);
    });

    test('exam FULL: reorder/hide/remove/re-add/style; track locked', () {
      final ops = _ops();
      var p = defaultUiProfile();
      var out = ops.reorderNode(p, 'exam',
          parentId: 'exam.root', oldIndex: 9, newIndex: 1);
      expect(out.ok, isTrue);
      p = out.profile!;
      expect(_childIds(p, 'exam')[1], 'exam.echo');
      out = ops.setNodeVisible(p, 'exam', 'exam.notices', false);
      expect(out.ok, isTrue);
      p = out.profile!;
      out = ops.removeNode(p, 'exam', 'exam.papers');
      expect(out.ok, isTrue);
      p = out.profile!;
      out = ops.addNode(p, 'exam', parentId: 'exam.root', type: 'exam.papers');
      expect(out.ok, isTrue, reason: '${out.rejection}');
      p = out.profile!;
      out = ops.setNodeStyle(p, 'exam', 'exam.pathway', {'opacity': 0.85});
      expect(out.ok, isTrue);
      p = out.profile!;
      // Track selector: locked every way.
      expect(ops.setNodeVisible(p, 'exam', 'exam.track', false).ok, isFalse);
      expect(ops.removeNode(p, 'exam', 'exam.track').ok, isFalse);
      expect(ops.duplicateNode(p, 'exam', 'exam.track').ok, isFalse);
      expect(
          ops.addNode(p, 'exam', parentId: 'exam.root', type: 'exam.track').ok,
          isFalse);
      // Sections are singletons: no duplicates.
      expect(ops.duplicateNode(p, 'exam', 'exam.pathway').ok, isFalse);
      expect(validateUiTree('exam', p.screen('exam')!.root), isEmpty);
    });

    test('limited screens: reorder/hide/style; locked cores refuse', () {
      final ops = _ops();
      var p = defaultUiProfile();
      // Vocab: garden above word of day, hide drills, style garden.
      var out = ops.reorderNode(p, 'vocab',
          parentId: 'vocab.root', oldIndex: 3, newIndex: 0);
      expect(out.ok, isTrue);
      p = out.profile!;
      expect(_childIds(p, 'vocab').first, 'vocab.garden');
      out = ops.setNodeVisible(p, 'vocab', 'vocab.drills_entry', false);
      expect(out.ok, isTrue);
      p = out.profile!;
      out = ops.setNodeStyle(p, 'vocab', 'vocab.garden', {'opacity': 0.9});
      expect(out.ok, isTrue);
      p = out.profile!;
      // Word-list core locked; sections not removable/duplicable.
      expect(
          ops.setNodeVisible(p, 'vocab', 'vocab.word_list', false).ok, isFalse);
      expect(ops.removeNode(p, 'vocab', 'vocab.word_list').ok, isFalse);
      expect(ops.duplicateNode(p, 'vocab', 'vocab.word_list').ok, isFalse);
      expect(ops.removeNode(p, 'vocab', 'vocab.garden').ok, isFalse);
      expect(ops.duplicateNode(p, 'vocab', 'vocab.garden').ok, isFalse);

      // English: add flashcards entry above the locked date list.
      out = ops.addNode(p, 'english',
          parentId: 'english.root', type: 'english.flashcard_entry', index: 0);
      expect(out.ok, isTrue, reason: '${out.rejection}');
      p = out.profile!;
      expect(ops.setNodeVisible(p, 'english', 'english.date_list', false).ok,
          isFalse);
      expect(ops.removeNode(p, 'english', 'english.date_list').ok, isFalse);

      // Me: hide/reorder hub sections; profile entry locked.
      out = ops.setNodeVisible(p, 'me', 'me.stats', false);
      expect(out.ok, isTrue);
      p = out.profile!;
      out = ops.reorderNode(p, 'me',
          parentId: 'me.root', oldIndex: 4, newIndex: 0);
      expect(out.ok, isTrue);
      p = out.profile!;
      expect(ops.setNodeVisible(p, 'me', 'me.profile', false).ok, isFalse);
      expect(ops.removeNode(p, 'me', 'me.profile').ok, isFalse);
      expect(ops.duplicateNode(p, 'me', 'me.profile').ok, isFalse);
      expect(ops.removeNode(p, 'me', 'me.saved').ok, isFalse);

      // Knowledge: presentation props only; nothing else placeable.
      out = ops.setNodeProps(p, 'knowledge', 'knowledge.presentation',
          {'defaultView': 'canvas', 'density': 'compact'});
      expect(out.ok, isTrue);
      p = out.profile!;
      expect(
          ops
              .addNode(p, 'knowledge',
                  parentId: 'knowledge.root', type: 'ui.heading')
              .ok,
          isFalse);
      expect(
          ops
              .setNodeVisible(p, 'knowledge', 'knowledge.presentation', false)
              .ok,
          isFalse);
      for (final screen in ['vocab', 'english', 'me', 'knowledge']) {
        expect(validateUiTree(screen, p.screen(screen)!.root), isEmpty,
            reason: screen);
      }
    });
  });

  group('profiles: independence, switching, reset, compat', () {
    test('two profiles retain independent layouts/styles; switching restores',
        () async {
      final ops = _ops();
      final c = _controller();
      await c.ensureLoaded();
      // Profile A: practice connect-first + exam echo hidden.
      var a = defaultUiProfile();
      a = ops
          .reorderNode(a, 'practice',
              parentId: 'practice.root', oldIndex: 3, newIndex: 1)
          .profile!;
      a = ops.setNodeVisible(a, 'exam', 'exam.echo', false).profile!;
      a = ops.setNodeStyle(a, 'me', 'me.stats', {'opacity': 0.7}).profile!;
      final profileA = c.createProfile(name: 'A', source: a);
      // Profile B: vocab garden hidden + knowledge canvas.
      var b = defaultUiProfile();
      b = ops.setNodeVisible(b, 'vocab', 'vocab.garden', false).profile!;
      b = ops.setNodeProps(b, 'knowledge', 'knowledge.presentation',
          {'defaultView': 'canvas'}).profile!;
      final profileB = c.createProfile(name: 'B', source: b);

      c.activateProfile(profileA.profileId);
      expect(_childIds(c.profile, 'practice')[1], 'practice.group.connect');
      expect(c.screen('exam')!.root.findById('exam.echo')!.visible, isFalse);
      expect(c.screen('vocab')!.root.findById('vocab.garden')!.visible, isTrue);
      c.activateProfile(profileB.profileId);
      expect(_childIds(c.profile, 'practice')[1], 'practice.group.remember');
      expect(
          c.screen('vocab')!.root.findById('vocab.garden')!.visible, isFalse);
      expect(
          c
              .screen('knowledge')!
              .root
              .findById('knowledge.presentation')!
              .props['defaultView'],
          'canvas');
      // Back to A: complete design restored.
      c.activateProfile(profileA.profileId);
      expect(_childIds(c.profile, 'practice')[1], 'practice.group.connect');
      expect(c.screen('me')!.root.findById('me.stats')!.style['opacity'], 0.7);
      // Default untouched.
      c.activateProfile(kUiDefaultProfileId);
      expect(_childIds(c.profile, 'practice')[1], 'practice.group.remember');
    });

    test('reset screen per new screen; reset profile via session', () async {
      final ops = _ops();
      var p = defaultUiProfile();
      for (final (screen, node) in [
        ('practice', 'practice.challenge'),
        ('exam', 'exam.notices'),
        ('vocab', 'vocab.garden'),
        ('me', 'me.stats'),
      ]) {
        p = ops.setNodeVisible(p, screen, node, false).profile!;
      }
      p = ops.setNodeProps(p, 'knowledge', 'knowledge.presentation',
          {'defaultView': 'canvas'}).profile!;
      final c = await _activeWith(p);
      for (final screen in ['practice', 'exam', 'vocab', 'me', 'knowledge']) {
        c.resetScreen(screen);
        expect(_treeJson(c.screen(screen)!.root),
            _treeJson(defaultUiProfile().screen(screen)!.root),
            reason: screen);
      }
    });

    test('P2 profile (home+remember only) merges new screens as defaults',
        () async {
      final defaults = defaultUiProfile();
      final p2 = defaults.copyWith(screens: {
        'home': defaults.screen('home')!,
        'remember': defaults.screen('remember')!,
      });
      final text = exportDesignProfile(p2);
      final envelope = jsonDecode(text) as Map;
      // Simple profile stays format 1 (v1.6.1-importable).
      expect(envelope['format_version'], 1);
      final result = importDesignProfile(text,
          paletteIds: const {'neobrutalist'},
          fontFamilies: const {'NotoSansBengali'});
      expect(result.ok, isTrue, reason: '${result.issues}');
      final c = _controller();
      await c.ensureLoaded();
      final stored = c.addImportedProfile(result.profile!, activate: true);
      for (final screen in ['practice', 'exam', 'vocab', 'english', 'me']) {
        expect(_treeJson(c.screen(screen)!.root),
            _treeJson(defaults.screen(screen)!.root),
            reason: screen);
      }
      expect(stored.profileId, isNot(kUiDefaultProfileId));
    });

    test('conditional format_version round-trips per new screen', () {
      final ops = _ops();
      final edits = <String, UiProfile Function(UiProfile)>{
        'practice': (p) => ops
            .setNodeVisible(p, 'practice', 'practice.challenge', false)
            .profile!,
        'exam': (p) =>
            ops.setNodeVisible(p, 'exam', 'exam.notices', false).profile!,
        'vocab': (p) =>
            ops.setNodeVisible(p, 'vocab', 'vocab.garden', false).profile!,
        'english': (p) => ops
            .addNode(p, 'english',
                parentId: 'english.root', type: 'english.flashcard_entry')
            .profile!,
        'knowledge': (p) => ops.setNodeProps(p, 'knowledge',
            'knowledge.presentation', {'density': 'compact'}).profile!,
        'me': (p) => ops.setNodeVisible(p, 'me', 'me.stats', false).profile!,
      };
      for (final entry in edits.entries) {
        final customized = entry.value(defaultUiProfile());
        expect(requiredProfileFormatVersion(customized), 2, reason: entry.key);
        final text = exportDesignProfile(customized);
        expect((jsonDecode(text) as Map)['format_version'], 2,
            reason: entry.key);
        final result = importDesignProfile(text,
            paletteIds: const {'neobrutalist'},
            fontFamilies: const {'NotoSansBengali'});
        expect(result.ok, isTrue, reason: '${entry.key}: ${result.issues}');
        expect(_treeJson(result.profile!.screen(entry.key)!.root),
            _treeJson(customized.screen(entry.key)!.root),
            reason: entry.key);
      }
      // Untouched default (merge-added screens) stays format 1.
      expect(requiredProfileFormatVersion(defaultUiProfile()), 1);
    });

    test('import restores omitted locked cores with a report', () {
      final defaults = defaultUiProfile();
      UiProfile without(String screen, String nodeId) {
        final root = defaults.screen(screen)!.root;
        return defaults.copyWith(screens: {
          ...defaults.screens,
          screen: UiScreenLayout(
              screen,
              root.copyWith(children: [
                for (final c in root.children)
                  if (c.id != nodeId) c,
              ])),
        });
      }

      for (final (screen, nodeId) in [
        ('home', 'home.masthead'),
        ('exam', 'exam.track'),
        ('vocab', 'vocab.word_list'),
        ('english', 'english.date_list'),
        ('me', 'me.profile'),
        ('knowledge', 'knowledge.presentation'),
      ]) {
        final text = exportDesignProfile(without(screen, nodeId));
        final result = importDesignProfile(text,
            paletteIds: const {'neobrutalist'},
            fontFamilies: const {'NotoSansBengali'});
        expect(result.ok, isTrue, reason: screen);
        expect(result.profile!.screen(screen)!.root.findById(nodeId), isNotNull,
            reason: screen);
        expect(result.dropped.join(' '), contains('restored'), reason: screen);
      }
    });
  });

  group('real screens render default + customized', () {
    testWidgets('practice default: challenge, groups, see-more, navigation',
        (tester) async {
      final state = await _state();
      await _pump(
          tester, PracticeScreen(state: state, uiController: _controller()));
      expect(find.text('Daily challenge'), findsOneWidget);
      expect(find.text('Remember'), findsWidgets);
      expect(find.text('Flashcards'), findsWidgets);
      expect(tester.takeException(), isNull);
      // See-more inside the open remember group reveals English.
      final seeMore = find.textContaining('See more');
      expect(seeMore, findsWidgets);
      await tester.ensureVisible(seeMore.first);
      await tester.pump();
      await tester.tap(seeMore.first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Words by edition'), findsOneWidget);
      // Challenge button navigates to the quiz.
      await tester.ensureVisible(find.text('Start quiz').first);
      await tester.pump();
      await tester.tap(find.text('Start quiz').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(PracticeScreen), findsNothing);
    });

    // M6 regression: tapping a closed practice group must open it
    // (exclusive accordion). The scope once returned the identical
    // child widget from build, so its setState never rebuilt the
    // groups and closed groups could not be opened at all.
    testWidgets('practice closed group opens on tap (M6 regression)',
        (tester) async {
      final state = await _state();
      await _pump(
          tester, PracticeScreen(state: state, uiController: _controller()));
      expect(find.text('BCS and Bank challenge'), findsNothing);
      final header = find.text('Check yourself');
      await tester.ensureVisible(header);
      await tester.pump();
      await tester.tap(header);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('BCS and Bank challenge'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('practice customized: reorder/hide/add apply live',
        (tester) async {
      final state = await _state();
      final ops = _ops();
      var p = defaultUiProfile();
      p = ops
          .reorderNode(p, 'practice',
              parentId: 'practice.root', oldIndex: 3, newIndex: 1)
          .profile!;
      p = ops
          .setNodeVisible(p, 'practice', 'practice.forecast', false)
          .profile!;
      p = ops
          .addNode(p, 'practice',
              parentId: 'practice.root', type: 'search.entry', index: 0)
          .profile!;
      final c = await _activeWith(p);
      await _pump(tester, PracticeScreen(state: state, uiController: c));
      expect(find.text('Search'), findsOneWidget);
      final connectY = tester.getTopLeft(find.text('Connect the dots')).dy;
      final rememberY = tester.getTopLeft(find.text('Remember').first).dy;
      expect(connectY, lessThan(rememberY));
      expect(tester.takeException(), isNull);
      // Search entry navigates.
      await tester.tap(find.text('Search'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(PracticeScreen), findsNothing);
    });

    testWidgets('exam default + customized hide/reorder; track stays',
        (tester) async {
      final state = await _state();
      Widget exam(UiProfileController c) => ExamDeskScreen(
            state: state,
            tables: const [],
            notices: const [],
            pastPapers: const [],
            uiController: c,
          );
      await _pump(tester, exam(_controller()));
      expect(find.text('Your track'), findsOneWidget);
      expect(find.text('BCS path: Preliminary, Written, Viva'), findsOneWidget);
      expect(find.text('Official notices'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final ops = _ops();
      var p = defaultUiProfile();
      p = ops.setNodeVisible(p, 'exam', 'exam.notices', false).profile!;
      p = ops
          .reorderNode(p, 'exam',
              parentId: 'exam.root', oldIndex: 9, newIndex: 1)
          .profile!;
      final c = await _activeWith(p);
      await _pump(tester, exam(c));
      expect(find.text('Official notices'), findsNothing);
      expect(find.text('Your track'), findsOneWidget);
      final echoY = tester.getTopLeft(find.text('Exam echo')).dy;
      final pathwayY = tester
          .getTopLeft(find.text('BCS path: Preliminary, Written, Viva'))
          .dy;
      expect(echoY, lessThan(pathwayY));
      expect(tester.takeException(), isNull);
    });

    testWidgets('vocab default + customized; tabs still work', (tester) async {
      final state = await _state();
      await _pump(tester,
          VocabularyLabScreen(state: state, uiController: _controller()));
      expect(find.text('Word of the day'), findsOneWidget);
      expect(find.text('Word Garden'), findsOneWidget);
      expect(find.text('BCS'), findsWidgets);
      expect(tester.takeException(), isNull);

      final ops = _ops();
      var p = defaultUiProfile();
      p = ops.setNodeVisible(p, 'vocab', 'vocab.garden', false).profile!;
      p = ops
          .reorderNode(p, 'vocab',
              parentId: 'vocab.root', oldIndex: 4, newIndex: 0)
          .profile!;
      final c = await _activeWith(p);
      await _pump(tester, VocabularyLabScreen(state: state, uiController: c));
      expect(find.text('Word Garden'), findsNothing);
      expect(find.text('Word of the day'), findsOneWidget);
      // Tab core still switches.
      await tester.tap(find.text('Bank').first);
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('english default dates + added flashcards entry',
        (tester) async {
      final state = await _state();
      await _pump(
          tester, EnglishScreen(state: state, uiController: _controller()));
      expect(find.byIcon(Icons.chevron_right), findsWidgets);
      expect(tester.takeException(), isNull);

      final ops = _ops();
      final p = ops
          .addNode(defaultUiProfile(), 'english',
              parentId: 'english.root',
              type: 'english.flashcard_entry',
              index: 0)
          .profile!;
      final c = await _activeWith(p);
      await _pump(tester, EnglishScreen(state: state, uiController: c));
      expect(find.text(state.t('flashcards')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('me default + all hideable hidden: profile entry remains',
        (tester) async {
      final state = await _state();
      await _pump(
          tester, ProgressHub(state: state, uiController: _controller()));
      expect(find.text('Passport Stamp Book'), findsOneWidget);
      expect(find.text(state.t('profile')), findsWidgets);
      expect(tester.takeException(), isNull);

      final ops = _ops();
      var p = defaultUiProfile();
      for (final node in [
        'me.stats',
        'me.readiness',
        'me.stamp_book',
        'me.hardest',
        'me.saved',
      ]) {
        p = ops.setNodeVisible(p, 'me', node, false).profile!;
      }
      final c = await _activeWith(p);
      await _pump(tester, ProgressHub(state: state, uiController: c));
      expect(find.text('Passport Stamp Book'), findsNothing);
      // Cannot lock self out: settings entry still there.
      expect(find.text(state.t('profile')), findsWidgets);
      expect(tester.takeException(), isNull);

      // And inside Settings, Design Profiles + Visual Builder
      // rows are fixed infrastructure.
      await _pump(tester, ProfileScreen(state: state));
      await tester.scrollUntilVisible(find.text('Visual Builder'), 300,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('Visual Builder'), findsOneWidget);
      expect(find.text('Design profiles'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('knowledge presentation props drive first view + density',
        (tester) async {
      final state = await _state();
      final edition = editions.first;
      final story = edition.stories.first;
      await _pump(
          tester,
          KnowledgeMapScreen(
              edition: edition,
              story: story,
              state: state,
              uiController: _controller()));
      expect(find.text('সূচি'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final ops = _ops();
      final p = ops.setNodeProps(
          defaultUiProfile(),
          'knowledge',
          'knowledge.presentation',
          {'defaultView': 'canvas', 'density': 'compact'}).profile!;
      final c = await _activeWith(p);
      await _pump(
          tester,
          KnowledgeMapScreen(
              edition: edition, story: story, state: state, uiController: c));
      // Canvas first: legend (canvas-only) is present.
      expect(find.text('কারণ'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('home default renders; hero/story-list props read',
        (tester) async {
      final state = await _state();
      await _pump(
          tester, HomeScreen(state: state, uiController: _controller()));
      expect(find.text("Today's mission"), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Hero count prop: carousel indicator shows the limit.
      final ops = _ops();
      final p = ops.setNodeProps(
          defaultUiProfile(), 'home', 'home.hero', {'count': 2}).profile!;
      final c = await _activeWith(p);
      await _pump(tester, HomeScreen(state: state, uiController: c));
      expect(find.textContaining('/ 2'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('story list per-instance state + count/offset props',
        (tester) async {
      final state = await _state();
      final edition = editions.first;
      final stories = edition.stories.skip(1).toList();
      Widget list(String id, int count, int offset) => HomeStoryListSection(
            key: ValueKey(id),
            state: state,
            edition: edition,
            stories: stories,
            count: count,
            offset: offset,
            onOpenStory: (_) {},
            onToggleMore: () {},
          );
      await _pump(
          tester,
          SingleChildScrollView(
              child: Column(children: [list('a', 2, 1), list('b', 2, 0)])));
      // Offset list starts at stories[1]; both show See more.
      expect(find.textContaining('See more'), findsNWidgets(2));
      await tester.ensureVisible(find.textContaining('See more').first);
      await tester.pump();
      await tester.tap(find.textContaining('See more').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      // First expanded (See fewer), second untouched (See more).
      expect(find.text('See fewer'), findsOneWidget);
      expect(find.textContaining('See more'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('builder integration + safety', () {
    testWidgets('builder opens every new screen with preview + structure',
        (tester) async {
      final state = await _state();
      for (final screen in [
        'practice',
        'exam',
        'vocab',
        'english',
        'knowledge',
        'me',
      ]) {
        final c = _controller();
        await _pump(
            tester,
            VisualBuilderScreen(
                state: state, controller: c, initialScreen: screen));
        expect(find.byKey(const ValueKey('builder-preview')), findsOneWidget,
            reason: screen);
        expect(find.byKey(const ValueKey('builder-structure')), findsOneWidget,
            reason: screen);
        expect(tester.takeException(), isNull, reason: screen);
      }
    });

    testWidgets('remember customize chip deep-links via callback',
        (tester) async {
      var tapped = false;
      await _pump(
          tester,
          RememberSection(
            tiles: sampleRememberTiles(bn: false),
            lang: 'en',
            onCustomize: () => tapped = true,
          ));
      await tester.tap(find.text('Customize'));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets('learning data untouched by profile switch + builder apply',
        (tester) async {
      final state = await _state();
      final before = (
        quizzes: state.totalQuizzes,
        streak: state.quizStreakDays,
        bookmarks: state.bookmarkedStories.length,
        read: state.readStories.length,
      );
      final ops = _ops();
      var p = defaultUiProfile();
      p = ops
          .setNodeVisible(p, 'practice', 'practice.forecast', false)
          .profile!;
      final c = await _activeWith(p);
      c.activateProfile(kUiDefaultProfileId);
      await _pump(tester, PracticeScreen(state: state, uiController: c));
      expect(state.totalQuizzes, before.quizzes);
      expect(state.quizStreakDays, before.streak);
      expect(state.bookmarkedStories.length, before.bookmarks);
      expect(state.readStories.length, before.read);
    });
  });
}
