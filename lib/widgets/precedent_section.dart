/// Precedent Explorer section for the Story DNA page (Rudro,
/// 2026-11-27 01:26): "Similar past events".
///
/// Self-contained: the coordinator wires it into the DNA page with
/// one insertion —
///
/// ```dart
/// PrecedentSection(
///   edition: edition,
///   story: story,
///   state: state,
///   index: linkIndex,          // the app-wide LinkIndex (required)
///   allEditions: editions,     // every bundled edition
///   onOpenPrecedent: (ref) => pushStoryOnce(
///     context, state, ref,
///     currentEdition: edition, currentStory: story),
/// )
/// ```
///
/// Without [onOpenPrecedent] it opens a precedent with
/// [pushStoryOnce] itself (never the same page twice). It builds its
/// own [PrecedentResult] from [index] + [allEditions] unless a
/// [result] is passed. Without an index it renders nothing — a
/// precedent list must never be guessed. It does NOT touch nav, the
/// story screen, or Story DNA's own files.
///
/// Honesty, carried from the matcher: a precedent with no follow-up
/// shows "Not yet known", never an invented outcome; a story with no
/// similar past event shows "No precedent in our archive yet", not
/// an empty list. Every precedent card shows its match reason, and
/// every outcome line cites the follow-up story it came from.
library;

import 'package:flutter/material.dart';

import '../data/link_index.dart';
import '../data/precedent_explorer.dart';
import '../data/strings.dart';
import '../models.dart';
import '../state/app_state.dart';
import 'app_links.dart';
import 'app_theme.dart';

/// The "Similar past events" section on the Story DNA page.
///
/// [index] is the app-wide [LinkIndex] and [allEditions] is every
/// bundled edition — both are required for the matcher to work.
/// Pass [result] to reuse a result already computed by the caller;
/// otherwise the section computes it. [onOpenPrecedent] opens a
/// precedent story; when null, [pushStoryOnce] is used.
class PrecedentSection extends StatelessWidget {
  final Edition edition;
  final Story story;
  final AppState state;
  final LinkIndex? index;
  final List<Edition>? allEditions;
  final PrecedentResult? result;
  final void Function(StoryRef ref)? onOpenPrecedent;

  const PrecedentSection({
    super.key,
    required this.edition,
    required this.story,
    required this.state,
    this.index,
    this.allEditions,
    this.result,
    this.onOpenPrecedent,
  });

  String _t(String key) => state.t(key);

  String _reasonText(PrecedentMatchReason reason) {
    final key = switch (reason.kind) {
      PrecedentMatchKind.keyword => 'precSameKeyword',
      PrecedentMatchKind.person => 'precSamePerson',
      PrecedentMatchKind.place => 'precSamePlace',
      PrecedentMatchKind.node => 'precSameNode',
      PrecedentMatchKind.topic => 'precSameTopic',
    };
    return _t(key).replaceAll('{value}', reason.label);
  }

  String _date(String iso) => formatEditionDate(iso, state.lang);

  @override
  Widget build(BuildContext context) {
    final resolved = result ??
        (index != null && allEditions != null
            ? findPrecedents(
                index: index!,
                editions: allEditions!,
                edition: edition,
                story: story,
              )
            : null);
    // No index / editions: we cannot know — render nothing rather
    // than a guessed empty state.
    if (resolved == null) return const SizedBox.shrink();

    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LearnSectionLabel(_t('precTitle')),
        Text(
          _t('precThinNote')
              // Bengali digits in Bengali mode (phase4, 2026-11-27):
              // '১০৫টি আগের খবর', not '105টি'.
              .replaceAll('{n}',
                  storyDigits('${resolved.earlierStoryCount}', state.lang))
              .replaceAll(
                  '{first}',
                  resolved.archiveFirstDate != null
                      ? _date(resolved.archiveFirstDate!)
                      : '—')
              .replaceAll(
                  '{last}',
                  resolved.archiveLastDate != null
                      ? _date(resolved.archiveLastDate!)
                      : '—'),
          style: AppType.meta.copyWith(
            height: 1.5,
            color: dark ? AppColors.darkInkFaint : AppColors.inkFaint,
          ),
          textAlign: TextAlign.justify,
        ),
        const SizedBox(height: AppSpacing.s12),
        if (!resolved.hasPrecedents)
          AppSurface(
            role: SurfaceRole.cardSoft,
            margin: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screen,
              vertical: AppSpacing.s4,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.history,
                  size: 20,
                  color: AppColors.accentFor(
                      Theme.of(context).brightness),
                ),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _t('precNoPrecedent'),
                        style: AppType.rowSummary.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: AppSpacing.s4),
                      Text(
                        _t('precNoPrecedentBody'),
                        style: AppType.bodySmall.copyWith(color: dark
                              ? AppColors.darkInkSecondary
                              : AppColors.inkSecondary),
                        textAlign: TextAlign.justify,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < resolved.precedents.length; i++)
            Padding(
              padding: EdgeInsets.only(
                bottom: i == resolved.precedents.length - 1
                    ? 0
                    : AppSpacing.s12,
              ),
              child: _PrecedentCard(
                precedent: resolved.precedents[i],
                edition: edition,
                story: story,
                state: state,
                reasonText: _reasonText,
                dateText: _date,
                onOpen: onOpenPrecedent ??
                    (ref) => pushStoryOnce(
                          context,
                          state,
                          ref,
                          currentEdition: edition,
                          currentStory: story,
                        ),
              ),
            ),
      ],
    );
  }
}

class _PrecedentCard extends StatelessWidget {
  final Precedent precedent;
  final Edition edition;
  final Story story;
  final AppState state;
  final String Function(PrecedentMatchReason) reasonText;
  final String Function(String) dateText;
  final void Function(StoryRef ref) onOpen;

  const _PrecedentCard({
    required this.precedent,
    required this.edition,
    required this.story,
    required this.state,
    required this.reasonText,
    required this.dateText,
    required this.onOpen,
  });

  String _t(String key) => state.t(key);

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ref = precedent.ref;
    final lang = state.lang;
    final shownReasons = precedent.reasons.take(3).toList();
    final extraReasons = precedent.reasons.length - shownReasons.length;
    final outcome = precedent.outcome;
    return AppSurface(
      role: SurfaceRole.cardSoft,
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screen,
        vertical: AppSpacing.s4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => onOpen(ref),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ref.story.headlineIn(lang),
                  style: AppType.title.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  '${dateText(ref.edition.date)} · ${ref.story.category}',
                  style: AppType.meta.copyWith(color: dark
                        ? AppColors.darkInkSecondary
                        : AppColors.inkSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          // The match reason is visible on every precedent.
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            children: [
              for (final reason in shownReasons)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s8,
                    vertical: AppSpacing.s4,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: dark
                          ? AppColors.darkHairline
                          : AppColors.hairline,
                      width: AppShapes.hairlineWidth,
                    ),
                    borderRadius: BorderRadius.zero,
                  ),
                  child: Text(
                    reasonText(reason),
                    style: AppType.label.copyWith(color: AppColors.accentFor(
                          Theme.of(context).brightness)),
                  ),
                ),
              if (extraReasons > 0)
                Text(
                  _t('precMoreReasons')
                      .replaceAll('{n}', '$extraReasons'),
                  style: AppType.meta.copyWith(color: dark
                        ? AppColors.darkInkFaint
                        : AppColors.inkFaint),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.s12),
          Container(
            height: 2,
            color: dark ? AppColors.darkHairline : AppColors.hairline,
          ),
          const SizedBox(height: AppSpacing.s12),
          if (!outcome.hasOutcome) ...[
            Text(
              _t('precNotYetKnown'),
              style: AppType.bodySmall.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              _t('precNotYetKnownBody'),
              style: AppType.bodySmall.copyWith(color: dark
                    ? AppColors.darkInkSecondary
                    : AppColors.inkSecondary),
              textAlign: TextAlign.justify,
            ),
          ] else ...[
            _OutcomeBlock(
              label: _t('precWhatHappened'),
              state: state,
              children: [
                for (final item in outcome.whatHappened)
                  _CitedLine(
                    text: item.text,
                    source: item.source,
                    state: state,
                    dateText: dateText,
                  ),
              ],
            ),
            if (outcome.figures.isNotEmpty)
              _OutcomeBlock(
                label: _t('precFigures'),
                state: state,
                children: [
                  for (final item in outcome.figures)
                    _CitedLine(
                      text: item.text,
                      source: item.source,
                      state: state,
                      dateText: dateText,
                    ),
                ],
              ),
            if (outcome.places.isNotEmpty)
              _OutcomeBlock(
                label: _t('precPlaces'),
                state: state,
                children: [
                  Text(
                    outcome.places.map((p) => p.name).join(', '),
                    style: AppType.bodySmall,
                  ),
                  Text(
                    // Source date formatted like every other date on
                    // the page — never the raw ISO edition date.
                    '${_t('source')}: ${dateText(outcome.places.first.source.edition.date)} · ${outcome.places.first.source.story.id}',
                    style: AppType.meta.copyWith(color: dark
                          ? AppColors.darkInkFaint
                          : AppColors.inkFaint),
                  ),
                ],
              ),
            _OutcomeBlock(
              label: _t('precDuration'),
              state: state,
              children: [
                Text(
                  _t('precDurationValue')
                      .replaceAll(
                          '{first}',
                          outcome.firstMentionDate != null
                              ? dateText(outcome.firstMentionDate!)
                              : '—')
                      .replaceAll(
                          '{last}',
                          outcome.lastMentionDate != null
                              ? dateText(outcome.lastMentionDate!)
                              : '—')
                      .replaceAll('{days}', '${outcome.spanDays ?? 0}'),
                  style: AppType.bodySmall,
                  textAlign: TextAlign.justify,
                ),
              ],
            ),
            _OutcomeBlock(
              label: _t('precReversed'),
              state: state,
              children: [
                if (outcome.reversed == true &&
                    outcome.reversalEvidence != null) ...[
                  Text(
                    _t('precReversedYes'),
                    style: AppType.bodySmall.copyWith(fontWeight: FontWeight.w700),
                    textAlign: TextAlign.justify,
                  ),
                  _CitedLine(
                    text: outcome.reversalEvidence!.text,
                    source: outcome.reversalEvidence!.source,
                    state: state,
                    dateText: dateText,
                  ),
                ] else
                  Text(
                    _t('precReversedUnknown'),
                    style: AppType.bodySmall.copyWith(color: dark
                          ? AppColors.darkInkSecondary
                          : AppColors.inkSecondary),
                    textAlign: TextAlign.justify,
                  ),
              ],
            ),
            Text(
              '${_t('precFollowUps')}: ${outcome.followUps.length}',
              style: AppType.meta.copyWith(
                color: dark ? AppColors.darkInkFaint : AppColors.inkFaint,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OutcomeBlock extends StatelessWidget {
  final String label;
  final AppState state;
  final List<Widget> children;

  const _OutcomeBlock({
    required this.label,
    required this.state,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppType.chip.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: AppSpacing.s4),
          ...children,
        ],
      ),
    );
  }
}

/// One outcome line with its source story cited (date + story id),
/// so every outcome traces to a real story in the bundle.
class _CitedLine extends StatelessWidget {
  final String text;
  final StoryRef source;
  final AppState state;
  final String Function(String) dateText;

  const _CitedLine({
    required this.text,
    required this.source,
    required this.state,
    required this.dateText,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '• $text',
            style: AppType.bodySmall,
            textAlign: TextAlign.justify,
          ),
          Text(
            '${state.t('source')}: ${dateText(source.edition.date)} · ${source.story.id}',
            style: AppType.meta.copyWith(
              color: dark ? AppColors.darkInkFaint : AppColors.inkFaint,
            ),
          ),
        ],
      ),
    );
  }
}
