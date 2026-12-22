/// Story detail — Phase 2 redesign (mockup image-6).
///
/// Order, top to bottom: app bar (back, "৩ / ১৪" position, ONE
/// bookmark), meta line (category · Bangla date · source) + importance
/// dots, serif headline, "এক লাইনে", "মনে রাখুন" fact tiles (+ bar
/// chart when 3+ comparable numbers), "কী ঘটেছে" bullets, "কেন
/// গুরুত্বপূর্ণ", "পরীক্ষায় যেভাবে আসে" Q→A, "নিজেকে যাচাই করুন"
/// cloze cards, collapsed "পুরো সারাংশ ও সূত্র দেখুন", bottom bar
/// ("পড়া হয়েছে" + share). Every fact appears once in the display
/// sections; the Q→A and cloze sections test those same facts (that
/// is the mockup's design). Nothing is invented: the sections come
/// from [buildStoryLayout], which derives them mechanically from the
/// story's own fields.
///
/// Style: warm off-white #FBF8F3, near-black text, ONE accent
/// #B3202A for key numbers / answers only. Each section is a
/// different component (tiles, chart, Q→A rows, cloze cards) — no
/// tinted cards with coloured left bars, no red square bullets, no
/// single heading style everywhere. Body Noto Sans Bengali 17sp / 1.75,
/// side padding 20, section gap 30. Dark mode matches the structure.
library;

import '../data/twin_compare.dart';
import '../widgets/compare_view.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../data/claim_anatomy.dart';
import '../data/concept_chains.dart';
import '../data/entity_passports.dart';
import '../data/exam_echo.dart';
import '../data/link_index.dart';
import '../data/memory_bridge.dart';
import '../data/number_ladders.dart';
import '../data/quiz_option_validity.dart';
import '../data/precedent_explorer.dart';
import '../data/sections.dart';
import '../data/story_constellation.dart';
import '../data/story_dna.dart';
import '../data/story_layout.dart';
import '../data/story_lenses.dart';
import '../data/strings.dart';
import '../data/word_index.dart';
import '../models.dart';
import '../widgets/study_session.dart';
import '../services/low_data_service.dart';
import '../services/share_service.dart';
import '../services/tts_service.dart';
import '../state/app_state.dart';
import '../design/banner_art.dart';
import '../widgets/app_links.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/nirjas_header.dart';
import '../widgets/remember_mosaic.dart';
import '../widgets/claim_anatomy_cards.dart';
import '../widgets/concept_chain_section.dart';
import '../widgets/entity_passport_card.dart';
import '../widgets/evidence_drawer.dart';
import '../widgets/exam_echo_chip.dart';
import '../widgets/living_facts_badge.dart';
import '../widgets/memory_bridge_card.dart';
import '../widgets/number_ladder_sheet.dart';
import '../widgets/passport_stamp_book.dart';
import '../widgets/precedent_section.dart';
import '../widgets/story_constellation_view.dart';
import '../widgets/story_dna_sections.dart';
import '../widgets/story_lens_selector.dart';
import '../widgets/story_card.dart';
import 'concept_chain_screen.dart';
import 'event_timeline_screen.dart';
import 'vocabulary_lab_screen.dart';
import 'hub_widgets.dart';
import 'knowledge_data_screen.dart';
import 'learning_module_section.dart';
import 'visual_builder_screen.dart';
import 'written_practice_screen.dart';

/// Layered reading (§4, UI Directions 2026-11-26): one screen,
/// three depths — ৩০ সেকেন্ড / ২ মিনিট / বিস্তারিত — on a single
/// ScrollController so the scroll position is preserved and the
/// extra content animates in (AnimatedSize + AnimatedSwitcher).
/// The old standalone summary-levels screen was folded into
/// this screen (alias removed in M4); there is only one
/// summary system.
enum ReadingDepth { quick, twoMin, deep }

/// Remember Customize deep-link (P3 M4): opens the Visual
/// Builder straight on its Remember (LIMITED) page.
void _openRememberBuilder(BuildContext context, AppState state) {
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) =>
        VisualBuilderScreen(state: state, initialScreen: 'remember'),
  ));
}

class StoryDetailScreen extends StatefulWidget {
  final Edition edition;
  final Story story;
  final AppState state;

  /// Which depth the screen opens on. Detail opens on deep (the
  /// full article, as before); the summary alias opens on twoMin.
  final ReadingDepth initialDepth;

  /// Text-to-speech for audio narration + shadowing. Injectable so
  /// tests can pass a fake; production uses the device engine.
  final WordTts? tts;

  const StoryDetailScreen({
    super.key,
    required this.edition,
    required this.story,
    required this.state,
    this.initialDepth = ReadingDepth.deep,
    this.tts,
  });

  @override
  State<StoryDetailScreen> createState() => _StoryDetailScreenState();
}

class _StoryDetailScreenState extends State<StoryDetailScreen> {
  /// Cloze cards whose answer is revealed (per card index).
  final Set<int> _revealed = {};

  /// Collapsed "পুরো সারাংশ ও সূত্র দেখুন" section.
  bool _summaryOpen = false;

  /// Layered reading depth (§4). Phase 3: the depth is NOT local
  /// state any more — it comes from the AppState contract
  /// ([AppState.readingTier], '30s' / '2min' / 'detailed', default
  /// '2min'), so the tier switch remembers the user's last tier
  /// (§7.5). [ReadingDepth] stays as the local mapping enum, and
  /// [StoryDetailScreen.initialDepth] stays for API compatibility
  /// but no longer drives the view.
  ReadingDepth get _depth =>
      _depthForTier(_tierFromContract(_state.readingTier));

  /// AppState contract (implemented in the integration copy):
  /// `state.readingTier` ('30s' / '2min' / 'detailed') and
  /// `state.setReadingTier(String)`.
  NirjasTier _tierFromContract(String tier) => switch (tier) {
        '30s' => NirjasTier.sec30,
        'detailed' => NirjasTier.detailed,
        _ => NirjasTier.min2,
      };

  ReadingDepth _depthForTier(NirjasTier tier) => switch (tier) {
        NirjasTier.sec30 => ReadingDepth.quick,
        NirjasTier.min2 => ReadingDepth.twoMin,
        NirjasTier.detailed => ReadingDepth.deep,
      };

  String _contractStringForTier(NirjasTier tier) => switch (tier) {
        NirjasTier.sec30 => '30s',
        NirjasTier.min2 => '2min',
        NirjasTier.detailed => 'detailed',
      };

  /// "Explain simply" layer (§4): short Bengali paragraphs built
  /// ONLY from the story's own summary/facts, shown in a clearly
  /// labelled card — never replacing the source text.
  bool _explainSimply = false;

  /// Reading progress (0..1) drawn as a thin line under the app bar.
  final ScrollController _scroll = ScrollController();
  final ValueNotifier<double> _progress = ValueNotifier<double>(0);

  /// Low-data mode (Addendum §8): when on, banner images never
  /// load — the typographic banner is shown instead. Loaded once
  /// in initState from LowDataService.
  bool _lowData = false;

  /// Low-data tap-to-load (2026-12-21): the reader explicitly asked
  /// for this story's banner image despite low-data mode.
  bool _bannerLoadRequested = false;

  /// Past-paper links for the "Exam relevance" badge: how many
  /// questions in assets/past-paper-bank.json are actually linked
  /// to this story's topic AND carry a verified source URL. The
  /// bank is currently empty, so this is 0 — the badge then falls
  /// back to the syllabus topic + marks bucket reason, never an
  /// invented link count.
  int _pastPaperLinks = 0;

  /// Past-paper bank questions (assets/past-paper-bank.json) for
  /// the Exam Echo chip. The bank is currently empty, so the chip
  /// honestly says "not enough past papers yet" — never a count.
  List<PastPaperQuestion> _echoQuestions = const [];

  /// Past-paper questions genuinely linked to this story (same
  /// rule as [_pastPaperLinksStory]). The Exam Question Spotlight
  /// badge renders ONLY from this list — empty today, so no badge.
  List<PastPaperQuestion> _linkedPastPapers = const [];

  /// Audio narration (redesign 2026-11-27): the device TTS engine,
  /// same mechanism as the word speaker. No plugin, no audio files.
  late final WordTts _tts = widget.tts ?? DeviceWordTts();
  bool _narrationPlaying = false;

  /// §13.7: the narration control is shown only while narration is
  /// known to work. There is no pre-flight availability signal on
  /// [WordTts] (speak returns false when the engine is missing), so
  /// the first failed speak hides the control instead of showing an
  /// "unavailable" message. Never advertise a feature that does not
  /// work.
  bool _audioAvailable = true;

  /// Parallel bilingual reading mode (redesign): EN + BN side by
  /// side instead of the single-language depth view.
  bool _parallel = false;

  /// One cross-edition link index for this screen (Rudro 2026-11-26
  /// 23:23: 'Make our app linked'). Built once from the loaded
  /// editions; words, people, places, topics and related stories
  /// all resolve through it, and only a hit ever renders as a link.
  late final LinkIndex _linkIndex = LinkIndex.fromEditions(_state.editions);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    LowDataService.instance.notifier.addListener(_onLowDataChanged);
    _loadCapsuleSupport();
  }

  Future<void> _loadCapsuleSupport() async {
    var lowData = false;
    var links = 0;
    try {
      await LowDataService.instance.init();
      lowData = LowDataService.instance.isLowData;
    } catch (_) {
      lowData = false;
    }
    try {
      final raw = await rootBundle.loadString('assets/past-paper-bank.json');
      final data = jsonDecode(raw);
      final list = data is Map<String, dynamic> ? data['questions'] : null;
      if (list is List) {
        final linked = <PastPaperQuestion>[];
        for (final item in list) {
          final q = item is Map<String, dynamic>
              ? PastPaperQuestion.fromJson(item)
              : item is Map
                  ? PastPaperQuestion.fromJson(Map<String, dynamic>.from(item))
                  : null;
          if (q != null && _pastPaperLinksStory(q)) {
            links++;
            linked.add(q);
          }
        }
        _linkedPastPapers = linked;
      }
    } catch (_) {
      links = 0;
      _linkedPastPapers = const [];
    }
    try {
      _echoQuestions = await loadPastPaperBank();
    } catch (_) {
      _echoQuestions = const [];
    }
    if (!mounted) return;
    setState(() {
      _lowData = lowData;
      _pastPaperLinks = links;
    });
  }

  /// True when a past-paper question is really linked to this
  /// story: its subject matches the story's syllabus topic or
  /// category, AND it carries a verified source URL. A question
  /// without a source URL never counts.
  bool _pastPaperLinksStory(PastPaperQuestion q) {
    if (q.sourceUrl == null || q.sourceUrl!.trim().isEmpty) return false;
    final topic = _story.syllabusTopic?.toLowerCase() ?? '';
    final subject = q.subject.toLowerCase();
    if (topic.isNotEmpty &&
        (subject.contains(topic) || topic.contains(subject))) {
      return true;
    }
    final category = _story.category.toLowerCase();
    return subject.contains(category) || category.contains(subject);
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final max = _scroll.position.maxScrollExtent;
    _progress.value = max <= 0 ? 0 : (_scroll.offset / max).clamp(0.0, 1.0);
  }

  void _onLowDataChanged() {
    if (!mounted) return;
    setState(() {
      _lowData = LowDataService.instance.isLowData;
      if (_lowData) _bannerLoadRequested = false;
    });
  }

  @override
  void dispose() {
    LowDataService.instance.notifier.removeListener(_onLowDataChanged);
    // Audio narration stops when the user leaves the story.
    unawaited(_tts.stop());
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _progress.dispose();
    super.dispose();
  }

  /// The banner image failed to load (offline, or the publisher's
  /// server did not answer): the typographic banner takes over.
  bool _bannerImageFailed = false;

  /// True when the banner is the typographic hero (no image URL, or
  /// the image failed, or low-data mode is on): the headline lives
  /// INSIDE the banner, so the standalone headline below is skipped
  /// — the headline renders exactly once in every state.
  bool get _showTypographicBanner =>
      (_lowData && !_bannerLoadRequested) ||
      _story.bannerImageUrl == null ||
      _bannerImageFailed;

  /// Placeholder strip offered instead of auto-loading the image.
  bool get _offerBannerTapToLoad =>
      _lowData && !_bannerLoadRequested && _story.bannerImageUrl != null;

  Story get _story => widget.story;
  Edition get _edition => widget.edition;
  AppState get _state => widget.state;

  String get _heroTag => 'headline-${_edition.date}-${_story.id}';

  /// Tap handler for a linked word inside story text: the
  /// tap-a-word popover (redesign 2026-11-27) — IPA only when the
  /// entry has one, Bengali meaning, definition, example, synonyms
  /// — with a tap-through to the full word detail page. A word with
  /// no entry is not tappable (the linker only links entries).
  void _onWordTap(WordIndexEntry entry) {
    final word = entry.word;
    final lang = _state.lang;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        bottom: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.s16,
              AppSpacing.screen, AppSpacing.s24),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  word.headword,
                  style: AppType.rowHeadline.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness)),
                ),
                const SizedBox(height: AppSpacing.s4),
                // IPA only when the data has it — never invented
                // (the known empty-phonetics gap).
                if ((word.ipa ?? '').trim().isNotEmpty)
                  Text(
                    '/${word.ipa!.trim()}/',
                    style: AppType.rowSummary.copyWith(
                        color: AppColors.secondaryFor(
                      Theme.of(sheetContext).brightness,
                    )),
                  )
                else
                  Text(
                    _state.t('storyNoIpa'),
                    style: AppType.caption.copyWith(
                        color: AppColors.secondaryFor(
                      Theme.of(sheetContext).brightness,
                    )),
                  ),
                const SizedBox(height: AppSpacing.s12),
                if ((word.partOfSpeech ?? '').trim().isNotEmpty)
                  _WordPopoverRow(
                    label: lang == 'bn' ? 'পদ' : 'Part of speech',
                    value: word.partOfSpeech!.trim(),
                  ),
                if ((word.banglaMeaning ?? '').trim().isNotEmpty)
                  _WordPopoverRow(
                    label: lang == 'bn' ? 'বাংলা অর্থ' : 'Bengali meaning',
                    value: word.banglaMeaning!.trim(),
                  ),
                if ((word.englishDefinition ?? '').trim().isNotEmpty)
                  _WordPopoverRow(
                    label: lang == 'bn' ? 'সংজ্ঞা' : 'Definition',
                    value: word.englishDefinition!.trim(),
                  ),
                if ((word.example ?? '').trim().isNotEmpty)
                  _WordPopoverRow(
                    label: lang == 'bn' ? 'উদাহরণ' : 'Example',
                    value: word.example!.trim(),
                  ),
                if ((word.synonymsRaw ?? '').trim().isNotEmpty)
                  _WordPopoverRow(
                    label: lang == 'bn' ? 'সমার্থক' : 'Synonyms',
                    value: word.synonymsRaw!.trim(),
                  ),
                if ((word.bcsRelevance ?? '').trim().isNotEmpty)
                  _WordPopoverRow(
                    label: lang == 'bn' ? 'পরীক্ষায়' : 'In exams',
                    value: word.bcsRelevance!.trim(),
                  ),
                const SizedBox(height: AppSpacing.s12),
                NirjasButton(
                  label: _state.t('storyWordDetail'),
                  variant: NirjasButtonVariant.secondary,
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    pushWordDetailOnce(context, _state, entry);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Audio narration text: the article's own text. Duration is an
  /// estimate from word count at ~150 wpm, labelled as an estimate.
  String get _narrationText => articleTextFor(_story);

  String _estimateDuration(String text) {
    final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    final seconds = (words / 150 * 60).round();
    final minutes = seconds ~/ 60;
    final rest = seconds % 60;
    return '$minutes:${rest.toString().padLeft(2, '0')}';
  }

  Future<void> _toggleNarration() async {
    if (_narrationPlaying) {
      await _tts.stop();
      if (mounted) setState(() => _narrationPlaying = false);
      return;
    }
    await _tts.stop();
    final ok = await _tts.speak(_narrationText);
    if (!mounted) return;
    if (!ok) {
      // §13.7: narration is unavailable on this device — hide the
      // control instead of advertising it and then apologising.
      // No snackbar, no "unavailable" message.
      setState(() => _audioAvailable = false);
      return;
    }
    setState(() => _narrationPlaying = true);
  }

  /// The bottom cluster (redesign 2026-11-27): précis (the story's
  /// own news_summary, never labelled AI-written) + key exam
  /// takeaways (EN key facts + BN verified facts only) + exam
  /// spotlight (only with a real linked past-paper question) +
  /// comprehension check (one of the story's own MCQs) + cloze
  /// reading mode + listen-and-repeat shadowing (no score) +
  /// practice-words / next-story buttons. Rendered in the deep
  /// layer and behind one disclosure in the short layers.
  List<Widget> _bottomCluster(BuildContext context, StoryLayout layout) {
    final story = _story;
    final lang = _state.lang;
    final newsLang = _state.newsLang;
    final module = story.learningModule;
    final out = <Widget>[];
    // Précis — the story's OWN news_summary.
    final precis = module?.newsSummary;
    if (precis != null && precis.trim().isNotEmpty) {
      out.add(const SizedBox(height: AppSpacing.sectionGap));
      out.add(StorySectionHeading(title: _state.t('storyPrecis')));
      out.add(const SizedBox(height: AppSpacing.s8));
      out.add(Text(
        storyDigits(precis.trim(), newsLang),
        textAlign: TextAlign.justify,
        style: AppType.storyBody.copyWith(
          color: AppColors.inkFor(Theme.of(context).brightness),
        ),
      ));
      out.add(const SizedBox(height: AppSpacing.s8));
      out.add(Text(
        _state.t('storyPrecisNote'),
        style: AppType.meta.copyWith(
            color: AppColors.secondaryFor(Theme.of(context).brightness)),
      ));
    }
    // Key Exam Takeaways — EN key facts + BN verified facts.
    final enFacts = story.keyFactsIn('en');
    final bnFacts = module?.verifiedFacts ?? const [];
    if (enFacts.isNotEmpty || bnFacts.isNotEmpty) {
      out.add(const SizedBox(height: AppSpacing.sectionGap));
      out.add(StorySectionHeading(title: _state.t('storyTakeaways')));
      out.add(const SizedBox(height: AppSpacing.s8));
      out.add(Text(
        // Bengali digits in Bengali mode (phase4, 2026-11-27):
        // '৪টি মূল তথ্য ও ৬টি যাচাইকৃত তথ্য', not '4টি' / '6টি'.
        _state
            .t('storyTakeawaysShort')
            .replaceAll('{n}', storyDigits('${enFacts.length}', lang))
            .replaceAll('{m}', storyDigits('${bnFacts.length}', lang)),
        style: AppType.meta.copyWith(
            color: AppColors.secondaryFor(Theme.of(context).brightness)),
      ));
      out.add(const SizedBox(height: AppSpacing.s12));
      if (enFacts.isNotEmpty) {
        out.add(Text(
          'English',
          style: AppType.caption.copyWith(
              color: AppColors.secondaryFor(Theme.of(context).brightness),
              fontWeight: FontWeight.w800),
        ));
        out.add(const SizedBox(height: AppSpacing.s8));
        for (var i = 0; i < enFacts.length && i < 3; i++) {
          final f = enFacts[i];
          out.add(_TakeawayRow(
            number: i + 1,
            title: f.label,
            value: f.value,
            lang: newsLang,
          ));
        }
      }
      if (bnFacts.isNotEmpty) {
        out.add(const SizedBox(height: AppSpacing.s12));
        out.add(Text(
          'বাংলা',
          style: AppType.caption.copyWith(
              color: AppColors.secondaryFor(Theme.of(context).brightness),
              fontWeight: FontWeight.w800),
        ));
        out.add(const SizedBox(height: AppSpacing.s8));
        for (var i = 0; i < bnFacts.length && i < 3; i++) {
          final f = bnFacts[i];
          out.add(_TakeawayRow(
            number: i + 1,
            title: f.label ?? '',
            value: f.value,
            lang: newsLang,
          ));
        }
      }
    }
    // Exam Question Spotlight — ONLY with a real linked question.
    // The bank is empty today, so this renders nothing.
    if (_linkedPastPapers.isNotEmpty) {
      final q = _linkedPastPapers.first;
      out.add(const SizedBox(height: AppSpacing.sectionGap));
      out.add(StorySectionHeading(title: _state.t('storySpotlight')));
      out.add(const SizedBox(height: AppSpacing.s8));
      out.add(Text(
        '${q.exam} ${q.year} • ${q.subject}',
        style: AppType.bodySmall.copyWith(
            color: AppColors.inkFor(Theme.of(context).brightness),
            fontWeight: FontWeight.w800),
      ));
      out.add(const SizedBox(height: AppSpacing.s4));
      out.add(Text(
        q.questionBn,
        textAlign: TextAlign.justify,
        style: AppType.storyBody.copyWith(
          color: AppColors.inkFor(Theme.of(context).brightness),
        ),
      ));
    }
    // Comprehension Check — the FIRST of the story's own MCQs.
    // Labels are always A/B/C/D in order (LmMcq.optionKeys), with
    // exactly one correct answer (the data guarantees it; the
    // merge test proves it bundle-wide).
    LmMcq? check;
    if (module != null) {
      for (final m in module.mcqPractice) {
        if (m.question.trim().isNotEmpty &&
            isValidQuizOptions(
              [for (final k in m.optionKeys) m.options[k] ?? ''],
              m.optionKeys.indexOf(m.correct),
            )) {
          check = m;
          break;
        }
      }
    }
    if (check != null) {
      out.add(const SizedBox(height: AppSpacing.sectionGap));
      out.add(_ComprehensionCheck(mcq: check, lang: lang));
    }
    // Cloze Reading Mode — the story's own recall cards.
    final recallCards = story.recallCardsIn(newsLang);
    if (recallCards.isNotEmpty) {
      out.add(const SizedBox(height: AppSpacing.sectionGap));
      out.add(_ClozeModeSection(
        story: story,
        state: _state,
        linkIndex: _linkIndex,
      ));
    }
    // Listen-and-repeat shadowing — device TTS model audio, the
    // reader repeats aloud and ticks it off. NO score, ever.
    out.add(const SizedBox(height: AppSpacing.sectionGap));
    out.add(_ShadowingCard(story: story, tts: _tts, state: _state));
    // Practice words + next story. (These buttons did not exist on
    // the story page before the redesign — built as the minimal
    // entry points the redesign brief describes.)
    out.add(const SizedBox(height: AppSpacing.sectionGap));
    out.add(_BottomActionsRow(
      state: _state,
      edition: _edition,
      story: story,
    ));
    return out;
  }

  /// Related stories for this story (Rudro 2026-11-26 23:23):
  /// other stories sharing its topic, people or places, across all
  /// dates, newest first, cap 5. The current story is never in its
  /// own list. Empty when nothing else shares anything — the caller
  /// then renders nothing, never an empty section.
  List<StoryRef> _relatedStories() {
    final selfKey = '${_edition.date}:${_story.id}';
    final seen = <String>{};
    final out = <StoryRef>[];
    void add(List<StoryRef> list) {
      for (final ref in list) {
        if (ref.key == selfKey) continue;
        if (seen.add(ref.key)) out.add(ref);
      }
    }

    add(_linkIndex.storiesForCategory(_story.category));
    for (final person in LinkIndex.peopleOf(_story)) {
      add(_linkIndex.storiesForPerson(person));
    }
    for (final event in _story.timeline) {
      for (final place in event.places) {
        add(_linkIndex.storiesForPlace(place));
      }
    }
    return out.length > 5 ? out.sublist(0, 5) : out;
  }

  /// People named in this story who have at least one OTHER story
  /// somewhere (a name with no other story is not a link), newest
  /// first, cap 6, deduped. Places the same way.
  List<String> _mentionedPeople() {
    final selfKey = '${_edition.date}:${_story.id}';
    final out = <String>[];
    for (final person in LinkIndex.peopleOf(_story)) {
      final others =
          _linkIndex.storiesForPerson(person).where((r) => r.key != selfKey);
      if (others.isNotEmpty && !out.contains(person)) out.add(person);
      if (out.length >= 6) break;
    }
    return out;
  }

  List<String> _mentionedPlaces() {
    final selfKey = '${_edition.date}:${_story.id}';
    final out = <String>[];
    for (final event in _story.timeline) {
      for (final place in event.places) {
        final others =
            _linkIndex.storiesForPlace(place).where((r) => r.key != selfKey);
        if (others.isNotEmpty && !out.contains(place)) out.add(place);
        if (out.length >= 6) break;
      }
      if (out.length >= 6) break;
    }
    return out;
  }

  /// Opens the topic's stories across all editions, newest first
  /// (the current story excluded). Never pushed when the topic has
  /// nothing else — the category is then plain text, not a link.
  void _openTopicStories() {
    final section = sectionFor(_story.category);
    final refs = _linkIndex
        .storiesForCategory(_story.category)
        .where((r) => r.key != '${_edition.date}:${_story.id}')
        .toList();
    if (refs.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _TopicStoriesScreen(
          state: _state,
          section: section,
          lang: _state.lang,
          refs: refs,
        ),
      ),
    );
  }

  /// True when the topic has at least one story besides this one —
  /// the category is only shown as a link then.
  bool _topicHasOthers() => _linkIndex
      .storiesForCategory(_story.category)
      .any((r) => r.key != '${_edition.date}:${_story.id}');

  /// The related-stories section: headline + date rows, teal link
  /// cue, tap opens that story (never the page already open — back
  /// always returns). Empty → nothing, never an empty section.
  Widget _relatedStoriesSection(Color ink, String lang) {
    final refs = _relatedStories();
    if (refs.isEmpty) return const SizedBox.shrink();
    final secondary = AppColors.secondaryFor(Theme.of(context).brightness);
    final link = AppColors.storyAccentFor(Theme.of(context).brightness);
    return Column(
      // Keyed so tests can scope to THIS related-stories section:
      // the DNA block and the concept chain render the same
      // 'সম্পর্কিত খবর' heading for their own lists.
      key: const ValueKey('related-stories-section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpacing.sectionGap),
        StorySectionHeading(title: _state.t('relatedStories')),
        const SizedBox(height: AppSpacing.s12),
        for (var i = 0; i < refs.length; i++) ...[
          InkWell(
            onTap: () => pushStoryOnce(
              context,
              _state,
              refs[i],
              currentEdition: _edition,
              currentStory: _story,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          refs[i].story.headlineIn(lang),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.rowSummary.copyWith(
                              color: link, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: AppSpacing.s4),
                        Text(
                          storyDigits(
                            formatEditionDate(refs[i].edition.date, lang),
                            lang,
                          ),
                          style: AppType.caption.copyWith(color: secondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s8),
                  Icon(Icons.open_in_new,
                      size: AppIconSizes.inline, color: link),
                ],
              ),
            ),
          ),
          if (i < refs.length - 1) ...[
            const SizedBox(height: AppSpacing.s8),
            Container(
              height: 1,
              color: AppColors.storyHairlineFor(Theme.of(context).brightness),
            ),
            const SizedBox(height: AppSpacing.s8),
          ],
        ],
      ],
    );
  }

  /// Chips for the people + places named in this story that have
  /// other stories (same teal link chip as everywhere else). A tap
  /// opens that person's / place's stories, newest first. Names
  /// with no other story render as plain text — never a dead link.
  /// Empty → nothing.
  Widget _mentionedChips(String lang) {
    final people = _mentionedPeople();
    final places = _mentionedPlaces();
    if (people.isEmpty && places.isEmpty) return const SizedBox.shrink();
    final secondary = AppColors.secondaryFor(Theme.of(context).brightness);
    return Column(
      // Keyed so tests can scope to THESE chips: the DNA
      // "involved" section renders the same person as a chip too.
      key: const ValueKey('mentioned-chips'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpacing.s20),
        Text(
          _state.t('mentionedInStory'),
          style: AppType.caption
              .copyWith(color: secondary, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.s8),
        Wrap(
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s8,
          children: [
            for (final person in people)
              AppLinkChip(
                label: person,
                onTap: () => _openMentionedList(
                  title: person,
                  refs: _linkIndex.storiesForPerson(person),
                ),
              ),
            for (final place in places)
              AppLinkChip(
                label: place,
                onTap: () => _openMentionedList(
                  title: place,
                  refs: _linkIndex.storiesForPlace(place),
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// Opens the stories for one mentioned person / place, newest
  /// first, excluding this story (a person never links to the page
  /// already open).
  void _openMentionedList({
    required String title,
    required List<StoryRef> refs,
  }) {
    final others =
        refs.where((r) => r.key != '${_edition.date}:${_story.id}').toList();
    if (others.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _TopicStoriesScreen(
          state: _state,
          section: title,
          lang: _state.lang,
          refs: others,
          titleOverride: title,
        ),
      ),
    );
  }

  /// Position in the day's edition ("৩ / ১৪"), Bangla digits.
  String _positionText(String lang) {
    final i = _edition.stories.indexWhere((s) => s.id == _story.id);
    final pos = i < 0 ? 1 : i + 1;
    return storyDigits('$pos / ${_edition.stories.length}', lang);
  }

  /// Article date, first ISO date in the raw field, else the edition
  /// date — always rendered as a Bangla date, never raw ISO.
  String _metaDate(String lang) {
    final raw = _story.articleDate ?? '';
    final m = RegExp(r'\d{4}-\d{2}-\d{2}').firstMatch(raw);
    final iso = m?.group(0) ?? _edition.date;
    return storyDigits(formatEditionDate(iso, lang), lang);
  }

  /// Exam Echo topic for this story, by deterministic keywords in
  /// its own headline + summary. No keyword hit → no chip (never a
  /// chip for an unrelated topic). The chip itself still reports
  /// the bank honestly (0 questions → "not enough past papers yet").
  EchoTopic? _echoTopicForStory(Story story) {
    final text = '${story.headline} ${story.summary}'.toLowerCase();
    bool has(List<String> needles) => needles.any(text.contains);
    if (has(['ldc', 'least developed', 'স্বল্পোন্নত'])) {
      return examEchoTopics[0];
    }
    if (has(['constitution', 'সংবিধান'])) return examEchoTopics[4];
    if (has(['garment', 'rmg', 'পোশাক'])) return examEchoTopics[2];
    if (has(['bank', 'ব্যাংক'])) return examEchoTopics[3];
    if (has(['cop', 'climate', 'জলবায়ু'])) return examEchoTopics[1];
    if (has([
      'united nations',
      'জাতিসংঘ',
      'world bank',
      'বিশ্বব্যাংক',
      'imf',
      'আইএমএফ',
    ])) {
      return examEchoTopics[5];
    }
    return null;
  }

  /// A constellation story-target node's [GraphNode.targetId] is
  /// the knowledge-map node id, NOT a story key, so there is no
  /// direct story to open. Resolve by the node's own label against
  /// story headlines in the bundled editions; null when nothing
  /// matches (the caller then leaves the node non-tappable).
  StoryRef? _storyRefForConstellationNode(GraphNode node) {
    final labels = {
      node.labelEn.trim().toLowerCase(),
      node.labelBn.trim().toLowerCase(),
    }..remove('');
    if (labels.isEmpty) return null;
    for (final e in _state.editions) {
      for (final s in e.stories) {
        final heads = {
          s.headline.trim().toLowerCase(),
          (s.bn?.headline ?? '').trim().toLowerCase(),
        }..remove('');
        if (heads.intersection(labels).isNotEmpty) {
          return StoryRef(edition: e, story: s);
        }
      }
    }
    return null;
  }

  void _openPassportSheet(BuildContext context, String passportId) {
    EntityPassport? found;
    for (final p in allEntityPassports) {
      if (p.id == passportId) found = p;
    }
    if (found == null) return;
    final passport = found;
    final newsLang = _state.newsLang;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        top: false,
        bottom: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen,
              AppSpacing.screen, AppSpacing.screen, AppSpacing.s24),
          child: SingleChildScrollView(
            child: EntityPassportCard(
              passport: passport,
              book: sharedStampBook,
              lang: newsLang,
            ),
          ),
        ),
      ),
    );
  }

  /// The wired Story DNA block: DNA sections (chain slot after §3,
  /// Exam Capsule slot after §6) + lens selector + claim anatomy
  /// with tappable sentences + precedents + constellation + Echo
  /// chip + number-ladder chip + entity passport + Living Facts
  /// badges. Built fresh on each call (pure data work); only one
  /// copy is ever mounted at a time (one reading depth is shown).
  /// Phase 3 (§6.2): the Concept Chain + Story Constellation live
  /// in the story's "Connections" accordion. When
  /// [includeConnections] is false (the 30s / 2min disclosures),
  /// the chain slot is empty and the constellation view is skipped
  /// here, and [_connectionsBlock] renders them in their own
  /// accordion instead — never shown twice on one page.
  List<Widget> _dnaBlock(BuildContext context,
      {bool includeConnections = true}) {
    final story = _story;
    final edition = _edition;
    final lang = _state.lang;
    final newsLang = _state.newsLang;
    final dna = StoryDna.fromStory(
      story: story,
      edition: edition,
      linkIndex: _linkIndex,
      ledgerEntries: _state.factLedger,
    );
    final chain = ConceptChainBuilder.buildForStory(
      story,
      edition.date,
      _state.editions,
      index: _linkIndex,
    );
    final chainNames = <String>[
      for (final n in chain?.nodes ?? const <ConceptNode>[]) ...[
        n.nameEn,
        n.nameBn,
      ],
    ];
    final claims = buildClaimAnatomy(
      story,
      unresolved: [for (final q in dna.unresolved) q.sentence],
    );
    final precedentResult = findPrecedents(
      index: _linkIndex,
      editions: _state.editions,
      edition: edition,
      story: story,
    );
    // Event nodes open another story only when a knowledge-map
    // node is named like a related story's headline; otherwise
    // the node stays an event with no target.
    final eventNames = <String>[
      for (final r in dna.related) ...[
        r.story.headline,
        if ((r.story.bn?.headline ?? '').trim().isNotEmpty)
          r.story.bn!.headline!,
      ],
    ];
    final constellation = buildConstellation(
      story,
      chainNodeNames: chainNames,
      eventNodeNames: eventNames,
    );
    final hasResolvableStoryNode = constellation.nodes.any(
      (n) =>
          n.target == GraphNodeTarget.story &&
          _storyRefForConstellationNode(n) != null,
    );
    final articleText = articleTextFor(story);
    final superseded = supersededEntriesForFact(articleText, _state.factLedger);
    EntityPassport? passport;
    for (final item in dna.involved) {
      final p = findPassport(item.label);
      if (p != null) {
        passport = p;
        break;
      }
    }
    final showLadder = articleText.toLowerCase().contains('ldc') ||
        articleText.toLowerCase().contains('least developed') ||
        articleText.contains('স্বল্পোন্নত');
    final echoTopic = _echoTopicForStory(story);
    final echoResult =
        echoTopic == null ? null : computeEcho(echoTopic, _echoQuestions);
    final lenses = availableLenses(story);
    final out = <Widget>[];
    for (final entry in superseded) {
      final replacement = findLivingFactsReplacement(_state.factLedger, entry);
      if (replacement == null) continue;
      out.add(
        LivingFactsBadge(
          oldEntry: entry,
          newEntry: replacement,
          lang: newsLang,
        ),
      );
      out.add(const SizedBox(height: AppSpacing.s20));
    }
    out.add(
      StoryDnaSections(
        dna: dna,
        edition: edition,
        story: story,
        state: _state,
        chainSlot: includeConnections
            ? ConceptChainSection(
                edition: edition,
                story: story,
                state: _state,
                index: _linkIndex,
                allEditions: _state.editions,
                chain: chain,
                onOpenFullChain: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ConceptChainScreen(
                      edition: edition,
                      story: story,
                      state: _state,
                      index: _linkIndex,
                      allEditions: _state.editions,
                      chain: chain,
                    ),
                  ),
                ),
              )
            : const SizedBox.shrink(),
        // The existing Exam Capsule (relevance badge + source line)
        // lives inside the DNA page after §6; the standalone copy
        // that used to sit above the fact tiles is removed.
        capsuleSlot: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ExamRelevanceBadge(
              story: story,
              lang: lang,
              pastPaperLinks: _pastPaperLinks,
            ),
            const SizedBox(height: AppSpacing.s8),
            _SourceVerifiedLine(story: story, lang: newsLang),
          ],
        ),
      ),
    );
    if (lenses.isNotEmpty) {
      out.add(const SizedBox(height: AppSpacing.sectionGap));
      out.add(
        StoryLensView(
          key: ValueKey(story.id),
          story: story,
          lang: newsLang,
          relatedStories: dna.related,
          onRelatedStoryTap: (ref) => pushStoryOnce(
            context,
            _state,
            ref,
            currentEdition: edition,
            currentStory: story,
          ),
        ),
      );
    }
    out.add(const SizedBox(height: AppSpacing.sectionGap));
    out.add(ClaimAnatomySection(claims: claims, lang: newsLang));
    out.add(const SizedBox(height: AppSpacing.s16));
    out.add(
      Text(
        lang == 'bn'
            ? 'বাক্যে চাপ দিন, দাবি দেখুন'
            : 'Tap a sentence to see its claims',
        style: AppType.storySection
            .copyWith(color: AppColors.inkFor(Theme.of(context).brightness)),
      ),
    );
    out.add(const SizedBox(height: AppSpacing.s8));
    out.add(
      ClaimSentenceText(
        text: articleText,
        claims: claims,
        lang: newsLang,
        onSentenceTap: (sentence, matched) => showClaimSentenceSheet(
          context,
          sentence: sentence,
          matchedClaims: matched,
          lang: newsLang,
        ),
      ),
    );
    out.add(const SizedBox(height: AppSpacing.sectionGap));
    out.add(
      PrecedentSection(
        edition: edition,
        story: story,
        state: _state,
        index: _linkIndex,
        allEditions: _state.editions,
        result: precedentResult,
      ),
    );
    if (includeConnections && constellation.hasConstellation) {
      out.add(const SizedBox(height: AppSpacing.sectionGap));
      out.add(
        StoryConstellationView(
          constellation: constellation,
          lang: newsLang,
          onOpenConcept: (_) => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ConceptChainScreen(
                edition: edition,
                story: story,
                state: _state,
                index: _linkIndex,
                allEditions: _state.editions,
                chain: chain,
              ),
            ),
          ),
          onOpenStory: hasResolvableStoryNode
              ? (targetId) {
                  final node = constellation.nodeById(targetId);
                  final ref =
                      node == null ? null : _storyRefForConstellationNode(node);
                  if (ref == null) {
                    NirjasToast.show(
                      context,
                      lang == 'bn'
                          ? 'এই গল্পটি এই সংস্করণগুলোতে পাওয়া যায়নি।'
                          : 'That story is not in these editions.',
                    );
                    return;
                  }
                  pushStoryOnce(
                    context,
                    _state,
                    ref,
                    currentEdition: edition,
                    currentStory: story,
                  );
                }
              : null,
          onOpenPassport: (passportId) =>
              _openPassportSheet(context, passportId),
        ),
      );
    }
    if (echoResult != null) {
      out.add(const SizedBox(height: AppSpacing.sectionGap));
      out.add(ExamEchoChip(result: echoResult, lang: newsLang));
    }
    if (showLadder) {
      out.add(const SizedBox(height: AppSpacing.s20));
      out.add(
        NumberLadderChip(state: _state, ladder: ldcGraduationLadder),
      );
    }
    if (passport != null) {
      out.add(const SizedBox(height: AppSpacing.s20));
      out.add(
        EntityPassportCard(
          passport: passport,
          book: sharedStampBook,
          lang: newsLang,
        ),
      );
    }
    return out;
  }

  /// Phase 3 (§6.2, §9.3): the "Connections" accordion body —
  /// the EXISTING Concept Chain section widget and the EXISTING
  /// Story Constellation view, unchanged, only re-homed. Built from
  /// the same pure builders [_dnaBlock] uses, so the two never drift.
  List<Widget> _connectionsBlock(BuildContext context) {
    final story = _story;
    final edition = _edition;
    final chain = ConceptChainBuilder.buildForStory(
      story,
      edition.date,
      _state.editions,
      index: _linkIndex,
    );
    final chainNames = <String>[
      for (final n in chain?.nodes ?? const <ConceptNode>[]) ...[
        n.nameEn,
        n.nameBn,
      ],
    ];
    final dna = StoryDna.fromStory(
      story: story,
      edition: edition,
      linkIndex: _linkIndex,
      ledgerEntries: _state.factLedger,
    );
    final eventNames = <String>[
      for (final r in dna.related) ...[
        r.story.headline,
        if ((r.story.bn?.headline ?? '').trim().isNotEmpty)
          r.story.bn!.headline!,
      ],
    ];
    final constellation = buildConstellation(
      story,
      chainNodeNames: chainNames,
      eventNodeNames: eventNames,
    );
    final hasResolvableStoryNode = constellation.nodes.any(
      (n) =>
          n.target == GraphNodeTarget.story &&
          _storyRefForConstellationNode(n) != null,
    );
    final lang = _state.lang;
    final newsLang = _state.newsLang;
    final out = <Widget>[
      ConceptChainSection(
        edition: edition,
        story: story,
        state: _state,
        index: _linkIndex,
        allEditions: _state.editions,
        chain: chain,
        onOpenFullChain: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ConceptChainScreen(
              edition: edition,
              story: story,
              state: _state,
              index: _linkIndex,
              allEditions: _state.editions,
              chain: chain,
            ),
          ),
        ),
      ),
    ];
    if (constellation.hasConstellation) {
      out.add(const SizedBox(height: AppSpacing.sectionGap));
      out.add(
        StoryConstellationView(
          constellation: constellation,
          lang: newsLang,
          onOpenConcept: (_) => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ConceptChainScreen(
                edition: edition,
                story: story,
                state: _state,
                index: _linkIndex,
                allEditions: _state.editions,
                chain: chain,
              ),
            ),
          ),
          onOpenStory: hasResolvableStoryNode
              ? (targetId) {
                  final node = constellation.nodeById(targetId);
                  final ref =
                      node == null ? null : _storyRefForConstellationNode(node);
                  if (ref == null) {
                    NirjasToast.show(
                      context,
                      lang == 'bn'
                          ? 'এই গল্পটি এই সংস্করণগুলোতে পাওয়া যায়নি।'
                          : 'That story is not in these editions.',
                    );
                    return;
                  }
                  pushStoryOnce(
                    context,
                    _state,
                    ref,
                    currentEdition: edition,
                    currentStory: story,
                  );
                }
              : null,
          onOpenPassport: (passportId) =>
              _openPassportSheet(context, passportId),
        ),
      );
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final lang = _state.lang;
    final newsLang = _state.newsLang;
    final t = _state.t;
    final story = _story;
    final edition = _edition;
    final layout = buildStoryLayout(story, newsLang);
    final brightness = Theme.of(context).brightness;
    final paper = AppColors.storyPaperFor(brightness);
    final ink = AppColors.inkFor(brightness);
    final accent = AppColors.storyAccentFor(brightness);
    // Text accent (Stage 4 token split): labels, tile values, Q→A
    // answers and cloze text use this, not the fill accent — the
    // fill accent as text is 2.10:1 on the dark story paper.
    final textAccent = AppColors.storyTextAccentFor(brightness);
    final hairline = AppColors.storyHairlineFor(brightness);
    final bookmarked = _state.isStoryBookmarked(edition.date, story.id);
    final read = _state.isStoryRead(edition.date, story.id);
    final section = sectionFor(story.category);

    // Sweep 2026-11-28: at 200% text the word "reviewed" alone is
    // wider than a half-width button's text column, so "Mark as
    // reviewed" broke mid-word ("as revi/ewed") even at 3 lines.
    // Above 1.3x the two bar buttons stack full-width instead, so
    // both labels fit on one line. At 1.0x the side-by-side bar
    // (and the goldens) are unchanged.
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final markButton = NirjasButton(
      label: read ? t('reviewed') : t('markReviewed'),
      variant: NirjasButtonVariant.primary,
      icon: read ? Icons.check : Icons.check_box_outline_blank,
      onPressed: () => _state.toggleStoryRead(edition.date, story.id),
    );
    final shareButton = NirjasButton(
      label: t('share'),
      variant: NirjasButtonVariant.secondary,
      icon: Icons.share_outlined,
      onPressed: () => _shareStory(context),
    );

    // Memory Bridge (merge wiring 2026-11-27): one quiet card
    // when a previously-read related story exists, else null.
    // Never auto-marks this story read — only a tap on "পড়া
    // হয়েছে" does that.
    final bridge = findMemoryBridge(
      index: _linkIndex,
      editions: _state.editions,
      edition: edition,
      story: story,
      readStories: _state.readStories,
      readDates: _state.readDates,
      dismissedBridges: _state.dismissedBridges,
      factLedger: _state.factLedger,
    );

    final sections = <Widget>[
      _MetaLine(
        category: sectionName(section, lang),
        date: _metaDate(newsLang),
        source: story.sourcePublications.isNotEmpty
            ? story.sourcePublications.first
            : null,
        level: story.relevanceLevel,
        lang: lang,
        onCategoryTap: _topicHasOthers() ? _openTopicStories : null,
      ),
      // §9.3: category and source tags under the meta line.
      const SizedBox(height: AppSpacing.s12),
      Wrap(
        spacing: AppSpacing.s8,
        runSpacing: AppSpacing.s8,
        children: [
          NirjasTag(
            label: sectionName(section, lang),
            fill: _categoryFill(section),
          ),
          if (story.sourcePublications.isNotEmpty)
            NirjasTag(label: story.sourcePublications.first),
        ],
      ),
      // With a banner image the headline sits below the meta line,
      // as before. Without one it lives inside the typographic
      // banner above — never in both places.
      if (!_showTypographicBanner) ...[
        const SizedBox(height: AppSpacing.s12),
        Hero(
          tag: _heroTag,
          child: Material(
            type: MaterialType.transparency,
            child: Text(
              story.headlineIn(newsLang),
              style: AppType.displayL.copyWith(color: ink),
            ),
          ),
        ),
      ],
      const SizedBox(height: AppSpacing.sectionGap),
      // The 'এক লাইনে' row is hidden entirely when there is no
      // complete gist to show (an absent row is better than a
      // cut-off fragment — one-liner audit recommendation).
      if (layout.oneLiner.trim().isNotEmpty) ...[
        StoryLabelHeading(label: t('oneLiner')),
        const SizedBox(height: AppSpacing.s8),
        // §9.3 essence block: the one-line takeaway on a sage block.
        NirjasBlock(
          fill: NirjasFill.sage,
          child: Text(
            storyDigits(layout.oneLiner, newsLang),
            textAlign: TextAlign.justify,
            style: AppType.storyOneLiner.copyWith(color: ink),
          ),
        ),
        // §7.4 key-fact stickers: at most three, alternating tilt,
        // from the story's own fact tiles (label + value).
        if (layout.tiles.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s16),
          Wrap(
            spacing: AppSpacing.s12,
            runSpacing: AppSpacing.s12,
            children: [
              for (var i = 0; i < layout.tiles.length && i < 3; i++)
                NirjasSticker(
                  label: storyDigits(
                    _stickerStatement(layout.tiles[i]),
                    newsLang,
                  ),
                  fill: const [
                    NirjasFill.sand,
                    NirjasFill.sky,
                    NirjasFill.blush,
                  ][i],
                  angle: const [-0.05, 0.04, -0.03][i],
                ),
            ],
          ),
        ],
      ],
      // Exam Capsule: the relevance badge + source line now live
      // inside the DNA block (capsuleSlot, after §6) — see
      // _dnaBlock. The evidence button stays here, above the tiles.
      const SizedBox(height: AppSpacing.s20),
      _ViewEvidenceButton(story: story, state: _state),
      _relatedReading(),
      StudySession(
        key: ValueKey('study-${edition.date}-${story.id}-$newsLang'),
        story: story,
        lang: newsLang,
        onMark: (card, remembered) {
          // Practice everywhere (all editions, Rudro 2026-12-19);
          // missed cards persist into revision, মনে ছিল on a
          // previously missed card reschedules/clears it.
          if (remembered) {
            _state.recordMissedStudyCardReview(
              _state.missedStudyCardKey(
                  edition.date, story.id, card.question),
              remembered: true,
            );
          } else {
            _state.recordMissedStudyCard(
              editionDate: edition.date,
              storyId: story.id,
              headline: story.headlineIn(newsLang),
              question: card.question,
              answer: card.answer,
              lang: newsLang,
            );
          }
        },
      ),
      // বিস্তারিত redesign (2026-11-28): the post-lead body is
      // grouped into NirjasAccordion sections — the same component
      // as the 30s / 2min disclosures below, first section open,
      // rest closed. All content is kept, only organised and
      // collapsible; see [_deepSections].
      ..._deepSections(layout, ink, accent, textAccent, hairline),
      const SizedBox(height: AppSpacing.s24),
    ];

    return Scaffold(
      backgroundColor: paper,
      appBar: NirjasAppBar(
        title: _positionText(lang),
        actions: [
          IconButton(
            icon: Icon(
              bookmarked ? Icons.bookmark : Icons.bookmark_border,
              color: bookmarked ? accent : null,
            ),
            tooltip: bookmarked ? t('removeBookmark') : t('bookmark'),
            onPressed: () => _state.toggleStoryBookmark(edition.date, story.id),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          controller: _scroll,
          // §8.4 Compact: AppState contract `state.compactDensity`.
          child: NirjasDensityScope(
            compact: _state.compactDensity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _StoryBanner(
                  story: story,
                  lang: newsLang,
                  state: _state,
                  heroTag: _heroTag,
                  typographic: _showTypographicBanner,
                  offerTapToLoad: _offerBannerTapToLoad,
                  onTapToLoad: () =>
                      setState(() => _bannerLoadRequested = true),
                  onImageError: () {
                    if (!_bannerImageFailed) {
                      setState(() => _bannerImageFailed = true);
                    }
                  },
                ),
                // Reading column: capped at 680px so lines stay readable on
                // tablets and landscape; full width on phones.
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.screen,
                        AppSpacing.screen,
                        AppSpacing.screen,
                        0,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Redesign masthead (2026-11-27): NIRJAS
                          // wordmark (not TDS), the edition line with
                          // the story's real edition date, and the
                          // story's real category as a tag. Cream
                          // paper + serif headline are this page's
                          // existing tokens, in both themes.
                          //
                          // The wordmark is a bare Text with a FIXED
                          // text scaler (1.0): it is a brand mark, like
                          // a logo image, not body copy. A FittedBox
                          // (scaleDown) was tried twice (Wrap, then
                          // Row) and both times rendered the wordmark
                          // as a solid terracotta bar with no letters
                          // — proven in isolation by a probe test that
                          // pumped just this Row (FittedBox 119.3x25,
                          // Text 181.5x38, golden showed the bar).
                          // With the scaler fixed, at 200% text the
                          // 30px face still measures 181.5px, so the
                          // row fits and the tag truncates inside its
                          // share instead of overflowing (the tag is a
                          // pinned one-line component, §7.3; the full
                          // section name is also the banner eyebrow
                          // directly above). The tag gets flex 3 so
                          // the longest section names fit whole at
                          // 100% ("অর্থনীতি ও ব্যাংকিং" needs ~119px).
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Text(
                                'NIRJAS',
                                textScaler: const TextScaler.linear(1.0),
                                style: AppType.mastheadSerif.copyWith(
                                  color: textAccent,
                                ),
                              ),
                              const Spacer(),
                              Flexible(
                                flex: 3,
                                child: NirjasTag(
                                  label: sectionName(section, lang),
                                  fill: _categoryFill(section),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.s4),
                          Text(
                            '${t('storyMastheadEdition')} • ${_metaDate(newsLang)}',
                            style: AppType.caption.copyWith(
                              color: AppColors.secondaryFor(brightness),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.s16),
                          // §7.5 tier switch: one page, three depths.
                          // The value lives in AppState (contract:
                          // `state.readingTier` / `state.setReadingTier`)
                          // so the last tier is remembered. One
                          // ScrollController serves all depths, so
                          // switching keeps the scroll position and
                          // animates the extra content in.
                          NirjasTierSwitch(
                            value: _tierFromContract(_state.readingTier),
                            onChanged: (tier) {
                              _state.setReadingTier(
                                _contractStringForTier(tier),
                              );
                              setState(() {});
                            },
                          ),
                          const SizedBox(height: AppSpacing.s8),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: NirjasChip(
                              label: _explainSimply
                                  ? 'সহজ ব্যাখ্যা লুকান'
                                  : 'সহজ করে বুঝিয়ে দিন',
                              selected: _explainSimply,
                              onSelected: (_) => setState(
                                () => _explainSimply = !_explainSimply,
                              ),
                            ),
                          ),
                          // Memory Bridge: below the headline area,
                          // above the body — only when a read related
                          // story exists; dismissible, on-phone only.
                          if (bridge != null) ...[
                            const SizedBox(height: AppSpacing.s12),
                            MemoryBridgeCard(
                              bridge: bridge,
                              state: _state,
                              onOpenOld: () => pushStoryOnce(
                                context,
                                _state,
                                bridge.oldStory,
                                currentEdition: edition,
                                currentStory: story,
                              ),
                              onDismissed: () => setState(() {}),
                            ),
                          ],
                          // Audio narration (redesign): device TTS,
                          // estimated duration, play/pause; stops on
                          // exit (see dispose). §13.7: the whole block
                          // is hidden when narration is unavailable —
                          // the control never advertises what does not
                          // work. Parallel toggle below it switches
                          // EN/BN side-by-side reading.
                          if (_audioAvailable) ...[
                            const SizedBox(height: AppSpacing.s12),
                            NirjasButton(
                              // Duration through storyDigits: in Bengali
                              // mode '0:58' must render as '০:৫৮'
                              // (phase4, 2026-11-27).
                              label:
                                  '${_narrationPlaying ? t('audioPause') : t('audioListen')} • ${t('audioEstimate').replaceAll('{time}', storyDigits(_estimateDuration(_narrationText), lang))}',
                              variant: NirjasButtonVariant.secondary,
                              icon: _narrationPlaying
                                  ? Icons.pause
                                  : Icons.play_arrow,
                              onPressed: _toggleNarration,
                            ),
                            const SizedBox(height: AppSpacing.s4),
                            Text(
                              t('audioDeviceVoice'),
                              style: AppType.caption.copyWith(
                                color: AppColors.secondaryFor(brightness),
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.s12),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  t('storyParallel'),
                                  style: AppType.bodyStrong.copyWith(
                                    color: ink,
                                  ),
                                ),
                              ),
                              NirjasChip(
                                label: _parallel
                                    ? (lang == 'bn' ? 'চালু' : 'On')
                                    : (lang == 'bn' ? 'বন্ধ' : 'Off'),
                                selected: _parallel,
                                onSelected: (v) =>
                                    setState(() => _parallel = v),
                              ),
                            ],
                          ),
                          if (_explainSimply)
                            _SimpleExplanation(
                              story: story,
                              layout: layout,
                              lang: newsLang,
                            ),
                          const SizedBox(height: AppSpacing.s16),
                          AnimatedSize(
                            duration: AppMotion.fast,
                            curve: AppMotion.curve,
                            child: AnimatedSwitcher(
                              duration: AppMotion.fast,
                              child: _parallel
                                  ? _ParallelReading(
                                      key: const ValueKey('parallel'),
                                      story: story,
                                      state: _state,
                                      linkIndex: _linkIndex,
                                      onWordTap: _onWordTap,
                                    )
                                  : switch (_depth) {
                                      ReadingDepth.quick => _QuickReading(
                                          key: const ValueKey('quick'),
                                          story: story,
                                          layout: layout,
                                          lang: newsLang,
                                          ink: ink,
                                          textAccent: textAccent,
                                          pastPaperLinks: _pastPaperLinks,
                                          state: _state,
                                          // The typographic banner already
                                          // shows the headline; the image
                                          // banner does not.
                                          showHeadline: !_showTypographicBanner,
                                          // ONE article page (Rudro 22:15):
                                          // the full detailed content lives
                                          // on this page below the summary,
                                          // as disclosures (closed by
                                          // default) — never a separate page.
                                          below: _deepDisclosures(layout),
                                        ),
                                      ReadingDepth.twoMin => _TwoMinReading(
                                          key: const ValueKey('twoMin'),
                                          story: story,
                                          layout: layout,
                                          lang: newsLang,
                                          ink: ink,
                                          textAccent: textAccent,
                                          pastPaperLinks: _pastPaperLinks,
                                          state: _state,
                                          // The typographic banner already
                                          // shows the headline; the image
                                          // banner does not.
                                          showHeadline: !_showTypographicBanner,
                                          below: _deepDisclosures(layout),
                                          linkIndex: _linkIndex,
                                          onWordTap: _onWordTap,
                                        ),
                                      ReadingDepth.deep => Column(
                                          key: const ValueKey('deep'),
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: sections,
                                        ),
                                    },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          decoration: BoxDecoration(
            color: paper,
            border: Border(top: BorderSide(color: hairline)),
          ),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.s8,
            AppSpacing.screen,
            AppSpacing.s12,
          ),
          child: largeText
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    markButton,
                    const SizedBox(height: AppSpacing.s8),
                    shareButton,
                  ],
                )
              // No CrossAxisAlignment.stretch here (sweep 2026-11-28):
              // this Row is the Scaffold's bottomNavigationBar, which
              // gets a screen-tall height budget, and the buttons
              // size to minHeight only — stretch makes the Row take
              // the whole budget, the bar fills the screen and the
              // body collapses to zero height (the phase3 30s-tier
              // test then spins forever: no body tap ever lands).
              // Unequal button heights at 200% stay as they were.
              : Row(
                  children: [
                    Expanded(child: markButton),
                    const SizedBox(width: AppSpacing.s8),
                    Expanded(child: shareButton),
                  ],
                ),
        ),
      ),
    );
  }

  /// বিস্তারিত redesign (2026-11-28): the deep layer groups the
  /// post-lead body into clear [NirjasAccordion] sections — the
  /// SAME component as the 30s / 2min disclosures (border + hard
  /// shadow, pressed state drops the shadow), so the two layers
  /// stay consistent. NOTHING is removed: every block the old
  /// expanded layer showed lives in exactly one section, in the
  /// same order — fact tiles + chart, bullets, why it matters,
  /// exam Q→A, self-test cloze, Story DNA, full summary + sources,
  /// see-more links (+ mentioned chips + related stories), learning
  /// module, exam-prep bottom cluster. A section renders only when
  /// it has content (same guards as before); accordion bodies are
  /// built lazily, so a closed section adds no widgets to the tree.
  ///
  /// Default state: the FIRST section that renders is OPEN, the
  /// rest CLOSED — the reader lands on the key facts and opens
  /// what they want. Accordions are INDEPENDENT: opening one never
  /// closes another. The lead (meta, headline, one-liner, evidence
  /// button) stays above the sections, always visible. The full
  /// summary keeps its own controlled accordion ([_FullSummary],
  /// closed by default) instead of being wrapped in a second one.
  List<Widget> _deepSections(
    StoryLayout layout,
    Color ink,
    Color accent,
    Color textAccent,
    Color hairline,
  ) {
    final story = _story;
    final edition = _edition;
    final lang = _state.lang;
    final newsLang = _state.newsLang;
    // First rendered section opens; the flag is consumed once.
    var firstOpen = true;
    NirjasAccordion section({
      required String title,
      required String tag,
      required NirjasFill fill,
      required Widget body,
    }) {
      final open = firstOpen;
      firstOpen = false;
      return NirjasAccordion(
        title: title,
        tag: tag,
        fill: fill,
        initiallyOpen: open,
        body: body,
      );
    }

    final out = <Widget>[const SizedBox(height: AppSpacing.s24)];
    void addSection(Widget w) {
      if (out.length > 1) {
        out.add(const SizedBox(height: AppSpacing.s12));
      }
      out.add(w);
    }

    if (layout.tiles.isNotEmpty) {
      addSection(section(
        title: _state.t('remember'),
        tag: lang == 'bn' ? 'তথ্য' : 'Facts',
        fill: NirjasFill.sage,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RememberSection(
              tiles: layout.tiles,
              lang: newsLang,
              onCustomize: () => _openRememberBuilder(context, _state),
            ),
            if (layout.chart != null) ...[
              const SizedBox(height: AppSpacing.s20),
              _BarChart(chart: layout.chart!, lang: newsLang),
            ],
          ],
        ),
      ));
    }
    if (layout.bullets.isNotEmpty) {
      addSection(section(
        title: _state.t('whatHappened'),
        tag: lang == 'bn' ? 'ঘটনা' : 'Events',
        fill: NirjasFill.sky,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < layout.bullets.length; i++)
              Padding(
                padding: EdgeInsets.only(
                  bottom: i < layout.bullets.length - 1 ? AppSpacing.s8 : 0,
                ),
                child: _LinkedBulletRow(
                  text: layout.bullets[i],
                  lang: newsLang,
                  style: AppType.storyBody.copyWith(color: ink),
                  accent: accent,
                  linkIndex: _linkIndex,
                  onWordTap: _onWordTap,
                ),
              ),
          ],
        ),
      ));
    }
    if (layout.whySentence != null) {
      addSection(section(
        title: _state.t('whyItMatters'),
        tag: lang == 'bn' ? 'গুরুত্ব' : 'Why',
        fill: NirjasFill.sand,
        body: Text(
          storyDigits(layout.whySentence!, newsLang),
          textAlign: TextAlign.justify,
          style: AppType.storyBody.copyWith(color: ink),
        ),
      ));
    }
    if (layout.qa.isNotEmpty) {
      addSection(section(
        title: _state.t('examAppearance'),
        tag: 'BCS',
        fill: NirjasFill.blush,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < layout.qa.length; i++) ...[
              _QaRow(
                  pair: layout.qa[i],
                  lang: newsLang,
                  ink: ink,
                  accent: textAccent),
              if (i < layout.qa.length - 1) ...[
                const SizedBox(height: AppSpacing.s12),
                Container(height: 1, color: hairline),
                const SizedBox(height: AppSpacing.s12),
              ],
            ],
          ],
        ),
      ));
    }
    if (layout.cloze.isNotEmpty) {
      addSection(section(
        title: _state.t('selfTest'),
        tag: lang == 'bn' ? 'যাচাই' : 'Check',
        fill: NirjasFill.sand,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < layout.cloze.length; i++)
              Padding(
                padding: EdgeInsets.only(
                  bottom: i < layout.cloze.length - 1 ? AppSpacing.s12 : 0,
                ),
                child: _ClozeCard(
                  card: layout.cloze[i],
                  index: i,
                  revealed: _revealed.contains(i),
                  onReveal: () => setState(() => _revealed.add(i)),
                  editionDate: edition.date,
                  storyId: story.id,
                  state: _state,
                  lang: newsLang,
                ),
              ),
          ],
        ),
      ));
    }
    addSection(section(
      title: lang == 'bn' ? 'গল্পের ডিএনএ' : 'Story DNA',
      tag: 'DNA',
      fill: NirjasFill.sky,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: _dnaBlock(context),
      ),
    ));
    addSection(_FullSummary(
      layout: layout,
      lang: lang,
      newsLang: newsLang,
      state: _state,
      open: _summaryOpen,
      onToggle: () => setState(() => _summaryOpen = !_summaryOpen),
      linkIndex: _linkIndex,
      onWordTap: _onWordTap,
    ));
    addSection(section(
      title: lang == 'bn' ? 'আরও দেখুন' : 'See more',
      tag: lang == 'bn' ? 'আরও' : 'More',
      fill: NirjasFill.sand,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            children: [
              _DetailLink(
                label: 'ঘটনার সময়রেখা',
                icon: Icons.timeline_outlined,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => EventTimelineScreen(
                      edition: edition,
                      story: story,
                      state: _state,
                    ),
                  ),
                ),
              ),
              _DetailLink(
                label: 'জ্ঞান মানচিত্র',
                icon: Icons.hub_outlined,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => KnowledgeMapScreen(
                      edition: edition,
                      story: story,
                      state: _state,
                    ),
                  ),
                ),
              ),
              _DetailLink(
                label: 'তথ্য ও পরিসংখ্যান',
                icon: Icons.bar_chart_outlined,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => DataStatsScreen(
                      edition: edition,
                      story: story,
                      state: _state,
                    ),
                  ),
                ),
              ),
              _DetailLink(
                label: 'লিখিত অনুশীলন',
                icon: Icons.edit_note_outlined,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => WrittenPracticeScreen(
                      edition: edition,
                      story: story,
                      state: _state,
                    ),
                  ),
                ),
              ),
            ],
          ),
          _mentionedChips(newsLang),
          _relatedStoriesSection(ink, newsLang),
        ],
      ),
    ));
    if (story.learningModule != null) {
      addSection(section(
        title: lang == 'bn' ? 'শেখার মডিউল' : 'Learning module',
        tag: lang == 'bn' ? 'মডিউল' : 'Module',
        fill: NirjasFill.sky,
        body: LearningModuleSection(
          module: story.learningModule!,
          lang: newsLang,
          state: _state,
        ),
      ));
    }
    addSection(section(
      title: lang == 'bn' ? 'পরীক্ষার প্রস্তুতি' : 'Exam prep',
      tag: 'BCS',
      fill: NirjasFill.blush,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: _bottomCluster(context, layout),
      ),
    ));
    return out;
  }

  /// The detailed content as disclosures for the 30s / 2min layers
  /// (ONE article page, Rudro 2026-11-26 22:15): the same sections
  /// the বিস্তারিত layer shows expanded — fact tiles, bullets, why
  /// it matters, exam Q→A, self-test, full summary + sources,
  /// timeline / map / stats / written-practice links, learning
  /// module — present on the SAME page below the summary, each
  /// behind a disclosure that is CLOSED by default (the reader
  /// opens what they want; nothing is a separate page). The lead
  /// (meta + headline + one-liner) is NOT repeated here: the 30s
  /// capsule above already shows it, so the one-liner stays a
  /// single widget on the page. Disclosure children are built only
  /// when opened, so a closed section adds no widgets to the tree.
  /// The detailed content as evidence accordions for the 30s /
  /// 2min layers (ONE article page, Rudro 2026-11-26 22:15): the
  /// same sections the বিস্তারিত layer shows expanded — fact tiles,
  /// bullets, why it matters, exam Q→A, self-test, full summary +
  /// sources, timeline / map / stats / written-practice links,
  /// learning module, connections — present on the SAME page below
  /// the summary, each behind a NirjasAccordion that is CLOSED by
  /// default (§8.1 Level 2). The accordions are INDEPENDENT (§7.6):
  /// opening one never closes another. The lead (meta + headline +
  /// one-liner) is NOT repeated here: the 30s capsule above already
  /// shows it, so the one-liner stays a single widget on the page.
  Widget _relatedReading() {
    final refs = _story.references;
    final passports = relatedPassports(refs);
    final bn = _state.lang == 'bn';
    if (refs.matched.isEmpty && passports.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(bn ? 'খবরের পটভূমি' : 'Background reading', style: AppType.title),
        for (final topic in refs.matched)
          Builder(builder: (context) {
            final pair = referenceTwin(topic).content;
            return ExpansionTile(
              key: PageStorageKey('compare-${_edition.date}-${_story.id}-${topic['id']}'),
              tilePadding: EdgeInsets.zero,
              leading: const Icon(Icons.compare_arrows),
              title: Text(bn ? '${pair.a.nameBn} ও ${pair.b.nameBn}' : '${pair.a.nameEn} vs ${pair.b.nameEn}'),
              subtitle: Text(bn ? 'পাশাপাশি তুলনা' : 'Twin Compare'),
              children: [CompareView(content: pair, decisiveLabel: bn ? 'মূল পার্থক্য' : 'Key difference')],
            );
          }),
        Wrap(spacing: AppSpacing.s8, children: [
          if (_story.knowledgeMap?.nodes.isNotEmpty == true)
            TextButton.icon(icon: const Icon(Icons.hub_outlined),
              label: Text(bn ? 'জ্ঞান মানচিত্র' : 'Knowledge Map'),
              onPressed: () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => KnowledgeMapScreen(edition:_edition, story:_story, state:_state)))),
          if (_story.timeline.isNotEmpty)
            TextButton.icon(icon: const Icon(Icons.timeline),
              label: Text(bn ? 'সময়রেখা' : 'Event Timeline'),
              onPressed: () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => EventTimelineScreen(edition:_edition, story:_story, state:_state)))),
          for (final p in passports)
            TextButton.icon(icon: const Icon(Icons.book_outlined),
              label: Text(bn ? p.nameBn : p.nameEn),
              onPressed: () => _openPassportSheet(context, p.id)),
        ]),
      ]),
    );
  }

  Widget _deepDisclosures(StoryLayout layout) {
    final story = _story;
    final edition = _edition;
    final lang = _state.lang;
    final newsLang = _state.newsLang;
    final ink = AppColors.inkFor(Theme.of(context).brightness);
    final textAccent =
        AppColors.storyTextAccentFor(Theme.of(context).brightness);
    final accent = AppColors.storyAccentFor(Theme.of(context).brightness);
    final hairline = AppColors.storyHairlineFor(Theme.of(context).brightness);
    // Accordion bodies are built only when opened (NirjasAccordion
    // builds its body lazily), so a closed section adds no widgets
    // to the tree.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpacing.s24),
        _relatedReading(),
        if (layout.tiles.isNotEmpty)
          NirjasAccordion(
            title: _state.t('remember'),
            tag: lang == 'bn' ? 'তথ্য' : 'Facts',
            fill: NirjasFill.sage,
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RememberSection(
                  tiles: layout.tiles,
                  lang: newsLang,
                  onCustomize: () => _openRememberBuilder(context, _state),
                ),
                if (layout.chart != null) ...[
                  const SizedBox(height: AppSpacing.s20),
                  _BarChart(chart: layout.chart!, lang: newsLang),
                ],
              ],
            ),
          ),
        if (layout.bullets.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s12),
          NirjasAccordion(
            title: _state.t('whatHappened'),
            tag: lang == 'bn' ? 'ঘটনা' : 'Events',
            fill: NirjasFill.sky,
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < layout.bullets.length; i++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: i < layout.bullets.length - 1 ? AppSpacing.s8 : 0,
                    ),
                    child: _LinkedBulletRow(
                      text: layout.bullets[i],
                      lang: newsLang,
                      style: AppType.storyBody.copyWith(color: ink),
                      accent: accent,
                      linkIndex: _linkIndex,
                      onWordTap: _onWordTap,
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (layout.whySentence != null) ...[
          const SizedBox(height: AppSpacing.s12),
          NirjasAccordion(
            title: _state.t('whyItMatters'),
            tag: lang == 'bn' ? 'গুরুত্ব' : 'Why',
            fill: NirjasFill.sand,
            body: Text(
              storyDigits(layout.whySentence!, newsLang),
              textAlign: TextAlign.justify,
              style: AppType.storyBody.copyWith(color: ink),
            ),
          ),
        ],
        if (layout.qa.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s12),
          NirjasAccordion(
            title: _state.t('examAppearance'),
            tag: 'BCS',
            fill: NirjasFill.blush,
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < layout.qa.length; i++) ...[
                  _QaRow(
                      pair: layout.qa[i],
                      lang: newsLang,
                      ink: ink,
                      accent: textAccent),
                  if (i < layout.qa.length - 1) ...[
                    const SizedBox(height: AppSpacing.s12),
                    Container(height: 1, color: hairline),
                    const SizedBox(height: AppSpacing.s12),
                  ],
                ],
              ],
            ),
          ),
        ],
        if (layout.cloze.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s12),
          NirjasAccordion(
            title: _state.t('selfTest'),
            tag: lang == 'bn' ? 'যাচাই' : 'Check',
            fill: NirjasFill.sand,
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < layout.cloze.length; i++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: i < layout.cloze.length - 1 ? AppSpacing.s12 : 0,
                    ),
                    child: _ClozeCard(
                      card: layout.cloze[i],
                      index: i,
                      revealed: _revealed.contains(i),
                      onReveal: () => setState(() => _revealed.add(i)),
                      editionDate: edition.date,
                      storyId: story.id,
                      state: _state,
                      lang: newsLang,
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.s16),
        _FullSummary(
          layout: layout,
          lang: lang,
          newsLang: newsLang,
          state: _state,
          open: _summaryOpen,
          onToggle: () => setState(() => _summaryOpen = !_summaryOpen),
          linkIndex: _linkIndex,
          onWordTap: _onWordTap,
        ),
        const SizedBox(height: AppSpacing.s24),
        StorySectionHeading(title: lang == 'bn' ? 'আরও দেখুন' : 'See more'),
        const SizedBox(height: AppSpacing.s12),
        Wrap(
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s8,
          children: [
            _DetailLink(
              label: 'ঘটনার সময়রেখা',
              icon: Icons.timeline_outlined,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => EventTimelineScreen(
                    edition: edition,
                    story: story,
                    state: _state,
                  ),
                ),
              ),
            ),
            _DetailLink(
              label: 'জ্ঞান মানচিত্র',
              icon: Icons.hub_outlined,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => KnowledgeMapScreen(
                    edition: edition,
                    story: story,
                    state: _state,
                  ),
                ),
              ),
            ),
            _DetailLink(
              label: 'তথ্য ও পরিসংখ্যান',
              icon: Icons.bar_chart_outlined,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => DataStatsScreen(
                    edition: edition,
                    story: story,
                    state: _state,
                  ),
                ),
              ),
            ),
            _DetailLink(
              label: 'লিখিত অনুশীলন',
              icon: Icons.edit_note_outlined,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => WrittenPracticeScreen(
                    edition: edition,
                    story: story,
                    state: _state,
                  ),
                ),
              ),
            ),
          ],
        ),
        _mentionedChips(newsLang),
        _relatedStoriesSection(ink, newsLang),
        // Story DNA (merge wiring 2026-11-27): the same block the
        // বিস্তারিত layer shows expanded, behind an accordion here
        // so the 30s / 2min layers stay short. Connections are NOT
        // inside it here — they have their own accordion below
        // (§6.2), via includeConnections: false.
        const SizedBox(height: AppSpacing.s12),
        NirjasAccordion(
          title: lang == 'bn' ? 'গল্পের ডিএনএ' : 'Story DNA',
          tag: 'DNA',
          fill: NirjasFill.sky,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: _dnaBlock(context, includeConnections: false),
          ),
        ),
        // §6.2 Connections: the existing Concept Chain section and
        // the existing Story Constellation view, in one accordion.
        const SizedBox(height: AppSpacing.s12),
        NirjasAccordion(
          title: lang == 'bn' ? 'সংযোগ' : 'Connections',
          tag: lang == 'bn' ? 'সংযোগ' : 'Links',
          fill: NirjasFill.sage,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: _connectionsBlock(context),
          ),
        ),
        // Redesign bottom cluster behind one accordion here:
        // précis, takeaways, comprehension, cloze, shadowing.
        const SizedBox(height: AppSpacing.s12),
        NirjasAccordion(
          title: lang == 'bn' ? 'পরীক্ষার প্রস্তুতি' : 'Exam prep',
          tag: 'BCS',
          fill: NirjasFill.blush,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: _bottomCluster(context, layout),
          ),
        ),
        if (story.learningModule != null) ...[
          const SizedBox(height: AppSpacing.s8),
          const SizedBox(height: AppSpacing.s12),
          NirjasAccordion(
            title: lang == 'bn' ? 'শেখার মডিউল' : 'Learning module',
            tag: lang == 'bn' ? 'মডিউল' : 'Module',
            fill: NirjasFill.sky,
            body: LearningModuleSection(
              module: story.learningModule!,
              lang: newsLang,
              state: _state,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.s24),
      ],
    );
  }

  Future<void> _shareStory(BuildContext context) async {
    final key = GlobalKey();
    final path = await showDialog<String>(
      context: context,
      barrierColor: AppColors.groundFor(Theme.of(context).brightness)
          .withValues(alpha: 0.6),
      builder: (dialogContext) => _SharePreviewDialog(
        boundaryKey: key,
        edition: widget.edition,
        story: widget.story,
        state: widget.state,
      ),
    );
    if (path == null || !context.mounted) return;
    bool ok;
    if (path.isEmpty) {
      ok = await ShareService.shareText(
        widget.story.headlineIn(widget.state.newsLang),
      );
    } else {
      ok = await ShareService.shareImage(
        path,
        widget.story.headlineIn(widget.state.newsLang),
      );
    }
    if (!ok && context.mounted) {
      NirjasToast.show(context, widget.state.t('shareFailed'));
    }
  }
}

/// Story banner (2.0): the source article's og:image HOTLINKED from
/// the publisher's server, with clear attribution and tap-to-open
/// the original — never downloaded, copied or hosted. When the story
/// carries no image (old editions, editorial slot) or the image
/// fails to load, the typographic hero banner takes over: forest
/// block, hero number + headline in white. The banner is the
/// `banner` shape role (box, full-bleed, hairline below) — no
/// per-screen radii.
class _StoryBanner extends StatelessWidget {
  final Story story;
  final String lang;
  final AppState state;
  final String heroTag;
  final bool typographic;

  /// Low-data: show a tap-to-load placeholder under the
  /// typographic banner instead of fetching the image.
  final bool offerTapToLoad;
  final VoidCallback? onTapToLoad;
  final VoidCallback onImageError;

  const _StoryBanner({
    required this.story,
    required this.lang,
    required this.state,
    required this.heroTag,
    required this.typographic,
    this.offerTapToLoad = false,
    this.onTapToLoad,
    required this.onImageError,
  });

  /// The article URL the attribution bar opens: the v2 news source
  /// URL when the module carries one, else the story's first source.
  String? get _articleUrl {
    final moduleUrl = story.learningModule?.newsSourceObj?.url;
    if (moduleUrl != null && moduleUrl.trim().isNotEmpty) {
      return moduleUrl.trim();
    }
    if (story.sources.isNotEmpty) return story.sources.first.url;
    return null;
  }

  /// The publication credited for the image, same priority.
  String? get _creditPublication {
    final modulePub = story.learningModule?.newsSourceObj?.publication;
    if (modulePub != null && modulePub.trim().isNotEmpty) {
      return modulePub.trim();
    }
    if (story.sourcePublications.isNotEmpty) {
      return story.sourcePublications.first;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final imageUrl = story.bannerImageUrl;
    if (!typographic && imageUrl != null) {
      return _ImageBanner(
        imageUrl: imageUrl,
        creditPublication: _creditPublication,
        articleUrl: _articleUrl,
        state: state,
        onImageError: onImageError,
      );
    }
    return _typographicBanner(context);
  }

  Widget _typographicBanner(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final fill = AppColors.primaryFor(brightness);
    // §13.3: the generated artwork NO LONGER sits behind the
    // headline text (the old full-bleed art collided with it). The
    // text sits on the flat accent fill; the art is its own strip
    // below the text. Text on the fill is the on-accent token
    // (white 5.45:1 light, #1B1F24 6.46:1 dark). The old kicker used
    // the accent TEXT colour on the accent FILL — invisible — and is
    // fixed here to the same on-accent token.
    final bannerInk = AppColors.onAccentFor(brightness);
    final module = story.learningModule;
    final figure = module?.heroFigure;
    final figureLabel = module?.heroLabel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          color: fill,
          padding: AppShapes.banner.padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                sectionName(sectionFor(story.category), lang),
                style: AppType.label.copyWith(
                  letterSpacing: 0.6,
                  color: bannerInk,
                ),
              ),
              if (figure != null && figure.trim().isNotEmpty) ...[
                const SizedBox(height: AppSpacing.s12),
                Text(
                  storyDigits(figure, lang),
                  style: AppType.numeral.copyWith(color: bannerInk),
                ),
                if (figureLabel != null && figureLabel.trim().isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.s4),
                  Text(
                    storyDigits(figureLabel, lang),
                    style: AppType.caption.copyWith(color: bannerInk),
                  ),
                ],
                const SizedBox(height: AppSpacing.s12),
              ] else
                const SizedBox(height: AppSpacing.s8),
              Hero(
                tag: heroTag,
                child: Material(
                  type: MaterialType.transparency,
                  child: Text(
                    story.headlineIn(lang),
                    style: AppType.displayL.copyWith(
                      color: bannerInk,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Generated, offline, rights-free artwork (lib/design/) as
        // its own decorative strip — never behind text.
        SizedBox(
          height: 96,
          child: BannerArt(category: story.category, storyId: story.id),
        ),
        if (offerTapToLoad)
          Semantics(
            button: true,
            label: 'ছবি লোড করুন',
            child: InkWell(
              key: const ValueKey('banner-tap-to-load'),
              onTap: onTapToLoad,
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screen,
                  vertical: AppSpacing.s12,
                ),
                child: Row(
                  children: [
                    Icon(Icons.image_outlined,
                        size: AppIconSizes.control,
                        color: AppColors.accentFor(brightness)),
                    const SizedBox(width: AppSpacing.s12),
                    Expanded(
                      child: Text(
                        'কম ডেটা মোড: ছবি লোড হয়নি — দেখতে ট্যাপ করুন',
                        style: AppType.bodySmall.copyWith(
                          color: AppColors.secondaryFor(brightness),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Container(height: 1, color: AppColors.hairlineFor(brightness)),
      ],
    );
  }
}

/// The hotlinked image half of the banner: 16:9 image from the
/// publisher's server + the attribution bar underneath. The image is
/// never cached to disk by this app — `Image.network` holds it in
/// memory only, and a failed load shows a compact forest placeholder
/// for one frame, then the parent flips to the full typographic
/// banner. The full banner must never render inside this 16:9 box:
/// it is far taller and overflows (87px at 100% text, 792px at 200%).
class _ImageBanner extends StatelessWidget {
  final String imageUrl;
  final String? creditPublication;
  final String? articleUrl;
  final AppState state;
  final VoidCallback onImageError;

  const _ImageBanner({
    required this.imageUrl,
    required this.creditPublication,
    required this.articleUrl,
    required this.state,
    required this.onImageError,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final secondary = AppColors.secondaryFor(brightness);
    final surface = AppColors.storySurfaceFor(brightness);
    final hairline = AppColors.storyHairlineFor(brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: Image.network(
            imageUrl,
            fit: BoxFit.cover,
            // While loading, a fixed-size forest-tinted block holds
            // the space so the page never jumps when the image lands.
            loadingBuilder: (context, child, progress) {
              if (progress == null) return child;
              return Container(
                color: AppColors.primaryFor(brightness),
                alignment: Alignment.center,
                child: CircularProgressIndicator(
                  color: AppColors.onAccentFor(brightness),
                  strokeWidth: 3,
                ),
              );
            },
            errorBuilder: (context, error, stackTrace) {
              // Report once per build pass; the parent flips to the
              // typographic banner (and suppresses the standalone
              // headline) on the next frame. This frame shows a
              // compact placeholder in the same 16:9 box, never the
              // full banner and never a broken image.
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => onImageError(),
              );
              return Container(
                color: AppColors.primaryFor(brightness),
                alignment: Alignment.center,
                child: Icon(
                  Icons.image_outlined,
                  size: 32,
                  color: AppColors.onAccentFor(brightness),
                ),
              );
            },
          ),
        ),
        // Two rows, not one: at 100% text the credit + the
        // open-original button do not fit one 390px row (the label
        // alone needs ~185px and the credit ~170px), and squeezing
        // the button into a flex share wraps its label. The credit
        // sits on its own line with the button right-aligned below
        // it — no truncation, no wrap, and at 200% text both rows
        // wrap instead of overflowing.
        Container(
          color: surface,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.s16,
            AppSpacing.s8,
            AppSpacing.s16,
            AppSpacing.s8,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.image_outlined, size: 14, color: secondary),
                  const SizedBox(width: AppSpacing.s8),
                  Expanded(
                    child: Text(
                      creditPublication != null
                          ? '${state.t('lmPhotoCredit')}: $creditPublication'
                          : state.t('lmPhotoCredit'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.caption.copyWith(
                        color: secondary,
                      ),
                    ),
                  ),
                ],
              ),
              if (articleUrl != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: NirjasButton(
                    // Keyed so tests can scope to THIS open-original
                    // button: the DNA evidence section has its own
                    // 'মূল সংবাদ খুলুন' button for the same article.
                    key: const ValueKey('banner-open-original'),
                    label: state.t('lmOpenOriginal'),
                    variant: NirjasButtonVariant.quiet,
                    icon: Icons.open_in_new,
                    onPressed: () => openExternalUrl(articleUrl),
                  ),
                ),
            ],
          ),
        ),
        Container(height: 1, color: hairline),
      ],
    );
  }
}

/// Meta line: category · Bangla date · source, then the importance
/// row ("পরীক্ষায় গুরুত্ব" + 3 dots + word). Never a raw ISO date
/// or an English tag list.
/// Merged UI (2026-11-26): a chip linking from News Detail to one
/// of the new standalone screens for this story.
/// One bullet row: dot + text in which every known headword is a
/// tappable teal link ([LinkedText]). Shared by the deep layer, the
/// 30s/2min disclosures and the 2-minute layer — one implementation,
/// so a bullet links the same way everywhere. Never used for cloze
/// cards (a link there would give the answer away) or Q→A rows.
class _LinkedBulletRow extends StatelessWidget {
  final String text;
  final String lang;
  final TextStyle style;
  final Color accent;
  final LinkIndex linkIndex;
  final void Function(WordIndexEntry entry) onWordTap;

  const _LinkedBulletRow({
    required this.text,
    required this.lang,
    required this.style,
    required this.accent,
    required this.linkIndex,
    required this.onWordTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.s12),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: AppShapes.dot,
              color: accent,
            ),
            child: const SizedBox(width: 7, height: 7),
          ),
        ),
        const SizedBox(width: AppSpacing.s12),
        Expanded(
          child: LinkedText(
            text: storyDigits(text, lang),
            index: linkIndex.words,
            onWordTap: onWordTap,
            style: style,
          ),
        ),
      ],
    );
  }
}

/// Topic / person / place stories list (Rudro 2026-11-26 23:23):
/// every story in the topic (or about the person/place) across all
/// editions, newest first, the current story excluded. Rows are the
/// app's StoryCard; tapping one opens that story (pushStoryOnce:
/// never the page already open, back always returns).
class _TopicStoriesScreen extends StatelessWidget {
  final AppState state;
  final String section;
  final String lang;
  final List<StoryRef> refs;

  /// Person/place names are not sections: when given, the title is
  /// used verbatim instead of [sectionName].
  final String? titleOverride;

  const _TopicStoriesScreen({
    required this.state,
    required this.section,
    required this.lang,
    required this.refs,
    this.titleOverride,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final paper = AppColors.paperFor(brightness);
    return Scaffold(
      backgroundColor: paper,
      appBar: NirjasAppBar(title: titleOverride ?? sectionName(section, lang)),
      body: SafeArea(
        top: false,
        bottom: true,
        child: ListView.separated(
          padding: const EdgeInsets.all(AppSpacing.screen),
          itemCount: refs.length,
          separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.s12),
          itemBuilder: (context, i) {
            final ref = refs[i];
            return StoryCard(
              edition: ref.edition,
              story: ref.story,
              state: state,
              index: i,
              onTap: () => pushStoryOnce(context, state, ref),
            );
          },
        ),
      ),
    );
  }
}

class _DetailLink extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _DetailLink({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return NirjasChip(
      label: label,
      selected: false,
      onSelected: (_) => onTap(),
    );
  }
}

class _MetaLine extends StatelessWidget {
  final String category;
  final String date;
  final String? source;
  final String? level;
  final String lang;

  /// When the topic has other stories, the category is a link to
  /// them (accent colour on a sky highlight, §5 — never an
  /// underline). Null → the category is plain text: never a dead
  /// link.
  final VoidCallback? onCategoryTap;

  const _MetaLine({
    required this.category,
    required this.date,
    required this.source,
    required this.level,
    required this.lang,
    this.onCategoryTap,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final secondary = AppColors.secondaryFor(brightness);
    final accent = AppColors.storyAccentFor(brightness);
    // Relevance dots keep the fill accent; the level word is text,
    // so it takes the text accent (Stage 4 token split).
    final textAccent = AppColors.storyTextAccentFor(brightness);
    final ink = AppColors.inkFor(brightness);
    final hairline = AppColors.storyHairlineFor(brightness);
    final filled = switch (level) {
      'High' => 3,
      'Medium' => 2,
      'Low' => 1,
      _ => 0,
    };
    final levelWord = switch (level) {
      'High' => lang == 'bn' ? 'উচ্চ' : 'High',
      'Medium' => lang == 'bn' ? 'মধ্যম' : 'Medium',
      'Low' => lang == 'bn' ? 'কম' : 'Low',
      _ => '',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (onCategoryTap != null)
              InkWell(
                onTap: onCategoryTap,
                child: Container(
                  // §5: links never underline Bangla text — the link
                  // is the accent colour on a sky highlight block.
                  color: AppColors.skyFor(brightness),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s4,
                  ),
                  child: Text(
                    category,
                    style: AppType.caption.copyWith(
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ),
              )
            else
              Text(
                category,
                style: AppType.caption.copyWith(color: secondary),
              ),
            Text(
              ' · $date${source != null ? ' · $source' : ''}',
              style: AppType.caption.copyWith(color: secondary),
            ),
          ],
        ),
        if (filled > 0) ...[
          const SizedBox(height: AppSpacing.s8),
          // Wrap, not Row: at 200% text the label + dots + word do
          // not fit one line, and the dots + word drop below instead
          // of overflowing past the screen edge.
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s4,
            children: [
              Text(
                lang == 'bn' ? 'পরীক্ষায় গুরুত্ব' : 'Exam relevance',
                style: AppType.caption
                    .copyWith(color: ink, fontWeight: FontWeight.w700),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(3, (i) {
                  final on = i < filled;
                  return Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.s4),
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: AppShapes.dot,
                        color: on ? accent : Colors.transparent,
                        border:
                            on ? null : Border.all(color: hairline, width: 1.5),
                      ),
                    ),
                  );
                }),
              ),
              Text(
                levelWord,
                style: AppType.caption
                    .copyWith(color: textAccent, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Phase 3 (§9.3, §7.3): the category tag fill — sage for
/// Bangladesh, sky for World, sand for Economy and Banking, blush
/// for Politics / Editorial, surface otherwise. Ink text on every
/// fill (measured 5.3-12.2:1, Phase 1).
NirjasFill _categoryFill(String section) => switch (section) {
      'Bangladesh' => NirjasFill.sage,
      'World' => NirjasFill.sky,
      'Economy & Banking' => NirjasFill.sand,
      'Politics' || 'Editorial' => NirjasFill.blush,
      _ => NirjasFill.surface,
    };

/// Sticker text (Rudro 2026-12-10): the fact as a STATEMENT from the
/// article — the tile's own sentence — not a "question: answer" pair.
/// The Remember cards (RememberFactCards, tap-to-reveal) keep the
/// question form; the stickers under "In one line" read as
/// statements. The tile's `original` is the source sentence, but
/// for some facts it is a whole passage, so only its first
/// sentence is used, and only when
/// it is short enough for a sticker and still carries the figure.
/// Anything else falls back to the existing "label: value" form.
String _stickerStatement(FactTile tile) {
  final value = tile.displayValue.trim();
  final original = tile.original?.trim() ?? '';
  if (original.isNotEmpty) {
    final first = firstSentence(original).trim();
    if (first.isNotEmpty &&
        first != value &&
        first.length > value.length + 3 &&
        first.length <= 110 &&
        _stickerCarriesFigure(first, value)) {
      return first;
    }
  }
  return tile.label.isNotEmpty
      ? '${tile.label}: ${tile.displayValue}'
      : tile.displayValue;
}

/// True when [sentence] carries the figure from [value]: the value's
/// digits (Bengali digits normalised to ASCII) appear in the
/// sentence. A date fact fails this on purpose — its sentence is
/// about the story, not the date — so it keeps the question form.
bool _stickerCarriesFigure(String sentence, String value) {
  String digits(String s) {
    final buf = StringBuffer();
    for (final c in s.runes) {
      if (c >= 0x09E6 && c <= 0x09EF) {
        buf.writeCharCode(0x30 + (c - 0x09E6));
      } else if (c >= 0x30 && c <= 0x39) {
        buf.writeCharCode(c);
      }
    }
    return buf.toString();
  }

  final vd = digits(value);
  if (vd.isEmpty) return false;
  return digits(sentence).contains(vd);
}

/// Small bar chart for 3+ comparable numbers: value above the bar,
/// label below. The tallest bar is the full accent; the others are
/// the same accent at lower opacity (one accent, one scale).
class _BarChart extends StatelessWidget {
  final ChartData chart;
  final String lang;

  const _BarChart({required this.chart, required this.lang});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final secondary = AppColors.secondaryFor(brightness);
    final accent = AppColors.storyAccentFor(brightness);
    final hairline = AppColors.storyHairlineFor(brightness);
    final maxValue =
        chart.bars.map((b) => b.value).fold<double>(0, (a, b) => a > b ? a : b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          storyDigits(chart.title, lang),
          style: AppType.caption
              .copyWith(color: secondary, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.s12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final bar in chart.bars)
              Expanded(
                child: Column(
                  children: [
                    Text(
                      storyDigits(bar.display, lang),
                      textAlign: TextAlign.center,
                      style: AppType.caption
                          .copyWith(color: accent, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    Container(
                      width: 44,
                      height: maxValue <= 0
                          ? 8
                          : (bar.value / maxValue * 110).clamp(8, 110),
                      color: bar.value == maxValue
                          ? accent
                          : accent.withValues(alpha: 0.55),
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      storyDigits(bar.label, lang),
                      textAlign: TextAlign.center,
                      // Adaptive (2026-11-29): a bar label wraps in
                      // full — the old 2-line cap cut chart labels
                      // the same way it cut fact tiles.
                      style: AppType.label.copyWith(color: secondary),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.s8),
        Container(height: 1, color: hairline),
      ],
    );
  }
}

/// One exam Q→A row: question in bold ink, answer in bold accent.
class _QaRow extends StatelessWidget {
  final QaPair pair;
  final String lang;
  final Color ink;
  final Color accent;

  const _QaRow({
    required this.pair,
    required this.lang,
    required this.ink,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    // Same editorial card language as the fact tiles (Rudro
    // 2026-11-26): hard offset shadow + accent left stripe, on the
    // kit's sharp card surface (2px border).
    final brightness = Theme.of(context).brightness;
    final surface = AppColors.storySurfaceFor(brightness);
    return AppSurface(
      role: SurfaceRole.cardSoft,
      color: surface,
      padding: EdgeInsets.zero,
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: accent, width: 4),
          ),
        ),
        padding: const EdgeInsets.all(AppSpacing.s12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              storyDigits(pair.question, lang),
              textAlign: TextAlign.justify,
              style: AppType.body
                  .copyWith(height: 1.6, fontWeight: FontWeight.w700)
                  .copyWith(color: ink),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              storyDigits(pair.answer, lang),
              textAlign: TextAlign.justify,
              style: AppType.body
                  .copyWith(height: 1.6, fontWeight: FontWeight.w700)
                  .copyWith(color: accent),
            ),
          ],
        ),
      ),
    );
  }
}

/// One cloze card: the sentence with the blank in accent, an
/// "উত্তর দেখুন" button, then the revealed answer plus
/// "জানি" / "জানি না" (persisted per story via AppState).
class _ClozeCard extends StatelessWidget {
  final ClozeCard card;
  final int index;
  final bool revealed;
  final VoidCallback onReveal;
  final String editionDate;
  final String storyId;
  final AppState state;
  final String lang;

  const _ClozeCard({
    required this.card,
    required this.index,
    required this.revealed,
    required this.onReveal,
    required this.editionDate,
    required this.storyId,
    required this.state,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final surface = AppColors.storySurfaceFor(brightness);
    final ink = AppColors.inkFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    // Blank + revealed answer are text: the text accent. The
    // জানি / জানি না buttons keep the fill accent (Stage 4 split).
    final textAccent = AppColors.storyTextAccentFor(brightness);
    final result = state.recallResult(editionDate, storyId, index);
    // Same editorial card language as the fact tiles (Rudro
    // 2026-11-26): hard offset shadow + accent left stripe, on the
    // kit's sharp card surface (2px border).
    return AppSurface(
      role: SurfaceRole.cardSoft,
      color: surface,
      padding: EdgeInsets.zero,
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: textAccent, width: 4),
          ),
        ),
        padding: const EdgeInsets.all(AppSpacing.s12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ClozeText(
                text: card.text, lang: lang, ink: ink, accent: textAccent),
            const SizedBox(height: AppSpacing.s12),
            if (!revealed)
              NirjasButton(
                label: state.t('showAnswer'),
                variant: NirjasButtonVariant.secondary,
                onPressed: onReveal,
              )
            else ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${state.t('answerLabel')}: ',
                    style: AppType.body.copyWith(
                        height: 1.6,
                        color: secondary,
                        fontWeight: FontWeight.w700),
                  ),
                  Expanded(
                    child: Text(
                      storyDigits(card.answer, lang),
                      style: AppType.body.copyWith(
                          height: 1.6,
                          color: textAccent,
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s12),
              Row(
                children: [
                  Expanded(
                    child: NirjasButton(
                      label: state.t('knowIt'),
                      variant: NirjasButtonVariant.primary,
                      icon: result == true ? Icons.check : Icons.check_outlined,
                      onPressed: () => state.setRecallResult(
                        editionDate,
                        storyId,
                        index,
                        true,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s8),
                  Expanded(
                    child: NirjasButton(
                      label: state.t('dontKnow'),
                      variant: NirjasButtonVariant.secondary,
                      icon:
                          result == false ? Icons.check : Icons.close_outlined,
                      onPressed: () => state.setRecallResult(
                        editionDate,
                        storyId,
                        index,
                        false,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Cloze sentence with the '______' blank rendered in the accent.
/// One labelled row in the tap-a-word popover.
class _WordPopoverRow extends StatelessWidget {
  final String label;
  final String value;

  const _WordPopoverRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppType.label.copyWith(
                color: AppColors.secondaryFor(Theme.of(context).brightness),
                fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(value,
              textAlign: TextAlign.justify,
              style: AppType.rowSummary.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness))),
        ],
      ),
    );
  }
}

/// One numbered takeaway: label + value from a verified fact.
class _TakeawayRow extends StatelessWidget {
  final int number;
  final String title;
  final String value;
  final String lang;

  const _TakeawayRow({
    required this.number,
    required this.title,
    required this.value,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primaryFor(brightness),
              shape: BoxShape.circle,
            ),
            child: Text(
              // Bengali digits in Bengali mode (phase4, 2026-11-27).
              storyDigits('$number', lang),
              style: AppType.caption.copyWith(
                color: AppColors.onAccentFor(brightness),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.s8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title.trim().isNotEmpty)
                  Text(
                    title,
                    style: AppType.bodySmall.copyWith(
                        color: AppColors.inkFor(Theme.of(context).brightness),
                        height: 1.5,
                        fontWeight: FontWeight.w700),
                  ),
                Text(
                  value,
                  style: AppType.bodySmall.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Comprehension Check (redesign): exactly one of the story's own
/// MCQs. Option labels are always A/B/C/D in order
/// ([LmMcq.optionKeys]); tapping an option marks it right or wrong
/// and shows the story's own explanation when it has one.
class _ComprehensionCheck extends StatefulWidget {
  final LmMcq mcq;
  final String lang;

  const _ComprehensionCheck({required this.mcq, required this.lang});

  @override
  State<_ComprehensionCheck> createState() => _ComprehensionCheckState();
}

class _ComprehensionCheckState extends State<_ComprehensionCheck> {
  String? _picked;

  @override
  Widget build(BuildContext context) {
    final mcq = widget.mcq;
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final keys = mcq.optionKeys;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StorySectionHeading(title: _stateT('storyComprehension')),
        const SizedBox(height: AppSpacing.s8),
        Text(
          mcq.question,
          textAlign: TextAlign.justify,
          style: AppType.storyBody.copyWith(color: ink),
        ),
        const SizedBox(height: AppSpacing.s12),
        for (final key in keys)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.s8),
            child: NirjasAnswerOption(
              letter: key,
              text: mcq.options[key] ?? '',
              state: _picked == null
                  ? NirjasAnswerState.unanswered
                  : key == mcq.correct
                      ? NirjasAnswerState.correct
                      : key == _picked
                          ? NirjasAnswerState.wrong
                          : NirjasAnswerState.unanswered,
              correctLabel: widget.lang == 'en' ? 'Correct' : 'ঠিক',
              wrongLabel: widget.lang == 'en' ? 'Wrong' : 'ভুল',
              onTap:
                  _picked == null ? () => setState(() => _picked = key) : null,
            ),
          ),
        if (_picked != null) ...[
          // Phase 4: one verdict only. The answered option already
          // shows ✓ ঠিক / ✗ ভুল (§7.9); the old line repeated the
          // verdict word ('সঠিক'/'Correct') when right. Only a
          // wrong answer gets a line — and it names the correct
          // answer, which the options do not. The explanation
          // follows in both cases.
          if (_picked != mcq.correct) ...[
            const SizedBox(height: AppSpacing.s4),
            Text(
              _stateT('clozeWrong')
                  .replaceAll('{answer}', mcq.options[mcq.correct] ?? ''),
              style: AppType.bodySmall.copyWith(
                  color: AppColors.secondaryFor(brightness),
                  fontWeight: FontWeight.w700),
            ),
          ],
          if ((mcq.explanation ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s8),
            NirjasExplanationBlock(
              explanation: mcq.explanation!.trim(),
              label: widget.lang == 'en' ? 'Explanation' : 'ব্যাখ্যা',
            ),
          ],
        ],
      ],
    );
  }

  /// Labels come from the shared string tables via [stringsFor],
  /// keyed off this widget's [lang].
  String _stateT(String key) => stringsFor(widget.lang)[key] ?? key;
}

/// Cloze Reading Mode (redesign): the story's own recall cards as
/// pick-the-word questions. Options are the answer plus distractors
/// drawn ONLY from the same story — its other recall answers, then
/// its own key-fact values — in a deterministic rotation, so the
/// correct answer is never in a fixed position. Fewer than two
/// options (a story with one recall card and no key facts) renders
/// the blank with its answer shown, never an invented distractor.
class _ClozeModeSection extends StatefulWidget {
  final Story story;
  final AppState state;
  final LinkIndex linkIndex;

  const _ClozeModeSection({
    required this.story,
    required this.state,
    required this.linkIndex,
  });

  @override
  State<_ClozeModeSection> createState() => _ClozeModeSectionState();
}

class _ClozeModeSectionState extends State<_ClozeModeSection> {
  final Map<int, String> _picked = {};

  List<String> _optionsFor(int index, String answer) {
    final cards = widget.story.recallCardsIn(widget.state.newsLang);
    final pool = <String>[];
    for (var i = 0; i < cards.length; i++) {
      if (i == index) continue;
      final a = cards[i].answer.trim();
      if (a.isNotEmpty) pool.add(a);
    }
    for (final f in widget.story.keyFactsIn(widget.state.newsLang)) {
      final v = f.value.trim();
      if (v.isNotEmpty) pool.add(v);
    }
    // Normalized-distinct: '১৭,০০০ টাকা' and '17,000 টাকা' are the
    // same answer and must never appear as two options. Labels
    // (answer + Bengali meaning) are checked too.
    final distractors = selectDistinctDistractors(
      pool,
      correct: answer,
      count: 2,
    ).where((option) =>
        normalizeQuizOption(_optionLabel(option)) !=
        normalizeQuizOption(_optionLabel(answer)));
    final out = <String>[answer, ...distractors];
    if (out.length < 2) return out;
    // Deterministic rotation from the cloze text length.
    final shift = cards[index].cloze.length % out.length;
    return [...out.skip(shift), ...out.take(shift)];
  }

  String _optionLabel(String option) {
    final entry = widget.linkIndex.words.lookup(option);
    final meaning = entry?.word.banglaMeaning?.trim() ?? '';
    if (meaning.isEmpty) return option;
    return '$option: $meaning';
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.state.lang;
    final newsLang = widget.state.newsLang;
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final accent = AppColors.storyAccentFor(brightness);
    final cards = widget.story.recallCardsIn(newsLang);
    const letters = ['A', 'B', 'C'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StorySectionHeading(title: widget.state.t('storyClozeMode')),
        const SizedBox(height: AppSpacing.s4),
        Text(
          widget.state.t('storyClozeHint'),
          style: AppType.caption
              .copyWith(color: AppColors.secondaryFor(brightness)),
        ),
        const SizedBox(height: AppSpacing.s12),
        for (var i = 0; i < cards.length; i++) ...[
          _ClozeText(
            text: cards[i].cloze,
            lang: newsLang,
            ink: ink,
            accent: accent,
          ),
          const SizedBox(height: AppSpacing.s8),
          Builder(
            builder: (context) {
              final options = _optionsFor(i, cards[i].answer.trim());
              if (options.length < 2) {
                return Text(
                  cards[i].answer,
                  style: AppType.rowSummary
                      .copyWith(color: accent, fontWeight: FontWeight.w700),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var j = 0; j < options.length; j++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                      child: NirjasAnswerOption(
                        letter: letters[j],
                        text: _optionLabel(options[j]),
                        state: _picked[i] == null
                            ? NirjasAnswerState.unanswered
                            : options[j] == cards[i].answer.trim()
                                ? NirjasAnswerState.correct
                                : options[j] == _picked[i]
                                    ? NirjasAnswerState.wrong
                                    : NirjasAnswerState.unanswered,
                        correctLabel: lang == 'en' ? 'Correct' : 'ঠিক',
                        wrongLabel: lang == 'en' ? 'Wrong' : 'ভুল',
                        onTap: _picked[i] == null
                            ? () => setState(
                                  () => _picked[i] = options[j],
                                )
                            : null,
                      ),
                    ),
                  // Phase 4: one verdict only (see the comprehension
                  // check above). The answered option already shows
                  // ✓ ঠিক / ✗ ভুল; only a wrong answer gets a line,
                  // naming the correct answer.
                  if (_picked[i] != null &&
                      _picked[i] != cards[i].answer.trim())
                    Text(
                      widget.state.t('clozeWrong').replaceAll(
                            '{answer}',
                            cards[i].answer.trim(),
                          ),
                      style: AppType.bodySmall.copyWith(
                          color: AppColors.secondaryFor(brightness),
                          fontWeight: FontWeight.w700),
                    ),
                ],
              );
            },
          ),
          if (i < cards.length - 1) const SizedBox(height: AppSpacing.s16),
        ],
      ],
    );
  }
}

/// Listen-and-repeat shadowing (redesign): the device TTS reads the
/// story's one-liner as the model; the reader repeats it aloud and
/// ticks it off. There is NO pronunciation score anywhere — scoring
/// needs a paid cloud speech engine this offline app does not have,
/// and a fake percentage would be invented data.
class _ShadowingCard extends StatefulWidget {
  final Story story;
  final WordTts tts;
  final AppState state;

  const _ShadowingCard({
    required this.story,
    required this.tts,
    required this.state,
  });

  @override
  State<_ShadowingCard> createState() => _ShadowingCardState();
}

class _ShadowingCardState extends State<_ShadowingCard> {
  bool _done = false;
  bool _playing = false;

  /// §13.7: like the narration control, the shadowing play button
  /// hides itself when the engine cannot speak (no availability
  /// signal on [WordTts]; the first failed speak hides it). The
  /// "I repeated it" toggle stays: it needs no audio.
  bool _audioAvailable = true;

  String get _model => widget.story.oneLinerIn('en') ?? widget.story.headline;

  Future<void> _playModel() async {
    await widget.tts.stop();
    final ok = await widget.tts.speak(_model);
    if (!mounted) return;
    if (!ok) {
      setState(() => _audioAvailable = false);
      return;
    }
    setState(() => _playing = true);
  }

  @override
  void dispose() {
    unawaited(widget.tts.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StorySectionHeading(title: widget.state.t('storyShadow')),
        const SizedBox(height: AppSpacing.s4),
        Text(
          widget.state.t('storyShadowHint'),
          textAlign: TextAlign.justify,
          style: AppType.caption.copyWith(
            color: AppColors.secondaryFor(brightness),
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          _model,
          textAlign: TextAlign.justify,
          style: AppType.storyBody.copyWith(color: ink),
        ),
        const SizedBox(height: AppSpacing.s12),
        // Wrap, not Row: at 200% text the play button + the
        // "I repeated it" toggle do not fit one line (was a 40px
        // right overflow); at 1.0x they sit side by side as before.
        Wrap(
          spacing: AppSpacing.s12,
          runSpacing: AppSpacing.s8,
          children: [
            if (_audioAvailable)
              NirjasButton(
                label: widget.state.t('storyShadowPlay'),
                variant: NirjasButtonVariant.primary,
                icon: _playing ? Icons.volume_up : Icons.play_arrow,
                onPressed: _playModel,
              ),
            NirjasChip(
              label: widget.state.t('storyShadowDone'),
              selected: _done,
              onSelected: (v) => setState(() => _done = v),
            ),
          ],
        ),
      ],
    );
  }
}

/// Practice words + next story (redesign). The buttons did not
/// exist on the story page before — this is the minimal entry
/// point: practice opens the Vocabulary Lab, next opens the next
/// story in the same edition (or says plainly it is the last).
class _BottomActionsRow extends StatelessWidget {
  final AppState state;
  final Edition edition;
  final Story story;

  const _BottomActionsRow({
    required this.state,
    required this.edition,
    required this.story,
  });

  @override
  Widget build(BuildContext context) {
    final index = edition.stories.indexWhere((s) => s.id == story.id);
    final next = index >= 0 && index + 1 < edition.stories.length
        ? edition.stories[index + 1]
        : null;
    return Row(
      children: [
        Expanded(
          child: NirjasButton(
            label: state.t('storyPracticeWords'),
            variant: NirjasButtonVariant.secondary,
            icon: Icons.translate,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => VocabularyLabScreen(state: state),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.s8),
        Expanded(
          child: NirjasButton(
            label: next == null
                ? state.t('storyLastStory')
                : state.t('storyNextStory'),
            variant: NirjasButtonVariant.primary,
            icon: Icons.arrow_forward,
            // Disabled at the last story, with the reason in words
            // (§7.2: a disabled button states why).
            disabledReason: next == null ? state.t('storyLastStory') : null,
            onPressed: next == null
                ? null
                : () => pushStoryOnce(
                      context,
                      state,
                      StoryRef(edition: edition, story: next),
                      currentEdition: edition,
                      currentStory: story,
                    ),
          ),
        ),
      ],
    );
  }
}

/// Parallel bilingual reading (redesign): the story's own English
/// and Bengali text side by side — headline, one-liner, bullets,
/// why it matters. Each column is independent (the two languages
/// do not always have the same number of bullets), at 14sp so both
/// stay legible on a phone; a missing Bengali part falls back to
/// the English text with a plain note. The mode is a toggle, never
/// forced — the reader switches back to single-language any time.
class _ParallelReading extends StatelessWidget {
  final Story story;
  final AppState state;
  final LinkIndex linkIndex;
  final void Function(WordIndexEntry entry) onWordTap;

  const _ParallelReading({
    super.key,
    required this.story,
    required this.state,
    required this.linkIndex,
    required this.onWordTap,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final accent = AppColors.storyAccentFor(brightness);
    final en = buildStoryLayout(story, 'en');
    final bn = buildStoryLayout(story, 'bn');
    final bodyStyle = AppType.bodySmall.copyWith(color: ink);
    Widget column(String lang, StoryLayout layout) {
      final bullets = layout.bullets;
      return NirjasReadingBlock(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              lang == 'bn' ? 'বাংলা' : 'English',
              style: AppType.caption.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.secondaryFor(brightness),
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              story.headlineIn(lang),
              style: AppType.title.copyWith(color: ink),
            ),
            if (layout.oneLiner.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s8),
              Text(
                storyDigits(layout.oneLiner, lang),
                style: bodyStyle.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
            if (bullets.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s8),
              for (final b in bullets)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                  child: _LinkedBulletRow(
                    text: b,
                    lang: lang,
                    style: bodyStyle,
                    accent: accent,
                    linkIndex: linkIndex,
                    onWordTap: onWordTap,
                  ),
                ),
            ],
            if (layout.whySentence != null) ...[
              const SizedBox(height: AppSpacing.s4),
              Text(
                storyDigits(layout.whySentence!, lang),
                style: bodyStyle,
              ),
            ],
          ],
        ),
      );
    }

    final bnEmpty = bn.bullets.isEmpty && bn.oneLiner.trim().isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          state.t('storyParallelNote'),
          textAlign: TextAlign.justify,
          style: AppType.caption.copyWith(
            color: AppColors.secondaryFor(brightness),
          ),
        ),
        const SizedBox(height: AppSpacing.s12),
        if (bnEmpty)
          Text(
            state.lang == 'bn'
                ? 'এই খবরের বাংলা নেই, ইংরেজি দেখানো হচ্ছে।'
                : 'No Bengali for this story, showing English.',
            style: AppType.caption.copyWith(
              color: AppColors.secondaryFor(brightness),
            ),
          ),
        if (bnEmpty)
          column('en', en)
        else
          // §9.3: two columns ONLY when the screen is wide enough
          // (600 dp); otherwise Bangla stacks above English, one
          // paragraph at a time, in reading blocks.
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 600) {
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: column('bn', bn)),
                      const SizedBox(width: AppSpacing.s16),
                      Expanded(child: column('en', en)),
                    ],
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  column('bn', bn),
                  const SizedBox(height: AppSpacing.s16),
                  column('en', en),
                ],
              );
            },
          ),
      ],
    );
  }
}

class _ClozeText extends StatelessWidget {
  final String text;
  final String lang;
  final Color ink;
  final Color accent;

  const _ClozeText({
    required this.text,
    required this.lang,
    required this.ink,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final shown = storyDigits(text, lang);
    final parts = shown.split('______');
    return Text.rich(
      TextSpan(
        style: AppType.body.copyWith(color: ink),
        children: [
          for (var i = 0; i < parts.length; i++) ...[
            if (i > 0)
              TextSpan(
                text: '______',
                style: TextStyle(fontWeight: FontWeight.w700, color: accent),
              ),
            TextSpan(text: parts[i]),
          ],
        ],
      ),
    );
  }
}

/// Collapsed "পুরো সারাংশ ও সূত্র দেখুন": full summary, key people,
/// and tappable source links. Collapsed by default.
/// Full summary + sources (§8.1 Level 2, §9.3 evidence
/// accordion): the collapsed "full summary and sources" section,
/// now a NirjasAccordion (controlled mode: the parent owns the open
/// state, as before). The body is the summary text with linked
/// headwords, the key people, and the source rows.
class _FullSummary extends StatelessWidget {
  final StoryLayout layout;
  final String lang;
  final String newsLang;
  final AppState state;
  final bool open;
  final VoidCallback onToggle;

  /// App-wide linking: the full summary text links known headwords
  /// to their word detail pages, like the bullets.
  final LinkIndex linkIndex;
  final void Function(WordIndexEntry entry) onWordTap;

  const _FullSummary({
    required this.layout,
    required this.lang,
    required this.newsLang,
    required this.state,
    required this.open,
    required this.onToggle,
    required this.linkIndex,
    required this.onWordTap,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    final accent = AppColors.storyAccentFor(brightness);
    return NirjasAccordion(
      title: state.t('fullSummarySources'),
      tag: lang == 'bn' ? 'সূত্র' : 'Sources',
      fill: NirjasFill.sky,
      open: open,
      onToggle: (_) => onToggle(),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LinkedText(
            text: storyDigits(layout.fullSummary, newsLang),
            index: linkIndex.words,
            onWordTap: onWordTap,
            textAlign: TextAlign.justify,
            style: AppType.storyBody.copyWith(color: ink),
          ),
          if (layout.people.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s16),
            Text(
              state.t('keyPeople'),
              style: AppType.storyLabel.copyWith(color: secondary),
            ),
            const SizedBox(height: AppSpacing.s8),
            for (final p in layout.people)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.s12),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: AppShapes.dot,
                          color: accent,
                        ),
                        child: const SizedBox(width: 7, height: 7),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s12),
                    Expanded(
                      child: Text(
                        storyDigits(p, newsLang),
                        style: AppType.storyBody.copyWith(color: ink),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (layout.sources.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s16),
            Text(
              state.t('sourcesTitle'),
              style: AppType.storyLabel.copyWith(color: secondary),
            ),
            const SizedBox(height: AppSpacing.s8),
            for (final src in layout.sources)
              _SourceRow(src: src, lang: newsLang),
          ],
        ],
      ),
    );
  }
}

/// One tappable source row inside the collapsed section.
class _SourceRow extends StatelessWidget {
  final SourceRef src;
  final String lang;

  const _SourceRow({required this.src, required this.lang});

  String? _sourceDate() {
    final raw = src.date ?? '';
    final m = RegExp(r'\d{4}-\d{2}-\d{2}').firstMatch(raw);
    if (m == null) return null;
    return storyDigits(formatEditionDate(m.group(0)!, lang), lang);
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    final hairline = AppColors.storyHairlineFor(brightness);
    final date = _sourceDate();
    return Column(
      children: [
        InkWell(
          onTap: src.url != null ? () => openExternalUrl(src.url) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        src.publication,
                        style: AppType.caption
                            .copyWith(fontWeight: FontWeight.w700)
                            .copyWith(color: ink),
                      ),
                      if (src.headline.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.s4),
                        Text(
                          src.headline,
                          style: AppType.bodySmall
                              .copyWith(height: 1.5, color: secondary),
                        ),
                      ],
                      if (date != null) ...[
                        const SizedBox(height: AppSpacing.s4),
                        Text(
                          date,
                          style: AppType.meta.copyWith(color: secondary),
                        ),
                      ],
                    ],
                  ),
                ),
                if (src.url != null)
                  Icon(Icons.open_in_new,
                      size: AppIconSizes.small, color: secondary),
              ],
            ),
          ),
        ),
        Container(height: 1, color: hairline),
      ],
    );
  }
}

/// Share preview dialog: paper background, radius 12, the exact image
/// card the user will share. Renders to PNG while still mounted.
class _SharePreviewDialog extends StatelessWidget {
  final GlobalKey boundaryKey;
  final Edition edition;
  final Story story;
  final AppState state;

  const _SharePreviewDialog({
    required this.boundaryKey,
    required this.edition,
    required this.story,
    required this.state,
  });

  Future<void> _onShare(BuildContext context) async {
    String path = '';
    try {
      final boundary = boundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary != null) {
        final image = await boundary.toImage(pixelRatio: 3.0);
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        final bytes = byteData?.buffer.asUint8List();
        final dir = await ShareService.cacheDir();
        if (bytes != null && dir != null) {
          final file = File('$dir/share-${story.id}.png');
          await file.writeAsBytes(bytes);
          path = file.path;
        }
      }
    } catch (_) {
      path = '';
    }
    if (context.mounted) Navigator.of(context).pop(path);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(AppSpacing.screen),
      child: NirjasBlock(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RepaintBoundary(
              key: boundaryKey,
              child: _ShareCard(edition: edition, story: story, state: state),
            ),
            const SizedBox(height: AppSpacing.s12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                NirjasButton(
                  label: state.t('close'),
                  variant: NirjasButtonVariant.quiet,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: AppSpacing.s8),
                NirjasButton(
                  label: state.t('share'),
                  variant: NirjasButtonVariant.primary,
                  onPressed: () => _onShare(context),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Branded image card: white, radius 4, 1px ink border, 4px red rule
/// at the top, ink wordmark + date, headline, summary, relevance mark
/// + first source. No invented content.
class _ShareCard extends StatelessWidget {
  final Edition edition;
  final Story story;
  final AppState state;

  const _ShareCard({
    required this.edition,
    required this.story,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final newsLang = state.newsLang;
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.primaryFor(brightness);
    // The rendered share image: the kit's sharp card surface
    // (2px border + hard offset shadow) at the fixed 320 width.
    return SizedBox(
      width: 320,
      child: AppSurface(
        role: SurfaceRole.card,
        color: AppColors.surfaceFor(brightness),
        padding: EdgeInsets.zero,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(height: 4, color: accent),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen, AppSpacing.s12, AppSpacing.screen, 0),
              child: Row(
                children: [
                  Text(
                    state.t('appName'),
                    style: AppType.bodyStrong.copyWith(
                      color: AppColors.inkFor(brightness),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    formatEditionDate(edition.date, newsLang),
                    style: AppType.caption.copyWith(
                      color: AppColors.secondaryFor(brightness),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.screen),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    story.headlineIn(newsLang),
                    style: AppType.title.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.inkFor(brightness),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    story.summaryIn(newsLang),
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.caption.copyWith(
                      color: AppColors.secondaryFor(brightness),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  Row(
                    children: [
                      if (story.sourcePublications.isNotEmpty)
                        Flexible(
                          child: Text(
                            story.sourcePublications.first,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.caption.copyWith(
                              color: AppColors.secondaryFor(brightness),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The "Exam relevance" WHY (Addendum §8): a human-readable
/// reason, never a bare number like "9.0".
/// Priority: the story's own examRelevanceWhy; then a real count
/// of linked past-paper questions (only when the bank actually
/// contains linked, sourced questions — currently empty, so this
/// branch does not fire); then the syllabus topic + marks bucket;
/// finally the story's category as a plain reason.
String _examRelevanceReason(Story story, String lang, int pastPaperLinks) {
  final why = story.examRelevanceWhy?.trim();
  if (why != null && why.isNotEmpty) return why;
  if (pastPaperLinks > 0) {
    return lang == 'bn'
        ? 'এই বিষয়ের সঙ্গে ${storyDigits('$pastPaperLinks', lang)}টি অতীতের প্রশ্ন যুক্ত আছে'
        : 'Linked to $pastPaperLinks past-paper questions';
  }
  final topic = story.syllabusTopic?.trim();
  final bucket = story.marksBucket?.trim();
  if (topic != null && topic.isNotEmpty) {
    return bucket != null && bucket.isNotEmpty
        ? 'সিলেবাস: $topic · $bucket'
        : 'সিলেবাস: $topic';
  }
  if (bucket != null && bucket.isNotEmpty) return 'নম্বরের ধাপ: $bucket';
  return lang == 'bn'
      ? 'সাম্প্রতিক ঘটনা, পরীক্ষার সিলেবাসের সঙ্গে যুক্ত'
      : 'Current affairs, linked to the exam syllabus';
}

/// "Last verified" date for a story, as a Bangla date when the
/// stored value is ISO; the model already defaults lastVerified
/// to the article date, so this is also the "as of" date.
String? _verifiedDateText(Story story, String lang) {
  final raw = story.lastVerified ?? story.articleDate;
  if (raw == null || raw.trim().isEmpty) return null;
  final m = RegExp(r'\d{4}-\d{2}-\d{2}').firstMatch(raw);
  if (m != null) {
    return storyDigits(formatEditionDate(m.group(0)!, lang), lang);
  }
  return raw;
}

/// "Exam relevance" badge: the label + the WHY from
/// [_examRelevanceReason]. No numeric score is ever shown.
class _ExamRelevanceBadge extends StatelessWidget {
  final Story story;
  final String lang;
  final int pastPaperLinks;

  const _ExamRelevanceBadge({
    required this.story,
    required this.lang,
    required this.pastPaperLinks,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accentFor(brightness);
    // Exam-relevance callout: the kit's sharp card surface with an
    // accent border (2px, the kit's standard stroke).
    return AppSurface(
      role: SurfaceRole.card,
      color: AppColors.surfaceFor(brightness),
      borderColor: accent,
      padding: const EdgeInsets.all(AppSpacing.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.school_outlined,
                  size: AppIconSizes.small, color: accent),
              const SizedBox(width: AppSpacing.s8),
              // Merge fix (2026-11-26): the label must wrap at large
              // text scales — without Expanded this Row overflowed by
              // 253px at 200% text (story golden tests).
              Expanded(
                child: Text(
                  lang == 'bn' ? 'পরীক্ষার প্রাসঙ্গিকতা' : 'Exam relevance',
                  style: AppType.caption
                      .copyWith(color: accent, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(
            storyDigits(
              _examRelevanceReason(story, lang, pastPaperLinks),
              lang,
            ),
            textAlign: TextAlign.justify,
            style: AppType.bodySmall.copyWith(
                color: AppColors.inkFor(Theme.of(context).brightness)),
          ),
        ],
      ),
    );
  }
}

/// Source + "Last verified" line (Addendum §8): on the article and
/// on every quiz explanation shown from it. When the verification
/// date is unknown the line says so instead of inventing one.
class _SourceVerifiedLine extends StatelessWidget {
  final Story story;
  final String lang;

  const _SourceVerifiedLine({required this.story, required this.lang});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final source = story.sourcePublications.isNotEmpty
        ? story.sourcePublications.first
        : 'জানা যায়নি';
    final verified = _verifiedDateText(story, lang);
    return Text(
      'উৎস: $source · শেষ যাচাই: ${verified ?? 'জানা যায়নি'}',
      style: AppType.caption
          .copyWith(height: 1.6, color: AppColors.secondaryFor(brightness)),
    );
  }
}

/// "প্রমাণ দেখুন" button: opens the evidence drawer for this story.
class _ViewEvidenceButton extends StatelessWidget {
  final Story story;
  final AppState state;

  const _ViewEvidenceButton({required this.story, required this.state});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: NirjasButton(
        label: state.t('evTitle'),
        variant: NirjasButtonVariant.secondary,
        icon: Icons.verified_outlined,
        onPressed: () =>
            EvidenceDrawer.show(context, story: story, state: state),
      ),
    );
  }
}

/// The capsule's 3 likely MCQs (Addendum §2): the FIRST THREE from
/// the story's own learning-module mcq_practice — never invented.
/// Each shows its options with the correct one marked, plus its
/// explanation (when the module carries one) with the source +
/// "Last verified" label. No module / no MCQs → an honest note.
class _CapsuleMcqs extends StatelessWidget {
  final Story story;
  final String lang;

  const _CapsuleMcqs({required this.story, required this.lang});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final mcqs = (story.learningModule?.mcqPractice ?? const <LmMcq>[])
        .where((m) => isValidQuizOptions(
              [for (final k in m.optionKeys) m.options[k] ?? ''],
              m.optionKeys.indexOf(m.correct),
            ))
        .toList();
    if (mcqs.isEmpty) {
      return Text(
        'এই খবরের জন্য পরীক্ষার প্রশ্ন এখনও তৈরি হয়নি।',
        textAlign: TextAlign.justify,
        style: AppType.bodySmall
            .copyWith(height: 1.7, color: AppColors.secondaryFor(brightness)),
      );
    }
    final shown = mcqs.take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < shown.length; i++) ...[
          Text(
            'প্রশ্ন ${storyDigits('${i + 1}', lang)}: ${shown[i].question}',
            style: AppType.rowSummary.copyWith(
                color: AppColors.inkFor(Theme.of(context).brightness),
                fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.s8),
          for (final key in shown[i].optionKeys)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$key. ',
                    style: AppType.bodySmall.copyWith(
                        color: key == shown[i].correct
                            ? AppColors.storyTextAccentFor(brightness)
                            : null,
                        fontWeight: key == shown[i].correct
                            ? FontWeight.w800
                            : FontWeight.w400),
                  ),
                  Expanded(
                    child: Text(
                      shown[i].options[key] ?? '',
                      style: AppType.bodySmall.copyWith(
                          color: key == shown[i].correct
                              ? AppColors.storyTextAccentFor(brightness)
                              : null,
                          fontWeight: key == shown[i].correct
                              ? FontWeight.w700
                              : FontWeight.w400),
                    ),
                  ),
                  if (key == shown[i].correct)
                    Icon(
                      Icons.check_circle,
                      size: AppIconSizes.small,
                      color: AppColors.storyTextAccentFor(brightness),
                    ),
                ],
              ),
            ),
          // No explanation inline: the capsule shows the likely
          // questions + options only. The explanation lives in the
          // learning module's own MCQ section, revealed on tap
          // there — rendering it inline here exposed stored
          // explanation text (e.g. the QR story's 'NPSB-এর',
          // a hyphenated Bengali suffix on a Latin stem the
          // Phase 4 scan forbids) on every 2-minute view, and
          // gave the answer away before the reader tried.
          const SizedBox(height: AppSpacing.s4),
          _SourceVerifiedLine(story: story, lang: lang),
          if (i < shown.length - 1) ...[
            const SizedBox(height: AppSpacing.s12),
            Container(
              height: 1,
              color: AppColors.storyHairlineFor(brightness),
            ),
            const SizedBox(height: AppSpacing.s12),
          ],
        ],
      ],
    );
  }
}

/// One collapsible disclosure for a deep section on the 30s / 2min
/// layers (ONE article page, Rudro 2026-11-26 22:15). Closed by
/// default; children are built ONLY when opened, so a closed
/// section is present and reachable but adds no widgets to the
/// tree. বিস্তারিত renders the same sections expanded instead —
/// this widget is never used there.
/// "Explain simply" (§4): short Bengali paragraphs built ONLY
/// from the story's own one-liner, why-it-matters sentence and
/// first bullet — no new facts, no invented content. Clearly
/// labelled as an explanation layer, never replacing source text.
class _SimpleExplanation extends StatelessWidget {
  final Story story;
  final StoryLayout layout;
  final String lang;

  const _SimpleExplanation({
    required this.story,
    required this.layout,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final paragraphs = <String>[];
    void add(String? text) {
      final t = text?.trim();
      if (t != null && t.isNotEmpty && !paragraphs.contains(t)) {
        paragraphs.add(t);
      }
    }

    add(story.oneLinerIn(lang) ?? layout.oneLiner);
    add(layout.whySentence);
    if (layout.bullets.isNotEmpty) add(layout.bullets.first);
    if (paragraphs.isEmpty) return const SizedBox.shrink();
    // Plain-language summary box: the kit's sharp card surface.
    return AppSurface(
      role: SurfaceRole.cardSoft,
      color: AppColors.storySurfaceFor(brightness),
      padding: const EdgeInsets.all(AppSpacing.s12),
      margin: const EdgeInsets.only(bottom: AppSpacing.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'সহজ ব্যাখ্যা। এটি মূল লেখার বদলে নয়',
            style: AppType.bodySmall.copyWith(
                color: AppColors.inkFor(Theme.of(context).brightness),
                fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: AppSpacing.s8),
          for (final p in paragraphs) ...[
            Text(
              storyDigits(p, lang),
              textAlign: TextAlign.justify,
              style: AppType.rowSummary.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness),
                  height: 1.7),
            ),
            const SizedBox(height: AppSpacing.s8),
          ],
          Text(
            'এই ব্যাখ্যাটি খবরের নিজের বাক্য থেকে সাজানো, নতুন তথ্য যোগ করা হয়নি।',
            style: AppType.meta.copyWith(
                height: 1.6, color: AppColors.secondaryFor(brightness)),
          ),
        ],
      ),
    );
  }
}

/// 30-second layer (§4 + Exam Capsule, Addendum §2): headline +
/// key fact + one-sentence summary at the top, then the memory
/// hook, the "Exam relevance" badge with the WHY, the source +
/// "Last verified" line, and the evidence button. The memory hook
/// is the story's own memoryHook; when it is absent (or identical
/// to the one-liner) the one-liner itself is the hook and is NOT
/// rendered a second time.
/// ONE article page (Rudro 2026-11-26 22:15): the full detailed
/// content is present on this SAME page below the summary, as
/// [below] — disclosures closed by default, reachable by tapping.
/// The 30s view never removes the detailed content.
class _QuickReading extends StatelessWidget {
  final Story story;
  final StoryLayout layout;
  final String lang;
  final Color ink;
  final Color textAccent;
  final bool showHeadline;
  final int pastPaperLinks;
  final AppState state;
  final Widget? below;

  const _QuickReading({
    super.key,
    required this.story,
    required this.layout,
    required this.lang,
    required this.ink,
    required this.textAccent,
    this.showHeadline = true,
    required this.pastPaperLinks,
    required this.state,
    this.below,
  });

  @override
  Widget build(BuildContext context) {
    final one = story.oneLinerIn(lang) ?? layout.oneLiner;
    final firstTile = layout.tiles.isNotEmpty ? layout.tiles.first : null;
    final hook = story.memoryHook?.trim();
    final showHook = hook != null && hook.isNotEmpty && hook != one.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeadline) ...[
          Text(
            story.headlineIn(lang),
            style: AppType.storyHeadline.copyWith(color: ink),
          ),
          const SizedBox(height: AppSpacing.s16),
        ],
        if (firstTile != null) ...[
          const StoryLabelHeading(label: 'মূল সংখ্যা'),
          const SizedBox(height: AppSpacing.s8),
          Text(
            storyDigits(
              firstTile.label.isNotEmpty
                  ? '${firstTile.label}: ${firstTile.value}'
                  : firstTile.value,
              lang,
            ),
            style: AppType.title.copyWith(
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
        ],
        const StoryLabelHeading(label: 'এক লাইনে'),
        const SizedBox(height: AppSpacing.s8),
        // §9.3 essence block (sage) + key-fact stickers (max 3,
        // alternating tilt) for the 30-second view.
        NirjasBlock(
          fill: NirjasFill.sage,
          child: Text(
            storyDigits(one, lang),
            textAlign: TextAlign.justify,
            style: AppType.storyOneLiner.copyWith(color: ink),
          ),
        ),
        if (layout.tiles.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s16),
          Wrap(
            spacing: AppSpacing.s12,
            runSpacing: AppSpacing.s12,
            children: [
              for (var i = 0; i < layout.tiles.length && i < 3; i++)
                NirjasSticker(
                  label: storyDigits(
                    _stickerStatement(layout.tiles[i]),
                    lang,
                  ),
                  fill: const [
                    NirjasFill.sand,
                    NirjasFill.sky,
                    NirjasFill.blush,
                  ][i],
                  angle: const [-0.05, 0.04, -0.03][i],
                ),
            ],
          ),
        ],
        if (showHook) ...[
          const SizedBox(height: AppSpacing.s16),
          const StoryLabelHeading(label: 'মনে রাখার সূত্র'),
          const SizedBox(height: AppSpacing.s8),
          Text(
            storyDigits(hook, lang),
            textAlign: TextAlign.justify,
            style: AppType.storyBody.copyWith(color: ink),
          ),
        ],
        const SizedBox(height: AppSpacing.s20),
        _ExamRelevanceBadge(
          story: story,
          lang: lang,
          pastPaperLinks: pastPaperLinks,
        ),
        const SizedBox(height: AppSpacing.s8),
        _SourceVerifiedLine(story: story, lang: lang),
        const SizedBox(height: AppSpacing.s8),
        _ViewEvidenceButton(story: story, state: state),
        if (below != null) below!,
      ],
    );
  }
}

/// 2-minute layer (§4 + Exam Capsule, Addendum §2): bullets +
/// context + key numbers + source notes, all from the story's own
/// fields — plus the capsule: syllabus topic + marks bucket, 3
/// likely MCQs from the story's own learning-module mcq_practice
/// (never invented), source + "as of" date, the "Exam relevance"
/// badge and the evidence button. When the story has no module
/// MCQs, the capsule says so honestly instead of inventing
/// questions. The detailed content is present below as [below]
/// (disclosures, closed by default) — same page, never separate.
class _TwoMinReading extends StatelessWidget {
  final Story story;
  final StoryLayout layout;
  final String lang;
  final Color ink;
  final Color textAccent;
  final int pastPaperLinks;
  final AppState state;
  final Widget? below;

  /// False when the typographic banner already shows the headline:
  /// the headline then lives in the banner only, never twice.
  /// (Was missing: with a banner image the 2-minute layer — the
  /// default tier — showed no headline anywhere on the page.)
  final bool showHeadline;

  /// App-wide linking: bullets + summary fallback link known
  /// headwords, like the deep layer.
  final LinkIndex linkIndex;
  final void Function(WordIndexEntry entry) onWordTap;

  const _TwoMinReading({
    super.key,
    required this.story,
    required this.layout,
    required this.lang,
    required this.ink,
    required this.textAccent,
    required this.pastPaperLinks,
    required this.state,
    this.below,
    this.showHeadline = true,
    required this.linkIndex,
    required this.onWordTap,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.storyAccentFor(brightness);
    final topic = story.syllabusTopic?.trim();
    final bucket = story.marksBucket?.trim();
    // Q2 (Rudro 2026-11-27): the 2-minute tier shows the same
    // one-liner gist the 30s and detailed tiers show, from the
    // story's own verified one_liner — in the same essence-block
    // style (label + sage block) as the other tiers, above the
    // key facts. Hidden entirely when there is no complete gist,
    // as in the detailed tier.
    final one = story.oneLinerIn(lang) ?? layout.oneLiner;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeadline) ...[
          Text(
            story.headlineIn(lang),
            style: AppType.storyHeadline.copyWith(color: ink),
          ),
          const SizedBox(height: AppSpacing.s16),
        ],
        if (one.trim().isNotEmpty) ...[
          StoryLabelHeading(label: state.t('oneLiner')),
          const SizedBox(height: AppSpacing.s8),
          NirjasBlock(
            fill: NirjasFill.sage,
            child: Text(
              storyDigits(one, lang),
              textAlign: TextAlign.justify,
              style: AppType.storyOneLiner.copyWith(color: ink),
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
        ],
        const LearnSectionLabel('২ মিনিটে মূল কথা'),
        // §9.3: "What happened" lives in a Reading Block.
        NirjasReadingBlock(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (layout.bullets.isNotEmpty)
                for (final b in layout.bullets)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                    child: _LinkedBulletRow(
                      text: b,
                      lang: lang,
                      style: AppType.storyBody.copyWith(color: ink),
                      accent: accent,
                      linkIndex: linkIndex,
                      onWordTap: onWordTap,
                    ),
                  )
              else
                LinkedText(
                  text: storyDigits(story.summaryIn(lang), lang),
                  index: linkIndex.words,
                  onWordTap: onWordTap,
                  textAlign: TextAlign.justify,
                  style: AppType.storyBody.copyWith(color: ink),
                ),
            ],
          ),
        ),
        if (layout.whySentence != null) ...[
          const SizedBox(height: AppSpacing.s20),
          const StoryLabelHeading(label: 'কেন গুরুত্বপূর্ণ'),
          const SizedBox(height: AppSpacing.s8),
          Text(
            storyDigits(layout.whySentence!, lang),
            textAlign: TextAlign.justify,
            style: AppType.storyBody.copyWith(color: ink),
          ),
        ],
        if (layout.tiles.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s20),
          const StorySectionHeading(title: 'মনে রাখুন'),
          const SizedBox(height: AppSpacing.s12),
          RememberSection(
            tiles: layout.tiles,
            lang: lang,
            onCustomize: () => _openRememberBuilder(context, state),
          ),
        ],
        const SizedBox(height: AppSpacing.s20),
        _ExamRelevanceBadge(
          story: story,
          lang: lang,
          pastPaperLinks: pastPaperLinks,
        ),
        const SizedBox(height: AppSpacing.s12),
        const StorySectionHeading(title: 'পরীক্ষার ক্যাপসুল'),
        const SizedBox(height: AppSpacing.s8),
        Text(
          topic != null && topic.isNotEmpty
              ? 'সিলেবাস: $topic${bucket != null && bucket.isNotEmpty ? ' · $bucket' : ''}'
              : 'সিলেবাস: ${sectionName(sectionFor(story.category), lang)}${bucket != null && bucket.isNotEmpty ? ' · $bucket' : ''}',
          style: AppType.rowSummary
              .copyWith(color: ink, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.s12),
        _CapsuleMcqs(story: story, lang: lang),
        const SizedBox(height: AppSpacing.s12),
        _SourceVerifiedLine(story: story, lang: lang),
        const SizedBox(height: AppSpacing.s8),
        _ViewEvidenceButton(story: story, state: state),
        if (layout.sources.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s20),
          Text(
            'সূত্র: ${layout.sources.map((s) => s.publication).join(', ')}',
            style: AppType.caption.copyWith(
                height: 1.6, color: AppColors.secondaryFor(brightness)),
          ),
        ],
        const SizedBox(height: AppSpacing.s8),
        const SampleNote(
            '২ মিনিটের সংস্করণটি খবরের নিজের তথ্য থেকে সাজানো, নতুন কিছু যোগ করা হয়নি।'),
        if (below != null) below!,
      ],
    );
  }
}
