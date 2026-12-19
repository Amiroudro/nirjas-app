/// Story rows (Home, Timeline, Editorial, Search, Library) + the
/// top-story hero — 2.1 premium pass.
///
/// News system: paper background, no card, no shadow, radius 0.
/// Rows are separated by 1px hairlines. The numeral is the story's
/// position in the CURRENT list (1-based; Bangla digits in Bengali
/// mode) — not the story id. Bookmarking happens on the detail page
/// and by long-press on a row (toggle + toast, reusing existing
/// strings).
///
/// [StoryCard] is the stable public API kept for all 5 call sites
/// (`edition`, `story`, `state`, `onTap`, `index`, `hero`,
/// `highlight`, `showDivider`). It delegates to the reusable
/// components: [NumberedStoryRow] for list rows and [TopStoryHero]
/// for the Home hero. The `Hero` tag `'headline-<date>-<id>'` is
/// preserved in both.
library;

import 'package:flutter/material.dart';

import '../data/sections.dart';
import '../data/strings.dart';
import '../design/banner_art.dart';
import '../models.dart';
import '../state/app_state.dart';
import 'app_theme.dart';
import 'highlight_text.dart';
import 'nirjas_components.dart';
import 'score_badge.dart';

String _heroTagFor(Edition edition, Story story) =>
    'headline-${edition.date}-${story.id}';

void _toggleStoryBookmark(
  BuildContext context,
  AppState state,
  Edition edition,
  Story story,
) {
  final was = state.isStoryBookmarked(edition.date, story.id);
  state.toggleStoryBookmark(edition.date, story.id);
  NirjasToast.show(
    context,
    was ? state.t('removeBookmark') : state.t('bookmark'),
  );
}

class StoryCard extends StatelessWidget {
  final Edition edition;
  final Story story;
  final AppState state;
  final VoidCallback onTap;

  /// 0-based position in the current list (numeral = index + 1).
  final int index;

  /// True for the Home hero (the top story when filter is "All").
  final bool hero;

  /// Search query to highlight in the headline, if any.
  final String? highlight;

  /// Draw the hairline under the row. False for the last row.
  final bool showDivider;

  const StoryCard({
    super.key,
    required this.edition,
    required this.story,
    required this.state,
    required this.onTap,
    this.index = 0,
    this.hero = false,
    this.highlight,
    this.showDivider = true,
  });

  @override
  Widget build(BuildContext context) {
    if (hero) {
      return TopStoryHero(
        edition: edition,
        story: story,
        state: state,
        onTap: onTap,
        index: index,
      );
    }
    return NumberedStoryRow(
      edition: edition,
      story: story,
      state: state,
      onTap: onTap,
      index: index,
      highlight: highlight,
      showDivider: showDivider,
    );
  }
}

/// The top-story hero (Phase 3): the story text on a flat accent
/// fill (no gradient scrim), with the generated section artwork
/// (lib/design/banner_art.dart) as its own 96px strip below the text —
/// never behind it (§13.3). The text is on-accent (§11: white 5.45:1
/// light, dark ink 6.46:1 dark); the section is a sand tag. The corner
/// shape comes from the `banner` role in lib/design/shape_config.dart.
///
/// Tap opens the story, long-press toggles the bookmark; the ripple is
/// drawn ABOVE the hero so pressing is visible. Shown for story #1
/// only when the Home filter is "সবগুলো".
class TopStoryHero extends StatelessWidget {
  final Edition edition;
  final Story story;
  final AppState state;
  final VoidCallback onTap;

  /// 0-based position in the current list (numeral = index + 1).
  final int index;

  const TopStoryHero({
    super.key,
    required this.edition,
    required this.story,
    required this.state,
    required this.onTap,
    this.index = 0,
  });

  String get _numeral => '${index + 1}'.padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final lang = state.lang;
    final newsLang = state.newsLang;
    final section = sectionFor(story.category);
    final dateText = formatEditionDate(
      story.articleDate ?? story.eventDate ?? edition.date,
      newsLang,
    );
    final brightness = Theme.of(context).brightness;
    // Text sits on the banner's flat accent fill: on-accent is the
    // only text colour here (white 5.45:1 light, dark ink 6.46:1
    // dark). No alpha-softened text, no scrim, no pink kicker.
    final ink = AppColors.onAccentFor(brightness);
    final headline = story.headlineIn(newsLang);
    return FadeSlideIn(
      index: index,
      child: AppSurface(
        role: SurfaceRole.banner,
        clip: true,
        padding: EdgeInsets.zero,
        margin: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.s12,
          AppSpacing.screen,
          AppSpacing.s4,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 260),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.s16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${storyDigits(_numeral, lang)} · ${state.t('topStory')}',
                          style: AppType.kicker.copyWith(color: ink),
                        ),
                        const SizedBox(height: AppSpacing.s12),
                        NirjasTag(
                          label: sectionName(section, lang),
                          fill: NirjasFill.sand,
                        ),
                        const SizedBox(height: AppSpacing.s8),
                        Hero(
                          tag: _heroTagFor(edition, story),
                          child: Material(
                            type: MaterialType.transparency,
                            child: Text(
                              headline,
                              style: AppType.heroHeadline.copyWith(color: ink),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s8),
                        Text(
                          story.summaryIn(newsLang),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.justify,
                          style: AppType.rowSummary.copyWith(color: ink),
                        ),
                        const SizedBox(height: AppSpacing.s12),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                dateText,
                                style: AppType.meta.copyWith(color: ink),
                              ),
                            ),
                            Icon(Icons.arrow_forward, size: 20, color: ink),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Generated artwork as its own strip — never behind
                  // the text (§13.3).
                  SizedBox(
                    height: 96,
                    child: BannerArt(
                      category: story.category,
                      storyId: story.id,
                    ),
                  ),
                ],
              ),
              Positioned.fill(
                child: Semantics(
                  button: true,
                  label: headline,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: onTap,
                      onLongPress: () =>
                          _toggleStoryBookmark(context, state, edition, story),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One story row (2.1): a small kicker line (position · section, with
/// the exam-relevance mark at the end), the headline in serif, two lines
/// of summary and a quiet meta line. No numeral block, no arrow button:
/// the whole row is the target (tap opens, long-press bookmarks), and
/// hierarchy comes from type and space instead of repeated heavy
/// shapes. An inset hairline separates rows (none after the last).
class NumberedStoryRow extends StatelessWidget {
  final Edition edition;
  final Story story;
  final AppState state;
  final VoidCallback onTap;

  /// 0-based position in the current list (numeral = index + 1).
  final int index;

  /// Search query to highlight in the headline, if any.
  final String? highlight;

  /// Draw the hairline under the row. False for the last row.
  final bool showDivider;

  const NumberedStoryRow({
    super.key,
    required this.edition,
    required this.story,
    required this.state,
    required this.onTap,
    this.index = 0,
    this.highlight,
    this.showDivider = true,
  });

  String get _numeral => '${index + 1}'.padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final lang = state.lang;
    final newsLang = state.newsLang;
    final section = sectionFor(story.category);
    final dateText = formatEditionDate(
      story.articleDate ?? story.eventDate ?? edition.date,
      newsLang,
    );
    final pubs = story.sourcePublications;
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accentFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    final faint = AppColors.faintFor(brightness);
    final meta = <String>[
      dateText,
      if (pubs.isNotEmpty) pubs.first,
    ].join(' • ');
    final headline = story.headlineIn(newsLang);
    return FadeSlideIn(
      index: index,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          onLongPress: () =>
              _toggleStoryBookmark(context, state, edition, story),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.s16,
                  AppSpacing.screen,
                  AppSpacing.s16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${storyDigits(_numeral, lang)} · '
                            '${sectionName(section, lang)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.kicker.copyWith(color: accent),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s8),
                        RelevanceMark(story: story, state: state),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    Hero(
                      tag: _heroTagFor(edition, story),
                      child: Material(
                        type: MaterialType.transparency,
                        child: highlight != null
                            ? HighlightText(
                                text: headline,
                                query: highlight!,
                                style: AppType.rowHeadline,
                              )
                            : Text(headline, style: AppType.rowHeadline),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      story.summaryIn(newsLang),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.justify,
                      style: AppType.rowSummary.copyWith(color: secondary),
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.meta.copyWith(color: faint),
                    ),
                  ],
                ),
              ),
              if (showDivider)
                Container(
                  height: 2,
                  margin: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screen,
                  ),
                  color: AppColors.hairlineFor(brightness),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
