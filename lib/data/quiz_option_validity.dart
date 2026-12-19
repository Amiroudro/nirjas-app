/// Shared validity rules for every multiple-choice surface.
///
/// A question is only shown when it has exactly one correct
/// option and every option is distinct after normalization.
/// Normalization folds the differences a reader cannot use to
/// distinguish two answers: case, Bengali/Latin digits, spacing,
/// zero-width characters, quote/bracket punctuation, and
/// hyphen/underscore/slash separators. Decimal points, percent
/// signs and plus signs are kept, so `3.2%` and `32%` stay
/// distinct.
library;

const Map<String, String> _bnDigits = {
  '০': '0',
  '১': '1',
  '২': '2',
  '৩': '3',
  '৪': '4',
  '৫': '5',
  '৬': '6',
  '৭': '7',
  '৮': '8',
  '৯': '9',
};

String normalizeQuizOption(String value) {
  var out = value
      .trim()
      .toLowerCase()
      // Bengali nukta: precomposed য়/ড়/ঢ় vs decomposed য/ড/ঢ + ়
      // render identically; bundled cloze data carries both forms
      // of the same answer (2026-11-21 CA02).
      .replaceAll('\u09df', '\u09af\u09bc')
      .replaceAll('\u09dc', '\u09a1\u09bc')
      .replaceAll('\u09dd', '\u09a2\u09bc');
  for (final entry in _bnDigits.entries) {
    out = out.replaceAll(entry.key, entry.value);
  }
  out = out
      .replaceAll('\u200c', '')
      .replaceAll('\u200d', '')
      .replaceAll('\u00a0', ' ')
      .replaceAll('’', "'")
      .replaceAll('‘', "'")
      .replaceAll('“', '"')
      .replaceAll('”', '"')
      // Digit-group commas are not content: 17,000 == 17000.
      .replaceAllMapped(RegExp(r'(\d),(\d)'), (m) => '${m[1]}${m[2]}')
      .replaceAll(RegExp(r'[-_/]+'), ' ')
      .replaceAll(RegExp(r'''["'()\[\]{}<>,;:!?।]'''), ' ')
      // Edge percent is presentation: cloze '৪.৪' vs '৪.৪%' is
      // the same figure twice. Internal % stays via the digit
      // check below only at edges.
      .replaceAll(RegExp(r'%+$'), '')
      .replaceAll(RegExp(r'^%+'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return out;
}

bool hasDistinctQuizOptions(List<String> options) {
  final seen = <String>{};
  for (final option in options) {
    final normalized = normalizeQuizOption(option);
    if (normalized.isEmpty || !seen.add(normalized)) return false;
  }
  return true;
}

/// True only when [options] can be shown as a fair question:
/// at least two options (or exactly [expectedCount]), every
/// option non-empty and normalized-distinct, and [correctIndex]
/// pointing at one of them. Because options are distinct, the
/// correct text can appear exactly once.
bool isValidQuizOptions(
  List<String> options,
  int correctIndex, {
  int? expectedCount,
}) {
  if (expectedCount != null && options.length != expectedCount) {
    return false;
  }
  if (options.length < 2) return false;
  if (correctIndex < 0 || correctIndex >= options.length) return false;
  return hasDistinctQuizOptions(options);
}

/// Picks up to [count] distractors from [candidates] that are
/// normalized-distinct from each other, from [correct], and from
/// every value in [forbidden] (for example the target word's
/// other listed synonyms, which would also be correct answers).
List<String> selectDistinctDistractors(
  Iterable<String> candidates, {
  required String correct,
  Iterable<String> forbidden = const [],
  int count = 3,
}) {
  final seen = <String>{
    normalizeQuizOption(correct),
    for (final value in forbidden) normalizeQuizOption(value),
  }..remove('');
  final out = <String>[];
  for (final candidate in candidates) {
    final normalized = normalizeQuizOption(candidate);
    if (normalized.isEmpty || !seen.add(normalized)) continue;
    out.add(candidate.trim());
    if (out.length >= count) break;
  }
  return out;
}
