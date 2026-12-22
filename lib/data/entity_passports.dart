/// Entity Passport (reference cards, 2026-11-27).
///
/// Tap any organisation, treaty, person or place in a story to get a
/// standard exam card: founded/year, HQ, members/role, and the
/// Bangladesh link.
///
/// VERIFIED-ONLY RULE: a field that could not be verified from a
/// named source is stored as null with [PassportField.verified]
/// false, and the UI shows "যাচাই করা যায়নি" for it — never a
/// guessed year or HQ. A dated membership milestone or an explicitly
/// attributed statement is preferable to an uncertain current count.
/// The original profiles and the catalogue study cards share one book.
///
/// The shared book persists stamps on this device.
library;

import 'reference_index.dart' as ref;

/// The marker shown for an unverified field, in both languages.
const String unverifiedMarkerBn = 'যাচাই করা যায়নি';
const String unverifiedMarkerEn = 'Not verified';

/// One field of a passport card. [valueEn] is null exactly when the
/// field is unverified — the UI then shows the marker instead.
class PassportField {
  final String labelEn;
  final String labelBn;
  final String? valueEn;
  final String? valueBn;

  /// Where the value was verified (a named source, e.g. "UN DESA —
  /// CDP profile" or "Bundled editions — topic GK"). Empty when
  /// unverified.
  final String sourceName;

  /// http URL of the source when one exists. Edition-sourced fields
  /// have no URL (the source is the bundled edition data itself).
  final String? sourceUrl;

  const PassportField({
    required this.labelEn,
    required this.labelBn,
    this.valueEn,
    this.valueBn,
    this.sourceName = '',
    this.sourceUrl,
  });

  /// A field is verified only when it has a value AND a named source.
  bool get verified =>
      valueEn != null &&
      valueEn!.trim().isNotEmpty &&
      sourceName.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
        'label_en': labelEn,
        'label_bn': labelBn,
        'value_en': valueEn,
        'value_bn': valueBn,
        'verified': verified,
        'source_name': sourceName,
        'source_url': sourceUrl,
      };
}

/// One entity passport card.
class EntityPassport {
  final String id;

  /// Short name as it appears in the app (English).
  final String nameEn;

  /// Name as it appears in the editions (often Bengali).
  final String nameBn;

  /// 'organisation' | 'treaty' | 'place' | 'person'.
  final String kind;

  /// Other names the entity appears under in the editions, so
  /// [findPassport] can match institution names to cards.
  final List<String> aliases;

  final List<PassportField>? studyFields;
  final PassportField founded;
  final PassportField headquarters;
  final PassportField membersOrRole;
  final PassportField bangladeshLink;

  /// When this card's facts were last checked (ISO date).
  final String checkedOn;

  const EntityPassport({
    required this.id,
    required this.nameEn,
    required this.nameBn,
    required this.kind,
    this.aliases = const [],
    this.studyFields,
    required this.founded,
    required this.headquarters,
    required this.membersOrRole,
    required this.bangladeshLink,
    required this.checkedOn,
  });

  /// All four fields, in card order.
  List<PassportField> get fields => studyFields ??
      [founded, headquarters, membersOrRole, bangladeshLink];

  /// Labels of the fields that are unverified on this card.
  List<String> get unverifiedFields => [
        for (final f in fields)
          if (!f.verified) f.labelEn,
      ];

  bool get hasUnverifiedField => unverifiedFields.isNotEmpty;

  /// True when at least one field carries an http source URL (the
  /// card is anchored to a checkable web source, not only to the
  /// bundled editions).
  bool get hasWebSource =>
      fields.any((f) => f.sourceUrl != null && f.sourceUrl!.startsWith('http'));

  Map<String, dynamic> toJson() => {
        'id': id,
        'name_en': nameEn,
        'name_bn': nameBn,
        'kind': kind,
        'aliases': aliases,
        'checked_on': checkedOn,
        'fields': [for (final f in fields) f.toJson()],
        'unverified_fields': unverifiedFields,
      };
}

/// The stamp book: the revision list for passports. Stamping a card
/// records it here; [stampedIds] in stamp order is what the revision
/// view lists. Persistence is attached by the app at startup.
class PassportStampBook {
  void Function(Map<String,String>)? onChanged;

  void restore(Map values) {
    final ids = allEntityPassports.map((p) => p.id).toSet();
    for (final entry in values.entries) {
      final id = entry.key;
      final date = entry.value;
      if (id is! String || date is! String || !ids.contains(id) || isStamped(id)) continue;
      if (DateTime.tryParse(date)?.toIso8601String().split('T').first != date) continue;
      _stampedIds.add(id);
      stampedOn[id] = date;
    }
  }

  final List<String> _stampedIds = [];
  final Map<String, String> stampedOn = {};

  List<String> get stampedIds => List.unmodifiable(_stampedIds);

  int get count => _stampedIds.length;

  bool isStamped(String passportId) => _stampedIds.contains(passportId);

  /// Stamps a card. Returns false when it was already stamped.
  bool stamp(String passportId, {DateTime? now}) {
    if (isStamped(passportId)) return false;
    _stampedIds.add(passportId);
    final d = now ?? DateTime.now();
    stampedOn[passportId] =
        '${d.year}-${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
    onChanged?.call(Map.unmodifiable(stampedOn));
    return true;
  }

  /// The stamped passports, in stamp order.
  List<EntityPassport> stampedPassports() => [
        for (final id in _stampedIds)
          ...allEntityPassports.where((p) => p.id == id),
      ];
}

const String _checked = '2026-11-27';

/// All passports built for this delivery: 15 cards. Every field
/// traces to a named source; unverified fields are null-valued and
/// listed in [EntityPassport.unverifiedFields].
EntityPassport _studyPassport(String id, ref.RowData entity) {
  const unknown = PassportField(labelEn: 'Unknown', labelBn: 'অজানা');
  final src = ref.source(entity['src']);
  final role = PassportField(labelEn: 'Role', labelBn: 'পরিচিতি',
    valueEn: entity['role'], valueBn: entity['roleBn'],
    sourceName: src.first, sourceUrl: src.last);
  final topic = ref.topics.firstWhere((t) => t['id'] == entity['topic']);
  return EntityPassport(id: id, nameEn: entity['en'], nameBn: entity['bn'],
    aliases: (entity['aliases'] as List).cast<String>(),
    kind: id == 'ganges' ? 'treaty' : 'organisation',
    founded: unknown, headquarters: unknown, membersOrRole: role,
    bangladeshLink: unknown, checkedOn: ref.catalog['checked'],
    studyFields: [
      role,
      for (final e in topic['events'])
        PassportField(labelEn: e['date'], labelBn: e['date'],
          valueEn: e['en'], valueBn: e['bn'],
          sourceName: ref.source(e['src']).first, sourceUrl: ref.source(e['src']).last),
      for (final side in ref.pair(topic))
        PassportField(labelEn: 'Related concept', labelBn: side['bn'],
          valueEn: side['en'], valueBn: (side['facts'] as List).join(' '),
          sourceName: ref.source(side['src']).first, sourceUrl: ref.source(side['src']).last),
    ]);
}

final List<EntityPassport> allEntityPassports = [
  for (final entry in ref.entities.entries) _studyPassport(entry.key, entry.value),
  ..._editionPassports,
];

const _editionPassports = <EntityPassport>[
  EntityPassport(
    id: 'imf',
    nameEn: 'International Monetary Fund (IMF)',
    nameBn: 'আইএমএফ',
    kind: 'organisation',
    aliases: ['IMF', 'আইএমএফ', 'International Monetary Fund'],
    checkedOn: _checked,
    founded: PassportField(
      labelEn: 'Founded',
      labelBn: 'প্রতিষ্ঠা',
      valueEn: '1944 (Bretton Woods Conference)',
      valueBn: '১৯৪৪ (ব্রেটন উডস সম্মেলন)',
      sourceName: 'Investopedia, IMF, WTO, and World Bank',
      sourceUrl:
          'https://www.investopedia.com/articles/investing/070715/confused-how-imf-world-bank-wto-differ.asp',
    ),
    headquarters: PassportField(
      labelEn: 'Headquarters',
      labelBn: 'সদর দপ্তর',
      valueEn: 'Washington, D.C., USA',
      valueBn: 'ওয়াশিংটন, ডি.সি., যুক্তরাষ্ট্র',
      sourceName: 'Investopedia, IMF, WTO, and World Bank',
      sourceUrl:
          'https://www.investopedia.com/articles/investing/070715/confused-how-imf-world-bank-wto-differ.asp',
    ),
    membersOrRole: PassportField(
      labelEn: 'Membership milestone',
      labelBn: 'সদস্যপদের মাইলফলক',
      valueEn: 'Liechtenstein joined as the 191st member on 21 October 2024.',
      valueBn: '২১ অক্টোবর ২০২৪ লিশটেনস্টাইন ১৯১তম সদস্য হিসেবে যোগ দেয়।',
      sourceName: 'IMF · 2026-12-22',
      sourceUrl: 'https://www.imf.org/en/news/articles/2024/10/21/pr-24387-liechtenstein-principality-of-liechtenstein-becomes-imfs-191st-member',
    ),
    bangladeshLink: PassportField(
      labelEn: 'Bangladesh link',
      labelBn: 'বাংলাদেশের সঙ্গে সম্পর্ক',
      valueEn: 'Bangladesh is a member. IMF programme conditions have '
          'shaped central-bank reform in the edition stories.',
      valueBn: 'বাংলাদেশ সদস্য। সংস্করণের সংবাদে আইএমএফ কর্মসূচির শর্ত '
          'কেন্দ্রীয় ব্যাংক সংস্কারকে প্রভাবিত করেছে।',
      sourceName: 'Bundled editions, institutions sections',
    ),
  ),
  EntityPassport(
    id: 'world-bank',
    nameEn: 'World Bank',
    nameBn: 'বিশ্বব্যাংক',
    kind: 'organisation',
    aliases: ['World Bank', 'বিশ্বব্যাংক', 'World Bank Group', 'IBRD'],
    checkedOn: _checked,
    founded: PassportField(
      labelEn: 'Founded',
      labelBn: 'প্রতিষ্ঠা',
      valueEn: '1944 (Bretton Woods Conference)',
      valueBn: '১৯৪৪ (ব্রেটন উডস সম্মেলন)',
      sourceName: 'Investopedia, IMF, WTO, and World Bank',
      sourceUrl:
          'https://www.investopedia.com/articles/investing/070715/confused-how-imf-world-bank-wto-differ.asp',
    ),
    headquarters: PassportField(
      labelEn: 'Headquarters',
      labelBn: 'সদর দপ্তর',
      valueEn: 'Washington, D.C., USA',
      valueBn: 'ওয়াশিংটন, ডি.সি., যুক্তরাষ্ট্র',
      sourceName: 'Investopedia, IMF, WTO, and World Bank',
      sourceUrl:
          'https://www.investopedia.com/articles/investing/070715/confused-how-imf-world-bank-wto-differ.asp',
    ),
    membersOrRole: PassportField(
      labelEn: 'Members / role',
      labelBn: 'সদস্য / ভূমিকা',
      valueEn: '189 member countries. Development finance: long-term '
          'loans and technical assistance to reduce poverty.',
      valueBn: '১৮৯টি সদস্য দেশ। উন্নয়ন অর্থায়ন: দারিদ্র্য কমাতে '
          'দীর্ঘমেয়াদি ঋণ ও কারিগরি সহায়তা।',
      sourceName: 'Investopedia, IMF, WTO, and World Bank',
      sourceUrl:
          'https://www.investopedia.com/articles/investing/070715/confused-how-imf-world-bank-wto-differ.asp',
    ),
    bangladeshLink: PassportField(
      labelEn: 'Bangladesh link',
      labelBn: 'বাংলাদেশের সঙ্গে সম্পর্ক',
      valueEn: "Bangladesh's largest multilateral development partner, "
          'per the edition stories.',
      valueBn: 'সংস্করণের সংবাদ অনুযায়ী বাংলাদেশের বৃহত্তম বহুপক্ষীয় '
          'উন্নয়ন সহযোগী।',
      sourceName: 'Bundled editions, institutions sections',
    ),
  ),
  EntityPassport(
    id: 'un',
    nameEn: 'United Nations (UN)',
    nameBn: 'জাতিসংঘ',
    kind: 'organisation',
    aliases: ['UN', 'United Nations', 'জাতিসংঘ', 'UNO'],
    checkedOn: _checked,
    founded: PassportField(
      labelEn: 'Founded',
      labelBn: 'প্রতিষ্ঠা',
      valueEn: '24 October 1945 (Charter in force)',
      valueBn: '২৪ অক্টোবর ১৯৪৫ (সনদ কার্যকর)',
      sourceName: 'CrackTarget, International Organisations notes',
      sourceUrl: 'https://cracktarget.com/international-organisations-2/',
    ),
    headquarters: PassportField(
      labelEn: 'Headquarters',
      labelBn: 'সদর দপ্তর',
      valueEn: 'New York, USA',
      valueBn: 'নিউ ইয়র্ক, যুক্তরাষ্ট্র',
      sourceName: 'CrackTarget, International Organisations notes',
      sourceUrl: 'https://cracktarget.com/international-organisations-2/',
    ),
    membersOrRole: PassportField(
      labelEn: 'Members / role',
      labelBn: 'সদস্য / ভূমিকা',
      valueEn: '193 member states. Maintains international peace and '
          'security and promotes cooperation.',
      valueBn: '১৯৩টি সদস্য রাষ্ট্র। আন্তর্জাতিক শান্তি ও নিরাপত্তা রক্ষা '
          'এবং সহযোগিতা বাড়ানো।',
      sourceName: 'CrackTarget, International Organisations notes',
      sourceUrl: 'https://cracktarget.com/international-organisations-2/',
    ),
    bangladeshLink: PassportField(
      labelEn: 'Bangladesh link',
      labelBn: 'বাংলাদেশের সঙ্গে সম্পর্ক',
      valueEn: 'Bangladesh has been in the UN least-developed-country '
          'category since 1975; its graduation runs through the UN '
          'Committee for Development Policy and General Assembly.',
      valueBn: 'বাংলাদেশ ১৯৭৫ সাল থেকে জাতিসংঘের স্বল্পোন্নত দেশের '
          'তালিকায়; উত্তরণ চলে জাতিসংঘের উন্নয়ন নীতি কমিটি ও সাধারণ '
          'পরিষদের মাধ্যমে।',
      sourceName: 'Bundled editions, LDC graduation stories',
    ),
  ),
  EntityPassport(
    id: 'unfccc',
    nameEn: 'UN Framework Convention on Climate Change (UNFCCC)',
    nameBn: 'ইউএনএফসিসিসি',
    kind: 'treaty',
    aliases: [
      'UNFCCC',
      'ইউএনএফসিসিসি',
      'United Nations Framework Convention on Climate Change',
    ],
    checkedOn: _checked,
    founded: PassportField(
      labelEn: 'Founded',
      labelBn: 'প্রতিষ্ঠা',
      valueEn: 'Adopted 1992; entered into force 1994',
      valueBn: 'গৃহীত ১৯৯২; কার্যকর ১৯৯৪',
      sourceName: 'Bundled editions, topic GK (COP stories); '
          'CareerPower, International Organizations and their Headquarters',
      sourceUrl:
          'https://www.careerpower.in/international-organizations-and-their-headquarters.html',
    ),
    headquarters: PassportField(
      labelEn: 'Headquarters',
      labelBn: 'সদর দপ্তর',
      valueEn: 'Bonn, Germany (secretariat)',
      valueBn: 'বন, জার্মানি (সচিবালয়)',
      sourceName:
          'CareerPower, International Organizations and their Headquarters',
      sourceUrl:
          'https://www.careerpower.in/international-organizations-and-their-headquarters.html',
    ),
    membersOrRole: PassportField(
      labelEn: 'Objective',
      labelBn: 'উদ্দেশ্য',
      valueEn: 'Stabilise greenhouse gas concentrations to prevent dangerous human interference with the climate system.',
      valueBn: 'জলবায়ু ব্যবস্থায় বিপজ্জনক মানবসৃষ্ট হস্তক্ষেপ ঠেকাতে গ্রিনহাউস গ্যাসের ঘনত্ব স্থিতিশীল করা।',
      sourceName: 'UNFCCC · Article 2 · 2026-12-22',
      sourceUrl: 'https://unfccc.int/resource/ccsites/seychell/conven/text/art02.htm',
    ),
    bangladeshLink: PassportField(
      labelEn: 'Bangladesh link',
      labelBn: 'বাংলাদেশের সঙ্গে সম্পর্ক',
      valueEn: 'Bangladesh is a party to the Convention and the Paris '
          'Agreement; its NDC 3.0 pledge was presented at COP31 in '
          'the edition stories.',
      valueBn: 'বাংলাদেশ কনভেনশন ও প্যারিস চুক্তির পক্ষ; সংস্করণের '
          'সংবাদে COP31-এ এর NDC ৩.০ অঙ্গীকার তুলে ধরা হয়েছে।',
      sourceName: 'Bundled editions, COP31 stories',
    ),
  ),
  EntityPassport(
    id: 'who',
    nameEn: 'World Health Organization (WHO)',
    nameBn: 'বিশ্ব স্বাস্থ্য সংস্থা',
    kind: 'organisation',
    aliases: ['WHO', 'World Health Organization', 'বিশ্ব স্বাস্থ্য সংস্থা'],
    checkedOn: _checked,
    founded: PassportField(
      labelEn: 'Founded',
      labelBn: 'প্রতিষ্ঠা',
      valueEn: '7 April 1948',
      valueBn: '৭ এপ্রিল ১৯৪৮',
      sourceName: 'Parcham Classes, Important International Organizations',
      sourceUrl:
          'https://parchamclasses.in/govt-exam-update/important-international-organizations-headquarters-un-bodies-imf-world-bank-wto-brics-sco-asean-headquarters-heads-and-m',
    ),
    headquarters: PassportField(
      labelEn: 'Headquarters',
      labelBn: 'সদর দপ্তর',
      valueEn: 'Geneva, Switzerland',
      valueBn: 'জেনেভা, সুইজারল্যান্ড',
      sourceName: 'Parcham Classes, Important International Organizations',
      sourceUrl:
          'https://parchamclasses.in/govt-exam-update/important-international-organizations-headquarters-un-bodies-imf-world-bank-wto-brics-sco-asean-headquarters-heads-and-m',
    ),
    membersOrRole: PassportField(
      labelEn: 'Role',
      labelBn: 'ভূমিকা',
      valueEn: 'Coordinates international health emergency response and promotes universal health coverage.',
      valueBn: 'স্বাস্থ্য জরুরি পরিস্থিতিতে আন্তর্জাতিক সাড়া সমন্বয় করে এবং সর্বজনীন স্বাস্থ্যসেবার প্রসারে কাজ করে।',
      sourceName: 'WHO · 2026-12-22',
      sourceUrl: 'https://www.who.int/about',
    ),
    bangladeshLink: PassportField(
      labelEn: 'Bangladesh link',
      labelBn: 'বাংলাদেশের সঙ্গে সম্পর্ক',
      valueEn: 'WHO issues the global dengue guidance used in '
          "Bangladesh's health reporting in the edition stories.",
      valueBn: 'সংস্করণের সংবাদে বাংলাদেশের স্বাস্থ্য প্রতিবেদনে ব্যবহৃত '
          'বৈশ্বিক ডেঙ্গু নির্দেশনা দেয় WHO।',
      sourceName: 'Bundled editions, institutions sections',
    ),
  ),
  EntityPassport(
    id: 'wto',
    nameEn: 'World Trade Organization (WTO)',
    nameBn: 'বিশ্ব বাণিজ্য সংস্থা',
    kind: 'organisation',
    aliases: ['WTO', 'World Trade Organization', 'বিশ্ব বাণিজ্য সংস্থা'],
    checkedOn: _checked,
    founded: PassportField(
      labelEn: 'Founded',
      labelBn: 'প্রতিষ্ঠা',
      valueEn: '1 January 1995 (replaced GATT)',
      valueBn: '১ জানুয়ারি ১৯৯৫ (GATT-এর স্থলাভিষিক্ত)',
      sourceName: 'CrackTarget, International Organisations notes',
      sourceUrl: 'https://cracktarget.com/international-organisations-2/',
    ),
    headquarters: PassportField(
      labelEn: 'Headquarters',
      labelBn: 'সদর দপ্তর',
      valueEn: 'Geneva, Switzerland',
      valueBn: 'জেনেভা, সুইজারল্যান্ড',
      sourceName: 'CrackTarget, International Organisations notes',
      sourceUrl: 'https://cracktarget.com/international-organisations-2/',
    ),
    membersOrRole: PassportField(
      labelEn: 'Members / role',
      labelBn: 'সদস্য / ভূমিকা',
      valueEn: '166 members. Makes and enforces trade rules and settles '
          'trade disputes between members.',
      valueBn: '১৬৬টি সদস্য। বাণিজ্য নিয়ম তৈরি ও প্রয়োগ করে এবং সদস্যদের '
          'মধ্যে বাণিজ্য বিরোধ নিষ্পত্তি করে।',
      sourceName: 'CrackTarget, International Organisations notes',
      sourceUrl: 'https://cracktarget.com/international-organisations-2/',
    ),
    bangladeshLink: PassportField(
      labelEn: 'Bangladesh link',
      labelBn: 'বাংলাদেশের সঙ্গে সম্পর্ক',
      valueEn: 'Bangladesh has been a WTO member since 1995, per the '
          'edition stories.',
      valueBn: 'সংস্করণের সংবাদ অনুযায়ী বাংলাদেশ ১৯৯৫ সাল থেকে WTO-র '
          'সদস্য।',
      sourceName: 'Bundled editions, topic GK',
    ),
  ),
  EntityPassport(
    id: 'icj',
    nameEn: 'International Court of Justice (ICJ)',
    nameBn: 'আন্তর্জাতিক আদালত',
    kind: 'organisation',
    aliases: [
      'ICJ',
      'International Court of Justice',
      'আন্তর্জাতিক আদালত',
    ],
    checkedOn: _checked,
    founded: PassportField(
      labelEn: 'Founded',
      labelBn: 'প্রতিষ্ঠা',
      valueEn: '1945',
      valueBn: '১৯৪৫',
      sourceName:
          'CareerPower, International Organizations and their Headquarters',
      sourceUrl:
          'https://www.careerpower.in/international-organizations-and-their-headquarters.html',
    ),
    headquarters: PassportField(
      labelEn: 'Headquarters',
      labelBn: 'সদর দপ্তর',
      valueEn: 'The Hague, Netherlands',
      valueBn: 'হেগ, নেদারল্যান্ডস',
      sourceName:
          'CareerPower, International Organizations and their Headquarters',
      sourceUrl:
          'https://www.careerpower.in/international-organizations-and-their-headquarters.html',
    ),
    membersOrRole: PassportField(
      labelEn: 'Bench',
      labelBn: 'বিচারক',
      valueEn: 'The UN General Assembly and Security Council elect 15 judges for nine-year terms.',
      valueBn: 'জাতিসংঘের সাধারণ পরিষদ ও নিরাপত্তা পরিষদ ৯ বছরের জন্য ১৫ জন বিচারক নির্বাচন করে।',
      sourceName: 'ICJ · The Court at a glance · 2026-12-22',
      sourceUrl: 'https://api.icj-cij.org/sites/default/files/documents/the-court-at-a-glance-en.pdf#page=5',
    ),
    bangladeshLink: PassportField(
      labelEn: 'Bangladesh link',
      labelBn: 'বাংলাদেশের সঙ্গে সম্পর্ক',
      valueEn: 'Bangladesh took part in the December 2024 hearings on the climate obligations of states.',
      valueBn: 'রাষ্ট্রের জলবায়ু সংক্রান্ত দায় নিয়ে ২০২৪ সালের ডিসেম্বরের শুনানিতে বাংলাদেশ অংশ নেয়।',
      sourceName: 'ICJ · 2024/81 · 2026-12-22',
      sourceUrl: 'https://api.icj-cij.org/sites/default/files/case-related/187/187-20241213-pre-01-00-en.pdf#page=1',
    ),
  ),
  EntityPassport(
    id: 'adb',
    nameEn: 'Asian Development Bank (ADB)',
    nameBn: 'এশীয় উন্নয়ন ব্যাংক',
    kind: 'organisation',
    aliases: ['ADB', 'Asian Development Bank', 'এশীয় উন্নয়ন ব্যাংক'],
    checkedOn: _checked,
    founded: PassportField(
      labelEn: 'Founded',
      labelBn: 'প্রতিষ্ঠা',
      valueEn: '1966',
      valueBn: '১৯৬৬',
      sourceName: 'GK Now, List of International Organisations',
      sourceUrl:
          'https://gknow.in/list-of-international-organisations-and-their-headquarters-pdf/?amp=1',
    ),
    headquarters: PassportField(
      labelEn: 'Headquarters',
      labelBn: 'সদর দপ্তর',
      valueEn: 'Mandaluyong, Metro Manila, Philippines',
      valueBn: 'মান্দালুয়ং, মেট্রো ম্যানিলা, ফিলিপাইন',
      sourceName: 'GK Now, List of International Organisations',
      sourceUrl:
          'https://gknow.in/list-of-international-organisations-and-their-headquarters-pdf/?amp=1',
    ),
    membersOrRole: PassportField(
      labelEn: 'Members',
      labelBn: 'সদস্য',
      valueEn: '69 members, including 50 from the region, according to ADB.',
      valueBn: 'এডিবির তথ্য অনুযায়ী ৬৯ সদস্যের মধ্যে ৫০টি এই অঞ্চলের।',
      sourceName: 'Asian Development Bank · 2026-12-22',
      sourceUrl: 'https://www.adb.org/about/how-were-organized',
    ),
    bangladeshLink: PassportField(
      labelEn: 'Bangladesh link',
      labelBn: 'বাংলাদেশের সঙ্গে সম্পর্ক',
      valueEn: 'A large lender to Bangladesh, per the edition stories.',
      valueBn: 'সংস্করণের সংবাদ অনুযায়ী বাংলাদেশের বড় ঋণদাতা।',
      sourceName: 'Bundled editions, institutions sections',
    ),
  ),
  EntityPassport(
    id: 'bangladesh-bank',
    nameEn: 'Bangladesh Bank',
    nameBn: 'বাংলাদেশ ব্যাংক',
    kind: 'organisation',
    aliases: ['Bangladesh Bank', 'বাংলাদেশ ব্যাংক', 'BB'],
    checkedOn: _checked,
    founded: PassportField(
      labelEn: 'Founded',
      labelBn: 'প্রতিষ্ঠা',
      valueEn: '16 December 1971 (effective; Bangladesh Bank Order, 1972)',
      valueBn: '১৬ ডিসেম্বর ১৯৭১ (কার্যকর; বাংলাদেশ ব্যাংক আদেশ, ১৯৭২)',
      sourceName: 'Banglapedia, Bangladesh Bank',
      sourceUrl: 'https://en.banglapedia.org/index.php?title=Bangladesh_Bank',
    ),
    headquarters: PassportField(
      labelEn: 'Headquarters',
      labelBn: 'সদর দপ্তর',
      valueEn: 'Motijheel, Dhaka',
      valueBn: 'মতিঝিল, ঢাকা',
      sourceName: 'Banglapedia, Bangladesh Bank',
      sourceUrl: 'https://en.banglapedia.org/index.php?title=Bangladesh_Bank',
    ),
    membersOrRole: PassportField(
      labelEn: 'Members / role',
      labelBn: 'সদস্য / ভূমিকা',
      valueEn: 'Central bank of Bangladesh; regulates the monetary and '
          'financial system.',
      valueBn: 'বাংলাদেশের কেন্দ্রীয় ব্যাংক; আর্থিক ও ব্যাংক ব্যবস্থা '
          'নিয়ন্ত্রণ করে।',
      sourceName: 'Banglapedia, Bangladesh Bank',
      sourceUrl: 'https://en.banglapedia.org/index.php?title=Bangladesh_Bank',
    ),
    bangladeshLink: PassportField(
      labelEn: 'Bangladesh link',
      labelBn: 'বাংলাদেশের সঙ্গে সম্পর্ক',
      valueEn: "It is Bangladesh's own central bank and monetary authority.",
      valueBn: 'এটি বাংলাদেশের নিজের কেন্দ্রীয় ব্যাংক ও আর্থিক কর্তৃপক্ষ।',
      sourceName: 'Banglapedia, Bangladesh Bank',
      sourceUrl: 'https://en.banglapedia.org/index.php?title=Bangladesh_Bank',
    ),
  ),
  EntityPassport(
    id: 'bpsc',
    nameEn: 'Bangladesh Public Service Commission (BPSC)',
    nameBn: 'বিপিএসসি',
    kind: 'organisation',
    aliases: [
      'BPSC',
      'Bangladesh Public Service Commission',
      'বিপিএসসি',
      'বাংলাদেশ সরকারী কর্ম কমিশন',
    ],
    checkedOn: _checked,
    founded: PassportField(
      labelEn: 'Founded',
      labelBn: 'প্রতিষ্ঠা',
      valueEn: '1972 (Constitution of Bangladesh, Section 137)',
      valueBn: '১৯৭২ (বাংলাদেশের সংবিধান, ধারা ১৩৭)',
      sourceName: 'Wikipedia, Bangladesh Public Service Commission',
      sourceUrl:
          'https://en.m.wikipedia.org/wiki/Bangladesh_Public_Service_Commission',
    ),
    headquarters: PassportField(
      labelEn: 'Headquarters',
      labelBn: 'সদর দপ্তর',
      valueEn: 'Agargaon, Dhaka',
      valueBn: 'আগারগাঁও, ঢাকা',
      sourceName: 'Wikipedia, Bangladesh Public Service Commission',
      sourceUrl:
          'https://en.m.wikipedia.org/wiki/Bangladesh_Public_Service_Commission',
    ),
    membersOrRole: PassportField(
      labelEn: 'Members / role',
      labelBn: 'সদস্য / ভূমিকা',
      valueEn: 'Quasi-judicial constitutional body; recruits civil '
          'servants and runs the BCS examinations.',
      valueBn: 'আধা-বিচারিক সাংবিধানিক সংস্থা; সরকারি কর্মচারী নিয়োগ '
          'দেয় এবং বিসিএস পরীক্ষা পরিচালনা করে।',
      sourceName: 'Wikipedia, Bangladesh Public Service Commission',
      sourceUrl:
          'https://en.m.wikipedia.org/wiki/Bangladesh_Public_Service_Commission',
    ),
    bangladeshLink: PassportField(
      labelEn: 'Bangladesh link',
      labelBn: 'বাংলাদেশের সঙ্গে সম্পর্ক',
      valueEn: 'It runs the BCS examinations this app prepares for.',
      valueBn: 'এই অ্যাপ যে বিসিএস পরীক্ষার প্রস্তুতি দেয়, সেটি এই '
          'কমিশনই পরিচালনা করে।',
      sourceName: 'Bundled editions, institutions sections',
    ),
  ),
  EntityPassport(
    id: 'bgmea',
    nameEn: 'Bangladesh Garment Manufacturers and Exporters Association (BGMEA)',
    nameBn: 'বিজিএমইএ',
    kind: 'organisation',
    aliases: [
      'BGMEA',
      'বিজিএমইএ',
      'Bangladesh Garment Manufacturers and Exporters Association',
    ],
    checkedOn: _checked,
    founded: PassportField(
      labelEn: 'Start year reported by BGMEA',
      labelBn: 'বিজিএমইএর নিজস্ব তথ্যে শুরুর বছর',
      valueEn: '1983, according to the association.',
      valueBn: 'সংস্থার নিজস্ব বিবরণ অনুযায়ী ১৯৮৩।',
      sourceName: 'BGMEA · At a glance · 2026-12-22',
      sourceUrl: 'https://www.bgmea.com.bd/index.php/page/aboutus',
    ),
    headquarters: PassportField(
      labelEn: 'Headquarters',
      labelBn: 'সদর দপ্তর',
      valueEn: 'Dhaka (BGMEA Complex)',
      valueBn: 'ঢাকা (বিজিএমইএ কমপ্লেক্স)',
      sourceName: 'Wikipedia, Bangladesh Garment Manufacturers and '
          'Exporters Association',
      sourceUrl:
          'https://en.wikipedia.org/wiki/Bangladesh_Garment_Manufacturers_and_Exporters_Association',
    ),
    membersOrRole: PassportField(
      labelEn: 'Members / role',
      labelBn: 'সদস্য / ভূমিকা',
      valueEn: 'Trade association of export-oriented garment '
          'manufacturers and exporters.',
      valueBn: 'রপ্তানিমুখী পোশাক প্রস্তুতকারক ও রপ্তানিকারকদের বাণিজ্য '
          'সংগঠন।',
      sourceName: 'Banglapedia, Bangladesh Garment Manufacturers and '
          'Exporters Association',
      sourceUrl:
          'https://en.banglapedia.org/index.php/Bangladesh_Garment_Manufacturers_and_Exporters_Association',
    ),
    bangladeshLink: PassportField(
      labelEn: 'Bangladesh link',
      labelBn: 'বাংলাদেশের সঙ্গে সম্পর্ক',
      valueEn: 'Represents the exporters behind about 80% of '
          "Bangladesh's exports, per the edition stories.",
      valueBn: 'সংস্করণের সংবাদ অনুযায়ী বাংলাদেশের রপ্তানির প্রায় ৮০ '
          'শতাংশের পেছনের রপ্তানিকারকদের প্রতিনিধিত্ব করে।',
      sourceName: 'Bundled editions, institutions sections',
    ),
  ),
  EntityPassport(
    id: 'bbs',
    nameEn: 'Bangladesh Bureau of Statistics (BBS)',
    nameBn: 'বাংলাদেশ পরিসংখ্যান ব্যুরো',
    kind: 'organisation',
    aliases: [
      'BBS',
      'Bangladesh Bureau of Statistics',
      'বাংলাদেশ পরিসংখ্যান ব্যুরো',
      'বিবিএস',
    ],
    checkedOn: _checked,
    founded: PassportField(
      labelEn: 'Founded',
      labelBn: 'প্রতিষ্ঠা',
      valueEn: '26 August 1974',
      valueBn: '২৬ আগস্ট ১৯৭৪',
      sourceName: 'Wikipedia, Bangladesh Bureau of Statistics',
      sourceUrl:
          'https://en.wikipedia.org/wiki/Bangladesh_Bureau_of_Statistics',
    ),
    headquarters: PassportField(
      labelEn: 'Headquarters',
      labelBn: 'সদর দপ্তর',
      valueEn: 'Agargaon, Dhaka',
      valueBn: 'আগারগাঁও, ঢাকা',
      sourceName: 'Wikipedia, Bangladesh Bureau of Statistics',
      sourceUrl:
          'https://en.wikipedia.org/wiki/Bangladesh_Bureau_of_Statistics',
    ),
    membersOrRole: PassportField(
      labelEn: 'Members / role',
      labelBn: 'সদস্য / ভূমিকা',
      valueEn: "Bangladesh's central official body for collecting and "
          'publishing statistics on demographics and the economy.',
      valueBn: 'জনসংখ্যা ও অর্থনীতির পরিসংখ্যান সংগ্রহ ও প্রকাশের '
          'বাংলাদেশের কেন্দ্রীয় সরকারি সংস্থা।',
      sourceName: 'Wikipedia, Bangladesh Bureau of Statistics',
      sourceUrl:
          'https://en.wikipedia.org/wiki/Bangladesh_Bureau_of_Statistics',
    ),
    bangladeshLink: PassportField(
      labelEn: 'Bangladesh link',
      labelBn: 'বাংলাদেশের সঙ্গে সম্পর্ক',
      valueEn: 'Publishes the official statistics used across the '
          'edition stories.',
      valueBn: 'সংস্করণের সংবাদে ব্যবহৃত সরকারি পরিসংখ্যান প্রকাশ করে।',
      sourceName: 'Bundled editions, institutions sections',
    ),
  ),
  EntityPassport(
    id: 'ugc',
    nameEn: 'University Grants Commission (UGC)',
    nameBn: 'ইউজিসি',
    kind: 'organisation',
    aliases: [
      'UGC',
      'University Grants Commission',
      'ইউজিসি',
      'বিশ্ববিদ্যালয় মঞ্জুরি কমিশন',
    ],
    checkedOn: _checked,
    founded: PassportField(
      labelEn: 'Founded',
      labelBn: 'প্রতিষ্ঠা',
      valueEn: '1973 (President\u2019s Order No. 10)',
      valueBn: '১৯৭৩ (রাষ্ট্রপতির আদেশ নং ১০)',
      sourceName: 'Bundled editions, topic GK',
    ),
    headquarters: PassportField(
      labelEn: 'Office',
      labelBn: 'কার্যালয়',
      valueEn: 'UGC Bhaban, Agargaon, Dhaka 1207',
      valueBn: 'ইউজিসি ভবন, আগারগাঁও, ঢাকা ১২০৭',
      sourceName: 'UGC Bangladesh · 2026-12-22',
      sourceUrl: 'https://upms.ugc.gov.bd/sobuj-pata',
    ),
    membersOrRole: PassportField(
      labelEn: 'Members / role',
      labelBn: 'সদস্য / ভূমিকা',
      valueEn: 'Statutory apex body for higher education in Bangladesh.',
      valueBn: 'বাংলাদেশে উচ্চশিক্ষার সর্বোচ্চ সংবিধিবদ্ধ সংস্থা।',
      sourceName: 'Bundled editions, institutions sections',
    ),
    bangladeshLink: PassportField(
      labelEn: 'Bangladesh link',
      labelBn: 'বাংলাদেশের সঙ্গে সম্পর্ক',
      valueEn: 'Oversees higher education in Bangladesh; appears in the '
          'edition stories.',
      valueBn: 'বাংলাদেশের উচ্চশিক্ষা তত্ত্বাবধান করে; সংস্করণের সংবাদে '
          'এসেছে।',
      sourceName: 'Bundled editions, institutions sections',
    ),
  ),
  EntityPassport(
    id: 'nbr',
    nameEn: 'National Board of Revenue (NBR)',
    nameBn: 'জাতীয় রাজস্ব বোর্ড',
    kind: 'organisation',
    aliases: [
      'NBR',
      'National Board of Revenue',
      'জাতীয় রাজস্ব বোর্ড',
      'এনবিআর',
    ],
    checkedOn: _checked,
    founded: PassportField(
      labelEn: 'Founded',
      labelBn: 'প্রতিষ্ঠা',
      valueEn: '1972 (President\u2019s Order 76)',
      valueBn: '১৯৭২ (রাষ্ট্রপতির আদেশ ৭৬)',
      sourceName: 'Bundled editions, topic GK',
    ),
    headquarters: PassportField(
      labelEn: 'Contact address',
      labelBn: 'যোগাযোগের ঠিকানা',
      valueEn: 'Plot F 1/A, Agargaon, Sher-e-Bangla Nagar, Dhaka 1207',
      valueBn: 'প্লট এফ ১/এ, আগারগাঁও, শেরেবাংলা নগর, ঢাকা ১২০৭',
      sourceName: 'National Board of Revenue · 2026-12-22',
      sourceUrl: 'https://nbr.gov.bd/about-us/nbr-officers-list/index.php',
    ),
    membersOrRole: PassportField(
      labelEn: 'Members / role',
      labelBn: 'সদস্য / ভূমিকা',
      valueEn: "Bangladesh's apex revenue authority: VAT, customs "
          'duty, excise and income tax.',
      valueBn: 'বাংলাদেশের শীর্ষ রাজস্ব সংস্থা: ভ্যাট, কাস্টমস শুল্ক, '
          'আবগারি শুল্ক ও আয়কর।',
      sourceName: 'Bundled editions, topic GK',
    ),
    bangladeshLink: PassportField(
      labelEn: 'Bangladesh link',
      labelBn: 'বাংলাদেশের সঙ্গে সম্পর্ক',
      valueEn: 'Collects the revenue reported in the edition stories.',
      valueBn: 'সংস্করণের সংবাদে উল্লেখিত রাজস্ব আদায় করে।',
      sourceName: 'Bundled editions, institutions sections',
    ),
  ),
  EntityPassport(
    id: 'dse',
    nameEn: 'Dhaka Stock Exchange (DSE)',
    nameBn: 'ঢাকা স্টক এক্সচেঞ্জ',
    kind: 'organisation',
    aliases: [
      'DSE',
      'Dhaka Stock Exchange',
      'ঢাকা স্টক এক্সচেঞ্জ',
      'ঢাকা শেয়ারবাজার',
    ],
    checkedOn: _checked,
    founded: PassportField(
      labelEn: 'Founded',
      labelBn: 'প্রতিষ্ঠা',
      valueEn: '1954',
      valueBn: '১৯৫৪',
      sourceName: 'Bundled editions, institutions sections',
    ),
    headquarters: PassportField(
      labelEn: 'Contact address',
      labelBn: 'যোগাযোগের ঠিকানা',
      valueEn: 'DSE Tower, Plot 46, Road 21, Nikunja-2, Dhaka 1229',
      valueBn: 'ডিএসই টাওয়ার, প্লট ৪৬, রোড ২১, নিকুঞ্জ-২, ঢাকা ১২২৯',
      sourceName: 'Dhaka Stock Exchange · 2026-12-22',
      sourceUrl: 'https://www.dse.com.bd/contact',
    ),
    membersOrRole: PassportField(
      labelEn: 'Members / role',
      labelBn: 'সদস্য / ভূমিকা',
      valueEn: "Bangladesh's main stock exchange.",
      valueBn: 'বাংলাদেশের প্রধান শেয়ারবাজার।',
      sourceName: 'Bundled editions, institutions sections',
    ),
    bangladeshLink: PassportField(
      labelEn: 'Bangladesh link',
      labelBn: 'বাংলাদেশের সঙ্গে সম্পর্ক',
      valueEn: "Bangladesh's main share market, reported in the edition "
          'stories.',
      valueBn: 'সংস্করণের সংবাদে উল্লেখিত বাংলাদেশের প্রধান শেয়ারবাজার।',
      sourceName: 'Bundled editions, institutions sections',
    ),
  ),
];

/// Finds the passport for an institution name as it appears in the
/// editions (Bengali or English, any alias). Returns null when no
/// card exists — the caller then shows no link, never a dead one.
EntityPassport? findPassport(String name) {
  final needle = name.trim().toLowerCase();
  if (needle.isEmpty) return null;
  for (final p in allEntityPassports) {
    if (p.nameEn.toLowerCase() == needle ||
        p.nameBn.toLowerCase() == needle) {
      return p;
    }
    for (final alias in p.aliases) {
      if (alias.toLowerCase() == needle) return p;
    }
  }
  return null;
}

/// Total unverified fields across all built passports.
int get totalUnverifiedPassportFields => allEntityPassports.fold<int>(
      0,
      (n, p) => n + p.unverifiedFields.length,
    );

/// Entities that appear in the institutions sections but got NO
/// passport in this delivery, and why. Kept explicit so the next
/// builder can pick them up instead of silently dropping them.
const List<Map<String, String>> passportsNotBuilt = [
  {
    'entity': 'Dhaka University (ঢাকা বিশ্ববিদ্যালয়)',
    'why': 'Founded 1921 is widely stated but the only source found '
        'in the check was a social-media list post, too weak to '
        'verify from. Needs a Banglapedia / university source.',
  },
  {
    'entity': 'International Development Association (IDA)',
    'why': 'Founded 1960 / HQ Washington D.C. is standard GK but was '
        'not web-checked in this pass; the editions carry no year.',
  },
];


List<EntityPassport> relatedPassports(ref.ReferenceIndex index) {
  final ids = index.matched.map((t) => t['entity']).toSet();
  if (index.matched.any((t) => t['id'] == 'finance')) {
    ids.addAll(['world-bank', 'imf']);
  }
  return [
    for (final p in allEntityPassports)
      if (ids.contains(p.id) ||
          [p.nameEn, p.nameBn, ...p.aliases].where((s) => s.trim().length > 1).any(index.mentions))
        p,
  ];
}
