/// Word card — the exam-focused meaning section (NEXUS learning
/// system: sharp-cornered AppSurface (cardSoft), ink headwords, red rule under
/// section titles, red doubled letters, red left bar on the example).
///
/// For EVERY word it shows (labels in Bengali; the word data itself in
/// English): (1) headword + Bengali meaning (2) pronunciation / IPA
/// (3) part of speech + word forms (4) synonyms (5) antonyms
/// (6) correct spelling (7) example (8) collocations (9) related
/// idiom/phrase/group verb (10) root/prefix/suffix (11) exam appearance.
///
/// HONESTY: any item the edition data does not supply is shown as
/// absent — never invented.
library;

import 'package:flutter/material.dart';

import '../data/exam_patterns.dart';
import '../data/word_display.dart';
import '../models.dart';
import '../state/app_state.dart';
import 'app_theme.dart';
import 'highlight_text.dart';

/// UI Directions §3 — Word Garden: a word's growth stage as a small,
/// calm drawn plant + Bengali stage label. The stage is DERIVED in
/// [AppState.growthStage] from review data (0 reviews = বীজ,
/// 1 = অঙ্কুর, 2–3 = পাতা, 4+ = ফুল) — never a childish reward.
/// The plant is drawn, not an emoji: a stem that grows with the
/// stage, leaves, and a restrained pink blossom only at Flower.
/// Palette only: Forest Green stem/leaves, Flamingo Pink blossom.
class WordGrowthBadge extends StatelessWidget {
  final WordGrowthStage stage;

  /// UI language for the stage label. Defaults to 'bn' so the older
  /// call sites (word detail, vocabulary lab) keep their current
  /// Bengali label until they pass the state language; pass
  /// [AppState.lang] for the English default.
  final String lang;

  const WordGrowthBadge({super.key, required this.stage, this.lang = 'bn'});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final label = lang == 'en' ? stage.labelEn : stage.labelBn;
    return Semantics(
      label: lang == 'en' ? 'Word status: $label' : 'শব্দের অবস্থা: $label',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 22,
            height: 26,
            child: CustomPaint(painter: _GrowthPlantPainter(stage)),
          ),
          const SizedBox(width: AppSpacing.s6),
          Text(
            label,
            style: AppType.chip.copyWith(
              color: AppColors.secondaryFor(brightness),
            ),
          ),
        ],
      ),
    );
  }
}

class _GrowthPlantPainter extends CustomPainter {
  final WordGrowthStage stage;

  const _GrowthPlantPainter(this.stage);

  @override
  void paint(Canvas canvas, Size size) {
    // Growth plant, guide tokens (§4): sage stem/leaves (success /
    // done green), terracotta blossom. The old forest/pink paints
    // were the deprecated teal/pink palette.
    final stemPaint = Paint()
      ..color = AppColors.sage
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final leafPaint = Paint()
      ..color = AppColors.sage
      ..style = PaintingStyle.fill;
    final blossomPaint = Paint()
      ..color = AppColors.accent
      ..style = PaintingStyle.fill;
    final cx = size.width / 2;
    final baseY = size.height - 2;
    // Stem height grows with the stage; a Seed is just a dot on
    // the ground line.
    final stemTop = switch (stage) {
      WordGrowthStage.seed => baseY - 2,
      WordGrowthStage.sprout => baseY - 9,
      WordGrowthStage.leaf => baseY - 15,
      WordGrowthStage.flower => baseY - 19,
    };
    // Ground line.
    canvas.drawLine(
      Offset(2, baseY),
      Offset(size.width - 2, baseY),
      stemPaint,
    );
    if (stage == WordGrowthStage.seed) {
      canvas.drawCircle(Offset(cx, baseY - 3), 2.2, leafPaint);
      return;
    }
    canvas.drawLine(Offset(cx, baseY), Offset(cx, stemTop), stemPaint);
    // One small leaf from Sprout on; two leaves from Leaf on.
    _leaf(canvas, leafPaint, Offset(cx, stemTop + 5), -1);
    if (stage == WordGrowthStage.leaf ||
        stage == WordGrowthStage.flower) {
      _leaf(canvas, leafPaint, Offset(cx, stemTop + 9), 1);
    }
    if (stage == WordGrowthStage.flower) {
      canvas.drawCircle(Offset(cx, stemTop - 1), 3.4, blossomPaint);
    }
  }

  void _leaf(Canvas canvas, Paint paint, Offset at, int side) {
    final path = Path()
      ..moveTo(at.dx, at.dy)
      ..quadraticBezierTo(
        at.dx + 6 * side,
        at.dy - 4,
        at.dx + 2 * side,
        at.dy - 7,
      )
      ..quadraticBezierTo(at.dx + 1 * side, at.dy - 2, at.dx, at.dy)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_GrowthPlantPainter old) => old.stage != stage;
}

/// Collapsed word row, shared by English, Search and Library.
/// Sharp-cornered surface, ink headword, red left edge when open, red bookmark
/// glyph when bookmarked, chevron rotates when open.
class CollapsedWordRow extends StatelessWidget {
  final Edition edition;
  final VocabWord word;
  final AppState state;
  final bool open;
  final VoidCallback onToggle;
  final String? highlight;

  const CollapsedWordRow({
    super.key,
    required this.edition,
    required this.word,
    required this.state,
    required this.open,
    required this.onToggle,
    this.highlight,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentFor(Theme.of(context).brightness);
    final bookmarked = state.isWordBookmarked(edition.date, word.headword);
    final brightness = Theme.of(context).brightness;
    final headStyle = AppType.headline.copyWith(height: 1.3);
    // 2.1: the open row takes the sand fill (the kit's selected
    // state) instead of wearing a coloured left bar; the outline
    // comes from the shape engine (role cardSoft).
    final soft = AppColors.surfaceSoftFor(brightness);
    return AppSurface(
      key: ValueKey('word-row-${word.headword}'),
      role: SurfaceRole.cardSoft,
      color: open ? AppColors.sandFor(brightness) : soft,
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screen,
        vertical: AppSpacing.s4,
      ),
      padding: EdgeInsets.zero,
      onTap: onToggle,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s16,
          vertical: AppSpacing.s12,
        ),
        child: Row(
          children: [
            if (open)
              SizedBox(
                key: ValueKey('word-open-${word.headword}'),
                width: 0,
                height: 0,
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        // Brief (B): headwords display Title Case.
                        // Brief (C): a long headword must never split
                        // mid-word — FittedBox shrinks it onto one
                        // line instead.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: highlight != null
                              ? HighlightText(
                                  text: titleCase(word.headword),
                                  query: highlight!,
                                  style: headStyle,
                                )
                              : Text(
                                  titleCase(word.headword),
                                  style: headStyle,
                                ),
                        ),
                      ),
                      if (bookmarked) ...[
                        const SizedBox(width: AppSpacing.s6),
                        Icon(Icons.bookmark, size: 16, color: accent),
                      ],
                    ],
                  ),
                  if (hasValue(word.banglaMeaning))
                    Text(
                      word.banglaMeaning!,
                      // Brief (C): two full lines before ellipsising,
                      // never cut a word in half.
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.bodySmall.copyWith(color: AppColors.secondaryFor(brightness)),
                    ),
                ],
              ),
            ),
            // Brief (C): clear spacing between the word column and
            // the POS / chevron.
            const SizedBox(width: AppSpacing.s12),
            if (hasValue(word.partOfSpeech))
              // Flexible + ellipsis: a long part of speech
              // ("Verb (past participle) / Adjective") must never
              // push the row past the screen at 200% text scale.
              Flexible(
                child: Text(
                  word.partOfSpeech!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.meta.copyWith(
                    color: AppColors.faintFor(brightness),
                  ),
                ),
              ),
            const SizedBox(width: AppSpacing.s8),
            AnimatedRotation(
              turns: open ? 0.5 : 0,
              duration: AppMotion.standard,
              curve: AppMotion.curve,
              child: Icon(
                Icons.keyboard_arrow_down,
                color: AppColors.secondaryFor(brightness),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Self-contained expandable word row for Search and Library: the
/// collapsed row + inline full card on tap (its own open state).
/// English uses [CollapsedWordRow] directly (one open at a time).
class ExpandableWordRow extends StatefulWidget {
  final Edition edition;
  final VocabWord word;
  final AppState state;
  final String? highlight;
  final VoidCallback? onFullPage;

  const ExpandableWordRow({
    super.key,
    required this.edition,
    required this.word,
    required this.state,
    this.highlight,
    this.onFullPage,
  });

  @override
  State<ExpandableWordRow> createState() => _ExpandableWordRowState();
}

class _ExpandableWordRowState extends State<ExpandableWordRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        CollapsedWordRow(
          edition: widget.edition,
          word: widget.word,
          state: widget.state,
          open: _open,
          highlight: widget.highlight,
          onToggle: () => setState(() => _open = !_open),
        ),
        AnimatedSize(
          duration: AppMotion.standard,
          curve: AppMotion.curve,
          alignment: Alignment.topCenter,
          child: _open
              ? Column(
                  children: [
                    WordCard(
                      edition: widget.edition,
                      word: widget.word,
                      state: widget.state,
                      highlight: widget.highlight,
                    ),
                    if (widget.onFullPage != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(AppSpacing.s16, 0, AppSpacing.s16, AppSpacing.s8),
                        child: SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: widget.onFullPage,
                            icon: const Icon(Icons.open_in_full, size: 18),
                            label: Text(widget.state.t('fullPage')),
                          ),
                        ),
                      ),
                  ],
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class WordCard extends StatelessWidget {
  final Edition edition;
  final VocabWord word;
  final AppState state;
  final String? highlight;
  final EdgeInsetsGeometry margin;

  /// UI Directions §3: when true (Vocabulary Lab list) the card
  /// ends with two accessible buttons — "জানি" (swipe up) and
  /// "আবার দেখুন" (swipe down) — so the review gesture also works
  /// without swiping.
  final bool showGardenActions;

  const WordCard({
    super.key,
    required this.edition,
    required this.word,
    required this.state,
    this.highlight,
    this.margin = const EdgeInsets.symmetric(
      horizontal: AppSpacing.screen,
      vertical: AppSpacing.s4,
    ),
    this.showGardenActions = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = state.t;
    final accent = AppColors.accentFor(Theme.of(context).brightness);
    // Every text colour is explicit ink here. Nothing in this card
    // may inherit a colour: an inherited style is what let Flutter's
    // red-monospace-yellow-underline fallback style leak in when the
    // card had no Material ancestor (v1.2.0 bug).
    final ink = AppColors.inkFor(Theme.of(context).brightness);
    final secondary = AppColors.secondaryFor(Theme.of(context).brightness);
    final bookmarked = state.isWordBookmarked(edition.date, word.headword);
    final related = edition.relatedPhrasesFor(word);
    final examTypes = examTypesFor(word, edition, state.lang);
    final verifiedPattern =
        verifiedExamPatternFor(word.headword, state.lang);

    return AppSurface(
      role: SurfaceRole.cardSoft,
      margin: margin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                // Brief (B): headwords display Title Case.
                child: highlight != null
                    ? HighlightText(
                        text: titleCase(word.headword),
                        query: highlight!,
                        style: AppType.display.copyWith(fontWeight: FontWeight.w700, color: ink),
                      )
                    : Text(
                        titleCase(word.headword),
                        style: AppType.display.copyWith(fontWeight: FontWeight.w700, color: ink),
                      ),
              ),
              IconButton(
                icon: Icon(
                  bookmarked ? Icons.bookmark : Icons.bookmark_border,
                  color: bookmarked ? accent : null,
                ),
                tooltip: bookmarked ? t('removeBookmark') : t('bookmark'),
                onPressed: () =>
                    state.toggleWordBookmark(edition.date, word.headword),
              ),
            ],
          ),
          // Word Garden (§3): growth stage derived from review data.
          WordGrowthBadge(
            stage: state.growthStage(edition.date, word.headword),
            lang: state.lang,
          ),
          const SizedBox(height: AppSpacing.s4),
          if (hasValue(word.banglaMeaning))
            Text(
              word.banglaMeaning!,
              style: AppType.title.copyWith(fontWeight: FontWeight.w700, height: 1.4, color: ink),
            ),
          const SizedBox(height: AppSpacing.s4),
          _MetaRow(
            label: t('difficulty'),
            value: _difficultyLabel(word.difficulty, state),
          ),
          if (hasValue(word.priority))
            _MetaRow(
              label: t('priority'),
              value: _priorityLabel(word.priority, state),
            ),
          const Divider(height: 20),
          _Section(
            title: t('pronunciation'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hasValue(word.ipa))
                  Text(
                    word.ipa!,
                    style: AppType.ipa.copyWith(color: ink),
                  ),
                if (hasValue(word.banglaPhonetic))
                  Text(
                    word.banglaPhonetic!,
                    style: AppType.rowSummary.copyWith(height: 1.5, color: ink),
                  ),
                if (!hasValue(word.ipa) && !hasValue(word.banglaPhonetic))
                  _Absent(text: t('noDataForWord')),
              ],
            ),
          ),
          _Section(
            title: t('partOfSpeech'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hasValue(word.partOfSpeech))
                  Text(
                    word.partOfSpeech!,
                    style: AppType.rowSummary.copyWith(color: ink),
                  ),
                const SizedBox(height: AppSpacing.s6),
                Text(
                  t('wordForms'),
                  style: AppType.chip.copyWith(color: ink),
                ),
                const SizedBox(height: AppSpacing.s4),
                if (word.hasWordFamily)
                  Wrap(
                    spacing: AppSpacing.s6,
                    runSpacing: AppSpacing.s6,
                    children: word.wordFamily
                        .map((f) => _LearnChip(label: f))
                        .toList(),
                  )
                else
                  _Absent(text: t('noDataForWord')),
              ],
            ),
          ),
          _Section(
            title: t('synonyms'),
            child: word.hasSynonyms
                ? Text(
                    word.synonyms.join(' ; '),
                    style: AppType.rowSummary.copyWith(color: ink),
                  )
                : _Absent(text: t('noDataForWord')),
          ),
          _Section(
            title: t('antonyms'),
            child: word.hasAntonyms
                ? Text(
                    word.antonyms.join(' ; '),
                    style: AppType.rowSummary.copyWith(color: ink),
                  )
                : _Absent(text: t('noDirectAntonym')),
          ),
          _Section(
            title: t('spelling'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 1,
                  children: [
                    for (var i = 0; i < word.spellingLetters.length; i++)
                      Text(
                        word.spellingLetters[i],
                        style: AppType.title.copyWith(
                          fontWeight: FontWeight.w700,
                          color: word.doubledLetterIndexes.contains(i)
                              ? accent
                              : ink,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  t('spellingNote'),
                  style: AppType.meta.copyWith(color: secondary),
                ),
              ],
            ),
          ),
          _Section(
            title: t('example'),
            child: hasValue(word.example)
                ? IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(width: 4, color: accent),
                        const SizedBox(width: AppSpacing.s10),
                        Expanded(
                          child: Text(
                            '“${word.example!}”',
                            textAlign: TextAlign.justify,
                            style: AppType.rowSummary.copyWith(color: ink),
                          ),
                        ),
                      ],
                    ),
                  )
                : _Absent(text: t('noDataForWord')),
          ),
          if (hasValue(word.contextNote))
            _Section(
              title: t('newspaperContext'),
              child: Text(
                word.contextNote!,
                textAlign: TextAlign.justify,
                style: AppType.bodySmall.copyWith(color: ink),
              ),
            ),
          _Section(
            title: t('collocations'),
            child: word.hasCollocations
                ? Text(
                    word.collocations.join(' ; '),
                    style: AppType.rowSummary.copyWith(color: ink),
                  )
                : _Absent(text: t('noDataForWord')),
          ),
          _Section(
            title: t('relatedPhrase'),
            child: related.isNotEmpty
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: related
                        .map(
                          (p) => Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.s4),
                            child: Text(
                              '• ${p.phrase}'
                              '${hasValue(p.banglaMeaning) ? ': ${p.banglaMeaning}' : ''}',
                              style: AppType.rowSummary.copyWith(color: ink),
                            ),
                          ),
                        )
                        .toList(),
                  )
                : _Absent(text: t('noDataForWord')),
          ),
          _Section(
            title: t('wordStructure'),
            child: word.commonStem != null
                ? Text(
                    '${word.commonStem} + ${word.wordFamily.join(' / ')}',
                    style: AppType.rowSummary.copyWith(color: ink),
                  )
                : _Absent(text: t('noDataForWord')),
          ),
          _Section(
            title: t('examAppearance'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: AppSpacing.s6,
                  runSpacing: AppSpacing.s6,
                  children: examTypes.map((e) => _LearnChip(label: e)).toList(),
                ),
                const SizedBox(height: AppSpacing.s8),
                if (verifiedPattern != null)
                  Text(
                    '${t('examRefVerified')}: $verifiedPattern',
                    style: AppType.caption.copyWith(
                      fontWeight: FontWeight.w500,
                      color: ink,
                    ),
                  )
                else
                  Text(
                    t('examRefNone'),
                    style: AppType.caption.copyWith(color: secondary),
                  ),
              ],
            ),
          ),
          const Divider(height: 20),
          if (hasValue(word.bcsRelevance))
            _Section(
              title: t('relevance'),
              child: Text(
                word.bcsRelevance!,
                textAlign: TextAlign.justify,
                style: AppType.bodySmall.copyWith(color: ink),
              ),
            ),
          if (hasValue(word.sourcePublication) ||
              hasValue(word.articleHeadline))
            _Section(
              title: t('source'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasValue(word.sourcePublication))
                    Text(
                      word.sourcePublication!,
                      style: AppType.bodySmall.copyWith(fontWeight: FontWeight.w700, color: ink),
                    ),
                  if (hasValue(word.articleHeadline))
                    Text(
                      word.articleHeadline!,
                      style: AppType.bodySmall.copyWith(height: 1.4, color: ink),
                    ),
                  if (hasValue(word.publicationDate))
                    Text(
                      word.publicationDate!,
                      style: AppType.meta.copyWith(color: secondary),
                    ),
                  if (hasValue(word.sourceUrl))
                    TextButton.icon(
                      onPressed: () => openExternalUrl(word.sourceUrl),
                      icon: const Icon(Icons.open_in_new, size: 16),
                      label: Text(t('openSource')),
                    ),
                ],
              ),
            ),
          // Word Garden (§3) review actions — the accessible
          // equivalent of swipe up ("I know it") / swipe down
          // ("review soon"). Shown only where the lab asks for them.
          if (showGardenActions) ...[
            const Divider(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        state.setWordResult(edition.date, word.headword, false),
                    icon: const Icon(Icons.refresh, size: 18),
                    label: Text(state.t('reviewAgain')),
                  ),
                ),
                const SizedBox(width: AppSpacing.s10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () =>
                        state.setWordResult(edition.date, word.headword, true),
                    icon: const Icon(Icons.check, size: 18),
                    label: Text(state.t('knowIt')),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _difficultyLabel(String? value, AppState state) {
    return switch (value?.trim()) {
      'Advanced' => state.t('difficultyAdvanced'),
      'Intermediate' => state.t('difficultyIntermediate'),
      'Previously covered' => state.t('difficultyPreviously'),
      _ => value ?? '—',
    };
  }

  String _priorityLabel(String? value, AppState state) {
    return switch (value?.trim()) {
      'High' => state.t('priorityHigh'),
      'Medium' => state.t('priorityMedium'),
      _ => value ?? '—',
    };
  }
}

/// Paper chip with a hairline border — no tint fill.
class _LearnChip extends StatelessWidget {
  final String label;

  const _LearnChip({required this.label});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: AppShapes.chip.padding,
      decoration: BoxDecoration(
        color: dark ? AppColors.darkSurface : AppColors.surface,
        border: Border.all(
          color: dark ? AppColors.darkHairline : AppColors.hairline,
          width: AppShapes.hairlineWidth,
        ),
        borderRadius: AppShapes.chip.radius,
      ),
      child: Text(
        label,
        style: AppType.caption.copyWith(color: AppColors.inkFor(Theme.of(context).brightness)),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final Widget child;

  const _Section({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentFor(Theme.of(context).brightness);
    // Title colour is explicit ink: red belongs to the rule below,
    // never to the text itself.
    final ink = AppColors.inkFor(Theme.of(context).brightness);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppType.chip.copyWith(color: ink),
          ),
          const SizedBox(height: AppSpacing.s4),
          Container(width: 24, height: 2, color: accent),
          const SizedBox(height: AppSpacing.s6),
          child,
        ],
      ),
    );
  }
}

class _Absent extends StatelessWidget {
  final String text;

  const _Absent({required this.text});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: AppType.bodySmall.copyWith(
        color: AppColors.secondaryFor(Theme.of(context).brightness),
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  final String label;
  final String value;

  const _MetaRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s2),
      child: Text(
        '$label: $value',
        style: AppType.caption.copyWith(
          color: AppColors.secondaryFor(Theme.of(context).brightness),
        ),
      ),
    );
  }
}

/// Phrase card — same AppSurface + section system as WordCard.
class PhraseCard extends StatelessWidget {
  final Phrase phrase;
  final AppState state;

  const PhraseCard({super.key, required this.phrase, required this.state});

  @override
  Widget build(BuildContext context) {
    final t = state.t;
    // Explicit ink everywhere, same rule as WordCard: nothing here
    // may inherit a colour (v1.2.0 fallback-style bug).
    final ink = AppColors.inkFor(Theme.of(context).brightness);
    final secondary = AppColors.secondaryFor(Theme.of(context).brightness);
    return AppSurface(
      role: SurfaceRole.cardSoft,
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screen,
        vertical: AppSpacing.s4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            phrase.phrase,
            style: AppType.headline.copyWith(color: ink),
          ),
          if (hasValue(phrase.banglaMeaning))
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s4),
              child: Text(
                phrase.banglaMeaning!,
                style: AppType.title.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.accentFor(Theme.of(context).brightness),
                ),
              ),
            ),
          if (hasValue(phrase.type))
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s2),
              child: Text(
                phrase.type!,
                style: AppType.caption.copyWith(color: secondary),
              ),
            ),
          const SizedBox(height: AppSpacing.s10),
          if (hasValue(phrase.englishExplanation))
            _Section(
              title: t('englishExplanation'),
              child: Text(
                phrase.englishExplanation!,
                textAlign: TextAlign.justify,
                style: AppType.rowSummary.copyWith(color: ink),
              ),
            ),
          if (hasValue(phrase.usage))
            _Section(
              title: t('usage'),
              child: Text(
                phrase.usage!,
                textAlign: TextAlign.justify,
                style: AppType.bodySmall.copyWith(color: ink),
              ),
            ),
          if (hasValue(phrase.example1) || hasValue(phrase.example2))
            _Section(
              title: t('example'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasValue(phrase.example1))
                    Text(
                      '“${phrase.example1!}”',
                      textAlign: TextAlign.justify,
                      style: AppType.rowSummary.copyWith(color: ink),
                    ),
                  if (hasValue(phrase.example2))
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.s4),
                      child: Text(
                        '“${phrase.example2!}”',
                        textAlign: TextAlign.justify,
                        style: AppType.rowSummary.copyWith(color: ink),
                      ),
                    ),
                ],
              ),
            ),
          if (phrase.collocations.isNotEmpty)
            _Section(
              title: t('collocations'),
              child: Text(
                phrase.collocations.join(' ; '),
                style: AppType.rowSummary.copyWith(color: ink),
              ),
            ),
          if (hasValue(phrase.examValue))
            _Section(
              title: t('examValue'),
              child: Text(
                phrase.examValue!,
                textAlign: TextAlign.justify,
                style: AppType.bodySmall.copyWith(color: ink),
              ),
            ),
          if (hasValue(phrase.sourcePublication))
            Text(
              '${t('source')}: ${phrase.sourcePublication!}'
              '${hasValue(phrase.articleHeadline) ? ': ${phrase.articleHeadline}' : ''}',
              style: AppType.caption.copyWith(height: 1.4, color: secondary),
            ),
          if (hasValue(phrase.sourceUrl))
            TextButton.icon(
              onPressed: () => openExternalUrl(phrase.sourceUrl),
              icon: const Icon(Icons.open_in_new, size: 16),
              label: Text(t('openSource')),
            ),
        ],
      ),
    );
  }
}
