/// Bangladesh Topics + World Explorer + Explore hub.
///
/// Topics: board-2 list as main (অর্থনীতি ও ব্যাংকিং, শাসনব্যবস্থা
/// ও সংবিধান, সমাজ ও উন্নয়ন, পরিবেশ ও জলবায়ু, mapped onto the
/// app's 6 real sections) with real counts; tiles link to the same
/// filtered All News. Each topic row shows ONLY its own newest
/// story (§13.6): the environment row binds to climate and
/// renewable stories by keyword instead of reusing the Bangladesh
/// row's newest story, and a row with no matching story shows no
/// preview line at all (§13.9: a real latest-story title or
/// nothing).
///
/// World Explorer: region chips, a sand hero block (no banner art),
/// featured World story, "বাংলাদেশের জন্য গুরুত্ব" from
/// `why_it_matters` (real).
///
/// Explore hub: divider rows, never cards (§9.4). Each row is a
/// plain name (§6.2) with the other language as a small caption.
/// The Signal Board lives here behind a "Trends" row (§6.2): the
/// board itself is clear in this pass (every signal carries its
/// rule, its numbers and its evidence), so the row is built, not
/// hidden.
library;

import '../widgets/reference_link.dart';
import 'package:flutter/material.dart';

import '../data/sections.dart';
import '../data/signals.dart';
import '../data/strings.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/nirjas_header.dart';
import '../widgets/passport_stamp_book.dart';
import '../widgets/story_card.dart';
import 'all_news_screen.dart';
import 'concept_chain_screen.dart';
import 'confusable_pairs_screen.dart';
import 'current_affairs_screen.dart';
import 'editorial_screen.dart';
import 'event_timeline_screen.dart';
import 'hub_widgets.dart';
import 'knowledge_data_screen.dart';
import 'memory_palace_screen.dart';
import 'newspaper_opinion_screen.dart';
import 'research_sources_screen.dart';
import 'search_screen.dart';
import 'signal_board_screen.dart';
import 'vocabulary_lab_screen.dart';

/// A section label in token type.
class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s8),
      child: Text(
        text,
        style: AppType.label.copyWith(
          color: AppColors.inkFor(Theme.of(context).brightness),
        ),
      ),
    );
  }
}

/// One divider row: title, small caption, chevron, hairline.
/// No card, no fill, no icon-per-label (M4 contents-page grammar).
class _DividerRow extends StatelessWidget {
  final String title;
  final String caption;
  final VoidCallback onTap;

  const _DividerRow({
    required this.title,
    required this.caption,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                vertical: AppSpacing.s12,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: AppType.bodyStrong.copyWith(
                            color: AppColors.inkFor(brightness),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s4),
                        Text(
                          caption,
                          style: AppType.caption.copyWith(
                            height: 1.65,
                            color: AppColors.secondaryFor(brightness),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right,
                      color: AppColors.secondaryFor(brightness)),
                ],
              ),
            ),
            Divider(
              height: 1,
              color: AppColors.hairlineFor(brightness),
            ),
          ],
        ),
      ),
    );
  }
}

class BangladeshTopicsScreen extends StatelessWidget {
  final AppState state;

  const BangladeshTopicsScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final lang = state.lang;
    final counts = sectionCounts(state);
    // (Bangla label, English label, section, icon, preview keywords).
    // Keywords bind a row to its OWN newest story (§13.6): the
    // environment row matches climate and renewable stories, not
    // the Bangladesh section's newest story.
    const topics = [
      (
        'অর্থনীতি ও ব্যাংকিং',
        'Economy and Banking',
        'Economy & Banking',
        Icons.account_balance,
        <String>[]
      ),
      (
        'শাসনব্যবস্থা ও সংবিধান',
        'Governance and Constitution',
        'Politics',
        Icons.gavel,
        <String>[]
      ),
      (
        'সমাজ ও উন্নয়ন',
        'Society and Development',
        'Jobs & Education',
        Icons.people_outline,
        <String>[]
      ),
      (
        'পরিবেশ ও জলবায়ু',
        'Environment and Climate',
        'Bangladesh',
        Icons.eco_outlined,
        [
          'climate',
          'renewable',
          'environment',
          'জলবায়ু',
          'পরিবেশ',
          'নবায়নযোগ্য'
        ],
      ),
      ('বাংলাদেশ', 'Bangladesh', 'Bangladesh', Icons.flag_outlined, <String>[]),
      (
        'প্রযুক্তি',
        'Technology',
        'Technology',
        Icons.computer_outlined,
        <String>[]
      ),
    ];
    return Scaffold(
      appBar: NirjasAppBar(
          title: lang == 'bn' ? 'বাংলাদেশের বিষয়' : 'Bangladesh Topics'),
      body: SafeArea(
        top: false,
        bottom: true,
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppSpacing.s16),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.screen,
                AppSpacing.screen,
                AppSpacing.s12,
              ),
              child: Text(
                lang == 'bn'
                    ? 'বিষয় অনুযায়ী খবর। সংখ্যা সব সংস্করণের মোট।'
                    : 'Stories by topic. Counts cover all editions.',
                style: AppType.caption.copyWith(
                  height: 1.65,
                  color: AppColors.secondaryFor(Theme.of(context).brightness),
                ),
              ),
            ),
            for (var i = 0; i < topics.length; i++)
              _TopicRow(
                index: i + 1,
                label: lang == 'bn' ? topics[i].$1 : topics[i].$2,
                section: topics[i].$3,
                count: counts[topics[i].$3] ?? 0,
                keywords: topics[i].$5,
                state: state,
              ),
          ],
        ),
      ),
    );
  }
}

class _TopicRow extends StatelessWidget {
  final int index;
  final String label;
  final String section;
  final int count;
  final List<String> keywords;
  final AppState state;

  const _TopicRow({
    required this.index,
    required this.label,
    required this.section,
    required this.count,
    required this.keywords,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    // Newest story in this topic (real). With keywords, only a
    // story whose own text matches counts, so two rows never share
    // one preview (§13.6). Without a match, no preview line (§13.9).
    ({Edition edition, Story story})? newest;
    for (final e in allStories(state)) {
      if (sectionFor(e.story.category) != section) continue;
      if (keywords.isNotEmpty) {
        final haystack =
            '${e.story.headline} ${e.story.summary} ${e.story.category}'
                .toLowerCase();
        if (!keywords.any((k) => haystack.contains(k.toLowerCase()))) {
          continue;
        }
      }
      newest = e;
      break;
    }
    final brightness = Theme.of(context).brightness;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                AllNewsScreen(state: state, initialSection: section),
          ),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screen,
                vertical: AppSpacing.s12,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 28,
                    child: Text(
                      '$index',
                      style: AppType.numerical
                          .copyWith(color: AppColors.accentFor(brightness)),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: AppType.bodyStrong.copyWith(
                            color: AppColors.inkFor(brightness),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s4),
                        Text(
                          storyDigits(
                            '$count ${state.t('stories')}',
                            state.lang,
                          ),
                          style: AppType.caption.copyWith(
                            color: AppColors.secondaryFor(brightness),
                          ),
                        ),
                        if (newest != null) ...[
                          const SizedBox(height: AppSpacing.s8),
                          Text(
                            newest.story.headlineIn(state.lang),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.caption.copyWith(
                              height: 1.65,
                              color: AppColors.inkFor(brightness),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right,
                      color: AppColors.secondaryFor(brightness)),
                ],
              ),
            ),
            Divider(
              height: 1,
              indent: AppSpacing.screen,
              endIndent: AppSpacing.screen,
              color: AppColors.hairlineFor(brightness),
            ),
          ],
        ),
      ),
    );
  }
}

class WorldExplorerScreen extends StatefulWidget {
  final AppState state;

  const WorldExplorerScreen({super.key, required this.state});

  @override
  State<WorldExplorerScreen> createState() => _WorldExplorerScreenState();
}

class _WorldExplorerScreenState extends State<WorldExplorerScreen> {
  int _region = 0;
  String? _place;
  static const _regions = ['বিশ্ব', 'এশিয়া', 'ইউরোপ', 'আমেরিকা', 'আফ্রিকা', 'ওশেনিয়া'];
  static const _areas = ['World','Asia','Europe','Americas','Africa','Oceania'];

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final lang = state.lang;
    final regional = allStories(state)
        .where((e) => sectionFor(e.story.category) == 'World' || e.story.references.international)
        .where((e) => _region == 0 || e.story.references.regions.contains(_areas[_region]))
        .toList();
    final counts = <String, int>{};
    for (final item in regional) {
      for (final name in item.story.references.placeLabels) {
        counts[name] = (counts[name] ?? 0) + 1;
      }
    }
    final places = counts.keys.toList()..sort((a,b) {
      final order = counts[b]!.compareTo(counts[a]!);
      return order == 0 ? a.compareTo(b) : order;
    });
    final world = !counts.containsKey(_place) ? regional :
        regional.where((item) => item.story.references.placeLabels.contains(_place)).toList();
    final featured = world.isEmpty ? null : world.first;
    final regionLabels = lang == 'bn' ? _regions : _areas;
    return Scaffold(
      appBar: NirjasAppBar(
          title: lang == 'bn' ? 'বিশ্ব অন্বেষণ' : 'World Explorer'),
      body: SafeArea(
        top: false,
        bottom: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: AppSpacing.s12),
            FilterChips(
              labels: regionLabels,
              selected: _region,
              onSelected: (i) => setState(() {
                _region = i;
                _place = null;
              }),
            ),
            const SizedBox(height: AppSpacing.s12),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: AppSpacing.s16),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.screen),
                    child: NirjasBlock(
                      fill: NirjasFill.sand,
                      child: Text(
                        lang == 'bn'
                            ? 'বিশ্বের খবর, বাংলাদেশের চোখে'
                            : 'World news, seen from Bangladesh',
                        style: AppType.title.copyWith(
                          color: AppColors.inkFor(Theme.of(context).brightness),
                        ),
                      ),
                    ),
                  ),
                  if (places.isNotEmpty)
                    SizedBox(height: 60, child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                      itemCount: places.length,
                      separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.s8),
                      itemBuilder: (_, i) {
                        final name = places[i];
                        return FilterChip(
                          label: Text('$name · ${counts[name]}'),
                          selected: name == _place,
                          onSelected: (on) => setState(() => _place = on ? name : null),
                        );
                      },
                    )),
                  ReferenceLink(
                    lang == 'bn' ? 'অঞ্চলভিত্তিক শ্রেণি · জাতিসংঘ M49' : 'Regional classification · UN M49',
                    'https://unstats.un.org/unsd/methodology/m49/overview/'),
                  if (featured != null) ...[
                    const SizedBox(height: AppSpacing.s16),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.screen),
                      child: _SectionLabel(lang == 'bn'
                          ? 'আজকের প্রধান বিশ্ব খবর'
                          : 'Top world story today'),
                    ),
                    StoryCard(
                      edition: featured.edition,
                      story: featured.story,
                      state: state,
                      hero: true,
                      onTap: () => openStory(
                          context, state, featured.edition, featured.story),
                    ),
                    if (featured.story.whyIn(state.lang) != null) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(AppSpacing.screen,
                            AppSpacing.s12, AppSpacing.screen, 0),
                        child: NirjasReadingBlock(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _SectionLabel(lang == 'bn'
                                  ? 'বাংলাদেশের জন্য গুরুত্ব'
                                  : 'Why it matters for Bangladesh'),
                              Text(
                                featured.story.whyIn(state.lang)!,
                                textAlign: TextAlign.justify,
                                style: AppType.body.copyWith(
                                  height: 1.7,
                                  color: AppColors.inkFor(
                                      Theme.of(context).brightness),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                  const SizedBox(height: AppSpacing.s16),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.screen),
                    child: _SectionLabel(lang == 'bn'
                        ? 'বিশ্বের আরও খবর'
                        : 'More world stories'),
                  ),
                  if (world.isEmpty)
                    EmptyState(
                      icon: Icons.public,
                      body: state.t('noResults'),
                    )
                  else
                    for (var i = 1; i < world.length; i++)
                      StoryCard(
                        edition: world[i].edition,
                        story: world[i].story,
                        state: state,
                        index: i,
                        showDivider: i < world.length - 1,
                        onTap: () => openStory(
                            context, state, world[i].edition, world[i].story),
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

/// Explore tab root: topic discovery, categories, featured topics
/// from the remote config, search entry, and one-tap rows to every
/// Read screen. Knowledge map lives here too, for the featured
/// story, not a sixth tab, and inside article detail.
class ExploreHubScreen extends StatelessWidget {
  final AppState state;

  const ExploreHubScreen({super.key, required this.state});

  void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  Future<void> _openSignalBoard(BuildContext context) async {
    final board = await loadSignals();
    if (!context.mounted) return;
    _push(
      context,
      SignalBoardScreen(
        state: state,
        signals: board.signals,
        latestDate: board.latestDate,
        designedNotBuilt: board.designedNotBuilt,
        onOpenStory: (editionDate, storyId) {
          Edition? edition;
          Story? story;
          for (final e in state.editions) {
            if (e.date != editionDate) continue;
            edition = e;
            for (final s in e.stories) {
              if (s.id == storyId) story = s;
            }
          }
          if (edition != null && story != null) {
            openStory(context, state, edition, story);
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = state.lang;
    final bn = lang == 'bn';
    final topics = state.uiConfig.featuredTopics.isNotEmpty
        ? state.uiConfig.featuredTopics
        : sixSections;
    final featured = state.featuredStory;
    // (icon, Bangla name, English name, destination).
    final rows = <(IconData, String, String, VoidCallback)>[
      (
        Icons.newspaper_outlined,
        'সব খবর',
        'All News',
        () => _push(context, AllNewsScreen(state: state)),
      ),
      (
        Icons.today_outlined,
        'সাম্প্রতিক ঘটনা',
        'Current Affairs',
        () => _push(context, CurrentAffairsScreen(state: state)),
      ),
      (
        Icons.edit_note_outlined,
        'সম্পাদকীয়',
        'Editorial',
        () => _push(context, EditorialScreen(state: state)),
      ),
      (
        Icons.forum_outlined,
        'সংবাদপত্রের মতামত',
        'Newspaper Opinion',
        () => _push(context, NewspaperOpinionScreen(state: state)),
      ),
      (
        Icons.flag_outlined,
        'বাংলাদেশের বিষয়',
        'Bangladesh Topics',
        () => _push(context, BangladeshTopicsScreen(state: state)),
      ),
      (
        Icons.public_outlined,
        'বিশ্ব অন্বেষণ',
        'World Explorer',
        () => _push(context, WorldExplorerScreen(state: state)),
      ),
      (
        Icons.link_outlined,
        'গবেষণা ও সূত্র',
        'Research and Sources',
        () => _push(context, ResearchSourcesScreen(state: state)),
      ),
      (
        Icons.timeline_outlined,
        'সময়রেখা',
        'Timeline',
        () => _push(context, TimelineHubScreen(state: state)),
      ),
      (
        Icons.translate,
        'শব্দভান্ডার',
        'Word Garden',
        () => _push(context, VocabularyLabScreen(state: state)),
      ),
      (
        Icons.sensors_outlined,
        'ট্রেন্ডস',
        'Signal Board',
        () => _openSignalBoard(context),
      ),
    ];
    return Scaffold(
      appBar: NirjasAppBar(title: bn ? 'অন্বেষণ' : 'Explore'),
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
            NirjasBlock(
              onTap: () => _push(context, SearchScreen(state: state)),
              child: Row(
                children: [
                  Icon(Icons.search,
                      size: AppIconSizes.standard,
                      color:
                          AppColors.secondaryFor(Theme.of(context).brightness)),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: Text(
                      state.t('searchHint'),
                      overflow: TextOverflow.ellipsis,
                      style: AppType.body.copyWith(
                        color: AppColors.secondaryFor(
                            Theme.of(context).brightness),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s16),
            _SectionLabel(bn ? 'আলোচিত বিষয়' : 'Featured topics'),
            Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                for (final topic in topics)
                  NirjasChip(
                    label: sectionName(topic, lang),
                    selected: false,
                    onSelected: (_) => _push(
                      context,
                      AllNewsScreen(state: state, initialSection: topic),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.s16),
            _SectionLabel(bn ? 'খুঁজে দেখুন' : 'Browse'),
            for (final (_, titleBn, titleEn, onTap) in rows)
              _DividerRow(
                title: bn ? titleBn : titleEn,
                caption: bn ? titleEn : titleBn,
                onTap: onTap,
              ),
            // Concept Chains opens on the featured story (or the
            // selected edition's first story); hidden with no story.
            if (featured != null ||
                (state.selectedEdition != null &&
                    state.selectedEdition!.stories.isNotEmpty))
              _DividerRow(
                title: bn ? 'ধারণা শৃঙ্খল' : 'Concept Chain',
                caption: bn ? 'Concept Chain' : 'ধারণা শৃঙ্খল',
                onTap: () {
                  final chainEdition =
                      featured?.edition ?? state.selectedEdition!;
                  final chainStory =
                      featured?.story ?? chainEdition.stories.first;
                  _push(
                    context,
                    ConceptChainScreen(
                      edition: chainEdition,
                      story: chainStory,
                      state: state,
                      allEditions: state.editions,
                    ),
                  );
                },
              ),
            _DividerRow(
              title: bn ? 'স্মৃতি প্রাসাদ' : 'Memory Palace',
              caption: bn ? 'Memory Palace' : 'স্মৃতি প্রাসাদ',
              onTap: () => _push(context, MemoryPalaceScreen(state: state)),
            ),
            _DividerRow(
              title: bn ? 'যমজ তুলনা' : 'Twin Compare',
              caption: bn ? 'Twin Compare' : 'যমজ তুলনা',
              onTap: () => _push(
                context,
                TwinCompareScreen(
                  state: state,
                  entityA: 'IMF',
                  entityB: 'World Bank',
                ),
              ),
            ),
            _DividerRow(
              title: bn ? 'পাসপোর্ট স্ট্যাম্প বই' : 'Passport Stamp Book',
              caption: bn ? 'Passport Stamp Book' : 'পাসপোর্ট স্ট্যাম্প বই',
              onTap: () => _push(context, StampBookScreen(state: state)),
            ),
            if (featured != null)
              _DividerRow(
                title: bn ? 'জ্ঞান মানচিত্র' : 'Knowledge Map',
                caption: bn ? 'Knowledge Map' : 'জ্ঞান মানচিত্র',
                onTap: () => _push(
                  context,
                  KnowledgeMapScreen(
                    edition: featured.edition,
                    story: featured.story,
                    state: state,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
