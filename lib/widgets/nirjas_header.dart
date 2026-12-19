/// The single header grammar for Nirjas (M2, 2026-12-18).
///
/// Before M2 there were three header dialects: stock Material
/// [AppBar] (63 uses — the most generic surface in the app, M1
/// audit), `HubHeader` in screens/hub_widgets.dart, and the home
/// [Masthead]. The grammar now has exactly three roles:
///
/// 1. [NirjasAppBar] — pushed-screen bar. Ground background, flat,
///    square flat icon buttons, Anek title with an optional
///    accent kicker above it, and the newspaper rule (2px ink)
///    underneath. Screens adopt it in M4; the style editors and
///    section editor adopt it in M2 as the proof subset.
/// 2. [NirjasHeader] — in-body editorial header for tab roots and
///    hubs (title + optional subtitle + trailing action, no rule:
///    the content below provides the rhythm). `HubHeader` is now
///    a thin delegate to this.
/// 3. Masthead (widgets/masthead.dart) — home only. The newspaper
///    nameplate is a deliberate one-off; it shares the rule and
///    icon-button grammar but is not a template for other screens.
///
/// Rules: one title per header; kicker is a category/edition
/// label, never a second title; actions are icon buttons with
/// tooltips (meaningful icons only); no shadow, no elevation,
/// no centred titles — left-aligned editorial, always.
library;

import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'nirjas_components.dart';

/// Pushed-screen app bar in the editorial grammar.
///
/// [leading] defaults to a flat square back button when the route
/// can pop (pass `leading: null` + [automaticallyImplyLeading]
/// false for tab roots that still want the bar). [actions] are
/// typically [NirjasIconButton]s with `shadow: false`.
class NirjasAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;

  /// Small accent label above the title (category, edition, step).
  final String? kicker;
  final Widget? leading;
  final bool automaticallyImplyLeading;
  final String? backTooltip;
  final List<Widget> actions;

  const NirjasAppBar({
    super.key,
    required this.title,
    this.kicker,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.backTooltip,
    this.actions = const [],
  });

  @override
  // Heights fit the 2.0x font scale: headline line (22 x 1.35 x 2)
  // + vertical padding + rule = ~70; kicker adds its line.
  Size get preferredSize => Size.fromHeight(kicker == null ? 72 : 96);

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.textPrimaryFor(brightness);
    final canPop = ModalRoute.of(context)?.canPop ?? false;
    final effectiveLeading = leading ??
        (automaticallyImplyLeading && canPop
            ? NirjasIconButton(
                icon: Icons.arrow_back,
                tooltip: backTooltip ??
                    MaterialLocalizations.of(context).backButtonTooltip,
                semanticLabel: backTooltip ??
                    MaterialLocalizations.of(context).backButtonTooltip,
                shadow: false,
                onPressed: () => Navigator.of(context).maybePop(),
              )
            : null);
    // The bar height is fixed by PreferredSize, so its text
    // scaler is clamped: at 2.0x the kicker+title overflowed the
    // 96px bar by 9px (M5 visual QA). 1.5x still honours large
    // text; body content keeps the full system scale.
    final mq = MediaQuery.of(context);
    return Material(
      color: AppColors.backgroundFor(brightness),
      child: MediaQuery(
        data: mq.copyWith(
            textScaler: mq.textScaler.clamp(maxScaleFactor: 1.5)),
        child: SafeArea(
        bottom: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: preferredSize.height - AppShapes.hairlineWidth,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s12,
                  vertical: AppSpacing.s4,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (effectiveLeading != null) ...[
                      effectiveLeading,
                      const SizedBox(width: AppSpacing.s12),
                    ],
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (kicker != null) ...[
                            Text(
                              kicker!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.kicker.copyWith(
                                color: AppColors.accentFor(brightness),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.s2),
                          ],
                          Text(
                            title,
                            // One line: the bar height is fixed by
                            // PreferredSize; long titles ellipsise
                            // rather than overflow the bar.
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.headline.copyWith(color: ink),
                          ),
                        ],
                      ),
                    ),
                    for (final action in actions) ...[
                      const SizedBox(width: AppSpacing.s8),
                      action,
                    ],
                  ],
                ),
              ),
            ),
            Container(
              height: AppShapes.hairlineWidth,
              color: AppColors.borderFor(brightness),
            ),
          ],
        ),
        ),
      ),
    );
  }
}

/// In-body editorial header for tab roots and hubs.
class NirjasHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? kicker;
  final Widget? trailing;

  /// Show the newspaper rule under the header (section openers).
  final bool rule;

  const NirjasHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.kicker,
    this.trailing,
    this.rule = false,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.screen,
        AppSpacing.screen,
        AppSpacing.s12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (kicker != null) ...[
            Text(
              kicker!,
              style: AppType.kicker.copyWith(
                color: AppColors.accentFor(brightness),
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: AppType.displayM.copyWith(
                    color: AppColors.textPrimaryFor(brightness),
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.s4),
            Text(
              subtitle!,
              textAlign: TextAlign.justify,
              style: AppType.caption.copyWith(
                height: 1.65,
                color: AppColors.textSecondaryFor(brightness),
              ),
            ),
          ],
          if (rule) ...[
            const SizedBox(height: AppSpacing.s12),
            Container(
              height: AppShapes.hairlineWidth,
              color: AppColors.borderFor(brightness),
            ),
          ],
        ],
      ),
    );
  }
}
