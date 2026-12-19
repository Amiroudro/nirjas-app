/// Exam Desk (Addendum §7): BCS preliminary to written to viva pathways,
/// syllabus weights per track, bank institution/post/circular profiles,
/// official notices, and the past-paper bank.
///
/// Data rules (Addendum §6/§7):
/// * Syllabus weights come from assets/syllabus-weights.json, never
///   hard-coded here. The 50th BCS table is the GENERAL preliminary
///   table; the 51st BCS is a SPECIAL medical/dental track with its own
///   table. It is shown as a separate track, never as general weights.
/// * Viva is 100 marks everywhere (SRO 412-I/2024). Never 200.
/// * Official notices come from assets/exam-notices.json, BPSC
///   (bpsc.gov.bd) only, verified 2026-11-26. They are visually
///   distinguished from editorial content ("সরকারি বিজ্ঞপ্তি" label
///   and a distinct bordered card) and never mixed with it.
/// * The past-paper bank reads assets/past-paper-bank.json, which is
///   currently empty: the screen shows the honest empty state, never
///   invented questions.
/// * Bank profiles carry an honest "pattern not yet verified for this
///   post" note where unverified. The common-core bank challenge does
///   NOT cover every bank exam, and this screen says so plainly.
///
/// Guide §9.9 shape: track selector as chips; one syllabus block per
/// subject (name, one coverage line, a thin pill progress bar, a
/// chevron for details); the long explanatory paragraph appears once
/// at the top, collapsed; a dashboard card never shows the same
/// sentence twice (§8.2). Lists show at most 5 rows, then an
/// "আরও দেখুন (N)" row that expands in place.
///
/// Accessibility: status is always text plus icon, never colour alone;
/// icon-only buttons carry Semantics labels; layouts use flexible
/// rows and columns (no fixed heights) so large text scale does not
/// clip; values are never truncated (§13.1).
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/exam_echo.dart';
import '../data/strings.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/exam_echo_chip.dart';
import '../widgets/living_facts_badge.dart';
import '../widgets/nirjas_components.dart';
import '../ui_engine/ui_engine.dart';
import '../widgets/nirjas_header.dart';
import '../widgets/ui_style_tokens.dart';
import '../widgets/utility_sections.dart';
import 'onboarding_screen.dart' show examTrackKey, loadExamTrack;

/// Screen chrome in the UI language (§5). Data content (syllabus
/// subject names, bank profile details, notice titles) stays as
/// published, in Bengali.
const Map<String, Map<String, String>> _edCopy = {
  'en': {
    'title': 'Exam Desk',
    'trackSection': 'Your track',
    'trackBcs': 'BCS (General)',
    'trackSpecial': 'BCS 51st Special (Medical/Dental)',
    'trackBank': 'Bank',
    'trackSemantics': 'Choose your exam track',
    'aboutTitle': 'How this desk works',
    'aboutTag': 'Guide',
    'aboutBody':
        'The written exam differs between the general and technical or professional streams. The technical stream has subject papers. The written marks distribution is given in each circular, so no number is guessed here. The viva is 100 marks, under SRO 412-I/2024. A 200-mark viva is old information and is not used.',
    'pathwayTitle': 'BCS path: Preliminary, Written, Viva',
    'targetDate': 'Target date',
    'setDate': 'Set a date',
    'pickDateHelp': 'Choose your target date',
    'cancel': 'Cancel',
    'confirm': 'OK',
    'prelimTitle': 'Preliminary',
    'prelimBody': 'MCQ exam, {n} marks in total.',
    'prelimBodyNoMarks': 'MCQ exam. See the marks table below.',
    'writtenTitle': 'Written',
    'writtenShort':
        'The written exam differs between the general and technical streams.',
    'vivaTitle': 'Viva',
    'vivaBody': 'Oral exam, {n} marks.',
    'weightsTitle': 'Syllabus marks distribution',
    'weightsEmpty': 'This track’s marks table has not been added yet.',
    'weightsSpecialNote':
        'Special track (medical/dental). There is no general 51st BCS table. Do not read this as a general table.',
    'weightsGeneralNote': 'General track preliminary table.',
    'totalMarks': '{n} marks in total',
    'vivaLine': 'Viva: {n} marks',
    'source': 'Source: {url}',
    'bankTitle': 'Bank profiles',
    'bankNote':
        'One general bank challenge does not cover every bank exam pattern. Check each post’s circular separately.',
    'bankNoteOther':
        'On the bank track these profiles become the main list. One general challenge does not cover every bank exam.',
    'verified': 'Verified',
    'unverified': 'Not verified',
    'bankUnverifiedNote':
        'This post’s exam pattern is not verified yet. Check the bank’s own circular (bb.org.bd) before applying.',
    'noticesTitle': 'Official notices',
    'noticesNote':
        'The notices below are verified from the official source (BPSC). They are not editorial news. The notice PDF is final.',
    'noticesEmpty': 'There is no verified official notice yet.',
    'noticeBadge': 'Official notice',
    'noticeClosed': 'Closed',
    'noticeOpen': 'Open',
    'noticeDocMissing': 'Document number: not published in the notice list',
    'noticeDoc': 'Document no.: {id}',
    'noticePublished': 'Published: {d}',
    'noticeDeadline': 'Deadline: {d}',
    'noticePdf': 'See PDF (bpsc.gov.bd)',
    'papersTitle': 'Past papers',
    'papersEmptyTitle': 'No verified past paper yet',
    'papersEmptyBody':
        'Past papers are added only after verification against the real question paper. No question is guessed. Once verified, they appear here with exam and year filters.',
    'papersAllExams': 'All exams',
    'papersAllYears': 'All years',
    'papersNone': 'No question matches this filter.',
    'papersMore': 'See more ({n})',
    'mapTitle': 'Syllabus coverage map',
    'mapEmpty': 'The marks table has not loaded yet. Check again later.',
    'mapSummary': '{covered} / {total} marks covered ({pct}%)',
    'mapMore': 'See more ({n})',
    'mapNotTested': 'Not yet tested',
    'mapStories': 'Stories: {read} / {linked} read',
    'mapQuiz': 'Quiz: {done} / {linked} answered',
    'livingTitle': 'Living facts',
    'livingScreenTitle': 'Living facts',
    'livingLedgerEmpty': 'The facts ledger has not loaded yet.',
    'livingChanged': '{n} facts changed. {total} facts in total',
    'livingBook': 'Facts ledger',
    'livingNotLoaded': 'The facts ledger has not loaded yet.',
    'echoTitle': 'Exam echo',
  },
  'bn': {
    'title': 'পরীক্ষা ডেস্ক',
    'trackSection': 'আপনার ট্র্যাক',
    'trackBcs': 'BCS (সাধারণ)',
    'trackSpecial': 'BCS ৫১তম বিশেষ (মেডিকেল/ডেন্টাল)',
    'trackBank': 'ব্যাংক',
    'trackSemantics': 'পরীক্ষার ট্র্যাক বেছে নিন',
    'aboutTitle': 'এই ডেস্ক কীভাবে কাজ করে',
    'aboutTag': 'নির্দেশনা',
    'aboutBody':
        'সাধারণ ও টেকনিক্যাল/প্রফেশনাল শাখার লিখিত পরীক্ষা আলাদা। টেকনিক্যাল শাখায় বিষয়ভিত্তিক পত্র থাকে। লিখিত পরীক্ষার নম্বরবণ্টন প্রতিটি বিজ্ঞপ্তিতে দেওয়া থাকে, এখানে অনুমান করে কোনো নম্বর লেখা হয়নি। ভাইভা ১০০ নম্বর, SRO 412-I/2024 অনুযায়ী। ২০০ নম্বরের ভাইভা পুরনো তথ্য, ব্যবহার করা হয় না।',
    'pathwayTitle': 'BCS পথ: প্রিলিমিনারি, লিখিত, ভাইভা',
    'targetDate': 'লক্ষ্যের তারিখ',
    'setDate': 'তারিখ বসান',
    'pickDateHelp': 'লক্ষ্যের তারিখ বেছে নিন',
    'cancel': 'বাতিল',
    'confirm': 'ঠিক আছে',
    'prelimTitle': 'প্রিলিমিনারি',
    'prelimBody': 'MCQ পরীক্ষা, মোট {n} নম্বর।',
    'prelimBodyNoMarks': 'MCQ পরীক্ষা। নম্বরবণ্টন নিচের সারণিতে দেখুন।',
    'writtenTitle': 'লিখিত',
    'writtenShort': 'সাধারণ ও টেকনিক্যাল শাখার লিখিত পরীক্ষা আলাদা।',
    'vivaTitle': 'মৌখিক (ভাইভা)',
    'vivaBody': 'মৌখিক পরীক্ষা, {n} নম্বর।',
    'weightsTitle': 'সিলেবাসের নম্বরবণ্টন',
    'weightsEmpty': 'এই ট্র্যাকের নম্বরবণ্টন এখনো যুক্ত হয়নি।',
    'weightsSpecialNote':
        'বিশেষ ট্র্যাক (মেডিকেল/ডেন্টাল)। সাধারণ ৫১তম বিসিএসের কোনো সারণি নেই, এটিকে সাধারণ সারণি হিসেবে দেখবেন না।',
    'weightsGeneralNote': 'সাধারণ ট্র্যাকের প্রিলিমিনারি সারণি।',
    'totalMarks': 'মোট {n} নম্বর',
    'vivaLine': 'ভাইভা: {n} নম্বর',
    'source': 'উৎস: {url}',
    'bankTitle': 'ব্যাংক প্রোফাইল',
    'bankNote':
        'একটি সাধারণ ব্যাংক চ্যালেঞ্জ সব ব্যাংক পরীক্ষার ধরন কভার করে না। প্রতিটি পদের বিজ্ঞপ্তি আলাদাভাবে দেখুন।',
    'bankNoteOther':
        'ব্যাংক ট্র্যাকে গেলে এই প্রোফাইলগুলোই মূল তালিকা হয়। একটি সাধারণ চ্যালেঞ্জ সব ব্যাংক পরীক্ষা কভার করে না।',
    'verified': 'যাচাইকৃত',
    'unverified': 'যাচাই হয়নি',
    'bankUnverifiedNote':
        'এই পদের পরীক্ষার ধরন এখনো যাচাই হয়নি। আবেদন করার আগে ব্যাংকের নিজস্ব বিজ্ঞপ্তি (bb.org.bd) দেখে নিন।',
    'noticesTitle': 'সরকারি বিজ্ঞপ্তি',
    'noticesNote':
        'নিচের বিজ্ঞপ্তিগুলো সরকারি উৎস (BPSC) থেকে যাচাই করা। এগুলো সম্পাদকীয় খবর নয়, বিজ্ঞপ্তির PDF-ই চূড়ান্ত।',
    'noticesEmpty': 'এখনো কোনো যাচাইকৃত সরকারি বিজ্ঞপ্তি নেই।',
    'noticeBadge': 'সরকারি বিজ্ঞপ্তি',
    'noticeClosed': 'সমাপ্ত',
    'noticeOpen': 'চলমান',
    'noticeDocMissing': 'নথি নম্বর: বিজ্ঞপ্তির তালিকায় প্রকাশিত হয়নি',
    'noticeDoc': 'নথি নম্বর: {id}',
    'noticePublished': 'প্রকাশ: {d}',
    'noticeDeadline': 'শেষ তারিখ: {d}',
    'noticePdf': 'PDF দেখুন (bpsc.gov.bd)',
    'papersTitle': 'বিগত বছরের প্রশ্ন',
    'papersEmptyTitle': 'এখনো যাচাইকৃত বিগত বছরের প্রশ্ন নেই',
    'papersEmptyBody':
        'বিগত বছরের প্রশ্ন শুধু আসল প্রশ্নপত্র থেকে যাচাই করে যুক্ত করা হয়। অনুমান করে কোনো প্রশ্ন লেখা হয় না। যাচাই হলে এখানে পরীক্ষা ও সাল অনুযায়ী ছাঁকনি সহ দেখানো হবে।',
    'papersAllExams': 'সব পরীক্ষা',
    'papersAllYears': 'সব সাল',
    'papersNone': 'এই ছাঁকনিতে কোনো প্রশ্ন নেই।',
    'papersMore': 'আরও দেখুন ({n})',
    'mapTitle': 'সিলেবাসের নম্বরভিত্তিক মানচিত্র',
    'mapEmpty': 'নম্বরবণ্টন এখনো লোড হয়নি। পরে আবার দেখুন।',
    'mapSummary': '{covered} / {total} নম্বর কভার হয়েছে ({pct}%)',
    'mapMore': 'আরও দেখুন ({n})',
    'mapNotTested': 'এখনো যাচাই হয়নি',
    'mapStories': 'গল্প: {read} / {linked} পড়া',
    'mapQuiz': 'কুইজ: {done} / {linked} দেওয়া',
    'livingTitle': 'জীবন্ত তথ্য (Living Facts)',
    'livingScreenTitle': 'জীবন্ত তথ্য',
    'livingLedgerEmpty': 'তথ্যের খাতা এখনো লোড হয়নি।',
    'livingChanged': '{n}টি তথ্য বদলেছে। মোট {total}টি তথ্য',
    'livingBook': 'তথ্যের খাতা',
    'livingNotLoaded': 'তথ্যের খাতা এখনো লোড হয়নি।',
    'echoTitle': 'পরীক্ষার প্রতিধ্বনি (Exam Echo)',
  },
};

String _ed(String lang, String key) =>
    _edCopy[lang]?[key] ?? _edCopy['en']![key]!;

/// The reader's chosen track, chosen at onboarding (Goal Pick) and
/// persisted under [examTrackKey] in SharedPreferences:
/// * 'bcs-general' — BCS (general): 50th BCS preliminary weights.
/// * 'bcs-51st-special' — BCS 51st special (medical/dental): its own
///   51st weights table, never the general table.
/// * 'bank' — Bank track: no BCS weights table; bank profiles instead.
/// A reader of this screen uses [loadExamTrack] to find which syllabus
/// table applies; the weights file is keyed by its `track` field
/// ('general' / 'special-medical-dental').
class ExamDeskScreen extends StatelessWidget {
  final AppState state;

  /// Optional pre-parsed data (tests / previews). When all three are
  /// given, [_load] skips the asset reads and uses them directly.
  /// In the real app they are always null and the screen loads
  /// assets/syllabus-weights.json, assets/exam-notices.json and
  /// assets/past-paper-bank.json itself. The seam exists because
  /// rootBundle loads started from initState do not drain inside a
  /// testWidgets body that already loaded the editions in setUpAll
  /// (same fake-async quirk as the cloze test) — the screen itself
  /// works on a real device, where the loads complete normally.
  final List<SyllabusWeights>? tables;
  final List<ExamNotice>? notices;
  final List<PastPaperQuestion>? pastPapers;

  /// Layout profile controller; tests inject their own.
  final UiProfileController? uiController;

  const ExamDeskScreen({
    super.key,
    required this.state,
    this.tables,
    this.notices,
    this.pastPapers,
    this.uiController,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Scaffold(
      backgroundColor: AppColors.groundFor(brightness),
      appBar: NirjasAppBar(title: _ed(state.lang, 'title')),
      body: SafeArea(
        top: false,
        bottom: true,
        child: ExamDeskSections(
          state: state,
          tables: tables,
          notices: notices,
          pastPapers: pastPapers,
          uiController: uiController,
        ),
      ),
    );
  }
}

/// Exam Desk section composition (P3 M4, FULL): the nine-plus
/// sections are engine nodes; internals stay the shipped
/// builders. The track selector is locked; weights renders
/// empty on the bank track (bank profiles then follow pathway,
/// as shipped). The builder preview renders this same widget
/// with [rootOverride] = staged tree and [inert] interactions.
class ExamDeskSections extends StatefulWidget {
  final AppState state;
  final List<SyllabusWeights>? tables;
  final List<ExamNotice>? notices;
  final List<PastPaperQuestion>? pastPapers;
  final UiProfileController? uiController;

  /// Staged tree for builder preview; null = active profile.
  final UiNode? rootOverride;

  /// Preview: utility actions inert (preview also absorbs taps).
  final bool inert;

  /// Preview embedding: column instead of its own ListView.
  final bool embedded;

  const ExamDeskSections({
    super.key,
    required this.state,
    this.tables,
    this.notices,
    this.pastPapers,
    this.uiController,
    this.rootOverride,
    this.inert = false,
    this.embedded = false,
  });

  @override
  State<ExamDeskSections> createState() => _ExamDeskSectionsState();
}

class _BankProfile {
  final String institution;
  final String post;
  final String circular;
  final String detail;
  final bool verified;

  const _BankProfile({
    required this.institution,
    required this.post,
    required this.circular,
    required this.detail,
    required this.verified,
  });
}

/// Bank profiles. Only the facts stated here are shown; anything not
/// verified on the bank's own site is flagged unverified in the UI.
/// Bangladesh Bank's site (bb.org.bd / erecruitment.bb.org.bd) blocks
/// automated fetching, so its 26 Nov 2026 AD circular could not be
/// verified there — it is shown with that note, not as a verified fact.
const List<_BankProfile> _bankProfiles = [
  _BankProfile(
    institution: 'বাংলাদেশ ব্যাংক',
    post: 'সহকারী পরিচালক (সাধারণ)',
    circular: 'বিজ্ঞপ্তি নং ৯০/২০২৬',
    detail: '১৫০টি পদ। আবেদন ৩০ নভেম্বর – ২৭ ডিসেম্বর ২০২৬, ফি ২০০ টাকা। '
        'সামাজিক মাধ্যমে প্রকাশিত বিজ্ঞপ্তির অনুলিপি থেকে পাওয়া তথ্য।',
    verified: false,
  ),
  _BankProfile(
    institution: 'বাংলাদেশ ব্যাংক',
    post: 'সহকারী পরিচালক (এক্স-ক্যাডার, আইন)',
    circular: 'বিজ্ঞপ্তি নং ৬৬/২০২৬',
    detail: '৫টি পদ। আবেদনের সময়সীমা ২০ সেপ্টেম্বর ২০২৬ শেষ হয়েছে। '
        'ব্যাংকের নিজস্ব সাইটে সরাসরি যাচাই হয়নি।',
    verified: false,
  ),
  _BankProfile(
    institution: 'ব্যাংককার্স সিলেকশন কমিটি (সমন্বিত ব্যাংক)',
    post: 'সিনিয়র অফিসার / অফিসার (সাধারণ)',
    circular: 'বর্তমান কোনো বিজ্ঞপ্তি যাচাই করা হয়নি',
    detail: 'সমন্বিত ব্যাংক পরীক্ষার ধরন প্রতিটি বিজ্ঞপ্তিতে আলাদা হতে পারে।',
    verified: false,
  ),
];

/// Parsed exam assets, cached across mounts so the Visual
/// Builder preview (and repeat visits) show real sections
/// immediately instead of a spinner on every open.
({
  List<SyllabusWeights> tables,
  List<ExamNotice> notices,
  List<PastPaperQuestion> papers
})? _examDataCache;

Future<void> preloadExamDeskData() async {
  if (_examDataCache != null) return;
  var tables = <SyllabusWeights>[];
  var notices = <ExamNotice>[];
  var papers = <PastPaperQuestion>[];
  try {
    final raw = await rootBundle.loadString('assets/syllabus-weights.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    tables = (decoded['tables'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(SyllabusWeights.fromJson)
        .toList();
  } catch (_) {}
  try {
    final raw = await rootBundle.loadString('assets/exam-notices.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    notices = (decoded['notices'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ExamNotice.fromJson)
        .toList();
  } catch (_) {}
  try {
    final raw = await rootBundle.loadString('assets/past-paper-bank.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    papers = (decoded['questions'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(PastPaperQuestion.fromJson)
        .where((q) => (q.sourceUrl ?? '').isNotEmpty)
        .toList();
  } catch (_) {}
  _examDataCache = (tables: tables, notices: notices, papers: papers);
}

class _ExamDeskSectionsState extends State<ExamDeskSections> {
  List<SyllabusWeights> _tables = [];
  List<ExamNotice> _notices = [];
  List<PastPaperQuestion> _pastPapers = [];
  String _track = 'bcs-general';
  String? _targetDate;
  String _paperExamFilter = 'সব';
  int? _paperYearFilter;
  bool _loaded = false;
  bool _showAllSubjects = false;
  bool _showAllWeights = false;
  bool _showAllPapers = false;

  Future<void> _load() async {
    final track = await loadExamTrack();
    var tables = <SyllabusWeights>[];
    var notices = <ExamNotice>[];
    var papers = <PastPaperQuestion>[];
    if (_examDataCache != null &&
        widget.tables == null &&
        widget.notices == null &&
        widget.pastPapers == null) {
      tables = _examDataCache!.tables;
      notices = _examDataCache!.notices;
      papers = _examDataCache!.papers;
    } else if (widget.tables != null &&
        widget.notices != null &&
        widget.pastPapers != null) {
      // Pre-parsed data supplied (tests): no asset reads needed.
      tables = widget.tables!;
      notices = widget.notices!;
      papers = widget.pastPapers!;
    } else {
      try {
        final raw = await rootBundle.loadString('assets/syllabus-weights.json');
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final list = decoded['tables'] as List? ?? const [];
        tables = list
            .whereType<Map<String, dynamic>>()
            .map(SyllabusWeights.fromJson)
            .toList();
      } catch (_) {}
      try {
        final raw = await rootBundle.loadString('assets/exam-notices.json');
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final list = decoded['notices'] as List? ?? const [];
        notices = list
            .whereType<Map<String, dynamic>>()
            .map(ExamNotice.fromJson)
            .toList();
      } catch (_) {}
      try {
        final raw = await rootBundle.loadString('assets/past-paper-bank.json');
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final list = decoded['questions'] as List? ?? const [];
        papers = list
            .whereType<Map<String, dynamic>>()
            .map(PastPaperQuestion.fromJson)
            .where((q) => (q.sourceUrl ?? '').isNotEmpty)
            .toList();
      } catch (_) {}
    }
    if (widget.tables == null) {
      _examDataCache = (tables: tables, notices: notices, papers: papers);
    }
    String? target;
    try {
      final prefs = await SharedPreferences.getInstance();
      target = prefs.getString('exam_target_date');
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _track = track;
      _tables = tables;
      _notices = notices;
      _pastPapers = papers;
      _loaded = true;
      _targetDate = target;
    });
  }

  /// The weights table for the reader's track: 'general' for
  /// bcs-general, 'special-medical-dental' for bcs-51st-special.
  /// The bank track has no BCS table — the caller shows bank
  /// profiles instead.
  SyllabusWeights? get _tableForTrack {
    final wanted =
        _track == 'bcs-51st-special' ? 'special-medical-dental' : 'general';
    for (final t in _tables) {
      if (t.track == wanted) return t;
    }
    return null;
  }

  String _trackLabel(String track, String lang) => switch (track) {
        'bcs-51st-special' => _ed(lang, 'trackSpecial'),
        'bank' => _ed(lang, 'trackBank'),
        _ => _ed(lang, 'trackBcs'),
      };

  Future<void> _pickTrack(String track) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(examTrackKey, track);
    setState(() => _track = track);
  }

  Future<void> _pickTargetDate() async {
    final lang = widget.state.lang;
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate:
          _targetDate != null ? DateTime.tryParse(_targetDate!) ?? now : now,
      firstDate: now,
      lastDate: DateTime(now.year + 3, now.month, now.day),
      helpText: _ed(lang, 'pickDateHelp'),
      cancelText: _ed(lang, 'cancel'),
      confirmText: _ed(lang, 'confirm'),
    );
    if (picked == null) return;
    final iso =
        '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('exam_target_date', iso);
    setState(() => _targetDate = iso);
  }

  UiProfileController get _controller =>
      widget.uiController ?? UiProfileController.shared;

  @override
  void initState() {
    super.initState();
    _controller.ensureLoaded();
    _load();
  }

  UiEngineRegistries _registries(String lang, Brightness brightness) {
    final table = _tableForTrack;
    final registries = UiEngineRegistries();
    registerUtilitySections(registries,
        state: widget.state, inert: widget.inert);
    Widget titled(String titleKey, Widget child) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [_sectionTitle(_ed(lang, titleKey)), child],
        );
    registries.components.registerAll({
      'exam.track': (context, ctx) => titled('trackSection', _trackChips(lang)),
      'exam.about': (context, ctx) => NirjasAccordion(
            title: _ed(lang, 'aboutTitle'),
            tag: _ed(lang, 'aboutTag'),
            fill: NirjasFill.sky,
            body: Text(
              _ed(lang, 'aboutBody'),
              textAlign: TextAlign.justify,
              style: AppType.body.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness)),
            ),
          ),
      'exam.pathway': (context, ctx) =>
          titled('pathwayTitle', _pathwayCard(table, lang, brightness)),
      // Conditional on track: empty on the bank track, exactly
      // as shipped (bank profiles then follow pathway).
      'exam.weights': (context, ctx) => _track == 'bank'
          ? const SizedBox.shrink()
          : titled(
              'weightsTitle',
              table == null
                  ? _HonestNote(_ed(lang, 'weightsEmpty'))
                  : _weightsCard(table, lang, brightness)),
      'exam.bank': (context, ctx) => titled(
            'bankTitle',
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _HonestNote(
                    _ed(lang, _track == 'bank' ? 'bankNote' : 'bankNoteOther')),
                const SizedBox(height: AppSpacing.s12),
                for (final p in _bankProfiles) ...[
                  _bankProfileCard(p, lang, brightness),
                  const SizedBox(height: AppSpacing.s12),
                ],
              ],
            ),
          ),
      'exam.notices': (context, ctx) => titled(
            'noticesTitle',
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _HonestNote(_ed(lang, 'noticesNote')),
                const SizedBox(height: AppSpacing.s12),
                if (_notices.isEmpty)
                  _HonestNote(_ed(lang, 'noticesEmpty'))
                else
                  for (final n in _notices) ...[
                    _noticeCard(n, lang, brightness),
                    const SizedBox(height: AppSpacing.s12),
                  ],
              ],
            ),
          ),
      'exam.papers': (context, ctx) =>
          titled('papersTitle', _pastPaperSection(lang, brightness)),
      'exam.map': (context, ctx) =>
          titled('mapTitle', _syllabusMapSection(table, lang, brightness)),
      'exam.living': (context, ctx) =>
          titled('livingTitle', _livingFactsEntry(lang, brightness)),
      'exam.echo': (context, ctx) => titled(
            'echoTitle',
            ExamEchoPanel(
              results: computeAllEchoes(_pastPapers),
              summary: summarizePastPaperBank(_pastPapers),
              lang: lang,
            ),
          ),
    });
    return registries;
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final lang = widget.state.lang;
    if (!_loaded) {
      return const Center(child: CircularProgressIndicator());
    }
    Widget tree(UiNode root) {
      final renderer = UiRenderer(_registries(lang, brightness));
      return UiStyleScope(
        colorResolver: nirjasColorToken,
        child: Builder(builder: (context) => renderer.render(context, root)),
      );
    }

    final override = widget.rootOverride;
    if (override != null) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.screen),
        child: tree(override),
      );
    }
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final root = _controller.screen('exam')?.root ??
            defaultUiProfile().screen('exam')!.root;
        if (widget.embedded) {
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.screen),
            child: tree(root),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [tree(root)],
        );
      },
    );
  }

  // Reference rhythm (M4): same typographic opener as story
  // sections — accent rule over ink title, no extra boxes.
  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.s12),
        child: StorySectionHeading(title: text),
      );

  /// Marks-weighted syllabus map (merge wiring): per-subject marks
  /// covered vs total, from [AppState.marksWeightedCoverage]. The
  /// weights come from assets/syllabus-weights.json, 50th BCS table
  /// only, viva 100. A subject counts only through items actually
  /// studied (stories read / quiz questions answered).
  ///
  /// §9.9 shape: one block per subject, with the subject name, one
  /// coverage line, a thin pill progress bar, and a chevron for the
  /// details behind it. At most 5 blocks, then "আরও দেখুন (N)".
  Widget _syllabusMapSection(
      SyllabusWeights? table, String lang, Brightness brightness) {
    final state = widget.state;
    final coverage = state.marksWeightedCoverage();
    if (coverage.rows.isEmpty) {
      return _HonestNote(_ed(lang, 'mapEmpty'));
    }
    // The table label, built here from the table so the numerals
    // follow the UI language (§5). AppState.weightsLabel carries
    // the same words, also following §5 (Phase 4).
    final tableLabel = table == null
        ? ''
        : storyDigits(
            '${table.cycle}, ${table.totalMarks} ${state.t('marksUnit')}',
            lang,
          );
    final summary = storyDigits(
      _ed(lang, 'mapSummary')
          .replaceAll('{covered}', coverage.marksCovered.round().toString())
          .replaceAll('{total}', coverage.totalMarks.toString())
          .replaceAll('{pct}', coverage.percent.toStringAsFixed(0)),
      lang,
    );
    final rows =
        _showAllSubjects ? coverage.rows : coverage.rows.take(5).toList();
    final remaining = coverage.rows.length - rows.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (tableLabel.isNotEmpty)
          Text(
            tableLabel,
            style: AppType.bodyStrong.copyWith(
                color: AppColors.inkFor(Theme.of(context).brightness)),
          ),
        const SizedBox(height: AppSpacing.s4),
        Text(
          summary,
          textAlign: TextAlign.justify,
          style: AppType.body.copyWith(
            color: AppColors.secondaryFor(brightness),
          ),
        ),
        const SizedBox(height: AppSpacing.s12),
        for (final row in rows) ...[
          _SubjectBlock(
            row: row,
            lang: lang,
            marksUnit: state.t('marksUnit'),
          ),
          const SizedBox(height: AppSpacing.s12),
        ],
        if (remaining > 0)
          SizedBox(
            width: double.infinity,
            child: NirjasButton(
              label: storyDigits(
                _ed(lang, 'mapMore').replaceAll('{n}', remaining.toString()),
                lang,
              ),
              variant: NirjasButtonVariant.quiet,
              onPressed: () => setState(() => _showAllSubjects = true),
            ),
          ),
      ],
    );
  }

  /// Entry to the Living Facts ledger: how many facts changed.
  Widget _livingFactsEntry(String lang, Brightness brightness) {
    final ledger = widget.state.factLedger;
    final changed = ledger.where((e) => e.superseded).length;
    final muted = AppColors.secondaryFor(brightness);
    return NirjasBlock(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => LivingFactsScreen(state: widget.state),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.update),
          const SizedBox(width: AppSpacing.s16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _ed(lang, 'livingBook'),
                  style: AppType.bodyStrong.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness)),
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  ledger.isEmpty
                      ? _ed(lang, 'livingLedgerEmpty')
                      : storyDigits(
                          _ed(lang, 'livingChanged')
                              .replaceAll('{n}', changed.toString())
                              .replaceAll('{total}', ledger.length.toString()),
                          lang,
                        ),
                  style: AppType.caption.copyWith(color: muted),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }

  Widget _trackChips(String lang) {
    const tracks = ['bcs-general', 'bcs-51st-special', 'bank'];
    return Semantics(
      label: _ed(lang, 'trackSemantics'),
      child: Wrap(
        spacing: AppSpacing.s8,
        runSpacing: AppSpacing.s8,
        children: [
          for (final t in tracks)
            NirjasChip(
              label: _trackLabel(t, lang),
              selected: _track == t,
              onSelected: (_) => _pickTrack(t),
            ),
        ],
      ),
    );
  }

  Widget _pathwayCard(
      SyllabusWeights? table, String lang, Brightness brightness) {
    final prelim = table?.totalMarks;
    final viva = table?.vivaMarks ?? 100;
    final steps = [
      (
        title: '${storyDigits('1', lang)}. ${_ed(lang, 'prelimTitle')}',
        body: prelim == null
            ? _ed(lang, 'prelimBodyNoMarks')
            : storyDigits(
                _ed(lang, 'prelimBody').replaceAll('{n}', prelim.toString()),
                lang,
              ),
      ),
      (
        title: '${storyDigits('2', lang)}. ${_ed(lang, 'writtenTitle')}',
        body: _ed(lang, 'writtenShort'),
      ),
      (
        title: '${storyDigits('3', lang)}. ${_ed(lang, 'vivaTitle')}',
        body: storyDigits(
          _ed(lang, 'vivaBody').replaceAll('{n}', viva.toString()),
          lang,
        ),
      ),
    ];
    final hairline = AppColors.hairlineFor(brightness);
    // Sweep 2026-11-28: at 200% text the "Set a date" button leaves
    // the "Target date" label ~120px, so "Target" broke mid-word
    // ("Targe/t date"). Above 1.3x the label sits above the button
    // at full width. At 1.0x the single row is unchanged.
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final targetLabel = Text(
      _ed(lang, 'targetDate'),
      style: AppType.bodyStrong
          .copyWith(color: AppColors.inkFor(Theme.of(context).brightness)),
    );
    final dateButton = NirjasButton(
      label: _targetDate ?? _ed(lang, 'setDate'),
      variant: NirjasButtonVariant.quiet,
      icon: Icons.calendar_today_outlined,
      onPressed: _pickTargetDate,
    );
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (largeText) ...[
            targetLabel,
            const SizedBox(height: AppSpacing.s8),
            Align(
              alignment: Alignment.centerLeft,
              child: dateButton,
            ),
          ] else
            Row(
              children: [
                Expanded(child: targetLabel),
                dateButton,
              ],
            ),
          const SizedBox(height: AppSpacing.s8),
          for (var i = 0; i < steps.length; i++) ...[
            if (i > 0) ...[
              Divider(height: AppSpacing.s24, color: hairline),
            ],
            Text(
              steps[i].title,
              style: AppType.bodyStrong.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness)),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(steps[i].body,
                textAlign: TextAlign.justify,
                style: AppType.body.copyWith(
                    color: AppColors.inkFor(Theme.of(context).brightness))),
          ],
        ],
      ),
    );
  }

  Widget _weightsCard(
      SyllabusWeights table, String lang, Brightness brightness) {
    final maxMarks =
        table.subjects.fold<int>(0, (m, s) => s.marks > m ? s.marks : m);
    final subjects =
        _showAllWeights ? table.subjects : table.subjects.take(5).toList();
    final remaining = table.subjects.length - subjects.length;
    final muted = AppColors.secondaryFor(brightness);
    final marksUnit = widget.state.t('marksUnit');
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  table.cycle,
                  style: AppType.bodyStrong.copyWith(
                      color: AppColors.inkFor(Theme.of(context).brightness)),
                ),
              ),
              NirjasTag(
                label: storyDigits(
                  _ed(lang, 'totalMarks')
                      .replaceAll('{n}', table.totalMarks.toString()),
                  lang,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            table.track == 'special-medical-dental'
                ? _ed(lang, 'weightsSpecialNote')
                : _ed(lang, 'weightsGeneralNote'),
            textAlign: TextAlign.justify,
            style: AppType.caption.copyWith(color: muted),
          ),
          const SizedBox(height: AppSpacing.s12),
          for (final s in subjects) ...[
            Text(
              s.nameBn,
              style: AppType.body.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness)),
            ),
            const SizedBox(height: AppSpacing.s4),
            NirjasProgressBar(
              fraction: maxMarks == 0 ? 0 : s.marks / maxMarks,
              label: storyDigits('${s.marks} $marksUnit', lang),
            ),
            const SizedBox(height: AppSpacing.s12),
          ],
          if (remaining > 0) ...[
            SizedBox(
              width: double.infinity,
              child: NirjasButton(
                label: storyDigits(
                  _ed(lang, 'mapMore').replaceAll('{n}', remaining.toString()),
                  lang,
                ),
                variant: NirjasButtonVariant.quiet,
                onPressed: () => setState(() => _showAllWeights = true),
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
          ],
          Text(
            storyDigits(
              _ed(lang, 'vivaLine')
                  .replaceAll('{n}', table.vivaMarks.toString()),
              lang,
            ),
            style: AppType.bodyStrong.copyWith(
                color: AppColors.inkFor(Theme.of(context).brightness)),
          ),
          if (table.sourceUrl != null) ...[
            const SizedBox(height: AppSpacing.s4),
            Text(
              _ed(lang, 'source').replaceAll('{url}', table.sourceUrl!),
              style: AppType.caption.copyWith(color: muted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _bankProfileCard(_BankProfile p, String lang, Brightness brightness) {
    final muted = AppColors.secondaryFor(brightness);
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.institution,
                      style: AppType.title.copyWith(
                          color:
                              AppColors.inkFor(Theme.of(context).brightness)),
                    ),
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      p.post,
                      style: AppType.bodyStrong.copyWith(
                          color:
                              AppColors.inkFor(Theme.of(context).brightness)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              NirjasTag(
                label: p.verified
                    ? _ed(lang, 'verified')
                    : _ed(lang, 'unverified'),
                fill: p.verified ? NirjasFill.sage : NirjasFill.blush,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(p.circular, style: AppType.body.copyWith(color: muted)),
          const SizedBox(height: AppSpacing.s4),
          Text(p.detail,
              style: AppType.body.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness))),
          if (!p.verified) ...[
            const SizedBox(height: AppSpacing.s8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outlined,
                  color: muted,
                ),
                const SizedBox(width: AppSpacing.s8),
                Expanded(
                  child: Text(
                    _ed(lang, 'bankUnverifiedNote'),
                    style: AppType.caption.copyWith(color: muted),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _noticeCard(ExamNotice n, String lang, Brightness brightness) {
    final closed = n.status == 'closed';
    final muted = AppColors.secondaryFor(brightness);
    return NirjasBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            children: [
              NirjasTag(
                label: _ed(lang, 'noticeBadge'),
                fill: NirjasFill.sky,
              ),
              NirjasTag(
                label: closed
                    ? _ed(lang, 'noticeClosed')
                    : _ed(lang, 'noticeOpen'),
                fill: closed ? NirjasFill.blush : NirjasFill.sage,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            n.titleBn,
            style: AppType.title.copyWith(
                color: AppColors.inkFor(Theme.of(context).brightness)),
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(
            n.issuer,
            style: AppType.body.copyWith(color: muted),
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(
            (n.documentId != null && n.documentId!.isNotEmpty)
                ? _ed(lang, 'noticeDoc').replaceAll('{id}', n.documentId!)
                : _ed(lang, 'noticeDocMissing'),
            style: AppType.body.copyWith(
                color: AppColors.inkFor(Theme.of(context).brightness)),
          ),
          if (n.publishedDate != null) ...[
            const SizedBox(height: AppSpacing.s4),
            Text(
              _ed(lang, 'noticePublished').replaceAll('{d}', n.publishedDate!),
              style: AppType.body.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness)),
            ),
          ],
          if (n.deadline != null) ...[
            const SizedBox(height: AppSpacing.s4),
            Text(
              _ed(lang, 'noticeDeadline').replaceAll('{d}', n.deadline!),
              style: AppType.bodyStrong.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness)),
            ),
          ],
          if (n.pdfUrl != null) ...[
            const SizedBox(height: AppSpacing.s12),
            Semantics(
              button: true,
              label: '${_ed(lang, 'noticePdf')}: ${n.titleBn}',
              child: NirjasButton(
                label: _ed(lang, 'noticePdf'),
                variant: NirjasButtonVariant.secondary,
                icon: Icons.picture_as_pdf_outlined,
                onPressed: () => openExternalUrl(n.pdfUrl),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _pastPaperSection(String lang, Brightness brightness) {
    if (_pastPapers.isEmpty) {
      return NirjasReadingBlock(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _ed(lang, 'papersEmptyTitle'),
              style: AppType.bodyStrong.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness)),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              _ed(lang, 'papersEmptyBody'),
              style: AppType.body.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness)),
            ),
          ],
        ),
      );
    }
    final exams = <String>{for (final q in _pastPapers) q.exam};
    final years = <int>{for (final q in _pastPapers) q.year};
    final sortedYears = years.toList()..sort((a, b) => b.compareTo(a));
    final filtered = _pastPapers.where((q) {
      if (_paperExamFilter != 'সব' && q.exam != _paperExamFilter) {
        return false;
      }
      if (_paperYearFilter != null && q.year != _paperYearFilter) {
        return false;
      }
      return true;
    }).toList();
    final shown = _showAllPapers ? filtered : filtered.take(5).toList();
    final remaining = filtered.length - shown.length;
    final muted = AppColors.secondaryFor(brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s8,
          children: [
            NirjasChip(
              label: _ed(lang, 'papersAllExams'),
              selected: _paperExamFilter == 'সব',
              onSelected: (_) => setState(() => _paperExamFilter = 'সব'),
            ),
            for (final e in exams)
              NirjasChip(
                label: e,
                selected: _paperExamFilter == e,
                onSelected: (_) => setState(() => _paperExamFilter = e),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.s8),
        Wrap(
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s8,
          children: [
            NirjasChip(
              label: _ed(lang, 'papersAllYears'),
              selected: _paperYearFilter == null,
              onSelected: (_) => setState(() => _paperYearFilter = null),
            ),
            for (final y in sortedYears)
              NirjasChip(
                label: storyDigits('$y', lang),
                selected: _paperYearFilter == y,
                onSelected: (_) => setState(() => _paperYearFilter = y),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.s12),
        if (filtered.isEmpty)
          Text(
            _ed(lang, 'papersNone'),
            style: AppType.body.copyWith(
                color: AppColors.inkFor(Theme.of(context).brightness)),
          )
        else ...[
          for (final q in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s8),
              child: NirjasReadingBlock(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      q.questionBn,
                      style: AppType.body.copyWith(
                          color:
                              AppColors.inkFor(Theme.of(context).brightness)),
                    ),
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      storyDigits(
                        '${q.exam} • ${q.year} • ${q.subject}',
                        lang,
                      ),
                      style: AppType.caption.copyWith(color: muted),
                    ),
                  ],
                ),
              ),
            ),
          if (remaining > 0)
            SizedBox(
              width: double.infinity,
              child: NirjasButton(
                label: storyDigits(
                  _ed(lang, 'papersMore')
                      .replaceAll('{n}', remaining.toString()),
                  lang,
                ),
                variant: NirjasButtonVariant.quiet,
                onPressed: () => setState(() => _showAllPapers = true),
              ),
            ),
        ],
      ],
    );
  }
}

/// One syllabus subject (§9.9): the subject name, one coverage
/// line ("০/৩০ নম্বর"), a thin pill progress bar, and a chevron for
/// the details behind it. The name and the coverage line are on
/// separate lines so neither can be clipped at large text scale
/// (§13.1). The details (stories read, quiz answered) stay behind
/// the chevron; a subject with nothing linked says so, never 0%.
class _SubjectBlock extends StatefulWidget {
  final SubjectCoverage row;
  final String lang;
  final String marksUnit;

  const _SubjectBlock({
    required this.row,
    required this.lang,
    required this.marksUnit,
  });

  @override
  State<_SubjectBlock> createState() => _SubjectBlockState();
}

class _SubjectBlockState extends State<_SubjectBlock> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final lang = widget.lang;
    final brightness = Theme.of(context).brightness;
    final muted = AppColors.secondaryFor(brightness);
    final coverage = row.coverage;
    final coveredMarks = row.marksCovered.round();
    final coverageLine = storyDigits(
      '$coveredMarks/${row.marks} ${widget.marksUnit}',
      lang,
    );
    return Semantics(
      button: true,
      expanded: _open,
      child: GestureDetector(
        onTap: () => setState(() => _open = !_open),
        child: NirjasBlock(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      row.nameBn,
                      style: AppType.bodyStrong.copyWith(
                          color:
                              AppColors.inkFor(Theme.of(context).brightness)),
                    ),
                  ),
                  Icon(
                    _open ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(
                coverageLine,
                style: AppType.body.copyWith(
                    color: AppColors.inkFor(Theme.of(context).brightness)),
              ),
              const SizedBox(height: AppSpacing.s8),
              NirjasProgressBar(
                fraction: coverage ?? 0,
                // No label when nothing is linked: a 0% would claim
                // a tested 0, and the details say "not yet tested".
                label: coverage == null
                    ? ''
                    : storyDigits('${(coverage * 100).round()}%', lang),
              ),
              if (_open) ...[
                const SizedBox(height: AppSpacing.s12),
                Divider(
                  height: 1,
                  color: AppColors.hairlineFor(brightness),
                ),
                const SizedBox(height: AppSpacing.s12),
                if (coverage == null)
                  Text(
                    _ed(lang, 'mapNotTested'),
                    style: AppType.body.copyWith(color: muted),
                  )
                else ...[
                  Text(
                    storyDigits(
                      _ed(lang, 'mapStories')
                          .replaceAll('{read}', row.storiesRead.toString())
                          .replaceAll('{linked}', row.storiesLinked.toString()),
                      lang,
                    ),
                    style: AppType.body.copyWith(
                        color: AppColors.inkFor(Theme.of(context).brightness)),
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  Text(
                    storyDigits(
                      _ed(lang, 'mapQuiz')
                          .replaceAll('{done}', row.quizAttempted.toString())
                          .replaceAll('{linked}', row.quizLinked.toString()),
                      lang,
                    ),
                    style: AppType.body.copyWith(
                        color: AppColors.inkFor(Theme.of(context).brightness)),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A short, honest note — text only, no colour-only meaning.
class _HonestNote extends StatelessWidget {
  final String text;

  const _HonestNote(this.text);

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return NirjasReadingBlock(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outlined,
            color: AppColors.secondaryFor(brightness),
          ),
          const SizedBox(width: AppSpacing.s8),
          Expanded(
            child: Text(
              text,
              style: AppType.body.copyWith(
                  color: AppColors.inkFor(Theme.of(context).brightness)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Living Facts ledger (merge wiring 2026-11-27): every ledger
/// entry, superseded ones with the old to new badge (source + date),
/// current ones as plain rows. Nothing here is invented — the list
/// is assets/fact-ledger.json via [AppState.factLedger].
class LivingFactsScreen extends StatelessWidget {
  final AppState state;

  const LivingFactsScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final lang = state.lang;
    final ledger = state.factLedger;
    final brightness = Theme.of(context).brightness;
    final muted = AppColors.secondaryFor(brightness);
    return Scaffold(
      backgroundColor: AppColors.groundFor(brightness),
      appBar: NirjasAppBar(title: _ed(lang, 'livingScreenTitle')),
      body: SafeArea(
        top: false,
        bottom: true,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            if (ledger.isEmpty)
              _HonestNote(_ed(lang, 'livingNotLoaded'))
            else
              for (final entry in ledger) ...[
                if (entry.superseded &&
                    findLivingFactsReplacement(ledger, entry) != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.s12),
                    child: LivingFactsBadge(
                      oldEntry: entry,
                      newEntry: findLivingFactsReplacement(ledger, entry)!,
                      lang: lang,
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.s12),
                    child: NirjasReadingBlock(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (lang == 'en' &&
                                    entry.claimEn != null &&
                                    entry.claimEn!.trim().isNotEmpty)
                                ? entry.claimEn!
                                : entry.claimBn,
                            style: AppType.body.copyWith(
                                color: AppColors.inkFor(
                                    Theme.of(context).brightness)),
                          ),
                          const SizedBox(height: AppSpacing.s4),
                          Text(
                            '${entry.sourceName ?? entry.sourceUrl} • ${entry.asOf}',
                            style: AppType.caption.copyWith(color: muted),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
          ],
        ),
      ),
    );
  }
}
