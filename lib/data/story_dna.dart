/// STORY DNA (Rudro, 2026-11-27 01:22) — the story page's new
/// structure, as a pure model + derivation. No widgets here.
///
/// Every section traces to an existing [Story] field or to a
/// verified new field. Nothing is invented:
///
/// * §1 one sentence — [Story.oneLiner] (complete gist sentence).
/// * §2 involved — [Story.keyPeople] names + [LearningModule]
///   institutions + timeline `people` / `places` + knowledge-map
///   nodes (institution / concept / vocabulary kinds) + [Story]
///   `figures` split on ';'. There is NO structured countries /
///   locations / documents list in the data, so none is shown:
///   a country, location or document appears ONLY when it is
///   already present in one of those fields (a timeline place, a
///   knowledge-map node). The source documents themselves are §5.
/// * §3 sequence — [Story.whatHappened] bullets in order (first
///   bullet = what happened first) + [Story.timeline] events in
///   date order. "Still unresolved" is NEW and derived ONLY from
///   sentences in the story's own verified text that state
///   something open ([deriveUnresolved]); the sentence is quoted
///   verbatim with the story's source publications. No marker
///   sentence means the section says so plainly — never an
///   invented open question.
/// * §4 related previous stories — [LinkIndex] (same category /
///   keyword / person / knowledge-map node), most recent first,
///   excluding this story. No index means an empty list, never a
///   guessed relation.
/// * §5 evidence — [Story.sources] (publication + headline + date
///   + URL; a source without a URL is shown without a link) plus
///   the learning module's verified facts as the evidence
///   passages, each with its own source when the fact carries one.
/// * §6 likely consequences — NEW, derived ONLY from sentences in
///   the story's own verified text that state a future effect
///   ([deriveConsequences]); each is quoted verbatim and labelled
///   as the story's sources' expectation, never the app's own
///   prediction. No such sentence means the section says so
///   plainly.
/// * §7 last updated — NEW field: the edition date by default;
///   it changes ONLY when a Living Facts update genuinely touches
///   the story (a superseded ledger entry whose old value appears
///   in the story text AND whose replacement exists in the same
///   ledger — the same rule as [LivingFactsBadge]). Then the date
///   is the replacement entry's `as_of` and the old/new entries
///   are carried so the UI can show what changed.
///
/// Slot entry points for the coordinator (the DNA page keeps the
/// layered reading, the Exam Capsule, the Concept Chain and the
/// fact tiles inside it — this model does NOT build them):
/// * [chainAvailable] — the story has topic-GK material a Concept
///   Chain can be built from ([ConceptChainSection] slots here).
/// * [capsuleAvailable] — the story carries Exam Capsule fields
///   (syllabus topic / marks bucket / memory hook / last verified).
/// The widget file (`story_dna_sections.dart`) takes optional
/// `chainSlot` / `capsuleSlot` widgets; the coordinator passes the
/// real sections in.
///
/// Sentence attribution honesty: the derived quotes come from the
/// story's verified text, which was synthesised from the story's
/// sources — but individual sentences are NOT tagged to one
/// publication in the data. So a quote is attributed to the
/// story's sources collectively (their publication names), never
/// to a single named paper unless the sentence itself names it.
library;

import '../models.dart';
import '../widgets/living_facts_badge.dart';
import 'link_index.dart';
import 'story_dedupe.dart';

/// What kind of thing an involved item is.
enum DnaInvolvedKind { person, institution, place, concept, figure }

/// One "who / what is involved" entry. [detail] is the role (for a
/// person or institution) exactly as the data states it, or null.
/// [target] is the most recent OTHER story the [LinkIndex] resolves
/// this item to, or null — a null target renders as plain text,
/// never a dead link. Figures never have a target.
class DnaInvolvedItem {
  final DnaInvolvedKind kind;
  final String label;
  final String? detail;
  final StoryRef? target;

  const DnaInvolvedItem({
    required this.kind,
    required this.label,
    this.detail,
    this.target,
  });
}

/// A sentence quoted verbatim from the story's own verified text,
/// with the publications of the story's sources (the collective
/// attribution — see the file doc comment).
class DnaQuote {
  final String sentence;
  final List<String> sourcePublications;

  const DnaQuote({required this.sentence, required this.sourcePublications});
}

/// One source with its link, for §5.
class DnaEvidenceItem {
  final String publication;
  final String headline;
  final String? date;
  final String? url;

  const DnaEvidenceItem({
    required this.publication,
    required this.headline,
    this.date,
    this.url,
  });

  bool get hasUrl => url != null && url!.trim().isNotEmpty;
}

/// One verified-fact passage shown as direct evidence, with the
/// source the fact itself names (null when the fact names none).
class DnaEvidencePassage {
  final String value;
  final String? label;
  final String? source;

  const DnaEvidencePassage({required this.value, this.label, this.source});
}

/// §7: the story's last-updated state. [date] is the edition date
/// by default. [isLivingFactsUpdate] is true ONLY when a real
/// Living Facts replacement touches this story; then [oldEntry] /
/// [newEntry] are the superseded / replacing ledger entries and
/// [date] is the replacement's `as_of`.
class DnaLastUpdated {
  final String date;
  final bool isLivingFactsUpdate;
  final FactLedgerEntry? oldEntry;
  final FactLedgerEntry? newEntry;

  const DnaLastUpdated({
    required this.date,
    this.isLivingFactsUpdate = false,
    this.oldEntry,
    this.newEntry,
  });
}

/// The whole DNA of one story, derived from the story + its
/// edition (+ the link index and fact ledger when available).
class StoryDna {
  final String storyId;
  final String editionDate;

  /// §1 — the event in one sentence, or null when the story has
  /// no one-liner (the UI then says so plainly).
  final String? oneLiner;

  /// §2 — involved items, in kind order (people, institutions,
  /// places, topics, figures), deduped by kind + label.
  final List<DnaInvolvedItem> involved;

  /// §3 — what happened first: the first `what_happened` bullet,
  /// or the earliest timeline event when there are no bullets.
  final List<String> firstSteps;

  /// §3 — what happened next: the remaining `what_happened`
  /// bullets in order, then timeline events in date order.
  final List<String> nextSteps;

  /// §3 — open questions stated in the story's own verified text.
  /// Empty means "the sources state nothing unresolved".
  final List<DnaQuote> unresolved;

  /// §4 — related previous stories, most recent first, never
  /// including this story. Empty without a [LinkIndex].
  final List<StoryRef> related;

  /// §5 — direct evidence: sources with links.
  final List<DnaEvidenceItem> evidence;

  /// §5 — the verified-fact passages behind the story.
  final List<DnaEvidencePassage> evidencePassages;

  /// §6 — consequences the sources themselves state. Empty
  /// means "no source states a consequence".
  final List<DnaQuote> consequences;

  /// §7 — last-updated state (edition date by default).
  final DnaLastUpdated lastUpdated;

  /// Slot entry points (see the file doc comment).
  final bool chainAvailable;
  final bool capsuleAvailable;

  const StoryDna({
    required this.storyId,
    required this.editionDate,
    required this.oneLiner,
    required this.involved,
    required this.firstSteps,
    required this.nextSteps,
    required this.unresolved,
    required this.related,
    required this.evidence,
    required this.evidencePassages,
    required this.consequences,
    required this.lastUpdated,
    required this.chainAvailable,
    required this.capsuleAvailable,
  });

  /// True only when every DNA section has content. "Complete"
  /// is strict on purpose: §3-unresolved and §6-consequences are
  /// rare in the data (5 and 22 of 367 stories), so most stories
  /// are honestly "thin" rather than padded.
  bool get isComplete =>
      oneLiner != null &&
      involved.isNotEmpty &&
      (firstSteps.isNotEmpty || nextSteps.isNotEmpty) &&
      related.isNotEmpty &&
      evidence.isNotEmpty &&
      consequences.isNotEmpty &&
      unresolved.isNotEmpty;

  /// §1–§7 coverage flags, for the coordinator / tests.
  bool get hasOneLiner => oneLiner != null;
  bool get hasInvolved => involved.isNotEmpty;
  bool get hasSequence => firstSteps.isNotEmpty || nextSteps.isNotEmpty;
  bool get hasRelated => related.isNotEmpty;
  bool get hasEvidence => evidence.isNotEmpty;
  bool get hasConsequences => consequences.isNotEmpty;
  bool get hasUnresolved => unresolved.isNotEmpty;

  // -----------------------------------------------------------------
  // Sentence derivation (pure, testable).
  // -----------------------------------------------------------------

  /// Splits [text] into sentences (on `.` / `!` / `?` followed by
  /// whitespace), dropping fragments shorter than 25 characters
  /// (headlines / labels are not quotable statements).
  static List<String> splitSentences(String text) {
    final out = <String>[];
    for (final part in text.split(RegExp(r'(?<=[.!?।])\s+'))) {
      final s = part.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (s.length >= 25) out.add(s);
    }
    return out;
  }

  /// The story's verified text, as deduped sentences in field
  /// order: summary, detail, why-it-matters, `what_happened`
  /// bullets, verified-fact values, timeline why/title. A
  /// sentence repeated across fields (the data repeats itself)
  /// is quoted once.
  static List<String> collectSentences(Story story) {
    final parts = <String>[];
    for (final t in [
      story.summary,
      story.detail,
      // Template why restates a Remember card, not verified text
      // for consequences/unresolved derivation (2026-12-23).
      if (!isTemplateWhy(story.whyItMatters ?? '')) story.whyItMatters,
    ]) {
      if (t != null && t.trim().isNotEmpty) parts.add(t);
    }
    parts.addAll(story.whatHappened);
    final lm = story.learningModule;
    if (lm != null) {
      for (final f in lm.verifiedFacts) {
        if (f.value.trim().isNotEmpty) parts.add(f.value);
      }
    }
    for (final event in story.reportedTimeline) {
      if (event.whyBn != null && event.whyBn!.trim().isNotEmpty) {
        parts.add(event.whyBn!);
      }
      final title = event.titleEn ?? event.titleBn;
      if (title.trim().isNotEmpty) parts.add(title);
    }
    final seen = <String>{};
    final out = <String>[];
    for (final part in parts) {
      for (final s in splitSentences(part)) {
        if (seen.add(s.toLowerCase())) out.add(s);
      }
    }
    return out;
  }

  /// Markers of an open / unresolved state. Tight on purpose:
  /// only phrasings that state something is still open — a
  /// sentence must contain one of these to count.
  static final List<RegExp> unresolvedMarkers = [
    RegExp(r'\bremains (?:pending|unresolved|unclear|unknown)\b',
        caseSensitive: false),
    RegExp(r'\bstill (?:unclear|unknown|unresolved|pending)\b',
        caseSensitive: false),
    RegExp(r'\b(?:has|have) not yet\b', caseSensitive: false),
    RegExp(r'\byet to\b', caseSensitive: false),
    RegExp(r'\bnot yet (?:decided|announced|clear|known)\b',
        caseSensitive: false),
    RegExp(r'\bunclear whether\b', caseSensitive: false),
    RegExp(r'\bnot clear whether\b', caseSensitive: false),
    RegExp(r'\bremains to be seen\b', caseSensitive: false),
    RegExp(r'\bno decision (?:yet|has been)\b', caseSensitive: false),
    RegExp(r'\bawaiting (?:a )?decision\b', caseSensitive: false),
    RegExp(r'\bunder (?:review|consideration)\b', caseSensitive: false),
    RegExp(r'\bwithout saying when\b', caseSensitive: false),
    RegExp(r'\bno timeline\b', caseSensitive: false),
  ];

  /// Markers of a source-stated future effect. A bare modal
  /// ("would", "could") is NOT enough — it must pair with an
  /// effect verb, or be an explicit expectation phrase
  /// ("expected to", "likely to", "set to"). This keeps warnings
  /// about the past ("would not be repeated") and calls to action
  /// ("called for") out.
  static const _effectVerbs =
      r'(?:undermine|boost|raise|cut|increase|decrease|reduce|affect|hit|hurt|help|lead to|mean|trigger|cause|push|drive|slow|weaken|strengthen|threaten|benefit|harm|disrupt|delay|accelerate)';
  static final List<RegExp> consequenceMarkers = [
    RegExp(
        '\\b(?:could|would|may|might)\\s+(?:also\\s+)?(?:not\\s+)?$_effectVerbs\\b',
        caseSensitive: false),
    RegExp(r'\b(?:is|are|was|were) expected to\b', caseSensitive: false),
    RegExp(r'\blikely to\b', caseSensitive: false),
    RegExp(r'\bset to\b', caseSensitive: false),
    RegExp(r'\bpave the way for\b', caseSensitive: false),
    RegExp(
        r'\bwill (?:help|boost|raise|cut|increase|decrease|affect|mean|lead to)\b',
        caseSensitive: false),
  ];

  /// Sentences in [sentences] that state something unresolved.
  static List<String> deriveUnresolved(List<String> sentences) => [
        for (final s in sentences)
          if (unresolvedMarkers.any((m) => m.hasMatch(s))) s,
      ];

  /// Sentences in [sentences] that state a future consequence.
  static List<String> deriveConsequences(List<String> sentences) => [
        for (final s in sentences)
          if (consequenceMarkers.any((m) => m.hasMatch(s))) s,
      ];

  // -----------------------------------------------------------------
  // Full derivation.
  // -----------------------------------------------------------------

  factory StoryDna.fromStory({
    required Story story,
    required Edition edition,
    LinkIndex? linkIndex,
    List<FactLedgerEntry> ledgerEntries = const [],
  }) {
    final selfKey = '${edition.date}:${story.id}';
    final publications = story.sourcePublications;

    // §1 — one sentence.
    final oneLiner = story.oneLinerIn('en');

    // §2 — involved, from the existing fields only.
    final involved = _deriveInvolved(story, edition, linkIndex, selfKey);

    // §3 — sequence.
    final firstSteps = <String>[];
    final nextSteps = <String>[];
    if (story.whatHappened.isNotEmpty) {
      firstSteps.add(story.whatHappened.first);
      nextSteps.addAll(story.whatHappened.skip(1));
    }
    final timelineSorted = [...story.reportedTimeline]
      ..sort((a, b) => a.date.compareTo(b.date));
    for (final event in timelineSorted) {
      final title = (event.titleEn ?? event.titleBn).trim();
      if (title.isEmpty) continue;
      final line = event.date.trim().isEmpty
          ? title
          : '${event.date.trim()}: $title';
      if (firstSteps.isEmpty && nextSteps.isEmpty) {
        firstSteps.add(line);
      } else {
        nextSteps.add(line);
      }
    }

    // §3-unresolved + §6-consequences, quoted from the story's
    // own verified text, attributed to its sources collectively.
    final sentences = collectSentences(story);
    final unresolved = [
      for (final s in deriveUnresolved(sentences))
        DnaQuote(sentence: s, sourcePublications: publications),
    ];
    final consequences = [
      for (final s in deriveConsequences(sentences))
        DnaQuote(sentence: s, sourcePublications: publications),
    ];

    // §4 — related previous stories via the link index.
    final related = _deriveRelated(story, edition, linkIndex, selfKey);

    // §5 — evidence: sources + verified-fact passages.
    final evidence = [
      for (final s in story.sources)
        DnaEvidenceItem(
          publication: s.publication,
          headline: s.headline,
          date: s.date,
          url: s.url,
        ),
    ];
    final evidencePassages = [
      for (final f in story.learningModule?.verifiedFacts ?? const <LmFact>[])
        if (f.value.trim().isNotEmpty)
          DnaEvidencePassage(
            value: f.value,
            label: f.label,
            source: f.source,
          ),
    ];

    // §7 — last updated: edition date, unless a Living Facts
    // replacement genuinely touches this story.
    var lastUpdated = DnaLastUpdated(date: edition.date);
    if (ledgerEntries.isNotEmpty) {
      final blob = [
        story.summary,
        story.detail,
        story.figures,
        story.examFacts,
      ].whereType<String>().join(' ');
      final touched = supersededEntriesForFact(blob, ledgerEntries);
      if (touched.isNotEmpty) {
        final oldEntry = touched.first;
        final newEntry =
            findLivingFactsReplacement(ledgerEntries, oldEntry);
        if (newEntry != null) {
          lastUpdated = DnaLastUpdated(
            date: newEntry.asOf,
            isLivingFactsUpdate: true,
            oldEntry: oldEntry,
            newEntry: newEntry,
          );
        }
      }
    }

    // Slot entry points.
    final lm = story.learningModule;
    final gk = lm?.topicGk;
    final chainAvailable = gk != null &&
        ((gk.intro ?? '').trim().isNotEmpty || gk.facts.isNotEmpty);
    // Capsule content only: syllabus topic / marks bucket / memory
    // hook. `lastVerified` is NOT counted — Story.fromJson falls
    // it back to the article date, so it is present on every story
    // and says nothing about capsule content. (Verified 2026-11-27:
    // no bundled story carries any of the three capsule fields yet,
    // so capsuleAvailable is currently false across the bundle —
    // the capsule is a slot, not a claim.)
    final capsuleAvailable = story.syllabusTopic != null ||
        story.marksBucket != null ||
        story.memoryHook != null;

    return StoryDna(
      storyId: story.id,
      editionDate: edition.date,
      oneLiner: oneLiner,
      involved: involved,
      firstSteps: firstSteps,
      nextSteps: nextSteps,
      unresolved: unresolved,
      related: related,
      evidence: evidence,
      evidencePassages: evidencePassages,
      consequences: consequences,
      lastUpdated: lastUpdated,
      chainAvailable: chainAvailable,
      capsuleAvailable: capsuleAvailable,
    );
  }

  static List<DnaInvolvedItem> _deriveInvolved(
    Story story,
    Edition edition,
    LinkIndex? linkIndex,
    String selfKey,
  ) {
    final seen = <String>{};
    final out = <DnaInvolvedItem>[];

    void add(
      DnaInvolvedKind kind,
      String label,
      String? detail,
      StoryRef? target,
    ) {
      final clean = label.trim();
      if (clean.isEmpty) return;
      if (!seen.add('${kind.name}:${clean.toLowerCase()}')) return;
      out.add(DnaInvolvedItem(
        kind: kind,
        label: clean,
        detail: detail?.trim().isEmpty == true ? null : detail?.trim(),
        target: target,
      ));
    }

    StoryRef? firstOther(List<StoryRef> refs) {
      for (final r in refs) {
        if (r.key != selfKey) return r;
      }
      return null;
    }

    // People — key_people names (+ role after the comma) and
    // timeline people.
    final roles = <String, String>{};
    final rawPeople = story.keyPeople;
    if (rawPeople != null) {
      for (final segment in rawPeople.split(';')) {
        final parts = segment.split(',');
        final name = parts.first.trim();
        if (name.isEmpty) continue;
        if (parts.length > 1) {
          roles[name.toLowerCase()] = parts.skip(1).join(',').trim();
        }
      }
    }
    final people = <String>{
      ...LinkIndex.peopleOf(story),
      for (final e in story.reportedTimeline) ...e.people,
    };
    for (final name in people) {
      add(
        DnaInvolvedKind.person,
        name,
        roles[name.toLowerCase()],
        linkIndex == null
            ? null
            : firstOther(linkIndex.storiesForPerson(name)),
      );
    }

    // Institutions — learning-module institutions (+ role) and
    // knowledge-map nodes of kind 'institution'.
    final lm = story.learningModule;
    if (lm != null) {
      for (final inst in lm.institutions) {
        add(
          DnaInvolvedKind.institution,
          inst.name,
          inst.role,
          linkIndex == null
              ? null
              : firstOther(linkIndex.storiesForNode(
                  KnowledgeMapNode(
                    id: '',
                    labelBn: inst.name,
                    kind: 'institution',
                  ),
                  exclude: StoryRef(edition: edition, story: story),
                )),
        );
      }
    }
    final km = story.knowledgeMap;
    if (km != null) {
      for (final node in km.nodes) {
        final label = (node.labelEn ?? node.labelBn).trim();
        if (node.kind == 'institution') {
          add(
            DnaInvolvedKind.institution,
            label,
            null,
            linkIndex == null
                ? null
                : firstOther(linkIndex.storiesForNode(
                    node,
                    exclude: StoryRef(edition: edition, story: story),
                  )),
          );
        } else if (node.kind == 'concept' || node.kind == 'vocabulary') {
          // Concept / vocabulary nodes are topics the story turns
          // on. Cause / effect / relation nodes are map edges, not
          // entities involved, so they are not listed.
          add(
            DnaInvolvedKind.concept,
            label,
            null,
            linkIndex == null
                ? null
                : firstOther(linkIndex.storiesForNode(
                    node,
                    exclude: StoryRef(edition: edition, story: story),
                  )),
          );
        }
      }
    }

    // Places — timeline places only (no structured
    // countries/locations list exists in the data).
    final places = <String>{
      for (final e in story.reportedTimeline) ...e.places,
    };
    for (final place in places) {
      add(
        DnaInvolvedKind.place,
        place,
        null,
        linkIndex == null
            ? null
            : firstOther(linkIndex.storiesForPlace(place)),
      );
    }

    // Figures — the `figures` field split on ';'. Plain text
    // only: a number never links anywhere.
    for (final segment in splitList(story.figures)) {
      add(DnaInvolvedKind.figure, segment, null, null);
    }

    // Documents: no structured documents list exists in the data,
    // so no document item is invented here. The source documents
    // themselves are §5 (evidence).
    return out;
  }

  static List<StoryRef> _deriveRelated(
    Story story,
    Edition edition,
    LinkIndex? linkIndex,
    String selfKey,
  ) {
    if (linkIndex == null) return const [];
    final byKey = <String, StoryRef>{};
    void absorb(List<StoryRef> refs) {
      for (final r in refs) {
        if (r.key != selfKey) byKey.putIfAbsent(r.key, () => r);
      }
    }

    absorb(linkIndex.storiesForCategory(story.category));
    for (final keyword in story.keywords) {
      absorb(linkIndex.storiesForKeyword(keyword));
    }
    for (final person in LinkIndex.peopleOf(story)) {
      absorb(linkIndex.storiesForPerson(person));
    }
    final km = story.knowledgeMap;
    if (km != null) {
      for (final node in km.nodes) {
        absorb(linkIndex.storiesForNode(
          node,
          exclude: StoryRef(edition: edition, story: story),
        ));
      }
    }
    final out = byKey.values.toList()
      ..sort((a, b) => b.edition.date.compareTo(a.edition.date));
    return out.take(5).toList();
  }
}
