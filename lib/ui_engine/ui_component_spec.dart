/// Component spec registry (P3 M2): metadata beside the builder
/// registry.
///
/// The builder registry ([ComponentRegistry]) knows *how* to build
/// a type; this registry knows *what a type is*: category, labels
/// and descriptions (EN/BN), where it may nest, whether it may be
/// duplicated / hidden / removed, whether it is locked or a
/// singleton, which props it accepts (typed, ranged, allowlisted),
/// and which data bindings / action events are compatible.
///
/// Locked / hideable / removable / duplicable are **host metadata
/// in code, never stored in a profile**. An imported document
/// therefore cannot unlock the masthead, the exam track selector,
/// settings or navigation, and cannot lock the reader out either:
/// `meta.locked`-style keys are stripped on import and ignored
/// everywhere else.
///
/// Specs exist for every implemented type plus the planned
/// Practice/Exam (and LIMITED-tier) types. Planned types carry
/// `implemented: false, placeable: false` and are excluded from
/// every derived allowlist, so nothing unimplemented is ever
/// exposed as customizable or accepted from an import. M4 flips
/// the flags when it registers the real builders.
library;

import 'default_profile.dart';
import 'ui_node.dart';

/// Builder nesting depth cap. The parser hard cap stays
/// [kUiMaxDepth] (12); trees the *builder* produces stay ≤6.
const int kUiBuilderMaxDepth = 6;

/// Builder node cap per screen (parser cap stays 500/profile).
const int kUiBuilderMaxNodesPerScreen = 120;

/// Highest profile format version this build reads. Format 2 is
/// written only when a profile actually uses P3-only content
/// (see [requiredProfileFormatVersion]); simple profiles stay
/// format 1 and remain importable by v1.6.1.
const int kUiMaxSupportedFormatVersion = 2;

enum UiComponentCategory {
  editorial,
  navigation,
  learning,
  progress,
  knowledge,
  content,
  utility,
  container,
}

enum UiPropKind { string, integer, decimal, boolean, enumeration }

/// One supported prop: type, range/allowlist, default, labels.
/// Import sanitization and the M3 properties editor both read
/// this; unknown keys drop, out-of-range numbers clamp.
class UiPropSpec {
  final String key;
  final UiPropKind kind;
  final String labelEn;
  final String labelBn;
  final num? min;
  final num? max;
  final int? maxLength;
  final List<String> allowedValues;
  final Object? defaultValue;

  const UiPropSpec(
    this.key,
    this.kind, {
    required this.labelEn,
    required this.labelBn,
    this.min,
    this.max,
    this.maxLength,
    this.allowedValues = const [],
    this.defaultValue,
  });

  /// Sanitizes one raw value. Returns `(value, problem)` where a
  /// non-null problem describes a drop/clamp for reporting.
  (Object?, String?) sanitize(Object? raw) {
    switch (kind) {
      case UiPropKind.string:
        if (raw is! String) return (null, 'prop "$key" is not text');
        final cap = maxLength ?? kUiMaxStringLength;
        if (raw.length > cap) {
          return (raw.substring(0, cap), 'prop "$key" shortened');
        }
        return (raw, null);
      case UiPropKind.integer:
        if (raw is! num || !raw.isFinite) {
          return (null, 'prop "$key" is not a number');
        }
        var v = raw.toInt();
        if (min != null && v < min!) v = min!.toInt();
        if (max != null && v > max!) v = max!.toInt();
        return (v, v == raw ? null : 'prop "$key" adjusted to $v');
      case UiPropKind.decimal:
        if (raw is! num || !raw.isFinite) {
          return (null, 'prop "$key" is not a number');
        }
        var v = raw.toDouble();
        if (min != null && v < min!) v = min!.toDouble();
        if (max != null && v > max!) v = max!.toDouble();
        return (v, v == raw ? null : 'prop "$key" adjusted to $v');
      case UiPropKind.boolean:
        if (raw is! bool) return (null, 'prop "$key" is not true/false');
        return (raw, null);
      case UiPropKind.enumeration:
        if (raw is! String || !allowedValues.contains(raw)) {
          return (null, 'prop "$key" value not allowed');
        }
        return (raw, null);
    }
  }
}

/// Metadata for one component type. See library doc.
class UiComponentSpec {
  final String type;
  final UiComponentCategory category;
  final String labelEn;
  final String labelBn;
  final String descriptionEn;
  final String descriptionBn;

  /// A real builder exists (screen-registered or renderer
  /// built-in). Only implemented types enter derived allowlists.
  final bool implemented;

  /// The builder palette may offer it for adding. Implemented
  /// but not placeable: locked infrastructure, Remember tiles /
  /// presentations (presentation choice, not placement), and the
  /// restricted stack/tabs containers.
  final bool placeable;

  final bool isContainer;

  /// Parent types this type may nest directly inside.
  final Set<String> allowedParents;

  /// Screens this type may appear on (empty = any builder screen
  /// except Remember, whose tree is presentation-only).
  final Set<String> screens;

  /// At most one instance per screen.
  final bool singleton;

  final bool duplicable;
  final bool hideable;
  final bool removable;

  /// Protected infrastructure: never hide/remove/duplicate.
  /// Host metadata only — never read from a profile document.
  final bool locked;

  final List<UiPropSpec> propsSchema;

  /// Compatible data-binding sources (empty = none).
  final Set<String> dataSources;

  /// event name → action ids that event may bind.
  final Map<String, Set<String>> actionEvents;

  /// Bindings a freshly added node starts with.
  final String? defaultDataSource;
  final Map<String, String> defaultActions;

  /// Builder consumes StyleSpec itself (renderer skips wrapper).
  final bool consumesStyle;

  const UiComponentSpec({
    required this.type,
    required this.category,
    required this.labelEn,
    required this.labelBn,
    required this.descriptionEn,
    required this.descriptionBn,
    this.implemented = true,
    this.placeable = true,
    this.isContainer = false,
    this.allowedParents = const {},
    this.screens = const {},
    this.singleton = false,
    this.duplicable = true,
    this.hideable = true,
    this.removable = true,
    this.locked = false,
    this.propsSchema = const [],
    this.dataSources = const {},
    this.actionEvents = const {},
    this.defaultDataSource,
    this.defaultActions = const {},
    this.consumesStyle = false,
  });

  UiPropSpec? propSpec(String key) {
    for (final p in propsSchema) {
      if (p.key == key) return p;
    }
    return null;
  }

  Map<String, Object?> get defaultProps => {
        for (final p in propsSchema)
          if (p.defaultValue != null) p.key: p.defaultValue,
      };

  bool get isPlanned => !implemented;
}

/// Coverage tier of a screen in the builder (M1 audit, approved).
enum UiScreenTier { full, limited }

/// Screen metadata for the builder selector (M3) and validation.
class UiScreenSpec {
  final String id;
  final UiScreenTier tier;
  final String labelEn;
  final String labelBn;

  /// Why this tier — shown in the selector, never hidden.
  final String reasonEn;
  final String reasonBn;

  /// Required root node type(s).
  final Set<String> rootTypes;

  /// Engine-rendered today (false = planned for M4).
  final bool implemented;

  const UiScreenSpec({
    required this.id,
    required this.tier,
    required this.labelEn,
    required this.labelBn,
    required this.reasonEn,
    required this.reasonBn,
    required this.rootTypes,
    this.implemented = true,
  });
}

const List<UiScreenSpec> nirjasScreenSpecs = [
  UiScreenSpec(
    id: 'home',
    tier: UiScreenTier.full,
    labelEn: 'Home',
    labelBn: 'হোম',
    reasonEn: 'Full structure editing.',
    reasonBn: 'পুরো কাঠামো বদলানো যাবে।',
    rootTypes: {'layout.column'},
  ),
  UiScreenSpec(
    id: 'practice',
    tier: UiScreenTier.full,
    labelEn: 'Practice',
    labelBn: 'অনুশীলন',
    reasonEn: 'Full structure editing.',
    reasonBn: 'পুরো কাঠামো বদলানো যাবে।',
    rootTypes: {'layout.column'},
  ),
  UiScreenSpec(
    id: 'exam',
    tier: UiScreenTier.full,
    labelEn: 'Exam Desk',
    labelBn: 'পরীক্ষা ডেস্ক',
    reasonEn: 'Section composition editing; track selector stays locked.',
    reasonBn: 'অংশগুলোর সাজ বদলানো যাবে; ট্র্যাক বাছাই বন্ধ থাকবে।',
    rootTypes: {'layout.column'},
  ),
  UiScreenSpec(
    id: 'vocab',
    tier: UiScreenTier.limited,
    labelEn: 'Vocabulary',
    labelBn: 'শব্দভান্ডার',
    reasonEn: 'Top sections reorder/hide/style; the word list core is fixed.',
    reasonBn: 'উপরের অংশ সাজানো/লুকানো যাবে; শব্দের তালিকা ঠিক থাকবে।',
    rootTypes: {'layout.column'},
  ),
  UiScreenSpec(
    id: 'english',
    tier: UiScreenTier.limited,
    labelEn: 'English',
    labelBn: 'ইংরেজি',
    reasonEn: 'Hub sections reorder/hide/style; word tabs are fixed.',
    reasonBn: 'হাবের অংশ সাজানো/লুকানো যাবে; শব্দের ট্যাব ঠিক থাকবে।',
    rootTypes: {'layout.column'},
  ),
  UiScreenSpec(
    id: 'remember',
    tier: UiScreenTier.limited,
    labelEn: 'Remember',
    labelBn: 'মনে রাখুন',
    reasonEn: 'Presentation and per-kind style only; fact order is data.',
    reasonBn: 'শুধু উপস্থাপনা ও ধরন অনুযায়ী স্টাইল; তথ্যের ক্রম ঠিক থাকবে।',
    rootTypes: {
      'remember.presentation.mosaic',
      'remember.presentation.classic'
    },
  ),
  UiScreenSpec(
    id: 'knowledge',
    tier: UiScreenTier.limited,
    labelEn: 'Knowledge',
    labelBn: 'জ্ঞানভান্ডার',
    reasonEn: 'Presentation choice only; the map is computed from data.',
    reasonBn: 'শুধু উপস্থাপনার ধরন; মানচিত্র তথ্য থেকে তৈরি হয়।',
    rootTypes: {'layout.column'},
  ),
  UiScreenSpec(
    id: 'me',
    tier: UiScreenTier.limited,
    labelEn: 'Me',
    labelBn: 'আমি',
    reasonEn: 'Hub sections reorder/hide/style; settings stay fixed.',
    reasonBn: 'হাবের অংশ সাজানো/লুকানো যাবে; সেটিংস ঠিক থাকবে।',
    rootTypes: {'layout.column'},
  ),
];

UiScreenSpec? screenSpecFor(String id) {
  for (final s in nirjasScreenSpecs) {
    if (s.id == id) return s;
  }
  return null;
}

// Parent groups (nesting matrix, M1 §6.2).
const Set<String> _columnLike = {
  'layout.column',
  'layout.list',
  'layout.accordion',
};
const Set<String> _columnAndTabs = {
  ..._columnLike,
  'layout.tabs',
  'layout.stack'
};
const Set<String> _rowLike = {'layout.row'};
const Set<String> _smallBlockParents = {
  ..._columnAndTabs,
  ..._rowLike,
  'layout.grid'
};

const UiPropSpec _spacingProp = UiPropSpec('spacing', UiPropKind.decimal,
    labelEn: 'Spacing', labelBn: 'ফাঁক', min: 0, max: 96);
const UiPropSpec _crossAxisProp = UiPropSpec(
    'crossAxisAlignment', UiPropKind.enumeration,
    labelEn: 'Alignment',
    labelBn: 'সারিবদ্ধতা',
    allowedValues: ['start', 'center', 'end', 'stretch']);
const UiPropSpec _flexProp = UiPropSpec('flex', UiPropKind.integer,
    labelEn: 'Width share', labelBn: 'প্রস্থের ভাগ', min: 1, max: 12);
const UiPropSpec _textProp = UiPropSpec('text', UiPropKind.string,
    labelEn: 'Text', labelBn: 'লেখা', maxLength: 512, defaultValue: '');
const UiPropSpec _titleProp = UiPropSpec('title', UiPropKind.string,
    labelEn: 'Title', labelBn: 'শিরোনাম', maxLength: 120, defaultValue: '');

/// Practice destinations a `practice.item` may target (M4 wires
/// the builders; ids mirror today's Practice catalogue).
const List<String> kPracticeTargets = [
  'flashcards',
  'word_garden',
  'memory_palace',
  'revision',
  'todays_review',
  'english',
  'quiz',
  'true_false',
  'look_alike_pairs',
  'practice_quiz',
  'bcs_bank_challenge',
  'case_challenge',
  'recall_context',
  'written_practice',
  'mistake_bank',
  'hardest',
  'timeline',
  'concept_chain',
  'twin_compare',
];

/// Every component spec: 26 previously allowlisted types, the 4
/// renderer primitives (allowlisted from M2 — real builders with
/// clamped props), and planned M4 types (not implemented, never
/// placeable, excluded from allowlists).
final List<UiComponentSpec> nirjasComponentSpecs = [
  // --- Containers (renderer built-in) ---
  const UiComponentSpec(
    type: 'layout.column',
    category: UiComponentCategory.container,
    labelEn: 'Column',
    labelBn: 'কলাম',
    descriptionEn: 'Stacks components vertically.',
    descriptionBn: 'উপাদানগুলো উপর-নিচে সাজায়।',
    isContainer: true,
    allowedParents: _columnAndTabs,
    propsSchema: [_spacingProp, _crossAxisProp],
  ),
  const UiComponentSpec(
    type: 'layout.list',
    category: UiComponentCategory.container,
    labelEn: 'List',
    labelBn: 'তালিকা',
    descriptionEn: 'Full-width vertical list of components.',
    descriptionBn: 'পুরো প্রস্থের উপর-নিচের তালিকা।',
    isContainer: true,
    allowedParents: _columnAndTabs,
    propsSchema: [_spacingProp],
  ),
  const UiComponentSpec(
    type: 'layout.row',
    category: UiComponentCategory.container,
    labelEn: 'Row',
    labelBn: 'সারি',
    descriptionEn: 'Small blocks side by side.',
    descriptionBn: 'ছোট উপাদান পাশাপাশি সাজায়।',
    isContainer: true,
    allowedParents: _columnAndTabs,
    propsSchema: [_crossAxisProp],
  ),
  const UiComponentSpec(
    type: 'layout.grid',
    category: UiComponentCategory.container,
    labelEn: 'Grid',
    labelBn: 'গ্রিড',
    descriptionEn: 'Practice items and action rows in columns.',
    descriptionBn: 'অনুশীলনের আইটেম ও অ্যাকশন সারি কলামে সাজায়।',
    isContainer: true,
    allowedParents: _columnAndTabs,
    propsSchema: [
      UiPropSpec('columns', UiPropKind.integer,
          labelEn: 'Columns',
          labelBn: 'কলামের সংখ্যা',
          min: 1,
          max: 6,
          defaultValue: 2),
      _spacingProp,
    ],
  ),
  const UiComponentSpec(
    type: 'layout.accordion',
    category: UiComponentCategory.container,
    labelEn: 'Accordion',
    labelBn: 'ভাঁজযোগ্য অংশ',
    descriptionEn: 'Titled section that expands and collapses.',
    descriptionBn: 'শিরোনামসহ খোলা-বন্ধ করা যায় এমন অংশ।',
    isContainer: true,
    allowedParents: _columnAndTabs,
    propsSchema: [_titleProp, _spacingProp],
  ),
  // Restricted containers: implemented, importable where they
  // already are, but not offered in the builder palette (overlap
  // and tab state are easy to make inaccessible on a phone).
  const UiComponentSpec(
    type: 'layout.stack',
    category: UiComponentCategory.container,
    labelEn: 'Stack',
    labelBn: 'স্তূপ',
    descriptionEn: 'Overlapping components (not offered in builder).',
    descriptionBn: 'একটির উপর আরেকটি উপাদান (বিল্ডারে দেওয়া হয় না)।',
    isContainer: true,
    placeable: false,
    allowedParents: _columnLike,
  ),
  const UiComponentSpec(
    type: 'layout.tabs',
    category: UiComponentCategory.container,
    labelEn: 'Tabs',
    labelBn: 'ট্যাব',
    descriptionEn: 'Tabbed components (not offered in builder).',
    descriptionBn: 'ট্যাবে ভাগ করা উপাদান (বিল্ডারে দেওয়া হয় না)।',
    isContainer: true,
    placeable: false,
    allowedParents: _columnLike,
    propsSchema: [
      UiPropSpec('height', UiPropKind.decimal,
          labelEn: 'Height', labelBn: 'উচ্চতা', min: 120, max: 900),
    ],
  ),

  // --- Utility primitives (renderer built-in, allowlisted M2) ---
  const UiComponentSpec(
    type: 'ui.heading',
    category: UiComponentCategory.editorial,
    labelEn: 'Section heading',
    labelBn: 'অংশের শিরোনাম',
    descriptionEn: 'Your own heading text.',
    descriptionBn: 'নিজের লেখা শিরোনাম।',
    allowedParents: {..._smallBlockParents, 'practice.group'},
    propsSchema: [_textProp, _flexProp],
  ),
  const UiComponentSpec(
    type: 'ui.text',
    category: UiComponentCategory.utility,
    labelEn: 'Text',
    labelBn: 'লেখা',
    descriptionEn: 'Your own line of text.',
    descriptionBn: 'নিজের লেখা এক লাইন।',
    allowedParents: {..._smallBlockParents, 'practice.group'},
    propsSchema: [_textProp, _flexProp],
  ),
  const UiComponentSpec(
    type: 'ui.divider',
    category: UiComponentCategory.utility,
    labelEn: 'Divider',
    labelBn: 'বিভাজক রেখা',
    descriptionEn: 'A rule between sections.',
    descriptionBn: 'অংশের মাঝে একটি রেখা।',
    allowedParents: {..._columnAndTabs, 'practice.group'},
  ),
  const UiComponentSpec(
    type: 'ui.spacer',
    category: UiComponentCategory.utility,
    labelEn: 'Spacer',
    labelBn: 'ফাঁকা জায়গা',
    descriptionEn: 'Empty space of a chosen height.',
    descriptionBn: 'পছন্দমতো উচ্চতার ফাঁকা জায়গা।',
    allowedParents: {..._smallBlockParents, 'practice.group'},
    propsSchema: [
      UiPropSpec('height', UiPropKind.decimal,
          labelEn: 'Height',
          labelBn: 'উচ্চতা',
          min: 0,
          max: 240,
          defaultValue: 16),
      UiPropSpec('width', UiPropKind.decimal,
          labelEn: 'Width', labelBn: 'প্রস্থ', min: 0, max: 900),
      _flexProp,
    ],
  ),

  // --- Home sections (registered in home_screen.dart) ---
  const UiComponentSpec(
    type: 'home.masthead',
    category: UiComponentCategory.editorial,
    labelEn: 'Header',
    labelBn: 'শিরোনাম',
    descriptionEn: 'Wordmark and edition switcher. Always stays.',
    descriptionBn: 'নাম ও সংস্করণ বাছাই। সবসময় থাকবে।',
    screens: {'home'},
    allowedParents: _columnLike,
    singleton: true,
    duplicable: false,
    hideable: false,
    removable: false,
    locked: true,
    placeable: false,
    dataSources: {'edition.selected'},
    actionEvents: {
      'tap': {'edition.switcher.open'},
    },
    defaultDataSource: 'edition.selected',
    defaultActions: {'tap': 'edition.switcher.open'},
  ),
  const UiComponentSpec(
    type: 'home.notices',
    category: UiComponentCategory.editorial,
    labelEn: 'Notices',
    labelBn: 'নোটিশ',
    descriptionEn: 'Active announcements.',
    descriptionBn: 'চলমান ঘোষণা।',
    screens: {'home'},
    allowedParents: _columnLike,
    singleton: true,
    duplicable: false,
    dataSources: {'notices.active'},
    defaultDataSource: 'notices.active',
  ),
  const UiComponentSpec(
    type: 'home.ticker',
    category: UiComponentCategory.editorial,
    labelEn: 'Ticker',
    labelBn: 'টিকার',
    descriptionEn: 'Scrolling summary of the edition.',
    descriptionBn: 'সংস্করণের সারসংক্ষেপের টিকার।',
    screens: {'home'},
    allowedParents: _columnLike,
    dataSources: {'edition.today.summary'},
    defaultDataSource: 'edition.today.summary',
  ),
  const UiComponentSpec(
    type: 'home.hero',
    category: UiComponentCategory.editorial,
    labelEn: 'Top stories',
    labelBn: 'প্রধান খবর',
    descriptionEn: 'Featured stories of the edition.',
    descriptionBn: 'সংস্করণের প্রধান খবর।',
    screens: {'home'},
    allowedParents: _columnLike,
    propsSchema: [
      UiPropSpec('count', UiPropKind.integer,
          labelEn: 'Stories in carousel',
          labelBn: 'ক্যারোসেলে খবরের সংখ্যা',
          min: 1,
          max: 15,
          defaultValue: 5),
      UiPropSpec('depth', UiPropKind.enumeration,
          labelEn: 'Reading depth',
          labelBn: 'পড়ার গভীরতা',
          allowedValues: ['quick', 'deep'],
          defaultValue: 'quick'),
    ],
    dataSources: {'edition.today.stories'},
    actionEvents: {
      'openStory': {'story.open'},
    },
    defaultDataSource: 'edition.today.stories',
    defaultActions: {'openStory': 'story.open'},
  ),
  const UiComponentSpec(
    type: 'home.mission',
    category: UiComponentCategory.learning,
    labelEn: "Today's mission",
    labelBn: 'আজকের মিশন',
    descriptionEn: 'Daily study mission tracker.',
    descriptionBn: 'প্রতিদিনের পড়ার মিশন।',
    screens: {'home'},
    allowedParents: _columnLike,
    singleton: true,
    duplicable: false,
    dataSources: {'progress.mission'},
    actionEvents: {
      'openStep': {'mission.step.open'},
    },
    defaultDataSource: 'progress.mission',
    defaultActions: {'openStep': 'mission.step.open'},
  ),
  const UiComponentSpec(
    type: 'home.story_list',
    category: UiComponentCategory.editorial,
    labelEn: 'Story list',
    labelBn: 'খবরের তালিকা',
    descriptionEn: 'The edition story list.',
    descriptionBn: 'সংস্করণের খবরের তালিকা।',
    screens: {'home'},
    allowedParents: _columnLike,
    propsSchema: [
      UiPropSpec('count', UiPropKind.integer,
          labelEn: 'Rows before See more',
          labelBn: 'আরও দেখুন-এর আগের সারি',
          min: 1,
          max: 15,
          defaultValue: 5),
      UiPropSpec('offset', UiPropKind.integer,
          labelEn: 'Skip first stories',
          labelBn: 'প্রথম খবর বাদ দিন',
          min: 0,
          max: 14,
          defaultValue: 0),
      UiPropSpec('depth', UiPropKind.enumeration,
          labelEn: 'Reading depth',
          labelBn: 'পড়ার গভীরতা',
          allowedValues: ['quick', 'deep'],
          defaultValue: 'deep'),
    ],
    dataSources: {'edition.today.stories'},
    actionEvents: {
      'openStory': {'story.open'},
      'toggleMore': {'home.storyList.toggleMore'},
    },
    defaultDataSource: 'edition.today.stories',
    defaultActions: {
      'openStory': 'story.open',
      'toggleMore': 'home.storyList.toggleMore',
    },
  ),
  const UiComponentSpec(
    type: 'home.explore',
    category: UiComponentCategory.navigation,
    labelEn: 'Explore',
    labelBn: 'অন্বেষণ',
    descriptionEn: 'Entry to the explore hub.',
    descriptionBn: 'অন্বেষণের হাবে যাওয়ার পথ।',
    screens: {'home'},
    allowedParents: _columnLike,
    actionEvents: {
      'tap': {'explore.open'},
    },
    defaultActions: {'tap': 'explore.open'},
  ),

  // --- Remember (presentation + tiles; LIMITED tier) ---
  for (final presentation in ['mosaic', 'classic'])
    UiComponentSpec(
      type: 'remember.presentation.$presentation',
      category: UiComponentCategory.knowledge,
      labelEn: presentation == 'mosaic' ? 'Knowledge Mosaic' : 'Classic cards',
      labelBn: presentation == 'mosaic' ? 'জ্ঞান মোজাইক' : 'ক্লাসিক কার্ড',
      descriptionEn: 'Remember presentation. Chosen, not placed.',
      descriptionBn: 'মনে রাখুন অংশের উপস্থাপনা। বাছাই করা হয়, বসানো হয় না।',
      screens: const {'remember'},
      isContainer: true,
      placeable: false,
      singleton: true,
      duplicable: false,
      hideable: false,
      removable: false,
      locked: true,
      dataSources: const {'remember.facts'},
    ),
  for (final kind in rememberKindNames)
    UiComponentSpec(
      type: 'remember.tile.$kind',
      category: UiComponentCategory.knowledge,
      labelEn: 'Remember tile ($kind)',
      labelBn: 'মনে রাখুন টাইল ($kind)',
      descriptionEn:
          'Per-kind Remember style template; facts place themselves.',
      descriptionBn: 'ধরন অনুযায়ী স্টাইলের ছাঁচ; তথ্য নিজে বসে।',
      screens: const {'remember'},
      allowedParents: const {
        'remember.presentation.mosaic',
        'remember.presentation.classic',
      },
      placeable: false,
      singleton: true,
      duplicable: false,
      hideable: false,
      removable: false,
      locked: true,
      consumesStyle: true,
      propsSchema: const [
        UiPropSpec('kind', UiPropKind.enumeration,
            labelEn: 'Kind', labelBn: 'ধরন', allowedValues: rememberKindNames),
        UiPropSpec('index', UiPropKind.integer,
            labelEn: 'Fact index', labelBn: 'তথ্যের ক্রম', min: 0, max: 999),
      ],
      dataSources: const {'remember.fact'},
      actionEvents: const {
        'tap': {'remember.fact.toggleReveal'},
      },
    ),

  // --- Practice / Exam / LIMITED sections (M4 builders) ---
  const UiComponentSpec(
    type: 'practice.group',
    category: UiComponentCategory.container,
    labelEn: 'Practice group',
    labelBn: 'অনুশীলনের দল',
    descriptionEn: 'Titled group of practice items.',
    descriptionBn: 'শিরোনামসহ অনুশীলনের আইটেমের দল।',
    isContainer: true,
    screens: {'practice'},
    allowedParents: _columnLike,
    propsSchema: [
      _titleProp,
      UiPropSpec('title_bn', UiPropKind.string,
          labelEn: 'Title (Bangla)',
          labelBn: 'শিরোনাম (বাংলা)',
          maxLength: 120,
          defaultValue: ''),
      UiPropSpec('tag', UiPropKind.string,
          labelEn: 'Tag', labelBn: 'ট্যাগ', maxLength: 40, defaultValue: ''),
      UiPropSpec('tag_bn', UiPropKind.string,
          labelEn: 'Tag (Bangla)',
          labelBn: 'ট্যাগ (বাংলা)',
          maxLength: 40,
          defaultValue: ''),
      UiPropSpec('fill', UiPropKind.enumeration,
          labelEn: 'Colour fill',
          labelBn: 'রঙের ভরাট',
          allowedValues: ['sage', 'sky', 'sand', 'blush', 'surface'],
          defaultValue: 'sage'),
      UiPropSpec('initiallyOpen', UiPropKind.boolean,
          labelEn: 'Open at first',
          labelBn: 'প্রথমে খোলা থাকবে',
          defaultValue: false),
    ],
  ),
  const UiComponentSpec(
    type: 'practice.challenge',
    category: UiComponentCategory.learning,
    labelEn: 'Daily challenge',
    labelBn: 'আজকের চ্যালেঞ্জ',
    descriptionEn: 'Daily quiz challenge block.',
    descriptionBn: 'প্রতিদিনের কুইজ চ্যালেঞ্জের ব্লক।',
    screens: {'practice'},
    allowedParents: _columnLike,
    actionEvents: {
      'tap': {'practice.open'},
    },
    defaultActions: {'tap': 'practice.open'},
  ),
  const UiComponentSpec(
    type: 'practice.forecast',
    category: UiComponentCategory.learning,
    labelEn: 'Forgetting forecast',
    labelBn: 'ভুলে যাওয়ার পূর্বাভাস',
    descriptionEn: 'What you are likely to forget today.',
    descriptionBn: 'আজ যা ভুলে যেতে পারেন তার পূর্বাভাস।',
    screens: {'practice'},
    allowedParents: {..._columnLike, 'practice.group'},
    singleton: true,
    duplicable: false,
    propsSchema: [
      UiPropSpec('framed', UiPropKind.boolean,
          labelEn: 'Own frame', labelBn: 'নিজের ফ্রেম', defaultValue: true),
    ],
    actionEvents: {
      'tap': {'practice.open'},
    },
    defaultActions: {'tap': 'practice.open'},
  ),
  const UiComponentSpec(
    type: 'practice.item',
    category: UiComponentCategory.learning,
    labelEn: 'Practice item',
    labelBn: 'অনুশীলনের আইটেম',
    descriptionEn: 'Shortcut row to one practice destination.',
    descriptionBn: 'একটি অনুশীলনের জায়গায় যাওয়ার সারি।',
    screens: {'practice'},
    allowedParents: {..._columnLike, 'layout.grid', 'practice.group'},
    propsSchema: [
      UiPropSpec('target', UiPropKind.enumeration,
          labelEn: 'Destination',
          labelBn: 'গন্তব্য',
          allowedValues: kPracticeTargets,
          defaultValue: 'flashcards'),
      _flexProp,
    ],
    dataSources: {'practice.itemStatus'},
    actionEvents: {
      'tap': {'practice.open'},
    },
    defaultDataSource: 'practice.itemStatus',
    defaultActions: {'tap': 'practice.open'},
  ),
  const UiComponentSpec(
    type: 'search.entry',
    category: UiComponentCategory.navigation,
    labelEn: 'Search entry',
    labelBn: 'খোঁজার পথ',
    descriptionEn: 'Opens search.',
    descriptionBn: 'খোঁজা খোলে।',
    screens: {'home', 'practice'},
    allowedParents: _smallBlockParents,
    propsSchema: [_flexProp],
    actionEvents: {
      'tap': {'search.open'},
    },
    defaultActions: {'tap': 'search.open'},
  ),
  const UiComponentSpec(
    type: 'ui.action_row',
    category: UiComponentCategory.navigation,
    labelEn: 'Action row',
    labelBn: 'অ্যাকশন সারি',
    descriptionEn: 'Labelled row opening one allowed destination.',
    descriptionBn: 'একটি অনুমোদিত জায়গা খোলার সারি।',
    allowedParents: _smallBlockParents,
    propsSchema: [
      UiPropSpec('label', UiPropKind.string,
          labelEn: 'Label', labelBn: 'নাম', maxLength: 80, defaultValue: ''),
      UiPropSpec('label_bn', UiPropKind.string,
          labelEn: 'Label (Bangla)',
          labelBn: 'নাম (বাংলা)',
          maxLength: 80,
          defaultValue: ''),
      UiPropSpec('action', UiPropKind.enumeration,
          labelEn: 'Opens',
          labelBn: 'খুলবে',
          allowedValues: ['explore.open', 'search.open', 'practice.open'],
          defaultValue: 'explore.open'),
      UiPropSpec('target', UiPropKind.enumeration,
          labelEn: 'Practice destination',
          labelBn: 'অনুশীলনের গন্তব্য',
          allowedValues: kPracticeTargets,
          defaultValue: 'quiz'),
      _flexProp,
    ],
    actionEvents: {
      'tap': {'explore.open', 'search.open', 'practice.open'},
    },
    defaultActions: {'tap': 'explore.open'},
  ),
  // Exam Desk sections (M4 extraction). Track selector locked.
  for (final (id, en, bn) in [
    ('track', 'Your track', 'আপনার ট্র্যাক'),
    ('about', 'How this desk works', 'এই ডেস্ক কীভাবে কাজ করে'),
    ('pathway', 'Pathway', 'পথ'),
    ('bank', 'Bank profile', 'ব্যাংকের তথ্য'),
    ('weights', 'Subject weights', 'বিষয়ের ওজন'),
    ('notices', 'Exam notices', 'পরীক্ষার নোটিশ'),
    ('papers', 'Past papers', 'আগের প্রশ্ন'),
    ('map', 'Syllabus map', 'সিলেবাসের মানচিত্র'),
    ('living', 'Living facts', 'জীবন্ত তথ্য'),
    ('echo', 'Echo', 'প্রতিধ্বনি'),
  ])
    UiComponentSpec(
      type: 'exam.$id',
      category: UiComponentCategory.content,
      labelEn: en,
      labelBn: bn,
      descriptionEn: 'Exam Desk section.',
      descriptionBn: 'পরীক্ষা ডেস্কের অংশ।',
      placeable: id != 'track',
      screens: const {'exam'},
      allowedParents: _columnLike,
      singleton: true,
      duplicable: false,
      hideable: id != 'track',
      removable: id != 'track',
      locked: id == 'track',
    ),
  // Vocabulary LIMITED sections (M4).
  for (final (id, en, bn) in [
    ('word_of_day', 'Word of the day', 'আজকের শব্দ'),
    ('garden', 'Word Garden', 'শব্দের বাগান'),
    ('flashcard_entry', 'Flashcards entry', 'ফ্ল্যাশকার্ডের পথ'),
    ('drills_entry', 'Drills entry', 'অনুশীলনীর পথ'),
  ])
    UiComponentSpec(
      type: 'vocab.$id',
      category: UiComponentCategory.learning,
      labelEn: en,
      labelBn: bn,
      descriptionEn: 'Vocabulary section.',
      descriptionBn: 'শব্দভান্ডারের অংশ।',
      screens: const {'vocab'},
      allowedParents: _columnLike,
      singleton: true,
      duplicable: false,
      removable: false,
      actionEvents: id == 'flashcard_entry'
          ? const {
              'tap': {'flashcards.open'},
            }
          : id == 'word_of_day'
              ? const {
                  'tap': {'word.open'},
                }
              : id == 'drills_entry'
                  ? const {
                      'tap': {'practice.open'},
                    }
                  : const {},
      dataSources: id == 'word_of_day' ? const {'vocab.today'} : const {},
    ),
  // Vocabulary tab+list core: locked singleton, never
  // hide/remove/duplicate (LIMITED tier).
  const UiComponentSpec(
    type: 'vocab.word_list',
    category: UiComponentCategory.learning,
    labelEn: 'Word list',
    labelBn: 'শব্দের তালিকা',
    descriptionEn: 'Filtered word list. Always stays.',
    descriptionBn: 'ছাঁকনি দেওয়া শব্দের তালিকা। সবসময় থাকবে।',
    screens: {'vocab'},
    allowedParents: _columnLike,
    singleton: true,
    duplicable: false,
    hideable: false,
    removable: false,
    locked: true,
    placeable: false,
  ),
  // English hub (M4 extraction): the hub is a date list core
  // plus an addable flashcards entry; EditionWords tabs inside
  // a date stay fixed and are not components.
  const UiComponentSpec(
    type: 'english.date_list',
    category: UiComponentCategory.content,
    labelEn: 'Edition dates',
    labelBn: 'সংস্করণের তারিখ',
    descriptionEn: 'Date list of editions. Always stays.',
    descriptionBn: 'সংস্করণের তারিখের তালিকা। সবসময় থাকবে।',
    screens: {'english'},
    allowedParents: _columnLike,
    singleton: true,
    duplicable: false,
    hideable: false,
    removable: false,
    locked: true,
    placeable: false,
  ),
  const UiComponentSpec(
    type: 'english.flashcard_entry',
    category: UiComponentCategory.learning,
    labelEn: 'Flashcards entry',
    labelBn: 'ফ্ল্যাশকার্ডের পথ',
    descriptionEn: 'Button opening flashcards.',
    descriptionBn: 'ফ্ল্যাশকার্ড খোলার বোতাম।',
    screens: {'english'},
    allowedParents: _columnLike,
    actionEvents: {
      'tap': {'flashcards.open'},
    },
    defaultActions: {'tap': 'flashcards.open'},
  ),
  // Me-hub LIMITED sections (M4). Settings are never components.
  for (final (id, en, bn) in [
    ('stats', 'Stats ledger', 'পরিসংখ্যান'),
    ('readiness', 'Readiness', 'প্রস্তুতি'),
    ('stamp_book', 'Stamp book', 'স্ট্যাম্প বই'),
    ('hardest', 'Hardest for you', 'আপনার সবচেয়ে কঠিন'),
    ('saved', 'Saved', 'সংরক্ষিত'),
  ])
    UiComponentSpec(
      type: 'me.$id',
      category: UiComponentCategory.progress,
      labelEn: en,
      labelBn: bn,
      descriptionEn: 'Me hub section.',
      descriptionBn: 'আমি হাবের অংশ।',
      screens: const {'me'},
      allowedParents: _columnLike,
      singleton: true,
      duplicable: false,
      removable: false,
    ),
  // Me profile/settings entry: locked so Design Profiles and
  // the Visual Builder always stay reachable.
  const UiComponentSpec(
    type: 'me.profile',
    category: UiComponentCategory.navigation,
    labelEn: 'Profile & settings',
    labelBn: 'প্রোফাইল ও সেটিংস',
    descriptionEn: 'Settings entry. Always stays.',
    descriptionBn: 'সেটিংসের পথ। সবসময় থাকবে।',
    screens: {'me'},
    allowedParents: _columnLike,
    singleton: true,
    duplicable: false,
    hideable: false,
    removable: false,
    locked: true,
    placeable: false,
  ),
  // Knowledge presentation (LIMITED): default view + density
  // props only; the map/index content is computed from data.
  const UiComponentSpec(
    type: 'knowledge.presentation',
    category: UiComponentCategory.knowledge,
    labelEn: 'Knowledge presentation',
    labelBn: 'জ্ঞান উপস্থাপনা',
    descriptionEn: 'Default view and density of the knowledge map.',
    descriptionBn: 'জ্ঞান মানচিত্রের প্রথম রূপ ও ঘনত্ব।',
    screens: {'knowledge'},
    allowedParents: _columnLike,
    singleton: true,
    duplicable: false,
    hideable: false,
    removable: false,
    locked: true,
    placeable: false,
    propsSchema: [
      UiPropSpec('defaultView', UiPropKind.enumeration,
          labelEn: 'First view',
          labelBn: 'প্রথম রূপ',
          allowedValues: ['index', 'canvas'],
          defaultValue: 'index'),
      UiPropSpec('density', UiPropKind.enumeration,
          labelEn: 'Density',
          labelBn: 'ঘনত্ব',
          allowedValues: ['comfortable', 'compact'],
          defaultValue: 'comfortable'),
    ],
  ),
];

/// Spec lookup + derived allowlists. Import validation reads the
/// derived sets, so the security boundary can never drift from
/// what the builder offers (sync-tested against the builder
/// registry and the legacy allowlist constants).
class UiComponentSpecRegistry {
  final Map<String, UiComponentSpec> _specs;

  UiComponentSpecRegistry(Iterable<UiComponentSpec> specs)
      : _specs = {for (final s in specs) s.type: s};

  factory UiComponentSpecRegistry.nirjas() =>
      UiComponentSpecRegistry(nirjasComponentSpecs);

  UiComponentSpec? specFor(String type) => _specs[type];
  bool has(String type) => _specs.containsKey(type);
  Iterable<UiComponentSpec> get all => _specs.values;
  Iterable<UiComponentSpec> get implemented => all.where((s) => s.implemented);
  Iterable<UiComponentSpec> get placeable =>
      all.where((s) => s.implemented && s.placeable);

  /// Types an imported profile may reference: implemented only.
  Set<String> get knownComponentTypes => {for (final s in implemented) s.type};

  Set<String> get knownActionIds => {
        for (final s in implemented)
          for (final ids in s.actionEvents.values) ...ids,
      };

  Set<String> get knownDataSources =>
      {for (final s in implemented) ...s.dataSources};

  /// Screens an imported profile may carry today.
  Set<String> get knownScreens => {
        for (final s in nirjasScreenSpecs)
          if (s.implemented) s.id,
      };

  /// Placeable specs valid inside [parentType] on [screenId] —
  /// the M3 component browser's context filter.
  List<UiComponentSpec> placeableIn(String screenId, String parentType) => [
        for (final s in placeable)
          if (canNest(screenId, parentType, s.type)) s,
      ];

  /// Nesting matrix check (M1 §6.2): parent must be a container,
  /// child must allow that parent, and the child must belong to
  /// the screen. Roots are handled by [validateUiTree].
  bool canNest(String screenId, String parentType, String childType) {
    final parent = specFor(parentType);
    final child = specFor(childType);
    if (parent == null || child == null) return false;
    if (!parent.isContainer) return false;
    if (!child.allowedParents.contains(parentType)) return false;
    if (child.screens.isNotEmpty && !child.screens.contains(screenId)) {
      return false;
    }
    if (screenId == 'remember' && !childType.startsWith('remember.tile.')) {
      return false;
    }
    // Knowledge is presentation-props only: nothing else may be
    // placed there, because the real screen renders only the
    // presentation node (a placed heading would silently vanish).
    if (screenId == 'knowledge' && childType != 'knowledge.presentation') {
      return false;
    }
    return true;
  }

  /// Agreement check against a builder registry's registered
  /// types. [rendererBuiltIns] are types the renderer implements
  /// itself (layout.* / ui.*) and screens never register.
  /// Returns human-readable mismatches; empty = agreement.
  List<String> verifyBuilderAgreement(
    Set<String> registeredBuilderTypes, {
    required Set<String> rendererBuiltIns,
  }) {
    final problems = <String>[];
    for (final s in implemented) {
      if (rendererBuiltIns.contains(s.type)) continue;
      if (!registeredBuilderTypes.contains(s.type)) {
        problems.add('implemented spec "${s.type}" has no builder');
      }
    }
    for (final type in registeredBuilderTypes) {
      final s = specFor(type);
      if (s == null) {
        problems.add('builder "$type" has no spec');
      } else if (!s.implemented) {
        problems.add('builder "$type" registered but spec is planned');
      }
    }
    for (final type in rendererBuiltIns) {
      final s = specFor(type);
      if (s == null || !s.implemented) {
        problems.add('renderer built-in "$type" has no implemented spec');
      }
    }
    return problems;
  }
}

/// Shared default registry (specs are const data).
final UiComponentSpecRegistry uiSpecRegistry = UiComponentSpecRegistry.nirjas();

/// Renderer built-in types (mirrors UiTypes in ui_renderer.dart;
/// sync-tested so the two cannot drift).
const Set<String> kUiRendererBuiltInTypes = {
  'layout.column',
  'layout.row',
  'layout.stack',
  'layout.grid',
  'layout.list',
  'layout.accordion',
  'layout.tabs',
  'ui.text',
  'ui.heading',
  'ui.divider',
  'ui.spacer',
};

/// Meta keys that claim host authority. Stripped on import and
/// ignored everywhere: locking is code metadata, never document
/// data, so no file can unlock infrastructure or lock the reader
/// out of recovery.
const Set<String> kUiHostAuthorityMetaKeys = {
  'locked',
  'hideable',
  'removable',
  'duplicable',
  'singleton',
  'protected',
};

/// User-added node id: `u.<screen>.<base36-stamp><sequence>`.
/// Unique per profile (parser fatals on duplicates); ids are
/// never reused within a session (undo safety) because the
/// sequence only grows.
String newUserNodeId(String screenId, DateTime now, int sequence) {
  final stamp = now.toUtc().millisecondsSinceEpoch.toRadixString(36);
  return 'u.$screenId.$stamp$sequence';
}

bool isUserNodeId(String id) => id.startsWith('u.');

/// One structural validation finding.
class UiTreeIssue {
  final String code;
  final String nodeId;
  final String messageEn;
  final String messageBn;
  const UiTreeIssue(this.code, this.nodeId, this.messageEn, this.messageBn);
  @override
  String toString() => '$code ($nodeId): $messageEn';
}

/// Validates one screen tree against the spec registry: root
/// type, nesting matrix, singleton counts, locked visibility,
/// props schema, data/action compatibility, depth and node caps.
/// Pure; used by session commit (depth 6) and tests. Import uses
/// [sanitizeUiTree] (repair + report) instead of rejecting.
List<UiTreeIssue> validateUiTree(
  String screenId,
  UiNode root, {
  UiComponentSpecRegistry? registry,
  int maxDepth = kUiBuilderMaxDepth,
  int maxNodes = kUiBuilderMaxNodesPerScreen,
}) {
  final reg = registry ?? uiSpecRegistry;
  final issues = <UiTreeIssue>[];
  final screen = screenSpecFor(screenId);
  if (screen != null && !screen.rootTypes.contains(root.type)) {
    issues.add(UiTreeIssue(
        'root-type',
        root.id,
        'Screen root must be ${screen.rootTypes.join(' or ')}.',
        'স্ক্রিনের মূল অংশ ঠিক ধরনের হতে হবে।'));
  }
  final counts = <String, int>{};
  var nodes = 0;

  void walk(UiNode node, String? parentType, int depth) {
    nodes++;
    if (depth > maxDepth) {
      issues.add(UiTreeIssue(
          'depth',
          node.id,
          'Nested too deeply (max $maxDepth).',
          'অতিরিক্ত গভীরে বসানো হয়েছে।'));
    }
    final spec = reg.specFor(node.type);
    if (spec == null || !spec.implemented) {
      issues.add(UiTreeIssue('unknown-type', node.id,
          'Unknown component "${node.type}".', 'অজানা উপাদান।'));
      return;
    }
    counts[node.type] = (counts[node.type] ?? 0) + 1;
    if (spec.singleton && counts[node.type]! > 1) {
      issues.add(UiTreeIssue(
          'singleton',
          node.id,
          'Only one "${spec.labelEn}" per screen.',
          'এক স্ক্রিনে একটির বেশি রাখা যাবে না।'));
    }
    if (parentType != null && !reg.canNest(screenId, parentType, node.type)) {
      issues.add(UiTreeIssue(
          'nesting',
          node.id,
          '"${spec.labelEn}" cannot go inside "$parentType".',
          'এই উপাদান ওই জায়গায় বসানো যাবে না।'));
    }
    if (spec.locked && !node.visible) {
      issues.add(UiTreeIssue('locked-hidden', node.id,
          '"${spec.labelEn}" must stay visible.', 'এটি লুকানো যাবে না।'));
    }
    if (!spec.isContainer && node.children.isNotEmpty) {
      issues.add(UiTreeIssue(
          'leaf-children',
          node.id,
          '"${spec.labelEn}" cannot contain components.',
          'এর ভিতরে উপাদান রাখা যাবে না।'));
    }
    for (final key in node.props.keys) {
      if (spec.propSpec(key) == null) {
        issues.add(UiTreeIssue('prop', node.id, 'Unsupported property "$key".',
            'অসমর্থিত বৈশিষ্ট্য।'));
      }
    }
    final binding = node.dataBinding;
    if (binding != null && !spec.dataSources.contains(binding.source)) {
      issues.add(UiTreeIssue(
          'data-binding',
          node.id,
          'Data source "${binding.source}" is not allowed here.',
          'এই তথ্যের উৎস এখানে চলবে না।'));
    }
    for (final e in node.actions.entries) {
      final allowed = spec.actionEvents[e.key];
      if (allowed == null || !allowed.contains(e.value.id)) {
        issues.add(UiTreeIssue(
            'action',
            node.id,
            'Action "${e.value.id}" is not allowed here.',
            'এই কাজ এখানে চলবে না।'));
      }
    }
    for (final child in node.children) {
      walk(child, node.type, depth + 1);
    }
  }

  walk(root, null, 0);
  // Locked singletons for this screen must be present (masthead,
  // exam track, vocab/english cores, me.profile, knowledge
  // presentation): a tree without one would strand navigation
  // or lock the reader out of recovery.
  for (final spec in reg.all) {
    if (!spec.locked || !spec.implemented) continue;
    if (!spec.screens.contains(screenId)) continue;
    // Remember presentations are alternatives (one root) and
    // tiles are per-kind templates merged from defaults.
    if (spec.type.startsWith('remember.')) continue;
    if ((counts[spec.type] ?? 0) == 0) {
      issues.add(UiTreeIssue(
          'locked-missing',
          root.id,
          '"${spec.labelEn}" must stay on this screen.',
          'এটি এই স্ক্রিনে থাকতেই হবে।'));
    }
  }
  if (nodes > maxNodes) {
    issues.add(UiTreeIssue(
        'node-cap',
        root.id,
        'Too many components on one screen (max $maxNodes).',
        'এক স্ক্রিনে অতিরিক্ত উপাদান।'));
  }
  return issues;
}

/// Sanitizes props against the spec schema: unknown keys drop,
/// values clamp. Problems are appended to [dropped] when given.
Map<String, Object?> sanitizeNodeProps(
  UiComponentSpec spec,
  Map<String, Object?> props, [
  List<String>? dropped,
]) {
  final out = <String, Object?>{};
  for (final e in props.entries) {
    final prop = spec.propSpec(e.key);
    if (prop == null) {
      dropped?.add('property "${e.key}" on ${spec.type}');
      continue;
    }
    final (value, problem) = prop.sanitize(e.value);
    if (problem != null) dropped?.add('$problem (${spec.type})');
    if (value != null) out[e.key] = value;
  }
  return out;
}

final RegExp _metaIdPattern = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]*$');

/// Action params an import may carry, per action id (P3 M5).
/// Everything else drops: params are dispatch input, so an
/// imported file must not steer navigation beyond the small
/// allowlisted destinations the builders themselves produce.
Map<String, Object?> _sanitizeActionParams(
    String actionId, Map<String, Object?> params, List<String> dropped, String nodeId) {
  final out = <String, Object?>{};
  for (final e in params.entries) {
    final keep = switch ((actionId, e.key)) {
      ('story.open', 'depth') =>
        e.value == 'quick' || e.value == 'deep' ? e.value : null,
      ('story.open', 'readingTier') => e.value is String &&
              (e.value as String).length <= 16
          ? e.value
          : null,
      ('practice.open', 'target') =>
        kPracticeTargets.contains(e.value) ? e.value : null,
      _ => null,
    };
    if (keep != null) {
      out[e.key] = keep;
    } else {
      dropped.add('action parameter "${e.key}" ($nodeId)');
    }
  }
  return out;
}

/// Data-binding params an import may carry, per source (P3 M5).
Map<String, Object?> _sanitizeDataParams(
    String source, Map<String, Object?> params, List<String> dropped, String nodeId) {
  final out = <String, Object?>{};
  for (final e in params.entries) {
    if (source == 'remember.fact' &&
        e.key == 'index' &&
        e.value is num &&
        (e.value as num).isFinite) {
      out[e.key] = (e.value as num).toInt().clamp(0, 999);
    } else {
      dropped.add('data parameter "${e.key}" ($nodeId)');
    }
  }
  return out;
}

/// Meta an import may carry (P3 M5): builder provenance and
/// root tombstones only, each validated. Host-authority claims
/// and arbitrary keys (a smuggling channel) drop with a report.
Map<String, Object?> _sanitizeImportMeta(
    UiNode node, bool isRoot, List<String> dropped) {
  final out = <String, Object?>{};
  var hostClaims = false;
  var unsupported = false;
  for (final e in node.meta.entries) {
    if (kUiHostAuthorityMetaKeys.contains(e.key)) {
      hostClaims = true;
      continue;
    }
    switch (e.key) {
      case 'origin':
        if (e.value is String && (e.value as String).length <= 32) {
          out[e.key] = e.value;
        } else {
          unsupported = true;
        }
      case 'duplicate_of':
        if (e.value is String &&
            (e.value as String).length <= kUiMaxStringLength &&
            _metaIdPattern.hasMatch(e.value as String)) {
          out[e.key] = e.value;
        } else {
          unsupported = true;
        }
      case 'removed_defaults':
        if (isRoot && e.value is List) {
          out[e.key] = [
            for (final v in (e.value as List).take(64))
              if (v is String &&
                  v.length <= kUiMaxStringLength &&
                  _metaIdPattern.hasMatch(v))
                v,
          ];
        } else {
          unsupported = true;
        }
      default:
        unsupported = true;
    }
  }
  if (hostClaims) {
    dropped.add('lock/protection claims in metadata (${node.id})');
  }
  if (unsupported) {
    dropped.add('unsupported metadata (${node.id})');
  }
  return out;
}

/// Locked default node ids for [screenId] (id → type). A node
/// squatting on one of these ids with a different type would
/// collide with the restored locked singleton and make the
/// whole profile unparseable on reload (P3 M5).
Map<String, String> lockedDefaultIds(String screenId) {
  final defaults = defaultUiProfile().screen(screenId)?.root;
  if (defaults == null) return const {};
  return {
    for (final n in defaults.walk)
      // Remember presentations/tiles are alternatives and
      // per-kind templates: a tile node legitimately carries a
      // replacement type under its kind id, so it is never an
      // impostor (same exclusion as locked restoration).
      if ((uiSpecRegistry.specFor(n.type)?.locked ?? false) &&
          !n.type.startsWith('remember.'))
        n.id: n.type,
  };
}

/// Renames locked-id impostors in a stored tree (load-time
/// recovery counterpart of the import rename in
/// [sanitizeUiTree]). Identity-preserving when clean.
UiNode renameLockedIdImpostors(String screenId, UiNode root) {
  final lockedIds = lockedDefaultIds(screenId);
  if (lockedIds.isEmpty) return root;
  final taken = {for (final n in root.walk) n.id};
  var seq = 0;
  UiNode walk(UiNode node) {
    var id = node.id;
    final lockedType = lockedIds[id];
    if (lockedType != null && lockedType != node.type) {
      do {
        id = 'u.recovered.${seq++}';
      } while (taken.contains(id));
      taken.add(id);
    }
    final children = [for (final c in node.children) walk(c)];
    final childrenChanged = [
      for (var i = 0; i < children.length; i++)
        if (!identical(children[i], node.children[i])) i,
    ].isNotEmpty;
    if (id == node.id && !childrenChanged) return node;
    return UiNode(
      id: id,
      type: node.type,
      props: node.props,
      style: node.style,
      children: children,
      dataBinding: node.dataBinding,
      actions: node.actions,
      visible: node.visible,
      meta: node.meta,
    );
  }

  return walk(root);
}

/// Import-time tree sanitization: repairs instead of rejecting.
/// Invalid nesting / singleton extras / unknown types drop with a
/// report; locked nodes forced visible; props, bindings, actions
/// and host-authority meta keys sanitized. Builder depth/node
/// caps are enforced here too (P3 M5): an imported tree the
/// builder itself could never produce would otherwise make
/// every later session Apply fail validation. Returns null when
/// the root itself is unusable (caller drops the screen).
UiNode? sanitizeUiTree(
  String screenId,
  UiNode root, {
  required List<String> dropped,
  UiComponentSpecRegistry? registry,
  Set<String> componentTypes = const {},
  Set<String> actionIds = const {},
  Set<String> dataSources = const {},

  /// Optional per-node rewrite/drop before spec checks (the
  /// Remember semantic presentation guard hooks in here).
  UiNode? Function(UiNode node)? preTransform,
}) {
  final reg = registry ?? uiSpecRegistry;
  final screen = screenSpecFor(screenId);
  if (screen != null && !screen.rootTypes.contains(root.type)) {
    dropped.add('screen "$screenId" (root "${root.type}" not allowed)');
    return null;
  }
  final seenSingletons = <String>{};
  final lockedIds = lockedDefaultIds(screenId);
  final takenIds = {for (final n in root.walk) n.id};
  var renameSeq = 0;
  // Node budget: builder cap minus room for locked singletons
  // the document omitted (restored below), so the result always
  // passes validateUiTree's caps.
  final rawTypes = {for (final n in root.walk) n.type};
  final reserve = reg.all
      .where((s) =>
          s.locked &&
          s.implemented &&
          s.screens.contains(screenId) &&
          !s.type.startsWith('remember.') &&
          !rawTypes.contains(s.type))
      .length;
  final nodeBudget = kUiBuilderMaxNodesPerScreen - reserve;
  var acceptedNodes = 0;
  var reportedNodeCap = false;
  var reportedDepthCap = false;

  UiNode? clean(UiNode rawNode, String? parentType, int depth) {
    UiNode node = rawNode;
    if (preTransform != null) {
      final transformed = preTransform(rawNode);
      if (transformed == null) return null;
      node = transformed;
    }
    final spec = reg.specFor(node.type);
    if (spec == null || !spec.implemented) {
      dropped.add('component "${node.type}" (${node.id})');
      return null;
    }
    if (componentTypes.isNotEmpty && !componentTypes.contains(node.type)) {
      dropped.add('component "${node.type}" (${node.id})');
      return null;
    }
    if (parentType != null && !reg.canNest(screenId, parentType, node.type)) {
      dropped.add(
          'component "${node.type}" (${node.id}, not allowed inside $parentType)');
      return null;
    }
    if (depth > kUiBuilderMaxDepth) {
      if (!reportedDepthCap) {
        reportedDepthCap = true;
        dropped.add(
            'components nested deeper than $kUiBuilderMaxDepth levels on "$screenId"');
      }
      return null;
    }
    if (spec.singleton && !seenSingletons.add(node.type)) {
      dropped.add('extra "${node.type}" (${node.id}, only one allowed)');
      return null;
    }
    if (!spec.locked && acceptedNodes >= nodeBudget) {
      if (!reportedNodeCap) {
        reportedNodeCap = true;
        dropped.add(
            'extra components on "$screenId" (max $kUiBuilderMaxNodesPerScreen per screen)');
      }
      return null;
    }
    acceptedNodes++;
    // Locked-id impostor: keep the content, move it off the
    // locked singleton's id so restoration cannot duplicate it.
    var id = node.id;
    final lockedType = lockedIds[id];
    if (lockedType != null && lockedType != node.type) {
      do {
        id = 'u.imported.${renameSeq++}';
      } while (takenIds.contains(id));
      takenIds.add(id);
      dropped.add(
          'component id "${node.id}" renamed (reserved for "$lockedType")');
    }
    var visible = node.visible;
    if (spec.locked && !visible) {
      visible = true;
      dropped.add('hidden locked component "${node.type}" made visible');
    }
    var binding = node.dataBinding;
    if (binding != null &&
        (!spec.dataSources.contains(binding.source) ||
            (dataSources.isNotEmpty &&
                !dataSources.contains(binding.source)))) {
      dropped.add('data source "${binding.source}" (${node.id})');
      binding = null;
    } else if (binding != null && binding.params.isNotEmpty) {
      binding = UiDataBinding(
          binding.source,
          _sanitizeDataParams(
              binding.source, binding.params, dropped, node.id));
    }
    final actions = <String, UiActionBinding>{};
    for (final e in node.actions.entries) {
      final allowed = spec.actionEvents[e.key];
      if (allowed != null &&
          allowed.contains(e.value.id) &&
          (actionIds.isEmpty || actionIds.contains(e.value.id))) {
        actions[e.key] = UiActionBinding(
            e.value.id,
            _sanitizeActionParams(
                e.value.id, e.value.params, dropped, node.id));
      } else {
        dropped.add('action "${e.value.id}" (${node.id})');
      }
    }
    final meta = _sanitizeImportMeta(node, parentType == null, dropped);
    final children = <UiNode>[];
    if (spec.isContainer) {
      for (final child in node.children) {
        final c = clean(child, node.type, depth + 1);
        if (c != null) children.add(c);
      }
    } else if (node.children.isNotEmpty) {
      dropped.add('components nested inside "${node.type}" (${node.id})');
    }
    return UiNode(
      id: id,
      type: node.type,
      props: sanitizeNodeProps(spec, node.props, dropped),
      style: node.style,
      children: children,
      dataBinding: binding,
      actions: actions,
      visible: visible,
      meta: meta,
    );
  }

  final cleaned = clean(root, null, 0);
  if (cleaned == null) return null;
  // Restore any locked singleton the document omitted, from the
  // shipped default tree, so an import can never strand the
  // edition switcher / exam track / settings entry.
  final present = {for (final n in cleaned.walk) n.type};
  final defaults = defaultUiProfile().screen(screenId)?.root;
  if (defaults == null) return cleaned;
  final restored = <UiNode>[];
  for (final spec in reg.all) {
    if (!spec.locked || !spec.implemented) continue;
    if (!spec.screens.contains(screenId)) continue;
    if (spec.type.startsWith('remember.')) continue;
    if (present.contains(spec.type)) continue;
    for (final n in defaults.walk) {
      if (n.type == spec.type) {
        restored.add(n);
        dropped.add('locked component "${spec.type}" restored (was missing)');
        break;
      }
    }
  }
  if (restored.isEmpty) return cleaned;
  return cleaned.copyWith(children: [...restored, ...cleaned.children]);
}

/// Types v1.6.1 already understood (the original 26). A profile
/// using only these on home/remember, with P3 screens untouched
/// (absent or identical to default), stays format 1.
const Set<String> kUiLegacyComponentTypes = {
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
};

bool _jsonEquals(Object? a, Object? b) {
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final k in a.keys) {
      if (!b.containsKey(k) || !_jsonEquals(a[k], b[k])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_jsonEquals(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

/// Conditional format version (coordinator decision): 2 only when
/// the profile actually uses P3-only content — a non-legacy
/// component type anywhere, or a P3 screen whose tree differs
/// from the shipped default. Merge-missing-defaults adding
/// untouched P3 screens therefore does not bump the version, and
/// simple profiles remain importable by v1.6.1 (whose gate
/// rejects format 2 with a clear "update the app").
int requiredProfileFormatVersion(UiProfile profile) {
  final defaults = defaultUiProfile();
  for (final entry in profile.screens.entries) {
    final isLegacyScreen = entry.key == 'home' || entry.key == 'remember';
    if (!isLegacyScreen) {
      final fallback = defaults.screen(entry.key);
      if (fallback == null ||
          !_jsonEquals(entry.value.root.toJson(), fallback.root.toJson())) {
        return 2;
      }
      continue;
    }
    for (final node in entry.value.root.walk) {
      if (!kUiLegacyComponentTypes.contains(node.type)) return 2;
    }
  }
  return 1;
}
