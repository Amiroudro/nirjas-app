/// Explanation (screen 18): standalone — correct answer +
/// explanation from real `Mcq.explanation` / `LmMcq`. Where a story
/// has no learning module, the MCQ explanation only is shown and the
/// screen says so — nothing is invented. Editions 17–26 gained
/// learning modules in the 2026-11-26 renovation, so they now show
/// the module explanation too. Board figures are mockup text, not facts.
library;

import 'package:flutter/material.dart';

import '../models.dart';
import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/nirjas_header.dart';
import 'hub_widgets.dart';

class ExplanationScreen extends StatelessWidget {
  final Edition edition;
  final Mcq mcq;
  final AppState state;

  /// The reader's chosen option, when reached from the Challenge.
  final String? chosen;

  /// Optional learning-module MCQ (same question, module practice).
  final LmMcq? lmMcq;

  const ExplanationScreen({
    super.key,
    required this.edition,
    required this.mcq,
    required this.state,
    this.chosen,
    this.lmMcq,
  });

  @override
  Widget build(BuildContext context) {
    final lang = state.lang;
    final newsLang = state.newsLang;
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final explanation = mcq.explanationIn(newsLang) ?? lmMcq?.explanation;
    final hasModule = edition.stories.any((s) => s.learningModule != null);
    final correctText = mcq.optionIn(newsLang, mcq.correct);
    return Scaffold(
      appBar: NirjasAppBar(title: state.t('explanation')),
      body: SafeArea(
        top: false,
        bottom: true,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            Text(
              mcq.questionIn(newsLang),
              textAlign: TextAlign.justify,
              style: AppType.title.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness),
                  height: 1.6,
                  fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.screen),
            if (chosen != null)
              NirjasBlock(
                fill: NirjasFill.surface,
                child: Row(
                  children: [
                    Icon(
                      chosen == mcq.correct ? Icons.check_circle : Icons.cancel,
                      color: chosen == mcq.correct
                          ? AppColors.successFor(brightness)
                          : AppColors.errorFor(brightness),
                    ),
                    const SizedBox(width: AppSpacing.s8),
                    Expanded(
                      child: Text(
                        chosen == mcq.correct
                            ? state.t('correct')
                            : '${state.t('wrong')} · ${state.t('yourAnswer')}: ${mcq.optionIn(newsLang, chosen!)}',
                        style: AppType.bodySmall.copyWith(
                            color:
                                AppColors.inkFor(Theme.of(context).brightness),
                            fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.s12),
            NirjasBlock(
              fill: NirjasFill.surface,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.t('correctAnswer'),
                    style: AppType.label.copyWith(color: ink),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    '${mcq.correct}. $correctText',
                    textAlign: TextAlign.justify,
                    style: AppType.body.copyWith(
                        color: AppColors.inkFor(Theme.of(context).brightness),
                        height: 1.6,
                        fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
            NirjasBlock(
              fill: NirjasFill.surface,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.t('explanation'),
                    style: AppType.label.copyWith(color: ink),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  if (explanation != null && explanation.trim().isNotEmpty)
                    Text(explanation,
                        textAlign: TextAlign.justify,
                        style: AppType.rowSummary.copyWith(
                            color:
                                AppColors.inkFor(Theme.of(context).brightness),
                            height: 1.7))
                  else
                    Text(
                      lang == 'bn'
                          ? 'এই প্রশ্নের কোনো ব্যাখ্যা সংস্করণে দেওয়া নেই।'
                          : 'No explanation is given for this question in this edition.',
                      textAlign: TextAlign.justify,
                      style: AppType.bodySmall.copyWith(
                          color:
                              AppColors.inkFor(Theme.of(context).brightness)),
                    ),
                ],
              ),
            ),
            if (!hasModule) ...[
              const SizedBox(height: AppSpacing.s12),
              SampleNote(
                lang == 'bn'
                    ? 'এই সংস্করণের খবরের শেখার মডিউল নেই, তাই শুধু প্রশ্নের নিজের ব্যাখ্যাই দেখানো হয়েছে। মডিউলের অতিরিক্ত ব্যাখ্যা যোগ করা হয়নি।'
                    : 'This edition\'s stories have no learning module, so only the question\'s own explanation is shown. No extra module explanation was added.',
              ),
            ],
          ],
        ),
      ),
    );
  }
}
