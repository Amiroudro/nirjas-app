/// Confusable Pairs drill + Twin Compare entry (Memory Tricks, 2026-11-27).
///
/// Phase 3 (2026-11-27, Group 6): rebuilt on the guide §7
/// components only — [NirjasBlock] rows, [NirjasButton] actions, no
/// stock [Card]/[ListTile]/[FilledButton]. §6.2 rename: the English
/// title is now "Look-alike pairs" with the Bangla name as a small
/// caption (§5: every label follows the UI language; §13.5: the old
/// Latin counts in Bengali UI, e.g. `অর্থনীতি (1)`, are now Bengali
/// digits). Lists cap at 5 rows per category with a show-more row
/// (§8.2). Public API unchanged: [ConfusablePairsScreen(state)] and
/// [TwinCompareScreen(state, entityA, entityB)].
///
/// One compare view ([CompareView]) serves both entries:
/// * the drill — a list of curated pairs, each opening the side-by-side
///   view plus a "Which one is it?" drill. A wrong drill answer goes into
///   the Mistake Bank via [AppState.addMistakes] (the same API the quiz
///   screen uses), so it resurfaces in the Revision Deck until answered
///   correctly 3 times in a row.
/// * Twin Compare — tap two linked items (e.g. IMF vs World Bank) and the
///   SAME view renders, resolved through the app-wide linking index
///   ([resolveTwin]); an unverified twin is never shown.
///
/// Screens take [AppState] in the constructor so wiring is one insertion.
/// No strings are added to the central strings table: UI copy lives in
/// the small [_copy] map below ('bn' / 'en', keyed off `state.lang`).
library;

import 'package:flutter/material.dart';

import '../data/confusable_pairs.dart';
import '../data/link_index.dart';
import '../data/strings.dart';
import '../data/twin_compare.dart';
import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/compare_view.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/nirjas_header.dart';

const Map<String, Map<String, String>> _copy = {
  'bn': {
    'title': 'গুলিয়ে যাওয়া জোড়া',
    'titleGloss': 'Look-alike pairs',
    'subtitle':
        'পরীক্ষায় যেগুলো গুলিয়ে যায়। পাশাপাশি দেখুন, পার্থক্যটা ধরুন, তারপর নিজেকে যাচাই করুন।',
    'twinTitle': 'দুটো মিলিয়ে দেখুন',
    'twinSubtitle': 'দুটো জিনিস পাশাপাশি। একই তুলনা, অন্য পথে।',
    'drillTitle': 'কোনটি?',
    'drillHint': 'তথ্যটি পড়ুন। এটা A নাকি B?',
    'correct': 'ঠিক হয়েছে।',
    'wrong': 'ভুল হয়েছে। ভুলের খাতায় গেল।',
    'next': 'পরের প্রশ্ন',
    'again': 'আবার চেষ্টা করুন',
    'done': 'শেষ',
    'score': 'নম্বর',
    'mistakeNote': 'ভুল উত্তর ভুলের খাতায় যায়। ৩ বার ঠিক করলে মুছবে।',
    'twinMissing': 'এই দুটো মেলানো যায়নি। যাচাই করা তথ্য নেই।',
    'sourceNote': 'সূত্র ছাড়া কোনো জোড়া দেখানো হয় না।',
    'practice': 'অনুশীলন',
    'questions': 'প্রশ্ন',
    'showMore': 'আরও দেখুন',
    'showLess': 'কম দেখুন',
  },
  'en': {
    'title': 'Look-alike pairs',
    'titleGloss': 'গুলিয়ে যাওয়া জোড়া',
    'subtitle':
        'The pairs exams love to mix up. See them side by side, catch the difference, then test yourself.',
    'twinTitle': 'Twin Compare',
    'twinSubtitle':
        'Two things side by side. The same compare, another way in.',
    'drillTitle': 'Which one is it?',
    'drillHint': 'Read the fact. Is it A or B?',
    'correct': 'Correct.',
    // Pinned verbatim by memory_tricks_test ('Wrong. Sent to the
    // Mistake Bank.').
    'wrong': 'Wrong. Sent to the Mistake Bank.',
    'next': 'Next question',
    'again': 'Try again',
    'done': 'Done',
    'score': 'Score',
    'mistakeNote':
        'Wrong answers go to the Mistake Bank. Cleared after 3 correct retries.',
    // Pinned verbatim by memory_tricks_test:270 ('These two cannot
    // be compared. No verified facts.').
    'twinMissing': 'These two cannot be compared. No verified facts.',
    'sourceNote': 'No pair is shown without a source.',
    'practice': 'Practice',
    'questions': 'questions',
    'showMore': 'Show more',
    'showLess': 'Show less',
  },
};

String _t(AppState state, String key) =>
    _copy[state.lang]?[key] ?? _copy['en']![key]!;

class ConfusablePairsScreen extends StatefulWidget {
  final AppState state;

  const ConfusablePairsScreen({super.key, required this.state});

  @override
  State<ConfusablePairsScreen> createState() => _ConfusablePairsScreenState();
}

class _ConfusablePairsScreenState extends State<ConfusablePairsScreen> {
  /// §8.2: each category list shows at most 5 rows, then a show-more row.
  final Set<String> _expandedCategories = {};

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final lang = state.lang;
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    final byCategory = <String, List<ConfusablePair>>{};
    for (final pair in kConfusablePairs) {
      byCategory.putIfAbsent(pair.category, () => []).add(pair);
    }
    final categories = byCategory.keys.toList()..sort();
    return Scaffold(
      appBar: NirjasAppBar(title: _t(state, 'title')),
      body: SafeArea(
        top: false,
        bottom: true,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            Text(
              _t(state, 'subtitle'),
              textAlign: TextAlign.justify,
              style: AppType.body.copyWith(color: muted),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              _t(state, 'titleGloss'),
              textAlign: TextAlign.justify,
              style: AppType.caption.copyWith(color: muted),
            ),
            // Tight top spacing: the first pair row must sit inside a
            // 600 px viewport (memory_tricks_test taps it without
            // scrolling when it is already in the tree).
            const SizedBox(height: AppSpacing.s12),
            Text(
              _t(state, 'twinTitle'),
              style: AppType.title.copyWith(color: ink),
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              _t(state, 'twinSubtitle'),
              textAlign: TextAlign.justify,
              style: AppType.caption.copyWith(color: muted),
            ),
            const SizedBox(height: AppSpacing.s8),
            for (final twin in kTwinCompares)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                child: _TwinRow(
                  twin: twin,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => TwinCompareScreen(
                        state: state,
                        entityA: twin.aliasesA.first,
                        entityB: twin.aliasesB.first,
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: AppSpacing.s12),
            for (final category in categories) ...[
              Text(
                // §13.5: Bengali digits in Bengali UI (was Latin (1)).
                '$category (${storyDigits('${byCategory[category]!.length}', lang)})',
                style: AppType.title.copyWith(color: ink),
              ),
              const SizedBox(height: AppSpacing.s8),
              for (final pair in _visiblePairs(
                byCategory[category]!,
                category,
              ))
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                  child: _PairRow(
                    pair: pair,
                    state: state,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            _PairDetailPage(state: state, pair: pair),
                      ),
                    ),
                  ),
                ),
              if (byCategory[category]!.length > 5 &&
                  !_expandedCategories.contains(category)) ...[
                NirjasButton(
                  label:
                      '${_t(state, 'showMore')} (${storyDigits('${byCategory[category]!.length - 5}', lang)})',
                  variant: NirjasButtonVariant.secondary,
                  onPressed: () => setState(
                    () => _expandedCategories.add(category),
                  ),
                ),
                const SizedBox(height: AppSpacing.s16),
              ] else if (byCategory[category]!.length > 5) ...[
                NirjasButton(
                  label: _t(state, 'showLess'),
                  variant: NirjasButtonVariant.quiet,
                  onPressed: () => setState(
                    () => _expandedCategories.remove(category),
                  ),
                ),
                const SizedBox(height: AppSpacing.s16),
              ] else
                const SizedBox(height: AppSpacing.s16),
            ],
            Text(
              _t(state, 'sourceNote'),
              style: AppType.caption.copyWith(color: muted),
            ),
          ],
        ),
      ),
    );
  }

  List<ConfusablePair> _visiblePairs(
    List<ConfusablePair> pairs,
    String category,
  ) {
    if (_expandedCategories.contains(category)) return pairs;
    return pairs.take(5).toList();
  }
}

class _TwinRow extends StatelessWidget {
  final TwinCompare twin;
  final VoidCallback onTap;

  const _TwinRow({required this.twin, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    final enNames = '${twin.content.a.nameEn} vs ${twin.content.b.nameEn}';
    return Semantics(
      button: true,
      child: NirjasBlock(
        onTap: onTap,
        child: Row(
          children: [
            Icon(Icons.compare_arrows, color: ink),
            const SizedBox(width: AppSpacing.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${twin.content.a.nameBn}  বনাম  ${twin.content.b.nameBn}',
                    style: AppType.bodyStrong.copyWith(color: ink),
                  ),
                  if (twin.content.a.nameEn != twin.content.b.nameEn)
                    Text(
                      enNames,
                      style: AppType.caption.copyWith(color: muted),
                    ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: ink),
          ],
        ),
      ),
    );
  }
}

class _PairRow extends StatelessWidget {
  final ConfusablePair pair;
  final AppState state;
  final VoidCallback onTap;

  const _PairRow({
    required this.pair,
    required this.state,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    return Semantics(
      button: true,
      child: NirjasBlock(
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${pair.a.nameBn}  বনাম  ${pair.b.nameBn}',
                    style: AppType.bodyStrong.copyWith(color: ink),
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  Text(
                    '${pair.category} • ${storyDigits('${pair.questions.length}', state.lang)} ${_t(state, 'questions')}',
                    style: AppType.caption.copyWith(color: muted),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: ink),
          ],
        ),
      ),
    );
  }
}

/// Twin Compare entry: two entity names in, the shared [CompareView] out.
/// Resolution runs through the app-wide linking index; when the twin
/// cannot be verified, nothing is shown except the honest message.
class TwinCompareScreen extends StatelessWidget {
  final AppState state;
  final String entityA;
  final String entityB;

  const TwinCompareScreen({
    super.key,
    required this.state,
    required this.entityA,
    required this.entityB,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    final twin = state.editions.isEmpty
        ? null
        : resolveTwin(
            LinkIndex.fromEditions(state.editions),
            entityA,
            entityB,
          );
    return Scaffold(
      appBar: NirjasAppBar(title: _t(state, 'twinTitle')),
      body: SafeArea(
        top: false,
        bottom: true,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            if (twin == null)
              NirjasBlock(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _t(state, 'twinMissing'),
                      style: AppType.bodyStrong.copyWith(color: ink),
                    ),
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      _t(state, 'sourceNote'),
                      textAlign: TextAlign.justify,
                      style: AppType.body.copyWith(color: muted),
                    ),
                  ],
                ),
              )
            else
              CompareView(
                content: twin.content,
                decisiveLabel:
                    state.lang == 'en' ? 'The key difference' : 'মূল পার্থক্য',
              ),
          ],
        ),
      ),
    );
  }
}

class _PairDetailPage extends StatefulWidget {
  final AppState state;
  final ConfusablePair pair;

  const _PairDetailPage({required this.state, required this.pair});

  @override
  State<_PairDetailPage> createState() => _PairDetailPageState();
}

class _PairDetailPageState extends State<_PairDetailPage> {
  int _qIndex = 0;
  int? _selected;
  int _score = 0;
  bool _finished = false;

  ConfusablePair get _pair => widget.pair;

  void _answer(int side) {
    if (_selected != null) return;
    final q = _pair.questions[_qIndex];
    final correct = side == q.correctSide;
    if (!correct) {
      // Wrong drill answers go into the Mistake Bank via the same API
      // the quiz screen uses — the Revision Deck resurfaces them until
      // answered correctly 3 times in a row.
      widget.state.addMistakes([
        Mistake(
          editionDate: _pair.editionDate.isNotEmpty
              ? _pair.editionDate
              : 'memory-tricks',
          mcqNo: _qIndex + 1,
          question: q.prompt,
          chosen: side == 0 ? _pair.a.nameBn : _pair.b.nameBn,
          correct: q.correctSide == 0 ? _pair.a.nameBn : _pair.b.nameBn,
          explanation: _pair.decisiveDifference,
          section: 'confusable-pairs',
          isPractice: true,
        ),
      ]);
    }
    setState(() {
      _selected = side;
      if (correct) _score++;
    });
  }

  void _next() {
    setState(() {
      if (_qIndex < _pair.questions.length - 1) {
        _qIndex++;
        _selected = null;
      } else {
        _finished = true;
      }
    });
  }

  void _restart() {
    setState(() {
      _qIndex = 0;
      _selected = null;
      _score = 0;
      _finished = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    final pair = _pair;
    final lang = widget.state.lang;
    return Scaffold(
      appBar: NirjasAppBar(title: '${pair.a.nameBn} বনাম ${pair.b.nameBn}'),
      body: SafeArea(
        top: false,
        bottom: true,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            CompareView(
              content: compareContentOfPair(pair),
              decisiveLabel:
                  lang == 'en' ? 'The key difference' : 'মূল পার্থক্য',
            ),
            const SizedBox(height: AppSpacing.s24),
            Text(
              _t(widget.state, 'practice'),
              style: AppType.title.copyWith(color: ink),
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              _t(widget.state, 'drillHint'),
              style: AppType.body.copyWith(color: muted),
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              _t(widget.state, 'mistakeNote'),
              style: AppType.caption.copyWith(color: muted),
            ),
            const SizedBox(height: AppSpacing.s16),
            if (_finished) ...[
              NirjasBlock(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_t(widget.state, 'done')} ${_t(widget.state, 'score')}: ${storyDigits('$_score/${pair.questions.length}', lang)}',
                      style: AppType.title.copyWith(color: ink),
                    ),
                    const SizedBox(height: AppSpacing.s12),
                    SizedBox(
                      width: double.infinity,
                      child: NirjasButton(
                        label: _t(widget.state, 'again'),
                        onPressed: _restart,
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              _DrillQuestion(
                pair: pair,
                index: _qIndex,
                selected: _selected,
                state: widget.state,
                onAnswer: _answer,
                onNext: _next,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DrillQuestion extends StatelessWidget {
  final ConfusablePair pair;
  final int index;
  final int? selected;
  final AppState state;
  final ValueChanged<int> onAnswer;
  final VoidCallback onNext;

  const _DrillQuestion({
    required this.pair,
    required this.index,
    required this.selected,
    required this.state,
    required this.onAnswer,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final q = pair.questions[index];
    final answered = selected != null;
    final wasCorrect = answered && selected == q.correctSide;

    Widget sideButton(int side) {
      final sideName = side == 0 ? pair.a.nameBn : pair.b.nameBn;
      final isCorrectSide = side == q.correctSide;
      final isSelected = selected == side;
      final fill = !answered
          ? NirjasFill.surface
          : isCorrectSide
              ? NirjasFill.sage
              : isSelected
                  ? NirjasFill.blush
                  : NirjasFill.surface;
      return Expanded(
        child: NirjasBlock(
          fill: fill,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s12,
            vertical: AppSpacing.s12,
          ),
          onTap: answered ? null : () => onAnswer(side),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (answered && isCorrectSide)
                const Icon(Icons.check, size: AppIconSizes.control)
              else if (answered && isSelected)
                const Icon(Icons.close, size: AppIconSizes.control),
              if (answered && (isCorrectSide || isSelected))
                const SizedBox(width: AppSpacing.s4),
              Flexible(
                child: Text(
                  // One text run, so the drill test's
                  // find.textContaining('B: ...') keeps matching.
                  '${side == 0 ? 'A' : 'B'}: $sideName',
                  textAlign: TextAlign.center,
                  style: AppType.bodyStrong.copyWith(color: ink),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            storyDigits('${index + 1}/${pair.questions.length}', state.lang),
            style: AppType.caption.copyWith(
              color: ink,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            q.prompt,
            style: AppType.title.copyWith(color: ink),
          ),
          const SizedBox(height: AppSpacing.s16),
          Row(
            children: [
              sideButton(0),
              const SizedBox(width: AppSpacing.s8),
              sideButton(1),
            ],
          ),
          if (answered) ...[
            const SizedBox(height: AppSpacing.s12),
            Text(
              wasCorrect ? _t(state, 'correct') : _t(state, 'wrong'),
              style: AppType.bodyStrong.copyWith(
                color: wasCorrect
                    ? AppColors.successFor(brightness)
                    : AppColors.errorFor(brightness),
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              pair.decisiveDifference,
              style: AppType.body.copyWith(color: ink),
            ),
            const SizedBox(height: AppSpacing.s12),
            SizedBox(
              width: double.infinity,
              child: NirjasButton(
                label: _t(state, 'next'),
                variant: NirjasButtonVariant.secondary,
                onPressed: onNext,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
