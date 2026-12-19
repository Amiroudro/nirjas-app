/// ONE cross-edition link index for the whole app (Rudro 2026-11-26
/// 23:23: 'Make our app linked so it will be amazing').
///
/// The synonym linking is one part of this single system. Built once
/// at load time from the editions already in memory — offline, from
/// the bundle, no new packages, no network. One index serves every
/// screen: words, stories, people, places/institutions, topics and
/// timeline events. NEVER a dead link: every lookup returns null
/// when its target does not exist, and callers must then render
/// plain text, never a link.
///
/// What the bundle actually carries (verified 2026-11-26, 26 editions,
/// 367 stories):
/// * Words — [WordIndex]: 519 distinct main headwords (+ 9 that only
///   ever appear as revision words = 528 entries).
/// * Stories — keyed 'YYYY-MM-DD:CA##' (story ids like CA01 repeat
///   across editions, so the date is part of the key). Timeline
///   events already carry links in exactly this form
///   (`linked_story_ids`: '2026-11-19:CA04'); 139 of 817 events link
///   somewhere, 160 carry vocabulary.
/// * Topics — [Story.category], 7 values (Economy & Banking 145,
///   Bangladesh 67, World 47, Politics 31, Editorial & Opinion 31,
///   Jobs & Education 24, Technology 22).
/// * People — timeline events' `people` lists (proper names) plus
///   names parsed out of [Story.keyPeople] (a free-text string:
///   'Name, role; Name, role; …' — the name is the text before the
///   first comma of each ';' segment).
/// * Places — timeline events' `places` lists.
/// * Institutions / concepts — knowledge-map node labels (142 maps;
///   kinds institution 259, concept 601, cause 52, effect 38,
///   vocabulary 42). A node's label is matched across stories, so a
///   node links to the other stories that carry the same node.
/// * Vocabulary nodes — 42; their English word sits in `label_bn`
///   in the data (label_en/label_bn look swapped for these nodes),
///   so [wordForNode] tries both labels. 14 of the 42 resolve to a
///   real headword (e.g. 'anarchy', 'bridge', 'redress').
///
/// Lists come back newest edition first. A repeated headword or a
/// repeated story id resolves to its most recent edition.
library;

import '../models.dart';
import 'word_index.dart';

/// One story with the edition it belongs to (its detail page needs
/// both — the same story id exists in many editions).
class StoryRef {
  final Edition edition;
  final Story story;

  const StoryRef({required this.edition, required this.story});

  /// Cross-edition key, the same form timeline events use.
  String get key => '${edition.date}:${story.id}';
}

class LinkIndex {
  final WordIndex words;

  final Map<String, StoryRef> _storiesByKey;
  final Map<String, List<StoryRef>> _byCategory;
  final Map<String, List<StoryRef>> _byPerson;
  final Map<String, List<StoryRef>> _byPlace;
  final Map<String, List<StoryRef>> _byNodeLabel;
  final Map<String, List<StoryRef>> _byKeyword;

  LinkIndex._(
    this.words,
    this._storiesByKey,
    this._byCategory,
    this._byPerson,
    this._byPlace,
    this._byNodeLabel,
    this._byKeyword,
  );

  factory LinkIndex.fromEditions(List<Edition> editions) {
    final sorted = [...editions]
      ..sort((a, b) => b.date.compareTo(a.date));
    final byKey = <String, StoryRef>{};
    final byCategory = <String, List<StoryRef>>{};
    final byPerson = <String, List<StoryRef>>{};
    final byPlace = <String, List<StoryRef>>{};
    final byNodeLabel = <String, List<StoryRef>>{};
    final byKeyword = <String, List<StoryRef>>{};

    void addTo(Map<String, List<StoryRef>> map, String raw, StoryRef ref) {
      final key = raw.trim().toLowerCase();
      if (key.isEmpty) return;
      final list = map.putIfAbsent(key, () => <StoryRef>[]);
      if (list.any((r) => r.key == ref.key)) return;
      list.add(ref);
    }

    for (final edition in sorted) {
      for (final story in edition.stories) {
        final ref = StoryRef(edition: edition, story: story);
        byKey.putIfAbsent(ref.key, () => ref);
        addTo(byCategory, story.category, ref);
        for (final keyword in story.keywords) {
          addTo(byKeyword, keyword, ref);
        }
        for (final person in peopleOf(story)) {
          addTo(byPerson, person, ref);
        }
        for (final event in story.timeline) {
          for (final person in event.people) {
            addTo(byPerson, person, ref);
          }
          for (final place in event.places) {
            addTo(byPlace, place, ref);
          }
        }
        final km = story.knowledgeMap;
        if (km != null) {
          for (final node in km.nodes) {
            if (node.labelEn != null) addTo(byNodeLabel, node.labelEn!, ref);
            addTo(byNodeLabel, node.labelBn, ref);
          }
        }
      }
    }
    return LinkIndex._(
      WordIndex.fromEditions(editions),
      byKey,
      byCategory,
      byPerson,
      byPlace,
      byNodeLabel,
      byKeyword,
    );
  }

  /// People named by a story: timeline events' `people` plus names
  /// parsed from the free-text [Story.keyPeople] ('Name, role;
  /// Name, role; …'). Public so the story page can show the same
  /// names as chips that the index resolves.
  static List<String> peopleOf(Story story) {
    final out = <String>[];
    final raw = story.keyPeople;
    if (raw != null) {
      for (final segment in raw.split(';')) {
        final name = segment.split(',').first.trim();
        if (name.isNotEmpty) out.add(name);
      }
    }
    return out;
  }

  /// Story by cross-edition key ('2026-11-19:CA04'), or null.
  StoryRef? storyForKey(String key) {
    final parts = key.trim().split(':');
    if (parts.length != 2) return null;
    return _storiesByKey['${parts[0].trim()}:${parts[1].trim()}'];
  }

  /// Story by id within one edition, or null.
  StoryRef? storyInEdition(Edition edition, String storyId) =>
      _storiesByKey['${edition.date}:${storyId.trim()}'];

  /// All stories in a topic ([Story.category]), newest first.
  List<StoryRef> storiesForCategory(String category) {
    final key = category.trim().toLowerCase();
    if (key.isEmpty) return const [];
    return List.unmodifiable(_byCategory[key] ?? const []);
  }

  /// Stories carrying a search/grouping keyword (story.keywords),
  /// newest first. The timeline's 'related stories' and topic taps
  /// share this with [storiesForCategory].
  List<StoryRef> storiesForKeyword(String keyword) {
    final key = keyword.trim().toLowerCase();
    if (key.isEmpty) return const [];
    return List.unmodifiable(_byKeyword[key] ?? const []);
  }

  /// Stories naming a person (timeline `people` or `key_people`).
  List<StoryRef> storiesForPerson(String name) {
    final key = name.trim().toLowerCase();
    if (key.isEmpty) return const [];
    return List.unmodifiable(_byPerson[key] ?? const []);
  }

  /// Stories naming a place (timeline `places`).
  List<StoryRef> storiesForPlace(String place) {
    final key = place.trim().toLowerCase();
    if (key.isEmpty) return const [];
    return List.unmodifiable(_byPlace[key] ?? const []);
  }

  /// Stories carrying a knowledge-map node with the same label as
  /// [node] (any kind), newest first, excluding [exclude] (usually
  /// the story the node belongs to — a node never links to its own
  /// story). Empty when no other story carries the label: the caller
  /// must then show plain text, never a link.
  List<StoryRef> storiesForNode(KnowledgeMapNode node, {StoryRef? exclude}) {
    final out = <StoryRef>[];
    final seen = <String>{};
    for (final label in [node.labelEn, node.labelBn]) {
      if (label == null) continue;
      final key = label.trim().toLowerCase();
      if (key.isEmpty) continue;
      for (final ref in _byNodeLabel[key] ?? const <StoryRef>[]) {
        if (exclude != null && ref.key == exclude.key) continue;
        if (seen.add(ref.key)) out.add(ref);
      }
    }
    return out;
  }

  /// The word a knowledge-map node points at, for kind 'vocabulary'
  /// nodes whose label is a headword. Tries `label_en` first, then
  /// `label_bn` — the data swaps them for vocabulary nodes (the
  /// English word sits in `label_bn`). Null when the label is no
  /// headword anywhere: never a dead link.
  WordIndexEntry? wordForNode(KnowledgeMapNode node) {
    for (final label in [node.labelEn, node.labelBn]) {
      if (label == null) continue;
      final entry = words.lookup(label);
      if (entry != null) return entry;
    }
    return null;
  }

  int get storyCount => _storiesByKey.length;
  int get topicCount => _byCategory.length;
  int get personCount => _byPerson.length;
  int get placeCount => _byPlace.length;
}
