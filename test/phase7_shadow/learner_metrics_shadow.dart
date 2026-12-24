/// Phase-7 SHADOW prototype — learner metrics, pure Dart, no live wiring.
///
/// This file deliberately lives under `test/phase7_shadow/`, not `lib/`:
/// nothing in the shipped app imports it, no UI or behaviour changes.
/// It proves the computation proposed in
/// `~/workspace/nirjas-phase7-shadow/INSTRUMENTATION-DESIGN.md` on
/// synthetic fixtures shaped like real `AppState` data:
///
/// * quiz attempts  ~ `QuizResult.topicResults` ("topic:1"/"topic:0"),
///   extended with a taxonomy node id (the one field today's data lacks);
/// * missed cards   ~ `MissedStudyCard` (`missed_study_cards_v1`);
/// * review entries ~ `ReviewScheduleEntry` (`review_schedule_v1`);
/// * retention rows ~ `RetentionCheck` (`retention_checks_v1`), extended
///   with the due date so actual delay can be verified;
/// * word state     ~ `wordKnown` / `wordDueDates` / `wordReviewCounts`.
///
/// Honesty rules baked in (mirroring the app's existing readiness code):
/// * a node with too few attempts has mastery `null` ("not yet tested"),
///   never 0%;
/// * every rate carries its sample size and a Wilson interval;
/// * a retention answer given well before its interval elapsed is NOT
///   counted as delayed retention;
/// * the overall score is renormalised over measured nodes only and is
///   always paired with the share of taxonomy weight actually measured.
library;

import 'dart:math' as math;

/// One taxonomy node (engine `docs/taxonomy/{bcs,bank}.json`, stable id).
class ShadowNode {
  final String id; // e.g. 'BD-BANK'
  final String label;
  final double weight; // profile_weights for the active profile
  const ShadowNode(
      {required this.id, required this.label, required this.weight});
}

/// One answered quiz question, tagged with its taxonomy node.
/// [confidence] mirrors `QuizConfidence` ('guess'|'maybe'|'know'|null).
class ShadowQuizAttempt {
  final String nodeId;
  final bool correct;
  final DateTime at;
  final String? confidence;
  const ShadowQuizAttempt(
      {required this.nodeId,
      required this.correct,
      required this.at,
      this.confidence});
}

/// A story linked to zero or more taxonomy nodes, and whether it was read
/// (`read_stories` + `read_dates_v1`).
class ShadowStoryLink {
  final String storyKey; // 'YYYY-MM-DD:CA##'
  final List<String> nodeIds;
  final bool read;
  const ShadowStoryLink(
      {required this.storyKey, required this.nodeIds, required this.read});
}

/// Shape of `MissedStudyCard`, plus the node tag it does not yet carry.
class ShadowMissedCard {
  final String key;
  final String? nodeId;
  final int stage; // 0 missed, 1 due +7d, 2 due +30d, then cleared
  final int misses;
  final DateTime due;
  const ShadowMissedCard(
      {required this.key,
      required this.nodeId,
      required this.stage,
      required this.misses,
      required this.due});
}

/// Shape of `RetentionCheck`, plus [due] (when the check fell due) so the
/// actual delay can be audited instead of trusting the nominal interval.
class ShadowRetentionCheck {
  final String key;
  final String? nodeId;
  final int intervalDays; // nominal: 1, 7 or 30
  final bool correct;
  final DateTime due;
  final DateTime answeredAt;
  const ShadowRetentionCheck(
      {required this.key,
      required this.nodeId,
      required this.intervalDays,
      required this.correct,
      required this.due,
      required this.answeredAt});

  /// Days between the item being scheduled (due - interval) and the
  /// answer. A check answered early proves less than its label claims.
  double get actualDelayDays =>
      answeredAt.difference(due).inHours / 24.0 + intervalDays;
}

/// Word SRS state for one word (`word_known`, `word_unknown_due`,
/// `word_review_counts`).
class ShadowWord {
  final String key; // 'YYYY-MM-DD:headword'
  final bool known;
  final int reviewCount;
  final int unknownStage; // 0 when known/never missed, else 1..3
  const ShadowWord(
      {required this.key,
      required this.known,
      required this.reviewCount,
      required this.unknownStage});
}

/// Minimum attempts before a node mastery number may be shown at all.
const int kMinAttemptsForMastery = 3;

/// Minimum checks before a retention rate is called reliable.
const int kMinChecksForRetention = 5;

/// Wilson score interval for a binomial proportion (95%, z = 1.96).
({double low, double high}) wilsonInterval(int correct, int total) {
  if (total <= 0) return (low: 0.0, high: 1.0);
  const z = 1.96;
  final p = correct / total;
  final denom = 1 + z * z / total;
  final centre = (p + z * z / (2 * total)) / denom;
  final margin =
      z * math.sqrt(p * (1 - p) / total + z * z / (4 * total * total)) / denom;
  return (
    low: math.max(0.0, centre - margin),
    high: math.min(1.0, centre + margin)
  );
}

/// Recency weight, same steps as the app's existing `topicMastery`
/// (1.0 within 7 days, 0.85 within 30, 0.7 older) so shadow numbers stay
/// comparable with the shipped readiness score.
double recencyWeight(DateTime at, DateTime now) {
  final ageDays = now.difference(at).inDays;
  if (ageDays <= 7) return 1.0;
  if (ageDays <= 30) return 0.85;
  return 0.7;
}

/// Credit for one attempt. A correct answer the reader marked "guess"
/// (অনুমান) is evidence of luck as much as knowledge: half credit.
/// Wrong answers always score 0; confidence never adds credit.
double attemptCredit(ShadowQuizAttempt a) {
  if (!a.correct) return 0.0;
  return a.confidence == 'guess' ? 0.5 : 1.0;
}

class NodeMetrics {
  final String nodeId;
  final int attempted;
  final int correct;

  /// Recency- and confidence-weighted accuracy with Beta(1,1) shrinkage,
  /// 0..1. Null when [attempted] < [kMinAttemptsForMastery] — abstain,
  /// do not print a number the data cannot support.
  final double? mastery;
  final ({double low, double high}) accuracyInterval;
  final DateTime? lastAttempted;

  /// Coverage: linked stories read / linked stories (null: none linked).
  final int storiesLinked;
  final int storiesRead;
  final double? storyCoverage;

  /// Open missed cards on this node and how many are due now.
  final int openMissedCards;
  final int dueMissedCards;

  const NodeMetrics({
    required this.nodeId,
    required this.attempted,
    required this.correct,
    required this.mastery,
    required this.accuracyInterval,
    required this.lastAttempted,
    required this.storiesLinked,
    required this.storiesRead,
    required this.storyCoverage,
    required this.openMissedCards,
    required this.dueMissedCards,
  });

  bool get measured => mastery != null;
}

/// Per-node mastery + coverage from existing-shape data.
List<NodeMetrics> computeNodeMetrics({
  required List<ShadowNode> nodes,
  required List<ShadowQuizAttempt> attempts,
  required List<ShadowStoryLink> stories,
  required List<ShadowMissedCard> missedCards,
  required DateTime now,
}) {
  return [
    for (final node in nodes)
      () {
        final mine = attempts.where((a) => a.nodeId == node.id).toList();
        final correct = mine.where((a) => a.correct).length;
        double? mastery;
        if (mine.length >= kMinAttemptsForMastery) {
          var weightedCredit = 0.0;
          var weightedTotal = 0.0;
          for (final a in mine) {
            final w = recencyWeight(a.at, now);
            weightedCredit += w * attemptCredit(a);
            weightedTotal += w;
          }
          // Beta(1,1) shrinkage: pulls tiny samples toward 0.5 instead
          // of letting 3/3 read as proven 100% mastery.
          mastery = (weightedCredit + 1) / (weightedTotal + 2);
        }
        final linked =
            stories.where((s) => s.nodeIds.contains(node.id)).toList();
        final read = linked.where((s) => s.read).length;
        final cards = missedCards.where((c) => c.nodeId == node.id).toList();
        return NodeMetrics(
          nodeId: node.id,
          attempted: mine.length,
          correct: correct,
          mastery: mastery,
          accuracyInterval: wilsonInterval(correct, mine.length),
          lastAttempted: mine.isEmpty
              ? null
              : mine.map((a) => a.at).reduce((a, b) => a.isAfter(b) ? a : b),
          storiesLinked: linked.length,
          storiesRead: read,
          storyCoverage: linked.isEmpty ? null : read / linked.length,
          openMissedCards: cards.length,
          dueMissedCards: cards.where((c) => !c.due.isAfter(now)).length,
        );
      }(),
  ];
}

class OverallMetrics {
  /// Taxonomy-weight mean of mastery over MEASURED nodes only, 0..1.
  /// Null when no node is measured. Never an exam-readiness claim on
  /// its own — read it with [measuredWeightShare].
  final double? weightedMastery;

  /// Share of total taxonomy weight covered by measured nodes, 0..1.
  final double measuredWeightShare;
  final int measuredNodes;
  final int totalNodes;
  const OverallMetrics({
    required this.weightedMastery,
    required this.measuredWeightShare,
    required this.measuredNodes,
    required this.totalNodes,
  });
}

OverallMetrics computeOverall(
    List<ShadowNode> nodes, List<NodeMetrics> metrics) {
  final byId = {for (final m in metrics) m.nodeId: m};
  var totalWeight = 0.0;
  var measuredWeight = 0.0;
  var weightedSum = 0.0;
  var measured = 0;
  for (final node in nodes) {
    totalWeight += node.weight;
    final m = byId[node.id];
    if (m != null && m.measured) {
      measured++;
      measuredWeight += node.weight;
      weightedSum += node.weight * m.mastery!;
    }
  }
  return OverallMetrics(
    weightedMastery: measuredWeight == 0 ? null : weightedSum / measuredWeight,
    measuredWeightShare: totalWeight == 0 ? 0 : measuredWeight / totalWeight,
    measuredNodes: measured,
    totalNodes: nodes.length,
  );
}

class RetentionBucket {
  final int intervalDays;
  final int attempted; // checks whose actual delay supports the label
  final int correct;

  /// Checks answered too early to count as delayed retention. Reported,
  /// never silently merged into the rate.
  final int answeredEarly;
  final ({double low, double high}) interval;
  const RetentionBucket({
    required this.intervalDays,
    required this.attempted,
    required this.correct,
    required this.answeredEarly,
    required this.interval,
  });

  double? get rate => attempted == 0 ? null : correct / attempted;
  bool get reliable => attempted >= kMinChecksForRetention;
}

/// Delayed-retention by nominal interval (1/7/30 days). A check counts
/// only when the actual delay reached at least 80% of its interval
/// (answering a "30-day" check on day 3 is not 30-day retention).
/// Late answers still count — forgetting had longer to act — but the
/// bucket keeps its nominal label, so very late checks should be read
/// as a lower bound, which the design doc states.
List<RetentionBucket> computeRetention(List<ShadowRetentionCheck> checks) {
  return [
    for (final interval in const [1, 7, 30])
      () {
        final mine = checks.where((c) => c.intervalDays == interval).toList();
        final valid =
            mine.where((c) => c.actualDelayDays >= 0.8 * interval).toList();
        final correct = valid.where((c) => c.correct).length;
        return RetentionBucket(
          intervalDays: interval,
          attempted: valid.length,
          correct: correct,
          answeredEarly: mine.length - valid.length,
          interval: wilsonInterval(correct, valid.length),
        );
      }(),
  ];
}

class WordMetrics {
  final int total;
  final int known;

  /// Known AND reviewed at least twice — one জানি tap is not "learned".
  final int learned;
  final int struggling; // unknown at stage 3
  const WordMetrics({
    required this.total,
    required this.known,
    required this.learned,
    required this.struggling,
  });
}

WordMetrics computeWords(List<ShadowWord> words) => WordMetrics(
      total: words.length,
      known: words.where((w) => w.known).length,
      learned: words.where((w) => w.known && w.reviewCount >= 2).length,
      struggling: words.where((w) => !w.known && w.unknownStage >= 3).length,
    );

/// Event-log pruning for the proposed `learner_events_v1` store:
/// keep the newest [cap] events, but never drop the only copy of a
/// session boundary pair mid-session — in practice the cap (5,000) is
/// months of use, so plain newest-wins with a dropped-count is honest
/// and simple. Returns (kept, droppedCount).
(List<Map<String, Object?>>, int) pruneEvents(
    List<Map<String, Object?>> events, int cap) {
  if (events.length <= cap) return (events, 0);
  final dropped = events.length - cap;
  return (events.sublist(dropped), dropped);
}
