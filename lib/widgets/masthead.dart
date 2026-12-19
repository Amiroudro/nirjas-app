/// Masthead (2.1): a quiet, editorial top of the paper.
///
/// Line 1  serif wordmark + search
/// Line 2  the dateline — doubles as the edition switcher — and a
///         small offline marker
/// Line 3  the greeting, one soft line
/// Then a classic newspaper rule (one firm line, a gap, one hairline).
///
/// Edition counts moved out of the masthead (Home shows them beside the
/// section heading), so the top of the screen carries one idea per line
/// instead of five. [greeting] is computed by the caller;
/// [onEditionTap] opens the edition switcher. The search icon opens
/// [SearchScreen].
library;

import 'package:flutter/material.dart';

import '../data/strings.dart';
import '../screens/search_screen.dart';
import '../state/app_state.dart';
import 'app_theme.dart';
import 'nirjas_components.dart';

class Masthead extends StatelessWidget {
  final AppState state;
  final String greeting;
  final VoidCallback onEditionTap;

  const Masthead({
    super.key,
    required this.state,
    required this.greeting,
    required this.onEditionTap,
  });

  @override
  Widget build(BuildContext context) {
    final edition = state.selectedEdition!;
    final lang = state.lang;
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accentFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    final faint = AppColors.faintFor(brightness);
    final switcherLabel =
        '${state.t('edition')}: ${formatEditionDate(edition.date, lang)}';
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.s12,
            AppSpacing.s4,
            0,
          ),
          child: Row(
            children: [
              Expanded(
                child: FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: Text(state.t('appName'), style: AppType.mastheadSerif),
                ),
              ),
              // Kit icon button: square 48, 2 px ink stroke, hard
              // shadow, pressed state drops the shadow.
              NirjasIconButton(
                icon: Icons.search,
                tooltip: state.t('search'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => SearchScreen(state: state),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  label: switcherLabel,
                  child: InkWell(
                    onTap: onEditionTap,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              formatEditionDateLong(edition.date, lang),
                              style: AppType.chip.copyWith(color: accent),
                            ),
                          ),
                          Icon(
                            Icons.keyboard_arrow_down,
                            size: AppIconSizes.small,
                            color: accent,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              Tooltip(
                message: '${state.t('offline')} • ${state.t('downloaded')}',
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.cloud_off_outlined, size: AppIconSizes.inline, color: faint),
                    const SizedBox(width: AppSpacing.s4),
                    Text(
                      state.t('offline'),
                      style: AppType.meta.copyWith(color: faint),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            0,
            AppSpacing.screen,
            AppSpacing.s12,
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              greeting,
              style: AppType.bodySmall.copyWith(color: secondary),
            ),
          ),
        ),
        const PaperRule(),
      ],
    );
  }
}

/// A newspaper rule: one firm line, a small gap, one hairline.
/// Used under the masthead; the only place the app draws two rules.
class PaperRule extends StatelessWidget {
  const PaperRule({super.key});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Column(
      children: [
        Container(height: AppShapes.hairlineWidth, color: AppColors.borderFor(brightness)),
        const SizedBox(height: AppSpacing.s2),
        Container(height: 1, color: AppColors.hairlineFor(brightness)),
      ],
    );
  }
}
