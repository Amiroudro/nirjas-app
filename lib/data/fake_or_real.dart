/// Fake or Real (2026-11-27): one viral-style claim a day; the
/// reader decides true or false, then sees the real fact, its
/// source, and why the false version is wrong.
///
/// HONESTY RULE — a false claim is one of exactly two things, and
/// the data says which:
///   (a) a DOCUMENTED viral falsehood, with a fact-check source
///       (name + link) — none in this first bank;
///   (b) a DISTORTION of one of the app's own verified facts,
///       presented as a quiz item — all 7 false claims here.
///
/// Nothing here ever circulated as a viral post is labelled as
/// having done so. Every claim — true or false — carries the real
/// fact + a named source with an http URL, and every false claim
/// names the verified fact it distorts ([distortedFrom]) plus a
/// bundle check ([sourceEditionDate]/[sourceStoryId]/[sourceNeedle])
/// so tests can prove the source fact exists in the bundled data.
///
/// Rotation: day-of-year modulo 14 — one claim per day, offline,
/// rotating through the bank. See [claimForDate].
library;

import '../state/app_state.dart';

/// 'true' — a verified true claim.
/// 'distortion' — a false claim (type b): a distortion of one of
/// the app's own verified facts. Presented as a quiz item, never
/// as a real viral post.
class FakeOrRealClaim {
  final String id;
  final String claim;
  final String claimBn;
  final bool isTrue;

  /// 'true' | 'distortion'.
  final String kind;

  /// For false claims: the verified fact this claim distorts.
  final String? distortedFrom;

  final String realFact;
  final String realFactBn;
  final String explanation;
  final String explanationBn;

  /// Named source of the real fact, with an http URL.
  final String sourceName;
  final String sourceUrl;

  /// Where the source fact lives in the bundle, for tests:
  /// edition date + story id + a needle string that must appear in
  /// that story ('fact-ledger' / 'syllabus-weights' for the two
  /// claims whose source is an app data file, not a story).
  final String sourceEditionDate;
  final String sourceStoryId;
  final String sourceNeedle;

  const FakeOrRealClaim({
    required this.id,
    required this.claim,
    required this.claimBn,
    required this.isTrue,
    required this.kind,
    this.distortedFrom,
    required this.realFact,
    required this.realFactBn,
    required this.explanation,
    required this.explanationBn,
    required this.sourceName,
    required this.sourceUrl,
    required this.sourceEditionDate,
    required this.sourceStoryId,
    required this.sourceNeedle,
  });
}

/// The first bank: 14 claims (7 true, 7 false), all from verified
/// material in the bundled editions and app data files.
const List<FakeOrRealClaim> fakeOrRealBank = [
  // ---- TRUE (7) ----
  FakeOrRealClaim(
    id: 'FR01',
    claim:
        'Bangladesh raised garment workers’ minimum wage to Tk 17,000, a 36% rise from Tk 12,500, taking effect in January.',
    claimBn:
        'বাংলাদেশ পোশাক শ্রমিকদের ন্যূনতম মজুরি ১২,৫০০ টাকা থেকে ৩৬% বাড়িয়ে ১৭,০০০ টাকা করেছে, যা জানুয়ারি থেকে কার্যকর হবে।',
    isTrue: true,
    kind: 'true',
    realFact:
        'The wage board voted for Tk 17,000 (+36% from Tk 12,500), effective January, after weeks of protests. Workers had demanded Tk 30,000.',
    realFactBn:
        'মজুরি বোর্ড ১৭,০০০ টাকার পক্ষে ভোট দিয়েছে (১২,৫০০ টাকা থেকে ৩৬% বেশি), জানুয়ারি থেকে কার্যকর। শ্রমিকরা ৩০,০০০ টাকা দাবি করেছিলেন।',
    explanation:
        'The 17,000 figure, the 36% rise and the 30,000 demand are the three numbers to remember. Do not mix the demand up with the decision.',
    explanationBn:
        '১৭,০০০ টাকা, ৩৬% বৃদ্ধি ও ৩০,০০০ টাকার দাবি, এই তিনটি সংখ্যা মনে রাখুন; দাবিকে সিদ্ধান্তের সঙ্গে গুলিয়ে ফেলবেন না।',
    sourceName: 'MSN',
    sourceUrl:
        'https://www.msn.com/en-us/money/economy/bangladesh-raises-garment-workers-minimum-wage-36-after-protests/ar-AA2iatmW',
    sourceEditionDate: '2026-11-26',
    sourceStoryId: 'CA02',
    sourceNeedle: '17,000',
  ),
  FakeOrRealClaim(
    id: 'FR02',
    claim:
        'ADP implementation hit a record low of 6.53% in July–October.',
    claimBn: 'জুলাই–অক্টোবরে এডিপি বাস্তবায়ন রেকর্ড সর্বনিম্ন ৬.৫৩%-এ নেমেছে।',
    isTrue: true,
    kind: 'true',
    realFact:
        'ADP implementation was 6.53% in July–October, a record low.',
    realFactBn: 'জুলাই–অক্টোবরে এডিপি বাস্তবায়ন ছিল ৬.৫৩%, রেকর্ড সর্বনিম্ন।',
    explanation:
        'A single-digit implementation rate in the first four months of the fiscal year is the exam fact; the low rate is the story, not a typo.',
    explanationBn:
        'অর্থবছরের প্রথম চার মাসে এক অঙ্কের বাস্তবায়ন হারই পরীক্ষার তথ্য; কম হারটাই খবর, মুদ্রণ ভুল নয়।',
    sourceName: 'The Business Standard',
    sourceUrl:
        'https://www.tbsnews.net/economy/adp-implementation-hits-record-low-653-jul-oct-1603251',
    sourceEditionDate: '2026-11-17',
    sourceStoryId: 'CA03',
    sourceNeedle: '6.53%',
  ),
  FakeOrRealClaim(
    id: 'FR03',
    claim:
        'Bangladesh’s graduation from the least developed country (LDC) group has been delayed to 2029.',
    claimBn:
        'স্বল্পোন্নত দেশের (এলডিসি) তালিকা থেকে বাংলাদেশের উত্তরণ ২০২৯ সাল পর্যন্ত পিছিয়েছে।',
    isTrue: true,
    kind: 'true',
    realFact:
        'LDC graduation was delayed to 2029, with reform targets set in the meantime.',
    realFactBn:
        'এলডিসি উত্তরণ ২০২৯ সাল পর্যন্ত পিছিয়েছে, এর মধ্যে সংস্কারের লক্ষ্য ঠিক করা হয়েছে।',
    explanation:
        'The delay gives Bangladesh more time to prepare, but the reforms cannot wait, that is why the story matters for exams.',
    explanationBn:
        'বিলম্ব বাংলাদেশকে প্রস্তুতির জন্য আরও সময় দিয়েছে, তবে সংস্কার অপেক্ষা করতে পারে না, এ কারণেই খবরটি পরীক্ষার জন্য গুরুত্বপূর্ণ।',
    sourceName: 'The Daily Star',
    sourceUrl:
        'https://www.thedailystar.net/news/bangladesh/news/ldc-graduation-bangladesh-sets-reform-targets-eu-un-watch-4312371',
    sourceEditionDate: '2026-11-01',
    sourceStoryId: 'CA09',
    sourceNeedle: '2029',
  ),
  FakeOrRealClaim(
    id: 'FR04',
    claim:
        'COP31 was held in Türkiye, and Bangladesh’s Prime Minister delivered the country’s statement there on 12 November.',
    claimBn:
        'কপ৩১ তুরস্কে অনুষ্ঠিত হয়েছে, এবং বাংলাদেশের প্রধানমন্ত্রী ১২ নভেম্বর সেখানে দেশের বক্তব্য দিয়েছেন।',
    isTrue: true,
    kind: 'true',
    realFact:
        'The COP31 summit was held in Türkiye (Antalya); the Prime Minister travelled there and delivered Bangladesh’s statement on 12 November.',
    realFactBn:
        'কপ৩১ সম্মেলন তুরস্কে (আন্তালিয়ায়) অনুষ্ঠিত হয়েছে; প্রধানমন্ত্রী সেখানে গিয়ে ১২ নভেম্বর বাংলাদেশের বক্তব্য দিয়েছেন।',
    explanation:
        'COP31 in Türkiye is the location to remember. COP28 was the one in Dubai, and the two get mixed up constantly.',
    explanationBn:
        'তুরস্কে কপ৩১, এটাই মনে রাখার স্থান; দুবাইয়ে হয়েছিল কপ২৮, আর এই দুটো প্রায়ই গুলিয়ে যায়।',
    sourceName: 'Prothom Alo English',
    sourceUrl: 'https://en.prothomalo.com/bangladesh/5p6cdb71tn',
    sourceEditionDate: '2026-11-10',
    sourceStoryId: 'CA07',
    sourceNeedle: 'COP31',
  ),
  FakeOrRealClaim(
    id: 'FR05',
    claim: 'The BCS preliminary examination is 200 marks.',
    claimBn: 'বিসিএস প্রিলিমিনারি পরীক্ষা ২০০ নম্বরের।',
    isTrue: true,
    kind: 'true',
    realFact:
        'The 50th BCS preliminary examination totals 200 marks (Bangla 30, English 30, Bangladesh affairs 25, International affairs 25, Geography 10, Science 15, ICT 15, Math 20, Mental ability 15, Ethics 15).',
    realFactBn:
        '৫০তম বিসিএস প্রিলিমিনারি পরীক্ষা মোট ২০০ নম্বরের (বাংলা ৩০, ইংরেজি ৩০, বাংলাদেশ বিষয়াবলি ২৫, আন্তর্জাতিক বিষয়াবলি ২৫, ভূগোল ১০, বিজ্ঞান ১৫, তথ্যপ্রযুক্তি ১৫, গণিত ২০, মানসিক দক্ষতা ১৫, নৈতিকতা ১৫)।',
    explanation:
        '200 is the preliminary total. Do not confuse it with the viva, which is 100 marks. That mix-up is its own Fake or Real claim (FR13).',
    explanationBn:
        '২০০ হলো প্রিলিমিনারির মোট নম্বর। ভাইভার সঙ্গে গুলিয়ে ফেলবেন না। ভাইভা ১০০ নম্বরের, সেটি আলাদা দাবি (FR13)।',
    sourceName: 'Prothom Alo, 50th BCS syllabus',
    sourceUrl: 'https://en.prothomalo.com/youth/employment/lr0bgxb7cr',
    sourceEditionDate: 'syllabus-weights',
    sourceStoryId: '',
    sourceNeedle: '200',
  ),
  FakeOrRealClaim(
    id: 'FR06',
    claim:
        'Nuclear power from Rooppur’s first unit was connected to Bangladesh’s national grid for the first time, supplying 350 megawatts on an experimental basis.',
    claimBn:
        'রূপপুরের প্রথম ইউনিটের পারমাণবিক বিদ্যুৎ প্রথমবারের মতো বাংলাদেশের জাতীয় গ্রিডে যুক্ত হয়েছে, পরীক্ষামূলকভাবে ৩৫০ মেগাওয়াট সরবরাহ করছে।',
    isTrue: true,
    kind: 'true',
    realFact:
        'Rooppur’s first unit was connected to the national grid on an experimental basis from 17 November, supplying 350 MW for about 8–10 hours of trial runs. It is not yet in commercial production.',
    realFactBn:
        'রূপপুরের প্রথম ইউনিট ১৭ নভেম্বর থেকে পরীক্ষামূলকভাবে জাতীয় গ্রিডে যুক্ত হয়েছে, প্রায় ৮–১০ ঘণ্টার পরীক্ষামূলক চালনায় ৩৫০ মেগাওয়াট দিচ্ছে। এখনো বাণিজ্যিক উৎপাদন শুরু হয়নি।',
    explanation:
        '“Connected to the grid” here means a trial supply, not commercial operation. Full capacity needs further tests and regulator approval.',
    explanationBn:
        'এখানে “গ্রিডে যুক্ত” মানে পরীক্ষামূলক সরবরাহ, বাণিজ্যিক উৎপাদন নয়। পূর্ণ ক্ষমতার জন্য আরও পরীক্ষা ও নিয়ন্ত্রকের অনুমোদন লাগবে।',
    sourceName: 'Prothom Alo English',
    sourceUrl: 'https://en.prothomalo.com/bangladesh/f6htl23qg1',
    sourceEditionDate: '2026-11-18',
    sourceStoryId: 'CA02',
    sourceNeedle: '350 megawatts',
  ),
  FakeOrRealClaim(
    id: 'FR07',
    claim:
        'The World Bank says tax and energy reforms could lift Bangladesh’s GDP growth to 5.7% by FY35.',
    claimBn:
        'বিশ্বব্যাংক বলেছে, কর ও জ্বালানি সংস্কার হলে ২০৩৫ অর্থবছরে বাংলাদেশের জিডিপি প্রবৃদ্ধি ৫.৭%-এ উঠতে পারে।',
    isTrue: true,
    kind: 'true',
    realFact:
        'A World Bank report says tax and energy reforms could raise Bangladesh’s annual GDP growth to 5.7% by FY35.',
    realFactBn:
        'বিশ্বব্যাংকের এক প্রতিবেদনে বলা হয়েছে, কর ও জ্বালানি সংস্কার হলে ২০৩৫ অর্থবছরে বাংলাদেশের বার্ষিক জিডিপি প্রবৃদ্ধি ৫.৭% হতে পারে।',
    explanation:
        'Note the word “could”: 5.7% is what reforms could deliver by FY35, not a forecast for this year.',
    explanationBn:
        '“পারে” শব্দটি লক্ষ করুন: ৫.৭% হলো সংস্কার হলে ২০৩৫ অর্থবছরে যা হতে পারে, এ বছরের পূর্বাভাস নয়।',
    sourceName: 'The Business Standard',
    sourceUrl:
        'https://www.tbsnews.net/economy/fiscal-reforms-could-raise-bangladeshs-annual-growth-57-world-bank-1608141',
    sourceEditionDate: '2026-11-21',
    sourceStoryId: 'CA01',
    sourceNeedle: '5.7%',
  ),
  // ---- FALSE — all type (b): distortions of verified facts (7) ----
  FakeOrRealClaim(
    id: 'FR08',
    claim: 'Bangladesh raised garment workers’ minimum wage to Tk 30,000.',
    claimBn: 'বাংলাদেশ পোশাক শ্রমিকদের ন্যূনতম মজুরি ৩০,০০০ টাকা করেছে।',
    isTrue: false,
    kind: 'distortion',
    distortedFrom:
        'Workers demanded Tk 30,000; the wage board set Tk 17,000.',
    realFact:
        'The minimum wage was set at Tk 17,000 (+36% from Tk 12,500). Tk 30,000 was what workers demanded, not what was decided.',
    realFactBn:
        'ন্যূনতম মজুরি নির্ধারণ করা হয়েছে ১৭,০০০ টাকা (১২,৫০০ টাকা থেকে ৩৬% বেশি)। ৩০,০০০ টাকা ছিল শ্রমিকদের দাবি, সিদ্ধান্ত নয়।',
    explanation:
        'The false version swaps the demand for the decision. In exam questions the demand (30,000) and the decision (17,000) are two different numbers.',
    explanationBn:
        'মিথ্যা সংস্করণটি দাবিকে সিদ্ধান্তের জায়গায় বসিয়েছে। পরীক্ষায় দাবি (৩০,০০০) ও সিদ্ধান্ত (১৭,০০০) দুটি আলাদা সংখ্যা।',
    sourceName: 'MSN',
    sourceUrl:
        'https://www.msn.com/en-us/money/economy/bangladesh-raises-garment-workers-minimum-wage-36-after-protests/ar-AA2iatmW',
    sourceEditionDate: '2026-11-26',
    sourceStoryId: 'CA02',
    sourceNeedle: '30,000',
  ),
  FakeOrRealClaim(
    id: 'FR09',
    claim:
        'Bangladesh’s GDP growth has already fallen to 3.2%, the lowest in 25 years.',
    claimBn:
        'বাংলাদেশের জিডিপি প্রবৃদ্ধি ইতিমধ্যে ৩.২%-এ নেমে গেছে, ২৫ বছরের মধ্যে সর্বনিম্ন।',
    isTrue: false,
    kind: 'distortion',
    distortedFrom:
        '3.2% is the IMF’s October 2026 forecast for FY2026-27, not a realised figure.',
    realFact:
        '3.2% is the IMF’s October 2026 forecast for FY2026-27, a forecast, not realised growth. The World Bank forecasts 3.4% and the ADB 4%; the government targets 6.5%.',
    realFactBn:
        '৩.২% হলো ২০২৬-২৭ অর্থবছরের জন্য আইএমএফের অক্টোবর ২০২৬-এর পূর্বাভাস, পূর্বাভাস, বাস্তব প্রবৃদ্ধি নয়। বিশ্বব্যাংকের পূর্বাভাস ৩.৪%, এডিবির ৪%; সরকারের লক্ষ্য ৬.৫%।',
    explanation:
        'The false version presents a forecast as a fact that already happened. Always ask: forecast or realised? And whose forecast?',
    explanationBn:
        'মিথ্যা সংস্করণটি একটি পূর্বাভাসকে ঘটে যাওয়া তথ্য হিসেবে দেখিয়েছে। সবসময় জিজ্ঞেস করুন: পূর্বাভাস না বাস্তব? আর কার পূর্বাভাস?',
    sourceName: 'National Herald',
    sourceUrl:
        'https://www.nationalheraldindia.com/international/bangladeshs-gdp-growth-hits-25-year-low-of-32-per-cent-amid-mounting-economic-woes',
    sourceEditionDate: '2026-11-26',
    sourceStoryId: 'CA11',
    sourceNeedle: '3.2%',
  ),
  FakeOrRealClaim(
    id: 'FR10',
    claim: 'ADP implementation reached 65.3% in July–October.',
    claimBn: 'জুলাই–অক্টোবরে এডিপি বাস্তবায়ন ৬৫.৩%-এ পৌঁছেছে।',
    isTrue: false,
    kind: 'distortion',
    distortedFrom: 'ADP implementation was 6.53%, a record low.',
    realFact:
        'ADP implementation was 6.53% in July–October, a record low, not 65.3%. The false version just moves the decimal point.',
    realFactBn:
        'জুলাই–অক্টোবরে এডিপি বাস্তবায়ন ছিল ৬.৫৩%, রেকর্ড সর্বনিম্ন, ৬৫.৩% নয়। মিথ্যা সংস্করণটি শুধু দশমিক সরিয়েছে।',
    explanation:
        'A moved decimal point turns a record low into a healthy rate. With percentages, always check where the decimal sits.',
    explanationBn:
        'দশমিক সরলেই রেকর্ড সর্বনিম্ন সুস্থ হারে পরিণত হয়। শতাংশের ক্ষেত্রে সবসময় দেখুন দশমিক কোথায়।',
    sourceName: 'The Business Standard',
    sourceUrl:
        'https://www.tbsnews.net/economy/adp-implementation-hits-record-low-653-jul-oct-1603251',
    sourceEditionDate: '2026-11-17',
    sourceStoryId: 'CA03',
    sourceNeedle: '6.53%',
  ),
  FakeOrRealClaim(
    id: 'FR11',
    claim: 'Bangladesh graduated from the LDC group in 2026.',
    claimBn: 'বাংলাদেশ ২০২৬ সালে এলডিসি তালিকা থেকে উত্তীর্ণ হয়েছে।',
    isTrue: false,
    kind: 'distortion',
    distortedFrom: 'LDC graduation was delayed to 2029.',
    realFact:
        'Bangladesh has NOT graduated yet. Graduation from the LDC group was delayed to 2029.',
    realFactBn:
        'বাংলাদেশ এখনো উত্তীর্ণ হয়নি। এলডিসি তালিকা থেকে উত্তরণ ২০২৯ সাল পর্যন্ত পিছিয়েছে।',
    explanation:
        'The false version turns a delay into a done deal. Graduation is a future event with a new date (2029), not a 2026 achievement.',
    explanationBn:
        'মিথ্যা সংস্করণটি বিলম্বকে সম্পন্ন ঘটনা বানিয়েছে। উত্তরণ ভবিষ্যতের ঘটনা, নতুন তারিখ ২০২৯, ২০২৬ সালের অর্জন নয়।',
    sourceName: 'The Daily Star',
    sourceUrl:
        'https://www.thedailystar.net/news/bangladesh/news/ldc-graduation-bangladesh-sets-reform-targets-eu-un-watch-4312371',
    sourceEditionDate: '2026-11-01',
    sourceStoryId: 'CA09',
    sourceNeedle: '2029',
  ),
  FakeOrRealClaim(
    id: 'FR12',
    claim: 'The constitution of Bangladesh has been amended 26 times.',
    claimBn: 'বাংলাদেশের সংবিধান ২৬ বার সংশোধন করা হয়েছে।',
    isTrue: false,
    kind: 'distortion',
    distortedFrom: 'The constitution has had 17 amendments so far.',
    realFact:
        'The constitution has had 17 amendments so far; the 18th is pending.',
    realFactBn:
        'সংবিধানে এ পর্যন্ত ১৭টি সংশোধনী হয়েছে; ১৮তমটি প্রক্রিয়াধীন।',
    explanation:
        '“26 amendments” is a wrong number that once appeared in a mockup quiz answer and was corrected. The verified count is 17.',
    explanationBn:
        '“২৬টি সংশোধনী” একটি ভুল সংখ্যা, যা একবার একটি নমুনা কুইজের উত্তরে এসেছিল এবং পরে সংশোধন করা হয়েছে। যাচাইকৃত সংখ্যা ১৭।',
    sourceName: 'bdnews24',
    sourceUrl: 'https://bdnews24.com/politics/adac618fa566',
    sourceEditionDate: 'fact-ledger',
    sourceStoryId: 'const-amendments-count',
    sourceNeedle: '17 amendments',
  ),
  FakeOrRealClaim(
    id: 'FR13',
    claim: 'The BCS viva is worth 200 marks.',
    claimBn: 'বিসিএস ভাইভা ২০০ নম্বরের।',
    isTrue: false,
    kind: 'distortion',
    distortedFrom: 'The BCS viva is 100 marks (SRO 412-I/2024).',
    realFact:
        'The BCS viva is 100 marks (SRO 412-I/2024, in force from the 47th BCS). 200 is the preliminary examination total, not the viva.',
    realFactBn:
        'বিসিএস ভাইভা ১০০ নম্বরের (এসআরও ৪১২-আই/২০২৪, ৪৭তম বিসিএস থেকে কার্যকর)। ২০০ হলো প্রিলিমিনারি পরীক্ষার মোট নম্বর, ভাইভার নয়।',
    explanation:
        'An older/outdated 200-mark viva figure still circulates. The current rule is 100, and 200 belongs to the preliminary exam (see FR05).',
    explanationBn:
        'পুরোনো ২০০ নম্বরের ভাইভার সংখ্যাটি এখনো ঘুরে বেড়ায়। বর্তমান নিয়ম ১০০, আর ২০০ হলো প্রিলিমিনারি পরীক্ষার (FR05 দেখুন)।',
    sourceName: 'Prothom Alo, 50th BCS syllabus (SRO 412-I/2024)',
    sourceUrl: 'https://en.prothomalo.com/youth/employment/lr0bgxb7cr',
    sourceEditionDate: 'syllabus-weights',
    sourceStoryId: '',
    sourceNeedle: 'Viva is 100',
  ),
  FakeOrRealClaim(
    id: 'FR14',
    claim: 'COP31 was held in Dubai.',
    claimBn: 'কপ৩১ দুবাইয়ে অনুষ্ঠিত হয়েছে।',
    isTrue: false,
    kind: 'distortion',
    distortedFrom: 'COP31 was held in Türkiye (Antalya).',
    realFact:
        'COP31 was held in Türkiye (Antalya). Dubai hosted COP28. The false version swaps the two summits.',
    realFactBn:
        'কপ৩১ অনুষ্ঠিত হয়েছে তুরস্কে (আন্তালিয়ায়)। দুবাইয়ে হয়েছিল কপ২৮। মিথ্যা সংস্করণটি দুটি সম্মেলন বদলে দিয়েছে।',
    explanation:
        'Dubai + COP is real, but for COP28, not COP31. Similar names and places are exactly how these mix-ups spread.',
    explanationBn:
        'দুবাই + কপ সত্যি, তবে কপ২৮-এর জন্য, কপ৩১-এর নয়। একই রকম নাম ও স্থানই এ ধরনের গুলিয়ে যাওয়ার কারণ।',
    sourceName: 'Prothom Alo English',
    sourceUrl: 'https://en.prothomalo.com/bangladesh/5p6cdb71tn',
    sourceEditionDate: '2026-11-10',
    sourceStoryId: 'CA07',
    sourceNeedle: 'COP31',
  ),
];

/// Day-of-year (1–366) for [date].
int _dayOfYear(DateTime date) {
  final start = DateTime(date.year, 1, 1);
  return date.difference(start).inDays + 1;
}

/// Today's claim: day-of-year modulo 14, so the bank rotates one
/// claim per day, fully offline, and repeats every 14 days. 1
/// January 2026 is bank index 1; 15 January wraps back to index 1.
FakeOrRealClaim claimForDate(DateTime date) {
  return fakeOrRealBank[_dayOfYear(date) % fakeOrRealBank.length];
}

/// Share text for the verdict card, shared through the system share
/// sheet ([ShareService.shareText] — plain text; the service has no
/// Facebook-specific share, so the reader picks Facebook from the
/// sheet). Never claims the false version went viral: false claims
/// here are labelled distortions of verified facts.
String buildShareText(
  FakeOrRealClaim claim,
  bool userCorrect, {
  String lang = 'en',
}) {
  if (lang == 'bn') {
    if (claim.isTrue) {
      return userCorrect
          ? 'সত্য না মিথ্যা: আমি ঠিক ধরেছি, এটি সত্যি! "${claim.claimBn}"'
          : 'সত্য না মিথ্যা: আমি ভুল করেছি, এটি আসলে সত্যি ছিল। "${claim.claimBn}"';
    }
    return userCorrect
        ? 'সত্য না মিথ্যা: আমি মিথ্যাটা ধরেছি! "${claim.claimBn}" আসলে ভুল। সঠিক তথ্য: ${claim.realFactBn}'
        : 'সত্য না মিথ্যা: আমি মিথ্যাটা ধরতে পারিনি। "${claim.claimBn}" আসলে ভুল। সঠিক তথ্য: ${claim.realFactBn}';
  }
  if (claim.isTrue) {
    return userCorrect
        ? 'Fake or Real: I got it right, this one is TRUE! "${claim.claim}"'
        : 'Fake or Real: I got this one wrong, it was actually TRUE. "${claim.claim}"';
  }
  return userCorrect
      ? 'Fake or Real: I spotted the fake! "${claim.claim}" is FALSE. The real fact: ${claim.realFact}'
      : 'Fake or Real: I missed the fake. "${claim.claim}" is FALSE. The real fact: ${claim.realFact}';
}

/// A wrong Fake-or-Real answer as a Mistake Bank entry, via the
/// existing [AppState.addMistakes] API. The claim id is kept in the
/// question so the retry shows which claim it was; [mcqNo] is the
/// claim's position in the bank (1–14), [section] marks it as a
/// Fake-or-Real item, and [isPractice] is true so it never mixes
/// with edition MCQs.
Mistake fakeOrRealMistake(FakeOrRealClaim claim, bool userSaidReal) {
  final index = fakeOrRealBank.indexOf(claim);
  return Mistake(
    editionDate: claim.sourceEditionDate == 'fact-ledger' ||
            claim.sourceEditionDate == 'syllabus-weights'
        ? '2026-11-27'
        : claim.sourceEditionDate,
    mcqNo: index + 1,
    question: '[${claim.id}] ${claim.claim}',
    chosen: userSaidReal ? 'Real' : 'Fake',
    correct: claim.isTrue ? 'Real' : 'Fake',
    explanation: claim.realFact,
    section: 'Fake or Real',
    isPractice: true,
  );
}
