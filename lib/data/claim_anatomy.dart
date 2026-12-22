/// Claim Anatomy (Rudro, 2026-11-27).
///
/// The claim layer on top of Story DNA + the fact ledger + viewpoints.
/// Every story gets its claims listed; each claim answers seven
/// questions — what exactly, who, which document confirms it, what is
/// fact, what is interpretation, what is still unknown, which parts
/// are being disputed.
///
/// VERIFIED-ONLY RULES (the editorial heart of this feature):
/// * A claim comes ONLY from an existing story field: `key_facts`
///   (with its `original` wording where it exists), the learning
///   module's `verified_facts`, or — only when a story has neither —
///   sentences of `exam_facts`. Nothing is written by this file.
/// * A tag is earned, never guessed. Where the sources do not support
///   a tag, the field is null / empty and the UI says "not stated"
///   (or "no dispute recorded" for disputes). In particular:
///   - INTERPRETATION is set ONLY when the story itself marks the
///     material as analysis: category "Editorial & Opinion". The
///     interpretation is then the author's own proposition
///     (`one_liner`). A plain reported fact is NEVER tagged
///     interpretation.
///   - DISPUTED is set ONLY when the opinion data shows real
///     disagreement: `opinion_comparison.differs` is non-empty AND
///     there are viewpoints from at least two distinct publications.
///     Both sides carry their publication + stance + source link.
///     Viewpoints from a single publication do not count.
///   - UNKNOWN comes ONLY from the `unresolved` list handed in by
///     the coordinator (Story DNA's still-unresolved list). This file
///     never re-derives unresolved items itself, so one claim shows
///     one set of tags in both places. Where none is passed, the
///     field says "not stated".
///   - A claim with no document is labelled "no source in this
///     story" — never given a guessed source. A `verified_facts`
///     source that is only internal provenance ("সংবাদের সারাংশ…")
///     is not a document; the story's own sources are used instead.
/// * Disputes and unknowns are TOPIC-level: they describe the
///   story's topic, not one claim in isolation, so the same dispute /
///   unknown list is attached to every claim of that story.
///
/// SENTENCE MATCHING (part b, the honest version):
/// Tapping a sentence finds the claim(s) that sentence contains by a
/// deterministic rule only — no AI, no paid API. A sentence matches a
/// claim when ANY of these holds (see [matchClaimsForSentence]):
///   1. EXACT: the normalised claim text (or the claim's fact text)
///      appears inside the normalised sentence, or vice versa.
///   2. FIGURE + WORD: sentence and claim share at least one
///      figure/date token (a token containing a digit, Bengali digits
///      normalised to Latin, commas stripped, so "১২,৫০০" matches
///      "12,500" and "12500") AND at least one content word — or, in
///      a Bengali sentence against an English claim, at least two
///      shared figures (two distinctive figures are evidence even
///      when no word can match across languages). One bare figure
///      with no shared word is NOT a match.
///   3. WORD OVERLAP: at least 2 shared content words AND the shared
///      words cover at least 40% of the claim's content tokens.
/// Otherwise the sentence matches NO claim and the UI must say so
/// plainly ("no verified claim extracted from this sentence") instead
/// of inventing one. Full sentence-by-sentence decomposition of every
/// sentence is beyond this deterministic engine and is NOT faked.
///
/// This file is pure Dart (no widgets) so the rules are testable.
/// Widgets live in `lib/widgets/claim_anatomy_cards.dart`.
library;

import '../models.dart';
import 'reference_index.dart' as ref;

/// Where a claim came from — kept on the claim so any claim can be
/// traced back to the exact field that produced it.
enum ClaimSourceKind { keyFact, verifiedFact, examFact }

/// One confirming document: a name, and a link only when the data
/// actually carries one. A document without a URL is still a document
/// (e.g. a verified-fact source that names a paper and a date).
class ClaimDocument {
  final String name;
  final String? url;

  const ClaimDocument({required this.name, this.url});

  Map<String, dynamic> toJson() => {
        'name': name,
        if (url != null) 'url': url,
      };
}

/// One side of a dispute: a publication, what it argues, and the
/// source that carries it. A dispute always has exactly two sides.
class DisputeSide {
  final String publication;
  final String stance;
  final String? sourceName;
  final String? sourceUrl;

  const DisputeSide({
    required this.publication,
    required this.stance,
    this.sourceName,
    this.sourceUrl,
  });

  Map<String, dynamic> toJson() => {
        'publication': publication,
        'stance': stance,
        if (sourceName != null) 'source_name': sourceName,
        if (sourceUrl != null) 'source_url': sourceUrl,
      };
}

/// A recorded disagreement about the story's topic, with BOTH sides
/// and the points they differ on (from `opinion_comparison.differs`).
class ClaimDispute {
  final DisputeSide sideA;
  final DisputeSide sideB;

  /// The differing points, verbatim from the data (Bengali).
  final List<String> differs;

  const ClaimDispute({
    required this.sideA,
    required this.sideB,
    this.differs = const [],
  });

  Map<String, dynamic> toJson() => {
        'side_a': sideA.toJson(),
        'side_b': sideB.toJson(),
        'differs': differs,
      };
}

/// One claim of a story, answering the seven questions.
///
/// Nullable / empty fields mean "the sources do not support this":
/// * [interpretation] null → "not stated".
/// * [unknown] empty → "not stated".
/// * [dispute] null → "no dispute recorded".
/// * [documents] empty → "no source in this story".
class ClaimAnatomyClaim {
  /// Stable id: "<storyId>-C<n>" (1-based, in derivation order).
  final String id;
  final String storyId;

  /// What exactly: the claim itself, `original` wording where it
  /// exists (key_facts), else "label: value" / the fact sentence.
  final String text;

  /// The fact part: the verified, sourced wording of the claim.
  /// For key/verified facts this is the same wording as [text]
  /// (the fact IS the claim, with its document); it is kept as its
  /// own field so the card can show "what is fact" separately.
  final String factText;

  final ClaimSourceKind sourceKind;

  /// Exact provenance, e.g. "key_facts[0].original",
  /// "verified_facts[2]", "exam_facts[1]".
  final String sourceField;

  /// Who announced / said it, from `key_people` (split on ';').
  /// Empty when the story names nobody.
  final List<String> who;

  /// Confirming document(s). Empty means no source in this story.
  final List<ClaimDocument> documents;

  /// The fact's date when the data carries one (verified facts).
  final String? date;

  /// What is interpretation — ONLY where the story marks the
  /// material as analysis (see file header). Null = not stated.
  final String? interpretation;

  /// What is still unknown — from the coordinator-supplied
  /// `unresolved` list (Story DNA input). Empty = not stated.
  final List<String> unknown;

  /// Which parts are being disputed, with both sides. Null = no
  /// dispute recorded. Topic-level: shared by all claims of a story.
  final ClaimDispute? dispute;

  const ClaimAnatomyClaim({
    required this.id,
    required this.storyId,
    required this.text,
    required this.factText,
    required this.sourceKind,
    required this.sourceField,
    this.who = const [],
    this.documents = const [],
    this.date,
    this.interpretation,
    this.unknown = const [],
    this.dispute,
  });

  /// True when at least one confirming document is on record.
  /// Related reading is never a document supporting this claim.
  ref.RowData? get background => ref.ReferenceIndex([text]).matched.firstOrNull;

  bool get hasSource => documents.isNotEmpty;

  /// True only when the sources mark this claim as interpretation
  /// (never a plain fact relabelled).
  bool get hasInterpretation =>
      interpretation != null && interpretation!.trim().isNotEmpty;

  bool get hasUnknown => unknown.isNotEmpty;
  bool get hasDispute => dispute != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'story_id': storyId,
        'text': text,
        'fact': factText,
        'source_kind': sourceKind.name,
        'source_field': sourceField,
        'who': who,
        'documents': [for (final d in documents) d.toJson()],
        if (date != null) 'date': date,
        if (interpretation != null) 'interpretation': interpretation,
        'unknown': unknown,
        if (dispute != null) 'dispute': dispute!.toJson(),
      };
}

// ---------------------------------------------------------------------------
// Text normalisation / tokenisation (shared by derivation + matching)
// ---------------------------------------------------------------------------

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

/// Bengali digits → Latin, commas inside numbers stripped, lowercased.
String normalizeClaimText(String text) {
  final buf = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    buf.write(_bnDigits[c] ?? c);
  }
  return buf
      .toString()
      .toLowerCase()
      .replaceAll(',', '')
      .replaceAll('–', '-')
      .replaceAll('—', '-');
}

/// Words that carry no claim meaning, in both languages. Kept short
/// on purpose: dropping too much would hide real matches.
const Set<String> _stopwords = {
  'the', 'a', 'an', 'of', 'to', 'in', 'on', 'and', 'or', 'for', 'with',
  'is', 'was', 'are', 'were', 'be', 'been', 'by', 'at', 'as', 'from',
  'that', 'this', 'it', 'its', 'has', 'have', 'had', 'will', 'would',
  'said', 'says', 'per', 'cent',
  'এর', 'এই', 'যে', 'করে', 'করা', 'হয়', 'হয়েছে', 'থেকে', 'জন্য',
  'এবং', 'বা', 'কিন্তু', 'তিনি', 'তারা', 'তার', 'যা', 'যার',
};

/// Content tokens of [text]: normalised, then matched as whole
/// tokens — numbers keep their decimal point ("8.07" stays one
/// token, never "8" + "07"), Latin words and Bengali words are
/// matched separately. Stopwords dropped; Latin words must be at
/// least 3 chars, Bengali words at least 2.
Set<String> claimTokens(String text) {
  final norm = normalizeClaimText(text);
  final out = <String>{};
  final pattern = RegExp(r'[0-9]+(?:\.[0-9]+)?%?|[\u0980-\u09ff]+|[a-z]+');
  for (final m in pattern.allMatches(norm)) {
    final raw = m.group(0)!.replaceAll('%', '');
    if (raw.isEmpty || _stopwords.contains(raw)) continue;
    final isLatin = raw.codeUnitAt(0) < 0x80;
    final isNumber = raw.codeUnitAt(0) >= 0x30 && raw.codeUnitAt(0) <= 0x39;
    if (!isNumber && isLatin && raw.length < 3) continue;
    if (!isNumber && !isLatin && raw.length < 2) continue;
    out.add(raw);
  }
  return out;
}

/// Tokens that contain a digit — figures / dates / years. These are
/// the distinctive anchors of a claim ("8.07", "12500", "2026").
Set<String> figureTokens(String text) =>
    claimTokens(text).where((t) => t.contains(RegExp(r'[0-9]'))).toSet();

/// Splits article text into sentences on । . ! ? followed by space or
/// end of text. The terminator stays attached to its sentence.
List<String> splitArticleSentences(String text) {
  final out = <String>[];
  final buf = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    buf.write(c);
    if (c == '।' || c == '.' || c == '!' || c == '?') {
      final next = i + 1 < text.length ? text[i + 1] : '';
      if (next.isEmpty || next == ' ' || next == '\n') {
        final s = buf.toString().trim();
        if (s.isNotEmpty) out.add(s);
        buf.clear();
      }
    }
  }
  final tail = buf.toString().trim();
  if (tail.isNotEmpty) out.add(tail);
  return out;
}

// ---------------------------------------------------------------------------
// Derivation
// ---------------------------------------------------------------------------

/// Internal-provenance strings in `verified_facts.source` that name
/// no publication and no document — they say where the fact was
/// taken from inside the edition, not what confirms it.
bool _isInternalProvenance(String source) {
  final s = source.trim();
  if (s.isEmpty) return true;
  const markers = ['সংবাদের সারাংশ', 'সংবাদের পরিসংখ্যান', 'সংবাদের ', 'সারাংশ'];
  for (final m in markers) {
    if (s.startsWith(m)) return true;
  }
  return false;
}

/// Bengali publication names as they appear in `verified_facts`
/// sources, mapped to the English publication names the story
/// sources use — so a verified fact sourced to "দ্য ডেইলি স্টার"
/// resolves to the story's Daily Star link instead of a bare name.
/// Only these exact names are mapped; anything else stays a name
/// without a URL (never guessed).
const Map<String, String> _bnPublicationAliases = {
  'দ্য ডেইলি স্টার': 'The Daily Star',
  'প্রথম আলো': 'Prothom Alo',
  'দ্য বিজনেস স্ট্যান্ডার্ড': 'The Business Standard',
  'টিবিএস': 'The Business Standard',
  'বাংলাদেশ সংবাদ সংস্থা': 'Bangladesh Sangbad Sangstha',
  'রয়টার্স': 'Reuters',
};

/// Resolves the confirming document(s) for one verified fact:
/// the fact's own source when it names a story source publication
/// (then the story source's URL is the link), or a real publication
/// name on its own (no URL — never guessed); otherwise the story's
/// own sources. Empty when the story has no sources at all.
List<ClaimDocument> _documentsForVerifiedFact(Story story, String? source) {
  final src = (source ?? '').trim();
  if (src.isNotEmpty && !_isInternalProvenance(src)) {
    // A source like "দ্য ডেইলি স্টার, ১ নভেম্বর ২০২৬": the part
    // before the first comma is the publication name.
    final pubPart = src.split(',').first.trim();
    final englishPub = _bnPublicationAliases[pubPart] ?? pubPart;
    for (final s in story.sources) {
      if (s.publication.isNotEmpty &&
          (src.contains(s.publication) ||
              s.publication.contains(src) ||
              s.publication == englishPub ||
              englishPub.contains(s.publication))) {
        return [
          ClaimDocument(name: s.publication, url: s.url),
        ];
      }
    }
    return [ClaimDocument(name: src)];
  }
  return [for (final s in story.sources) ClaimDocument(name: s.publication, url: s.url)];
}

List<ClaimDocument> _storyDocuments(Story story) => [
      for (final s in story.sources)
        ClaimDocument(name: s.publication, url: s.url),
    ];

/// Builds the story-level dispute, or null when the opinion data
/// does not show real disagreement: needs `opinion_comparison.differs`
/// AND viewpoints from at least two distinct publications.
ClaimDispute? _disputeFor(Story story) {
  final differs = story.opinionComparison?.differs ?? const [];
  if (differs.isEmpty) return null;
  StoryViewpoint? first;
  StoryViewpoint? second;
  final seenPubs = <String>{};
  for (final v in story.viewpoints) {
    if (v.publication.trim().isEmpty) continue;
    if (seenPubs.add(v.publication)) {
      if (first == null) {
        first = v;
      } else {
        second = v;
        break;
      }
    }
  }
  if (first == null || second == null) return null;
  DisputeSide side(StoryViewpoint v) => DisputeSide(
        publication: v.publication,
        stance: v.stanceBn.isNotEmpty ? v.stanceBn : v.summaryBn,
        sourceName: v.sourceName ?? v.publication,
        sourceUrl: v.sourceUrl,
      );
  return ClaimDispute(sideA: side(first), sideB: side(second), differs: differs);
}

/// Derives the claim list for one story.
///
/// [unresolved] is the Story DNA still-unresolved list for this
/// story, supplied by the coordinator. It is attached verbatim to
/// every claim as "what is still unknown"; pass nothing and the
/// field says "not stated". This function never derives unknowns
/// itself.
List<ClaimAnatomyClaim> buildClaimAnatomy(
  Story story, {
  List<String> unresolved = const [],
}) {
  final unknown = [
    for (final u in unresolved)
      if (u.trim().isNotEmpty) u.trim(),
  ];
  final who = [
    for (final p in story.keyPeople?.split(';') ?? const <String>[])
      if (p.trim().isNotEmpty) p.trim(),
  ];
  final dispute = _disputeFor(story);
  // Interpretation is earned only by the story's own marking:
  // an Editorial & Opinion story is analysis, and its proposition
  // is the one-liner. Every other story: not stated.
  final String? interpretation =
      story.category.trim() == 'Editorial & Opinion' &&
              story.oneLiner != null &&
              story.oneLiner!.trim().isNotEmpty
          ? story.oneLiner!.trim()
          : null;

  final claims = <ClaimAnatomyClaim>[];
  var n = 0;
  String nextId() => '${story.id}-C${++n}';

  // 1. key_facts — `original` wording where it exists.
  final keyFacts = story.keyFacts;
  for (var i = 0; i < keyFacts.length; i++) {
    final kf = keyFacts[i];
    final original = (kf.original ?? '').trim();
    final text = original.isNotEmpty
        ? original
        : '${kf.label}: ${kf.value}'.trim().replaceAll(RegExp(r'^:\s*'), '');
    if (text.isEmpty || text == ':') continue;
    claims.add(ClaimAnatomyClaim(
      id: nextId(),
      storyId: story.id,
      text: text,
      factText: text,
      sourceKind: ClaimSourceKind.keyFact,
      sourceField: 'key_facts[$i]${original.isNotEmpty ? '.original' : ''}',
      who: who,
      documents: _storyDocuments(story),
      interpretation: interpretation,
      unknown: unknown,
      dispute: dispute,
    ));
  }

  // 2. verified_facts — dropped when they duplicate a key_fact
  // (their value's content tokens are already covered by an
  // existing claim's text). Both shapes are handled by LmFact:
  // {label, value} and {fact}.
  final verified = story.learningModule?.verifiedFacts ?? const [];
  for (var i = 0; i < verified.length; i++) {
    final vf = verified[i];
    final label = (vf.label ?? '').trim();
    final value = vf.value.trim();
    if (value.isEmpty) continue;
    final text = label.isNotEmpty ? '$label: $value' : value;
    final valueTokens = claimTokens(value);
    var duplicate = false;
    if (valueTokens.isNotEmpty) {
      for (final c in claims) {
        if (valueTokens.difference(claimTokens(c.text)).isEmpty) {
          duplicate = true;
          break;
        }
      }
    }
    if (duplicate) continue;
    claims.add(ClaimAnatomyClaim(
      id: nextId(),
      storyId: story.id,
      text: text,
      factText: text,
      sourceKind: ClaimSourceKind.verifiedFact,
      sourceField: 'verified_facts[$i]',
      who: who,
      documents: _documentsForVerifiedFact(story, vf.source),
      date: (vf.date ?? '').trim().isEmpty ? null : vf.date!.trim(),
      interpretation: interpretation,
      unknown: unknown,
      dispute: dispute,
    ));
  }

  // 3. exam_facts — ONLY as a fallback when a story has neither
  // key_facts nor verified_facts, so no story is left claim-less
  // while nothing is duplicated for stories that already have claims.
  if (claims.isEmpty) {
    final sentences = splitArticleSentences(story.examFacts ?? '');
    for (var i = 0; i < sentences.length; i++) {
      final s = sentences[i].trim();
      if (s.length < 12) continue;
      claims.add(ClaimAnatomyClaim(
        id: nextId(),
        storyId: story.id,
        text: s,
        factText: s,
        sourceKind: ClaimSourceKind.examFact,
        sourceField: 'exam_facts[$i]',
        who: who,
        documents: _storyDocuments(story),
        interpretation: interpretation,
        unknown: unknown,
        dispute: dispute,
      ));
    }
  }

  return claims;
}

/// Builds claim lists for a whole edition's stories. Stories with
/// no claim-bearing field at all get an empty list (never invented
/// claims); in the bundled data that is 0 stories.
Map<String, List<ClaimAnatomyClaim>> buildClaimAnatomyForStories(
  Iterable<Story> stories, {
  Map<String, List<String>> unresolvedByStoryId = const {},
}) => {
      for (final s in stories)
        s.id: buildClaimAnatomy(
          s,
          unresolved: unresolvedByStoryId[s.id] ?? const [],
        ),
    };

// ---------------------------------------------------------------------------
// Sentence → claim matching (deterministic; see file header)
// ---------------------------------------------------------------------------

/// One sentence→claim match, with the evidence for why it matched.
class SentenceClaimMatch {
  final ClaimAnatomyClaim claim;

  /// 100 = exact text containment; 50+ = figure + word;
  /// 30+ = word overlap (see [matchClaimsForSentence]).
  final int score;

  /// Figure/date tokens shared by sentence and claim.
  final List<String> sharedFigures;

  /// Content words shared by sentence and claim.
  final List<String> sharedWords;

  const SentenceClaimMatch({
    required this.claim,
    required this.score,
    this.sharedFigures = const [],
    this.sharedWords = const [],
  });
}

/// Matches [sentence] against [claims] by the documented rule.
/// Returns matches best-first, or an empty list when the sentence
/// contains no verified claim — the caller must then say so plainly,
/// never invent a claim for it.
List<SentenceClaimMatch> matchClaimsForSentence(
  String sentence,
  List<ClaimAnatomyClaim> claims,
) {
  final sentNorm = normalizeClaimText(sentence);
  final sentTokens = claimTokens(sentence);
  final sentFigures = figureTokens(sentence);
  final out = <SentenceClaimMatch>[];
  for (final claim in claims) {
    final claimNorm = normalizeClaimText(claim.text);
    final factNorm = normalizeClaimText(claim.factText);
    // Rule 1 — exact containment either way.
    if (claimNorm.isNotEmpty &&
        (sentNorm.contains(claimNorm) || claimNorm.contains(sentNorm))) {
      out.add(SentenceClaimMatch(
        claim: claim,
        score: 100,
        sharedFigures:
            sentFigures.intersection(figureTokens(claim.text)).toList(),
        sharedWords:
            sentTokens.intersection(claimTokens(claim.text)).toList(),
      ));
      continue;
    }
    if (factNorm.isNotEmpty &&
        factNorm != claimNorm &&
        (sentNorm.contains(factNorm) || factNorm.contains(sentNorm))) {
      out.add(SentenceClaimMatch(
        claim: claim,
        score: 100,
        sharedFigures:
            sentFigures.intersection(figureTokens(claim.text)).toList(),
        sharedWords:
            sentTokens.intersection(claimTokens(claim.text)).toList(),
      ));
      continue;
    }
    final claimTokensSet = claimTokens(claim.text);
    final sharedWords = sentTokens.intersection(claimTokensSet).toList();
    final sharedFigures =
        sentFigures.intersection(figureTokens(claim.text)).toList();
    final sharedNonFigureWords =
        sharedWords.where((w) => !sharedFigures.contains(w)).toList();
    // Rule 2 — a shared figure/date AND a shared content word, or
    // at least two shared figures (cross-language figure evidence).
    // One bare figure with no shared word is NOT a match.
    if (sharedFigures.isNotEmpty &&
        (sharedNonFigureWords.isNotEmpty || sharedFigures.length >= 2)) {
      out.add(SentenceClaimMatch(
        claim: claim,
        score: 50 +
            10 * sharedFigures.length +
            sharedNonFigureWords.length,
        sharedFigures: sharedFigures,
        sharedWords: sharedWords,
      ));
      continue;
    }
    // Rule 3 — word overlap: ≥2 shared words covering ≥40% of the
    // claim's content tokens.
    if (sharedWords.length >= 2 &&
        claimTokensSet.isNotEmpty &&
        sharedWords.length / claimTokensSet.length >= 0.4) {
      out.add(SentenceClaimMatch(
        claim: claim,
        score: 30 + sharedWords.length,
        sharedFigures: sharedFigures,
        sharedWords: sharedWords,
      ));
    }
  }
  out.sort((a, b) => b.score.compareTo(a.score));
  return out;
}

/// The claims a sentence contains, best match first. Empty means
/// "no verified claim extracted from this sentence".
List<ClaimAnatomyClaim> claimsForSentence(
  String sentence,
  List<ClaimAnatomyClaim> claims,
) => [
      for (final m in matchClaimsForSentence(sentence, claims)) m.claim,
    ];

/// Article text of a story for sentence tapping: summary + detail.
/// (`exam_facts` is claim source material, not article text, and is
/// deliberately not included here.)
String articleTextFor(Story story) {
  final parts = <String>[];
  if (story.summary.trim().isNotEmpty) parts.add(story.summary.trim());
  final detail = story.detail;
  if (detail != null && detail.trim().isNotEmpty) {
    parts.add(detail.trim());
  }
  return parts.join(' ');
}

// ---------------------------------------------------------------------------
// Coverage counting (for the coordinator's report / tests)
// ---------------------------------------------------------------------------

/// Tag counts over a claim list: how many claims carry each tag.
/// "not_stated" counts claims with no interpretation AND no unknown
/// AND no dispute (the honest default for an ordinary reported fact).
Map<String, int> countClaimTags(List<ClaimAnatomyClaim> claims) {
  var fact = 0;
  var interpretation = 0;
  var unknown = 0;
  var disputed = 0;
  var notStated = 0;
  var noSource = 0;
  for (final c in claims) {
    if (c.hasSource) {
      fact++;
    } else {
      noSource++;
    }
    if (c.hasInterpretation) interpretation++;
    if (c.hasUnknown) unknown++;
    if (c.hasDispute) disputed++;
    if (!c.hasInterpretation && !c.hasUnknown && !c.hasDispute) {
      notStated++;
    }
  }
  return {
    'claims': claims.length,
    'fact': fact,
    'interpretation': interpretation,
    'unknown': unknown,
    'disputed': disputed,
    'not_stated': notStated,
    'no_source': noSource,
  };
}
