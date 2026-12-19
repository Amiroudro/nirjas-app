/// MEMORY BRIDGE (Rudro, 2026-11-27 01:30) — the personal layer on
/// the app-wide [LinkIndex].
///
/// When the reader opens a story, the bridge quietly connects it to
/// ONE story they previously read (marked "পড়া হয়েছে", i.e. in
/// [AppState.readStories]) that shares a link with it. Everything is
/// computed ON THE PHONE from local read history + the bundled link
/// index: no network, no server, nothing leaves the device. The
/// coordinator places [MemoryBridgeCard] at the top of the story
/// page; this file only computes WHICH old story and WHY.
///
/// Relation to the parallel builders (read-only here, never edited):
/// * [LinkIndex] is the ONLY source of links — this file adds no
///   lookup logic of its own, only rules on top of its lookups.
/// * Precedent Explorer (lib/data/precedent_explorer.dart) matches a
///   story to EARLIER stories in the whole archive and reads outcomes
///   from INTERVENING follow-ups. The bridge reuses exactly that
///   intervening-follow-up definition for its "new consequence"
///   reason (a story dated strictly between the old story and the
///   current one, sharing a connecting link) — but filters the
///   candidates to stories THIS reader actually opened, and picks
///   one bridge instead of five precedents. Its "continuation"
///   reason is narrower than a precedent: the current story's own
///   timeline must name the old story in `linked_story_ids` (the
///   bundle's explicit editorial follow-up link, 427 of them).
/// * Claim Anatomy (lib/data/claim_anatomy.dart) defines a real
///   dispute as `opinion_comparison.differs` non-empty AND viewpoints
///   from at least two distinct publications. The bridge reuses
///   that rule verbatim for one of its contradiction sources.
/// * Living Facts (lib/widgets/living_facts_badge.dart) defines a
///   genuine replacement as a volatile, superseded ledger entry
///   whose replacement exists, matched by digit-normalised
///   `matchTokens`. The bridge reuses that rule (same digit
///   normalisation, re-implemented here so this data file stays
///   widget-free) for its other contradiction source.
///
/// Link kinds — the bundle carries NO standalone "policy" field, so
/// the three named reasons are derived honestly from what it does
/// carry, and the card always NAMES the shared value so the reader
/// can judge it:
/// * institution — a knowledge-map node of kind 'institution' both
///   stories carry (via [LinkIndex.storiesForNode]).
/// * country — a timeline `places` entry that is a country name
///   (fixed list below, in the bundle's English + Bengali forms)
///   both stories carry (via [LinkIndex.storiesForPlace]).
/// * policy — a shared named topic: a knowledge-map node of kind
///   'concept', or a shared grouping keyword (via
///   [LinkIndex.storiesForKeyword]). The card names it (e.g.
///   "garment", "climate"), never a bare "same policy".
///
/// A shared value counts only when the index returns at most
/// [_maxLinkStories] stories for it (20 — the same specificity
/// threshold as Precedent Explorer). That drops the too-broad links:
/// "bangladesh" the keyword (133 stories), "বাংলাদেশ" the place
/// (99), "economy & banking" (112). A shared category alone is
/// NEVER a bridge.
///
/// Reason priority (one bridge, best reason wins): contradiction
/// (only with evidence — see below; within contradictions a
/// concrete superseded figure beats a stated reversal, which beats
/// a viewpoints disagreement) > continuation > consequence >
/// named link (institution / country / policy, kind first, then
/// most specific).
///
/// CONTRADICTION HONESTY RULE — a contradiction is shown ONLY
/// where the data actually shows one, from exactly three sources:
/// 1. a Living Facts superseded value: the old story's text carries
///    a superseded entry's match tokens AND the current story's
///    text carries its replacement's tokens (old claim → new claim,
///    both kept on the bridge as evidence);
/// 2. a viewpoints disagreement: `opinion_comparison.differs` is
///    non-empty AND there are viewpoints from at least two distinct
///    publications, on the current or the old story — AND the two
///    stories share a specific link (the dispute is about their
///    shared topic, not an unrelated one);
/// 3. an explicit reversal: the current story's own headline /
///    summary / what-happened text states a reversal ("reversed",
///    "repealed", "withdrawn", "rolled back", "scrapped",
///    "overturned", "revoked", "called off" — the same phrase list
///    as Precedent Explorer) AND the two stories share a specific
///    link. The headline is quoted so the reader can judge it.
/// Where none of the three fires, the contradiction reason simply
/// never appears — it is never guessed from a comparison.
///
/// READ DATE — the bridge carries the old story's first-read date
/// ([MemoryBridge.readDate], 'yyyy-MM-dd' from
/// [AppState.readDates]) or null when no date was recorded (stories
/// marked read before read dates existed). The card then says "you
/// read this before" with no fake date.
///
/// The bridge works in BOTH directions by construction: it is a
/// pure function of (current story, readStories). Once the new
/// story is itself marked read, opening the old story finds the
/// new one as its previously-read related story. (Opening a story
/// does NOT mark it read — the reader taps "পড়া হয়েছে" on the
/// story screen's bottom bar — so the reverse bridge appears only
/// after that tap.)
library;

import '../models.dart';
import 'link_index.dart';

/// A shared value is specific enough to link on only when the index
/// returns at most this many stories for it (Precedent Explorer's
/// threshold, reused).
const int _maxLinkStories = 20;

/// How many top candidates get the (more expensive) intervening
/// follow-up scan for the consequence reason. Contradiction and
/// continuation are cheap string/set checks and run on every
/// candidate; the consequence scan walks the editions in between.
const int _maxConsequenceCandidates = 5;

/// Country names as the bundle's timeline `places` carry them
/// (English + Bengali). Only these places count as "same country";
/// cities, rivers and regions (Dhaka, Chittagong, Padma…) do not.
const Set<String> _countryNames = {
  'bangladesh',
  'বাংলাদেশ',
  'india',
  'ভারত',
  'china',
  'চীন',
  'myanmar',
  'মিয়ানমার',
  'pakistan',
  'পাকিস্তান',
  'united states',
  'যুক্তরাষ্ট্র',
  'usa',
  'vietnam',
  'ভিয়েতনাম',
  'iran',
  'ইরান',
  'australia',
  'অস্ট্রেলিয়া',
  'malaysia',
  'মালয়েশিয়া',
  'indonesia',
  'ইন্দোনেশিয়া',
  'thailand',
  'থাইল্যান্ড',
  'saudi arabia',
  'সৌদি আরব',
  'nepal',
  'নেপাল',
  'sri lanka',
  'শ্রীলঙ্কা',
  'bhutan',
  'ভুটান',
  'japan',
  'জাপান',
  'south korea',
  'দক্ষিণ কোরিয়া',
  'russia',
  'রাশিয়া',
  'ukraine',
  'ইউক্রেন',
  'united kingdom',
  'যুক্তরাজ্য',
  'france',
  'ফ্রান্স',
  'germany',
  'জার্মানি',
  'canada',
  'কানাডা',
  'turkey',
  'তুরস্ক',
  'turkiye',
  'egypt',
  'মিশর',
  'qatar',
  'কাতার',
  'uae',
  'সংযুক্ত আরব আমিরাত',
  'afghanistan',
  'আফগানিস্তান',
};

/// Keywords too generic to link on (category words, verbs, months,
/// filler — the same idea as Precedent Explorer's stopwords, kept
/// short here because keywords in the data are single headline
/// tokens and the ≤20 specificity cap already drops the worst).
const Set<String> _keywordStopwords = {
  'bangladesh',
  'bank',
  'billion',
  'crore',
  'government',
  'december',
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
  'new',
  'says',
  'say',
  'after',
  'before',
  'over',
  'amid',
  'with',
  'from',
  'into',
  'take',
  'takes',
  'seeks',
  'seek',
  'urges',
  'calls',
  'call',
  'among',
  'first',
  'year',
  'years',
  'day',
  'days',
  'week',
  'month',
  'per',
  'cent',
  'percent',
  'one',
  'two',
  'three',
  'also',
  'more',
  'than',
  'will',
  'has',
  'have',
  'had',
  'its',
  'the',
  'and',
  'for',
  'are',
  'was',
  'were',
  'not',
  'but',
  'who',
  'what',
  'when',
  'where',
  'how',
  'why',
  'this',
  'that',
  'these',
  'those',
  'his',
  'her',
  'their',
  'our',
  'your',
  'said',
  'economy & banking',
  'world',
  'politics',
  'jobs & education',
  'editorial & opinion',
};

/// Phrases that count as an explicit reversal, and only when they
/// appear in the current story's own text (same list as Precedent
/// Explorer). The matching headline is quoted on the bridge, so
/// the reader can judge a word used in another sense.
const List<String> _reversalPhrases = [
  'reversed',
  'repealed',
  'withdrawn',
  'rolled back',
  'scrapped',
  'overturned',
  'revoked',
  'called off',
];

/// Why the bridge links the two stories. Exactly one reason per
/// bridge; the card names the shared value for the named reasons.
enum MemoryBridgeReason {
  institution,
  country,
  policy,
  continuation,
  contradiction,
  consequence,
}

/// Which data actually showed a contradiction. The card words the
/// reason differently per kind so it never overclaims: a
/// [ledger] or [reversal] contradiction says "this changes what
/// the earlier story said"; a [dispute] says "people disagree
/// about this" — the disagreement is between viewpoints on the
/// topic, not proof the old story was wrong.
enum ContradictionKind { ledger, reversal, dispute }

/// One quiet link from the story being read to a story the reader
/// previously read.
///
/// Invariants (tested): [oldStory] is always in readStories and is
/// never the current story; for [institution]/[country]/[policy]
/// [sharedValue] is the shared value exactly as the data carries
/// it, never empty; for [contradiction] at least one of
/// ([oldClaim] + [newClaim]) / [detail] / [evidence] carries the
/// source — a contradiction without evidence is never built.
class MemoryBridge {
  /// The story being read.
  final StoryRef current;

  /// The previously-read story the card opens.
  final StoryRef oldStory;

  final MemoryBridgeReason reason;

  /// The named shared value: the institution, country, policy
  /// topic, or event label. Never empty.
  final String sharedValue;

  /// Verbatim extra line from the data, or null: for
  /// [MemoryBridgeReason.continuation] what is new in the current
  /// story (its one-liner or first what-happened bullet); for
  /// [MemoryBridgeReason.consequence] the intervening follow-up's
  /// headline; for [MemoryBridgeReason.contradiction] the
  /// old → new claim line, the first differing point, or the
  /// reversal headline. Never invented.
  final String? detail;

  /// Where the reason comes from, in plain words, or null: the
  /// replacement fact's source + date, the two disagreeing
  /// publications, or the intervening story's key. Null only when
  /// the reason needs no source (named links are self-evident from
  /// [sharedValue]).
  final String? evidence;

  /// Living Facts contradiction only: the superseded claim.
  final String? oldClaim;

  /// Living Facts contradiction only: the replacement claim.
  final String? newClaim;

  /// Contradiction only: which data showed it (null otherwise).
  /// The card words the reason from this, never from a guess.
  final ContradictionKind? contradictionKind;

  /// The old story's first-read date, or null when no read date
  /// was ever recorded for it (read before read dates existed).
  /// The card then says "you read this before" with no fake date.
  final DateTime? readDate;

  /// How many specific links the two stories share.
  final int sharedLinkCount;

  const MemoryBridge({
    required this.current,
    required this.oldStory,
    required this.reason,
    required this.sharedValue,
    this.detail,
    this.evidence,
    this.oldClaim,
    this.newClaim,
    this.contradictionKind,
    this.readDate,
    this.sharedLinkCount = 1,
  });

  /// True only for a contradiction that carries its source: a
  /// Living Facts old → new claim pair, or a quoted detail plus a
  /// named evidence source.
  bool get contradictionHasEvidence {
    if (reason != MemoryBridgeReason.contradiction) return true;
    if (oldClaim != null &&
        oldClaim!.trim().isNotEmpty &&
        newClaim != null &&
        newClaim!.trim().isNotEmpty) {
      return true;
    }
    return detail != null &&
        detail!.trim().isNotEmpty &&
        evidence != null &&
        evidence!.trim().isNotEmpty;
  }
}

/// Which relative bucket a read date falls in, for the card's
/// "Read {when}" line. [key] is a strings-table key
/// ('mbToday', 'mbYesterday', 'mbDaysAgo', 'mbLastWeek',
/// 'mbWeeksAgo', 'mbLastMonth', 'mbMonthsAgo'); [count] fills the
/// '{n}' in the DaysAgo / WeeksAgo / MonthsAgo strings, and is
/// null for the fixed labels.
({String key, int? count}) relativeReadBucket(
  DateTime read,
  DateTime now,
) {
  final days = DateTime(now.year, now.month, now.day)
      .difference(DateTime(read.year, read.month, read.day))
      .inDays;
  if (days <= 0) return (key: 'mbToday', count: null);
  if (days == 1) return (key: 'mbYesterday', count: null);
  if (days <= 6) return (key: 'mbDaysAgo', count: days);
  if (days <= 13) return (key: 'mbLastWeek', count: null);
  if (days <= 27) return (key: 'mbWeeksAgo', count: days ~/ 7);
  if (days <= 59) return (key: 'mbLastMonth', count: null);
  return (key: 'mbMonthsAgo', count: days ~/ 30);
}

/// Archive-wide counts for the report: how many stories get a
/// bridge at all, and the distribution of reasons. Built from a
/// sample read history (see test/memory_bridge_test.dart).
class MemoryBridgeDistribution {
  final int storyCount;
  final int storiesWithBridge;
  final int storiesWithoutBridge;
  final Map<MemoryBridgeReason, int> reasonCounts;
  final int contradictionCount;
  final int contradictionsWithEvidence;

  const MemoryBridgeDistribution({
    required this.storyCount,
    required this.storiesWithBridge,
    required this.storiesWithoutBridge,
    required this.reasonCounts,
    required this.contradictionCount,
    required this.contradictionsWithEvidence,
  });
}

enum _LinkKind { institution, country, policy }

class _Link {
  final _LinkKind kind;
  final String label;

  /// Stories in the index carrying this value (≤ [_maxLinkStories]
  /// by construction) — the specificity rank.
  final int indexCount;

  const _Link({required this.kind, required this.label, required this.indexCount});

  String get key => '${kind.name}|${label.trim().toLowerCase()}';
}

class _Candidate {
  final StoryRef ref;
  final List<_Link> shared;
  _Candidate({required this.ref, required this.shared});
}

/// The finder: one instance per lookup batch, so the per-story
/// link cache is built once (the distribution scan reuses it).
class MemoryBridgeFinder {
  final LinkIndex index;
  final List<Edition> editions;
  final List<FactLedgerEntry> factLedger;

  final Map<String, List<_Link>> _linksByKey = {};

  MemoryBridgeFinder({
    required this.index,
    required this.editions,
    this.factLedger = const [],
  });

  /// The specific shared-link values of a story, from the index
  /// only. Category is deliberately NOT a link.
  List<_Link> _linksOf(StoryRef ref) {
    final cached = _linksByKey[ref.key];
    if (cached != null) return cached;
    final story = ref.story;
    final out = <_Link>[];
    final seen = <String>{};

    void add(_Link link, int indexCount) {
      if (indexCount > _maxLinkStories) return;
      if (!seen.add(link.key)) return;
      out.add(_Link(
          kind: link.kind, label: link.label, indexCount: indexCount));
    }

    final km = story.knowledgeMap;
    if (km != null) {
      for (final node in km.nodes) {
        final label = (node.labelEn ?? node.labelBn).trim();
        if (label.isEmpty) continue;
        final count = index.storiesForNode(node).length;
        if (node.kind == 'institution') {
          add(
              _Link(
                  kind: _LinkKind.institution,
                  label: label,
                  indexCount: count),
              count);
        } else if (node.kind == 'concept') {
          add(
              _Link(
                  kind: _LinkKind.policy, label: label, indexCount: count),
              count);
        }
      }
    }
    final places = <String>{};
    for (final event in story.timeline) {
      places.addAll(event.places);
    }
    for (final place in places) {
      final name = place.trim();
      if (name.isEmpty) continue;
      if (!_countryNames.contains(name.toLowerCase())) continue;
      add(
        _Link(
            kind: _LinkKind.country,
            label: name,
            indexCount: index.storiesForPlace(name).length),
        index.storiesForPlace(name).length,
      );
    }
    for (final raw in story.keywords) {
      final kw = raw.trim().toLowerCase();
      if (kw.length < 3 || _keywordStopwords.contains(kw)) continue;
      add(
        _Link(
            kind: _LinkKind.policy,
            label: raw.trim(),
            indexCount: index.storiesForKeyword(kw).length),
        index.storiesForKeyword(kw).length,
      );
    }
    _linksByKey[ref.key] = out;
    return out;
  }

  /// Best shared link: kind first — an institution or a country is
  /// a stronger, more meaningful link than a shared topic keyword —
  /// then most specific (fewest index stories), then alphabetical.
  /// Deterministic. (All candidates are already specific: the
  /// ≤20 cap was applied when the links were built.)
  _Link _bestShared(List<_Link> shared) {
    const kindOrder = {
      _LinkKind.institution: 0,
      _LinkKind.country: 1,
      _LinkKind.policy: 2,
    };
    final sorted = [...shared]..sort((a, b) {
        final k = kindOrder[a.kind]!.compareTo(kindOrder[b.kind]!);
        if (k != 0) return k;
        final c = a.indexCount.compareTo(b.indexCount);
        if (c != 0) return c;
        return a.label.toLowerCase().compareTo(b.label.toLowerCase());
      });
    return sorted.first;
  }

  /// Full text of a story, for token / phrase matching.
  String _textOf(Story story) => [
        story.headline,
        story.summary,
        story.figures ?? '',
        ...story.whatHappened,
      ].join(' ');

  /// Digit normalisation, same rule as living_facts_badge.dart:
  /// Bengali digits → Latin, commas and spaces stripped,
  /// lower-cased. "১২,৫০০" and "12,500" both become "12500".
  String _normalizeDigits(String text) {
    final buf = StringBuffer();
    for (final rune in text.runes) {
      if (rune >= 0x09E6 && rune <= 0x09EF) {
        buf.writeCharCode(0x0030 + (rune - 0x09E6));
      } else if (rune == 0x002C || rune == 0x0020) {
        // Skip commas and spaces.
      } else {
        buf.writeCharCode(rune);
      }
    }
    return buf.toString().toLowerCase();
  }

  bool _matchesTokens(String text, List<String> tokens) {
    if (tokens.isEmpty) return false;
    final hay = _normalizeDigits(text);
    return tokens.any((t) => hay.contains(_normalizeDigits(t)));
  }

  FactLedgerEntry? _replacementOf(FactLedgerEntry entry) {
    if (!entry.hasReplacement) return null;
    for (final e in factLedger) {
      if (e.id == entry.replacedBy) return e;
    }
    return null;
  }

  /// Living Facts contradiction for this pair, or null. The old
  /// story must carry a superseded entry's tokens and the current
  /// story its replacement's tokens.
  MemoryBridge? _ledgerContradiction(
    StoryRef current,
    StoryRef old,
    _Link best,
    DateTime? readDate,
    int sharedCount,
  ) {
    if (factLedger.isEmpty) return null;
    final oldText = _textOf(old.story);
    final newText = _textOf(current.story);
    for (final entry in factLedger) {
      final replacement = _replacementOf(entry);
      if (replacement == null) continue;
      if (replacement.matchTokens.isEmpty) continue;
      if (!_matchesTokens(oldText, entry.matchTokens)) continue;
      if (!_matchesTokens(newText, replacement.matchTokens)) continue;
      final oldClaim = (entry.claimEn != null &&
              entry.claimEn!.trim().isNotEmpty)
          ? entry.claimEn!
          : entry.claimBn;
      final newClaim = (replacement.claimEn != null &&
              replacement.claimEn!.trim().isNotEmpty)
          ? replacement.claimEn!
          : replacement.claimBn;
      return MemoryBridge(
        current: current,
        oldStory: old,
        reason: MemoryBridgeReason.contradiction,
        sharedValue: best.label,
        detail: '$oldClaim  →  $newClaim',
        evidence:
            '${replacement.sourceName ?? replacement.sourceUrl} · ${replacement.asOf}',
        oldClaim: oldClaim,
        newClaim: newClaim,
        contradictionKind: ContradictionKind.ledger,
        readDate: readDate,
        sharedLinkCount: sharedCount,
      );
    }
    return null;
  }

  /// Viewpoints disagreement (Claim Anatomy's rule, verbatim):
  /// `opinion_comparison.differs` non-empty AND viewpoints from at
  /// least two distinct publications. Checked on the current story
  /// first, then the old one.
  ({String differs, String pubs})? _disputeOf(Story story) {
    final differs = story.opinionComparison?.differs ?? const [];
    if (differs.isEmpty) return null;
    String? first;
    String? second;
    final seenPubs = <String>{};
    for (final v in story.viewpoints) {
      if (v.publication.trim().isEmpty) continue;
      if (seenPubs.add(v.publication)) {
        if (first == null) {
          first = v.publication;
        } else {
          second = v.publication;
          break;
        }
      }
    }
    if (first == null || second == null) return null;
    return (differs: differs.first, pubs: '$first vs $second');
  }

  /// Any contradiction for this pair, in strength order: Living
  /// Facts superseded value, explicit reversal in the current
  /// story, viewpoints disagreement. Null when the data shows
  /// none — the reason then simply never appears.
  MemoryBridge? _contradictionFor(
    StoryRef current,
    StoryRef old,
    _Link best,
    DateTime? readDate,
    int sharedCount,
  ) {
    final ledger = _ledgerContradiction(
        current, old, best, readDate, sharedCount);
    if (ledger != null) return ledger;
    final currentText = _textOf(current.story).toLowerCase();
    if (_reversalPhrases.any(currentText.contains)) {
      return MemoryBridge(
        current: current,
        oldStory: old,
        reason: MemoryBridgeReason.contradiction,
        sharedValue: best.label,
        detail: current.story.headline,
        evidence: 'Reversal stated in this story',
        contradictionKind: ContradictionKind.reversal,
        readDate: readDate,
        sharedLinkCount: sharedCount,
      );
    }
    final dispute =
        _disputeOf(current.story) ?? _disputeOf(old.story);
    if (dispute != null) {
      return MemoryBridge(
        current: current,
        oldStory: old,
        reason: MemoryBridgeReason.contradiction,
        sharedValue: best.label,
        detail: dispute.differs,
        evidence: 'Disputed: ${dispute.pubs}',
        contradictionKind: ContradictionKind.dispute,
        readDate: readDate,
        sharedLinkCount: sharedCount,
      );
    }
    return null;
  }

  /// Continuation: the current story's own timeline names the old
  /// story in `linked_story_ids` (or, defensively, vice versa).
  /// The "what changed" line is the current story's one-liner, or
  /// its first what-happened bullet — verbatim, never invented.
  MemoryBridge? _continuationFor(
    StoryRef current,
    StoryRef old,
    _Link best,
    DateTime? readDate,
    int sharedCount,
  ) {
    String? eventTitle;
    for (final event in current.story.timeline) {
      if (event.linkedStoryIds.contains(old.key)) {
        eventTitle = (event.titleEn ?? event.titleBn).trim();
        break;
      }
    }
    eventTitle ??= (() {
      for (final event in old.story.timeline) {
        if (event.linkedStoryIds.contains(current.key)) {
          return (event.titleEn ?? event.titleBn).trim();
        }
      }
      return null;
    })();
    if (eventTitle == null || eventTitle.isEmpty) return null;
    final whatsNew = current.story.oneLiner?.trim().isNotEmpty == true
        ? current.story.oneLiner!.trim()
        : (current.story.whatHappened.isNotEmpty
            ? current.story.whatHappened.first.trim()
            : null);
    return MemoryBridge(
      current: current,
      oldStory: old,
      reason: MemoryBridgeReason.continuation,
      sharedValue: eventTitle,
      detail: whatsNew,
      readDate: readDate,
      sharedLinkCount: sharedCount,
    );
  }

  /// New consequence: an intervening story — dated strictly
  /// between the old story and the current one, sharing at least
  /// one connecting link (Precedent Explorer's follow-up
  /// definition) — exists. Its newest headline is the evidence.
  MemoryBridge? _consequenceFor(
    StoryRef current,
    StoryRef old,
    Set<String> connecting,
    _Link best,
    DateTime? readDate,
    int sharedCount,
  ) {
    if (old.edition.date.compareTo(current.edition.date) >= 0) {
      return null;
    }
    StoryRef? newest;
    for (final edition in editions) {
      if (edition.date.compareTo(old.edition.date) <= 0) continue;
      if (edition.date.compareTo(current.edition.date) >= 0) continue;
      for (final story in edition.stories) {
        final ref = StoryRef(edition: edition, story: story);
        if (ref.key == old.key || ref.key == current.key) continue;
        final links = _linksOf(ref).map((l) => l.key).toSet();
        if (links.intersection(connecting).isEmpty) continue;
        if (newest == null ||
            edition.date.compareTo(newest.edition.date) > 0) {
          newest = ref;
        }
      }
    }
    if (newest == null) return null;
    return MemoryBridge(
      current: current,
      oldStory: old,
      reason: MemoryBridgeReason.consequence,
      sharedValue: best.label,
      detail: newest.story.headline,
      evidence: newest.key,
      readDate: readDate,
      sharedLinkCount: sharedCount,
    );
  }

  DateTime? _readDateOf(String key, Map<String, String> readDates) {
    final raw = readDates[key];
    if (raw == null) return null;
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  /// The bridge for one story, or null when there is nothing to
  /// show: no previously-read related story, or this story's
  /// bridge was dismissed. Never a bridge to the story itself.
  MemoryBridge? find({
    required Edition edition,
    required Story story,
    required Set<String> readStories,
    required Map<String, String> readDates,
    Set<String> dismissedBridges = const {},
    DateTime? now,
  }) {
    final current = StoryRef(edition: edition, story: story);
    if (dismissedBridges.contains(current.key)) return null;
    if (readStories.isEmpty) return null;
    final currentLinks = _linksOf(current);
    if (currentLinks.isEmpty) return null;
    final currentKeys = currentLinks.map((l) => l.key).toSet();

    // All previously-read stories sharing at least one specific
    // link, with their contradiction / continuation checked
    // (cheap) up front.
    final scored = <(MemoryBridge? contradiction, MemoryBridge? continuation,
        _Candidate candidate, DateTime? readDate)>[];
    for (final ed in editions) {
      for (final s in ed.stories) {
        final ref = StoryRef(edition: ed, story: s);
        if (ref.key == current.key) continue;
        if (!readStories.contains(ref.key)) continue;
        final links = _linksOf(ref);
        final shared = links
            .where((l) => currentKeys.contains(l.key))
            .toList();
        if (shared.isEmpty) continue;
        final best = _bestShared(shared);
        final readDate = _readDateOf(ref.key, readDates);
        final candidate = _Candidate(ref: ref, shared: shared);
        scored.add((
          _contradictionFor(current, ref, best, readDate, shared.length),
          _continuationFor(current, ref, best, readDate, shared.length),
          candidate,
          readDate,
        ));
      }
    }
    if (scored.isEmpty) return null;

    int reasonRank((MemoryBridge?, MemoryBridge?, _Candidate, DateTime?) e) {
      // Within contradictions, a concrete superseded figure beats
      // a stated reversal, which beats a viewpoints disagreement.
      if (e.$1 != null) {
        return switch (e.$1!.contradictionKind) {
          ContradictionKind.ledger => 0,
          ContradictionKind.reversal => 1,
          _ => 2,
        };
      }
      if (e.$2 != null) return 3; // continuation
      return 4; // consequence or named link, decided below
    }

    scored.sort((a, b) {
      final r = reasonRank(a).compareTo(reasonRank(b));
      if (r != 0) return r;
      final c = b.$3.shared.length.compareTo(a.$3.shared.length);
      if (c != 0) return c;
      final d = b.$3.ref.edition.date.compareTo(a.$3.ref.edition.date);
      if (d != 0) return d;
      return a.$3.ref.key.compareTo(b.$3.ref.key);
    });

    // Consequence scan on the top few only, then re-rank:
    // consequence (2) beats a plain named link (3).
    final top = scored.take(_maxConsequenceCandidates).toList();
    final built = <MemoryBridge>[];
    for (final entry in top) {
      final contradiction = entry.$1;
      if (contradiction != null) {
        built.add(contradiction);
        continue;
      }
      final continuation = entry.$2;
      if (continuation != null) {
        built.add(continuation);
        continue;
      }
      final candidate = entry.$3;
      final best = _bestShared(candidate.shared);
      final connecting =
          candidate.shared.map((l) => l.key).toSet();
      final consequence = _consequenceFor(
        current,
        candidate.ref,
        connecting,
        best,
        entry.$4,
        candidate.shared.length,
      );
      if (consequence != null) {
        built.add(consequence);
        continue;
      }
      final reason = switch (best.kind) {
        _LinkKind.institution => MemoryBridgeReason.institution,
        _LinkKind.country => MemoryBridgeReason.country,
        _LinkKind.policy => MemoryBridgeReason.policy,
      };
      built.add(MemoryBridge(
        current: current,
        oldStory: candidate.ref,
        reason: reason,
        sharedValue: best.label,
        readDate: entry.$4,
        sharedLinkCount: candidate.shared.length,
      ));
    }
    // Entries beyond the top few were never consequence-checked;
    // they can only win as named links, and the top few already
    // outrank them on shared links / recency — unless a top entry
    // is a named link and a lower one would also be a named link
    // with fewer shared links, in which case the top one still
    // wins. So the best bridge is the first of `built`, ordered
    // by the same rank.
    int builtRank(MemoryBridge b) => switch (b.reason) {
          MemoryBridgeReason.contradiction =>
            switch (b.contradictionKind) {
              ContradictionKind.ledger => 0,
              ContradictionKind.reversal => 1,
              _ => 2,
            },
          MemoryBridgeReason.continuation => 3,
          MemoryBridgeReason.consequence => 4,
          _ => 5,
        };
    built.sort((a, b) {
      final r = builtRank(a).compareTo(builtRank(b));
      if (r != 0) return r;
      final c = b.sharedLinkCount.compareTo(a.sharedLinkCount);
      if (c != 0) return c;
      return b.oldStory.edition.date.compareTo(a.oldStory.edition.date);
    });
    return built.first;
  }

  /// Distribution over the whole archive for one read history:
  /// every story is the "current" story, the history is every
  /// other story in [readStories]. Used by the test to measure
  /// how often a bridge appears and why.
  MemoryBridgeDistribution distribution({
    required Set<String> readStories,
    required Map<String, String> readDates,
  }) {
    var storyCount = 0;
    var withBridge = 0;
    final reasonCounts = <MemoryBridgeReason, int>{};
    var contradictionCount = 0;
    var contradictionsWithEvidence = 0;
    for (final edition in editions) {
      for (final story in edition.stories) {
        storyCount++;
        final bridge = find(
          edition: edition,
          story: story,
          readStories: readStories,
          readDates: readDates,
        );
        if (bridge == null) continue;
        withBridge++;
        reasonCounts[bridge.reason] =
            (reasonCounts[bridge.reason] ?? 0) + 1;
        if (bridge.reason == MemoryBridgeReason.contradiction) {
          contradictionCount++;
          if (bridge.contradictionHasEvidence) {
            contradictionsWithEvidence++;
          }
        }
      }
    }
    return MemoryBridgeDistribution(
      storyCount: storyCount,
      storiesWithBridge: withBridge,
      storiesWithoutBridge: storyCount - withBridge,
      reasonCounts: reasonCounts,
      contradictionCount: contradictionCount,
      contradictionsWithEvidence: contradictionsWithEvidence,
    );
  }
}

/// Convenience: builds a finder for one lookup. Callers that
/// compute many bridges (tests, distribution) should reuse a
/// [MemoryBridgeFinder] instead.
MemoryBridge? findMemoryBridge({
  required LinkIndex index,
  required List<Edition> editions,
  required Edition edition,
  required Story story,
  required Set<String> readStories,
  required Map<String, String> readDates,
  Set<String> dismissedBridges = const {},
  List<FactLedgerEntry> factLedger = const [],
  DateTime? now,
}) {
  return MemoryBridgeFinder(
    index: index,
    editions: editions,
    factLedger: factLedger,
  ).find(
    edition: edition,
    story: story,
    readStories: readStories,
    readDates: readDates,
    dismissedBridges: dismissedBridges,
    now: now,
  );
}
