/// All News: category chips (§9.4: a horizontal row of selectable
/// [NirjasChip]s at the top, one per real section) and divider rows
/// ([StoryCard] list rows separated by hairlines, never cards).
/// Relevance is High/Medium only, never the boards' invented
/// 9.0/8.0/7.0 scores. The Current Affairs date list lives here as a
/// date grouping (toggle "তারিখ অনুযায়ী"). Real stories from all
/// loaded editions, newest first. §8.2: the flat list shows at most
/// 5 rows, then an "আরও দেখুন (N)" row that expands in place.
library;

import 'package:flutter/material.dart';

import '../data/sections.dart';
import '../data/strings.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/nirjas_header.dart';
import '../widgets/story_card.dart';
import 'hub_widgets.dart';

class AllNewsScreen extends StatefulWidget {
  final AppState state;
  final String? initialSection;

  const AllNewsScreen({super.key, required this.state, this.initialSection});

  @override
  State<AllNewsScreen> createState() => _AllNewsScreenState();
}

class _AllNewsScreenState extends State<AllNewsScreen> {
  int _filter = 0;
  bool _byDate = false;
  bool _showAll = false;

  /// All six real sections, plus All at the front.
  static const _filterSections = [
    null,
    'Bangladesh',
    'Economy & Banking',
    'World',
    'Politics',
    'Technology',
    'Jobs & Education',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialSection != null) {
      final idx = _filterSections.indexOf(widget.initialSection);
      if (idx >= 0) _filter = idx;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final lang = state.lang;
    final section = _filterSections[_filter];
    var stories = allStories(state);
    if (section != null) {
      stories = stories
          .where((e) => sectionFor(e.story.category) == section)
          .toList();
    }
    final filters = [
      state.t('all'),
      for (final s in sixSections) sectionName(s, lang),
    ];
    // §8.2: at most 5 rows, then show more in place.
    final shown = _showAll ? stories : stories.take(5).toList();
    final remaining = stories.length - shown.length;
    return Scaffold(
      appBar: NirjasAppBar(
        title: lang == 'bn' ? 'সব খবর' : 'All News',
        actions: [
          IconButton(
            icon:
                Icon(_byDate ? Icons.view_list : Icons.calendar_month_outlined),
            tooltip: lang == 'bn' ? 'তারিখ অনুযায়ী' : 'By date',
            onPressed: () => setState(() => _byDate = !_byDate),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: true,
        child: Column(
          children: [
            const SizedBox(height: AppSpacing.s12),
            FilterChips(
              labels: filters,
              selected: _filter,
              onSelected: (i) => setState(() {
                _filter = i;
                _showAll = false;
              }),
            ),
            const SizedBox(height: AppSpacing.s8),
            Expanded(
              child: stories.isEmpty
                  ? EmptyState(
                      icon: Icons.newspaper,
                      body: state.t('noResults'),
                    )
                  : _byDate
                      ? _DateGroupedList(stories: stories, state: state)
                      : ListView.builder(
                          padding:
                              const EdgeInsets.only(bottom: AppSpacing.s16),
                          itemCount: shown.length + (remaining > 0 ? 1 : 0),
                          itemBuilder: (context, i) {
                            if (i == shown.length) {
                              return Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.screen,
                                  AppSpacing.s12,
                                  AppSpacing.screen,
                                  AppSpacing.s8,
                                ),
                                child: NirjasButton(
                                  label: lang == 'bn'
                                      ? 'আরও দেখুন (${storyDigits('$remaining', lang)})'
                                      : 'See more (${storyDigits('$remaining', lang)})',
                                  variant: NirjasButtonVariant.quiet,
                                  onPressed: () =>
                                      setState(() => _showAll = true),
                                ),
                              );
                            }
                            final e = shown[i];
                            return StoryCard(
                              edition: e.edition,
                              story: e.story,
                              state: state,
                              index: i,
                              showDivider: i < shown.length - 1,
                              onTap: () =>
                                  openStory(context, state, e.edition, e.story),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Current Affairs date list, moved here as a date grouping: one
/// collapsible group per edition date, newest first. One group open
/// at a time (§8.2, exclusive accordions).
class _DateGroupedList extends StatefulWidget {
  final List<({Edition edition, Story story})> stories;
  final AppState state;

  const _DateGroupedList({required this.stories, required this.state});

  @override
  State<_DateGroupedList> createState() => _DateGroupedListState();
}

class _DateGroupedListState extends State<_DateGroupedList> {
  String? _expanded;

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<({Edition edition, Story story})>>{};
    for (final e in widget.stories) {
      groups.putIfAbsent(e.edition.date, () => []).add(e);
    }
    final dates = groups.keys.toList()..sort((a, b) => b.compareTo(a));
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.s8,
        AppSpacing.screen,
        AppSpacing.s16,
      ),
      itemCount: dates.length,
      itemBuilder: (context, i) {
        final date = dates[i];
        final items = groups[date]!;
        final expanded = _expanded == date;
        final lang = widget.state.lang;
        final newsLang = widget.state.newsLang;
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.s12),
          child: NirjasAccordion(
            title: formatEditionDateLong(date, newsLang),
            tag: lang == 'bn' ? 'সংস্করণ' : 'Edition',
            fill: NirjasFill.surface,
            meta: storyDigits(
              '${items.length} ${widget.state.t('stories')}',
              lang,
            ),
            open: expanded,
            onToggle: (next) => setState(() => _expanded = next ? date : null),
            body: Column(
              children: [
                for (var j = 0; j < items.length; j++)
                  StoryCard(
                    edition: items[j].edition,
                    story: items[j].story,
                    state: widget.state,
                    index: j,
                    showDivider: j < items.length - 1,
                    onTap: () => openStory(
                      context,
                      widget.state,
                      items[j].edition,
                      items[j].story,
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
