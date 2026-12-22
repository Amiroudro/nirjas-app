/// Profile / Me tab (guide §9.10): stats row as four stamped
/// squares, then rows for Passport Stamp Book, Hardest for you,
/// Saved, and Settings. Settings holds language, theme (Light,
/// Dark, System), font size (four steps), display density
/// (Comfortable/Compact) and the new-editions source, all built
/// from the custom components.
///
/// The theme control writes the AppState value ([AppState.themeMode]);
/// the shell applies it, so the change reaches every screen
/// immediately (§13.8). The About-page brand artwork is untouched:
/// the guide is silent on About, and the artwork is Rudro's own.
///
/// Everything else on this tab (streak, Knowledge Garden,
/// readiness, tracker, GK, About, identity, goal, interface
/// config) keeps its data and behaviour; only the presentation is
/// rebuilt on tokens and components.
library;

import 'package:flutter/material.dart';

import '../data/loader.dart';
import '../data/strings.dart';
import '../design/app_fonts.dart';
import '../design/neobrutalist_tokens.dart';
import '../design/theme_palettes.dart';
import '../services/edition_download_service.dart';
import '../services/low_data_service.dart';
import '../services/morning_check_service.dart';
import '../services/sync_coordinator.dart';
import '../state/app_state.dart';
import '../ui_engine/ui_engine.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/nirjas_header.dart';
import '../widgets/passport_stamp_book.dart';
import 'hardest_week_screen.dart';
import 'library_screen.dart';
import 'onboarding_screen.dart' show goalOptions;
import 'profile_manager_screen.dart';
import 'visual_builder_screen.dart';
import 'quiz_screen.dart' show ConfidenceSummaryCard;

/// Row titles, captions and stats labels in the UI language (§5).
const Map<String, Map<String, String>> _meCopy = {
  'en': {
    'statsQuizzes': 'Quizzes',
    'statsAverage': 'Average',
    'statsStreak': 'Streak (days)',
    'statsStories': 'Stories read',
    'rowPassport': 'Passport Stamp Book',
    'rowPassportSub': 'See the stamps you earned',
    'rowHardest': 'Hardest for you',
    'rowHardestSub': 'This week’s most-missed questions',
    'rowSaved': 'Saved',
    'rowSavedSub': 'Saved stories and words, mistake list',
    'themeTitle': 'Theme',
    'themeLight': 'Light',
    'themeDark': 'Dark',
    'themeSystem': 'System',
    'densityTitle': 'Display',
    'densityComfortable': 'Comfortable',
    'densityCompact': 'Compact',
    'identityCaption': 'BCS Aspirant',
    'bestLine': 'Best: {score}',
    'streakNote':
        'The streak only shows continuity. It is not a measure of preparation. Real preparation is in the Readiness section below.',
    'gardenTitle': 'Knowledge Garden',
    'gardenCaption':
        'The garden grows with your progress. The targets are only for scale: 20 branches, 20 retained words.',
    'readinessSection': 'Readiness',
    'readinessCaption': 'Readiness (tested topics)',
    'readinessCoverage': 'Tested: {covered} / {total} marks of topics',
    'readinessEmpty':
        'Readiness is not calculated yet. Take a quiz, then subject readiness will show here.',
    'readinessTrack': 'Exam track: {track}',
    'trackBcs': 'BCS (General)',
    'trackSpecial': '51st BCS (Special)',
    'trackBank': 'Bank',
    'weightsPrefix': 'Weights: {label}',
    'goalTitle': 'Your goal',
    'configTitle': 'Interface configuration',
    'configVersion': 'Config version: {n}',
    'configFetched': 'Fetched: {t}',
    'configOffline': 'Offline config in use (bundled default).',
    'configRefresh': 'Refresh config',
  },
  'bn': {
    'statsQuizzes': 'কুইজ',
    'statsAverage': 'গড় নম্বর',
    'statsStreak': 'টানা কুইজের দিন',
    'statsStories': 'পড়া খবর',
    'rowPassport': 'পাসপোর্ট স্ট্যাম্প বই',
    'rowPassportSub': 'আপনার স্ট্যাম্প দেখুন',
    'rowHardest': 'আপনার সবচেয়ে কঠিন',
    'rowHardestSub': 'এই সপ্তাহে যেসব প্রশ্নে বারবার ভুল হয়েছে',
    'rowSaved': 'সংরক্ষিত',
    'rowSavedSub': 'সংরক্ষিত খবর ও শব্দ, ভুলের তালিকা',
    'themeTitle': 'থিম',
    'themeLight': 'লাইট',
    'themeDark': 'ডার্ক',
    'themeSystem': 'ডিভাইসের সেটিংস অনুযায়ী',
    'densityTitle': 'লেআউট',
    'densityComfortable': 'স্ট্যান্ডার্ড',
    'densityCompact': 'কমপ্যাক্ট',
    'identityCaption': 'বিসিএস পরীক্ষার্থী',
    'bestLine': 'সেরা: {score}',
    'streakNote':
        'স্ট্রিক দেখায় আপনি কত দিন ধরে টানা অ্যাপে আসছেন। এটা প্রস্তুতির মাপকাঠি নয়। আসল প্রস্তুতি নিচের অংশে দেখুন।',
    'gardenTitle': 'জ্ঞানের বাগান',
    'gardenCaption':
        'আপনার অগ্রগতির সঙ্গে বাগানও বড় হয়। ২০টি শাখা আর ২০টি মনে রাখা শব্দ। এগুলো শুধু ধারণা দেওয়ার জন্য।',
    'readinessSection': 'প্রস্তুতি',
    'readinessCaption': 'যেসব বিষয়ে কুইজ দিয়েছেন, সেগুলোতে আপনার প্রস্তুতি',
    'readinessCoverage':
        'এ পর্যন্ত {covered}/{total} নম্বরের বিষয়ের প্রস্তুতির হিসাব হয়েছে',
    'readinessEmpty':
        'এখনো প্রস্তুতির হিসাব হয়নি। একটা কুইজ দিলেই এখানে বিষয়ভিত্তিক প্রস্তুতি দেখতে পাবেন।',
    'readinessTrack': 'পরীক্ষার ট্র্যাক: {track}',
    'trackBcs': 'বিসিএস (সাধারণ)',
    'trackSpecial': '৫১তম বিসিএস (বিশেষ)',
    'trackBank': 'ব্যাংক',
    'weightsPrefix': 'নম্বরবণ্টন: {label}',
    'goalTitle': 'আপনার লক্ষ্য',
    'configTitle': 'অ্যাপের তথ্য',
    'configVersion': 'ভার্সন: {n}',
    'configFetched': 'শেষ আপডেট: {t}',
    'configOffline': 'ইন্টারনেট ছাড়া চলছে। অ্যাপের ডিফল্ট তথ্য ব্যবহার হচ্ছে।',
    'configRefresh': 'তথ্য আবার লোড করুন',
  },
};

String _me(String lang, String key) =>
    _meCopy[lang]?[key] ?? _meCopy['en']![key]!;

class ProfileScreen extends StatelessWidget {
  final AppState state;

  const ProfileScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final t = state.t;
    final lang = state.lang;
    final brightness = Theme.of(context).brightness;
    // Pushed route (Me hub, Home announcement): editorial app bar
    // so the page has a back button and sits below the status bar,
    // and a bottom SafeArea so the last card clears the system bar.
    return Scaffold(
      appBar: NirjasAppBar(title: t('profile')),
      body: SafeArea(
        top: false,
        child: NirjasDensityScope(
          compact: state.compactDensity,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.screen),
            children: [
              Text(
                '${t('appName')} • ${t('appTagline')}',
                style: AppType.caption.copyWith(
                  color: AppColors.secondaryFor(brightness),
                ),
              ),
              const SizedBox(height: AppSpacing.s20),
              // §9.10 stats as an editorial ledger (M4).
              _StatsRow(state: state),
              const SizedBox(height: AppSpacing.s16),
              _NavRow(
                title: _me(lang, 'rowPassport'),
                caption: _me(lang, 'rowPassportSub'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => StampBookScreen(state: state),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              _NavRow(
                title: _me(lang, 'rowHardest'),
                caption: _me(lang, 'rowHardestSub'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => HardestWeekScreen(state: state),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              _NavRow(
                title: _me(lang, 'rowSaved'),
                caption: _me(lang, 'rowSavedSub'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => LibraryScreen(state: state),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              _MeSectionTitle(t('settings')),
              _SettingsCard(state: state),
              const SizedBox(height: AppSpacing.s16),
              _StreakCard(state: state),
              const SizedBox(height: AppSpacing.s16),
              _MeSectionTitle(_me(lang, 'gardenTitle')),
              _KnowledgeGardenCard(state: state),
              const SizedBox(height: AppSpacing.s16),
              // Worker 6 — readiness by durable mastery (accuracy +
              // recency, marks-weighted). Extends the garden above; the
              // garden itself is untouched.
              _MeSectionTitle(_me(lang, 'readinessSection')),
              _ReadinessCard(state: state),
              const SizedBox(height: AppSpacing.s16),
              _MeSectionTitle(t('trackerTitle')),
              _TrackerCard(state: state),
              const SizedBox(height: AppSpacing.s16),
              _MeSectionTitle(t('gkTitle')),
              NirjasBlock(
                child: Text(
                  t('gkBody'),
                  textAlign: TextAlign.justify,
                  style: AppType.body.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness)),
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              _MeSectionTitle(t('about')),
              NirjasBlock(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Nirjas brand art (2026-11-27): Rudro's own square
                    // artwork as the About page's brand face — shown whole
                    // (contain, never cropped), centred, on the artwork's
                    // own cream paper so its edges blend. Untouched by
                    // the renovation: the guide is silent on About.
                    Center(
                      // Neobrutalist media frame: sharp corners, 2px ink
                      // border around the artwork's own cream paper.
                      child: SizedBox(
                        width: 280,
                        child: AppSurface(
                          role: SurfaceRole.media,
                          color: AppColors.brandPaper,
                          clip: true,
                          child: Image.asset(
                            'assets/brand/nirjas-about-square.jpg',
                            key: const ValueKey('aboutBrandArt'),
                            fit: BoxFit.contain,
                            semanticLabel: 'Nirjas',
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s12),
                    Text(
                      t('aboutBody'),
                      textAlign: TextAlign.justify,
                      style: AppType.body.copyWith(
                          color:
                              AppColors.inkFor(Theme.of(context).brightness)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              // Merged UI (2026-11-26): local identity — no account, no
              // premium, no board sample names. Avatar is a local initial
              // tile; the name is a generic local label.
              NirjasBlock(
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        shape: AppShapes.dot,
                        color: AppColors.accentFor(brightness),
                      ),
                      child: Center(
                        child: Text(
                          'নি',
                          style: AppType.headline.copyWith(
                            color: AppColors.onAccentFor(brightness),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'নির্যাস পাঠক',
                            style: AppType.bodyStrong.copyWith(
                                color: AppColors.inkFor(
                                    Theme.of(context).brightness)),
                          ),
                          const SizedBox(height: AppSpacing.s4),
                          Text(
                            _me(lang, 'identityCaption'),
                            textAlign: TextAlign.justify,
                            style: AppType.caption.copyWith(
                              color: AppColors.secondaryFor(brightness),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              _MeSectionTitle(_me(lang, 'goalTitle')),
              NirjasBlock(
                child: Wrap(
                  spacing: AppSpacing.s8,
                  runSpacing: AppSpacing.s8,
                  children: [
                    for (final option in goalOptions)
                      NirjasChip(
                        label: option.title(lang),
                        selected: state.userGoal == option.id,
                        onSelected: (_) => state.setUserGoal(option.id),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              _MeSectionTitle(_me(lang, 'configTitle')),
              NirjasBlock(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      storyDigits(
                        _me(lang, 'configVersion').replaceAll(
                          '{n}',
                          '${state.uiConfig.configVersion}',
                        ),
                        lang,
                      ),
                      style: AppType.body.copyWith(
                          color:
                              AppColors.inkFor(Theme.of(context).brightness)),
                    ),
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      state.uiConfigFetchedAt != null
                          ? _me(lang, 'configFetched').replaceAll(
                              '{t}',
                              state.uiConfigFetchedAt!,
                            )
                          : _me(lang, 'configOffline'),
                      style: AppType.caption.copyWith(
                        color: AppColors.secondaryFor(brightness),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s12),
                    NirjasButton(
                      label: _me(lang, 'configRefresh'),
                      variant: NirjasButtonVariant.secondary,
                      onPressed: () => state.loadUiConfig(force: true),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s24),
            ],
          ),
        ),
      ),
    );
  }
}

class _MeSectionTitle extends StatelessWidget {
  final String text;

  const _MeSectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s8),
      child: Text(text,
          style: AppType.title
              .copyWith(color: AppColors.inkFor(Theme.of(context).brightness))),
    );
  }
}

/// §9.10 stats as an editorial ledger (M4 de-dashboarding):
/// label left, real value right, hairline rules — no stamped
/// metric squares, no fills, no FittedBox shrinking. Values wrap
/// and grow at large text scale instead of clipping (§13.1).
class _StatsRow extends StatelessWidget {
  final AppState state;

  const _StatsRow({required this.state});

  @override
  Widget build(BuildContext context) {
    final lang = state.lang;
    final brightness = Theme.of(context).brightness;
    final stats = [
      (
        label: _me(lang, 'statsQuizzes'),
        value: storyDigits('${state.totalQuizzes}', lang),
      ),
      (
        label: _me(lang, 'statsAverage'),
        value: storyDigits('${state.averagePercent}%', lang),
      ),
      (
        label: _me(lang, 'statsStreak'),
        value: storyDigits('${state.quizStreakDays}', lang),
      ),
      (
        label: _me(lang, 'statsStories'),
        value: storyDigits('${state.readStories.length}', lang),
      ),
    ];
    return Column(
      children: [
        Container(
            height: AppShapes.hairlineWidth,
            color: AppColors.borderFor(brightness)),
        for (final stat in stats) ...[
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(
                      stat.label,
                      style: AppType.body
                          .copyWith(color: AppColors.secondaryFor(brightness)),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s16),
                  Text(
                    stat.value,
                    style: AppType.numerical
                        .copyWith(color: AppColors.inkFor(brightness)),
                  ),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: AppColors.hairlineFor(brightness)),
        ],
      ],
    );
  }
}

/// One navigation row (M4): divider row, no block, no
/// icon-per-label — title, caption, chevron, hairline.
class _NavRow extends StatelessWidget {
  final String title;
  final String caption;
  final VoidCallback onTap;

  const _NavRow({
    required this.title,
    required this.caption,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Column(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.s12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title,
                              style: AppType.bodyStrong.copyWith(
                                  color: AppColors.inkFor(brightness))),
                          const SizedBox(height: AppSpacing.s4),
                          Text(
                            caption,
                            style: AppType.caption.copyWith(
                              color: AppColors.secondaryFor(brightness),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right,
                        color: AppColors.secondaryFor(brightness)),
                  ],
                ),
              ),
            ),
            Divider(height: 1, color: AppColors.hairlineFor(brightness)),
          ],
        ),
      ),
    );
  }
}

/// Language, theme, font size, display density and the new-editions
/// source in one settings block. Every control is a custom
/// component; the theme control writes the AppState contract value,
/// so the shell applies it to every screen at once (§13.8).
class _SettingsCard extends StatelessWidget {
  final AppState state;

  const _SettingsCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final t = state.t;
    final lang = state.lang;
    final brightness = Theme.of(context).brightness;
    const scales = [0.9, 1.0, 1.15, 1.3];
    final hairline = AppColors.hairlineFor(brightness);
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SettingRow(
            title: t('language'),
            note: t('languageNote'),
            child: Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                NirjasChip(
                  label: 'বাংলা',
                  // News language (2026-11-29, Rudro): the toggle
                  // switches the NEWS language; the interface
                  // stays English. `state.lang` is the interface
                  // language — the chips read `state.newsLang`.
                  selected: state.newsLang == 'bn',
                  onSelected: (_) => state.setNewsLang('bn'),
                ),
                NirjasChip(
                  label: 'English',
                  selected: state.newsLang == 'en',
                  onSelected: (_) => state.setNewsLang('en'),
                ),
              ],
            ),
          ),
          Divider(height: AppSpacing.s32, color: hairline),
          _SettingRow(
            title: _me(lang, 'themeTitle'),
            child: Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                for (final mode in [
                  (ThemeMode.light, _me(lang, 'themeLight')),
                  (ThemeMode.dark, _me(lang, 'themeDark')),
                  (ThemeMode.system, _me(lang, 'themeSystem')),
                ])
                  NirjasChip(
                    label: mode.$2,
                    selected: state.themeMode == mode.$1,
                    onSelected: (_) => state.setThemeMode(mode.$1),
                  ),
              ],
            ),
          ),
          Divider(height: AppSpacing.s32, color: hairline),
          _SettingRow(
            title: t('colorTheme'),
            child: Column(
              children: [
                for (var i = 0; i < nirjasPalettes.length; i++) ...[
                  if (i > 0) const SizedBox(height: AppSpacing.s8),
                  _PaletteRow(
                    palette: nirjasPalettes[i],
                    selected: state.colorTheme == nirjasPalettes[i].id,
                    onTap: () => state.setColorTheme(nirjasPalettes[i].id),
                    t: t,
                  ),
                ],
              ],
            ),
          ),
          Divider(height: AppSpacing.s32, color: hairline),
          _SettingRow(
            title: t('banglaFont'),
            note: t('banglaFontNote'),
            child: Column(
              children: [
                for (var i = 0; i < NeoFonts.pickerFamilies.length; i++) ...[
                  if (i > 0) const SizedBox(height: AppSpacing.s8),
                  _FontRow(
                    family: NeoFonts.pickerFamilies[i],
                    selected: state.banglaFont == NeoFonts.pickerFamilies[i],
                    onTap: () {
                      // Tapping the selected font again goes back
                      // to the default (Noto Sans Bengali), which
                      // has no row of its own — the picker lists
                      // only the 4 offered families.
                      if (state.banglaFont == NeoFonts.pickerFamilies[i]) {
                        state.setBanglaFont(AppFonts.defaultBengaliFamily);
                      } else {
                        state.setBanglaFont(NeoFonts.pickerFamilies[i]);
                      }
                    },
                    t: t,
                  ),
                ],
              ],
            ),
          ),
          Divider(height: AppSpacing.s32, color: hairline),
          _SettingRow(
            title: t('fontSize'),
            child: Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                for (final s in scales)
                  NirjasChip(
                    label: switch (s) {
                      0.9 => t('fontSmall'),
                      1.0 => t('fontNormal'),
                      1.15 => t('fontLarge'),
                      _ => t('fontXLarge'),
                    },
                    selected: state.fontScale == s,
                    onSelected: (_) => state.setFontScale(s),
                  ),
              ],
            ),
          ),
          Divider(height: AppSpacing.s32, color: hairline),
          _SettingRow(
            title: _me(lang, 'densityTitle'),
            child: Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                NirjasChip(
                  label: _me(lang, 'densityComfortable'),
                  selected: !state.compactDensity,
                  onSelected: (_) => state.setCompactDensity(false),
                ),
                NirjasChip(
                  label: _me(lang, 'densityCompact'),
                  selected: state.compactDensity,
                  onSelected: (_) => state.setCompactDensity(true),
                ),
              ],
            ),
          ),
          Divider(height: AppSpacing.s32, color: hairline),
          // M3 design profiles: gallery / create / switch /
          // import / export. Editing appearance anywhere edits
          // the active profile.
          _SettingRow(
            title: lang == 'bn' ? 'ডিজাইন প্রোফাইল' : 'Design profiles',
            note: lang == 'bn'
                ? 'পুরো অ্যাপের রূপ সংরক্ষণ করুন, বদলান, শেয়ার করুন। পড়ার অগ্রগতি কখনো বদলায় না।'
                : 'Save, switch and share whole-app looks. Study progress never changes.',
            child: AnimatedBuilder(
              animation: UiProfileController.shared,
              builder: (context, _) => NirjasChip(
                label: UiProfileController.shared.isDefault
                    ? (lang == 'bn' ? 'নির্যাস আসল' : 'Nirjas Original')
                    : UiProfileController.shared.profile.name,
                selected: false,
                onSelected: (_) => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ProfileManagerScreen(state: state),
                  ),
                ),
              ),
            ),
          ),
          Divider(height: AppSpacing.s32, color: hairline),
          // P3 Visual Builder: structure + style editing for
          // supported screens (Home full, Remember limited),
          // saved into the active design profile. This entry is
          // fixed infrastructure — it can never be removed by a
          // profile, so the reader can always recover.
          _SettingRow(
            title: lang == 'bn' ? 'ভিজ্যুয়াল বিল্ডার' : 'Visual Builder',
            note: lang == 'bn'
                ? 'স্ক্রিনের কাঠামো সাজান — উপাদান যোগ, সরানো, ক্রম ও রূপ। হোম পুরোপুরি, মনে রাখুন সীমিত।'
                : 'Arrange screen structure — add, remove, reorder and style components. Home in full, Remember limited.',
            child: NirjasChip(
              label: lang == 'bn' ? 'খুলুন' : 'Open builder',
              selected: false,
              onSelected: (_) => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => VisualBuilderScreen(state: state),
                ),
              ),
            ),
          ),
          Divider(height: AppSpacing.s32, color: hairline),
          // Home layout deep-link: folds into the Visual Builder
          // (M1 decision) — the row stays so muscle memory works,
          // opening the builder straight on Home.
          _SettingRow(
            title: lang == 'bn' ? 'হোম লেআউট' : 'Home layout',
            note: lang == 'bn'
                ? 'হোম স্ক্রিনের অংশগুলো সাজান, লুকান বা নতুন উপাদান যোগ করুন।'
                : 'Reorder or hide home sections, or add new components.',
            child: NirjasChip(
              label: lang == 'bn' ? 'সাজান' : 'Customize',
              selected: false,
              onSelected: (_) => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => VisualBuilderScreen(
                    state: state,
                    initialScreen: 'home',
                  ),
                ),
              ),
            ),
          ),
          Divider(height: AppSpacing.s32, color: hairline),
          // Auto-sync + low-data (2026-12-21): the toggles that make
          // LowDataService and the Stage 2 morning job reachable.
          _SyncSettingsRows(state: state),
          Divider(height: AppSpacing.s32, color: hairline),
          Text(
            t('downloadTitle'),
            style: AppType.title.copyWith(
                color: AppColors.inkFor(Theme.of(context).brightness)),
          ),
          const SizedBox(height: AppSpacing.s12),
          _DownloadCard(state: state),
        ],
      ),
    );
  }
}

/// Palette name/description string keys, by palette id.
const Map<String, (String, String)> _paletteCopyKeys = {
  'neobrutalist': ('paletteNeobrutalist', 'paletteNeobrutalistDesc'),
  'acid-study': ('paletteAcidStudy', 'paletteAcidStudyDesc'),
  'ink-cobalt': ('paletteInkCobalt', 'paletteInkCobaltDesc'),
  'rose-pistachio': ('paletteRosePistachio', 'paletteRosePistachioDesc'),
  'clay-slate': ('paletteClaySlate', 'paletteClaySlateDesc'),
  'blueprint': ('paletteBlueprint', 'paletteBlueprintDesc'),
  'marker-red': ('paletteMarkerRed', 'paletteMarkerRedDesc'),
  'violet-press': ('paletteVioletPress', 'paletteVioletPressDesc'),
  'carbon': ('paletteCarbon', 'paletteCarbonDesc'),
};

/// Font name/description string keys, by family.
const Map<String, (String, String)> _fontCopyKeys = {
  'Lipishree': ('fontLipishree', 'fontLipishreeDesc'),
  'Kalpana': ('fontKalpana', 'fontKalpanaDesc'),
  'Atma': ('fontAtma', 'fontAtmaDesc'),
  'NotoSerifBengali': ('fontNotoSerifBengali', 'fontNotoSerifBengaliDesc'),
};

/// One Colour Theme row: 3 swatches [ground, accent, sand] + name
/// + short description + selected check. Tapping applies the
/// palette immediately (live preview, no restart). The swatches
/// always show the palette's LIGHT colours — they are the
/// palette's identity, in both themes.
class _PaletteRow extends StatelessWidget {
  final NirjasPalette palette;
  final bool selected;
  final VoidCallback onTap;
  final String Function(String) t;

  const _PaletteRow({
    required this.palette,
    required this.selected,
    required this.onTap,
    required this.t,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final keys = _paletteCopyKeys[palette.id]!;
    return NirjasBlock(
      onTap: onTap,
      shadow: false,
      padding: const EdgeInsets.all(AppSpacing.s12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: AppSpacing.s4),
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: [palette.ground, palette.accent, palette.sand][i],
                    border: Border.all(
                      color: AppColors.hairlineFor(brightness),
                      width: 2,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t(keys.$1),
                  style: AppType.bodyStrong.copyWith(
                    color: AppColors.inkFor(brightness),
                  ),
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  t(keys.$2),
                  style: AppType.caption.copyWith(
                    color: AppColors.secondaryFor(brightness),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.s8),
          SizedBox(
            width: 24,
            child: selected
                ? Icon(
                    Icons.check,
                    color: AppColors.accentFor(brightness),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

/// The font-picker specimen line. A literal here, NOT a string-table
/// key: it is Bengali by definition (it shows the Bengali face), and
/// the English table must carry no Bengali script (english_default).
const _kFontPreview = 'সততাই সর্বোৎকৃষ্ট নীতি';

/// One Bengali Font row: the preview line "সততাই সর্বোৎকৃষ্ট নীতি"
/// rendered in that face + name + short description + selected
/// check. Tapping applies the font immediately (live preview, no
/// restart). At 200% text the row grows — nothing clips.
class _FontRow extends StatelessWidget {
  final String family;
  final bool selected;
  final VoidCallback onTap;
  final String Function(String) t;

  const _FontRow({
    required this.family,
    required this.selected,
    required this.onTap,
    required this.t,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final keys = _fontCopyKeys[family]!;
    return NirjasBlock(
      onTap: onTap,
      shadow: false,
      padding: const EdgeInsets.all(AppSpacing.s12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t(keys.$1),
                  style: AppType.bodyStrong.copyWith(
                    color: AppColors.inkFor(brightness),
                  ),
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  _kFontPreview,
                  style: TextStyle(
                    fontFamily: family,
                    fontSize: 17,
                    height: 1.6,
                    color: AppColors.inkFor(brightness),
                  ),
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  t(keys.$2),
                  style: AppType.caption.copyWith(
                    color: AppColors.secondaryFor(brightness),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.s8),
          SizedBox(
            width: 24,
            child: selected
                ? Icon(
                    Icons.check,
                    color: AppColors.accentFor(brightness),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

/// One setting: title, optional note, then the control.
/// No icon-per-label (M4).
class _SettingRow extends StatelessWidget {
  final String title;
  final String? note;
  final Widget child;

  const _SettingRow({
    required this.title,
    this.note,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: AppType.body.copyWith(
                          color:
                              AppColors.inkFor(Theme.of(context).brightness))),
                  if (note != null) ...[
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      note!,
                      textAlign: TextAlign.justify,
                      style: AppType.caption.copyWith(
                        color: AppColors.secondaryFor(brightness),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s12),
        child,
      ],
    );
  }
}

/// Quiz streak + score history, computed from the saved quiz history.
/// Streak = consecutive days with at least one quiz. Empty when no quiz
/// has been taken yet — the card then shows the one-line empty state.
class _StreakCard extends StatelessWidget {
  final AppState state;

  const _StreakCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final t = state.t;
    final lang = state.lang;
    final brightness = Theme.of(context).brightness;
    final muted = AppColors.secondaryFor(brightness);
    final streak = state.quizStreakDays;
    final best = state.bestResult;
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Streak icon tile: the kit's sharp card surface.
              SizedBox(
                width: 56,
                height: 56,
                child: AppSurface(
                  role: SurfaceRole.card,
                  color: AppColors.sageFor(brightness),
                  padding: EdgeInsets.zero,
                  child: Center(
                    child: Icon(
                      Icons.local_fire_department,
                      color: AppColors.accentFor(brightness),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('streak'),
                      style: AppType.label.copyWith(color: muted),
                    ),
                    Text(
                      storyDigits('$streak ${t('days')}', lang),
                      style: AppType.displayM.copyWith(
                        color: AppColors.accentFor(brightness),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (state.totalQuizzes > 0) ...[
            const SizedBox(height: AppSpacing.s12),
            Text(
              _me(lang, 'streakNote'),
              style: AppType.caption.copyWith(color: muted),
            ),
            if (best != null) ...[
              const SizedBox(height: AppSpacing.s12),
              Text(
                storyDigits(
                  _me(lang, 'bestLine').replaceAll(
                    '{score}',
                    '${best.score} / ${best.total}',
                  ),
                  lang,
                ),
                style: AppType.body.copyWith(
                    color: AppColors.inkFor(Theme.of(context).brightness)),
              ),
            ],
            const SizedBox(height: AppSpacing.s12),
            Divider(height: 1, color: AppColors.hairlineFor(brightness)),
            for (final r in state.quizHistory.take(5))
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.s12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${r.mode == 'practice' ? t('practiceQuiz') : t('editionQuiz')} • ${formatEditionDate(r.editionDate, lang)}',
                        style: AppType.body.copyWith(
                            color:
                                AppColors.inkFor(Theme.of(context).brightness)),
                      ),
                    ),
                    Text(
                      storyDigits('${r.score} / ${r.total}', lang),
                      style: AppType.bodyStrong.copyWith(
                          color:
                              AppColors.inkFor(Theme.of(context).brightness)),
                    ),
                  ],
                ),
              ),
          ] else ...[
            const SizedBox(height: AppSpacing.s8),
            Text(
              t('noHistory'),
              style: AppType.body.copyWith(color: muted),
            ),
          ],
        ],
      ),
    );
  }
}

/// Phase 5: new-edition downloads. The index.json URL defaults to
/// Rudro's public GitHub Pages host (see
/// [EditionDownloadService.defaultIndexUrl]) and is shown in the
/// field; a URL saved here overrides it, and clearing the field
/// restores the default. The "check" button downloads any newer
/// edition (validated first, bundled editions always the fallback).
/// Every text has an explicit colour in both themes, and the hint
/// is Bengali — no Latin text renders here while the default URL
/// is in use beyond the URL itself.
/// Low-data + morning-notification toggles (auto-sync, 2026-12-21).
/// Bengali-first copy; English chrome follows the UI language.
/// Low-data on: banner images wait for a tap, automatic sync only
/// notifies (manual/cold-start downloads unchanged). Morning check
/// on: the native ~08:15 job notifies only if a newer edition
/// truly exists; some phones delay background checks — stated
/// honestly, never an exemption nag.
class _SyncSettingsRows extends StatefulWidget {
  final AppState state;
  const _SyncSettingsRows({required this.state});

  @override
  State<_SyncSettingsRows> createState() => _SyncSettingsRowsState();
}

class _SyncSettingsRowsState extends State<_SyncSettingsRows> {
  bool? _morningEnabled;

  @override
  void initState() {
    super.initState();
    LowDataService.instance.init();
    MorningCheckService.instance.isEnabled().then((v) {
      if (mounted) setState(() => _morningEnabled = v);
    });
  }

  String? get _newestHeld => widget.state.editions.isEmpty
      ? null
      : widget.state.editions
          .map((e) => e.date)
          .reduce((a, b) => a.compareTo(b) > 0 ? a : b);

  @override
  Widget build(BuildContext context) {
    final bn = widget.state.lang == 'bn';
    final brightness = Theme.of(context).brightness;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ValueListenableBuilder<bool>(
          valueListenable: LowDataService.instance.notifier,
          builder: (context, lowData, _) => _SettingRow(
            title: bn ? 'কম ডেটা মোড' : 'Low-data mode',
            note: bn
                ? 'চালু থাকলে খবরের ছবি নিজে থেকে লোড হবে না (ট্যাপ করলে লোড হবে), '
                    'আর নতুন সংস্করণ নিজে থেকে ডাউনলোড না হয়ে শুধু খবর আসবে। '
                    'নিজে রিফ্রেশ করলে আগের মতোই ডাউনলোড হবে।'
                : 'Banner images wait for your tap, and a new edition '
                    'only notifies instead of auto-downloading. '
                    'Pull-to-refresh still downloads as before.',
            child: Switch(
              key: const ValueKey('low-data-toggle'),
              value: lowData,
              onChanged: (v) async {
                await LowDataService.instance.setLowData(v);
                // Mirror into the native morning job.
                await MorningCheckService.instance
                    .arm(newestHeldDate: _newestHeld);
              },
            ),
          ),
        ),
        Divider(
            height: AppSpacing.s32,
            color: AppColors.hairlineFor(brightness)),
        _SettingRow(
          title: bn ? 'সকালে নতুন সংস্করণের খবর' : 'Morning new-edition notice',
          note: bn
              ? 'সকাল সোয়া আটটার দিকে নতুন সংস্করণ সত্যিই এসেছে কিনা দেখে '
                  'তবেই জানানো হবে। কিছু ফোন ব্যাকগ্রাউন্ডের কাজ দেরি করে '
                  'দেয় — তখন অ্যাপ খুললেই নতুন সংস্করণ চলে আসবে।'
              : 'Around 08:15 the app checks whether a new edition '
                  'truly exists and only then notifies. Some phones '
                  'delay background checks; opening the app always '
                  'syncs at once.',
          child: Switch(
            key: const ValueKey('morning-check-toggle'),
            value: _morningEnabled ?? true,
            onChanged: (v) async {
              setState(() => _morningEnabled = v);
              await MorningCheckService.instance
                  .setEnabled(v, newestHeldDate: _newestHeld);
            },
          ),
        ),
      ],
    );
  }
}

class _DownloadCard extends StatefulWidget {
  final AppState state;

  const _DownloadCard({required this.state});

  @override
  State<_DownloadCard> createState() => _DownloadCardState();
}

class _DownloadCardState extends State<_DownloadCard> {
  final _controller = TextEditingController();
  String _statusKey = 'downloadNotSet';
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _loadUrl();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadUrl() async {
    final stored = await EditionDownloadService.getStoredIndexUrl();
    final url = await EditionDownloadService.getEffectiveIndexUrl();
    if (!mounted) return;
    // The field always shows the EFFECTIVE URL — the default Pages
    // URL when nothing is stored — so Rudro can see it and change it.
    _controller.text = url;
    setState(() {
      _statusKey = stored.isEmpty ? 'downloadDefault' : 'downloadSet';
    });
  }

  Future<void> _save() async {
    final url = _controller.text.trim();
    await EditionDownloadService.setStoredIndexUrl(url);
    if (!mounted) return;
    // Clearing the field restores the default: show it again.
    if (url.isEmpty) {
      _controller.text = await EditionDownloadService.getEffectiveIndexUrl();
    }
    setState(() {
      _statusKey = url.isEmpty ? 'downloadDefault' : 'downloadSaved';
    });
  }

  Future<void> _check() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _statusKey = 'downloadChecking';
    });
    final result = await editionSyncCoordinator(widget.state)
            .sync(reason: SyncReason.manualProfile) ??
        await refreshEditions(widget.state);
    if (!mounted) return;
    setState(() {
      _checking = false;
      if (result.notConfigured) {
        _statusKey = 'downloadNotSet';
      } else if (result.error != null) {
        _statusKey = 'downloadFailed';
      } else if (result.downloaded.isNotEmpty) {
        _statusKey = 'downloadFound';
      } else {
        _statusKey = 'downloadNone';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.state.t;
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t('downloadHint'),
          style: AppType.body.copyWith(color: secondary),
        ),
        const SizedBox(height: AppSpacing.s12),
        TextField(
          controller: _controller,
          key: const ValueKey('download-url-field'),
          keyboardType: TextInputType.url,
          style: AppType.body.copyWith(color: ink),
          decoration: InputDecoration(
            labelText: t('downloadUrlLabel'),
            labelStyle: TextStyle(color: secondary),
            hintText: t('downloadUrlLabel'),
            hintStyle: TextStyle(color: secondary),
          ),
        ),
        const SizedBox(height: AppSpacing.s12),
        // Stacked, not side by side: at half width the "check"
        // label truncates with an ellipsis (§13.1 — a button label
        // is never cut off). Full width each, one primary.
        SizedBox(
          width: double.infinity,
          child: NirjasButton(
            label: t('downloadSave'),
            onPressed: _save,
          ),
        ),
        const SizedBox(height: AppSpacing.s12),
        SizedBox(
          width: double.infinity,
          child: NirjasButton(
            label: t('downloadCheck'),
            variant: NirjasButtonVariant.secondary,
            onPressed: _checking ? null : _check,
          ),
        ),
        if (_checking) ...[
          const SizedBox(height: AppSpacing.s12),
          const SizedBox(
            height: 4,
            child: LinearProgressIndicator(),
          ),
        ],
        const SizedBox(height: AppSpacing.s12),
        Row(
          children: [
            Icon(
              _statusKey == 'downloadFound'
                  ? Icons.check_circle
                  : _statusKey == 'downloadFailed'
                      ? Icons.cloud_off
                      : Icons.cloud_download_outlined,
              // Success / failure carry colour AND a different icon.
              color: _statusKey == 'downloadFound'
                  ? AppColors.successFor(brightness)
                  : _statusKey == 'downloadFailed'
                      ? AppColors.errorFor(brightness)
                      : secondary,
            ),
            const SizedBox(width: AppSpacing.s8),
            Expanded(
              child: Text(
                t(_statusKey),
                style: AppType.body.copyWith(color: ink),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// UI Directions §7 — Knowledge Garden: four measures as a calm
/// illustrated garden plus a compact numeric view for serious
/// learners. The garden rewards consistency (the streak is shown in
/// the card above) without feeling like a children's game: four
/// plants in ink on the surface, a restrained accent blossom only
/// where a measure is strong. All four numbers are real, from
/// [AppState] — nothing is invented:
/// * coverage — stories marked read / all stories in loaded editions;
/// * connections — knowledge-map branches opened (counter);
/// * vocabulary — words retained at Leaf/Flower growth stage;
/// * quiz confidence — Know-correct % from recorded confidences.
/// Targets for the plant heights (20 branches, 20 retained words)
/// are display scaling only and are labelled as such in the numeric
/// view; the numbers themselves are exact.
class _KnowledgeGardenCard extends StatelessWidget {
  final AppState state;

  const _KnowledgeGardenCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final accent = AppColors.accentFor(brightness);
    final totalStories =
        state.editions.fold<int>(0, (n, e) => n + e.stories.length);
    final readCount = state.readStories.length;
    final coverage = totalStories == 0 ? 0.0 : readCount / totalStories;
    final connections = state.mapBranchesOpened;
    final connectionFrac = (connections / 20).clamp(0.0, 1.0);
    final retained = state.retainedWordCount;
    final vocabFrac = (retained / 20).clamp(0.0, 1.0);
    final know = state.confidenceSummary;
    final confidenceFrac =
        know.knowTotal == 0 ? 0.0 : state.knowCorrectPercent / 100;
    final fractions = [coverage, connectionFrac, vocabFrac, confidenceFrac];
    final rows = [
      (
        label: state.t('gardenCoverage'),
        value: storyDigits(
            state
                .t('gardenCoverageValue')
                .replaceAll('{read}', '$readCount')
                .replaceAll('{total}', '$totalStories'),
            state.lang),
      ),
      (
        label: state.t('gardenConnections'),
        value: storyDigits(
            state.t('gardenConnectionsValue').replaceAll('{n}', '$connections'),
            state.lang),
      ),
      (
        label: state.t('gardenRetained'),
        value: storyDigits(
            state.t('gardenRetainedValue').replaceAll('{n}', '$retained'),
            state.lang),
      ),
      (
        label: state.t('gardenConfidence'),
        value: storyDigits(
          '${state.t('confKnowCorrect')} ${state.knowCorrectPercent}% '
          '(${know.knowCorrect} / ${know.knowTotal})',
          state.lang,
        ),
      ),
    ];
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 110,
            width: double.infinity,
            child: CustomPaint(
              painter: _GardenPainter(fractions, ink: ink, blossom: accent),
            ),
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(
            _me(state.lang, 'gardenCaption'),
            style: AppType.caption.copyWith(
              color: AppColors.secondaryFor(brightness),
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
          Divider(height: 1, color: AppColors.hairlineFor(brightness)),
          for (final row in rows) ...[
            const SizedBox(height: AppSpacing.s12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    row.label,
                    style: AppType.body.copyWith(
                        color: AppColors.inkFor(Theme.of(context).brightness)),
                  ),
                ),
                const SizedBox(width: AppSpacing.s12),
                Text(
                  row.value,
                  style: AppType.bodyStrong.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness)),
                  textAlign: TextAlign.right,
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.s4),
        ],
      ),
    );
  }
}

/// Four plants on one ground line. Each plant's stem height follows
/// its measure (0 to a seed dot, 1 to full height); leaves appear
/// from 0.25 up, an accent blossom from 0.6 up. Ink stems on the
/// surface, one accent blossom where a measure is strong.
class _GardenPainter extends CustomPainter {
  final List<double> fractions;
  final Color ink;
  final Color blossom;

  const _GardenPainter(this.fractions,
      {required this.ink, required this.blossom});

  @override
  void paint(Canvas canvas, Size size) {
    final groundPaint = Paint()
      ..color = ink
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    final stemPaint = Paint()
      ..color = ink
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final leafPaint = Paint()
      ..color = ink
      ..style = PaintingStyle.fill;
    final blossomPaint = Paint()
      ..color = blossom
      ..style = PaintingStyle.fill;
    final groundY = size.height - 8;
    canvas.drawLine(
      Offset(4, groundY),
      Offset(size.width - 4, groundY),
      groundPaint,
    );
    for (var i = 0; i < 4 && i < fractions.length; i++) {
      final frac = fractions[i].clamp(0.0, 1.0);
      final cx = size.width * (0.125 + 0.25 * i);
      if (frac <= 0.02) {
        canvas.drawCircle(Offset(cx, groundY - 3), 2.5, leafPaint);
        continue;
      }
      final stemTop = groundY - 12 - 52 * frac;
      canvas.drawLine(Offset(cx, groundY), Offset(cx, stemTop), stemPaint);
      if (frac >= 0.25) {
        _leaf(canvas, leafPaint, Offset(cx, stemTop + 14), -1);
      }
      if (frac >= 0.45) {
        _leaf(canvas, leafPaint, Offset(cx, stemTop + 22), 1);
      }
      if (frac >= 0.6) {
        canvas.drawCircle(Offset(cx, stemTop - 2), 5, blossomPaint);
      }
    }
  }

  void _leaf(Canvas canvas, Paint paint, Offset at, int side) {
    final path = Path()
      ..moveTo(at.dx, at.dy)
      ..quadraticBezierTo(
        at.dx + 9 * side,
        at.dy - 5,
        at.dx + 3 * side,
        at.dy - 10,
      )
      ..quadraticBezierTo(at.dx + 1 * side, at.dy - 3, at.dx, at.dy)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_GardenPainter old) =>
      old.fractions.toString() != fractions.toString() ||
      old.ink != ink ||
      old.blossom != blossom;
}

/// ADDENDUM Worker 6 — readiness by durable mastery, NOT by
/// activity or streak. Built on Worker 3's Knowledge Garden (above)
/// and its [ConfidenceSummaryCard] (reused below, not rebuilt):
/// * readiness % — marks-weighted mean of per-topic mastery over
///   attempted topics only, with coverage (how many of the paper's
///   marks have been tested at all) beside it;
/// * weakest high-value topic — lowest mastery, ties by more marks;
/// * per-subject mastery bars (accuracy x recency; untested topics
///   say "not yet tested", never 0%);
/// * delayed retention — 1 / 7 / 30-day check results;
/// * accuracy vs confidence — Worker 3's confidence summary;
/// * weak topics + one next best action.
/// Weights come from assets/syllabus-weights.json via
/// [AppState.activeSyllabusWeights] — never hard-coded; the table
/// label (50th general / 51st special) is shown, with a fallback
/// note when the bank track falls back to the 50th table.
class _ReadinessCard extends StatelessWidget {
  final AppState state;

  const _ReadinessCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final lang = state.lang;
    final muted = AppColors.secondaryFor(brightness);
    final hairline = AppColors.hairlineFor(brightness);
    final readiness = state.readinessScore;
    final coverage = state.readinessCoverage;
    final rows = state.topicMastery();
    final weakest = state.weakestHighValueTopic;
    final retention = state.retentionSummary;
    final label = state.weightsLabel;
    final fallback = state.weightsFallbackNote;
    final trackLabel = switch (state.examTrack) {
      'bcs-51st-special' => _me(lang, 'trackSpecial'),
      'bank' => _me(lang, 'trackBank'),
      _ => _me(lang, 'trackBcs'),
    };
    final weakRows = rows.where((r) => r.mastery != null).toList()
      ..sort((a, b) => a.mastery!.compareTo(b.mastery!));
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _me(lang, 'readinessTrack').replaceAll('{track}', trackLabel),
            style: AppType.body.copyWith(color: muted),
          ),
          if (label.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s4),
            Text(
              _me(lang, 'weightsPrefix').replaceAll('{label}', label),
              style: AppType.body.copyWith(color: muted),
            ),
          ],
          if (fallback != null) ...[
            const SizedBox(height: AppSpacing.s4),
            Text(
              fallback,
              style: AppType.caption.copyWith(color: muted),
            ),
          ],
          const SizedBox(height: AppSpacing.s16),
          if (readiness == null) ...[
            Text(
              _me(lang, 'readinessEmpty'),
              style: AppType.body.copyWith(color: muted),
            ),
          ] else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  storyDigits('${readiness.round()}%', lang),
                  style: AppType.displayM.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness)),
                ),
                const SizedBox(width: AppSpacing.s8),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                    child: Text(
                      _me(lang, 'readinessCaption'),
                      style: AppType.body.copyWith(
                          color:
                              AppColors.inkFor(Theme.of(context).brightness)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              storyDigits(
                _me(lang, 'readinessCoverage')
                    .replaceAll('{covered}', coverage.covered.toString())
                    .replaceAll('{total}', coverage.total.toString()),
                lang,
              ),
              style: AppType.body.copyWith(color: muted),
            ),
            if (weakest != null) ...[
              const SizedBox(height: AppSpacing.s12),
              Text(
                storyDigits(
                  state
                      .t('readinessWeakest')
                      .replaceAll('{name}', weakest.nameBn)
                      .replaceAll('{marks}', '${weakest.marks}'),
                  lang,
                ),
                style: AppType.bodyStrong.copyWith(
                    color: AppColors.inkFor(Theme.of(context).brightness)),
              ),
            ],
          ],
          const SizedBox(height: AppSpacing.s16),
          Divider(height: 1, color: hairline),
          const SizedBox(height: AppSpacing.s12),
          Text(state.t('readinessTitle'),
              style: AppType.title.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness))),
          const SizedBox(height: AppSpacing.s12),
          for (final row in rows) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${row.nameBn} (${storyDigits('${row.marks}', lang)} ${state.t('marksUnit')})',
                    style: AppType.body.copyWith(
                        color: AppColors.inkFor(Theme.of(context).brightness)),
                  ),
                ),
                Text(
                  row.mastery == null
                      ? state.t('notTested')
                      : storyDigits(
                          '${state.t('correctShort')} ${row.accuracy!.round()}%',
                          lang,
                        ),
                  style: AppType.bodyStrong.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness)),
                  textAlign: TextAlign.right,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s4),
            NirjasProgressBar(
              fraction: (row.mastery ?? 0) / 100,
              // No label when untested: a 0% would claim a tested 0,
              // and the row already says "not yet tested".
              label: row.mastery == null
                  ? ''
                  : storyDigits('${row.mastery!.round()}%', lang),
            ),
            const SizedBox(height: AppSpacing.s12),
          ],
          Divider(height: 1, color: hairline),
          const SizedBox(height: AppSpacing.s12),
          Text(state.t('retentionTitle'),
              style: AppType.title.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness))),
          const SizedBox(height: AppSpacing.s12),
          _RetentionRow(
            label: state.t('retentionAfter1'),
            correct: retention.c1,
            total: retention.t1,
            lang: lang,
          ),
          _RetentionRow(
            label: state.t('retentionAfter7'),
            correct: retention.c7,
            total: retention.t7,
            lang: lang,
          ),
          _RetentionRow(
            label: state.t('retentionAfter30'),
            correct: retention.c30,
            total: retention.t30,
            lang: lang,
          ),
          Text(
            state.t('retentionNote'),
            style: AppType.caption.copyWith(color: muted),
          ),
          const SizedBox(height: AppSpacing.s16),
          Divider(height: 1, color: hairline),
          const SizedBox(height: AppSpacing.s12),
          ConfidenceSummaryCard(state: state),
          if (weakRows.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s16),
            Divider(height: 1, color: hairline),
            const SizedBox(height: AppSpacing.s12),
            Text(state.t('weakSubjectsTitle'),
                style: AppType.title.copyWith(
                    color: AppColors.inkFor(Theme.of(context).brightness))),
            const SizedBox(height: AppSpacing.s8),
            for (final row in weakRows.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s4),
                child: Text(
                  storyDigits(
                    '${row.nameBn} • ${state.t('correctShort')} ${row.accuracy!.round()}% '
                    '(${row.correct} / ${row.attempted})',
                    lang,
                  ),
                  style: AppType.body.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness)),
                ),
              ),
          ],
          const SizedBox(height: AppSpacing.s16),
          Divider(height: 1, color: hairline),
          const SizedBox(height: AppSpacing.s12),
          Text(
            '${state.t('nextBestStep')}${state.nextBestAction}',
            style: AppType.bodyStrong.copyWith(
                color: AppColors.inkFor(Theme.of(context).brightness)),
          ),
        ],
      ),
    );
  }
}

class _RetentionRow extends StatelessWidget {
  final String label;
  final int correct;
  final int total;
  final String lang;

  const _RetentionRow({
    required this.label,
    required this.correct,
    required this.total,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s8),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: AppType.body.copyWith(
                    color: AppColors.inkFor(Theme.of(context).brightness))),
          ),
          Text(
            total == 0
                ? stringsFor(lang)['retentionNotYet'] ?? 'Not yet'
                : storyDigits(
                    '$correct / $total • ${(correct / total * 100).round()}%',
                    lang,
                  ),
            style: AppType.bodyStrong.copyWith(
                color: AppColors.inkFor(Theme.of(context).brightness)),
          ),
        ],
      ),
    );
  }
}

/// The 7-day tracker: how many of the last 7 editions were correct.
/// Done days are accent dots with a check; open days are outlined.
/// The label wraps instead of pushing the dots off-screen (§13.1).
class _TrackerCard extends StatelessWidget {
  final AppState state;

  const _TrackerCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final t = state.t;
    final brightness = Theme.of(context).brightness;
    final dark = brightness == Brightness.dark;
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  storyDigits(
                    '${t('correctEditions')}: ${state.correctConsecutive}${t('of7')}',
                    state.lang,
                  ),
                  style: AppType.bodyStrong.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness)),
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              Row(
                children: List.generate(7, (i) {
                  final done = i < state.correctConsecutive;
                  return Padding(
                    padding: EdgeInsets.only(
                      left: i == 0 ? 0 : 3,
                    ),
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: AppShapes.dot,
                        color: done ? AppColors.accentFor(brightness) : null,
                        border: done
                            ? null
                            : Border.all(
                                color: dark
                                    ? AppColors.darkHairline
                                    : AppColors.hairline,
                                width: 2,
                              ),
                      ),
                      child: done
                          ? Icon(
                              Icons.check,
                              size: 14,
                              color: AppColors.onAccentFor(brightness),
                            )
                          : null,
                    ),
                  );
                }),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            t('trackerBody'),
            style: AppType.body.copyWith(
              color: AppColors.secondaryFor(brightness),
            ),
          ),
        ],
      ),
    );
  }
}
