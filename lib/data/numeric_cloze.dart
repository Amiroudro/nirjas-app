/// Numeric cloze auto-quiz (adopt item 5, 2026-12-19, after the
/// Astra pattern): extra practice generated from an edition's
/// own key facts — the figure is blanked out of the fact's
/// source sentence and the reader picks it from four options.
///
/// Honesty rules, all enforced here:
/// * The fact value must carry exactly ONE number (a range or a
///   two-figure value is ambiguous — suppressed).
/// * Where the Bengali overlay carries the aligned key fact,
///   both languages must share the same figure; a conflict (or
///   a Bengali value with no/different figure) suppresses the
///   question in BOTH languages. No overlay fact = not
///   applicable, the English fact may still be used.
/// * The figure must appear exactly once in the source
///   sentence being blanked (zero = nothing to blank, twice =
///   the answer would stay visible — both suppressed).
/// * Distractors are deterministic perturbations of the real
///   figure, normalized-distinct from the answer, from each
///   other, and from every other figure in the same story
///   (another real figure could also be defensible), and the
///   finished question must pass [isValidQuizOptions] with
///   exactly 4 options / exactly one correct.
/// * Nothing is invented: question text is the edition's own
///   sentence, the answer is the edition's own figure.
library;

import 'dart:math';

import '../models.dart';
import 'quiz_option_validity.dart';

/// One generated numeric cloze question.
class NumericClozeQuestion {
  /// Source sentence with the figure replaced by `______`.
  final String question;

  /// Four options, exactly one correct.
  final List<String> options;
  final int correctIndex;

  /// The un-blanked source sentence (shown as explanation).
  final String explanation;

  /// Story the fact came from (source link / dedupe).
  final String storyId;

  const NumericClozeQuestion({
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    required this.storyId,
  });
}

const Map<String, String> _bnToEnDigit = {
  '০': '0', '১': '1', '২': '2', '৩': '3', '৪': '4',
  '৫': '5', '৬': '6', '৭': '7', '৮': '8', '৯': '9',
};
const List<String> _enToBnDigit = [
  '০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯',
];

String _toEnDigits(String s) {
  var out = s;
  _bnToEnDigit.forEach((bn, en) => out = out.replaceAll(bn, en));
  return out;
}

String _toBnDigits(String s) =>
    s.replaceAllMapped(RegExp(r'\d'), (m) => _enToBnDigit[int.parse(m[0]!)]);

/// A number token inside a fact value: optional currency prefix,
/// grouped/decimal digits, optional percent sign.
final RegExp _numberToken =
    RegExp(r'([$৳])?(\d+(?:,\d+)*(?:\.\d+)?)(%)?');

// A substring such as 10 in 110, or ১ in ১ হাজার ৫১৩, cannot
// stand alone as the answer. Check digit spans before blanking.
final _compound = RegExp(
  r'\d+(?:,\d+)*(?:\.\d+)?\s+(?:হাজার|লাখ|লক্ষ|কোটি|শত|দশমিক|'
  r'thousand|lakh|crore|million|billion|hundred|point)\s+\d+(?:,\d+)*(?:\.\d+)?',
  caseSensitive: false,
);

bool _uniqueNumber(String text, double value) {
  final matches = _numberToken.allMatches(text).where((m) =>
      double.tryParse(m.group(2)!.replaceAll(',', '')) == value).toList();
  if (matches.length != 1) return false;
  final hit = matches.single;
  return !_compound.allMatches(text).any((span) =>
      hit.start < span.end && hit.end > span.start);
}

class _Figure {
  /// Numeric value, e.g. 10700 for "Tk10,700".
  final double value;

  /// The full matched token text in the value, e.g. "$10.15".
  final String token;

  /// Text before/after the token in the value, e.g. "More than
  /// Tk" / " crore" — reused to format distractor options in
  /// the same shape as the answer.
  final String prefix;
  final String suffix;

  /// Decimal places in the token (distractors keep the shape).
  final int decimals;

  /// Whether the token used digit grouping (10,700).
  final bool grouped;

  const _Figure(this.value, this.token, this.prefix, this.suffix,
      this.decimals, this.grouped);
}

/// Parses the single figure in [valueText] (either digit
/// script), or null when there is not exactly one number.
_Figure? _parseFigure(String valueText) {
  final en = _toEnDigits(valueText);
  final matches = _numberToken.allMatches(en).toList();
  // A trailing/leading stray digit would make a second match;
  // exactly one number or the fact is ambiguous.
  if (matches.length != 1) return null;
  final m = matches.single;
  final digits = m.group(2)!;
  final value = double.tryParse(digits.replaceAll(',', ''));
  if (value == null || value <= 0) return null;
  final decimals =
      digits.contains('.') ? digits.split('.')[1].length : 0;
  return _Figure(
    value,
    m.group(0)!,
    en.substring(0, m.start),
    en.substring(m.end),
    decimals,
    digits.contains(','),
  );
}

String _formatNumber(double v, _Figure shape) {
  var s = v.toStringAsFixed(shape.decimals);
  if (shape.grouped && shape.decimals == 0) {
    // Re-apply thousands grouping: 9700 -> 9,700.
    final neg = s.startsWith('-');
    final body = neg ? s.substring(1) : s;
    final buf = StringBuffer();
    for (var i = 0; i < body.length; i++) {
      if (i > 0 && (body.length - i) % 3 == 0) buf.write(',');
      buf.write(body[i]);
    }
    s = '${neg ? '-' : ''}$buf';
  }
  return s;
}

/// Formats a perturbed figure in the answer's shape, in the
/// display language's digit script. The answer option itself is
/// the edition's own value text, untouched.
String _formatOption(double v, _Figure shape, String lang) {
  // Token = prefix-currency + digits + percent; rebuild it with
  // the perturbed digits, keeping currency/percent from the
  // original token, then wrap in the value's prefix/suffix.
  final tokenShape = _numberToken.firstMatch(shape.token)!;
  final currency = tokenShape.group(1) ?? '';
  final percent = tokenShape.group(3) ?? '';
  final text =
      '${shape.prefix}$currency${_formatNumber(v, shape)}$percent${shape.suffix}';
  return lang == 'bn' ? _toBnDigits(text) : text;
}

/// Deterministic plausible perturbations of [value]: nearby
/// figures a reader could confuse with the real one. Years move
/// by a few years, percents/small numbers by small steps,
/// decimals keep their precision, large figures by round
/// fractions. Every candidate is > 0 and != the answer.
List<double> _perturbations(_Figure fig) {
  final v = fig.value;
  final out = <double>[];
  void add(double x) {
    // Round to the token's precision so 4.61 -> 5.11, not 5.1100001.
    final r = double.parse(x.toStringAsFixed(fig.decimals));
    if (r > 0 && r != v && !out.contains(r)) out.add(r);
  }

  final isYear = fig.decimals == 0 && v >= 1900 && v <= 2100;
  if (isYear) {
    for (final d in [2, -3, 5, -1, 4]) {
      add(v + d);
    }
  } else if (fig.decimals > 0) {
    final step = pow(10, -fig.decimals).toDouble();
    for (final k in [50, -40, 100, -90, 25, -15, 200]) {
      add(v + k * step);
    }
    add(v * 1.1);
    add(v * 0.9);
  } else if (v <= 20) {
    for (final d in [2, -2, 3, -1, 5, 1, -3]) {
      add(v + d);
    }
  } else if (v <= 100) {
    for (final d in [6, -7, 11, -4, 15, 3]) {
      add(v + d);
    }
  } else {
    for (final f in [0.9, 1.1, 0.8, 1.25, 0.75, 1.5]) {
      add((v * f).roundToDouble());
    }
    add(v + 1000);
    add(v - 1000);
  }
  return out;
}

/// Builds up to [maxQuestions] numeric cloze questions from
/// [edition]'s key facts in [lang] ('bn' default — news reads
/// in Bengali; 'en' uses the English facts). Deterministic for
/// a given edition+language. At most 2 questions per story so
/// one story cannot dominate; stories are visited in edition
/// order and the final set is shuffled with an edition-seeded
/// RNG, so the correct option is not always in one slot.
List<NumericClozeQuestion> buildNumericClozeQuestions(
  Edition edition, {
  String lang = 'bn',
  int maxQuestions = 12,
}) {
  final rng = Random('${edition.date}:numeric-cloze:$lang'.hashCode);
  final out = <NumericClozeQuestion>[];
  final seenQuestions = <String>{};

  for (final story in edition.stories) {
    if (out.length >= maxQuestions) break;
    final enFacts = story.keyFacts;
    final bnFacts = story.bn?.keyFacts;
    // Display facts: Bengali overlay wins in bn mode when it
    // carries facts; otherwise the English facts (with Bengali
    // digits applied to options only when the sentence is
    // Bengali — an English sentence keeps English digits).
    final useBn = lang == 'bn' && bnFacts != null && bnFacts.isNotEmpty;
    final displayFacts = useBn ? bnFacts : enFacts;
    final displayLang = useBn ? 'bn' : 'en';
    if (displayFacts.isEmpty) continue;

    // Every figure mentioned by this story's facts (both
    // languages): a distractor must never equal another real
    // figure from the same story.
    final storyFigures = <double>{};
    for (final f in [...enFacts, ...?bnFacts]) {
      for (final m in _numberToken.allMatches(_toEnDigits(f.value))) {
        final v = double.tryParse(m.group(2)!.replaceAll(',', ''));
        if (v != null) storyFigures.add(v);
      }
    }

    var perStory = 0;
    for (var i = 0; i < displayFacts.length; i++) {
      if (out.length >= maxQuestions || perStory >= 2) break;
      final fact = displayFacts[i];
      final fig = _parseFigure(fact.value);
      if (fig == null) continue;

      // Cross-language agreement: when the other language
      // carries the aligned fact (same index), it must share
      // the figure. Conflict/ambiguity suppresses the question.
      final otherFacts = useBn ? enFacts : bnFacts;
      if (otherFacts != null && i < otherFacts.length) {
        final other = _parseFigure(otherFacts[i].value);
        if (other == null || other.value != fig.value) continue;
      }

      // Blank the figure in the fact's own source sentence.
      final sentence = (fact.original ?? '').trim();
      if (sentence.isEmpty) continue;
      final sentenceEn = _toEnDigits(sentence);
      if (!_uniqueNumber(sentenceEn, fig.value)) continue;
      // The value text as it appears in the sentence: try the
      // full value first ("$10.15 billion"), then the bare
      // token ("10,700" inside "Tk10,700 crore" — the value
      // "More than Tk10,700 crore" is not verbatim there).
      String? blanked;
      var answerText = fact.value.trim();
      final valueEn = _toEnDigits(answerText);
      final fullCount = valueEn.allMatches(sentenceEn).length;
      if (fullCount == 1) {
        final idx = sentenceEn.indexOf(valueEn);
        // Map the match back onto the original-script sentence:
        // digit scripts are 1:1 per character, so offsets hold.
        blanked =
            '${sentence.substring(0, idx)}______${sentence.substring(idx + valueEn.length)}';
      } else if (fullCount == 0) {
        final tokenCount = fig.token.allMatches(sentenceEn).length;
        if (tokenCount != 1) continue;
        final idx = sentenceEn.indexOf(fig.token);
        blanked =
            '${sentence.substring(0, idx)}______${sentence.substring(idx + fig.token.length)}';
        // Only the token was blanked, so options are token-shaped
        // (the unit words stay visible in the sentence).
        answerText = displayLang == 'bn'
            ? _toBnDigits(fig.token)
            : fig.token;
      } else {
        continue; // figure appears twice — answer would leak
      }
      // Reject a partial match when punctuation or a unit caused
      // the whole-value search to pick a different number.
      if (_numberToken.allMatches(_toEnDigits(blanked)).any((m) =>
          double.tryParse(m.group(2)!.replaceAll(',', '')) == fig.value)) {
        continue;
      }
      if (!seenQuestions.add(normalizeQuizOption(blanked))) continue;

      // Distractors: perturbations, never another real figure
      // from this story, normalized-distinct (validity rules).
      final tokenOnly = answerText != fact.value.trim();
      final shape = tokenOnly
          ? _Figure(fig.value, fig.token, '', '', fig.decimals, fig.grouped)
          : fig;
      final forbidden = <String>[
        for (final v in storyFigures)
          if (v != fig.value) _formatOption(v, shape, displayLang),
      ];
      final candidates = [
        for (final v in _perturbations(fig))
          if (!storyFigures.contains(v))
            _formatOption(v, shape, displayLang),
      ];
      final distractors = selectDistinctDistractors(
        candidates,
        correct: answerText,
        forbidden: forbidden,
        count: 3,
      );
      if (distractors.length < 3) continue;
      final options = [answerText, ...distractors]..shuffle(rng);
      final correctIndex = options.indexOf(answerText);
      if (!isValidQuizOptions(options, correctIndex, expectedCount: 4)) {
        continue;
      }
      perStory++;
      out.add(NumericClozeQuestion(
        question: blanked,
        options: options,
        correctIndex: correctIndex,
        explanation: sentence,
        storyId: story.id,
      ));
    }
  }
  out.shuffle(rng);
  return out;
}
