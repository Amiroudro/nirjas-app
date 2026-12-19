/// Exam Echo chip + panel (reference cards, 2026-11-27).
///
/// Shows how often a topic appeared in past BCS/bank papers.
///
/// HONEST-STATE RULE: the past-paper bank currently holds ZERO
/// questions, so every topic shows "not enough past papers yet" and
/// NO count is ever shown. A count appears only when
/// [ExamEchoResult.hasEnoughData] is true (at least 10 verified
/// questions in the bank and at least 3 on the topic). The counting
/// lives in lib/data/exam_echo.dart and is pure, so it lights up
/// honestly the day real verified questions are added to the bank.
///
/// The coordinator wires this in; the chip takes the computed
/// [ExamEchoResult] and the language in its constructor. UI copy
/// lives in the small const map below (en/bn) — nothing is added to
/// the central strings table.
library;

import 'package:flutter/material.dart';

import '../data/exam_echo.dart';
import 'app_theme.dart';

const Map<String, Map<String, String>> _echoCopy = {
  'en': {
    'echo': 'Exam Echo',
    'notEnough': 'Not enough past papers yet',
    'notEnoughDetail': 'Past-paper counts appear here once verified '
        'questions from real papers are added to the bank.',
    'appearedIn': 'Appeared in',
    'papers': 'papers',
    'questionsChecked': 'questions checked',
  },
  'bn': {
    'echo': 'পরীক্ষার প্রতিধ্বনি',
    'notEnough': 'এখনো যথেষ্ট পুরনো প্রশ্নপত্র নেই',
    'notEnoughDetail': 'আসল প্রশ্নপত্র থেকে যাচাই করা প্রশ্ন ব্যাংকে যোগ '
        'হলে এখানে সংখ্যা দেখা যাবে।',
    'appearedIn': 'এসেছে',
    'papers': 'প্রশ্নপত্রে',
    'questionsChecked': 'প্রশ্ন যাচাই করা হয়েছে',
  },
};

String _ec(String lang, String key) =>
    _echoCopy[lang]?[key] ?? _echoCopy['en']![key]!;

/// One topic's Echo line. Shows the count only when the bank is big
/// enough; otherwise the honest "not enough yet" line.
class ExamEchoChip extends StatelessWidget {
  final ExamEchoResult result;
  final String lang;

  const ExamEchoChip({
    super.key,
    required this.result,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accentFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    final label =
        lang == 'bn' ? result.topic.labelBn : result.topic.labelEn;
    return Container(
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
          Row(
            children: [
              Icon(Icons.history, size: 16, color: accent),
              const SizedBox(width: AppSpacing.s6),
              Expanded(
                child: Text(
                  label,
                  style: AppType.bodySmall.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s4),
          if (result.hasEnoughData)
            Text(
              lang == 'bn'
                  ? result.countLineBn()
                  : result.countLineEn(),
              style: AppType.bodySmall,
            )
          else
            Text(
              _ec(lang, 'notEnough'),
              style: AppType.bodySmall.copyWith(color: secondary),
            ),
        ],
      ),
    );
  }
}

/// The full Echo panel: one chip per topic plus the bank state line.
/// Against the current (empty) bank every chip shows "not enough
/// past papers yet" and the footer says 0 questions checked.
class ExamEchoPanel extends StatelessWidget {
  final List<ExamEchoResult> results;
  final PastPaperBankSummary summary;
  final String lang;

  const ExamEchoPanel({
    super.key,
    required this.results,
    required this.summary,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    final secondary =
        AppColors.secondaryFor(Theme.of(context).brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _ec(lang, 'echo'),
          style: AppType.title.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: AppSpacing.s4),
        Text(
          _ec(lang, 'notEnoughDetail'),
          style: AppType.caption.copyWith(height: 1.6, color: secondary),
          textAlign: TextAlign.justify,
        ),
        const SizedBox(height: AppSpacing.s12),
        for (final r in results)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.s10),
            child: ExamEchoChip(result: r, lang: lang),
          ),
        Text(
          '${summary.verifiedQuestions} ${_ec(lang, 'questionsChecked')}',
          style: AppType.meta.copyWith(color: secondary),
        ),
      ],
    );
  }
}
