/// The ONE side-by-side compare view (Memory Tricks, 2026-11-27).
///
/// Two entries render this same widget: the Confusable Pairs drill and
/// Twin Compare. It takes a [CompareContent] — two sides (name, decisive
/// facts, source), the ONE decisive difference, and why the two get mixed
/// up — and renders the A vs B cards. It never invents content: every
/// string comes from the caller, and a side without a source is not
/// rendered by the caller in the first place.
library;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/twin_compare.dart';
import 'app_theme.dart';
import 'nirjas_components.dart';

/// Side-by-side A vs B comparison. Used by the Confusable Pairs drill
/// screen and by the Twin Compare entry — the same widget, so the two
/// entries can never drift apart.
///
/// Tokens only (§4, §5): body/bodySmall/caption styles, accent for
/// the A badge, sky for the B badge (the old primary/accent pair
/// resolved to the same terracotta after Phase 1, so the B side gets
/// the sky fill + ink text to stay distinguishable). Source links use
/// the sky highlight block, never an underline.
class CompareView extends StatelessWidget {
  final CompareContent content;

  /// Section label above the decisive difference (§5: lang-aware;
  /// the caller passes the active UI language's words).
  final String decisiveLabel;

  const CompareView({
    super.key,
    required this.content,
    this.decisiveLabel = 'মূল পার্থক্য',
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    // Two-column ledger (M4): flat columns under a rule, not
    // paired shadowed cards. At large text the columns stack so
    // Bengali facts never squeeze into one-word lines.
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (largeText) ...[
          _SideCard(side: content.a, badge: 'A'),
          const SizedBox(height: AppSpacing.s16),
          _SideCard(side: content.b, badge: 'B'),
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _SideCard(side: content.a, badge: 'A')),
              const SizedBox(width: AppSpacing.s16),
              Expanded(child: _SideCard(side: content.b, badge: 'B')),
            ],
          ),
        const SizedBox(height: AppSpacing.s16),
        NirjasReadingBlock(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LearnSectionLabel(decisiveLabel),
              const SizedBox(height: AppSpacing.s6),
              Text(
                content.decisiveDifference,
                style: AppType.body.copyWith(fontWeight: FontWeight.w700),
                textAlign: TextAlign.justify,
              ),
              const SizedBox(height: AppSpacing.s10),
              Text(
                content.whyMixedUp,
                style: AppType.bodySmall.copyWith(
                  color: AppColors.secondaryFor(brightness),
                ),
                textAlign: TextAlign.justify,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SideCard extends StatelessWidget {
  final CompareSide side;
  final String badge;

  const _SideCard({required this.side, required this.badge});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isA = badge == 'A';
    return Container(
      padding: const EdgeInsets.only(top: AppSpacing.s12),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: AppColors.accentFor(brightness),
            width: AppShapes.hairlineWidth,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isA
                      ? AppColors.accentFor(brightness)
                      : AppColors.skyFor(brightness),
                  border: Border.all(
                    color: AppColors.inkFor(brightness),
                    width: 2,
                  ),
                  borderRadius: BorderRadius.zero,
                ),
                child: Text(
                  badge,
                  style: AppType.body.copyWith(
                    fontWeight: FontWeight.w800,
                    // A badge: Primary Dark fill in light (white text
                    // 11.11:1), sand fill in dark (BLACK text — white
                    // on yellow is 1.50:1). B badge: ink text on sky
                    // in both themes (10.92:1 light, 6.32:1 dark).
                    color: isA
                        ? (brightness == Brightness.dark
                            ? AppColors.inkFor(brightness)
                            : AppColors.onAccentFor(brightness))
                        : AppColors.inkFor(brightness),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              Expanded(
                child: Text(
                  side.nameBn,
                  style: AppType.body.copyWith(
                    height: 1.4,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          if (side.nameEn.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s2),
            Text(
              side.nameEn,
              style: AppType.caption.copyWith(
                color: AppColors.faintFor(brightness),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.s10),
          for (final fact in side.facts) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '• ',
                  style: AppType.bodySmall.copyWith(
                    color: AppColors.accentFor(brightness),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Expanded(
                  child: Text(
                    fact,
                    style: AppType.bodySmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s6),
          ],
          const SizedBox(height: AppSpacing.s4),
          _SourceLink(side: side),
        ],
      ),
    );
  }
}

class _SourceLink extends StatelessWidget {
  final CompareSide side;

  const _SourceLink({required this.side});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return InkWell(
      onTap: () async {
        final uri = Uri.tryParse(side.sourceUrl);
        if (uri != null) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.open_in_new,
            size: 14,
            color: AppColors.accentFor(brightness),
          ),
          const SizedBox(width: AppSpacing.s4),
          Expanded(
            child: Text(
              side.sourceName,
              style: AppType.caption.copyWith(
                color: AppColors.inkFor(brightness),
                backgroundColor: AppColors.skyFor(brightness),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
