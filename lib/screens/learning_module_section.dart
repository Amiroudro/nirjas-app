/// Learning module sections on the story screen — the 11-section
/// model (LEARNING_MODULE_MODEL_V2.md, confirmed 2026-11-18).
///
/// Renders the per-story `learning_module` in the app's existing story
/// design language: warm paper, near-black ink, ONE accent for key
/// numbers / answers only, Noto Sans Bengali body, hairline separators.
/// News facts and GK facts stay in separate sections with separate
/// sources — the verified-facts section carries the news sources, the
/// topic-GK, institutions and extra-knowledge sections carry their
/// own authoritative sources underneath. Nothing is invented: every
/// section renders only what the module JSON carries, and a missing
/// part renders nothing. A story without a module never reaches this
/// widget (the story screen guards on `story.learningModule != null`),
/// so the old screen is unchanged for older data. The 16 renovated
/// editions carry the v1 shape (`exam_notes` instead of the
/// institutions / extra-knowledge sections, plain-string news
/// source, map-keyed MCQ options) — the parser accepts both shapes
/// and this widget renders whatever keys a file carries.
///
/// Order: hero figure + news summary, verified facts, topic GK lesson,
/// institutions, extra knowledge, exam notes (v1 only), MCQ practice
/// (interactive: tap an option to reveal the correct answer +
/// explanation), written prep, vocabulary, revision, deep prep.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/quiz_option_validity.dart';
import '../data/story_dedupe.dart';
import '../data/strings.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/living_facts_badge.dart';
import '../widgets/nirjas_components.dart';

class LearningModuleSection extends StatefulWidget {
  final LearningModule module;
  final String lang;
  final AppState state;

  const LearningModuleSection({
    super.key,
    required this.module,
    required this.lang,
    required this.state,
  });

  @override
  State<LearningModuleSection> createState() => _LearningModuleSectionState();
}

class _LearningModuleSectionState extends State<LearningModuleSection> {
  /// MCQ practice answers: question index -> picked option key.
  final Map<int, String> _answers = {};

  List<LmMcq> get _validMcqs => widget.module.mcqPractice
      .where((m) => isValidQuizOptions(
            [for (final k in m.optionKeys) m.options[k] ?? ''],
            m.optionKeys.indexOf(m.correct),
          ))
      .toList();

  /// Living Facts ledger (features 7–9): loaded once, so verified
  /// facts still showing a superseded value can carry the Updated
  /// badge. A missing or broken file leaves this empty — no badge,
  /// no crash.
  List<FactLedgerEntry> _ledger = const [];

  @override
  void initState() {
    super.initState();
    _loadLedger();
  }

  Future<void> _loadLedger() async {
    try {
      final raw = await rootBundle.loadString('assets/fact-ledger.json');
      final data = jsonDecode(raw);
      final entries = data is Map<String, dynamic> ? data['entries'] : null;
      if (entries is! List) return;
      final out = <FactLedgerEntry>[];
      for (final item in entries) {
        if (item is Map<String, dynamic>) {
          out.add(FactLedgerEntry.fromJson(item));
        } else if (item is Map) {
          out.add(FactLedgerEntry.fromJson(Map<String, dynamic>.from(item)));
        }
      }
      if (mounted) setState(() => _ledger = out);
    } catch (_) {
      // Ledger unavailable: verified facts render without badges.
    }
  }

  LearningModule get _m => widget.module;
  String get _lang => widget.lang;
  String _t(String key) => widget.state.t(key);

  String _d(String text) => storyDigits(text, _lang);

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final children = <Widget>[
      Container(height: 1, color: AppColors.storyHairlineFor(brightness)),
      const SizedBox(height: AppSpacing.s16),
      StoryLabelHeading(label: _t('lmModuleTitle')),
      // Render-time dedupe (2026-12-23): the module hero figure +
      // question label restates the banner numeral and the first
      // verified fact / Remember card. It renders only when it is
      // distinct from the module's own verified facts.
      if (_m.heroFigure != null &&
          !isRestatement(
            '${_m.heroLabel ?? ''} ${_m.heroFigure}',
            [
              for (final f in _m.verifiedFacts)
                '${f.label ?? ''} ${f.value}',
            ],
          )) ...[
        const SizedBox(height: AppSpacing.s16),
        _HeroFigure(module: _m, lang: _lang),
      ],
      if (_m.newsSummary != null && _m.newsSummary!.trim().isNotEmpty) ...[
        const SizedBox(height: AppSpacing.sectionGap),
        StoryLabelHeading(label: _t('lmNews')),
        const SizedBox(height: AppSpacing.s8),
        Text(
          _d(_m.newsSummary!),
          textAlign: TextAlign.justify,
          style: AppType.storyBody.copyWith(color: ink),
        ),
        // v2: the source is an explicit object — rendered as a
        // tappable link line (publication • Bangla date). v1 keeps
        // the plain source string below it.
        if (_m.newsSourceObj != null && !_m.newsSourceObj!.isEmpty)
          _NewsSourceLine(source: _m.newsSourceObj!, lang: _lang),
        if (_m.newsSource != null && _m.newsSource!.trim().isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s8),
          Text(
            '${_t('source')}: ${_d(_m.newsSource!)}',
            style: AppType.meta.copyWith(
                height: 1.5, color: AppColors.secondaryFor(brightness)),
          ),
        ],
      ],
      if (_m.verifiedFacts.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.sectionGap),
        StorySectionHeading(title: _t('lmVerifiedFacts')),
        const SizedBox(height: AppSpacing.s12),
        _FactRows(
          facts: _m.verifiedFacts,
          lang: _lang,
          ledgerEntries: _ledger,
        ),
      ],
      if (_m.topicGk != null || _m.topicGkMarker != null) ...[
        const SizedBox(height: AppSpacing.sectionGap),
        StorySectionHeading(title: _t('lmTopicGk')),
        const SizedBox(height: AppSpacing.s12),
        if (_m.topicGkMarker != null)
          Text(
            _d(_m.topicGkMarker!),
            textAlign: TextAlign.justify,
            style: AppType.body.copyWith(
                height: 1.6, color: AppColors.secondaryFor(brightness)),
          )
        else if (_m.topicGk != null)
          _TopicGkBody(gk: _m.topicGk!, lang: _lang, state: widget.state),
      ],
      if (_m.examNotes != null || _m.examNotesMarker != null) ...[
        const SizedBox(height: AppSpacing.sectionGap),
        StorySectionHeading(title: _t('lmExamNotes')),
        const SizedBox(height: AppSpacing.s12),
        if (_m.examNotesMarker != null)
          Text(
            _d(_m.examNotesMarker!),
            textAlign: TextAlign.justify,
            style: AppType.body.copyWith(
                height: 1.6, color: AppColors.secondaryFor(brightness)),
          )
        else if (_m.examNotes != null)
          _ExamNotesBody(
            notes: _m.examNotes!,
            lang: _lang,
            state: widget.state,
          ),
      ],
      if (_m.institutions.isNotEmpty || _m.institutionsMarker != null) ...[
        const SizedBox(height: AppSpacing.sectionGap),
        StorySectionHeading(title: _t('lmInstitutions')),
        const SizedBox(height: AppSpacing.s12),
        if (_m.institutionsMarker != null)
          _LmMarker(text: _d(_m.institutionsMarker!), lang: _lang)
        else
          _InstitutionsBody(items: _m.institutions, lang: _lang),
      ],
      if (_m.extraKnowledge.isNotEmpty || _m.extraKnowledgeMarker != null) ...[
        const SizedBox(height: AppSpacing.sectionGap),
        StorySectionHeading(title: _t('lmExtraKnowledge')),
        const SizedBox(height: AppSpacing.s12),
        if (_m.extraKnowledgeMarker != null)
          _LmMarker(text: _d(_m.extraKnowledgeMarker!), lang: _lang)
        else
          _ExtraKnowledgeBody(items: _m.extraKnowledge, lang: _lang),
      ],
      if (_validMcqs.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.sectionGap),
        StorySectionHeading(title: _t('lmMcqPractice')),
        const SizedBox(height: AppSpacing.s12),
        for (var i = 0; i < _validMcqs.length; i++)
          Padding(
            padding: EdgeInsets.only(
              bottom: i < _validMcqs.length - 1 ? 12 : 0,
            ),
            child: _LmMcqCard(
              mcq: _validMcqs[i],
              index: i,
              selected: _answers[i],
              onSelect: (key) => setState(() => _answers[i] = key),
              lang: _lang,
              state: widget.state,
            ),
          ),
      ],
      if (_m.writtenPrep.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.sectionGap),
        StorySectionHeading(title: _t('lmWrittenPrep')),
        for (var i = 0; i < _m.writtenPrep.length; i++) ...[
          const SizedBox(height: AppSpacing.s16),
          _WrittenItem(
            item: _m.writtenPrep[i],
            lang: _lang,
            state: widget.state,
          ),
        ],
      ],
      if (_m.vocabulary.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.sectionGap),
        StorySectionHeading(title: _t('lmVocabulary')),
        const SizedBox(height: AppSpacing.s12),
        for (var i = 0; i < _m.vocabulary.length; i++) ...[
          _VocabRow(word: _m.vocabulary[i], lang: _lang, state: widget.state),
          if (i < _m.vocabulary.length - 1) ...[
            const SizedBox(height: AppSpacing.s14),
            Container(height: 1, color: AppColors.storyHairlineFor(brightness)),
            const SizedBox(height: AppSpacing.s14),
          ],
        ],
      ],
      if (_m.revision != null) ...[
        const SizedBox(height: AppSpacing.sectionGap),
        StorySectionHeading(title: _t('lmRevision')),
        const SizedBox(height: AppSpacing.s12),
        _RevisionBody(revision: _m.revision!, lang: _lang, state: widget.state),
      ],
      if (_m.deepPrep.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.sectionGap),
        StorySectionHeading(title: _t('lmDeepPrep')),
        const SizedBox(height: AppSpacing.s10),
        for (var i = 0; i < _m.deepPrep.length; i++)
          Padding(
            padding: EdgeInsets.only(
              bottom: i < _m.deepPrep.length - 1 ? 10 : 0,
            ),
            child: _LmBullet(text: _d(_m.deepPrep[i]), lang: _lang),
          ),
      ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }
}

/// Hero figure: the single most exam-askable number, big in the accent,
/// with its label underneath — the fact-tile visual language.
class _HeroFigure extends StatelessWidget {
  final LearningModule module;
  final String lang;

  const _HeroFigure({required this.module, required this.lang});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final secondary = AppColors.secondaryFor(brightness);
    final accent = AppColors.storyAccentFor(brightness);
    return SizedBox(
      width: double.infinity,
      child: NirjasBlock(
        fill: NirjasFill.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              storyDigits(module.heroFigure!, lang),
              style: AppType.headwordLarge.copyWith(color: accent),
            ),
            if (module.heroLabel != null &&
                module.heroLabel!.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s4),
              Text(
                storyDigits(module.heroLabel!, lang),
                style: AppType.caption.copyWith(color: secondary),
              ),
            ],
            if (module.heroNote != null &&
                module.heroNote!.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s4),
              Text(
                storyDigits(module.heroNote!, lang),
                style: AppType.caption.copyWith(color: secondary),
              ),
            ],
            if (module.heroSource != null &&
                module.heroSource!.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s4),
              Text(
                storyDigits(module.heroSource!, lang),
                style: AppType.meta.copyWith(height: 1.5, color: secondary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Label/value fact rows with hairline separators. A fact without a
/// label renders as a dash bullet instead.
///
/// Living Facts (features 7–9): when [ledgerEntries] is supplied
/// (verified facts ONLY — the GK/tables call sites pass nothing), a
/// row still showing a superseded value gets the Updated badge under
/// it, naming old → new with the new source and date. No match, no
/// badge — never a bare "updated".
class _FactRows extends StatelessWidget {
  final List<LmFact> facts;
  final String lang;
  final List<FactLedgerEntry> ledgerEntries;

  const _FactRows({
    required this.facts,
    required this.lang,
    this.ledgerEntries = const [],
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    final hairline = AppColors.storyHairlineFor(brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < facts.length; i++) ...[
          if (i > 0) ...[
            const SizedBox(height: AppSpacing.s12),
            Container(height: 1, color: hairline),
            const SizedBox(height: AppSpacing.s12),
          ],
          if (facts[i].label != null && facts[i].label!.trim().isNotEmpty) ...[
            Text(
              storyDigits(facts[i].label!, lang),
              style: AppType.caption.copyWith(
                  height: 1.4, color: secondary, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.s2),
            Text(
              storyDigits(facts[i].value, lang),
              style: AppType.body
                  .copyWith(height: 1.6, fontWeight: FontWeight.w700)
                  .copyWith(color: ink),
            ),
          ] else
            _LmBullet(text: storyDigits(facts[i].value, lang), lang: lang),
          // v2 verified facts carry a date; shown with the source,
          // never as a raw ISO string.
          if ((facts[i].source != null && facts[i].source!.trim().isNotEmpty) ||
              (facts[i].date != null && facts[i].date!.trim().isNotEmpty)) ...[
            const SizedBox(height: AppSpacing.s2),
            Text(
              [
                if (facts[i].source != null &&
                    facts[i].source!.trim().isNotEmpty)
                  storyDigits(facts[i].source!, lang),
                if (facts[i].date != null && facts[i].date!.trim().isNotEmpty)
                  _displayDate(facts[i].date!, lang),
              ].join(' · '),
              style: AppType.meta.copyWith(height: 1.5, color: secondary),
            ),
          ],
          if (ledgerEntries.isNotEmpty)
            for (final old in supersededEntriesForFact(
              '${facts[i].label ?? ''} ${facts[i].value}',
              ledgerEntries,
            )) ...[
              const SizedBox(height: AppSpacing.s8),
              LivingFactsBadge(
                oldEntry: old,
                newEntry: findLivingFactsReplacement(ledgerEntries, old)!,
                lang: lang,
              ),
            ],
        ],
      ],
    );
  }
}

/// An ISO date rendered as a Bangla date; any other text passes
/// through digit conversion only, never shown raw as ISO.
String _displayDate(String raw, String lang) {
  final m = RegExp(r'\d{4}-\d{2}-\d{2}').firstMatch(raw);
  if (m != null) return storyDigits(formatEditionDate(m.group(0)!, lang), lang);
  return storyDigits(raw, lang);
}

/// The v2 news source line: publication • Bangla date, tappable to
/// open the original article. The URL itself is never shown as text.
class _NewsSourceLine extends StatelessWidget {
  final LmNewsSource source;
  final String lang;

  const _NewsSourceLine({required this.source, required this.lang});

  @override
  Widget build(BuildContext context) {
    final secondary = AppColors.secondaryFor(Theme.of(context).brightness);
    final parts = [
      if (source.publication != null && source.publication!.trim().isNotEmpty)
        source.publication!.trim(),
      if (source.date != null && source.date!.trim().isNotEmpty)
        _displayDate(source.date!, lang),
    ].join(' · ');
    final line = parts.isEmpty ? null : storyDigits(parts, lang);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s8),
      child: InkWell(
        onTap: source.url != null && source.url!.trim().isNotEmpty
            ? () => openExternalUrl(source.url)
            : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (line != null)
              Expanded(
                child: Text(
                  line,
                  style: AppType.meta.copyWith(height: 1.5, color: secondary),
                ),
              ),
            if (source.url != null && source.url!.trim().isNotEmpty) ...[
              const SizedBox(width: AppSpacing.s6),
              Icon(Icons.open_in_new,
                  size: AppIconSizes.inline, color: secondary),
            ],
          ],
        ),
      ),
    );
  }
}

/// The per-section "যাচাই করা যায়নি" marker: italic secondary text,
/// shown instead of content for that section only.
class _LmMarker extends StatelessWidget {
  final String text;
  final String lang;

  const _LmMarker({required this.text, required this.lang});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    // Bangla has no true italic (the app bundles upright faces only, so
    // italics would be a synthesised slant). The news / general-
    // knowledge boundary is marked with a quiet neutral rule instead.
    return Container(
      padding: const EdgeInsets.only(left: AppSpacing.s12),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(
            color: AppColors.storyHairlineFor(brightness),
            width: 3,
          ),
        ),
      ),
      child: Text(
        storyDigits(text, lang),
        textAlign: TextAlign.justify,
        style: AppType.rowSummary
            .copyWith(color: AppColors.secondaryFor(brightness)),
      ),
    );
  }
}

/// The pink dot used as a list marker (aligned to the first text line).
class _LmDot extends StatelessWidget {
  const _LmDot();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 13),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: AppShapes.dot,
          color: AppColors.storyAccentFor(Theme.of(context).brightness),
        ),
        child: const SizedBox(width: 7, height: 7),
      ),
    );
  }
}

/// One dot bullet row (same as the story screen's "কী ঘটেছে" bullets).
class _LmBullet extends StatelessWidget {
  final String text;
  final String lang;

  const _LmBullet({required this.text, required this.lang});

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.inkFor(Theme.of(context).brightness);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _LmDot(),
        const SizedBox(width: AppSpacing.s12),
        Expanded(
          child: Text(
            storyDigits(text, lang),
            style: AppType.storyBody.copyWith(color: ink),
          ),
        ),
      ],
    );
  }
}

/// The topic-GK lesson body: title, intro paragraph, fact rows,
/// distinctions, then its own authoritative sources.
class _TopicGkBody extends StatelessWidget {
  final LmTopicGk gk;
  final String lang;
  final AppState state;

  const _TopicGkBody({
    required this.gk,
    required this.lang,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (gk.title != null && gk.title!.trim().isNotEmpty) ...[
          Text(
            storyDigits(gk.title!, lang),
            style: AppType.title.copyWith(color: ink),
          ),
          const SizedBox(height: AppSpacing.s8),
        ],
        if (gk.intro != null && gk.intro!.trim().isNotEmpty) ...[
          Text(
            storyDigits(gk.intro!, lang),
            textAlign: TextAlign.justify,
            style: AppType.storyBody.copyWith(color: ink),
          ),
          const SizedBox(height: AppSpacing.s12),
        ],
        if (gk.facts.isNotEmpty) _FactRows(facts: gk.facts, lang: lang),
        // v2: titled label/value tables inside the lesson.
        if (gk.tables.isNotEmpty) ...[
          for (var t = 0; t < gk.tables.length; t++) ...[
            const SizedBox(height: AppSpacing.s16),
            if (gk.tables[t].title != null &&
                gk.tables[t].title!.trim().isNotEmpty) ...[
              Text(
                storyDigits(gk.tables[t].title!, lang),
                style: AppType.caption.copyWith(
                    height: 1.4, color: secondary, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.s8),
            ],
            if (gk.tables[t].rows.isNotEmpty)
              _FactRows(facts: gk.tables[t].rows, lang: lang),
          ],
        ],
        if (gk.distinctions.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s16),
          Text(
            state.t('lmDistinctions'),
            style: AppType.caption.copyWith(
                height: 1.4, color: secondary, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.s8),
          for (var i = 0; i < gk.distinctions.length; i++)
            Padding(
              padding: EdgeInsets.only(
                bottom: i < gk.distinctions.length - 1 ? 10 : 0,
              ),
              child: _DistinctionRow(
                distinction: gk.distinctions[i],
                lang: lang,
              ),
            ),
        ],
        if (gk.sources.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s16),
          _LmSources(sources: gk.sources, lang: lang, state: state),
        ],
      ],
    );
  }
}

/// One distinction: "title: text" when titled, plain bullet otherwise.
class _DistinctionRow extends StatelessWidget {
  final LmDistinction distinction;
  final String lang;

  const _DistinctionRow({required this.distinction, required this.lang});

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.inkFor(Theme.of(context).brightness);
    // v2 comparison shape {a, b, points}: "A / B" with the
    // differences as sub-bullets. No invented connective word.
    if (distinction.isComparison) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _LmDot(),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Text(
                  '${storyDigits(distinction.a!, lang)} / ${storyDigits(distinction.b!, lang)}',
                  style: AppType.storyBody.copyWith(
                    color: ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (distinction.points.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s6),
            for (var i = 0; i < distinction.points.length; i++)
              Padding(
                padding: EdgeInsets.only(
                  left: AppSpacing.s24,
                  bottom: i < distinction.points.length - 1 ? 6 : 0,
                ),
                child: _LmBullet(
                  text: storyDigits(distinction.points[i], lang),
                  lang: lang,
                ),
              ),
          ],
        ],
      );
    }
    if (distinction.title == null || distinction.title!.trim().isEmpty) {
      return _LmBullet(text: storyDigits(distinction.text, lang), lang: lang);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _LmDot(),
        const SizedBox(width: AppSpacing.s12),
        Expanded(
          child: Text.rich(
            TextSpan(
              style: AppType.storyBody.copyWith(color: ink),
              children: [
                TextSpan(
                  text: storyDigits(distinction.title!, lang),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: ': ${storyDigits(distinction.text, lang)}'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The exam-notes body: optional intro paragraph, bullets, then its
/// own authoritative sources.
class _ExamNotesBody extends StatelessWidget {
  final LmExamNotes notes;
  final String lang;
  final AppState state;

  const _ExamNotesBody({
    required this.notes,
    required this.lang,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.inkFor(Theme.of(context).brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (notes.intro != null && notes.intro!.trim().isNotEmpty) ...[
          Text(
            storyDigits(notes.intro!, lang),
            textAlign: TextAlign.justify,
            style: AppType.storyBody.copyWith(color: ink),
          ),
          const SizedBox(height: AppSpacing.s12),
        ],
        for (var i = 0; i < notes.bullets.length; i++)
          Padding(
            padding: EdgeInsets.only(
              bottom: i < notes.bullets.length - 1 ? 10 : 0,
            ),
            child: _LmBullet(
              text: storyDigits(notes.bullets[i], lang),
              lang: lang,
            ),
          ),
        if (notes.sources.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s16),
          _LmSources(sources: notes.sources, lang: lang, state: state),
        ],
      ],
    );
  }
}

/// The institutions section (v2, section 5): one entry per
/// institution — name (+ full name), one-line role, source where the
/// role is stated. Hairline-separated rows.
class _InstitutionsBody extends StatelessWidget {
  final List<LmInstitution> items;
  final String lang;

  const _InstitutionsBody({required this.items, required this.lang});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    final hairline = AppColors.storyHairlineFor(brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) ...[
            const SizedBox(height: AppSpacing.s12),
            Container(height: 1, color: hairline),
            const SizedBox(height: AppSpacing.s12),
          ],
          Text(
            storyDigits(
              [
                items[i].name,
                if (items[i].fullName != null &&
                    items[i].fullName!.trim().isNotEmpty)
                  '(${items[i].fullName!.trim()})',
              ].join(' '),
              lang,
            ),
            style: AppType.title.copyWith(color: ink),
          ),
          if (items[i].role != null && items[i].role!.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s2),
            Text(
              storyDigits(items[i].role!, lang),
              textAlign: TextAlign.justify,
              style: AppType.storyBody.copyWith(color: ink),
            ),
          ],
          if (items[i].source != null &&
              items[i].source!.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s2),
            Text(
              storyDigits(items[i].source!, lang),
              style: AppType.meta.copyWith(height: 1.5, color: secondary),
            ),
          ],
        ],
      ],
    );
  }
}

/// The extra-knowledge section (v2, section 6): term (+ full name),
/// one-line meaning, source. Hairline-separated rows.
class _ExtraKnowledgeBody extends StatelessWidget {
  final List<LmExtraTerm> items;
  final String lang;

  const _ExtraKnowledgeBody({required this.items, required this.lang});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    final hairline = AppColors.storyHairlineFor(brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) ...[
            const SizedBox(height: AppSpacing.s12),
            Container(height: 1, color: hairline),
            const SizedBox(height: AppSpacing.s12),
          ],
          Text(
            storyDigits(
              [
                items[i].term,
                if (items[i].fullName != null &&
                    items[i].fullName!.trim().isNotEmpty)
                  '(${items[i].fullName!.trim()})',
              ].join(' '),
              lang,
            ),
            style: AppType.title.copyWith(color: ink),
          ),
          if (items[i].meaning != null &&
              items[i].meaning!.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s2),
            Text(
              storyDigits(items[i].meaning!, lang),
              textAlign: TextAlign.justify,
              style: AppType.storyBody.copyWith(color: ink),
            ),
          ],
          if (items[i].source != null &&
              items[i].source!.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s2),
            Text(
              storyDigits(items[i].source!, lang),
              style: AppType.meta.copyWith(height: 1.5, color: secondary),
            ),
          ],
        ],
      ],
    );
  }
}

/// A GK section's own sources: the "সূত্র" label plus tappable source
/// names. Separate from the news sources — never merged with them.
class _LmSources extends StatelessWidget {
  final List<LmSource> sources;
  final String lang;
  final AppState state;

  const _LmSources({
    required this.sources,
    required this.lang,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    final hairline = AppColors.storyHairlineFor(brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          state.t('source'),
          style: AppType.caption.copyWith(
              height: 1.4, color: secondary, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.s4),
        for (final src in sources)
          Column(
            children: [
              InkWell(
                onTap: src.url != null ? () => openExternalUrl(src.url) : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          src.name,
                          style: AppType.bodySmall
                              .copyWith(
                                  height: 1.5, fontWeight: FontWeight.w700)
                              .copyWith(color: ink),
                        ),
                      ),
                      if (src.url != null)
                        Icon(Icons.open_in_new,
                            size: AppIconSizes.small, color: secondary),
                    ],
                  ),
                ),
              ),
              Container(height: 1, color: hairline),
            ],
          ),
      ],
    );
  }
}

/// One interactive MCQ practice card: tap an option to reveal the
/// correct answer + explanation. Correct goes green, a wrong pick goes
/// red; the other options dim. Green is the state colour for correct
/// answers (per the design system), never a brand colour.
/// One MCQ: the question, then one [NirjasAnswerOption] per option
/// (§7.9). Tapping an option reveals the verdict (sage + ঠিক / blush
/// + ভুল, never colour-only) and the module's own explanation.
class _LmMcqCard extends StatelessWidget {
  final LmMcq mcq;
  final int index;
  final String? selected;
  final ValueChanged<String> onSelect;
  final String lang;
  final AppState state;

  const _LmMcqCard({
    required this.mcq,
    required this.index,
    required this.selected,
    required this.onSelect,
    required this.lang,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    final success = AppColors.successFor(brightness);
    final answered = selected != null;
    return NirjasBlock(
      fill: NirjasFill.surface,
      // The feedback block grows in smoothly instead of popping.
      child: AnimatedSize(
        duration: AppMotion.fast,
        curve: AppMotion.curve,
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              storyDigits(mcq.question, lang),
              textAlign: TextAlign.justify,
              style: AppType.title.copyWith(color: ink),
            ),
            const SizedBox(height: AppSpacing.s8),
            for (final key in mcq.optionKeys) ...[
              NirjasAnswerOption(
                letter: key,
                text: storyDigits(mcq.options[key] ?? '', lang),
                state: !answered
                    ? NirjasAnswerState.unanswered
                    : key == mcq.correct
                        ? NirjasAnswerState.correct
                        : key == selected
                            ? NirjasAnswerState.wrong
                            : NirjasAnswerState.unanswered,
                correctLabel: lang == 'en' ? 'Correct' : 'ঠিক',
                wrongLabel: lang == 'en' ? 'Wrong' : 'ভুল',
                onTap: answered
                    ? null
                    : () {
                        HapticFeedback.selectionClick();
                        onSelect(key);
                      },
              ),
              const SizedBox(height: AppSpacing.s8),
            ],
            if (!answered)
              Text(
                state.t('lmTapOption'),
                style: AppType.caption.copyWith(color: secondary),
              )
            else ...[
              // Phase 4: one verdict only. The correct option
              // already shows ✓ ঠিক (§7.9), so the old
              // "'${state.t('correct')}' ✓" line repeated it. Only
              // a wrong answer gets a line — and it names the
              // correct answer, which the options do not. The
              // explanation follows in both cases.
              if (selected != mcq.correct) ...[
                const SizedBox(height: AppSpacing.s4),
                Text(
                  '${state.t('correctAnswer')}: ${mcq.correct}',
                  style: AppType.rowSummary.copyWith(
                    height: 1.5,
                    color: success,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              if (mcq.explanation != null &&
                  mcq.explanation!.trim().isNotEmpty) ...[
                const SizedBox(height: AppSpacing.s8),
                NirjasExplanationBlock(
                  explanation: storyDigits(mcq.explanation!, lang),
                  label: lang == 'en' ? 'Explanation' : 'ব্যাখ্যা',
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// One written-prep question: type label, question, model outline.
class _WrittenItem extends StatelessWidget {
  final LmWrittenItem item;
  final String lang;
  final AppState state;

  const _WrittenItem({
    required this.item,
    required this.lang,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    final accent = AppColors.storyAccentFor(brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.isAnalytical
              ? state.t('lmWrittenAnalytical')
              : state.t('lmWrittenShort'),
          style: AppType.storyLabel.copyWith(color: accent),
        ),
        const SizedBox(height: AppSpacing.s6),
        Text(
          storyDigits(item.question, lang),
          textAlign: TextAlign.justify,
          style: AppType.title.copyWith(color: ink),
        ),
        if (item.outline.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s8),
          Text(
            state.t('lmOutline'),
            style: AppType.caption.copyWith(
                height: 1.4, color: secondary, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.s6),
          for (var i = 0; i < item.outline.length; i++)
            Padding(
              padding: EdgeInsets.only(
                bottom: i < item.outline.length - 1 ? 10 : 0,
              ),
              child: _LmBullet(
                text: storyDigits(item.outline[i], lang),
                lang: lang,
              ),
            ),
        ],
      ],
    );
  }
}

/// One vocabulary row: English headword, Bengali meaning, example,
/// synonyms / antonyms.
class _VocabRow extends StatelessWidget {
  final LmVocab word;
  final String lang;
  final AppState state;

  const _VocabRow({
    required this.word,
    required this.lang,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          word.word,
          style: AppType.title
              .copyWith(height: 1.4, fontWeight: FontWeight.w700)
              .copyWith(color: ink),
        ),
        if (word.banglaMeaning != null &&
            word.banglaMeaning!.trim().isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s2),
          Text(
            storyDigits(word.banglaMeaning!, lang),
            textAlign: TextAlign.justify,
            style: AppType.body
                .copyWith(height: 1.6, fontWeight: FontWeight.w700)
                .copyWith(color: ink),
          ),
        ],
        if (word.example != null && word.example!.trim().isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s4),
          // English example sentence, verbatim from the article — rendered
          // raw in curly quotes exactly like word_card.dart, so the
          // Phase 4 tests recognise it as English learning content.
          // (storyDigits would convert its digits and break that match.)
          Text(
            '“${word.example!.trim()}”',
            textAlign: TextAlign.justify,
            style: AppType.rowSummary.copyWith(color: secondary),
          ),
        ],
        if (word.synonyms.isNotEmpty || word.antonyms.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s4),
          Text(
            [
              if (word.synonyms.isNotEmpty)
                '${state.t('synonyms')}: ${storyDigits(word.synonyms.join('; '), lang)}',
              if (word.antonyms.isNotEmpty)
                '${state.t('antonyms')}: ${storyDigits(word.antonyms.join('; '), lang)}',
            ].join('  ·  '),
            style: AppType.bodySmall.copyWith(color: secondary),
          ),
        ],
      ],
    );
  }
}

/// Revision body: flashcards as Q→A rows, then the next-revision
/// questions.
class _RevisionBody extends StatelessWidget {
  final LmRevision revision;
  final String lang;
  final AppState state;

  const _RevisionBody({
    required this.revision,
    required this.lang,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final accent = AppColors.storyAccentFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    final hairline = AppColors.storyHairlineFor(brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < revision.flashcards.length; i++) ...[
          if (i > 0) ...[
            const SizedBox(height: AppSpacing.s14),
            Container(height: 1, color: hairline),
            const SizedBox(height: AppSpacing.s14),
          ],
          Text(
            storyDigits(revision.flashcards[i].q, lang),
            textAlign: TextAlign.justify,
            style: AppType.body
                .copyWith(height: 1.6, fontWeight: FontWeight.w700)
                .copyWith(color: ink),
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(
            storyDigits(revision.flashcards[i].a, lang),
            textAlign: TextAlign.justify,
            style: AppType.body
                .copyWith(height: 1.6, fontWeight: FontWeight.w700)
                .copyWith(color: accent),
          ),
        ],
        if (revision.nextRevision.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s16),
          Text(
            state.t('nextRevision'),
            style: AppType.caption.copyWith(
                height: 1.4, color: secondary, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.s8),
          for (var i = 0; i < revision.nextRevision.length; i++)
            Padding(
              padding: EdgeInsets.only(
                bottom: i < revision.nextRevision.length - 1 ? 10 : 0,
              ),
              child: _LmBullet(
                text: storyDigits(revision.nextRevision[i], lang),
                lang: lang,
              ),
            ),
        ],
      ],
    );
  }
}
