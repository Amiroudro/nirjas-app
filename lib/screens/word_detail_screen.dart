/// Word detail — Phase 3 redesign (mockup image-7, "gratuity").
///
/// Order, top to bottom: app bar (back, "শব্দ ৯ / ২০" position, ONE
/// bookmark), part of speech (Bangla · English, always the same
/// Title-Case capitalisation) + difficulty dots, large serif
/// headword + speaker (device TTS) + IPA + Bangla phonetic, tinted
/// Bangla-meaning box with the English definition, the newspaper
/// sentence with the headword highlighted + source line + hide-word
/// self-test button, tag rows (synonyms / collocations / word
/// family), "খবরে কীভাবে এসেছে" visible, ONE collapsed
/// "পরীক্ষার তথ্য ও সূত্র" row, bottom bar "জানি না" / "জানি".
///
/// Hidden, never shown: any empty row, any "No direct antonym"
/// (or equivalent placeholder) notice, "Priority", and the long BCS
/// relevance text. The data files are untouched — this is display
/// only (data fixes belong to Phase 5).
///
/// জানি / জানি না persists in [AppState] (shared_preferences, the
/// same mechanism as bookmarks and story recall): "জানি" keeps the
/// word out of revision; "জানি না" brings it back after 1, then 3,
/// then 7 days, and the revision tab shows those due words.
///
/// Style (Phase 3, Group 4): the guide §4 tokens are the one design
/// language — NirjasBlock / NirjasTag / NirjasButton / NirjasAccordion
/// from Phase 2, AppType type, ground page, sage meaning box, sand
/// highlight for the headword inside the sentence. The themed
/// The Words section's square icon buttons and ruled section
/// labels are the shared NirjasIconButton / NirjasSectionLabel
/// (merged from the old Brutal* dialect in M2). Linked words are accent
/// + bold, never underlined (§3, §5). No em dashes in UI copy.
library;

import 'package:flutter/material.dart';

import '../data/exam_patterns.dart';
import '../data/link_index.dart';
import '../data/strings.dart';
import '../data/word_display.dart';
import '../data/word_index.dart';
import '../models.dart';
import '../services/tts_service.dart';
import '../state/app_state.dart';
import '../widgets/app_links.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/nirjas_header.dart';
import '../widgets/word_card.dart';
import 'quiz_screen.dart';

class WordDetailScreen extends StatefulWidget {
  final Edition edition;
  final VocabWord word;
  final AppState state;

  /// TTS engine. Defaults to the device engine; tests inject a fake.
  final WordTts? tts;

  const WordDetailScreen({
    super.key,
    required this.edition,
    required this.word,
    required this.state,
    this.tts,
  });

  @override
  State<WordDetailScreen> createState() => _WordDetailScreenState();
}

class _WordDetailScreenState extends State<WordDetailScreen> {
  /// The headword is hidden inside the newspaper sentence only.
  bool _wordHidden = false;

  late final WordTts _tts = widget.tts ?? DeviceWordTts();

  /// Cross-edition word index (Word Garden §3), built from the
  /// editions already in memory — no network, no new asset file.
  /// Rebuilt only when the editions list itself is replaced. When
  /// the state carries no editions yet, the index falls back to this
  /// word's own edition, so same-edition synonyms still link.
  List<Edition>? _fallbackEditions;

  List<Edition> get _allEditions {
    if (_state.editions.isNotEmpty) return _state.editions;
    return _fallbackEditions ??= [_edition];
  }

  WordIndex? _cachedIndex;
  List<Edition>? _cachedEditions;

  WordIndex get _wordIndex {
    final editions = _allEditions;
    if (_cachedIndex == null || !identical(_cachedEditions, editions)) {
      _cachedIndex = WordIndex.fromEditions(editions);
      _cachedEditions = editions;
    }
    return _cachedIndex!;
  }

  /// Opens a linked word's detail page WITH ITS OWN EDITION, so its
  /// meaning, example, article and trail are correct. Does nothing
  /// when the target is the page already open.
  void _openLinkedWord(WordIndexEntry entry) {
    pushWordDetailOnce(
      context,
      _state,
      entry,
      currentEdition: _edition,
      currentWord: _word,
    );
  }

  Edition get _edition => widget.edition;
  VocabWord get _word => widget.word;
  AppState get _state => widget.state;

  @override
  void dispose() {
    // Never throws, even with no TTS engine on the device.
    _tts.stop();
    super.dispose();
  }

  Future<void> _speak() async {
    final ok = await _tts.speak(_word.headword);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_state.t('ttsUnavailable'))));
    }
  }

  Future<void> _mark(bool known) async {
    await _state.setWordResult(_edition.date, _word.headword, known);
    if (!mounted) return;
    setState(() {});
    if (!known) {
      final due = _state.wordDueDate(_edition.date, _word.headword);
      if (due != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${_state.t('nextRevision')}: '
              '${formatEditionDate(due, _state.lang)}',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  /// Newspaper sentence with the headword highlighted on sand
  /// (ink text on sand passes 4.5:1 in both themes; the old
  /// white-on-ink highlight failed in dark mode, where ink is
  /// light), or replaced by a blank while the self-test hide is
  /// on. Matching uses the stored (lowercase) headword against
  /// the sentence — the capitalised display form never enters
  /// the sentence.
  List<InlineSpan> _exampleSpans() {
    const base = TextStyle(fontWeight: FontWeight.w400);
    final sentence = _word.example ?? '';
    final head = _word.headword.trim();
    if (head.isEmpty) return [TextSpan(text: sentence, style: base)];
    final pattern = RegExp(RegExp.escape(head), caseSensitive: false);
    final matches = pattern.allMatches(sentence).toList();
    if (matches.isEmpty) return [TextSpan(text: sentence, style: base)];
    final spans = <InlineSpan>[];
    var start = 0;
    for (final m in matches) {
      if (m.start > start) {
        spans.add(
          TextSpan(text: sentence.substring(start, m.start), style: base),
        );
      }
      spans.add(
        TextSpan(
          text: _wordHidden ? '________' : m.group(0)!,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: AppColors.inkFor(Theme.of(context).brightness),
            backgroundColor: AppColors.sandFor(Theme.of(context).brightness),
          ),
        ),
      );
      start = m.end;
    }
    if (start < sentence.length) {
      spans.add(TextSpan(text: sentence.substring(start), style: base));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final lang = _state.lang;
    final t = _state.t;
    final word = _word;
    final bookmarked = _state.isWordBookmarked(_edition.date, word.headword);
    final result = _state.wordResult(_edition.date, word.headword);
    final related = _edition.relatedPhrasesFor(word);
    final sourceLine = exampleSourceLine(word, lang);
    final pos = posDisplay(word.partOfSpeech, _state.lang);
    final relatedWords = _relatedWords(_allEditions, word);
    final trail = _wordTrail(_edition, word, lang);

    final sections = <Widget>[
      // --- Neo-brutalist header (Rudro 2026-11-26 23:30, his old
      // words app): big bold Title Case headword + square speaker
      // button with a hard shadow; only the POS tag below (sand).
      // The difficulty tag and the NEW tag were removed 2026-11-29
      // (Rudro): the data stays in the JSON, it is just not shown.
      // A long headword never breaks mid-word: the FittedBox shrinks
      // it onto one line instead.
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: FittedBox(
              alignment: Alignment.centerLeft,
              fit: BoxFit.scaleDown,
              child: Text(
                titleCase(word.headword),
                style: AppType.masthead.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.s12),
          NirjasIconButton(
            icon: Icons.volume_up,
            onPressed: _speak,
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.s12),
      // --- Tag: POS (sand) only — difficulty + NEW removed
      // 2026-11-29 (Rudro). Ink text on the fill passes 4.5:1 in
      // both themes; an accent fill with ink text would not
      // (3.04:1 light).
      Wrap(
        spacing: AppSpacing.s8,
        runSpacing: AppSpacing.s8,
        children: [
          if (pos.isNotEmpty)
            NirjasTag(
              label: lang == 'bn' ? pos : pos.toUpperCase(),
              fill: NirjasFill.sand,
            ),
        ],
      ),
      const SizedBox(height: AppSpacing.s12),
      // --- IPA + Bangla phonetic ---
      if (hasValue(word.ipa) || hasValue(word.banglaPhonetic))
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasValue(word.ipa))
              Text(
                word.ipa!,
                style: AppType.body.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness),
                ),
              ),
            if (hasValue(word.banglaPhonetic))
              Text(
                word.banglaPhonetic!,
                style: AppType.body.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness),
                ),
              ),
          ],
        ),
      const SizedBox(height: AppSpacing.s20),
      // --- Word Garden (§3): growth stage from review data ---
      Row(
        children: [
          NirjasTag(
            label: lang == 'bn'
                ? _state.growthStage(_edition.date, word.headword).labelBn
                : _state.growthStage(_edition.date, word.headword).labelEn,
            fill: NirjasFill.sage,
          ),
          const SizedBox(width: AppSpacing.s12),
          Text(
            storyDigits(
              lang == 'bn'
                  ? 'পর্যালোচনা: ${_state.wordReviewCount(_edition.date, word.headword)} বার'
                  : 'Reviews: ${_state.wordReviewCount(_edition.date, word.headword)}',
              lang,
            ),
            style: AppType.caption.copyWith(
              height: 1.65,
              color: AppColors.secondaryFor(Theme.of(context).brightness),
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.s12),
      // --- Pronunciation waveform (§3): drawn bars, no audio asset.
      // The bar heights are derived deterministically from the
      // headword, so the same word always draws the same wave. The
      // speaker button above still plays the device TTS.
      _PronunciationWaveform(headword: word.headword),
      const SizedBox(height: AppSpacing.s28),
      // --- MEANING: lime box with a solid blue hard shadow. The
      // bookmark lives in the top bar now, so the old অভিধান /
      // মনে রাখুন row is gone (same action, one place).
      NirjasSectionLabel(label: lang == 'bn' ? 'বাংলা অর্থ' : 'Meaning'),
      const SizedBox(height: AppSpacing.s14),
      if (hasValue(word.banglaMeaning) || hasValue(word.englishDefinition))
        SizedBox(
          width: double.infinity,
          child: NirjasBlock(
            fill: NirjasFill.sage,
            padding: const EdgeInsets.all(AppSpacing.s20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hasValue(word.banglaMeaning))
                  Text(
                    word.banglaMeaning!,
                    style: AppType.headline.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness),
                    ),
                  ),
                if (hasValue(word.englishDefinition)) ...[
                  const SizedBox(height: AppSpacing.s12),
                  Text(
                    word.englishDefinition!,
                    textAlign: TextAlign.justify,
                    style: AppType.body.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      // --- IN A SENTENCE: full sentence, headword highlighted
      // black-on-white (the reference), + hide-word self-test ---
      if (hasValue(word.example)) ...[
        const SizedBox(height: AppSpacing.s28),
        NirjasSectionLabel(
          label: lang == 'bn' ? t('newspaperSentence') : 'In a sentence',
        ),
        const SizedBox(height: AppSpacing.s14),
        RichText(
          key: const ValueKey('word-example'),
          textAlign: TextAlign.justify,
          text: TextSpan(
            style: AppType.body.copyWith(
              color: AppColors.inkFor(Theme.of(context).brightness),
            ),
            children: _exampleSpans(),
          ),
        ),
        if (sourceLine != null) ...[
          const SizedBox(height: AppSpacing.s8),
          Text(
            sourceLine,
            style: AppType.caption.copyWith(
              height: 1.65,
              color: AppColors.secondaryFor(Theme.of(context).brightness),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.s12),
        NirjasButton(
          key: const ValueKey('hide-word-toggle'),
          label: _wordHidden ? t('showWord') : t('hideWordForSelfTest'),
          variant: NirjasButtonVariant.secondary,
          onPressed: () => setState(() => _wordHidden = !_wordHidden),
        ),
      ],
      // --- DETAILS: muted label left, value right, 2 px rules
      // between rows. Synonyms / word family keep the
      // cross-edition linking: a linked word is bold accent text
      // inside the value; anything else is plain ink text.
      const SizedBox(height: AppSpacing.s28),
      _Details(
        word: word,
        lang: lang,
        index: _wordIndex,
        onLinkedTap: _openLinkedWord,
      ),
      // --- Related words (§3, cross-edition): same article, same
      // word family, or named in this word's synonyms. Tapping one
      // opens its detail page (with its own edition).
      const SizedBox(height: AppSpacing.s28),
      NirjasSectionLabel(
        label: lang == 'bn' ? 'সম্পর্কিত শব্দ' : 'Related words',
      ),
      const SizedBox(height: AppSpacing.s14),
      if (relatedWords.isNotEmpty)
        Wrap(
          spacing: AppSpacing.s12,
          runSpacing: AppSpacing.s12,
          children: relatedWords
              .map(
                (entry) => NirjasButton(
                  key: ValueKey('related-word-chip:${entry.word.headword}'),
                  label: titleCase(entry.word.headword),
                  variant: NirjasButtonVariant.quiet,
                  icon: Icons.open_in_new,
                  onPressed: () => pushWordDetailOnce(
                    context,
                    _state,
                    entry,
                    currentEdition: _edition,
                    currentWord: word,
                  ),
                ),
              )
              .toList(),
        )
      else
        Text(
          lang == 'bn'
              ? 'সম্পর্কিত শব্দ পাওয়া যায়নি।'
              : 'No related words found.',
          style: AppType.body.copyWith(
            color: AppColors.secondaryFor(Theme.of(context).brightness),
          ),
        ),
      // --- Word trail (§3): article → timeline → quiz. Only links
      // that actually exist are shown as links; a missing link
      // shows its honest note, never invented. Both directions:
      // the article link opens the story, the quiz link opens
      // this edition's quiz (quiz questions link back here).
      const SizedBox(height: AppSpacing.s28),
      NirjasSectionLabel(
        label: lang == 'bn' ? 'শব্দের পথ' : 'Word trail',
      ),
      const SizedBox(height: AppSpacing.s14),
      NirjasBlock(
        padding: const EdgeInsets.all(AppSpacing.s12),
        child: Column(
          children: [
            _TrailRow(
              label: 'নিবন্ধ',
              value: trail.story?.headlineIn(lang) ?? '',
              exists: trail.story != null,
              note: trail.story == null ? 'এই সংস্করণে নিবন্ধটি মেলেনি।' : null,
              onTap: trail.story == null
                  ? null
                  : () => pushStoryOnce(
                        context,
                        _state,
                        StoryRef(edition: _edition, story: trail.story!),
                      ),
            ),
            const SizedBox(height: AppSpacing.s12),
            _TrailRow(
              label: 'টাইমলাইন',
              value: trail.inTimeline ? 'টাইমলাইনে আছে' : '',
              exists: trail.inTimeline,
              note:
                  trail.inTimeline ? null : 'এই শব্দটি নিবন্ধের টাইমলাইনে নেই।',
            ),
            const SizedBox(height: AppSpacing.s12),
            _TrailRow(
              label: 'কুইজ',
              value: trail.inQuiz ? 'কুইজে আছে' : '',
              exists: trail.inQuiz,
              note: trail.inQuiz ? null : 'এই শব্দটি কুইজে আসেনি।',
              onTap: trail.inQuiz
                  ? () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => QuizScreen(
                            state: _state,
                            edition: _edition,
                          ),
                        ),
                      )
                  : null,
            ),
          ],
        ),
      ),
      // --- "খবরে কীভাবে এসেছে": always visible, never collapsed.
      // Known headwords inside it are links (LinkedText — the
      // shared widget in app_links.dart, outside this group).
      if (hasValue(word.contextNote)) ...[
        const SizedBox(height: AppSpacing.s28),
        NirjasSectionLabel(
          label: lang == 'bn' ? t('howItAppeared') : t('howItAppeared'),
        ),
        const SizedBox(height: AppSpacing.s14),
        LinkedText(
          text: word.contextNote!,
          index: _wordIndex,
          skipHeadword: word.headword,
          textAlign: TextAlign.justify,
          onWordTap: (entry) => pushWordDetailOnce(
            context,
            _state,
            entry,
            currentEdition: _edition,
            currentWord: word,
          ),
          style: AppType.body.copyWith(
            color: AppColors.inkFor(Theme.of(context).brightness),
          ),
        ),
      ],
      // --- ONE collapsed row: everything else (§7.6) ---
      const SizedBox(height: AppSpacing.s28),
      NirjasAccordion(
        title: t('examInfoSources'),
        tag: lang == 'bn' ? 'পরীক্ষা' : 'Exam',
        fill: NirjasFill.sand,
        body: _ExamInfoBody(
          word: word,
          related: related,
          t: t,
          lang: lang,
        ),
      ),
      // --- YOUR PROGRESS: correct / wrong in a row, from the SRS
      // data the app actually stores. 'Wrong in a row' is exact:
      // the unknown stage counts consecutive জানি না (capped at 3).
      // 'Correct in a row' is 1 when the latest answer was জানি —
      // the SRS stores only the latest result, not a correct
      // streak, so no bigger number is claimed. A fresh word is
      // 0 / 0, exactly as the reference.
      const SizedBox(height: AppSpacing.s28),
      NirjasSectionLabel(
        label: lang == 'bn' ? 'আপনার অগ্রগতি' : 'YOUR PROGRESS',
      ),
      const SizedBox(height: AppSpacing.s14),
      Row(
        children: [
          Expanded(
            child: NirjasBlock(
              fill: NirjasFill.sage,
              padding: const EdgeInsets.all(AppSpacing.s16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    // Bengali digits in Bengali mode (phase4,
                    // 2026-11-27): '০', not '0'.
                    storyDigits('${result == true ? 1 : 0}', lang),
                    style: AppType.display.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  Text(
                    lang == 'bn' ? 'পরপর সঠিক' : 'CORRECT IN A ROW',
                    style: AppType.label.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: NirjasBlock(
              fill: NirjasFill.blush,
              padding: const EdgeInsets.all(AppSpacing.s16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    // Bengali digits in Bengali mode (phase4,
                    // 2026-11-27): '০', not '0'.
                    storyDigits(
                        '${_state.wordUnknownStage(_edition.date, word.headword)}',
                        lang),
                    style: AppType.display.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  Text(
                    lang == 'bn' ? 'পরপর ভুল' : 'WRONG IN A ROW',
                    style: AppType.label.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      // --- ADDED ON: the edition date (a linked word opens with
      // its OWN edition, and this row says which one that is). ---
      const SizedBox(height: AppSpacing.s28),
      _DetailRow(
        label: lang == 'bn' ? 'যোগ করা হয়েছে' : 'ADDED ON',
        value: Text(
          editionFullDate(_edition.date, lang),
          style: AppType.bodyStrong.copyWith(
            color: AppColors.inkFor(Theme.of(context).brightness),
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.s24),
    ];

    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    return Scaffold(
      backgroundColor: AppColors.groundFor(brightness),
      appBar: NirjasAppBar(
        // Reference top bar: the headword in caps, truncated.
        // (No edit/delete: our words come from the daily editions.)
        title: word.headword.toUpperCase(),
        actions: [
          NirjasIconButton(
            icon: bookmarked ? Icons.bookmark : Icons.bookmark_border,
            shadow: false,
            onPressed: () =>
                _state.toggleWordBookmark(_edition.date, word.headword),
            tooltip: bookmarked ? t('removeBookmark') : t('bookmark'),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.s20, AppSpacing.s16, AppSpacing.s20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: sections,
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.groundFor(brightness),
            border: Border(
              top: BorderSide(
                color: ink,
                width: AppShapes.hairlineWidth,
              ),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.s20, AppSpacing.s12, AppSpacing.s20, AppSpacing.s14),
          child: Row(
            // No CrossAxisAlignment.stretch here (sweep 2026-11-28):
            // this Row is the Scaffold's bottomNavigationBar, which
            // gets a screen-tall height budget, and the buttons
            // size to minHeight only — stretch makes the Row take
            // the whole budget, the bar fills the screen and the
            // body collapses to zero height (the phase3 30s-tier
            // test then spins forever: no body tap ever lands).
            // Unequal button heights at 200% stay as they were.
            children: [
              Expanded(
                child: NirjasButton(
                  label: t('dontKnow'),
                  variant: NirjasButtonVariant.secondary,
                  icon: result == false ? Icons.check : Icons.close_outlined,
                  onPressed: () => _mark(false),
                ),
              ),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: NirjasButton(
                  label: t('knowIt'),
                  icon: result == true ? Icons.check : Icons.check_outlined,
                  onPressed: () => _mark(true),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One DETAILS row: small muted label on the left, value on the
/// right (reference: SYNONYM / ANTONYM / COLLOCATION /
/// EXAM / SOURCE, ADDED ON). No letter-spacing (§4.4: it breaks
/// Bengali shaping).
class _DetailRow extends StatelessWidget {
  final String label;
  final Widget value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: AppType.label.copyWith(
                color: AppColors.secondaryFor(brightness),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.s12),
          Expanded(child: value),
        ],
      ),
    );
  }
}

/// The DETAILS section (reference): SYNONYM, ANTONYM, COLLOCATION,
/// WORD FAMILY, EXAM / SOURCE — grey caps label left, value right,
/// thick black rules between rows. A row is hidden entirely when it
/// has no items; the whole section hides when no row has anything.
///
/// Word Garden §3 — synonyms and word family keep the cross-edition
/// linking: a value that IS a main word in any edition is bold accent
/// text (tappable, opens that word's own detail page);
/// anything else is plain ink text — never a dead link. Values are
/// Title Case (brief (B)); collocations keep their ' / ' joins.
class _Details extends StatelessWidget {
  final VocabWord word;
  final String lang;
  final WordIndex index;
  final void Function(WordIndexEntry entry) onLinkedTap;

  const _Details({
    required this.word,
    required this.lang,
    required this.index,
    required this.onLinkedTap,
  });

  Widget _linkedValue(BuildContext context, List<String> items) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final valueStyle = AppType.body.copyWith(color: ink);
    final uniqueItems = items.toSet().toList();
    final children = <Widget>[];
    for (var i = 0; i < uniqueItems.length; i++) {
      final item = uniqueItems[i];
      if (i > 0) {
        children.add(Text(', ', style: valueStyle));
      }
      final entry = index.lookup(item);
      if (entry != null) {
        children.add(
          GestureDetector(
            key: ValueKey('linked-word:$item'),
            onTap: () => onLinkedTap(entry),
            child: Text(
              titleCase(item),
              style: valueStyle.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.accentFor(brightness),
              ),
            ),
          ),
        );
      } else {
        children.add(
          Text(
            titleCase(item),
            key: ValueKey('word-text:$item'),
            style: valueStyle,
          ),
        );
      }
    }
    return Wrap(children: children);
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final valueStyle = AppType.body.copyWith(color: ink);
    final bn = lang == 'bn';
    final rows = <Widget>[];
    void addRow(String label, Widget value) {
      if (rows.isNotEmpty) {
        rows.add(
          Container(height: AppShapes.hairlineWidth, color: ink),
        );
      }
      rows.add(_DetailRow(label: label, value: value));
    }

    if (word.hasSynonyms) {
      addRow(
        bn ? 'সমার্থক শব্দ' : 'SYNONYM',
        _linkedValue(context, word.synonyms),
      );
    }
    if (word.hasAntonyms) {
      addRow(
        bn ? 'বিপরীত শব্দ' : 'ANTONYM',
        Text(
          word.antonyms.map(titleCase).join(', '),
          style: valueStyle,
        ),
      );
    }
    if (word.hasCollocations) {
      addRow(
        bn ? 'একসঙ্গে ব্যবহৃত হয়' : 'COLLOCATION',
        Text(word.collocations.join(' / '), style: valueStyle),
      );
    }
    if (word.hasWordFamily) {
      addRow(
        bn ? 'শব্দপরিবার' : 'WORD FAMILY',
        _linkedValue(context, word.wordFamily),
      );
    }
    if (hasValue(word.sourcePublication) || hasValue(word.articleHeadline)) {
      addRow(
        bn ? 'পরীক্ষা / সূত্র' : 'EXAM / SOURCE',
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasValue(word.sourcePublication))
              Text(
                word.sourcePublication!,
                style: valueStyle.copyWith(fontWeight: FontWeight.w700),
              ),
            if (hasValue(word.articleHeadline))
              Text(
                '“${word.articleHeadline!}”',
                style: valueStyle,
              ),
            if (hasValue(word.publicationDate))
              Text(
                _detailSourceDate(word.publicationDate!, lang),
                style: valueStyle.copyWith(
                  color: AppColors.secondaryFor(brightness),
                ),
              ),
          ],
        ),
      );
    }
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NirjasSectionLabel(label: bn ? 'বিস্তারিত' : 'DETAILS'),
        const SizedBox(height: AppSpacing.s6),
        ...rows,
        Container(height: AppShapes.hairlineWidth, color: ink),
      ],
    );
  }
}

/// Source date for the DETAILS row: the first ISO date in the raw
/// field, rendered as a real date in the current language; the raw
/// text when no ISO date is present.
String _detailSourceDate(String raw, String lang) {
  final m = RegExp(r'\d{4}-\d{2}-\d{2}').firstMatch(raw);
  if (m == null) return raw;
  return formatEditionDate(m.group(0)!, lang);
}

/// The collapsed "পরীক্ষার তথ্য ও সূত্র" row is a NirjasAccordion
/// (§7.6) in the page body; its expanded body is [_ExamInfoBody].
/// Spelling, antonyms (only when present — never a "no antonym"
/// notice), related phrases, word structure, source. The "How it
/// appears in exams" subsection (exam-type pills + the verified
/// exam-pattern line) was removed 2026-11-29 (Rudro) — the pills
/// were unnecessary; the verified-pattern line went away with the
/// subsection and can be restored as its own line if he asks.
/// Priority and the BCS relevance text are NOT here — they
/// are removed from the card entirely (Phase 3 spec).
/// The expanded body of the collapsed "পরীক্ষার তথ্য ও সূত্র" row.
class _ExamInfoBody extends StatelessWidget {
  final VocabWord word;
  final List<Phrase> related;
  final String Function(String) t;
  final String lang;

  const _ExamInfoBody({
    required this.word,
    required this.related,
    required this.t,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final accent = AppColors.accentFor(brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Sub(
          label: t('spelling'),
          child: Wrap(
            spacing: 1,
            children: [
              for (var i = 0; i < word.spellingLetters.length; i++)
                Text(
                  word.spellingLetters[i],
                  style: AppType.bodyStrong.copyWith(
                    color: word.doubledLetterIndexes.contains(i) ? accent : ink,
                  ),
                ),
            ],
          ),
        ),
        if (word.hasAntonyms) ...[
          const SizedBox(height: AppSpacing.s12),
          _Sub(
            label: t('antonyms'),
            child: Text(
              word.antonyms.join(' ; '),
              style: AppType.body.copyWith(color: ink),
            ),
          ),
        ],
        if (related.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s14),
          _Sub(
            label: t('relatedPhrase'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: related
                  .map(
                    (p) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.s4),
                      child: Text(
                        '• ${p.phrase}'
                        '${hasValue(p.banglaMeaning) ? ': ${p.banglaMeaning}' : ''}',
                        style: AppType.body.copyWith(color: ink),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
        if (word.commonStem != null) ...[
          const SizedBox(height: AppSpacing.s12),
          _Sub(
            label: t('wordStructure'),
            child: Text(
              '${word.commonStem} + ${word.wordFamily.join(' / ')}',
              style: AppType.body.copyWith(color: ink),
            ),
          ),
        ],
        // "How it appears in exams" was here (exam-type pills +
        // verified exam-pattern line) — removed 2026-11-29 (Rudro).
        if (hasValue(word.sourcePublication) ||
            hasValue(word.articleHeadline)) ...[
          const SizedBox(height: AppSpacing.s14),
          _Sub(
            label: t('source'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hasValue(word.sourcePublication))
                  Text(
                    word.sourcePublication!,
                    style: AppType.bodyStrong.copyWith(color: ink),
                  ),
                if (hasValue(word.articleHeadline))
                  Text(
                    word.articleHeadline!,
                    style: AppType.body.copyWith(color: ink),
                  ),
                if (hasValue(word.publicationDate))
                  Text(
                    _sourceDate(word.publicationDate!),
                    style: AppType.caption.copyWith(
                      height: 1.65,
                      color: AppColors.secondaryFor(brightness),
                    ),
                  ),
                if (hasValue(word.sourceUrl)) ...[
                  const SizedBox(height: AppSpacing.s8),
                  NirjasButton(
                    label: t('openSource'),
                    variant: NirjasButtonVariant.quiet,
                    icon: Icons.open_in_new,
                    onPressed: () => openExternalUrl(word.sourceUrl),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// Source date: first ISO date in the raw field, rendered as a
  /// real date in the current language; falls back to the raw text
  /// when no ISO date is present.
  String _sourceDate(String raw) {
    final m = RegExp(r'\d{4}-\d{2}-\d{2}').firstMatch(raw);
    if (m == null) return raw;
    return formatEditionDate(m.group(0)!, lang);
  }
}

/// One labelled sub-row inside the collapsed exam-info body.
class _Sub extends StatelessWidget {
  final String label;
  final Widget child;

  const _Sub({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    final secondary = AppColors.secondaryFor(Theme.of(context).brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppType.label.copyWith(color: secondary),
        ),
        const SizedBox(height: AppSpacing.s4),
        child,
      ],
    );
  }
}

/// Full-page phrase view: the complete phrase card on its own page,
/// reached by tapping a phrase in the day's phrase list. Mirrors
/// [WordDetailScreen] so words and phrases feel like one flow.
/// UNCHANGED in Phase 3 — phrase cards are out of scope.
class PhraseDetailScreen extends StatelessWidget {
  final Phrase phrase;
  final AppState state;

  const PhraseDetailScreen({
    super.key,
    required this.phrase,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: NirjasAppBar(title: phrase.phrase),
      body: SafeArea(
        top: false,
        bottom: true,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.s16, AppSpacing.s16, AppSpacing.s16, AppSpacing.s24),
          child: PhraseCard(phrase: phrase, state: state),
        ),
      ),
    );
  }
}

/// UI Directions §3 — related words, derived from the edition data
/// only: another word from the same source article, from this word's
/// word family, or named in its synonyms. Searched across ALL
/// editions (Word Garden §3 cross-edition linking): each hit carries
/// its own edition, so tapping it opens the right detail page.
/// Capped at 6, deduped by headword (a repeated headword is kept at
/// its most recent edition), preferring same article, then same
/// family/synonym, then most recent edition.
List<WordIndexEntry> _relatedWords(
  List<Edition> editions,
  VocabWord word,
) {
  final family = {
    for (final f in word.wordFamily) f.toLowerCase().trim(),
    for (final s in word.synonyms) s.toLowerCase().trim(),
  };
  final head = word.headword.toLowerCase().trim();
  // Newest edition first, so a headword that repeats across editions
  // is kept at its most recent occurrence (and a same-article hit in
  // an older edition of that headword can be missed — accepted: the
  // most recent occurrence is the one the reader should meet).
  final sorted = [...editions]..sort((a, b) => b.date.compareTo(a.date));
  final scored = <({WordIndexEntry entry, int score})>[];
  final seen = <String>{};
  for (final edition in sorted) {
    for (final w in [...edition.words, ...edition.revisionWords]) {
      final key = w.headword.toLowerCase().trim();
      if (key.isEmpty || key == head) continue;
      if (!seen.add(key)) continue;
      final sameArticle = hasValue(word.articleHeadline) &&
          hasValue(w.articleHeadline) &&
          w.articleHeadline == word.articleHeadline;
      final inFamily = family.contains(key);
      if (!sameArticle && !inFamily) continue;
      scored.add((
        entry: WordIndexEntry(edition: edition, word: w),
        score: sameArticle ? 2 : 1,
      ));
    }
  }
  scored.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    if (byScore != 0) return byScore;
    return b.entry.edition.date.compareTo(a.entry.edition.date);
  });
  return scored.take(6).map((s) => s.entry).toList();
}

/// UI Directions §3 — the word trail, derived from the edition data
/// only. The article is the story whose headline (or a source
/// headline / URL) matches the word's article; the timeline link
/// needs the headword in one of that story's timeline events; the
/// quiz link needs it in an MCQ or a generated practice question.
({Story? story, bool inTimeline, bool inQuiz}) _wordTrail(
    Edition edition, VocabWord word, String lang) {
  Story? story;
  for (final s in edition.stories) {
    final headlineMatch = hasValue(word.articleHeadline) &&
        (s.headline == word.articleHeadline ||
            s.sources.any((src) => src.headline == word.articleHeadline));
    final urlMatch = hasValue(word.sourceUrl) &&
        s.sources.any((src) => src.url == word.sourceUrl);
    if (headlineMatch || urlMatch) {
      story = s;
      break;
    }
  }
  final head = word.headword.toLowerCase().trim();
  final inTimeline = story != null &&
      story.timeline.any(
        (e) => e.vocab.any((v) => v.toLowerCase().trim() == head),
      );
  final inMcq = edition.mcqs.any((m) {
    if (m.question.toLowerCase().contains(head)) return true;
    return m.options.values.any((o) => o.toLowerCase().contains(head));
  });
  final inPractice = buildPracticeQuestions(edition, lang)
      .any((p) => p.sourceWord.toLowerCase().trim() == head);
  return (story: story, inTimeline: inTimeline, inQuiz: inMcq || inPractice);
}

/// UI Directions §3 — pronunciation waveform, drawn with a
/// [CustomPainter]. No audio asset: 28 bars whose heights come from
/// a deterministic hash of the headword, so the same word always
/// draws the same wave. Ink bars, one accent bar at the centre
/// (tokens in both themes — the old forest/pink bars were
/// brightness-blind and invisible in dark mode).
class _PronunciationWaveform extends StatelessWidget {
  final String headword;

  const _PronunciationWaveform({required this.headword});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'উচ্চারণের তরঙ্গ। শুধু দেখার জন্য',
      child: SizedBox(
        height: 36,
        width: double.infinity,
        child: CustomPaint(
          painter: _WaveformPainter(
            headword,
            Theme.of(context).brightness,
          ),
        ),
      ),
    );
  }
}

class _WaveformPainter extends CustomPainter {
  final String headword;
  final Brightness brightness;

  const _WaveformPainter(this.headword, this.brightness);

  @override
  void paint(Canvas canvas, Size size) {
    var seed = 7;
    for (final c in headword.codeUnits) {
      seed = (seed * 31 + c) & 0x7fffffff;
    }
    const bars = 28;
    const gap = 3.0;
    final barWidth = (size.width - gap * (bars - 1)) / bars;
    final forestPaint = Paint()..color = AppColors.inkFor(brightness);
    final pinkPaint = Paint()..color = AppColors.accentFor(brightness);
    for (var i = 0; i < bars; i++) {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      final frac = 0.25 + 0.75 * ((seed % 100) / 100);
      final h = size.height * frac;
      final x = i * (barWidth + gap);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, (size.height - h) / 2, barWidth, h),
        const Radius.circular(2),
      );
      canvas.drawRRect(rect, i == bars ~/ 2 ? pinkPaint : forestPaint);
    }
  }

  @override
  bool shouldRepaint(_WaveformPainter old) =>
      old.headword != headword || old.brightness != brightness;
}

/// One row of the word trail: label + value, a check when the link
/// exists, "—" plus an honest note when it does not.
class _TrailRow extends StatelessWidget {
  final String label;
  final String value;
  final bool exists;
  final String? note;
  final VoidCallback? onTap;

  const _TrailRow({
    required this.label,
    required this.value,
    required this.exists,
    this.note,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    final content = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          exists ? Icons.check_circle : Icons.remove_circle_outline,
          size: AppIconSizes.control,
          color: exists
              ? AppColors.successFor(brightness)
              : AppColors.faintFor(brightness),
        ),
        const SizedBox(width: AppSpacing.s10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppType.label.copyWith(color: secondary),
              ),
              if (value.isNotEmpty)
                Text(
                  value,
                  style: AppType.body.copyWith(color: ink),
                ),
              if (note != null)
                Text(
                  note!,
                  style: AppType.caption.copyWith(
                    height: 1.65,
                    color: secondary,
                  ),
                ),
            ],
          ),
        ),
        if (onTap != null)
          const Icon(Icons.chevron_right, size: AppIconSizes.control),
      ],
    );
    if (onTap == null) return content;
    return GestureDetector(onTap: onTap, child: content);
  }
}
