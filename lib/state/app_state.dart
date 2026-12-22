/// App-wide state: language (English default), theme, selected edition,
/// bookmarks, quiz history, mistakes deck, reviewed revision words.
/// Everything persists locally with shared_preferences. No account, no
/// network, no tracking.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/sections.dart';
import '../data/strings.dart';
import '../design/app_fonts.dart';
import '../design/neobrutalist_tokens.dart';
import '../design/theme_palettes.dart';
import '../models.dart';
import '../services/app_update_service.dart';
import '../services/ui_config_service.dart';
import '../ui_engine/design_profile.dart';

/// UI Directions §6: confidence the reader reports after one quiz
/// answer — Guess / Maybe / Know (অনুমান / মোটামুটি / নিশ্চিত).
/// Stored per answer in [AppState.quizConfidenceMap] as
/// "level:correct" (correct = 1/0), keyed
/// "editionDate:mode:questionIndex".
enum QuizConfidence { guess, maybe, know }

extension QuizConfidenceLabel on QuizConfidence {
  String get labelBn => switch (this) {
        QuizConfidence.guess => 'অনুমান',
        QuizConfidence.maybe => 'মোটামুটি',
        QuizConfidence.know => 'নিশ্চিত',
      };

  String get labelEn => switch (this) {
        QuizConfidence.guess => 'Guess',
        QuizConfidence.maybe => 'Maybe',
        QuizConfidence.know => 'Know',
      };

  String get key => name;
}

/// UI Directions §3: a saved word's growth stage, DERIVED from
/// review data — never stored as a stage itself. 0 reviews = Seed,
/// 1 = Sprout, 2–3 = Leaf, 4+ = Flower. The review count comes from
/// [AppState.wordReviewCount]: the persisted per-word review count,
/// floored by the pre-existing review sets (reviewedRevision,
/// wordKnown, wordUnknownStages) so words reviewed before this
/// feature still count as reviewed once.
enum WordGrowthStage { seed, sprout, leaf, flower }

extension WordGrowthStageLabel on WordGrowthStage {
  String get labelBn => switch (this) {
        WordGrowthStage.seed => 'বীজ',
        WordGrowthStage.sprout => 'অঙ্কুর',
        WordGrowthStage.leaf => 'পাতা',
        WordGrowthStage.flower => 'ফুল',
      };

  String get labelEn => switch (this) {
        WordGrowthStage.seed => 'Seed',
        WordGrowthStage.sprout => 'Sprout',
        WordGrowthStage.leaf => 'Leaf',
        WordGrowthStage.flower => 'Flower',
      };
}

class Mistake {
  final String editionDate;
  final int mcqNo;
  final String question;
  final String chosen;
  final String correct;
  final String? explanation;
  final String section;
  final bool isPractice;

  /// ISO-8601 timestamp of when the mistake was made (features 7–9,
  /// 2026-11-27). Null for mistakes saved before this field existed —
  /// those count as "older than a week" for the Hardest-this-week
  /// board, never as this week's misses.
  final String? at;

  const Mistake({
    required this.editionDate,
    required this.mcqNo,
    required this.question,
    required this.chosen,
    required this.correct,
    this.explanation,
    required this.section,
    this.isPractice = false,
    this.at,
  });

  Map<String, dynamic> toJson() => {
        'editionDate': editionDate,
        'mcqNo': mcqNo,
        'question': question,
        'chosen': chosen,
        'correct': correct,
        'explanation': explanation,
        'section': section,
        'isPractice': isPractice,
        if (at != null) 'at': at,
      };

  factory Mistake.fromJson(Map<String, dynamic> json) {
    return Mistake(
      editionDate: json['editionDate'] as String? ?? '',
      mcqNo: json['mcqNo'] is int
          ? json['mcqNo'] as int
          : int.tryParse('${json['mcqNo']}') ?? 0,
      question: json['question'] as String? ?? '',
      chosen: json['chosen'] as String? ?? '',
      correct: json['correct'] as String? ?? '',
      explanation: json['explanation'] as String?,
      section: json['section'] as String? ?? '',
      isPractice: json['isPractice'] as bool? ?? false,
      at: json['at'] as String?,
    );
  }
}

class QuizResult {
  final String editionDate;
  final String mode; // 'edition' or 'practice'
  final int score;
  final int total;
  final String timestamp;

  /// ADDENDUM Worker 6 — per-topic results for this quiz, one entry
  /// per question: "topic:1" (correct) or "topic:0" (wrong). Topic
  /// ids are 'english' (vocabulary / phrase / word-practice
  /// questions) or 'current-affairs' (edition MCQs in the Current
  /// Affairs section). 'current-affairs' is a COMBINED bucket: the
  /// edition MCQs do not say which syllabus subject each question
  /// tests, so one Current Affairs answer counts toward BOTH
  /// Bangladesh affairs and International affairs when readiness is
  /// computed (see [AppState.topicMastery]) — an approximation, said
  /// plainly in the UI. Older results saved before this field
  /// existed load with an empty list.
  final List<String> topicResults;

  const QuizResult({
    required this.editionDate,
    required this.mode,
    required this.score,
    required this.total,
    required this.timestamp,
    this.topicResults = const [],
  });

  Map<String, dynamic> toJson() => {
        'editionDate': editionDate,
        'mode': mode,
        'score': score,
        'total': total,
        'timestamp': timestamp,
        if (topicResults.isNotEmpty) 'topics': topicResults,
      };

  factory QuizResult.fromJson(Map<String, dynamic> json) {
    final rawTopics = json['topics'];
    final topics = <String>[];
    if (rawTopics is List) {
      for (final t in rawTopics) {
        final s = t.toString();
        if (s.contains(':')) topics.add(s);
      }
    }
    return QuizResult(
      editionDate: json['editionDate'] as String? ?? '',
      mode: json['mode'] as String? ?? 'edition',
      score: json['score'] is int
          ? json['score'] as int
          : int.tryParse('${json['score']}') ?? 0,
      total: json['total'] is int
          ? json['total'] as int
          : int.tryParse('${json['total']}') ?? 0,
      timestamp: json['timestamp'] as String? ?? '',
      topicResults: topics,
    );
  }
}

/// ADDENDUM Worker 6 — one scheduled review. [due] is 'yyyy-MM-dd',
/// [stage] 0/1/2/3 = the next check is in 1 / 7 / 30 / 30 days,
/// [kind] is 'word' | 'recall' | 'mistake'.
class ReviewScheduleEntry {
  final String due;
  final int stage;
  final String kind;

  const ReviewScheduleEntry({
    required this.due,
    required this.stage,
    required this.kind,
  });

  Map<String, dynamic> toJson() => {'due': due, 'stage': stage, 'kind': kind};

  factory ReviewScheduleEntry.fromJson(Map<String, dynamic> json) {
    final stage = json['stage'];
    return ReviewScheduleEntry(
      due: json['due'] as String? ?? '',
      stage: stage is int ? stage : int.tryParse('$stage') ?? 0,
      kind: json['kind'] as String? ?? 'word',
    );
  }
}

/// ADDENDUM Worker 6 — one answered retention check: the item was
/// due after [intervalDays] (1, 7 or 30) and the reader got it right
/// ([correct]) or not. [at] is an ISO-8601 timestamp.
class RetentionCheck {
  final String key;
  final int intervalDays;
  final bool correct;
  final String at;

  const RetentionCheck({
    required this.key,
    required this.intervalDays,
    required this.correct,
    required this.at,
  });

  Map<String, dynamic> toJson() => {
        'k': key,
        'interval': intervalDays,
        'correct': correct ? 1 : 0,
        'at': at,
      };

  factory RetentionCheck.fromJson(Map<String, dynamic> json) {
    final interval = json['interval'];
    final correct = json['correct'];
    return RetentionCheck(
      key: json['k'] as String? ?? '',
      intervalDays: interval is int ? interval : int.tryParse('$interval') ?? 1,
      correct: correct == 1 || correct == true || correct == '1',
      at: json['at'] as String? ?? '',
    );
  }
}

/// ADDENDUM Worker 6 — one row of the due / upcoming review queue,
/// as shown by the Revision Deck. [kind] is 'word' | 'recall' |
/// 'mistake'. For words [headword] is set; for recall prompts
/// [storyId] + [promptIndex] (+ [isExamQa]) locate the prompt in the
/// loaded editions; for mistakes [mistake] carries the question.
/// Rudro 2026-12-19 — one missed story practice card (আবার পড়ব)
/// persisted for revision. Stored verbatim (question + answer +
/// story headline) so it stays reviewable even after its edition
/// leaves the 7-edition revision window. Separate storage and
/// scheduling from the word SRS / review_schedule ladder: this
/// never touches existing SRS entries.
class MissedStudyCard {
  final String key;
  final String editionDate;
  final String storyId;
  final String headline;
  final String question;
  final String answer;
  final String lang;
  final String due;
  final int stage;
  final int misses;
  final String lastMissed;

  const MissedStudyCard({
    required this.key,
    required this.editionDate,
    required this.storyId,
    required this.headline,
    required this.question,
    required this.answer,
    required this.lang,
    required this.due,
    required this.stage,
    required this.misses,
    required this.lastMissed,
  });

  MissedStudyCard copyWith({String? due, int? stage, int? misses,
      String? lastMissed, String? headline, String? answer}) =>
      MissedStudyCard(
        key: key,
        editionDate: editionDate,
        storyId: storyId,
        headline: headline ?? this.headline,
        question: question,
        answer: answer ?? this.answer,
        lang: lang,
        due: due ?? this.due,
        stage: stage ?? this.stage,
        misses: misses ?? this.misses,
        lastMissed: lastMissed ?? this.lastMissed,
      );

  Map<String, dynamic> toJson() => {
        'k': key,
        'edition': editionDate,
        'story': storyId,
        'headline': headline,
        'q': question,
        'a': answer,
        'lang': lang,
        'due': due,
        'stage': stage,
        'misses': misses,
        'last': lastMissed,
      };

  factory MissedStudyCard.fromJson(Map<String, dynamic> json) {
    int asInt(Object? v) => v is int ? v : int.tryParse('$v') ?? 0;
    return MissedStudyCard(
      key: json['k'] as String? ?? '',
      editionDate: json['edition'] as String? ?? '',
      storyId: json['story'] as String? ?? '',
      headline: json['headline'] as String? ?? '',
      question: json['q'] as String? ?? '',
      answer: json['a'] as String? ?? '',
      lang: json['lang'] as String? ?? 'bn',
      due: json['due'] as String? ?? '',
      stage: asInt(json['stage']),
      misses: asInt(json['misses']),
      lastMissed: json['last'] as String? ?? '',
    );
  }
}

class ReviewQueueItem {
  final String kind;
  final String key;
  final String due;
  final int intervalDays;
  final String? editionDate;
  final String? headword;
  final String? storyId;
  final int? promptIndex;
  final bool isExamQa;
  final Mistake? mistake;
  final MissedStudyCard? missedCard;

  const ReviewQueueItem({
    required this.kind,
    required this.key,
    required this.due,
    required this.intervalDays,
    this.editionDate,
    this.headword,
    this.storyId,
    this.promptIndex,
    this.isExamQa = false,
    this.mistake,
    this.missedCard,
  });
}

/// ADDENDUM Worker 6 — one free-recall prompt, taken verbatim from
/// a story's own recall cards (`recall_cards`) or exam Q&A
/// (`exam_qa`). Nothing is invented: a prompt with an empty question
/// or answer is never collected.
class FreeRecallPrompt {
  final String editionDate;
  final String storyId;
  final int index;
  final bool isExamQa;
  final String question;
  final String answer;

  const FreeRecallPrompt({
    required this.editionDate,
    required this.storyId,
    required this.index,
    required this.isExamQa,
    required this.question,
    required this.answer,
  });

  String get key =>
      '$editionDate:$storyId:${isExamQa ? 'examqa' : 'recall'}$index';
}

/// ADDENDUM Worker 6 — readiness for one syllabus subject.
/// [mastery] is null when the topic has never been tested (shown as
/// "not yet tested", never as 0%). Otherwise 0–100: accuracy
/// (correct / attempted from stored quiz topic results) multiplied
/// by a recency factor — 1.0 answered in the last 7 days, 0.85 in
/// the last 30 days, 0.7 older — so stale accuracy fades instead of
/// pretending to be current.
class TopicMastery {
  final String subjectId;
  final String nameBn;
  final int marks;
  final int attempted;
  final int correct;
  final DateTime? lastAnswered;
  final double? mastery;

  const TopicMastery({
    required this.subjectId,
    required this.nameBn,
    required this.marks,
    required this.attempted,
    required this.correct,
    required this.lastAnswered,
    required this.mastery,
  });

  /// Accuracy 0–100, or null when never attempted.
  double? get accuracy => attempted == 0 ? null : correct / attempted * 100;
}

/// Features 7–9 (2026-11-27) — marks-weighted coverage of ONE
/// syllabus subject, from the active weights table (never hardcoded).
/// [coverage] is the fraction of the subject's LINKED items actually
/// studied (mapped stories read + linked quiz questions answered),
/// or null when the subject has no linked items at all — that is
/// "not yet verified/tested", never 0% mastery. [marksCovered] is
/// marks × coverage, so a 30-mark subject counts double a 15-mark one.
class SubjectCoverage {
  final String subjectId;
  final String nameBn;
  final int marks;
  final int storiesLinked;
  final int storiesRead;
  final int quizLinked;
  final int quizAttempted;
  final double? coverage;

  const SubjectCoverage({
    required this.subjectId,
    required this.nameBn,
    required this.marks,
    required this.storiesLinked,
    required this.storiesRead,
    required this.quizLinked,
    required this.quizAttempted,
    required this.coverage,
  });

  /// Linked items of any kind (stories + quiz questions).
  int get linked => storiesLinked + quizLinked;

  /// Studied items, capped at the linked count (retakes of one
  /// question must not count twice).
  int get studied {
    final s = storiesRead + quizAttempted;
    return s > linked ? linked : s;
  }

  /// Marks covered by this subject (0 when nothing is linked).
  double get marksCovered => coverage == null ? 0 : marks * coverage!;
}

/// Features 7–9 (2026-11-27) — one of the reader's own most-missed
/// questions this week. Computed ONLY from the Mistake Bank on this
/// device: [missCount] is how many times THIS question was missed in
/// the last 7 days, [totalMissCount] how many times in total. There
/// are no other users' numbers here by design.
class HardestMiss {
  final String question;
  final String correct;
  final String? explanation;
  final String section;
  final String editionDate;
  final int mcqNo;
  final int missCount;
  final int totalMissCount;
  final String? lastMissed;

  const HardestMiss({
    required this.question,
    required this.correct,
    this.explanation,
    required this.section,
    required this.editionDate,
    required this.mcqNo,
    required this.missCount,
    required this.totalMissCount,
    this.lastMissed,
  });
}

/// A downloaded edition list whose apply was deferred because the
/// reader was mid-story/quiz when auto-sync landed (2026-12-21).
/// Applied on return to the shell or when the notice is tapped —
/// never yanked under the reader.
class PendingEditionLoad {
  final List<Edition> editions;
  final int correctConsecutive;
  final String? correctRule;
  final Set<String> bundledDates;
  const PendingEditionLoad({
    required this.editions,
    required this.correctConsecutive,
    required this.correctRule,
    required this.bundledDates,
  });
}

class AppState extends ChangeNotifier {
  static const _kLang = 'lang';
  // News language (2026-11-29): persisted separately from the
  // interface language; see [newsLang].
  static const _kNewsLang = 'news_lang';
  static const _kDark = 'dark_mode';
  static const _kEdition = 'selected_edition';
  static const _kBookmarkedStories = 'bookmarks_stories';
  static const _kBookmarkedWords = 'bookmarks_words';
  static const _kMistakes = 'mistakes';
  static const _kQuizHistory = 'quiz_history';
  static const _kReviewedRevision = 'reviewed_revision';
  static const _kFontScale = 'font_scale';
  static const _kRecentSearches = 'recent_searches';
  static const _kReadStories = 'read_stories';
  // Memory Bridge (2026-11-27): first-read dates + dismissed
  // bridges. read_dates_v1: JSON list {k, d} — k is the story key
  // "editionDate:storyId" (same key as read_stories), d is the
  // first-read date 'yyyy-MM-dd' (earliest kept on re-read).
  // dismissed_bridges_v1: story keys whose bridge card the reader
  // dismissed (hidden for that story on reopen).
  static const _kReadDates = 'read_dates_v1';
  static const _kDismissedBridges = 'dismissed_bridges_v1';
  static const _kRecallKnown = 'recall_known';
  static const _kRecallUnknown = 'recall_unknown';
  static const _kWordKnown = 'word_known';
  static const _kWordDue = 'word_unknown_due';
  static const _kOnboardingDone = 'onboarding_done';
  static const _kUserGoal = 'user_goal';
  static const _kUiConfigRaw = 'ui_config_raw';
  static const _kUiConfigFetchedAt = 'ui_config_fetched_at';
  static const _kUiConfigVersion = 'ui_config_version';
  static const _kUiConfigUrl = 'ui_config_url';
  static const _kDismissedAnnouncements = 'dismissed_announcements';
  static const _kWrittenDrafts = 'written_drafts';
  static const _kQuizConfidence = 'quiz_confidence';
  static const _kWordReviewCounts = 'word_review_counts';
  static const _kGuessCorrectWords = 'guess_correct_words';
  static const _kMapBranchesOpened = 'map_branches_opened';
  // ADDENDUM Worker 6 — adaptive review loop (1/7/30-day retention
  // checks) + Mistake Bank + readiness. New keys only; nothing old
  // is renamed, so existing installs keep their data.
  // review_schedule_v1: JSON list {k, due, stage, kind} — one entry
  // per reviewed item (word / recall prompt / mistake). due is
  // 'yyyy-MM-dd'; stage 0/1/2/3 = next check in 1/7/30/30 days.
  static const _kReviewSchedule = 'review_schedule_v1';
  // retention_checks_v1: JSON list {k, interval, correct, at} — one
  // row per answered retention check (interval = 1, 7 or 30 days).
  static const _kRetentionLog = 'retention_checks_v1';
  // mistake_streaks_v1: JSON list {k, n} — consecutive correct
  // retries per mistake; 3 in a row clears it (see Mistake Bank).
  static const _kMistakeStreaks = 'mistake_streaks_v1';
  // mistakes_cleared_v1: int — mistakes cleared by 3-in-a-row.
  static const _kMistakesCleared = 'mistakes_cleared_v1';
  // exam_track: written by onboarding (Worker 5). Values
  // 'bcs-general' | 'bcs-51st-special' | 'bank'. Absent = default
  // 'bcs-general' (50th BCS general table). Read defensively.
  static const _kExamTrack = 'exam_track';
  // Phase 3 (UI renovation, §9.10 / §7.5 / §8.4): the theme mode
  // ('system' | 'light' | 'dark'), the remembered reading tier
  // ('30s' | '2min' | 'detailed') and the Compact density setting.
  // New keys only; nothing old is renamed.
  static const _kThemeMode = 'theme_mode';
  static const _kReadingTier = 'reading_tier';
  static const _kCompactDensity = 'compact_density';
  // Colour theme picker (2026-11-29): the palette id
  // ('neobrutalist' default + the 8 drafted palettes).
  static const _kColorTheme = 'color_theme';
  // Bengali font picker (2026-11-29): the Bengali body family
  // ('NotoSansBengali' default; picker families in
  // NeoFonts.pickerFamilies).
  static const _kBanglaFont = 'bangla_font';
  // Missed story practice cards (Rudro 2026-12-19): NEW key only,
  // existing user data untouched. JSON list of MissedStudyCard.
  static const _kMissedStudyCards = 'missed_study_cards_v1';
  static const int missedStudyCardCap = 200;

  SharedPreferences? _prefs;

  /// Interface language (Rudro, 2026-11-29): the app's chrome —
  /// settings labels, tab names, feature names, buttons — is
  /// English. 'en' is the default; a saved preference is always
  /// respected. News content does NOT follow this: it follows
  /// [newsLang] (Bengali by default). The 26 Nov 'English by
  /// default' rule was about the interface, not the news.
  String lang = 'en';

  /// News language (Rudro, 2026-11-29): the language news content
  /// is shown in — headline, gist, summary, key facts,
  /// explanations, timelines. Default 'bn': Bangladeshi students
  /// read the news in Bengali; the Settings toggle switches THIS,
  /// never the interface language. Persisted under 'news_lang'. A
  /// fresh install with no stored news language inherits the
  /// stored interface language when there is one ('en' → English
  /// news, 'bn' → Bengali news), otherwise Bengali — so an
  /// existing saved preference keeps working, it is never reset.
  String newsLang = 'bn';
  bool darkMode = false;

  /// Phase 3 (UI renovation §9.10): the theme the reader chose.
  /// Default [ThemeMode.system] — Light/Dark follow the OS until
  /// the reader picks Light or Dark in Settings. Persisted as the
  /// String 'system' / 'light' / 'dark' under 'theme_mode'.
  /// [darkMode] stays as the READABLE effective-dark flag: true
  /// when the app is actually rendering dark (explicit dark, or
  /// system + a dark OS). main.dart recomputes it from the OS
  /// brightness on every build; setters below keep it in sync for
  /// explicit choices.
  ThemeMode themeMode = ThemeMode.system;

  /// Colour theme picker (2026-11-29): the palette id the reader
  /// chose. Default 'neobrutalist' (the live app's palette).
  /// Persisted under 'color_theme'; an unknown / stale stored
  /// value falls back to the default on load, never stored.
  String colorTheme = defaultPaletteId;

  /// Bengali font picker (2026-11-29): the Bengali body family
  /// the reader chose. Default 'NotoSansBengali' (the neutral
  /// default — Rudro has NOT confirmed Lipishree as the default).
  /// Persisted under 'bangla_font'; an unknown / stale stored
  /// value falls back to the default on load, never stored.
  String banglaFont = AppFonts.defaultBengaliFamily;

  /// Phase 3 (UI renovation §7.5, D2-4): the reader's last tier.
  /// '30s' | '2min' | 'detailed'. Default '2min' (§8.1 Level 1).
  String readingTier = '2min';

  /// Phase 3 (UI renovation §8.4): Compact density. Default false
  /// (Comfortable). Compact multiplies vertical padding by 0.75,
  /// hides captions under rows and uses 15 sp body — never below
  /// 12 sp text or 44 dp targets (enforced by NirjasDensity).
  bool compactDensity = false;

  /// In-app font-size multiplier (0.9 / 1.0 / 1.15 / 1.3). It scales the
  /// system text size, so accessibility settings are respected, not
  /// replaced. Default 1.0.
  double fontScale = 1.0;

  /// M3 design profiles: global appearance pickers edit the
  /// active profile (ownership rule — profile is source of
  /// truth, prefs are the rollback mirror). The shell wires
  /// this sink to the profile controller; null in tests that
  /// do not exercise profiles.
  void Function(UiAppearance edit)? onAppearanceEdited;
  bool _applyingProfileAppearance = false;

  void _reportAppearanceEdit(UiAppearance edit) {
    if (_applyingProfileAppearance) return;
    onAppearanceEdited?.call(edit);
  }

  /// Applies an activated design profile's appearance snapshot
  /// exactly (palette/font/theme/density/scale + Remember
  /// presentation mirror). Setters persist the mirror prefs;
  /// the edit sink is suppressed so applying never writes back
  /// into the profile being activated.
  void applyDesignAppearance(UiAppearance a) {
    _applyingProfileAppearance = true;
    try {
      if (a.paletteId != null) setColorTheme(a.paletteId!);
      if (a.banglaFont != null) setBanglaFont(a.banglaFont!);
      if (a.themeMode != null) {
        setThemeMode(switch (a.themeMode) {
          'light' => ThemeMode.light,
          'dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        });
      }
      if (a.compactDensity != null) setCompactDensity(a.compactDensity!);
      if (a.fontScale != null) setFontScale(a.fontScale!);
      if (a.rememberPresentation != null) {
        unawaited(_prefs?.setString(
            'remember_presentation', a.rememberPresentation!));
      }
    } finally {
      _applyingProfileAppearance = false;
    }
    notifyListeners();
  }

  String? selectedEditionDate;

  /// Recent search queries, newest first, max 8.
  final List<String> recentSearches = [];

  final Set<String> bookmarkedStories = {};
  final Set<String> bookmarkedWords = {};
  final List<Mistake> mistakes = [];
  final List<QuizResult> quizHistory = [];
  final Set<String> reviewedRevision = {};

  /// Stories the reader marked "পড়া হয়েছে" (story screen bottom bar).
  final Set<String> readStories = {};

  /// Memory Bridge (2026-11-27): first-read date per story key
  /// ("editionDate:storyId"), 'yyyy-MM-dd'. Only stories marked
  /// read AFTER this landed carry a date; older entries have no
  /// date and the bridge says "you read this before" instead of
  /// inventing one. Kept locally in SharedPreferences, never sent
  /// anywhere (there is no server).
  final Map<String, String> readDates = {};

  /// Memory Bridge (2026-11-27): story keys whose bridge card the
  /// reader dismissed. Dismissing hides the card for that story;
  /// reopening the story must not reshow it.
  final Set<String> dismissedBridges = {};

  /// Story self-test (cloze) results, per card: keys are
  /// "editionDate:storyId:cloze0" etc. A card is in exactly one set.
  final Set<String> recallKnown = {};
  final Set<String> recallUnknown = {};

  /// Word SRS (Phase 3): per-word জানি / জানি না, keyed by
  /// "editionDate:headword" (same key scheme as bookmarks).
  /// Known words stay out of revision. Unknown words carry a due
  /// date and a stage: stage 1 -> due in 1 day, stage 2 -> 3 days,
  /// stage 3 -> 7 days (later "জানি না" taps stay at 7 days).
  final Set<String> wordKnown = {};

  /// Unknown-word due dates: key -> 'yyyy-MM-dd'.
  final Map<String, String> wordDueDates = {};

  /// Unknown-word stages: key -> 1, 2 or 3.
  final Map<String, int> wordUnknownStages = {};

  List<Edition> editions = [];

  /// Dates of the editions actually bundled in the APK (set by the
  /// loader). Distinct from [editions], which also holds downloaded
  /// dates: the download check needs the true bundled set to tell a
  /// bundled-only edition (updates via APK) from a downloaded one
  /// (re-checked conditionally) and a correction from a new daily.
  Set<String> bundledEditionDates = {};
  int correctConsecutive = 0;
  String? correctRule;

  /// A newer app version advertised by GitHub (see
  /// services/app_update_service.dart). Null when up to date or
  /// when the check could not run. Shown as a banner on Home.
  UpdateInfo? availableUpdate;

  /// Auto-sync arrival notice (2026-12-21): date of a genuinely new
  /// edition that arrived while the app was foregrounded (or was
  /// discovered notify-only under low-data). Shown as a quiet
  /// in-app banner; never navigates by itself. Null = no notice.
  String? newEditionNoticeDate;

  /// True when [newEditionNoticeDate] is only discovered, not yet
  /// downloaded (low-data automatic sync): tapping downloads first.
  bool newEditionNoticeNeedsDownload = false;

  /// Deferred edition-list apply (reader was busy). See
  /// [PendingEditionLoad].
  PendingEditionLoad? pendingEditionLoad;

  void showNewEditionNotice(String date, {bool needsDownload = false}) {
    newEditionNoticeDate = date;
    newEditionNoticeNeedsDownload = needsDownload;
    notifyListeners();
  }

  void dismissNewEditionNotice() {
    if (newEditionNoticeDate == null) return;
    newEditionNoticeDate = null;
    newEditionNoticeNeedsDownload = false;
    notifyListeners();
  }

  void deferEditionLoad(PendingEditionLoad load) {
    pendingEditionLoad = load;
    notifyListeners();
  }

  /// Applies a deferred load if present. [selectNewest] only when
  /// the reader tapped the notice's Read action; a plain return to
  /// the shell keeps their current edition selected.
  Future<bool> applyPendingEditionLoad({bool selectNewest = false}) async {
    final pending = pendingEditionLoad;
    if (pending == null) return false;
    pendingEditionLoad = null;
    await setEditions(
      pending.editions,
      pending.correctConsecutive,
      pending.correctRule,
      bundledDates: pending.bundledDates,
      autoSelectNewest: selectNewest,
    );
    return true;
  }

  /// Remote UI config (2026-11-26 §5). Defaults until the fetch in
  /// [loadUiConfig] replaces it; never null, so Home always renders.
  UiConfig uiConfig = UiConfig.defaults();

  /// ISO-8601 timestamp of the last successful config fetch, or
  /// null when the config came from the bundled asset / defaults.
  String? uiConfigFetchedAt;

  /// Onboarding (Splash → Onboarding → Goal Pick → Home) shown once.
  bool onboardingDone = false;

  /// The reader's goal from Goal Pick: 'bcs' | 'bank' | 'current'.
  /// Stored locally, used to order Home sections; remote config
  /// can override the order.
  String? userGoal;

  /// Announcement ids the reader dismissed (persisted).
  final Set<String> dismissedAnnouncements = {};

  /// Written-practice drafts, keyed "editionDate:storyId:index",
  /// saved locally only (no backend, no evaluation).
  final Map<String, String> writtenDrafts = {};

  /// UI Directions §6: confidence per quiz answer, keyed
  /// "editionDate:mode:questionIndex" → "level:correct"
  /// (level = guess|maybe|know, correct = 1|0). Only answers where
  /// the reader actually tapped a confidence level are recorded —
  /// an unanswered confidence prompt records nothing.
  final Map<String, String> quizConfidenceMap = {};

  /// UI Directions §3: how many times each word has been reviewed
  /// (জানি / জানি না taps + revision-tab reviews), keyed by
  /// "editionDate:headword". The growth stage is derived from this
  /// count (see [wordReviewCount] / [growthStage]).
  final Map<String, int> wordReviewCounts = {};

  /// UI Directions §6: words whose latest quiz/practice answer was
  /// correct AND marked Guess — they return to the front of the
  /// revision queue ([orderedDueRevisionWords]). Keyed by
  /// "editionDate:headword".
  final Set<String> guessCorrectWords = {};

  /// UI Directions §2/§7: knowledge-map branches the reader opened
  /// ("Explore this branch" / node bottom sheet). A plain counter —
  /// the map screen calls [recordMapBranchOpened].
  int mapBranchesOpened = 0;

  // --- ADDENDUM Worker 6: adaptive review loop + Mistake Bank ---

  /// Expanding review intervals in days, by stage: a correct
  /// answer moves the item to the next stage (1 → 7 → 30 days, then
  /// a 30-day check again once retained). A wrong answer resets the
  /// item to stage 0 (due again in 1 day).
  static const List<int> reviewIntervalsDays = [1, 7, 30, 30];

  /// Per-item review schedule, keyed by item key
  /// ("editionDate:headword" for words, "editionDate:storyId:
  /// recall0/examqa0" for prompts, [mistakeKey] for mistakes).
  final Map<String, ReviewScheduleEntry> reviewSchedule = {};

  /// Answered retention checks, newest last (capped at 500 rows).
  final List<RetentionCheck> retentionLog = [];

  /// Consecutive correct retries per mistake, keyed by
  /// [mistakeKey]. 3 in a row clears the mistake.
  final Map<String, int> mistakeStreaks = {};

  /// How many mistakes have been cleared by 3 correct retries in
  /// a row (lifetime counter; clearing the deck does not reset it).
  int mistakesClearedCount = 0;

  /// Missed story practice cards awaiting revision, keyed by
  /// [missedStudyCardKey]. Own schedule; word SRS untouched.
  final Map<String, MissedStudyCard> missedStudyCards = {};

  /// Syllabus weights tables loaded from
  /// assets/syllabus-weights.json (never hard-coded). Empty until
  /// [loadSyllabusWeights] runs in [init]; every readiness getter
  /// treats an empty list as "weights not loaded yet".
  List<SyllabusWeights> syllabusTables = [];

  /// Records a newer version (or clears it); notifies listeners.
  void setAvailableUpdate(UpdateInfo? info) {
    availableUpdate = info;
    notifyListeners();
  }

  /// Hides the update banner for this session (it returns on the
  /// next launch while a newer version is still available).
  void dismissUpdate() {
    availableUpdate = null;
    notifyListeners();
  }

  Edition? get selectedEdition {
    if (editions.isEmpty) return null;
    if (selectedEditionDate == null) return editions.first;
    return editions.firstWhere(
      (e) => e.date == selectedEditionDate,
      orElse: () => editions.first,
    );
  }

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    lang = _prefs!.getString(_kLang) ?? 'en';
    // News language: a stored choice wins; otherwise inherit the
    // stored interface language ('en' → English news); a fresh
    // install with nothing stored reads the news in Bengali.
    newsLang =
        _prefs!.getString(_kNewsLang) ?? _prefs!.getString(_kLang) ?? 'bn';
    darkMode = _prefs!.getBool(_kDark) ?? false;
    // Theme mode (Phase 3): a stored value wins. Otherwise migrate
    // the old boolean — an explicit stored light/dark choice becomes
    // an explicit theme; a fresh install (no stored choice) keeps
    // the system default.
    final storedTheme = _prefs!.getString(_kThemeMode);
    if (storedTheme != null) {
      themeMode = switch (storedTheme) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
    } else if (_prefs!.containsKey(_kDark)) {
      themeMode = darkMode ? ThemeMode.dark : ThemeMode.light;
    }
    // Keep the readable effective-dark flag in sync with an
    // explicit theme. For system it stays at the last stored
    // value here; main.dart recomputes it from the OS brightness
    // on every build.
    if (themeMode == ThemeMode.dark) {
      darkMode = true;
    } else if (themeMode == ThemeMode.light) {
      darkMode = false;
    }
    final storedTier = _prefs!.getString(_kReadingTier);
    if (storedTier != null &&
        (storedTier == '30s' ||
            storedTier == '2min' ||
            storedTier == 'detailed')) {
      readingTier = storedTier;
    }
    compactDensity = _prefs!.getBool(_kCompactDensity) ?? false;
    // Colour theme (2026-11-29): a stored id wins when it names
    // a known palette; anything else (stale, unknown) falls back
    // to the neobrutalist default and is NOT re-stored.
    final storedPalette = _prefs!.getString(_kColorTheme);
    colorTheme =
        isKnownPaletteId(storedPalette) ? storedPalette! : defaultPaletteId;
    setActivePaletteById(colorTheme);
    // Bengali font (2026-11-29): a stored family wins when it is
    // the default or one of the offered picker families;
    // anything else falls back to the default, never re-stored.
    final storedFont = _prefs!.getString(_kBanglaFont);
    banglaFont = (storedFont != null &&
            (storedFont == AppFonts.defaultBengaliFamily ||
                NeoFonts.isOffered(storedFont)))
        ? storedFont
        : AppFonts.defaultBengaliFamily;
    AppFonts.setBengaliFamily(banglaFont);
    fontScale = _prefs!.getDouble(_kFontScale) ?? 1.0;
    onboardingDone = _prefs!.getBool(_kOnboardingDone) ?? false;
    userGoal = _prefs!.getString(_kUserGoal);
    dismissedAnnouncements
        .addAll(_prefs!.getStringList(_kDismissedAnnouncements) ?? const []);
    for (final raw in _prefs!.getStringList(_kWrittenDrafts) ?? const []) {
      try {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        final k = m['k'] as String?;
        final v = m['v'] as String?;
        if (k != null && v != null) writtenDrafts[k] = v;
      } catch (_) {}
    }
    for (final raw in _prefs!.getStringList(_kQuizConfidence) ?? const []) {
      try {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        final k = m['k'] as String?;
        final v = m['v'] as String?;
        if (k != null && v != null) quizConfidenceMap[k] = v;
      } catch (_) {}
    }
    for (final raw in _prefs!.getStringList(_kWordReviewCounts) ?? const []) {
      try {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        final k = m['k'] as String?;
        final n = m['n'] is int ? m['n'] as int : int.tryParse('${m['n']}');
        if (k != null && n != null) wordReviewCounts[k] = n;
      } catch (_) {}
    }
    guessCorrectWords
        .addAll(_prefs!.getStringList(_kGuessCorrectWords) ?? const []);
    mapBranchesOpened = _prefs!.getInt(_kMapBranchesOpened) ?? 0;
    // Worker 6: review schedule, retention log, mistake streaks.
    for (final raw in _prefs!.getStringList(_kReviewSchedule) ?? const []) {
      try {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        final k = m['k'] as String?;
        if (k != null) {
          reviewSchedule[k] = ReviewScheduleEntry.fromJson(m);
        }
      } catch (_) {}
    }
    for (final raw in _prefs!.getStringList(_kRetentionLog) ?? const []) {
      try {
        retentionLog.add(
            RetentionCheck.fromJson(jsonDecode(raw) as Map<String, dynamic>));
      } catch (_) {}
    }
    for (final raw in _prefs!.getStringList(_kMistakeStreaks) ?? const []) {
      try {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        final k = m['k'] as String?;
        final n = m['n'] is int ? m['n'] as int : int.tryParse('${m['n']}');
        if (k != null && n != null) mistakeStreaks[k] = n;
      } catch (_) {}
    }
    mistakesClearedCount = _prefs!.getInt(_kMistakesCleared) ?? 0;
    for (final raw in _prefs!.getStringList(_kMissedStudyCards) ?? const []) {
      try {
        final card = MissedStudyCard.fromJson(
            jsonDecode(raw) as Map<String, dynamic>);
        if (card.key.isNotEmpty &&
            card.question.trim().isNotEmpty &&
            card.answer.trim().isNotEmpty &&
            DateTime.tryParse(card.due) != null) {
          missedStudyCards[card.key] = card;
        }
      } catch (_) {}
    }
    // Merge fix (2026-11-26): do NOT await the syllabus-weights asset
    // load here. Awaiting rootBundle inside init() hangs tests that
    // call init() in a testWidgets body without pumping first (the
    // fake-async zone never advances the asset load — the cloze test
    // timed out on exactly this). Fire-and-forget instead; the tables
    // arrive during the first pump and readiness getters fall back to
    // the built-in 50th table until then. Errors are swallowed inside
    // loadSyllabusWeights (tables stay empty on failure).
    unawaited(loadSyllabusWeights().then((_) => notifyListeners()));
    // Features 7–9: the fact ledger loads the same way; superseded
    // facts re-enter the revision queue as due on load.
    unawaited(loadFactLedger().then((_) => notifyListeners()));
    uiConfigFetchedAt = _prefs!.getString(_kUiConfigFetchedAt);
    final cachedRaw = _prefs!.getString(_kUiConfigRaw);
    if (cachedRaw != null) {
      final parsed = UiConfig.parse(cachedRaw);
      if (parsed != null) uiConfig = parsed;
    }
    recentSearches.addAll(_prefs!.getStringList(_kRecentSearches) ?? const []);
    selectedEditionDate = _prefs!.getString(_kEdition);
    bookmarkedStories
        .addAll(_prefs!.getStringList(_kBookmarkedStories) ?? const []);
    bookmarkedWords
        .addAll(_prefs!.getStringList(_kBookmarkedWords) ?? const []);
    reviewedRevision
        .addAll(_prefs!.getStringList(_kReviewedRevision) ?? const []);
    readStories.addAll(_prefs!.getStringList(_kReadStories) ?? const []);
    // Memory Bridge: first-read dates + dismissed bridges.
    for (final raw in _prefs!.getStringList(_kReadDates) ?? const []) {
      try {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        final k = m['k'] as String?;
        final d = m['d'] as String?;
        if (k != null && d != null && DateTime.tryParse(d) != null) {
          readDates[k] = d;
        }
      } catch (_) {}
    }
    dismissedBridges
        .addAll(_prefs!.getStringList(_kDismissedBridges) ?? const []);
    recallKnown.addAll(_prefs!.getStringList(_kRecallKnown) ?? const []);
    recallUnknown.addAll(_prefs!.getStringList(_kRecallUnknown) ?? const []);
    wordKnown.addAll(_prefs!.getStringList(_kWordKnown) ?? const []);
    for (final raw in _prefs!.getStringList(_kWordDue) ?? const []) {
      try {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        final key = m['k'] as String?;
        final due = m['due'] as String?;
        final stage = m['stage'] is int
            ? m['stage'] as int
            : int.tryParse('${m['stage']}');
        if (key != null && due != null && stage != null) {
          wordDueDates[key] = due;
          wordUnknownStages[key] = stage;
        }
      } catch (_) {}
    }
    for (final raw in _prefs!.getStringList(_kMistakes) ?? const []) {
      try {
        mistakes.add(Mistake.fromJson(jsonDecode(raw) as Map<String, dynamic>));
      } catch (_) {}
    }
    for (final raw in _prefs!.getStringList(_kQuizHistory) ?? const []) {
      try {
        quizHistory
            .add(QuizResult.fromJson(jsonDecode(raw) as Map<String, dynamic>));
      } catch (_) {}
    }
    notifyListeners();
  }

  /// Loads a new edition list. The app always shows the newest
  /// available edition: whenever the newest date in the list is
  /// newer than the current selection (or there is no selection, or
  /// the selected date is gone), the selection moves to the newest
  /// and is persisted. A refresh that brings in today's edition
  /// therefore switches the screen to it on its own — the reader
  /// never has to pick the new day by hand. Within one session the
  /// date picker still lets the reader browse older editions; the
  /// next load or refresh returns to the newest.
  /// [autoSelectNewest] false (auto-sync arrival while browsing an
  /// older edition / deferred apply): keep the reader's selection;
  /// the new edition waits behind the in-app notice instead of
  /// stealing the screen.
  Future<void> setEditions(List<Edition> loaded, int correct, String? rule,
      {Set<String>? bundledDates, bool autoSelectNewest = true}) async {
    editions = loaded;
    if (bundledDates != null) bundledEditionDates = bundledDates;
    correctConsecutive = correct;
    correctRule = rule;
    String? newest;
    for (final e in editions) {
      if (newest == null || e.date.compareTo(newest) > 0) {
        newest = e.date;
      }
    }
    if (newest == null) {
      selectedEditionDate = null;
    } else if (selectedEditionDate == null ||
        !editions.any((e) => e.date == selectedEditionDate) ||
        (autoSelectNewest &&
            selectedEditionDate!.compareTo(newest) < 0)) {
      selectedEditionDate = newest;
      await _prefs?.setString(_kEdition, newest);
    }
    notifyListeners();
  }

  Future<void> setLang(String value) async {
    lang = value;
    await _prefs?.setString(_kLang, value);
    notifyListeners();
  }

  /// Switch the NEWS language ('bn' / 'en') — what the Settings
  /// language toggle changes (2026-11-29). The interface language
  /// ([lang]) is untouched: chrome stays English. Persisted under
  /// 'news_lang'; every news screen re-reads it on rebuild.
  Future<void> setNewsLang(String value) async {
    newsLang = value;
    await _prefs?.setString(_kNewsLang, value);
    notifyListeners();
  }

  Future<void> setDarkMode(bool value) async {
    // Kept for the existing Settings switch (Profile, another
    // group): an explicit toggle is an explicit theme, never
    // system. The legacy bool is still written so an older build
    // keeps working.
    setThemeMode(value ? ThemeMode.dark : ThemeMode.light);
    await _prefs?.setBool(_kDark, value);
  }

  /// Phase 3: set the theme mode, persist it as 'system' /
  /// 'light' / 'dark' and notify so every screen re-themes
  /// immediately (§10, §13.8). For an explicit choice [darkMode]
  /// is updated at once; for system, main.dart recomputes the
  /// effective value from the OS brightness on rebuild.
  void setThemeMode(ThemeMode mode) {
    themeMode = mode;
    _reportAppearanceEdit(UiAppearance(themeMode: mode.name));
    unawaited(_prefs?.setString(_kThemeMode, mode.name));
    if (mode != ThemeMode.system) darkMode = mode == ThemeMode.dark;
    notifyListeners();
  }

  /// Colour theme picker (2026-11-29): set the palette, persist
  /// its id and notify so every screen re-themes immediately
  /// (main.dart's AnimatedBuilder rebuilds the whole app — live
  /// preview, no restart). Unknown ids are ignored, never stored.
  void setColorTheme(String id) {
    if (!isKnownPaletteId(id)) return;
    colorTheme = id;
    _reportAppearanceEdit(UiAppearance(paletteId: id));
    setActivePaletteById(id);
    unawaited(_prefs?.setString(_kColorTheme, id));
    notifyListeners();
  }

  /// Bengali font picker (2026-11-29): set the Bengali body
  /// family, persist it and notify so every screen re-renders in
  /// the new face immediately (live preview, no restart).
  /// Unknown families are ignored, never stored. The English
  /// default (Gelasio) is fixed — this only changes Bengali text.
  void setBanglaFont(String family) {
    if (family != AppFonts.defaultBengaliFamily &&
        !NeoFonts.isOffered(family)) {
      return;
    }
    banglaFont = family;
    _reportAppearanceEdit(UiAppearance(banglaFont: family));
    AppFonts.setBengaliFamily(family);
    unawaited(_prefs?.setString(_kBanglaFont, family));
    notifyListeners();
  }

  /// Phase 3 (§7.5, D2-4): remember the reader's last tier.
  /// Invalid values are ignored, never stored.
  void setReadingTier(String tier) {
    if (tier != '30s' && tier != '2min' && tier != 'detailed') return;
    readingTier = tier;
    unawaited(_prefs?.setString(_kReadingTier, tier));
    notifyListeners();
  }

  /// Phase 3 (§8.4): Compact density on/off, persisted.
  void setCompactDensity(bool value) {
    compactDensity = value;
    _reportAppearanceEdit(UiAppearance(compactDensity: value));
    unawaited(_prefs?.setBool(_kCompactDensity, value));
    notifyListeners();
  }

  Future<void> setFontScale(double value) async {
    fontScale = value;
    _reportAppearanceEdit(UiAppearance(fontScale: value));
    await _prefs?.setDouble(_kFontScale, value);
    notifyListeners();
  }

  Future<void> addRecentSearch(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    recentSearches.remove(q);
    recentSearches.insert(0, q);
    if (recentSearches.length > 8) {
      recentSearches.removeRange(8, recentSearches.length);
    }
    await _prefs?.setStringList(_kRecentSearches, recentSearches);
    notifyListeners();
  }

  Future<void> clearRecentSearches() async {
    recentSearches.clear();
    await _prefs?.setStringList(_kRecentSearches, const []);
    notifyListeners();
  }

  // --- Quiz stats (computed from the saved quiz history only) ----------

  int get totalQuizzes => quizHistory.length;

  /// Best result by score ratio (ties: the most recent one).
  QuizResult? get bestResult {
    if (quizHistory.isEmpty) return null;
    QuizResult? best;
    for (final r in quizHistory) {
      if (r.total == 0) continue;
      if (best == null || r.score / r.total > best.score / best.total) {
        best = r;
      }
    }
    return best;
  }

  /// Mean score ratio across all saved quizzes, as a whole percent.
  int get averagePercent {
    final valid = quizHistory.where((r) => r.total > 0).toList();
    if (valid.isEmpty) return 0;
    var sum = 0.0;
    for (final r in valid) {
      sum += r.score / r.total;
    }
    return (sum / valid.length * 100).round();
  }

  /// Consecutive days with at least one quiz, ending today (or
  /// yesterday when today has no quiz yet — the streak is still alive).
  int get quizStreakDays {
    if (quizHistory.isEmpty) return 0;
    final days = <DateTime>{};
    for (final r in quizHistory) {
      final dt = DateTime.tryParse(r.timestamp);
      if (dt != null) days.add(DateTime(dt.year, dt.month, dt.day));
    }
    final now = DateTime.now();
    var day = DateTime(now.year, now.month, now.day);
    if (!days.contains(day)) {
      day = day.subtract(const Duration(days: 1));
    }
    var streak = 0;
    while (days.contains(day)) {
      streak++;
      day = day.subtract(const Duration(days: 1));
    }
    return streak;
  }

  Future<void> selectEdition(String date) async {
    selectedEditionDate = date;
    await _prefs?.setString(_kEdition, date);
    notifyListeners();
  }

  String storyKey(String editionDate, String storyId) =>
      '$editionDate:$storyId';
  String wordKey(String editionDate, String headword) =>
      '$editionDate:$headword';

  bool isStoryBookmarked(String editionDate, String storyId) =>
      bookmarkedStories.contains(storyKey(editionDate, storyId));

  bool isWordBookmarked(String editionDate, String headword) =>
      bookmarkedWords.contains(wordKey(editionDate, headword));

  Future<void> toggleStoryBookmark(String editionDate, String storyId) async {
    final key = storyKey(editionDate, storyId);
    if (bookmarkedStories.contains(key)) {
      bookmarkedStories.remove(key);
    } else {
      bookmarkedStories.add(key);
    }
    await _prefs?.setStringList(
        _kBookmarkedStories, bookmarkedStories.toList());
    notifyListeners();
  }

  Future<void> toggleWordBookmark(String editionDate, String headword) async {
    final key = wordKey(editionDate, headword);
    if (bookmarkedWords.contains(key)) {
      bookmarkedWords.remove(key);
    } else {
      bookmarkedWords.add(key);
    }
    await _prefs?.setStringList(_kBookmarkedWords, bookmarkedWords.toList());
    notifyListeners();
  }

  Future<void> addMistakes(List<Mistake> newMistakes) async {
    // Avoid exact duplicates from retaking the same quiz.
    for (final m in newMistakes) {
      final exists = mistakes.any((e) =>
          e.editionDate == m.editionDate &&
          e.mcqNo == m.mcqNo &&
          e.question == m.question &&
          e.isPractice == m.isPractice);
      if (!exists) {
        // Features 7–9: stamp when the mistake was made, so the
        // Hardest-this-week board can window it honestly. A mistake
        // that already carries a timestamp keeps it.
        final stamped = m.at == null
            ? Mistake(
                editionDate: m.editionDate,
                mcqNo: m.mcqNo,
                question: m.question,
                chosen: m.chosen,
                correct: m.correct,
                explanation: m.explanation,
                section: m.section,
                isPractice: m.isPractice,
                at: DateTime.now().toIso8601String(),
              )
            : m;
        mistakes.add(stamped);
        // Worker 6 — Mistake Bank: a fresh mistake is due in the
        // review queue at once (no schedule entry = due today) and
        // resurfaces until cleared by 3 correct retries in a row.
        mistakeStreaks.remove(mistakeKey(m));
        reviewSchedule.remove(mistakeKey(m));
      }
    }
    await _prefs?.setStringList(
        _kMistakes, mistakes.map((m) => jsonEncode(m.toJson())).toList());
    await _persistMistakeStreaks();
    await _persistReviewSchedule();
    notifyListeners();
  }

  Future<void> clearMistakes() async {
    for (final m in mistakes) {
      mistakeStreaks.remove(mistakeKey(m));
      reviewSchedule.remove(mistakeKey(m));
    }
    mistakes.clear();
    await _prefs?.setStringList(_kMistakes, const []);
    await _persistMistakeStreaks();
    await _persistReviewSchedule();
    notifyListeners();
  }

  Future<void> recordQuizResult(QuizResult result) async {
    quizHistory.insert(0, result);
    if (quizHistory.length > 50) {
      quizHistory.removeRange(50, quizHistory.length);
    }
    await _prefs?.setStringList(
        _kQuizHistory, quizHistory.map((r) => jsonEncode(r.toJson())).toList());
    notifyListeners();
  }

  Future<void> toggleReviewedRevision(
      String editionDate, String headword) async {
    final key = wordKey(editionDate, headword);
    if (reviewedRevision.contains(key)) {
      reviewedRevision.remove(key);
    } else {
      reviewedRevision.add(key);
      // A revision review counts toward the word's growth (§3).
      wordReviewCounts[key] = (wordReviewCounts[key] ?? 0) + 1;
      await _persistWordReviewCounts();
    }
    await _prefs?.setStringList(_kReviewedRevision, reviewedRevision.toList());
    notifyListeners();
  }

  bool isRevisionReviewed(String editionDate, String headword) =>
      reviewedRevision.contains(wordKey(editionDate, headword));

  // --- Word garden growth (§3) + quiz confidence (§6) --------------

  Future<void> _persistWordReviewCounts() async {
    await _prefs?.setStringList(
      _kWordReviewCounts,
      wordReviewCounts.entries
          .map((e) => jsonEncode({'k': e.key, 'n': e.value}))
          .toList(),
    );
  }

  /// How many times a word has been reviewed. The persisted count
  /// wins; words reviewed before counts existed still count once
  /// when they sit in any pre-existing review set.
  int wordReviewCount(String editionDate, String headword) {
    final key = wordKey(editionDate, headword);
    var count = wordReviewCounts[key] ?? 0;
    if (count == 0) {
      if (reviewedRevision.contains(key) ||
          wordKnown.contains(key) ||
          wordDueDates.containsKey(key)) {
        count = 1;
      }
    }
    return count;
  }

  /// Growth stage derived from the review count: 0 = Seed,
  /// 1 = Sprout, 2–3 = Leaf, 4+ = Flower.
  WordGrowthStage growthStage(String editionDate, String headword) {
    final count = wordReviewCount(editionDate, headword);
    if (count <= 0) return WordGrowthStage.seed;
    if (count == 1) return WordGrowthStage.sprout;
    if (count <= 3) return WordGrowthStage.leaf;
    return WordGrowthStage.flower;
  }

  /// Words retained at Leaf or Flower stage, across all loaded
  /// editions — the vocabulary measure of the Knowledge Garden (§7).
  /// Counts distinct headwords; a word reviewed in two editions
  /// counts once per edition key, so the same headword in two
  /// editions is two garden entries only when both were reviewed.
  int get retainedWordCount {
    var n = 0;
    final seenKeys = <String>{};
    for (final edition in editions) {
      for (final w in [...edition.words, ...edition.revisionWords]) {
        final key = wordKey(edition.date, w.headword);
        if (!seenKeys.add(key)) continue;
        final stage = growthStage(edition.date, w.headword);
        if (stage == WordGrowthStage.leaf || stage == WordGrowthStage.flower) {
          n++;
        }
      }
    }
    return n;
  }

  String _quizConfidenceKey(String editionDate, String mode, int index) =>
      '$editionDate:$mode:$index';

  /// Records one answer's confidence together with whether it was
  /// correct. Called from the quiz runner when the reader taps Next
  /// after choosing a confidence level; a missing level records
  /// nothing.
  Future<void> recordQuizConfidence(
    String editionDate,
    String mode,
    int index,
    QuizConfidence level,
    bool correct,
  ) async {
    quizConfidenceMap[_quizConfidenceKey(editionDate, mode, index)] =
        '${level.key}:${correct ? 1 : 0}';
    await _prefs?.setStringList(
      _kQuizConfidence,
      quizConfidenceMap.entries
          .map((e) => jsonEncode({'k': e.key, 'v': e.value}))
          .toList(),
    );
    notifyListeners();
  }

  /// The confidence recorded for one answer, or null.
  ({QuizConfidence level, bool correct})? quizConfidence(
      String editionDate, String mode, int index) {
    final raw = quizConfidenceMap[_quizConfidenceKey(editionDate, mode, index)];
    if (raw == null) return null;
    final parts = raw.split(':');
    if (parts.length != 2) return null;
    QuizConfidence? level;
    for (final l in QuizConfidence.values) {
      if (l.key == parts[0]) level = l;
    }
    if (level == null) return null;
    return (level: level, correct: parts[1] == '1');
  }

  /// Compact confidence summary for the result screen and the
  /// Knowledge Garden: counts per level, and the Know-correct rate.
  /// [knowCorrectPercent] is 0 when no Know answer was recorded.
  ({int guess, int maybe, int know, int knowCorrect, int knowTotal})
      get confidenceSummary {
    var guess = 0;
    var maybe = 0;
    var know = 0;
    var knowCorrect = 0;
    for (final raw in quizConfidenceMap.values) {
      final parts = raw.split(':');
      if (parts.length != 2) continue;
      final correct = parts[1] == '1';
      switch (parts[0]) {
        case 'guess':
          guess++;
        case 'maybe':
          maybe++;
        case 'know':
          know++;
          if (correct) knowCorrect++;
      }
    }
    return (
      guess: guess,
      maybe: maybe,
      know: know,
      knowCorrect: knowCorrect,
      knowTotal: know,
    );
  }

  /// % of Know-marked answers that were correct (0 when none).
  int get knowCorrectPercent {
    final s = confidenceSummary;
    if (s.knowTotal == 0) return 0;
    return (s.knowCorrect / s.knowTotal * 100).round();
  }

  /// Notes a word-practice answer's confidence. A correct answer
  /// marked Guess puts the word at the front of the revision queue
  /// ([orderedDueRevisionWords]); a later confident correct answer
  /// clears that flag.
  Future<void> noteWordQuizConfidence(
    String editionDate,
    String headword,
    bool correct,
    QuizConfidence level,
  ) async {
    final key = wordKey(editionDate, headword);
    if (correct && level == QuizConfidence.guess) {
      guessCorrectWords.add(key);
    } else if (correct) {
      guessCorrectWords.remove(key);
    }
    await _prefs?.setStringList(
        _kGuessCorrectWords, guessCorrectWords.toList());
    notifyListeners();
  }

  /// Clears a word's guess-correct flag (e.g. once it has been
  /// reviewed again in the revision deck).
  Future<void> clearGuessCorrectWord(
      String editionDate, String headword) async {
    guessCorrectWords.remove(wordKey(editionDate, headword));
    await _prefs?.setStringList(
        _kGuessCorrectWords, guessCorrectWords.toList());
    notifyListeners();
  }

  /// Due revision words with the confidence ordering (§6): words
  /// answered correctly but only guessed come first (they return
  /// sooner), then the usual overdue-first order. Words never
  /// answered in a quiz keep their normal place.
  List<({Edition edition, VocabWord word})> orderedDueRevisionWords(
      {DateTime? now}) {
    final due = dueRevisionWords(now: now);
    due.sort((a, b) {
      final aFirst =
          guessCorrectWords.contains(wordKey(a.edition.date, a.word.headword));
      final bFirst =
          guessCorrectWords.contains(wordKey(b.edition.date, b.word.headword));
      if (aFirst != bFirst) return aFirst ? -1 : 1;
      return 0;
    });
    return due;
  }

  // --- ADDENDUM Worker 6: adaptive review loop (1/7/30 days) -----

  Future<void> _persistReviewSchedule() async {
    await _prefs?.setStringList(
      _kReviewSchedule,
      reviewSchedule.entries
          .map((e) => jsonEncode({'k': e.key, ...e.value.toJson()}))
          .toList(),
    );
  }

  Future<void> _persistRetentionLog() async {
    await _prefs?.setStringList(
      _kRetentionLog,
      retentionLog.map((c) => jsonEncode(c.toJson())).toList(),
    );
  }

  Future<void> _persistMistakeStreaks() async {
    await _prefs?.setStringList(
      _kMistakeStreaks,
      mistakeStreaks.entries
          .map((e) => jsonEncode({'k': e.key, 'n': e.value}))
          .toList(),
    );
  }

  /// Records one review answer and schedules the item's next
  /// check on the expanding 1 / 7 / 30-day ladder:
  /// * wrong (any difficulty) → stage 0, due again in 1 day;
  /// * right + Hard → same stage again (sooner return);
  /// * right + Medium → one stage further;
  /// * right + Easy → two stages further (longer interval).
  /// Stage 3 (retained) still gets a 30-day check — retention is
  /// re-checked, never assumed. When the item already had a
  /// schedule, the answer is also logged as a retention check for
  /// the interval it just completed ([retentionSummary]).
  Future<void> recordReviewAnswer(
    String key, {
    required String kind,
    required bool correct,
    String difficulty = 'medium',
    DateTime? now,
  }) async {
    final today = _dateOnly(now ?? DateTime.now());
    final previous = reviewSchedule[key];
    if (previous != null) {
      retentionLog.add(RetentionCheck(
        key: key,
        intervalDays: reviewIntervalsDays[
            previous.stage.clamp(0, reviewIntervalsDays.length - 1)],
        correct: correct,
        at: (now ?? DateTime.now()).toIso8601String(),
      ));
      if (retentionLog.length > 500) {
        retentionLog.removeRange(0, retentionLog.length - 500);
      }
      await _persistRetentionLog();
    }
    int stage;
    if (!correct) {
      stage = 0;
    } else {
      final current = previous?.stage ?? 0;
      stage = switch (difficulty) {
        'easy' => current + 2,
        'hard' => current,
        _ => current + 1,
      };
      stage = stage.clamp(0, 3);
    }
    final due =
        today.add(Duration(days: reviewIntervalsDays[stage.clamp(0, 3)]));
    reviewSchedule[key] = ReviewScheduleEntry(
      due: _isoDate(due),
      stage: stage,
      kind: kind,
    );
    await _persistReviewSchedule();
    notifyListeners();
  }

  bool _scheduleDue(String due, DateTime today) {
    final dt = DateTime.tryParse(due);
    if (dt == null) return false;
    return !_dateOnly(dt).isAfter(today);
  }

  /// The due review queue: everything due today or overdue,
  /// overdue first (earliest due date), then mistakes with no
  /// schedule yet (they were just made), then words, then recall
  /// prompts. Combines three sources so the Revision Deck has one
  /// queue to work through:
  /// 1. the word SRS due words ([orderedDueRevisionWords]),
  /// 2. scheduled recall prompts / words whose 1/7/30 check is due,
  /// 3. active Mistake Bank entries (due until cleared).
  /// Due-review count for Today (SRS words + recall + mistakes +
  /// missed cards + changed facts — the unified queue's length).
  int get dueReviewCount => dueReviewQueue().length;

  List<ReviewQueueItem> dueReviewQueue({DateTime? now}) {
    final today = _dateOnly(now ?? DateTime.now());
    final out = <ReviewQueueItem>[];
    final seen = <String>{};
    for (final entry in reviewSchedule.entries) {
      if (entry.value.kind == 'mistake') continue; // handled below
      // Mark future-scheduled items seen too: an SRS word whose
      // 1/7/30 check was pushed out must not re-enter as due via
      // the SRS loop below (it belongs only in upcoming).
      if (!seen.add(entry.key)) continue;
      if (!_scheduleDue(entry.value.due, today)) continue;
      if (entry.value.kind == 'fact') {
        // Features 7–9: a superseded Living Fact, due for revision.
        out.add(ReviewQueueItem(
          kind: 'fact',
          key: entry.key,
          due: entry.value.due,
          intervalDays: 1,
        ));
        continue;
      }
      final parts = entry.key.split(':');
      if (entry.value.kind == 'recall' && parts.length >= 3) {
        final isExamQa = parts[2].startsWith('examqa');
        final idx = int.tryParse(parts[2].replaceAll(RegExp(r'[^0-9]'), ''));
        out.add(ReviewQueueItem(
          kind: 'recall',
          key: entry.key,
          due: entry.value.due,
          intervalDays: reviewIntervalsDays[
              entry.value.stage.clamp(0, reviewIntervalsDays.length - 1)],
          editionDate: parts[0],
          storyId: parts[1],
          promptIndex: idx,
          isExamQa: isExamQa,
        ));
      } else {
        out.add(ReviewQueueItem(
          kind: 'word',
          key: entry.key,
          due: entry.value.due,
          intervalDays: reviewIntervalsDays[
              entry.value.stage.clamp(0, reviewIntervalsDays.length - 1)],
          editionDate: parts.isNotEmpty ? parts[0] : null,
          headword: parts.length > 1 ? parts.sublist(1).join(':') : null,
        ));
      }
    }
    // Due words from the SRS that have no 1/7/30 schedule yet.
    for (final d in orderedDueRevisionWords(now: now)) {
      final key = wordKey(d.edition.date, d.word.headword);
      if (!seen.add(key)) continue;
      out.add(ReviewQueueItem(
        kind: 'word',
        key: key,
        due: wordDueDate(d.edition.date, d.word.headword) ?? _isoDate(today),
        intervalDays: 1,
        editionDate: d.edition.date,
        headword: d.word.headword,
      ));
    }
    // Active mistakes: due now unless a correct retry already
    // pushed this one to a later date.
    for (final m in activeMistakes) {
      final key = mistakeKey(m);
      final scheduled = reviewSchedule[key];
      if (scheduled != null && !_scheduleDue(scheduled.due, today)) {
        continue;
      }
      if (!seen.add(key)) continue;
      out.add(ReviewQueueItem(
        kind: 'mistake',
        key: key,
        due: scheduled?.due ?? _isoDate(today),
        intervalDays: 1,
        editionDate: m.editionDate,
        mistake: m,
      ));
    }
    // Missed story practice cards due today or overdue.
    for (final card in missedStudyCards.values) {
      if (!_scheduleDue(card.due, today)) continue;
      if (!seen.add(card.key)) continue;
      out.add(ReviewQueueItem(
        kind: 'missed',
        key: card.key,
        due: card.due,
        intervalDays: 1,
        editionDate: card.editionDate,
        storyId: card.storyId,
        missedCard: card,
      ));
    }
    out.sort((a, b) {
      final byDue = a.due.compareTo(b.due);
      if (byDue != 0) return byDue;
      int rank(String kind) => switch (kind) {
            'mistake' => 0,
            'missed' => 1,
            'word' => 2,
            _ => 3
          };
      return rank(a.kind).compareTo(rank(b.kind));
    });
    return out;
  }

  /// What is coming next: scheduled reviews due after today, plus
  /// SRS words whose due date is in the future (revision window
  /// only). Earliest due date first. Nothing here is due yet — the
  /// list exists so the reader can see the ladder working.
  List<ReviewQueueItem> upcomingReviewQueue({DateTime? now}) {
    final today = _dateOnly(now ?? DateTime.now());
    final out = <ReviewQueueItem>[];
    final seen = <String>{};
    for (final entry in reviewSchedule.entries) {
      if (_scheduleDue(entry.value.due, today)) continue;
      if (!seen.add(entry.key)) continue;
      if (entry.value.kind == 'mistake') {
        Mistake? mistake;
        for (final m in activeMistakes) {
          if (mistakeKey(m) == entry.key) {
            mistake = m;
            break;
          }
        }
        if (mistake != null) {
          out.add(ReviewQueueItem(
            kind: 'mistake',
            key: entry.key,
            due: entry.value.due,
            intervalDays: reviewIntervalsDays[
                entry.value.stage.clamp(0, reviewIntervalsDays.length - 1)],
            editionDate: mistake.editionDate,
            mistake: mistake,
          ));
        }
        continue;
      }
      if (entry.value.kind == 'fact') {
        out.add(ReviewQueueItem(
          kind: 'fact',
          key: entry.key,
          due: entry.value.due,
          intervalDays: reviewIntervalsDays[
              entry.value.stage.clamp(0, reviewIntervalsDays.length - 1)],
        ));
        continue;
      }
      final parts = entry.key.split(':');
      if (entry.value.kind == 'recall' && parts.length >= 3) {
        final isExamQa = parts[2].startsWith('examqa');
        final idx = int.tryParse(parts[2].replaceAll(RegExp(r'[^0-9]'), ''));
        out.add(ReviewQueueItem(
          kind: 'recall',
          key: entry.key,
          due: entry.value.due,
          intervalDays: reviewIntervalsDays[
              entry.value.stage.clamp(0, reviewIntervalsDays.length - 1)],
          editionDate: parts[0],
          storyId: parts[1],
          promptIndex: idx,
          isExamQa: isExamQa,
        ));
      } else {
        out.add(ReviewQueueItem(
          kind: 'word',
          key: entry.key,
          due: entry.value.due,
          intervalDays: reviewIntervalsDays[
              entry.value.stage.clamp(0, reviewIntervalsDays.length - 1)],
          editionDate: parts.isNotEmpty ? parts[0] : null,
          headword: parts.length > 1 ? parts.sublist(1).join(':') : null,
        ));
      }
    }
    for (final edition in revisionWindow) {
      for (final w in [...edition.words, ...edition.revisionWords]) {
        final due = wordDueDate(edition.date, w.headword);
        if (due == null) continue;
        final dt = DateTime.tryParse(due);
        if (dt == null || !_dateOnly(dt).isAfter(today)) continue;
        final key = wordKey(edition.date, w.headword);
        if (!seen.add(key)) continue;
        out.add(ReviewQueueItem(
          kind: 'word',
          key: key,
          due: due,
          intervalDays: 1,
          editionDate: edition.date,
          headword: w.headword,
        ));
      }
    }
    for (final card in missedStudyCards.values) {
      final dt = DateTime.tryParse(card.due);
      if (dt == null || !_dateOnly(dt).isAfter(today)) continue;
      if (!seen.add(card.key)) continue;
      out.add(ReviewQueueItem(
        kind: 'missed',
        key: card.key,
        due: card.due,
        intervalDays: 1,
        editionDate: card.editionDate,
        storyId: card.storyId,
        missedCard: card,
      ));
    }
    out.sort((a, b) => a.due.compareTo(b.due));
    return out;
  }

  /// Free-recall prompts from the stories' own recall cards and
  /// exam Q&A, across the revision window (7 newest editions).
  /// Question + answer come verbatim from the story data — nothing
  /// is invented, and a prompt with an empty question or answer is
  /// skipped. The Revision Deck shows these as short-answer /
  /// free-recall cards: type or recall the answer, reveal, then
  /// mark yourself right or wrong.
  List<FreeRecallPrompt> freeRecallPrompts() {
    final out = <FreeRecallPrompt>[];
    for (final edition in revisionWindow) {
      for (final story in edition.stories) {
        final cards = story.recallCardsIn(lang);
        for (var i = 0; i < cards.length; i++) {
          final c = cards[i];
          if (c.cloze.trim().isEmpty || c.answer.trim().isEmpty) continue;
          out.add(FreeRecallPrompt(
            editionDate: edition.date,
            storyId: story.id,
            index: i,
            isExamQa: false,
            question: c.cloze,
            answer: c.answer,
          ));
        }
        final qa = story.examQaIn(lang);
        for (var i = 0; i < qa.length; i++) {
          final row = qa[i];
          if (row.q.trim().isEmpty || row.a.trim().isEmpty) continue;
          out.add(FreeRecallPrompt(
            editionDate: edition.date,
            storyId: story.id,
            index: i,
            isExamQa: true,
            question: row.q,
            answer: row.a,
          ));
        }
      }
    }
    return out;
  }

  // --- ADDENDUM Worker 6: Mistake Bank (= error notebook) ----------

  /// Stable identity for one mistake, shared by the streak map and
  /// the review schedule. [Mistake] itself is unchanged.
  String mistakeKey(Mistake m) =>
      '${m.editionDate}:${m.mcqNo}:${m.question}:${m.isPractice}';

  /// Consecutive correct retries for one mistake (0–3).
  int mistakeStreak(Mistake m) => mistakeStreaks[mistakeKey(m)] ?? 0;

  /// Mistakes still in the bank: streak below 3. A cleared mistake
  /// is removed from [mistakes] entirely (see
  /// [recordMistakeAnswer]).
  List<Mistake> get activeMistakes =>
      mistakes.where((m) => mistakeStreak(m) < 3).toList();

  /// Records one retry of a mistake (free-recall self-mark in the
  /// Revision Deck). Correct: streak +1 and the next resurface is
  /// pushed 1 day out; at 3 in a row the mistake is CLEARED —
  /// removed from the bank and counted in [mistakesClearedCount].
  /// Wrong: streak resets to 0 and the mistake stays due.
  Future<void> recordMistakeAnswer(
    Mistake m,
    bool correct, {
    DateTime? now,
  }) async {
    final key = mistakeKey(m);
    final today = _dateOnly(now ?? DateTime.now());
    if (correct) {
      final streak = (mistakeStreaks[key] ?? 0) + 1;
      if (streak >= 3) {
        mistakes.removeWhere((e) => mistakeKey(e) == key);
        mistakeStreaks.remove(key);
        reviewSchedule.remove(key);
        mistakesClearedCount++;
        await _prefs?.setInt(_kMistakesCleared, mistakesClearedCount);
        await _prefs?.setStringList(
            _kMistakes, mistakes.map((e) => jsonEncode(e.toJson())).toList());
        await _persistMistakeStreaks();
        await _persistReviewSchedule();
      } else {
        mistakeStreaks[key] = streak;
        reviewSchedule[key] = ReviewScheduleEntry(
          due: _isoDate(today.add(const Duration(days: 1))),
          stage: 0,
          kind: 'mistake',
        );
        await _persistMistakeStreaks();
        await _persistReviewSchedule();
      }
    } else {
      mistakeStreaks[key] = 0;
      reviewSchedule.remove(key);
      await _persistMistakeStreaks();
      await _persistReviewSchedule();
    }
    notifyListeners();
  }

  // --- Missed story practice cards (Rudro 2026-12-19) ----------

  /// Dedupe identity: edition + story + normalized question.
  /// Question text itself is stored on the card, not in the key.
  String missedStudyCardKey(
      String editionDate, String storyId, String question) {
    final normalized = question.trim().toLowerCase().replaceAll(
        RegExp(r'\s+'), ' ');
    var hash = 5381;
    for (final unit in normalized.codeUnits) {
      hash = ((hash * 33) ^ unit) & 0x7fffffff;
    }
    return 'missed:$editionDate:$storyId:$hash';
  }

  Future<void> _persistMissedStudyCards() async {
    await _prefs?.setStringList(
      _kMissedStudyCards,
      missedStudyCards.values.map((c) => jsonEncode(c.toJson())).toList(),
    );
  }

  /// আবার পড়ব in story practice: save (or refresh) the card for
  /// revision. Due today, so it is in আজকের পড়া at once and stays
  /// overdue until reviewed. Re-missing resets the stage.
  /// Cap [missedStudyCardCap]: oldest last-missed evicted first.
  Future<void> recordMissedStudyCard({
    required String editionDate,
    required String storyId,
    required String headline,
    required String question,
    required String answer,
    required String lang,
    DateTime? now,
  }) async {
    if (question.trim().isEmpty || answer.trim().isEmpty) return;
    final today = _dateOnly(now ?? DateTime.now());
    final key = missedStudyCardKey(editionDate, storyId, question);
    final existing = missedStudyCards[key];
    missedStudyCards[key] = MissedStudyCard(
      key: key,
      editionDate: editionDate,
      storyId: storyId,
      headline: headline,
      question: question.trim(),
      answer: answer.trim(),
      lang: lang,
      due: _isoDate(today),
      stage: 0,
      misses: (existing?.misses ?? 0) + 1,
      lastMissed: _isoDate(today),
    );
    if (missedStudyCards.length > missedStudyCardCap) {
      final sorted = missedStudyCards.values.toList()
        ..sort((a, b) => a.lastMissed.compareTo(b.lastMissed));
      for (final card
          in sorted.take(missedStudyCards.length - missedStudyCardCap)) {
        missedStudyCards.remove(card.key);
      }
    }
    await _persistMissedStudyCards();
    notifyListeners();
  }

  /// মনে ছিল / আবার পড়ব when reviewing a missed card (revision
  /// deck, or the same card again in story practice):
  /// remembered -> stage advances, due in 7 then 30 days, then
  /// cleared for good; missed again -> stage 0, due tomorrow.
  /// Remembering a card that was never missed records nothing.
  Future<void> recordMissedStudyCardReview(
    String key, {
    required bool remembered,
    DateTime? now,
  }) async {
    final card = missedStudyCards[key];
    if (card == null) return;
    final today = _dateOnly(now ?? DateTime.now());
    if (!remembered) {
      missedStudyCards[key] = card.copyWith(
        due: _isoDate(today.add(const Duration(days: 1))),
        stage: 0,
        misses: card.misses + 1,
        lastMissed: _isoDate(today),
      );
    } else if (card.stage >= 2) {
      missedStudyCards.remove(key);
    } else {
      final stage = card.stage + 1;
      missedStudyCards[key] = card.copyWith(
        due: _isoDate(
            today.add(Duration(days: stage == 1 ? 7 : 30))),
        stage: stage,
      );
    }
    await _persistMissedStudyCards();
    notifyListeners();
  }

  List<MissedStudyCard> get dueMissedStudyCards {
    final today = _dateOnly(DateTime.now());
    return missedStudyCards.values
        .where((c) => _scheduleDue(c.due, today))
        .toList()
      ..sort((a, b) => a.due.compareTo(b.due));
  }

  /// Retention-check results, per interval: correct / attempted for
  /// the 1-day, 7-day and 30-day checks. Empty (0/0) means that
  /// check has not happened yet — retention needs days of real use
  /// before these numbers mean anything, and the UI says so.
  ({int c1, int t1, int c7, int t7, int c30, int t30}) get retentionSummary {
    var c1 = 0, t1 = 0, c7 = 0, t7 = 0, c30 = 0, t30 = 0;
    for (final row in retentionLog) {
      switch (row.intervalDays) {
        case 1:
          t1++;
          if (row.correct) c1++;
        case 7:
          t7++;
          if (row.correct) c7++;
        case 30:
          t30++;
          if (row.correct) c30++;
      }
    }
    return (c1: c1, t1: t1, c7: c7, t7: t7, c30: c30, t30: t30);
  }

  // --- ADDENDUM Worker 6: exam track + syllabus weights + readiness

  /// The exam track chosen at onboarding (Worker 5), read from
  /// SharedPreferences key 'exam_track'. Defensive: absent, empty
  /// or unknown → 'bcs-general' (50th BCS general table). If
  /// Worker 5 used a different key, this stays 'bcs-general' and
  /// the mismatch is reported — never guessed.
  String get examTrack {
    final raw = _prefs?.getString(_kExamTrack);
    if (raw == null || raw.isEmpty) return 'bcs-general';
    return switch (raw) {
      'bcs-general' || 'bcs-51st-special' || 'bank' => raw,
      _ => 'bcs-general',
    };
  }

  /// Stores the track under the same 'exam_track' key onboarding
  /// uses. Called from Profile if the reader changes track; the
  /// readiness weights follow on the next read.
  Future<void> setExamTrack(String track) async {
    final value = switch (track) {
      'bcs-general' || 'bcs-51st-special' || 'bank' => track,
      _ => 'bcs-general',
    };
    await _prefs?.setString(_kExamTrack, value);
    notifyListeners();
  }

  /// Loads assets/syllabus-weights.json into [syllabusTables].
  /// Never throws: a missing or broken file leaves the list empty
  /// and the readiness UI says weights are unavailable.
  Future<void> loadSyllabusWeights() async {
    try {
      final raw = await rootBundle.loadString('assets/syllabus-weights.json');
      final decoded = jsonDecode(raw);
      final tables = decoded is Map<String, dynamic> ? decoded['tables'] : null;
      final out = <SyllabusWeights>[];
      if (tables is List) {
        for (final t in tables) {
          if (t is Map<String, dynamic>) {
            out.add(SyllabusWeights.fromJson(t));
          } else if (t is Map) {
            out.add(SyllabusWeights.fromJson(Map<String, dynamic>.from(t)));
          }
        }
      }
      syllabusTables = out;
    } catch (_) {
      syllabusTables = [];
    }
  }

  /// The weights table for the current track. 'bank' has NO table
  /// in syllabus-weights.json (BCS tables only), so it falls back
  /// to the 50th BCS general table and [weightsFallbackNote] says
  /// so — the 50th table is never silently presented as a bank
  /// table. Viva is 100 in every table (never 200).
  SyllabusWeights? get activeSyllabusWeights {
    SyllabusWeights? byCycle(String needle) {
      for (final t in syllabusTables) {
        if (t.cycle.contains(needle)) return t;
      }
      return null;
    }

    final general = byCycle('50th');
    switch (examTrack) {
      case 'bcs-51st-special':
        return byCycle('51st') ?? general;
      case 'bank':
        return general;
      default:
        return general;
    }
  }

  /// Plain-language label for the active table. Follows guide §5:
  /// the words and the digits follow the UI language — Bengali in
  /// Bangla UI ("৫০তম বিসিএস (সাধারণ), মোট ২০০, ভাইভা ১০০"), Latin in
  /// English UI ("50th BCS (General), total 200 marks, viva 100
  /// marks"). No em dash, one numeral system per sentence. Empty
  /// when weights failed to load.
  String get weightsLabel {
    final t = activeSyllabusWeights;
    if (t == null) return '';
    if (lang == 'bn') {
      return '${_cycleBn(t)}, মোট ${toBnDigits('${t.totalMarks}')}, '
          'ভাইভা ${toBnDigits('${t.vivaMarks}')}';
    }
    final qualifier = t.track.contains('special') ? ' (Special)' : ' (General)';
    return '${t.cycle}$qualifier, total ${t.totalMarks} marks, '
        'viva ${t.vivaMarks} marks';
  }

  /// Renders a "50th BCS" / "51st BCS" cycle in Bengali ("৫০তম বিসিএস
  /// (সাধারণ)" / "৫১তম বিসিএস (বিশেষ)"). The cycle name itself comes
  /// from the data file; only its ordinal is rendered.
  /// An unparsable cycle falls back to the digit-converted cycle
  /// verbatim, so a future data change never breaks the label.
  String _cycleBn(SyllabusWeights t) {
    final match =
        RegExp(r'^(\d+)(st|nd|rd|th)\s+BCS$').firstMatch(t.cycle.trim());
    final qualifier = t.track.contains('special') ? '(বিশেষ)' : '(সাধারণ)';
    if (match == null) return '${toBnDigits(t.cycle)} $qualifier';
    return '${toBnDigits(match.group(1)!)}তম বিসিএস $qualifier';
  }

  /// Set when the shown table is a fallback (bank track, or the
  /// 51st table missing), so the UI can label it honestly.
  String? get weightsFallbackNote {
    if (syllabusTables.isEmpty) {
      return 'সিলেবাসের নম্বরবণ্টনের ফাইলটি পড়া যায়নি। তাই প্রস্তুতির হিসাব দেখানো যাচ্ছে না।';
    }
    if (examTrack == 'bank') {
      return 'ব্যাংক পরীক্ষার নিজস্ব নম্বরবণ্টন নেই। ৫০তম বিসিএস (সাধারণ)-এর নম্বরবণ্টন ধরে হিসাব দেখানো হচ্ছে।';
    }
    if (examTrack == 'bcs-51st-special' &&
        !activeSyllabusWeights!.cycle.contains('51st')) {
      return '৫১তম বিশেষ বিসিএসের টেবিল পাওয়া যায়নি। ৫০তম বিসিএস (সাধারণ) টেবিল দিয়ে হিসাব দেখানো হচ্ছে।';
    }
    return null;
  }

  /// Which quiz topic id(s) an MCQ section maps to. Edition MCQs
  /// carry only three sections, so the mapping is coarse and
  /// documented: Vocabulary / Phrases / word practice → 'english';
  /// Current Affairs → 'current-affairs' (one combined bucket —
  /// see [QuizResult.topicResults]).
  static List<String> topicIdsForQuizSection(String section) {
    final s = section.trim().toLowerCase();
    if (s == 'vocabulary' ||
        s == 'phrases' ||
        s == 'phrase' ||
        s.contains('প্রতিশব্দ') ||
        s.contains('বিপরীত') ||
        s.contains('বানান') ||
        s.contains('সাদৃশ্য') ||
        s == 'synonym' ||
        s == 'antonym' ||
        s == 'spelling' ||
        s == 'analogy') {
      return const ['english'];
    }
    return const ['current-affairs'];
  }

  /// Display name + marks for one quiz topic id, from the active
  /// weights table. 'current-affairs' combines Bangladesh affairs
  /// + International affairs (marks added), because edition MCQs
  /// do not split them.
  ({String nameBn, int marks}) topicDisplay(String topicId) {
    final table = activeSyllabusWeights;
    if (topicId == 'english') {
      final sub = _subjectById(table, 'english');
      return (
        nameBn: sub?.nameBn ?? 'ইংরেজি ভাষা ও সাহিত্য',
        marks: sub?.marks ?? 0,
      );
    }
    if (topicId == 'current-affairs') {
      final bd = _subjectById(table, 'bangladesh-affairs');
      final intl = _subjectById(table, 'international-affairs');
      return (
        nameBn: 'সাম্প্রতিক ঘটনা (বাংলাদেশ ও আন্তর্জাতিক)',
        marks: (bd?.marks ?? 0) + (intl?.marks ?? 0),
      );
    }
    final sub = _subjectById(table, topicId);
    return (nameBn: sub?.nameBn ?? topicId, marks: sub?.marks ?? 0);
  }

  // --- Features 7–9 (2026-11-27): marks-weighted syllabus map,
  // Living Facts, Hardest-for-YOU-this-week ------------------------

  static bool _containsAny(String text, List<String> needles) {
    for (final n in needles) {
      if (text.contains(n.toLowerCase())) return true;
    }
    return false;
  }

  /// Runtime map of ONE story to exactly one syllabus subject id
  /// (or null when it maps to none). Audit 2026-11-27: 0 of 367
  /// bundled stories carry a `syllabusTopic` field, so the runtime
  /// map IS the coverage — rewriting edition data was not done.
  /// Priority: the story's own syllabusTopic when present, else its
  /// reading section, with ICT/science and geography split by
  /// keywords in the story's own text. Bangla, English, Math, Mental
  /// Ability, Ethics and Medical/Dental have no news stories and
  /// honestly map to nothing here; English comes from the quiz side
  /// ([syllabusSubjectsForMcqSection]).
  static String? syllabusSubjectForStory(Story story, Set<String> ids) {
    final explicit = story.syllabusTopic?.trim();
    if (explicit != null && explicit.isNotEmpty) {
      if (ids.contains(explicit)) return explicit;
      for (final id in ids) {
        if (explicit.toLowerCase().contains(id)) return id;
      }
    }
    final text = '${story.headline} ${story.summary}'.toLowerCase();
    switch (sectionFor(story.category)) {
      case 'World':
        return ids.contains('international-affairs')
            ? 'international-affairs'
            : null;
      case 'Technology':
        if (ids.contains('ict') &&
            _containsAny(text, [
              'কম্পিউটার',
              'তথ্যপ্রযুক্তি',
              'ইন্টারনেট',
              'সফটওয়্যার',
              'আইসিটি',
              'ict',
              'computer',
              'internet',
              'software',
              'মোবাইল',
            ])) {
          return 'ict';
        }
        return ids.contains('science') ? 'science' : null;
      case 'Bangladesh':
        if (ids.contains('geography') &&
            _containsAny(text, [
              'ভূগোল',
              'পরিবেশ',
              'জলবায়ু',
              'দুর্যোগ',
              'environment',
              'climate',
              'disaster',
              'geography',
              'বন্যা',
              'ঘূর্ণিঝড়',
            ])) {
          return 'geography';
        }
        return ids.contains('bangladesh-affairs') ? 'bangladesh-affairs' : null;
      default:
        return ids.contains('bangladesh-affairs') ? 'bangladesh-affairs' : null;
    }
  }

  /// Syllabus subject ids for one MCQ section, using the same
  /// documented mapping as [topicIdsForQuizSection]: Vocabulary /
  /// Phrases / word practice → ['english']; Current Affairs →
  /// BOTH Bangladesh affairs and International affairs (the
  /// documented approximation — edition MCQs do not split them).
  static List<String> syllabusSubjectsForMcqSection(String section) {
    final ids = topicIdsForQuizSection(section);
    if (ids.contains('english')) return const ['english'];
    return const ['bangladesh-affairs', 'international-affairs'];
  }

  /// Marks-weighted coverage of the active weights table: per
  /// subject, marks covered vs marks total, plus the overall
  /// marks-covered %. A subject counts ONLY through items actually
  /// studied — mapped stories read, or linked quiz questions
  /// answered (from [topicMastery] attempted counts). Merely having
  /// stories exist counts for nothing. Weights always come from
  /// syllabus-weights.json via [activeSyllabusWeights]; an empty
  /// result means the weights file has not loaded.
  ({
    List<SubjectCoverage> rows,
    double marksCovered,
    int totalMarks,
    double percent,
  }) marksWeightedCoverage() {
    final table = activeSyllabusWeights;
    if (table == null) {
      return (rows: const [], marksCovered: 0, totalMarks: 0, percent: 0);
    }
    final ids = table.subjects.map((s) => s.id).toSet();
    final storiesLinked = <String, int>{};
    final storiesRead = <String, int>{};
    for (final edition in editions) {
      for (final story in edition.stories) {
        final subject = syllabusSubjectForStory(story, ids);
        if (subject == null) continue;
        storiesLinked[subject] = (storiesLinked[subject] ?? 0) + 1;
        if (isStoryRead(edition.date, story.id)) {
          storiesRead[subject] = (storiesRead[subject] ?? 0) + 1;
        }
      }
    }
    final quizLinked = <String, int>{};
    for (final edition in editions) {
      for (final mcq in edition.mcqs) {
        for (final subject in syllabusSubjectsForMcqSection(mcq.section)) {
          if (ids.contains(subject)) {
            quizLinked[subject] = (quizLinked[subject] ?? 0) + 1;
          }
        }
      }
    }
    final attemptedBySubject = <String, int>{};
    for (final row in topicMastery()) {
      attemptedBySubject[row.subjectId] = row.attempted;
    }
    final rows = <SubjectCoverage>[];
    var marksCovered = 0.0;
    for (final subject in table.subjects) {
      final sLinked = storiesLinked[subject.id] ?? 0;
      final qLinked = quizLinked[subject.id] ?? 0;
      final linked = sLinked + qLinked;
      final sRead = storiesRead[subject.id] ?? 0;
      final qAtt = attemptedBySubject[subject.id] ?? 0;
      var studied = sRead + qAtt;
      if (studied > linked) studied = linked;
      final coverage = linked == 0 ? null : studied / linked;
      final row = SubjectCoverage(
        subjectId: subject.id,
        nameBn: subject.nameBn,
        marks: subject.marks,
        storiesLinked: sLinked,
        storiesRead: sRead,
        quizLinked: qLinked,
        quizAttempted: qAtt,
        coverage: coverage,
      );
      rows.add(row);
      marksCovered += row.marksCovered;
    }
    final total = table.totalMarks;
    return (
      rows: rows,
      marksCovered: marksCovered,
      totalMarks: total,
      percent: total <= 0 ? 0 : marksCovered / total * 100,
    );
  }

  /// How many times this question was missed BEFORE the current
  /// attempt. Edition MCQs match by edition + MCQ number; practice
  /// questions (mcqNo 0) match by question text. The current
  /// attempt is not in the Mistake Bank yet while a quiz is running,
  /// so a count here is genuinely "before".
  int missedBeforeCount({
    required String editionDate,
    required int mcqNo,
    required String question,
  }) {
    var n = 0;
    for (final m in mistakes) {
      if (mcqNo > 0) {
        if (m.editionDate == editionDate && m.mcqNo == mcqNo) n++;
      } else if (m.question == question) {
        n++;
      }
    }
    return n;
  }

  /// "Hardest for YOU this week": the reader's own most-missed
  /// questions of the last 7 days, most-missed first (ties: most
  /// recently missed). Computed ONLY from the Mistake Bank on this
  /// device — no server, no other users, no invented percentages.
  /// A mistake with no timestamp (saved before timestamps existed)
  /// is older than a week by definition and is excluded here.
  List<HardestMiss> hardestThisWeek({DateTime? now, int limit = 5}) {
    final today = _dateOnly(now ?? DateTime.now());
    final weekAgo = today.subtract(const Duration(days: 7));
    final byQuestion = <String, List<Mistake>>{};
    for (final m in mistakes) {
      final at = m.at == null ? null : DateTime.tryParse(m.at!);
      if (at == null) continue;
      if (_dateOnly(at).isBefore(weekAgo)) continue;
      (byQuestion[m.question] ??= []).add(m);
    }
    final out = <HardestMiss>[];
    for (final entry in byQuestion.entries) {
      final list = entry.value;
      list.sort((a, b) {
        final aa = a.at ?? '';
        final bb = b.at ?? '';
        return bb.compareTo(aa);
      });
      final first = list.first;
      out.add(HardestMiss(
        question: first.question,
        correct: first.correct,
        explanation: first.explanation,
        section: first.section,
        editionDate: first.editionDate,
        mcqNo: first.mcqNo,
        missCount: list.length,
        totalMissCount:
            mistakes.where((m) => m.question == first.question).length,
        lastMissed: first.at,
      ));
    }
    out.sort((a, b) {
      final byCount = b.missCount.compareTo(a.missCount);
      if (byCount != 0) return byCount;
      return (b.lastMissed ?? '').compareTo(a.lastMissed ?? '');
    });
    return out.take(limit).toList();
  }

  /// Living Facts: the fact ledger loaded from
  /// assets/fact-ledger.json. Empty until [loadFactLedger] runs.
  List<FactLedgerEntry> factLedger = [];

  /// Loads the fact ledger and re-queues every superseded fact for
  /// revision (due today, stage 0, kind 'fact') so cards showing the
  /// old value come back for review. Never throws: a missing or
  /// broken file leaves the list empty.
  Future<void> loadFactLedger() async {
    try {
      final raw = await rootBundle.loadString('assets/fact-ledger.json');
      final decoded = jsonDecode(raw);
      final entries =
          decoded is Map<String, dynamic> ? decoded['entries'] : null;
      final out = <FactLedgerEntry>[];
      if (entries is List) {
        for (final item in entries) {
          if (item is Map<String, dynamic>) {
            out.add(FactLedgerEntry.fromJson(item));
          } else if (item is Map) {
            out.add(FactLedgerEntry.fromJson(Map<String, dynamic>.from(item)));
          }
        }
      }
      factLedger = out;
      for (final entry in out) {
        if (entry.hasReplacement) await requeueSupersededFact(entry);
      }
    } catch (_) {
      factLedger = [];
    }
  }

  /// The replacement entry for a superseded fact, or null when the
  /// fact is current or its replacement is missing from the ledger.
  FactLedgerEntry? replacementFor(FactLedgerEntry entry) {
    if (!entry.hasReplacement) return null;
    for (final e in factLedger) {
      if (e.id == entry.replacedBy) return e;
    }
    return null;
  }

  /// Puts one superseded fact back into the revision queue as due
  /// today (stage 0, kind 'fact'). Idempotent while it is already
  /// queued: an existing schedule entry is left alone, so answering
  /// the review moves it along the 1/7/30-day ladder instead of
  /// resetting it on every load.
  Future<void> requeueSupersededFact(
    FactLedgerEntry entry, {
    DateTime? now,
  }) async {
    if (!entry.hasReplacement) return;
    final key = 'fact:${entry.id}';
    if (reviewSchedule.containsKey(key)) return;
    reviewSchedule[key] = ReviewScheduleEntry(
      due: _isoDate(_dateOnly(now ?? DateTime.now())),
      stage: 0,
      kind: 'fact',
    );
    await _persistReviewSchedule();
    notifyListeners();
  }

  SyllabusSubject? _subjectById(SyllabusWeights? table, String id) {
    if (table == null) return null;
    for (final s in table.subjects) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Per-topic mastery from every stored quiz result. A
  /// 'current-affairs' answer counts toward BOTH Bangladesh
  /// affairs and International affairs (the documented
  /// approximation — edition MCQs do not split them). A topic never
  /// attempted has mastery null and is shown as "not yet tested",
  /// never as 0%. Mastery = accuracy × recency factor (1.0 last 7
  /// days, 0.85 last 30 days, 0.7 older).
  List<TopicMastery> topicMastery({DateTime? now}) {
    final table = activeSyllabusWeights;
    if (table == null) return const [];
    final today = _dateOnly(now ?? DateTime.now());
    final attempted = <String, int>{};
    final correct = <String, int>{};
    final last = <String, DateTime>{};
    for (final result in quizHistory) {
      final when = DateTime.tryParse(result.timestamp);
      final day = when == null ? null : _dateOnly(when);
      for (final entry in result.topicResults) {
        final parts = entry.split(':');
        if (parts.length != 2) continue;
        final isCorrect = parts[1] == '1';
        final ids = parts[0] == 'current-affairs'
            ? const ['bangladesh-affairs', 'international-affairs']
            : [parts[0]];
        for (final id in ids) {
          attempted[id] = (attempted[id] ?? 0) + 1;
          if (isCorrect) correct[id] = (correct[id] ?? 0) + 1;
          if (day != null) {
            final prev = last[id];
            if (prev == null || day.isAfter(prev)) last[id] = day;
          }
        }
      }
    }
    final out = <TopicMastery>[];
    for (final subject in table.subjects) {
      final att = attempted[subject.id] ?? 0;
      final cor = correct[subject.id] ?? 0;
      final lastDay = last[subject.id];
      double? mastery;
      if (att > 0) {
        final accuracy = cor / att;
        final ageDays =
            lastDay == null ? 999 : today.difference(lastDay).inDays;
        final recency = ageDays <= 7
            ? 1.0
            : ageDays <= 30
                ? 0.85
                : 0.7;
        mastery = accuracy * recency * 100;
      }
      out.add(TopicMastery(
        subjectId: subject.id,
        nameBn: subject.nameBn,
        marks: subject.marks,
        attempted: att,
        correct: cor,
        lastAnswered: lastDay,
        mastery: mastery,
      ));
    }
    return out;
  }

  /// Overall readiness 0–100: the marks-weighted mean of mastery
  /// over ATTEMPTED topics only. Null when nothing has been tested
  /// yet. Untested topics do not drag the score to 0 — instead the
  /// coverage below says how much of the paper has been tested at
  /// all. Readiness is durable mastery (accuracy × recency),
  /// never activity or streak.
  double? get readinessScore {
    final rows = topicMastery().where((r) => r.mastery != null).toList();
    if (rows.isEmpty) return null;
    var weighted = 0.0;
    var marks = 0;
    for (final r in rows) {
      weighted += r.mastery! * r.marks;
      marks += r.marks;
    }
    if (marks == 0) return null;
    return weighted / marks;
  }

  /// Marks covered by at least one quiz answer, out of the table
  /// total (e.g. 80 / 200). The honest companion to
  /// [readinessScore]: a high score on 30 tested marks is not the
  /// same as readiness for the whole paper.
  ({int covered, int total}) get readinessCoverage {
    final table = activeSyllabusWeights;
    final total = table?.totalMarks ?? 0;
    var covered = 0;
    for (final r in topicMastery()) {
      if (r.attempted > 0) covered += r.marks;
    }
    return (covered: covered, total: total);
  }

  /// The weakest ATTEMPTED topic that matters most: lowest mastery,
  /// ties broken by higher marks. Null when nothing has been
  /// tested yet.
  TopicMastery? get weakestHighValueTopic {
    final rows = topicMastery().where((r) => r.mastery != null).toList();
    if (rows.isEmpty) return null;
    rows.sort((a, b) {
      final byMastery = a.mastery!.compareTo(b.mastery!);
      if (byMastery != 0) return byMastery;
      return b.marks.compareTo(a.marks);
    });
    return rows.first;
  }

  /// One plain-language next step, in priority order: clear the
  /// weakest high-value topic's mistakes, then today's due
  /// reviews, then the weakest topic's revision. Never "keep your
  /// streak" — streak is activity, not readiness.
  String get nextBestAction {
    final weakest = weakestHighValueTopic;
    final due = dueReviewQueue().length;
    final mistakes = activeMistakes.length;
    if (weakest == null) {
      return 'এখনো কোনো কুইজ দেওয়া হয়নি। একটি কুইজ দিয়ে শুরু করুন, '
          'তারপর এখানে আপনার দুর্বল বিষয় দেখাবে।';
    }
    final acc =
        weakest.accuracy == null ? '—' : '${weakest.accuracy!.round()}%';
    if (mistakes > 0) {
      return 'গুরুত্বপূর্ণ বিষয়গুলোর মধ্যে প্রস্তুতি সবচেয়ে কম: ${weakest.nameBn} '
          '(${weakest.marks} নম্বর, সঠিক $acc)। ভুলের খাতায় '
          '$mistakesটি ভুল বাকি, সেগুলো আগে ঠিক করুন।';
    }
    if (due > 0) {
      return 'গুরুত্বপূর্ণ বিষয়গুলোর মধ্যে প্রস্তুতি সবচেয়ে কম: ${weakest.nameBn} '
          '(${weakest.marks} নম্বর, সঠিক $acc)। আজ $dueটি পড়া বাকি, '
          'সেগুলো শেষ করে আবার কুইজ দিন।';
    }
    return 'গুরুত্বপূর্ণ বিষয়গুলোর মধ্যে প্রস্তুতি সবচেয়ে কম: ${weakest.nameBn} '
        '(${weakest.marks} নম্বর, সঠিক $acc)। এই বিষয়ের খবরগুলো '
        'পড়ে আবার কুইজ দিন।';
  }

  /// Knowledge-map branch opened (§2/§7 counter).
  Future<void> recordMapBranchOpened() async {
    mapBranchesOpened++;
    await _prefs?.setInt(_kMapBranchesOpened, mapBranchesOpened);
    notifyListeners();
  }

  // --- Story read state + self-test (Phase 2 story screen) ----------

  bool isStoryRead(String editionDate, String storyId) =>
      readStories.contains(storyKey(editionDate, storyId));

  Future<void> toggleStoryRead(String editionDate, String storyId) async {
    final key = storyKey(editionDate, storyId);
    if (readStories.contains(key)) {
      readStories.remove(key);
    } else {
      readStories.add(key);
      // Memory Bridge: record the first-read date (earliest kept —
      // a re-read after untoggling does not move it).
      await _recordFirstReadDate(key);
    }
    await _prefs?.setStringList(_kReadStories, readStories.toList());
    notifyListeners();
  }

  Future<void> _persistReadDates() async {
    await _prefs?.setStringList(
      _kReadDates,
      readDates.entries
          .map((e) => jsonEncode({'k': e.key, 'd': e.value}))
          .toList(),
    );
  }

  /// Records the first-read date for [key] (today) unless one is
  /// already stored — the earliest date is kept on re-read.
  Future<void> _recordFirstReadDate(String key, {DateTime? now}) async {
    if (readDates.containsKey(key)) return;
    readDates[key] = _isoDate(_dateOnly(now ?? DateTime.now()));
    await _persistReadDates();
  }

  /// Memory Bridge: the first-read date of a story, or null when
  /// none was recorded (read before read dates existed).
  DateTime? readDateFor(String editionDate, String storyId) {
    final raw = readDates[storyKey(editionDate, storyId)];
    if (raw == null) return null;
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  /// Memory Bridge: sets a story's first-read date, keeping the
  /// earliest when one is already stored. Used by tests to backfill
  /// past read dates; the app itself records dates through
  /// [toggleStoryRead].
  Future<void> setStoryReadDate(
      String editionDate, String storyId, DateTime date) async {
    final key = storyKey(editionDate, storyId);
    final iso = _isoDate(_dateOnly(date));
    final existing = readDates[key];
    if (existing != null && existing.compareTo(iso) <= 0) return;
    readDates[key] = iso;
    await _persistReadDates();
    notifyListeners();
  }

  /// Memory Bridge: true when the reader dismissed this story's
  /// bridge card (it stays hidden on reopen).
  bool isBridgeDismissed(String editionDate, String storyId) =>
      dismissedBridges.contains(storyKey(editionDate, storyId));

  /// Memory Bridge: dismisses this story's bridge card, persisted
  /// so reopening the story does not reshow it.
  Future<void> dismissBridge(String editionDate, String storyId) async {
    dismissedBridges.add(storyKey(editionDate, storyId));
    await _prefs?.setStringList(_kDismissedBridges, dismissedBridges.toList());
    notifyListeners();
  }

  String recallKey(String editionDate, String storyId, int index) =>
      '$editionDate:$storyId:cloze$index';

  /// Self-test result for one cloze card: true = "জানি",
  /// false = "জানি না", null = not answered yet.
  bool? recallResult(String editionDate, String storyId, int index) {
    final key = recallKey(editionDate, storyId, index);
    if (recallKnown.contains(key)) return true;
    if (recallUnknown.contains(key)) return false;
    return null;
  }

  Future<void> setRecallResult(
    String editionDate,
    String storyId,
    int index,
    bool known,
  ) async {
    final key = recallKey(editionDate, storyId, index);
    if (known) {
      recallKnown.add(key);
      recallUnknown.remove(key);
    } else {
      recallUnknown.add(key);
      recallKnown.remove(key);
    }
    await _prefs?.setStringList(_kRecallKnown, recallKnown.toList());
    await _prefs?.setStringList(_kRecallUnknown, recallUnknown.toList());
    notifyListeners();
  }

  // --- Word SRS: জানি / জানি না + 1 / 3 / 7-day revision (Phase 3) ---

  /// "জানি না" intervals by stage: 1st tap -> 1 day, 2nd -> 3 days,
  /// 3rd and later -> 7 days.
  static const List<int> unknownIntervalsDays = [1, 3, 7];

  /// Self-test result for one word: true = "জানি", false = "জানি না",
  /// null = not answered yet.
  bool? wordResult(String editionDate, String headword) {
    final key = wordKey(editionDate, headword);
    if (wordKnown.contains(key)) return true;
    if (wordDueDates.containsKey(key)) return false;
    return null;
  }

  /// Due date ('yyyy-MM-dd') for a "জানি না" word, or null.
  String? wordDueDate(String editionDate, String headword) =>
      wordDueDates[wordKey(editionDate, headword)];

  /// Current unknown stage (1-3) for a "জানি না" word, or 0.
  int wordUnknownStage(String editionDate, String headword) =>
      wordUnknownStages[wordKey(editionDate, headword)] ?? 0;

  static String _isoDate(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  Future<void> _persistWordSrs() async {
    await _prefs?.setStringList(_kWordKnown, wordKnown.toList());
    await _prefs?.setStringList(
      _kWordDue,
      wordDueDates.entries
          .map((e) => jsonEncode({
                'k': e.key,
                'due': e.value,
                'stage': wordUnknownStages[e.key] ?? 1,
              }))
          .toList(),
    );
  }

  /// Records a জানি / জানি না answer. "জানি" clears any due date,
  /// so the word stays out of revision. "জানি না" advances the
  /// stage (1 -> 2 -> 3, capped) and sets the next due date that
  /// many days after [now] (default: today).
  Future<void> setWordResult(
    String editionDate,
    String headword,
    bool known, {
    DateTime? now,
  }) async {
    final key = wordKey(editionDate, headword);
    // Every জানি / জানি না answer is one review toward the word's
    // growth stage (§3).
    wordReviewCounts[key] = (wordReviewCounts[key] ?? 0) + 1;
    await _persistWordReviewCounts();
    if (known) {
      wordKnown.add(key);
      wordDueDates.remove(key);
      wordUnknownStages.remove(key);
    } else {
      final stage = ((wordUnknownStages[key] ?? 0) + 1).clamp(1, 3);
      final interval = unknownIntervalsDays[(stage - 1).clamp(0, 2)];
      final due =
          _dateOnly(now ?? DateTime.now()).add(Duration(days: interval));
      wordKnown.remove(key);
      wordDueDates[key] = _isoDate(due);
      wordUnknownStages[key] = stage;
    }
    await _persistWordSrs();
    notifyListeners();
  }

  /// True when a "জানি না" word's due date is today or past.
  bool isWordDue(String editionDate, String headword, {DateTime? now}) {
    final due = wordDueDate(editionDate, headword);
    if (due == null) return false;
    final dt = DateTime.tryParse(due);
    if (dt == null) return false;
    return !_dateOnly(dt).isAfter(_dateOnly(now ?? DateTime.now()));
  }

  /// This edition's words due for revision: "জানি না" words whose
  /// due date is today or past. Overdue first (earliest due date),
  /// then alphabetically. "জানি" words and never-answered words are
  /// never in this list. This is the PER-EDITION pool; the revision
  /// tab shows [dueRevisionWords], the same rule across the last 7
  /// editions (Phase 5).
  List<VocabWord> dueWordsFor(Edition edition, {DateTime? now}) {
    final seen = <String>{};
    final due = <VocabWord>[];
    for (final w in [...edition.words, ...edition.revisionWords]) {
      if (!seen.add(w.headword)) continue;
      if (isWordDue(edition.date, w.headword, now: now)) due.add(w);
    }
    due.sort((a, b) {
      final da = wordDueDate(edition.date, a.headword) ?? '';
      final db = wordDueDate(edition.date, b.headword) ?? '';
      final byDate = da.compareTo(db);
      if (byDate != 0) return byDate;
      return a.headword.compareTo(b.headword);
    });
    return due;
  }

  /// Phase 5: the revision window is the 7 newest editions by
  /// edition_date. Words from older editions are out of revision
  /// (their SRS state is kept — nothing is deleted — they simply
  /// stop appearing until a newer edition re-uses the word).
  static const int revisionWindowEditions = 7;

  List<Edition> get revisionWindow {
    final sorted = [...editions]..sort((a, b) => b.date.compareTo(a.date));
    return sorted.take(revisionWindowEditions).toList();
  }

  /// Due revision words across the last 7 editions, each with the
  /// edition it belongs to (the SRS key is editionDate:headword, so
  /// the edition is needed to open the word and to read its due
  /// date). Same rules as [dueWordsFor]: only "জানি না" words whose
  /// due date is today or past; "জানি" words and never-answered
  /// words never appear. Overdue first (earliest due date), then
  /// newest edition, then alphabetically. Per-edition
  /// revision_words lists still feed the pool through
  /// [dueWordsFor], unchanged.
  List<({Edition edition, VocabWord word})> dueRevisionWords({DateTime? now}) {
    final out = <({Edition edition, VocabWord word, String due})>[];
    for (final edition in revisionWindow) {
      for (final word in dueWordsFor(edition, now: now)) {
        out.add((
          edition: edition,
          word: word,
          due: wordDueDate(edition.date, word.headword) ?? '',
        ));
      }
    }
    out.sort((a, b) {
      final byDue = a.due.compareTo(b.due);
      if (byDue != 0) return byDue;
      final byEdition = b.edition.date.compareTo(a.edition.date);
      if (byEdition != 0) return byEdition;
      return a.word.headword.compareTo(b.word.headword);
    });
    return out.map((e) => (edition: e.edition, word: e.word)).toList();
  }

  // --- Remote UI config (2026-11-26 §5) -------------------------------

  /// The config URL override stored in Profile (next to the
  /// edition-URL field). Empty means the default Pages URL.
  String get uiConfigUrlOverride => _prefs?.getString(_kUiConfigUrl) ?? '';

  Future<void> setUiConfigUrlOverride(String url) async {
    await _prefs?.setString(_kUiConfigUrl, url.trim());
    notifyListeners();
  }

  void setUiConfig(UiConfig config, {String? fetchedAt}) {
    uiConfig = config;
    if (fetchedAt != null) uiConfigFetchedAt = fetchedAt;
    notifyListeners();
  }

  /// Loads the remote UI config with the fallback chain: fresh
  /// network copy → last-good cached copy → bundled asset →
  /// hardcoded defaults. Never throws, never blocks launch.
  /// Throttled: skips the network when the last successful fetch
  /// was < 15 minutes ago, unless [force] is true (Home
  /// pull-to-refresh always forces). Only writes the cache and
  /// notifies when the config actually changed.
  Future<void> loadUiConfig({bool force = false}) async {
    try {
      final now = DateTime.now();
      var throttled = false;
      if (!force && uiConfigFetchedAt != null) {
        final last = DateTime.tryParse(uiConfigFetchedAt!);
        if (last != null && now.difference(last).inMinutes < 15) {
          throttled = true;
        }
      }
      if (!throttled) {
        final fetched = await const UiConfigService().fetchConfig(
          cacheBuster: uiConfig.configVersion,
        );
        if (fetched != null) {
          final raw = jsonEncode({
            'schema_version': 1,
            'config_version': fetched.configVersion,
            'updated_at': fetched.updatedAt,
            'home_sections': [
              for (final id in fetched.homeSections)
                {'id': id, 'enabled': true},
            ],
            if (fetched.hasFeaturedStory)
              'featured_story': {
                'edition_date': fetched.featuredEditionDate,
                'story_id': fetched.featuredStoryId,
              },
            'announcements': [
              for (final a in fetched.announcements)
                {
                  'id': a.id,
                  'enabled': a.enabled,
                  'style': a.style,
                  'title_bn': a.titleBn,
                  'title_en': a.titleEn,
                  'body_bn': a.bodyBn,
                  'body_en': a.bodyEn,
                  'action': {
                    'type': a.actionType,
                    'target': a.actionTarget,
                    'label_bn': a.actionLabelBn,
                    'label_en': a.actionLabelEn,
                  },
                  'dismissible': a.dismissible,
                  if (a.validFrom != null) 'valid_from': a.validFrom,
                  if (a.validUntil != null) 'valid_until': a.validUntil,
                },
            ],
            'featured_topics': [
              for (final s in fetched.featuredTopics) {'section': s},
            ],
            if (fetched.hasVocabOfDay)
              'vocab_of_the_day': {
                'edition_date': fetched.vocabEditionDate,
                'headword': fetched.vocabHeadword,
              },
            'quiz_of_the_day': {
              'enabled': fetched.quizOfDayEnabled,
              'mode': fetched.quizOfDayMode,
              'title_bn': fetched.quizTitleBn,
              'title_en': fetched.quizTitleEn,
              'subtitle_bn': fetched.quizSubtitleBn,
              'subtitle_en': fetched.quizSubtitleEn,
            },
            'texts': {'bn': fetched.textsBn, 'en': fetched.textsEn},
            'mission': {
              if (fetched.missionBriefingEditionDate != null &&
                  fetched.missionBriefingStoryId != null)
                'briefing': {
                  'edition_date': fetched.missionBriefingEditionDate,
                  'story_id': fetched.missionBriefingStoryId,
                },
              if (fetched.missionConnectionEditionDate != null &&
                  fetched.missionConnectionStoryId != null)
                'connection': {
                  'edition_date': fetched.missionConnectionEditionDate,
                  'story_id': fetched.missionConnectionStoryId,
                },
              if (fetched.missionWords.isNotEmpty)
                'words': fetched.missionWords,
              if (fetched.missionQuestions.isNotEmpty)
                'questions': fetched.missionQuestions,
            },
            'colours': {
              'primary': fetched.primaryToken,
              'accent': fetched.accentToken,
              'surface': fetched.surfaceToken,
              'hero_accent': fetched.heroAccentToken,
            },
          });
          final oldRaw = _prefs?.getString(_kUiConfigRaw);
          if (oldRaw != raw) {
            await _prefs?.setString(_kUiConfigRaw, raw);
            await _prefs?.setString(
                _kUiConfigVersion, '${fetched.configVersion}');
            final stamp = now.toIso8601String();
            await _prefs?.setString(_kUiConfigFetchedAt, stamp);
            setUiConfig(fetched, fetchedAt: stamp);
          } else if (uiConfigFetchedAt == null) {
            await _prefs?.setString(_kUiConfigFetchedAt, now.toIso8601String());
            uiConfigFetchedAt = now.toIso8601String();
          }
          return;
        }
      }
      // Network unavailable / invalid: keep the cached copy loaded
      // in init(); if there is none, try the bundled asset.
      if (_prefs?.getString(_kUiConfigRaw) == null) {
        try {
          final bundled = await rootBundle.loadString('assets/ui-config.json');
          final parsed = UiConfig.parse(bundled);
          if (parsed != null) setUiConfig(parsed);
        } catch (_) {}
      }
    } catch (_) {
      // Silent: defaults / cached copy stay in place.
    }
  }

  /// The config's featured story, resolved via [findStory]; null
  /// when the config names none or the story is not in a loaded
  /// edition (caller falls back to the first story).
  ({Edition edition, Story story})? get featuredStory {
    final cfg = uiConfig;
    if (!cfg.hasFeaturedStory) return null;
    for (final e in editions) {
      if (e.date != cfg.featuredEditionDate) continue;
      for (final s in e.stories) {
        if (s.id == cfg.featuredStoryId) return (edition: e, story: s);
      }
    }
    return null;
  }

  /// The config's vocab of the day, resolved via [findWord]; null
  /// when unnamed or not found (caller falls back to the first word).
  ({Edition edition, VocabWord word})? get featuredWord {
    final cfg = uiConfig;
    if (!cfg.hasVocabOfDay) return null;
    for (final e in editions) {
      if (e.date != cfg.vocabEditionDate) continue;
      for (final w in [...e.words, ...e.revisionWords]) {
        if (w.headword == cfg.vocabHeadword) return (edition: e, word: w);
      }
    }
    return null;
  }

  /// Active announcements the reader has not dismissed.
  List<UiAnnouncement> get visibleAnnouncements => uiConfig.activeAnnouncements
      .where((a) => !dismissedAnnouncements.contains(a.id))
      .toList();

  Future<void> dismissAnnouncement(String id) async {
    dismissedAnnouncements.add(id);
    await _prefs?.setStringList(
        _kDismissedAnnouncements, dismissedAnnouncements.toList());
    notifyListeners();
  }

  // --- Onboarding + goal ----------------------------------------------

  Future<void> setOnboardingDone() async {
    onboardingDone = true;
    await _prefs?.setBool(_kOnboardingDone, true);
    notifyListeners();
  }

  Future<void> setUserGoal(String goal) async {
    userGoal = goal;
    await _prefs?.setString(_kUserGoal, goal);
    notifyListeners();
  }

  // --- Written-practice drafts (local only) ---------------------------

  String writtenDraftKey(String editionDate, String storyId, int index) =>
      '$editionDate:$storyId:$index';

  String? writtenDraft(String editionDate, String storyId, int index) =>
      writtenDrafts[writtenDraftKey(editionDate, storyId, index)];

  Future<void> saveWrittenDraft(
      String editionDate, String storyId, int index, String text) async {
    final key = writtenDraftKey(editionDate, storyId, index);
    if (text.trim().isEmpty) {
      writtenDrafts.remove(key);
    } else {
      writtenDrafts[key] = text;
    }
    await _prefs?.setStringList(
      _kWrittenDrafts,
      writtenDrafts.entries
          .map((e) => jsonEncode({'k': e.key, 'v': e.value}))
          .toList(),
    );
    notifyListeners();
  }

  Story? findStory(String editionDate, String storyId) {
    for (final e in editions) {
      if (e.date != editionDate) continue;
      for (final s in e.stories) {
        if (s.id == storyId) return s;
      }
    }
    return null;
  }

  VocabWord? findWord(String editionDate, String headword) {
    for (final e in editions) {
      if (e.date != editionDate) continue;
      for (final w in [...e.words, ...e.revisionWords]) {
        if (w.headword == headword) return w;
      }
    }
    return null;
  }

  Edition? findEdition(String date) {
    for (final e in editions) {
      if (e.date == date) return e;
    }
    return null;
  }
}
