/// BCS & Bank Challenge (screen 17): Challenge mode on the selected
/// edition's real 25 MCQs, in order, with a question counter and a
/// timer display. The timer is UI-only (elapsed time, no scoring
/// change, no time limit). Score at the end; each question links to
/// the standalone Explanation screen (screen 18). No leaderboard.
/// Board questions are sample only and are NOT used — the challenge
/// uses real MCQs.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../data/quiz_option_validity.dart';
import '../data/strings.dart';
import '../models.dart';
import '../services/ui_config_service.dart';
import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/nirjas_header.dart';
import 'explanation_screen.dart';

/// Screen chrome in the UI language (§5). The verdict words drop
/// the central table's exclamation marks (§12).
const Map<String, Map<String, String>> _chCopy = {
  'en': {
    'title': 'BCS and Bank Challenge',
    'result': 'Result',
    'modeBcs': 'BCS Challenge',
    'modeCase': 'Case Challenge',
    'caseEmptyTitle': 'Case challenges have not arrived yet',
    'caseEmptyBody':
        'Case challenges arrive with an enriched edition. They are built from real news situations, so no invented question is shown here.',
    'caseTitle': 'Case Challenge',
    'caseCount': ' situations, from real news',
    'caseIntro':
        'Read one recent situation, choose the best response. Then the related facts and sources appear.',
    'caseStart': 'Start the case challenge',
    'situation': 'Situation',
    'facts': 'Related facts',
    'source': 'Source',
    'timerNote': 'Time is only shown. It has no effect on the score.',
    'challengeNote':
        'The challenge uses the edition’s real questions, in order. The explanation for a wrong answer follows each question.',
    'verdictGood': 'Good',
    'verdictRetry': 'Keep going',
    'seeExplanation': 'See explanation',
    'elapsed': 'Time',
  },
  'bn': {
    'title': 'BCS ও ব্যাংক চ্যালেঞ্জ',
    'result': 'ফলাফল',
    'modeBcs': 'BCS চ্যালেঞ্জ',
    'modeCase': 'কেস চ্যালেঞ্জ',
    'caseEmptyTitle': 'কেস চ্যালেঞ্জ এখনো আসেনি',
    'caseEmptyBody':
        'কেস চ্যালেঞ্জ সমৃদ্ধ সংস্করণের সঙ্গে আসবে। আসল খবরের পরিস্থিতি থেকে তৈরি করা হয়, তাই এখানে কোনো বানানো প্রশ্ন দেখানো হয় না।',
    'caseTitle': 'কেস চ্যালেঞ্জ',
    'caseCount': 'টি পরিস্থিতি, আসল খবর থেকে',
    'caseIntro':
        'একটি সাম্প্রতিক পরিস্থিতি পড়ুন, সেরা সাড়াটি বেছে নিন। তারপর সংশ্লিষ্ট তথ্য ও সূত্র দেখা যাবে।',
    'caseStart': 'কেস চ্যালেঞ্জ শুরু করুন',
    'situation': 'পরিস্থিতি',
    'facts': 'সংশ্লিষ্ট তথ্য',
    'source': 'সূত্র',
    'timerNote': 'সময় শুধু দেখানো হয়। নম্বরে কোনো প্রভাব নেই।',
    'challengeNote':
        'চ্যালেঞ্জে সংস্করণের আসল প্রশ্নই আসে, ক্রমানুসারে। ভুল উত্তরের ব্যাখ্যা প্রতিটি প্রশ্নের পরেই দেখা যায়।',
    'verdictGood': 'ভালো',
    'verdictRetry': 'চেষ্টা চালিয়ে যান',
    'seeExplanation': 'ব্যাখ্যা দেখুন',
    'elapsed': 'সময়',
  },
};

String _ch(String lang, String key) =>
    _chCopy[lang]?[key] ?? _chCopy['en']![key]!;

class BcsChallengeScreen extends StatefulWidget {
  final AppState state;

  /// Which mode opens first: 'bcs' (the MCQ challenge) or 'case'
  /// (the case-challenge mode). The Practice hub links straight to
  /// 'case'; the default keeps the existing behaviour.
  final String initialMode;

  const BcsChallengeScreen({
    super.key,
    required this.state,
    this.initialMode = 'bcs',
  });

  @override
  State<BcsChallengeScreen> createState() => _BcsChallengeScreenState();
}

class _BcsChallengeScreenState extends State<BcsChallengeScreen> {
  late String _mode = widget.initialMode == 'case' ? 'case' : 'bcs';

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final lang = state.lang;
    final brightness = Theme.of(context).brightness;
    final edition = state.selectedEdition;
    if (edition == null) {
      return Scaffold(
        backgroundColor: AppColors.groundFor(brightness),
        appBar: NirjasAppBar(title: _ch(lang, 'title')),
        body: SafeArea(
          top: false,
          bottom: true,
          child: NirjasEmptyState(
            sentence: state.t('errorLoading'),
            actionLabel: state.t('retry'),
            onAction: () => Navigator.of(context).maybePop(),
          ),
        ),
      );
    }
    final quiz = state.uiConfig.quizOfDayEnabled ? state.uiConfig : null;
    // §6 case challenges: gathered from every loaded edition.
    // Content comes from real stories only — when no edition
    // carries any yet, the mode shows an honest note, never an
    // invented challenge.
    final challenges = [
      for (final e in state.editions)
        ...e.caseChallenges
            .where((c) => isValidQuizOptions(c.options, c.correctIndex)),
    ];
    return Scaffold(
      backgroundColor: AppColors.groundFor(brightness),
      appBar: NirjasAppBar(title: _ch(lang, 'title')),
      body: SafeArea(
        top: false,
        bottom: true,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            // Mode switch: the existing MCQ challenge, or the new
            // case-challenge mode (§6). Both tabs are quiet buttons;
            // the selected one carries a check, so the choice is
            // never colour-only. The screen's one primary button is
            // the start button below.
            Row(
              children: [
                Expanded(
                  child: NirjasButton(
                    label: _ch(lang, 'modeBcs'),
                    variant: NirjasButtonVariant.quiet,
                    icon: _mode == 'bcs' ? Icons.check : null,
                    onPressed: () => setState(() => _mode = 'bcs'),
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                Expanded(
                  child: NirjasButton(
                    label: _ch(lang, 'modeCase'),
                    variant: NirjasButtonVariant.quiet,
                    icon: _mode == 'case' ? Icons.check : null,
                    onPressed: () => setState(() => _mode = 'case'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s16),
            if (_mode == 'bcs') ...[
              _BcsIntro(quiz: quiz, edition: edition, state: state),
            ] else if (challenges.isEmpty)
              NirjasReadingBlock(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _ch(lang, 'caseEmptyTitle'),
                      style: AppType.title.copyWith(
                          color:
                              AppColors.inkFor(Theme.of(context).brightness)),
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      _ch(lang, 'caseEmptyBody'),
                      textAlign: TextAlign.justify,
                      style: AppType.body.copyWith(
                          color:
                              AppColors.inkFor(Theme.of(context).brightness)),
                    ),
                  ],
                ),
              )
            else ...[
              NirjasBlock(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _ch(lang, 'caseTitle'),
                      style: AppType.title.copyWith(
                          color:
                              AppColors.inkFor(Theme.of(context).brightness)),
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      storyDigits(
                        '${challenges.length}${_ch(lang, 'caseCount')}',
                        lang,
                      ),
                      style: AppType.body.copyWith(
                        color: AppColors.secondaryFor(brightness),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      _ch(lang, 'caseIntro'),
                      textAlign: TextAlign.justify,
                      style: AppType.body.copyWith(
                          color:
                              AppColors.inkFor(Theme.of(context).brightness)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              SizedBox(
                width: double.infinity,
                child: NirjasButton(
                  label: _ch(lang, 'caseStart'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => _CaseChallengeRunner(
                        challenges: challenges,
                        state: state,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The existing BCS-challenge intro card + start button, unchanged.
class _BcsIntro extends StatelessWidget {
  final UiConfig? quiz;
  final Edition edition;
  final AppState state;

  const _BcsIntro({
    required this.quiz,
    required this.edition,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final lang = state.lang;
    final brightness = Theme.of(context).brightness;
    final muted = AppColors.secondaryFor(brightness);
    // Remote-config titles exist in both languages (§5): show the
    // one matching the UI language, not always the Bengali one.
    final quizTitle = lang == 'en' ? quiz?.quizTitleEn : quiz?.quizTitleBn;
    final quizSubtitle =
        lang == 'en' ? quiz?.quizSubtitleEn : quiz?.quizSubtitleBn;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NirjasBlock(
          fill: NirjasFill.sky,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                quiz != null && (quizTitle ?? '').isNotEmpty
                    ? quizTitle!
                    : (lang == 'en' ? 'Today’s challenge' : 'আজকের চ্যালেঞ্জ'),
                style: AppType.title.copyWith(
                    color: AppColors.inkFor(Theme.of(context).brightness)),
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                quiz != null && (quizSubtitle ?? '').isNotEmpty
                    ? quizSubtitle!
                    : storyDigits(
                        '${edition.mcqCount} ${state.t('mcqs')} • ${formatEditionDate(edition.date, lang)}',
                        lang,
                      ),
                style: AppType.body.copyWith(color: muted),
              ),
              const SizedBox(height: AppSpacing.s12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.timer_outlined),
                  const SizedBox(width: AppSpacing.s8),
                  Expanded(
                    child: Text(
                      _ch(lang, 'timerNote'),
                      style: AppType.body.copyWith(
                          color:
                              AppColors.inkFor(Theme.of(context).brightness)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        SizedBox(
          width: double.infinity,
          child: NirjasButton(
            label: state.t('startQuiz'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => _ChallengeRunner(
                  edition: edition,
                  state: state,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s12),
        Text(
          _ch(lang, 'challengeNote'),
          textAlign: TextAlign.justify,
          style: AppType.body.copyWith(color: muted),
        ),
      ],
    );
  }
}

/// UI Directions §6 — Case Challenge runner: one current-affairs
/// situation at a time, four responses to choose from, then the
/// related facts + sources are revealed. Challenges come only from
/// [Edition.caseChallenges] (real stories); an empty list never
/// reaches this screen — the parent shows the honest note instead.
class _CaseChallengeRunner extends StatefulWidget {
  final List<CaseChallenge> challenges;
  final AppState state;

  const _CaseChallengeRunner({
    required this.challenges,
    required this.state,
  });

  @override
  State<_CaseChallengeRunner> createState() => _CaseChallengeRunnerState();
}

class _CaseChallengeRunnerState extends State<_CaseChallengeRunner> {
  int _index = 0;
  int? _picked;
  int _score = 0;
  bool _done = false;

  void _pick(int i) {
    if (_picked != null) return;
    final challenge = widget.challenges[_index];
    setState(() {
      _picked = i;
      if (i == challenge.correctIndex) _score++;
    });
  }

  void _next() {
    setState(() {
      if (_index + 1 < widget.challenges.length) {
        _index++;
        _picked = null;
      } else {
        _done = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final lang = state.lang;
    final brightness = Theme.of(context).brightness;
    if (_done) {
      return Scaffold(
        backgroundColor: AppColors.groundFor(brightness),
        appBar: NirjasAppBar(title: _ch(lang, 'result')),
        body: SafeArea(
          top: false,
          bottom: true,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    storyDigits('$_score / ${widget.challenges.length}', lang),
                    style: AppType.numeral.copyWith(
                        color: AppColors.inkFor(Theme.of(context).brightness)),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    _score * 2 >= widget.challenges.length
                        ? _ch(lang, 'verdictGood')
                        : _ch(lang, 'verdictRetry'),
                    style: AppType.title.copyWith(
                        color: AppColors.inkFor(Theme.of(context).brightness)),
                  ),
                  const SizedBox(height: AppSpacing.s20),
                  SizedBox(
                    width: double.infinity,
                    child: NirjasButton(
                      label: state.t('done'),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final challenge = widget.challenges[_index];
    final muted = AppColors.secondaryFor(brightness);
    return Scaffold(
      backgroundColor: AppColors.groundFor(brightness),
      appBar: NirjasAppBar(
        title: storyDigits(
          '${_ch(lang, 'modeCase')} ${_index + 1} / ${widget.challenges.length}',
          lang,
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            Text(
              _ch(lang, 'situation'),
              style: AppType.label.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness)),
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              challenge.situationBn,
              style: AppType.bodyStrong.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness)),
            ),
            const SizedBox(height: AppSpacing.s16),
            for (var i = 0; i < challenge.options.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s12),
                child: NirjasAnswerOption(
                  letter: String.fromCharCode(65 + i),
                  text: challenge.options[i],
                  state: _picked == null
                      ? NirjasAnswerState.unanswered
                      : i == challenge.correctIndex
                          ? NirjasAnswerState.correct
                          : i == _picked
                              ? NirjasAnswerState.wrong
                              : NirjasAnswerState.unanswered,
                  correctLabel: lang == 'en' ? 'Correct' : 'ঠিক',
                  wrongLabel: lang == 'en' ? 'Wrong' : 'ভুল',
                  onTap: _picked == null ? () => _pick(i) : null,
                ),
              ),
            if (_picked != null) ...[
              const SizedBox(height: AppSpacing.s8),
              NirjasReadingBlock(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (challenge.factsBn.trim().isNotEmpty) ...[
                      Text(
                        _ch(lang, 'facts'),
                        style: AppType.label.copyWith(
                            color:
                                AppColors.inkFor(Theme.of(context).brightness)),
                      ),
                      const SizedBox(height: AppSpacing.s8),
                      Text(
                        challenge.factsBn,
                        style: AppType.body.copyWith(
                            color:
                                AppColors.inkFor(Theme.of(context).brightness)),
                      ),
                    ],
                    if (challenge.sourceName != null &&
                        challenge.sourceName!.trim().isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.s12),
                      Text(
                        '${_ch(lang, 'source')}: ${challenge.sourceName!}',
                        style: AppType.caption.copyWith(color: muted),
                      ),
                    ],
                    if (challenge.sourceUrl != null &&
                        challenge.sourceUrl!.trim().isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.s12),
                      NirjasButton(
                        label: state.t('openSource'),
                        variant: NirjasButtonVariant.quiet,
                        onPressed: () => openExternalUrl(challenge.sourceUrl),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              SizedBox(
                width: double.infinity,
                child: NirjasButton(
                  label: _index + 1 >= widget.challenges.length
                      ? state.t('finish')
                      : state.t('next'),
                  onPressed: _next,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ChallengeRunner extends StatefulWidget {
  final Edition edition;
  final AppState state;

  const _ChallengeRunner({required this.edition, required this.state});

  @override
  State<_ChallengeRunner> createState() => _ChallengeRunnerState();
}

class _ChallengeRunnerState extends State<_ChallengeRunner> {
  late final List<Mcq> _mcqs = widget.edition.mcqs
      .where((m) => isValidQuizOptions(
            [for (final k in m.optionKeys) m.optionIn(widget.state.lang, k)],
            m.optionKeys.indexOf(m.correct),
          ))
      .toList();
  int _index = 0;
  String? _picked;
  int _score = 0;
  bool _done = false;
  late final DateTime _started;
  Timer? _timer;
  Duration _elapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    _started = DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _elapsed = DateTime.now().difference(_started));
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _elapsedText {
    final m = _elapsed.inMinutes;
    final s = _elapsed.inSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  void _next() {
    final mcq = _mcqs[_index];
    if (_picked == mcq.correct) _score++;
    if (_index + 1 >= _mcqs.length) {
      setState(() => _done = true);
      widget.state.recordQuizResult(QuizResult(
        editionDate: widget.edition.date,
        mode: 'edition',
        score: _score,
        total: _mcqs.length,
        timestamp: DateTime.now().toIso8601String(),
      ));
    } else {
      setState(() {
        _index++;
        _picked = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final edition = widget.edition;
    final lang = state.lang;
    final brightness = Theme.of(context).brightness;
    if (_done) {
      return Scaffold(
        backgroundColor: AppColors.groundFor(brightness),
        appBar: NirjasAppBar(title: _ch(lang, 'result')),
        body: SafeArea(
          top: false,
          bottom: true,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    storyDigits('$_score / ${_mcqs.length}', lang),
                    style: AppType.numeral.copyWith(
                        color: AppColors.inkFor(Theme.of(context).brightness)),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    _score * 2 >= _mcqs.length
                        ? _ch(lang, 'verdictGood')
                        : _ch(lang, 'verdictRetry'),
                    style: AppType.title.copyWith(
                        color: AppColors.inkFor(Theme.of(context).brightness)),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    '${_ch(lang, 'elapsed')}: ${storyDigits(_elapsedText, lang)}',
                    style: AppType.body.copyWith(
                        color: AppColors.inkFor(Theme.of(context).brightness)),
                  ),
                  const SizedBox(height: AppSpacing.s20),
                  SizedBox(
                    width: double.infinity,
                    child: NirjasButton(
                      label: state.t('done'),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final mcq = _mcqs[_index];
    return Scaffold(
      backgroundColor: AppColors.groundFor(brightness),
      appBar: NirjasAppBar(
        title: storyDigits(
          '${state.t('questionOf')} ${_index + 1}/${_mcqs.length}',
          lang,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.s16),
            child: Row(
              children: [
                const Icon(Icons.timer_outlined),
                const SizedBox(width: AppSpacing.s4),
                Text(
                  storyDigits(_elapsedText, lang),
                  style: AppType.body.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness)),
                ),
              ],
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: true,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            NirjasProgressBar(
              fraction: (_index + 1) / _mcqs.length,
              label: storyDigits('${_index + 1}/${_mcqs.length}', lang),
            ),
            const SizedBox(height: AppSpacing.s16),
            Text(
              mcq.questionIn(lang),
              style: AppType.displayM.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness)),
            ),
            const SizedBox(height: AppSpacing.s16),
            for (final key in mcq.optionKeys)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s12),
                child: NirjasAnswerOption(
                  letter: key,
                  text: mcq.optionIn(lang, key),
                  state: _picked == key
                      ? NirjasAnswerState.selected
                      : NirjasAnswerState.unanswered,
                  correctLabel: lang == 'en' ? 'Correct' : 'ঠিক',
                  wrongLabel: lang == 'en' ? 'Wrong' : 'ভুল',
                  onTap: _picked == null
                      ? () => setState(() => _picked = key)
                      : null,
                ),
              ),
            if (_picked != null) ...[
              const SizedBox(height: AppSpacing.s8),
              Row(
                children: [
                  Expanded(
                    child: NirjasButton(
                      label: _ch(lang, 'seeExplanation'),
                      variant: NirjasButtonVariant.secondary,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ExplanationScreen(
                            edition: edition,
                            mcq: mcq,
                            state: state,
                            chosen: _picked,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: NirjasButton(
                      label: _index + 1 >= _mcqs.length
                          ? state.t('finish')
                          : state.t('next'),
                      onPressed: _next,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
