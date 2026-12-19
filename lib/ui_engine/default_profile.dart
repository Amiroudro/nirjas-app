/// The default UI profile: today's shipped interface, expressed
/// as layout configuration.
///
/// Zero-regression rule: with this profile active, every screen
/// must look and behave exactly as it did before the engine
/// existed. Section order below mirrors the pre-engine home build
/// order one-for-one (masthead → notices → ticker → hero →
/// mission → story list → explore), and nodes carry no style
/// overrides, so existing widgets render untouched.
///
/// Note: the remote ui-config `home_sections` list (masthead,
/// search, hero, study_cards, vocab_of_day, quiz_of_day,
/// featured_topics, section_index, story_list) predates the
/// current home design — search/vocab/quiz/topics moved to other
/// tabs in Phase 3 and are not rendered on home. The default
/// profile therefore describes the *actual* home sections. The
/// remote config system itself is untouched.
library;

import 'ui_node.dart';

/// Editor metadata for one home section.
class HomeSectionMeta {
  final String nodeId;
  final String labelEn;
  final String labelBn;

  /// The masthead carries the edition switcher; hiding it would
  /// strand essential navigation, so it can be reordered but not
  /// hidden (Phase 6: protect essential navigation). Reset in
  /// Profile always recovers the full default regardless.
  final bool hideable;

  const HomeSectionMeta(this.nodeId, this.labelEn, this.labelBn,
      {this.hideable = true});
}

const List<HomeSectionMeta> homeSectionMeta = [
  HomeSectionMeta('home.masthead', 'Header', 'শিরোনাম', hideable: false),
  HomeSectionMeta('home.notices', 'Notices', 'নোটিশ'),
  HomeSectionMeta('home.ticker', 'Ticker', 'টিকার'),
  HomeSectionMeta('home.hero', 'Top stories', 'প্রধান খবর'),
  HomeSectionMeta('home.mission', "Today's mission", 'আজকের মিশন'),
  HomeSectionMeta('home.story_list', 'Story list', 'খবরের তালিকা'),
  HomeSectionMeta('home.explore', 'Explore', 'অন্বেষণ'),
];

UiNode _section(
  String id, {
  UiDataBinding? dataBinding,
  Map<String, UiActionBinding> actions = const {},
}) =>
    UiNode(
      id: id,
      type: id,
      dataBinding: dataBinding,
      actions: actions,
    );

UiNode _practiceItem(String target) => UiNode(
      id: 'practice.item.$target',
      type: 'practice.item',
      props: {'target': target},
      dataBinding: const UiDataBinding('practice.itemStatus'),
      actions: const {'tap': UiActionBinding('practice.open')},
    );

UiNode _practiceGroup(
  String id, {
  required String title,
  required String titleBn,
  required String tag,
  required String tagBn,
  required String fill,
  bool initiallyOpen = false,
  required List<UiNode> children,
}) =>
    UiNode(
      id: id,
      type: 'practice.group',
      props: {
        'title': title,
        'title_bn': titleBn,
        'tag': tag,
        'tag_bn': tagBn,
        'fill': fill,
        'initiallyOpen': initiallyOpen,
      },
      children: children,
    );

/// Remember visualization kinds (P1). One template node per kind
/// lives in the profile's `remember` screen: its style is the
/// per-kind style override and its type is the presentation
/// replacement target. Scoped to the Remember section only —
/// these settings never leak into home or other screens.
/// Keep in sync with RememberVisualKind in
/// widgets/remember_mosaic.dart.
const List<String> rememberKindNames = [
  'donutPercent',
  'growthPercent',
  'changePercent',
  'comparisonBars',
  'posterFigure',
  'peopleDots',
  'dateBadge',
  'statement',
  'progressBar',
  'editorialQuote',
];

String rememberKindNodeId(String kind) => 'remember.kind.$kind';

/// The default profile. Home is the first engine-rendered screen;
/// additional screens add their own entries here as they migrate
/// (P4) without any engine change.
UiProfile defaultUiProfile() {
  return UiProfile(
    profileId: 'default',
    name: 'Default',
    screens: {
      'home': UiScreenLayout(
        'home',
        UiNode(
          id: 'home.root',
          type: 'layout.column',
          children: [
            _section(
              'home.masthead',
              dataBinding: const UiDataBinding('edition.selected'),
              actions: const {
                'tap': UiActionBinding('edition.switcher.open'),
              },
            ),
            _section(
              'home.notices',
              dataBinding: const UiDataBinding('notices.active'),
            ),
            _section(
              'home.ticker',
              dataBinding: const UiDataBinding('edition.today.summary'),
            ),
            _section(
              'home.hero',
              dataBinding: const UiDataBinding('edition.today.stories'),
              actions: const {
                'openStory': UiActionBinding('story.open', {
                  'depth': 'quick',
                  'readingTier': '30s',
                }),
              },
            ),
            _section(
              'home.mission',
              dataBinding: const UiDataBinding('progress.mission'),
              actions: const {
                'openStep': UiActionBinding('mission.step.open'),
              },
            ),
            _section(
              'home.story_list',
              dataBinding: const UiDataBinding('edition.today.stories'),
              actions: const {
                'openStory': UiActionBinding('story.open', {
                  'depth': 'deep',
                }),
                'toggleMore': UiActionBinding('home.storyList.toggleMore'),
              },
            ),
            _section(
              'home.explore',
              actions: const {
                'tap': UiActionBinding('explore.open'),
              },
            ),
          ],
        ),
      ),
      // Remember section settings (P1): root style = section
      // style; one child per visualization kind carrying that
      // kind's style overrides + presentation replacement.
      // Default: no styles, each kind renders as itself.
      'remember': UiScreenLayout(
        'remember',
        UiNode(
          id: 'remember.root',
          type: 'remember.presentation.mosaic',
          children: [
            for (final kind in rememberKindNames)
              UiNode(
                id: rememberKindNodeId(kind),
                type: 'remember.tile.$kind',
                props: {'kind': kind},
              ),
          ],
        ),
      ),
      // Practice (P3 M4, FULL): daily challenge, then the three
      // accordion groups in shipped order. Item order inside each
      // group mirrors the pre-engine catalogue exactly; conditional
      // items (written/timeline/concept) render empty when no
      // edition/story is available, as before.
      'practice': UiScreenLayout(
        'practice',
        UiNode(
          id: 'practice.root',
          type: 'layout.column',
          props: const {'spacing': 16},
          children: [
            const UiNode(
              id: 'practice.challenge',
              type: 'practice.challenge',
              actions: {'tap': UiActionBinding('practice.open')},
            ),
            _practiceGroup(
              'practice.group.remember',
              title: 'Remember',
              titleBn: 'মনে রাখুন',
              tag: 'Recall',
              tagBn: 'মনে',
              fill: 'sage',
              initiallyOpen: true,
              children: [
                const UiNode(
                  id: 'practice.forecast',
                  type: 'practice.forecast',
                  props: {'framed': false},
                  actions: {'tap': UiActionBinding('practice.open')},
                ),
                _practiceItem('flashcards'),
                _practiceItem('word_garden'),
                _practiceItem('memory_palace'),
                _practiceItem('revision'),
                _practiceItem('todays_review'),
                _practiceItem('english'),
              ],
            ),
            _practiceGroup(
              'practice.group.check',
              title: 'Check yourself',
              titleBn: 'যাচাই করুন',
              tag: 'Check',
              tagBn: 'যাচাই',
              fill: 'sky',
              children: [
                _practiceItem('quiz'),
                _practiceItem('true_false'),
                _practiceItem('look_alike_pairs'),
                _practiceItem('practice_quiz'),
                _practiceItem('bcs_bank_challenge'),
                _practiceItem('case_challenge'),
                _practiceItem('recall_context'),
                _practiceItem('written_practice'),
                _practiceItem('mistake_bank'),
                _practiceItem('hardest'),
              ],
            ),
            _practiceGroup(
              'practice.group.connect',
              title: 'Connect the dots',
              titleBn: 'সংযোগ বুঝুন',
              tag: 'Link',
              tagBn: 'সংযোগ',
              fill: 'sand',
              children: [
                _practiceItem('timeline'),
                _practiceItem('concept_chain'),
                _practiceItem('twin_compare'),
              ],
            ),
          ],
        ),
      ),
      // Exam Desk (P3 M4, FULL section composition): shipped
      // order. Weights renders empty on the bank track and bank
      // profiles follow pathway there, exactly as before; the
      // track selector is locked.
      'exam': UiScreenLayout(
        'exam',
        UiNode(
          id: 'exam.root',
          type: 'layout.column',
          props: const {'spacing': 24},
          children: [
            _section('exam.track'),
            _section('exam.about'),
            _section('exam.pathway'),
            _section('exam.weights'),
            _section('exam.bank'),
            _section('exam.notices'),
            _section('exam.papers'),
            _section('exam.map'),
            _section('exam.living'),
            _section('exam.echo'),
          ],
        ),
      ),
      // Vocabulary (P3 M4, LIMITED): top sections in shipped
      // order; tab chips stay fixed above the scroll and the
      // word-list core is a locked singleton.
      'vocab': UiScreenLayout(
        'vocab',
        UiNode(
          id: 'vocab.root',
          type: 'layout.column',
          props: const {'spacing': 8},
          children: [
            const UiNode(
              id: 'vocab.word_of_day',
              type: 'vocab.word_of_day',
              dataBinding: UiDataBinding('vocab.today'),
              actions: {'tap': UiActionBinding('word.open')},
            ),
            const UiNode(
              id: 'vocab.flashcard_entry',
              type: 'vocab.flashcard_entry',
              actions: {'tap': UiActionBinding('flashcards.open')},
            ),
            const UiNode(
              id: 'vocab.drills_entry',
              type: 'vocab.drills_entry',
              actions: {'tap': UiActionBinding('practice.open')},
            ),
            _section('vocab.garden'),
            _section('vocab.word_list'),
          ],
        ),
      ),
      // English (P3 M4, LIMITED): the hub is the edition date
      // list core (locked); flashcards entry is addable above or
      // below it. EditionWords tabs are fixed, not components.
      'english': UiScreenLayout(
        'english',
        UiNode(
          id: 'english.root',
          type: 'layout.column',
          props: const {'spacing': 12},
          children: [
            _section('english.date_list'),
          ],
        ),
      ),
      // Knowledge (P3 M4, LIMITED): presentation props only.
      'knowledge': const UiScreenLayout(
        'knowledge',
        UiNode(
          id: 'knowledge.root',
          type: 'layout.column',
          props: {'spacing': 16},
          children: [
            UiNode(
              id: 'knowledge.presentation',
              type: 'knowledge.presentation',
              props: {
                'defaultView': 'index',
                'density': 'comfortable',
              },
            ),
          ],
        ),
      ),
      // Me hub (P3 M4, LIMITED): shipped section order; the
      // profile/settings entry is locked so Design Profiles and
      // the Visual Builder always stay reachable. Settings rows
      // themselves are never components.
      'me': UiScreenLayout(
        'me',
        UiNode(
          id: 'me.root',
          type: 'layout.column',
          props: const {'spacing': 12},
          children: [
            _section('me.stats'),
            _section('me.readiness'),
            _section('me.stamp_book'),
            _section('me.hardest'),
            _section('me.saved'),
            _section('me.profile'),
          ],
        ),
      ),
    },
  );
}

/// Semantic presentation-replacement rules (P1 guard, mirrored
/// for import validation): kind → presentations that kind may be
/// replaced with. A growth/decline rate can never become a share
/// donut; a comparison keeps its bars or falls back to the
/// figure poster. MUST stay in sync with
/// `supportedPresentationsFor` in widgets/remember_mosaic.dart —
/// a test asserts the two tables agree.
const Map<String, List<String>> rememberReplacementAllowed = {
  'donutPercent': ['donutPercent', 'progressBar', 'posterFigure'],
  'growthPercent': ['growthPercent', 'progressBar', 'posterFigure'],
  'changePercent': ['changePercent', 'progressBar', 'posterFigure'],
  'comparisonBars': ['comparisonBars', 'posterFigure'],
  'peopleDots': ['peopleDots', 'posterFigure'],
  'dateBadge': ['dateBadge', 'posterFigure', 'editorialQuote'],
  'posterFigure': ['posterFigure', 'editorialQuote'],
  'statement': ['statement', 'editorialQuote'],
  'progressBar': ['progressBar', 'posterFigure'],
  'editorialQuote': ['editorialQuote', 'statement'],
};

/// Component types a profile document may reference (import
/// allowlist). Screens register builders for these in code; a
/// profile can only compose them, never invent behaviour.
/// Derived from the component spec registry
/// (ui_component_spec.dart) and sync-tested against it; the
/// `ui.*` renderer primitives joined in P3 M2 (real builders,
/// clamped props).
const Set<String> kUiKnownComponentTypes = {
  'ui.text',
  'ui.heading',
  'ui.divider',
  'ui.spacer',
  'layout.column',
  'layout.row',
  'layout.stack',
  'layout.grid',
  'layout.list',
  'layout.accordion',
  'layout.tabs',
  'home.masthead',
  'home.notices',
  'home.ticker',
  'home.hero',
  'home.mission',
  'home.story_list',
  'home.explore',
  'remember.presentation.mosaic',
  'remember.presentation.classic',
  'remember.tile.donutPercent',
  'remember.tile.growthPercent',
  'remember.tile.changePercent',
  'remember.tile.comparisonBars',
  'remember.tile.posterFigure',
  'remember.tile.peopleDots',
  'remember.tile.dateBadge',
  'remember.tile.statement',
  'remember.tile.progressBar',
  'remember.tile.editorialQuote',
  'practice.group',
  'practice.challenge',
  'practice.forecast',
  'practice.item',
  'search.entry',
  'ui.action_row',
  'exam.track',
  'exam.about',
  'exam.pathway',
  'exam.bank',
  'exam.weights',
  'exam.notices',
  'exam.papers',
  'exam.map',
  'exam.living',
  'exam.echo',
  'vocab.word_of_day',
  'vocab.garden',
  'vocab.flashcard_entry',
  'vocab.drills_entry',
  'vocab.word_list',
  'english.date_list',
  'english.flashcard_entry',
  'knowledge.presentation',
  'me.stats',
  'me.readiness',
  'me.stamp_book',
  'me.hardest',
  'me.saved',
  'me.profile',
};

/// Action ids a profile may bind (import allowlist).
const Set<String> kUiKnownActionIds = {
  'edition.switcher.open',
  'story.open',
  'mission.step.open',
  'home.storyList.toggleMore',
  'explore.open',
  'remember.fact.toggleReveal',
  'practice.open',
  'search.open',
  'flashcards.open',
  'word.open',
};

/// Data-binding sources a profile may reference (allowlist).
const Set<String> kUiKnownDataSources = {
  'edition.selected',
  'edition.today.summary',
  'edition.today.stories',
  'notices.active',
  'progress.mission',
  'remember.facts',
  'remember.fact',
  'practice.itemStatus',
  'vocab.today',
};

/// Screens a profile may carry today (P4 registers more).
const Set<String> kUiKnownScreens = {
  'home',
  'practice',
  'exam',
  'vocab',
  'english',
  'remember',
  'knowledge',
  'me',
};
