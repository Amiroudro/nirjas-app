/// Evidence drawer (Addendum §4 Fact Ledger, Worker 4, 2026-11-26).
///
/// `EvidenceDrawer.show(context, story: ...)` opens a bottom sheet
/// that makes trust inspectable instead of claimed: publisher,
/// original headline, publication/update time, direct URL (tappable),
/// supporting passage, corroboration, uncertainty, reviewer + AI
/// disclosure + correction history, and a "Report an error" button.
///
/// Nothing here is invented: the supporting passage comes from the
/// story's own summary / first verified fact; corroboration is the
/// story's own source list; ledger rows come from
/// assets/fact-ledger.json and are shown only when the entry's topic
/// matches the story (the constitution 17-amendments record appears
/// for constitution stories). Where a field is missing the sheet
/// says so in Bengali instead of fabricating it.
///
/// The error report is stored ONLY on this device (SharedPreferences
/// key 'error_reports': story id + text + date). There is no backend
/// and nothing is sent anywhere — the sheet states that plainly.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/sections.dart';
import '../data/story_layout.dart' show firstSentence;
import '../data/strings.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/living_facts_badge.dart';

class EvidenceDrawer {
  static Future<void> show(
    BuildContext context, {
    required Story story,
    AppState? state,
  }) async {
    final lang = state?.lang ?? 'en';
    final ledger = await _loadLedger();
    final matching =
        ledger.where((e) => _ledgerMatches(e, story)).toList();
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) => _EvidenceSheet(
          story: story,
          lang: lang,
          ledgerEntries: matching,
          scrollController: scrollController,
        ),
      ),
    );
  }

  /// Loads the fact ledger defensively: a missing or malformed file
  /// yields an empty list (the sheet then says no ledger record
  /// matches), never a crash.
  static Future<List<FactLedgerEntry>> _loadLedger() async {
    try {
      final raw = await rootBundle.loadString('assets/fact-ledger.json');
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic>) return const [];
      final entries = data['entries'];
      if (entries is! List) return const [];
      final out = <FactLedgerEntry>[];
      for (final item in entries) {
        if (item is Map<String, dynamic>) {
          out.add(FactLedgerEntry.fromJson(item));
        } else if (item is Map) {
          out.add(FactLedgerEntry.fromJson(
              Map<String, dynamic>.from(item)));
        }
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  /// A ledger entry matches a story when its topic fits:
  /// * a two-part topic like `bangladesh-affairs/constitution`
  ///   needs its second part in the story's own text (headline /
  ///   summary / category / syllabus topic / keywords) — so the
  ///   constitution record appears for constitution stories only,
  ///   not for every Bangladesh story;
  /// * a one-part topic matches the story's reading section.
  static bool _ledgerMatches(FactLedgerEntry entry, Story story) {
    final parts =
        entry.topic.toLowerCase().split('/').where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return false;
    final hay =
        '${story.headline} ${story.summary} ${story.category} ${story.syllabusTopic ?? ''} ${story.keywords.join(' ')}'
            .toLowerCase();
    if (parts.length >= 2) {
      final detail = parts.sublist(1).join(' ');
      if (detail == 'constitution') {
        return hay.contains('constitution') || hay.contains('সংবিধান');
      }
      // Hyphenated details (e.g. 'garment-minimum-wage') match when
      // every word appears in the story text — the literal hyphenated
      // string never occurs in prose.
      final words = detail
          .split(RegExp(r'[^a-z0-9]+'))
          .where((w) => w.isNotEmpty)
          .toList();
      if (words.isEmpty) return false;
      return words.every((w) => hay.contains(w));
    }
    final section = sectionFor(story.category).toLowerCase();
    return switch (parts.first) {
      'bangladesh-affairs' =>
        section == 'bangladesh' ||
            section == 'politics' ||
            section == 'economy & banking' ||
            section == 'jobs & education',
      'international-affairs' => section == 'world',
      _ => hay.contains(parts.first),
    };
  }
}

class _EvidenceSheet extends StatefulWidget {
  final Story story;
  final String lang;
  final List<FactLedgerEntry> ledgerEntries;
  final ScrollController scrollController;

  const _EvidenceSheet({
    required this.story,
    required this.lang,
    required this.ledgerEntries,
    required this.scrollController,
  });

  @override
  State<_EvidenceSheet> createState() => _EvidenceSheetState();
}

class _EvidenceSheetState extends State<_EvidenceSheet> {
  final _reportController = TextEditingController();
  bool _reportSaved = false;
  bool _reportSaving = false;

  @override
  void dispose() {
    _reportController.dispose();
    super.dispose();
  }

  Story get _story => widget.story;
  String get _lang => widget.lang;

  /// UI copy in the sheet's language (English default). The ledger's
  /// own claim/note text is data, not UI copy, and is shown as stored.
  String _t(String key) => stringsFor(_lang)[key] ?? key;

  /// The supporting passage: the first verified fact when the
  /// learning module carries one, else the first sentence of the
  /// story's own summary. Never invented.
  String get _supportingPassage {
    final module = _story.learningModule;
    if (module != null && module.verifiedFacts.isNotEmpty) {
      final first = module.verifiedFacts.first;
      final labelled = first.label != null && first.label!.isNotEmpty
          ? '${first.label}: ${first.value}'
          : first.value;
      if (labelled.trim().isNotEmpty) return labelled;
    }
    return firstSentence(_story.summaryIn(_lang));
  }

  /// Uncertainty, stated plainly: the unverified markers the
  /// learning module carries, plus missing fields. An empty list
  /// means "nothing flagged" is shown, not silence.
  List<String> get _uncertainty {
    final out = <String>[];
    final module = _story.learningModule;
    void addMarker(String? marker) {
      final m = marker?.trim();
      if (m != null && m.isNotEmpty) out.add(m);
    }

    if (module != null) {
      addMarker(module.topicGkMarker);
      addMarker(module.examNotesMarker);
      addMarker(module.institutionsMarker);
      addMarker(module.extraKnowledgeMarker);
    }
    if (_story.sources.isEmpty) {
      out.add(_t('evNoLink'));
    }
    if (_story.timeline.isEmpty) {
      out.add(_t('evNoTimeline'));
    }
    if (module == null) {
      out.add(_t('evNoModule'));
    }
    return out;
  }

  String? _sourceDate() {
    final raw = _story.sources.isNotEmpty ? _story.sources.first.date : null;
    final m = raw == null
        ? null
        : RegExp(r'\d{4}-\d{2}-\d{2}').firstMatch(raw);
    if (m == null) return null;
    return storyDigits(formatEditionDate(m.group(0)!, _lang), _lang);
  }

  Future<void> _saveReport() async {
    final text = _reportController.text.trim();
    if (text.isEmpty || _reportSaving) return;
    setState(() => _reportSaving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = prefs.getStringList('error_reports') ?? const [];
      final record = jsonEncode({
        'story_id': _story.id,
        'headline': _story.headline,
        'text': text,
        'date': DateTime.now().toIso8601String(),
      });
      await prefs.setStringList(
          'error_reports', [...existing, record]);
      if (mounted) {
        setState(() {
          _reportSaved = true;
          _reportSaving = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _reportSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final secondary = AppColors.secondaryFor(brightness);
    final first = _story.sources.isNotEmpty ? _story.sources.first : null;
    final others = _story.sources.length > 1
        ? _story.sources.sublist(1)
        : const <SourceRef>[];
    final date = _sourceDate();
    final lastVerified = _story.lastVerified;
    return SafeArea(
      child: ListView(
        controller: widget.scrollController,
        padding: const EdgeInsets.fromLTRB(AppSpacing.s20, AppSpacing.s12, AppSpacing.s20, AppSpacing.s24),
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.hairlineFor(brightness),
                borderRadius: BorderRadius.zero,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          Text(
            _t('evTitle'),
            style: AppType.rowHeadline,
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(
            _t('evSubtitle'),
            style: AppType.caption.copyWith(height: 1.6, color: secondary),
          ),
          const SizedBox(height: AppSpacing.s20),
          _EvidenceSection(
            title: _t('evPublisher'),
            child: Text(
              first?.publication ?? _t('evUnknown'),
              style: AppType.rowSummary,
            ),
          ),
          _EvidenceSection(
            title: _t('evOriginalHeadline'),
            child: Text(
              first != null && first.headline.isNotEmpty
                  ? first.headline
                  : _story.headlineIn(_lang),
              style: AppType.rowSummary,
            ),
          ),
          _EvidenceSection(
            title: _t('evPublished'),
            child: Text(
              date ??
                  (lastVerified != null && lastVerified.isNotEmpty
                      // Formatted, never the raw ISO date.
                      ? storyDigits(
                          formatEditionDate(lastVerified, _lang), _lang)
                      : _t('evUnknown')),
              style: AppType.rowSummary,
            ),
          ),
          if (first?.url != null)
            _EvidenceSection(
              title: _t('evOriginalArticle'),
              child: InkWell(
                onTap: () => openExternalUrl(first?.url),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        first?.url ?? '',
                        style: AppType.bodySmall.copyWith(color: AppColors.accentFor(brightness)),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s8),
                    Icon(Icons.open_in_new, size: 18, color: secondary),
                  ],
                ),
              ),
            ),
          _EvidenceSection(
            title: _t('evSupporting'),
            child: Text(
              storyDigits(_supportingPassage, _lang),
              style: AppType.rowSummary.copyWith(height: 1.7),
              textAlign: TextAlign.justify,
            ),
          ),
          _EvidenceSection(
            title: _t('evOtherSources'),
            child: others.isEmpty
                ? Text(
                    _t('evSingleSource'),
                    style: AppType.rowSummary.copyWith(height: 1.7),
                    textAlign: TextAlign.justify,
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final src in others)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                          child: InkWell(
                            onTap: src.url != null
                                ? () => openExternalUrl(src.url)
                                : null,
                            child: Text(
                              src.publication +
                                  (src.headline.isNotEmpty
                                      ? ': ${src.headline}'
                                      : ''),
                              style: AppType.rowSummary,
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
          _EvidenceSection(
            title: _t('evUnverified'),
            child: _uncertainty.isEmpty
                ? Text(
                    _t('evNoWarnings'),
                    style: AppType.rowSummary.copyWith(height: 1.7),
                    textAlign: TextAlign.justify,
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final u in _uncertainty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.s6),
                          child: Text(
                            '• $u',
                            style:
                                AppType.rowSummary,
                          ),
                        ),
                    ],
                  ),
          ),
          _EvidenceSection(
            title: _t('evHistory'),
            child: widget.ledgerEntries.isEmpty
                // NOT const: the children call _t(), which is not a
                // constant expression (a `const` here fails to compile).
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _t('evNoLedger'),
                        style: AppType.rowSummary.copyWith(height: 1.7),
                        textAlign: TextAlign.justify,
                      ),
                      const SizedBox(height: AppSpacing.s8),
                      Text(
                        _t('evAiNote'),
                        style: AppType.rowSummary.copyWith(height: 1.7),
                        textAlign: TextAlign.justify,
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final e in widget.ledgerEntries) ...[
                        Text(
                          // English mode shows the English claim when
                          // the ledger carries one (it does for the
                          // constitution amendments entry).
                          storyDigits(
                            _lang == 'en' && e.claimEn != null
                                ? e.claimEn!
                                : e.claimBn,
                            _lang,
                          ),
                          style: AppType.rowSummary.copyWith(
                            fontWeight: FontWeight.w700,
                            height: 1.7,
                          ),
                          textAlign: TextAlign.justify,
                        ),
                        const SizedBox(height: AppSpacing.s4),
                        // Living Facts (features 7–9): a superseded
                        // entry shows the Updated badge — old → new
                        // with the new source and date — never a bare
                        // "updated". Current and non-volatile entries
                        // show nothing here.
                        if (findLivingFactsReplacement(
                                widget.ledgerEntries, e) !=
                            null) ...[
                          LivingFactsBadge(
                            oldEntry: e,
                            newEntry: findLivingFactsReplacement(
                                widget.ledgerEntries, e)!,
                            lang: _lang,
                          ),
                          const SizedBox(height: AppSpacing.s8),
                        ],
                        Text(
                          // As-of date: formatted, never raw ISO.
                          '${_t('evVerified')}: ${storyDigits(formatEditionDate(e.asOf, _lang), _lang)} · ${_t('evConfidence')}: ${e.confidence}'
                          '${e.reviewer != null ? ' · ${_t('evReviewer')}: ${e.reviewer}' : ''}',
                          style: AppType.caption.copyWith(height: 1.6, color: secondary),
                        ),
                        if (e.note != null && e.note!.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.s4),
                          Text(e.note!,
                              style: AppType.bodySmall,
                              textAlign: TextAlign.justify),
                        ],
                        if (e.correctionHistory != null &&
                            e.correctionHistory!.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.s4),
                          Text(
                            '${_t('evCorrectionHistory')}: ${e.correctionHistory}',
                            style: AppType.bodySmall,
                            textAlign: TextAlign.justify,
                          ),
                        ],
                        if (e.sourceUrl.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.s4),
                          InkWell(
                            onTap: () => openExternalUrl(e.sourceUrl),
                            child: Text(
                              e.sourceUrl,
                              style: AppType.caption.copyWith(
                                height: 1.6,
                                color: AppColors.accentFor(brightness),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.s12),
                      ],
                      Text(
                        _t('evAiNote'),
                        style: AppType.rowSummary.copyWith(height: 1.7),
                        textAlign: TextAlign.justify,
                      ),
                    ],
                  ),
          ),
          _EvidenceSection(
            title: _t('evReportTitle'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _reportController,
                  maxLines: 3,
                  enabled: !_reportSaved,
                  decoration: InputDecoration(
                    hintText: _t('evReportHint'),
                    // No explicit border: the theme's input borders
                    // apply (sharp corners, 2 px ink, 3 px accent
                    // focus ring). An explicit OutlineInputBorder
                    // here would override them with the stock 4 px
                    // radius and grey stroke.
                  ),
                ),
                const SizedBox(height: AppSpacing.s10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _reportSaved ? null : _saveReport,
                    child: Text(_reportSaving
                        ? _t('evReportSaving')
                        : _reportSaved
                            ? _t('evReportSaved')
                            : _t('evReportSave')),
                  ),
                ),
                const SizedBox(height: AppSpacing.s8),
                Text(
                  _reportSaved
                      ? _t('evReportSavedNote')
                      : _t('evReportNote'),
                  style: AppType.caption.copyWith(height: 1.6, color: secondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EvidenceSection extends StatelessWidget {
  final String title;
  final Widget child;

  const _EvidenceSection({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppType.chip.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.accentFor(brightness),
            ),
          ),
          const SizedBox(height: AppSpacing.s6),
          child,
        ],
      ),
    );
  }
}
