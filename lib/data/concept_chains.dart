/// Concept Chains (Rudro, 2026-11-27) + Bridge Questions (01:01).
///
/// A Concept Chain lives on a story page: a vertical path of 2-4 static
/// concepts, foundational first, most specific last. Each node has a
/// short explainer, 2-3 verified facts, a syllabus topic + marks
/// bucket, a source, and a 2-question quiz. Bridge Questions are the
/// advanced unlock: 2-step MCQs whose every option is a PAIR of
/// statements (one about each of two chain nodes), so the correct
/// option is only findable by checking BOTH links at once.
///
/// Curated chains have priority. Matched reference pairs supply sourced
/// nodes and drills offline. The edition-based builder remains the fallback.
///
/// Models live HERE, not in `lib/models.dart` (another builder owns
/// that file; the coordinator wires this section into the story page).
library;

import 'dart:math';

import 'reference_index.dart' as ref;

import '../models.dart';
import 'link_index.dart';
import 'quiz_option_validity.dart';

/// The unverified marker, shared with the learning-module UI.
const conceptChainUnverifiedMarker = 'যাচাই করা যায়নি';

/// One verified fact on a chain node.
class ConceptFact {
  final String text;
  final String? sourceName;
  final String? sourceUrl;

  const ConceptFact({required this.text, this.sourceName, this.sourceUrl});

  factory ConceptFact.fromJson(Map<String, dynamic> json) => ConceptFact(
        text: json['text'] as String? ?? '',
        sourceName: json['source_name'] as String?,
        sourceUrl: json['source_url'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'text': text,
        if (sourceName != null) 'source_name': sourceName,
        if (sourceUrl != null) 'source_url': sourceUrl,
      };
}

/// One static concept in a chain.
class ConceptNode {
  final String id;
  final String nameEn;
  final String nameBn;
  final String summary;
  final List<ConceptFact> facts;
  final String syllabusTopic;
  final String marksBucket;
  final String sourceName;
  final String? sourceUrl;

  /// True only when the concept could not be verified — the UI then
  /// shows the unverified marker and no facts. The generic builder
  /// never emits such a node (it drops the chain instead); the flag
  /// exists so curated/hand data can mark one honestly.
  final bool unverified;

  /// Label of the knowledge-map node this concept came from, when it
  /// has one — the app-wide link index resolves it to other stories.
  final String? linkedNodeLabel;

  /// Cross-edition story keys ('YYYY-MM-DD:CA##') carrying the same
  /// knowledge-map node. Every key resolves in [LinkIndex].
  final List<String> relatedStoryKeys;

  /// Headwords (main words in some edition) linked to this concept.
  /// Every entry resolves in [LinkIndex.words].
  final List<String> relatedWords;

  const ConceptNode({
    required this.id,
    required this.nameEn,
    required this.nameBn,
    required this.summary,
    this.facts = const [],
    required this.syllabusTopic,
    required this.marksBucket,
    required this.sourceName,
    this.sourceUrl,
    this.unverified = false,
    this.linkedNodeLabel,
    this.relatedStoryKeys = const [],
    this.relatedWords = const [],
  });

  factory ConceptNode.fromJson(Map<String, dynamic> json) => ConceptNode(
        id: json['id'] as String? ?? '',
        nameEn: json['name_en'] as String? ?? '',
        nameBn: json['name_bn'] as String? ?? '',
        summary: json['summary'] as String? ?? '',
        facts: (json['facts'] as List? ?? const [])
            .whereType<Map>()
            .map((m) => ConceptFact.fromJson(
                m is Map<String, dynamic> ? m : Map<String, dynamic>.from(m)))
            .toList(),
        syllabusTopic: json['syllabus_topic'] as String? ?? '',
        marksBucket: json['marks_bucket'] as String? ?? '',
        sourceName: json['source_name'] as String? ?? '',
        sourceUrl: json['source_url'] as String?,
        unverified: json['unverified'] as bool? ?? false,
        linkedNodeLabel: json['linked_node_label'] as String?,
        relatedStoryKeys: (json['related_story_keys'] as List? ?? const [])
            .map((e) => e.toString())
            .toList(),
        relatedWords: (json['related_words'] as List? ?? const [])
            .map((e) => e.toString())
            .toList(),
      );
}

/// One MCQ on a concept node.
class ConceptQuizQuestion {
  final String question;
  final String questionEn;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final String sourceStoryKey;
  final String conceptId;

  const ConceptQuizQuestion({
    required this.question,
    required this.questionEn,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    required this.sourceStoryKey,
    required this.conceptId,
  });

  factory ConceptQuizQuestion.fromJson(Map<String, dynamic> json) =>
      ConceptQuizQuestion(
        question: json['question'] as String? ?? '',
        questionEn: json['question_en'] as String? ?? '',
        options: (json['options'] as List? ?? const [])
            .map((e) => e.toString())
            .toList(),
        correctIndex: json['correct_index'] as int? ?? 0,
        explanation: json['explanation'] as String? ?? '',
        sourceStoryKey: json['source_story_key'] as String? ?? '',
        conceptId: json['concept_id'] as String? ?? '',
      );

  /// Exactly one correct answer: options distinct, index in range.
  bool get isWellFormed =>
      isValidQuizOptions(options, correctIndex) &&
      correctIndex >= 0 &&
      correctIndex < options.length &&
      explanation.trim().isNotEmpty;
}

/// A Bridge Question: a 2-step MCQ whose options are PAIRS of
/// statements, one about each of two chain nodes. The correct pair
/// joins one verified fact from each node; every distractor pair
/// swaps one or both halves for a real fact from another story, so
/// exactly one option has both halves true. The explanation cites
/// BOTH facts with their sources.
class BridgeQuestion {
  final String question;
  final String questionEn;
  final List<String> options;
  final int correctIndex;
  final String explanation;

  /// The two chain nodes this question links. Always two DIFFERENT
  /// nodes of the same chain.
  final String nodeIdA;
  final String nodeIdB;
  final String sourceStoryKey;

  const BridgeQuestion({
    required this.question,
    required this.questionEn,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    required this.nodeIdA,
    required this.nodeIdB,
    required this.sourceStoryKey,
  });

  factory BridgeQuestion.fromJson(Map<String, dynamic> json) => BridgeQuestion(
        question: json['question'] as String? ?? '',
        questionEn: json['question_en'] as String? ?? '',
        options: (json['options'] as List? ?? const [])
            .map((e) => e.toString())
            .toList(),
        correctIndex: json['correct_index'] as int? ?? 0,
        explanation: json['explanation'] as String? ?? '',
        nodeIdA: json['node_id_a'] as String? ?? '',
        nodeIdB: json['node_id_b'] as String? ?? '',
        sourceStoryKey: json['source_story_key'] as String? ?? '',
      );

  bool get isWellFormed =>
      isValidQuizOptions(options, correctIndex, expectedCount: 4) &&
      nodeIdA != nodeIdB &&
      nodeIdA.isNotEmpty &&
      nodeIdB.isNotEmpty &&
      explanation.trim().isNotEmpty;
}

/// A whole chain for one story.
class ConceptChain {
  final String storyKey;
  final String editionDate;
  final String storyId;
  final String headline;
  final bool curated;
  final List<ConceptNode> nodes;

  /// Node id -> that node's quiz (2 questions per node).
  final Map<String, List<ConceptQuizQuestion>> quizzes;

  /// Bridge Questions, one per adjacent node pair (0 when the chain
  /// could not support a real 2-step question).
  final List<BridgeQuestion> bridges;

  const ConceptChain({
    required this.storyKey,
    required this.editionDate,
    required this.storyId,
    required this.headline,
    this.curated = false,
    required this.nodes,
    this.quizzes = const {},
    this.bridges = const [],
  });

  factory ConceptChain.fromJson(Map<String, dynamic> json) {
    final rawQuizzes = json['quizzes'];
    final quizzes = <String, List<ConceptQuizQuestion>>{};
    if (rawQuizzes is Map) {
      rawQuizzes.forEach((key, value) {
        if (value is List) {
          quizzes[key.toString()] = value
              .whereType<Map>()
              .map((m) => ConceptQuizQuestion.fromJson(
                  m is Map<String, dynamic> ? m : Map<String, dynamic>.from(m)))
              .toList();
        }
      });
    }
    return ConceptChain(
      storyKey: json['story_key'] as String? ?? '',
      editionDate: json['edition_date'] as String? ?? '',
      storyId: json['story_id'] as String? ?? '',
      headline: json['headline'] as String? ?? '',
      curated: json['curated'] as bool? ?? false,
      nodes: (json['nodes'] as List? ?? const [])
          .whereType<Map>()
          .map((m) => ConceptNode.fromJson(
              m is Map<String, dynamic> ? m : Map<String, dynamic>.from(m)))
          .toList(),
      quizzes: quizzes,
      bridges: (json['bridges'] as List? ?? const [])
          .whereType<Map>()
          .map((m) => BridgeQuestion.fromJson(
              m is Map<String, dynamic> ? m : Map<String, dynamic>.from(m)))
          .toList(),
    );
  }

  int get quizQuestionCount =>
      quizzes.values.fold(0, (sum, qs) => sum + qs.length);

  ConceptNode? nodeById(String id) {
    for (final node in nodes) {
      if (node.id == id) return node;
    }
    return null;
  }
}

/// Builds chains from the bundled editions. Mirrors
/// `engine-v2/concept_chains.py` — keep the two in sync.
class ConceptChainBuilder {
  ConceptChainBuilder._();

  /// Syllabus subject + marks for a story (50th BCS general table;
  /// see `assets/syllabus-weights.json` — viva is 100, never 200;
  /// the 51st BCS is a special medical/dental exam with no general
  /// weights table, so every bucket is labelled 50th BCS).
  /// Approximate on purpose: a story's category is a coarse proxy.
  static const Map<String, (String, String)> _categorySyllabus = {
    'Bangladesh': ('Bangladesh affairs', '25'),
    'World': ('International affairs', '25'),
    'Economy & Banking': ('Bangladesh affairs', '25'),
    'Politics': ('Bangladesh affairs', '25'),
    'Editorial & Opinion': ('Ethics, values & good governance', '15'),
    'Jobs & Education': ('Bangla language & literature', '30'),
    'Technology': ('Computer & information technology', '15'),
  };

  static const List<String> _climateWords = [
    'জলবায়ু',
    'climate',
    'cop',
    'paris',
    'প্যারিস',
    'carbon',
    'কার্বন',
    'ndc',
    'এনডিসি',
  ];

  static const Set<String> _denyExact = {
    'মূল সংখ্যা',
    'ম্যান্ডেট',
    'বর্তমান দাবি',
    'মজুরির ইতিহাস',
    'দ্বিপক্ষীয় বৈঠক',
  };

  static bool _badTerm(String name) {
    if (name.isEmpty || _denyExact.contains(name)) return true;
    if (name.startsWith('পরীক্ষা') || name.startsWith('মনে রাখ')) {
      return true;
    }
    if (name.contains('প্রসঙ্গ') || name.endsWith('অবস্থান')) return true;
    return false;
  }

  static (String, String) syllabusFor(Story story) {
    final intro = story.learningModule?.topicGk?.intro ?? '';
    final hay = '${story.headline} $intro'.toLowerCase();
    if (_climateWords.any(hay.contains)) {
      return ('Geography, environment & disaster management', '10');
    }
    return _categorySyllabus[story.category] ?? ('International affairs', '25');
  }

  static Set<String> _tokens(String text) => RegExp(
        r'[A-Za-z\u0980-\u09FF]{3,}',
      ).allMatches(text.toLowerCase()).map((m) => m.group(0)!).toSet();

  /// Stable djb2 hash — Dart has no sha256 without a new package.
  static int _stableSeed(String text) {
    var hash = 5381;
    for (final unit in text.codeUnits) {
      hash = ((hash << 5) + hash + unit) & 0xFFFFFFFF;
    }
    return hash;
  }

  static String _key(String name) =>
      name.toLowerCase().replaceAll(RegExp(r'[^a-z\u0980-\u09ff0-9]'), '');

  /// Why [story] gets no chain, or null when it gets one. Kept
  /// separate from the builder so tests and the staged audit can
  /// report the reason without rebuilding.
  static String? noChainReason(Story story) {
    if (story.references.matched.isNotEmpty) return null;
    return _editionChainReason(story);
  }

  static String? _editionChainReason(Story story) {
    final gk = story.learningModule?.topicGk;
    if (gk == null) return 'no topic_gk';
    if ((gk.intro ?? '').trim().isEmpty) return 'no intro';
    final facts = gk.facts.where((f) => f.value.trim().isNotEmpty).toList();
    if (facts.length < 4) return 'only ${facts.length} facts';
    if (_candidates(story).length < 2) {
      return 'only ${_candidates(story).length} candidate concepts';
    }
    return null;
  }

  static List<_Candidate> _candidates(Story story) {
    final lm = story.learningModule;
    final out = <_Candidate>[];
    final km = story.authoredMap;
    if (km != null) {
      for (final node in km.nodes) {
        if (node.kind == 'concept' ||
            node.kind == 'cause' ||
            node.kind == 'effect') {
          out.add(_Candidate(
            nameEn: (node.labelEn ?? node.labelBn).trim(),
            nameBn:
                (node.labelBn.isNotEmpty ? node.labelBn : node.labelEn ?? '')
                    .trim(),
            detail: (node.detailBn ?? '').trim(),
            kmNode: node,
          ));
        }
      }
    }
    if (lm != null) {
      for (final term in lm.extraKnowledge) {
        if (term.term.trim().isNotEmpty) {
          out.add(_Candidate(
            nameEn: term.term.trim(),
            nameBn: term.term.trim(),
            detail: (term.meaning ?? '').trim(),
            kmNode: null,
          ));
        }
      }
    }
    final headline = story.headline.trim().toLowerCase();
    final seen = <String>{};
    final uniq = <_Candidate>[];
    for (final c in out) {
      final name = c.nameBn.isNotEmpty ? c.nameBn : c.nameEn;
      final other = c.nameEn.isNotEmpty ? c.nameEn : c.nameBn;
      if (name.isEmpty || _badTerm(name) || name.length > 50) continue;
      // A knowledge-map label is sometimes the story headline itself
      // (in either language) or a run-on sentence — never a concept
      // name. Check BOTH languages, not just the display name.
      if (name.toLowerCase() == headline ||
          other.toLowerCase() == headline ||
          other.length > 50) {
        continue;
      }
      final key = _key(name);
      if (key.isEmpty || !seen.add(key)) continue;
      uniq.add(c);
    }
    return uniq;
  }

  /// All topic_gk facts of other stories, (category, text) pairs in
  /// deterministic edition order — the quiz distractor pool.
  static List<(String, String)> _distractorPool(
    List<Edition> editions,
    String excludeKey,
  ) {
    final pool = <(String, String)>[];
    final sorted = [...editions]..sort((a, b) => a.date.compareTo(b.date));
    for (final edition in sorted) {
      for (final story in edition.stories) {
        if ('${edition.date}:${story.id}' == excludeKey) continue;
        final gk = story.learningModule?.topicGk;
        if (gk == null) continue;
        for (final fact in gk.facts) {
          final text = fact.value.trim();
          if (text.isNotEmpty) pool.add((story.category, text));
        }
      }
    }
    return pool;
  }

  static List<ConceptQuizQuestion> _buildQuiz(
    ConceptNode node,
    List<(String, String)> pool,
    String storyCategory,
    String storyKey,
  ) {
    final questions = <ConceptQuizQuestion>[];
    final facts = node.facts.take(2).toList();
    for (var qi = 0; qi < facts.length; qi++) {
      final fact = facts[qi];
      final correct = fact.text;
      final distractors = <String>[];
      for (final (category, text) in pool) {
        if (normalizeQuizOption(text) == normalizeQuizOption(correct) ||
            distractors.any(
                (d) => normalizeQuizOption(d) == normalizeQuizOption(text))) {
          continue;
        }
        if (category != storyCategory) distractors.add(text);
        if (distractors.length >= 3) break;
      }
      if (distractors.length < 3) {
        for (final (_, text) in pool) {
          if (normalizeQuizOption(text) == normalizeQuizOption(correct) ||
              distractors.any(
                  (d) => normalizeQuizOption(d) == normalizeQuizOption(text))) {
            continue;
          }
          distractors.add(text);
          if (distractors.length >= 3) break;
        }
      }
      if (distractors.length < 3) continue;
      final options = [correct, ...distractors];
      options.shuffle(Random(_stableSeed('${node.id}:$qi')));
      final name = node.nameBn.isNotEmpty ? node.nameBn : node.nameEn;
      questions.add(ConceptQuizQuestion(
        question: "নিচের কোনটি '$name' সম্পর্কে যাচাই করা তথ্য?",
        questionEn: 'Which of these is a verified fact about ${node.nameEn}?',
        options: options,
        correctIndex: options.indexOf(correct),
        explanation: '$correct সূত্র: ${fact.sourceName ?? 'যাচাই করা তথ্য'}',
        sourceStoryKey: storyKey,
        conceptId: node.id,
      ));
    }
    return questions;
  }

  /// Bridge Questions: one per adjacent node pair. Each option is a
  /// pair of statements (one about each node); the correct pair joins
  /// one verified fact from each node, distractors swap one or both
  /// halves for a real fact from another story. A pair is skipped
  /// when the pool cannot supply 3 distinct wrong halves.
  static List<BridgeQuestion> _buildBridges(
    List<ConceptNode> nodes,
    List<(String, String)> pool,
    String storyCategory,
    String storyKey,
  ) {
    final bridges = <BridgeQuestion>[];
    for (var i = 0; i < nodes.length - 1; i++) {
      final a = nodes[i];
      final b = nodes[i + 1];
      if (a.facts.isEmpty || b.facts.isEmpty) continue;
      final fa = a.facts.first;
      final fb = b.facts.first;
      final wrongs = <String>[];
      for (final (category, text) in pool) {
        if (normalizeQuizOption(text) == normalizeQuizOption(fa.text) ||
            normalizeQuizOption(text) == normalizeQuizOption(fb.text) ||
            wrongs.any(
                (w) => normalizeQuizOption(w) == normalizeQuizOption(text))) {
          continue;
        }
        if (category != storyCategory) wrongs.add(text);
        if (wrongs.length >= 3) break;
      }
      if (wrongs.length < 3) {
        for (final (_, text) in pool) {
          if (normalizeQuizOption(text) == normalizeQuizOption(fa.text) ||
              normalizeQuizOption(text) == normalizeQuizOption(fb.text) ||
              wrongs.any(
                  (w) => normalizeQuizOption(w) == normalizeQuizOption(text))) {
            continue;
          }
          wrongs.add(text);
          if (wrongs.length >= 3) break;
        }
      }
      if (wrongs.length < 3) continue;
      final (w1, w2, w3) = (wrongs[0], wrongs[1], wrongs[2]);
      const sep = ' / ';
      final correct = '${fa.text}$sep${fb.text}';
      final options = [
        correct,
        '$w1$sep${fb.text}',
        '${fa.text}$sep$w2',
        '$w3$sep$w2',
      ];
      if (!hasDistinctQuizOptions(options)) continue;
      options.shuffle(Random(_stableSeed('bridge:${a.id}:${b.id}')));
      final nameA = a.nameBn.isNotEmpty ? a.nameBn : a.nameEn;
      final nameB = b.nameBn.isNotEmpty ? b.nameBn : b.nameEn;
      bridges.add(BridgeQuestion(
        question: "নিচের কোন জোড়াটি সঠিক: '$nameA' সম্পর্কে একটি তথ্য ও "
            "'$nameB' সম্পর্কে একটি তথ্য?",
        questionEn: 'Which pair is correct: one fact about ${a.nameEn} and '
            'one about ${b.nameEn}?',
        options: options,
        correctIndex: options.indexOf(correct),
        explanation: '${fa.text} সূত্র: ${fa.sourceName ?? 'যাচাই করা তথ্য'}. '
            '${fb.text} সূত্র: ${fb.sourceName ?? 'যাচাই করা তথ্য'}.',
        nodeIdA: a.id,
        nodeIdB: b.id,
        sourceStoryKey: storyKey,
      ));
    }
    return bridges;
  }

  /// Build the chain for one story, or null (thin topic_gk).
  /// The curated COP31 chain wins when one exists for this story.
  static ConceptChain? buildForStory(
    Story story,
    String editionDate,
    List<Edition> allEditions, {
    LinkIndex? index,
  }) {
    final storyKey = '$editionDate:${story.id}';
    final curated = _curatedChains[storyKey];
    if (curated != null) return curated;
    final matches = story.references.matched;
    if (matches.isNotEmpty && _editionChainReason(story) != null) {
      final topic = matches.first;
      final sides = ref.pair(topic);
      final nodes = <ConceptNode>[];
      for (final side in sides) {
        final source = ref.source(side['src']);
        final other = sides.first == side ? sides.last : sides.first;
        nodes.add(ConceptNode(
          id: "$storyKey:ref-${topic['id']}-${nodes.length}",
          nameEn: side['en'],
          nameBn: side['bn'],
          summary: topic['contrast'],
          facts: [
            for (final fact in side['facts'])
              ConceptFact(text: fact, sourceName: source.first, sourceUrl: source.last),
          ],
          syllabusTopic: story.syllabusTopic ?? story.category,
          marksBucket: story.marksBucket ?? '',
          sourceName: source.first,
          sourceUrl: source.last,
          linkedNodeLabel: other['bn'],
          relatedStoryKeys: [
            for (final edition in allEditions)
              for (final candidate in edition.stories)
                if (candidate != story &&
                    candidate.references.matched.contains(topic) &&
                    '${edition.date}:${candidate.id}' != storyKey)
                  '${edition.date}:${candidate.id}',
          ].take(4).toList(),
        ));
      }
      final pool = <(String,String)>[
        for (final other in ref.topics)
          if (!matches.contains(other))
            for (final side in ref.pair(other))
              ('reference', side['facts'][0] as String),
      ]..shuffle(Random(_stableSeed(storyKey)));
      return ConceptChain(
        storyKey: storyKey, editionDate: editionDate,
        storyId: story.id, headline: story.headline, nodes: nodes,
        quizzes: {
          for (final node in nodes)
            node.id: _buildQuiz(node, pool, story.category, storyKey),
        },
        bridges: _buildBridges(nodes, pool, story.category, storyKey),
      );
    }
    final gk = story.learningModule?.topicGk;
    if (gk == null) return null;
    final intro = (gk.intro ?? '').trim();
    final facts = gk.facts
        .where((f) => f.value.trim().isNotEmpty)
        .map((f) => ConceptFact(
              text: f.value.trim(),
              sourceName:
                  (f.source ?? '').trim().isEmpty ? null : f.source!.trim(),
            ))
        .toList();
    if (intro.isEmpty || facts.length < 4) return null;
    final candidates = _candidates(story);
    if (candidates.length < 2) return null;
    final nNodes = facts.length >= 6 ? 3 : 2;
    final chosen = candidates.take(nNodes).toList();

    final defaultSource = gk.sources.isNotEmpty ? gk.sources.first : null;
    final (topic, marks) = syllabusFor(story);
    final storyCategory = story.category;

    final used = <int>{};
    final nodes = <ConceptNode>[];
    for (var i = 0; i < chosen.length; i++) {
      final c = chosen[i];
      final nodeId = '$storyKey:n${i + 1}';
      final toks = _tokens(c.nameBn.isNotEmpty ? c.nameBn : c.nameEn);
      final matched = <int>[];
      for (var j = 0; j < facts.length; j++) {
        if (used.contains(j)) continue;
        if (toks.intersection(_tokens(facts[j].text)).isNotEmpty) {
          matched.add(j);
        }
      }
      final pick = matched.take(2).toList();
      if (pick.length < 2) {
        for (var j = 0; j < facts.length; j++) {
          if (used.contains(j) || pick.contains(j)) continue;
          pick.add(j);
          if (pick.length >= 2) break;
        }
      }
      used.addAll(pick);
      if (pick.isEmpty) return null;
      final nodeFacts = pick.map((j) {
        final f = facts[j];
        return ConceptFact(
          text: f.text,
          sourceName: f.sourceName ?? defaultSource?.name,
          sourceUrl: f.sourceUrl ?? defaultSource?.url,
        );
      }).toList();
      final summary = c.detail.isNotEmpty ? c.detail : intro;
      final srcName = (defaultSource?.name ?? '').isNotEmpty
          ? defaultSource!.name
          : (nodeFacts.first.sourceName ?? '');
      final srcUrl = (defaultSource?.url ?? '').isNotEmpty
          ? defaultSource!.url
          : nodeFacts.first.sourceUrl;

      var relatedStories = <String>[];
      String? linkedLabel;
      if (c.kmNode != null) {
        linkedLabel = c.kmNode!.labelEn ?? c.kmNode!.labelBn;
        if (index != null) {
          final self = index.storyForKey(storyKey);
          relatedStories = index
              .storiesForNode(c.kmNode!, exclude: self)
              .take(3)
              .map((r) => r.key)
              .toList();
        }
      }
      final relatedWords = <String>[];
      if (index != null) {
        for (final label in [c.nameEn, c.nameBn]) {
          final entry = index.words.lookup(label);
          if (entry != null && !relatedWords.contains(entry.word.headword)) {
            relatedWords.add(entry.word.headword);
          }
        }
        if (c.kmNode != null) {
          final entry = index.wordForNode(c.kmNode!);
          if (entry != null && !relatedWords.contains(entry.word.headword)) {
            relatedWords.add(entry.word.headword);
          }
        }
      }
      nodes.add(ConceptNode(
        id: nodeId,
        nameEn: c.nameEn,
        nameBn: c.nameBn,
        summary: summary,
        facts: nodeFacts,
        syllabusTopic: topic,
        marksBucket: '$topic · $marks marks (50th BCS)',
        sourceName: srcName,
        sourceUrl: srcUrl,
        linkedNodeLabel: linkedLabel,
        relatedStoryKeys: relatedStories,
        relatedWords: relatedWords,
      ));
    }

    final pool = _distractorPool(allEditions, storyKey);
    final quizzes = <String, List<ConceptQuizQuestion>>{};
    for (final node in nodes) {
      quizzes[node.id] = _buildQuiz(node, pool, storyCategory, storyKey);
    }
    return ConceptChain(
      storyKey: storyKey,
      editionDate: editionDate,
      storyId: story.id,
      headline: story.headline,
      nodes: nodes,
      quizzes: quizzes,
      bridges: _buildBridges(nodes, pool, storyCategory, storyKey),
    );
  }

  /// Build chains for every story in [editions], keyed by story key.
  static Map<String, ConceptChain> buildChains(
    List<Edition> editions, {
    LinkIndex? index,
  }) {
    final out = <String, ConceptChain>{};
    for (final edition in editions) {
      for (final story in edition.stories) {
        final chain = buildForStory(
          story,
          edition.date,
          editions,
          index: index,
        );
        if (chain != null) out[chain.storyKey] = chain;
      }
    }
    return out;
  }
}

class _Candidate {
  final String nameEn;
  final String nameBn;
  final String detail;
  final KnowledgeMapNode? kmNode;

  const _Candidate({
    required this.nameEn,
    required this.nameBn,
    required this.detail,
    required this.kmNode,
  });
}

// ---------------------------------------------------------------------------
// Curated COP31 chain (hand-verified 2026-11-27 from the bundle itself).
// Anchor story: 2026-11-22 CA04 — its topic_gk carries the Paris
// Agreement facts AND the NDC fact; the Loss & Damage node is sourced
// from 2026-11-14 CA06's topic_gk. Every fact is copied verbatim from
// the cited topic_gk, with that story's own source name + URL.
//
// HONEST LIMIT: the bundle has NO Bangladesh-specific NDC target
// figure (no NDC percentage, no NDC year for Bangladesh alone), so
// the NDC node carries the general NDC rule every Party follows —
// including Bangladesh — and no Bangladesh-specific number.
// ---------------------------------------------------------------------------

const Map<String, ConceptChain> _curatedChains = {
  '2026-11-22:CA04': ConceptChain(
    storyKey: '2026-11-22:CA04',
    editionDate: '2026-11-22',
    storyId: 'CA04',
    headline: 'COP31 talks risk collapse as climate summit runs overtime',
    curated: true,
    nodes: [
      ConceptNode(
        id: '2026-11-22:CA04:n1',
        nameEn: 'Paris Agreement',
        nameBn: 'প্যারিস চুক্তি',
        summary:
            'প্যারিস চুক্তি জলবায়ু পরিবর্তন মোকাবিলায় একটি আইনত বাধ্যতামূলক আন্তর্জাতিক চুক্তি। ২০১৫ সালে কপ২১ সম্মেলনে ১৯৫টি দেশ এটি গ্রহণ করে।',
        facts: [
          ConceptFact(
            text:
                'প্যারিস চুক্তি ২০১৫ সালের ১২ ডিসেম্বর কপ২১ সম্মেলনে ১৯৫টি দেশের সম্মতিতে গৃহীত হয়।',
            sourceName: 'ইউএনএফসিসিসি, The Paris Agreement',
            sourceUrl:
                'https://unfccc.int/process-and-meetings/the-paris-agreement',
          ),
          ConceptFact(
            text:
                'চুক্তির লক্ষ্য বৈশ্বিক তাপমাত্রা বৃদ্ধি প্রাক-শিল্প যুগের তুলনায় ২ ডিগ্রি সেলসিয়াসের অনেক নিচে রাখা এবং ১.৫ ডিগ্রি সেলসিয়াসে সীমিত করার চেষ্টা করা।',
            sourceName: 'ইউএনএফসিসিসি, The Paris Agreement',
            sourceUrl:
                'https://unfccc.int/process-and-meetings/the-paris-agreement',
          ),
          ConceptFact(
            text: 'চুক্তিটি ২০১৬ সালের ৪ নভেম্বর কার্যকর হয়।',
            sourceName: 'ইউএনএফসিসিসি, The Paris Agreement',
            sourceUrl:
                'https://unfccc.int/process-and-meetings/the-paris-agreement',
          ),
        ],
        syllabusTopic: 'Geography, environment & disaster management',
        marksBucket:
            'Geography, environment & disaster management · 10 marks (50th BCS)',
        sourceName: 'ইউএনএফসিসিসি, The Paris Agreement',
        sourceUrl:
            'https://unfccc.int/process-and-meetings/the-paris-agreement',
        linkedNodeLabel: 'UN Climate Conference (COP)',
        relatedStoryKeys: [
          '2026-11-07:CA14',
          '2026-11-10:CA07',
          '2026-11-15:CA07',
        ],
      ),
      ConceptNode(
        id: '2026-11-22:CA04:n2',
        nameEn: "NDC (Bangladesh's pledge under Paris)",
        nameBn: 'এনডিসি (প্যারিস চুক্তির অধীনে বাংলাদেশের প্রতিশ্রুতি)',
        summary:
            'এনডিসি হলো প্যারিস চুক্তির অধীনে প্রতিটি দেশের নিজস্ব অঙ্গীকার, নির্গমন কমানো ও অভিযোজনের লক্ষ্য। বাংলাদেশসহ প্রতিটি পক্ষ দেশ নিজের এনডিসি জমা দেয়।',
        facts: [
          ConceptFact(
            text:
                'চুক্তির আওতায় প্রতিটি দেশ পাঁচ বছর অন্তর আরও উচ্চাভিলাষী জাতীয় প্রতিশ্রুতি (এনডিসি) জমা দেয়।',
            sourceName: 'ইউএনএফসিসিসি, The Paris Agreement',
            sourceUrl:
                'https://unfccc.int/process-and-meetings/the-paris-agreement',
          ),
          ConceptFact(
            text:
                'এনডিসি: প্যারিস চুক্তির আওতায় প্রতিটি দেশ নিজের নির্গমন-হ্রাস লক্ষ্য নিজে ঠিক করে; পাঁচ বছর পর পর উচ্চাকাঙ্ক্ষা বাড়াতে হয়।',
            sourceName: 'UNFCCC, Article 6 of the Paris Agreement',
            sourceUrl:
                'https://unfccc.int/process-and-meetings/the-paris-agreement/article6?utm_source=chatgpt.com',
          ),
          ConceptFact(
            text:
                'এনডিসি (NDC) হলো প্যারিস চুক্তির অধীনে প্রতিটি দেশের নিজস্ব অঙ্গীকার, নির্গমন কমানো ও অভিযোজনের লক্ষ্য।',
            sourceName: 'UNFCCC, NDC ও NAP জ্ঞানকেন্দ্র',
            sourceUrl:
                'https://unfccc.int/topics/capacity-building/pccb/KnowledgeHub/FocusArea2025-26',
          ),
        ],
        syllabusTopic: 'Geography, environment & disaster management',
        marksBucket:
            'Geography, environment & disaster management · 10 marks (50th BCS)',
        sourceName: 'UNFCCC, Article 6 of the Paris Agreement',
        sourceUrl:
            'https://unfccc.int/process-and-meetings/the-paris-agreement/article6?utm_source=chatgpt.com',
        relatedStoryKeys: [
          '2026-11-15:CA10',
          '2026-11-16:CA09',
          '2026-11-14:CA07',
        ],
      ),
      ConceptNode(
        id: '2026-11-22:CA04:n3',
        nameEn: 'Loss & Damage',
        nameBn: 'ক্ষয়ক্ষতি (Loss & Damage)',
        summary:
            'ক্ষয়ক্ষতি হলো সেই ক্ষতি যা প্রশমন বা অভিযোজন দিয়েও আর এড়ানো যায় না, যেমন সমুদ্রপৃষ্ঠের উচ্চতা বৃদ্ধিতে হারানো জমি।',
        facts: [
          ConceptFact(
            text:
                'ক্ষয়ক্ষতি তহবিল (Fund for Responding to Loss and Damage): COP27 (২০২২, শারম এল-শেখ)-এ গঠনে সম্মত হয়; COP28 (২০২৩, দুবাই)-এ কার্যকর করা হয়',
            sourceName: 'IDR Explains: The Loss and Damage Fund',
            sourceUrl:
                'https://idronline.org/features/climate-emergency/idr-explains-the-loss-and-damage-fund/?amp',
          ),
          ConceptFact(
            text:
                'তহবিলের উদ্দেশ্য: জলবায়ু পরিবর্তনে বিশেষভাবে ঝুঁকিপূর্ণ উন্নয়নশীল দেশগুলোকে ক্ষয়ক্ষতি মোকাবিলায় সহায়তা করা',
            sourceName:
                'University of the Philippines College of Law, CBDR-RC in Loss and Damage',
            sourceUrl:
                'https://law.upd.edu.ph/wp-content/uploads/2026/10/The-Fund-May-Never-Be-Enough_Common-But-Differentiated-Responsibilities-and-Respective-Capabilities-in-Loss-and-Damage.pdf',
          ),
          ConceptFact(
            text:
                "CBDR-RC (সাধারণ কিন্তু পৃথকীকৃত দায়িত্ব ও নিজ নিজ সক্ষমতা): UNFCCC-এর ৩(১) অনুচ্ছেদে বলা হয়েছে, জলবায়ু ব্যবস্থা রক্ষা করতে হবে 'সাধারণ কিন্তু পৃথকীকৃত দায়িত্ব ও নিজ নিজ সক্ষমতা' অনুযায়ী",
            sourceName:
                'University of the Philippines College of Law, CBDR-RC in Loss and Damage',
            sourceUrl:
                'https://law.upd.edu.ph/wp-content/uploads/2026/10/The-Fund-May-Never-Be-Enough_Common-But-Differentiated-Responsibilities-and-Respective-Capabilities-in-Loss-and-Damage.pdf',
          ),
        ],
        syllabusTopic: 'Geography, environment & disaster management',
        marksBucket:
            'Geography, environment & disaster management · 10 marks (50th BCS)',
        sourceName: 'IDR Explains: The Loss and Damage Fund',
        sourceUrl:
            'https://idronline.org/features/climate-emergency/idr-explains-the-loss-and-damage-fund/?amp',
        relatedStoryKeys: [
          '2026-11-14:CA06',
          '2026-11-15:CA06',
          '2026-11-10:CA07',
        ],
      ),
    ],
    quizzes: {
      '2026-11-22:CA04:n1': [
        ConceptQuizQuestion(
          question: 'প্যারিস চুক্তি কবে গৃহীত হয়?',
          questionEn: 'When was the Paris Agreement adopted?',
          options: [
            '২০১৬ সালের ৪ নভেম্বর',
            '১৯৯২ সালে',
            '২০১৫ সালের ১২ ডিসেম্বর',
            '২০২১ সালে',
          ],
          correctIndex: 2,
          explanation:
              'প্যারিস চুক্তি ২০১৫ সালের ১২ ডিসেম্বর কপ২১ সম্মেলনে ১৯৫টি দেশের সম্মতিতে গৃহীত হয়। (২০১৬ সালের ৪ নভেম্বর এটি কার্যকর হয়, গৃহীত হয়নি।) সূত্র: ইউএনএফসিসিসি, The Paris Agreement',
          sourceStoryKey: '2026-11-22:CA04',
          conceptId: '2026-11-22:CA04:n1',
        ),
        ConceptQuizQuestion(
          question: 'প্যারিস চুক্তির তাপমাত্রা লক্ষ্য কী?',
          questionEn: 'What is the Paris Agreement temperature goal?',
          options: [
            '৩ ডিগ্রি সেলসিয়াসের নিচে',
            '২ ডিগ্রি সেলসিয়াসের অনেক নিচে, সম্ভব হলে ১.৫ ডিগ্রি',
            '১ ডিগ্রি সেলসিয়াসের নিচে',
            '৪ ডিগ্রি সেলসিয়াসের নিচে',
          ],
          correctIndex: 1,
          explanation:
              'চুক্তির লক্ষ্য বৈশ্বিক তাপমাত্রা বৃদ্ধি প্রাক-শিল্প যুগের তুলনায় ২ ডিগ্রি সেলসিয়াসের অনেক নিচে রাখা এবং ১.৫ ডিগ্রি সেলসিয়াসে সীমিত করার চেষ্টা করা। সূত্র: ইউএনএফসিসিসি, The Paris Agreement',
          sourceStoryKey: '2026-11-22:CA04',
          conceptId: '2026-11-22:CA04:n1',
        ),
      ],
      '2026-11-22:CA04:n2': [
        ConceptQuizQuestion(
          question: 'এনডিসি (NDC) কী?',
          questionEn: 'What is an NDC?',
          options: [
            'জাতিসংঘের দেওয়া বাধ্যতামূলক নির্গমন কোটা',
            'শুধু উন্নত দেশগুলোর প্রতিশ্রুতি',
            'কার্বন করের হার',
            'প্যারিস চুক্তির অধীনে প্রতিটি দেশের নিজস্ব অঙ্গীকার, নির্গমন কমানো ও অভিযোজনের লক্ষ্য',
          ],
          correctIndex: 3,
          explanation:
              'এনডিসি (NDC) হলো প্যারিস চুক্তির অধীনে প্রতিটি দেশের নিজস্ব অঙ্গীকার, নির্গমন কমানো ও অভিযোজনের লক্ষ্য। সূত্র: UNFCCC, NDC ও NAP জ্ঞানকেন্দ্র',
          sourceStoryKey: '2026-11-22:CA04',
          conceptId: '2026-11-22:CA04:n2',
        ),
        ConceptQuizQuestion(
          question: 'এনডিসি কত বছর পর পর আরও উচ্চাভিলাষী করতে হয়?',
          questionEn: 'How often must an NDC become more ambitious?',
          options: ['দুই বছর', 'দশ বছর', 'পাঁচ বছর', 'প্রতি বছর'],
          correctIndex: 2,
          explanation:
              'চুক্তির আওতায় প্রতিটি দেশ পাঁচ বছর অন্তর আরও উচ্চাভিলাষী জাতীয় প্রতিশ্রুতি (এনডিসি) জমা দেয়। সূত্র: ইউএনএফসিসিসি, The Paris Agreement',
          sourceStoryKey: '2026-11-22:CA04',
          conceptId: '2026-11-22:CA04:n2',
        ),
      ],
      '2026-11-22:CA04:n3': [
        ConceptQuizQuestion(
          question:
              'ক্ষয়ক্ষতি তহবিল (Fund for Responding to Loss and Damage) কবে কার্যকর হয়?',
          questionEn: 'When did the Loss and Damage Fund become operational?',
          options: [
            'COP27 (২০২২, শারম এল-শেখ)',
            'COP28 (২০২৩, দুবাই)',
            'COP21 (২০১৫, প্যারিস)',
            'COP26 (২০২১, গ্লাসগো)',
          ],
          correctIndex: 1,
          explanation:
              'তহবিল COP27 (২০২২, শারম এল-শেখ)-এ গঠনে সম্মত হয়; COP28 (২০২৩, দুবাই)-এ কার্যকর করা হয়। সূত্র: IDR Explains: The Loss and Damage Fund',
          sourceStoryKey: '2026-11-22:CA04',
          conceptId: '2026-11-22:CA04:n3',
        ),
        ConceptQuizQuestion(
          question: 'ক্ষয়ক্ষতি (Loss & Damage) বলতে কী বোঝায়?',
          questionEn: 'What does Loss & Damage mean?',
          options: [
            'শুধু বন্যার ক্ষতি',
            'অর্থনৈতিক মন্দা',
            'বন উজাড়',
            'প্রশমন বা অভিযোজন দিয়েও আর এড়ানো যায় না এমন ক্ষতি',
          ],
          correctIndex: 3,
          explanation:
              'ক্ষয়ক্ষতি হলো সেই ক্ষতি যা প্রশমন বা অভিযোজন দিয়েও আর এড়ানো যায় না, যেমন সমুদ্রপৃষ্ঠের উচ্চতা বৃদ্ধিতে হারানো জমি। সূত্র: IDR Explains: The Loss and Damage Fund',
          sourceStoryKey: '2026-11-22:CA04',
          conceptId: '2026-11-22:CA04:n3',
        ),
      ],
    },
    bridges: [
      BridgeQuestion(
        question:
            "নিচের কোন জোড়াটি সঠিক: 'প্যারিস চুক্তি' সম্পর্কে একটি তথ্য ও 'এনডিসি' সম্পর্কে একটি তথ্য?",
        questionEn:
            'Which pair is correct: one fact about the Paris Agreement and one about NDCs?',
        options: [
          'প্যারিস চুক্তি ২০১৬ সালের ৪ নভেম্বর গৃহীত হয়। / চুক্তির আওতায় প্রতিটি দেশ পাঁচ বছর অন্তর আরও উচ্চাভিলাষী জাতীয় প্রতিশ্রুতি (এনডিসি) জমা দেয়।',
          'প্যারিস চুক্তি ১৯৯২ সালে গৃহীত হয়। / চুক্তির আওতায় প্রতিটি দেশ দুই বছর অন্তর জাতীয় প্রতিশ্রুতি (এনডিসি) জমা দেয়।',
          'প্যারিস চুক্তি ২০১৫ সালের ১২ ডিসেম্বর কপ২১ সম্মেলনে ১৯৫টি দেশের সম্মতিতে গৃহীত হয়। / চুক্তির আওতায় প্রতিটি দেশ পাঁচ বছর অন্তর আরও উচ্চাভিলাষী জাতীয় প্রতিশ্রুতি (এনডিসি) জমা দেয়।',
          'প্যারিস চুক্তি ২০১৫ সালের ১২ ডিসেম্বর কপ২১ সম্মেলনে ১৯৫টি দেশের সম্মতিতে গৃহীত হয়। / চুক্তির আওতায় প্রতিটি দেশ দশ বছর অন্তর জাতীয় প্রতিশ্রুতি (এনডিসি) জমা দেয়।',
        ],
        correctIndex: 2,
        explanation:
            'প্যারিস চুক্তি ২০১৫ সালের ১২ ডিসেম্বর কপ২১ সম্মেলনে ১৯৫টি দেশের সম্মতিতে গৃহীত হয়। সূত্র: ইউএনএফসিসিসি, The Paris Agreement. চুক্তির আওতায় প্রতিটি দেশ পাঁচ বছর অন্তর আরও উচ্চাভিলাষী জাতীয় প্রতিশ্রুতি (এনডিসি) জমা দেয়। সূত্র: ইউএনএফসিসিসি, The Paris Agreement.',
        nodeIdA: '2026-11-22:CA04:n1',
        nodeIdB: '2026-11-22:CA04:n2',
        sourceStoryKey: '2026-11-22:CA04',
      ),
      BridgeQuestion(
        question:
            "নিচের কোন জোড়াটি সঠিক: 'এনডিসি' সম্পর্কে একটি তথ্য ও 'ক্ষয়ক্ষতি' সম্পর্কে একটি তথ্য?",
        questionEn:
            'Which pair is correct: one fact about NDCs and one about Loss & Damage?',
        options: [
          'এনডিসি জাতিসংঘের দেওয়া বাধ্যতামূলক নির্গমন কোটা। / ক্ষয়ক্ষতি তহবিল (Fund for Responding to Loss and Damage): COP27 (২০২২, শারম এল-শেখ)-এ গঠনে সম্মত হয়; COP28 (২০২৩, দুবাই)-এ কার্যকর করা হয়',
          'এনডিসি: প্যারিস চুক্তির আওতায় প্রতিটি দেশ নিজের নির্গমন-হ্রাস লক্ষ্য নিজে ঠিক করে; পাঁচ বছর পর পর উচ্চাকাঙ্ক্ষা বাড়াতে হয়। / ক্ষয়ক্ষতি তহবিল (Fund for Responding to Loss and Damage): COP27 (২০২২, শারম এল-শেখ)-এ গঠনে সম্মত হয়; COP28 (২০২৩, দুবাই)-এ কার্যকর করা হয়',
          'এনডিসি: প্যারিস চুক্তির আওতায় প্রতিটি দেশ নিজের নির্গমন-হ্রাস লক্ষ্য নিজে ঠিক করে; পাঁচ বছর পর পর উচ্চাকাঙ্ক্ষা বাড়াতে হয়। / ক্ষয়ক্ষতি তহবিল COP21 (২০১৫, প্যারিস)-এ কার্যকর হয়',
          'এনডিসি শুধু উন্নত দেশগুলোর প্রতিশ্রুতি। / ক্ষয়ক্ষতি তহবিল COP26 (২০২১, গ্লাসগো)-এ কার্যকর হয়',
        ],
        correctIndex: 1,
        explanation:
            'এনডিসি: প্যারিস চুক্তির আওতায় প্রতিটি দেশ নিজের নির্গমন-হ্রাস লক্ষ্য নিজে ঠিক করে; পাঁচ বছর পর পর উচ্চাকাঙ্ক্ষা বাড়াতে হয়। সূত্র: UNFCCC, Article 6 of the Paris Agreement. ক্ষয়ক্ষতি তহবিল (Fund for Responding to Loss and Damage): COP27 (২০২২, শারম এল-শেখ)-এ গঠনে সম্মত হয়; COP28 (২০২৩, দুবাই)-এ কার্যকর করা হয়। সূত্র: IDR Explains: The Loss and Damage Fund.',
        nodeIdA: '2026-11-22:CA04:n2',
        nodeIdB: '2026-11-22:CA04:n3',
        sourceStoryKey: '2026-11-22:CA04',
      ),
    ],
  ),
};
