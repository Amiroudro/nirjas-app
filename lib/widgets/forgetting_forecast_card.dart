/// Forgetting Forecast card (2026-11-27): the weather-style morning
/// card for Today. It IS the due review queue, made personal — the
/// count is the SRS due-today count (due today + overdue), labelled
/// as exactly that, never as a prediction of what the reader will
/// forget.
///
/// Takes [AppState] in the constructor. The coordinator wires it
/// into Practice (inside the মনে রাখুন group) and connects
/// [onOpenItem] (open one item's review in the Revision Deck) and
/// [onOpenDeck] (open the whole deck).
/// Without callbacks the rows still render; taps do nothing.
///
/// Colours are the guide §4 tokens in both themes (Phase 4, Area D):
/// no legacy teal / oat / pink remains. The shell is the Phase 2
/// [NirjasBlock] (surface fill, 2 px ink stroke, sharp corners, hard
/// shadow) — pass [framed] false to render the content bare on the
/// host surface instead, so the card never sits as a card inside a
/// card (guide §3) when it is mounted inside the Practice
/// accordion body, which is itself a Block.
///
/// Copy lives in a small const map here (keyed off [AppState.lang]),
/// not in the central strings table — per the build brief.
library;

import 'package:flutter/material.dart';

import '../data/forgetting_forecast.dart';
import '../state/app_state.dart';
import 'app_theme.dart';
import 'nirjas_components.dart';

const Map<String, Map<String, String>> _copy = {
  'en': {
    'title': 'Forgetting Forecast',
    'dueToday': 'due for review today',
    'honest': 'Counted from your review schedule: due today + overdue. Not a prediction.',
    'clearTitle': 'Nothing due today',
    'clearBody': 'No reviews are due. Your memory is up to date, for today at least.',
    'overdue': 'Overdue',
    'dueTodayChip': 'Due today',
    'word': 'Word',
    'recall': 'Recall',
    'mistake': 'Mistake',
    'fact': 'Fact',
    'openDeck': 'Open review deck',
    'andMore': 'more',
  },
  'bn': {
    'title': 'ভুলে যাওয়ার পূর্বাভাস',
    'dueToday': 'আজ পুনরালোচনার জন্য বাকি',
    'honest': 'আপনার রিভিউ সময়সূচি থেকে গোনা, আজকের বাকি + মেয়াদোত্তীর্ণ। এটি কোনো ভবিষ্যদ্বাণী নয়।',
    'clearTitle': 'আজ কিছুই বাকি নেই',
    'clearBody': 'কোনো রিভিউ বাকি নেই। আজকের মতো আপনার মনে রাখা হালনাগাদ আছে।',
    'overdue': 'মেয়াদোত্তীর্ণ',
    'dueTodayChip': 'আজ বাকি',
    'word': 'শব্দ',
    'recall': 'স্মরণ',
    'mistake': 'ভুল',
    'fact': 'তথ্য',
    'openDeck': 'রিভিউ ডেক খুলুন',
    'andMore': 'টি আরও',
  },
};

/// How many forecast rows the card shows before collapsing the
/// rest behind the "open deck" button.
const int forgettingForecastVisibleRows = 8;

class ForgettingForecastCard extends StatelessWidget {
  final AppState state;

  /// Test / preview seam: the day the forecast is for.
  final DateTime? now;

  /// Called with the tapped queue item; the coordinator opens its
  /// review in the Revision Deck.
  final ValueChanged<ReviewQueueItem>? onOpenItem;

  /// Called when the reader taps "Open review deck".
  final VoidCallback? onOpenDeck;

  /// True (default) renders the card in its own [NirjasBlock]
  /// shell. False renders the same content bare, for mounting
  /// inside a host Block (Practice's মনে রাখুন accordion body).
  final bool framed;

  const ForgettingForecastCard({
    super.key,
    required this.state,
    this.now,
    this.onOpenItem,
    this.onOpenDeck,
    this.framed = true,
  });

  @override
  Widget build(BuildContext context) {
    final lang = state.lang == 'bn' ? 'bn' : 'en';
    final t = _copy[lang]!;
    final forecast = buildForgettingForecast(state, now: now);
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final risk = forecast.riskLevel;
    final IconData weatherIcon = switch (risk) {
      'clear' => Icons.wb_sunny_outlined,
      'low' => Icons.cloud_outlined,
      'moderate' => Icons.cloudy_snowing,
      _ => Icons.thunderstorm_outlined,
    };
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              weatherIcon,
              color: AppColors.accentFor(brightness),
              size: 28,
            ),
            const SizedBox(width: AppSpacing.s10),
            Expanded(
              child: Text(
                t['title']!,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s8),
        if (forecast.isClear) ...[
          Text(
            t['clearTitle']!,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(
            t['clearBody']!,
            textAlign: TextAlign.justify,
          ),
        ] else ...[
          RichText(
            text: TextSpan(
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: ink,
                  ),
              children: [
                TextSpan(
                  text: '${forecast.total} ',
                  style: AppType.display.copyWith(
                    color: AppColors.accentFor(brightness),
                  ),
                ),
                TextSpan(text: t['dueToday']!),
              ],
            ),
          ),
          if (forecast.overdueCount > 0)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s2),
              child: Text(
                '${forecast.overdueCount} ${t['overdue']!.toLowerCase()}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.errorFor(brightness),
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
          const SizedBox(height: AppSpacing.s4),
          Text(
            t['honest']!,
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.justify,
          ),
          const SizedBox(height: AppSpacing.s12),
          ...forecast.items
              .take(forgettingForecastVisibleRows)
              .map((item) => _ForecastRow(
                    item: item,
                    lang: lang,
                    onTap: onOpenItem == null
                        ? null
                        : () => onOpenItem!(item.queueItem),
                  )),
          if (forecast.items.length > forgettingForecastVisibleRows)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s4),
              child: Text(
                '+ ${forecast.items.length - forgettingForecastVisibleRows} ${t['andMore']!}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
        const SizedBox(height: AppSpacing.s12),
        NirjasButton(
          key: const ValueKey('forecast-open-deck'),
          label: t['openDeck']!,
          variant: NirjasButtonVariant.secondary,
          onPressed: onOpenDeck,
        ),
      ],
    );
    if (!framed) return content;
    return NirjasBlock(
      fill: NirjasFill.surface,
      child: content,
    );
  }
}

class _ForecastRow extends StatelessWidget {
  final ForecastItem item;
  final String lang;
  final VoidCallback? onTap;

  const _ForecastRow({
    required this.item,
    required this.lang,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = _copy[lang]!;
    final kindLabel = switch (item.kind) {
      'word' => t['word']!,
      'recall' => t['recall']!,
      'mistake' => t['mistake']!,
      _ => t['fact']!,
    };
    final brightness = Theme.of(context).brightness;
    return InkWell(
      key: ValueKey('forecast-item-${item.key}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s6),
        child: Row(
          children: [
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: AppSpacing.s8, vertical: AppSpacing.s4),
              decoration: BoxDecoration(
                color: item.isOverdue
                    ? AppColors.blushFor(brightness)
                    : AppColors.surfaceFor(brightness),
                border: Border.all(
                  color: AppColors.inkFor(brightness),
                  width: AppShapes.hairlineWidth,
                ),
                borderRadius: BorderRadius.circular(AppRadii.pill),
              ),
              child: Text(
                item.isOverdue ? t['overdue']! : kindLabel,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      // The label sits ON the blush fill, so it is
                      // ink — the error TEXT token fails on its own
                      // fill (deep brick on orange is ~3.1:1).
                      // Ink: black on orange 7.66:1 light, cream on
                      // dark blush 5.93:1 dark.
                      color: AppColors.inkFor(brightness),
                    ),
              ),
            ),
            const SizedBox(width: AppSpacing.s10),
            Expanded(
              child: Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            const Icon(Icons.chevron_right, size: 18),
          ],
        ),
      ),
    );
  }
}
