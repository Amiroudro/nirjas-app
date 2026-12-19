/// Quiz tab: two modes for the selected edition.
/// 1. Edition quiz — the edition's own 25 MCQs, one question at a time,
///    score at the end, review with correct answers + explanations.
///    Wrong answers are saved to My Mistakes.
/// 2. Word practice — synonym / antonym / spelling / analogy questions
///    GENERATED from the edition's word data (see
///    lib/data/exam_patterns.dart). Clearly labelled as generated
///    practice, never confused with the edition MCQs.
/// 3. Numeric cloze — extra practice GENERATED from the edition's
///    key facts (see lib/data/numeric_cloze.dart): the figure is
///    blanked from the fact's own sentence. Shown only when the
///    edition yields at least one fair question.
/// The result moment is the delight: an animated score ring that counts
/// up, one verdict word, then the review.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/exam_patterns.dart';
import '../data/link_index.dart';
import '../data/numeric_cloze.dart';
import '../data/quiz_option_validity.dart';
import '../data/sections.dart';
import '../data/strings.dart';
import '../data/word_display.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/app_links.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/nirjas_header.dart';

class QuizScreen extends StatefulWidget {
  final AppState state;

  /// The edition to quiz on. Defaults to the selected edition; the
  /// word trail passes its own edition so 'word -> quiz' lands on
  /// the right edition's quiz instead of the selected one.
  final Edition? edition;

  const QuizScreen({super.key, required this.state, this.edition});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final edition = widget.edition ?? state.selectedEdition;
    if (edition == null) {
      return Center(
        child: Text(
          state.t('errorLoading'),
          style: AppType.body.copyWith(
            color: AppColors.inkFor(Theme.of(context).brightness),
          ),
        ),
      );
    }
    final practice = buildPracticeQuestions(edition, state.lang);
    final numericCloze =
        buildNumericClozeQuestions(edition, lang: state.lang);
    // Scaffold is load-bearing: without it this pushed route has no
    // Material ancestor and no background — the page renders black
    // and text falls back to Flutter's red-monospace-yellow-underline
    // error style. The AppBar also keeps the header below the
    // status bar.
    return Scaffold(
      appBar: NirjasAppBar(title: state.t('quiz')),
      body: SafeArea(
        top: false,
        bottom: true,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            Text(
              state.t('quizSubtitle'),
              style: AppType.caption.copyWith(
                height: 1.65,
                color: AppColors.secondaryFor(
                  Theme.of(context).brightness,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s16),
            _ModeCard(
              icon: Icons.quiz_outlined,
              variant: NirjasButtonVariant.primary,
              title: state.t('editionQuiz'),
              subtitle: storyDigits(
                  '${edition.mcqCount} ${state.t('mcqs')} • ${state.t('edition')}: ${formatEditionDate(edition.date, state.lang)}',
                  state.lang),
              buttonText: state.t('startQuiz'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => _EditionQuizRunner(
                    edition: edition,
                    state: state,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
            _ModeCard(
              icon: Icons.spellcheck_outlined,
              variant: NirjasButtonVariant.secondary,
              title: state.t('practiceQuiz'),
              subtitle: storyDigits(
                  '${practice.length} ${state.t('mcqs')} • ${state.t('practiceSynonym')} / ${state.t('practiceAntonym')} / ${state.t('practiceSpelling')} / ${state.t('practiceAnalogy')}',
                  state.lang),
              buttonText: state.t('startPractice'),
              note: state.t('practiceNote'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => _PracticeQuizRunner(
                    edition: edition,
                    questions: practice,
                    state: state,
                  ),
                ),
              ),
            ),
            if (numericCloze.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s12),
              _ModeCard(
                icon: Icons.pin_outlined,
                variant: NirjasButtonVariant.secondary,
                title: state.lang == 'bn'
                    ? 'সংখ্যা মনে করুন'
                    : 'Remember the figure',
                subtitle: storyDigits(
                    state.lang == 'bn'
                        ? '${numericCloze.length} ${state.t('mcqs')} • খবরের মূল তথ্যের সংখ্যা শূন্যস্থানে বসান'
                        : '${numericCloze.length} ${state.t('mcqs')} • Fill the missing figure from the key facts',
                    state.lang),
                buttonText: state.t('startPractice'),
                note: state.lang == 'bn'
                    ? 'অনুশীলনী প্রশ্ন: এই সংস্করণের মূল তথ্য থেকেই তৈরি।'
                    : 'Practice questions generated from this edition\'s key facts.',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => _NumericClozeRunner(
                      edition: edition,
                      questions: numericCloze,
                      state: state,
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

class _ModeCard extends StatelessWidget {
  final IconData icon;
  final NirjasButtonVariant variant;
  final String title;
  final String subtitle;
  final String buttonText;
  final String? note;
  final VoidCallback onTap;

  const _ModeCard({
    required this.icon,
    required this.variant,
    required this.title,
    required this.subtitle,
    required this.buttonText,
    this.note,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Mode icon tile: the kit's sharp card surface.
              SizedBox(
                width: 48,
                height: 48,
                child: AppSurface(
                  role: SurfaceRole.card,
                  color: AppColors.sandFor(brightness),
                  padding: EdgeInsets.zero,
                  child: Center(
                      child:
                          Icon(icon, size: AppIconSizes.standard, color: ink)),
                ),
              ),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Text(
                  title,
                  style: AppType.title.copyWith(color: ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s12),
          Text(
            subtitle,
            // Short meta line: justified text opens huge word
            // gaps at large font scales (M5 visual QA).
            style: AppType.body.copyWith(color: ink),
          ),
          if (note != null) ...[
            const SizedBox(height: AppSpacing.s8),
            Text(
              note!,
              style: AppType.caption.copyWith(
                height: 1.65,
                color: AppColors.secondaryFor(brightness),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.s16),
          NirjasButton(
            label: buttonText,
            variant: variant,
            onPressed: onTap,
          ),
        ],
      ),
    );
  }
}

/// One quiz question, in either mode.
class _Q {
  final String question;
  final List<String> options;
  final int correctIndex;
  final String? explanation;
  final String section;
  final int refNo; // MCQ no, or 0 for practice
  final String sourceWord;

  /// Edition MCQs only: the source story id (e.g. 'CA01') inside
  /// this edition. Empty for practice questions (they link to their
  /// source WORD instead, via [sourceWord]).
  final String sourceStoryId;

  /// Worker 6 — syllabus topic id for readiness ('english' or
  /// 'current-affairs'; see [AppState.topicIdsForQuizSection]).
  final String topicId;

  const _Q({
    required this.question,
    required this.options,
    required this.correctIndex,
    this.explanation,
    required this.section,
    required this.refNo,
    required this.sourceWord,
    this.sourceStoryId = '',
    this.topicId = 'current-affairs',
  });
}

class _QuizRunner extends StatefulWidget {
  final Edition edition;
  final List<_Q> questions;
  final String mode; // 'edition' | 'practice' | 'numeric'
  final AppState state;

  const _QuizRunner({
    required this.edition,
    required this.questions,
    required this.mode,
    required this.state,
  });

  @override
  State<_QuizRunner> createState() => _QuizRunnerState();
}

/// Features 7–9: "you missed this before" copy (en/bn). Local to
/// this file — nothing added to the central strings table.
const Map<String, Map<String, String>> _missedBeforeCopy = {
  'en': {
    'once': 'You missed this before. 1 time.',
    'times': 'You missed this before. {n} times.',
  },
  'bn': {
    'once': 'আপনি এটা আগেও ভুল করেছেন। ১ বার।',
    'times': 'আপনি এটা আগেও ভুল করেছেন। {n} বার।',
  },
};

class _QuizRunnerState extends State<_QuizRunner> {
  int _index = 0;
  int? _selected;
  final List<int?> _answers = [];

  /// App-wide linking: resolves source stories / source words from
  /// the editions already in memory.
  late final LinkIndex _linkIndex =
      LinkIndex.fromEditions(widget.state.editions);

  /// Edition question -> its source story (same edition). Does
  /// nothing when the MCQ carries no resolvable source — never a
  /// dead link.
  void _openSourceStory(_Q q) {
    final ref = _linkIndex.storyInEdition(widget.edition, q.sourceStoryId);
    if (ref == null) return;
    pushStoryOnce(context, widget.state, ref);
  }

  /// Practice question -> its source word (any edition).
  void _openSourceWord(_Q q) {
    final entry = _linkIndex.words.lookup(q.sourceWord);
    if (entry == null) return;
    pushWordDetailOnce(context, widget.state, entry);
  }

  /// UI Directions §6: confidence per question, parallel to
  /// [_answers]. Null = the reader did not tap a level for that
  /// question (records nothing).
  final List<QuizConfidence?> _confidences = [];
  QuizConfidence? _confidence;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _answers.addAll(List<int?>.filled(widget.questions.length, null));
    _confidences
        .addAll(List<QuizConfidence?>.filled(widget.questions.length, null));
  }

  Future<void> _next() async {
    _answers[_index] = _selected;
    _confidences[_index] = _confidence;
    // Persist the confidence with its correctness (§6). A correct
    // Guess on a word-practice question also flags the word to
    // return sooner in revision.
    if (_confidence != null) {
      final correct = _selected == widget.questions[_index].correctIndex;
      await widget.state.recordQuizConfidence(
        widget.edition.date,
        widget.mode,
        _index,
        _confidence!,
        correct,
      );
      final sourceWord = widget.questions[_index].sourceWord;
      if (widget.mode == 'practice' && sourceWord.isNotEmpty) {
        await widget.state.noteWordQuizConfidence(
          widget.edition.date,
          sourceWord,
          correct,
          _confidence!,
        );
      }
    }
    if (!mounted) return;
    setState(() {
      if (_index < widget.questions.length - 1) {
        _index++;
        _selected = _answers[_index];
        _confidence = _confidences[_index];
      } else {
        _finished = true;
        _saveResult();
      }
    });
  }

  void _saveResult() {
    final score = _score();
    final mistakes = <Mistake>[];
    for (var i = 0; i < widget.questions.length; i++) {
      final q = widget.questions[i];
      final a = _answers[i];
      if (a != q.correctIndex) {
        mistakes.add(Mistake(
          editionDate: widget.edition.date,
          mcqNo: q.refNo,
          question: q.question,
          chosen: a == null ? '' : q.options[a],
          correct: q.options[q.correctIndex],
          explanation: q.explanation,
          section: q.section,
          isPractice: widget.mode != 'edition',
        ));
      }
    }
    widget.state.addMistakes(mistakes);
    // Worker 6 — per-topic results feed readiness (accuracy +
    // recency, marks-weighted). One entry per question.
    final topics = <String>[];
    for (var i = 0; i < widget.questions.length; i++) {
      final q = widget.questions[i];
      topics.add('${q.topicId}:${_answers[i] == q.correctIndex ? 1 : 0}');
    }
    widget.state.recordQuizResult(QuizResult(
      editionDate: widget.edition.date,
      mode: widget.mode,
      score: score,
      total: widget.questions.length,
      timestamp: DateTime.now().toIso8601String(),
      topicResults: topics,
    ));
  }

  int _score() {
    var s = 0;
    for (var i = 0; i < widget.questions.length; i++) {
      if (_answers[i] == widget.questions[i].correctIndex) s++;
    }
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    if (_finished) {
      return _ResultView(
        edition: widget.edition,
        linkIndex: _linkIndex,
        questions: widget.questions,
        answers: _answers,
        confidences: _confidences,
        score: _score(),
        state: state,
        onRetake: () => setState(() {
          _index = 0;
          _selected = null;
          _confidence = null;
          _answers.fillRange(0, _answers.length, null);
          _confidences.fillRange(0, _confidences.length, null);
          _finished = false;
        }),
      );
    }
    final q = widget.questions[_index];
    final accent = AppColors.accentFor(Theme.of(context).brightness);
    final modeLabel = widget.mode == 'edition'
        ? state.t('editionQuiz')
        : mcqSectionName(q.section, state.lang);
    return Scaffold(
      appBar: NirjasAppBar(
        title: storyDigits(
          '${state.t('questionOf')} ${_index + 1} / ${widget.questions.length}',
          state.lang,
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.s4,
              AppSpacing.screen,
              0,
            ),
            child: NirjasProgressBar(
              fraction: (_index + 1) / widget.questions.length,
              label: modeLabel,
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.s16),
              children: [
                Text(
                  modeLabel,
                  style: AppType.label.copyWith(color: accent),
                ),
                const SizedBox(height: AppSpacing.s8),
                Text(
                  q.question,
                  textAlign: TextAlign.justify,
                  style: AppType.headline.copyWith(
                    color: AppColors.inkFor(Theme.of(context).brightness),
                  ),
                ),
                const SizedBox(height: AppSpacing.s20),
                for (var i = 0; i < q.options.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                    child: NirjasAnswerOption(
                      letter: _optionLetter(state.lang, i),
                      // Practice options are headwords: Title Case
                      // (brief (B)). Edition MCQ options are sentences
                      // / figures — never capitalised.
                      text: widget.mode == 'practice'
                          ? titleCase(q.options[i])
                          : q.options[i],
                      state: _selected == i
                          ? NirjasAnswerState.selected
                          : NirjasAnswerState.unanswered,
                      correctLabel: state.lang == 'en' ? 'Correct' : 'ঠিক',
                      wrongLabel: state.lang == 'en' ? 'Wrong' : 'ভুল',
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selected = i);
                      },
                    ),
                  ),
                // App-wide linking (§9.6): after answering, a quiet
                // link back to the source story (edition) or the
                // source word (practice). The link opens the story
                // / word — it does not reveal the answer.
                if (_selected != null &&
                    widget.mode != 'practice' &&
                    q.sourceStoryId.isNotEmpty &&
                    _linkIndex.storyInEdition(
                          widget.edition,
                          q.sourceStoryId,
                        ) !=
                        null) ...[
                  const SizedBox(height: AppSpacing.s8),
                  NirjasButton(
                    label: state.lang == 'bn'
                        ? 'উৎস নিবন্ধটি দেখুন'
                        : 'See the source story',
                    variant: NirjasButtonVariant.quiet,
                    onPressed: () => _openSourceStory(q),
                  ),
                ],
                if (_selected != null &&
                    widget.mode == 'practice' &&
                    q.sourceWord.isNotEmpty &&
                    _linkIndex.words.lookup(q.sourceWord) != null) ...[
                  const SizedBox(height: AppSpacing.s8),
                  NirjasButton(
                    label: state.lang == 'bn' ? 'শব্দটি দেখুন' : 'See the word',
                    variant: NirjasButtonVariant.quiet,
                    onPressed: () => _openSourceWord(q),
                  ),
                ],
                // Features 7–9: "you missed this before" — shown
                // after an answer is picked, from the reader's OWN
                // Mistake Bank only (never other users). The current
                // attempt is not in the bank yet, so the count is
                // genuinely "before".
                if (_selected != null)
                  Builder(
                    builder: (context) {
                      final prior = state.missedBeforeCount(
                        editionDate: widget.edition.date,
                        mcqNo: q.refNo,
                        question: q.question,
                      );
                      if (prior <= 0) return const SizedBox.shrink();
                      final copy = _missedBeforeCopy[state.lang] ??
                          _missedBeforeCopy['en']!;
                      final text = prior == 1
                          ? copy['once']!
                          : copy['times']!.replaceAll(
                              '{n}',
                              storyDigits(
                                '$prior',
                                state.lang,
                              ));
                      return Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.s8),
                        child: Row(
                          children: [
                            Icon(
                              Icons.history,
                              size: AppIconSizes.small,
                              color: AppColors.secondaryFor(
                                Theme.of(context).brightness,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.s6),
                            Expanded(
                              child: Text(
                                text,
                                style: AppType.caption.copyWith(
                                  height: 1.65,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.secondaryFor(
                                    Theme.of(context).brightness,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                // Confidence (§6): asked after the answer, before
                // Next. Optional — leaving it blank records nothing,
                // only the answer is saved.
                if (_selected != null) ...[
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    state.t('confQuestion'),
                    style: AppType.bodyStrong.copyWith(
                      color:
                          AppColors.secondaryFor(Theme.of(context).brightness),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Row(
                    children: [
                      for (final level in QuizConfidence.values)
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: level == QuizConfidence.know
                                  ? 0
                                  : AppSpacing.s8,
                            ),
                            child: NirjasChip(
                              label: state.lang == 'en'
                                  ? level.labelEn
                                  : level.labelBn,
                              selected: _confidence == level,
                              onSelected: (_) => setState(
                                () => _confidence = level,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  Text(
                    state.t('confHint'),
                    style: AppType.caption.copyWith(
                      height: 1.65,
                      color:
                          AppColors.secondaryFor(Theme.of(context).brightness),
                    ),
                  ),
                ],
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.s8,
                AppSpacing.screen,
                AppSpacing.screen,
              ),
              child: NirjasButton(
                label: _index == widget.questions.length - 1
                    ? state.t('finish')
                    : state.t('next'),
                onPressed: _selected == null ? null : _next,
                disabledReason: _selected == null
                    ? (state.lang == 'bn'
                        ? 'প্রথমে একটি উত্তর বেছে নিন'
                        : 'Pick an answer first')
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Exam-paper option labels: ক খ গ ঘ in Bangla, A B C D in English.
String _optionLetter(String lang, int i) {
  const bn = ['ক', 'খ', 'গ', 'ঘ', 'ঙ'];
  const en = ['A', 'B', 'C', 'D', 'E'];
  final list = lang == 'bn' ? bn : en;
  return i < list.length ? list[i] : '${i + 1}';
}

/// UI Directions §6 — compact confidence summary, shared by the
/// quiz result screen and the Knowledge Garden (Profile). Counts of
/// Guess / Maybe / Know across all recorded answers, plus the
/// Know-correct rate. Reads [AppState.confidenceSummary], so it
/// stays correct even after the app restarts.
class ConfidenceSummaryCard extends StatelessWidget {
  final AppState state;

  const ConfidenceSummaryCard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final s = state.confidenceSummary;
    final total = s.guess + s.maybe + s.know;
    final brightness = Theme.of(context).brightness;
    if (total == 0) {
      return NirjasBlock(
        child: Text(
          state.t('confEmpty'),
          textAlign: TextAlign.justify,
          style: AppType.caption.copyWith(
            height: 1.65,
            color: AppColors.secondaryFor(brightness),
          ),
        ),
      );
    }
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            state.t('confTitle'),
            style: AppType.label.copyWith(
              color: AppColors.secondaryFor(brightness),
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          Row(
            children: [
              _ConfidenceCount(
                  label: state.lang == 'en'
                      ? QuizConfidence.guess.labelEn
                      : QuizConfidence.guess.labelBn,
                  value: s.guess,
                  lang: state.lang),
              _ConfidenceCount(
                  label: state.lang == 'en'
                      ? QuizConfidence.maybe.labelEn
                      : QuizConfidence.maybe.labelBn,
                  value: s.maybe,
                  lang: state.lang),
              _ConfidenceCount(
                  label: state.lang == 'en'
                      ? QuizConfidence.know.labelEn
                      : QuizConfidence.know.labelBn,
                  value: s.know,
                  lang: state.lang),
            ],
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            storyDigits(
              '${state.t('confKnowCorrect')}: ${state.knowCorrectPercent}% '
              '(${s.knowCorrect} / ${s.knowTotal})',
              state.lang,
            ),
            style: AppType.bodyStrong.copyWith(
              color: AppColors.inkFor(brightness),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfidenceCount extends StatelessWidget {
  final String label;
  final int value;
  final String lang;

  const _ConfidenceCount({
    required this.label,
    required this.value,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            storyDigits('$value', lang),
            style: AppType.headline.copyWith(
              color: AppColors.inkFor(Theme.of(context).brightness),
            ),
          ),
          Text(
            label,
            style: AppType.caption.copyWith(
              height: 1.65,
              color: AppColors.secondaryFor(Theme.of(context).brightness),
            ),
          ),
        ],
      ),
    );
  }
}

/// Worker 6 — weak-topics report shown after every quiz: the
/// topics of THIS quiz, weakest first (lowest accuracy, then higher
/// marks), each with its marks weight, plus one next best action.
/// Accuracy here is this quiz only; the full readiness picture
/// (accuracy + recency, marks-weighted) lives in Progress.
class _WeakTopicsReport extends StatelessWidget {
  final List<_Q> questions;
  final List<int?> answers;
  final AppState state;

  const _WeakTopicsReport({
    required this.questions,
    required this.answers,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final correctByTopic = <String, int>{};
    final totalByTopic = <String, int>{};
    for (var i = 0; i < questions.length; i++) {
      final q = questions[i];
      totalByTopic[q.topicId] = (totalByTopic[q.topicId] ?? 0) + 1;
      if (answers[i] == q.correctIndex) {
        correctByTopic[q.topicId] = (correctByTopic[q.topicId] ?? 0) + 1;
      }
    }
    final rows = totalByTopic.entries.map((e) {
      final display = state.topicDisplay(e.key);
      final correct = correctByTopic[e.key] ?? 0;
      final total = e.value;
      return (
        topicId: e.key,
        name: display.nameBn,
        marks: display.marks,
        correct: correct,
        total: total,
        accuracy: total == 0 ? 0.0 : correct / total * 100,
      );
    }).toList();
    rows.sort((a, b) {
      final byAcc = a.accuracy.compareTo(b.accuracy);
      if (byAcc != 0) return byAcc;
      return b.marks.compareTo(a.marks);
    });
    final weakest = rows.isEmpty ? null : rows.first;
    final label = state.weightsLabel;
    final ink = AppColors.inkFor(brightness);
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            state.t('weakTitle'),
            style: AppType.label.copyWith(
              color: AppColors.secondaryFor(brightness),
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          if (rows.isEmpty)
            Text(
              state.t('weakEmpty'),
              textAlign: TextAlign.justify,
              style: AppType.caption.copyWith(
                height: 1.65,
                color: AppColors.secondaryFor(brightness),
              ),
            )
          else ...[
            for (final row in rows) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${row.name} (${storyDigits('${row.marks}', state.lang)} ${state.t('marksUnit')})',
                      style: AppType.body.copyWith(color: ink),
                    ),
                  ),
                  Text(
                    storyDigits(
                      '${row.correct} / ${row.total} • ${row.accuracy.round()}%',
                      state.lang,
                    ),
                    style: AppType.bodyStrong.copyWith(color: ink),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s8),
            ],
            if (weakest != null) ...[
              Container(height: 2, color: ink),
              const SizedBox(height: AppSpacing.s8),
              Text(
                state
                    .t('weakNext')
                    .replaceAll('{name}', weakest.name)
                    .replaceAll(
                        '{wrong}', '${weakest.total - weakest.correct}'),
                textAlign: TextAlign.justify,
                style: AppType.caption.copyWith(
                  height: 1.65,
                  color: AppColors.secondaryFor(brightness),
                ),
              ),
            ],
            if (label.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s8),
              Text(
                state.t('weakWeights').replaceAll('{label}', label),
                style: AppType.caption.copyWith(
                  height: 1.65,
                  color: AppColors.secondaryFor(brightness),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// The result moment: an animated score ring that counts up, one
/// verdict word, then the review. Retake returns to the mode list.
class _ResultView extends StatelessWidget {
  final Edition edition;
  final LinkIndex linkIndex;
  final List<_Q> questions;
  final List<int?> answers;
  final List<QuizConfidence?> confidences;
  final int score;
  final AppState state;
  final VoidCallback onRetake;

  const _ResultView({
    required this.edition,
    required this.linkIndex,
    required this.questions,
    required this.answers,
    required this.confidences,
    required this.score,
    required this.state,
    required this.onRetake,
  });

  @override
  Widget build(BuildContext context) {
    final ratio = questions.isEmpty ? 0.0 : score / questions.length;
    final verdict = ratio >= 0.8
        ? state.t('verdictGreat')
        : ratio >= 0.5
            ? state.t('verdictGood')
            : state.t('verdictRetry');
    final accent = AppColors.accentFor(Theme.of(context).brightness);
    final success = AppColors.successFor(Theme.of(context).brightness);
    final ringColor = ratio >= 0.8 ? success : accent;
    return Scaffold(
      appBar: NirjasAppBar(title: state.t('seeResults')),
      body: SafeArea(
        top: false,
        bottom: true,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.s16),
          children: [
            // Editorial report header (M4): one hero figure,
            // verdict and percent in type — no progress ring.
            TweenAnimationBuilder<int>(
              tween: IntTween(end: score),
              duration: AppMotion.duration(
                context,
                const Duration(milliseconds: 900),
              ),
              curve: AppMotion.curve,
              builder: (context, value, _) => Text(
                storyDigits('$value / ${questions.length}', state.lang),
                style: AppType.heroNumber.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness),
                ),
              ),
            ),
            Text(
              verdict,
              style: AppType.headline.copyWith(color: ringColor),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              storyDigits('${(ratio * 100).round()}%', state.lang),
              style: AppType.body.copyWith(
                color: AppColors.secondaryFor(
                  Theme.of(context).brightness,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
            Container(
              height: AppShapes.hairlineWidth,
              color: AppColors.borderFor(Theme.of(context).brightness),
            ),
            const SizedBox(height: AppSpacing.s20),
            Row(
              children: [
                Expanded(
                  child: NirjasButton(
                    label: state.t('retake'),
                    onPressed: onRetake,
                  ),
                ),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: NirjasButton(
                    label: state.t('done'),
                    variant: NirjasButtonVariant.secondary,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s24),
            ConfidenceSummaryCard(state: state),
            const SizedBox(height: AppSpacing.s16),
            _WeakTopicsReport(
              questions: questions,
              answers: answers,
              state: state,
            ),
            const SizedBox(height: AppSpacing.s24),
            Text(
              state.t('reviewAnswers'),
              style: AppType.headline.copyWith(
                color: AppColors.inkFor(Theme.of(context).brightness),
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
            // Answer map: one dot per question. Filled green = correct,
            // outlined red = wrong; the review below repeats it with an
            // icon and words, so colour is never the only signal.
            Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                for (var i = 0; i < questions.length; i++)
                  _AnswerDot(
                    number: storyDigits('${i + 1}', state.lang),
                    correct: answers[i] == questions[i].correctIndex,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.s16),
            for (var i = 0; i < questions.length; i++)
              _ReviewItem(
                edition: edition,
                linkIndex: linkIndex,
                q: questions[i],
                chosen: answers[i],
                confidence: i < confidences.length ? confidences[i] : null,
                state: state,
              ),
          ],
        ),
      ),
    );
  }
}

/// One dot of the answer map above the review list.
class _AnswerDot extends StatelessWidget {
  final String number;
  final bool correct;

  const _AnswerDot({required this.number, required this.correct});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final error = AppColors.errorFor(brightness);
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: correct
            ? AppColors.sageFor(brightness)
            : AppColors.surfaceFor(brightness),
        border: Border.all(
          color: correct
              ? AppColors.sageFor(brightness)
              : AppColors.blushFor(brightness),
          width: 2,
        ),
      ),
      child: Text(
        number,
        style: AppType.label.copyWith(
          color: correct ? AppColors.inkFor(brightness) : error,
        ),
      ),
    );
  }
}

class _ReviewItem extends StatelessWidget {
  final Edition edition;
  final LinkIndex linkIndex;
  final _Q q;
  final int? chosen;

  /// Confidence the reader reported for this answer (§6), or null
  /// when they left it blank.
  final QuizConfidence? confidence;
  final AppState state;

  const _ReviewItem({
    required this.edition,
    required this.linkIndex,
    required this.q,
    required this.chosen,
    required this.confidence,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isCorrect = chosen == q.correctIndex;
    final success = AppColors.successFor(brightness);
    final error = AppColors.errorFor(brightness);
    final ink = AppColors.inkFor(brightness);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s12),
      child: NirjasBlock(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isCorrect ? Icons.check_circle : Icons.cancel,
                  size: AppIconSizes.control,
                  color: isCorrect ? success : error,
                ),
                const SizedBox(width: AppSpacing.s8),
                Text(
                  isCorrect ? state.t('correct') : state.t('wrong'),
                  style: AppType.label.copyWith(
                    color: isCorrect ? success : error,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              q.question,
              textAlign: TextAlign.justify,
              style: AppType.title.copyWith(color: ink),
            ),
            // §6: wrong-while-sure gets an explicit "you were sure —
            // here's why" note with the explanation; right-while-
            // guessing is flagged as returning soon in revision.
            if (confidence != null) ...[
              const SizedBox(height: AppSpacing.s8),
              Row(
                children: [
                  Icon(
                    confidence == QuizConfidence.know
                        ? Icons.check_circle_outline
                        : confidence == QuizConfidence.guess
                            ? Icons.help_outline
                            : Icons.horizontal_rule,
                    size: AppIconSizes.inline,
                    color: AppColors.secondaryFor(brightness),
                  ),
                  const SizedBox(width: AppSpacing.s6),
                  Expanded(
                    child: Text(
                      '${state.t('confTitle')}: ${state.lang == 'en' ? confidence!.labelEn : confidence!.labelBn}'
                      '${!isCorrect && confidence == QuizConfidence.know ? state.t('confSureWrong') : ''}'
                      '${isCorrect && confidence == QuizConfidence.guess ? state.t('confGuessRight') : ''}',
                      style: AppType.caption.copyWith(
                        height: 1.65,
                        color: AppColors.secondaryFor(brightness),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.s10),
            if (!isCorrect)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.close, size: AppIconSizes.small, color: error),
                  const SizedBox(width: AppSpacing.s6),
                  Expanded(
                    child: Text(
                      '${state.t('yourAnswer')}: ${chosen == null ? state.t('notAnswered') : q.options[chosen!]}',
                      style: AppType.body.copyWith(color: error),
                    ),
                  ),
                ],
              ),
            if (!isCorrect) const SizedBox(height: AppSpacing.s4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.check, size: AppIconSizes.small, color: success),
                const SizedBox(width: AppSpacing.s6),
                Expanded(
                  child: Text(
                    '${state.t('correctAnswer')}: ${q.options[q.correctIndex]}',
                    style: AppType.bodyStrong.copyWith(color: success),
                  ),
                ),
              ],
            ),
            if (q.explanation != null) ...[
              const SizedBox(height: AppSpacing.s12),
              NirjasReadingBlock(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.t('explanation'),
                      style: AppType.label.copyWith(color: ink),
                    ),
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      q.explanation!,
                      textAlign: TextAlign.justify,
                      style: AppType.body.copyWith(
                        color: AppColors.secondaryFor(brightness),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            // App-wide linking, review side: back to the source story
            // (edition MCQs) or the source word (practice). Only when
            // the target exists — never a dead link.
            if (q.sourceStoryId.isNotEmpty &&
                linkIndex.storyInEdition(edition, q.sourceStoryId) != null) ...[
              const SizedBox(height: AppSpacing.s12),
              NirjasButton(
                label: state.lang == 'bn'
                    ? 'উৎস নিবন্ধটি দেখুন'
                    : 'See the source story',
                variant: NirjasButtonVariant.quiet,
                onPressed: () {
                  final ref =
                      linkIndex.storyInEdition(edition, q.sourceStoryId);
                  if (ref != null) pushStoryOnce(context, state, ref);
                },
              ),
            ],
            if (q.sourceWord.isNotEmpty &&
                linkIndex.words.lookup(q.sourceWord) != null) ...[
              const SizedBox(height: AppSpacing.s12),
              NirjasButton(
                label: state.lang == 'bn' ? 'শব্দটি দেখুন' : 'See the word',
                variant: NirjasButtonVariant.quiet,
                onPressed: () {
                  final entry = linkIndex.words.lookup(q.sourceWord);
                  if (entry != null) {
                    pushWordDetailOnce(context, state, entry);
                  }
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EditionQuizRunner extends StatelessWidget {
  final Edition edition;
  final AppState state;

  const _EditionQuizRunner({required this.edition, required this.state});

  @override
  Widget build(BuildContext context) {
    final lang = state.lang;
    final questions = edition.mcqs
        .map((m) {
          final keys = m.optionKeys;
          return _Q(
            question: m.questionIn(lang),
            options: keys.map((k) => m.optionIn(lang, k)).toList(),
            correctIndex: keys.indexOf(m.correct),
            explanation: m.explanationIn(lang),
            section: m.section,
            refNo: m.no,
            sourceWord: '',
            sourceStoryId: m.source ?? '',
            topicId: AppState.topicIdsForQuizSection(m.section).first,
          );
        })
        // A malformed source MCQ (duplicate/missing correct option)
        // is never shown as a fair question.
        .where((q) => isValidQuizOptions(q.options, q.correctIndex))
        .toList();
    return _QuizRunner(
      edition: edition,
      questions: questions,
      mode: 'edition',
      state: state,
    );
  }
}

class _PracticeQuizRunner extends StatelessWidget {
  final Edition edition;
  final List<PracticeQuestion> questions;
  final AppState state;

  const _PracticeQuizRunner({
    required this.edition,
    required this.questions,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final qs = questions
        .where((p) =>
            isValidQuizOptions(p.options, p.correctIndex, expectedCount: 4))
        .map((p) {
      final typeLabel = switch (p.type) {
        'synonym' => state.t('practiceSynonym'),
        'antonym' => state.t('practiceAntonym'),
        'spelling' => state.t('practiceSpelling'),
        'analogy' => state.t('practiceAnalogy'),
        _ => p.type,
      };
      return _Q(
        question: p.question,
        options: p.options,
        correctIndex: p.correctIndex,
        explanation: p.explanation,
        section: typeLabel,
        refNo: 0,
        sourceWord: p.sourceWord,
        topicId: 'english',
      );
    }).toList();
    return _QuizRunner(
      edition: edition,
      questions: qs,
      mode: 'practice',
      state: state,
    );
  }
}

/// Numeric cloze runner: generated key-fact figure questions,
/// clearly practice (mode 'numeric'), linked to their source
/// story. Options are figures — never title-cased (that is
/// word-practice only).
class _NumericClozeRunner extends StatelessWidget {
  final Edition edition;
  final List<NumericClozeQuestion> questions;
  final AppState state;

  const _NumericClozeRunner({
    required this.edition,
    required this.questions,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final label =
        state.lang == 'bn' ? 'সংখ্যা মনে করুন' : 'Remember the figure';
    final qs = questions
        .where((q) =>
            isValidQuizOptions(q.options, q.correctIndex, expectedCount: 4))
        .map((q) => _Q(
              question: q.question,
              options: q.options,
              correctIndex: q.correctIndex,
              explanation: q.explanation,
              section: label,
              refNo: 0,
              sourceWord: '',
              sourceStoryId: q.storyId,
              topicId: 'current-affairs',
            ))
        .toList();
    return _QuizRunner(
      edition: edition,
      questions: qs,
      mode: 'numeric',
      state: state,
    );
  }
}
