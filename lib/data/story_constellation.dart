/// Story Constellation (Rudro, 2026-11-27 01:27) — ONE shared graph
/// with three views.
///
/// The graph layer is shared; the three features are presentations
/// of the SAME graph, never three separate graphs:
///
/// * **Concept Chain** = the PATH through the graph: the chain nodes
///   ([StoryConstellation.chainPath]) in order, foundational first,
///   most specific last. The chain itself is built by the Chain
///   builder (`lib/data/concept_chains.dart`); this file only takes
///   its node NAMES as input ([buildConstellation] `chainNodeNames`)
///   and never re-derives a chain.
/// * **Story Constellation** = the MAP around one story: the story
///   at the centre, its concepts and events around it, with a typed
///   connection ([GraphEdge]) from the centre to each node.
/// * **Knowledge Map** = the TOPIC CLUSTERS: the same nodes grouped
///   by kind ([StoryConstellation.clusters]) — concept, institution,
///   event, vocabulary — across one story here, and across stories
///   when the coordinator groups many constellations together.
///
/// Sources, in order: the story's `knowledge_map` nodes + edges,
/// the optional Concept Chain node names, and the story's
/// `learning_module.topic_gk` (intro / facts / distinctions /
/// sources) plus its `extra_knowledge` terms. Nothing is invented.
///
/// HONEST RULE (non-negotiable): a connection type is assigned ONLY
/// when the data supports it (see [graphLinkTypeForEdgeKind]).
/// Where the type is not known from the data the edge is a plain
/// link ([GraphLinkType.related]), never a guessed causal claim.
/// A node with no explanation in the data gets its label + source
/// only — [GraphEdge.explanation] is null and the UI says so by
/// showing the source line instead of a made-up reason.
///
/// Node targets (no dead nodes): a node is tappable only when it
/// has an openable target — a concept node that is in the supplied
/// chain ([GraphNodeTarget.concept]), an event node named in
/// `eventNodeNames` ([GraphNodeTarget.story]), or an institution
/// node with an Entity Passport ([GraphNodeTarget.passport],
/// matched by exact label via [findPassport] or by node id equal
/// to a passport id). Every other node (vocabulary nodes, concepts
/// outside the chain, institutions with no passport) has
/// [GraphNodeTarget.none] and is shown, never tappable.
library;

import 'entity_passports.dart';
import '../models.dart';

/// The type of one connection in the shared graph.
///
/// Only [related] is the fallback: it means "linked in the data,
/// type not known" — it is never a guessed claim. The other five
/// are assigned only from a supporting edge kind (see
/// [graphLinkTypeForEdgeKind]); `historical` and `economic` have
/// NO supporting edge kind in the bundled editions, so this
/// derivation never assigns them today — they exist in the enum so
/// a future engine edge kind can map onto them without a new type.
enum GraphLinkType {
  direct,
  historical,
  geographic,
  economic,
  causal,
  related;

  /// True for every type except the plain-link fallback.
  bool get isTyped => this != related;
}

/// Maps a knowledge-map edge `kind` to a [GraphLinkType].
///
/// Data-supported only:
/// * `causes` → [GraphLinkType.causal] — the edge states a cause.
/// * `influences` → [GraphLinkType.direct] — a stated influence is
///   a direct link, NOT a causal claim (influence is weaker).
/// * `happened_in` → [GraphLinkType.geographic] — the edge places
///   the node somewhere.
/// * anything else (`related_term`, unknown, empty) →
///   [GraphLinkType.related] — a plain link, never a guess.
/// In the bundled editions the edge kinds are `related_term` (833),
/// `influences` (83), `causes` (13) and `happened_in` (2).
GraphLinkType graphLinkTypeForEdgeKind(String? kind) {
  switch (kind) {
    case 'causes':
      return GraphLinkType.causal;
    case 'influences':
      return GraphLinkType.direct;
    case 'happened_in':
      return GraphLinkType.geographic;
    default:
      return GraphLinkType.related;
  }
}

/// Where a [GraphEdge.explanation] came from. Every explanation
/// traces to one of these; [none] means the edge has no
/// explanation and the UI shows label + source only.
enum GraphExplanationSource {
  /// The knowledge-map edge's own label (`label_bn`).
  edgeLabel,

  /// The knowledge-map node's own detail (`detail_bn` / `detail`).
  nodeDetail,

  /// A `topic_gk` fact (or intro) that mentions the node.
  topicGkFact,

  /// An `extra_knowledge` term meaning for a chain node.
  chainTerm,

  /// No explanation in the data.
  none,
}

/// What tapping a graph node opens. [none] means the node is
/// shown but NOT tappable — it has no openable target.
enum GraphNodeTarget {
  /// Opens the concept card + quiz (the Concept Chain).
  concept,

  /// Opens another story (an event node).
  story,

  /// Opens the Entity Passport for this institution.
  passport,

  /// No openable target: shown, never tappable.
  none,
}

/// The kind of a graph node. `cause` / `effect` knowledge-map
/// kinds are concepts in the graph; their original kind is kept
/// in [GraphNode.sourceKind].
enum GraphNodeKind { centre, concept, institution, event, vocabulary }

/// One node in the shared graph.
class GraphNode {
  /// Knowledge-map node id, or `chain:<name>` for a chain-only
  /// node, or `centre:<storyId>` for the centre.
  final String id;

  /// English label (falls back to the Bengali label when absent).
  final String labelEn;

  /// Bengali label (may be empty when the data has none).
  final String labelBn;

  final GraphNodeKind kind;

  /// Original knowledge-map `kind` (`concept`, `institution`,
  /// `cause`, `effect`, `vocabulary`); null for centre / chain-only.
  final String? sourceKind;

  /// What tapping this node opens; [GraphNodeTarget.none] means
  /// shown but not tappable.
  final GraphNodeTarget target;

  /// Target payload for the coordinator callback: chain node name
  /// for [GraphNodeTarget.concept], node id for
  /// [GraphNodeTarget.story], passport id for
  /// [GraphNodeTarget.passport]; null when [target] is none.
  final String? targetId;

  /// Named source of this node, when the data carries one.
  final String? sourceName;

  /// URL of the source, when the data carries one.
  final String? sourceUrl;

  /// The node's own one-line detail, when the data carries one.
  final String? detail;

  /// True when this node came from (or is named in) the supplied
  /// Concept Chain node names.
  final bool fromChain;

  /// Position in the supplied chain (0 = foundational), or null
  /// when this node is not in the chain.
  final int? chainPosition;

  const GraphNode({
    required this.id,
    required this.labelEn,
    required this.labelBn,
    required this.kind,
    this.sourceKind,
    required this.target,
    this.targetId,
    this.sourceName,
    this.sourceUrl,
    this.detail,
    this.fromChain = false,
    this.chainPosition,
  });

  /// Display label in [lang]: Bengali label when the UI is Bengali
  /// and one exists, otherwise the English label.
  String labelFor(String lang) {
    if (lang == 'bn' && labelBn.trim().isNotEmpty) return labelBn;
    return labelEn;
  }

  /// True when tapping this node can open something.
  bool get isTappable => target != GraphNodeTarget.none;
}

/// One connection in the shared graph: a typed link plus a
/// one-line explanation in plain words — or neither, honestly.
class GraphEdge {
  final String fromId;
  final String toId;

  /// The connection type; [GraphLinkType.related] is the honest
  /// plain link when the data supports no stronger type.
  final GraphLinkType type;

  /// One-line explanation, drawn ONLY from the node's detail, the
  /// edge's own label, or a `topic_gk` fact — never invented.
  /// Null when the data carries no explanation for this link.
  final String? explanation;

  /// Where [explanation] came from ([GraphExplanationSource.none]
  /// exactly when [explanation] is null).
  final GraphExplanationSource explanationSource;

  const GraphEdge({
    required this.fromId,
    required this.toId,
    required this.type,
    this.explanation,
    this.explanationSource = GraphExplanationSource.none,
  });

  /// True when this connection carries a real type AND an
  /// explanation from the data.
  bool get isTypedAndExplained => type.isTyped && explanation != null;

  /// True when this connection is a plain link (type unknown).
  bool get isPlainLink => type == GraphLinkType.related;
}

/// The constellation of one story: the shared graph centred on it.
class StoryConstellation {
  final String storyId;
  final String storyHeadline;

  /// The story itself, at the centre of the map.
  final GraphNode centre;

  /// The surrounding nodes, in knowledge-map order, then any
  /// chain-only nodes in supplied chain order. The list view and
  /// the map view both render this list in this order.
  final List<GraphNode> nodes;

  /// ALL graph edges: centre → node edges plus the knowledge-map
  /// node ↔ node edges (both endpoints in [nodes]).
  final List<GraphEdge> edges;

  /// The chain node names as supplied by the coordinator (empty
  /// when none were passed — the constellation is then built from
  /// knowledge-map + topic_gk alone).
  final List<String> chainNodeNames;

  const StoryConstellation({
    required this.storyId,
    required this.storyHeadline,
    required this.centre,
    required this.nodes,
    required this.edges,
    this.chainNodeNames = const [],
  });

  /// True when the story has at least one surrounding node.
  bool get hasConstellation => nodes.isNotEmpty;

  /// The centre → node connections, in [nodes] order.
  List<GraphEdge> get centreEdges => [
        for (final e in edges)
          if (e.fromId == centre.id) e,
      ];

  /// The node ↔ node connections (knowledge-map edges).
  List<GraphEdge> get nodeEdges => [
        for (final e in edges)
          if (e.fromId != centre.id) e,
      ];

  /// Centre connections carrying a real type + explanation.
  int get typedCentreCount =>
      centreEdges.where((e) => e.isTypedAndExplained).length;

  /// Centre connections that are plain `related` links.
  int get plainCentreCount =>
      centreEdges.where((e) => e.isPlainLink).length;

  /// Centre connections with an explanation from the data.
  int get explainedCentreCount =>
      centreEdges.where((e) => e.explanation != null).length;

  /// Tappable surrounding nodes (each has an openable target).
  List<GraphNode> get tappableNodes =>
      nodes.where((n) => n.isTappable).toList();

  /// The Concept Chain as a PATH through this graph: the chain
  /// nodes present here, in supplied chain order. (The Chain
  /// presentation; the Constellation is the map, this is the path.)
  List<GraphNode> get chainPath {
    final inChain = nodes.where((n) => n.fromChain).toList();
    inChain.sort((a, b) =>
        (a.chainPosition ?? 1 << 20).compareTo(b.chainPosition ?? 1 << 20));
    return inChain;
  }

  /// The Knowledge Map as TOPIC CLUSTERS: the same nodes grouped
  /// by kind. Across stories, the coordinator groups many
  /// constellations' nodes by kind the same way.
  Map<GraphNodeKind, List<GraphNode>> get clusters {
    final out = <GraphNodeKind, List<GraphNode>>{};
    for (final n in nodes) {
      (out[n.kind] ??= []).add(n);
    }
    return out;
  }

  /// The node with [id], or null.
  GraphNode? nodeById(String id) {
    for (final n in nodes) {
      if (n.id == id) return n;
    }
    return null;
  }
}

/// Coverage counts for a set of stories, built with
/// [constellationCoverage]. All counts are over the bundled data
/// with NO chain input unless `chainNodeNames` is passed — chain
/// input can only add nodes / targets, never remove them.
class ConstellationCoverage {
  final int totalStories;
  final int withConstellation;
  final int totalNodes;
  final int totalCentreEdges;
  final int typedCentre;
  final int plainCentre;
  final int explainedCentre;
  final int unexplainedCentre;
  final int tappableNodes;
  final int nonTappableNodes;
  final int passportTargets;
  final int conceptTargets;
  final int storyTargets;
  final int vocabularyNodes;

  const ConstellationCoverage({
    required this.totalStories,
    required this.withConstellation,
    required this.totalNodes,
    required this.totalCentreEdges,
    required this.typedCentre,
    required this.plainCentre,
    required this.explainedCentre,
    required this.unexplainedCentre,
    required this.tappableNodes,
    required this.nonTappableNodes,
    required this.passportTargets,
    required this.conceptTargets,
    required this.storyTargets,
    required this.vocabularyNodes,
  });

  int get withoutConstellation => totalStories - withConstellation;

  double get nodesPerStory =>
      withConstellation == 0 ? 0 : totalNodes / withConstellation;
}

/// Builds [ConstellationCoverage] over [stories] with no chain
/// input by default (the headline numbers: knowledge-map +
/// topic_gk alone).
ConstellationCoverage constellationCoverage(
  Iterable<Story> stories, {
  List<String> chainNodeNames = const [],
  List<String> eventNodeNames = const [],
}) {
  var total = 0;
  var withC = 0;
  var nodes = 0;
  var typed = 0;
  var plain = 0;
  var explained = 0;
  var tappable = 0;
  var passport = 0;
  var concept = 0;
  var story = 0;
  var vocab = 0;
  for (final s in stories) {
    total++;
    final c = buildConstellation(
      s,
      chainNodeNames: chainNodeNames,
      eventNodeNames: eventNodeNames,
    );
    if (!c.hasConstellation) continue;
    withC++;
    nodes += c.nodes.length;
    typed += c.typedCentreCount;
    plain += c.plainCentreCount;
    explained += c.explainedCentreCount;
    tappable += c.tappableNodes.length;
    for (final n in c.nodes) {
      switch (n.target) {
        case GraphNodeTarget.passport:
          passport++;
        case GraphNodeTarget.concept:
          concept++;
        case GraphNodeTarget.story:
          story++;
        case GraphNodeTarget.none:
          break;
      }
      if (n.kind == GraphNodeKind.vocabulary) vocab++;
    }
  }
  final centre = nodes;
  return ConstellationCoverage(
    totalStories: total,
    withConstellation: withC,
    totalNodes: nodes,
    totalCentreEdges: centre,
    typedCentre: typed,
    plainCentre: plain,
    explainedCentre: explained,
    unexplainedCentre: centre - explained,
    tappableNodes: tappable,
    nonTappableNodes: nodes - tappable,
    passportTargets: passport,
    conceptTargets: concept,
    storyTargets: story,
    vocabularyNodes: vocab,
  );
}

/// Normalises a name for matching: lower-case, trimmed, with any
/// parenthetical removed ("Paris Agreement (1.5C goal)" →
/// "paris agreement"), internal whitespace collapsed.
String normalizeConstellationName(String name) {
  var n = name.toLowerCase().trim();
  n = n.replaceAll(RegExp(r'\([^)]*\)'), '');
  return n.replaceAll(RegExp(r'\s+'), ' ').trim();
}

bool _sameName(String a, String b) {
  if (a.trim().isEmpty || b.trim().isEmpty) return false;
  return normalizeConstellationName(a) == normalizeConstellationName(b);
}

/// Finds the Entity Passport for a knowledge-map institution node:
/// exact label match via [findPassport] on the English then the
/// Bengali label, else a node whose id equals a passport id
/// (e.g. node id `unfccc` → passport `unfccc`). No fuzzy matching:
/// a near-miss opens nothing rather than the wrong card.
EntityPassport? _passportForNode(KnowledgeMapNode node) {
  final byLabel = findPassport(node.labelEn ?? '') ??
      (node.labelBn.isNotEmpty ? findPassport(node.labelBn) : null);
  if (byLabel != null) return byLabel;
  if (node.id.trim().isEmpty) return null;
  for (final p in allEntityPassports) {
    if (p.id == node.id) return p;
  }
  return null;
}

/// Builds the constellation for one [story].
///
/// * [chainNodeNames] — the Concept Chain node names for this
///   story, supplied by the coordinator from the Chain builder's
///   output. Optional: with none passed, the constellation is
///   built from `knowledge_map` + `topic_gk` alone.
/// * [eventNodeNames] — names of nodes that open another story
///   (supplied by the coordinator, e.g. from the link index).
///   Optional; with none passed, no node gets a story target —
///   the knowledge-map kinds carry no `event` kind of their own.
StoryConstellation buildConstellation(
  Story story, {
  List<String> chainNodeNames = const [],
  List<String> eventNodeNames = const [],
}) {
  final km = story.knowledgeMap;
  final gk = story.learningModule?.topicGk;
  final gkFacts = <String>[
    if (gk?.intro != null && gk!.intro!.trim().isNotEmpty) gk.intro!,
    for (final f in gk?.facts ?? const <LmFact>[]) f.value,
    for (final d in gk?.distinctions ?? const <LmDistinction>[])
      if (d.text.trim().isNotEmpty) d.text,
  ];
  final gkSources = gk?.sources ?? const <LmSource>[];
  final extraTerms = story.learningModule?.extraKnowledge ?? const [];

  // A topic_gk fact (or intro) that mentions this node, by its
  // English or Bengali label. The fact itself IS the explanation.
  String? gkFactFor(String labelEn, String labelBn) {
    for (final fact in gkFacts) {
      if (fact.trim().isEmpty) continue;
      final lower = fact.toLowerCase();
      if (labelEn.trim().isNotEmpty &&
          lower.contains(labelEn.toLowerCase())) {
        return fact;
      }
      if (labelBn.trim().isNotEmpty && fact.contains(labelBn)) {
        return fact;
      }
    }
    return null;
  }

  final centre = GraphNode(
    id: 'centre:${story.id}',
    labelEn: story.headline,
    labelBn: story.bn?.headline ?? '',
    kind: GraphNodeKind.centre,
    target: GraphNodeTarget.none,
  );

  final nodes = <GraphNode>[];
  final byId = <String, GraphNode>{};
  final kmNodes = km?.nodes ?? const <KnowledgeMapNode>[];
  final kmEdges = km?.edges ?? const <KnowledgeMapEdge>[];

  // Strongest incident edge kind per node id (causal > direct >
  // geographic > related), with its label for the explanation.
  final incident = <String, List<KnowledgeMapEdge>>{};
  for (final e in kmEdges) {
    (incident[e.from] ??= []).add(e);
    (incident[e.to] ??= []).add(e);
  }

  int typeStrength(GraphLinkType t) => switch (t) {
        GraphLinkType.causal => 3,
        GraphLinkType.direct => 2,
        GraphLinkType.geographic => 1,
        _ => 0,
      };

  for (final kmNode in kmNodes) {
    if (kmNode.id.trim().isEmpty) continue;
    if (byId.containsKey(kmNode.id)) continue;
    final labelEn = (kmNode.labelEn ?? '').trim().isNotEmpty
        ? kmNode.labelEn!.trim()
        : kmNode.labelBn.trim();
    final labelBn = kmNode.labelBn.trim();
    if (labelEn.isEmpty) continue;

    final isEvent = eventNodeNames.any((n) => _sameName(n, labelEn)) ||
        eventNodeNames.any((n) => _sameName(n, labelBn));
    final chainIndex = chainNodeNames.indexWhere(
      (n) => _sameName(n, labelEn) || _sameName(n, labelBn),
    );
    final fromChain = chainIndex >= 0;

    GraphNodeKind kind;
    GraphNodeTarget target = GraphNodeTarget.none;
    String? targetId;
    switch (kmNode.kind) {
      case 'institution':
        kind = GraphNodeKind.institution;
        if (!isEvent) {
          final passport = _passportForNode(kmNode);
          if (passport != null) {
            target = GraphNodeTarget.passport;
            targetId = passport.id;
          }
        }
      case 'vocabulary':
        kind = GraphNodeKind.vocabulary;
      default:
        kind = GraphNodeKind.concept;
    }
    if (isEvent) {
      kind = GraphNodeKind.event;
      target = GraphNodeTarget.story;
      targetId = kmNode.id;
    } else if (fromChain &&
        (kind == GraphNodeKind.concept || kind == GraphNodeKind.event)) {
      target = GraphNodeTarget.concept;
      targetId = chainNodeNames[chainIndex];
    }

    final node = GraphNode(
      id: kmNode.id,
      labelEn: labelEn,
      labelBn: labelBn,
      kind: kind,
      sourceKind: kmNode.kind,
      target: target,
      targetId: targetId,
      sourceName: kmNode.sourceName,
      sourceUrl: kmNode.sourceUrl,
      detail: hasValue(kmNode.detailBn) ? kmNode.detailBn : null,
      fromChain: fromChain,
      chainPosition: fromChain ? chainIndex : null,
    );
    nodes.add(node);
    byId[node.id] = node;
  }

  // Centre edges: one per surrounding node. Type from the
  // strongest incident knowledge-map edge; explanation from that
  // edge's label, else the node detail, else a topic_gk fact.
  // A node with no incident edge and no detail/fact gets a plain
  // link with no explanation (label + source only).
  final edges = <GraphEdge>[];
  for (final node in nodes) {
    final incidentEdges = incident[node.id] ?? const <KnowledgeMapEdge>[];
    KnowledgeMapEdge? best;
    var bestStrength = -1;
    for (final e in incidentEdges) {
      final s = typeStrength(graphLinkTypeForEdgeKind(e.kind));
      if (s > bestStrength) {
        bestStrength = s;
        best = e;
      }
    }
    final type = best == null
        ? GraphLinkType.related
        : graphLinkTypeForEdgeKind(best.kind);
    String? explanation;
    var source = GraphExplanationSource.none;
    if (best != null && best.labelBn.trim().isNotEmpty &&
        !(best.labelBn == 'তুলনা' && node.detail != null)) {
      explanation = best.labelBn.trim();
      source = GraphExplanationSource.edgeLabel;
    } else if (node.detail != null && node.detail!.trim().isNotEmpty) {
      explanation = node.detail!.trim();
      source = GraphExplanationSource.nodeDetail;
    } else {
      final fact = gkFactFor(node.labelEn, node.labelBn);
      if (fact != null) {
        explanation = fact;
        source = GraphExplanationSource.topicGkFact;
      }
    }
    edges.add(GraphEdge(
      fromId: centre.id,
      toId: node.id,
      type: type,
      explanation: explanation,
      explanationSource: source,
    ));
  }

  // Node ↔ node edges, straight from the knowledge map (both
  // endpoints must be in the graph). Their label IS the
  // explanation; their kind maps through the same honest rule.
  for (final e in kmEdges) {
    if (!byId.containsKey(e.from) || !byId.containsKey(e.to)) continue;
    if (e.from == e.to) continue;
    edges.add(GraphEdge(
      fromId: e.from,
      toId: e.to,
      type: graphLinkTypeForEdgeKind(e.kind),
      explanation:
          e.labelBn.trim().isNotEmpty ? e.labelBn.trim() : null,
      explanationSource: e.labelBn.trim().isNotEmpty
          ? GraphExplanationSource.edgeLabel
          : GraphExplanationSource.none,
    ));
  }

  // Chain-only nodes: chain names that match no knowledge-map
  // node. They ARE in the chain, so opening the concept card +
  // quiz is their target by construction. Type is `direct` only
  // when a topic_gk fact or extra-knowledge meaning explains the
  // link; otherwise a plain link, label + source only.
  for (var i = 0; i < chainNodeNames.length; i++) {
    final name = chainNodeNames[i].trim();
    if (name.isEmpty) continue;
    if (nodes.any((n) => _sameName(n.labelEn, name))) continue;
    String? explanation;
    var source = GraphExplanationSource.none;
    var sourceName = gkSources.isNotEmpty ? gkSources.first.name : null;
    var sourceUrl = gkSources.isNotEmpty ? gkSources.first.url : null;
    final fact = gkFactFor(name, name);
    if (fact != null) {
      explanation = fact;
      source = GraphExplanationSource.topicGkFact;
    } else {
      for (final term in extraTerms) {
        if (_sameName(term.term, name) &&
            term.meaning != null &&
            term.meaning!.trim().isNotEmpty) {
          explanation = term.meaning!.trim();
          source = GraphExplanationSource.chainTerm;
          sourceName = term.source ?? sourceName;
          break;
        }
      }
    }
    final node = GraphNode(
      id: 'chain:$name',
      labelEn: name,
      labelBn: '',
      kind: GraphNodeKind.concept,
      target: GraphNodeTarget.concept,
      targetId: name,
      sourceName: sourceName,
      sourceUrl: sourceUrl,
      fromChain: true,
      chainPosition: i,
    );
    nodes.add(node);
    edges.add(GraphEdge(
      fromId: centre.id,
      toId: node.id,
      type: explanation != null
          ? GraphLinkType.direct
          : GraphLinkType.related,
      explanation: explanation,
      explanationSource: source,
    ));
  }

  return StoryConstellation(
    storyId: story.id,
    storyHeadline: story.headline,
    centre: centre,
    nodes: nodes,
    edges: edges,
    chainNodeNames: chainNodeNames,
  );
}
