/// Knowledge Map (screen 13, UI Directions §2, 2026-11-26).
///
/// Central topic, at most 5–7 branches. Node tap opens a bottom
/// sheet (one-sentence explanation = detailBn, "connected to"
/// chips, miniature timeline of the story, "Explore this branch"
/// button that focuses that branch). Focus mode: tap a node and
/// unrelated nodes fade to low opacity while the selected
/// relationship highlights. Map/list toggle shows the same nodes
/// as a readable list. Edge line styles come from the edge KIND,
/// not colour alone, causes solid, influences dashed,
/// happened_in dotted, related_term dash-dot, drawn with a
/// CustomPainter. "Learn the connection" prompts (from
/// story.connectionPrompts): tap nodes in path order, then the
/// explanation + source are revealed.
///
/// Nodes come from `story.knowledge_map` first (renovation
/// 2026-11-26, sourced), then the learning module's topic GK +
/// institutions + extra knowledge; else board sample nodes
/// labelled SAMPLE. Data & Stats (screen 14) is unchanged below.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/link_index.dart';
import '../data/story_layout.dart';
import '../data/strings.dart';
import '../data/word_display.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/app_links.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../ui_engine/ui_engine.dart';
import '../widgets/nirjas_header.dart';
import '../widgets/utility_sections.dart';
import 'hub_widgets.dart';

class KnowledgeMapScreen extends StatefulWidget {
  final Edition edition;
  final Story story;
  final AppState state;

  /// Layout profile controller; tests inject their own.
  final UiProfileController? uiController;

  const KnowledgeMapScreen({
    super.key,
    required this.edition,
    required this.story,
    required this.state,
    this.uiController,
  });

  @override
  State<KnowledgeMapScreen> createState() => _KnowledgeMapScreenState();
}

class _KnowledgeMapScreenState extends State<KnowledgeMapScreen> {
  /// Focused node id (focus mode); null = no focus.
  String? _focusedId;

  /// Index-first (M4 Replace composition): the editorial index
  /// is the default view; the radial canvas is an optional
  /// overview behind the second chip. P3 M4: the profile's
  /// knowledge.presentation defaultView prop chooses the first
  /// view until the reader taps a chip.
  bool _listView = true;
  bool _viewTouched = false;

  UiProfileController get _controller =>
      widget.uiController ?? UiProfileController.shared;

  /// Per-prompt tapped path so far (prompt index → node ids).
  final Map<int, List<String>> _promptProgress = {};

  /// Per-prompt reveal state.
  final Set<int> _promptRevealed = {};

  /// App-wide linking: resolves a node's word / related stories from
  /// the editions already in memory.
  late final LinkIndex _linkIndex =
      LinkIndex.fromEditions(widget.state.editions);

  @override
  void initState() {
    super.initState();
    _controller.ensureLoaded();
  }

  List<KnowledgeMapNode> get _nodes {
    final km = widget.story.knowledgeMap;
    if (km != null && km.nodes.isNotEmpty) {
      return km.nodes.take(7).toList();
    }
    final lm = widget.story.learningModule;
    final out = <KnowledgeMapNode>[];
    void add(String label, String kind) {
      final v = label.trim();
      if (v.isEmpty) return;
      if (out.any((n) => n.labelBn == v)) return;
      out.add(KnowledgeMapNode(
        id: 'lm-$kind-${out.length}',
        labelBn: v,
        kind: kind,
      ));
    }

    if (lm != null) {
      for (final f in lm.topicGk?.facts ?? const <LmFact>[]) {
        add(f.label ?? f.value, 'fact');
      }
      for (final inst in lm.institutions) {
        add(inst.name, 'institution');
      }
      for (final term in lm.extraKnowledge) {
        add(term.term, 'term');
      }
    }
    if (out.isEmpty) {
      for (final label in [
        'ঘূর্ণিঝড় সতর্কতা',
        'আবহাওয়া অধিদপ্তর',
        'উপকূলীয় জেলা',
        'প্রস্তুতি ও ব্যবস্থাপনা',
        'জলবায়ু পরিবর্তন',
      ]) {
        add(label, 'sample');
      }
    }
    return out.take(7).toList();
  }

  List<KnowledgeMapEdge> get _edges {
    final km = widget.story.knowledgeMap;
    if (km == null) return const [];
    final ids = _nodes.map((n) => n.id).toSet();
    return km.edges
        .where((e) => ids.contains(e.from) && ids.contains(e.to))
        .toList();
  }

  bool get _hasRealMap =>
      widget.story.knowledgeMap != null &&
      widget.story.knowledgeMap!.nodes.isNotEmpty;

  bool get _isSample => !_hasRealMap && widget.story.learningModule == null;

  Set<String> _relatedIds(String id) {
    final related = <String>{id};
    for (final e in _edges) {
      if (e.from == id) related.add(e.to);
      if (e.to == id) related.add(e.from);
    }
    return related;
  }

  List<KnowledgeMapNode> _neighbours(String id) {
    final ids = _relatedIds(id)..remove(id);
    return _nodes.where((n) => ids.contains(n.id)).toList();
  }

  void _openNodeSheet(KnowledgeMapNode node) {
    final neighbours = _neighbours(node.id);
    final timeline = widget.story.timeline.take(3).toList();
    // App-wide linking: a vocabulary node whose label is a headword
    // links to that word; any node links to the other stories that
    // carry the same node label (never its own story, never a dead
    // link, an empty result simply shows no links).
    final wordEntry = _linkIndex.wordForNode(node);
    final relatedStories = _linkIndex
        .storiesForNode(
          node,
          exclude: StoryRef(edition: widget.edition, story: widget.story),
        )
        .take(5)
        .toList();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: AppShapes.sheet),
      builder: (sheetContext) {
        final brightness = Theme.of(sheetContext).brightness;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.s20, AppSpacing.s8, AppSpacing.s20, AppSpacing.s20),
            // Scrollable: a node with neighbours + timeline + links
            // is taller than the sheet's max height, and a plain
            // Column overflows (329 px on the 18 Nov CA06 'anarchy'
            // node in tests). The sheet scrolls instead.
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    node.labelBn,
                    style: AppType.title.copyWith(
                        color: AppColors.inkFor(Theme.of(context).brightness)),
                  ),
                  if (node.labelEn != null && node.labelEn!.trim().isNotEmpty)
                    Text(
                      node.labelEn!,
                      style: AppType.caption.copyWith(
                        color: AppColors.secondaryFor(brightness),
                      ),
                    ),
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    node.detailBn != null && node.detailBn!.trim().isNotEmpty
                        ? node.detailBn!
                        : node.labelBn,
                    textAlign: TextAlign.justify,
                    style: AppType.body.copyWith(
                        color: AppColors.inkFor(Theme.of(context).brightness),
                        height: 1.65),
                  ),
                  if (neighbours.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.s12),
                    Text(
                      'যুক্ত আছে',
                      style: AppType.chip.copyWith(
                          color:
                              AppColors.inkFor(Theme.of(context).brightness)),
                    ),
                    const SizedBox(height: AppSpacing.s6),
                    Wrap(
                      spacing: AppSpacing.s8,
                      runSpacing: AppSpacing.s8,
                      children: [
                        for (final n in neighbours)
                          NirjasChip(
                            label: n.labelBn,
                            selected: false,
                            onSelected: (_) {
                              Navigator.of(sheetContext).pop();
                              _openNodeSheet(n);
                            },
                          ),
                      ],
                    ),
                  ],
                  if (timeline.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.s12),
                    Text(
                      'এই খবরের সময়রেখা (প্রথম ৩ ধাপ)',
                      style: AppType.chip.copyWith(
                          color:
                              AppColors.inkFor(Theme.of(context).brightness)),
                    ),
                    const SizedBox(height: AppSpacing.s6),
                    for (final event in timeline)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.s4),
                        child: Text(
                          '• ${event.date}: ${event.titleBn.isNotEmpty ? event.titleBn : (event.titleEn ?? '')}',
                          style: AppType.caption.copyWith(
                              color: AppColors.secondaryFor(
                                  Theme.of(context).brightness),
                              height: 1.65),
                        ),
                      ),
                  ],
                  if (wordEntry != null || relatedStories.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.s12),
                    Text(
                      'সংযুক্ত',
                      style: AppType.chip.copyWith(
                          color:
                              AppColors.inkFor(Theme.of(context).brightness)),
                    ),
                    const SizedBox(height: AppSpacing.s6),
                    Wrap(
                      spacing: AppSpacing.s8,
                      runSpacing: AppSpacing.s8,
                      children: [
                        if (wordEntry != null)
                          AppLinkChip(
                            key: ValueKey('km-word:${wordEntry.word.headword}'),
                            label: titleCase(wordEntry.word.headword),
                            onTap: () {
                              Navigator.of(sheetContext).pop();
                              pushWordDetailOnce(
                                  context, widget.state, wordEntry);
                            },
                          ),
                        for (final ref in relatedStories)
                          AppLinkChip(
                            key: ValueKey('km-story:${ref.key}'),
                            label: ref.story.headlineIn(widget.state.lang),
                            onTap: () {
                              Navigator.of(sheetContext).pop();
                              pushStoryOnce(
                                context,
                                widget.state,
                                ref,
                                currentEdition: widget.edition,
                                currentStory: widget.story,
                              );
                            },
                          ),
                      ],
                    ),
                  ],
                  if (node.sourceName != null) ...[
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      'উৎস: ${node.sourceName}',
                      style: AppType.caption.copyWith(
                        color: AppColors.secondaryFor(brightness),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.s16),
                  NirjasButton(
                    label: 'এই শাখাটি দেখুন',
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      setState(() => _focusedId = node.id);
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.state.lang;
    final story = widget.story;
    final presentation = knowledgePresentationProps(_controller.profile);
    final listView =
        _viewTouched ? _listView : presentation.defaultView == 'index';
    final nodes = _nodes;
    final edges = _edges;
    final centreLabel = story.category.isNotEmpty ? story.category : 'বাংলাদেশ';
    return Scaffold(
      appBar: NirjasAppBar(
        title: 'জ্ঞান মানচিত্র',
        actions: [
          if (_focusedId != null)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.s8),
              child: NirjasButton(
                label: 'ফোকাস ছাড়ুন',
                variant: NirjasButtonVariant.quiet,
                onPressed: () => setState(() => _focusedId = null),
              ),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: true,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.all(AppSpacing.screen),
            children: [
              Text(story.headlineIn(lang),
                  style: AppType.displayM.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness))),
              const SizedBox(height: AppSpacing.s12),
              Row(
                children: [
                  NirjasChip(
                    label: 'সূচি',
                    selected: listView,
                    onSelected: (_) => setState(() {
                      _listView = true;
                      _viewTouched = true;
                    }),
                  ),
                  const SizedBox(width: AppSpacing.s8),
                  NirjasChip(
                    label: 'মানচিত্র',
                    selected: !listView,
                    onSelected: (_) => setState(() {
                      _listView = false;
                      _viewTouched = true;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s16),
              if (listView)
                _NodeListView(
                  density: presentation.density,
                  nodes: nodes,
                  edges: edges,
                  focusedId: _focusedId,
                  onNodeTap: _openNodeSheet,
                  onFocus: (id) => setState(() => _focusedId = id),
                )
              else
                _MapCanvas(
                  centreLabel: centreLabel,
                  nodes: nodes,
                  edges: edges,
                  focusedId: _focusedId,
                  onNodeTap: _openNodeSheet,
                  onFocus: (id) => setState(() => _focusedId = id),
                ),
              // Edge-line legend belongs to the canvas; in the
              // index view it explains lines that are not shown.
              if (!listView) ...[
                const SizedBox(height: AppSpacing.s16),
                _EdgeLegend(),
              ],
              const SizedBox(height: AppSpacing.s16),
              if (_isSample)
                NirjasBlock(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'নমুনা মানচিত্র',
                              style: AppType.bodyStrong.copyWith(
                                color: AppColors.inkFor(
                                    Theme.of(context).brightness),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SampleBadge(),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.s6),
                      Text(
                        'এই খবরের জ্ঞান মানচিত্রের যাচাই করা তথ্য এখনও পাওয়া যায়নি, তাই বোর্ডের নমুনা নোড দেখানো হয়েছে।',
                        style: AppType.bodySmall.copyWith(
                            color:
                                AppColors.inkFor(Theme.of(context).brightness),
                            height: 1.65),
                      ),
                    ],
                  ),
                )
              else if (_hasRealMap)
                Text(
                  'নোডগুলো এই খবরের জ্ঞান মানচিত্র থেকে নেওয়া, যাচাই করা উৎস থেকে সংগ্রহ করা বিষয়, প্রতিষ্ঠান, কারণ ও প্রভাব।',
                  style: AppType.bodySmall.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness),
                      height: 1.65),
                )
              else
                Text(
                  'নোডগুলো এই খবরের শেখার মডিউল থেকে নেওয়া, বিষয়ভিত্তিক জ্ঞান, প্রতিষ্ঠান ও আরও জানুন অংশ থেকে।',
                  style: AppType.bodySmall.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness),
                      height: 1.65),
                ),
              if (story.connectionPrompts.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.s20),
                const _SectionLabel('সংযোগ শিখুন'),
                for (var i = 0; i < story.connectionPrompts.length; i++)
                  _ConnectionPromptCard(
                    prompt: story.connectionPrompts[i],
                    nodes: nodes,
                    tapped: _promptProgress[i] ?? const [],
                    revealed: _promptRevealed.contains(i),
                    onNodeTap: (nodeId) => setState(() {
                      final path = story.connectionPrompts[i].pathNodeIds;
                      final tapped = <String>[
                        ...(_promptProgress[i] ?? const <String>[]),
                      ];
                      final next = tapped.length;
                      if (next < path.length && path[next] == nodeId) {
                        tapped.add(nodeId);
                        _promptProgress[i] = tapped;
                        if (tapped.length == path.length) {
                          _promptRevealed.add(i);
                        }
                      } else {
                        // Wrong node: start over, the prompt says so.
                        _promptProgress[i] = const [];
                        _promptRevealed.remove(i);
                      }
                    }),
                    onReset: () => setState(() {
                      _promptProgress[i] = const [];
                      _promptRevealed.remove(i);
                    }),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The map itself: centre node + up to 7 branches on a circle,
/// edges painted underneath with kind-driven line styles.
/// Knowledge-map chip geometry. The chips are a fixed 124 wide; the
/// 10px clear gap between chips also covers the 3px hard offset
/// shadow, so shadows never touch a neighbour.
const double kKnowledgeMapChipWidth = 124;
const double kKnowledgeMapChipGap = 10;

/// Result of [layoutKnowledgeMap]: the canvas height and the chip
/// rects (centre first, then one per node, in node order). Rect
/// centres are the points the edge painter draws to.
class KnowledgeMapLayout {
  const KnowledgeMapLayout({
    required this.height,
    required this.centreRect,
    required this.nodeRects,
  });

  final double height;
  final Rect centreRect;
  final List<Rect> nodeRects;
}

/// Pure layout for the knowledge map: places the branch chips on a
/// ring around the centre chip so no two chips overlap and every
/// chip stays inside a canvas `width` wide. The canvas height grows
/// to fit (the screen scrolls vertically).
///
/// Why this exists: the old fixed ellipse (340px tall, radii shrunk
/// by 0.72) cannot fit 124px chips around a 124px centre chip at
/// 390px wide — the side nodes sat ~29px from the centre vertically
/// and same-height neighbours ~104px apart horizontally, so chips
/// overlapped by construction. Radii are sized here from the real
/// chip heights and the node count, the ring is rotated so no node
/// sits on the horizontal band, and a vertical de-collision pass
/// guarantees the result for every count (nodes are capped at 7).
KnowledgeMapLayout layoutKnowledgeMap({
  required double width,
  required List<double> nodeHeights,
  required double centreHeight,
}) {
  const gap = kKnowledgeMapChipGap;
  const chipW = kKnowledgeMapChipWidth;
  final n = nodeHeights.length;
  final maxNodeH = nodeHeights.isEmpty ? 0.0 : nodeHeights.reduce(math.max);
  // Vertical clearance the closest-to-horizontal node needs from
  // the centre chip.
  final clearanceV = (centreHeight + maxNodeH) / 2 + gap;
  // Rotate the ring by half a step when n is a multiple of 4: with
  // the old start angle a node would sit exactly on the horizontal
  // band (zero vertical clearance from the centre, unfixable by
  // radii alone).
  final rotation = n > 0 && n % 4 == 0 ? math.pi / n : 0.0;
  // Closest any node gets to the horizontal band, in radians.
  var minHorizontalAngle = math.pi / 2;
  for (var k = 0; k < n; k++) {
    final a = -math.pi / 2 + rotation + (k * 2 * math.pi / n);
    final mod = a % math.pi;
    final dist = math.min(mod, math.pi - mod);
    if (dist < minHorizontalAngle) minHorizontalAngle = dist;
  }
  final sinMin = math.sin(minHorizontalAngle).clamp(0.05, 1.0);
  var radiusY = clearanceV / sinMin;
  if (radiusY < 90) radiusY = 90;
  // Horizontal radius: adjacent nodes need a full chip + gap
  // between centres; never wider than the canvas allows.
  var radiusX = 0.0;
  if (n >= 2) {
    radiusX = (chipW + gap) / (2 * math.sin(math.pi / n));
    final radiusXMax = width / 2 - chipW / 2 - 4;
    if (radiusX > radiusXMax) radiusX = radiusXMax;
    if (radiusX < 0) radiusX = 0;
  }
  var height = 2 * (radiusY + maxNodeH / 2 + 12);
  if (height < 340) height = 340;
  final centre = Offset(width / 2, height / 2);
  final centreRect = Rect.fromCenter(
    center: centre,
    width: chipW,
    height: centreHeight,
  );
  final rects = <Rect>[];
  for (var i = 0; i < n; i++) {
    final angle = -math.pi / 2 + rotation + (i * 2 * math.pi / n);
    rects.add(Rect.fromCenter(
      center: Offset(
        centre.dx + radiusX * math.cos(angle),
        centre.dy + radiusY * math.sin(angle),
      ),
      width: chipW,
      height: nodeHeights[i],
    ));
  }
  bool overlaps(Rect a, Rect b) =>
      a.left < b.right + gap &&
      b.left < a.right + gap &&
      a.top < b.bottom + gap &&
      b.top < a.bottom + gap;
  bool overlapsAny(Rect r, {int? except}) {
    if (overlaps(r, centreRect)) return true;
    for (var j = 0; j < rects.length; j++) {
      if (j == except) continue;
      if (overlaps(r, rects[j])) return true;
    }
    return false;
  }

  // Vertical de-collision: radii alone cannot clear every count
  // (same-height neighbours on a flat ellipse, e.g. n = 6–7), so
  // push overlapping nodes apart until every pair is separated by
  // the gap. Moves are downward only — the canvas grows below —
  // except a node above the centre, which moves up when the space
  // above it is proven free, and below the centre otherwise.
  // Every move strictly increases the moved rect's top (or lands in
  // verified-free space), so the pass terminates.
  for (var pass = 0; pass < 200; pass++) {
    var moved = false;
    for (var i = 0; i < n; i++) {
      if (overlaps(rects[i], centreRect)) {
        final shift = math.min(rects[i].bottom, centreRect.bottom) -
            math.max(rects[i].top, centreRect.top) +
            gap;
        if (rects[i].center.dy < centre.dy) {
          final up = Rect.fromLTWH(
              rects[i].left, rects[i].top - shift, chipW, nodeHeights[i]);
          if (up.top >= 0 && !overlapsAny(up, except: i)) {
            rects[i] = up;
          } else {
            rects[i] = Rect.fromLTWH(
                rects[i].left, centreRect.bottom + gap, chipW, nodeHeights[i]);
          }
        } else {
          rects[i] = Rect.fromLTWH(
              rects[i].left, centreRect.bottom + gap, chipW, nodeHeights[i]);
        }
        moved = true;
        continue;
      }
      for (var j = 0; j < n; j++) {
        if (j == i || !overlaps(rects[i], rects[j])) continue;
        // Move the lower rect down past the upper one.
        final lower = rects[i].top >= rects[j].top ? i : j;
        final upper = lower == i ? j : i;
        final shift = math.min(rects[lower].bottom, rects[upper].bottom) -
            math.max(rects[lower].top, rects[upper].top) +
            gap;
        rects[lower] = Rect.fromLTWH(rects[lower].left,
            rects[lower].top + shift, chipW, nodeHeights[lower]);
        moved = true;
      }
    }
    if (!moved) break;
  }
  var maxBottom = centreRect.bottom;
  for (final r in rects) {
    if (r.bottom > maxBottom) maxBottom = r.bottom;
  }
  if (maxBottom + 12 > height) height = maxBottom + 12;
  return KnowledgeMapLayout(
    height: height,
    centreRect: centreRect,
    nodeRects: rects,
  );
}

class _MapCanvas extends StatelessWidget {
  final String centreLabel;
  final List<KnowledgeMapNode> nodes;
  final List<KnowledgeMapEdge> edges;
  final String? focusedId;
  final ValueChanged<KnowledgeMapNode> onNodeTap;
  final ValueChanged<String> onFocus;

  const _MapCanvas({
    required this.centreLabel,
    required this.nodes,
    required this.edges,
    required this.focusedId,
    required this.onNodeTap,
    required this.onFocus,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final focused = focusedId;
    final related = <String>{};
    if (focused != null) {
      related.add(focused);
      for (final e in edges) {
        if (e.from == focused) related.add(e.to);
        if (e.to == focused) related.add(e.from);
      }
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width =
            constraints.hasBoundedWidth ? constraints.maxWidth : 358.0;
        final scaler = MediaQuery.textScalerOf(context);
        // Measure each chip's real height (text + padding + 2px
        // border) under the ambient text scaler, so the layout math
        // uses the sizes the chips actually render at — including
        // 200% text, where every chip is two lines tall.
        double measure(String label, TextStyle style, double contentWidth,
            double verticalPadding) {
          final painter = TextPainter(
            text: TextSpan(text: label, style: style),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
            // 3 lines, not 2 (sweep 2026-11-28): at 200% text the
            // long "আবহাওয়া অধিদপ্তর" chip needs a third line in
            // 100px; at 2 lines it ellipsized mid-word. At 1.0x
            // every label still fits in 2 lines, so heights and
            // the 1.0x goldens are unchanged.
            maxLines: 3,
            ellipsis: '…',
          )..layout(maxWidth: contentWidth);
          return painter.height + verticalPadding + 4;
        }

        final centreHeight = measure(
          centreLabel,
          AppType.bodySmall.copyWith(fontWeight: FontWeight.w700),
          kKnowledgeMapChipWidth - 4 - 24,
          24,
        );
        final nodeHeights = [
          for (final node in nodes)
            measure(
              node.labelBn,
              AppType.chip,
              kKnowledgeMapChipWidth - 4 - 20,
              20,
            ),
        ];
        final layout = layoutKnowledgeMap(
          width: width,
          nodeHeights: nodeHeights,
          centreHeight: centreHeight,
        );
        final centre = layout.centreRect.center;
        final positions = <String, Offset>{};
        for (var i = 0; i < nodes.length; i++) {
          positions[nodes[i].id] = layout.nodeRects[i].center;
        }
        final size = Size(width, layout.height);
        return SizedBox(
          height: layout.height,
          child: Stack(
            children: [
              CustomPaint(
                size: size,
                painter: _MapEdgesPainter(
                  centre: centre,
                  positions: positions,
                  edges: edges,
                  focusedId: focused,
                  colour: AppColors.primaryFor(brightness),
                  faintColour: AppColors.hairlineFor(brightness),
                ),
              ),
              // Centre node.
              Positioned(
                left: layout.centreRect.left,
                top: layout.centreRect.top,
                child: _CentreChip(label: centreLabel),
              ),
              for (var i = 0; i < nodes.length; i++)
                Positioned(
                  left: layout.nodeRects[i].left,
                  top: layout.nodeRects[i].top,
                  child: AnimatedOpacity(
                    duration: AppMotion.expandCollapse,
                    opacity: focused == null || related.contains(nodes[i].id)
                        ? 1.0
                        : 0.3,
                    child: _BranchChip(
                      node: nodes[i],
                      focused: focused == nodes[i].id,
                      onTap: () => onNodeTap(nodes[i]),
                      onLongPress: () => onFocus(nodes[i].id),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _CentreChip extends StatelessWidget {
  final String label;

  const _CentreChip({required this.label});

  @override
  Widget build(BuildContext context) {
    // Centre node: primary fill with white text, on the kit's sharp
    // card surface (2px border + hard offset shadow).
    return SizedBox(
      width: 124,
      child: AppSurface(
        role: SurfaceRole.card,
        color: AppColors.primaryFor(Theme.of(context).brightness),
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s12, vertical: AppSpacing.s12),
        child: Text(
          label,
          textAlign: TextAlign.center,
          // 3 lines (sweep 2026-11-28): matches the measure pass —
          // at 200% text a long label needs the third line instead
          // of ellipsizing mid-word.
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: AppType.bodySmall.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.onAccentFor(Theme.of(context).brightness),
          ),
        ),
      ),
    );
  }
}

class _BranchChip extends StatelessWidget {
  final KnowledgeMapNode node;
  final bool focused;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _BranchChip({
    required this.node,
    required this.focused,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accentFor(brightness);
    // Branch node: the kit's sharp card surface (2px border + hard
    // offset shadow); the border turns accent while focused.
    return SizedBox(
      width: 124,
      child: AppSurface(
        role: SurfaceRole.card,
        color: AppColors.surfaceFor(brightness),
        borderColor: focused ? accent : null,
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s10, vertical: AppSpacing.s10),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Text(
          node.labelBn,
          textAlign: TextAlign.center,
          // 3 lines (sweep 2026-11-28): matches the measure pass —
          // at 200% text the long "আবহাওয়া অধিদপ্তর" chip needs
          // the third line instead of ellipsizing mid-word.
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: AppType.chip
              .copyWith(color: AppColors.inkFor(Theme.of(context).brightness)),
        ),
      ),
    );
  }
}

/// Edges painted with kind-driven line styles, not colour alone:
/// causes solid, influences dashed, happened_in dotted,
/// related_term dash-dot. Focused edges draw in the accent at
/// full strength; unrelated edges fade.
class _MapEdgesPainter extends CustomPainter {
  final Offset centre;
  final Map<String, Offset> positions;
  final List<KnowledgeMapEdge> edges;
  final String? focusedId;
  final Color colour;
  final Color faintColour;

  _MapEdgesPainter({
    required this.centre,
    required this.positions,
    required this.edges,
    required this.focusedId,
    required this.colour,
    required this.faintColour,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final edge in edges) {
      final to = positions[edge.to];
      if (to == null) continue;
      final isFocused =
          focusedId == null || edge.from == focusedId || edge.to == focusedId;
      final paint = Paint()
        ..color = isFocused ? colour : faintColour
        ..strokeWidth = isFocused ? 2 : 1.5
        ..style = PaintingStyle.stroke;
      _drawStyledLine(canvas, centre, to, edge.kind, paint);
    }
  }

  void _drawStyledLine(
      Canvas canvas, Offset a, Offset b, String kind, Paint paint) {
    final path = Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy);
    final metrics = path.computeMetrics().first;
    final total = metrics.length;
    List<double> pattern;
    switch (kind) {
      case 'causes':
        pattern = const [];
      case 'influences':
        pattern = const [8, 6];
      case 'happened_in':
        pattern = const [2, 5];
      case 'related_term':
        pattern = const [10, 4, 2, 4];
      default:
        pattern = const [];
    }
    if (pattern.isEmpty) {
      canvas.drawPath(path, paint);
      return;
    }
    var distance = 0.0;
    var i = 0;
    var draw = true;
    while (distance < total) {
      final len = pattern[i % pattern.length];
      final end = (distance + len).clamp(0.0, total);
      if (draw && end > distance) {
        final segment =
            metrics.extractPath(distance, end, startWithMoveTo: true);
        canvas.drawPath(segment, paint);
      }
      distance = end;
      i++;
      draw = !draw;
    }
  }

  @override
  bool shouldRepaint(covariant _MapEdgesPainter old) =>
      old.centre != centre ||
      old.positions != positions ||
      old.edges != edges ||
      old.focusedId != focusedId;
}

/// List view of the same nodes (map/list toggle): label, kind,
/// one-sentence explanation, tap for the bottom sheet.
class _NodeListView extends StatelessWidget {
  final List<KnowledgeMapNode> nodes;
  final List<KnowledgeMapEdge> edges;
  final String? focusedId;
  final ValueChanged<KnowledgeMapNode> onNodeTap;
  final ValueChanged<String> onFocus;

  /// P3 M4 presentation density: compact tightens row padding.
  final String density;

  const _NodeListView({
    required this.nodes,
    required this.edges,
    required this.focusedId,
    required this.onNodeTap,
    required this.onFocus,
    this.density = 'comfortable',
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Column(
      children: [
        for (var i = 0; i < nodes.length; i++)
          Builder(builder: (context) {
            final node = nodes[i];
            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => onNodeTap(node),
                child: Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.symmetric(
                          vertical: density == 'compact'
                              ? AppSpacing.s6
                              : AppSpacing.s12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 28,
                            child: Text(
                              '${i + 1}',
                              style: AppType.numerical.copyWith(
                                  color: AppColors.accentFor(brightness)),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.s12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  node.labelBn,
                                  style: AppType.bodyStrong.copyWith(
                                    color: AppColors.inkFor(
                                        Theme.of(context).brightness),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (node.detailBn != null &&
                                    node.detailBn!.trim().isNotEmpty) ...[
                                  const SizedBox(height: AppSpacing.s2),
                                  Text(
                                    node.detailBn!,
                                    style: AppType.caption.copyWith(
                                      color: AppColors.secondaryFor(brightness),
                                    ),
                                  ),
                                ],
                                Text(
                                  'ধরন: ${_kindBn(node.kind)}',
                                  style: AppType.caption.copyWith(
                                    color: AppColors.secondaryFor(brightness),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              focusedId == node.id
                                  ? Icons.center_focus_strong
                                  : Icons.center_focus_weak_outlined,
                            ),
                            tooltip: 'ফোকাস করুন',
                            onPressed: () => onFocus(node.id),
                          ),
                        ],
                      ),
                    ),
                    Divider(
                      height: 1,
                      color: AppColors.hairlineFor(brightness),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}

/// Bengali label for a knowledge-node kind (raw kind strings are
/// data, never reader-facing copy).
String _kindBn(String kind) => switch (kind) {
      'fact' => 'তথ্য',
      'institution' => 'প্রতিষ্ঠান',
      'term' => 'পরিভাষা',
      'concept' => 'ধারণা',
      'person' => 'ব্যক্তি',
      'place' => 'স্থান',
      'cause' => 'কারণ',
      'effect' => 'প্রভাব',
      'sample' => 'নমুনা',
      _ => 'বিষয়',
    };

/// A section label in token type.
class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s8),
      child: Text(
        text,
        style: AppType.label.copyWith(
          color: AppColors.inkFor(Theme.of(context).brightness),
        ),
      ),
    );
  }
}

/// Legend: each edge kind with its line sample (style, not colour).
class _EdgeLegend extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const items = [
      ('কারণ', 'causes'),
      ('প্রভাব ফেলে', 'influences'),
      ('ঘটেছে', 'happened_in'),
      ('সম্পর্কিত শব্দ', 'related_term'),
    ];
    return Wrap(
      spacing: AppSpacing.s16,
      runSpacing: AppSpacing.s8,
      children: [
        for (final (label, kind) in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomPaint(
                size: const Size(28, 8),
                painter: _EdgeSamplePainter(
                  kind: kind,
                  colour: AppColors.primaryFor(Theme.of(context).brightness),
                ),
              ),
              const SizedBox(width: AppSpacing.s6),
              Text(label,
                  style: AppType.caption.copyWith(
                      color: AppColors.secondaryFor(
                          Theme.of(context).brightness))),
            ],
          ),
      ],
    );
  }
}

class _EdgeSamplePainter extends CustomPainter {
  final String kind;
  final Color colour;

  _EdgeSamplePainter({required this.kind, required this.colour});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = colour
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final a = Offset(0, size.height / 2);
    final b = Offset(size.width, size.height / 2);
    final path = Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy);
    List<double> pattern;
    switch (kind) {
      case 'causes':
        pattern = const [];
      case 'influences':
        pattern = const [8, 6];
      case 'happened_in':
        pattern = const [2, 5];
      case 'related_term':
        pattern = const [10, 4, 2, 4];
      default:
        pattern = const [];
    }
    if (pattern.isEmpty) {
      canvas.drawPath(path, paint);
      return;
    }
    final metrics = path.computeMetrics().first;
    var distance = 0.0;
    var i = 0;
    var draw = true;
    while (distance < metrics.length) {
      final len = pattern[i % pattern.length];
      final end = (distance + len).clamp(0.0, metrics.length);
      if (draw && end > distance) {
        canvas.drawPath(
            metrics.extractPath(distance, end, startWithMoveTo: true), paint);
      }
      distance = end;
      i++;
      draw = !draw;
    }
  }

  @override
  bool shouldRepaint(covariant _EdgeSamplePainter old) =>
      old.kind != kind || old.colour != colour;
}

/// "Learn the connection" (§2): trace the path through the
/// prompt's nodes in order; a wrong tap restarts the trace; the
/// full path reveals the explanation + source.
class _ConnectionPromptCard extends StatelessWidget {
  final ConnectionPrompt prompt;
  final List<KnowledgeMapNode> nodes;
  final List<String> tapped;
  final bool revealed;
  final ValueChanged<String> onNodeTap;
  final VoidCallback onReset;

  const _ConnectionPromptCard({
    required this.prompt,
    required this.nodes,
    required this.tapped,
    required this.revealed,
    required this.onNodeTap,
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final byId = {for (final n in nodes) n.id: n};
    final pathNodes = prompt.pathNodeIds
        .map((id) => byId[id])
        .whereType<KnowledgeMapNode>()
        .toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s12),
      child: NirjasBlock(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              prompt.questionBn,
              style: AppType.bodyStrong.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness),
                  fontWeight: FontWeight.w700,
                  height: 1.65),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              pathNodes.isEmpty
                  ? 'এই প্রশ্নের পথের নোডগুলো এই মানচিত্রে নেই।'
                  : 'সঠিক ক্রমে নোডগুলোতে ট্যাপ করুন। ভুল নোডে ট্যাপ করলে আবার শুরু হবে।',
              style: AppType.caption.copyWith(
                color: AppColors.secondaryFor(brightness),
              ),
            ),
            if (pathNodes.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s10),
              Wrap(
                spacing: AppSpacing.s8,
                runSpacing: AppSpacing.s8,
                children: [
                  for (var i = 0; i < pathNodes.length; i++)
                    _PromptNodeChip(
                      label: pathNodes[i].labelBn,
                      state: i < tapped.length
                          ? _PromptNodeState.done
                          : (i == tapped.length
                              ? _PromptNodeState.next
                              : _PromptNodeState.todo),
                      onTap: () => onNodeTap(pathNodes[i].id),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                '${tapped.length}/${pathNodes.length} ধাপ সম্পূর্ণ',
                style: AppType.caption.copyWith(
                    color:
                        AppColors.secondaryFor(Theme.of(context).brightness)),
              ),
            ],
            if (revealed) ...[
              const SizedBox(height: AppSpacing.s10),
              Text(
                prompt.explanationBn,
                style: AppType.bodySmall.copyWith(
                    color: AppColors.inkFor(Theme.of(context).brightness),
                    height: 1.7),
              ),
              if (prompt.sourceName != null) ...[
                const SizedBox(height: AppSpacing.s6),
                Text(
                  'উৎস: ${prompt.sourceName}',
                  style: AppType.caption.copyWith(
                    color: AppColors.secondaryFor(brightness),
                  ),
                ),
              ],
              Align(
                alignment: Alignment.centerRight,
                child: NirjasButton(
                  label: 'আবার চেষ্টা করুন',
                  variant: NirjasButtonVariant.quiet,
                  onPressed: onReset,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum _PromptNodeState { done, next, todo }

class _PromptNodeChip extends StatelessWidget {
  final String label;
  final _PromptNodeState state;
  final VoidCallback onTap;

  const _PromptNodeChip({
    required this.label,
    required this.state,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final done = state == _PromptNodeState.done;
    final next = state == _PromptNodeState.next;
    return NirjasChip(
      label: done ? '✓ $label' : (next ? '› $label' : label),
      selected: done,
      onSelected: (_) => onTap(),
    );
  }
}

class DataStatsScreen extends StatelessWidget {
  final Edition edition;
  final Story story;
  final AppState state;

  const DataStatsScreen({
    super.key,
    required this.edition,
    required this.story,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final lang = state.lang;
    final layout = buildStoryLayout(story, lang);
    final chart = layout.chart;
    final keyFacts = story.keyFactsIn(lang);
    // Sweep 2026-11-28: at 200% text the flex 3/2 value column is
    // ~135px wide, so a word like "Rohingya" breaks mid-word.
    // Above 1.3x the row stacks — label above, value below at full
    // width — so values wrap at word boundaries. At 1.0x the side-
    // by-side row (and the goldens) are unchanged.
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return Scaffold(
      appBar: const NirjasAppBar(title: 'তথ্য ও পরিসংখ্যান'),
      body: SafeArea(
        top: false,
        bottom: true,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            Text(story.headlineIn(lang),
                style: AppType.displayM.copyWith(
                    color: AppColors.inkFor(Theme.of(context).brightness))),
            const SizedBox(height: AppSpacing.s16),
            const _SectionLabel('এই খবরের সংখ্যা'),
            if (keyFacts.isEmpty)
              Text(
                'এই খবরে তুলনাযোগ্য সংখ্যা নেই।',
                style: AppType.bodySmall.copyWith(
                    color: AppColors.inkFor(Theme.of(context).brightness),
                    height: 1.65),
              )
            else
              for (final fact in keyFacts)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                  // Root fix for the Data Stats overflow (98px right
                  // @1.0x, 540px @2.0x in the 390px harness): the value
                  // was a bare Row child, so it laid out on one line at
                  // its full intrinsic width and squeezed the label to
                  // a letter-wide column. Both sides are now bounded
                  // and wrap; long sentence-values wrap instead of
                  // running off the right edge. At large text the row
                  // stacks instead (sweep 2026-11-28): the narrow
                  // value column broke words mid-word at 200%.
                  child: largeText
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(fact.label,
                                style: AppType.bodySmall.copyWith(
                                    color: AppColors.inkFor(
                                        Theme.of(context).brightness))),
                            const SizedBox(height: AppSpacing.s2),
                            Text(
                              fact.value,
                              style: AppType.bodyStrong.copyWith(
                                  color: AppColors.inkFor(
                                      Theme.of(context).brightness),
                                  fontWeight: FontWeight.w700),
                            ),
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 3,
                              child: Text(fact.label,
                                  style: AppType.bodySmall.copyWith(
                                      color: AppColors.inkFor(
                                          Theme.of(context).brightness))),
                            ),
                            const SizedBox(width: AppSpacing.s12),
                            Expanded(
                              flex: 2,
                              child: Text(
                                fact.value,
                                textAlign: TextAlign.right,
                                style: AppType.bodyStrong.copyWith(
                                    color: AppColors.inkFor(
                                        Theme.of(context).brightness),
                                    fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                ),
            const SizedBox(height: AppSpacing.s16),
            if (chart != null) ...[
              const _SectionLabel('তুলনামূলক চিত্র'),
              _SimpleBarChart(chart: chart, lang: lang),
              const SizedBox(height: AppSpacing.s16),
            ],
            if (story.chart != null) ...[
              NirjasBlock(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      story.chart!.titleBn.isNotEmpty
                          ? story.chart!.titleBn
                          : (story.chart!.titleEn ?? ''),
                      style: AppType.bodyStrong.copyWith(
                        color: AppColors.inkFor(Theme.of(context).brightness),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s10),
                    _RealChartBars(chart: story.chart!, lang: lang),
                    const SizedBox(height: AppSpacing.s8),
                    SampleNote(
                      'উৎস: ${story.chart!.sourceName ?? ''}${story.chart!.unit.isNotEmpty ? ', একক: ${story.chart!.unit}' : ''}। যাচাই করা ধারা, বোর্ডের নমুনা নয়।',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
            ],
            if (story.chart == null) ...[
              NirjasBlock(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'জনসংখ্যা (নমুনা ধারা)',
                            style: AppType.bodyStrong.copyWith(
                              color: AppColors.inkFor(
                                  Theme.of(context).brightness),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SampleBadge(),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s10),
                    const _SampleBars(
                      entries: [
                        ('২০১৯', 16.5),
                        ('২০২০', 16.6),
                        ('২০২১', 16.8),
                        ('২০২২', 16.9),
                        ('২০২৩', 17.0),
                        ('২০২৪', 17.1),
                      ],
                      maxValue: 17.1,
                      unit: 'কোটি',
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    const SampleNote(
                        'উৎস: BBS (বোর্ড অনুযায়ী)। সর্বশেষ তথ্য ২০২৫ সালের। যাচাই করা ধারা এলে এই নমুনা বদলে যাবে।'),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              NirjasBlock(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'মূল্যস্ফীতি (নমুনা ধারা)',
                            style: AppType.bodyStrong.copyWith(
                              color: AppColors.inkFor(
                                  Theme.of(context).brightness),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SampleBadge(),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s10),
                    const _SampleBars(
                      entries: [
                        ('২০২২', 9.2),
                        ('২০২৩', 9.0),
                        ('২০২৪', 8.5),
                      ],
                      maxValue: 10,
                      unit: '%',
                    ),
                    const SampleNote(
                        'বোর্ডের নমুনা মান, যাচাই করা ধারা এলে বদলে যাবে।'),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SimpleBarChart extends StatelessWidget {
  final ChartData chart;
  final String lang;

  const _SimpleBarChart({required this.chart, required this.lang});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final max =
        chart.bars.map((b) => b.value).fold<double>(0, (a, b) => b > a ? b : a);
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(chart.title,
              style: TextStyle(
                  color: AppColors.inkFor(Theme.of(context).brightness),
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: AppSpacing.s12),
          for (final bar in chart.bars)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s8),
              child: Row(
                children: [
                  SizedBox(
                    width: 90,
                    child: Text(bar.label,
                        style: AppType.caption.copyWith(
                            color: AppColors.secondaryFor(
                                Theme.of(context).brightness)),
                        overflow: TextOverflow.ellipsis),
                  ),
                  Expanded(
                    child: Container(
                      height: 18,
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor:
                            max > 0 ? (bar.value / max).clamp(0.05, 1.0) : 0.05,
                        child: Container(
                          color: AppColors.primaryFor(brightness),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s8),
                  Text(
                    storyDigits(bar.display, lang),
                    style: AppType.chip.copyWith(
                        color: AppColors.inkFor(Theme.of(context).brightness)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Bars for a verified `StoryChart` series, values exactly as the
/// source published them; no sample badge, the source is shown above.
class _RealChartBars extends StatelessWidget {
  final StoryChart chart;
  final String lang;

  const _RealChartBars({required this.chart, required this.lang});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final max = chart.series
        .map((p) => p.value)
        .fold<double>(0, (a, b) => b > a ? b : a);
    return Column(
      children: [
        for (final point in chart.series)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.s8),
            child: Row(
              children: [
                SizedBox(
                  width: 90,
                  child: Text(point.label,
                      style: AppType.caption.copyWith(
                          color: AppColors.secondaryFor(
                              Theme.of(context).brightness)),
                      overflow: TextOverflow.ellipsis),
                ),
                Expanded(
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor:
                        max > 0 ? (point.value / max).clamp(0.05, 1.0) : 0.05,
                    child: Container(
                      height: 18,
                      color: AppColors.primaryFor(brightness),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                Text(
                  point.display.isNotEmpty ? point.display : '${point.value}',
                  style: AppType.chip.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _SampleBars extends StatelessWidget {
  final List<(String, double)> entries;
  final double maxValue;
  final String unit;

  const _SampleBars({
    required this.entries,
    required this.maxValue,
    required this.unit,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Column(
      children: [
        for (final (label, value) in entries)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.s8),
            child: Row(
              children: [
                SizedBox(
                  width: 56,
                  child: Text(label,
                      style: AppType.caption.copyWith(
                          color: AppColors.secondaryFor(
                              Theme.of(context).brightness))),
                ),
                Expanded(
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: (value / maxValue).clamp(0.05, 1.0),
                    child: Container(
                      height: 18,
                      color: AppColors.primaryFor(brightness),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                Text(
                  '$value $unit',
                  style: AppType.chip.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Knowledge presentation props from a profile (P3 M4 LIMITED):
/// first view + density. Defaults are the shipped index-first,
/// comfortable presentation.
({String defaultView, String density}) knowledgePresentationProps(
    UiProfile profile) {
  final node = profile
      .screen('knowledge')
      ?.root
      .children
      .where((n) => n.type == 'knowledge.presentation')
      .firstOrNull;
  final view = node?.props['defaultView']?.toString();
  final density = node?.props['density']?.toString();
  return (
    defaultView: view == 'canvas' ? 'canvas' : 'index',
    density: density == 'compact' ? 'compact' : 'comfortable',
  );
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}

/// Registries for the Knowledge tree (builder preview): the
/// presentation node renders the real index/canvas widgets from
/// the first story with a knowledge map, else labelled sample
/// nodes — the same widgets the real screen uses.
UiEngineRegistries knowledgeSectionRegistries({
  required AppState state,
  bool inert = false,
}) {
  final registries = UiEngineRegistries();
  registerUtilitySections(registries, state: state, inert: inert);
  registries.components.registerAll({
    'knowledge.presentation': (context, ctx) {
      final bn = state.lang == 'bn';
      Story? story;
      Edition? edition;
      for (final e in state.editions) {
        for (final st in e.stories) {
          if (st.knowledgeMap != null && st.knowledgeMap!.nodes.isNotEmpty) {
            story = st;
            edition = e;
            break;
          }
        }
        if (story != null) break;
      }
      final sample = story == null;
      final nodes = sample
          ? [
              for (final (i, label) in [
                'ঘূর্ণিঝড় সতর্কতা',
                'আবহাওয়া অধিদপ্তর',
                'উপকূলীয় জেলা',
                'প্রস্তুতি ও ব্যবস্থাপনা',
              ].indexed)
                KnowledgeMapNode(
                    id: 'sample-$i', labelBn: label, kind: 'sample'),
            ]
          : story.knowledgeMap!.nodes.take(7).toList();
      final edges = sample
          ? const <KnowledgeMapEdge>[]
          : story.knowledgeMap!.edges
              .where((e) =>
                  nodes.any((n) => n.id == e.from) &&
                  nodes.any((n) => n.id == e.to))
              .toList();
      final view = ctx.prop<String>('defaultView') ?? 'index';
      final density = ctx.prop<String>('density') ?? 'comfortable';
      final brightness = Theme.of(context).brightness;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sample)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s8),
              child: Text(
                bn
                    ? 'নমুনা নোড — আসল জ্ঞান মানচিত্র লোড হলে এখানে দেখা যাবে।'
                    : 'Sample nodes — a real knowledge map appears here once loaded.',
                style: AppType.caption
                    .copyWith(color: AppColors.secondaryFor(brightness)),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s8),
              child: Text(
                story.headlineIn(state.lang),
                style: AppType.bodyStrong
                    .copyWith(color: AppColors.inkFor(brightness)),
              ),
            ),
          if (view == 'canvas')
            _MapCanvas(
              centreLabel: story?.category.isNotEmpty == true
                  ? story!.category
                  : 'বাংলাদেশ',
              nodes: nodes,
              edges: edges,
              focusedId: null,
              onNodeTap: (_) {},
              onFocus: (_) {},
            )
          else
            _NodeListView(
              nodes: nodes,
              edges: edges,
              focusedId: null,
              onNodeTap: (_) {},
              onFocus: (_) {},
              density: density,
            ),
          // Keep the edition reference live for future linking.
          if (edition != null) const SizedBox.shrink(),
        ],
      );
    },
  });
  return registries;
}
