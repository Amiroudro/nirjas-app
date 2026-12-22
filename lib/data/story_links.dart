part of '../models.dart';

/// A derived reading layer. Never mutate the edition or its evidence.
class _StoryLinks {
  final Story s;
  _StoryLinks(this.s);
  late final references = ref.ReferenceIndex(
      [s.headline, s.bn?.headline, s.summary, s.bn?.summary],
      hints: s._hints);
  final prompts = <ConnectionPrompt>[];
  late final KnowledgeMap? map = _buildMap();
  KnowledgeMap? _buildMap() {
    if (s._map?.nodes.isNotEmpty == true) return s._map;
    final nodes = <KnowledgeMapNode>[], edges = <KnowledgeMapEdge>[];
    for (final t in references.matched) {
      final sides = ref.pair(t);
      final ids = <String>[];
      for (final side in sides) {
        final src = ref.source(side['src']);
        final id = '${t['id']}-${ids.length}';
        ids.add(id);
        nodes.add(KnowledgeMapNode(
            id: id,
            labelBn: side['bn'],
            labelEn: side['en'],
            kind: 'concept',
            detailBn: (side['facts'] as List).join(' '),
            sourceName: src.first,
            sourceUrl: src.last));
      }
      final left = sides.first, right = sides.last;
      edges.add(
          KnowledgeMapEdge(from: ids.first, to: ids.last, labelBn: 'তুলনা'));
      prompts.add(ConnectionPrompt(
          questionBn: "${left['bn']} ও ${right['bn']} কীভাবে আলাদা?",
          pathNodeIds: ids,
          explanationBn:
              "${left['bn']} — ${left['facts'][0]} ${right['bn']} — ${right['facts'][0]}\n${t['contrast']}",
          sourceName:
              sides.map((x) => ref.source(x['src']).first).toSet().join(' · '),
          sourceUrl: left['src'] == right['src']
              ? ref.source(left['src']).last
              : null));
    }
    if (nodes.isEmpty) return s._map;
    // Only add an institution as an actor when the article names it.
    for (final t in references.matched) {
      final entity = ref.entities[t['entity']];
      if (entity == null || t['entity'] == 'ganges') continue;
      final names = <String>[
        entity['en'],
        entity['bn'],
        ...List<String>.from(entity['aliases'])
      ];
      if (!names.any(references.mentions)) continue;
      final src = ref.source(entity['src']);
      nodes.add(KnowledgeMapNode(
          id: 'org-${t['entity']}',
          labelEn: entity['en'],
          labelBn: entity['bn'],
          kind: 'institution',
          detailBn: entity['roleBn'],
          sourceName: src.first,
          sourceUrl: src.last));
      edges.add(KnowledgeMapEdge(
          from: nodes.last.id,
          to: '${t['id']}-0',
          labelBn: 'সংশ্লিষ্ট প্রতিষ্ঠান'));
      break;
    }
    return KnowledgeMap(nodes: nodes, edges: edges);
  }

  late final List<TimelineEvent> timeline = _buildTimeline();
  List<TimelineEvent> _buildTimeline() {
    if (s._timeline.isNotEmpty || s.sources.isEmpty) return s._timeline;
    final source = s.sources.first;
    final date = s.articleDate ?? source.date;
    if (date == null ||
        DateTime.tryParse(date) == null ||
        source.publication.isEmpty) {
      return const [];
    }
    final result = <TimelineEvent>[];
    final seen = <String>{};
    for (final t in references.matched) {
      for (final event in (t['events'] as List).cast<ref.RowData>()) {
        final key = event['src'] as String;
        if (key == 'rooppur' &&
            !references.mentions('Rooppur') &&
            !references.mentions('রূপপুর')) {
          continue;
        }
        if (key == 'loss' &&
            !references.mentions('loss and damage') &&
            !references.mentions('ক্ষয়ক্ষতি') &&
            !references.mentions('COP27')) {
          continue;
        }
        final when = event['date'] as String;
        if (when.compareTo(date) >= 0 || !seen.add('$when:$key')) continue;
        final src = ref.source(key);
        result.add(TimelineEvent(
            date: when,
            titleBn: "পটভূমি · ${event['bn']}",
            titleEn: "Background · ${event['en']}",
            sourceName: src.first,
            sourceUrl: src.last,
            category: s.category));
      }
    }
    if (result.isEmpty) return const [];
    result.sort((a, b) => a.date.compareTo(b.date));
    result.add(TimelineEvent(
        date: date,
        titleBn: 'প্রকাশ · ${s.bn?.headline ?? s.headline}',
        titleEn: 'Published · ${s.headline}',
        sourceName: source.publication,
        sourceUrl: source.url,
        category: s.category));
    return List.unmodifiable(result);
  }
}
