/// Cross-edition word index — Word Garden §3.
///
/// Maps a headword (lowercased + trimmed) to the edition that carries
/// it as a main word, so a synonym or word-family chip on ANY word's
/// detail page can open that word's own detail page, with its own
/// edition (meaning, example, article, trail).
///
/// Built once from the editions already in memory ([AppState.editions])
/// — no network call, no new asset file, no new package. A headword
/// that is a main word in more than one edition links to the MOST
/// RECENT one. Matching is case-insensitive and exact: a synonym only
/// links when it equals a headword in full (multi-word synonyms match
/// only on an exact headword, never a prefix).
///
/// Verified against the bundled editions (26 editions, 367 stories,
/// 520 main-word entries): 519 distinct main headwords, plus 9
/// headwords that only ever appear as revision words — 528 indexed
/// entries in total. Notably, the brief's example was wrong against
/// the bundle: 'incitement' and 'instigation' are NOT main words in
/// any bundled edition (they only occur as synonym strings), so
/// 'provocation' correctly shows all three of its synonyms as plain
/// chips. Real links do exist — 186 synonym/family references across
/// the bundle resolve to a main word (e.g. 'transparency' 1 Nov →
/// 'accountability' 26 Nov, 'transparent' 15 Nov).
library;

import '../models.dart';

/// One indexed word: the word itself and the edition it comes from.
class WordIndexEntry {
  final Edition edition;
  final VocabWord word;

  const WordIndexEntry({required this.edition, required this.word});
}

class WordIndex {
  final Map<String, WordIndexEntry> _byHeadword;

  WordIndex._(this._byHeadword);

  /// Normalises a headword or synonym for lookup: trim + lowercase.
  static String normalize(String raw) => raw.trim().toLowerCase();

  /// Builds the index from [editions] (newest edition first wins).
  ///
  /// Pass 1 indexes main words ([Edition.words]) only, newest first,
  /// so a repeated headword (e.g. 'postpone', a main word on both
  /// 13 and 17 Nov) resolves to its most recent edition. Pass 2
  /// fills gaps from revision words ([Edition.revisionWords]) — a
  /// revision word is a repeat of an earlier main word, so it only
  /// becomes a target when the word is a main word nowhere.
  factory WordIndex.fromEditions(List<Edition> editions) {
    final sorted = [...editions]
      ..sort((a, b) => b.date.compareTo(a.date));
    final map = <String, WordIndexEntry>{};
    for (final edition in sorted) {
      for (final word in edition.words) {
        final key = normalize(word.headword);
        if (key.isEmpty) continue;
        map.putIfAbsent(
          key,
          () => WordIndexEntry(edition: edition, word: word),
        );
      }
    }
    for (final edition in sorted) {
      for (final word in edition.revisionWords) {
        final key = normalize(word.headword);
        if (key.isEmpty) continue;
        map.putIfAbsent(
          key,
          () => WordIndexEntry(edition: edition, word: word),
        );
      }
    }
    return WordIndex._(map);
  }

  /// Exact, case-insensitive lookup. Returns null when [raw] is not
  /// a headword in any edition — the caller must then render a plain
  /// chip, never a dead link.
  WordIndexEntry? lookup(String raw) {
    final key = normalize(raw);
    if (key.isEmpty) return null;
    return _byHeadword[key];
  }

  /// Distinct headwords indexed (519 main + 9 revision-only = 528
  /// across the 26 bundled editions).
  int get distinctWordCount => _byHeadword.length;

  Iterable<WordIndexEntry> get entries => _byHeadword.values;
}
