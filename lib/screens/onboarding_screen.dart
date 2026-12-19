/// Onboarding (screen 2) + Goal Pick (screen 3), guide §9.1.
///
/// Three steps, one per screen: language (two big Block buttons),
/// goal (BCS, Bank, Current Affairs as selectable Blocks), track
/// (BCS General or 51st Special, Bank). One accent primary button
/// at the bottom of each step. The teal poster art is replaced by
/// the typographic cover ([NirjasWordmarkCover]): the wordmark
/// নির্যাস as a black sticker on a sand block. Copy: one sentence
/// per screen.
///
/// The Goal Pick screen holds steps 2 and 3 internally (goal, then
/// track) because main.dart wires Onboarding → Goal Pick → Home and
/// only these files are in this group's scope: the step changes
/// inside GoalPickScreen, the entry points and the finish contract
/// (setUserGoal + saveExamTrack + setOnboardingDone + onDone) are
/// unchanged. Current Affairs has no track step and finishes from
/// step 2, as before. No sign-in, no phone number, no account step.
library;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import 'splash_screen.dart' show NirjasWordmarkCover;

/// The reader's exam track, chosen at Goal Pick and persisted under
/// this key in SharedPreferences (AppState has no setter for it, so
/// the onboarding screen persists it directly; Worker 6 / Exam Desk
/// read it with [loadExamTrack]).
/// Values:
/// * 'bcs-general' — BCS (general): the 50th BCS preliminary weights
///   (track 'general' in assets/syllabus-weights.json).
/// * 'bcs-51st-special' — BCS 51st special (medical/dental): its own
///   51st weights table (track 'special-medical-dental'), never the
///   general table.
/// * 'bank' — Bank track: no BCS weights table; bank profiles instead.
/// A reader of the stored value uses it to pick which syllabus table
/// the app shows; the weights file is keyed by its `track` field.
const String examTrackKey = 'exam_track';

const String examTrackBcsGeneral = 'bcs-general';
const String examTrackBcs51stSpecial = 'bcs-51st-special';
const String examTrackBank = 'bank';

Future<String> loadExamTrack() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(examTrackKey) ?? examTrackBcsGeneral;
  } catch (_) {
    return examTrackBcsGeneral;
  }
}

Future<void> saveExamTrack(String track) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(examTrackKey, track);
}

/// One-sentence copy per step (§9.1, §12: no exclamation marks, no
/// em dashes). The central strings table keeps the longer notes
/// (obIntro, obGoalNote, obTrackNote, obBankNote); they are not
/// shown here because a step carries one sentence only.
const Map<String, Map<String, String>> _obCopy = {
  'en': {
    'step1': 'Exam preparation from the news you read every day.',
    'bankStep': 'Bank track: prepare from each post’s circular.',
    'continue': 'Continue',
    'start': 'Start',
  },
  'bn': {
    'step1': 'প্রতিদিনের খবর থেকে পরীক্ষার প্রস্তুতি।',
    'bankStep':
        'ব্যাংক ট্র্যাক: প্রতিটি পদের বিজ্ঞপ্তি অনুযায়ী প্রস্তুতি নিন।',
    'continue': 'এগিয়ে যান',
    'start': 'শুরু করুন',
  },
};

String _ob(String lang, String key) =>
    _obCopy[lang]?[key] ?? _obCopy['en']![key]!;

/// Three-step progress dots: the active step is an accent pill,
/// the rest are hairline dots. Only the step changes, never the
/// layout, so the dots never shift.
class _StepDots extends StatelessWidget {
  final int current;

  const _StepDots({required this.current});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Semantics(
      label: '${current + 1} / 3',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.s8),
            Container(
              width: i == current ? 24 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i == current
                    ? AppColors.accentFor(brightness)
                    : AppColors.hairlineFor(brightness),
                borderRadius: const BorderRadius.all(
                  Radius.circular(AppRadii.pill),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One selectable Block option: title, one-line caption, a leading
/// outline icon and a check when selected, so selection is never
/// colour-only. Tappable across the whole block (48 dp minimum).
class _OptionBlock extends StatelessWidget {
  final String title;
  final String caption;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _OptionBlock({
    required this.title,
    required this.caption,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    return Semantics(
      button: true,
      selected: selected,
      child: NirjasBlock(
        fill: selected ? NirjasFill.sand : NirjasFill.surface,
        onTap: onTap,
        child: Row(
          children: [
            Icon(icon, color: ink),
            const SizedBox(width: AppSpacing.s16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppType.title.copyWith(color: ink),
                  ),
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
            if (selected) ...[
              const SizedBox(width: AppSpacing.s12),
              Icon(Icons.check, color: ink),
            ],
          ],
        ),
      ),
    );
  }
}

class OnboardingScreen extends StatelessWidget {
  final AppState state;
  final VoidCallback onNext;

  const OnboardingScreen(
      {super.key, required this.state, required this.onNext});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final lang = state.lang;
    return Scaffold(
      backgroundColor: AppColors.groundFor(brightness),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: AppSpacing.s16),
              const NirjasWordmarkCover(),
              const SizedBox(height: AppSpacing.s24),
              const Center(child: _StepDots(current: 0)),
              const SizedBox(height: AppSpacing.s24),
              Text(
                _ob(lang, 'step1'),
                style: AppType.title.copyWith(
                    color: AppColors.inkFor(Theme.of(context).brightness)),
              ),
              const SizedBox(height: AppSpacing.s24),
              // Language picker: English first and pre-selected —
              // English is the app default (Rudro, 2026-11-26). The
              // choice is saved at once, so the rest of onboarding
              // (and the app after it) renders in the picked language.
              // The same toggle also lives in Settings (Profile).
              _OptionBlock(
                title: 'English',
                caption: 'ইংরেজি',
                icon: Icons.language_outlined,
                selected: lang == 'en',
                onTap: () => state.setLang('en'),
              ),
              const SizedBox(height: AppSpacing.s12),
              _OptionBlock(
                title: 'বাংলা',
                caption: 'Bengali',
                icon: Icons.language_outlined,
                selected: lang == 'bn',
                onTap: () => state.setLang('bn'),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: NirjasButton(
                  label: _ob(lang, 'continue'),
                  onPressed: onNext,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GoalOption {
  final String id;
  final String titleBn;
  final String titleEn;
  final String subtitleBn;
  final String subtitleEn;
  final IconData icon;

  const GoalOption({
    required this.id,
    required this.titleBn,
    required this.titleEn,
    required this.subtitleBn,
    required this.subtitleEn,
    required this.icon,
  });

  String title(String lang) => lang == 'en' ? titleEn : titleBn;
  String subtitle(String lang) => lang == 'en' ? subtitleEn : subtitleBn;
}

const List<GoalOption> goalOptions = [
  GoalOption(
    id: 'bcs',
    titleBn: 'BCS প্রস্তুতি',
    titleEn: 'BCS Preparation',
    subtitleBn: 'সাধারণ ও লিখিত',
    subtitleEn: 'General & written',
    icon: Icons.school_outlined,
  ),
  GoalOption(
    id: 'bank',
    titleBn: 'ব্যাংক প্রস্তুতি',
    titleEn: 'Bank Preparation',
    subtitleBn: 'প্রিলিমিনারি ও লিখিত',
    subtitleEn: 'Preliminary & written',
    icon: Icons.account_balance_outlined,
  ),
  GoalOption(
    id: 'current',
    titleBn: 'সাম্প্রতিক বিষয়',
    titleEn: 'Current Affairs',
    subtitleBn: 'দেশ-বিদেশের খবর',
    subtitleEn: 'News from home & abroad',
    icon: Icons.public_outlined,
  ),
];

class GoalPickScreen extends StatefulWidget {
  final AppState state;
  final VoidCallback onDone;

  const GoalPickScreen({super.key, required this.state, required this.onDone});

  @override
  State<GoalPickScreen> createState() => _GoalPickScreenState();
}

class _GoalPickScreenState extends State<GoalPickScreen> {
  String _selected = 'bcs';

  /// Exam track within the chosen goal. Shown as a sub-choice when
  /// the goal is BCS (general vs 51st special, medical/dental);
  /// forced to 'bank' when the goal is Bank. No sign-in, no phone
  /// number, no account step — the track is a local preference only.
  String _track = examTrackBcsGeneral;

  /// Internal step: 0 = goal, 1 = track (§9.1: one step per screen).
  int _step = 0;

  @override
  void initState() {
    super.initState();
    _selected = widget.state.userGoal ?? 'bcs';
    _track = _selected == 'bank' ? examTrackBank : examTrackBcsGeneral;
    loadExamTrack().then((stored) {
      if (!mounted) return;
      setState(() {
        _track = _selected == 'bank'
            ? examTrackBank
            : (stored == examTrackBcs51stSpecial
                ? examTrackBcs51stSpecial
                : examTrackBcsGeneral);
      });
    });
  }

  Future<void> _finish() async {
    await widget.state.setUserGoal(_selected);
    await saveExamTrack(
      _selected == 'bank' ? examTrackBank : _track,
    );
    await widget.state.setOnboardingDone();
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final lang = widget.state.lang;
    final isTrackStep = _step == 1;
    return Scaffold(
      backgroundColor: AppColors.groundFor(brightness),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: AppSpacing.s16),
              Center(child: _StepDots(current: isTrackStep ? 2 : 1)),
              const SizedBox(height: AppSpacing.s24),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!isTrackStep) ...[
                        Text(
                          widget.state.t('obGoalTitle'),
                          style: AppType.title.copyWith(
                              color: AppColors.inkFor(
                                  Theme.of(context).brightness)),
                        ),
                        const SizedBox(height: AppSpacing.s24),
                        for (final option in goalOptions) ...[
                          _OptionBlock(
                            title: option.title(lang),
                            caption: option.subtitle(lang),
                            icon: option.icon,
                            selected: _selected == option.id,
                            onTap: () => setState(() => _selected = option.id),
                          ),
                          const SizedBox(height: AppSpacing.s12),
                        ],
                      ] else if (_selected == 'bcs') ...[
                        Text(
                          widget.state.t('obTrackTitle'),
                          style: AppType.title.copyWith(
                              color: AppColors.inkFor(
                                  Theme.of(context).brightness)),
                        ),
                        const SizedBox(height: AppSpacing.s24),
                        for (final track in [
                          (
                            id: examTrackBcsGeneral,
                            title: widget.state.t('obTrackGeneral'),
                            subtitle: widget.state.t('obTrackGeneralSub'),
                          ),
                          (
                            id: examTrackBcs51stSpecial,
                            title: widget.state.t('obTrackSpecial'),
                            subtitle: widget.state.t('obTrackSpecialSub'),
                          ),
                        ]) ...[
                          _OptionBlock(
                            title: track.title,
                            // The central table writes this subtitle
                            // with an em dash (§12 bans it in UI copy);
                            // the words are unchanged, the dash renders
                            // as a comma.
                            caption: track.subtitle.replaceAll(' — ', ', '),
                            icon: Icons.route_outlined,
                            selected: _track == track.id,
                            onTap: () => setState(() => _track = track.id),
                          ),
                          const SizedBox(height: AppSpacing.s12),
                        ],
                      ] else ...[
                        // Bank has no track choice: one sentence, then
                        // the finish button below.
                        Text(
                          _ob(lang, 'bankStep'),
                          style: AppType.title.copyWith(
                              color: AppColors.inkFor(
                                  Theme.of(context).brightness)),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              SizedBox(
                width: double.infinity,
                child: NirjasButton(
                  label:
                      isTrackStep ? _ob(lang, 'start') : _ob(lang, 'continue'),
                  onPressed: () {
                    if (isTrackStep) {
                      _finish();
                    } else if (_selected == 'current') {
                      _finish();
                    } else {
                      setState(() => _step = 1);
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
