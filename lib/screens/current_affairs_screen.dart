/// Current Affairs: a DATE-COLLAPSED list, not a flat feed. One
/// row per edition date (newest first, with that day's counts), all
/// collapsed by default. Tapping a date expands that day's stories
/// inline as the timeline, one date open at a time, tap again to
/// collapse. Tapping a story opens its detail page. §8.2: each
/// open day shows at most 5 stories, then "আরও দেখুন (N)".
library;

import 'package:flutter/material.dart';

import '../data/strings.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/day_tile.dart';
import '../widgets/masthead.dart' show PaperRule;
import '../widgets/nirjas_components.dart';
import '../widgets/nirjas_header.dart';
import '../widgets/story_card.dart';
import 'story_detail_screen.dart';

class CurrentAffairsScreen extends StatefulWidget {
  final AppState state;

  const CurrentAffairsScreen({super.key, required this.state});

  @override
  State<CurrentAffairsScreen> createState() => _CurrentAffairsScreenState();
}

class _CurrentAffairsScreenState extends State<CurrentAffairsScreen> {
  /// The one expanded edition date, or null when all are collapsed.
  String? _openDate;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final editions = state.editions; // already newest first (loader)
    // Pushed route (Explore hub): a Scaffold + AppBar so the page
    // has a back button and sits below the status bar, and a bottom
    // SafeArea so the last row clears the system bar.
    return Scaffold(
      appBar: NirjasAppBar(title: state.t('currentAffairs')),
      body: SafeArea(
        top: false,
        child: editions.isEmpty
            ? EmptyState(icon: Icons.newspaper, body: state.t('errorLoading'))
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const PaperRule(),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.only(bottom: AppSpacing.s16),
                      itemCount: editions.length,
                      itemBuilder: (context, i) {
                        final edition = editions[i];
                        final open = _openDate == edition.date;
                        return Column(
                          children: [
                            _DateRow(
                              edition: edition,
                              state: state,
                              open: open,
                              onTap: () => setState(() {
                                _openDate = open ? null : edition.date;
                              }),
                            ),
                            AnimatedSize(
                              duration: AppMotion.expandCollapse,
                              curve: AppMotion.expandCurve,
                              alignment: Alignment.topCenter,
                              child: open
                                  ? _DayStories(edition: edition, state: state)
                                  : const SizedBox.shrink(),
                            ),
                          ],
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

/// One date row: Bengali date, that day's counts, expand chevron.
/// Hairline below, no card, no fill.
class _DateRow extends StatelessWidget {
  final Edition edition;
  final AppState state;
  final bool open;
  final VoidCallback onTap;

  const _DateRow({
    required this.edition,
    required this.state,
    required this.open,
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
                horizontal: AppSpacing.screen,
                vertical: AppSpacing.s12,
              ),
              child: Row(
                children: [
                  DayTile(
                    isoDate: edition.date,
                    lang: state.lang,
                    filled: open,
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formatEditionDateLong(edition.date, state.lang),
                          style: AppType.bodyStrong.copyWith(
                            color: AppColors.inkFor(brightness),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s4),
                        Text(
                          storyDigits(
                            '${edition.storyCount} ${state.t('stories')}, '
                            '${edition.wordCount} ${state.t('words')}, '
                            '${edition.mcqCount} ${state.t('mcqs')}',
                            state.lang,
                          ),
                          style: AppType.caption.copyWith(
                            color: AppColors.secondaryFor(brightness),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: open ? 0.5 : 0,
                    duration: AppMotion.expandCollapse,
                    curve: AppMotion.expandCurve,
                    child: const Icon(Icons.keyboard_arrow_down),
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
        ),
      ),
    );
  }
}

/// One expanded day: the edition's stories as the timeline, a quiet
/// rail with an accent square per event, newest first. Rows are
/// numbered by timeline position (newest = 01).
class _DayStories extends StatefulWidget {
  final Edition edition;
  final AppState state;

  const _DayStories({required this.edition, required this.state});

  @override
  State<_DayStories> createState() => _DayStoriesState();
}

class _DayStoriesState extends State<_DayStories> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final edition = widget.edition;
    final state = widget.state;
    final stories = List<Story>.of(edition.stories);
    stories.sort((a, b) {
      final da = a.eventDate ?? '';
      final db = b.eventDate ?? '';
      final cmp = db.compareTo(da);
      if (cmp != 0) return cmp;
      return a.id.compareTo(b.id);
    });
    final shown = _showAll ? stories : stories.take(5).toList();
    final remaining = stories.length - shown.length;
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accentFor(brightness);
    return Column(
      children: [
        for (var i = 0; i < shown.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: AppSpacing.s16,
                  child: Column(
                    children: [
                      const SizedBox(height: AppSpacing.s20),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          shape: AppShapes.dot,
                          color: accent,
                        ),
                        child: const SizedBox(width: 9, height: 9),
                      ),
                      if (i < shown.length - 1)
                        Expanded(
                          child: Container(
                            width: 1,
                            color: AppColors.hairlineFor(brightness),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: StoryCard(
                    edition: edition,
                    story: shown[i],
                    state: state,
                    index: i,
                    showDivider: i < shown.length - 1,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => StoryDetailScreen(
                          edition: edition,
                          story: shown[i],
                          state: state,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (remaining > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.s12,
              AppSpacing.screen,
              AppSpacing.s8,
            ),
            child: NirjasButton(
              label: state.lang == 'bn'
                  ? 'আরও দেখুন (${storyDigits('$remaining', state.lang)})'
                  : 'See more (${storyDigits('$remaining', state.lang)})',
              variant: NirjasButtonVariant.quiet,
              onPressed: () => setState(() => _showAll = true),
            ),
          ),
      ],
    );
  }
}
