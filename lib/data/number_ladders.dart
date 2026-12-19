/// Number Ladder (reference cards, 2026-11-27).
///
/// Tap any stat in a story to see its threshold, its history, and its
/// peers, then play "higher or lower?".
///
/// VERIFIED-ONLY RULE: every rung carries a source (name + http URL +
/// as-of date). A stat with no verified threshold gets NO ladder rather
/// than a guessed one — see [noLadderStats] for the stats that were
/// checked and deliberately left without a ladder.
///
/// The one ladder built so far is the LDC graduation ladder, from
/// Rudro's example: Bangladesh's GNI per capita ($2,684) against the
/// graduation threshold ($1,306), with HAI and EVI as sibling steps.
/// All four rungs trace to the UN DESA / CDP 2024 triennial review
/// (Bangladesh country profile), cross-checked against the UN-OHRLLS
/// LDC category page. The 2018 history points are deliberately
/// OMITTED: sources conflict on them (GNI $1,274 vs $1,324; HAI 73.2
/// vs 73.4; EVI 25.2 vs 27.8), so the history runs 2021 → 2024 only,
/// where the editions, CPD and the Daily Star all agree.
library;

import '../state/app_state.dart';

/// A verified source: name + http URL + as-of date. All three must be
/// present — a rung with an incomplete source must not be shown.
class VerifiedSource {
  final String name;
  final String url;
  final String asOf;

  const VerifiedSource({
    required this.name,
    required this.url,
    required this.asOf,
  });

  /// True only when the source can be shown: a name, an http(s) URL
  /// and an as-of date are all present.
  bool get isComplete =>
      name.trim().isNotEmpty &&
      (url.startsWith('http://') || url.startsWith('https://')) &&
      asOf.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
        'name': name,
        'url': url,
        'as_of': asOf,
      };
}

/// One past value of a rung (same source as the rung unless stated).
class LadderHistoryPoint {
  final String label;
  final double value;
  final String display;

  const LadderHistoryPoint({
    required this.label,
    required this.value,
    required this.display,
  });

  Map<String, dynamic> toJson() => {
        'label': label,
        'value': value,
        'display': display,
      };
}

/// One peer value for comparison (another country, same review).
class LadderPeer {
  final String label;
  final double value;
  final String display;
  final VerifiedSource source;

  const LadderPeer({
    required this.label,
    required this.value,
    required this.display,
    required this.source,
  });

  Map<String, dynamic> toJson() => {
        'label': label,
        'value': value,
        'display': display,
        'source': source.toJson(),
      };
}

/// Which way the threshold is passed.
enum ThresholdDirection {
  /// Passes when the value is at or above the threshold (GNI, HAI).
  atLeast,

  /// Passes when the value is at or below the threshold (EVI).
  atMost,
}

/// One step of a ladder: the stat, its current value + source + date,
/// its threshold (what counts as pass), its history, its peers.
class LadderRung {
  final String id;
  final String labelEn;
  final String labelBn;
  final String unit;
  final double currentValue;
  final String currentDisplay;
  final double thresholdValue;
  final String thresholdDisplay;
  final ThresholdDirection thresholdDirection;
  final List<LadderHistoryPoint> history;
  final List<LadderPeer> peers;
  final VerifiedSource source;

  const LadderRung({
    required this.id,
    required this.labelEn,
    required this.labelBn,
    required this.unit,
    required this.currentValue,
    required this.currentDisplay,
    required this.thresholdValue,
    required this.thresholdDisplay,
    required this.thresholdDirection,
    this.history = const [],
    this.peers = const [],
    required this.source,
  });

  /// Whether Bangladesh's current value passes this threshold.
  bool get passes => switch (thresholdDirection) {
        ThresholdDirection.atLeast => currentValue >= thresholdValue,
        ThresholdDirection.atMost => currentValue <= thresholdValue,
      };

  /// True only when the rung's own source is complete AND every
  /// peer's source is complete.
  bool get sourcesComplete =>
      source.isComplete && peers.every((p) => p.source.isComplete);

  Map<String, dynamic> toJson() => {
        'id': id,
        'label_en': labelEn,
        'label_bn': labelBn,
        'unit': unit,
        'current_value': currentValue,
        'current_display': currentDisplay,
        'threshold_value': thresholdValue,
        'threshold_display': thresholdDisplay,
        'threshold_direction': thresholdDirection.name,
        'passes': passes,
        'history': [for (final h in history) h.toJson()],
        'peers': [for (final p in peers) p.toJson()],
        'source': source.toJson(),
      };
}

/// A full ladder: one stat family, several rungs.
class NumberLadder {
  final String id;
  final String titleEn;
  final String titleBn;
  final String statLabelEn;
  final String statLabelBn;
  final List<LadderRung> rungs;

  /// The story this ladder is anchored to (edition date + story id),
  /// so a wrong game answer can be filed in the Mistake Bank against
  /// a real story. The LDC ladder anchors to the 11 Nov 2026 LDC
  /// graduation column, which carries the thresholds in its topic GK.
  final String storyDate;
  final String storyId;

  /// Plain-language note shown under the ladder (e.g. the deferred
  /// graduation date). May be empty.
  final String noteEn;
  final String noteBn;

  const NumberLadder({
    required this.id,
    required this.titleEn,
    required this.titleBn,
    required this.statLabelEn,
    required this.statLabelBn,
    required this.rungs,
    required this.storyDate,
    required this.storyId,
    this.noteEn = '',
    this.noteBn = '',
  });

  /// True only when every rung's sources are complete.
  bool get sourcesComplete => rungs.every((r) => r.sourcesComplete);

  Map<String, dynamic> toJson() => {
        'id': id,
        'title_en': titleEn,
        'title_bn': titleBn,
        'stat_label_en': statLabelEn,
        'stat_label_bn': statLabelBn,
        'story_date': storyDate,
        'story_id': storyId,
        'note_en': noteEn,
        'note_bn': noteBn,
        'rungs': [for (final r in rungs) r.toJson()],
      };
}

/// One "higher or lower?" round: a value is shown and the reader
/// guesses whether Bangladesh's real value is higher or lower.
class HigherLowerRound {
  final String rungId;
  final String questionEn;
  final String questionBn;
  final double shownValue;
  final String shownDisplay;
  final double realValue;
  final String realDisplay;

  const HigherLowerRound({
    required this.rungId,
    required this.questionEn,
    required this.questionBn,
    required this.shownValue,
    required this.shownDisplay,
    required this.realValue,
    required this.realDisplay,
  });

  /// The correct answer: true when the real value is higher than
  /// the shown value. A tie counts as "lower" being wrong and
  /// "higher" being wrong too — ties never occur in the built
  /// rounds (shown values are always strictly above or below).
  bool get correctIsHigher => realValue > shownValue;

  /// True when the reader's guess matches the real comparison.
  bool check(bool guessedHigher) => guessedHigher == correctIsHigher;
}

/// Builds the game rounds for a ladder: for every rung, one round
/// against its threshold and one round per peer (when the peer's
/// value differs from the real value, so the answer is well-defined).
List<HigherLowerRound> buildHigherLowerRounds(NumberLadder ladder) {
  final out = <HigherLowerRound>[];
  for (final rung in ladder.rungs) {
    out.add(HigherLowerRound(
      rungId: rung.id,
      questionEn:
          'Is Bangladesh\u2019s ${rung.labelEn} higher or lower than ${rung.thresholdDisplay}?',
      questionBn:
          'বাংলাদেশের ${rung.labelBn} কি ${rung.thresholdDisplay} থেকে বেশি, না কম?',
      shownValue: rung.thresholdValue,
      shownDisplay: rung.thresholdDisplay,
      realValue: rung.currentValue,
      realDisplay: rung.currentDisplay,
    ));
    for (final peer in rung.peers) {
      if (peer.value == rung.currentValue) continue;
      out.add(HigherLowerRound(
        rungId: rung.id,
        questionEn:
            'Is Bangladesh\u2019s ${rung.labelEn} higher or lower than ${peer.label}\u2019s ${peer.display}?',
        questionBn:
            'বাংলাদেশের ${rung.labelBn} কি ${peer.label}-এর ${peer.display} থেকে বেশি, না কম?',
        shownValue: peer.value,
        shownDisplay: peer.display,
        realValue: rung.currentValue,
        realDisplay: rung.currentDisplay,
      ));
    }
  }
  return out;
}

/// The [Mistake] a wrong "higher or lower?" guess files in the
/// Mistake Bank, via the existing [AppState.addMistakes] API — no
/// AppState change needed. mcqNo 900+ keeps ladder mistakes distinct
/// from edition MCQs (1–25).
Mistake ladderMistakeForRound({
  required NumberLadder ladder,
  required LadderRung rung,
  required HigherLowerRound round,
  required bool guessedHigher,
  required int roundIndex,
}) {
  final correctText = round.correctIsHigher ? 'Higher' : 'Lower';
  final chosenText = guessedHigher ? 'Higher' : 'Lower';
  return Mistake(
    editionDate: ladder.storyDate,
    mcqNo: 900 + roundIndex,
    question:
        'Higher or lower? ${rung.labelEn}: ${round.shownDisplay} (real value ${round.realDisplay})',
    chosen: chosenText,
    correct: correctText,
    explanation:
        'Bangladesh\u2019s ${rung.labelEn} is ${round.realDisplay}; '
        'the shown value was ${round.shownDisplay}. '
        'Source: ${rung.source.name}, ${rung.source.asOf}.',
    section: 'number-ladder',
  );
}

/// The UN DESA / CDP source behind every LDC rung: the 2024
/// triennial review, Bangladesh country profile. Cross-checked
/// against the UN-OHRLLS LDC category page, which states the same
/// thresholds (GNI $1,306 / HAI 66 / EVI 32, income-only $3,918).
const VerifiedSource _unCdpBangladesh = VerifiedSource(
  name: 'UN DESA, Committee for Development Policy, '
      'LDC Category: Bangladesh (2024 triennial review)',
  url: 'https://www.un.org/development/desa/dpad/'
      'least--developed--country--category--bangladesh.html',
  asOf: 'February 2024 triennial review',
);

/// Peer values come from the 2024 review as reported for Laos at
/// its graduation (24 Nov 2026).
const VerifiedSource _laosPeerSource = VerifiedSource(
  name: 'Khaosod English, Laos leaves UN\u2019s Least Developed '
      'Country list (2024 review figures)',
  url: 'https://www.khaosodenglish.com/news/asean/2026/11/24/'
      'laos-leaves-uns-least-developed-country-list-after-55-years/',
  asOf: '24 November 2026',
);

/// The LDC graduation ladder — Rudro's example, fully verified.
/// Graduation needs any two of the three criteria at two consecutive
/// triennial reviews, or the income-only route (GNI at least three
/// times the graduation threshold). Bangladesh met all three in 2018
/// and 2021 and was reconfirmed in 2024; the graduation date was
/// deferred by the UN General Assembly on 29 October 2026 from
/// 24 November 2026 to 24 November 2029. (Note: the UN profile page
/// still shows the old 24 Nov 2026 date — it had not been updated
/// when checked on 27 Nov 2026; the deferral follows the Daily Star
/// report of the UNGA decision. Some press reports round the GNI
/// threshold to $1,307; the UN figure is $1,306.)
const NumberLadder ldcGraduationLadder = NumberLadder(
  id: 'ldc-graduation',
  titleEn: 'LDC graduation: the three criteria',
  titleBn: 'এলডিসি উত্তরণ: তিনটি মানদণ্ড',
  statLabelEn: 'Bangladesh vs the graduation threshold',
  statLabelBn: 'উত্তরণের সীমার বিপরীতে বাংলাদেশ',
  storyDate: '2026-11-11',
  storyId: 'CA01',
  noteEn: 'Graduation needs any two of the three criteria at two '
      'consecutive triennial reviews. The graduation date was '
      'deferred to 24 November 2029 (UN General Assembly decision, '
      '29 October 2026).',
  noteBn: 'উত্তরণের জন্য পরপর দুটি ত্রৈবার্ষিক পর্যালোচনায় তিনটি '
      'মানদণ্ডের মধ্যে যেকোনো দুটি পূরণ করতে হয়। উত্তরণের তারিখ '
      'পিছিয়ে ২৪ নভেম্বর ২০২৯ করা হয়েছে (জাতিসংঘ সাধারণ পরিষদের '
      'সিদ্ধান্ত, ২৯ অক্টোবর ২০২৬)।',
  rungs: [
    LadderRung(
      id: 'gni',
      labelEn: 'GNI per capita',
      labelBn: 'মাথাপিছু মোট জাতীয় আয় (GNI)',
      unit: 'US\$',
      currentValue: 2684,
      currentDisplay: '\$2,684',
      thresholdValue: 1306,
      thresholdDisplay: '\$1,306 or above',
      thresholdDirection: ThresholdDirection.atLeast,
      history: [
        LadderHistoryPoint(
          label: '2021 review',
          value: 1827,
          display: '\$1,827',
        ),
        LadderHistoryPoint(
          label: '2024 review',
          value: 2684,
          display: '\$2,684',
        ),
      ],
      peers: [
        LadderPeer(
          label: 'Laos',
          value: 2503,
          display: '\$2,503',
          source: _laosPeerSource,
        ),
      ],
      source: _unCdpBangladesh,
    ),
    LadderRung(
      id: 'hai',
      labelEn: 'Human Assets Index (HAI)',
      labelBn: 'মানবসম্পদ সূচক (HAI)',
      unit: 'score',
      currentValue: 77.5,
      currentDisplay: '77.5',
      thresholdValue: 66,
      thresholdDisplay: '66 or above',
      thresholdDirection: ThresholdDirection.atLeast,
      history: [
        LadderHistoryPoint(
          label: '2021 review',
          value: 75.4,
          display: '75.4',
        ),
        LadderHistoryPoint(
          label: '2024 review',
          value: 77.5,
          display: '77.5',
        ),
      ],
      peers: [
        LadderPeer(
          label: 'Laos',
          value: 74.8,
          display: '74.8',
          source: _laosPeerSource,
        ),
      ],
      source: _unCdpBangladesh,
    ),
    LadderRung(
      id: 'evi',
      labelEn: 'Economic and Environmental Vulnerability Index (EVI)',
      labelBn: 'অর্থনৈতিক ও পরিবেশগত ঝুঁকি সূচক (EVI)',
      unit: 'score',
      currentValue: 21.9,
      currentDisplay: '21.9',
      thresholdValue: 32,
      thresholdDisplay: '32 or below',
      thresholdDirection: ThresholdDirection.atMost,
      history: [
        LadderHistoryPoint(
          label: '2021 review',
          value: 27.0,
          display: '27.0',
        ),
        LadderHistoryPoint(
          label: '2024 review',
          value: 21.9,
          display: '21.9',
        ),
      ],
      peers: [
        LadderPeer(
          label: 'Laos',
          value: 29.8,
          display: '29.8',
          source: _laosPeerSource,
        ),
      ],
      source: _unCdpBangladesh,
    ),
    LadderRung(
      id: 'gni-income-only',
      labelEn: 'GNI per capita: income-only route',
      labelBn: 'মাথাপিছু GNI: শুধু আয়ের পথে উত্তরণ',
      unit: 'US\$',
      currentValue: 2684,
      currentDisplay: '\$2,684',
      thresholdValue: 3918,
      thresholdDisplay: '\$3,918 or above (3× the graduation threshold)',
      thresholdDirection: ThresholdDirection.atLeast,
      history: [
        LadderHistoryPoint(
          label: '2021 review',
          value: 1827,
          display: '\$1,827',
        ),
        LadderHistoryPoint(
          label: '2024 review',
          value: 2684,
          display: '\$2,684',
        ),
      ],
      source: _unCdpBangladesh,
    ),
  ],
);

/// Every ladder built so far. Only the LDC ladder: it is the only
/// stat family in the bundled editions with a verified pass
/// threshold, a verified current value, and a verified history.
const List<NumberLadder> allNumberLadders = [ldcGraduationLadder];

/// Stats that were checked and deliberately got NO ladder, and why.
/// A stat with no verified threshold gets no ladder rather than a
/// guessed one; these stay as plain story text until a threshold is
/// verified from an authoritative source.
const List<Map<String, String>> noLadderStats = [
  {
    'stat': 'GDP growth 3.2% (IMF forecast, FY2026-27)',
    'why': 'A forecast, not a pass/fail threshold, there is no '
        'verified figure that counts as "pass".',
  },
  {
    'stat': 'Garment minimum wage Tk 17,000 (from Tk 12,500; '
        'workers demanded Tk 30,000)',
    'why': 'History exists but there is no pass threshold: no '
        'authority defines a wage level that counts as "pass".',
  },
  {
    'stat': 'Renewable electricity 20% by 2030',
    'why': 'A target with no verified current share in the '
        'editions, so there is no current value to climb from.',
  },
  {
    'stat': 'Climate finance NCQG \$300 billion a year by 2035',
    'why': 'A target only, no verified current annual figure to '
        'compare against it.',
  },
  {
    'stat': 'Foreign debt / GNI 23.6%; debt service / exports 15.7%',
    'why': 'No single verified pass threshold: IMF debt '
        'sustainability bands are country-specific and were not '
        'verified for Bangladesh.',
  },
  {
    'stat': 'Government debt / GDP 41.3% (IMF, FY2024-25)',
    'why': 'No verified pass threshold for Bangladesh was found; '
        'a generic 60% figure would be invented.',
  },
];
