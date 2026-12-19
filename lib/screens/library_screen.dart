/// Library: saved stories + words, quiz history, and the
/// My Mistakes deck. Story parts use divider rows, word parts the
/// learning rows. §11 fix: verdict text never uses the sage/blush
/// fills as text (they fail 4.5:1); it uses the opposite-theme
/// values (dark sage / dark blush in light mode, sage / blush in
/// dark mode), always paired with an icon, never colour alone.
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
import 'story_detail_screen.dart';
import 'word_detail_screen.dart';

/// Verdict text colours (§11.1, Phase 1 contrast report): the
/// opposite-theme fill values, which pass 4.5:1 as text in both
/// themes. Light: dark sage 6.86:1, dark blush 8.30:1. Dark: sage
/// 10.14:1, blush 9.77:1.
Color _successText(Brightness b) =>
    b == Brightness.dark ? AppColors.sage : AppColors.darkSage;
Color _errorText(Brightness b) =>
    b == Brightness.dark ? AppColors.blush : AppColors.darkBlush;

class LibraryScreen extends StatelessWidget {
  final AppState state;

  const LibraryScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final savedStories = <({Edition edition, Story story})>[];
    for (final key in state.bookmarkedStories) {
      final parts = key.split(':');
      if (parts.length != 2) continue;
      final story = state.findStory(parts[0], parts[1]);
      final edition = state.findEdition(parts[0]);
      if (story != null && edition != null) {
        savedStories.add((edition: edition, story: story));
      }
    }
    final savedWords = <({Edition edition, VocabWord word})>[];
    for (final key in state.bookmarkedWords) {
      final idx = key.indexOf(':');
      if (idx < 0) continue;
      final date = key.substring(0, idx);
      final headword = key.substring(idx + 1);
      final word = state.findWord(date, headword);
      final edition = state.findEdition(date);
      if (word != null && edition != null) {
        savedWords.add((edition: edition, word: word));
      }
    }

    final brightness = Theme.of(context).brightness;
    // Pushed route (Me hub, Profile): a Scaffold + AppBar so the
    // page has a back button and sits below the status bar, and a
    // bottom SafeArea so the last row clears the system bar.
    return Scaffold(
      appBar: NirjasAppBar(title: state.t('library')),
      body: SafeArea(
        top: false,
        child: DefaultTabController(
          length: 4,
          child: Column(
            children: [
              TabBar(
                isScrollable: true,
                // No labelColor override: the theme's black-on-fill
                // selected label is the readable pairing in both
                // modes (M5: accentFor made it invisible in dark).
                unselectedLabelColor: AppColors.secondaryFor(brightness),
                labelStyle: AppType.chip,
                unselectedLabelStyle: AppType.chip,
                // No indicatorColor: the theme's boxed neobrutalist
                // indicator applies (2026-11-28).
                tabs: [
                  Tab(text: state.t('savedStories')),
                  Tab(text: state.t('savedWords')),
                  Tab(text: state.t('myMistakes')),
                  Tab(text: state.t('quizHistory')),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _SavedStoriesList(items: savedStories, state: state),
                    _SavedWordsList(items: savedWords, state: state),
                    _MistakesList(state: state),
                    _HistoryList(state: state),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SavedStoriesList extends StatelessWidget {
  final List<({Edition edition, Story story})> items;
  final AppState state;

  const _SavedStoriesList({required this.items, required this.state});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return EmptyState(
        icon: Icons.bookmark_outline,
        body: state.t('noSaved'),
      );
    }
    return ListView.builder(
      padding:
          const EdgeInsets.only(top: AppSpacing.s8, bottom: AppSpacing.s16),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final item = items[i];
        return StoryCard(
          edition: item.edition,
          story: item.story,
          state: state,
          index: i,
          showDivider: i < items.length - 1,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => StoryDetailScreen(
                edition: item.edition,
                story: item.story,
                state: state,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SavedWordsList extends StatelessWidget {
  final List<({Edition edition, VocabWord word})> items;
  final AppState state;

  const _SavedWordsList({required this.items, required this.state});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return EmptyState(
        icon: Icons.bookmark_outline,
        body: state.t('noSaved'),
      );
    }
    return ListView.builder(
      padding:
          const EdgeInsets.only(top: AppSpacing.s8, bottom: AppSpacing.s16),
      itemCount: items.length,
      itemBuilder: (context, i) => ExpandableWordRow(
        edition: items[i].edition,
        word: items[i].word,
        state: state,
        onFullPage: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => WordDetailScreen(
              edition: items[i].edition,
              word: items[i].word,
              state: state,
            ),
          ),
        ),
      ),
    );
  }
}

class _MistakesList extends StatelessWidget {
  final AppState state;

  const _MistakesList({required this.state});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accentFor(brightness);
    final success = _successText(brightness);
    final error = _errorText(brightness);
    final ink = AppColors.inkFor(brightness);
    if (state.mistakes.isEmpty) {
      return EmptyState(
        icon: Icons.check_circle_outline,
        body: state.t('noMistakes'),
      );
    }
    return Column(
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.s8,
              AppSpacing.screen,
              0,
            ),
            child: NirjasButton(
              label: state.t('clearMistakes'),
              variant: NirjasButtonVariant.quiet,
              onPressed: () => state.clearMistakes(),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: AppSpacing.s16),
            itemCount: state.mistakes.length,
            itemBuilder: (context, i) {
              final m = state.mistakes[i];
              return Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.s4,
                  AppSpacing.screen,
                  AppSpacing.s8,
                ),
                child: NirjasBlock(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            mcqSectionName(m.section, state.lang),
                            style: AppType.label.copyWith(color: accent),
                          ),
                          const SizedBox(width: AppSpacing.s8),
                          if (m.isPractice)
                            Text(
                              state.t('practiceQuiz'),
                              style: AppType.label.copyWith(
                                color: AppColors.secondaryFor(brightness),
                              ),
                            ),
                          const Spacer(),
                          Text(
                            formatEditionDate(m.editionDate, state.lang),
                            style: AppType.caption.copyWith(
                              color: AppColors.secondaryFor(brightness),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.s8),
                      Text(
                        m.question,
                        style: AppType.title.copyWith(color: ink),
                      ),
                      const SizedBox(height: AppSpacing.s8),
                      // Icon + colour, never colour alone (accessibility).
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.close,
                              size: AppIconSizes.small, color: error),
                          const SizedBox(width: AppSpacing.s8),
                          Expanded(
                            child: Text(
                              '${state.t('yourAnswer')}: ${m.chosen.isEmpty ? state.t('notAnswered') : m.chosen}',
                              style: AppType.bodySmall.copyWith(color: error),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.s4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.check,
                              size: AppIconSizes.small, color: success),
                          const SizedBox(width: AppSpacing.s8),
                          Expanded(
                            child: Text(
                              '${state.t('correctAnswer')}: ${m.correct}',
                              style: AppType.bodySmall.copyWith(
                                fontWeight: FontWeight.w700,
                                color: success,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (m.explanation != null) ...[
                        const SizedBox(height: AppSpacing.s4),
                        Text(
                          '${state.t('explanation')}: ${m.explanation}',
                          style: AppType.bodySmall
                              .copyWith(height: 1.65, color: ink),
                          textAlign: TextAlign.justify,
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _HistoryList extends StatelessWidget {
  final AppState state;

  const _HistoryList({required this.state});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    if (state.quizHistory.isEmpty) {
      return EmptyState(
        icon: Icons.quiz_outlined,
        body: state.t('noHistory'),
      );
    }
    return ListView.builder(
      padding:
          const EdgeInsets.only(top: AppSpacing.s8, bottom: AppSpacing.s16),
      itemCount: state.quizHistory.length,
      itemBuilder: (context, i) {
        final r = state.quizHistory[i];
        final ratio = r.total == 0 ? 0.0 : r.score / r.total;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screen,
                vertical: AppSpacing.s12,
              ),
              child: Row(
                children: [
                  const Icon(Icons.quiz_outlined, size: AppIconSizes.control),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${r.mode == 'practice' ? state.t('practiceQuiz') : state.t('editionQuiz')}, ${formatEditionDate(r.editionDate, state.lang)}',
                          style: AppType.bodySmall.copyWith(
                            color: AppColors.inkFor(brightness),
                          ),
                        ),
                        Text(
                          storyDigits(
                            r.timestamp.replaceAll('T', ' ').split('.').first,
                            state.lang,
                          ),
                          style: AppType.caption.copyWith(
                            color: AppColors.secondaryFor(brightness),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s8),
                        // Score as a pill bar (§7.10): trend is
                        // readable at a glance.
                        NirjasProgressBar(
                          fraction: ratio.clamp(0.0, 1.0),
                          label: storyDigits(
                              '${r.score} / ${r.total}', state.lang),
                        ),
                      ],
                    ),
                  ),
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
        );
      },
    );
  }
}
