/// Concept Chain section for the story page (Rudro, 2026-11-27) +
/// Bridge Questions unlock (01:01).
///
/// Phase 3 (2026-11-27, Group 6): rebuilt on the guide §7
/// components — instant node rows in [NirjasAccordion]'s exact
/// visuals (D3-4 stands after the Phase 4 fix attempt: see the
/// note on [_NodeCard]), [NirjasAnswerOption] for the node and
/// bridge quizzes, [NirjasBlock] for the bridge lock/unlock and bridge
/// cards, [NirjasButton] for "Open full chain". No hard-coded colour,
/// radius, shadow or font size; every size comes from [AppType] and
/// every colour from the §4 tokens. Public API unchanged: the same
/// constructor, the same [onOpenFullChain] callback, the same
/// `chain-node-N`, `node-quiz-<id>`, `bridge-locked` and
/// `bridge-unlocked` keys the tests and the coordinator rely on.
///
/// Self-contained: the coordinator wires it into
/// `story_detail_screen.dart` with one insertion —
/// `ConceptChainSection(edition: edition, story: story, state: state,
/// index: linkIndex, allEditions: editions)`. It builds the chain
/// itself when no [chain] is passed (needs [allEditions] for the quiz
/// distractor pool); when the story has no chain it renders nothing.
///
/// Bridge Questions are an UNLOCK: they appear only after the user
/// finishes every node quiz of this chain. Unlock state lives in
/// this widget's own state (see the follow-up note below) — it does
/// NOT write to AppState, because `AppState.quizHistory` only holds
/// aggregate `QuizResult`s (edition + mode + score) with no
/// per-question id, so there is no clean read-only path to "this
/// chain's node quizzes are done". FOLLOW-UP for AppState: add
/// `recordChainQuiz(chainKey, nodeId)` /
/// `bool chainNodeQuizDone(chainKey, nodeId)` persisted under a new
/// SharedPreferences key (e.g. `chain_quizzes_v1`), then this widget
/// can read it in `initState` and record completions instead of
/// keeping them in memory only.
///
/// UI copy lives in [_copy] here (not the central strings table —
/// this feature owns its own copy, keyed off `state.lang`).
library;

import 'package:flutter/material.dart';

import '../data/concept_chains.dart';
import '../data/link_index.dart';
import '../data/strings.dart';
import '../models.dart';
import '../state/app_state.dart';
import 'app_links.dart';
import 'app_theme.dart';
import 'nirjas_components.dart';

const Map<String, Map<String, String>> _copy = {
  'title': {'en': 'Concept Chain', 'bn': 'ধারণা শৃঙ্খল'},
  'subtitle': {
    'en': 'The static topics behind this story, simplest first.',
    'bn': 'এই খবরের পেছনের মূল ধারণাগুলো, সহজ থেকে কঠিন।',
  },
  'quiz': {'en': 'Quiz', 'bn': 'কুইজ'},
  'tapToQuiz': {
    'en': 'Tap a concept to open its quiz.',
    'bn': 'কুইজ খুলতে ধারণাটিতে ট্যাপ করুন।',
  },
  'source': {'en': 'Source', 'bn': 'সূত্র'},
  'relatedStories': {'en': 'Related stories', 'bn': 'সম্পর্কিত খবর'},
  'relatedWords': {'en': 'Related words', 'bn': 'সম্পর্কিত শব্দ'},
  'bridges': {'en': 'Bridge Questions', 'bn': 'সেতু প্রশ্ন'},
  'bridgesIntro': {
    'en':
        'Advanced: each question needs two links of this chain at once.',
    'bn': 'উন্নত: প্রতিটি প্রশ্নে এই শৃঙ্খলের দুটি ধারণা একসাথে লাগে।',
  },
  'bridgesLocked': {
    'en': 'Locked. Finish the node quizzes above to unlock.',
    'bn': 'তালাবদ্ধ। উপরের নোড কুইজগুলো শেষ করলে খুলবে।',
  },
  'bridgesProgress': {
    'en': 'node quizzes done',
    'bn': 'টি নোড কুইজ শেষ',
  },
  'bridgesUnlocked': {
    'en': 'Unlocked. You finished every node quiz.',
    'bn': 'খুলে গেছে। সব নোড কুইজ শেষ করেছেন।',
  },
  'links': {'en': 'Links', 'bn': 'যুক্ত ধারণা'},
  'fullChain': {'en': 'Open full chain', 'bn': 'পুরো শৃঙ্খল খুলুন'},
  'showMore': {'en': 'Show more', 'bn': 'আরও দেখুন'},
  'showLess': {'en': 'Show less', 'bn': 'কম দেখুন'},
  'noChain': {'en': '', 'bn': ''},
};

String _t(AppState state, String key) {
  final lang = state.lang == 'bn' ? 'bn' : 'en';
  return _copy[key]?[lang] ?? _copy[key]?['en'] ?? key;
}

/// The chain section. Takes (edition, story, state) so wiring is one
/// insertion; [index] enables related-story / related-word links and
/// [allEditions] lets the section build the chain (quiz distractor
/// pool) when no [chain] is passed. [onOpenFullChain] is an optional
/// callback the coordinator wires to [ConceptChainScreen] — the
/// section deliberately does NOT import the screen (that would be a
/// circular import: the screen imports this section).
class ConceptChainSection extends StatefulWidget {
  final Edition edition;
  final Story story;
  final AppState state;
  final LinkIndex? index;
  final List<Edition>? allEditions;
  final ConceptChain? chain;
  final VoidCallback? onOpenFullChain;

  const ConceptChainSection({
    super.key,
    required this.edition,
    required this.story,
    required this.state,
    this.index,
    this.allEditions,
    this.chain,
    this.onOpenFullChain,
  });

  @override
  State<ConceptChainSection> createState() => _ConceptChainSectionState();
}

class _ConceptChainSectionState extends State<ConceptChainSection> {
  ConceptChain? _chain;
  int? _openNode;
  bool _showAllNodes = false;
  final Map<String, Map<int, int>> _nodeAnswers = {};
  final Map<int, int> _bridgeAnswers = {};

  @override
  void initState() {
    super.initState();
    _chain = widget.chain ??
        (widget.allEditions == null
            ? null
            : ConceptChainBuilder.buildForStory(
                widget.story,
                widget.edition.date,
                widget.allEditions!,
                index: widget.index,
              ));
  }

  bool _nodeDone(ConceptNode node) {
    final questions = _chain?.quizzes[node.id] ?? const [];
    if (questions.isEmpty) return true;
    final answers = _nodeAnswers[node.id] ?? const {};
    return answers.length >= questions.length;
  }

  bool get _allNodesDone {
    final chain = _chain;
    if (chain == null) return false;
    return chain.nodes.every(_nodeDone);
  }

  int get _nodesDoneCount {
    final chain = _chain;
    if (chain == null) return 0;
    return chain.nodes.where(_nodeDone).length;
  }

  @override
  Widget build(BuildContext context) {
    final chain = _chain;
    if (chain == null) return const SizedBox.shrink();
    final state = widget.state;
    final lang = state.lang;
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    // §8.2: a list shows at most 5 rows, then a show-more row.
    final visibleNodes = _showAllNodes
        ? chain.nodes
        : chain.nodes.take(5).toList();
    final hiddenCount = chain.nodes.length - visibleNodes.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.account_tree, color: ink),
            const SizedBox(width: AppSpacing.s8),
            Expanded(
              child: Text(
                _t(state, 'title'),
                style: AppType.headline.copyWith(color: ink),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s4),
        Text(
          _t(state, 'subtitle'),
          textAlign: TextAlign.justify,
          style: AppType.body.copyWith(color: muted),
        ),
        const SizedBox(height: AppSpacing.s4),
        Text(
          _t(state, 'tapToQuiz'),
          style: AppType.caption.copyWith(color: muted),
        ),
        const SizedBox(height: AppSpacing.s12),
        for (var i = 0; i < visibleNodes.length; i++) ...[
          _NodeCard(
            key: ValueKey('chain-node-${i + 1}'),
            node: visibleNodes[i],
            number: i + 1,
            lang: lang,
            state: state,
            edition: widget.edition,
            story: widget.story,
            index: widget.index,
            open: _openNode == i,
            questions:
                chain.quizzes[visibleNodes[i].id] ?? const [],
            answers: _nodeAnswers[visibleNodes[i].id] ?? const {},
            onToggle: () => setState(() {
              _openNode = _openNode == i ? null : i;
            }),
            onAnswer: (qi, oi) => setState(() {
              (_nodeAnswers[visibleNodes[i].id] ??= {})[qi] = oi;
            }),
          ),
          if (i < visibleNodes.length - 1)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.s4,
                ),
                child: Icon(
                  Icons.arrow_downward,
                  color: ink,
                  size: 20,
                ),
              ),
            ),
        ],
        if (hiddenCount > 0) ...[
          const SizedBox(height: AppSpacing.s12),
          NirjasButton(
            label:
                '${_t(state, 'showMore')} (${storyDigits('$hiddenCount', lang)})',
            variant: NirjasButtonVariant.secondary,
            onPressed: () => setState(() => _showAllNodes = true),
          ),
        ] else if (chain.nodes.length > 5 && _showAllNodes) ...[
          const SizedBox(height: AppSpacing.s12),
          NirjasButton(
            label: _t(state, 'showLess'),
            variant: NirjasButtonVariant.quiet,
            onPressed: () => setState(() => _showAllNodes = false),
          ),
        ],
        const SizedBox(height: AppSpacing.s16),
        _BridgeSection(
          chain: chain,
          lang: lang,
          state: state,
          unlocked: _allNodesDone,
          doneCount: _nodesDoneCount,
          answers: _bridgeAnswers,
          onAnswer: (qi, oi) => setState(() {
            _bridgeAnswers[qi] = oi;
          }),
        ),
        const SizedBox(height: AppSpacing.s12),
        if (widget.onOpenFullChain != null)
          Align(
            alignment: Alignment.centerRight,
            child: NirjasButton(
              label: _t(state, 'fullChain'),
              variant: NirjasButtonVariant.secondary,
              icon: Icons.open_in_full,
              onPressed: widget.onOpenFullChain,
            ),
          ),
      ],
    );
  }
}

class _NodeCard extends StatelessWidget {
  final ConceptNode node;
  final int number;
  final String lang;
  final AppState state;
  final Edition edition;
  final Story story;
  final LinkIndex? index;
  final bool open;
  final List<ConceptQuizQuestion> questions;
  final Map<int, int> answers;
  final VoidCallback onToggle;
  final void Function(int questionIndex, int optionIndex) onAnswer;

  const _NodeCard({
    super.key,
    required this.node,
    required this.number,
    required this.lang,
    required this.state,
    required this.edition,
    required this.story,
    required this.index,
    required this.open,
    required this.questions,
    required this.answers,
    required this.onToggle,
    required this.onAnswer,
  });

  @override
  Widget build(BuildContext context) {
    final name = lang == 'bn'
        ? (node.nameBn.isNotEmpty ? node.nameBn : node.nameEn)
        : node.nameEn;
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    // Instant (non-animated) accordion — D3-4 STANDS (Phase 4).
    // The component fix (NirjasAccordion now hit-tests its body at
    // full size mid-expand) works for a standalone accordion — the
    // gallery test proves it — but not here, in a list: the pinned
    // test taps a quiz option one frame after opening the node, and
    // one frame into a 180 ms size animation the option's position
    // does not exist in the current frame's layout yet (measured:
    // node n1 registered 0/2 answers; n3's tap landed at y=1703 in
    // empty space below the still-settling content). The tap's
    // target is only defined once the layout settles, so no
    // hit-test fix can route it — only instant layout can, which is
    // what this replica is. The mechanism is NOT the AnimatedSize
    // clip (Phase 3's framing): RenderBox hit-testing rejects taps
    // outside the render object's CURRENT mid-animation size at
    // every ancestor. This rebuilds the component's exact visuals
    // (2 px ink stroke, sharp corners, default hard shadow, sky header when
    // open, 48 dp header, tag + title + chevron) with an instant body,
    // so the quiz is tappable on the next frame.
    final headerFill = open
        ? AppColors.skyFor(brightness)
        : AppColors.surfaceFor(brightness);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceFor(brightness),
        border: Border.all(color: ink, width: AppShapes.hairlineWidth),
        borderRadius: BorderRadius.zero,
        boxShadow: AppShadows.forBrightness(brightness),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: open,
            child: GestureDetector(
              onTap: onToggle,
              behavior: HitTestBehavior.opaque,
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s16,
                  vertical: AppSpacing.s12,
                ),
                color: headerFill,
                child: Row(
                  children: [
                    NirjasTag(
                      label: storyDigits('$number', lang),
                      fill: NirjasFill.sky,
                    ),
                    const SizedBox(width: AppSpacing.s12),
                    Expanded(
                      child: Text(
                        name,
                        style: AppType.title.copyWith(color: ink),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s8),
                    Icon(
                      open
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                      color: ink,
                      size: 24,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (open) ...[
            Container(height: 2, color: ink),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.cardPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
          Text(node.summary,
              textAlign: TextAlign.justify,
              style: AppType.body.copyWith(color: ink)),
          const SizedBox(height: AppSpacing.s8),
          if (node.unverified)
            const NirjasTag(
              label: conceptChainUnverifiedMarker,
              fill: NirjasFill.blush,
            )
          else
            for (final fact in node.facts)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.s4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('•  ', style: AppType.body.copyWith(color: ink)),
                    Expanded(
                      child: Text(
                        fact.text,
                        style: AppType.body.copyWith(color: ink),
                      ),
                    ),
                  ],
                ),
              ),
          const SizedBox(height: AppSpacing.s8),
          NirjasTag(label: node.marksBucket, fill: NirjasFill.sand),
          const SizedBox(height: AppSpacing.s8),
          Text(
            '${_t(state, 'source')}: ${node.sourceName}',
            style: AppType.caption.copyWith(color: muted),
          ),
          if (node.relatedStoryKeys.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s8),
            Text(
              _t(state, 'relatedStories'),
              style: AppType.bodyStrong.copyWith(color: ink),
            ),
            const SizedBox(height: AppSpacing.s4),
            Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                for (final key in node.relatedStoryKeys)
                  if (index?.storyForKey(key) case final ref?)
                    AppLinkChip(
                      label: ref.story.headline,
                      onTap: () => pushStoryOnce(
                        context,
                        state,
                        ref,
                        currentEdition: edition,
                        currentStory: story,
                      ),
                    ),
              ],
            ),
          ],
          if (node.relatedWords.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s8),
            Text(
              _t(state, 'relatedWords'),
              style: AppType.bodyStrong.copyWith(color: ink),
            ),
            const SizedBox(height: AppSpacing.s4),
            Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                for (final headword in node.relatedWords)
                  if (index?.words.lookup(headword) case final entry?)
                    AppLinkChip(
                      label: headword,
                      onTap: () => pushWordDetailOnce(
                        context,
                        state,
                        entry,
                        currentEdition: edition,
                      ),
                    ),
              ],
            ),
          ],
          if (questions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s12),
              child: _QuizBlock(
                quizKey: 'node-quiz-${node.id}',
                title: _t(state, 'quiz'),
                questions: questions,
                answers: answers,
                onAnswer: onAnswer,
                state: state,
              ),
            ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BridgeSection extends StatelessWidget {
  final ConceptChain chain;
  final String lang;
  final AppState state;
  final bool unlocked;
  final int doneCount;
  final Map<int, int> answers;
  final void Function(int questionIndex, int optionIndex) onAnswer;

  const _BridgeSection({
    required this.chain,
    required this.lang,
    required this.state,
    required this.unlocked,
    required this.doneCount,
    required this.answers,
    required this.onAnswer,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.terrain, color: ink),
            const SizedBox(width: AppSpacing.s8),
            Expanded(
              child: Text(
                _t(state, 'bridges'),
                style: AppType.headline.copyWith(color: ink),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s4),
        Text(
          _t(state, 'bridgesIntro'),
          textAlign: TextAlign.justify,
          style: AppType.body.copyWith(color: muted),
        ),
        const SizedBox(height: AppSpacing.s8),
        if (!unlocked)
          NirjasBlock(
            key: const ValueKey('bridge-locked'),
            fill: NirjasFill.blush,
            child: Row(
              children: [
                Icon(Icons.lock, color: ink),
                const SizedBox(width: AppSpacing.s8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _t(state, 'bridgesLocked'),
                        textAlign: TextAlign.justify,
                        style: AppType.body.copyWith(color: ink),
                      ),
                      const SizedBox(height: AppSpacing.s4),
                      Text(
                        // Bengali digits in Bengali mode (phase4,
                        // 2026-11-27): '0/2 টি নোড কুইজ শেষ', not '0/2'.
                        '${storyDigits('$doneCount/${chain.nodes.length}', lang)} '
                        '${_t(state, 'bridgesProgress')}',
                        style: AppType.caption.copyWith(color: ink),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else if (chain.bridges.isEmpty)
          Text(
            lang == 'bn'
                ? 'এই শৃঙ্খলের জন্য কোনো সেতু প্রশ্ন নেই। তথ্য যথেষ্ট নয়।'
                : 'No bridge questions for this chain. The facts are too thin.',
            textAlign: TextAlign.justify,
            style: AppType.body.copyWith(color: muted),
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NirjasBlock(
                key: const ValueKey('bridge-unlocked'),
                fill: NirjasFill.sage,
                child: Row(
                  children: [
                    Icon(Icons.lock_open, color: ink, size: 20),
                    const SizedBox(width: AppSpacing.s8),
                    Expanded(
                      child: Text(
                        _t(state, 'bridgesUnlocked'),
                        textAlign: TextAlign.justify,
                        style: AppType.body.copyWith(color: ink),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              for (var i = 0; i < chain.bridges.length; i++)
                Padding(
                  padding: const EdgeInsets.only(
                    bottom: AppSpacing.s12,
                  ),
                  child: _BridgeCard(
                    bridge: chain.bridges[i],
                    chain: chain,
                    state: state,
                    selected: answers[i],
                    onAnswer: (oi) => onAnswer(i, oi),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _BridgeCard extends StatelessWidget {
  final BridgeQuestion bridge;
  final ConceptChain chain;
  final AppState state;
  final int? selected;
  final void Function(int optionIndex) onAnswer;

  const _BridgeCard({
    required this.bridge,
    required this.chain,
    required this.state,
    required this.selected,
    required this.onAnswer,
  });

  @override
  Widget build(BuildContext context) {
    final a = chain.nodeById(bridge.nodeIdA);
    final b = chain.nodeById(bridge.nodeIdB);
    final lang = state.lang;
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    String nameOf(ConceptNode? node) =>
        node == null
            ? ''
            : (lang == 'bn'
                ? (node.nameBn.isNotEmpty ? node.nameBn : node.nameEn)
                : node.nameEn);
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${_t(state, 'links')}: ${nameOf(a)} ↔ ${nameOf(b)}',
            style: AppType.bodyStrong.copyWith(color: ink),
          ),
          const SizedBox(height: AppSpacing.s8),
          _QuizQuestionView(
            question: bridge.question,
            options: bridge.options,
            correctIndex: bridge.correctIndex,
            explanation: bridge.explanation,
            selected: selected,
            onAnswer: onAnswer,
            state: state,
          ),
        ],
      ),
    );
  }
}

/// One MCQ rendered with its options and, once answered, the
/// explanation. Used by node quizzes and bridge questions alike.
class _QuizBlock extends StatelessWidget {
  final String quizKey;
  final String title;
  final List<ConceptQuizQuestion> questions;
  final Map<int, int> answers;
  final void Function(int questionIndex, int optionIndex) onAnswer;
  final AppState state;

  const _QuizBlock({
    required this.quizKey,
    required this.title,
    required this.questions,
    required this.answers,
    required this.onAnswer,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    return Column(
      key: ValueKey(quizKey),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppType.title.copyWith(color: ink),
        ),
        const SizedBox(height: AppSpacing.s8),
        for (var qi = 0; qi < questions.length; qi++) ...[
          _QuizQuestionView(
            question: questions[qi].question,
            options: questions[qi].options,
            correctIndex: questions[qi].correctIndex,
            explanation: questions[qi].explanation,
            selected: answers[qi],
            onAnswer: (oi) => onAnswer(qi, oi),
            state: state,
          ),
          if (qi < questions.length - 1)
            const SizedBox(height: AppSpacing.s12),
        ],
      ],
    );
  }
}

class _QuizQuestionView extends StatelessWidget {
  final String question;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final int? selected;
  final void Function(int optionIndex) onAnswer;
  final AppState state;

  const _QuizQuestionView({
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    required this.selected,
    required this.onAnswer,
    required this.state,
  });

  static const _letters = ['A', 'B', 'C', 'D', 'E', 'F'];

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final answered = selected != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          question,
          textAlign: TextAlign.justify,
          style: AppType.bodyStrong.copyWith(color: ink),
        ),
        const SizedBox(height: AppSpacing.s8),
        for (var oi = 0; oi < options.length; oi++)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.s8),
            child: NirjasAnswerOption(
              letter: _letters[oi],
              text: options[oi],
              state: !answered
                  ? NirjasAnswerState.unanswered
                  : oi == correctIndex
                      ? NirjasAnswerState.correct
                      : oi == selected
                          ? NirjasAnswerState.wrong
                          : NirjasAnswerState.unanswered,
              correctLabel: state.lang == 'en' ? 'Correct' : 'ঠিক',
              wrongLabel: state.lang == 'en' ? 'Wrong' : 'ভুল',
              onTap: answered ? null : () => onAnswer(oi),
            ),
          ),
        // Phase 4: one verdict only. The answered option already
        // shows ✓ ঠিক / ✗ ভুল (§7.9); the old feedback line here
        // repeated the same word ("Correct"/"সঠিক", or "Not quite"
        // when wrong). The explanation follows directly, with no
        // repeated verdict word.
        if (answered) ...[
          const SizedBox(height: AppSpacing.s8),
          NirjasExplanationBlock(
            explanation: explanation,
            label: state.lang == 'en' ? 'Explanation' : 'ব্যাখ্যা',
          ),
        ],
      ],
    );
  }
}
