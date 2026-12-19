/// Confusable Pairs drill — built 2026-11-27 (Memory Tricks).
///
/// Every pair comes from a real `topic_gk` distinction in the bundled
/// editions (24 pairs) or from a checked web source named on the pair
/// (3 pairs). Per-side facts are clauses of the distinction text itself;
/// nothing is invented. A pair with an unverified side is not listed.
library;

/// One side of a confusable pair.
class PairSide {
  final String nameBn;
  final String nameEn;
  /// The decisive fact that tells this side apart — a clause of the
  /// source distinction, never invented.
  final String fact;
  const PairSide({required this.nameBn, required this.nameEn, required this.fact});
}

/// One drill question: a fact is shown, the reader taps A or B.
class PairQuestion {
  final String prompt;
  /// 0 = side A, 1 = side B. Exactly one correct answer.
  final int correctSide;
  const PairQuestion({required this.prompt, required this.correctSide});
}

class ConfusablePair {
  final String id;
  final String category;
  final PairSide a;
  final PairSide b;
  /// The one decisive difference, verbatim from the source distinction.
  final String decisiveDifference;
  /// One line on why the two get mixed up (framing, not a fact claim).
  final String whyMixedUp;
  final List<PairQuestion> questions;
  /// Source of the pair (name + link). Never empty.
  final String sourceName;
  final String sourceUrl;
  /// Story the distinction came from ('' for fresh-researched pairs).
  final String editionDate;
  final String storyId;
  const ConfusablePair({required this.id, required this.category, required this.a, required this.b, required this.decisiveDifference, required this.whyMixedUp, required this.questions, required this.sourceName, required this.sourceUrl, this.editionDate = '', this.storyId = ''});
}

/// All pairs. [kConfusablePairs] is the list the drill screen reads.
const List<ConfusablePair> kConfusablePairs = [
  ConfusablePair(
    id: 'wage-board-vs-labour-court',
    category: 'শ্রম ও মজুরি',
    a: PairSide(nameBn: 'মজুরি বোর্ড', nameEn: 'Wage Board', fact: 'মজুরির হার নির্ধারণের সুপারিশ দেয়।'),
    b: PairSide(nameBn: 'শ্রম আদালত', nameEn: 'Labour Court', fact: 'শ্রম-বিরোধের বিচার করে।'),
    decisiveDifference: 'মজুরি বোর্ড মজুরির হার নির্ধারণের সুপারিশ দেয়; শ্রম আদালত শ্রম-বিরোধের বিচার করে।',
    whyMixedUp: 'দুটোই শ্রমিকের স্বার্থ নিয়ে, দুটোর নামেই ‘মজুরি–শ্রম’, কিন্তু একটা সুপারিশ করে, আরেকটা বিচার করে।',
    questions: [
      PairQuestion(prompt: 'মজুরির হার কত হবে, সে বিষয়ে সুপারিশ দেয় কোনটি?', correctSide: 0),
      PairQuestion(prompt: 'শ্রমিক–মালিক বিরোধের বিচার করে কোনটি?', correctSide: 1),
    ],
    sourceName: 'বাংলাপিডিয়া, শ্রম আইন (Labour Law)',
    sourceUrl: 'https://en.banglapedia.org/index.php?title=Labour_Law',
    editionDate: '2026-11-01',
    storyId: 'CA01',
  ),
  ConfusablePair(
    id: 'hsc-vs-alim',
    category: 'পরীক্ষা',
    a: PairSide(nameBn: 'এইচএসসি', nameEn: 'HSC', fact: 'সাধারণ ধারার পরীক্ষা; দ্বাদশ শ্রেণি শেষে।'),
    b: PairSide(nameBn: 'আলিম', nameEn: 'Alim', fact: 'মাদ্রাসা ধারার সমমানের পরীক্ষা; দ্বাদশ শ্রেণি শেষে।'),
    decisiveDifference: 'এইচএসসি সাধারণ ধারার পরীক্ষা; আলিম মাদ্রাসা ধারার সমমানের পরীক্ষা। দুটিই দ্বাদশ শ্রেণি শেষের পরীক্ষা।',
    whyMixedUp: 'দুটোই দ্বাদশ শ্রেণি শেষের পরীক্ষা, দুটোই সমমান, শুধু ধারা আলাদা।',
    questions: [
      PairQuestion(prompt: 'সাধারণ ধারার দ্বাদশ শ্রেণির পরীক্ষা কোনটি?', correctSide: 0),
      PairQuestion(prompt: 'মাদ্রাসা ধারার সমমানের পরীক্ষা কোনটি?', correctSide: 1),
    ],
    sourceName: 'বাংলাপিডিয়া, সরকারি পরীক্ষা ব্যবস্থা (Public Examination System)',
    sourceUrl: 'https://en.banglapedia.org/index.php/Public_Examination_System',
    editionDate: '2026-11-01',
    storyId: 'CA02',
  ),
  ConfusablePair(
    id: 'ssc-vs-hsc',
    category: 'পরীক্ষা',
    a: PairSide(nameBn: 'এসএসসি', nameEn: 'SSC', fact: 'দশম শ্রেণি শেষে।'),
    b: PairSide(nameBn: 'এইচএসসি', nameEn: 'HSC', fact: 'দ্বাদশ শ্রেণি শেষে; বিশ্ববিদ্যালয়ে ভর্তির মূল যোগ্যতা।'),
    decisiveDifference: 'এসএসসি দশম শ্রেণির শেষে; এইচএসসি দ্বাদশ শ্রেণির শেষে, বিশ্ববিদ্যালয়ে ভর্তির মূল যোগ্যতা।',
    whyMixedUp: 'দুটোই বোর্ড পরীক্ষা, নাম প্রায় একরকম, পার্থক্য শুধু কোন শ্রেণি শেষে।',
    questions: [
      PairQuestion(prompt: 'দশম শ্রেণি শেষে কোন পরীক্ষা হয়?', correctSide: 0),
      PairQuestion(prompt: 'বিশ্ববিদ্যালয়ে ভর্তির মূল যোগ্যতা কোন পরীক্ষা?', correctSide: 1),
    ],
    sourceName: 'বাংলাপিডিয়া, পাবলিক পরীক্ষা পদ্ধতি',
    sourceUrl: 'https://en.banglapedia.org/index.php/Public_Examination_System',
    editionDate: '2026-11-13',
    storyId: 'CA07',
  ),
  ConfusablePair(
    id: 'knitwear-vs-woven',
    category: 'পোশাকশিল্প',
    a: PairSide(nameBn: 'নিটওয়্যার', nameEn: 'Knitwear', fact: 'সুতা বুনে তৈরি পোশাক (যেমন টি-শার্ট, সোয়েটার)।'),
    b: PairSide(nameBn: 'ওভেন', nameEn: 'Woven', fact: 'বোনা কাপড় কেটে সেলাই করা পোশাক (যেমন শার্ট, প্যান্ট)।'),
    decisiveDifference: 'নিটওয়্যার: সুতা বুনে তৈরি পোশাক (যেমন টি-শার্ট, সোয়েটার)। ওভেন: বোনা কাপড় কেটে সেলাই করা পোশাক (যেমন শার্ট, প্যান্ট)। দুটিই পোশাকশিল্পের দুই প্রধান ভাগ।',
    whyMixedUp: 'দুটোই তৈরি পোশাকের প্রধান ভাগ, দুটোই রপ্তানি হয়, কিন্তু তৈরির পদ্ধতি উল্টো।',
    questions: [
      PairQuestion(prompt: 'টি-শার্ট আর সোয়েটার কোন ভাগের পোশাক?', correctSide: 0),
      PairQuestion(prompt: 'শার্ট আর প্যান্ট কোন ভাগের পোশাক?', correctSide: 1),
    ],
    sourceName: 'বাংলাপিডিয়া, পোশাকশিল্প (Garment Industry)',
    sourceUrl: 'https://en.banglapedia.org/index.php/Garment_Industry',
    editionDate: '2026-11-01',
    storyId: 'CA03',
  ),
  ConfusablePair(
    id: 'export-vs-import',
    category: 'বাণিজ্য',
    a: PairSide(nameBn: 'রপ্তানি', nameEn: 'Export', fact: 'দেশের পণ্য বিদেশে বিক্রি; বেশি হলে বৈদেশিক মুদ্রা আসে।'),
    b: PairSide(nameBn: 'আমদানি', nameEn: 'Import', fact: 'বিদেশের পণ্য দেশে কেনা।'),
    decisiveDifference: 'রপ্তানি দেশের পণ্য বিদেশে বিক্রি; আমদানি বিদেশের পণ্য দেশে কেনা। রপ্তানি বেশি হলে বৈদেশিক মুদ্রা আসে।',
    whyMixedUp: 'দুটোই বৈদেশিক বাণিজ্য, দুটোই ডলারের সঙ্গে জড়িত, দিকটা উল্টো।',
    questions: [
      PairQuestion(prompt: 'দেশের পণ্য বিদেশে বিক্রি করাকে কী বলে?', correctSide: 0),
      PairQuestion(prompt: 'বিদেশের পণ্য দেশে কেনাকে কী বলে?', correctSide: 1),
    ],
    sourceName: 'বাংলাপিডিয়া, পোশাকশিল্প (Garment Industry)',
    sourceUrl: 'https://en.banglapedia.org/index.php/Garment_Industry',
    editionDate: '2026-11-01',
    storyId: 'CA03',
  ),
  ConfusablePair(
    id: 'ida-vs-ibrd',
    category: 'বিশ্বব্যাংক',
    a: PairSide(nameBn: 'আইডিএ (IDA)', nameEn: 'IDA', fact: 'বিশ্বব্যাংকের সহজ-শর্তের শাখা, দরিদ্র দেশের জন্য কম সুদ বা সুদ ছাড়া ঋণ।'),
    b: PairSide(nameBn: 'আইবিআরডি (IBRD)', nameEn: 'IBRD', fact: 'আইবিআরডি থেকে ঋণ নেওয়ার সক্ষমতা না থাকলে দেশ আইডিএর অর্থ পায়।'),
    decisiveDifference: 'আইডিএ বিশ্বব্যাংকের সহজ-শর্তের শাখা, দরিদ্র দেশের জন্য কম সুদ বা সুদ ছাড়া ঋণ। আইবিআরডি থেকে ঋণ নেওয়ার সক্ষমতা না থাকলে দেশ আইডিএর অর্থ পায়।',
    whyMixedUp: 'দুটোই বিশ্বব্যাংকের ঋণ দেওয়ার শাখা, নাম দুটোই সংক্ষিপ্ত রূপ, কিন্তু শর্ত আর গ্রাহক আলাদা।',
    questions: [
      PairQuestion(prompt: 'দরিদ্র দেশের জন্য কম সুদ বা সুদ ছাড়া ঋণ দেয় কোন শাখা?', correctSide: 0),
      PairQuestion(prompt: 'কোন শাখা থেকে ঋণ নেওয়ার সক্ষমতা না থাকলে দেশ আইডিএর অর্থ পায়?', correctSide: 1),
    ],
    sourceName: 'বিশ্বব্যাংক, আইডিএ অর্থায়ন (IDA Financing)',
    sourceUrl: 'https://ida.worldbank.org/en/financing',
    editionDate: '2026-11-01',
    storyId: 'CA04',
  ),
  ConfusablePair(
    id: 'monetary-vs-fiscal',
    category: 'অর্থনীতি',
    a: PairSide(nameBn: 'মুদ্রানীতি', nameEn: 'Monetary policy', fact: 'কেন্দ্রীয় ব্যাংকের: সুদের হার, মুদ্রা সরবরাহ, রিজার্ভ।'),
    b: PairSide(nameBn: 'রাজস্বনীতি', nameEn: 'Fiscal policy', fact: 'সরকারের: কর ও ব্যয়।'),
    decisiveDifference: 'মুদ্রানীতি কেন্দ্রীয় ব্যাংকের: সুদের হার, মুদ্রা সরবরাহ, রিজার্ভ। রাজস্বনীতি সরকারের: কর ও ব্যয়। স্বায়ত্তশাসন মানে মুদ্রানীতি রাজনৈতিক চাপমুক্ত থাকা।',
    whyMixedUp: 'দুটোই অর্থনীতি চালানোর নীতি, দুটোই টাকার সঙ্গে জড়িত, কিন্তু চালায় আলাদা প্রতিষ্ঠান।',
    questions: [
      PairQuestion(prompt: 'সুদের হার আর মুদ্রা সরবরাহ ঠিক করা কার নীতি?', correctSide: 0),
      PairQuestion(prompt: 'কর আর সরকারি ব্যয় ঠিক করা কার নীতি?', correctSide: 1),
    ],
    sourceName: 'বাংলাদেশ ব্যাংক, নিজস্ব ওয়েবসাইট (About)',
    sourceUrl: 'https://www.bb.org.bd/en/index.php/about/index',
    editionDate: '2026-11-01',
    storyId: 'CA06',
  ),
  ConfusablePair(
    id: 'bgmea-vs-bkmea',
    category: 'পোশাকশিল্প',
    a: PairSide(nameBn: 'বিজিএমইএ (BGMEA)', nameEn: 'BGMEA', fact: 'ওভেন ও নিট পোশাক রপ্তানিকারকদের শীর্ষ সংগঠন।'),
    b: PairSide(nameBn: 'বিকেএমইএ (BKMEA)', nameEn: 'BKMEA', fact: 'নিটওয়্যার রপ্তানিকারকদের আলাদা সংগঠন।'),
    decisiveDifference: 'বিজিএমইএ বনাম বিকেএমইএ: বিজিএমইএ ওভেন ও নিট পোশাক রপ্তানিকারকদের শীর্ষ সংগঠন; নিটওয়্যার রপ্তানিকারকদের আলাদা সংগঠন বিকেএমইএ।',
    whyMixedUp: 'দুটোই পোশাক রপ্তানিকারকদের সংগঠন, নাম প্রায় এক, কিন্তু একটা সব পোশাকের, আরেকটা শুধু নিটওয়্যারের।',
    questions: [
      PairQuestion(prompt: 'ওভেন ও নিট: দুই ধরনের পোশাক রপ্তানিকারকদের শীর্ষ সংগঠন কোনটি?', correctSide: 0),
      PairQuestion(prompt: 'শুধু নিটওয়্যার রপ্তানিকারকদের আলাদা সংগঠন কোনটি?', correctSide: 1),
    ],
    sourceName: 'বাংলাপিডিয়া, Garment Industry',
    sourceUrl: 'https://en.banglapedia.org/index.php/Garment_Industry',
    editionDate: '2026-11-05',
    storyId: 'CA01',
  ),
  ConfusablePair(
    id: 'mou-vs-treaty',
    category: 'আন্তর্জাতিক সম্পর্ক',
    a: PairSide(nameBn: 'সমঝোতা স্মারক (MoU)', nameEn: 'MoU', fact: 'সাধারণত সহযোগিতার ইচ্ছার ঘোষণা, আইনগতভাবে বাধ্যতামূলক চুক্তি নয়।'),
    b: PairSide(nameBn: 'চুক্তি (Treaty)', nameEn: 'Treaty', fact: 'আইনগত বাধ্যবাধকতা তৈরি করে।'),
    decisiveDifference: 'এমওইউ সাধারণত সহযোগিতার ইচ্ছার ঘোষণা, আইনগতভাবে বাধ্যতামূলক চুক্তি নয়; চুক্তি আইনগত বাধ্যবাধকতা তৈরি করে।',
    whyMixedUp: 'দুটোই দেশের মধ্যে লিখিত সমঝোতা, কিন্তু একটার আইনি বাধ্যবাধকতা নেই, আরেকটার আছে।',
    questions: [
      PairQuestion(prompt: 'সহযোগিতার ইচ্ছার ঘোষণা, যা আইনগতভাবে বাধ্যতামূলক নয়: সেটি কী?', correctSide: 0),
      PairQuestion(prompt: 'আইনগত বাধ্যবাধকতা তৈরি করে কোনটি?', correctSide: 1),
    ],
    sourceName: 'চীনের পররাষ্ট্র মন্ত্রণালয়, Joint Communiqué (২৬ জুন ২০২৬)',
    sourceUrl: 'https://www.fmprc.gov.cn/eng/zy/gb/202606/t20260626_11953167.html',
    editionDate: '2026-11-05',
    storyId: 'CA10',
  ),
  ConfusablePair(
    id: 'conventional-vs-islami-bank',
    category: 'ব্যাংকিং',
    a: PairSide(nameBn: 'প্রচলিত ব্যাংক', nameEn: 'Conventional bank', fact: 'সুদে ঋণ দেয়।'),
    b: PairSide(nameBn: 'ইসলামী ব্যাংক', nameEn: 'Islami bank', fact: 'মুনাফা ভাগাভাগি ও বাণিজ্যভিত্তিক পদ্ধতি ব্যবহার করে।'),
    decisiveDifference: 'প্রচলিত ব্যাংক সুদে ঋণ দেয়; ইসলামী ব্যাংক মুনাফা ভাগাভাগি ও বাণিজ্যভিত্তিক পদ্ধতি ব্যবহার করে।',
    whyMixedUp: 'দুটোই ব্যাংক, দুটোই ঋণ দেয়, কিন্তু একটা সুদে, আরেকটা মুনাফা ভাগাভাগিতে।',
    questions: [
      PairQuestion(prompt: 'সুদে ঋণ দেয় কোন ব্যাংক?', correctSide: 0),
      PairQuestion(prompt: 'মুনাফা ভাগাভাগি পদ্ধতি ব্যবহার করে কোন ব্যাংক?', correctSide: 1),
    ],
    sourceName: 'Islami Bank Bangladesh PLC, About Us (official)',
    sourceUrl: 'https://www.islamibankbd.com/about-us',
    editionDate: '2026-11-06',
    storyId: 'CA08',
  ),
  ConfusablePair(
    id: 'weather-vs-climate',
    category: 'জলবায়ু',
    a: PairSide(nameBn: 'আবহাওয়া', nameEn: 'Weather', fact: 'স্বল্পমেয়াদি (দিন-সপ্তাহ)।'),
    b: PairSide(nameBn: 'জলবায়ু', nameEn: 'Climate', fact: 'দীর্ঘমেয়াদি গড় (দশক)।'),
    decisiveDifference: 'আবহাওয়া স্বল্পমেয়াদি (দিন-সপ্তাহ); জলবায়ু দীর্ঘমেয়াদি গড় (দশক)।',
    whyMixedUp: 'দুটোই বাতাস–বৃষ্টি–তাপের কথা বলে, পার্থক্য শুধু সময়ের মাপে।',
    questions: [
      PairQuestion(prompt: 'দিন-সপ্তাহের হিসাব কোনটি?', correctSide: 0),
      PairQuestion(prompt: 'দশকের গড় হিসাব কোনটি?', correctSide: 1),
    ],
    sourceName: 'Argus Media, This year almost certain to breach 1.5°C: EU Copernicus',
    sourceUrl: 'https://www.argusmedia.com/en/news-and-insights/latest-market-news/2901086-this-year-almost-certain-to-breach-1.5degc-eu-copernicus',
    editionDate: '2026-11-06',
    storyId: 'CA14',
  ),
  ConfusablePair(
    id: 'renewable-vs-fossil',
    category: 'জ্বালানি',
    a: PairSide(nameBn: 'নবায়নযোগ্য জ্বালানি', nameEn: 'Renewable energy', fact: 'সৌর, বায়ু, পানির মতো উৎস ফুরায় না।'),
    b: PairSide(nameBn: 'জীবাশ্ম জ্বালানি', nameEn: 'Fossil fuel', fact: 'কয়লা, তেল, গ্যাস সীমিত ও কার্বন নিঃসরণ করে।'),
    decisiveDifference: 'নবায়নযোগ্য বনাম জীবাশ্ম জ্বালানি: সৌর, বায়ু, পানির মতো উৎস ফুরায় না; কয়লা, তেল, গ্যাস সীমিত ও কার্বন নিঃসরণ করে।',
    whyMixedUp: 'দুটোই জ্বালানি, দুটোই বিদ্যুৎ বানায়, কিন্তু একটা ফুরায় না, আরেকটা ফুরায় আর ধোঁয়া দেয়।',
    questions: [
      PairQuestion(prompt: 'সৌর, বায়ু, পানির মতো ফুরায় না এমন উৎস কোনটি?', correctSide: 0),
      PairQuestion(prompt: 'কয়লা, তেল, গ্যাস: সীমিত ও কার্বন নিঃসরণকারী উৎস কোনটি?', correctSide: 1),
    ],
    sourceName: 'বিশ্বব্যাংক, IDCOL Accelerating Clean Energy Investments (PID)',
    sourceUrl: 'https://documents.worldbank.org/curated/en/099093026113527974/pdf/P519380-f6acb827-2fd3-4116-a4a2-c43781f6ca7d.pdf',
    editionDate: '2026-11-07',
    storyId: 'CA13',
  ),
  ConfusablePair(
    id: 'kyoto-vs-paris',
    category: 'জলবায়ু',
    a: PairSide(nameBn: 'কিয়োটো প্রটোকল', nameEn: 'Kyoto Protocol', fact: 'কেবল উন্নত দেশের বাধ্যতামূলক লক্ষ্য ছিল।'),
    b: PairSide(nameBn: 'প্যারিস চুক্তি', nameEn: 'Paris Agreement', fact: 'সব দেশ নিজ নিজ প্রতিশ্রুতি (NDC) দেয়।'),
    decisiveDifference: 'কিয়োটোতে কেবল উন্নত দেশের বাধ্যতামূলক লক্ষ্য ছিল; প্যারিসে সব দেশ নিজ নিজ প্রতিশ্রুতি (NDC) দেয়।',
    whyMixedUp: 'দুটোই জলবায়ু চুক্তি, দুটোই নির্গমন কমানোর কথা বলে, কিন্তু কার ওপর বাধ্যবাধকতা, সেটাই আলাদা।',
    questions: [
      PairQuestion(prompt: 'কোন চুক্তিতে কেবল উন্নত দেশের বাধ্যতামূলক লক্ষ্য ছিল?', correctSide: 0),
      PairQuestion(prompt: 'কোন চুক্তিতে সব দেশ নিজ নিজ প্রতিশ্রুতি (NDC) দেয়?', correctSide: 1),
    ],
    sourceName: 'UNFCCC, The Global Negotiation Process',
    sourceUrl: 'https://unfccc.int/about-us/unfccc-archives/the-unfccc-archival-exhibition/the-global-negotiation-process',
    editionDate: '2026-11-09',
    storyId: 'CA01',
  ),
  ConfusablePair(
    id: 'ec-vs-ec-secretariat',
    category: 'নির্বাচন',
    a: PairSide(nameBn: 'নির্বাচন কমিশন', nameEn: 'Election Commission', fact: 'সিদ্ধান্ত নেয়।'),
    b: PairSide(nameBn: 'নির্বাচন কমিশন সচিবালয়', nameEn: 'EC Secretariat', fact: 'সিদ্ধান্ত বাস্তবায়নে সহায়তা করে।'),
    decisiveDifference: 'নির্বাচন কমিশন বনাম নির্বাচন কমিশন সচিবালয়: কমিশন সিদ্ধান্ত নেয়; সচিবালয় তা বাস্তবায়নে সহায়তা করে।',
    whyMixedUp: 'নাম প্রায় এক, দুটোই নির্বাচনের সঙ্গে জড়িত, কিন্তু একটা সিদ্ধান্ত নেয়, আরেকটা তা করায়।',
    questions: [
      PairQuestion(prompt: 'নির্বাচন বিষয়ে সিদ্ধান্ত নেয় কোনটি?', correctSide: 0),
      PairQuestion(prompt: 'সিদ্ধান্ত বাস্তবায়নে সহায়তা করে কোনটি?', correctSide: 1),
    ],
    sourceName: 'Banglapedia, Local Government',
    sourceUrl: 'http://en.banglapedia.org/index.php?title=Local_Government',
    editionDate: '2026-11-09',
    storyId: 'CA08',
  ),
  ConfusablePair(
    id: 'extradition-vs-deportation',
    category: 'আইন',
    a: PairSide(nameBn: 'প্রত্যর্পণ', nameEn: 'Extradition', fact: 'চুক্তির ভিত্তিতে আদালতের মাধ্যমে হয়।'),
    b: PairSide(nameBn: 'বহিষ্কার', nameEn: 'Deportation', fact: 'প্রশাসনিক সিদ্ধান্তে হয়।'),
    decisiveDifference: 'প্রত্যর্পণ চুক্তির ভিত্তিতে আদালতের মাধ্যমে হয়; বহিষ্কার প্রশাসনিক সিদ্ধান্তে হয়।',
    whyMixedUp: 'দুটোই কাউকে দেশ থেকে ফেরত/বের করে দেওয়া, কিন্তু একটা আদালতের পথে, আরেকটা প্রশাসনের সিদ্ধান্তে।',
    questions: [
      PairQuestion(prompt: 'চুক্তির ভিত্তিতে আদালতের মাধ্যমে হয় কোনটি?', correctSide: 0),
      PairQuestion(prompt: 'প্রশাসনিক সিদ্ধান্তে হয় কোনটি?', correctSide: 1),
    ],
    sourceName: 'India–Bangladesh Extradition Treaty, 2013 (full text, SATP)',
    sourceUrl: 'https://satp.org/Docs/Document/83.pdf',
    editionDate: '2026-11-10',
    storyId: 'CA02',
  ),
  ConfusablePair(
    id: 'wage-board-vs-pay-commission',
    category: 'শ্রম ও মজুরি',
    a: PairSide(nameBn: 'মজুরি বোর্ড', nameEn: 'Wage Board', fact: 'বেসরকারি খাতের।'),
    b: PairSide(nameBn: 'জাতীয় বেতন কমিশন', nameEn: 'National Pay Commission', fact: 'সরকারি কর্মচারীদের।'),
    decisiveDifference: 'মজুরি বোর্ড বেসরকারি খাতের; বেতন কমিশন সরকারি কর্মচারীদের।',
    whyMixedUp: 'দুটোই বেতন–মজুরি ঠিক করার সংস্থা, কিন্তু একটা বেসরকারি খাতের, আরেকটা সরকারি কর্মচারীদের।',
    questions: [
      PairQuestion(prompt: 'বেসরকারি খাতের মজুরি দেখে কোনটি?', correctSide: 0),
      PairQuestion(prompt: 'সরকারি কর্মচারীদের বেতন দেখে কোনটি?', correctSide: 1),
    ],
    sourceName: 'UN OHCHR, Bangladesh initial report under ICESCR (Labour Act 2006)',
    sourceUrl: 'https://docstore.ohchr.org/SelfServices/FilesHandler.ashx?enc=oPQ%2F9Tzk5zmIPGdTsnXiFYz5aTOyJ2fYPBFdqM8XmrJg423Yaj1cZ2BLvDxSJe1xosqYEjzDB0Kz7NC3C83e3g%3D%3D',
    editionDate: '2026-11-10',
    storyId: 'CA12',
  ),
  ConfusablePair(
    id: 'icj-vs-icc',
    category: 'আন্তর্জাতিক আদালত',
    a: PairSide(nameBn: 'আইসিজে (ICJ)', nameEn: 'ICJ', fact: 'রাষ্ট্রের বিরুদ্ধে মামলা শোনে (হেগ)।'),
    b: PairSide(nameBn: 'আইসিসি (ICC)', nameEn: 'ICC', fact: 'ব্যক্তির বিরুদ্ধে যুদ্ধাপরাধ/গণহত্যার বিচার করে।'),
    decisiveDifference: 'আইসিজে (হেগ) রাষ্ট্রের বিরুদ্ধে মামলা শোনে; আইসিসি ব্যক্তির বিরুদ্ধে যুদ্ধাপরাধ/গণহত্যার বিচার করে।',
    whyMixedUp: 'দুটোই হেগের আন্তর্জাতিক আদালত, নাম প্রায় এক, কিন্তু একটা রাষ্ট্রের বিচার করে, আরেকটা ব্যক্তির।',
    questions: [
      PairQuestion(prompt: 'রাষ্ট্রের বিরুদ্ধে মামলা শোনে কোন আদালত?', correctSide: 0),
      PairQuestion(prompt: 'ব্যক্তির বিরুদ্ধে যুদ্ধাপরাধের বিচার করে কোন আদালত?', correctSide: 1),
    ],
    sourceName: 'হিউম্যান রাইটস ওয়াচ, আইসিজে মিয়ানমার গণহত্যা মামলা',
    sourceUrl: 'https://www.hrw.org/news/2026/11/03/international-court-of-justice-judgment-in-myanmar-genocide-case',
    editionDate: '2026-11-11',
    storyId: 'CA03',
  ),
  ConfusablePair(
    id: 'writ-vs-appeal',
    category: 'আইন',
    a: PairSide(nameBn: 'রিট', nameEn: 'Writ', fact: 'হাইকোর্টে মৌলিক অধিকার বা আইনের বৈধতা চ্যালেঞ্জ।'),
    b: PairSide(nameBn: 'আপিল', nameEn: 'Appeal', fact: 'নিম্ন আদালতের রায়ের বিরুদ্ধে উচ্চ আদালতে যাওয়া।'),
    decisiveDifference: 'রিট হলো হাইকোর্টে মৌলিক অধিকার বা আইনের বৈধতা চ্যালেঞ্জ; আপিল হলো নিম্ন আদালতের রায়ের বিরুদ্ধে উচ্চ আদালতে যাওয়া।',
    whyMixedUp: 'দুটোই আদালতে প্রতিকার চাওয়া, কিন্তু একটা অধিকার/আইন চ্যালেঞ্জ করে, আরেকটা রায়ের বিরুদ্ধে যায়।',
    questions: [
      PairQuestion(prompt: 'মৌলিক অধিকার বা আইনের বৈধতা চ্যালেঞ্জ করা হয় কোনটি দিয়ে?', correctSide: 0),
      PairQuestion(prompt: 'নিম্ন আদালতের রায়ের বিরুদ্ধে উচ্চ আদালতে যাওয়াকে কী বলে?', correctSide: 1),
    ],
    sourceName: 'দুর্নীতি দমন কমিশন আইন, ২০০৪ (আইনের পাঠ)',
    sourceUrl: 'https://www.sshubbd.info/en/laws/the-anti-corruption-commission-act-2004',
    editionDate: '2026-11-11',
    storyId: 'CA12',
  ),
  ConfusablePair(
    id: 'sea-vs-river-port-signal',
    category: 'ঘূর্ণিঝড় সতর্কতা',
    a: PairSide(nameBn: 'সমুদ্রবন্দরের সংকেত', nameEn: 'Sea-port signal', fact: 'সমুদ্রবন্দরে ১–১১ নম্বর।'),
    b: PairSide(nameBn: 'নদীবন্দরের সংকেত', nameEn: 'River-port signal', fact: 'নদীবন্দরে ১–৪ নম্বর।'),
    decisiveDifference: 'সমুদ্রবন্দরে ১–১১ নম্বর; নদীবন্দরে ১–৪ নম্বর।',
    whyMixedUp: 'দুটোই ঘূর্ণিঝড়ের সতর্ক সংকেতের নম্বর, দুটোই বন্দরে তোলা হয়, কিন্তু নম্বরের সীমা আলাদা।',
    questions: [
      PairQuestion(prompt: '১–১১ নম্বরের সংকেত কোন বন্দরে তোলা হয়?', correctSide: 0),
      PairQuestion(prompt: '১–৪ নম্বরের সংকেত কোন বন্দরে তোলা হয়?', correctSide: 1),
    ],
    sourceName: 'দেশিজ, Cyclone Warning Signals In Bangladesh',
    sourceUrl: 'https://deshiz.com/cyclone-warning-signals-bangladesh/',
    editionDate: '2026-11-22',
    storyId: 'CA07',
  ),
  ConfusablePair(
    id: 'bank-vs-nbfi',
    category: 'ব্যাংকিং',
    a: PairSide(nameBn: 'ব্যাংক', nameEn: 'Bank', fact: 'চাহিদা আমানত নিতে পারে।'),
    b: PairSide(nameBn: 'এনবিএফআই (NBFI)', nameEn: 'NBFI', fact: 'মেয়াদি আমানত নেয়, চাহিদা আমানত নয়।'),
    decisiveDifference: 'ব্যাংক চাহিদা আমানত নিতে পারে; NBFI মেয়াদি আমানত নেয়, চাহিদা আমানত নয়।',
    whyMixedUp: 'দুটোই আর্থিক প্রতিষ্ঠান, দুটোই আমানত নেয়, কিন্তু একটা চাহিদা আমানত নিতে পারে, আরেকটা পারে না।',
    questions: [
      PairQuestion(prompt: 'চাহিদা আমানত নিতে পারে কোনটি?', correctSide: 0),
      PairQuestion(prompt: 'মেয়াদি আমানত নেয়, কিন্তু চাহিদা আমানত নয়: কোনটি?', correctSide: 1),
    ],
    sourceName: 'TRW, বাংলাদেশে NBFI লাইসেন্স ২০২৬',
    sourceUrl: 'https://trw.co/nbfi-license-bangladesh/',
    editionDate: '2026-11-13',
    storyId: 'CA10',
  ),
  ConfusablePair(
    id: 'mitigation-vs-adaptation',
    category: 'জলবায়ু',
    a: PairSide(nameBn: 'প্রশমন (Mitigation)', nameEn: 'Mitigation', fact: 'নির্গমন কমায়।'),
    b: PairSide(nameBn: 'অভিযোজন (Adaptation)', nameEn: 'Adaptation', fact: 'জলবায়ুর প্রভাবের সঙ্গে খাপ খাওয়ায়।'),
    decisiveDifference: 'প্রশমন নির্গমন কমায়; অভিযোজন জলবায়ুর প্রভাবের সঙ্গে খাপ খাওয়ায়।',
    whyMixedUp: 'দুটোই জলবায়ু মোকাবিলার উপায়, পরীক্ষায় দুটো একসঙ্গে আসে, কিন্তু একটা কারণ কমায়, আরেকটা ফলের সঙ্গে খাপ খাওয়ায়।',
    questions: [
      PairQuestion(prompt: 'গ্রিনহাউস গ্যাসের নির্গমন কমানোকে কী বলে?', correctSide: 0),
      PairQuestion(prompt: 'জলবায়ুর প্রভাবের সঙ্গে খাপ খাওয়ানোকে কী বলে?', correctSide: 1),
    ],
    sourceName: 'UNFCCC, Nationally Determined Contributions (NDCs)',
    sourceUrl: 'https://unfccc.int/process-and-meetings/the-paris-agreement/nationally-determined-contributions-ndcs',
    editionDate: '2026-11-14',
    storyId: 'CA07',
  ),
  ConfusablePair(
    id: 'ndc-vs-nap',
    category: 'জলবায়ু',
    a: PairSide(nameBn: 'এনডিসি (NDC)', nameEn: 'NDC', fact: 'সামগ্রিক জলবায়ু অঙ্গীকার।'),
    b: PairSide(nameBn: 'এনএপি (NAP)', nameEn: 'NAP', fact: 'জাতীয় অভিযোজন পরিকল্পনা, শুধু অভিযোজনের পরিকল্পনা।'),
    decisiveDifference: 'NDC হলো সামগ্রিক জলবায়ু অঙ্গীকার; NAP (জাতীয় অভিযোজন পরিকল্পনা) শুধু অভিযোজনের পরিকল্পনা।',
    whyMixedUp: 'দুটোই জলবায়ু পরিকল্পনার সংক্ষিপ্ত নাম, দুটোই N দিয়ে শুরু, কিন্তু একটা সামগ্রিক অঙ্গীকার, আরেকটা শুধু অভিযোজনের।',
    questions: [
      PairQuestion(prompt: 'সামগ্রিক জলবায়ু অঙ্গীকার কোনটি?', correctSide: 0),
      PairQuestion(prompt: 'শুধু অভিযোজনের পরিকল্পনা কোনটি?', correctSide: 1),
    ],
    sourceName: 'UNFCCC, Nationally Determined Contributions (NDCs)',
    sourceUrl: 'https://unfccc.int/process-and-meetings/the-paris-agreement/nationally-determined-contributions-ndcs',
    editionDate: '2026-11-14',
    storyId: 'CA07',
  ),
  ConfusablePair(
    id: 'padma-vs-jamuna-bridge',
    category: 'অবকাঠামো',
    a: PairSide(nameBn: 'পদ্মা সেতু', nameEn: 'Padma Bridge', fact: '৬.১৫ কিমি, উদ্বোধন ২০২২।'),
    b: PairSide(nameBn: 'যমুনা সেতু', nameEn: 'Jamuna Bridge', fact: '৪.৯৮ কিমি, উদ্বোধন ১৯৯৮।'),
    decisiveDifference: 'পদ্মা সেতু বনাম যমুনা সেতু: পদ্মা সেতু ৬.১৫ কিমি, উদ্বোধন ২০২২; যমুনা সেতু ৪.৯৮ কিমি, উদ্বোধন ১৯৯৮।',
    whyMixedUp: 'দুটোই বড় নদীর ওপর বাংলাদেশের বিখ্যাত সেতু, দৈর্ঘ্য আর উদ্বোধনের সালই গুলিয়ে যায়।',
    questions: [
      PairQuestion(prompt: '৬.১৫ কিমি লম্বা, ২০২২ সালে উদ্বোধন হওয়া সেতু কোনটি?', correctSide: 0),
      PairQuestion(prompt: '৪.৯৮ কিমি লম্বা, ১৯৯৮ সালে উদ্বোধন হওয়া সেতু কোনটি?', correctSide: 1),
    ],
    sourceName: 'দ্য ডেইলি স্টার, Stories and impacts of Padma Bridge',
    sourceUrl: 'https://www.thedailystar.net/opinion/views/news/stories-and-impacts-padma-bridge-3359321',
    editionDate: '2026-11-18',
    storyId: 'CA04',
  ),
  ConfusablePair(
    id: 'adp-vs-radp',
    category: 'বাজেট',
    a: PairSide(nameBn: 'এডিপি (ADP)', nameEn: 'ADP', fact: 'বছরের শুরুতে অনুমোদিত মূল তালিকা।'),
    b: PairSide(nameBn: 'আরএডিপি (RADP)', nameEn: 'RADP', fact: 'বছরের মাঝখানে সংশোধিত তালিকা।'),
    decisiveDifference: 'এডিপি বছরের শুরুতে অনুমোদিত মূল তালিকা; আরএডিপি বছরের মাঝখানে সংশোধিত তালিকা।',
    whyMixedUp: 'নাম প্রায় এক, দুটোই উন্নয়ন প্রকল্পের তালিকা, পার্থক্য শুধু কখন অনুমোদিত হয়।',
    questions: [
      PairQuestion(prompt: 'বছরের শুরুতে অনুমোদিত মূল তালিকা কোনটি?', correctSide: 0),
      PairQuestion(prompt: 'বছরের মাঝখানে সংশোধিত তালিকা কোনটি?', correctSide: 1),
    ],
    sourceName: 'বাংলাপিডিয়া, Annual Development Programme',
    sourceUrl: 'https://en.banglapedia.org/index.php/Annual_Development_Programme',
    editionDate: '2026-11-17',
    storyId: 'CA03',
  ),
  ConfusablePair(
    id: 'rooppur-vs-rampal',
    category: 'বিদ্যুৎ',
    a: PairSide(nameBn: 'রূপপুর পারমাণবিক বিদ্যুৎকেন্দ্র', nameEn: 'Rooppur Nuclear Power Plant', fact: 'পরমাণু বিদ্যুৎকেন্দ্র, রূপপুর, পাবনা, ২,৪০০ মেগাওয়াট (২টি VVER-1200 ইউনিট), রাশিয়ার সহযোগিতায়।'),
    b: PairSide(nameBn: 'রামপাল কয়লাভিত্তিক বিদ্যুৎকেন্দ্র', nameEn: 'Rampal Coal Power Plant', fact: 'কয়লাভিত্তিক বিদ্যুৎকেন্দ্র, রামপাল, বাগেরহাট, ১,৩২০ মেগাওয়াট, অতি-সুপারক্রিটিক্যাল, বাংলাদেশ–ভারত যৌথ উদ্যোগ।'),
    decisiveDifference: 'রূপপুর পরমাণু শক্তিতে চলে (২,৪০০ মেগাওয়াট); রামপাল কয়লায় চলে (১,৩২০ মেগাওয়াট)। দুটোই বড় বিদ্যুৎকেন্দ্র, কিন্তু জ্বালানি, অবস্থান আর অংশীদার আলাদা।',
    whyMixedUp: 'দুটোই বাংলাদেশের বড় বিদ্যুৎকেন্দ্র, দুটোর নামই পরীক্ষায় আসে, কিন্তু একটা পরমাণু, আরেকটা কয়লা।',
    questions: [
      PairQuestion(prompt: '২,৪০০ মেগাওয়াটের পরমাণু বিদ্যুৎকেন্দ্র কোনটি?', correctSide: 0),
      PairQuestion(prompt: 'বাগেরহাটের ১,৩২০ মেগাওয়াট কয়লাভিত্তিক বিদ্যুৎকেন্দ্র কোনটি?', correctSide: 1),
    ],
    sourceName: 'উইকিপিডিয়া, বাংলাদেশের বিদ্যুৎকেন্দ্রের তালিকা',
    sourceUrl: 'https://en.wikipedia.org/wiki/List_of_power_stations_in_Bangladesh',
  ),
  ConfusablePair(
    id: 'saarc-vs-bimstec',
    category: 'আঞ্চলিক সংস্থা',
    a: PairSide(nameBn: 'সার্ক (SAARC)', nameEn: 'SAARC', fact: 'দক্ষিণ এশীয় আঞ্চলিক সহযোগিতা সংস্থা, প্রতিষ্ঠা ৮ ডিসেম্বর ১৯৮৫, ঢাকা; সদস্য ৮; সচিবালয় কাঠমান্ডু।'),
    b: PairSide(nameBn: 'বিমসটেক (BIMSTEC)', nameEn: 'BIMSTEC', fact: 'বঙ্গোপসাগরীয় বহুখাতীয় কারিগরি ও অর্থনৈতিক সহযোগিতা উদ্যোগ, প্রতিষ্ঠা ৬ জুন ১৯৯৭, ব্যাংকক; সদস্য ৭; সচিবালয় ঢাকা।'),
    decisiveDifference: 'সার্ক দক্ষিণ এশিয়ার ৮ দেশের সংস্থা (১৯৮৫, সচিবালয় কাঠমান্ডু); বিমসটেক বঙ্গোপসাগর ঘিরে দক্ষিণ ও দক্ষিণ-পূর্ব এশিয়ার ৭ দেশের সংস্থা (১৯৯৭, সচিবালয় ঢাকা)।',
    whyMixedUp: 'দুটোই আঞ্চলিক সংস্থা, দুটোতেই বাংলাদেশ আছে, দুটোরই সচিবালয়-সদস্য-সাল পরীক্ষায় আসে, আর সদর দপ্তর দুটো উল্টো শহরে।',
    questions: [
      PairQuestion(prompt: '৮ সদস্যের সংস্থা, সচিবালয় কাঠমান্ডুতে: কোনটি?', correctSide: 0),
      PairQuestion(prompt: '৭ সদস্যের সংস্থা, সচিবালয় ঢাকায়: কোনটি?', correctSide: 1),
    ],
    sourceName: 'AIDIA, From SAARC to BIMSTEC: Neighborhood Perspective',
    sourceUrl: 'https://aidiaasia.org/public/old/research-article/from-saarc-to-bimstec-neighborhood-perspective.html',
  ),
  ConfusablePair(
    id: 'imf-vs-world-bank',
    category: 'আন্তর্জাতিক অর্থ',
    a: PairSide(nameBn: 'আইএমএফ (IMF)', nameEn: 'IMF', fact: 'আন্তর্জাতিক মুদ্রা তহবিল, ১৯১ সদস্য দেশ; লেনদেন ভারসাম্য (balance of payments) সংকটে ঋণ দেয়।'),
    b: PairSide(nameBn: 'বিশ্বব্যাংক (World Bank)', nameEn: 'World Bank', fact: 'বিশ্বব্যাংক (আইবিআরডি), ১৮৯ সদস্য দেশ; উন্নয়ন প্রকল্পে ঋণ দেয়। দুটোই ১৯৪৪ সালে ব্রেটন উডসে জন্ম, সদর দপ্তর ওয়াশিংটন ডিসি।'),
    decisiveDifference: 'আইএমএফ আন্তর্জাতিক মুদ্রাব্যবস্থার স্থিতি দেখে ও লেনদেন ভারসাম্য সংকটে ঋণ দেয় (১৯১ সদস্য); বিশ্বব্যাংক উন্নয়নের জন্য ঋণ দেয় (আইবিআরডি ১৮৯ সদস্য)।',
    whyMixedUp: 'দুটোই ১৯৪৪ সালে ব্রেটন উডসে জন্ম, দুটোরই সদর দপ্তর ওয়াশিংটন ডিসিতে, দুটোই দেশকে ঋণ দেয়, কিন্তু কাজ আলাদা।',
    questions: [
      PairQuestion(prompt: 'লেনদেন ভারসাম্য সংকটে ঋণ দেয় কোনটি?', correctSide: 0),
      PairQuestion(prompt: 'উন্নয়ন প্রকল্পে ঋণ দেয় কোনটি?', correctSide: 1),
    ],
    sourceName: 'Civil Notes, IMF, World Bank and WTO: who does what',
    sourceUrl: 'https://civilsnotes.in/blog/imf-world-bank-wto-difference',
  ),
];

/// Pairs from the bundled editions only (excludes fresh research).
List<ConfusablePair> get editionPairs =>
    kConfusablePairs.where((p) => p.editionDate.isNotEmpty).toList();

/// Pairs that needed fresh verified research (no edition distinction).
List<ConfusablePair> get freshResearchPairs =>
    kConfusablePairs.where((p) => p.editionDate.isEmpty).toList();
