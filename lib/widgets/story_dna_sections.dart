/// STORY DNA section widgets (Rudro, 2026-11-27 01:22).
///
/// Phase 3 (2026-11-27, Group 6): rebuilt on the guide §4 tokens
/// and §7 components only. No hard-coded font size, colour, radius
/// or shadow; no italics or underlines on Bangla (§3, §5); the
/// quote block is a [NirjasReadingBlock] with a 2 px accent bar;
/// related stories and evidence lists cap at 5 rows with a show-more
/// row (§8.2); long quoted sentences collapse after 4 lines (§8.2).
/// Public API unchanged: every `Dna*Section` keeps its constructor,
/// and [StoryDnaSections] keeps its `chainSlot` / `capsuleSlot`.
///
/// One widget per DNA section, in the page's order (§1–§7), plus
/// the composite [StoryDnaSections] the coordinator drops into
/// `story_detail_screen.dart`. These widgets render a [StoryDna]
/// built by `lib/data/story_dna.dart`; they derive nothing
/// themselves. Colours come from [AppColors] tokens only, shapes
/// from [AppShapes]; links use the one app-wide teal link style
/// ([AppLinkChip] / [AppLinkText]) and only ever render when the
/// model resolved a target — a miss is plain text, never a dead
/// link. Source links open out to the publisher via
/// [openExternalUrl]; a source without a URL shows no link.
///
/// Slots the coordinator fills (the DNA page keeps these inside
/// it; this feature does not build them):
/// * `chainSlot` — the Concept Chain section, placed after §3.
/// * `capsuleSlot` — the Exam Capsule, placed after §6.
/// Pass nothing and the slots render nothing.
library;

import 'package:flutter/material.dart';

import '../data/link_index.dart';
import '../data/story_dna.dart';
import '../data/strings.dart';
import '../models.dart';
import '../state/app_state.dart';
import 'app_links.dart';
import 'app_theme.dart';
import 'living_facts_badge.dart';
import 'nirjas_components.dart';

/// Shared DNA section shell: story-section heading, hairline,
/// body. Matches the story screen's section rhythm.
class _DnaSection extends StatelessWidget {
  final String title;
  final Widget child;

  const _DnaSection({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sectionGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppType.storySection),
          const SizedBox(height: AppSpacing.s8),
          Container(
            height: AppShapes.hairlineWidth,
            color: AppColors.hairlineFor(brightness),
          ),
          const SizedBox(height: AppSpacing.s12),
          child,
        ],
      ),
    );
  }
}

/// Small caption line (secondary text, ≥ 4.5:1 in both themes).
class _DnaCaption extends StatelessWidget {
  final String text;

  const _DnaCaption(this.text);

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Text(
      text,
      style: AppType.caption.copyWith(
        color: AppColors.secondaryFor(brightness),
      ),
    );
  }
}

/// A small kind label above a group (label style, no letter-spacing).
class _DnaKindLabel extends StatelessWidget {
  final String text;

  const _DnaKindLabel(this.text);

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Text(
      text,
      style: AppType.label.copyWith(
        color: AppColors.secondaryFor(brightness),
      ),
    );
  }
}

/// The plain "nothing here" line a DNA section shows instead of
/// inventing content (unresolved §3, consequences §6, related §4).
class _DnaEmptyLine extends StatelessWidget {
  final String text;

  const _DnaEmptyLine(this.text);

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Text(
      text,
      style: AppType.body.copyWith(
        color: AppColors.secondaryFor(brightness),
      ),
    );
  }
}

/// A quoted sentence from the story's own verified text, with the
/// collective source attribution underneath it. Long sentences
/// collapse after 4 lines (§8.2).
class _DnaQuoteBlock extends StatelessWidget {
  final DnaQuote quote;
  final String attributionLabel;
  final String readMore;
  final String readLess;

  const _DnaQuoteBlock({
    required this.quote,
    required this.attributionLabel,
    this.readMore = 'আরও পড়ুন',
    this.readLess = 'কম পড়ুন',
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s12),
      child: NirjasReadingBlock(
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: AppShapes.hairlineWidth,
                color: AppColors.accentFor(brightness),
              ),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ExpandableText(
                      text: '“${quote.sentence}”',
                      readMore: readMore,
                      readLess: readLess,
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    _DnaCaption(
                      '$attributionLabel'
                      '${quote.sourcePublications.isEmpty ? '' : ' (${quote.sourcePublications.join(', ')})'}',
                    ),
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

/// A paragraph over 4 lines gets a "Read more" toggle (§8.2).
/// The text itself is never cut by the code: the collapsed state
/// uses maxLines + ellipsis, so no word or conjunct is split.
class _ExpandableText extends StatefulWidget {
  final String text;
  final String readMore;
  final String readLess;

  const _ExpandableText({
    required this.text,
    this.readMore = 'আরও পড়ুন',
    this.readLess = 'কম পড়ুন',
  });

  @override
  State<_ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<_ExpandableText> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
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
          label: _expanded ? widget.readLess : widget.readMore,
          variant: NirjasButtonVariant.quiet,
          onPressed: () => setState(() => _expanded = !_expanded),
        ),
      ],
    );
  }
}

/// §1 — the event in one sentence (the story's one-liner).
class DnaEventSentenceSection extends StatelessWidget {
  final StoryDna dna;
  final AppState state;

  const DnaEventSentenceSection({
    super.key,
    required this.dna,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    return _DnaSection(
      title: state.t('dnaEvent'),
      child: dna.oneLiner == null
          ? _DnaEmptyLine(state.t('dnaNoOneLiner'))
          : Text(dna.oneLiner!,
              textAlign: TextAlign.justify, style: AppType.storyOneLiner),
    );
  }
}

/// §2 — who and what is involved, grouped by kind. An item with a
/// resolved [LinkIndex] target is a teal link chip; without one it
/// is the same chip shape in plain ink — never a dead link.
class DnaInvolvedSection extends StatelessWidget {
  final StoryDna dna;
  final Edition edition;
  final Story story;
  final AppState state;

  const DnaInvolvedSection({
    super.key,
    required this.dna,
    required this.edition,
    required this.story,
    required this.state,
  });

  String _kindLabel(DnaInvolvedKind kind) {
    return switch (kind) {
      DnaInvolvedKind.person => state.t('dnaPerson'),
      DnaInvolvedKind.institution => state.t('dnaInstitution'),
      DnaInvolvedKind.place => state.t('dnaPlace'),
      DnaInvolvedKind.concept => state.t('dnaConcept'),
      DnaInvolvedKind.figure => state.t('dnaFigure'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final dark = brightness == Brightness.dark;
    final ink = AppColors.inkFor(brightness);
    final groups = <DnaInvolvedKind, List<DnaInvolvedItem>>{};
    for (final item in dna.involved) {
      groups.putIfAbsent(item.kind, () => []).add(item);
    }
    return _DnaSection(
      title: state.t('dnaInvolved'),
      child: groups.isEmpty
          ? _DnaEmptyLine(state.t('dnaNoRelated'))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final kind in DnaInvolvedKind.values)
                  if (groups.containsKey(kind)) ...[
                    _DnaKindLabel(_kindLabel(kind)),
                    const SizedBox(height: AppSpacing.s8),
                    Wrap(
                      spacing: AppSpacing.s8,
                      runSpacing: AppSpacing.s8,
                      children: [
                        for (final item in groups[kind]!)
                          if (item.target != null)
                            AppLinkChip(
                              label: item.label,
                              onTap: () => pushStoryOnce(
                                context,
                                state,
                                item.target!,
                                currentEdition: edition,
                                currentStory: story,
                              ),
                            )
                          else
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.s12,
                                vertical: AppSpacing.s8,
                              ),
                              decoration: BoxDecoration(
                                color: dark
                                    ? AppColors.darkSurface
                                    : AppColors.surface,
                                border: Border.all(
                                  color: ink,
                                  width: AppShapes.hairlineWidth,
                                ),
                                borderRadius: const BorderRadius.all(
                                  Radius.circular(AppRadii.pill),
                                ),
                              ),
                              child: Text(
                                item.label,
                                style:
                                    AppType.body.copyWith(color: ink),
                              ),
                            ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s12),
                  ],
              ],
            ),
    );
  }
}

/// §3 — what happened first, what happened next, what is still
/// unresolved.
class DnaSequenceSection extends StatelessWidget {
  final StoryDna dna;
  final AppState state;

  const DnaSequenceSection({
    super.key,
    required this.dna,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    return _DnaSection(
      title: state.t('dnaSequence'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _DnaKindLabel(state.t('dnaFirst')),
          const SizedBox(height: AppSpacing.s8),
          for (final step in dna.firstSteps)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s8),
              child: Text(step, style: AppType.storyOneLiner),
            ),
          const SizedBox(height: AppSpacing.s8),
          _DnaKindLabel(state.t('dnaNext')),
          const SizedBox(height: AppSpacing.s8),
          for (var i = 0; i < dna.nextSteps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    // Bengali digits in Bengali mode: a Latin '1. '
                    // marker fails the phase4 no-Latin-digits scan
                    // (2026-11-27).
                    storyDigits('${i + 1}. ', state.lang),
                    style: AppType.bodyStrong.copyWith(color: ink),
                  ),
                  Expanded(
                    child: Text(
                      dna.nextSteps[i],
                      style: AppType.body.copyWith(color: ink),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.s8),
          _DnaKindLabel(state.t('dnaUnresolved')),
          const SizedBox(height: AppSpacing.s8),
          if (dna.unresolved.isEmpty)
            _DnaEmptyLine(state.t('dnaNoUnresolved'))
          else
            for (final q in dna.unresolved)
              _DnaQuoteBlock(
                quote: q,
                attributionLabel: state.t('dnaSourceStated'),
                readMore: state.lang == 'bn' ? 'আরও পড়ুন' : 'Read more',
                readLess: state.lang == 'bn' ? 'কম পড়ুন' : 'Read less',
              ),
        ],
      ),
    );
  }
}

/// §4 — related previous stories, most recent first. At most 5
/// rows, then a show-more row (§8.2).
class DnaRelatedStoriesSection extends StatefulWidget {
  final StoryDna dna;
  final Edition edition;
  final Story story;
  final AppState state;

  const DnaRelatedStoriesSection({
    super.key,
    required this.dna,
    required this.edition,
    required this.story,
    required this.state,
  });

  @override
  State<DnaRelatedStoriesSection> createState() =>
      _DnaRelatedStoriesSectionState();
}

class _DnaRelatedStoriesSectionState
    extends State<DnaRelatedStoriesSection> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final dna = widget.dna;
    final state = widget.state;
    final lang = state.lang;
    final visible =
        _showAll ? dna.related : dna.related.take(5).toList();
    final hiddenCount = dna.related.length - visible.length;
    return _DnaSection(
      title: state.t('dnaRelated'),
      child: dna.related.isEmpty
          ? _DnaEmptyLine(state.t('dnaNoRelated'))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final ref in visible)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Date pill: a formatted date, never the raw
                        // ISO edition date (the story screen shows no
                        // raw ISO dates anywhere).
                        MetaPill(
                          text: storyDigits(
                            formatEditionDate(
                              ref.edition.date,
                              state.lang,
                            ),
                            state.lang,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s8),
                        Expanded(
                          child: AppLinkText(
                            label: ref.story.headline,
                            onTap: () => pushStoryOnce(
                              context,
                              state,
                              ref,
                              currentEdition: widget.edition,
                              currentStory: widget.story,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (hiddenCount > 0)
                  NirjasButton(
                    label:
                        '${lang == 'bn' ? 'আরও দেখুন' : 'Show more'} (${storyDigits('$hiddenCount', lang)})',
                    variant: NirjasButtonVariant.secondary,
                    onPressed: () => setState(() => _showAll = true),
                  )
                else if (dna.related.length > 5 && _showAll)
                  NirjasButton(
                    label: lang == 'bn' ? 'কম দেখুন' : 'Show less',
                    variant: NirjasButtonVariant.quiet,
                    onPressed: () => setState(() => _showAll = false),
                  ),
              ],
            ),
    );
  }
}

/// §5 — direct evidence and source links: every source with its
/// link out to the publisher, then the verified-fact passages
/// behind the story (each with its own source when it names one).
/// At most 5 sources, then a show-more row (§8.2).
class DnaEvidenceSection extends StatefulWidget {
  final StoryDna dna;
  final AppState state;

  const DnaEvidenceSection({
    super.key,
    required this.dna,
    required this.state,
  });

  @override
  State<DnaEvidenceSection> createState() => _DnaEvidenceSectionState();
}

class _DnaEvidenceSectionState extends State<DnaEvidenceSection> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final dna = widget.dna;
    final state = widget.state;
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    final lang = state.lang;
    final visible =
        _showAll ? dna.evidence : dna.evidence.take(5).toList();
    final hiddenCount = dna.evidence.length - visible.length;
    return _DnaSection(
      title: state.t('dnaEvidence'),
      child: dna.evidence.isEmpty
          ? _DnaEmptyLine(state.t('noSources'))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final item in visible)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.s12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.publication,
                          style: AppType.bodyStrong.copyWith(color: ink),
                        ),
                        if (item.headline.trim().isNotEmpty)
                          Text(
                            item.headline,
                            style: AppType.body.copyWith(color: ink),
                          ),
                        if (item.date != null &&
                            item.date!.trim().isNotEmpty)
                          // Source date: formatted, never raw ISO
                          // (formatEditionDate passes non-ISO text
                          // through unchanged).
                          _DnaCaption(
                            storyDigits(
                              formatEditionDate(item.date!, state.lang),
                              state.lang,
                            ),
                          ),
                        if (item.hasUrl)
                          AppLinkText(
                            label: state.t('openSource'),
                            onTap: () => openExternalUrl(item.url),
                          ),
                      ],
                    ),
                  ),
                if (hiddenCount > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.s12),
                    child: NirjasButton(
                      label:
                          '${lang == 'bn' ? 'আরও দেখুন' : 'Show more'} (${storyDigits('$hiddenCount', lang)})',
                      variant: NirjasButtonVariant.secondary,
                      onPressed: () => setState(() => _showAll = true),
                    ),
                  )
                else if (dna.evidence.length > 5 && _showAll)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.s12),
                    child: NirjasButton(
                      label: lang == 'bn' ? 'কম দেখুন' : 'Show less',
                      variant: NirjasButtonVariant.quiet,
                      onPressed: () => setState(() => _showAll = false),
                    ),
                  ),
                if (dna.evidencePassages.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.s8),
                  _DnaKindLabel(state.t('dnaEvidencePassages')),
                  const SizedBox(height: AppSpacing.s8),
                  for (final p in dna.evidencePassages)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                      child: Text.rich(
                        TextSpan(
                          children: [
                            if (p.label != null &&
                                p.label!.trim().isNotEmpty)
                              TextSpan(
                                text: '${p.label}: ',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            TextSpan(text: p.value),
                            if (p.source != null &&
                                p.source!.trim().isNotEmpty)
                              TextSpan(
                                text: ' (${p.source})',
                                style: TextStyle(
                                  color: muted,
                                ),
                              ),
                          ],
                          style: AppType.body.copyWith(color: ink),
                        ),
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}

/// §6 — likely consequences, strictly as the sources state them:
/// quoted sentences labelled as the sources' expectation. Empty
/// means the section says so plainly — never the app's own
/// prediction.
class DnaConsequencesSection extends StatelessWidget {
  final StoryDna dna;
  final AppState state;

  const DnaConsequencesSection({
    super.key,
    required this.dna,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    return _DnaSection(
      title: state.t('dnaConsequences'),
      child: dna.consequences.isEmpty
          ? _DnaEmptyLine(state.t('dnaNoConsequences'))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final q in dna.consequences)
                  _DnaQuoteBlock(
                    quote: q,
                    attributionLabel: state.t('dnaSourceStated'),
                    readMore: state.lang == 'bn' ? 'আরও পড়ুন' : 'Read more',
                    readLess: state.lang == 'bn' ? 'কম পড়ুন' : 'Read less',
                  ),
              ],
            ),
    );
  }
}

/// §7 — last-updated indicator. Edition date by default; when a
/// Living Facts update touches the story, the replacement date +
/// the badge showing what changed (old value → new value).
class DnaLastUpdatedSection extends StatelessWidget {
  final StoryDna dna;
  final AppState state;

  const DnaLastUpdatedSection({
    super.key,
    required this.dna,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final updated = dna.lastUpdated;
    final lang = state.lang == 'bn' ? 'bn' : 'en';
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    return _DnaSection(
      title: state.t('dnaLastUpdated'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.schedule,
                size: 16,
                color: AppColors.accentFor(brightness),
              ),
              const SizedBox(width: AppSpacing.s8),
              // Date: formatted, never the raw ISO edition date. The
              // date wraps at 200% text: its single-line width alone
              // exceeds the row (was a 136px right overflow).
              Flexible(
                child: Text(
                  storyDigits(formatEditionDate(updated.date, lang), lang),
                  style: AppType.bodyStrong.copyWith(color: ink),
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              // The caption wraps: at 200% text the date + caption
              // do not fit one row (was a 58px right overflow).
              Expanded(
                child: _DnaCaption(
                  updated.isLivingFactsUpdate
                      ? state.t('dnaUpdatedByFacts')
                      : state.t('dnaEditionDate'),
                ),
              ),
            ],
          ),
          if (updated.isLivingFactsUpdate &&
              updated.oldEntry != null &&
              updated.newEntry != null) ...[
            const SizedBox(height: AppSpacing.s12),
            LivingFactsBadge(
              oldEntry: updated.oldEntry!,
              newEntry: updated.newEntry!,
              lang: lang,
            ),
          ],
        ],
      ),
    );
  }
}

/// The whole DNA page, in order: §1 event, §2 involved, §3
/// sequence (+ the Concept Chain slot after it), §4 related, §5
/// evidence, §6 consequences (+ the Exam Capsule slot after it),
/// §7 last updated.
///
/// The coordinator wires this into `story_detail_screen.dart` by
/// building the [StoryDna] once per story page:
/// ```dart
/// final dna = StoryDna.fromStory(
///   story: story,
///   edition: edition,
///   linkIndex: linkIndex,          // the page's existing index
///   ledgerEntries: ledgerEntries,  // the loaded fact ledger
/// );
/// StoryDnaSections(
///   dna: dna,
///   edition: edition,
///   story: story,
///   state: state,
///   chainSlot: ConceptChainSection(...),  // after §3
///   capsuleSlot: ExamCapsule(...),        // after §6
/// )
/// ```
/// `chainSlot` / `capsuleSlot` are optional: without them the DNA
/// renders on its own. The layered reading, fact tiles and
/// banner stay where the story screen already puts them — this
/// widget is the DNA body only, not the whole page.
class StoryDnaSections extends StatelessWidget {
  final StoryDna dna;
  final Edition edition;
  final Story story;
  final AppState state;

  /// Concept Chain section, placed after §3 (sequence).
  final Widget? chainSlot;

  /// Exam Capsule, placed after §6 (consequences).
  final Widget? capsuleSlot;

  const StoryDnaSections({
    super.key,
    required this.dna,
    required this.edition,
    required this.story,
    required this.state,
    this.chainSlot,
    this.capsuleSlot,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DnaEventSentenceSection(dna: dna, state: state),
        DnaInvolvedSection(
          dna: dna,
          edition: edition,
          story: story,
          state: state,
        ),
        DnaSequenceSection(dna: dna, state: state),
        if (chainSlot != null) chainSlot!,
        DnaRelatedStoriesSection(
          dna: dna,
          edition: edition,
          story: story,
          state: state,
        ),
        DnaEvidenceSection(dna: dna, state: state),
        DnaConsequencesSection(dna: dna, state: state),
        if (capsuleSlot != null) capsuleSlot!,
        DnaLastUpdatedSection(dna: dna, state: state),
      ],
    );
  }
}
