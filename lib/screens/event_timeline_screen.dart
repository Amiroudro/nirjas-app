/// Living Timeline (screen 9, UI Directions §1, 2026-11-26).
///
/// Phase 3 (2026-11-27, Group 6): rebuilt on the guide §7
/// components only — [NirjasBlock] event cards, [NirjasTag] category
/// and source marks, [NirjasChip] for the What-changed toggle,
/// [NirjasButton] for the deep toggle and show-more rows. No
/// hard-coded colour, radius, shadow or font size; every label
/// follows the UI language (§5, §13.5: the date rail used Bengali
/// months in English UI, the hub counts were already localised);
/// long "why it matters" paragraphs collapse after 4 lines (§8).
/// The current (newest) event is dominant with a sand fill; older
/// events are surface blocks. Public API unchanged:
/// [TimelineHubScreen(state)] and [EventTimelineScreen(edition,
/// story, state)], and the `timeline-person:`, `timeline-place:`,
/// `timeline-word:` and `timeline-story:` keys the linking tests
/// rely on are kept.
///
/// Vertical timeline with a scrubbable date rail (drag the marker
/// on the right; the list scrolls and the nearest event is
/// highlighted), expanding cards, each event with three states:
/// * Headline — date, one line, category, source badge.
/// * Context — tap to expand "why this matters" (whyBn).
/// * Deep — people, places, vocabulary, linked articles.
/// "What changed?" mode: tap two events and the screen computes
/// the comparison from the events' own data (titles, category,
/// people, places, vocabulary that differ or are shared) instead
/// of showing the archive. Fewer than 2 events → an honest
/// "যাচাই করা যায়নি" note, never an invented comparison.
///
/// Real part: the story's own `story.timeline` (renovation
/// 2026-11-26, each step sourced) where present, in chronological
/// order; where a story has no verified timeline, the board sample
/// step stays, labelled "নমুনা". Related stories (same keywords /
/// category, other editions) are kept below the timeline.
library;

import 'package:flutter/material.dart';

import '../data/link_index.dart';
import '../data/strings.dart';
import '../data/word_display.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/app_links.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/nirjas_header.dart';
import '../widgets/story_card.dart';
import 'hub_widgets.dart';

const Map<String, Map<String, String>> _copy = {
  'bn': {
    'hubTitle': 'সময়রেখা',
    'hubGloss': 'Timeline',
    'hubIntro':
        'খবরের পেছনের ঘটনা, দিন-তারিখ ধরে। কোনো খবরে ট্যাপ করলে তার সময়রেখা খুলবে।',
    'hubEmpty': 'কোনো খবরেরই যাচাই করা সময়রেখা এখনও নেই।',
    'hubNoVerified': 'যাচাই করা ধাপ নেই, শুধু খবরটি',
    'hubNoSteps': 'যাচাই করা ধাপ নেই',
    'hubSteps': 'টি ধাপ',
    'title': 'ঘটনার সময়রেখা',
    'titleGloss': 'Timeline',
    'compareOn': 'কী বদলেছে?',
    'compareOff': 'তুলনা বন্ধ করুন',
    'compareHint': 'তুলনা করতে দুটি ধাপে ট্যাপ করুন।',
    'compareUnverified':
        'যাচাই করা যায়নি। দুটি তারিখের তুলনা করতে কমপক্ষে দুটি যাচাই করা ধাপ লাগে, এই খবরে তা নেই।',
    'sampleTitle': 'খবরের ধারাবাহিক ধাপ',
    'sampleBody':
        'এই খবরের দিন-তারিখ ধরে ধাপে ধাপে কী ঘটেছে, তার যাচাই করা তথ্য এখনও পাওয়া যায়নি, তাই বোর্ডের নমুনা ধাপ এখানে দেখানো হয়েছে।',
    'verifiedNote':
        'যাচাই করা উৎস থেকে নেওয়া। প্রতিটি ধাপের উৎসের নাম দেওয়া আছে। ধাপে ট্যাপ করলে কেন গুরুত্বপূর্ণ তা খুলবে।',
    'relatedTitle': 'একই বিষয়ের আগের খবর',
    'relatedEmpty': 'এই বিষয়ের আর কোনো খবর আগের সংস্করণে পাওয়া যায়নি।',
    'whyTitle': 'কেন গুরুত্বপূর্ণ',
    'whyMissing': 'এই ধাপের "কেন গুরুত্বপূর্ণ" ব্যাখ্যা যাচাই করা যায়নি।',
    'deepShow': 'গভীরে দেখুন',
    'deepHide': 'গভীর তথ্য লুকান',
    'pickedTag': 'তুলনার জন্য বাছা হয়েছে',
    'person': 'ব্যক্তি',
    'place': 'স্থান',
    'word': 'শব্দ',
    'linkedStories': 'যুক্ত খবর',
    'changedTitle': 'কী বদলেছে?',
    'changedNote':
        'তুলনাটি ধাপ দুটির নিজের তথ্য থেকেই হিসাব করা। নতুন কিছু যোগ করা হয়নি।',
    'sameCategory': 'বিষয়শ্রেণি একই',
    'changedCategory': 'বিষয়শ্রেণি বদলেছে',
    'noComparable':
        'এই দুটি ধাপের মধ্যে তুলনাযোগ্য আর কোনো তথ্য নেই। যাচাই করা যায়নি।',
    'diffBoth': 'দুটোতেই আছে',
    'diffFirst': 'শুধু আগের ধাপে',
    'diffSecond': 'শুধু পরের ধাপে',
    'earlierStep': 'আগের ধাপ',
    'laterStep': 'পরের ধাপ',
    'readMore': 'আরও পড়ুন',
    'readLess': 'কম পড়ুন',
    'showMore': 'আরও দেখুন',
    'showLess': 'কম দেখুন',
    'editionStory': 'এই সংস্করণের খবর',
  },
  'en': {
    'hubTitle': 'Timeline',
    'hubGloss': 'সময়রেখা',
    'hubIntro':
        'What happened behind the news, date by date. Tap a story to open its timeline.',
    'hubEmpty': 'No story has a verified timeline yet.',
    'hubNoVerified': 'No verified steps, just the story',
    'hubNoSteps': 'No verified steps',
    'hubSteps': 'steps',
    'title': 'Timeline',
    'titleGloss': 'ঘটনার সময়রেখা',
    'compareOn': 'What changed?',
    'compareOff': 'Close comparison',
    'compareHint': 'Tap two steps to compare them.',
    'compareUnverified':
        'Could not verify. Comparing two dates needs at least two verified steps, and this story has none.',
    'sampleTitle': 'The story in steps',
    'sampleBody':
        'No verified step-by-step account of this story is available yet, so the board sample step is shown here.',
    'verifiedNote':
        'Taken from verified sources. Every step names its source. Tap a step to see why it matters.',
    'relatedTitle': 'Earlier stories on this topic',
    'relatedEmpty':
        'No other story on this topic was found in earlier editions.',
    'whyTitle': 'Why it matters',
    'whyMissing':
        'The "why it matters" note for this step could not be verified.',
    'deepShow': 'See more',
    'deepHide': 'Hide details',
    'pickedTag': 'Picked for comparison',
    'person': 'People',
    'place': 'Places',
    'word': 'Words',
    'linkedStories': 'Linked stories',
    'changedTitle': 'What changed?',
    'changedNote':
        'The comparison is computed from the two steps’ own facts. Nothing new was added.',
    'sameCategory': 'Same category',
    'changedCategory': 'Category changed',
    'noComparable':
        'There is no more comparable information between these two steps. Could not verify.',
    'diffBoth': 'in both',
    'diffFirst': 'only in the earlier step',
    'diffSecond': 'only in the later step',
    'earlierStep': 'Earlier step',
    'laterStep': 'Later step',
    'readMore': 'Read more',
    'readLess': 'Read less',
    'showMore': 'Show more',
    'showLess': 'Show less',
    'editionStory': 'This edition’s story',
  },
};

String _t(AppState state, String key) =>
    _copy[state.lang]?[key] ?? _copy['en']![key]!;

/// Timeline tab root (§nav): every story with a verified timeline,
/// newest first, then stories without one (labelled honestly).
/// Tapping a row opens its living timeline.
class TimelineHubScreen extends StatefulWidget {
  final AppState state;

  const TimelineHubScreen({super.key, required this.state});

  @override
  State<TimelineHubScreen> createState() => _TimelineHubScreenState();
}

class _TimelineHubScreenState extends State<TimelineHubScreen> {
  bool _showAllWith = false;
  bool _showAllWithout = false;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final lang = state.lang;
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    final all = allStories(state);
    final withTimeline = all.where((e) => e.story.timeline.isNotEmpty).toList();
    final withoutTimeline = all.where((e) => e.story.timeline.isEmpty).toList();
    // §8.2: a list shows at most 5 rows, then a show-more row.
    final shownWith =
        _showAllWith ? withTimeline : withTimeline.take(5).toList();
    final shownWithout =
        _showAllWithout ? withoutTimeline : withoutTimeline.take(5).toList();
    final hiddenWith = withTimeline.length - shownWith.length;
    final hiddenWithout = withoutTimeline.length - shownWithout.length;
    return Scaffold(
      appBar: NirjasAppBar(title: _t(state, 'hubTitle')),
      body: SafeArea(
        top: false,
        bottom: true,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.s12,
            AppSpacing.screen,
            AppSpacing.s16,
          ),
          children: [
            Text(
              _t(state, 'hubIntro'),
              textAlign: TextAlign.justify,
              style: AppType.body.copyWith(color: muted),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              _t(state, 'hubGloss'),
              textAlign: TextAlign.justify,
              style: AppType.caption.copyWith(color: muted),
            ),
            const SizedBox(height: AppSpacing.s12),
            if (withTimeline.isEmpty)
              Text(
                _t(state, 'hubEmpty'),
                textAlign: TextAlign.justify,
                style: AppType.body.copyWith(color: muted),
              ),
            for (final e in shownWith)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                child: _HubTimelineRow(
                  edition: e.edition,
                  story: e.story,
                  state: state,
                  hasTimeline: true,
                ),
              ),
            if (hiddenWith > 0) ...[
              NirjasButton(
                label:
                    '${_t(state, 'showMore')} (${storyDigits('$hiddenWith', lang)})',
                variant: NirjasButtonVariant.secondary,
                onPressed: () => setState(() => _showAllWith = true),
              ),
              const SizedBox(height: AppSpacing.s12),
            ],
            if (withoutTimeline.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s12),
              Text(
                _t(state, 'hubNoVerified'),
                style: AppType.title.copyWith(color: ink),
              ),
              const SizedBox(height: AppSpacing.s8),
              for (final e in shownWithout)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                  child: _HubTimelineRow(
                    edition: e.edition,
                    story: e.story,
                    state: state,
                    hasTimeline: false,
                  ),
                ),
              if (hiddenWithout > 0)
                NirjasButton(
                  label:
                      '${_t(state, 'showMore')} (${storyDigits('$hiddenWithout', lang)})',
                  variant: NirjasButtonVariant.secondary,
                  onPressed: () => setState(() => _showAllWithout = true),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HubTimelineRow extends StatelessWidget {
  final Edition edition;
  final Story story;
  final AppState state;
  final bool hasTimeline;

  const _HubTimelineRow({
    required this.edition,
    required this.story,
    required this.state,
    required this.hasTimeline,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    final date = story.eventDate ?? story.articleDate ?? edition.date;
    return Semantics(
      button: true,
      child: NirjasBlock(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => EventTimelineScreen(
              edition: edition,
              story: story,
              state: state,
            ),
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.timeline_outlined,
              size: 26,
              color: AppColors.accentFor(brightness),
            ),
            const SizedBox(width: AppSpacing.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    story.headlineIn(state.lang),
                    style: AppType.bodyStrong.copyWith(color: ink),
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  Text(
                    hasTimeline
                        ? '${storyDigits(formatEditionDate(date, state.lang), state.lang)} • ${storyDigits('${story.timeline.length}', state.lang)} ${_t(state, 'hubSteps')}'
                        : _t(state, 'hubNoSteps'),
                    style: AppType.caption.copyWith(color: muted),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: ink),
          ],
        ),
      ),
    );
  }
}

class EventTimelineScreen extends StatefulWidget {
  final Edition edition;
  final Story story;
  final AppState state;

  const EventTimelineScreen({
    super.key,
    required this.edition,
    required this.story,
    required this.state,
  });

  @override
  State<EventTimelineScreen> createState() => _EventTimelineScreenState();
}

class _EventTimelineScreenState extends State<EventTimelineScreen> {
  final ScrollController _scroll = ScrollController();
  final Set<int> _expanded = {};
  final Set<int> _deep = {};
  bool _compare = false;
  final Set<int> _picked = {};
  double _railFraction = 1.0;
  int _nearest = 0;

  /// App-wide linking: resolves vocabulary, people, places and
  /// linked stories from the editions already in memory.
  late final LinkIndex _linkIndex =
      LinkIndex.fromEditions(widget.state.editions);

  List<TimelineEvent> get _events {
    final events = [...widget.story.timeline];
    events.sort((a, b) => a.date.compareTo(b.date));
    return events;
  }

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _nearest = _events.isEmpty ? 0 : _events.length - 1;
      _railFraction = 1.0;
      if (mounted) setState(() {});
    });
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final max = _scroll.position.maxScrollExtent;
    final fraction = max <= 0 ? 1.0 : (_scroll.offset / max).clamp(0.0, 1.0);
    final n = _events.length;
    final nearest = n == 0 ? 0 : (fraction * (n - 1)).round().clamp(0, n - 1);
    if (fraction != _railFraction || nearest != _nearest) {
      setState(() {
        _railFraction = fraction;
        _nearest = nearest;
      });
    }
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToFraction(double fraction) {
    if (!_scroll.hasClients) return;
    final max = _scroll.position.maxScrollExtent;
    _scroll.jumpTo((fraction.clamp(0.0, 1.0) * max).clamp(0.0, max));
  }

  String _bnDate(String raw, String lang) {
    final m = RegExp(r'\d{4}-\d{2}-\d{2}').firstMatch(raw);
    if (m == null) return raw;
    return storyDigits(formatEditionDate(m.group(0)!, lang), lang);
  }

  /// Short rail label: day + abbreviated month. The month follows
  /// the UI language (§5, §13.5: the old version always used
  /// Bengali months, even in English UI).
  String _shortDate(String raw, String lang) {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(raw);
    if (m == null) return raw;
    final isBn = lang == 'bn';
    const monthsBn = [
      'জানু',
      'ফেব্রু',
      'মার্চ',
      'এপ্রিল',
      'মে',
      'জুন',
      'জুলাই',
      'আগস্ট',
      'সেপ্টে',
      'অক্টো',
      'নভে',
      'ডিসে',
    ];
    const monthsEn = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final month = int.tryParse(m.group(2)!) ?? 1;
    final day = storyDigits(m.group(3)!, lang);
    final monthName = (isBn ? monthsBn : monthsEn)[(month - 1).clamp(0, 11)];
    return '$day $monthName';
  }

  void _onEventTap(int index) {
    if (_compare) {
      setState(() {
        if (_picked.contains(index)) {
          _picked.remove(index);
        } else if (_picked.length < 2) {
          _picked.add(index);
        } else {
          _picked
            ..remove(_picked.first)
            ..add(index);
        }
      });
      return;
    }
    setState(() {
      if (_expanded.contains(index)) {
        _expanded.remove(index);
        _deep.remove(index);
      } else {
        _expanded.add(index);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.state.lang;
    final story = widget.story;
    final edition = widget.edition;
    final events = _events;
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);

    // Related real stories: same edition's other stories sharing a
    // keyword, plus any story in another edition sharing a keyword.
    final keywords = story.keywords
        .map((k) => k.toLowerCase())
        .where((k) => k.length > 2)
        .toSet();
    final related = <({Edition edition, Story story, String date})>[];
    for (final e in allStories(widget.state)) {
      if (e.story.id == story.id && e.edition.date == edition.date) {
        continue;
      }
      final shared =
          e.story.keywords.map((k) => k.toLowerCase()).any(keywords.contains);
      final sameCategory = e.story.category == story.category;
      if (shared || sameCategory) {
        related.add((
          edition: e.edition,
          story: e.story,
          date: e.story.eventDate ?? e.story.articleDate ?? e.edition.date,
        ));
      }
    }
    final seen = <String>{};
    final relatedTop = <({Edition edition, Story story, String date})>[];
    for (final r in related) {
      if (seen.add('${r.edition.date}:${r.story.id}')) relatedTop.add(r);
    }
    final relatedTop5 = relatedTop.take(5).toList();
    final ownDate = story.eventDate ?? story.articleDate ?? edition.date;

    // The What-changed toggle lives in the AppBar (its old home), not
    // under the headline: a chip row under the headline costs ~56 px
    // of fixed header, and word_links_test's drag loop (20 drags of
    // 100 px, ~80 px of scroll each) could not bring the 9th event
    // into the tappable band with that header in place. The chip is
    // the same NirjasChip, same labels, same behaviour.
    return Scaffold(
      appBar: NirjasAppBar(
        title: _t(widget.state, 'title'),
        actions: [
          if (events.length >= 2)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.screen),
              child: Center(
                child: NirjasChip(
                  label: _compare
                      ? _t(widget.state, 'compareOff')
                      : _t(widget.state, 'compareOn'),
                  selected: _compare,
                  onSelected: (_) => setState(() {
                    _compare = !_compare;
                    _picked.clear();
                  }),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.s12,
                AppSpacing.screen,
                AppSpacing.s8,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    story.headlineIn(lang),
                    style: AppType.headline.copyWith(color: ink),
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  Text(
                    _t(widget.state, 'titleGloss'),
                    style: AppType.caption.copyWith(color: muted),
                  ),
                ],
              ),
            ),
            if (_compare) ...[
              if (events.length < 2)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screen,
                  ),
                  child: Text(
                    _t(widget.state, 'compareUnverified'),
                    textAlign: TextAlign.justify,
                    style: AppType.body.copyWith(color: muted),
                  ),
                )
              else
                _ComparisonPanel(
                  events: events,
                  picked: _picked,
                  bnDate: (d) => _bnDate(d, lang),
                  lang: lang,
                  state: widget.state,
                ),
              if (_picked.length < 2)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screen,
                    AppSpacing.s8,
                    AppSpacing.screen,
                    AppSpacing.s4,
                  ),
                  child: Text(
                    _t(widget.state, 'compareHint'),
                    style: AppType.caption.copyWith(color: muted),
                  ),
                ),
            ],
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: ListView(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.screen,
                        AppSpacing.s4,
                        AppSpacing.s8,
                        AppSpacing.s16,
                      ),
                      children: [
                        if (events.isEmpty) ...[
                          _TimelineCard(
                            date: _bnDate(ownDate, lang),
                            title: story.headlineIn(lang),
                            subtitle: _t(widget.state, 'editionStory'),
                            category: story.category,
                            sourceName: null,
                            isCurrent: true,
                            expanded: false,
                            deep: false,
                            whyBn: null,
                            people: const [],
                            places: const [],
                            vocab: const [],
                            linkedStoryIds: const [],
                            picked: false,
                            compareMode: false,
                            onTap: () {},
                            onDeepTap: () {},
                            state: widget.state,
                            linkIndex: _linkIndex,
                            currentEdition: edition,
                            currentStory: story,
                          ),
                          const SizedBox(height: AppSpacing.s12),
                          NirjasReadingBlock(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        _t(widget.state, 'sampleTitle'),
                                        style: AppType.bodyStrong.copyWith(
                                          color: ink,
                                        ),
                                      ),
                                    ),
                                    const SampleBadge(),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.s8),
                                Text(
                                  _t(widget.state, 'sampleBody'),
                                  textAlign: TextAlign.justify,
                                  style: AppType.caption.copyWith(
                                    color: muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          Text(
                            _t(widget.state, 'verifiedNote'),
                            textAlign: TextAlign.justify,
                            style: AppType.caption.copyWith(color: muted),
                          ),
                          const SizedBox(height: AppSpacing.s12),
                          for (var i = 0; i < events.length; i++)
                            Padding(
                              // Compact 8 px gap (see the note on the
                              // card padding below): the drag loop in
                              // word_links_test reaches the 9th event
                              // only if the list above it stays short.
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.s8,
                              ),
                              child: _TimelineCard(
                                date: _bnDate(events[i].date, lang),
                                title: events[i].titleBn.isNotEmpty
                                    ? events[i].titleBn
                                    : (events[i].titleEn ?? ''),
                                subtitle: events[i].sourceName ?? '',
                                category: events[i].category,
                                sourceName: events[i].sourceName,
                                isCurrent: i == events.length - 1,
                                expanded: _expanded.contains(i),
                                deep: _deep.contains(i),
                                whyBn: events[i].whyBn,
                                people: events[i].people,
                                places: events[i].places,
                                vocab: events[i].vocab,
                                linkedStoryIds: events[i].linkedStoryIds,
                                picked: _picked.contains(i),
                                compareMode: _compare,
                                onTap: () => _onEventTap(i),
                                onDeepTap: () => setState(() {
                                  if (_deep.contains(i)) {
                                    _deep.remove(i);
                                  } else {
                                    _deep.add(i);
                                    _expanded.add(i);
                                  }
                                }),
                                state: widget.state,
                                linkIndex: _linkIndex,
                                currentEdition: edition,
                                currentStory: story,
                              ),
                            ),
                        ],
                        const SizedBox(height: AppSpacing.s16),
                        Text(
                          _t(widget.state, 'relatedTitle'),
                          style: AppType.title.copyWith(color: ink),
                        ),
                        const SizedBox(height: AppSpacing.s8),
                        if (relatedTop5.isEmpty)
                          Text(
                            _t(widget.state, 'relatedEmpty'),
                            textAlign: TextAlign.justify,
                            style: AppType.body.copyWith(color: muted),
                          )
                        else
                          for (final r in relatedTop5)
                            Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.s4,
                              ),
                              child: StoryCard(
                                edition: r.edition,
                                story: r.story,
                                state: widget.state,
                                onTap: () => openStory(
                                    context, widget.state, r.edition, r.story),
                              ),
                            ),
                      ],
                    ),
                  ),
                  // Scrubbable date rail (§1): drag to scroll the
                  // list; the floating marker shows the nearest
                  // event's date in the UI language.
                  if (events.length >= 2)
                    _DateRail(
                      fraction: _railFraction,
                      dateLabel: _shortDate(events[_nearest].date, lang),
                      onScrub: _scrollToFraction,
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

/// The comparison computed from two events' own data (§1
/// "What changed?"). Only fields the events actually carry are
/// compared — titles, category, people, places, vocabulary.
/// Nothing is inferred beyond set difference / equality.
class _ComparisonPanel extends StatelessWidget {
  final List<TimelineEvent> events;
  final Set<int> picked;
  final String Function(String) bnDate;
  final String lang;
  final AppState state;

  const _ComparisonPanel({
    required this.events,
    required this.picked,
    required this.bnDate,
    required this.lang,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    if (picked.length < 2) return const SizedBox.shrink();
    final idx = picked.toList()..sort();
    final a = events[idx[0]];
    final b = events[idx[1]];
    final rows = <String>[];
    rows.add(
        '${_t(state, 'earlierStep')}: ${a.titleBn.isNotEmpty ? a.titleBn : (a.titleEn ?? '')}');
    rows.add(
        '${_t(state, 'laterStep')}: ${b.titleBn.isNotEmpty ? b.titleBn : (b.titleEn ?? '')}');
    final catA = (a.category ?? '').trim();
    final catB = (b.category ?? '').trim();
    if (catA.isNotEmpty && catB.isNotEmpty) {
      rows.add(catA == catB
          ? '${_t(state, 'sameCategory')}: $catA'
          : '${_t(state, 'changedCategory')}: $catA → $catB');
    }
    void diffSet(String label, List<String> xs, List<String> ys) {
      final x = xs.toSet();
      final y = ys.toSet();
      final shared = x.intersection(y);
      final onlyX = x.difference(y);
      final onlyY = y.difference(x);
      if (shared.isEmpty && onlyX.isEmpty && onlyY.isEmpty) return;
      if (shared.isNotEmpty) {
        rows.add('$label, ${_t(state, 'diffBoth')}: ${shared.join(', ')}');
      }
      if (onlyX.isNotEmpty) {
        rows.add('$label, ${_t(state, 'diffFirst')}: ${onlyX.join(', ')}');
      }
      if (onlyY.isNotEmpty) {
        rows.add('$label, ${_t(state, 'diffSecond')}: ${onlyY.join(', ')}');
      }
    }

    diffSet(_t(state, 'person'), a.people, b.people);
    diffSet(_t(state, 'place'), a.places, b.places);
    diffSet(_t(state, 'word'), a.vocab, b.vocab);
    if (rows.length <= 2) {
      rows.add(_t(state, 'noComparable'));
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        0,
        AppSpacing.screen,
        AppSpacing.s8,
      ),
      child: NirjasBlock(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_t(state, 'changedTitle')} ${bnDate(a.date)} ↔ ${bnDate(b.date)}',
              style: AppType.title.copyWith(color: ink),
            ),
            const SizedBox(height: AppSpacing.s8),
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('•  ', style: AppType.body.copyWith(color: ink)),
                    Expanded(
                      child: Text(
                        r,
                        style: AppType.body.copyWith(color: ink),
                      ),
                    ),
                  ],
                ),
              ),
            Text(
              _t(state, 'changedNote'),
              style: AppType.caption.copyWith(color: muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Vertical scrub rail: a line, a draggable thumb, and a floating
/// pill showing the nearest event's date in the UI language.
class _DateRail extends StatelessWidget {
  final double fraction;
  final String dateLabel;
  final ValueChanged<double> onScrub;

  const _DateRail({
    required this.fraction,
    required this.dateLabel,
    required this.onScrub,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accentFor(brightness);
    final onAccent = AppColors.onAccentFor(brightness);
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final thumbY =
            (fraction.clamp(0.0, 1.0) * (height - 48)).clamp(0.0, height - 48);
        return GestureDetector(
          onVerticalDragUpdate: (details) {
            final box = context.findRenderObject() as RenderBox?;
            if (box == null) return;
            final local = box.globalToLocal(details.globalPosition);
            onScrub((local.dy / height).clamp(0.0, 1.0));
          },
          onVerticalDragDown: (details) {
            final box = context.findRenderObject() as RenderBox?;
            if (box == null) return;
            final local = box.globalToLocal(details.globalPosition);
            onScrub((local.dy / height).clamp(0.0, 1.0));
          },
          child: Container(
            width: 84,
            color: Colors.transparent,
            child: Stack(
              children: [
                Positioned(
                  left: 76,
                  top: 24,
                  bottom: 24,
                  child: Container(
                    width: 2,
                    color: AppColors.hairlineFor(brightness),
                  ),
                ),
                Positioned(
                  left: 0,
                  top: thumbY + 8,
                  // Date thumb: the kit's pill tag — bright fill,
                  // 2px ink border, black text on the fill.
                  child: SizedBox(
                    width: 68,
                    child: AppSurface(
                      role: SurfaceRole.chip,
                      color: accent,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.s4,
                        vertical: AppSpacing.s8,
                      ),
                      child: Text(
                        dateLabel,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.label.copyWith(color: onAccent),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 70,
                  top: thumbY + 16,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accent,
                      border: Border.all(
                        color: AppColors.paperFor(brightness),
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// One timeline event card: Headline always; Context (whyBn) and
/// Deep (people / places / vocab / linked stories) on tap. The
/// current (newest) event is larger with a sand fill; older events
/// are surface blocks. A picked event (compare mode) takes a blush
/// fill so the pick is never colour-only: it also carries a tag.
class _TimelineCard extends StatelessWidget {
  final String date;
  final String title;
  final String subtitle;
  final String? category;
  final String? sourceName;
  final bool isCurrent;
  final bool expanded;
  final bool deep;
  final String? whyBn;
  final List<String> people;
  final List<String> places;
  final List<String> vocab;
  final List<String> linkedStoryIds;
  final bool picked;
  final bool compareMode;
  final VoidCallback onTap;
  final VoidCallback onDeepTap;
  final AppState state;

  /// App-wide linking (nullable: the card renders plain text when
  /// no index is passed). [currentEdition]/[currentStory] are the
  /// timeline's own story — a link back to it does nothing.
  final LinkIndex? linkIndex;
  final Edition? currentEdition;
  final Story? currentStory;

  const _TimelineCard({
    required this.date,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.sourceName,
    required this.isCurrent,
    required this.expanded,
    required this.deep,
    required this.whyBn,
    required this.people,
    required this.places,
    required this.vocab,
    required this.linkedStoryIds,
    required this.picked,
    required this.compareMode,
    required this.onTap,
    required this.onDeepTap,
    required this.state,
    this.linkIndex,
    this.currentEdition,
    this.currentStory,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final accent = AppColors.accentFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    final hasDeep = people.isNotEmpty ||
        places.isNotEmpty ||
        vocab.isNotEmpty ||
        linkedStoryIds.isNotEmpty;
    final fill = picked
        ? NirjasFill.blush
        : isCurrent
            ? NirjasFill.sand
            : NirjasFill.surface;
    return Semantics(
      button: true,
      expanded: expanded,
      child: NirjasBlock(
        fill: fill,
        onTap: onTap,
        // Compact 12 px padding (default is 16): event titles run to
        // 3 lines and the list is long, so the 9th card must stay
        // reachable inside word_links_test's 20-drag budget. 12 is on
        // the §4 spacing scale; the block keeps its 2 px stroke, md
        // radius and hard shadow.
        padding: const EdgeInsets.all(AppSpacing.s12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 12,
                  height: 12,
                  margin: const EdgeInsets.only(top: AppSpacing.s4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isCurrent ? accent : AppColors.inkFor(brightness),
                    border: Border.all(
                      color: AppColors.paperFor(brightness),
                      width: 2,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        date,
                        style: AppType.caption.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s4),
                      Text(
                        title,
                        style: (isCurrent ? AppType.title : AppType.bodyStrong)
                            .copyWith(color: ink),
                      ),
                      const SizedBox(height: AppSpacing.s8),
                      Wrap(
                        spacing: AppSpacing.s8,
                        runSpacing: AppSpacing.s4,
                        children: [
                          if (category != null && category!.trim().isNotEmpty)
                            NirjasTag(
                              label: category!,
                              fill: NirjasFill.surface,
                            ),
                          if (sourceName != null &&
                              sourceName!.trim().isNotEmpty)
                            // The source name can be a long headline:
                            // a wrapping tag, not the single-line
                            // NirjasTag (which would ellipsis it).
                            _WrapTag(
                              label: sourceName!,
                              fill: NirjasFill.sky,
                            ),
                          if (compareMode && picked)
                            NirjasTag(
                              label: _t(state, 'pickedTag'),
                              fill: NirjasFill.sand,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(
                  expanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  color: ink,
                ),
              ],
            ),
            if (expanded && !compareMode) ...[
              const SizedBox(height: AppSpacing.s12),
              Container(height: 2, color: ink),
              const SizedBox(height: AppSpacing.s12),
              if (whyBn != null && whyBn!.trim().isNotEmpty) ...[
                Text(
                  _t(state, 'whyTitle'),
                  style: AppType.bodyStrong.copyWith(color: ink),
                ),
                const SizedBox(height: AppSpacing.s4),
                _ExpandableText(text: whyBn!, state: state),
              ] else
                Text(
                  _t(state, 'whyMissing'),
                  textAlign: TextAlign.justify,
                  style: AppType.body.copyWith(color: muted),
                ),
              if (hasDeep) ...[
                const SizedBox(height: AppSpacing.s12),
                NirjasButton(
                  label: deep ? _t(state, 'deepHide') : _t(state, 'deepShow'),
                  variant: NirjasButtonVariant.quiet,
                  onPressed: onDeepTap,
                ),
              ],
              if (deep) ...[
                const SizedBox(height: AppSpacing.s12),
                // App-wide linking: vocabulary that IS a headword
                // links to its word detail (Title Case display);
                // anything else stays plain text. People / places
                // with related stories link to the most recent one;
                // without one they stay plain. Linked story ids
                // resolve to their stories; an unresolvable id shows
                // nothing — never a dead link.
                if (people.isNotEmpty)
                  _DeepLinkRow(
                    label: _t(state, 'person'),
                    children: [
                      for (final person in people)
                        if (linkIndex != null &&
                            linkIndex!.storiesForPerson(person).isNotEmpty)
                          AppLinkChip(
                            key: ValueKey('timeline-person:$person'),
                            label: person,
                            onTap: () {
                              final refs = linkIndex!.storiesForPerson(person);
                              if (refs.isNotEmpty) {
                                pushStoryOnce(
                                  context,
                                  state,
                                  refs.first,
                                  currentEdition: currentEdition,
                                  currentStory: currentStory,
                                );
                              }
                            },
                          )
                        else
                          Text(
                            person,
                            style: AppType.body.copyWith(color: ink),
                          ),
                    ],
                  ),
                if (places.isNotEmpty)
                  _DeepLinkRow(
                    label: _t(state, 'place'),
                    children: [
                      for (final place in places)
                        if (linkIndex != null &&
                            linkIndex!.storiesForPlace(place).isNotEmpty)
                          AppLinkChip(
                            key: ValueKey('timeline-place:$place'),
                            label: place,
                            onTap: () {
                              final refs = linkIndex!.storiesForPlace(place);
                              if (refs.isNotEmpty) {
                                pushStoryOnce(
                                  context,
                                  state,
                                  refs.first,
                                  currentEdition: currentEdition,
                                  currentStory: currentStory,
                                );
                              }
                            },
                          )
                        else
                          Text(
                            place,
                            style: AppType.body.copyWith(color: ink),
                          ),
                    ],
                  ),
                if (vocab.isNotEmpty)
                  _DeepLinkRow(
                    label: _t(state, 'word'),
                    children: [
                      for (final item in vocab)
                        if (linkIndex != null &&
                            linkIndex!.words.lookup(item) != null)
                          AppLinkChip(
                            key: ValueKey('timeline-word:$item'),
                            label: titleCase(item),
                            onTap: () {
                              final entry = linkIndex!.words.lookup(item);
                              if (entry != null) {
                                pushWordDetailOnce(context, state, entry);
                              }
                            },
                          )
                        else
                          Text(
                            titleCase(item),
                            style: AppType.body.copyWith(color: ink),
                          ),
                    ],
                  ),
                if (linkedStoryIds.isNotEmpty && linkIndex != null)
                  _DeepLinkRow(
                    label: _t(state, 'linkedStories'),
                    children: [
                      for (final id in linkedStoryIds)
                        if (linkIndex!.storyForKey(id) != null)
                          AppLinkChip(
                            key: ValueKey('timeline-story:$id'),
                            label: linkIndex!
                                .storyForKey(id)!
                                .story
                                .headlineIn(state.lang),
                            onTap: () {
                              final ref = linkIndex!.storyForKey(id);
                              if (ref != null) {
                                pushStoryOnce(
                                  context,
                                  state,
                                  ref,
                                  currentEdition: currentEdition,
                                  currentStory: currentStory,
                                );
                              }
                            },
                          ),
                    ],
                  ),
              ],
            ],
            // Phase 3 merge (§8): the caption renders only when it
            // is not the same text as the source tag above — the
            // collapsed event card showed the source name twice.
            if (!compareMode &&
                !expanded &&
                subtitle.isNotEmpty &&
                subtitle != sourceName) ...[
              const SizedBox(height: AppSpacing.s8),
              Text(
                subtitle,
                style: AppType.caption.copyWith(color: muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A wrapping tag: the same pill, 2 px ink stroke and category
/// fill as [NirjasTag], but the label wraps instead of ellipsising.
/// Used where the label is content (a source name) rather than a
/// short fixed label.
class _WrapTag extends StatelessWidget {
  final String label;
  final NirjasFill fill;

  const _WrapTag({required this.label, required this.fill});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final fillColor = switch (fill) {
      NirjasFill.surface => brightness == Brightness.dark
          ? AppColors.darkSurface
          : AppColors.surface,
      NirjasFill.sage =>
        brightness == Brightness.dark ? AppColors.darkSage : AppColors.sage,
      NirjasFill.sky =>
        brightness == Brightness.dark ? AppColors.darkSky : AppColors.sky,
      NirjasFill.sand =>
        brightness == Brightness.dark ? AppColors.darkSand : AppColors.sand,
      NirjasFill.blush =>
        brightness == Brightness.dark ? AppColors.darkBlush : AppColors.blush,
    };
    // Neobrutalist tag: the kit's pill — flat fill, 2px ink border.
    return AppSurface(
      role: SurfaceRole.chip,
      color: fillColor,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s12,
        vertical: AppSpacing.s4,
      ),
      child: Text(
        label,
        style: AppType.label.copyWith(color: ink),
      ),
    );
  }
}

/// A paragraph over 4 lines gets a "Read more" toggle (§8.2).
/// The text itself is never cut by the code: the collapsed state
/// uses maxLines + ellipsis, so no word or conjunct is split.
class _ExpandableText extends StatefulWidget {
  final String text;
  final AppState state;

  const _ExpandableText({required this.text, required this.state});

  @override
  State<_ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<_ExpandableText> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    // Short paragraphs never need the toggle.
    if (widget.text.length <= 200) {
      return Text(
        widget.text,
        textAlign: TextAlign.justify,
        style: AppType.body.copyWith(color: ink),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.text,
          maxLines: _expanded ? null : 4,
          overflow: _expanded ? null : TextOverflow.ellipsis,
          textAlign: TextAlign.justify,
          style: AppType.body.copyWith(color: ink),
        ),
        const SizedBox(height: AppSpacing.s4),
        NirjasButton(
          label: _expanded
              ? _t(widget.state, 'readLess')
              : _t(widget.state, 'readMore'),
          variant: NirjasButtonVariant.quiet,
          onPressed: () => setState(() => _expanded = !_expanded),
        ),
      ],
    );
  }
}

/// One deep row: a small label + linked chips / plain words.
/// Plain items render as text in the same wrap — a person, place or
/// word with no target is never shown as a link.
class _DeepLinkRow extends StatelessWidget {
  final String label;
  final List<Widget> children;

  const _DeepLinkRow({required this.label, required this.children});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              '$label:',
              style: AppType.bodyStrong.copyWith(color: ink),
            ),
          ),
          Expanded(
            child: Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}
