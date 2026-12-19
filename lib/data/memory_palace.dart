/// Bangla Memory Palace — built 2026-11-27 (Memory Tricks).
///
/// Three fixed-order walks (village, haor, Dhaka street). Every spot pins
/// 1 verified fact taken verbatim from a bundled edition story
/// (`verified_facts`), with its story id and the story topic-GK source.
/// A spot with no verified fact stays empty (`fact == null`) — the UI
/// shows it as "not yet pinned", never an invented fact.
library;

/// One pinned fact on a palace spot.
class PalaceFact {
  /// The fact text, verbatim from the edition `verified_facts`.
  final String text;
  /// The fact as the edition cites it (e.g. "Daily Star, 1 Nov 2026").
  final String sourceLabel;
  /// The story topic-GK source (name + link). Never empty.
  final String sourceName;
  final String sourceUrl;
  final String editionDate;
  final String storyId;
  const PalaceFact({required this.text, required this.sourceLabel, required this.sourceName, required this.sourceUrl, required this.editionDate, required this.storyId});
}

class PalaceSpot {
  final String nameBn;
  /// Null = no verified fact was found for this spot; it stays empty.
  final PalaceFact? fact;
  const PalaceSpot({required this.nameBn, this.fact});
}

class MemoryPalace {
  final String id;
  final String nameBn;
  final String nameEn;
  final String introBn;
  /// Fixed walk order. Do not reorder — the recall walk follows it.
  final List<PalaceSpot> spots;
  const MemoryPalace({required this.id, required this.nameBn, required this.nameEn, required this.introBn, required this.spots});
  int get pinnedCount => spots.where((s) => s.fact != null).length;
  int get emptyCount => spots.length - pinnedCount;
}

const List<MemoryPalace> kMemoryPalaces = [
  MemoryPalace(
    id: 'village',
    nameBn: 'গ্রামের বাড়ি',
    nameEn: 'Village home',
    introBn: 'উঠান থেকে ধানক্ষেত, গ্রামের চেনা জায়গায় গেঁথে রাখা পরীক্ষার তথ্য।',
    spots: [
      PalaceSpot(
        nameBn: 'উঠান',
        fact: PalaceFact(
          text: 'সর্বশেষ মজুরি বৃদ্ধি: ৮,০০০ টাকা থেকে ১২,৫০০ টাকা, কার্যকর ১ ডিসেম্বর ২০২৩',
          sourceLabel: 'সংবাদ: এই সংস্করণের CA01 exam_facts',
          sourceName: 'Banglapedia, Garment Industry',
          sourceUrl: 'https://en.banglapedia.org/index.php/Garment_Industry',
          editionDate: '2026-11-03',
          storyId: 'CA01',
        ),
      ),
      PalaceSpot(
        nameBn: 'ধানক্ষেত',
        fact: PalaceFact(
          text: 'কৃষি এখন একসময়ের ৭ কোটি মানুষের চিন্তার চেয়ে অনেক বেশি মানুষকে খাওয়ায়',
          sourceLabel: 'সংবাদের পরিসংখ্যান',
          sourceName: 'বিশ্বব্যাংক, দারিদ্র্য ও সমতা ব্রিফ, অক্টোবর ২০২৬',
          sourceUrl: 'https://documents.worldbank.org/curated/en/099408104212512419/pdf/IDU-c56b9657-74d2-45ab-ba59-3dd8d12ff803.pdf',
          editionDate: '2026-11-11',
          storyId: 'CA04',
        ),
      ),
      PalaceSpot(
        nameBn: 'পুকুরঘাট',
        fact: PalaceFact(
          text: 'লক্ষ্য: ২০৩০ সালের মধ্যে মাছ রপ্তানি আয় ১ বিলিয়ন মার্কিন ডলার; ২০২৬ সালে প্রায় ৫০০ মিলিয়ন ডলার',
          sourceLabel: 'সংবাদের সারাংশ ও পরিসংখ্যান',
          sourceName: 'দ্য বিজনেস স্ট্যান্ডার্ড, মাছ রপ্তানি ১ বিলিয়ন ডলারের লক্ষ্য (সংবাদের উৎস)',
          sourceUrl: 'https://www.tbsnews.net/bangladesh/fish-export-earnings-reach-1b-2030-minister-1598721',
          editionDate: '2026-11-11',
          storyId: 'CA10',
        ),
      ),
      PalaceSpot(
        nameBn: 'হাট',
        fact: PalaceFact(
          text: 'জুলাই–অক্টোবর রপ্তানি: ১৭ বিলিয়ন ডলার, বেড়েছে ৬ শতাংশ',
          sourceLabel: 'দ্য ডেইলি স্টার, ১ নভেম্বর ২০২৬',
          sourceName: 'বাংলাপিডিয়া, পোশাকশিল্প (Garment Industry)',
          sourceUrl: 'https://en.banglapedia.org/index.php/Garment_Industry',
          editionDate: '2026-11-01',
          storyId: 'CA03',
        ),
      ),
      PalaceSpot(
        nameBn: 'প্রাথমিক বিদ্যালয়',
        fact: PalaceFact(
          text: 'এইচএসসি পাসের হার: ৫১.৬২ শতাংশ (২২ বছরের সর্বনিম্ন)',
          sourceLabel: 'প্রথম আলো (ইংরেজি), ১ নভেম্বর ২০২৬',
          sourceName: 'বাংলাপিডিয়া, সরকারি পরীক্ষা ব্যবস্থা (Public Examination System)',
          sourceUrl: 'https://en.banglapedia.org/index.php/Public_Examination_System',
          editionDate: '2026-11-01',
          storyId: 'CA02',
        ),
      ),
      PalaceSpot(
        nameBn: 'গোয়ালঘর',
        fact: PalaceFact(
          text: '১০ টাকার হিসাব প্রান্তিক কৃষক ও নিম্ন আয়ের মানুষের জন্য চালু করা হয়েছিল',
          sourceLabel: 'সংবাদের পরীক্ষার তথ্য',
          sourceName: 'বাংলাদেশ ব্যাংক, এজেন্ট ব্যাংকিং ত্রৈমাসিক প্রতিবেদন, অক্টোবর–ডিসেম্বর ২০২৫',
          sourceUrl: 'https://www.bb.org.bd//pub/quaterly/agent_banking/december 2025.pdf',
          editionDate: '2026-11-11',
          storyId: 'CA09',
        ),
      ),
      PalaceSpot(
        nameBn: 'পাটের গোলা',
        fact: PalaceFact(
          text: 'পাটপণ্য: বেড়েছে ২৩.৮ শতাংশ, ৩৮৩ মিলিয়ন ডলার',
          sourceLabel: 'দ্য ডেইলি স্টার, ১ নভেম্বর ২০২৬',
          sourceName: 'বাংলাপিডিয়া, পোশাকশিল্প (Garment Industry)',
          sourceUrl: 'https://en.banglapedia.org/index.php/Garment_Industry',
          editionDate: '2026-11-01',
          storyId: 'CA03',
        ),
      ),
      PalaceSpot(
        nameBn: 'চায়ের দোকান',
        fact: PalaceFact(
          text: 'অক্টোবরে রেমিট্যান্স: ২.৮৭ বিলিয়ন ডলার (বেড়েছে ১২.১ শতাংশ)',
          sourceLabel: 'দ্য ডেইলি স্টার, ১ নভেম্বর ২০২৬',
          sourceName: 'বাংলাদেশ ব্যাংক, রেমিট্যান্স প্রবাহের ত্রৈমাসিক প্রতিবেদন (এপ্রিল–জুন, ২০২৬ অর্থবছর)',
          sourceUrl: 'https://www.bb.org.bd/pub/quaterly/remittance_earnings/remittance april-june fy26_final.pdf',
          editionDate: '2026-11-01',
          storyId: 'CA05',
        ),
      ),
      PalaceSpot(
        nameBn: 'মসজিদের বারান্দা',
        fact: PalaceFact(
          text: '২০৫১ সালের মধ্যে বার্ধক্যপ্রধান সমাজে পরিণত হবে',
          sourceLabel: 'সংবাদ: The Daily Star, ৩ নভেম্বর ২০২৬',
          sourceName: 'World Bank, Bangladesh Has a Critical Window to Turn Demographic Change into Opportunity',
          sourceUrl: 'https://www.worldbank.org/en/news/press-release/2026/11/03/bangladesh-has-a-critical-window-to-turn-demographic-change-into-opportunity',
          editionDate: '2026-11-03',
          storyId: 'CA13',
        ),
      ),
      PalaceSpot(
        nameBn: 'গ্রামের রাস্তা',
        fact: PalaceFact(
          text: 'সড়ক যোগাযোগ: পঞ্চগড় থেকে মোংলা পর্যন্ত সম্প্রসারণ',
          sourceLabel: 'exam_facts',
          sourceName: 'বাংলাপিডিয়া, Mongla Port',
          sourceUrl: 'http://en.banglapedia.org/index.php?title=Mongla_Port',
          editionDate: '2026-11-05',
          storyId: 'CA09',
        ),
      ),
    ],
  ),
  MemoryPalace(
    id: 'haor',
    nameBn: 'হাওর',
    nameEn: 'Haor (wetland)',
    introBn: 'নৌকাঘাট থেকে বিলের পানি, হাওরের পথে হেঁটে মনে রাখা।',
    spots: [
      PalaceSpot(
        nameBn: 'নৌকাঘাট',
        fact: PalaceFact(
          text: 'প্রায় ৯০ মিলিয়ন জোরপূর্বক বাস্তুচ্যুত মানুষ জলবায়ুজনিত খরা, বন্যা ও তীব্র তাপের ঝুঁকিতে থাকা দেশে বাস করে',
          sourceLabel: 'exam_facts',
          sourceName: 'UNHCR, Ahead of COP31, UNHCR warns nearly 90 million displaced people face severe climate risks',
          sourceUrl: 'https://www.unhcr.org/news/press-releases/ahead-cop31-unhcr-warns-nearly-90-million-displaced-people-face-severe-climate',
          editionDate: '2026-11-06',
          storyId: 'CA13',
        ),
      ),
      PalaceSpot(
        nameBn: 'বিলের পানি',
        fact: PalaceFact(
          text: 'উপকূলে পানির উচ্চতা: ১৭ থেকে ১৮ ফুট',
          sourceLabel: 'সংবাদ (মূল প্রতিবেদন)',
          sourceName: 'উইকিপিডিয়া, ১৯৭০ ভোলা ঘূর্ণিঝড়',
          sourceUrl: 'https://en.wikipedia.org/wiki/1970_Bhola_cyclone',
          editionDate: '2026-11-13',
          storyId: 'CA09',
        ),
      ),
      PalaceSpot(
        nameBn: 'বাঁধ',
        fact: PalaceFact(
          text: 'মোট: প্রায় ১৫,০০০ হেক্টর আমন, আলু ও শীতকালীন সবজি ক্ষতিগ্রস্ত',
          sourceLabel: 'ফিনান্সিয়াল এক্সপ্রেস',
          sourceName: 'The Financial Express',
          sourceUrl: 'https://today.thefinancialexpress.com.bd/last-page/farmers-count-losses-as-cyclone-linked-rain-hits-aman-winter-crops-1795459463',
          editionDate: '2026-11-24',
          storyId: 'CA06',
        ),
      ),
      PalaceSpot(
        nameBn: 'জেলেপাড়া',
        fact: PalaceFact(
          text: '২০২৫–২৬ অর্থবছর: ৯৩,৫৩০ টন থেকে ৫০৪.৫৮ মিলিয়ন ডলার (প্রায় ৬,১৯৩ কোটি টাকা)',
          sourceLabel: 'সংবাদের সারাংশ ও পরিসংখ্যান',
          sourceName: 'দ্য বিজনেস স্ট্যান্ডার্ড, মাছ রপ্তানি ১ বিলিয়ন ডলারের লক্ষ্য (সংবাদের উৎস)',
          sourceUrl: 'https://www.tbsnews.net/bangladesh/fish-export-earnings-reach-1b-2030-minister-1598721',
          editionDate: '2026-11-11',
          storyId: 'CA10',
        ),
      ),
      PalaceSpot(
        nameBn: 'আমন ধানক্ষেত',
        fact: PalaceFact(
          text: 'ফেনী: প্রায় ৮০% আমন ধান তখনো মাঠে, বেশিরভাগ পাকা',
          sourceLabel: 'ফিনান্সিয়াল এক্সপ্রেস',
          sourceName: 'The Financial Express',
          sourceUrl: 'https://today.thefinancialexpress.com.bd/last-page/farmers-count-losses-as-cyclone-linked-rain-hits-aman-winter-crops-1795459463',
          editionDate: '2026-11-24',
          storyId: 'CA06',
        ),
      ),
      PalaceSpot(
        nameBn: 'আশ্রয়কেন্দ্র',
        fact: PalaceFact(
          text: 'অগ্রাধিকার: প্রাকৃতিক দুর্যোগে ক্ষতিগ্রস্ত ছোট ব্যবসা, উপকূল ও হাওরের প্রান্তিক জনগোষ্ঠী, ভিন্নভাবে সক্ষম ব্যক্তি ও ফেরত আসা অভিবাসী শ্রমিক।',
          sourceLabel: '',
          sourceName: 'The Business Standard, BB unveils Tk1,500cr loan scheme',
          sourceUrl: 'https://www.tbsnews.net/economy/banking/bb-unveils-tk1500cr-loan-scheme-marginal-farmers-small-entrepreneurs-1600971',
          editionDate: '2026-11-15',
          storyId: 'CA13',
        ),
      ),
      PalaceSpot(nameBn: 'হাওরের স্কুল'),
      PalaceSpot(
        nameBn: 'মাছের আড়ত',
        fact: PalaceFact(
          text: 'লক্ষ্য: ২০৩০ সালের মধ্যে মাছ রপ্তানি আয় ১ বিলিয়ন মার্কিন ডলার; ২০২৬ সালে প্রায় ৫০০ মিলিয়ন ডলার',
          sourceLabel: 'সংবাদের সারাংশ ও পরিসংখ্যান',
          sourceName: 'দ্য বিজনেস স্ট্যান্ডার্ড, মাছ রপ্তানি ১ বিলিয়ন ডলারের লক্ষ্য (সংবাদের উৎস)',
          sourceUrl: 'https://www.tbsnews.net/bangladesh/fish-export-earnings-reach-1b-2030-minister-1598721',
          editionDate: '2026-11-11',
          storyId: 'CA10',
        ),
      ),
      PalaceSpot(
        nameBn: 'হাওরের বাজার',
        fact: PalaceFact(
          text: 'মোট পণ্য রপ্তানি ৪৮.২৮ বিলিয়ন ডলার (২০২৪–২৫) থেকে কিছুটা কমে ৪৮ বিলিয়ন ডলার (২০২৫–২৬) হয়েছে; মৎস্যের অংশ ১.০৪% থেকে বেড়ে ১.০৫% হয়েছে',
          sourceLabel: 'সংবাদের পরীক্ষার তথ্য',
          sourceName: 'দ্য বিজনেস স্ট্যান্ডার্ড, মাছ রপ্তানি ১ বিলিয়ন ডলারের লক্ষ্য (সংবাদের উৎস)',
          sourceUrl: 'https://www.tbsnews.net/bangladesh/fish-export-earnings-reach-1b-2030-minister-1598721',
          editionDate: '2026-11-11',
          storyId: 'CA10',
        ),
      ),
    ],
  ),
  MemoryPalace(
    id: 'dhaka-street',
    nameBn: 'ঢাকার রাস্তা',
    nameEn: 'Dhaka street',
    introBn: 'বাসস্ট্যান্ড থেকে বিশ্ববিদ্যালয় গেট, ঢাকার রাস্তায় হাঁটতে হাঁটতে পড়া।',
    spots: [
      PalaceSpot(
        nameBn: 'বাসস্ট্যান্ড',
        fact: PalaceFact(
          text: 'অটোগ্যাস লিটারপ্রতি ৯১.৯৫ টাকা (আগে ৮৪.৬২ টাকা)',
          sourceLabel: 'সংবাদ: প্রথম আলো (ইংরেজি), ২ নভেম্বর ২০২৬',
          sourceName: 'বাংলাদেশ এনার্জি রেগুলেটরি কমিশন (বিইআরসি), অফিসিয়াল ওয়েবসাইট',
          sourceUrl: 'https://www.berc.org.bd',
          editionDate: '2026-11-02',
          storyId: 'CA05',
        ),
      ),
      PalaceSpot(
        nameBn: 'মেট্রো স্টেশন',
        fact: PalaceFact(
          text: 'করিডরগুলো মেট্রো রেলের সঙ্গে যুক্ত হয়ে শেষ প্রান্তের সংযোগ দেবে',
          sourceLabel: 'summary',
          sourceName: 'The Times of Dhaka, Metro Rail or Monorail: Which System Is More Suitable for Dhaka?',
          sourceUrl: 'https://thetimesofdhaka.com/editors/metro-rail-editors/12251/',
          editionDate: '2026-11-06',
          storyId: 'CA11',
        ),
      ),
      PalaceSpot(
        nameBn: 'পোশাকের দোকান',
        fact: PalaceFact(
          text: 'পোশাক রপ্তানি ৩.১৭ বিলিয়ন ডলার (৪.৯ শতাংশ বেশি), মোট রপ্তানির প্রায় ৮০ শতাংশ',
          sourceLabel: 'সংবাদ: দ্য ডেইলি স্টার, ২ নভেম্বর ২০২৬',
          sourceName: 'রপ্তানি উন্নয়ন ব্যুরো (ইপিবি), Export Data পোর্টাল',
          sourceUrl: 'http://epb.portal.gov.bd/views/epb-export-data',
          editionDate: '2026-11-02',
          storyId: 'CA03',
        ),
      ),
      PalaceSpot(
        nameBn: 'ব্যাংকের শাখা',
        fact: PalaceFact(
          text: 'অক্টোবরে রেমিট্যান্স: ২.৮৭ বিলিয়ন ডলার (বেড়েছে ১২.১ শতাংশ)',
          sourceLabel: 'দ্য ডেইলি স্টার, ১ নভেম্বর ২০২৬',
          sourceName: 'বাংলাদেশ ব্যাংক, রেমিট্যান্স প্রবাহের ত্রৈমাসিক প্রতিবেদন (এপ্রিল–জুন, ২০২৬ অর্থবছর)',
          sourceUrl: 'https://www.bb.org.bd/pub/quaterly/remittance_earnings/remittance april-june fy26_final.pdf',
          editionDate: '2026-11-01',
          storyId: 'CA05',
        ),
      ),
      PalaceSpot(
        nameBn: 'শেয়ারবাজারের গলি',
        fact: PalaceFact(
          text: 'আন্তঃব্যাংক ডলার দর: ১২৪.৩০ টাকা',
          sourceLabel: 'দ্য ডেইলি স্টার, ১ নভেম্বর ২০২৬',
          sourceName: 'বাংলাদেশ ব্যাংক, রেমিট্যান্স প্রবাহের ত্রৈমাসিক প্রতিবেদন (এপ্রিল–জুন, ২০২৬ অর্থবছর)',
          sourceUrl: 'https://www.bb.org.bd/pub/quaterly/remittance_earnings/remittance april-june fy26_final.pdf',
          editionDate: '2026-11-01',
          storyId: 'CA05',
        ),
      ),
      PalaceSpot(
        nameBn: 'ট্রাফিক মোড়',
        fact: PalaceFact(
          text: 'দ্বিতীয় পদ্মা সেতুর আকৃতি: ওয়াই-আকৃতি; পাটুরিয়া, দৌলতদিয়া ও কাজিরহাট যুক্ত হবে',
          sourceLabel: 'Prothom Alo English',
          sourceName: 'দ্য ডেইলি স্টার, Stories and impacts of Padma Bridge',
          sourceUrl: 'https://www.thedailystar.net/opinion/views/news/stories-and-impacts-padma-bridge-3359321',
          editionDate: '2026-11-18',
          storyId: 'CA04',
        ),
      ),
      PalaceSpot(nameBn: 'রিকশাস্ট্যান্ড'),
      PalaceSpot(
        nameBn: 'চায়ের দোকান',
        fact: PalaceFact(
          text: 'দাবি করা সর্বনিম্ন মজুরি: ৩০,০০০ টাকা',
          sourceLabel: 'দ্য ডেইলি স্টার, ১ নভেম্বর ২০২৬',
          sourceName: 'বাংলাপিডিয়া, শ্রম আইন (Labour Law)',
          sourceUrl: 'https://en.banglapedia.org/index.php?title=Labour_Law',
          editionDate: '2026-11-01',
          storyId: 'CA01',
        ),
      ),
      PalaceSpot(
        nameBn: 'বিশ্ববিদ্যালয় গেট',
        fact: PalaceFact(
          text: 'ঢাকা বিশ্ববিদ্যালয়: এশিয়ায় ১৩৬তম, দক্ষিণ এশিয়ায় ১৬তম, বাংলাদেশে শীর্ষে',
          sourceLabel: 'exam_facts',
          sourceName: 'QS, World University Rankings Methodology (topuniversities.com)',
          sourceUrl: 'https://www.topuniversities.com/world-university-rankings/methodology',
          editionDate: '2026-11-04',
          storyId: 'CA11',
        ),
      ),
      PalaceSpot(
        nameBn: 'ফুটওভার ব্রিজ',
        fact: PalaceFact(
          text: 'পদ্মা সেতুতে যানবাহন: দিনে গড়ে ২০,০০০ (খোলা ২০২২ সালে)',
          sourceLabel: 'Prothom Alo English',
          sourceName: 'দ্য ডেইলি স্টার, Stories and impacts of Padma Bridge',
          sourceUrl: 'https://www.thedailystar.net/opinion/views/news/stories-and-impacts-padma-bridge-3359321',
          editionDate: '2026-11-18',
          storyId: 'CA04',
        ),
      ),
    ],
  ),
];
