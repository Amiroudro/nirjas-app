/// Exam Echo (reference cards, 2026-11-27).
///
/// Shows how often each chain node / topic appeared in past BCS and
/// bank papers ("this topic appeared in 4 of the last 10 papers").
///
/// BLOCKER, STATED PLAINLY: the past-paper bank
/// (assets/past-paper-bank.json) currently holds ZERO questions —
/// structure only, by its own rule ("real past papers only, never
/// invent"). So the display and the counting logic are built NOW, but
/// every topic shows "not enough past papers yet" until real verified
/// questions are added. Echo NEVER shows an invented count: a count
/// appears only when the bank holds at least [minQuestionsForCounts]
/// verified questions (questions with a source URL), and only
/// verified questions are ever counted.
///
/// The counting logic itself is exercised in tests against
/// in-memory questions (never written into the bank), so it lights
/// up honestly the day real questions land.
library;

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models.dart';

/// Minimum verified questions in the bank before ANY count may be
/// shown. Below this, every topic shows "not enough past papers yet".
const int minQuestionsForCounts = 10;

/// Minimum questions on ONE topic before that topic's own count may
/// be shown (a topic with 2 questions in a 50-question bank still
/// says "not enough yet" for that topic).
const int minQuestionsPerTopic = 3;

/// One topic Echo can report on. [subjects] are the
/// [PastPaperQuestion.subject] values that count toward this topic
/// (matched case-insensitively, trimmed).
class EchoTopic {
  final String id;
  final String labelEn;
  final String labelBn;
  final List<String> subjects;

  const EchoTopic({
    required this.id,
    required this.labelEn,
    required this.labelBn,
    required this.subjects,
  });
}

/// Topics Echo reports on. These mirror the chain-node / syllabus
/// areas the editions cover; the subject strings are the values the
/// past-paper bank's own schema expects.
const List<EchoTopic> examEchoTopics = [
  EchoTopic(
    id: 'ldc-graduation',
    labelEn: 'LDC graduation',
    labelBn: 'এলডিসি উত্তরণ',
    subjects: ['bangladesh-affairs', 'international-affairs'],
  ),
  EchoTopic(
    id: 'climate-cop',
    labelEn: 'Climate change & COP',
    labelBn: 'জলবায়ু পরিবর্তন ও COP',
    subjects: ['international-affairs', 'bangladesh-affairs'],
  ),
  EchoTopic(
    id: 'garment-economy',
    labelEn: 'Garment sector & economy',
    labelBn: 'পোশাক খাত ও অর্থনীতি',
    subjects: ['bangladesh-affairs'],
  ),
  EchoTopic(
    id: 'banking-finance',
    labelEn: 'Banking & finance',
    labelBn: 'ব্যাংকিং ও অর্থ',
    subjects: ['bangladesh-affairs', 'banking'],
  ),
  EchoTopic(
    id: 'constitution',
    labelEn: 'Constitution & government',
    labelBn: 'সংবিধান ও সরকার',
    subjects: ['bangladesh-affairs'],
  ),
  EchoTopic(
    id: 'international-orgs',
    labelEn: 'International organisations',
    labelBn: 'আন্তর্জাতিক সংস্থা',
    subjects: ['international-affairs'],
  ),
];

/// The result of running Echo over the bank for one topic.
class ExamEchoResult {
  final EchoTopic topic;

  /// Verified questions in the whole bank (with a source URL).
  final int verifiedQuestions;

  /// Distinct (exam, year) papers among the verified questions.
  final int papersChecked;

  /// Verified questions on this topic.
  final int appearances;

  const ExamEchoResult({
    required this.topic,
    required this.verifiedQuestions,
    required this.papersChecked,
    required this.appearances,
  });

  /// True only when the bank is big enough AND this topic has
  /// enough questions to say anything honest about it.
  bool get hasEnoughData =>
      verifiedQuestions >= minQuestionsForCounts &&
      appearances >= minQuestionsPerTopic;

  /// True when the bank itself is too thin for any count at all.
  bool get bankTooThin => verifiedQuestions < minQuestionsForCounts;

  /// The count line, shown ONLY when [hasEnoughData] is true.
  /// Example: "Appeared in 4 of the last 10 papers".
  String countLineEn() =>
      'Appeared in $appearances of the last $papersChecked papers';

  String countLineBn() =>
      'শেষ $papersCheckedটি প্রশ্নপত্রে $appearances বার এসেছে';

  Map<String, dynamic> toJson() => {
        'topic_id': topic.id,
        'verified_questions': verifiedQuestions,
        'papers_checked': papersChecked,
        'appearances': appearances,
        'has_enough_data': hasEnoughData,
      };
}

/// Summary of the bank as a whole.
class PastPaperBankSummary {
  final int totalQuestions;
  final int verifiedQuestions;
  final int distinctPapers;

  const PastPaperBankSummary({
    required this.totalQuestions,
    required this.verifiedQuestions,
    required this.distinctPapers,
  });

  bool get hasEnoughData => verifiedQuestions >= minQuestionsForCounts;

  Map<String, dynamic> toJson() => {
        'total_questions': totalQuestions,
        'verified_questions': verifiedQuestions,
        'distinct_papers': distinctPapers,
        'has_enough_data': hasEnoughData,
      };
}

/// Only questions with a verified source URL may ever be counted.
/// An entry without a source URL must not be shown (the bank's own
/// rule, enforced here in code).
bool _isCountable(PastPaperQuestion q) =>
    q.sourceUrl != null && q.sourceUrl!.trim().isNotEmpty;

/// Distinct (exam, year) papers among countable questions.
int _distinctPapers(Iterable<PastPaperQuestion> questions) {
  final papers = <String>{};
  for (final q in questions) {
    if (_isCountable(q)) papers.add('${q.exam}|${q.year}');
  }
  return papers.length;
}

/// Summarises the bank. Against the current bank this reports
/// 0 / 0 / 0 — the honest state, not a failure of the counter.
PastPaperBankSummary summarizePastPaperBank(
  List<PastPaperQuestion> questions,
) {
  final countable = questions.where(_isCountable).toList();
  return PastPaperBankSummary(
    totalQuestions: questions.length,
    verifiedQuestions: countable.length,
    distinctPapers: _distinctPapers(countable),
  );
}

/// Runs Echo for one topic over [questions]. Pure: the same function
/// the widget uses, so tests can prove the counting without touching
/// the bank file.
ExamEchoResult computeEcho(
  EchoTopic topic,
  List<PastPaperQuestion> questions,
) {
  final countable = questions.where(_isCountable).toList();
  final wanted =
      topic.subjects.map((s) => s.trim().toLowerCase()).toSet();
  final appearances = countable
      .where((q) => wanted.contains(q.subject.trim().toLowerCase()))
      .length;
  return ExamEchoResult(
    topic: topic,
    verifiedQuestions: countable.length,
    papersChecked: _distinctPapers(countable),
    appearances: appearances,
  );
}

/// Runs Echo for every topic over [questions].
List<ExamEchoResult> computeAllEchoes(
  List<PastPaperQuestion> questions,
) => [
      for (final topic in examEchoTopics) computeEcho(topic, questions),
    ];

/// Loads the bundled past-paper bank (assets/past-paper-bank.json)
/// and parses its questions. Never throws: a missing or malformed
/// bank yields an empty list, which Echo honestly reports as
/// "not enough past papers yet".
Future<List<PastPaperQuestion>> loadPastPaperBank() async {
  try {
    final raw = await rootBundle.loadString('assets/past-paper-bank.json');
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final list = json['questions'];
    if (list is! List) return const [];
    final out = <PastPaperQuestion>[];
    for (final item in list) {
      if (item is Map<String, dynamic>) {
        out.add(PastPaperQuestion.fromJson(item));
      } else if (item is Map) {
        out.add(PastPaperQuestion.fromJson(
          Map<String, dynamic>.from(item),
        ));
      }
    }
    return out;
  } catch (_) {
    return const [];
  }
}
