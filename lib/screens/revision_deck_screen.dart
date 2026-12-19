/// Revision Deck (screen 20) — ADDENDUM Worker 6: the adaptive
/// review loop, Mistake Bank and free recall, in one screen.
///
/// Three tabs, all fed by [AppState]:
/// 1. আজকের পড়া — the due queue: SRS words due now
///    ([orderedDueRevisionWords], confidence-ordered) plus scheduled
///    1/7/30-day checks that are due, overdue first; below the deck,
///    the upcoming queue (what returns, and when). Answering a card
///    schedules its next check: wrong → 1 day; right + কঠিন → same
///    interval again; right + মধ্যম → next stage; right + সহজ →
///    two stages further (1 → 7 → 30 days).
/// 2. মনে করে লিখুন — short-answer / free-recall prompts taken
///    verbatim from the stories' own recall cards and exam Q&A
///    (never invented): type or recall the answer, reveal, then
///    mark yourself right or wrong. The same 1/7/30 ladder applies.
/// 3. ভুলের খাতা — the Mistake Bank: wrong answers resurface until
///    answered correctly 3 times in a row, then they are cleared.
///    The rule is stated plainly on the screen.
///
/// No punitive streak loss, no leaderboard, no countdown.
library;

import 'package:flutter/material.dart';

import '../data/strings.dart';
import '../data/word_display.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/nirjas_header.dart';
import 'vocabulary_lab_screen.dart';
import 'word_detail_screen.dart';

class RevisionDeckScreen extends StatefulWidget {
  final AppState state;

  /// 0 = due words, 1 = free recall, 2 = Mistake Bank.
  final int initialTab;

  const RevisionDeckScreen({
    super.key,
    required this.state,
    this.initialTab = 0,
  });

  @override
  State<RevisionDeckScreen> createState() => _RevisionDeckScreenState();
}

class _RevisionDeckScreenState extends State<RevisionDeckScreen> {
  late int _tab;
  int _wordIndex = 0;
  bool _wordRevealed = false;
  int _recallIndex = 0;
  bool _recallRevealed = false;
  final _recallController = TextEditingController();
  Mistake? _retryMistake;
  bool _retryRevealed = false;
  final _retryController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab.clamp(0, 2);
  }

  @override
  void dispose() {
    _recallController.dispose();
    _retryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final dueCount = state.dueReviewQueue().length;
    final upcomingCount = state.upcomingReviewQueue().length;
    final activeMistakes = state.activeMistakes.length;
    final lang = state.lang;
    final bn = lang == 'bn';
    return Scaffold(
      appBar: NirjasAppBar(title: bn ? 'পুনরালোচনা' : 'Revision'),
      body: SafeArea(
        top: false,
        bottom: true,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.s12,
                AppSpacing.screen,
                0,
              ),
              // Counts as one ledger line, not tag pills (M4).
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  storyDigits(
                    bn
                        ? 'আজকের পড়া $dueCount • এরপর $upcomingCount • ভুল $activeMistakes'
                        : 'Due $dueCount • Next $upcomingCount • Mistakes $activeMistakes',
                    lang,
                  ),
                  style: AppType.caption.copyWith(
                    color: AppColors.secondaryFor(Theme.of(context).brightness),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screen,
              ),
              // Wrap, not a Row of three Expanded chips (sweep
              // 2026-11-28): at 1.0x "Due today" already truncated
              // to "Due to…" in its third of the row, and at 200%
              // it was "Du…". In a Wrap each chip takes its natural
              // width — all three fit on one line at 1.0x, and they
              // flow onto further lines at 200% with full labels.
              child: Wrap(
                spacing: AppSpacing.s8,
                runSpacing: AppSpacing.s8,
                children: [
                  for (var i = 0; i < 3; i++)
                    NirjasChip(
                      label: switch (i) {
                        0 => bn ? 'আজকের পড়া' : 'Due today',
                        1 => bn ? 'মনে করে লিখুন' : 'Recall',
                        _ => bn ? 'ভুলের খাতা' : 'Mistakes',
                      },
                      selected: _tab == i,
                      onSelected: (_) => setState(() => _tab = i),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
            Expanded(
              child: switch (_tab) {
                1 => _FreeRecallTab(
                    state: state,
                    index: _recallIndex,
                    revealed: _recallRevealed,
                    controller: _recallController,
                    onIndex: (i) => setState(() {
                      _recallIndex = i;
                      _recallRevealed = false;
                      _recallController.clear();
                    }),
                    onReveal: () =>
                        setState(() => _recallRevealed = !_recallRevealed),
                    onMarked: () => setState(() {
                      _recallRevealed = false;
                      _recallController.clear();
                    }),
                  ),
                2 => _MistakeBankTab(
                    state: state,
                    retryMistake: _retryMistake,
                    retryRevealed: _retryRevealed,
                    retryController: _retryController,
                    onRetry: (m) => setState(() {
                      _retryMistake = m;
                      _retryRevealed = false;
                      _retryController.clear();
                    }),
                    onRetryReveal: () =>
                        setState(() => _retryRevealed = !_retryRevealed),
                    onRetryDone: () => setState(() {
                      _retryMistake = null;
                      _retryRevealed = false;
                      _retryController.clear();
                    }),
                  ),
                _ => _DueWordsTab(
                    state: state,
                    index: _wordIndex,
                    revealed: _wordRevealed,
                    onReveal: () =>
                        setState(() => _wordRevealed = !_wordRevealed),
                    onAnswered: () => setState(() {
                      _wordRevealed = false;
                    }),
                    onIndex: (i) => setState(() => _wordIndex = i),
                    onOpenTab: (i) => setState(() => _tab = i),
                  ),
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Tab 0 — the due word deck (existing SRS flow, Worker 6 adds the
/// Easy / Medium / Hard scheduling on top of it). Below the deck,
/// the upcoming queue: what returns, and on which date.
class _DueWordsTab extends StatelessWidget {
  final AppState state;
  final int index;
  final bool revealed;
  final VoidCallback onReveal;
  final VoidCallback onAnswered;
  final ValueChanged<int> onIndex;
  final ValueChanged<int> onOpenTab;

  const _DueWordsTab({
    required this.state,
    required this.index,
    required this.revealed,
    required this.onReveal,
    required this.onAnswered,
    required this.onIndex,
    required this.onOpenTab,
  });

  @override
  Widget build(BuildContext context) {
    final due = state.orderedDueRevisionWords();
    final upcoming = state.upcomingReviewQueue();
    final extras = _dueQueueExtras(context);
    if (due.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        children: [
          // Non-word due items (fact/recall/mistake/scheduled word)
          // are part of the same queue the header counts; they must
          // be visible and clearable here, not hidden behind a
          // "no words due" empty state.
          ...extras,
          if (extras.isEmpty)
            NirjasEmptyState(
              sentence: state.t('revisionDueEmpty'),
              actionLabel: state.lang == 'bn' ? 'শব্দের বাগান' : 'Word Garden',
              onAction: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => VocabularyLabScreen(state: state),
                ),
              ),
            ),
          if (upcoming.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s8),
            Text(
              state.lang == 'bn' ? 'এরপর আসছে' : 'Coming up',
              style: AppType.label.copyWith(
                color: AppColors.secondaryFor(Theme.of(context).brightness),
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            for (final item in upcoming.take(8))
              _UpcomingRow(item: item, state: state),
          ],
        ],
      );
    }
    final current = due[index.clamp(0, due.length - 1)];
    final word = current.word;
    final edition = current.edition;
    final lang = state.lang;
    final guessFirst = state.guessCorrectWords
        .contains(state.wordKey(edition.date, word.headword));
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screen),
      children: [
        ...extras,
        NirjasProgressBar(
          fraction: (index.clamp(0, due.length - 1) + 1) / due.length,
          label: storyDigits(
              '${index.clamp(0, due.length - 1) + 1} / ${due.length}', lang),
        ),
        if (guessFirst) ...[
          const SizedBox(height: AppSpacing.s8),
          Text(
            lang == 'bn'
                ? 'অনুমান করে ঠিক করেছিলেন। তাই এই শব্দটি আগে ফিরেছে।'
                : 'You guessed it right before, so this word came back early.',
            style: AppType.caption.copyWith(
              height: 1.65,
              fontWeight: FontWeight.w700,
              color: AppColors.accentFor(Theme.of(context).brightness),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.s16),
        NirjasBlock(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                revealed ? titleCase(word.headword) : '••••••',
                style: AppType.display.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness),
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              if (revealed) ...[
                if (word.banglaMeaning != null)
                  Text(
                    word.banglaMeaning!,
                    style: AppType.body.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness),
                    ),
                  ),
                if (word.example != null) ...[
                  const SizedBox(height: AppSpacing.s12),
                  Text(
                    word.example!,
                    textAlign: TextAlign.justify,
                    style: AppType.body.copyWith(
                      color:
                          AppColors.secondaryFor(Theme.of(context).brightness),
                    ),
                  ),
                ],
                if (state.wordDueDate(edition.date, word.headword) != null) ...[
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    storyDigits(
                      lang == 'bn'
                          ? 'পরের পুনরালোচনা: ${formatEditionDate(state.wordDueDate(edition.date, word.headword)!, lang)}'
                          : 'Next review: ${formatEditionDate(state.wordDueDate(edition.date, word.headword)!, lang)}',
                      lang,
                    ),
                    style: AppType.caption.copyWith(
                      height: 1.65,
                      color:
                          AppColors.secondaryFor(Theme.of(context).brightness),
                    ),
                  ),
                ],
              ] else
                Text(
                  word.banglaMeaning ??
                      (lang == 'bn'
                          ? 'এই শব্দের অর্থ মনে করুন।'
                          : "Recall this word's meaning."),
                  style: AppType.body.copyWith(
                    color: AppColors.inkFor(Theme.of(context).brightness),
                  ),
                ),
              const SizedBox(height: AppSpacing.s16),
              NirjasButton(
                label: revealed ? state.t('hideAnswer') : state.t('showAnswer'),
                variant: NirjasButtonVariant.secondary,
                onPressed: onReveal,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        // Worker 6 — Easy / Medium / Hard decide when the card
        // returns: সহজ → much later, মধ্যম → next stage, কঠিন →
        // same interval again; জানি না → wrong, back in 1 day.
        Row(
          children: [
            Expanded(
              child: NirjasButton(
                label: lang == 'bn' ? 'জানি না' : "Don't know",
                variant: NirjasButtonVariant.secondary,
                onPressed: () => _answerWord(context, current, false, 'medium'),
              ),
            ),
            const SizedBox(width: AppSpacing.s8),
            Expanded(
              child: NirjasButton(
                label: lang == 'bn' ? 'কঠিন' : 'Hard',
                variant: NirjasButtonVariant.secondary,
                onPressed: () => _answerWord(context, current, true, 'hard'),
              ),
            ),
            const SizedBox(width: AppSpacing.s8),
            Expanded(
              child: NirjasButton(
                label: lang == 'bn' ? 'মধ্যম' : 'Medium',
                variant: NirjasButtonVariant.secondary,
                onPressed: () => _answerWord(context, current, true, 'medium'),
              ),
            ),
            const SizedBox(width: AppSpacing.s8),
            Expanded(
              child: NirjasButton(
                label: lang == 'bn' ? 'সহজ' : 'Easy',
                onPressed: () => _answerWord(context, current, true, 'easy'),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          lang == 'bn'
              ? 'সহজ: অনেক পরে ফিরবে। মধ্যম: পরের ধাপে (১ থেকে ৭ থেকে ৩০ দিন)। কঠিন: শিগগিরই ফিরবে। জানি না: আগামীকাল আবার।'
              : "Easy: returns much later. Medium: next stage (1 to 7 to 30 days). Hard: returns soon. Don't know: returns tomorrow.",
          style: AppType.caption.copyWith(
            height: 1.65,
            color: AppColors.secondaryFor(Theme.of(context).brightness),
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        Center(
          child: NirjasButton(
            label: lang == 'bn' ? 'শব্দের বিস্তারিত দেখুন' : 'See word details',
            variant: NirjasButtonVariant.quiet,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => WordDetailScreen(
                  edition: edition,
                  word: word,
                  state: state,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          state.t('revisionDueNote'),
          style: AppType.caption.copyWith(
            height: 1.65,
            color: AppColors.secondaryFor(Theme.of(context).brightness),
          ),
        ),
        if (upcoming.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s20),
          Text(
            lang == 'bn' ? 'এরপর আসছে' : 'Coming up',
            style: AppType.label.copyWith(
              color: AppColors.secondaryFor(Theme.of(context).brightness),
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          for (final item in upcoming.take(8))
            _UpcomingRow(item: item, state: state),
        ],
      ],
    );
  }

  /// Due queue items that are not in the word deck. Every item
  /// counted by the header/forecast appears here with a way to
  /// clear it: facts show old → new, recall/mistakes route to
  /// their tabs, scheduled words outside the deck can be marked
  /// reviewed. Nothing due is orphaned.
  List<Widget> _dueQueueExtras(BuildContext context) {
    final lang = state.lang;
    final bn = lang == 'bn';
    final deckKeys = {
      for (final d in state.orderedDueRevisionWords())
        state.wordKey(d.edition.date, d.word.headword),
    };
    final extras = state
        .dueReviewQueue()
        .where((item) => !deckKeys.contains(item.key))
        .toList();
    if (extras.isEmpty) return const [];
    return [
      Text(
        bn ? 'আজ আরও যা বাকি' : 'Also due today',
        style: AppType.label.copyWith(
          color: AppColors.secondaryFor(Theme.of(context).brightness),
        ),
      ),
      const SizedBox(height: AppSpacing.s8),
      for (final item in extras) ...[
        _dueExtraCard(context, item),
        const SizedBox(height: AppSpacing.s12),
      ],
    ];
  }

  Widget _dueExtraCard(BuildContext context, ReviewQueueItem item) {
    final lang = state.lang;
    final bn = lang == 'bn';
    final brightness = Theme.of(context).brightness;
    String title;
    String body;
    String actionLabel;
    VoidCallback onAction;
    switch (item.kind) {
      case 'fact':
        final factId =
            item.key.startsWith('fact:') ? item.key.substring(5) : item.key;
        FactLedgerEntry? oldFact;
        for (final e in state.factLedger) {
          if (e.id == factId) oldFact = e;
        }
        final replacement =
            oldFact == null ? null : state.replacementFor(oldFact);
        title = bn ? 'তথ্য বদলে গেছে' : 'This fact changed';
        if (oldFact == null) {
          body = bn
              ? 'আগের তথ্যটি আর চলবে না। নতুন তথ্য দেখে নিন।'
              : 'The old value no longer applies. Check the updated fact.';
        } else {
          final oldClaim =
              bn ? oldFact.claimBn : (oldFact.claimEn ?? oldFact.claimBn);
          final newClaim = replacement == null
              ? ''
              : (bn
                  ? replacement.claimBn
                  : (replacement.claimEn ?? replacement.claimBn));
          body = newClaim.isEmpty
              ? oldClaim
              : '${bn ? 'আগে' : 'Before'}: $oldClaim\n'
                  '${bn ? 'এখন' : 'Now'}: $newClaim';
          if (replacement?.sourceName != null) {
            body += '\n${replacement!.sourceName} · '
                '${formatEditionDate(replacement.asOf, lang)}';
          }
        }
        actionLabel = bn ? 'বুঝেছি' : 'Got it';
        onAction = () async {
          await state.recordReviewAnswer(item.key,
              kind: 'fact', correct: true, difficulty: 'medium');
          onAnswered();
        };
      case 'recall':
        title = bn ? 'মনে করে লিখুন' : 'Recall prompt due';
        body = bn
            ? 'একটি মনে-করার প্রশ্ন আজ বাকি আছে।'
            : 'A recall prompt is due today.';
        actionLabel = bn ? 'খুলুন' : 'Open recall';
        onAction = () => onOpenTab(1);
      case 'mistake':
        title = bn ? 'ভুলের খাতা' : 'Mistake due';
        body = item.mistake?.question ??
            (bn ? 'একটি ভুল আজ আবার দেখতে হবে।' : 'A mistake is due again.');
        actionLabel = bn ? 'খুলুন' : 'Open mistakes';
        onAction = () => onOpenTab(2);
      case 'missed':
        // Interactive card below; handled after switch.
        return _MissedStudyCardView(
          card: item.missedCard!,
          state: state,
          onAnswered: onAnswered,
        );
      default:
        title = titleCase(item.headword ?? (bn ? 'শব্দ' : 'Word'));
        body = bn
            ? 'এই শব্দটির পুনরালোচনা আজ বাকি।'
            : 'This word is due for review today.';
        actionLabel = bn ? 'দেখা হয়েছে' : 'Mark reviewed';
        onAction = () async {
          await state.recordReviewAnswer(item.key,
              kind: 'word', correct: true, difficulty: 'medium');
          onAnswered();
        };
    }
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppType.title),
          const SizedBox(height: AppSpacing.s8),
          Text(
            storyDigits(body, lang),
            style: AppType.body.copyWith(
              color: AppColors.secondaryFor(brightness),
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
          NirjasButton(label: actionLabel, onPressed: onAction),
        ],
      ),
    );
  }

  Future<void> _answerWord(
    BuildContext context,
    ({Edition edition, VocabWord word}) current,
    bool known,
    String difficulty,
  ) async {
    final due = state.orderedDueRevisionWords();
    if (due.isEmpty) return;
    await state.setWordResult(
      current.edition.date,
      current.word.headword,
      known,
    );
    // The 1/7/30-day ladder runs alongside the existing word SRS.
    await state.recordReviewAnswer(
      state.wordKey(current.edition.date, current.word.headword),
      kind: 'word',
      correct: known,
      difficulty: difficulty,
    );
    if (known) {
      await state.clearGuessCorrectWord(
        current.edition.date,
        current.word.headword,
      );
    }
    onAnswered();
    // Answering removes this word from the due list, so the same
    // index now points at the next word. Advancing by one (the
    // old code) skipped a word after every answer.
    final remaining = state.orderedDueRevisionWords();
    onIndex(remaining.isEmpty ? 0 : index.clamp(0, remaining.length - 1));
  }
}

class _UpcomingRow extends StatelessWidget {
  final ReviewQueueItem item;
  final AppState state;

  const _UpcomingRow({required this.item, required this.state});

  @override
  Widget build(BuildContext context) {
    final lang = state.lang;
    final label = switch (item.kind) {
      'mistake' => lang == 'bn' ? 'ভুলের খাতা' : 'Mistake Bank',
      'recall' => lang == 'bn' ? 'মনে করে লিখুন' : 'Recall',
      'fact' => lang == 'bn' ? 'বদলে যাওয়া তথ্য' : 'Updated fact',
      'missed' => item.missedCard?.question ??
          (lang == 'bn' ? 'আবার পড়ার কার্ড' : 'Missed card'),
      _ => titleCase(item.headword ?? (lang == 'bn' ? 'শব্দ' : 'Word')),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s8),
      child: Row(
        children: [
          Icon(
            item.kind == 'mistake'
                ? Icons.error_outline
                : item.kind == 'recall'
                    ? Icons.edit_note_outlined
                    : item.kind == 'missed'
                        ? Icons.bookmark_border
                        : Icons.refresh,
            size: AppIconSizes.small,
            color: AppColors.secondaryFor(Theme.of(context).brightness),
          ),
          const SizedBox(width: AppSpacing.s8),
          Expanded(
            child: Text(
              label,
              style: AppType.body.copyWith(
                color: AppColors.inkFor(Theme.of(context).brightness),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            formatEditionDate(item.due, lang),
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

/// Tab 1 — free recall: one prompt at a time from the stories' own
/// recall cards / exam Q&A. Type or recall the answer, reveal, then
/// mark yourself right or wrong (self-marking — no automated
/// Bengali scoring). Due prompts come first.
class _FreeRecallTab extends StatelessWidget {
  final AppState state;
  final int index;
  final bool revealed;
  final TextEditingController controller;
  final ValueChanged<int> onIndex;
  final VoidCallback onReveal;
  final VoidCallback onMarked;

  const _FreeRecallTab({
    required this.state,
    required this.index,
    required this.revealed,
    required this.controller,
    required this.onIndex,
    required this.onReveal,
    required this.onMarked,
  });

  @override
  Widget build(BuildContext context) {
    final prompts = state.freeRecallPrompts();
    // Due prompts first (they have a schedule due today or earlier),
    // then prompts never tried, then the rest.
    final today = DateTime.now();
    int rank(FreeRecallPrompt p) {
      final entry = state.reviewSchedule[p.key];
      if (entry == null) return 1;
      final due = DateTime.tryParse(entry.due);
      if (due == null) return 1;
      final day = DateTime(due.year, due.month, due.day);
      final now = DateTime(today.year, today.month, today.day);
      return day.isAfter(now) ? 2 : 0;
    }

    prompts.sort((a, b) => rank(a).compareTo(rank(b)));
    if (prompts.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        children: [
          NirjasEmptyState(
            sentence: state.lang == 'bn'
                ? 'এই সংস্করণগুলোতে নিজেকে যাচাই করার কার্ড নেই। আগে একটি খবর পড়ুন, তারপর এখানে ফিরে আসুন।'
                : 'These editions have no self-check cards yet. Read a story first, then come back here.',
            actionLabel: state.lang == 'bn' ? 'খবর পড়ুন' : 'Read a story',
            onAction: () => Navigator.of(context).pop(),
          ),
        ],
      );
    }
    final prompt = prompts[index.clamp(0, prompts.length - 1)];
    final entry = state.reviewSchedule[prompt.key];
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screen),
      children: [
        NirjasProgressBar(
          fraction: (index.clamp(0, prompts.length - 1) + 1) / prompts.length,
          label: storyDigits(
              '${index.clamp(0, prompts.length - 1) + 1} / ${prompts.length}',
              state.lang),
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          prompt.isExamQa
              ? (state.lang == 'bn'
                  ? 'পরীক্ষায় যেভাবে আসে। খবরের নিজের প্রশ্ন'
                  : "As it comes in the exam. The story's own question")
              : (state.lang == 'bn'
                  ? 'নিজেকে যাচাই করুন। খবরের নিজের কার্ড'
                  : "Check yourself. The story's own card"),
          style: AppType.caption.copyWith(
            height: 1.65,
            color: AppColors.secondaryFor(Theme.of(context).brightness),
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        NirjasBlock(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                prompt.question,
                style: AppType.headline.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness),
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              TextField(
                controller: controller,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: state.lang == 'bn'
                      ? 'আপনার উত্তর লিখুন (ঐচ্ছিক)'
                      : 'Write your answer (optional)',
                  hintText: state.lang == 'bn'
                      ? 'মনে করে লিখুন, তারপর উত্তর দেখুন'
                      : 'Recall and write, then reveal the answer',
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              if (revealed) ...[
                NirjasReadingBlock(
                  child: Text(
                    prompt.answer,
                    textAlign: TextAlign.justify,
                    style: AppType.body.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness),
                    ),
                  ),
                ),
                if (entry != null) ...[
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    storyDigits(
                      state.lang == 'bn'
                          ? 'পরের যাচাই: ${formatEditionDate(entry.due, state.lang)}'
                          : 'Next check: ${formatEditionDate(entry.due, state.lang)}',
                      state.lang,
                    ),
                    style: AppType.caption.copyWith(
                      height: 1.65,
                      color:
                          AppColors.secondaryFor(Theme.of(context).brightness),
                    ),
                  ),
                ],
              ],
              const SizedBox(height: AppSpacing.s16),
              NirjasButton(
                label: revealed ? state.t('hideAnswer') : state.t('showAnswer'),
                variant: NirjasButtonVariant.secondary,
                onPressed: onReveal,
              ),
            ],
          ),
        ),
        if (revealed) ...[
          const SizedBox(height: AppSpacing.s16),
          Text(
            state.lang == 'bn'
                ? 'নিজে যাচাই করুন। ঠিক হলে ১ দিন পর, তারপর ৭ ও ৩০ দিন পর আবার ফিরবে। ভুল হলে আগামীকাল আবার আসবে।'
                : 'Check yourself. If correct, it returns after 1 day, then 7 and 30 days. If wrong, it returns tomorrow.',
            style: AppType.caption.copyWith(
              height: 1.65,
              color: AppColors.secondaryFor(Theme.of(context).brightness),
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
          Row(
            children: [
              Expanded(
                child: NirjasButton(
                  label: state.lang == 'bn' ? 'ভুল হয়েছে' : 'I got it wrong',
                  variant: NirjasButtonVariant.secondary,
                  onPressed: () => _mark(prompt, false),
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              Expanded(
                child: NirjasButton(
                  label: state.lang == 'bn' ? 'ঠিক হয়েছে' : 'I got it right',
                  onPressed: () => _mark(prompt, true),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Future<void> _mark(FreeRecallPrompt prompt, bool correct) async {
    await state.recordReviewAnswer(
      prompt.key,
      kind: 'recall',
      correct: correct,
    );
    onMarked();
    final total = state.freeRecallPrompts().length;
    onIndex(total == 0 ? 0 : (index + 1) % total);
  }
}

/// Tab 2 — the Mistake Bank. The rule is stated plainly at the top:
/// a mistake leaves the bank only after 3 correct retries in a row.
/// Each row shows its streak (●●○); tapping "চেষ্টা করুন" opens a
/// free-recall retry — question, your answer, reveal, self-mark.
class _MistakeBankTab extends StatelessWidget {
  final AppState state;
  final Mistake? retryMistake;
  final bool retryRevealed;
  final TextEditingController retryController;
  final ValueChanged<Mistake> onRetry;
  final VoidCallback onRetryReveal;
  final VoidCallback onRetryDone;

  const _MistakeBankTab({
    required this.state,
    required this.retryMistake,
    required this.retryRevealed,
    required this.retryController,
    required this.onRetry,
    required this.onRetryReveal,
    required this.onRetryDone,
  });

  @override
  Widget build(BuildContext context) {
    final active = state.activeMistakes;
    final brightness = Theme.of(context).brightness;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screen),
      children: [
        NirjasBlock(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                state.lang == 'bn' ? 'ভুলের খাতা' : 'Mistake Bank',
                style: AppType.headline.copyWith(
                  color: AppColors.inkFor(brightness),
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                state.lang == 'bn'
                    ? 'ভুল উত্তরগুলো এখানে জমা হয়। একটি ভুল তখনই খাতা থেকে মুছে যাবে, যখন টানা ৩ বার ঠিক করবেন। মাঝে একবার ভুল হলে গোনা আবার শূন্য থেকে শুরু হবে।'
                    : 'Wrong answers collect here. A mistake leaves the bank only when you get it right 3 times in a row. One wrong answer in between restarts the count from zero.',
                textAlign: TextAlign.justify,
                style: AppType.body.copyWith(
                  color: AppColors.secondaryFor(brightness),
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              Text(
                storyDigits(
                  state.lang == 'bn'
                      ? 'বাকি: ${active.length}টি • মুছে গেছে: ${state.mistakesClearedCount}টি'
                      : 'Remaining: ${active.length} • Cleared: ${state.mistakesClearedCount}',
                  state.lang,
                ),
                style: AppType.bodyStrong.copyWith(
                  color: AppColors.inkFor(brightness),
                ),
              ),
            ],
          ),
        ),
        if (retryMistake != null) ...[
          const SizedBox(height: AppSpacing.s16),
          NirjasBlock(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  retryMistake!.question,
                  style: AppType.headline.copyWith(
                    color: AppColors.inkFor(brightness),
                  ),
                ),
                const SizedBox(height: AppSpacing.s12),
                TextField(
                  controller: retryController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: state.lang == 'bn'
                        ? 'আপনার উত্তর লিখুন (ঐচ্ছিক)'
                        : 'Write your answer (optional)',
                  ),
                ),
                const SizedBox(height: AppSpacing.s12),
                if (retryRevealed) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.check,
                          size: AppIconSizes.small,
                          color: AppColors.successFor(brightness)),
                      const SizedBox(width: AppSpacing.s8),
                      Expanded(
                        child: Text(
                          state.lang == 'bn'
                              ? 'সঠিক উত্তর: ${retryMistake!.correct}'
                              : 'Correct answer: ${retryMistake!.correct}',
                          style: AppType.bodyStrong.copyWith(
                            color: AppColors.successFor(brightness),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (retryMistake!.explanation != null) ...[
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      retryMistake!.explanation!,
                      textAlign: TextAlign.justify,
                      style: AppType.body.copyWith(
                        color: AppColors.secondaryFor(brightness),
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: AppSpacing.s12),
                NirjasButton(
                  label: retryRevealed
                      ? state.t('hideAnswer')
                      : state.t('showAnswer'),
                  variant: NirjasButtonVariant.secondary,
                  onPressed: onRetryReveal,
                ),
                if (retryRevealed) ...[
                  const SizedBox(height: AppSpacing.s12),
                  Row(
                    children: [
                      Expanded(
                        child: NirjasButton(
                          label: state.lang == 'bn'
                              ? 'ভুল হয়েছে'
                              : 'I got it wrong',
                          variant: NirjasButtonVariant.secondary,
                          onPressed: () => _markRetry(false),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.s8),
                      Expanded(
                        child: NirjasButton(
                          label: state.lang == 'bn'
                              ? 'ঠিক হয়েছে'
                              : 'I got it right',
                          onPressed: () => _markRetry(true),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.s16),
        if (active.isEmpty)
          Text(
            state.lang == 'bn'
                ? (state.mistakes.isEmpty
                    ? 'এখনো কোনো ভুল জমা হয়নি। কুইজ দিলে ভুল উত্তরগুলো এখানে আসবে।'
                    : 'সব ভুল মুছে গেছে। টানা ৩ বার ঠিক করে খাতা খালি করেছেন।')
                : (state.mistakes.isEmpty
                    ? 'No mistakes collected yet. Wrong quiz answers will appear here.'
                    : 'All mistakes cleared. You emptied the bank with 3 correct answers in a row.'),
            textAlign: TextAlign.justify,
            style: AppType.body.copyWith(
              color: AppColors.secondaryFor(brightness),
            ),
          )
        else
          for (final m in active)
            _MistakeRow(
              mistake: m,
              streak: state.mistakeStreak(m),
              state: state,
              onRetry: () => onRetry(m),
            ),
      ],
    );
  }

  Future<void> _markRetry(bool correct) async {
    if (retryMistake == null) return;
    await state.recordMistakeAnswer(retryMistake!, correct);
    onRetryDone();
  }
}

class _MistakeRow extends StatelessWidget {
  final Mistake mistake;
  final int streak;
  final AppState state;
  final VoidCallback onRetry;

  const _MistakeRow({
    required this.mistake,
    required this.streak,
    required this.state,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            mistake.question,
            style: AppType.headline.copyWith(
              color: AppColors.inkFor(brightness),
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            state.lang == 'bn'
                ? 'আপনার উত্তর: ${mistake.chosen.isEmpty ? 'দেওয়া হয়নি' : mistake.chosen}'
                : 'Your answer: ${mistake.chosen.isEmpty ? 'not given' : mistake.chosen}',
            style: AppType.body.copyWith(
              color: AppColors.errorFor(brightness),
            ),
          ),
          Text(
            state.lang == 'bn'
                ? 'সঠিক উত্তর: ${mistake.correct}'
                : 'Correct answer: ${mistake.correct}',
            style: AppType.body.copyWith(
              color: AppColors.successFor(brightness),
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
          Row(
            children: [
              // Streak dots: filled = correct in a row, outlined =
              // still needed. Text label too, so meaning never rests
              // on colour or dots alone.
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.s4),
                  child: Icon(
                    i < streak
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    size: AppIconSizes.control,
                    color: i < streak
                        ? AppColors.successFor(brightness)
                        : AppColors.faintFor(brightness),
                  ),
                ),
              const SizedBox(width: AppSpacing.s8),
              Expanded(
                child: Text(
                  storyDigits(
                    state.lang == 'bn'
                        ? 'টানা $streak / 3 বার ঠিক'
                        : '$streak / 3 correct in a row',
                    state.lang,
                  ),
                  style: AppType.caption.copyWith(
                    height: 1.65,
                    color: AppColors.secondaryFor(brightness),
                  ),
                ),
              ),
              NirjasButton(
                label: state.lang == 'bn' ? 'চেষ্টা করুন' : 'Try again',
                variant: NirjasButtonVariant.secondary,
                onPressed: onRetry,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Rudro 2026-12-19 — a missed story practice card in আজকের পড়া:
/// question first, reveal, then মনে ছিল (reschedule 7 → 30 days,
/// then cleared) or আবার পড়ব (back tomorrow). Bengali-first;
/// follows the card's own language, not the interface language.
class _MissedStudyCardView extends StatefulWidget {
  final MissedStudyCard card;
  final AppState state;
  final VoidCallback onAnswered;
  const _MissedStudyCardView({
    required this.card,
    required this.state,
    required this.onAnswered,
  });

  @override
  State<_MissedStudyCardView> createState() => _MissedStudyCardViewState();
}

class _MissedStudyCardViewState extends State<_MissedStudyCardView> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final bn = card.lang == 'bn';
    final brightness = Theme.of(context).brightness;
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            bn ? 'আবার পড়ার কার্ড' : 'Missed card',
            style: AppType.label.copyWith(
              color: AppColors.secondaryFor(brightness),
            ),
          ),
          if (card.headline.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s4),
            Text(
              card.headline,
              style: AppType.caption.copyWith(
                height: 1.65,
                color: AppColors.secondaryFor(brightness),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.s8),
          Text(card.question, style: AppType.title),
          const SizedBox(height: AppSpacing.s12),
          if (!_revealed)
            NirjasButton(
              label: bn ? 'উত্তর দেখুন' : 'Reveal answer',
              variant: NirjasButtonVariant.secondary,
              onPressed: () => setState(() => _revealed = true),
            )
          else ...[
            Text(
              card.answer,
              style: AppType.body.copyWith(
                color: AppColors.inkFor(brightness),
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
            Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                NirjasButton(
                  label: bn ? 'আবার পড়ব' : 'Review again',
                  variant: NirjasButtonVariant.secondary,
                  onPressed: () async {
                    await widget.state.recordMissedStudyCardReview(
                        card.key,
                        remembered: false);
                    widget.onAnswered();
                  },
                ),
                NirjasButton(
                  label: bn ? 'মনে ছিল' : 'Got it',
                  onPressed: () async {
                    await widget.state.recordMissedStudyCardReview(
                        card.key,
                        remembered: true);
                    widget.onAnswered();
                  },
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              bn
                  ? 'মনে ছিল: ৭ দিন পর, তারপর ৩০ দিন পর আবার আসবে; তারপর শেষ। আবার পড়ব: আগামীকাল ফিরবে।'
                  : 'Got it: returns in 7 days, then 30 days, then done. Review again: returns tomorrow.',
              style: AppType.caption.copyWith(
                height: 1.65,
                color: AppColors.secondaryFor(brightness),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
