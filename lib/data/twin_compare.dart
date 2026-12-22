/// Twin Compare — built 2026-11-27 (Memory Tricks addition).
///
/// Twin Compare is the SAME side-by-side compare view as the Confusable
/// Pairs drill ([CompareView] in `widgets/compare_view.dart`) — it is just
/// the OTHER entry point: tap two linked items instead of opening the
/// drill. One compare view, two entries; nothing is built twice.
///
/// A twin is two entities whose decisive facts come from verified sources
/// (edition `topic_gk` distinctions / knowledge-map nodes / a checked web
/// source named on the side). A side that cannot be verified is not shown:
/// [resolveTwin] returns null when either side has no verified facts or
/// its story does not resolve in the linking index — the caller then shows
/// plain text, never a compare.
///
/// First twins (verified 2026-11-27):
/// * IMF vs World Bank — the same verified facts as the fresh-researched
///   Confusable Pair `imf-vs-world-bank` (one source of truth, see
///   [compareContentOfPair]); * LDC vs LMIC — edition distinction
///   2026-11-01 CA07; * LDC vs Developing country — 2026-11-18 CA03.
library;

import 'reference_index.dart' as ref;
import 'confusable_pairs.dart';
import 'link_index.dart';

/// One side of a comparison: its name, the decisive facts that tell it
/// apart, and the source those facts come from. Every fact is verified;
/// [facts] is never empty.
class CompareSide {
  final String nameBn;
  final String nameEn;

  /// Decisive facts, each verified against [sourceName]/[sourceUrl].
  final List<String> facts;

  final String sourceName;
  final String sourceUrl;

  /// Story the facts came from ('' for fresh-researched sides).
  final String editionDate;
  final String storyId;

  const CompareSide({
    required this.nameBn,
    required this.nameEn,
    required this.facts,
    required this.sourceName,
    required this.sourceUrl,
    this.editionDate = '',
    this.storyId = '',
  });

  /// Cross-edition story key ('YYYY-MM-DD:CA##'), or '' when the side
  /// comes from fresh research instead of an edition story.
  String get storyKey =>
      editionDate.isEmpty ? '' : '$editionDate:$storyId';
}

/// The content one compare view renders, whatever the entry point.
class CompareContent {
  final CompareSide a;
  final CompareSide b;

  /// The ONE decisive difference, stated once — never a restatement of
  /// either side's facts.
  final String decisiveDifference;

  /// One line on why the two get mixed up (framing, not a fact claim).
  final String whyMixedUp;

  const CompareContent({
    required this.a,
    required this.b,
    required this.decisiveDifference,
    required this.whyMixedUp,
  });
}

/// The shared content of a Confusable Pair, as a [CompareContent] — the
/// pair drill and Twin Compare render the same view from the same data.
CompareContent compareContentOfPair(ConfusablePair pair) {
  CompareSide side(PairSide s) => CompareSide(
        nameBn: s.nameBn,
        nameEn: s.nameEn,
        facts: [s.fact],
        sourceName: pair.sourceName,
        sourceUrl: pair.sourceUrl,
        editionDate: pair.editionDate,
        storyId: pair.storyId,
      );
  return CompareContent(
    a: side(pair.a),
    b: side(pair.b),
    decisiveDifference: pair.decisiveDifference,
    whyMixedUp: pair.whyMixedUp,
  );
}

/// One twin: two entities that can be compared, with the names a reader
/// might tap (aliases, either language, either order).
class TwinCompare {
  final String id;
  final CompareContent content;

  /// Names that resolve to side A (lowercased at match time).
  final List<String> aliasesA;

  /// Names that resolve to side B.
  final List<String> aliasesB;

  const TwinCompare({
    required this.id,
    required this.content,
    required this.aliasesA,
    required this.aliasesB,
  });
}

TwinCompare referenceTwin(ref.RowData topic) {
  CompareSide side(ref.RowData data) {
    final source = ref.source(data['src']);
    return CompareSide(nameBn: data['bn'], nameEn: data['en'],
      facts: (data['facts'] as List).cast<String>(),
      sourceName: source.first, sourceUrl: source.last);
  }
  final pair = ref.pair(topic);
  final a = side(pair.first);
  final b = side(pair.last);
  return TwinCompare(
    id: "ref-${topic['id']}",
    aliasesA: [a.nameEn.toLowerCase(), a.nameBn],
    aliasesB: [b.nameEn.toLowerCase(), b.nameBn],
    content: CompareContent(a: a, b: b, decisiveDifference: topic['contrast'],
      whyMixedUp: '${a.nameBn} — ${a.facts.first} ${b.nameBn} — ${b.facts.first}'),
  );
}

/// The IMF vs World Bank twin is built from the Confusable Pair of the
/// same name ([compareContentOfPair]) — one source of truth, so the drill
/// and the twin can never drift apart. The other twins are `const`
/// because their facts come straight from edition distinctions.
final List<TwinCompare> kTwinCompares = [
  for (final t in ref.topics)
    if (!const {'finance','ldc'}.contains(t['id'])) referenceTwin(t),
  TwinCompare(
    id: 'imf-vs-world-bank',
    content: compareContentOfPair(kConfusablePairs.firstWhere(
      (p) => p.id == 'imf-vs-world-bank',
    )),
    aliasesA: ['imf', 'আইএমএফ', 'international monetary fund'],
    aliasesB: ['world bank', 'বিশ্বব্যাংক', 'ibrd', 'আইবিআরডি'],
  ),
  const TwinCompare(
    id: 'ldc-vs-lmic',
    content: CompareContent(
      a: CompareSide(
        nameBn: 'এলডিসি (LDC)',
        nameEn: 'LDC',
        facts: ['জাতিসংঘের সিদ্ধান্তে উত্তরণ হয়।'],
        sourceName: 'জাতিসংঘ এলডিসি পোর্টাল, উত্তরণ সম্পর্কে প্রায়শ জিজ্ঞাসিত প্রশ্ন',
        sourceUrl:
            'https://www.un.org/ldcportal/en/content/frequently-asked-questions-graduation',
        editionDate: '2026-11-01',
        storyId: 'CA07',
      ),
      b: CompareSide(
        nameBn: 'নিম্ন-মধ্যম আয়ের দেশ (LMIC)',
        nameEn: 'LMIC',
        facts: ['বিশ্বব্যাংকের আয়ের শ্রেণি, এলডিসি উত্তরণ থেকে আলাদা হিসাব।'],
        sourceName: 'জাতিসংঘ এলডিসি পোর্টাল, উত্তরণ সম্পর্কে প্রায়শ জিজ্ঞাসিত প্রশ্ন',
        sourceUrl:
            'https://www.un.org/ldcportal/en/content/frequently-asked-questions-graduation',
        editionDate: '2026-11-01',
        storyId: 'CA07',
      ),
      decisiveDifference:
          'এলডিসি উত্তরণ জাতিসংঘের সিদ্ধান্ত; বিশ্বব্যাংকের নিম্ন-মধ্যম আয়ের শ্রেণি আলাদা হিসাব। একটিতে উত্তীর্ণ হলেই অন্যটিতে যাওয়া যায় না।',
      whyMixedUp:
          'দুটোই দেশের উন্নয়নের মাপকাঠি, দুটোই বাংলাদেশের উত্তরণের খবরে একসঙ্গে আসে, কিন্তু একটা জাতিসংঘের সিদ্ধান্ত, আরেকটা বিশ্বব্যাংকের হিসাব।',
    ),
    aliasesA: ['ldc', 'এলডিসি', 'least developed country', 'স্বল্পোন্নত দেশ'],
    aliasesB: [
      'lmic',
      'নিম্ন-মধ্যম আয়ের দেশ',
      'lower middle income',
      'lower-middle-income',
      'নিম্ন মধ্যম আয়',
    ],
  ),
  const TwinCompare(
    id: 'ldc-vs-developing-country',
    content: CompareContent(
      a: CompareSide(
        nameBn: 'এলডিসি (LDC)',
        nameEn: 'LDC',
        facts: ['জাতিসংঘের বিশেষ শ্রেণি, যেখানে সবচেয়ে কম উন্নত দেশগুলো থাকে।'],
        sourceName: 'ইআরডি, Sustainable Graduation (SSGP)',
        sourceUrl: 'https://ssgp.erd.gov.bd/sustainable-graduation/',
        editionDate: '2026-11-18',
        storyId: 'CA03',
      ),
      b: CompareSide(
        nameBn: 'উন্নয়নশীল দেশ',
        nameEn: 'Developing country',
        facts: ['উত্তরণের পর দেশটি সাধারণ উন্নয়নশীল দেশ হয়।'],
        sourceName: 'ইআরডি, Sustainable Graduation (SSGP)',
        sourceUrl: 'https://ssgp.erd.gov.bd/sustainable-graduation/',
        editionDate: '2026-11-18',
        storyId: 'CA03',
      ),
      decisiveDifference:
          'এলডিসি হলো জাতিসংঘের বিশেষ শ্রেণি, যেখানে সবচেয়ে কম উন্নত দেশগুলো থাকে; উত্তরণের পর দেশটি সাধারণ উন্নয়নশীল দেশ হয়।',
      whyMixedUp:
          'উত্তরণের খবরে দুটো শব্দই আসে, আর ‘উন্নয়নশীল’ শুনে মনে হয় দেশটি উন্নত হয়ে গেল, কিন্তু উত্তরণ মানেই উন্নত দেশ নয়।',
    ),
    aliasesA: ['ldc', 'এলডিসি', 'least developed country', 'স্বল্পোন্নত দেশ'],
    aliasesB: ['developing country', 'উন্নয়নশীল দেশ', 'developing countries'],
  ),
];

bool _matches(List<String> aliases, String name) {
  final n = name.trim().toLowerCase();
  if (n.isEmpty) return false;
  return aliases.any((a) => a.toLowerCase() == n);
}

/// The twin for two tapped entity names, either order, or null when no
/// built twin covers both names. Alias match only — no guessing.
TwinCompare? findTwin(String entityA, String entityB) {
  for (final twin in kTwinCompares) {
    final aFirst = _matches(twin.aliasesA, entityA) &&
        _matches(twin.aliasesB, entityB);
    final bFirst = _matches(twin.aliasesB, entityA) &&
        _matches(twin.aliasesA, entityB);
    if (aFirst) return twin;
    if (bFirst) {
      // Same twin, sides swapped so side A is always the first entity.
      return TwinCompare(
        id: twin.id,
        content: CompareContent(
          a: twin.content.b,
          b: twin.content.a,
          decisiveDifference: twin.content.decisiveDifference,
          whyMixedUp: twin.content.whyMixedUp,
        ),
        aliasesA: twin.aliasesB,
        aliasesB: twin.aliasesA,
      );
    }
  }
  return null;
}

/// Resolves two entity names through the app-wide linking index: the
/// twin must exist AND every side that cites an edition story must
/// resolve to a real story in the index. Fresh-researched sides (no
/// story key) resolve on their named source alone. Null means "do not
/// show a compare" — the caller renders plain text instead.
TwinCompare? resolveTwin(LinkIndex index, String entityA, String entityB) {
  final twin = findTwin(entityA, entityB);
  if (twin == null) return null;
  for (final side in [twin.content.a, twin.content.b]) {
    if (side.storyKey.isNotEmpty &&
        index.storyForKey(side.storyKey) == null) {
      return null;
    }
    if (side.facts.isEmpty ||
        side.sourceName.trim().isEmpty ||
        !side.sourceUrl.startsWith('http')) {
      return null;
    }
  }
  return twin;
}
