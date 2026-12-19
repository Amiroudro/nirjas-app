/// Signal Board data model (Rudro, 2026-11-27).
///
/// A Signal Board is NOT a trend page: it highlights importance,
/// acceleration, uncertainty and undercoverage — never popularity.
/// Every signal comes from the deterministic engine step
/// `engine/build_signals.py` (countable rules over the collected
/// articles files) and is bundled as `assets/signals.json`.
///
/// TRANSPARENCY RULE — every signal carries, in plain words, WHY it
/// appeared: its rule, its numbers (article count, independent
/// source count, baseline rate, window) and its evidence (article
/// ids + titles + sources). No AI, no hidden score. A signal
/// without evidence is never emitted (the engine refuses; the
/// parser below drops any that arrives without evidence anyway).
///
/// CERTAINTY — 'certain' only when a signal rests on >= 8 articles
/// from >= 4 independent sources; anything thinner is 'uncertain'.
/// Narrow-coverage signals are uncertain by construction.
///
/// DESIGNED, NOT BUILT — [StagedSignalDesign] documents the two
/// signal types that are designed but NOT built (officials'
/// language change, spread vs corroboration). They exist here as
/// documented model stubs with the archive each one needs. They
/// NEVER emit a signal: [SignalBoard.signals] contains only the
/// four countable types, and the parser rejects the two staged
/// types if they ever appear in a file.
library;

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// The four countable signal types. The two staged types are NOT
/// members of this enum on purpose — they can never be constructed
/// as a signal.
enum SignalType {
  suddenEmergence,
  coverageSurge,
  repeatedReference,
  narrowCoverage;

  /// The engine's snake_case type string, or null for unknown types
  /// (which the parser rejects).
  static SignalType? fromJson(String value) => switch (value) {
        'sudden_emergence' => SignalType.suddenEmergence,
        'coverage_surge' => SignalType.coverageSurge,
        'repeated_reference' => SignalType.repeatedReference,
        'narrow_coverage' => SignalType.narrowCoverage,
        _ => null,
      };

  String get jsonValue => switch (this) {
        SignalType.suddenEmergence => 'sudden_emergence',
        SignalType.coverageSurge => 'coverage_surge',
        SignalType.repeatedReference => 'repeated_reference',
        SignalType.narrowCoverage => 'narrow_coverage',
      };
}

/// One piece of evidence: a collected article the signal counts.
/// `articleId` is `<run date>#<index>` in the articles file, so
/// any reader can find the exact article again.
class SignalEvidence {
  final String articleId;
  final String title;
  final String source;
  final String url;

  const SignalEvidence({
    required this.articleId,
    required this.title,
    required this.source,
    required this.url,
  });

  factory SignalEvidence.fromJson(Map<String, dynamic> json) {
    String s(dynamic v) => v is String ? v : '';
    return SignalEvidence(
      articleId: s(json['article_id']),
      title: s(json['title']),
      source: s(json['source']),
      url: s(json['url']),
    );
  }

  /// Evidence is only real when it names the article and its source.
  bool get isUsable => articleId.isNotEmpty && title.isNotEmpty &&
      source.isNotEmpty;
}

/// A link to a story in a bundled edition. The screen opens it
/// through the coordinator's story-open callback; the model only
/// carries the address.
class SignalStoryLink {
  final String editionDate;
  final String storyId;
  final String headline;

  const SignalStoryLink({
    required this.editionDate,
    required this.storyId,
    required this.headline,
  });

  factory SignalStoryLink.fromJson(Map<String, dynamic> json) {
    String s(dynamic v) => v is String ? v : '';
    return SignalStoryLink(
      editionDate: s(json['edition_date']),
      storyId: s(json['story_id']),
      headline: s(json['headline']),
    );
  }

  bool get isUsable => editionDate.isNotEmpty && storyId.isNotEmpty;
}

/// The numbers behind a signal. A null baseline means "no baseline
/// comparison applies" (repeated references are counted on one day
/// only); a null ratio means the baseline was zero.
class SignalNumbers {
  final int articleCount;
  final int sourceCount;
  final double? baselinePerDay;
  final int? baselineTotal;
  final String window;
  final double? ratioVsBaseline;

  const SignalNumbers({
    required this.articleCount,
    required this.sourceCount,
    this.baselinePerDay,
    this.baselineTotal,
    required this.window,
    this.ratioVsBaseline,
  });

  factory SignalNumbers.fromJson(Map<String, dynamic> json) {
    int i(dynamic v) => v is int ? v : int.tryParse('$v') ?? 0;
    double? d(dynamic v) {
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v);
      return null;
    }

    return SignalNumbers(
      articleCount: i(json['article_count']),
      sourceCount: i(json['source_count']),
      baselinePerDay: d(json['baseline_per_day']),
      baselineTotal:
          json['baseline_total'] is int ? json['baseline_total'] as int : null,
      window: json['window'] is String ? json['window'] as String : '',
      ratioVsBaseline: d(json['ratio_vs_baseline']),
    );
  }
}

/// One signal. [why] is the plain-words sentence the board shows
/// ("19 articles from 8 independent sources in 24 hours, up from
/// 0.3 per day"); [rule] is the plain-words rule that produced it.
class Signal {
  final String id;
  final SignalType type;
  final String topic;
  final String title;
  final String rule;
  final String why;
  final SignalNumbers numbers;
  final String latestDate;
  final String baselineStart;
  final String baselineEnd;
  final int baselineRunDays;
  final List<SignalEvidence> evidence;
  final List<SignalStoryLink> storyLinks;
  final String certainty; // 'certain' | 'uncertain'

  const Signal({
    required this.id,
    required this.type,
    required this.topic,
    required this.title,
    required this.rule,
    required this.why,
    required this.numbers,
    required this.latestDate,
    required this.baselineStart,
    required this.baselineEnd,
    required this.baselineRunDays,
    required this.evidence,
    required this.storyLinks,
    required this.certainty,
  });

  /// True when the certainty label is honest: a signal built on
  /// fewer than 8 articles or fewer than 4 independent sources
  /// must be labelled 'uncertain'.
  bool get certaintyIsHonest {
    if (numbers.articleCount >= 8 && numbers.sourceCount >= 4) {
      return certainty == 'certain';
    }
    return certainty == 'uncertain';
  }

  /// A signal is only showable when it has evidence, a rule and a
  /// why-sentence. Anything else is dropped by the parser.
  bool get isShowable =>
      evidence.isNotEmpty &&
      evidence.every((e) => e.isUsable) &&
      rule.trim().isNotEmpty &&
      why.trim().isNotEmpty &&
      numbers.articleCount > 0 &&
      numbers.sourceCount > 0;

  factory Signal.fromJson(Map<String, dynamic> json) {
    String s(dynamic v) => v is String ? v : '';
    final numbers = json['numbers'] is Map<String, dynamic>
        ? SignalNumbers.fromJson(json['numbers'])
        : const SignalNumbers(articleCount: 0, sourceCount: 0, window: '');
    final dates = json['dates'] is Map<String, dynamic>
        ? json['dates'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final evidence = <SignalEvidence>[];
    final rawEvidence = json['evidence'];
    if (rawEvidence is List) {
      for (final item in rawEvidence) {
        if (item is Map<String, dynamic>) {
          evidence.add(SignalEvidence.fromJson(item));
        } else if (item is Map) {
          evidence.add(
              SignalEvidence.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    final links = <SignalStoryLink>[];
    final rawLinks = json['story_links'];
    if (rawLinks is List) {
      for (final item in rawLinks) {
        if (item is Map<String, dynamic>) {
          links.add(SignalStoryLink.fromJson(item));
        } else if (item is Map) {
          links.add(
              SignalStoryLink.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    return Signal(
      id: s(json['id']),
      type: SignalType.fromJson(s(json['type'])) ??
          SignalType.narrowCoverage, // replaced by the parser's reject
      topic: s(json['topic']),
      title: s(json['title']),
      rule: s(json['rule']),
      why: s(json['why']),
      numbers: numbers,
      latestDate: s(dates['latest_date']),
      baselineStart: s(dates['baseline_start']),
      baselineEnd: s(dates['baseline_end']),
      baselineRunDays: dates['baseline_run_days'] is int
          ? dates['baseline_run_days'] as int
          : 0,
      evidence: evidence,
      storyLinks: links.where((l) => l.isUsable).toList(),
      certainty: s(json['certainty']),
    );
  }
}

/// A signal type that is DESIGNED but NOT BUILT. This is a
/// documented model stub, not a signal: it carries the data model,
/// the rule and the archive it needs, and it never appears in
/// [SignalBoard.signals].
class StagedSignalDesign {
  /// Engine type string, e.g. 'officials_language_change'.
  final String type;

  /// Plain-words summary of what the signal would detect.
  final String summary;

  /// The archive that must exist before this can be built, named
  /// as a file plus its fields.
  final String needsArchive;

  /// The counting rule, as designed (not yet runnable).
  final String rule;

  /// Why it is not built yet.
  final String whyNotBuilt;

  const StagedSignalDesign({
    required this.type,
    required this.summary,
    required this.needsArchive,
    required this.rule,
    required this.whyNotBuilt,
  });

  factory StagedSignalDesign.fromJson(Map<String, dynamic> json) {
    String s(dynamic v) => v is String ? v : '';
    return StagedSignalDesign(
      type: s(json['type']),
      summary: s(json['summary']),
      needsArchive: s(json['needs_archive']),
      rule: s(json['rule']),
      whyNotBuilt: s(json['why_not_built']),
    );
  }
}

/// The two designed-not-built signal types, as documented stubs.
/// Kept here (not only in the JSON) so the screen can name them
/// even when the bundled file predates them.
const List<StagedSignalDesign> stagedSignalDesigns = [
  StagedSignalDesign(
    type: 'officials_language_change',
    summary: 'Detect when officials change their language on a topic: '
        'a figure revised, a deadline moved, “will” softening to “may”.',
    needsArchive: 'statement_archive.json: dated, attributed '
        'statements: speaker, office, exact wording, source, date, topic.',
    rule: 'Same speaker + same topic, wording shifts on a tracked '
        'phrase set in >= 2 statements, both statements quoted as evidence.',
    whyNotBuilt:
        'No statement archive exists yet; without dated statements there '
        'is nothing to compare.',
  ),
  StagedSignalDesign(
    type: 'spread_vs_corroboration',
    summary: 'Flag a claim spreading faster than it is corroborated.',
    needsArchive: 'claim_tracker.json: each distinct claim recorded '
        'once with first-seen date, spread count (articles repeating it) '
        'and corroboration count (independent sources confirming it with '
        'primary evidence).',
    rule: 'Spread count >= 5 while corroboration count is 0, sustained '
        'over >= 2 run days, with the claim text and the repeating '
        'articles as evidence.',
    whyNotBuilt:
        'No claim tracker exists yet; without it a spread count cannot '
        'be measured.',
  ),
];

/// The whole board: the signals for one run date plus the staged
/// designs. Parsing never throws; bad input yields an empty board.
class SignalBoard {
  final int schemaVersion;
  final String latestDate;
  final List<Signal> signals;
  final List<StagedSignalDesign> designedNotBuilt;

  const SignalBoard({
    this.schemaVersion = 0,
    this.latestDate = '',
    this.signals = const [],
    this.designedNotBuilt = stagedSignalDesigns,
  });

  /// Parse raw signals.json text. A signal is kept only when its
  /// type is one of the four countable types AND it is showable
  /// (evidence + rule + why + positive counts). The two staged
  /// types are rejected here even if a file ever contains them as
  /// signals — they may only appear under `designed_not_built`.
  static SignalBoard parse(String raw) {
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return const SignalBoard();
      if (json['schema_version'] is! int ||
          json['schema_version'] != 1) {
        return const SignalBoard();
      }
      final signals = <Signal>[];
      final rawSignals = json['signals'];
      if (rawSignals is List) {
        for (final item in rawSignals) {
          if (item is! Map) continue;
          final m = item is Map<String, dynamic>
              ? item
              : Map<String, dynamic>.from(item);
          // The staged types must never arrive as signals.
          if (SignalType.fromJson('${m['type']}') == null) continue;
          final signal = Signal.fromJson(m);
          if (signal.isShowable) signals.add(signal);
        }
      }
      final staged = <StagedSignalDesign>[];
      final rawStaged = json['designed_not_built'];
      if (rawStaged is List) {
        for (final item in rawStaged) {
          if (item is Map<String, dynamic>) {
            staged.add(StagedSignalDesign.fromJson(item));
          } else if (item is Map) {
            staged.add(StagedSignalDesign.fromJson(
                Map<String, dynamic>.from(item)));
          }
        }
      }
      return SignalBoard(
        schemaVersion: 1,
        latestDate:
            json['latest_date'] is String ? json['latest_date'] as String : '',
        signals: signals,
        designedNotBuilt:
            staged.isNotEmpty ? staged : stagedSignalDesigns,
      );
    } catch (_) {
      return const SignalBoard();
    }
  }

  /// Counts per countable type, in board order.
  Map<SignalType, int> get countsByType {
    final out = <SignalType, int>{
      for (final t in SignalType.values) t: 0,
    };
    for (final s in signals) {
      out[s.type] = (out[s.type] ?? 0) + 1;
    }
    return out;
  }
}

/// Loads the bundled `assets/signals.json` (same pattern as the
/// bundled `assets/ui-config.json` fallback: parse never throws,
/// an absent or invalid file yields an empty board).
Future<SignalBoard> loadSignals() async {
  try {
    final raw = await rootBundle.loadString('assets/signals.json');
    return SignalBoard.parse(raw);
  } catch (_) {
    return const SignalBoard();
  }
}
