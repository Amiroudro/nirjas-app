/// Me tab hub (guide §9.10) + its engine section builders
/// (P3 M4, LIMITED): hub sections reorder/hide/style as nodes;
/// the profile/settings entry is a locked singleton so Design
/// Profiles and the Visual Builder always stay reachable.
/// Settings rows themselves are never components.
library;

import 'package:flutter/material.dart';

import '../data/strings.dart';
import '../state/app_state.dart';
import '../ui_engine/ui_engine.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/passport_stamp_book.dart';
import '../widgets/ui_style_tokens.dart';
import '../widgets/utility_sections.dart';
import 'hardest_week_screen.dart';
import 'library_screen.dart';
import 'profile_screen.dart';

class ProgressHub extends StatelessWidget {
  final AppState state;
  final UiProfileController? uiController;
  const ProgressHub({super.key, required this.state, this.uiController});

  UiProfileController get _controller =>
      uiController ?? UiProfileController.shared;

  @override
  Widget build(BuildContext context) {
    _controller.ensureLoaded();
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.s12,
        AppSpacing.screen,
        AppSpacing.s16,
      ),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(state.t('navMyPrep'), style: AppType.headline),
            ),
            NirjasIconButton(
              icon: Icons.settings_outlined,
              tooltip: state.t('profile'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ProfileScreen(state: state),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s8),
        AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final root = _controller.screen('me')?.root ??
                defaultUiProfile().screen('me')!.root;
            final renderer = UiRenderer(meSectionRegistries(state: state));
            return UiStyleScope(
              colorResolver: nirjasColorToken,
              child:
                  Builder(builder: (context) => renderer.render(context, root)),
            );
          },
        ),
      ],
    );
  }
}

/// Registries for the Me tree — real hub and builder preview
/// (inert) share these builders exactly. Root spacing is 12;
/// stats/readiness shipped with a 16 gap, so they carry 4
/// bottom padding.
UiEngineRegistries meSectionRegistries({
  required AppState state,
  bool inert = false,
}) {
  final lang = state.lang;
  final registries = UiEngineRegistries();
  registerUtilitySections(registries, state: state, inert: inert);
  Widget gap16(Widget child) =>
      Padding(padding: const EdgeInsets.only(bottom: 4), child: child);
  void push(BuildContext context, Widget screen) {
    if (!inert) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    }
  }

  registries.components.registerAll({
    'me.stats': (context, ctx) => gap16(Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The readiness card already explains the no-quiz
            // empty state; repeating it here duplicated the same
            // sentence on Rudro's phone.
            if (state.totalQuizzes > 0) ...[
              Text(
                state.t('progressFromHistory'),
                style: AppType.caption.copyWith(
                  color: AppColors.secondaryFor(Theme.of(context).brightness),
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
            ],
            // At large text four-across breaks labels mid-word;
            // two-by-two keeps every label whole (P3 M5 a11y).
            Builder(builder: (context) {
              final stats = [
                _MeStat(
                  label: state.t('quiz'),
                  value: storyDigits('${state.totalQuizzes}', lang),
                ),
                _MeStat(
                  label: state.t('avgScore'),
                  value: storyDigits('${state.averagePercent}%', lang),
                ),
                _MeStat(
                  label: state.t('streak'),
                  value: storyDigits('${state.quizStreakDays}', lang),
                ),
                _MeStat(
                  label: state.t('readStories'),
                  value: storyDigits('${state.readStories.length}', lang),
                ),
              ];
              Widget rowOf(List<Widget> cells) => IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < cells.length; i++) ...[
                          if (i > 0) const SizedBox(width: AppSpacing.s8),
                          cells[i],
                        ],
                      ],
                    ),
                  );
              if (MediaQuery.textScalerOf(context).scale(1) > 1.3) {
                return Column(
                  children: [
                    rowOf(stats.sublist(0, 2)),
                    const SizedBox(height: AppSpacing.s8),
                    rowOf(stats.sublist(2)),
                  ],
                );
              }
              return rowOf(stats);
            }),
          ],
        )),
    'me.readiness': (context, ctx) => gap16(_ReadinessCard(state: state)),
    'me.stamp_book': (context, ctx) => _HubRow(
          icon: Icons.badge_outlined,
          title: lang == 'bn' ? 'পাসপোর্ট স্ট্যাম্প বই' : 'Passport Stamp Book',
          subtitle: storyDigits(
            lang == 'bn'
                ? '${sharedStampBook.count}টি স্ট্যাম্প সংগ্রহ হয়েছে'
                : '${sharedStampBook.count} stamps collected',
            lang,
          ),
          onTap: () => push(context, StampBookScreen(state: state)),
        ),
    'me.hardest': (context, ctx) => _HubRow(
          icon: Icons.trending_down_outlined,
          title: lang == 'bn' ? 'আপনার সবচেয়ে কঠিন' : 'Hardest for you',
          subtitle: state.hardestThisWeek().isEmpty
              ? (lang == 'bn'
                  ? 'এই সপ্তাহে কোনো ভুল হয়নি'
                  : 'No misses this week')
              : storyDigits(
                  lang == 'bn'
                      ? 'এই সপ্তাহে ${state.hardestThisWeek().length}টি প্রশ্নে বারবার ভুল'
                      : '${state.hardestThisWeek().length} questions missed most this week',
                  lang,
                ),
          onTap: () => push(context, HardestWeekScreen(state: state)),
        ),
    'me.saved': (context, ctx) => _HubRow(
          icon: Icons.bookmark_outline,
          title: state.t('saved'),
          subtitle: storyDigits(
            lang == 'en'
                ? '${state.bookmarkedStories.length} ${state.t('stories')} • ${state.bookmarkedWords.length} ${state.t('words')}'
                : '${state.bookmarkedStories.length}টি খবর • ${state.bookmarkedWords.length}টি শব্দ',
            lang,
          ),
          onTap: () => push(context, LibraryScreen(state: state)),
        ),
    'me.profile': (context, ctx) => _HubRow(
          icon: Icons.person_outline,
          title: state.t('profile'),
          subtitle: state.t('profileSubtitle'),
          onTap: () => push(context, ProfileScreen(state: state)),
        ),
  });
  return registries;
}

/// One Me stat square (§9.10): a stamped square with the number
/// on top and the label under it. Values wrap; labels wrap to two
/// lines, never clipped (§13.1).
class _MeStat extends StatelessWidget {
  final String label;
  final String value;

  const _MeStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Expanded(
      child: NirjasBlock(
        padding: const EdgeInsets.all(AppSpacing.s12),
        child: Column(
          children: [
            Text(
              value,
              style: AppType.headline.copyWith(
                color: AppColors.inkFor(brightness),
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              label,
              style: AppType.caption.copyWith(
                color: AppColors.secondaryFor(brightness),
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

/// Readiness card (merge wiring 2026-11-27): durable mastery
/// ([AppState.readinessScore]) + marks covered
/// ([AppState.readinessCoverage]). Null score (nothing tested yet)
/// says so plainly — never a 0, never activity or streak.
/// Numerals follow the UI language (§5, §13.5): the whole
/// sentence goes through [storyDigits], never a bare Latin number
/// in Bengali UI.
class _ReadinessCard extends StatelessWidget {
  final AppState state;

  const _ReadinessCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final score = state.readinessScore;
    final coverage = state.readinessCoverage;
    final lang = state.lang;
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            lang == 'bn' ? 'আপনার প্রস্তুতি' : 'Your readiness',
            style: AppType.title,
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            storyDigits(
              score == null
                  ? (lang == 'bn'
                      ? 'এখনো কোনো কুইজ দেওয়া হয়নি। প্রস্তুতির নম্বর এখানে দেখাবে।'
                      : 'No quiz taken yet. Your readiness score will show here.')
                  : (lang == 'bn'
                      ? 'প্রস্তুতি: ${score.round()}% • ${coverage.covered}/${coverage.total} নম্বরের বিষয়ের হিসাব হয়েছে'
                      : 'Readiness: ${score.round()}% • ${coverage.covered} / ${coverage.total} marks tested'),
              lang,
            ),
            style: AppType.body.copyWith(
              color: AppColors.secondaryFor(brightness),
            ),
          ),
        ],
      ),
    );
  }
}

/// One hub row: icon + title + subtitle + chevron, on the Phase 2
/// Block (§7.1). The whole row is one target, at least 48 dp tall.
class _HubRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _HubRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return NirjasBlock(
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, size: 24, color: AppColors.accentFor(brightness)),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppType.bodyStrong),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  subtitle,
                  style: AppType.caption.copyWith(
                    color: AppColors.secondaryFor(brightness),
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}
