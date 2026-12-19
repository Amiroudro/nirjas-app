/// Search across all editions: story headlines + summaries (in the
/// current display language) and word headwords + Bangla meanings.
/// Recent searches persist (max 8) and appear as chips under the
/// custom [NirjasSearchField] (§7.8). Below the field, section
/// names are suggestion chips. Story hits are numbered rows; word
/// hits are collapsed rows that expand inline. §8.2: each result
/// group shows at most 5 rows, then an "আরও দেখুন (N)" row.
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
import '../widgets/word_card.dart';
import 'hub_widgets.dart';
import 'story_detail_screen.dart';
import 'word_detail_screen.dart';

class SearchScreen extends StatefulWidget {
  final AppState state;

  const SearchScreen({super.key, required this.state});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';
  int _filter = 0;
  bool _showAllStories = false;
  bool _showAllWords = false;

  static const _filterSections = [
    null,
    'Bangladesh',
    'World',
    'Economy & Banking',
  ];

  @override
  void initState() {
    super.initState();
    // Live filtering as the user types: the field itself only
    // reports submission, so the controller listener keeps _query
    // current. Recents are recorded on submit only (_runSearch).
    _controller.addListener(() {
      final text = _controller.text;
      if (text != _query) setState(() => _query = text);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _runSearch(String q) {
    final query = q.trim();
    setState(() {
      _query = query;
      _showAllStories = false;
      _showAllWords = false;
    });
    if (query.isNotEmpty) widget.state.addRecentSearch(query);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final lang = state.lang;
    final q = _query.trim().toLowerCase();

    final storyHits = <({Edition edition, Story story})>[];
    final wordHits = <({Edition edition, VocabWord word})>[];
    if (q.isNotEmpty) {
      for (final edition in state.editions) {
        for (final story in edition.stories) {
          final haystack =
              '${story.headlineIn(lang)} ${story.summaryIn(lang)} ${story.headline} ${story.summary}'
                  .toLowerCase();
          if (haystack.contains(q)) {
            storyHits.add((edition: edition, story: story));
          }
        }
        for (final word in [...edition.words, ...edition.revisionWords]) {
          final haystack =
              '${word.headword} ${word.banglaMeaning ?? ''} ${word.englishDefinition ?? ''}'
                  .toLowerCase();
          if (haystack.contains(q)) {
            wordHits.add((edition: edition, word: word));
          }
        }
      }
    }
    // Filter chips (সব / বাংলাদেশ / বিশ্ব / অর্থনীতি) filter the
    // story hits by section; word hits are unaffected.
    final filterSection = _filterSections[_filter];
    final shownStories = filterSection == null
        ? storyHits
        : storyHits
            .where((h) => sectionFor(h.story.category) == filterSection)
            .toList();
    final filters = [
      state.t('all'),
      sectionName('Bangladesh', lang),
      sectionName('World', lang),
      sectionName('Economy & Banking', lang),
    ];
    final visibleStories =
        _showAllStories ? shownStories : shownStories.take(5).toList();
    final remainingStories = shownStories.length - visibleStories.length;
    final visibleWords = _showAllWords ? wordHits : wordHits.take(5).toList();
    final remainingWords = wordHits.length - visibleWords.length;

    return Scaffold(
      appBar: NirjasAppBar(title: state.t('search')),
      body: SafeArea(
        top: false,
        bottom: true,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.s12,
                AppSpacing.screen,
                AppSpacing.s4,
              ),
              child: NirjasSearchField(
                controller: _controller,
                autofocus: true,
                hintText: state.t('searchHint'),
                // Recent searches are rendered below as chips with
                // their label and clear action, not inside the
                // field, so the label is not separated from them.
                recentSearches: const [],
                onSubmitted: _runSearch,
              ),
            ),
            if (q.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s4),
              FilterChips(
                labels: filters,
                selected: _filter,
                onSelected: (i) => setState(() => _filter = i),
              ),
              const SizedBox(height: AppSpacing.s4),
            ],
            if (q.isEmpty)
              Expanded(
                child: state.recentSearches.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.screen,
                          AppSpacing.s4,
                          AppSpacing.screen,
                          AppSpacing.s16,
                        ),
                        children: [
                          _SuggestionChips(
                            state: state,
                            onSuggest: (term) {
                              _controller.text = term;
                              _runSearch(term);
                            },
                          ),
                          EmptyState(
                            icon: Icons.search,
                            body: state.t('typeToSearch'),
                          ),
                        ],
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.screen,
                          AppSpacing.s4,
                          AppSpacing.screen,
                          AppSpacing.s16,
                        ),
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  state.t('recentSearches'),
                                  style: AppType.label.copyWith(
                                    color: AppColors.secondaryFor(
                                      Theme.of(context).brightness,
                                    ),
                                  ),
                                ),
                              ),
                              NirjasButton(
                                label: state.t('clear'),
                                variant: NirjasButtonVariant.quiet,
                                onPressed: () => state.clearRecentSearches(),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.s4),
                          Wrap(
                            spacing: AppSpacing.s8,
                            runSpacing: AppSpacing.s8,
                            children: [
                              for (final r in state.recentSearches)
                                NirjasChip(
                                  label: r,
                                  selected: false,
                                  onSelected: (_) {
                                    _controller.text = r;
                                    _runSearch(r);
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.s16),
                          _SuggestionChips(
                            state: state,
                            onSuggest: (term) {
                              _controller.text = term;
                              _runSearch(term);
                            },
                          ),
                        ],
                      ),
              )
            else if (shownStories.isEmpty && wordHits.isEmpty)
              Expanded(
                child: EmptyState(
                  icon: Icons.search_off,
                  body: state.t('noResults'),
                ),
              )
            else
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s16),
                  children: [
                    if (shownStories.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(AppSpacing.screen,
                            AppSpacing.s4, AppSpacing.screen, AppSpacing.s4),
                        child: _ResultHeader(
                          count: storyDigits('${shownStories.length}', lang),
                          label: state.t('storiesFound'),
                        ),
                      ),
                    for (var i = 0; i < visibleStories.length; i++)
                      StoryCard(
                        edition: visibleStories[i].edition,
                        story: visibleStories[i].story,
                        state: state,
                        index: i,
                        highlight: _query.trim(),
                        showDivider: i < visibleStories.length - 1,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => StoryDetailScreen(
                              edition: visibleStories[i].edition,
                              story: visibleStories[i].story,
                              state: state,
                            ),
                          ),
                        ),
                      ),
                    if (remainingStories > 0)
                      _ShowMoreRow(
                        remaining: remainingStories,
                        lang: lang,
                        onTap: () => setState(() => _showAllStories = true),
                      ),
                    if (wordHits.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(AppSpacing.screen,
                            AppSpacing.s12, AppSpacing.screen, AppSpacing.s4),
                        child: _ResultHeader(
                          count: storyDigits('${wordHits.length}', lang),
                          label: state.t('wordsFound'),
                        ),
                      ),
                    for (final hit in visibleWords)
                      ExpandableWordRow(
                        edition: hit.edition,
                        word: hit.word,
                        state: state,
                        highlight: _query.trim(),
                        onFullPage: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => WordDetailScreen(
                              edition: hit.edition,
                              word: hit.word,
                              state: state,
                            ),
                          ),
                        ),
                      ),
                    if (remainingWords > 0)
                      _ShowMoreRow(
                        remaining: remainingWords,
                        lang: lang,
                        onTap: () => setState(() => _showAllWords = true),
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

/// Suggestion chips: the six section names. Tapping one searches
/// for that section's stories.
class _SuggestionChips extends StatelessWidget {
  final AppState state;
  final ValueChanged<String> onSuggest;

  const _SuggestionChips({required this.state, required this.onSuggest});

  @override
  Widget build(BuildContext context) {
    final lang = state.lang;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          lang == 'bn' ? 'পরামর্শ' : 'Suggestions',
          style: AppType.label.copyWith(
            color: AppColors.secondaryFor(Theme.of(context).brightness),
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        Wrap(
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s8,
          children: [
            for (final section in sixSections)
              NirjasChip(
                label: sectionName(section, lang),
                selected: false,
                onSelected: (_) => onSuggest(sectionName(section, lang)),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.s16),
      ],
    );
  }
}

/// "আরও দেখুন (N)" row (§8.2).
class _ShowMoreRow extends StatelessWidget {
  final int remaining;
  final String lang;
  final VoidCallback onTap;

  const _ShowMoreRow({
    required this.remaining,
    required this.lang,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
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
        onPressed: onTap,
      ),
    );
  }
}

/// Result group header: an accent count, the group label, and a
/// hairline that runs to the edge.
class _ResultHeader extends StatelessWidget {
  final String count;
  final String label;

  const _ResultHeader({required this.count, required this.label});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Row(
      children: [
        Text(
          count,
          style: AppType.label.copyWith(
            color: AppColors.accentFor(brightness),
          ),
        ),
        const SizedBox(width: AppSpacing.s8),
        Flexible(
          child: Text(
            label,
            style: AppType.label.copyWith(
              color: AppColors.secondaryFor(brightness),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.s12),
        Expanded(
          child: Container(height: 1, color: AppColors.hairlineFor(brightness)),
        ),
      ],
    );
  }
}
