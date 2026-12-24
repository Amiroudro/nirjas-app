/// Story screen layout derivation (Phase 2, mockup image-6).
///
/// Pure Dart: turns one [Story] into the structured sections of the
/// redesigned story screen. No widgets, no invented content — every
/// string below is extracted from the edition data verbatim, or a
/// mechanical split / truncation of it. The screen renders exactly
/// what this file derives; nothing is rewritten.
///
/// Rules (from the Phase 2 brief, gist rule revised 2026-11-29):
/// * one-liner = the full news statement, very briefly: 1-2 complete
///   sentences, at most 45 words (Rudro: a reader who reads ONLY the
///   gist must know the whole news — who did what, the key numbers,
///   the date, the trigger). The old 20-word cap is superseded.
/// * tiles = figures + exam_facts split on ';', max 4, no duplicates,
///   no tile whose text already appears in the one-liner or a bullet.
/// * bullets = remaining summary sentences, 2–3.
/// * why = the story's why_it_matters (first sentence), else one
///   specific sentence derived from the summary, else hidden.
/// * Q→A and cloze cards derive from the story's own tile facts only;
///   when a story cannot yield a clean pair, the section is hidden
///   rather than invented.
/// * the bar chart appears only when 3+ comparable numbers share one
///   unit in the figures.
/// * the collapsed section holds the full summary, people and sources.
library;

import '../models.dart';
import 'story_dedupe.dart';

/// Bengali danda — the sentence terminator in the Bengali data.
/// (NOT U+09E4 — that was the v1.2.1 bug.)
const String danda = '।';

bool _isDigit(String c) {
  final code = c.codeUnitAt(0);
  return (code >= 0x30 && code <= 0x39) ||
      (code >= 0x09E6 && code <= 0x09EF); // Bangla digits ০–৯
}

/// Bangla digits ০–৯, index = Latin digit value.
const String _banglaDigits = '০১২৩৪৫৬৭৮৯';

/// Converts Bangla digits in [text] back to Latin digits, so number
/// parsing works on the Phase 4 Bengali data ("১,৩৫০ কোটি টাকা" parses
/// as 1350) exactly as it did on the old Latin-digit data.
String _latinizeDigits(String text) {
  final out = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    final code = text.codeUnitAt(i);
    if (code >= 0x09E6 && code <= 0x09EF) {
      out.write(_banglaDigits.indexOf(text[i]).toString());
    } else {
      out.write(text[i]);
    }
  }
  return out.toString();
}

/// True when [text] contains any digit, Latin or Bangla.
bool _hasDigit(String text) => RegExp(r'[0-9০-৯]').hasMatch(text);

/// Digit characters for number-phrase patterns: Latin 0-9 and Bangla
/// ০-৯. Always used inside a character class: `[$_d]`, `[$_d,]`.
const String _d = '0-9০-৯';

/// Splits [text] into sentences on the Bengali danda, Latin '.', '?'
/// and '!'. A '.' between two digits (e.g. 51.62) is not a sentence
/// end. The terminator stays attached to its sentence.
List<String> splitSentences(String text) {
  final out = <String>[];
  final t = text.trim();
  var start = 0;
  for (var i = 0; i < t.length; i++) {
    final c = t[i];
    final isTerm = c == danda || c == '.' || c == '?' || c == '!';
    if (!isTerm) continue;
    if (c == '.' &&
        i > 0 &&
        i + 1 < t.length &&
        _isDigit(t[i - 1]) &&
        _isDigit(t[i + 1])) {
      continue;
    }
    final sentence = t.substring(start, i + 1).trim();
    if (sentence.isNotEmpty) out.add(sentence);
    start = i + 1;
  }
  final tail = t.substring(start).trim();
  if (tail.isNotEmpty) out.add(tail);
  return out;
}

/// First sentence of [text], or the whole text when there is no
/// terminator.
String firstSentence(String text) {
  final sentences = splitSentences(text);
  return sentences.isEmpty ? text.trim() : sentences.first;
}

/// Everything after the first sentence, or '' when there is only one.
String restOf(String text) {
  final first = firstSentence(text.trim());
  if (first.length >= text.trim().length) return '';
  return text.trim().substring(first.length).trim();
}

int wordCount(String text) =>
    text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;

/// Truncates [text] to at most [maxWords] words, adding '…' when cut.
String capWords(String text, int maxWords) {
  final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.length <= maxWords) return text.trim();
  return '${words.take(maxWords).join(' ')}…';
}

/// Normalised text for dedup: lowercase, punctuation and extra
/// whitespace removed, Bengali digits Latinised ("১২" == "12").
/// Digits are kept, so two facts that differ only in their number
/// are NOT treated as duplicates. See story_dedupe.dart.
String normalizeFact(String text) => normalizeForDedupe(text);

// ---------------------------------------------------------------------------
// Numbers
// ---------------------------------------------------------------------------

/// Words that may follow a number as its unit. Anything else after a
/// number stays part of the label (e.g. "177 factories shut" ->
/// value "177", label "factories shut").
const Set<String> _measureUnits = {
  'percent',
  'শতাংশ',
  'billion',
  'বিলিয়ন',
  'million',
  'মিলিয়ন',
  'thousand',
  'bn',
  'mn',
  'কোটি',
  'লাখ',
  'হাজার',
  'টাকা',
  'taka',
  'dollars',
  'dollar',
};

const List<String> _monthWords = [
  'january',
  'february',
  'march',
  'april',
  'may',
  'june',
  'july',
  'august',
  'september',
  'october',
  'november',
  'december',
  'জানুয়ারি',
  'ফেব্রুয়ারি',
  'মার্চ',
  'এপ্রিল',
  'মে',
  'জুন',
  'জুলাই',
  'আগস্ট',
  'সেপ্টেম্বর',
  'অক্টোবর',
  'নভেম্বর',
  'ডিসেম্বর',
];

/// A number as it appears in the data: optional currency prefix,
/// a number or a range ("2-3", "২০০–৩০০"), and an optional measure unit.
/// Digits may be Latin (English data) or Bangla (Phase 4 Bengali data).
/// A range separator may be a hyphen or an en/em dash: the Phase 4
/// converter writes Bengali ranges with '–' ("২০০–৩০০ কোটি টাকা"), and
/// the chart/tiles must still read the unit after the range.
final RegExp _numberRe = RegExp(
  '(Tk|৳|\\\$)?\\s*[$_d][$_d,]*(?:\\.[$_d]+)?(?:\\s*[-–—]\\s*[$_d][$_d,]*(?:\\.[$_d]+)?)?'
  r'(?:\s*(?:percent|শতাংশ|billion|বিলিয়ন|million|মিলিয়ন|thousand|bn|mn|কোটি|লাখ|হাজার|টাকা|taka|dollars?))?(?:\s*(?:টাকা|ডলার|taka|dollars?))?',
);

/// Digits only (a single number or a range) inside a number phrase.
final RegExp _digitsRe = RegExp(
  '[$_d][$_d,]*(?:\\.[$_d]+)?(?:\\s*[-–—]\\s*[$_d][$_d,]*(?:\\.[$_d]+)?)?',
);

/// The first usable number phrase in [text], or null. A match is
/// rejected when it is a time ("3:45pm"), part of a date ("1 November
/// 2026"), or a bare year standing alone — those are not tile values.
({String phrase, int start, int end, double value})? firstNumber(String text) {
  for (final m in _numberRe.allMatches(text)) {
    final phrase = m.group(0)!.trim();
    // A time, not a value.
    if (m.end < text.length && text[m.end] == ':') continue;
    // A date ("1 November 2026") or a bare year: not a value.
    // The month may sit before the number ("November 2026") or
    // after it ("1 November 2026").
    final after = text.substring(m.end).trimLeft();
    final nextWord =
        after.split(RegExp(r'[\s,;()]+')).firstOrNull?.toLowerCase() ?? '';
    if (_monthWords.contains(nextWord)) continue;
    final before = text.substring(0, m.start).trimRight();
    final prevWord =
        before.split(RegExp(r'[\s,;()]+')).lastOrNull?.toLowerCase() ?? '';
    if (_monthWords.contains(prevWord)) continue;
    if (RegExp(r'^[0-9০-৯]{4}$').hasMatch(phrase) && nextWord.isEmpty) continue;
    final value = _numberValue(phrase);
    if (value == null) continue;
    return (phrase: phrase, start: m.start, end: m.end, value: value);
  }
  return null;
}

/// Numeric value of a number phrase; a range ("2-3") becomes its
/// midpoint (the display keeps the original "2-3" text). Bangla digits
/// are normalised to Latin before parsing ("১,৩৫০" -> 1350).
double? _numberValue(String phrase) {
  final nums = RegExp(r'[0-9০-৯][0-9০-৯,]*(?:\.[0-9০-৯]+)?')
      .allMatches(phrase)
      .map((m) =>
          double.tryParse(_latinizeDigits(m.group(0)!).replaceAll(',', '')))
      .whereType<double>()
      .toList();
  if (nums.isEmpty) return null;
  if (nums.length == 1) return nums.first;
  return (nums.first + nums.last) / 2;
}

/// Unit key for comparability: currency prefix + measure unit, both
/// lowercased (e.g. "tk|বিলিয়ন", "$|billion", "|percent"). The prefix
/// recognises the Bengali forms too: "টাকা"/"৳" is taka, "ডলার" is
/// dollars — so the Phase 4 Bengali figures group exactly like the
/// English ones did.
String? numberUnit(String phrase) {
  final lower = phrase.toLowerCase();
  var prefix = '';
  if (lower.contains('tk') || lower.contains('৳') || lower.contains('টাকা')) {
    prefix = 'tk';
  } else if (lower.contains('\$') || lower.contains('ডলার')) {
    prefix = '\$';
  }
  for (final unit in _measureUnits) {
    if (lower.contains(unit)) return '$prefix|$unit';
  }
  return null;
}

/// Display form of a unit key ("tk|বিলিয়ন" -> "Tk বিলিয়ন" in English,
/// "টাকা বিলিয়ন" in Bengali; "$|বিলিয়ন" -> "$ বিলিয়ন" / "ডলার বিলিয়ন").
/// The 'Tk' literal must never leak into Bengali UI (Phase 4) except
/// for the single allowlisted FactTile.original slot, which this
/// function does not render.
String unitDisplay(String unitKey, {String lang = 'en'}) {
  final parts = unitKey.split('|');
  final prefix = parts[0];
  final unit = parts.length > 1 ? parts[1] : '';
  final shown = switch (prefix) {
    'tk' => lang == 'bn' ? 'টাকা' : 'Tk',
    '\$' => lang == 'bn' ? 'ডলার' : '\$',
    _ => '',
  };
  return [shown, unit].where((s) => s.isNotEmpty).join(' ');
}

// ---------------------------------------------------------------------------
// Tiles
// ---------------------------------------------------------------------------

/// One "মনে রাখুন" fact tile. [label] is the small kicker on top,
/// [value] the large bold fact, [original] the source sentence the
/// tile was derived from (Bengali mode: the full Bengali fact; the
/// mechanical path: the tiny English figure) — kept for dedup and
/// for the tests that assert it exists, but NEVER rendered as a
/// third line: it restates label + value, which is exactly the
/// repetition Rudro flagged (2026-11-26, Trump tariff tiles).
/// [displayValue] is the figure as shown: the value with its unit
/// attached ("২০%", "প্রায় ৩০ বিলিয়ন ডলার"), so a % never floats
/// away from its number. [explanation] is a short line that adds
/// meaning beyond label + figure, or null when the fact says
/// nothing more — a tile never repeats itself to fill space.
/// [isNumeric] whether the value is a number (accent-coloured) or
/// text (ink).
class FactTile {
  final String label;
  final String value;
  final String? original;
  final bool isNumeric;
  final String displayValue;
  final String? explanation;

  const FactTile({
    required this.label,
    required this.value,
    this.original,
    required this.isNumeric,
    required this.displayValue,
    this.explanation,
  });
}

/// Cleans a tile kicker label: a trailing '…' (the splitter cut the
/// sentence), a dangling '%' (it belongs with the figure, not the
/// label — "চীনের ওপর সর্বোচ্চ %" in the Trump tiles), and a
/// trailing 'প্রায়' (it belongs with the figure as "প্রায় ৩০").
/// The words themselves are never rewritten — only the splinters
/// left by the mechanical split are removed.
String _cleanTileLabel(String label) {
  var t = label.trim();
  t = t.replaceAll(RegExp(r'[….]+$'), '').trim();
  // Trailing punctuation FIRST: capWords leaves "৮.০৭%," — the
  // comma after the % would block the number-strip below, and the
  // strip below would then leave the % behind.
  t = t.replaceAll(RegExp(r'[\s,;:]+$'), '').trim();
  t = t.replaceAll(RegExp(r'\s+প্রায়\s*$'), '').trim();
  // A '%' that is not attached to a digit dangles in the label.
  t = t.replaceAll(RegExp(r'\s%'), ' ');
  t = t.replaceAll(RegExp(r'([^\s0-9০-৯])%'), r'$1');
  // A trailing number + '%' (a figure the mechanical split left in
  // the kicker, e.g. "যুব বেকারত্ব (…) ৮.০৭%") belongs with the
  // figure, not the label — remove the whole number phrase. The
  // rate itself is not lost: the explanation is derived from the
  // sentence after this cleaning, so it keeps the number.
  t = t.replaceAll(RegExp(r'\s+[0-9০-৯.,–\-]+%$'), '').trim();
  // Collapse the hole a removed number leaves inside parentheses.
  t = t.replaceAll('( ', '(').replaceAll(' )', ')');
  t = t.replaceAll(RegExp(r'[\s,;:]+$'), '').trim();
  t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
  return t;
}

/// Digits of a number phrase, Latinised and stripped of separators,
/// for comparing a tile value with a number found in a sentence
/// ("২০" == "২০", "২০–৪০" == "২০৪০" after stripping the dash).
String _digitKey(String text) =>
    _latinizeDigits(text).replaceAll(RegExp(r'[^0-9.]'), '');

/// The figure as shown: the tile's number with its unit attached.
/// [original] is the full fact sentence the tile came from. The
/// number is located by its digits (never by position — the
/// sentence may open with a different number), then the unit that
/// directly follows it is attached: a '%' right after the number,
/// or measure words the number regex already captures ("৩০ বিলিয়ন
/// ডলার"), plus a preceding "প্রায়"/"around". In Bengali mode a
/// leading "Tk"/"$" is translated ("টাকা"/"ডলার") — 'Tk' must never
/// leak into Bengali UI (Phase 4). Returns [value] unchanged when
/// no matching number is found.
String _figureWithUnit(String value, String? original, {String lang = 'bn'}) {
  if (original == null || original.trim().isEmpty) return value;
  final want = _digitKey(value);
  if (want.isEmpty) return value;
  for (final m in _numberRe.allMatches(original)) {
    final phrase = m.group(0)!.trim();
    if (_digitKey(phrase) != want) continue;
    // Keep the tile's own digits (Bengali stays Bengali — the
    // sentence's phrase may be in the other language); take only
    // the unit words that follow the number in the sentence.
    var figure = value;
    final numMatch = _digitsRe.firstMatch(phrase);
    final afterNumber =
        numMatch == null ? '' : phrase.substring(numMatch.end).trim();
    if (afterNumber.isNotEmpty && !figure.contains(afterNumber)) {
      figure = '$figure $afterNumber';
    }
    // A '%' directly after the number is not part of the regex.
    if (m.end < original.length &&
        original[m.end] == '%' &&
        !figure.endsWith('%')) {
      figure += '%';
    }
    // A preceding "প্রায়"/"around" belongs with the figure.
    final before = original.substring(0, m.start).trimRight();
    final prevWord = before.split(RegExp(r'[\s,;()]+')).lastOrNull ?? '';
    if ((prevWord == 'প্রায়' || prevWord.toLowerCase() == 'around') &&
        !figure.startsWith(prevWord)) {
      figure = '$prevWord $figure';
    }
    if (lang == 'bn') {
      figure = figure.replaceFirst(RegExp(r'^Tk\s+'), 'টাকা ');
      figure = figure.replaceFirst(RegExp(r'^\$\s*'), 'ডলার ');
    }
    return figure;
  }
  return value;
}

/// One word, normalised for comparison: punctuation stripped, the
/// Bengali genitive ('ডলারের' -> 'ডলার') folded, digits Latinised.
String _tileWordKey(String word) {
  var w = _latinizeDigits(word.toLowerCase())
      .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}]', unicode: true), '');
  if (w.endsWith('ের')) w = w.substring(0, w.length - 2);
  if (w.endsWith('র') && w.length > 2) w = w.substring(0, w.length - 1);
  return w;
}

/// The tile's explanation line, or null. It is what is left of the
/// fact's OWN sentence once the label's words and the figure's words
/// are taken out — so it can only add meaning, never repeat the
/// kicker or the figure.
///
/// ADAPTIVE (2026-11-29, Rudro): the explanation loses NO word of
/// its sentence. [original] is usually that one sentence, and then
/// this changes nothing except the two drops below; but for a fact
/// whose source is a whole passage, the remainder of the whole
/// passage is OTHER facts, not this tile's meaning — so the
/// explanation is taken from the sentence that shares the most
/// words with the label + figure (first sentence on a tie or no
/// match). The bound is the content's own structure (one sentence),
/// never a word count: the old 12-word cap cut real remainders
/// (up to 100+ words on passage sources). A remainder of only
/// function words ("of the year") is still dropped: it adds no
/// meaning. And a ONE-word remainder is dropped too (Rudro's
/// 2026-11-26 direction: the explanation must add meaning, at
/// least two content words): measured 295 one-word remainders
/// across the bundle and most are dangling fragments ("according",
/// "risk", "Bank"), not facts — a bare word, even a second figure
/// ("15,000"), is not a readable explanation line. The tile still
/// shows its label + figure in full, so nothing essential is lost.
String? _tileExplanation(String? original, String label, String displayValue) {
  if (original == null || original.trim().isEmpty) return null;
  // Every word of the kicker/figure is stopped, however often it
  // occurs in the sentence: the label is a SPLIT of the same
  // sentence, so a word can occur in both halves (Ganges treaty
  // tile: "মেয়াদ ... ১২ ডিসেম্বর" in the label AND in the
  // remainder) and a counted stop-set lets the second occurrence
  // through — the exact repetition Rudro flagged (2026-11-26).
  final stop = <String>{};
  for (final w in [
    ...label.split(RegExp(r'\s+')),
    ...displayValue.split(RegExp(r'\s+'))
  ]) {
    final k = _tileWordKey(w);
    if (k.isNotEmpty) stop.add(k);
  }
  // The fact's own sentence: the one sharing the most kicker /
  // figure words. A one-sentence source is itself; a passage
  // source narrows to the sentence the fact came from.
  var sentence = original;
  final sentences = splitSentences(original);
  if (sentences.length > 1) {
    var best = 0;
    var bestScore = 0;
    for (var i = 0; i < sentences.length; i++) {
      var score = 0;
      for (final raw in sentences[i].split(RegExp(r'\s+'))) {
        if (stop.contains(_tileWordKey(raw))) score++;
      }
      if (score > bestScore) {
        bestScore = score;
        best = i;
      }
    }
    sentence = sentences[best];
  }
  final rest = <String>[];
  for (final raw in sentence.split(RegExp(r'\s+'))) {
    final k = _tileWordKey(raw);
    if (k.isEmpty) continue;
    if (stop.contains(k)) continue;
    final cleaned = raw
        .replaceAll('"', '')
        .replaceAll("'", '')
        .replaceAll(RegExp(r'^[\(\[\{]+|[\)\]\}।.,;:]+$'), '');
    rest.add(cleaned);
  }
  final words = rest.where((w) => w.trim().isNotEmpty).toList();
  if (words.isEmpty) return null;
  final taken = words.toList();
  // Never end the line on a dangling function word ("…acceptance
  // of the"): drop trailing function words until the line ends on a
  // content word.
  const functionWords = {
    'the',
    'a',
    'an',
    'of',
    'to',
    'and',
    'or',
    'in',
    'on',
    'for',
    'with',
    'at',
    'by',
    'from',
    'as',
    'is',
    'are',
    'was',
    'were',
    'এর',
    'ও',
    'এবং',
    'থেকে',
    'জন্য',
    'সঙ্গে',
  };
  while (taken.length > 1 && functionWords.contains(taken.last.toLowerCase())) {
    taken.removeLast();
  }
  if (taken.isEmpty) return null;
  // The line must carry at least TWO content words, not just
  // function words ("of the year" is not an explanation) — and a
  // single content word is not one either: measured 295 one-word
  // remainders across the bundle and most are dangling fragments
  // ("according", "risk", "Bank"). Rudro's 2026-11-26 direction:
  // the explanation adds meaning, or there is no third line.
  final contentCount =
      taken.where((w) => !functionWords.contains(w.toLowerCase())).length;
  if (contentCount < 2) return null;
  return taken.join(' ');
}

/// A stored one-liner that is not a complete sentence: cut off
/// mid-sentence ('…', ';', ',' or a dangling conjunction), or with
/// no sentence-ending দাঁড়ি/period at all. (2026-11-26, Trump
/// tariff story: the stored value ends '…including China, Japan
/// and…' — a fragment, not a gist.)
bool _isTruncatedGist(String text, String lang) {
  final t = text.trim();
  if (t.isEmpty) return true;
  if (t.endsWith('…') ||
      t.endsWith('...') ||
      t.endsWith(';') ||
      t.endsWith(',') ||
      t.endsWith('—') ||
      t.endsWith('–')) {
    return true;
  }
  var end = t;
  while (end.isNotEmpty && '”"\')]}'.contains(end[end.length - 1])) {
    end = end.substring(0, end.length - 1).trimRight();
  }
  if (end.isEmpty) return true;
  final last = end[end.length - 1];
  if (last == '।' || last == '.' || last == '?' || last == '!') {
    return false;
  }
  final lastWord = end.split(RegExp(r'\s+')).last.toLowerCase();
  if (const {'and', 'including', 'with', 'এবং', 'সহ', 'ও', 'এর'}
      .contains(lastWord)) {
    return true;
  }
  // Wrong language in the field (the one-liner audit found Bengali
  // text in EN one-liners and English text in BN ones): a gist in
  // the wrong language is not a gist at all.
  final hasBengali = RegExp(r'[\u0980-\u09FF]').hasMatch(t);
  final hasLatin = RegExp(r'[A-Za-z]').hasMatch(t);
  if (lang == 'en' && hasBengali) return true;
  if (lang == 'bn' && hasLatin && !hasBengali) return true;
  if (lang == 'bn') {
    // A "fact: value (date)" line is not a gist (v2 BN fact lines,
    // e.g. "…: 3.2% (2026)"). A colon followed by a value and a
    // parenthesis with a Latin digit is the tell; Bengali digits in
    // the parenthesis do not count.
    if (RegExp(r':\s*[^:()]*\(\d').hasMatch(t)) return true;
    // Mixed-language salad: mostly Latin text, or several lowercase
    // Latin words, in a Bengali field. Proper nouns (capitalised)
    // and digits do not count.
    final latinChars = t.replaceAll(RegExp(r'[^A-Za-z]'), '').length;
    final nonSpace = t.replaceAll(RegExp(r'\s'), '').length;
    if (nonSpace > 0 && latinChars / nonSpace > 0.40) return true;
    final lowercaseLatinWords = t
        .split(RegExp(r'\s+'))
        .where((w) => RegExp(r'^[a-z]{2,}$').hasMatch(w))
        .length;
    if (lowercaseLatinWords >= 2) return true;
  }
  // No sentence ending at all: a fragment, not a gist.
  return true;
}

/// Fallback gist for a truncated stored one-liner: the first
/// COMPLETE summary sentence(s), at most 45 words in total
/// (Rudro 2026-11-29: 1-2 sentences carrying the full news statement
/// very briefly — the old 20-word cap is what emptied gists). A
/// sentence longer than 45 words is shortened to a complete clause
/// within the cap; with no clause boundary, the first 45 words are
/// kept and closed with the terminator. A complete short sentence is
/// always better than a chopped fragment; the stored fragment is
/// never shown.
/// Returns null when no complete sentence exists.
String? _gistFallback(List<String> sentences, String lang) {
  final term = lang == 'bn' ? '।' : '.';
  for (var i = 0; i < sentences.length; i++) {
    final t = sentences[i].trim();
    if (t.isEmpty || _isTruncatedGist(t, lang)) continue;
    if (wordCount(t) <= 45) {
      // Short first sentence: take the second too when the total
      // stays within the cap ("1 sentence or 2 maybe").
      if (wordCount(t) < 15 && i + 1 < sentences.length) {
        final next = sentences[i + 1].trim();
        if (next.isNotEmpty &&
            !_isTruncatedGist(next, lang) &&
            wordCount('$t $next') <= 45) {
          return '$t $next';
        }
      }
      return t;
    }
    final clauses = t.split(RegExp(r'[,;—–]'));
    var acc = '';
    for (final c in clauses) {
      final cand = acc.isEmpty ? c.trim() : '$acc, ${c.trim()}';
      if (wordCount(cand) > 45) break;
      acc = cand;
    }
    if (acc.isEmpty) {
      // No clause boundary at all: keep the first 45 words and
      // close the sentence rather than returning nothing.
      final words = t.split(RegExp(r'\s+'));
      acc = words.take(45).join(' ');
    }
    if (wordCount(acc) < 6) continue;
    if (_isTruncatedGist(acc, lang)) {
      // A clause is not a sentence until it ends: close it with
      // the language's terminator rather than an ellipsis.
      return '$acc$term';
    }
    return acc;
  }
  return null;
}

String _cleanLabel(String text) {
  var t = text
      .replaceAll(RegExp(r'^[\s,;:()\-–—]+'), '')
      .replaceAll(RegExp(r'[\s,;:()\-–—]+$'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return t;
}

/// Parses one fact item (a ';'-separated fragment of figures or
/// exam_facts) into a tile. Returns null when the item cannot become
/// a clean tile. [englishItem] is the same-index item from the
/// English source, used for the tiny original figure. The label is
/// cleaned and the figure/explanation derived (see [FactTile]) so a
/// tile never repeats its own fact three times.
FactTile? parseTile(String item, String? englishItem, {String lang = 'bn'}) {
  var text = item.trim().replaceAll(RegExp(r'[।.]+$'), '').trim();
  if (text.isEmpty) return null;

  String label = '';
  String value;

  // 1. Parenthetical: "value (label)" — the period in parens.
  final paren = RegExp(r'^(.*?)\s*\(([^()]*)\)\s*$').firstMatch(text);
  if (paren != null &&
      paren.group(1)!.trim().isNotEmpty &&
      paren.group(2)!.trim().isNotEmpty) {
    value = paren.group(1)!.trim();
    label = _cleanLabel(paren.group(2)!);
  } else {
    // 2. Colon: "label: value" (short left side only).
    final colon = text.indexOf(':');
    if (colon > 0) {
      final left = text.substring(0, colon).trim();
      final right = text.substring(colon + 1).trim();
      if (wordCount(left) <= 6 && right.isNotEmpty) {
        label = left;
        value = right;
      } else {
        value = text;
      }
    } else {
      value = text;
    }
    // 3. Number: value = the number phrase, label = the rest.
    if (label.isEmpty) {
      final num = firstNumber(text);
      if (num != null) {
        value = num.phrase;
        final rest =
            '${text.substring(0, num.start)} ${text.substring(num.end)}'.trim();
        label = capWords(_cleanLabel(rest), 6);
        if (label.isEmpty) {
          value = text;
          label = '';
        }
      } else if (wordCount(text) <= 8) {
        value = text;
        label = '';
      } else {
        return null;
      }
    }
  }

  // Tiny original English figure (Bengali mode only): the number
  // phrase of the same-index English item, abbreviated like the
  // mockup ("Tk 13.5 bn").
  String? original;
  if (englishItem != null) {
    final enNum = firstNumber(englishItem);
    if (enNum != null) {
      original =
          enNum.phrase.replaceAll('billion', 'bn').replaceAll('million', 'mn');
    }
  }

  label = _cleanTileLabel(label);
  // The figure and explanation are derived from the fact sentence
  // itself ([item]): the `original` slot here is only a bare
  // number phrase (Bengali mode) or null (English mode), so it
  // cannot supply the unit or the extra words.
  final displayValue = _figureWithUnit(value, item, lang: lang);
  return FactTile(
    label: label,
    value: value,
    original: original,
    isNumeric: _hasDigit(value),
    displayValue: displayValue,
    explanation: _tileExplanation(item, label, displayValue),
  );
}

// ---------------------------------------------------------------------------
// Chart
// ---------------------------------------------------------------------------

class ChartBar {
  final String label;
  final double value;
  final String display;

  const ChartBar({
    required this.label,
    required this.value,
    required this.display,
  });
}

class ChartData {
  final String title;
  final List<ChartBar> bars;

  const ChartData({required this.title, required this.bars});
}

/// Builds the small bar chart from the figures items: 3+ comparable
/// numbers (same unit) become bars. Returns null otherwise. [lang]
/// controls the title's currency word ('Tk' in English, 'টাকা' in
/// Bengali — never 'Tk' in Bengali UI).
ChartData? buildChart(List<String> figureItems, String lang) {
  // unit key -> list of (item, number, label)
  final groups = <String,
      List<({String item, double value, String display, String label})>>{};
  for (final item in figureItems) {
    final tile = parseTile(item, null);
    if (tile == null) continue;
    // The chart works on the tile's value phrase, so a range keeps
    // its "2-3" display while the bar height uses the midpoint.
    final num = firstNumber(tile.value);
    if (num == null) continue;
    final unit = numberUnit(num.phrase);
    if (unit == null) continue;
    groups.putIfAbsent(unit, () => []).add((
      item: item,
      value: num.value,
      display: num.phrase,
      label: tile.label,
    ));
  }
  String? bestUnit;
  for (final entry in groups.entries) {
    if (entry.value.length < 3) continue;
    if (bestUnit == null || entry.value.length > groups[bestUnit]!.length) {
      bestUnit = entry.key;
    }
  }
  if (bestUnit == null) return null;
  final rows = groups[bestUnit]!;
  // Title: a word that appears before the number in every item
  // ("দৈনিক" in the QR figures) + the unit; otherwise the unit alone.
  String? commonWord;
  final firstWords = <String?>[];
  for (final row in rows) {
    final num = firstNumber(row.item);
    if (num == null) {
      firstWords.add(null);
      continue;
    }
    final before = row.item.substring(0, num.start).trim();
    firstWords.add(before.split(RegExp(r'\s+')).lastOrNull);
  }
  if (firstWords.every((w) => w != null && w == firstWords.first)) {
    commonWord = firstWords.first;
  }
  final title = commonWord != null
      ? '$commonWord (${unitDisplay(bestUnit, lang: lang)})'
      : unitDisplay(bestUnit, lang: lang);
  return ChartData(
    title: title,
    bars: rows
        .map(
          (r) => ChartBar(
            label: r.label.isEmpty ? r.display : r.label,
            value: r.value,
            display: r.display,
          ),
        )
        .toList(),
  );
}

// ---------------------------------------------------------------------------
// Q&A and cloze (recall tests, derived from the tile facts only)
// ---------------------------------------------------------------------------

class QaPair {
  final String question;
  final String answer;

  const QaPair({required this.question, required this.answer});
}

class ClozeCard {
  /// Sentence with '______' where the answer was blanked.
  final String text;

  /// The blanked-out value (digits only, e.g. "13.5").
  final String answer;

  const ClozeCard({required this.text, required this.answer});
}

/// Words that mark a label as a time period ("মে মাসের শেষ"). A
/// period cannot make a clean "কত?" question, so such tiles are
/// skipped for Q→A (the tile itself still shows).
const List<String> _timeWords = [
  'মাস',
  'সপ্তাহ',
  'বছর',
  'দিন',
  'ঘণ্টা',
  'সকাল',
  'বিকেল',
  'রাত',
  'week',
  'month',
  'year',
  'day',
  'morning',
  'evening',
  'night',
];

bool _isTimeLabel(String label) {
  final lower = label.toLowerCase();
  return _timeWords.any((w) => lower.contains(w)) ||
      _monthWords.any((w) => lower.contains(w));
}

/// 1–2 question → answer rows. Two sources, both mechanical:
/// (1) tiles — a numeric value asks "কত?", any other labelled value
/// asks "কী?"; (2) definition-shaped exam facts — an item whose first
/// two words name a subject that also appears in the headline or the
/// key people ("বাংলা QR কী?" -> its definition). Conservative by
/// design: a tile or item that cannot make a clean question is
/// skipped, and the section hides when nothing qualifies.
List<QaPair> buildQa(
  List<FactTile> tiles,
  Story story,
  String lang,
) {
  final out = <QaPair>[];
  final seen = <String>{};
  void add(String question, String answer) {
    if (out.length >= 2) return;
    if (answer.isEmpty || wordCount(answer) > 14) return;
    if (!seen.add(normalizeFact(question))) return;
    out.add(QaPair(question: question, answer: answer));
  }

  for (final tile in tiles) {
    if (out.length >= 2) break;
    final label = tile.label.trim();
    if (label.isEmpty || wordCount(label) > 6) continue;
    if (_hasDigit(label)) continue;
    if (_isTimeLabel(label)) continue;
    final answer = tile.value.trim();
    if (answer.isEmpty || wordCount(answer) > 10) continue;
    final question = lang == 'bn'
        ? (tile.isNumeric ? '$label কত?' : '$label কী?')
        : 'What is $label?';
    add(question, answer);
  }

  // Definition-shaped exam facts: "বাংলা QR <definition…>".
  if (out.length < 2) {
    final headlineNorm = normalizeFact(story.headlineIn(lang));
    final peopleNorm = normalizeFact(story.peopleIn(lang) ?? '');
    for (final raw in splitList(story.factsIn(lang))) {
      if (out.length >= 2) break;
      final item = raw.trim().replaceAll(RegExp(r'[।.]+$'), '').trim();
      if (item.isEmpty) continue;
      if (_hasDigit(item)) continue;
      final words = item.split(RegExp(r'\s+'));
      if (words.length < 9 || words.length > 20) continue;
      final subject = words.take(2).join(' ');
      final subjectNorm = normalizeFact(subject);
      if (!headlineNorm.contains(subjectNorm) &&
          !peopleNorm.contains(subjectNorm)) {
        continue;
      }
      final rest = words.skip(2).join(' ').trim();
      if (wordCount(rest) < 5 || wordCount(rest) > 14) continue;
      final question = lang == 'bn' ? '$subject কী?' : 'What is $subject?';
      add(question, rest);
    }
  }
  return out;
}

/// 2 fill-in-the-blank cards: a fact sentence with its first number
/// blanked out. The blank covers the digits only, so the currency,
/// unit and context stay visible ("দৈনিক ______ কোটি টাকা").
List<ClozeCard> buildCloze(List<String> factItems) {
  final out = <ClozeCard>[];
  for (final raw in factItems) {
    if (out.length >= 2) break;
    final item = raw.trim().replaceAll(RegExp(r'[।.]+$'), '').trim();
    if (item.isEmpty) continue;
    final num = firstNumber(item);
    if (num == null) continue;
    // Blank the digits span inside the number phrase, not the
    // currency prefix or the unit.
    final digitsMatch = _digitsRe.firstMatch(num.phrase);
    if (digitsMatch == null) continue;
    final digits = digitsMatch.group(0)!.trim();
    final blankStart = num.start + digitsMatch.start;
    final blankEnd = num.start + digitsMatch.end;
    final blanked =
        '${item.substring(0, blankStart)}______${item.substring(blankEnd)}'
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
    if (wordCount(blanked.replaceAll('______', '')) < 4) continue;
    if (out.any((c) => normalizeFact(c.answer) == normalizeFact(digits))) {
      continue;
    }
    out.add(ClozeCard(text: blanked, answer: digits));
  }
  return out;
}

// ---------------------------------------------------------------------------
// Why it matters
// ---------------------------------------------------------------------------

const List<String> _importanceCuesBn = [
  'গুরুত্ব',
  'তাৎপর্য',
  'প্রভাব',
  'সুযোগ',
  'ঝুঁকি',
  'পরীক্ষা',
  'শিক্ষা',
];

const List<String> _importanceCuesEn = [
  'important',
  'significance',
  'impact',
  'crucial',
  'matters',
  'exam',
];

/// One sentence, specific to this story — or null (the section hides).
///
/// Render-time dedupe (2026-12-23): the engine stamps most stories
/// with a template why — "মূল তথ্য: <Remember question> <answer>।" —
/// which restates the Remember card verbatim. That is not a why, so
/// the section hides. Only a real context/importance statement that
/// does not restate the headline, the one-liner, a bullet or a
/// Remember fact renders. [alreadyRendered] carries those surfaces.
String? deriveWhy(
  Story story,
  String lang,
  String oneLiner,
  List<String> bullets, {
  Iterable<String> alreadyRendered = const [],
}) {
  final rendered = <String>[
    oneLiner,
    ...bullets,
    ...alreadyRendered,
  ];
  final why = story.whyIn(lang)?.trim();
  if (why != null && why.isNotEmpty) {
    final first = firstSentence(why);
    if (isTemplateWhy(first)) return null;
    if (isRestatement(first, rendered)) return null;
    return first;
  }
  // Fall back to the last summary sentence that carries an
  // importance cue — and is not already shown elsewhere.
  final cues = lang == 'bn' ? _importanceCuesBn : _importanceCuesEn;
  final sentences = splitSentences(story.summaryIn(lang));
  for (final s in sentences.reversed) {
    final lower = s.toLowerCase();
    if (!cues.any((c) => lower.contains(c))) continue;
    if (isTemplateWhy(s)) continue;
    if (isRestatement(s, rendered)) continue;
    return s;
  }
  return null;
}

/// Exam-appearance Q/A that adds a distinct exam angle. A pair whose
/// question restates a Remember tile (the authored exam_qa is the
/// same label/value pairs as key_facts on current editions) is the
/// Remember surface wearing a second heading — it hides. A pair
/// asking something the tiles do not (a definition, a subject/node
/// angle) survives.
List<QaPair> distinctExamQa(List<QaPair> qa, List<FactTile> tiles) {
  final remember = <String>[
    for (final t in tiles) ...[
      t.label,
      '${t.label} ${t.value}',
      '${t.label} ${t.displayValue}',
    ],
  ];
  final tracker = RenderedTextTracker(remember);
  return [
    for (final pair in qa)
      // Clean questions only: a runaway authored question (the
      // data carries 50+ word ones) is not an exam angle.
      if (wordCount(pair.question) <= 25 &&
          wordCount(pair.answer) <= 14 &&
          !isRestatement(pair.question, remember) &&
          tracker.tryAdd('${pair.question} ${pair.answer}'))
        pair,
  ];
}

/// Sticker text (Rudro 2026-12-10): the fact as a STATEMENT from the
/// article — the tile's own sentence — not a "question: answer"
/// pair. The tile's `original` is the source sentence, but for some
/// facts it is a whole passage, so only its first sentence is used,
/// and only when it is short enough for a sticker and still carries
/// the figure. Anything else falls back to "label: value".
String stickerStatement(FactTile tile) {
  final value = tile.displayValue.trim();
  final original = tile.original?.trim() ?? '';
  if (original.isNotEmpty) {
    final first = firstSentence(original).trim();
    if (first.isNotEmpty &&
        first != value &&
        first.length > value.length + 3 &&
        first.length <= 110 &&
        _stickerCarriesFigure(first, value)) {
      return first;
    }
  }
  return tile.label.isNotEmpty
      ? '${tile.label}: ${tile.displayValue}'
      : tile.displayValue;
}

/// True when [sentence] carries the figure from [value]: the value's
/// digits (Bengali digits normalised to ASCII) appear in the
/// sentence. A date fact fails this on purpose — its sentence is
/// about the story, not the date — so it keeps the question form.
bool _stickerCarriesFigure(String sentence, String value) {
  String digits(String s) =>
      latinizeDigits(s).replaceAll(RegExp(r'[^0-9]'), '');
  final vd = digits(value);
  if (vd.isEmpty) return false;
  return digits(sentence).contains(vd);
}

/// Stickers that add a distinct statement (2026-12-23). A sticker
/// restating the headline, the one-liner, or its own Remember
/// question/answer does not render — on current editions the
/// sticker sentence IS the one-liner, so most stories now show no
/// stickers, and that is the point: no surface repeats a fact.
/// A sticker sentence carrying context none of those surfaces has
/// still renders (max 3, tile order).
List<String> distinctStickers(
  List<FactTile> tiles, {
  required Iterable<String> alreadyRendered,
}) {
  final tracker = RenderedTextTracker(alreadyRendered);
  final out = <String>[];
  for (final tile in tiles) {
    if (out.length >= 3) break;
    final statement = stickerStatement(tile);
    if (tracker.isDuplicate(statement)) continue;
    // Restating its own Remember Q/A is a repeat even when the
    // statement form differs from the question form: if the
    // statement carries (almost) all of the label+value content
    // tokens and adds fewer than 4 content tokens beyond the fact
    // and everything already rendered, it is that fact again,
    // however it is worded. A statement with real extra context
    // is a distinct statement and stays.
    final factTokens = dedupeTokens('${tile.label} ${tile.displayValue}');
    final statementTokens = dedupeTokens(statement);
    final renderedTokens = <String>{
      for (final r in tracker.rendered) ...dedupeTokens(r),
    };
    final extra = statementTokens.difference(factTokens).difference(
          renderedTokens,
        );
    if (factTokens.length >= 3 &&
        factTokens.intersection(statementTokens).length / factTokens.length >=
            0.85 &&
        extra.length < 4) {
      continue;
    }
    if (isRestatement(statement, [
      tile.label,
      '${tile.label} ${tile.value}',
      '${tile.label} ${tile.displayValue}',
    ])) {
      continue;
    }
    tracker.add(statement);
    out.add(statement);
  }
  return out;
}

// ---------------------------------------------------------------------------
// The whole layout
// ---------------------------------------------------------------------------

class StoryLayout {
  /// The full news statement, very briefly: 1-2 complete sentences,
  /// at most 45 words.
  final String oneLiner;

  /// Remaining summary sentences, 2–3 short bullets.
  final List<String> bullets;

  /// One story-specific sentence, or null (section hides).
  final String? whySentence;

  /// Max 4 fact tiles, figures first.
  final List<FactTile> tiles;

  /// Bar chart when 3+ comparable numbers share a unit, else null.
  final ChartData? chart;

  /// 1–2 exam Q→A rows, or empty (section hides).
  final List<QaPair> qa;

  /// Fill-in-the-blank cards, or empty (section hides).
  final List<ClozeCard> cloze;

  /// Full summary (collapsed section).
  final String fullSummary;

  /// Key people / organisations (collapsed section).
  final List<String> people;

  /// Sources (collapsed section).
  final List<SourceRef> sources;

  const StoryLayout({
    required this.oneLiner,
    required this.bullets,
    required this.whySentence,
    required this.tiles,
    required this.chart,
    required this.qa,
    required this.cloze,
    required this.fullSummary,
    required this.people,
    required this.sources,
  });
}

/// Derives the full story-screen layout from one story's data.
/// Nothing here invents content: every string comes from the data.
/// Phase 5: when the story carries the authored fields (one_liner,
/// key_facts, what_happened, exam_qa, recall_cards, detail) those
/// are read first; every section falls back to the old mechanical
/// derivation from summary / exam_facts / figures when a field is
/// absent, so old edition files render exactly as before.
StoryLayout buildStoryLayout(Story story, String lang) {
  final summary = story.summaryIn(lang);
  final sentences = splitSentences(summary);

  // One-liner: authored first, else the first summary sentence.
  // A stored one-liner that is a truncated fragment (ends in '…',
  // ';' or mid-clause — e.g. the 2026-11-26 Trump story) is NEVER
  // shown: the fallback rebuilds a complete gist sentence from the
  // summary instead. The data fix (one-liner audit) rewrites the
  // stored values; this is the safety net for any fragment that
  // still slips through. (Rudro 2026-11-26: 'এক লাইনে' must be a
  // complete gist, never a cut-off fragment.)
  final authoredOneLiner = story.oneLinerIn(lang)?.trim();
  var oneLiner = authoredOneLiner != null && authoredOneLiner.isNotEmpty
      ? authoredOneLiner
      : (sentences.isEmpty ? '' : sentences.first);
  if (_isTruncatedGist(oneLiner, lang)) {
    // A stored fragment is never shown: rebuild a complete gist
    // from the summary. If the summary offers no usable sentence,
    // the one-liner is EMPTY and the widget hides the 'এক লাইনে'
    // row entirely — an absent row is better than a fragment.
    oneLiner = _gistFallback(sentences, lang) ?? '';
  } else if (wordCount(oneLiner) > 45) {
    // A stored gist over the 45-word rule is shortened by the
    // fallback (clause cut, or first 45 words); a complete gist
    // within the rule is shown whole, never chopped with an
    // ellipsis (that is exactly what produced the 24 Nov fragment).
    // Completeness beats brevity.
    oneLiner = _gistFallback([oneLiner], lang) ?? oneLiner;
  }

  // Bullets: authored "কী ঘটেছে" first, else remaining sentences.
  final authoredBullets = story.whatHappenedIn(lang);
  final bullets = <String>[];
  if (authoredBullets.isNotEmpty) {
    // Authored bullets restate the lead verbatim in the data (e.g.
    // bn 2026-11-17 CA01: what_happened[0] == the one-liner), so
    // skip any bullet whose normalized text equals the one-liner or
    // an earlier bullet — the mechanical branch below already dedups
    // this way (see deriveWhy). The edition data is never edited for
    // this: restating the lead is legitimate authored content.
    for (final b in authoredBullets) {
      if (bullets.length >= 3) break;
      final trimmed = b.trim();
      if (trimmed.isEmpty) continue;
      // A bullet restating the gist (exact, contained, or the same
      // content tokens in statement form) adds nothing.
      if (isRestatement(trimmed, [oneLiner, ...bullets])) continue;
      bullets.add(trimmed);
    }
  } else {
    for (final s in sentences.skip(1)) {
      if (bullets.length >= 3) break;
      if (isRestatement(s, [oneLiner, ...bullets])) continue;
      if (wordCount(s) > 28) {
        final splitAt = _splitLongSentence(s);
        for (final part in splitAt) {
          if (bullets.length >= 3) break;
          if (part.trim().isNotEmpty) bullets.add(part.trim());
        }
      } else {
        bullets.add(s);
      }
    }
  }

  // Tiles: figures first, then exam facts; deduped, and never a fact
  // already stated in the one-liner or a bullet (checked as a
  // substring: a tile whose words already appear in order in the
  // shown text adds nothing).
  final figureItems = splitList(story.figuresIn(lang));
  final factItems = splitList(story.factsIn(lang));
  final figureItemsEn = splitList(story.figures);
  final factItemsEn = splitList(story.examFacts);
  final shownTexts = <String>{
    normalizeFact(oneLiner),
    for (final b in bullets) normalizeFact(b),
  };
  bool alreadyShown(String norm) =>
      norm.isEmpty || shownTexts.any((t) => t.contains(norm));
  final tiles = <FactTile>[];
  void addTile(FactTile tile) {
    final tileNorm = normalizeFact('${tile.label} ${tile.value}');
    if (alreadyShown(tileNorm)) return;
    if (tiles.any(
      (t) => normalizeFact('${t.label} ${t.value}') == tileNorm,
    )) {
      return;
    }
    shownTexts.add(tileNorm);
    tiles.add(tile);
  }

  // Authored key facts become tiles directly (max 4); the `original`
  // slot carries the fact's own full sentence, in the current
  // language. The tile is normalised
  // here — cleaned label, figure with its unit attached, explanation
  // only when the sentence adds meaning — so a tile states its fact
  // once, never three times (Rudro 2026-11-26, Trump tariff tiles).
  final authoredFacts = story.keyFactsIn(lang);
  final keyFactItems = <String>[];
  if (authoredFacts.isNotEmpty) {
    for (final f in authoredFacts) {
      if (tiles.length >= 4) break;
      if (f.value.trim().isEmpty) continue;
      keyFactItems.add(
        f.label.trim().isEmpty ? f.value : '${f.label}: ${f.value}',
      );
      // The fact's own full sentence, in the current language —
      // English tiles need it too, or the figure loses its unit
      // ("20" instead of "20%").
      final original = f.original;
      var cleanLabel = _cleanTileLabel(f.label);
      var tileValue = f.value;
      // A kicker that is only a rate ("4.2%") is the figure, not a
      // label — the data stored the pair backwards ("4.2%" / "2024").
      // Swap them so the tile reads context → figure instead of
      // figure → context. (Year/range kickers like "2024" or
      // "2026-27" are real labels and are left alone — only a bare
      // rate ends with '%' after cleaning.)
      if (cleanLabel.trim().endsWith('%')) {
        tileValue = cleanLabel;
        cleanLabel = _cleanTileLabel(f.value);
        if (cleanLabel.trim().endsWith('%')) cleanLabel = '';
      }
      final displayValue = _figureWithUnit(tileValue, original, lang: lang);
      addTile(
        FactTile(
          label: cleanLabel,
          value: tileValue,
          original: original,
          isNumeric: _hasDigit(tileValue),
          displayValue: displayValue,
          explanation: _tileExplanation(original, cleanLabel, displayValue),
        ),
      );
    }
  } else {
    void addTiles(
      List<String> items,
      List<String> itemsEn,
    ) {
      for (var i = 0; i < items.length && tiles.length < 4; i++) {
        final item = items[i];
        if (alreadyShown(normalizeFact(item))) continue;
        final englishItem =
            lang == 'bn' && i < itemsEn.length ? itemsEn[i] : null;
        final tile = parseTile(item, englishItem, lang: lang);
        if (tile == null) continue;
        addTile(tile);
      }
    }

    addTiles(figureItems, figureItemsEn);
    addTiles(factItems, factItemsEn);
  }

  // The bar chart stays derived from the figures (old field): the
  // authored key facts are at most 4 mixed-unit facts, so they
  // rarely form a 3+ comparable group — feeding them to the chart
  // halved chart coverage (14 -> 7 stories). Figures are retained
  // in the data, so the chart is unchanged from Phase 4.
  final chart = buildChart(figureItems, lang);
  final authoredQa = story.examQaIn(lang);
  final rawQa = authoredQa.isNotEmpty
      ? authoredQa
          .take(4)
          .map((e) => QaPair(question: e.q, answer: e.a))
          .toList()
      : buildQa(tiles, story, lang);
  // পরীক্ষায় যেভাবে আসে keeps only a distinct exam angle: pairs
  // restating a Remember tile hide (2026-12-23). Taking 4 authored
  // pairs before filtering lets a distinct later pair survive
  // instead of being crowded out by two Remember repeats.
  final qa = distinctExamQa(rawQa, tiles).take(2).toList();
  final authoredCloze = story.recallCardsIn(lang);
  final cloze = authoredCloze.isNotEmpty
      ? authoredCloze
          // Meta cards ("মতামতটি কোথায় প্রকাশিত হয়েছে: ______")
          // test the publication, not the news, and runaway
          // sentence-length answers are not recall cards.
          .where((c) =>
              c.cloze.contains('______') &&
              wordCount(c.answer) <= 8 &&
              wordCount(c.cloze.replaceAll('______', '')) >= 4 &&
              !c.cloze.contains('প্রকাশিত হয়েছে') &&
              !c.cloze.contains('প্রকাশ করেছে'))
          .take(2)
          .map((c) => ClozeCard(text: c.cloze, answer: c.answer))
          .toList()
      : buildCloze([...keyFactItems, ...figureItems, ...factItems]);
  final why = deriveWhy(
    story,
    lang,
    oneLiner,
    bullets,
    alreadyRendered: [
      story.headlineIn(lang),
      for (final t in tiles) '${t.label} ${t.displayValue}',
    ],
  );

  return StoryLayout(
    oneLiner: oneLiner,
    bullets: bullets,
    whySentence: why,
    tiles: tiles,
    chart: chart,
    qa: qa,
    cloze: cloze,
    fullSummary: story.detailIn(lang) ?? summary,
    people: splitList(story.peopleIn(lang)),
    sources: story.sources,
  );
}

/// Splits a long sentence at the first ';' or ',' after the 15th word,
/// so a bullet never becomes a paragraph. Words are never changed.
List<String> _splitLongSentence(String sentence) {
  final matches = RegExp(r'\S+').allMatches(sentence).toList();
  if (matches.length <= 28) return [sentence];
  final after15 = matches[15].start; // start of the 16th word
  for (var i = after15; i < sentence.length; i++) {
    if (sentence[i] == ';' || sentence[i] == ',') {
      return [
        sentence.substring(0, i + 1).trim(),
        sentence.substring(i + 1).trim(),
      ];
    }
  }
  return [sentence];
}
