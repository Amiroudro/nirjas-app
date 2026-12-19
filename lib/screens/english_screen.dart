/// English screen (v1.2.1): DATES FIRST, then words, then a separate
/// detail page.
///
/// Flow: date list (one row per edition, newest first, with that
/// day's word/phrase counts) → tap a date → that day's words list
/// (tabs: words / phrases / revision) → tap a word → the full exam
/// word card on its own dedicated page ([WordDetailScreen]).
/// No inline expansion in the list any more: the list stays a clean
/// list, and the full card reads as a page. Flashcards stay reachable
/// from the AppBar.
library;

import 'package:flutter/material.dart';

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
import '../widgets/day_tile.dart';
import '../widgets/word_card.dart';
import 'flashcard_screen.dart';
import 'word_detail_screen.dart';

class EnglishScreen extends StatelessWidget {
  final AppState state;

  /// Layout profile controller; tests inject their own.
  final UiProfileController? uiController;

  const EnglishScreen({super.key, required this.state, this.uiController});

  UiProfileController get _controller =>
      uiController ?? UiProfileController.shared;

  @override
  Widget build(BuildContext context) {
    final editions = state.editions; // already newest first (loader)
    if (editions.isEmpty) {
      return Scaffold(
        appBar: NirjasAppBar(title: state.t('english')),
        body: SafeArea(
          top: false,
          bottom: true,
          child:
              EmptyState(icon: Icons.translate, body: state.t('errorLoading')),
        ),
      );
    }
    _controller.ensureLoaded();
    return Scaffold(
      appBar: NirjasAppBar(
        title: state.t('english'),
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
      // P3 M4 LIMITED: hub composition is engine nodes; the
      // edition date list is a locked singleton core and the
      // EditionWords tabs inside a date stay fixed.
      body: SafeArea(
        top: false,
        bottom: true,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final root = _controller.screen('english')?.root ??
                defaultUiProfile().screen('english')!.root;
            final renderer = UiRenderer(englishSectionRegistries(state: state));
            return UiStyleScope(
              colorResolver: nirjasColorToken,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screen,
                    AppSpacing.s8, AppSpacing.screen, AppSpacing.s16),
                children: [
                  Builder(builder: (context) => renderer.render(context, root)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Registries for the English hub tree — real screen and builder
/// preview (inert) share these builders exactly.
UiEngineRegistries englishSectionRegistries({
  required AppState state,
  bool inert = false,
}) {
  final registries = UiEngineRegistries();
  registerUtilitySections(registries, state: state, inert: inert);
  registries.actions.registerAll({
    'flashcards.open': (ctx, _) {
      if (!inert) {
        Navigator.of(ctx).push(
            MaterialPageRoute(builder: (_) => FlashcardScreen(state: state)));
      }
    },
  });
  registries.components.registerAll({
    'english.date_list': (context, ctx) => Column(
          children: [
            for (final edition in state.editions)
              _DateRow(
                edition: edition,
                state: state,
                onTap: inert
                    ? () {}
                    : () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => EditionWordsScreen(
                            edition: edition, state: state))),
              ),
          ],
        ),
    'english.flashcard_entry': (context, ctx) => SizedBox(
          width: double.infinity,
          child: NirjasButton(
            label: state.t('flashcards'),
            variant: NirjasButtonVariant.secondary,
            icon: Icons.style_outlined,
            onPressed: () => ctx.dispatch('tap'),
          ),
        ),
  });
  return registries;
}

/// One date row: Bengali date, that day's counts, chevron. NEXUS
/// news-row styling: hairline below, no card, no fill.
class _DateRow extends StatelessWidget {
  final Edition edition;
  final AppState state;
  final VoidCallback onTap;

  const _DateRow({
    required this.edition,
    required this.state,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                vertical: AppSpacing.s14,
              ),
              child: Row(
                children: [
                  DayTile(isoDate: edition.date, lang: state.lang),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formatEditionDateLong(edition.date, state.lang),
                          style: AppType.bodyStrong.copyWith(
                            fontWeight: FontWeight.w700,
                            color:
                                AppColors.inkFor(Theme.of(context).brightness),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s2),
                        Text(
                          storyDigits(
                            '${edition.wordCount} ${state.t('words')} • '
                            '${edition.phraseCount} ${state.t('phrases')} • '
                            '${edition.revisionCount} ${state.t('revisionList')}',
                            state.lang,
                          ),
                          style: AppType.caption.copyWith(
                            color: AppColors.secondaryFor(
                              Theme.of(context).brightness,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, size: AppIconSizes.standard),
                ],
              ),
            ),
            Divider(
              height: 1,
              color: AppColors.hairlineFor(Theme.of(context).brightness),
            ),
          ],
        ),
      ),
    );
  }
}

/// One edition's words: tabs for words / phrases / revision. Tapping
/// a word opens its full exam card on a dedicated page; tapping a
/// phrase opens the phrase detail page. No inline expansion here.
class EditionWordsScreen extends StatefulWidget {
  final Edition edition;
  final AppState state;

  const EditionWordsScreen({
    super.key,
    required this.edition,
    required this.state,
  });

  @override
  State<EditionWordsScreen> createState() => _EditionWordsScreenState();
}

class _EditionWordsScreenState extends State<EditionWordsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _openWord(VocabWord word) {
    _openWordFor(widget.edition, word);
  }

  void _openWordFor(Edition edition, VocabWord word) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            WordDetailScreen(edition: edition, word: word, state: widget.state),
      ),
    );
  }

  void _openPhrase(Phrase phrase) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PhraseDetailScreen(phrase: phrase, state: widget.state),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final edition = widget.edition;
    final state = widget.state;
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    // Neo-brutalist words section (Rudro 2026-11-26 23:30, his old
    // words app): cream background, square back button with a hard
    // orange shadow, bold caps date, thick black rules. The
    // flashcards action stays, as a square brutal button.
    return Scaffold(
      backgroundColor: AppColors.groundFor(brightness),
      appBar: NirjasAppBar(
        leading: Padding(
          padding: const EdgeInsets.only(
              left: AppSpacing.s12, top: AppSpacing.s4, bottom: AppSpacing.s4),
          child: _TokenIconButton(
            icon: Icons.arrow_back,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        title: formatEditionDate(edition.date, state.lang),
        actions: [
          Padding(
            padding: const EdgeInsets.only(
                right: AppSpacing.s12,
                top: AppSpacing.s4,
                bottom: AppSpacing.s4),
            child: _TokenIconButton(
              icon: Icons.style_outlined,
              tooltip: state.t('flashcards'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => FlashcardScreen(state: state),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: true,
        child: Column(
          children: [
            TabBar(
              controller: _tabs,
              // Scrollable so the long Bengali tab labels
              // ('শব্দবন্ধ ও বাগধারা', 'পুনরালোচনা (5)') are never cut.
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: ink,
              unselectedLabelColor: muted,
              labelStyle: AppType.bodyStrong.copyWith(
                fontWeight: FontWeight.w700,
              ),
              // No indicatorColor/indicatorWeight: the theme's boxed
              // neobrutalist indicator applies (2026-11-28).
              indicatorSize: TabBarIndicatorSize.tab,
              tabs: [
                Tab(
                  text: storyDigits(
                    '${state.t('wordList')} (${edition.words.length})',
                    state.lang,
                  ),
                ),
                Tab(
                  text: storyDigits(
                    '${state.t('phraseList')} (${edition.phrases.length})',
                    state.lang,
                  ),
                ),
                Tab(
                  // The count is the words actually DUE for revision
                  // across the last 7 editions, not the raw
                  // revision-word list (Phase 3, windowed in Phase 5).
                  text: storyDigits(
                    '${state.t('revisionList')} (${state.dueRevisionWords().length})',
                    state.lang,
                  ),
                ),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  _WordList(edition: edition, state: state, onOpen: _openWord),
                  _PhraseList(
                    edition: edition,
                    state: state,
                    onOpen: _openPhrase,
                  ),
                  _RevisionList(
                    edition: edition,
                    state: state,
                    onOpen: _openWordFor,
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

/// Neo-brutalist word row (reference, Rudro 2026-11-26 23:30):
/// bold Title Case headword (never split mid-word, a FittedBox
/// shrinks it onto one line), full Bengali meaning below it (max
/// two lines, ellipsis only at a word boundary), optional trailing
/// (orange POS tag on the words list, due label on the revision
/// list), optional date line under the meaning, thick black rule
/// below. No cards, the rules ARE the separation. Shared by the
/// words list and the revision list.
class _WordRow extends StatelessWidget {
  final VocabWord word;
  final String lang;
  final VoidCallback onTap;
  final Widget? trailing;
  final Widget? dateLine;

  const _WordRow({
    super.key,
    required this.word,
    required this.lang,
    required this.onTap,
    this.trailing,
    this.dateLine,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s16, vertical: AppSpacing.s14),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: AppColors.hairlineFor(Theme.of(context).brightness),
              width: 2,
            ),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      titleCase(word.headword),
                      style: AppType.headword.copyWith(
                        color: AppColors.inkFor(Theme.of(context).brightness),
                      ),
                    ),
                  ),
                  if (hasValue(word.banglaMeaning))
                    Text(
                      word.banglaMeaning!,
                      style: AppType.bodySmall.copyWith(
                        height: 1.65,
                        color: AppColors.inkFor(Theme.of(context).brightness),
                      ),
                    ),
                  if (dateLine != null) dateLine!,
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: AppSpacing.s12),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

/// The day's words (reference header): 'WORDS ADDED N / N' + full
/// date, then one brutal row per word. Tap → dedicated detail page
/// (no inline expansion).
class _WordList extends StatelessWidget {
  final Edition edition;
  final AppState state;
  final void Function(VocabWord word) onOpen;

  const _WordList({
    required this.edition,
    required this.state,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final lang = state.lang;
    final words = edition.words;
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: AppSpacing.s16),
      itemCount: words.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          // The reference's header lines: 'WORDS ADDED 18 / 18' +
          // 'August 26, 2026'. The count is the day's words, every
          // word of the edition is that day's addition.
          final latin = lang == 'en';
          return Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.s16, AppSpacing.s14, AppSpacing.s16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  latin ? 'WORDS ADDED' : 'যোগ করা শব্দ',
                  style: AppType.label.copyWith(
                    color: AppColors.secondaryFor(Theme.of(context).brightness),
                  ),
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  storyDigits('${words.length} / ${words.length}', lang),
                  style: AppType.displayM.copyWith(
                    color: AppColors.inkFor(Theme.of(context).brightness),
                  ),
                ),
                const SizedBox(height: AppSpacing.s2),
                Text(
                  formatEditionDate(edition.date, lang),
                  style: AppType.bodySmall.copyWith(
                    color: AppColors.secondaryFor(Theme.of(context).brightness),
                  ),
                ),
                const SizedBox(height: AppSpacing.s14),
                Divider(
                  height: 2,
                  color: AppColors.inkFor(Theme.of(context).brightness),
                ),
              ],
            ),
          );
        }
        final word = words[i - 1];
        return _WordRow(
          key: ValueKey('word-row:${word.headword}'),
          word: word,
          lang: lang,
          onTap: () => onOpen(word),
          trailing: hasValue(word.partOfSpeech)
              ? NirjasTag(
                  label: lang == 'bn'
                      ? posDisplay(word.partOfSpeech, lang)
                      : posDisplay(word.partOfSpeech, lang).toUpperCase(),
                  fill: NirjasFill.sand,
                )
              : null,
        );
      },
    );
  }
}

/// The day's phrases: one row per phrase. Tap → dedicated phrase
/// detail page.
class _PhraseList extends StatelessWidget {
  final Edition edition;
  final AppState state;
  final void Function(Phrase phrase) onOpen;

  const _PhraseList({
    required this.edition,
    required this.state,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: AppSpacing.s16),
      itemCount: edition.phrases.length,
      itemBuilder: (context, i) {
        final phrase = edition.phrases[i];
        return FadeSlideIn(
          index: i,
          child: _PhraseRow(
            phrase: phrase,
            state: state,
            onTap: () => onOpen(phrase),
          ),
        );
      },
    );
  }
}

/// One collapsed phrase row: phrase + Bengali meaning + chevron.
/// Mirrors [CollapsedWordRow] so the two lists feel like one screen.
class _PhraseRow extends StatelessWidget {
  final Phrase phrase;
  final AppState state;
  final VoidCallback onTap;

  const _PhraseRow({
    required this.phrase,
    required this.state,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Same brutal row language as the words list: bold phrase, full
    // Bengali meaning below it (max two lines), the phrase type as
    // small grey text on the right, thick black rule below. No card,
    // no chevron.
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s16, vertical: AppSpacing.s14),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: AppColors.hairlineFor(Theme.of(context).brightness),
              width: 2,
            ),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    phrase.phrase,
                    style: AppType.title.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness),
                    ),
                  ),
                  if (hasValue(phrase.banglaMeaning))
                    Text(
                      phrase.banglaMeaning!,
                      style: AppType.bodySmall.copyWith(
                        height: 1.65,
                        color: AppColors.inkFor(Theme.of(context).brightness),
                      ),
                    ),
                ],
              ),
            ),
            if (hasValue(phrase.type)) ...[
              const SizedBox(width: AppSpacing.s12),
              // Flexible + ellipsis: a long type
              // ("Phrasal verb / collocation") must never push
              // the row past the screen at 200% text scale.
              Flexible(
                child: Text(
                  phrase.type!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.caption.copyWith(
                    color: AppColors.secondaryFor(Theme.of(context).brightness),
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

/// The revision tab (Phase 3, windowed in Phase 5): ONLY the words
/// that are DUE from the LAST 7 editions, "জানি না" words whose
/// 1 / 3 / 7-day due date is today or past, overdue first. A word
/// marked "জানি" never appears here, and neither does a word never
/// answered. Words from older editions show their edition date under
/// the meaning. Tap a row → its detail page (with that word's own
/// edition), where জানি / জানি না re-schedules it. The old "পড়া
/// হয়েছে" toggle is gone: the detail page's জানি / জানি না is now
/// the revision mechanism (the stored reviewed flags are kept in
/// AppState, untouched).
class _RevisionList extends StatelessWidget {
  final Edition edition;
  final AppState state;
  final void Function(Edition edition, VocabWord word) onOpen;

  const _RevisionList({
    required this.edition,
    required this.state,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final due = state.dueRevisionWords();
    if (due.isEmpty) {
      return ListView(
        padding:
            const EdgeInsets.only(top: AppSpacing.s8, bottom: AppSpacing.s16),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.s16, AppSpacing.s8, AppSpacing.s16, AppSpacing.s4),
            child: Text(
              state.t('revisionDueNote'),
              textAlign: TextAlign.justify,
              style: AppType.caption.copyWith(
                height: 1.65,
                color: AppColors.secondaryFor(Theme.of(context).brightness),
              ),
            ),
          ),
          EmptyState(
            icon: Icons.event_repeat,
            body: state.t('revisionDueEmpty'),
          ),
        ],
      );
    }
    final accent = AppColors.accentFor(Theme.of(context).brightness);
    return ListView(
      padding:
          const EdgeInsets.only(top: AppSpacing.s8, bottom: AppSpacing.s16),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.s16, AppSpacing.s8, AppSpacing.s16, AppSpacing.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      state.t('dueToday'),
                      style: AppType.title.copyWith(
                        color: AppColors.inkFor(Theme.of(context).brightness),
                      ),
                    ),
                  ),
                  Text(
                    storyDigits('${due.length}', state.lang),
                    style: AppType.bodySmall.copyWith(
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s6),
              Text(
                state.t('revisionDueNote'),
                textAlign: TextAlign.justify,
                style: AppType.caption.copyWith(
                  height: 1.65,
                  color: AppColors.secondaryFor(Theme.of(context).brightness),
                ),
              ),
            ],
          ),
        ),
        for (final entry in due)
          _WordRow(
            key: ValueKey('word-row:${entry.word.headword}'),
            word: entry.word,
            lang: state.lang,
            onTap: () => onOpen(entry.edition, entry.word),
            trailing: Text(
              _dueLabel(entry.edition.date, entry.word, state),
              style: AppType.bodySmall.copyWith(
                fontWeight: FontWeight.w700,
                color: _isOverdue(entry.edition.date, entry.word, state)
                    ? AppColors.accentFor(Theme.of(context).brightness)
                    : AppColors.secondaryFor(Theme.of(context).brightness),
              ),
            ),
            dateLine: entry.edition.date != edition.date
                ? Text(
                    formatEditionDate(entry.edition.date, state.lang),
                    style: AppType.caption.copyWith(
                      color:
                          AppColors.secondaryFor(Theme.of(context).brightness),
                    ),
                  )
                : null,
          ),
      ],
    );
  }

  bool _isOverdue(String editionDate, VocabWord word, AppState state) {
    final due = state.wordDueDate(editionDate, word.headword);
    if (due == null) return false;
    final dt = DateTime.tryParse(due);
    if (dt == null) return false;
    final now = DateTime.now();
    return DateTime(
      dt.year,
      dt.month,
      dt.day,
    ).isBefore(DateTime(now.year, now.month, now.day));
  }

  /// 'আজ' when due today, 'দেরি · ৭ নভেম্বর ২০২৬' when overdue.
  String _dueLabel(String editionDate, VocabWord word, AppState state) {
    final due = state.wordDueDate(editionDate, word.headword);
    if (due == null) return '';
    if (!_isOverdue(editionDate, word, state)) return state.t('dueTodayWord');
    return '${state.t('overdue')} · '
        '${formatEditionDate(due, state.lang)}';
  }
}

/// A 48 dp square icon button in tokens: surface fill, 2 px ink
/// stroke, radius md, hard shadow. Replaces the Words section's
/// brutal square button (brightness-blind) with the guide tokens.
class _TokenIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;

  const _TokenIconButton({
    required this.icon,
    required this.onPressed,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final button = SizedBox(
      width: 48,
      height: 48,
      // Neobrutalist icon button: sharp corners, 2px ink border,
      // hard offset shadow — the kit's button surface, via AppSurface.
      child: AppSurface(
        role: SurfaceRole.button,
        color: AppColors.surfaceFor(brightness),
        padding: EdgeInsets.zero,
        onTap: onPressed,
        child:
            Center(child: Icon(icon, size: AppIconSizes.standard, color: ink)),
      ),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}
