/// Flashcards: the edition's words as a flip deck. Tap a card to flip
/// it (3D rotation on the single motion curve): front shows the English
/// headword + pronunciation, back shows the Bengali meaning + synonyms
/// + newspaper example. "I know it" / "I don't know" moves on and
/// counts the deck; the end screen shows the honest count.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/strings.dart';
import '../data/word_display.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/nirjas_header.dart';

class FlashcardScreen extends StatefulWidget {
  final AppState state;

  const FlashcardScreen({super.key, required this.state});

  @override
  State<FlashcardScreen> createState() => _FlashcardScreenState();
}

class _FlashcardScreenState extends State<FlashcardScreen> {
  final PageController _pages = PageController();
  int _index = 0;
  bool _flipped = false;
  int _known = 0;
  int _unknown = 0;
  bool _done = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  List<VocabWord> get _words => widget.state.selectedEdition?.words ?? const [];

  void _answer(bool known) {
    setState(() {
      if (known) {
        _known++;
      } else {
        _unknown++;
      }
      if (_index >= _words.length - 1) {
        _done = true;
      } else {
        _index++;
        _flipped = false;
        _pages.nextPage(duration: AppMotion.standard, curve: AppMotion.curve);
      }
    });
  }

  void _restart() {
    setState(() {
      _index = 0;
      _known = 0;
      _unknown = 0;
      _done = false;
      _flipped = false;
    });
    _pages.jumpToPage(0);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final words = _words;
    return Scaffold(
      appBar: NirjasAppBar(title: state.t('flashcards')),
      // Bottom SafeArea: the Know / Don't-know buttons must sit above
      // the system nav bar, never half-cut under it.
      body: SafeArea(
        top: false,
        bottom: true,
        child: words.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(AppSpacing.screen),
                child: NirjasEmptyState(
                  sentence: state.t('noDataForWord'),
                  actionLabel: state.t('done'),
                  onAction: () => Navigator.of(context).pop(),
                ),
              )
            : _done
                ? _DoneView(
                    known: _known,
                    unknown: _unknown,
                    total: words.length,
                    state: state,
                    onRestart: _restart,
                  )
                : Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.screen,
                          AppSpacing.s8,
                          AppSpacing.screen,
                          0,
                        ),
                        child: NirjasProgressBar(
                          fraction: (_index + 1) / words.length,
                          label: storyDigits(
                            '${_index + 1} / ${words.length}',
                            state.lang,
                          ),
                        ),
                      ),
                      Expanded(
                        child: PageView.builder(
                          controller: _pages,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: words.length,
                          onPageChanged: (i) => setState(() {
                            _index = i;
                            _flipped = false;
                          }),
                          itemBuilder: (context, i) => Padding(
                            padding: const EdgeInsets.all(AppSpacing.s16),
                            child: _FlipCard(
                              word: words[i],
                              flipped: _flipped,
                              flipHint: state.t('flipHint'),
                              lang: state.lang,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _flipped = !_flipped);
                              },
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.screen,
                          0,
                          AppSpacing.screen,
                          AppSpacing.s24,
                        ),
                        child: Row(
                          // No CrossAxisAlignment.stretch here (sweep
                          // 2026-11-28): this Row sits in unbounded
                          // scrollable height, and stretch hands the
                          // buttons an infinite height — the flex
                          // layout throws "BoxConstraints forces an
                          // infinite height" when the screen is pushed
                          // as a route (phase4/phase5 pushed-routes
                          // pumps). Unequal button heights at 200%
                          // stay as they were.
                          children: [
                            Expanded(
                              child: NirjasButton(
                                label: state.t('dontKnow'),
                                variant: NirjasButtonVariant.secondary,
                                icon: Icons.close,
                                onPressed: () => _answer(false),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.s12),
                            Expanded(
                              child: NirjasButton(
                                label: state.t('knowIt'),
                                icon: Icons.check,
                                onPressed: () => _answer(true),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}

class _DoneView extends StatelessWidget {
  final int known;
  final int unknown;
  final int total;
  final AppState state;
  final VoidCallback onRestart;

  const _DoneView({
    required this.known,
    required this.unknown,
    required this.total,
    required this.state,
    required this.onRestart,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const NirjasStampMark(shape: StampShape.circle),
            const SizedBox(height: AppSpacing.s16),
            Text(
              state.t('deckDone'),
              style: AppType.headline.copyWith(color: ink),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              storyDigits('$known / $total ${state.t('knowIt')}', state.lang),
              style: AppType.body.copyWith(color: ink),
              textAlign: TextAlign.center,
            ),
            if (unknown > 0)
              Text(
                storyDigits('$unknown ${state.t('dontKnow')}', state.lang),
                style: AppType.body.copyWith(
                  color: AppColors.secondaryFor(brightness),
                ),
                textAlign: TextAlign.center,
              ),
            const SizedBox(height: AppSpacing.s20),
            NirjasButton(
              label: state.t('restart'),
              onPressed: onRestart,
            ),
          ],
        ),
      ),
    );
  }
}

/// A single flip card: front = headword + IPA, back = Bengali meaning +
/// synonyms + example. The flip is a true 3D rotation (perspective
/// transform) on the single motion curve — no bounce.
class _FlipCard extends StatefulWidget {
  final VocabWord word;
  final bool flipped;
  final String flipHint;
  final String lang;
  final VoidCallback onTap;

  const _FlipCard({
    required this.word,
    required this.flipped,
    required this.flipHint,
    required this.lang,
    required this.onTap,
  });

  @override
  State<_FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<_FlipCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _a;

  @override
  void initState() {
    super.initState();
    // §9.7: a 200 ms flip (instant with reduce-motion).
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _a = CurvedAnimation(parent: _c, curve: AppMotion.curve);
    if (widget.flipped) _c.value = 1.0;
  }

  @override
  void didUpdateWidget(_FlipCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.flipped != oldWidget.flipped) {
      // Reduce-motion: flip instantly, no 200ms rotation (M4).
      if (MediaQuery.disableAnimationsOf(context)) {
        _c.value = widget.flipped ? 1.0 : 0.0;
      } else if (widget.flipped) {
        _c.forward();
      } else {
        _c.reverse();
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      // §9.7: swipe flips too (the deck's PageView never scrolls,
      // so a horizontal drag is unambiguous).
      onHorizontalDragEnd: (_) => widget.onTap(),
      child: AnimatedBuilder(
        animation: _a,
        builder: (context, _) {
          final value = _a.value;
          final angle = value * math.pi;
          final showBack = value >= 0.5;
          return Transform(
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0015)
              ..rotateY(angle),
            alignment: Alignment.center,
            child: Transform(
              transform: Matrix4.identity()..rotateY(showBack ? math.pi : 0),
              alignment: Alignment.center,
              child: NirjasBlock(
                padding: const EdgeInsets.all(AppSpacing.s24),
                child: showBack
                    ? _Back(word: widget.word, lang: widget.lang)
                    : _Front(word: widget.word, flipHint: widget.flipHint),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Front extends StatelessWidget {
  final VocabWord word;
  final String flipHint;

  const _Front({required this.word, required this.flipHint});

  @override
  Widget build(BuildContext context) {
    // Scrollable like _Back: at 200% text scale a long headword wraps to
    // two lines and the front would otherwise overflow the card (the
    // 11 Nov first word "prohibitive" overflowed by 51 px; the old
    // first word "gratuity" fit on one line, so the bug stayed hidden).
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // FittedBox scaleDown (sweep 2026-11-28): at 200% text a
            // long headword ("Resuscitated") is wider than the card
            // and broke mid-word ("Resuscitate/d"). It now shrinks
            // to one line instead — the same pattern the Profile
            // stat values already use. At 1.0x it fits, so nothing
            // scales and the render is unchanged.
            SizedBox(
              width: double.infinity,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  // Brief (B): headwords display Title Case.
                  titleCase(word.headword),
                  textAlign: TextAlign.center,
                  style: AppType.display.copyWith(
                    color: AppColors.inkFor(Theme.of(context).brightness),
                  ),
                ),
              ),
            ),
            if (hasValue(word.ipa)) ...[
              const SizedBox(height: AppSpacing.s8),
              Text(
                word.ipa!,
                style: AppType.body.copyWith(
                  color: AppColors.secondaryFor(Theme.of(context).brightness),
                ),
              ),
            ],
            if (hasValue(word.banglaPhonetic)) ...[
              const SizedBox(height: AppSpacing.s4),
              Text(
                word.banglaPhonetic!,
                style: AppType.body.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.s20),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.touch_app_outlined,
                  size: AppIconSizes.inline,
                  color: AppColors.secondaryFor(Theme.of(context).brightness),
                ),
                const SizedBox(width: AppSpacing.s4),
                Flexible(
                  child: Text(
                    flipHint,
                    style: AppType.caption.copyWith(
                      height: 1.65,
                      color:
                          AppColors.secondaryFor(Theme.of(context).brightness),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Back extends StatelessWidget {
  final VocabWord word;
  final String lang;

  const _Back({required this.word, required this.lang});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titleCase(word.headword),
            style: AppType.label.copyWith(
              color: AppColors.accentFor(brightness),
            ),
          ),
          if (hasValue(word.banglaMeaning)) ...[
            const SizedBox(height: AppSpacing.s8),
            Text(
              word.banglaMeaning!,
              style: AppType.headline.copyWith(color: ink),
            ),
          ],
          if (word.hasSynonyms) ...[
            const SizedBox(height: AppSpacing.s12),
            NirjasAccordion(
              title: lang == 'bn' ? 'সমার্থক শব্দ' : 'Synonyms',
              tag: lang == 'bn' ? 'অর্থ' : 'Meaning',
              fill: NirjasFill.sage,
              meta: storyDigits('${word.synonyms.length}', lang),
              body: Text(
                word.synonyms.map(titleCase).join(', '),
                style: AppType.body.copyWith(color: ink),
              ),
            ),
          ],
          if (hasValue(word.example)) ...[
            const SizedBox(height: AppSpacing.s12),
            NirjasReadingBlock(
              child: Text(
                '“${word.example!}”',
                textAlign: TextAlign.justify,
                style: AppType.body.copyWith(color: ink),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
