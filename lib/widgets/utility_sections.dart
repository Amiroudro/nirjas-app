/// Shared utility components (P3 M4): `search.entry` and
/// `ui.action_row` builders + their allowlisted action handlers,
/// registered identically by every engine-rendered screen and by
/// the builder preview (inert there). Destinations are a small
/// allowlist — explore, search, or one practice target — never
/// arbitrary routes.
library;

import 'package:flutter/material.dart';

import '../screens/practice_destinations.dart';
import '../screens/search_screen.dart';
import '../screens/topics_world_screen.dart';
import '../state/app_state.dart';
import '../ui_engine/ui_engine.dart';
import 'app_theme.dart';
import 'nirjas_components.dart';

/// Registers search/action-row components and the
/// `search.open` / `explore.open` / `practice.open` handlers.
/// [inert] (builder preview) makes every handler a no-op so
/// preview taps select instead of navigating. [padHorizontal]
/// is for Home, whose sections pad themselves; other screens
/// pad at the scroll wrapper.
void registerUtilitySections(
  UiEngineRegistries registries, {
  required AppState state,
  bool inert = false,
  bool padHorizontal = false,
}) {
  final bn = state.lang == 'bn';
  Widget maybePad(Widget child) => padHorizontal
      ? Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: child)
      : child;

  registries.actions.registerAll({
    'search.open': (ctx, _) {
      if (!inert) {
        Navigator.of(ctx).push(
            MaterialPageRoute(builder: (_) => SearchScreen(state: state)));
      }
    },
    'explore.open': (ctx, _) {
      if (!inert) {
        Navigator.of(ctx).push(
            MaterialPageRoute(builder: (_) => ExploreHubScreen(state: state)));
      }
    },
    'practice.open': (ctx, params) {
      if (!inert) {
        openPracticeTarget(ctx, state, params['target']?.toString() ?? 'quiz');
      }
    },
  });

  registries.components.registerAll({
    'search.entry': (context, ctx) {
      final brightness = Theme.of(context).brightness;
      return maybePad(NirjasBlock(
        onTap: () => ctx.dispatch('tap'),
        child: Row(
          children: [
            Icon(Icons.search,
                size: AppIconSizes.standard,
                color: AppColors.accentFor(brightness)),
            const SizedBox(width: AppSpacing.s12),
            Expanded(
              child: Text(
                bn ? 'খুঁজুন' : 'Search',
                style: AppType.bodyStrong
                    .copyWith(color: AppColors.inkFor(brightness)),
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ));
    },
    'ui.action_row': (context, ctx) {
      final brightness = Theme.of(context).brightness;
      final action = ctx.prop<String>('action') ?? 'explore.open';
      final target = ctx.prop<String>('target') ?? 'quiz';
      final custom = bn
          ? (ctx.prop<String>('label_bn')?.trim().isNotEmpty == true
              ? ctx.prop<String>('label_bn')!.trim()
              : ctx.prop<String>('label')?.trim() ?? '')
          : (ctx.prop<String>('label')?.trim() ?? '');
      final fallback = switch (action) {
        'search.open' => bn ? 'খুঁজুন' : 'Search',
        'practice.open' => practiceTargetInfo(state, target).title,
        _ => bn ? 'অন্বেষণ' : 'Explore',
      };
      return maybePad(NirjasBlock(
        onTap: () => ctx.dispatchAction(action, {'target': target}),
        child: Row(
          children: [
            Expanded(
              child: Text(
                custom.isEmpty ? fallback : custom,
                style: AppType.bodyStrong
                    .copyWith(color: AppColors.inkFor(brightness)),
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ));
    },
  });
}
