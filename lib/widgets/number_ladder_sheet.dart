/// Number Ladder sheet + stat chip (reference cards, 2026-11-27).
///
/// Shows one ladder: each rung with its current value against its
/// threshold (pass / not yet), its history, its peers, and its
/// source — then the "higher or lower?" game. A wrong guess files a
/// [Mistake] in the Mistake Bank through the existing
/// [AppState.addMistakes] API (read-only use; no AppState change).
///
/// The coordinator wires this into the story page; the sheet takes
/// [AppState] and the [NumberLadder] in its constructor so wiring is
/// one insertion. UI copy lives in the small const map below (en/bn,
/// keyed off [AppState.lang]) — nothing is added to the central
/// strings table.
library;

import 'package:flutter/material.dart';

import '../data/number_ladders.dart';
import '../state/app_state.dart';
import 'app_theme.dart';

const Map<String, Map<String, String>> _ladderCopy = {
  'en': {
    'ladder': 'Number Ladder',
    'current': 'Bangladesh now',
    'threshold': 'Threshold to pass',
    'passes': 'Passes',
    'notYet': 'Not yet',
    'history': 'History',
    'peers': 'Peers',
    'source': 'Source',
    'asOf': 'as of',
    'game': 'Higher or lower?',
    'higher': 'Higher',
    'lower': 'Lower',
    'correct': 'Correct!',
    'wrong': 'Not quite. Filed in your Mistake Bank.',
    'realValue': 'Real value',
    'next': 'Next',
    'done': 'Ladder complete. Nice work.',
    'tapHint': 'Tap to see the ladder',
  },
  'bn': {
    'ladder': 'সংখ্যার সিঁড়ি',
    'current': 'বাংলাদেশ এখন',
    'threshold': 'উত্তীর্ণের সীমা',
    'passes': 'উত্তীর্ণ',
    'notYet': 'এখনো হয়নি',
    'history': 'ইতিহাস',
    'peers': 'তুলনীয় দেশ',
    'source': 'সূত্র',
    'asOf': 'তারিখ',
    'game': 'বেশি, না কম?',
    'higher': 'বেশি',
    'lower': 'কম',
    'correct': 'সঠিক!',
    'wrong': 'হয়নি। আপনার ভুলের খাতায় যোগ হয়েছে।',
    'realValue': 'আসল মান',
    'next': 'পরেরটি',
    'done': 'সিঁড়ি শেষ। দারুণ!',
    'tapHint': 'সিঁড়ি দেখতে চাপ দিন',
  },
};

String _lc(String lang, String key) =>
    _ladderCopy[lang]?[key] ?? _ladderCopy['en']![key]!;

/// A small chip shown on a story stat. Tapping it opens the ladder
/// sheet. Only rendered when a ladder exists for the stat — never a
/// dead link to a ladder that does not exist.
class NumberLadderChip extends StatelessWidget {
  final AppState state;
  final NumberLadder ladder;

  const NumberLadderChip({
    super.key,
    required this.state,
    required this.ladder,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentFor(Theme.of(context).brightness);
    return InkWell(
      onTap: () {
        showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => NumberLadderSheet(state: state, ladder: ladder),
        );
      },
      borderRadius: BorderRadius.zero,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s10, vertical: AppSpacing.s6),
        decoration: BoxDecoration(
          color: AppColors.surfaceFor(Theme.of(context).brightness),
          border: Border.all(
            color: AppColors.inkFor(Theme.of(context).brightness),
            width: AppShapes.hairlineWidth,
          ),
          borderRadius: BorderRadius.zero,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.leaderboard, size: 16, color: accent),
            const SizedBox(width: AppSpacing.s6),
            Text(
              _lc(state.lang, 'ladder'),
              style: AppType.chip.copyWith(fontWeight: FontWeight.w800, color: accent),
            ),
          ],
        ),
      ),
    );
  }
}

/// The ladder sheet: rungs first, game second.
class NumberLadderSheet extends StatefulWidget {
  final AppState state;
  final NumberLadder ladder;

  const NumberLadderSheet({
    super.key,
    required this.state,
    required this.ladder,
  });

  @override
  State<NumberLadderSheet> createState() => _NumberLadderSheetState();
}

class _NumberLadderSheetState extends State<NumberLadderSheet> {
  late final List<HigherLowerRound> _rounds =
      buildHigherLowerRounds(widget.ladder);
  int _roundIndex = 0;
  bool? _lastCorrect;
  bool _recording = false;

  String get _lang => widget.state.lang;

  LadderRung _rungFor(String rungId) =>
      widget.ladder.rungs.firstWhere((r) => r.id == rungId);

  Future<void> _answer(bool guessedHigher) async {
    if (_lastCorrect != null || _recording) return;
    final round = _rounds[_roundIndex];
    final correct = round.check(guessedHigher);
    if (!correct) {
      setState(() => _recording = true);
      final rung = _rungFor(round.rungId);
      await widget.state.addMistakes([
        ladderMistakeForRound(
          ladder: widget.ladder,
          rung: rung,
          round: round,
          guessedHigher: guessedHigher,
          roundIndex: _roundIndex,
        ),
      ]);
      if (!mounted) return;
      setState(() {
        _recording = false;
        _lastCorrect = false;
      });
    } else {
      setState(() => _lastCorrect = true);
    }
  }

  void _next() {
    setState(() {
      _lastCorrect = null;
      if (_roundIndex < _rounds.length - 1) {
        _roundIndex++;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final secondary = AppColors.secondaryFor(brightness);
    final lang = _lang;
    final ladder = widget.ladder;
    final done = _roundIndex >= _rounds.length - 1 && _lastCorrect != null;
    final round = _rounds[_roundIndex];
    final rung = _rungFor(round.rungId);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, controller) => SafeArea(
        top: false,
        bottom: true,
        child: SingleChildScrollView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(AppSpacing.s16, AppSpacing.s12, AppSpacing.s16, AppSpacing.s32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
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
              const SizedBox(height: AppSpacing.s12),
              Text(
                lang == 'bn' ? ladder.titleBn : ladder.titleEn,
                style: AppType.rowHeadline,
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(
                lang == 'bn' ? ladder.statLabelBn : ladder.statLabelEn,
                style: AppType.bodySmall.copyWith(height: 1.5, color: secondary),
              ),
              const SizedBox(height: AppSpacing.s12),
              for (final r in ladder.rungs) _RungCard(rung: r, lang: lang),
              if (ladder.noteEn.isNotEmpty || ladder.noteBn.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.s8),
                Text(
                  lang == 'bn' ? ladder.noteBn : ladder.noteEn,
                  style: AppType.caption.copyWith(height: 1.6, color: secondary),
                  textAlign: TextAlign.justify,
                ),
              ],
              const SizedBox(height: AppSpacing.s20),
              Text(
                _lc(lang, 'game'),
                style: AppType.title.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                lang == 'bn' ? round.questionBn : round.questionEn,
                style: AppType.rowSummary,
                textAlign: TextAlign.justify,
              ),
              const SizedBox(height: AppSpacing.s12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed:
                          _lastCorrect == null ? () => _answer(true) : null,
                      child: Text(_lc(lang, 'higher')),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed:
                          _lastCorrect == null ? () => _answer(false) : null,
                      child: Text(_lc(lang, 'lower')),
                    ),
                  ),
                ],
              ),
              if (_lastCorrect != null) ...[
                const SizedBox(height: AppSpacing.s12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.s12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceFor(brightness),
                    border: Border.all(
                      color: AppColors.inkFor(brightness),
                      width: AppShapes.hairlineWidth,
                    ),
                    borderRadius: BorderRadius.zero,
                    boxShadow: AppShadows.forBrightness(brightness),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _lastCorrect!
                            ? _lc(lang, 'correct')
                            : _lc(lang, 'wrong'),
                        style: AppType.rowSummary.copyWith(
                          fontWeight: FontWeight.w800,
                          color: _lastCorrect!
                              ? AppColors.successFor(brightness)
                              : AppColors.errorFor(brightness),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s4),
                      Text(
                        '${_lc(lang, 'realValue')}: ${round.realDisplay} '
                        ', ${lang == 'bn' ? rung.labelBn : rung.labelEn} '
                        '(${_lc(lang, 'source')}: ${rung.source.name}, '
                        '${_lc(lang, 'asOf')} ${rung.source.asOf})',
                        style: AppType.caption.copyWith(height: 1.6),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.s12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: done ? null : _next,
                    child: Text(done ? _lc(lang, 'done') : _lc(lang, 'next')),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RungCard extends StatelessWidget {
  final LadderRung rung;
  final String lang;

  const _RungCard({required this.rung, required this.lang});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final secondary = AppColors.secondaryFor(brightness);
    final label = lang == 'bn' ? rung.labelBn : rung.labelEn;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.s10),
      padding: const EdgeInsets.all(AppSpacing.s12),
      decoration: BoxDecoration(
        color: AppColors.surfaceFor(brightness),
        border: Border.all(
          color: AppColors.inkFor(brightness),
          width: AppShapes.hairlineWidth,
        ),
        borderRadius: BorderRadius.zero,
        boxShadow: AppShadows.forBrightness(brightness),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: AppType.rowSummary.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.s8, vertical: AppSpacing.s4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceFor(brightness),
                  border: Border.all(
                    color: AppColors.inkFor(brightness),
                    width: AppShapes.hairlineWidth,
                  ),
                  borderRadius: BorderRadius.zero,
                ),
                child: Text(
                  rung.passes
                      ? _lc(lang, 'passes')
                      : _lc(lang, 'notYet'),
                  style: AppType.label.copyWith(
                    fontWeight: FontWeight.w800,
                    color: rung.passes
                        ? AppColors.successFor(brightness)
                        : AppColors.errorFor(brightness),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s6),
          Text(
            '${_lc(lang, 'current')}: ${rung.currentDisplay}  ·  '
            '${_lc(lang, 'threshold')}: ${rung.thresholdDisplay}',
            style: AppType.bodySmall,
          ),
          if (rung.history.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s6),
            Text(
              '${_lc(lang, 'history')}: '
              '${rung.history.map((h) => '${h.label} ${h.display}').join(' → ')}',
              style: AppType.caption.copyWith(height: 1.6, color: secondary),
            ),
          ],
          if (rung.peers.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s4),
            Text(
              '${_lc(lang, 'peers')}: '
              '${rung.peers.map((p) => '${p.label} ${p.display}').join(', ')}',
              style: AppType.caption.copyWith(height: 1.6, color: secondary),
            ),
          ],
          const SizedBox(height: AppSpacing.s4),
          Text(
            '${_lc(lang, 'source')}: ${rung.source.name} · '
            '${_lc(lang, 'asOf')} ${rung.source.asOf}',
            style: AppType.meta.copyWith(height: 1.6, color: secondary),
          ),
        ],
      ),
    );
  }
}
