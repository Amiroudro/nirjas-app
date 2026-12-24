/// Render-time de-duplication for the story-detail page
/// (Rudro 2026-12-23: the same fact repeated 4–6× per story —
/// hero question line, মূল সংখ্যা, এক লাইনে, stickers, Remember,
/// কেন গুরুত্বপূর্ণ as "মূল তথ্য: <question>", পরীক্ষায় যেভাবে আসে
/// repeating the Remember Q/A, and a generic পরীক্ষার প্রাসঙ্গিকতা
/// line).
///
/// Design rule: each fact ONCE in story detail; a surface adds
/// distinct value or it does not render. This is render-time only —
/// edition data on the phone is never rewritten, so every existing
/// edition is fixed by the app update alone.
///
/// Pure Dart, no widgets: the screen and [buildStoryLayout] ask
/// these helpers what may render, and the unit tests pin the rules.
library;

/// Bengali digits ০–৯ → Latin, so "১২" and "12" compare equal.
String latinizeDigits(String text) {
  final out = StringBuffer();
  for (final rune in text.runes) {
    if (rune >= 0x09E6 && rune <= 0x09EF) {
      out.writeCharCode(0x30 + (rune - 0x09E6));
    } else {
      out.writeCharCode(rune);
    }
  }
  return out.toString();
}

/// Normalised text for comparison: digits Latinised, lowercased,
/// punctuation removed, a digit/letter boundary split ("১২টি" →
/// "12 টি", so the figure inside a suffixed word still matches the
/// bare figure), whitespace collapsed.
String normalizeForDedupe(String text) {
  var t = latinizeDigits(text).toLowerCase();
  t = t.replaceAllMapped(
    RegExp(r'([0-9])([^\s0-9])', unicode: true),
    (m) => '${m.group(1)} ${m.group(2)}',
  );
  t = t.replaceAllMapped(
    RegExp(r'([^\s0-9])([0-9])', unicode: true),
    (m) => '${m.group(1)} ${m.group(2)}',
  );
  t = t.replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}\s]', unicode: true), ' ');
  return t.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Question words and glue words that carry no fact identity: a
/// question ("কতটি ব্যাংক?") and its statement form ("১২টি ব্যাংকের")
/// must compare on the content words they share.
const Set<String> _glueWords = {
  // Bengali question / function words.
  'কত', 'কতটি', 'কতজন', 'কবে', 'কোথায়', 'কী', 'কে', 'কেন', 'কীভাবে',
  'কোন', 'কোনটি', 'কার', 'কাদের', 'হয়েছে', 'হয়', 'হলো', 'করেছে',
  'করেন', 'করবে', 'আছে', 'ছিল', 'টি', 'টা', 'এর', 'ও', 'এবং', 'থেকে',
  'জন্য', 'সঙ্গে', 'দিয়ে', 'হয়ে', 'করে', 'the', 'a', 'an', 'of', 'to',
  'in', 'on', 'for', 'with', 'at', 'by', 'from', 'as', 'is', 'are',
  'was', 'were', 'what', 'who', 'when', 'where', 'why', 'how', 'many',
  'much', 'which',
};

/// One token folded for comparison: Bengali case/number suffixes
/// stripped ("ব্যাংকের" → "ব্যাংক", "ব্যাংকগুলো" → "ব্যাংক") so the
/// same noun in question and statement form matches. Comparison
/// only — display text is never touched.
String _foldToken(String token) {
  var t = token;
  for (final suffix in const [
    'গুলোর',
    'গুলোতে',
    'গুলো',
    'দেরকে',
    'দের',
    'কের',
    'কে',
    'তে',
    'এর',
    'র',
    'ে',
  ]) {
    if (t.length > suffix.length + 2 && t.endsWith(suffix)) {
      t = t.substring(0, t.length - suffix.length);
      break;
    }
  }
  return t;
}

/// Content tokens of [text] for restatement comparison.
Set<String> dedupeTokens(String text) {
  final out = <String>{};
  for (final raw in normalizeForDedupe(text).split(' ')) {
    if (raw.isEmpty || _glueWords.contains(raw)) continue;
    final folded = _foldToken(raw);
    if (folded.isNotEmpty && !_glueWords.contains(folded)) out.add(folded);
  }
  return out;
}

/// True when [candidate] merely restates something in [rendered]:
/// normalised equality, one text containing the other, or ≥85% of
/// the candidate's content tokens already present in a single
/// rendered text (question-vs-statement forms of the same fact).
/// A candidate with fewer than 3 content tokens only counts as a
/// duplicate on exact/contained normalised text, so short distinct
/// labels ("বাংলাদেশ ব্যাংক") are never swallowed by a long gist.
bool isRestatement(String candidate, Iterable<String> rendered) {
  final candNorm = normalizeForDedupe(candidate);
  if (candNorm.isEmpty) return true;
  final candTokens = dedupeTokens(candidate);
  for (final other in rendered) {
    final otherNorm = normalizeForDedupe(other);
    if (otherNorm.isEmpty) continue;
    if (candNorm == otherNorm) return true;
    if (candNorm.length >= 8 &&
        (otherNorm.contains(candNorm) || candNorm.contains(otherNorm))) {
      return true;
    }
    if (candTokens.length >= 3) {
      final otherTokens = dedupeTokens(other);
      final shared = candTokens.intersection(otherTokens).length;
      if (shared / candTokens.length >= 0.85) return true;
    }
  }
  return false;
}

/// Tracks the strings a story page has already rendered, in order.
/// A surface calls [tryAdd] with its text: true → render it (and it
/// is now tracked), false → it restates an earlier surface, hide it.
class RenderedTextTracker {
  final List<String> _rendered = [];

  RenderedTextTracker([Iterable<String> seed = const []]) {
    _rendered.addAll(seed.where((s) => s.trim().isNotEmpty));
  }

  List<String> get rendered => List.unmodifiable(_rendered);

  bool isDuplicate(String candidate) => isRestatement(candidate, _rendered);

  bool tryAdd(String candidate) {
    if (candidate.trim().isEmpty) return false;
    if (isDuplicate(candidate)) return false;
    _rendered.add(candidate);
    return true;
  }

  void add(String candidate) {
    if (candidate.trim().isNotEmpty) _rendered.add(candidate);
  }
}

/// A "why it matters" that is not a why at all: the engine's
/// template ("মূল তথ্য: <question> <answer>।" / "Key fact to
/// remember: …") or any question-form text. A real why is a
/// statement of context/importance; a question restates a
/// Remember card and must not render under কেন গুরুত্বপূর্ণ.
bool isTemplateWhy(String text) {
  final t = text.trim();
  if (t.isEmpty) return true;
  final lower = t.toLowerCase();
  if (t.startsWith('মূল তথ্য') ||
      t.startsWith('মনে রাখার মূল তথ্য') ||
      t.startsWith('মনে রাখুন') ||
      lower.startsWith('key fact') ||
      lower.startsWith('fact to remember') ||
      lower.startsWith('remember:')) {
    return true;
  }
  // Question form anywhere in the sentence: "…কতটি ব্যাংক? ১২।"
  if (t.contains('?')) return true;
  return false;
}

/// Generic exam-relevance filler that names no subject, node or
/// question type: the category template the engine stamps on every
/// story ("Banking and finance -- core BCS/Bank economy topic.")
/// and the app's own fallback line. Specific relevance (a syllabus
/// topic, a marks bucket, linked past-paper questions) is not
/// generic and still renders.
bool isGenericExamRelevance(String text) {
  final t = text.trim().toLowerCase();
  if (t.isEmpty) return true;
  if (t.contains('core bcs') ||
      t.contains('-- core') ||
      t.contains('core topic') ||
      t.contains('linked to the exam syllabus') ||
      t.contains('current affairs, linked')) {
    return true;
  }
  if (text.contains('সাম্প্রতিক ঘটনা, পরীক্ষার সিলেবাসের সঙ্গে যুক্ত') ||
      text.contains('পরীক্ষার সিলেবাসের সঙ্গে যুক্ত')) {
    return true;
  }
  return false;
}

/// Whether the typographic hero's big figure may render above the
/// headline. A short numeric figure is the banner's editorial
/// identity and stays (the question subline under it is what
/// restated the fact, and that is gone). A long figure whose text
/// already sits inside the headline adds nothing and hides.
bool showHeroFigure(String? figure, String headline) {
  final f = figure?.trim() ?? '';
  if (f.isEmpty) return false;
  final words = f.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
  final hasDigit = RegExp(r'[0-9০-৯]').hasMatch(f);
  if (hasDigit && words <= 3) return true;
  return !isRestatement(f, [headline]);
}
