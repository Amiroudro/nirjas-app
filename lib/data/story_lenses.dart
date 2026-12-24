/// One Event, Many Lenses (Rudro, 2026-11-27).
///
/// A lens is a FILTERED VIEW of the same story, never new content: it
/// reorders and highlights the story's own existing fields. Every lens
/// view is produced by ONE fixed table, [lensFields] — a single const
/// map from lens to the story fields it draws on. No per-lens special
/// cases exist anywhere else in this file: the keyword sets below are
/// the lens's vocabulary, and the per-field rules in [_fieldItems] are
/// keyed by [LensField], not by lens.
///
/// HONEST RULE: a story shows ONLY the lenses it has real material
/// for. A lens with nothing in the story's fields is not shown — never
/// an empty lens, never invented content to fill one. Within one lens
/// view the same fact appears once: items are deduplicated on their
/// normalised text, so a fact that sits in two source fields (e.g. the
/// same sentence in `figures` and in `exam_facts`) is shown once, and
/// switching lenses shows the active lens only.
///
/// Matching is token-based, not substring-based: text is split into
/// words (Latin + Bengali letters + digits) and a keyword matches a
/// whole word, or a word starting with the keyword when the keyword is
/// at least 3 characters (so "economy" matches "economic", "বাণিজ্য"
/// matches "বাণিজ্যের"). Short keywords (under 3 characters, e.g.
/// Bengali "দল", "বন", "মা") match whole words only — substring
/// matching would misfire on them ("কর" inside "করে", "sea" inside
/// "season", "rain" inside "training"). A few English words are
/// exact-only for the same reason (see [_exactOnlyKeywords]):
/// "act" (not "action"), "air", "app" (not "apple"), "dam" (not
/// "damage"), "sea", "rain". Multi-word keywords ("high court",
/// "world bank") match as phrases in the lowercased text.
///
/// What each lens draws on (the table — see [lensFields]):
/// * Economic — figures, exam_facts, topic_gk facts about money,
///   trade, prices, livelihoods.
/// * Political — key_people, institutions, what_happened: the
///   negotiation, the decisions, the actors.
/// * Legal — institutions (treaties, laws, courts), topic_gk on the
///   legal framework, exam facts about rules and rights.
/// * Environmental — topic_gk and knowledge-map nodes about ecology,
///   resources, climate.
/// * Human — why_it_matters, detail, the affected people and
///   communities.
/// * International — international institutions, foreign sources,
///   related stories across countries.
/// * Historical — the timeline (multi-event where it exists) and
///   topic_gk background: how we got here.
/// * Technological — extra_knowledge and knowledge-map nodes about
///   technology, systems, infrastructure.
///
/// Per-field rules (keyed by field, applied to every lens that draws
/// on the field):
/// * Most fields are keyword-filtered against the active lens's
///   vocabulary.
/// * [LensField.whyItMatters] is shown whole when present: it IS the
///   story's own statement of why it matters to people, so it is the
///   human lens's core. (Every bundled story carries it, so the human
///   lens is available for all 367 stories.)
/// * [LensField.timeline] is shown whole when present: the timeline
///   IS the history. A single-event timeline still counts; a
///   multi-event timeline is shown in full.
/// * [LensField.sources] is filtered by publication, not keywords: a
///   source counts as foreign when its publication is not a Bangladeshi
///   outlet (see [_bangladeshiPublications]). A Bangladeshi source
///   never makes the international lens.
/// * [LensField.relatedStories] counts only a related story whose
///   category is "World" — a related story in the same country is not
///   international material. Related stories are supplied by the
///   caller (the DNA page already resolves them through [LinkIndex]);
///   without them the lens is computed from institutions + sources
///   alone, and related stories can only ADD the international lens,
///   never remove one.
library;

import '../models.dart';
import 'link_index.dart';
import 'story_dedupe.dart';

/// The eight ways of looking at one event.
enum StoryLens {
  economic,
  political,
  legal,
  environmental,
  human,
  international,
  historical,
  technological,
}

/// A story field a lens may draw on. Field names follow the [Story]
/// model and its [LearningModule]; `topicGkFacts` covers the
/// topic_gk facts AND its table rows (both are label/value fact rows).
enum LensField {
  figures,
  examFacts,
  topicGkFacts,
  topicGkIntro,
  topicGkDistinctions,
  keyPeople,
  institutions,
  whatHappened,
  whyItMatters,
  detail,
  timeline,
  knowledgeMapNodes,
  extraKnowledge,
  sources,
  relatedStories,
}

/// THE single source of truth: lens -> the story fields it draws on.
/// Every lens view is produced by this table and nothing else.
const Map<StoryLens, List<LensField>> lensFields = {
  StoryLens.economic: [
    LensField.figures,
    LensField.examFacts,
    LensField.topicGkFacts,
  ],
  StoryLens.political: [
    LensField.keyPeople,
    LensField.institutions,
    LensField.whatHappened,
  ],
  StoryLens.legal: [
    LensField.institutions,
    LensField.topicGkFacts,
    LensField.examFacts,
  ],
  StoryLens.environmental: [
    LensField.topicGkFacts,
    LensField.topicGkIntro,
    LensField.topicGkDistinctions,
    LensField.knowledgeMapNodes,
  ],
  StoryLens.human: [LensField.whyItMatters, LensField.detail],
  StoryLens.international: [
    LensField.institutions,
    LensField.sources,
    LensField.relatedStories,
  ],
  StoryLens.historical: [LensField.timeline, LensField.topicGkIntro],
  StoryLens.technological: [
    LensField.extraKnowledge,
    LensField.knowledgeMapNodes,
  ],
};

/// UI-string keys for the lens labels (see `lib/data/strings.dart`,
/// both `en` and `bn` tables).
const Map<StoryLens, String> lensLabelKeys = {
  StoryLens.economic: 'lensEconomic',
  StoryLens.political: 'lensPolitical',
  StoryLens.legal: 'lensLegal',
  StoryLens.environmental: 'lensEnvironmental',
  StoryLens.human: 'lensHuman',
  StoryLens.international: 'lensInternational',
  StoryLens.historical: 'lensHistorical',
  StoryLens.technological: 'lensTechnological',
};

/// UI-string keys for the one-line framing sentence of each lens.
/// UI text from strings, not story content.
const Map<StoryLens, String> lensFramingKeys = {
  StoryLens.economic: 'lensEconomicFraming',
  StoryLens.political: 'lensPoliticalFraming',
  StoryLens.legal: 'lensLegalFraming',
  StoryLens.environmental: 'lensEnvironmentalFraming',
  StoryLens.human: 'lensHumanFraming',
  StoryLens.international: 'lensInternationalFraming',
  StoryLens.historical: 'lensHistoricalFraming',
  StoryLens.technological: 'lensTechnologicalFraming',
};

/// UI-string keys for the field-group labels inside a lens view.
const Map<LensField, String> lensFieldLabelKeys = {
  LensField.figures: 'figures',
  LensField.examFacts: 'examFacts',
  LensField.topicGkFacts: 'lmTopicGk',
  LensField.topicGkIntro: 'lmTopicGk',
  LensField.topicGkDistinctions: 'lmDistinctions',
  LensField.keyPeople: 'keyPeople',
  LensField.institutions: 'lmInstitutions',
  LensField.whatHappened: 'whatHappened',
  LensField.whyItMatters: 'whyItMatters',
  LensField.detail: 'lensDetail',
  LensField.timeline: 'timeline',
  LensField.knowledgeMapNodes: 'lensKnowledgeMap',
  LensField.extraKnowledge: 'lmExtraKnowledge',
  LensField.sources: 'sourcesTitle',
  LensField.relatedStories: 'relatedStories',
};

// ---------------------------------------------------------------------------
// Lens vocabularies — the keywords each lens filters on. English +
// Bengali; a keyword matches a whole word or a word starting with it
// (see [_matchesLens]). Deliberately NOT included: Bengali "কর"
/// (tax) — it is also the verb "to do" ("করে") — and Bengali "আয়"
/// (income) — it opens "আয়োজন" (arrangement). Both would flood
/// unrelated lenses with false positives.
// ---------------------------------------------------------------------------

const Map<StoryLens, List<String>> _lensKeywords = {
  StoryLens.economic: [
    'taka',
    'tk',
    'dollar',
    'percent',
    'price',
    'cost',
    'trade',
    'export',
    'import',
    'tariff',
    'tax',
    'revenue',
    'budget',
    'gdp',
    'growth',
    'inflation',
    'wage',
    'salary',
    'income',
    'job',
    'employment',
    'livelihood',
    'bank',
    'loan',
    'debt',
    'invest',
    'market',
    'econom',
    'remittance',
    'crore',
    'lakh',
    'billion',
    'million',
    'subsidy',
    'fare',
    'fee',
    'fiscal',
    'monetary',
    'reserve',
    'forex',
    'interest',
    'poverty',
    'farm',
    'crop',
    'harvest',
    'fisher',
    'industr',
    'factory',
    'factories',
    'garment',
    'rmg',
    'মূল্য',
    'দাম',
    'বাণিজ্য',
    'রপ্তানি',
    'আমদানি',
    'শুল্ক',
    'বাজেট',
    'মজুরি',
    'বেতন',
    'চাকরি',
    'কর্মসংস্থান',
    'ব্যাংক',
    'ঋণ',
    'বিনিয়োগ',
    'বাজার',
    'অর্থনীতি',
    'মুদ্রাস্ফীতি',
    'কোটি',
    'লাখ',
    'শতাংশ',
    'দারিদ্র্য',
    'কৃষি',
    'ফসল',
    'শিল্প',
    'কারখানা',
    'গার্মেন্ট',
    'সুদ',
    'ভর্তুকি',
    'রাজস্ব',
  ],
  StoryLens.political: [
    'minister',
    'president',
    'government',
    'parliament',
    'election',
    'vote',
    'voter',
    'party',
    'politic',
    'negotiat',
    'diplomat',
    'diplomacy',
    'bilateral',
    'cabinet',
    'opposition',
    'ruling',
    'mayor',
    'chairman',
    'secretary',
    'adviser',
    'advisor',
    'leader',
    'summit',
    'dialogue',
    'talks',
    'policy',
    'governance',
    'democra',
    'protest',
    'strike',
    'মন্ত্রী',
    'প্রধানমন্ত্রী',
    'রাষ্ট্রপতি',
    'সরকার',
    'সংসদ',
    'নির্বাচন',
    'ভোট',
    'দল',
    'রাজনীতি',
    'রাজনৈতিক',
    'আলোচনা',
    'কূটনীতি',
    'দ্বিপক্ষীয়',
    'মন্ত্রিসভা',
    'বিরোধী',
    'নেতা',
    'সম্মেলন',
    'সংলাপ',
    'নীতি',
    'গণতন্ত্র',
    'বিক্ষোভ',
    'ধর্মঘট',
  ],
  StoryLens.legal: [
    'treaty',
    'law',
    'court',
    'high court',
    'act',
    'constitution',
    'article',
    'clause',
    'legal',
    'justice',
    'judge',
    'tribunal',
    'supreme',
    'verdict',
    'ruling',
    'ordinance',
    'regulation',
    'rights',
    'amendment',
    'agreement',
    'convention',
    'protocol',
    'extradition',
    'চুক্তি',
    'আইন',
    'আদালত',
    'সংবিধান',
    'ধারা',
    'বিচার',
    'বিচারক',
    'ট্রাইব্যুনাল',
    'হাইকোর্ট',
    'সুপ্রিম',
    'রায়',
    'অধ্যাদেশ',
    'বিধি',
    'অধিকার',
    'সংশোধনী',
    'প্রত্যর্পণ',
  ],
  StoryLens.environmental: [
    'river',
    'water',
    'flood',
    'climate',
    'environment',
    'ecolog',
    'pollution',
    'forest',
    'wildlife',
    'species',
    'cyclone',
    'storm',
    'rain',
    'drought',
    'sea',
    'ocean',
    'coast',
    'air',
    'emission',
    'carbon',
    'glacier',
    'soil',
    'biodivers',
    'conservation',
    'waste',
    'plastic',
    'renewable',
    'solar',
    'নদী',
    'পানি',
    'বন্যা',
    'জলবায়ু',
    'পরিবেশ',
    'দূষণ',
    'বন',
    'বন্যপ্রাণী',
    'ঘূর্ণিঝড়',
    'ঝড়',
    'বৃষ্টি',
    'খরা',
    'সাগর',
    'সমুদ্র',
    'উপকূল',
    'বায়ু',
    'কার্বন',
    'মাটি',
    'জীববৈচিত্র্য',
    'সংরক্ষণ',
    'বর্জ্য',
    'প্লাস্টিক',
    'নবায়নযোগ্য',
    'সৌর',
  ],
  StoryLens.human: [
    'people',
    'worker',
    'famil',
    'children',
    'women',
    'farmer',
    'patient',
    'student',
    'communit',
    'village',
    'lives',
    'death',
    'died',
    'killed',
    'affected',
    'livelihood',
    'resident',
    'citizen',
    'child',
    'mother',
    'manush',
    'মানুষ',
    'শ্রমিক',
    'পরিবার',
    'শিশু',
    'নারী',
    'কৃষক',
    'রোগী',
    'শিক্ষার্থী',
    'সম্প্রদায়',
    'গ্রাম',
    'মৃত্যু',
    'নিহত',
    'ক্ষতিগ্রস্ত',
    'জীবিকা',
    'বাসিন্দা',
    'নাগরিক',
    'মা',
  ],
  StoryLens.international: [
    'united nations',
    'world bank',
    'world health',
    'imf',
    'wto',
    'unesco',
    'unicef',
    'international',
    'foreign',
    'global',
    'bilateral',
    'embassy',
    'ambassador',
    'treaty',
    'জাতিসংঘ',
    'বিশ্বব্যাংক',
    'আন্তর্জাতিক',
    'বৈদেশিক',
    'বিশ্ব',
    'দূতাবাস',
    'রাষ্ট্রদূত',
    'চুক্তি',
  ],
  StoryLens.historical: [
    'history',
    'historical',
    'founded',
    'established',
    'since',
    'origin',
    'background',
    'past',
    'centur',
    'decade',
    '1971',
    'independence',
    'ইতিহাস',
    'ঐতিহাসিক',
    'প্রতিষ্ঠিত',
    'প্রতিষ্ঠা',
    'উৎপত্তি',
    'পটভূমি',
    'অতীত',
    'স্বাধীনতা',
  ],
  StoryLens.technological: [
    'technolog',
    'digital',
    'internet',
    'software',
    'app',
    'artificial intelligence',
    'satellite',
    'rocket',
    'space',
    'computer',
    'ict',
    'cyber',
    'data',
    'network',
    'infrastructure',
    'bridge',
    'dam',
    'power plant',
    'grid',
    'broadband',
    'mobile',
    'chip',
    'semiconductor',
    'drone',
    'robot',
    'প্রযুক্তি',
    'ডিজিটাল',
    'ইন্টারনেট',
    'সফটওয়্যার',
    'অ্যাপ',
    'কৃত্রিম বুদ্ধিমত্তা',
    'স্যাটেলাইট',
    'মহাকাশ',
    'কম্পিউটার',
    'সাইবার',
    'তথ্য',
    'নেটওয়ার্ক',
    'অবকাঠামো',
    'সেতু',
    'বাঁধ',
    'বিদ্যুৎ',
    'মোবাইল',
    'চিপ',
    'ড্রোন',
    'রোবট',
  ],
};

/// Keywords that match whole words ONLY — prefix matching would
/// misfire ("act" in "action", "dam" in "damage", "sea" in "season",
/// "rain" in "training", "app" in "apple", "air" in "aircraft").
const Set<String> _exactOnlyKeywords = {
  'act',
  'air',
  'app',
  'dam',
  'sea',
  'rain',
};

/// Bangladeshi publications (from the bundled editions' own source
/// lists). Anything else counts as a foreign source for the
/// international lens. Matching is "publication contains this name",
/// so "Prothom Alo Bangla" and "bdnews24.com" are covered by their
/// base names, and "MSN / UNB" counts as Bangladeshi because UNB is
/// the reporting source.
const List<String> _bangladeshiPublications = [
  'business standard',
  'daily star',
  'prothom alo',
  'financial express',
  'bdnews24',
  'dhaka tribune',
  'daily observer',
  'unb',
  'bangladesh sangbad',
  'united news of bangladesh',
  'daily sun',
  'daily inqilab',
  'daily times of bangladesh',
  'ittefaq',
  'jugantor',
  'kaler kantho',
  'samakal',
  'daily janakantha',
];

/// One item of a lens view: a verbatim piece of the story, traced to
/// the field it came from. [text] (plus [label] when present) is
/// copied from the story — never written by this file. [relatedStory]
/// is set only for [LensField.relatedStories] items, so the widget can
/// offer the tap-through the coordinator wires.
class LensItem {
  final LensField field;
  final String? label;
  final String text;
  final String? sourceName;
  final String? sourceUrl;
  final StoryRef? relatedStory;

  const LensItem({
    required this.field,
    this.label,
    required this.text,
    this.sourceName,
    this.sourceUrl,
    this.relatedStory,
  });

  /// Normalised text for deduplication: lowercased, whitespace
  /// collapsed. Two fields carrying the same sentence collapse to one
  /// item in a lens view.
  String get dedupKey =>
      text.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// One lens's view of one story: the lens plus its items, grouped by
/// field in [lensFields] order. Empty when the story carries nothing
/// for the lens — [lensSection] then returns null and the lens is not
/// offered at all.
class LensSection {
  final StoryLens lens;
  final List<LensItem> items;

  const LensSection({required this.lens, required this.items});

  /// Items of one field, in story order. Empty when the lens draws
  /// nothing from that field for this story.
  List<LensItem> itemsFor(LensField field) =>
      items.where((i) => i.field == field).toList();

  /// The fields (in [lensFields] order) this section actually draws
  /// on — the group headings the widget renders.
  List<LensField> get fieldsPresent {
    final out = <LensField>[];
    for (final field in lensFields[lens]!) {
      if (items.any((i) => i.field == field)) out.add(field);
    }
    return out;
  }
}

// ---------------------------------------------------------------------------
// Matching
// ---------------------------------------------------------------------------

final RegExp _wordPattern = RegExp('[A-Za-z\u0980-\u09FF0-9]+');

List<String> _tokens(String text) =>
    _wordPattern.allMatches(text.toLowerCase()).map((m) => m.group(0)!).toList();

/// True when [text] is about [lens]: any of the lens's keywords
/// matches a word of the text (whole word, or word starting with the
/// keyword when the keyword is at least 3 characters and not in
/// [_exactOnlyKeywords]); multi-word keywords match as phrases.
/// The economic lens also matches a bare money sign: a figure carrying
/// "%" or "$" is money content even without a money word.
bool matchesLens(String text, StoryLens lens) {
  final lower = text.toLowerCase();
  if (lens == StoryLens.economic &&
      (lower.contains('%') || lower.contains(r'$'))) {
    return true;
  }
  final tokens = _tokens(text);
  for (final keyword in _lensKeywords[lens]!) {
    if (keyword.contains(' ')) {
      if (lower.contains(keyword)) return true;
      continue;
    }
    for (final token in tokens) {
      if (token == keyword) return true;
      if (keyword.length >= 3 &&
          !_exactOnlyKeywords.contains(keyword) &&
          token.startsWith(keyword)) {
        return true;
      }
    }
  }
  return false;
}

/// True when [publication] is a Bangladeshi outlet (see
/// [_bangladeshiPublications]). Anything else is a foreign source.
bool isBangladeshiPublication(String publication) {
  final lower = publication.toLowerCase();
  return _bangladeshiPublications.any(lower.contains);
}

// ---------------------------------------------------------------------------
// Field extraction (raw items, before lens filtering)
// ---------------------------------------------------------------------------

List<LensItem> _fieldItems(
  Story story,
  LensField field,
  List<StoryRef> relatedStories,
) {
  final lm = story.learningModule;
  final gk = lm?.topicGk;
  switch (field) {
    case LensField.figures:
      return [
        for (final item in splitList(story.figures))
          LensItem(field: field, text: item),
      ];
    case LensField.examFacts:
      return [
        for (final item in splitList(story.examFacts))
          LensItem(field: field, text: item),
      ];
    case LensField.topicGkFacts:
      if (gk == null) return const [];
      final items = <LensItem>[
        for (final fact in gk.facts)
          if (fact.value.trim().isNotEmpty)
            LensItem(
              field: field,
              label: (fact.label ?? '').trim().isEmpty
                  ? null
                  : fact.label!.trim(),
              text: fact.value.trim(),
              sourceName: (fact.source ?? '').trim().isEmpty
                  ? null
                  : fact.source!.trim(),
            ),
        for (final table in gk.tables)
          for (final row in table.rows)
            if (row.value.trim().isNotEmpty)
              LensItem(
                field: field,
                label: (row.label ?? '').trim().isEmpty
                    ? (table.title ?? '').trim().isEmpty
                        ? null
                        : table.title!.trim()
                    : row.label!.trim(),
                text: row.value.trim(),
                sourceName: (row.source ?? '').trim().isEmpty
                    ? null
                    : row.source!.trim(),
              ),
      ];
      return items;
    case LensField.topicGkIntro:
      final intro = (gk?.intro ?? '').trim();
      if (intro.isEmpty) return const [];
      return [LensItem(field: field, text: intro)];
    case LensField.topicGkDistinctions:
      if (gk == null) return const [];
      return [
        for (final d in gk.distinctions)
          if (d.isComparison)
            LensItem(
              field: field,
              text:
                  '${d.a!.trim()} vs ${d.b!.trim()}: ${d.points.map((p) => p.trim()).where((p) => p.isNotEmpty).join('; ')}',
            )
          else if (d.text.trim().isNotEmpty)
            LensItem(
              field: field,
              text: (d.title ?? '').trim().isEmpty
                  ? d.text.trim()
                  : '${d.title!.trim()}: ${d.text.trim()}',
            ),
      ];
    case LensField.keyPeople:
      return [
        for (final item in splitList(story.keyPeople))
          LensItem(field: field, text: item),
      ];
    case LensField.institutions:
      if (lm == null) return const [];
      return [
        for (final inst in lm.institutions)
          if (inst.name.trim().isNotEmpty)
            LensItem(
              field: field,
              label: inst.name.trim(),
              text: (inst.role ?? '').trim().isEmpty
                  ? inst.name.trim()
                  : inst.role!.trim(),
              sourceName: (inst.source ?? '').trim().isEmpty
                  ? null
                  : inst.source!.trim(),
            ),
      ];
    case LensField.whatHappened:
      return [
        for (final item in story.whatHappened)
          if (item.trim().isNotEmpty)
            LensItem(field: field, text: item.trim()),
      ];
    case LensField.whyItMatters:
      final text = (story.whyItMatters ?? '').trim();
      // Template why ("Key fact to remember: <question>") restates
      // a Remember card; it is not human significance (2026-12-23).
      if (text.isEmpty || isTemplateWhy(text)) return const [];
      return [LensItem(field: field, text: text)];
    case LensField.detail:
      final text = (story.detail ?? '').trim();
      if (text.isEmpty) return const [];
      return [LensItem(field: field, text: text)];
    case LensField.timeline:
      return [
        for (final event in story.timeline)
          if ((event.titleEn ?? event.titleBn).trim().isNotEmpty)
            LensItem(
              field: field,
              label: event.date.trim().isEmpty ? null : event.date.trim(),
              text: (event.titleEn ?? event.titleBn).trim(),
            ),
      ];
    case LensField.knowledgeMapNodes:
      final map = story.knowledgeMap;
      if (map == null) return const [];
      return [
        for (final node in map.nodes)
          if ((node.labelEn ?? node.labelBn).trim().isNotEmpty)
            LensItem(
              field: field,
              label: (node.labelEn ?? node.labelBn).trim(),
              text: (node.detailBn ?? '').trim().isEmpty
                  ? (node.labelEn ?? node.labelBn).trim()
                  : node.detailBn!.trim(),
              sourceName: (node.sourceName ?? '').trim().isEmpty
                  ? null
                  : node.sourceName!.trim(),
              sourceUrl: (node.sourceUrl ?? '').trim().isEmpty
                  ? null
                  : node.sourceUrl!.trim(),
            ),
      ];
    case LensField.extraKnowledge:
      if (lm == null) return const [];
      return [
        for (final term in lm.extraKnowledge)
          if (term.term.trim().isNotEmpty)
            LensItem(
              field: field,
              label: term.term.trim(),
              text: (term.meaning ?? '').trim().isEmpty
                  ? term.term.trim()
                  : term.meaning!.trim(),
              sourceName: (term.source ?? '').trim().isEmpty
                  ? null
                  : term.source!.trim(),
            ),
      ];
    case LensField.sources:
      return [
        for (final source in story.sources)
          if (source.publication.trim().isNotEmpty)
            LensItem(
              field: field,
              label: source.publication.trim(),
              text: source.headline.trim().isEmpty
                  ? source.publication.trim()
                  : source.headline.trim(),
              sourceUrl: (source.url ?? '').trim().isEmpty
                  ? null
                  : source.url!.trim(),
            ),
      ];
    case LensField.relatedStories:
      return [
        for (final ref in relatedStories)
          LensItem(
            field: field,
            label: ref.edition.date,
            text: ref.story.headline.trim(),
            relatedStory: ref,
          ),
      ];
  }
}

/// Whether a raw field item qualifies for [lens]. Field-level rules:
/// * [LensField.whyItMatters] and [LensField.timeline] are shown whole
///   when present (they ARE the human significance / the history).
/// * [LensField.sources] counts only foreign publications.
/// * [LensField.relatedStories] counts only "World"-category stories.
/// * Every other field is keyword-filtered against the lens's
///   vocabulary (a knowledge-map node matches on its label + detail).
bool _itemQualifies(LensItem item, StoryLens lens) {
  switch (item.field) {
    case LensField.whyItMatters:
    case LensField.timeline:
      return true;
    case LensField.sources:
      return !isBangladeshiPublication(item.label ?? '');
    case LensField.relatedStories:
      return item.relatedStory?.story.category == 'World';
    case LensField.knowledgeMapNodes:
    case LensField.institutions:
    case LensField.extraKnowledge:
      // Label carries the name; the text may be only the role/meaning.
      return matchesLens('${item.label ?? ''} ${item.text}', lens);
    default:
      return matchesLens(item.text, lens);
  }
}

// ---------------------------------------------------------------------------
// Public API — the coordinator calls these; the widget calls these.
// ---------------------------------------------------------------------------

/// The lens view of [story] under [lens], or null when the story
/// carries nothing for that lens (the lens is then not offered).
/// Every item comes from [lensFields[lens]] and nothing else.
LensSection? lensSection(
  Story story,
  StoryLens lens, {
  List<StoryRef> relatedStories = const [],
}) {
  final seen = <String>{};
  final items = <LensItem>[];
  for (final field in lensFields[lens]!) {
    for (final item in _fieldItems(story, field, relatedStories)) {
      if (!_itemQualifies(item, lens)) continue;
      // One fact, once: the same sentence in two source fields (e.g.
      // figures + exam_facts) is shown a single time.
      if (!seen.add(item.dedupKey)) continue;
      items.add(item);
    }
  }
  if (items.isEmpty) return null;
  return LensSection(lens: lens, items: items);
}

/// The lenses [story] has real material for, in fixed enum order.
/// Empty when the story carries nothing for any lens — the widget then
/// renders nothing and the coordinator hides the section entirely.
/// (In the bundled 26 editions this never happens: every story
/// carries `why_it_matters`, so the human lens is always available.)
List<StoryLens> availableLenses(
  Story story, {
  List<StoryRef> relatedStories = const [],
}) {
  return [
    for (final lens in StoryLens.values)
      if (lensSection(story, lens, relatedStories: relatedStories) != null)
        lens,
  ];
}

/// All available lens sections for [story], keyed by lens.
Map<StoryLens, LensSection> lensSectionsFor(
  Story story, {
  List<StoryRef> relatedStories = const [],
}) {
  final out = <StoryLens, LensSection>{};
  for (final lens in StoryLens.values) {
    final section =
        lensSection(story, lens, relatedStories: relatedStories);
    if (section != null) out[lens] = section;
  }
  return out;
}
