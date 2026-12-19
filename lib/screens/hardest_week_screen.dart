/// Hardest for YOU this week (features 7–9, 2026-11-27).
///
/// HONEST VERSION ONLY. There is no server, no accounts and no other
/// users' data in this app (offline-first, no-login, free-only), so
/// this screen shows ONLY the reader's own missed questions from
/// their own phone ([AppState.hardestThisWeek]) — never a percentage
/// of other users, never a feed, never a server call. If a server
/// ever exists, a shared board becomes possible then; until then it
/// stays out. An empty history shows an honest empty state, never
/// invented percentages.
///
/// The entries feed the Mistake Bank: every row here is already a
/// Mistake Bank entry, due for revision until cleared by 3 correct
/// retries in a row.
///
/// UI copy lives in the small const map below (en/bn, keyed off
/// state.lang) — nothing is added to the central strings table.
library;

import 'package:flutter/material.dart';

import '../data/strings.dart';
import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/nirjas_header.dart';

const Map<String, Map<String, String>> _hardestCopy = {
  'en': {
    'title': 'Hardest for you this week',
    'subtitle':
        'Your own most-missed questions from the last 7 days, from answers on this phone only. No other users’ results exist here.',
    'empty':
        'Nothing missed this week yet. Answer a quiz and any question you miss will show up here.',
    'emptyAction': 'Back to practice',
    'missedTimes': 'missed',
    'time': 'times',
    'once': 'once',
    'correctAnswer': 'Correct answer',
    'lastMissed': 'Last missed',
    'inMistakeBank':
        'In your Mistake Bank. Revise until 3 correct retries clear it.',
  },
  'bn': {
    'title': 'এই সপ্তাহে আপনার সবচেয়ে কঠিন',
    'subtitle':
        'গত ৭ দিনে আপনার নিজের সবচেয়ে বেশি ভুল করা প্রশ্ন, শুধু এই ফোনের উত্তর থেকে। এখানে অন্য কোনো ব্যবহারকারীর ফলাফল নেই।',
    'empty':
        'এই সপ্তাহে এখনও কিছু ভুল হয়নি। কুইজ দিন, ভুল করা প্রশ্ন এখানে দেখাবে।',
    'emptyAction': 'অনুশীলনে ফিরুন',
    'missedTimes': 'ভুল',
    'time': 'বার',
    'once': '১ বার',
    'correctAnswer': 'সঠিক উত্তর',
    'lastMissed': 'শেষ ভুল',
    'inMistakeBank': 'আপনার ভুলের খাতায় আছে। ৩ বার সঠিক উত্তর দিলে মুছে যাবে।',
  },
};

String _hw(String lang, String key) =>
    _hardestCopy[lang]?[key] ?? _hardestCopy['en']![key]!;

/// "Hardest for YOU this week": the reader's own most-missed
/// questions of the last 7 days. Takes [state] only — the screen
/// reads [AppState.hardestThisWeek], which is computed from the
/// Mistake Bank on this device and nothing else.
class HardestWeekScreen extends StatelessWidget {
  final AppState state;

  const HardestWeekScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final lang = state.lang;
    final brightness = Theme.of(context).brightness;
    final items = state.hardestThisWeek();
    final muted = AppColors.secondaryFor(brightness);
    return Scaffold(
      backgroundColor: AppColors.groundFor(brightness),
      appBar: NirjasAppBar(title: _hw(lang, 'title')),
      body: SafeArea(
        top: false,
        bottom: true,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            Text(
              _hw(lang, 'subtitle'),
              textAlign: TextAlign.justify,
              style: AppType.body.copyWith(color: muted),
            ),
            const SizedBox(height: AppSpacing.s16),
            if (items.isEmpty)
              NirjasEmptyState(
                sentence: _hw(lang, 'empty'),
                actionLabel: _hw(lang, 'emptyAction'),
                onAction: () => Navigator.of(context).maybePop(),
              )
            else
              for (final item in items) ...[
                _HardestMissCard(item: item, lang: lang),
                const SizedBox(height: AppSpacing.s12),
              ],
            const SizedBox(height: AppSpacing.s16),
            Text(
              _hw(lang, 'inMistakeBank'),
              textAlign: TextAlign.justify,
              style: AppType.caption.copyWith(color: muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _HardestMissCard extends StatelessWidget {
  final HardestMiss item;
  final String lang;

  const _HardestMissCard({required this.item, required this.lang});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final error = AppColors.errorFor(brightness);
    final success = AppColors.successFor(brightness);
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    final times = item.missCount == 1
        ? _hw(lang, 'once')
        : '${storyDigits('${item.missCount}', lang)} ${_hw(lang, 'time')} ${_hw(lang, 'missedTimes')}';
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.trending_down, color: error),
              const SizedBox(width: AppSpacing.s8),
              Expanded(
                child: Text(
                  times,
                  style: AppType.bodyStrong.copyWith(color: error),
                ),
              ),
              if (item.lastMissed != null)
                Flexible(
                  child: Text(
                    '${_hw(lang, 'lastMissed')}: ${formatEditionDate(item.lastMissed!.substring(0, 10), lang)}',
                    style: AppType.caption.copyWith(color: muted),
                    textAlign: TextAlign.right,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            item.question,
            textAlign: TextAlign.justify,
            style: AppType.title.copyWith(color: ink),
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            '${_hw(lang, 'correctAnswer')}: ${item.correct}',
            style: AppType.bodyStrong.copyWith(color: success),
          ),
          if (item.explanation != null && item.explanation!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s8),
            Text(
              item.explanation!,
              textAlign: TextAlign.justify,
              style: AppType.body.copyWith(color: muted),
            ),
          ],
        ],
      ),
    );
  }
}
