/// Vocabulary Lab (screen 15): hub — word of the day (real, from
/// latest edition; remote config can feature one), tabs BCS / Bank /
/// All, list → Word Detail, flashcards entry, drills = existing
/// flashcard + generated quiz practice. Dictionary presentation
/// lives on Word Detail (screen 16).
library;

import 'package:flutter/material.dart';

import '../data/quiz_option_validity.dart';
import '../data/strings.dart';
import '../data/word_display.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../ui_engine/ui_engine.dart';
import '../widgets/nirjas_header.dart';
import '../widgets/ui_style_tokens.dart';
import '../widgets/utility_sections.dart';
import 'english_screen.dart';
import 'flashcard_screen.dart';
import 'word_detail_screen.dart';

class VocabularyLabScreen extends StatefulWidget {
  final AppState state;

  /// Layout profile controller; tests inject their own.
  final UiProfileController? uiController;

  const VocabularyLabScreen(
      {super.key, required this.state, this.uiController});

  @override
  State<VocabularyLabScreen> createState() => _VocabularyLabScreenState();
}

class _VocabularyLabScreenState extends State<VocabularyLabScreen> {
  int _tab = 0; // 0 BCS, 1 Bank, 2 All

  /// Word-list rows shown (§8.2: at most 5, then আরও দেখুন).
  int _visibleWords = 5;

  UiProfileController get _controller =>
      widget.uiController ?? UiProfileController.shared;

  @override
  void initState() {
    super.initState();
    _controller.ensureLoaded();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final edition = state.selectedEdition;
    if (edition == null) {
      return Scaffold(
        appBar: const NirjasAppBar(title: 'শব্দভান্ডার'),
        body: SafeArea(
          top: false,
          bottom: true,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.screen),
            child: NirjasEmptyState(
              sentence: state.t('errorLoading'),
              actionLabel: state.t('done'),
              onAction: () => Navigator.of(context).pop(),
            ),
          ),
        ),
      );
    }
    // P3 M4 LIMITED: top sections are engine nodes (reorder /
    // hide / style); filter tabs stay fixed above the scroll and
    // the word-list core is a locked singleton node. Default
    // tree = shipped order and spacing.
    return Scaffold(
      appBar: NirjasAppBar(
        title: 'শব্দভান্ডার',
        actions: [
          IconButton(
            icon: const Icon(Icons.style_outlined),
            tooltip: state.t('flashcards'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => FlashcardScreen(state: state)),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: AppSpacing.s12),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screen,
              ),
              child: Row(
                children: [
                  for (var i = 0; i < 3; i++)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: i < 2 ? AppSpacing.s8 : 0,
                        ),
                        child: NirjasChip(
                          label: switch (i) {
                            0 => 'BCS',
                            1 => 'Bank',
                            _ => state.lang == 'bn' ? 'সবগুলো' : 'All',
                          },
                          selected: _tab == i,
                          onSelected: (_) => setState(() {
                            _tab = i;
                            _visibleWords = 5;
                          }),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
            Expanded(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final root = _controller.screen('vocab')?.root ??
                      defaultUiProfile().screen('vocab')!.root;
                  final renderer = UiRenderer(vocabSectionRegistries(
                    state: state,
                    tab: _tab,
                    visibleWords: _visibleWords,
                    onSeeMore: () => setState(() => _visibleWords += 5),
                  ));
                  return UiStyleScope(
                    colorResolver: nirjasColorToken,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0,
                          AppSpacing.screen, AppSpacing.s16),
                      children: [
                        Builder(
                            builder: (context) =>
                                renderer.render(context, root)),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Registries for the Vocabulary tree — real screen and builder
/// preview (inert, tab 0) share these builders exactly.
UiEngineRegistries vocabSectionRegistries({
  required AppState state,
  int tab = 0,
  int visibleWords = 5,
  VoidCallback? onSeeMore,
  bool inert = false,
}) {
  final edition = state.selectedEdition;
  final registries = UiEngineRegistries();
  registerUtilitySections(registries, state: state, inert: inert);
  if (edition == null) {
    // Preview before an edition loads: labelled sample sections
    // so the arrangement stays visible/editable.
    final bn = state.lang == 'bn';
    Widget sample(String bnText, String enText) => Builder(builder: (context) {
          final brightness = Theme.of(context).brightness;
          return NirjasBlock(
            fill: NirjasFill.sand,
            child: Text(bn ? bnText : enText,
                style: AppType.bodySmall
                    .copyWith(color: AppColors.inkFor(brightness))),
          );
        });
    registries.components.registerAll({
      'vocab.word_of_day': (_, __) =>
          sample('নমুনা: আজকের শব্দ', 'Sample: word of the day'),
      'vocab.flashcard_entry': (_, __) =>
          sample('নমুনা: ফ্ল্যাশকার্ড', 'Sample: flashcards'),
      'vocab.drills_entry': (_, __) =>
          sample('নমুনা: অনুশীলনী', 'Sample: drills'),
      'vocab.garden': (_, __) =>
          sample('নমুনা: শব্দের বাগান', 'Sample: Word Garden'),
      'vocab.word_list': (_, __) =>
          sample('নমুনা: শব্দের তালিকা', 'Sample: word list'),
    });
    return registries;
  }
  final featured = state.featuredWord;
  final wordOfDay =
      featured?.word ?? (edition.words.isNotEmpty ? edition.words.first : null);
  final featuredEdition = featured?.edition ?? edition;
  var words = [...edition.words, ...edition.revisionWords];
  if (tab == 0) {
    words = words
        .where((w) =>
            (w.bcsRelevance ?? '').contains('BCS') ||
            (w.bcsRelevance ?? '').isEmpty)
        .toList();
  } else if (tab == 1) {
    words =
        words.where((w) => (w.bcsRelevance ?? '').contains('Bank')).toList();
    if (words.isEmpty) words = [...edition.words, ...edition.revisionWords];
  }
  final stageCounts = <WordGrowthStage, int>{
    for (final s in WordGrowthStage.values) s: 0,
  };
  for (final w in words) {
    final s = state.growthStage(edition.date, w.headword);
    stageCounts[s] = (stageCounts[s] ?? 0) + 1;
  }

  registries.data.registerAll({
    'vocab.today': (_, __) => wordOfDay,
  });
  registries.actions.registerAll({
    'word.open': (ctx, _) {
      if (!inert && wordOfDay != null) {
        Navigator.of(ctx).push(MaterialPageRoute(
            builder: (_) => WordDetailScreen(
                edition: featuredEdition, word: wordOfDay, state: state)));
      }
    },
    'flashcards.open': (ctx, _) {
      if (!inert) {
        Navigator.of(ctx).push(
            MaterialPageRoute(builder: (_) => FlashcardScreen(state: state)));
      }
    },
  });

  // Root spacing is 8; sections that shipped with a 12 gap carry
  // 4 bottom padding (flashcard→drills shipped at 8).
  Widget gap12(Widget child) =>
      Padding(padding: const EdgeInsets.only(bottom: 4), child: child);

  registries.components.registerAll({
    'vocab.word_of_day': (context, ctx) {
      if (wordOfDay == null) return const SizedBox.shrink();
      return gap12(NirjasBlock(
        fill: NirjasFill.sand,
        elevation: NirjasElevation.raised,
        onTap: () => ctx.dispatch('tap'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              state.lang == 'bn' ? 'আজকের শব্দ' : 'Word of the day',
              style: AppType.label.copyWith(
                  color: AppColors.secondaryFor(Theme.of(context).brightness)),
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              titleCase(wordOfDay.headword),
              style: AppType.display.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness)),
            ),
            if (wordOfDay.banglaMeaning != null)
              Text(
                wordOfDay.banglaMeaning!,
                style: AppType.body.copyWith(
                    color: AppColors.inkFor(Theme.of(context).brightness)),
              ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              state.lang == 'bn'
                  ? 'ট্যাপ করে অভিধান দেখুন'
                  : 'Tap to see the dictionary entry',
              style: AppType.caption.copyWith(
                height: 1.65,
                fontWeight: FontWeight.w700,
                color: AppColors.accentFor(Theme.of(context).brightness),
              ),
            ),
          ],
        ),
      ));
    },
    'vocab.flashcard_entry': (context, ctx) => SizedBox(
          width: double.infinity,
          child: NirjasButton(
            label: state.t('flashcards'),
            variant: NirjasButtonVariant.secondary,
            icon: Icons.style_outlined,
            onPressed: () => ctx.dispatch('tap'),
          ),
        ),
    'vocab.drills_entry': (context, ctx) => gap12(SizedBox(
          width: double.infinity,
          child: NirjasButton(
            label: state.t('practiceQuiz'),
            variant: NirjasButtonVariant.secondary,
            icon: Icons.quiz_outlined,
            onPressed: () => ctx.dispatch('tap', {'target': 'practice_quiz'}),
          ),
        )),
    'vocab.garden': (context, ctx) => gap12(NirjasBlock(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                state.lang == 'bn' ? 'শব্দের বাগান' : 'Word Garden',
                style: AppType.label.copyWith(
                    color:
                        AppColors.secondaryFor(Theme.of(context).brightness)),
              ),
              const SizedBox(height: AppSpacing.s8),
              for (final stage in WordGrowthStage.values) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.s6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          state.lang == 'bn' ? stage.labelBn : stage.labelEn,
                          style: AppType.body.copyWith(
                              color: AppColors.secondaryFor(
                                  Theme.of(context).brightness)),
                        ),
                      ),
                      Text(
                        storyDigits('${stageCounts[stage] ?? 0}', state.lang),
                        style: AppType.numerical.copyWith(
                            color:
                                AppColors.inkFor(Theme.of(context).brightness)),
                      ),
                    ],
                  ),
                ),
                Divider(
                  height: 1,
                  color: AppColors.hairlineFor(Theme.of(context).brightness),
                ),
              ],
              const SizedBox(height: AppSpacing.s8),
              Text(
                state.lang == 'bn'
                    ? 'পর্যালোচনা করলেই শব্দ বাড়ে। বীজ থেকে ফুল।'
                    : 'Review grows words, from seed to flower.',
                style: AppType.caption.copyWith(
                  height: 1.65,
                  color: AppColors.secondaryFor(Theme.of(context).brightness),
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  NirjasButton(
                    label: state.lang == 'bn'
                        ? 'বাগান পর্যালোচনা'
                        : 'Garden review',
                    variant: NirjasButtonVariant.secondary,
                    icon: Icons.eco_outlined,
                    onPressed: inert
                        ? null
                        : () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => _GardenReviewScreen(
                                edition: edition, words: words, state: state))),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  NirjasButton(
                    label: state.lang == 'bn'
                        ? 'প্রসঙ্গ থেকে মনে করুন'
                        : 'Recall from context',
                    variant: NirjasButtonVariant.secondary,
                    icon: Icons.article_outlined,
                    onPressed: inert
                        ? null
                        : () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => ContextRecallScreen(state: state))),
                  ),
                ],
              ),
            ],
          ),
        )),
    'vocab.word_list': (context, ctx) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${state.t('wordList')} (${storyDigits('${words.length}', state.lang)})',
              style: AppType.label.copyWith(
                  color: AppColors.secondaryFor(Theme.of(context).brightness)),
            ),
            const SizedBox(height: AppSpacing.s8),
            for (final word in words.take(visibleWords))
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s12),
                child: _WordRow(edition: edition, word: word, state: state),
              ),
            if (words.length > visibleWords)
              NirjasButton(
                label: storyDigits(
                  state.lang == 'bn'
                      ? 'আরও দেখুন (${words.length - visibleWords})'
                      : 'See more (${words.length - visibleWords})',
                  state.lang,
                ),
                variant: NirjasButtonVariant.secondary,
                onPressed: onSeeMore,
              ),
            const SizedBox(height: AppSpacing.s12),
            Center(
              child: NirjasButton(
                label: state.lang == 'bn'
                    ? 'সব সংস্করণের শব্দ দেখুন'
                    : 'See words from all editions',
                variant: NirjasButtonVariant.quiet,
                onPressed: inert
                    ? null
                    : () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => EnglishScreen(state: state))),
              ),
            ),
          ],
        ),
  });
  return registries;
}

/// One word-list row (§9.8): an accordion. The open row shows
/// pronunciation, meaning, example and a difficulty tag, plus the
/// জানি / জানি না pair and a link to the full dictionary entry.
class _WordRow extends StatelessWidget {
  final Edition edition;
  final VocabWord word;
  final AppState state;

  const _WordRow({
    required this.edition,
    required this.word,
    required this.state,
  });

  String _difficultyWord() {
    final t = state.t;
    return switch (word.difficulty?.trim()) {
      'Advanced' => t('difficultyAdvanced'),
      'Intermediate' => t('difficultyIntermediate'),
      'Basic' => t('difficultyBasic'),
      'Previously covered' => t('difficultyPreviously'),
      _ => '',
    };
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final lang = state.lang;
    final difficulty = _difficultyWord();
    return NirjasAccordion(
      title: titleCase(word.headword),
      tag: hasValue(word.partOfSpeech)
          ? word.partOfSpeech!
          : (lang == 'bn' ? 'শব্দ' : 'Word'),
      fill: NirjasFill.sage,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasValue(word.ipa) || hasValue(word.banglaPhonetic)) ...[
            if (hasValue(word.ipa))
              Text(word.ipa!, style: AppType.body.copyWith(color: ink)),
            if (hasValue(word.banglaPhonetic))
              Text(
                word.banglaPhonetic!,
                style: AppType.body.copyWith(color: ink),
              ),
            const SizedBox(height: AppSpacing.s8),
          ],
          if (hasValue(word.banglaMeaning))
            Text(
              word.banglaMeaning!,
              style: AppType.bodyStrong.copyWith(color: ink),
            ),
          if (hasValue(word.example)) ...[
            const SizedBox(height: AppSpacing.s8),
            Text(
              '“${word.example!}”',
              textAlign: TextAlign.justify,
              style: AppType.body.copyWith(color: ink),
            ),
          ],
          if (difficulty.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s12),
            NirjasTag(label: difficulty, fill: NirjasFill.sand),
          ],
          const SizedBox(height: AppSpacing.s12),
          Row(
            children: [
              Expanded(
                child: NirjasButton(
                  label: state.t('dontKnow'),
                  variant: NirjasButtonVariant.quiet,
                  onPressed: () async {
                    await state.setWordResult(
                      edition.date,
                      word.headword,
                      false,
                    );
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              Expanded(
                child: NirjasButton(
                  label: state.t('knowIt'),
                  variant: NirjasButtonVariant.quiet,
                  onPressed: () async {
                    await state.setWordResult(
                      edition.date,
                      word.headword,
                      true,
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s8),
          NirjasButton(
            label: lang == 'bn' ? 'বিস্তারিত দেখুন' : 'See details',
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
        ],
      ),
    );
  }
}

/// UI Directions §3 — context-first recall: the word's own example
/// sentence from the edition data, with the headword replaced by a
/// blank. Null when the data has no example, or the example does not
/// contain the headword — such words never enter the recall pool,
/// instead of inventing a sentence for them.
String? blankedExample(VocabWord word) {
  final example = word.example;
  final head = word.headword.trim();
  if (example == null || example.trim().isEmpty || head.isEmpty) {
    return null;
  }
  final pattern = RegExp(RegExp.escape(head), caseSensitive: false);
  if (!pattern.hasMatch(example)) return null;
  return example.replaceAll(pattern, '____');
}

/// Exam-paper option labels: ক খ গ ঘ in Bangla, A B C D in English.
/// Same rule as the quiz screen's private helper.
String _optionLetter(String lang, int i) {
  const bn = ['ক', 'খ', 'গ', 'ঘ', 'ঙ'];
  const en = ['A', 'B', 'C', 'D', 'E'];
  final list = lang == 'bn' ? bn : en;
  return i < list.length ? list[i] : '${i + 1}';
}

/// UI Directions §3 — Garden Review deck: one compact word card at a
/// time, in a non-scrolling area so a vertical drag is unambiguous.
/// Swipe up = "আমি জানি" (I know it), swipe down = "আবার দেখুন"
/// (review soon). The same two actions are always available as
/// buttons, for readers who cannot swipe. Each answer is one review
/// toward the word's growth stage.
class _GardenReviewScreen extends StatefulWidget {
  final Edition edition;
  final List<VocabWord> words;
  final AppState state;

  const _GardenReviewScreen({
    required this.edition,
    required this.words,
    required this.state,
  });

  @override
  State<_GardenReviewScreen> createState() => _GardenReviewScreenState();
}

class _GardenReviewScreenState extends State<_GardenReviewScreen> {
  int _index = 0;
  bool _finished = false;

  Future<void> _answer(bool known) async {
    final word = widget.words[_index];
    await widget.state.setWordResult(widget.edition.date, word.headword, known);
    if (!mounted) return;
    setState(() {
      if (_index + 1 < widget.words.length) {
        _index++;
      } else {
        _finished = true;
      }
    });
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity < -120) {
      _answer(true); // fast swipe up: I know it
    } else if (velocity > 120) {
      _answer(false); // fast swipe down: review soon
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    if (widget.words.isEmpty) {
      return Scaffold(
        appBar: const NirjasAppBar(title: 'বাগান পর্যালোচনা'),
        body: SafeArea(
          top: false,
          bottom: true,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.screen),
            child: NirjasEmptyState(
              sentence: state.t('errorLoading'),
              actionLabel: state.t('done'),
              onAction: () => Navigator.of(context).pop(),
            ),
          ),
        ),
      );
    }
    if (_finished) {
      return Scaffold(
        appBar: const NirjasAppBar(title: 'বাগান পর্যালোচনা'),
        body: SafeArea(
          top: false,
          bottom: true,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const NirjasStampMark(shape: StampShape.circle),
                  const SizedBox(height: AppSpacing.s12),
                  Text(
                    state.lang == 'bn'
                        ? 'আজকের বাগান পর্যালোচনা শেষ।'
                        : 'Today\'s garden review is done.',
                    style: AppType.title.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    storyDigits(
                        state.lang == 'bn'
                            ? '${widget.words.length}টি শব্দ পর্যালোচনা করেছেন।'
                            : 'You reviewed ${widget.words.length} words.',
                        state.lang),
                    style: AppType.body.copyWith(
                      color:
                          AppColors.secondaryFor(Theme.of(context).brightness),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.s20),
                  NirjasButton(
                    label: state.t('done'),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final word = widget.words[_index];
    final brightness = Theme.of(context).brightness;
    return Scaffold(
      appBar: NirjasAppBar(
        title: storyDigits(
            'বাগান পর্যালোচনা ${_index + 1} / ${widget.words.length}',
            state.lang),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NirjasProgressBar(
                fraction: (_index + 1) / widget.words.length,
                label: storyDigits(
                  '${_index + 1} / ${widget.words.length}',
                  state.lang,
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              Text(
                state.lang == 'bn'
                    ? 'উপরে টানুন: জানি। নিচে টানুন: আবার দেখুন'
                    : 'Swipe up: I know it. Swipe down: review again',
                style: AppType.caption.copyWith(
                  height: 1.65,
                  color: AppColors.secondaryFor(brightness),
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              Expanded(
                child: GestureDetector(
                  onVerticalDragEnd: _onDragEnd,
                  child: NirjasBlock(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            NirjasTag(
                              label: state.lang == 'bn'
                                  ? state
                                      .growthStage(
                                        widget.edition.date,
                                        word.headword,
                                      )
                                      .labelBn
                                  : state
                                      .growthStage(
                                        widget.edition.date,
                                        word.headword,
                                      )
                                      .labelEn,
                              fill: NirjasFill.sage,
                            ),
                            const Spacer(),
                            if (hasValue(word.partOfSpeech))
                              Text(
                                word.partOfSpeech!,
                                style: AppType.caption.copyWith(
                                  height: 1.65,
                                  color: AppColors.secondaryFor(brightness),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.s12),
                        Text(
                          titleCase(word.headword),
                          style: AppType.display.copyWith(
                            color: AppColors.inkFor(brightness),
                          ),
                        ),
                        if (hasValue(word.banglaMeaning)) ...[
                          const SizedBox(height: AppSpacing.s8),
                          Text(
                            word.banglaMeaning!,
                            style: AppType.title.copyWith(
                              color: AppColors.inkFor(brightness),
                            ),
                          ),
                        ],
                        if (hasValue(word.ipa)) ...[
                          const SizedBox(height: AppSpacing.s4),
                          Text(
                            word.ipa!,
                            style: AppType.body.copyWith(
                              color: AppColors.secondaryFor(brightness),
                            ),
                          ),
                        ],
                        if (hasValue(word.example)) ...[
                          const SizedBox(height: AppSpacing.s12),
                          Text(
                            '“${word.example!}”',
                            maxLines: 5,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.body.copyWith(
                              color: AppColors.inkFor(brightness),
                            ),
                          ),
                        ],
                        if (hasValue(word.articleHeadline)) ...[
                          const SizedBox(height: AppSpacing.s8),
                          Text(
                            word.articleHeadline!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.caption.copyWith(
                              height: 1.65,
                              color: AppColors.secondaryFor(brightness),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              Row(
                children: [
                  Expanded(
                    child: NirjasButton(
                      label: state.lang == 'bn' ? 'আবার দেখুন' : 'Review again',
                      variant: NirjasButtonVariant.secondary,
                      icon: Icons.refresh,
                      onPressed: () => _answer(false),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: NirjasButton(
                      label: state.lang == 'bn' ? 'জানি' : 'I know it',
                      icon: Icons.check,
                      onPressed: () => _answer(true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// UI Directions §3 — Context-first recall. Instead of "What does X
/// mean?", the reader sees a two-line news context (the source
/// article's headline + the word's own example sentence with the
/// headword blanked) and chooses the missing word from four options
/// or types it. After answering, the original sentence and the
/// Bengali explanation are shown. Only words whose own example
/// contains the headword enter the pool — no sentence is invented.
/// [missionWords] optionally restricts the pool to the mission's
/// three words (used by Today's Mission); when none of them is
/// blankable the full pool is used instead.
class ContextRecallScreen extends StatefulWidget {
  final AppState state;
  final List<String>? missionWords;

  const ContextRecallScreen(
      {super.key, required this.state, this.missionWords});

  @override
  State<ContextRecallScreen> createState() => _ContextRecallScreenState();
}

class _ContextRecallScreenState extends State<ContextRecallScreen> {
  int _index = 0;
  String? _picked;
  bool _revealed = false;
  int _score = 0;
  int _answered = 0;
  bool _finished = false;
  final _typed = TextEditingController();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  List<VocabWord> get _pool {
    final edition = widget.state.selectedEdition;
    if (edition == null) return const [];
    final seen = <String>{};
    final all = [...edition.words, ...edition.revisionWords]
        .where((w) =>
            blankedExample(w) != null &&
            seen.add(normalizeQuizOption(w.headword)))
        .toList();
    final mission = widget.missionWords;
    if (mission == null || mission.isEmpty) return all;
    final subset = all.where((w) => mission.contains(w.headword)).toList();
    return subset.isNotEmpty ? subset : all;
  }

  /// Four options: the answer + three distractors from the pool.
  /// The correct position rotates with the question index, so it is
  /// not always in the same place.
  List<String> _options(VocabWord word, List<VocabWord> pool) {
    final others = pool
        .where((w) =>
            normalizeQuizOption(w.headword) !=
            normalizeQuizOption(word.headword))
        .map((w) => w.headword)
        .toList();
    final rotated = others.isEmpty
        ? const <String>[]
        : [
            for (var i = 0; i < others.length; i++)
              others[(_index * 3 + i) % others.length],
          ];
    final distractors = selectDistinctDistractors(
      rotated,
      correct: word.headword,
    );
    final opts = [...distractors, word.headword];
    final rotate = _index % opts.length;
    return [...opts.sublist(rotate), ...opts.sublist(0, rotate)];
  }

  void _answer(String attempt) {
    if (_revealed) return;
    final word = _pool[_index];
    final correct =
        attempt.trim().toLowerCase() == word.headword.trim().toLowerCase();
    setState(() {
      _picked = attempt;
      _revealed = true;
      _answered++;
      if (correct) _score++;
    });
  }

  void _next() {
    setState(() {
      _typed.clear();
      _picked = null;
      _revealed = false;
      if (_index + 1 < _pool.length) {
        _index++;
      } else {
        _finished = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final pool = _pool;
    if (pool.isEmpty) {
      return Scaffold(
        appBar: const NirjasAppBar(title: 'প্রসঙ্গ থেকে মনে করুন'),
        body: SafeArea(
          top: false,
          bottom: true,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.screen),
            child: NirjasEmptyState(
              sentence: state.lang == 'bn'
                  ? 'এই সংস্করণে প্রসঙ্গ-মনে-করার মতো বাক্য নেই। কোনো শব্দের নিজের উদাহরণ-বাক্যে শব্দটি পাওয়া যায়নি।'
                  : 'No context-recall sentence in this edition.',
              actionLabel: state.t('done'),
              onAction: () => Navigator.of(context).pop(),
            ),
          ),
        ),
      );
    }
    if (_finished) {
      return Scaffold(
        appBar: const NirjasAppBar(title: 'প্রসঙ্গ থেকে মনে করুন'),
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
                    storyDigits('$_score / $_answered', state.lang),
                    style: AppType.display.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    state.lang == 'bn'
                        ? 'প্রসঙ্গ-মনে-করা শেষ।'
                        : 'Context recall is done.',
                    style: AppType.title.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s20),
                  NirjasButton(
                    label: state.t('done'),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final word = pool[_index];
    final blanked = blankedExample(word)!;
    final options = _options(word, pool);
    final brightness = Theme.of(context).brightness;
    final isCorrect = _revealed &&
        _picked != null &&
        _picked!.trim().toLowerCase() == word.headword.trim().toLowerCase();
    return Scaffold(
      appBar: NirjasAppBar(
        title: storyDigits(
            'প্রসঙ্গ থেকে মনে করুন ${_index + 1} / ${pool.length}', state.lang),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            NirjasBlock(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.lang == 'bn' ? 'প্রসঙ্গটি পড়ুন' : 'Read the context',
                    style: AppType.label.copyWith(
                      color: AppColors.secondaryFor(brightness),
                    ),
                  ),
                  if (hasValue(word.articleHeadline)) ...[
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      word.articleHeadline!,
                      style: AppType.title.copyWith(
                        color: AppColors.inkFor(brightness),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    blanked,
                    style: AppType.body.copyWith(
                      color: AppColors.inkFor(brightness),
                    ),
                  ),
                  if (hasValue(word.sourcePublication)) ...[
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      word.sourcePublication!,
                      style: AppType.caption.copyWith(
                        height: 1.65,
                        color: AppColors.secondaryFor(brightness),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s16),
            Text(
              state.lang == 'bn'
                  ? 'ফাঁকা জায়গার শব্দটি কোনটি?'
                  : 'Which word fills the blank?',
              style: AppType.label.copyWith(
                color: AppColors.secondaryFor(brightness),
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            for (var i = 0; i < options.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                child: NirjasAnswerOption(
                  letter: _optionLetter(state.lang, i),
                  text: titleCase(options[i]),
                  state: !_revealed
                      ? NirjasAnswerState.unanswered
                      : options[i] == word.headword
                          ? NirjasAnswerState.correct
                          : options[i] == _picked
                              ? NirjasAnswerState.wrong
                              : NirjasAnswerState.unanswered,
                  correctLabel: state.lang == 'en' ? 'Correct' : 'ঠিক',
                  wrongLabel: state.lang == 'en' ? 'Wrong' : 'ভুল',
                  onTap: _revealed ? null : () => _answer(options[i]),
                ),
              ),
            const SizedBox(height: AppSpacing.s8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _typed,
                    enabled: !_revealed,
                    textCapitalization: TextCapitalization.none,
                    decoration: InputDecoration(
                      hintText: state.lang == 'bn'
                          ? 'অথবা শব্দটি লিখুন'
                          : 'Or type the word',
                    ),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (v) {
                      if (v.trim().isNotEmpty) _answer(v);
                    },
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                NirjasButton(
                  label: state.lang == 'bn' ? 'যাচাই' : 'Check',
                  onPressed: _revealed || _typed.text.trim().isEmpty
                      ? null
                      : () => _answer(_typed.text),
                  disabledReason: _typed.text.trim().isEmpty
                      ? (state.lang == 'bn'
                          ? 'প্রথমে শব্দটি লিখুন'
                          : 'Type the word first')
                      : null,
                ),
              ],
            ),
            if (_revealed) ...[
              const SizedBox(height: AppSpacing.s16),
              NirjasBlock(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Phase 4: one verdict only. The answered option
                    // already shows ✓ ঠিক (§7.9); the old row repeated
                    // the verdict word ('সঠিক'/'Correct') when right.
                    // Only a wrong answer gets a row — and it names
                    // the correct word, which the options do not.
                    // When right, the block starts at the sentence.
                    if (!isCorrect) ...[
                      Row(
                        children: [
                          Icon(
                            Icons.cancel,
                            color: AppColors.errorFor(brightness),
                          ),
                          const SizedBox(width: AppSpacing.s8),
                          Expanded(
                            child: Text(
                              state.lang == 'bn'
                                  ? 'সঠিক শব্দ: ${titleCase(word.headword)}'
                                  : 'Correct word: ${titleCase(word.headword)}',
                              style: AppType.bodyStrong.copyWith(
                                color: AppColors.inkFor(brightness),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.s12),
                    ],
                    Text(
                      state.lang == 'bn' ? 'মূল বাক্য' : 'Original sentence',
                      style: AppType.label.copyWith(
                        color: AppColors.secondaryFor(brightness),
                      ),
                    ),
                    if (hasValue(word.example)) ...[
                      const SizedBox(height: AppSpacing.s4),
                      Text(
                        '“${word.example!}”',
                        style: AppType.body.copyWith(
                          color: AppColors.inkFor(brightness),
                        ),
                      ),
                    ],
                    if (hasValue(word.banglaMeaning)) ...[
                      const SizedBox(height: AppSpacing.s12),
                      Text(
                        state.lang == 'bn' ? 'বাংলা অর্থ' : 'Bengali meaning',
                        style: AppType.label.copyWith(
                          color: AppColors.secondaryFor(brightness),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s4),
                      Text(
                        word.banglaMeaning!,
                        style: AppType.body.copyWith(
                          color: AppColors.inkFor(brightness),
                        ),
                      ),
                    ],
                    if (hasValue(word.englishDefinition)) ...[
                      const SizedBox(height: AppSpacing.s8),
                      Text(
                        word.englishDefinition!,
                        style: AppType.body.copyWith(
                          color: AppColors.secondaryFor(brightness),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              NirjasButton(
                label: _index + 1 >= pool.length
                    ? state.t('finish')
                    : state.t('next'),
                onPressed: _next,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
