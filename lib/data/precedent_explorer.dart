/// PRECEDENT EXPLORER (Rudro, 2026-11-27 01:26) — a deterministic
/// archive matcher, shown on the Story DNA page as "Similar past
/// events". No AI, no hidden score: every precedent shows the shared
/// link in plain words ("same keyword: garment").
///
/// RELATION TO [LinkIndex] — a THIN WRAPPER, not a second system.
/// Every candidate comes from the app-wide link index and nothing
/// else: [LinkIndex.storiesForKeyword], [LinkIndex.storiesForPerson],
/// [LinkIndex.storiesForPlace] and [LinkIndex.storiesForNode] (plus
/// [LinkIndex.storyForKey] to resolve evidence). This file adds only
/// three rules on top of those lookups, and no lookup logic of its
/// own:
/// 1. EARLIER ONLY — a precedent must be in an edition dated before
///    the current story's edition. A story never precedes itself.
/// 2. SPECIFIC ENOUGH — a shared value counts only when the index
///    returns at most [_maxLinkStories] stories for it (20). That
///    drops the too-broad links ("bangladesh" = 133 stories,
///    "economy & banking" = 112) and the generic places
///    ("বাংলাদেশ" = 99 timeline places, "ঢাকা" = 20). A shared
///    category alone is NEVER a precedent: it is added only as a
///    supporting reason when another link already matched.
/// 3. INTERVENING FOLLOW-UPS ONLY — the outcome of a precedent is
///    read from the stories dated strictly between the precedent and
///    the story being read, that share one of the links that
///    connected the precedent to the current story. The story being
///    read is NOT counted as evidence about its own precedent:
///    otherwise every precedent would trivially "have an outcome"
///    (it shares a link with the current story by construction).
///    Where no intervening story exists, the outcome is "not yet
///    known" — never invented, never guessed.
///
/// What an outcome answers, and only from those follow-ups (plus
/// their timelines):
/// * what happened afterward — the follow-ups' headlines and dated
///   timeline-event titles, each cited to its story;
/// * figures afterward — the follow-ups' `figures` strings, each
///   cited to its story;
/// * places affected — the follow-ups' timeline `places`, each
///   cited to its story;
/// * how long it was followed — first mention (the precedent's
///   date) to last mention (the latest follow-up's date), in days.
///   That is a span of *coverage in our archive*, not a claim about
///   how long a policy lasted;
/// * whether it was later reversed — ONLY when a follow-up's
///   headline, summary or what-happened text says so
///   ("reversed", "repealed", "withdrawn", "rolled back",
///   "scrapped", "overturned", "revoked", "called off"), quoted
///   with its source. Otherwise the answer is "not stated".
///
/// The archive is only 26 days deep (Editions 1–26 Nov 2026), so
/// precedents are young: on the bundled archive 295 of 367 stories
/// have at least one precedent, and 61% of the (top-5) precedents
/// carry a real outcome while 39% are "not yet known" — see
/// test/precedent_explorer_test.dart for the exact counts. The
/// section says where it is thin, and grows stronger as daily
/// editions accumulate.
library;

import '../models.dart';
import 'link_index.dart';

/// A shared value is specific enough to link on only when the index
/// returns at most this many stories for it.
const int _maxLinkStories = 20;

/// How many precedents the section shows, newest first.
const int kMaxPrecedents = 5;

/// How many follow-ups are shown per precedent (all of them still
/// count for the duration and the reversal scan).
const int kMaxFollowUpsShown = 3;

/// Generic words that must never link on their own. Keywords in the
/// data are single headline tokens, so verbs, months and filler
/// words would otherwise link unrelated stories.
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
  'second',
  'third',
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
  'four',
  'five',
  'six',
  'seven',
  'eight',
  'nine',
  'ten',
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
  'announces',
  'announce',
  'reports',
  'report',
  'asks',
  'ask',
  'plans',
  'plan',
  'sets',
  'set',
  'raises',
  'raise',
  'cuts',
  'cut',
  'rises',
  'rise',
  'falls',
  'fall',
  'drops',
  'drop',
  'gains',
  'gain',
  'loses',
  'lose',
  'wins',
  'win',
  'holds',
  'hold',
  'meets',
  'meet',
  'talks',
  'talk',
  'warns',
  'warn',
  'sees',
  'see',
  'gets',
  'get',
  'gives',
  'give',
  'makes',
  'make',
  'puts',
  'put',
  'keeps',
  'keep',
  'backs',
  'back',
  'eyes',
  'eye',
  'tops',
  'top',
  'hits',
  'hit',
  'faces',
  'face',
  'moves',
  'move',
  'opens',
  'open',
  'closes',
  'close',
  'begins',
  'begin',
  'ends',
  'end',
  'launches',
  'launch',
  'issues',
  'issue',
  'approves',
  'approve',
  'rejects',
  'reject',
  'passes',
  'pass',
  'fails',
  'fail',
  'shows',
  'show',
  'finds',
  'find',
  'needs',
  'need',
  'wants',
  'want',
  'looks',
  'look',
  'comes',
  'come',
  'goes',
  'go',
  'leaves',
  'leave',
  'returns',
  'return',
  'sends',
  'send',
  'brings',
  'bring',
  'offers',
  'offer',
  'allows',
  'allow',
  'bans',
  'ban',
  'extends',
  'extend',
  'delays',
  'delay',
  'eases',
  'ease',
  'spreads',
  'spread',
  'grows',
  'grow',
  'climbs',
  'climb',
  'jumps',
  'jump',
  'slides',
  'slide',
  'surges',
  'surge',
  'soars',
  'soar',
  'plunges',
  'plunge',
  'rebounds',
  'rebound',
  'recovers',
  'recover',
  'expands',
  'expand',
  'boosts',
  'boost',
  'lifts',
  'lift',
  'lowers',
  'lower',
  'hikes',
  'hike',
  'trims',
  'trim',
  'freezes',
  'freeze',
  'caps',
  'cap',
  'fixes',
  'fix',
  'revises',
  'revise',
  'updates',
  'update',
  'changes',
  'change',
  'shifts',
  'shift',
  'turns',
  'turn',
  'forms',
  'form',
  'joins',
  'join',
  'quits',
  'quit',
  'steps',
  'step',
  'vows',
  'vow',
  'pledges',
  'pledge',
  'promises',
  'promise',
  'threatens',
  'threaten',
  'demands',
  'demand',
  'accepts',
  'accept',
  'opposes',
  'oppose',
  'supports',
  'support',
  'criticises',
  'criticizes',
  'praises',
  'praise',
  'blames',
  'blame',
  'denies',
  'deny',
  'confirms',
  'confirm',
  'reveals',
  'reveal',
  'discloses',
  'disclose',
  'admits',
  'admit',
  'claims',
  'claim',
  'argues',
  'argue',
  'insists',
  'insist',
  'notes',
  'note',
  'adds',
  'add',
  'tells',
  'tell',
  'explains',
  'explain',
};

/// Places too generic to link on (verified frequencies in the
/// bundled archive: "বাংলাদেশ" 99 timeline places, "ঢাকা" 20).
const Set<String> _genericPlaces = {
  'bangladesh',
  'বাংলাদেশ',
  'dhaka',
  'ঢাকা',
};

/// Phrases that count as a reversal, and only when they appear in a
/// follow-up story's own text. The matching text is quoted with its
/// source; a story that merely contains the word in another sense
/// still shows its headline, so the reader can judge.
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

/// What kind of shared link connects a precedent to the current story.
enum PrecedentMatchKind { keyword, person, place, node, topic }

/// One visible match reason. [label] is the shared value exactly as
/// the data carries it (a keyword, a person's name, a place, a
/// knowledge-map node label, or the story category).
class PrecedentMatchReason {
  final PrecedentMatchKind kind;
  final String label;

  const PrecedentMatchReason({required this.kind, required this.label});

  /// Link key used for set intersection ('kind|lowercased label').
  String get key => '${kind.name}|${label.trim().toLowerCase()}';
}

/// One piece of outcome evidence: a verbatim text from the archive
/// plus the story it came from, so the UI can cite it and the reader
/// can open it. [source] always resolves in the [LinkIndex] — an
/// evidence item is never built without its source story.
class PrecedentEvidence {
  final String text;
  final StoryRef source;

  const PrecedentEvidence({required this.text, required this.source});
}

/// One place named as affected, with the follow-up story that names it.
class PrecedentPlace {
  final String name;
  final StoryRef source;

  const PrecedentPlace({required this.name, required this.source});
}

/// What the archive actually says happened after one precedent.
///
/// Invariant (tested): [hasOutcome] is false exactly when there is
/// no intervening follow-up story — and then [whatHappened],
/// [figures], [places], [firstMentionDate], [lastMentionDate],
/// [spanDays] and [reversalEvidence] are all empty/null, and
/// [reversed] is null ("not stated"), never false-as-a-guess.
class PrecedentOutcome {
  /// Intervening follow-up stories, best match first (most shared
  /// connecting links, then newest). Empty when nothing followed.
  final List<StoryRef> followUps;

  /// Follow-up headlines + dated timeline-event titles (max 4).
  final List<PrecedentEvidence> whatHappened;

  /// Figure segments from the follow-ups' `figures` (max 3).
  final List<PrecedentEvidence> figures;

  /// Places named in the follow-ups' timelines (max 6).
  final List<PrecedentPlace> places;

  /// First mention of the event thread: the precedent's date.
  final String? firstMentionDate;

  /// Last mention: the latest follow-up's date.
  final String? lastMentionDate;

  /// Days from first to last mention. A span of *coverage*, not a
  /// claim about how long a policy lasted.
  final int? spanDays;

  /// True only when a follow-up states a reversal; null when no
  /// follow-up states anything about reversal ("not stated").
  final bool? reversed;

  /// The follow-up headline that states the reversal, or null.
  final PrecedentEvidence? reversalEvidence;

  const PrecedentOutcome({
    this.followUps = const [],
    this.whatHappened = const [],
    this.figures = const [],
    this.places = const [],
    this.firstMentionDate,
    this.lastMentionDate,
    this.spanDays,
    this.reversed,
    this.reversalEvidence,
  });

  /// True only when at least one intervening follow-up story exists.
  bool get hasOutcome => followUps.isNotEmpty;

  /// No follow-up at all: the honest empty outcome.
  static const empty = PrecedentOutcome();
}

/// One similar past event: the earlier story, why it matched, and
/// what the archive says happened after it.
class Precedent {
  final StoryRef ref;
  final List<PrecedentMatchReason> reasons;
  final PrecedentOutcome outcome;

  const Precedent({
    required this.ref,
    required this.reasons,
    required this.outcome,
  });

  /// True only when the archive has a follow-up for this precedent.
  bool get hasOutcome => outcome.hasOutcome;
}

/// The whole section for one story.
class PrecedentResult {
  final StoryRef current;
  final List<Precedent> precedents;

  /// Stories in the archive dated before the current edition.
  final int earlierStoryCount;

  /// All stories in the bundled archive.
  final int archiveStoryCount;

  /// Earliest / latest edition dates in the archive (or null when
  /// the archive is empty), so the section can say where it is thin.
  final String? archiveFirstDate;
  final String? archiveLastDate;

  const PrecedentResult({
    required this.current,
    required this.precedents,
    required this.earlierStoryCount,
    required this.archiveStoryCount,
    this.archiveFirstDate,
    this.archiveLastDate,
  });

  bool get hasPrecedents => precedents.isNotEmpty;
}

/// Archive-wide counts, for the report and the distribution test.
class PrecedentDistribution {
  final int storyCount;
  final int storiesWithPrecedent;
  final int storiesWithoutPrecedent;
  final int precedentCount;
  final int precedentsWithOutcome;
  final int precedentsNotYetKnown;

  const PrecedentDistribution({
    required this.storyCount,
    required this.storiesWithPrecedent,
    required this.storiesWithoutPrecedent,
    required this.precedentCount,
    required this.precedentsWithOutcome,
    required this.precedentsNotYetKnown,
  });
}

/// The matcher: a thin wrapper over one [LinkIndex], with a per-story
/// link cache so the distribution scan over the whole archive stays
/// cheap. One instance per lookup batch.
class _Matcher {
  final LinkIndex index;
  final List<Edition> editions;
  final Map<String, Set<String>> _linksByKey = {};
  final Map<String, List<PrecedentMatchReason>> _reasonsByKey = {};

  _Matcher({required this.index, required this.editions});

  String _key(StoryRef ref) => ref.key;

  /// The specific shared-link keys of a story, from the index only.
  /// Category is deliberately NOT a key: it is added as a supporting
  /// reason later, never as a match on its own.
  Set<String> _linksOf(StoryRef ref) {
    final cached = _linksByKey[_key(ref)];
    if (cached != null) return cached;
    final story = ref.story;
    final keys = <String>{};
    final reasons = <PrecedentMatchReason>[];

    void add(PrecedentMatchKind kind, String label, int indexCount) {
      if (indexCount > _maxLinkStories) return;
      final reason = PrecedentMatchReason(kind: kind, label: label);
      keys.add(reason.key);
      reasons.add(reason);
    }

    for (final raw in story.keywords) {
      final kw = raw.trim().toLowerCase();
      if (kw.length < 3 || _keywordStopwords.contains(kw)) continue;
      add(PrecedentMatchKind.keyword, raw.trim(),
          index.storiesForKeyword(kw).length);
    }
    final people = <String>{...LinkIndex.peopleOf(story)};
    for (final event in story.timeline) {
      people.addAll(event.people);
    }
    for (final person in people) {
      final name = person.trim();
      if (name.isEmpty) continue;
      add(PrecedentMatchKind.person, name,
          index.storiesForPerson(name).length);
    }
    final places = <String>{};
    for (final event in story.timeline) {
      places.addAll(event.places);
    }
    for (final place in places) {
      final name = place.trim();
      if (name.isEmpty) continue;
      if (_genericPlaces.contains(name.toLowerCase())) continue;
      add(PrecedentMatchKind.place, name,
          index.storiesForPlace(name).length);
    }
    final km = story.knowledgeMap;
    if (km != null) {
      final seenLabels = <String>{};
      for (final node in km.nodes) {
        // One label per node: the English label when present, else
        // the Bengali one. (LinkIndex.storiesForNode tries both
        // labels internally, so one call covers the node.)
        final label = (node.labelEn ?? node.labelBn).trim();
        if (label.isEmpty) continue;
        if (!seenLabels.add(label.toLowerCase())) continue;
        add(PrecedentMatchKind.node, label,
            index.storiesForNode(node).length);
      }
    }
    _linksByKey[_key(ref)] = keys;
    _reasonsByKey[_key(ref)] = reasons;
    return keys;
  }

  /// The match reasons of [candidate] against [current]: the shared
  /// specific links, plus the shared category as a supporting reason
  /// only when at least one specific link matched.
  List<PrecedentMatchReason> _reasonsFor(
      StoryRef current, StoryRef candidate) {
    final shared = _linksOf(current).intersection(_linksOf(candidate));
    if (shared.isEmpty) return const [];
    final byKey = {
      for (final r in _reasonsByKey[_key(candidate)] ?? const []) r.key: r,
    };
    final out = <PrecedentMatchReason>[
      for (final key in shared)
        if (byKey[key] != null) byKey[key]!,
    ];
    // Deterministic order: keywords first, then people, places,
    // nodes; alphabetical within a kind.
    const order = {
      PrecedentMatchKind.keyword: 0,
      PrecedentMatchKind.person: 1,
      PrecedentMatchKind.place: 2,
      PrecedentMatchKind.node: 3,
      PrecedentMatchKind.topic: 4,
    };
    out.sort((a, b) {
      final c = order[a.kind]!.compareTo(order[b.kind]!);
      if (c != 0) return c;
      return a.label.toLowerCase().compareTo(b.label.toLowerCase());
    });
    if (candidate.story.category.trim().isNotEmpty &&
        candidate.story.category.trim().toLowerCase() ==
            current.story.category.trim().toLowerCase()) {
      out.add(PrecedentMatchReason(
        kind: PrecedentMatchKind.topic,
        label: current.story.category.trim(),
      ));
    }
    return out;
  }

  /// Intervening follow-ups of [precedent] for [current]: stories
  /// dated strictly between them that share at least one of the
  /// links that connected the precedent to the current story.
  /// Best match first: most shared connecting links, then newest.
  List<StoryRef> _followUps(
      StoryRef current, StoryRef precedent, Set<String> connecting) {
    final scored = <({StoryRef ref, int shared})>[];
    for (final edition in editions) {
      if (edition.date.compareTo(precedent.edition.date) <= 0) continue;
      if (edition.date.compareTo(current.edition.date) >= 0) continue;
      for (final story in edition.stories) {
        final ref = StoryRef(edition: edition, story: story);
        final shared = _linksOf(ref).intersection(connecting).length;
        if (shared == 0) continue;
        scored.add((ref: ref, shared: shared));
      }
    }
    scored.sort((a, b) {
      final c = b.shared.compareTo(a.shared);
      if (c != 0) return c;
      return b.ref.edition.date.compareTo(a.ref.edition.date);
    });
    return [for (final s in scored) s.ref];
  }

  PrecedentOutcome _outcomeFor(
      StoryRef current, StoryRef precedent, Set<String> connecting) {
    final followUps = _followUps(current, precedent, connecting);
    if (followUps.isEmpty) return PrecedentOutcome.empty;
    final shown = followUps.take(kMaxFollowUpsShown).toList();

    final whatHappened = <PrecedentEvidence>[];
    final figures = <PrecedentEvidence>[];
    final places = <PrecedentPlace>[];
    final seenPlaces = <String>{};
    for (final ref in shown) {
      if (whatHappened.length < 4 && ref.story.headline.trim().isNotEmpty) {
        whatHappened.add(
            PrecedentEvidence(text: ref.story.headline, source: ref));
      }
      final figs = ref.story.figures;
      if (figs != null && figures.length < 3) {
        for (final segment in figs.split(';')) {
          if (figures.length >= 3) break;
          final text = segment.trim();
          if (!hasValue(text)) continue;
          if (figures.any((e) => e.text == text)) continue;
          figures.add(PrecedentEvidence(text: text, source: ref));
        }
      }
      for (final event in ref.story.timeline) {
        if (whatHappened.length < 4 &&
            event.date.compareTo(precedent.edition.date) > 0 &&
            event.date.compareTo(current.edition.date) <= 0) {
          final title = (event.titleEn ?? event.titleBn).trim();
          if (title.isNotEmpty &&
              !whatHappened.any((e) => e.text == title)) {
            whatHappened.add(PrecedentEvidence(text: title, source: ref));
          }
        }
        for (final place in event.places) {
          if (places.length >= 6) break;
          final name = place.trim();
          if (name.isEmpty) continue;
          if (_genericPlaces.contains(name.toLowerCase())) continue;
          if (!seenPlaces.add(name.toLowerCase())) continue;
          places.add(PrecedentPlace(name: name, source: ref));
        }
      }
    }

    // Duration: first mention (precedent) to last mention (latest
    // follow-up) — a span of coverage in our archive.
    final sortedByDate = [...followUps]
      ..sort((a, b) => a.edition.date.compareTo(b.edition.date));
    final firstDate = precedent.edition.date;
    final lastDate = sortedByDate.last.edition.date;
    final first = DateTime.tryParse(firstDate);
    final last = DateTime.tryParse(lastDate);
    final spanDays =
        first != null && last != null ? last.difference(first).inDays : null;

    // Reversal: only when a follow-up's own text says so. The
    // evidence quotes the SENTENCE that states it — never just the
    // follow-up's headline, which may not mention the reversal at
    // all. The reader judges from the quoted sentence whether it is
    // this decision that was reversed.
    PrecedentEvidence? reversal;
    for (final ref in followUps) {
      final candidates = <String>[
        ref.story.headline,
        ref.story.summary,
        ...ref.story.whatHappened,
      ];
      String? hit;
      outer:
      for (final text in candidates) {
        for (final sentence in text.split(RegExp(r'(?<=[.!?])\s+'))) {
          final lower = sentence.toLowerCase();
          if (_reversalPhrases.any(lower.contains)) {
            hit = sentence.trim();
            break outer;
          }
        }
      }
      if (hit != null) {
        reversal = PrecedentEvidence(text: hit, source: ref);
        break;
      }
    }

    return PrecedentOutcome(
      followUps: followUps,
      whatHappened: whatHappened,
      figures: figures,
      places: places,
      firstMentionDate: firstDate,
      lastMentionDate: lastDate,
      spanDays: spanDays,
      reversed: reversal != null ? true : null,
      reversalEvidence: reversal,
    );
  }

  PrecedentResult find(Edition edition, Story story,
      {int maxPrecedents = kMaxPrecedents}) {
    final current = StoryRef(edition: edition, story: story);
    final candidates = <({StoryRef ref, List<PrecedentMatchReason> reasons})>[];
    var earlierCount = 0;
    String? firstDate;
    String? lastDate;
    for (final ed in editions) {
      if (firstDate == null || ed.date.compareTo(firstDate) < 0) {
        firstDate = ed.date;
      }
      if (lastDate == null || ed.date.compareTo(lastDate) > 0) {
        lastDate = ed.date;
      }
      for (final s in ed.stories) {
        if (ed.date.compareTo(edition.date) >= 0) continue;
        earlierCount++;
        final ref = StoryRef(edition: ed, story: s);
        final reasons = _reasonsFor(current, ref);
        if (reasons.isEmpty) continue;
        candidates.add((ref: ref, reasons: reasons));
      }
    }
    candidates.sort((a, b) {
      final c = b.ref.edition.date.compareTo(a.ref.edition.date);
      if (c != 0) return c;
      return b.reasons.length.compareTo(a.reasons.length);
    });
    final precedents = <Precedent>[];
    for (final c in candidates.take(maxPrecedents)) {
      final connecting = {
        for (final r in c.reasons)
          if (r.kind != PrecedentMatchKind.topic) r.key,
      };
      precedents.add(Precedent(
        ref: c.ref,
        reasons: c.reasons,
        outcome: _outcomeFor(current, c.ref, connecting),
      ));
    }
    var archiveCount = 0;
    for (final ed in editions) {
      archiveCount += ed.stories.length;
    }
    return PrecedentResult(
      current: current,
      precedents: precedents,
      earlierStoryCount: earlierCount,
      archiveStoryCount: archiveCount,
      archiveFirstDate: firstDate,
      archiveLastDate: lastDate,
    );
  }
}

/// Finds similar past events for [story] in [edition], newest first.
///
/// Thin wrapper over [index]: see the file doc comment. Returns at
/// most [maxPrecedents] precedents; pass a larger value (e.g. 50) to
/// count the full precedent set for one story.
PrecedentResult findPrecedents({
  required LinkIndex index,
  required List<Edition> editions,
  required Edition edition,
  required Story story,
  int maxPrecedents = kMaxPrecedents,
}) {
  return _Matcher(index: index, editions: editions)
      .find(edition, story, maxPrecedents: maxPrecedents);
}

/// Archive-wide distribution: how many stories have at least one
/// precedent, and how many (top-5) precedents carry a real outcome
/// versus "not yet known". One shared matcher, so the link cache is
/// built once for the whole scan.
PrecedentDistribution precedentDistribution({
  required LinkIndex index,
  required List<Edition> editions,
}) {
  final matcher = _Matcher(index: index, editions: editions);
  var storyCount = 0;
  var withPrecedent = 0;
  var precedentCount = 0;
  var withOutcome = 0;
  for (final edition in editions) {
    for (final story in edition.stories) {
      storyCount++;
      final result = matcher.find(edition, story);
      if (result.hasPrecedents) {
        withPrecedent++;
      }
      precedentCount += result.precedents.length;
      withOutcome +=
          result.precedents.where((p) => p.hasOutcome).length;
    }
  }
  return PrecedentDistribution(
    storyCount: storyCount,
    storiesWithPrecedent: withPrecedent,
    storiesWithoutPrecedent: storyCount - withPrecedent,
    precedentCount: precedentCount,
    precedentsWithOutcome: withOutcome,
    precedentsNotYetKnown: precedentCount - withOutcome,
  );
}
