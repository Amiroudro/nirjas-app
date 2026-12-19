/// Story Constellation view (Rudro, 2026-11-27 01:27).
///
/// Phase 3 (2026-11-27, Group 6): the bubble map is gone (§9.11,
/// §13.2). The old map positioned fixed-size chips on a circle with
/// absolute coordinates: chips overlapped each other and the centre
/// chip, and labels were cut with ellipsis instead of wrapping.
/// The replacement is a labelled list grouped by relation, and the
/// "Map view" is the same nodes in a non-overlapping flow: the
/// centre story as one full-width block on top, then the nodes
/// grouped by their relation type (causal, direct, historical,
/// geographic, economic, related), each node a block at least 48 dp
/// tall with wrapping text. No absolute positioning anywhere, so no
/// overlap is possible by construction — that is why the Map view
/// ships. The Map/List toggle stays, and both views show the same
/// nodes in the same order within each group.
///
/// This widget renders a [StoryConstellation] built by
/// `lib/data/story_constellation.dart`. It does NOT build the
/// graph, wire into nav, or open anything itself: node taps go
/// out through the three callbacks the coordinator supplies:
///
/// * [onOpenConcept] — concept node → its concept card + quiz
///   (the Concept Chain). Receives the chain node name.
/// * [onOpenStory] — event node → its story. Receives the node id.
/// * [onOpenPassport] — institution node → its Entity Passport.
///   Receives the passport id.
///
/// A node is tappable ONLY when it has a target AND the matching
/// callback was supplied; otherwise it renders as a plain block
/// with a "no page yet" note — never a dead tap.
library;

import 'package:flutter/material.dart';

import '../data/story_constellation.dart';
import '../data/strings.dart';
import 'app_theme.dart';
import 'nirjas_components.dart';

/// The constellation view for one story's DNA page.
///
/// Pass the [constellation] from [buildConstellation], the UI
/// [lang] (`'en'` default, `'bn'` for Bengali), and the three
/// node-tap callbacks. Any callback left null makes its nodes
/// non-tappable rather than dead.
class StoryConstellationView extends StatefulWidget {
  final StoryConstellation constellation;
  final String lang;
  final ValueChanged<String>? onOpenConcept;
  final ValueChanged<String>? onOpenStory;
  final ValueChanged<String>? onOpenPassport;

  const StoryConstellationView({
    super.key,
    required this.constellation,
    this.lang = 'en',
    this.onOpenConcept,
    this.onOpenStory,
    this.onOpenPassport,
  });

  @override
  State<StoryConstellationView> createState() =>
      _StoryConstellationViewState();
}

class _StoryConstellationViewState extends State<StoryConstellationView> {
  bool _showMap = true;
  bool _showAll = false;

  Map<String, String> get _t => stringsFor(widget.lang);

  String _typeLabel(GraphLinkType type) {
    switch (type) {
      case GraphLinkType.direct:
        return _t['constellationTypeDirect'] ?? 'Direct';
      case GraphLinkType.historical:
        return _t['constellationTypeHistorical'] ?? 'Historical';
      case GraphLinkType.geographic:
        return _t['constellationTypeGeographic'] ?? 'Geographic';
      case GraphLinkType.economic:
        return _t['constellationTypeEconomic'] ?? 'Economic';
      case GraphLinkType.causal:
        return _t['constellationTypeCausal'] ?? 'Causal';
      case GraphLinkType.related:
        return _t['constellationRelated'] ?? 'Related';
    }
  }

  /// The callback for [node], or null when the node has no target
  /// or its callback was not supplied — the node is then plain.
  VoidCallback? _tapFor(GraphNode node) {
    switch (node.target) {
      case GraphNodeTarget.concept:
        final cb = widget.onOpenConcept;
        if (cb == null || node.targetId == null) return null;
        return () => cb(node.targetId!);
      case GraphNodeTarget.story:
        final cb = widget.onOpenStory;
        if (cb == null || node.targetId == null) return null;
        return () => cb(node.targetId!);
      case GraphNodeTarget.passport:
        final cb = widget.onOpenPassport;
        if (cb == null || node.targetId == null) return null;
        return () => cb(node.targetId!);
      case GraphNodeTarget.none:
        return null;
    }
  }

  GraphEdge? _centreEdgeFor(GraphNode node) {
    for (final e in widget.constellation.centreEdges) {
      if (e.toId == node.id) return e;
    }
    return null;
  }

  GraphLinkType _typeFor(GraphNode node) =>
      _centreEdgeFor(node)?.type ?? GraphLinkType.related;

  @override
  Widget build(BuildContext context) {
    final c = widget.constellation;
    final brightness = Theme.of(context).brightness;
    final muted = AppColors.secondaryFor(brightness);
    final title = _t['constellationTitle'] ?? 'Story Constellation';
    final count = (_t['constellationCount'] ?? '{n} connected ideas')
        // Bengali digits in Bengali mode (phase4, 2026-11-27).
        .replaceAll('{n}', storyDigits('${c.nodes.length}', widget.lang));
    if (!c.hasConstellation) {
      return NirjasReadingBlock(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppType.storySection),
            const SizedBox(height: AppSpacing.s8),
            Text(
              _t['constellationNoData'] ??
                  'This story has no knowledge map, so there is no '
                      'constellation yet.',
              style: AppType.body.copyWith(color: muted),
              textAlign: TextAlign.justify,
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppType.storySection),
        const SizedBox(height: AppSpacing.s4),
        Text(
          count,
          style: AppType.caption.copyWith(color: muted),
        ),
        const SizedBox(height: AppSpacing.s8),
        Row(
          children: [
            NirjasChip(
              label: _t['constellationMap'] ?? 'Map',
              selected: _showMap,
              onSelected: (_) => setState(() => _showMap = true),
            ),
            const SizedBox(width: AppSpacing.s8),
            NirjasChip(
              label: _t['constellationList'] ?? 'List',
              selected: !_showMap,
              onSelected: (_) => setState(() => _showMap = false),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s12),
        if (_showMap) _buildMap(context) else _buildList(context),
        const SizedBox(height: AppSpacing.s8),
        _buildLegend(context),
      ],
    );
  }

  Widget _buildLegend(BuildContext context) {
    final used = <GraphLinkType>{};
    for (final e in widget.constellation.centreEdges) {
      used.add(e.type);
    }
    return Wrap(
      spacing: AppSpacing.s8,
      runSpacing: AppSpacing.s4,
      children: [
        for (final type in GraphLinkType.values)
          if (used.contains(type)) MetaPill(text: _typeLabel(type)),
        if (used.isEmpty)
          Text(
            _t['constellationRelated'] ?? 'Related',
            style: AppType.caption.copyWith(
              color: AppColors.secondaryFor(Theme.of(context).brightness),
            ),
          ),
      ],
    );
  }

  /// The Map view, rebuilt without absolute positioning (§13.2):
  /// the centre story as one full-width block, then the nodes
  /// grouped by relation, each node a block at least 48 dp tall
  /// with wrapping text. A flow layout cannot overlap by
  /// construction, so this view passes the §9.11 gate and ships.
  Widget _buildMap(BuildContext context) {
    final c = widget.constellation;
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    // Group nodes by their relation to the centre, keeping the
    // constellation's order inside each group.
    final groups = <GraphLinkType, List<GraphNode>>{};
    for (final node in c.nodes) {
      groups.putIfAbsent(_typeFor(node), () => []).add(node);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NirjasBlock(
          fill: NirjasFill.sand,
          child: Text(
            c.centre.labelFor(widget.lang),
            style: AppType.bodyStrong.copyWith(color: ink),
          ),
        ),
        const SizedBox(height: AppSpacing.s12),
        for (final type in GraphLinkType.values)
          if (groups.containsKey(type)) ...[
            Text(
              _typeLabel(type),
              style: AppType.bodyStrong.copyWith(color: ink),
            ),
            const SizedBox(height: AppSpacing.s8),
            for (final node in groups[type]!)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                child: _MapNodeBlock(
                  node: node,
                  lang: widget.lang,
                  typeLabel: _typeLabel(type),
                  onTap: _tapFor(node),
                ),
              ),
            const SizedBox(height: AppSpacing.s4),
          ],
      ],
    );
  }

  Widget _buildList(BuildContext context) {
    final c = widget.constellation;
    final dark = Theme.of(context).brightness == Brightness.dark;
    // §8.2: a list shows at most 5 rows, then a show-more row.
    final visible = _showAll ? c.nodes : c.nodes.take(5).toList();
    final hiddenCount = c.nodes.length - visible.length;
    return Column(
      children: [
        for (var i = 0; i < visible.length; i++)
          _ListRow(
            index: c.nodes.indexOf(visible[i]),
            node: visible[i],
            edge: _centreEdgeFor(visible[i]),
            lang: widget.lang,
            typeLabel: _typeLabel(_typeFor(visible[i])),
            onTap: _tapFor(visible[i]),
            noPageLabel: _t['constellationNoPage'] ?? 'No page yet',
            sourceLabel: _t['constellationSource'] ?? 'Source',
            dark: dark,
          ),
        if (hiddenCount > 0) ...[
          const SizedBox(height: AppSpacing.s8),
          NirjasButton(
            label:
                '${widget.lang == 'bn' ? 'আরও দেখুন' : 'Show more'} (${storyDigits('$hiddenCount', widget.lang)})',
            variant: NirjasButtonVariant.secondary,
            onPressed: () => setState(() => _showAll = true),
          ),
        ] else if (c.nodes.length > 5 && _showAll) ...[
          const SizedBox(height: AppSpacing.s8),
          NirjasButton(
            label: widget.lang == 'bn' ? 'কম দেখুন' : 'Show less',
            variant: NirjasButtonVariant.quiet,
            onPressed: () => setState(() => _showAll = false),
          ),
        ],
      ],
    );
  }
}

/// One node in the Map view: a block at least 48 dp tall, label
/// wrapping to any length, relation as a tag, chevron when tappable.
class _MapNodeBlock extends StatelessWidget {
  final GraphNode node;
  final String lang;
  final String typeLabel;
  final VoidCallback? onTap;

  const _MapNodeBlock({
    required this.node,
    required this.lang,
    required this.typeLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    return Semantics(
      button: onTap != null,
      // No explicit label: the label + type texts below merge into
      // this node's label once each, in visual order.
      child: NirjasBlock(
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    node.labelFor(lang),
                    style: AppType.bodyStrong.copyWith(color: ink),
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  Text(
                    typeLabel,
                    style: AppType.caption.copyWith(
                      color: AppColors.accentFor(brightness),
                    ),
                  ),
                ],
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: AppSpacing.s8),
              Icon(Icons.arrow_outward, size: 20, color: ink),
            ],
          ],
        ),
      ),
    );
  }
}

/// One row of the list view: same node, same explanation, same
/// order as the map. The explanation (or, when there is none,
/// the source line) is always shown — the list never hides it.
class _ListRow extends StatelessWidget {
  final int index;
  final GraphNode node;
  final GraphEdge? edge;
  final String lang;
  final String typeLabel;
  final VoidCallback? onTap;
  final String noPageLabel;
  final String sourceLabel;
  final bool dark;

  const _ListRow({
    required this.index,
    required this.node,
    required this.edge,
    required this.lang,
    required this.typeLabel,
    required this.onTap,
    required this.noPageLabel,
    required this.sourceLabel,
    required this.dark,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    final accent = AppColors.accentFor(brightness);
    final explanation = edge?.explanation;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.sandFor(brightness),
              border: Border.all(color: ink, width: 2),
            ),
            child: Text(
              // §13.5: Bengali digits in Bengali UI (was Latin).
              storyDigits('${index + 1}', lang),
              style: AppType.bodyStrong.copyWith(color: ink),
            ),
          ),
          const SizedBox(width: AppSpacing.s8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        node.labelFor(lang),
                        style: AppType.bodyStrong.copyWith(color: ink),
                      ),
                    ),
                    MetaPill(text: typeLabel),
                  ],
                ),
                const SizedBox(height: AppSpacing.s4),
                if (explanation != null)
                  Text(
                    explanation,
                    style: AppType.body.copyWith(color: muted),
                    textAlign: TextAlign.justify,
                  )
                else if (node.sourceName != null)
                  Text(
                    '$sourceLabel: ${node.sourceName}',
                    style: AppType.caption.copyWith(color: muted),
                  ),
                if (onTap == null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s4),
                    child: Text(
                      noPageLabel,
                      style: AppType.caption.copyWith(color: muted),
                    ),
                  ),
              ],
            ),
          ),
          if (onTap != null)
            Icon(Icons.chevron_right, size: 20, color: accent),
        ],
      ),
    );
    final divided = Column(
      children: [
        row,
        Container(
          height: 2,
          color: AppColors.hairlineFor(brightness),
        ),
      ],
    );
    if (onTap == null) return divided;
    return Semantics(
      button: true,
      // No explicit label: the node label text merges in once.
      child: GestureDetector(onTap: onTap, child: divided),
    );
  }
}
