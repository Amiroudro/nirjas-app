/// Remote UI config (2026-11-26 §5): the Home layout, featured story/
/// word, banners, topics, texts and palette tokens can change from a
/// small JSON file on GitHub Pages without a new APK. No new screen,
/// section type, logic or colour can arrive this way — only pointers
/// to content already in a bundled/downloaded edition and allowlisted
/// tokens/texts. Fetch mirrors [AppUpdateService]: injectable fetcher,
/// 15s connect / 20s total, parse never throws, silent failure.
///
/// Fallback chain (in [AppState.loadUiConfig]): fresh validated
/// network copy → last-good cached copy → bundled asset
/// `assets/ui-config.json` → [UiConfig.defaults]. Invalid never
/// overwrites good.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// The fetch function, injectable so tests can use a fake instead of
/// the real network. Same pattern as AppUpdateService.
typedef UiConfigFetcher = Future<String> Function(Uri url);

/// One announcement/banner. Dates are YYYY-MM-DD; an unparseable date
/// means no constraint. Action targets are restricted at render time.
class UiAnnouncement {
  final String id;
  final bool enabled;
  final String style; // info | exam | update
  final String titleBn;
  final String titleEn;
  final String bodyBn;
  final String bodyEn;
  final String actionType; // none | url | story | screen
  final String actionTarget;
  final String actionLabelBn;
  final String actionLabelEn;
  final bool dismissible;
  final String? validFrom;
  final String? validUntil;

  const UiAnnouncement({
    required this.id,
    this.enabled = true,
    this.style = 'info',
    this.titleBn = '',
    this.titleEn = '',
    this.bodyBn = '',
    this.bodyEn = '',
    this.actionType = 'none',
    this.actionTarget = '',
    this.actionLabelBn = '',
    this.actionLabelEn = '',
    this.dismissible = true,
    this.validFrom,
    this.validUntil,
  });

  String title(String lang) => lang == 'en'
      ? (titleEn.isNotEmpty ? titleEn : titleBn)
      : (titleBn.isNotEmpty ? titleBn : titleEn);

  String body(String lang) => lang == 'en'
      ? (bodyEn.isNotEmpty ? bodyEn : bodyBn)
      : (bodyBn.isNotEmpty ? bodyEn : bodyEn);

  String actionLabel(String lang) => lang == 'en'
      ? (actionLabelEn.isNotEmpty ? actionLabelEn : actionLabelBn)
      : (actionLabelBn.isNotEmpty ? actionLabelBn : actionLabelEn);

  /// True when the announcement is inside its validity window (or
  /// has no window at all). Unparseable dates impose no constraint.
  bool get isInWindow {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final from = validFrom == null ? null : DateTime.tryParse(validFrom!);
    final until = validUntil == null ? null : DateTime.tryParse(validUntil!);
    if (from != null && today.isBefore(DateTime(from.year, from.month, from.day))) {
      return false;
    }
    if (until != null && today.isAfter(DateTime(until.year, until.month, until.day))) {
      return false;
    }
    return true;
  }

  factory UiAnnouncement.fromJson(Map<String, dynamic> json) {
    String s(dynamic v) => v is String ? v : '';
    Map<String, dynamic>? action;
    final rawAction = json['action'];
    if (rawAction is Map<String, dynamic>) {
      action = rawAction;
    } else if (rawAction is Map) {
      action = Map<String, dynamic>.from(rawAction);
    }
    String target = '';
    if (action != null) {
      final t = action['target'];
      if (t is String) {
        target = t;
      } else if (t is Map) {
        // story target: {edition_date, story_id}
        final ed = t['edition_date'];
        final sid = t['story_id'];
        if (ed is String && sid is String) target = '$ed:$sid';
      }
    }
    final style = s(json['style']);
    return UiAnnouncement(
      id: s(json['id']),
      enabled: json['enabled'] is bool ? json['enabled'] as bool : true,
      style: style == 'exam' || style == 'update' ? style : 'info',
      titleBn: s(json['title_bn']),
      titleEn: s(json['title_en']),
      bodyBn: s(json['body_bn']),
      bodyEn: s(json['body_en']),
      actionType: const ['none', 'url', 'story', 'screen']
              .contains(s(action?['type']))
          ? s(action?['type'])
          : 'none',
      actionTarget: target,
      actionLabelBn: s(action?['label_bn']),
      actionLabelEn: s(action?['label_en']),
      dismissible:
          json['dismissible'] is bool ? json['dismissible'] as bool : true,
      validFrom: json['valid_from'] is String ? json['valid_from'] as String : null,
      validUntil:
          json['valid_until'] is String ? json['valid_until'] as String : null,
    );
  }
}

/// The parsed remote config. All fields optional except the version
/// gates; any invalid value falls back to its default, never crashes.
class UiConfig {
  static const int schemaVersion = 1;
  static const int currentVersionCode = 2016;

  /// Home section ids, in render order. `masthead` is always first
  /// and `story_list` always last regardless of the list.
  static const List<String> knownSections = [
    'masthead',
    'search',
    'hero',
    'study_cards',
    'vocab_of_day',
    'quiz_of_day',
    'featured_topics',
    'section_index',
    'story_list',
  ];

  /// Allowlisted text keys (from lib/data/strings.dart). `appName`
  /// is deliberately NOT allowlisted.
  static const List<String> allowedTextKeys = [
    'greetingMorning',
    'greetingDay',
    'greetingEvening',
    'todaysEdition',
    'searchHint',
    'english',
    'quiz',
    'practiceQuiz',
    'editionQuiz',
    'all',
    'stories',
    'words',
    'phrases',
    'mcqs',
  ];

  /// Screens an announcement action may open (existing routes only).
  static const List<String> allowedScreens = [
    'home',
    'currentAffairs',
    'editorial',
    'library',
    'profile',
    'english',
    'quiz',
    'search',
  ];

  final int configVersion;
  final String updatedAt;
  final List<String> homeSections;
  final String? featuredEditionDate;
  final String? featuredStoryId;
  final List<UiAnnouncement> announcements;
  final List<String> featuredTopics;
  final String? vocabEditionDate;
  final String? vocabHeadword;
  final bool quizOfDayEnabled;
  final String quizOfDayMode; // edition | practice
  final String quizTitleBn;
  final String quizTitleEn;
  final String quizSubtitleBn;
  final String quizSubtitleEn;
  final Map<String, String> textsBn;
  final Map<String, String> textsEn;
  final String primaryToken; // teal | tealLight (forest kept as alias)
  final String accentToken; // pinkText | pinkLight | teal | tealLight
  final String surfaceToken; // oat | oatSoft
  final String heroAccentToken;

  /// UI Directions §5 (Today's mission), all optional. When a field
  /// is absent the getters below fall back to the existing featured
  /// story / vocab of the day / quiz of the day, so an old config
  /// behaves exactly as before.
  /// * [missionBriefingEditionDate]/[missionBriefingStoryId] — the
  ///   "read one briefing" story.
  /// * [missionConnectionEditionDate]/[missionConnectionStoryId] —
  ///   the "open one connection" story.
  /// * [missionWords] — up to 3 headwords ("learn three words").
  /// * [missionQuestions] — up to 5 MCQ numbers
  ///   ("answer five questions").
  final String? missionBriefingEditionDate;
  final String? missionBriefingStoryId;
  final String? missionConnectionEditionDate;
  final String? missionConnectionStoryId;
  final List<String> missionWords;
  final List<int> missionQuestions;

  const UiConfig({
    this.configVersion = 0,
    this.updatedAt = '',
    this.homeSections = knownSections,
    this.featuredEditionDate,
    this.featuredStoryId,
    this.announcements = const [],
    this.featuredTopics = const [],
    this.vocabEditionDate,
    this.vocabHeadword,
    this.quizOfDayEnabled = false,
    this.quizOfDayMode = 'edition',
    this.quizTitleBn = '',
    this.quizTitleEn = '',
    this.quizSubtitleBn = '',
    this.quizSubtitleEn = '',
    this.textsBn = const {},
    this.textsEn = const {},
    this.primaryToken = 'teal',
    this.accentToken = 'pinkText',
    this.surfaceToken = 'oat',
    this.heroAccentToken = 'pinkText',
    this.missionBriefingEditionDate,
    this.missionBriefingStoryId,
    this.missionConnectionEditionDate,
    this.missionConnectionStoryId,
    this.missionWords = const [],
    this.missionQuestions = const [],
  });

  factory UiConfig.defaults() => const UiConfig();

  /// A config text override for [key] in [lang], or null when the
  /// config does not override it. Empty string means bundled.
  String? textFor(String key, String lang) {
    final map = lang == 'en' ? textsEn : textsBn;
    final v = map[key];
    if (v == null || v.trim().isEmpty) return null;
    return v;
  }

  /// Enabled home sections in order, with unknown ids dropped and
  /// `masthead` pinned first / `story_list` pinned last.
  List<String> get orderedSections {
    final ids = <String>[];
    for (final id in homeSections) {
      if (knownSections.contains(id) && !ids.contains(id)) ids.add(id);
    }
    for (final id in knownSections) {
      if (!ids.contains(id)) ids.add(id);
    }
    ids.remove('masthead');
    ids.remove('story_list');
    return ['masthead', ...ids, 'story_list'];
  }

  bool get hasFeaturedStory =>
      featuredEditionDate != null && featuredStoryId != null;

  bool get hasVocabOfDay =>
      vocabEditionDate != null && vocabHeadword != null;

  /// Mission briefing story: the configured one, else the featured
  /// story. Null pair when neither is configured.
  ({String editionDate, String storyId})? get missionBriefing =>
      missionBriefingEditionDate != null && missionBriefingStoryId != null
          ? (
              editionDate: missionBriefingEditionDate!,
              storyId: missionBriefingStoryId!,
            )
          : hasFeaturedStory
              ? (
                  editionDate: featuredEditionDate!,
                  storyId: featuredStoryId!,
                )
              : null;

  /// Mission connection story: the configured one, else the featured
  /// story (same fallback as the briefing).
  ({String editionDate, String storyId})? get missionConnection =>
      missionConnectionEditionDate != null &&
              missionConnectionStoryId != null
          ? (
              editionDate: missionConnectionEditionDate!,
              storyId: missionConnectionStoryId!,
            )
          : missionBriefing;

  /// Mission words: the configured list (max 3), else the vocab of
  /// the day alone, else empty.
  List<String> get missionWordsResolved => missionWords.isNotEmpty
      ? missionWords
      : (vocabHeadword != null ? [vocabHeadword!] : const []);

  /// Mission questions: the configured MCQ numbers (max 5), else the
  /// first five MCQ numbers of an edition quiz.
  List<int> get missionQuestionsResolved =>
      missionQuestions.isNotEmpty ? missionQuestions : const [1, 2, 3, 4, 5];

  /// Active (enabled, in-window) announcements, max 3.
  List<UiAnnouncement> get activeAnnouncements => announcements
      .where((a) => a.enabled && a.isInWindow)
      .take(3)
      .toList();

  static int _asInt(dynamic v, int fallback) {
    if (v is int) return v;
    if (v is String) return int.tryParse(v) ?? fallback;
    return fallback;
  }

  static String _asStr(dynamic v, String fallback) =>
      v is String ? v : fallback;

  static Map<String, String> _asTextMap(dynamic v) {
    final out = <String, String>{};
    if (v is! Map) return out;
    for (final e in v.entries) {
      final key = e.key.toString();
      if (!allowedTextKeys.contains(key)) continue;
      final value = e.value;
      if (value is String && value.length <= 200) out[key] = value;
    }
    return out;
  }

  /// Parses raw config text. Returns null when the file must be
  /// ignored wholesale (bad JSON, wrong schema version, or a
  /// min_app_version_code above this build). Never throws.
  static UiConfig? parse(String raw) {
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return null;
      final schema = _asInt(json['schema_version'], 0);
      if (schema != schemaVersion) return null;
      final minCode = _asInt(json['min_app_version_code'], currentVersionCode);
      if (minCode > currentVersionCode) return null;

      final sections = <String>[];
      final rawSections = json['home_sections'];
      if (rawSections is List) {
        for (final item in rawSections) {
          if (item is! Map) continue;
          final m = item is Map<String, dynamic>
              ? item
              : Map<String, dynamic>.from(item);
          final id = m['id'];
          final enabled = m['enabled'];
          if (id is String &&
              knownSections.contains(id) &&
              enabled != false) {
            sections.add(id);
          }
        }
      }

      String? featDate;
      String? featId;
      final feat = json['featured_story'];
      if (feat is Map) {
        final m = feat is Map<String, dynamic>
            ? feat
            : Map<String, dynamic>.from(feat);
        if (m['edition_date'] is String && m['story_id'] is String) {
          featDate = m['edition_date'] as String;
          featId = m['story_id'] as String;
        }
      }

      final announcements = <UiAnnouncement>[];
      final rawAnn = json['announcements'];
      if (rawAnn is List) {
        for (final item in rawAnn) {
          if (item is Map<String, dynamic>) {
            announcements.add(UiAnnouncement.fromJson(item));
          } else if (item is Map) {
            announcements.add(
                UiAnnouncement.fromJson(Map<String, dynamic>.from(item)));
          }
        }
      }

      final topics = <String>[];
      const validTopics = [
        'Bangladesh',
        'Economy & Banking',
        'World',
        'Politics',
        'Technology',
        'Jobs & Education',
      ];
      final rawTopics = json['featured_topics'];
      if (rawTopics is List) {
        for (final item in rawTopics) {
          if (item is! Map) continue;
          final m = item is Map<String, dynamic>
              ? item
              : Map<String, dynamic>.from(item);
          final section = m['section'];
          if (section is String && validTopics.contains(section)) {
            topics.add(section);
          }
          if (topics.length >= 6) break;
        }
      }

      String? vocabDate;
      String? vocabWord;
      final vocab = json['vocab_of_the_day'];
      if (vocab is Map) {
        final m = vocab is Map<String, dynamic>
            ? vocab
            : Map<String, dynamic>.from(vocab);
        if (m['edition_date'] is String && m['headword'] is String) {
          vocabDate = m['edition_date'] as String;
          vocabWord = m['headword'] as String;
        }
      }

      bool quizEnabled = false;
      var quizMode = 'edition';
      var quizTitleBn = '';
      var quizTitleEn = '';
      var quizSubBn = '';
      var quizSubEn = '';
      final quiz = json['quiz_of_the_day'];
      if (quiz is Map) {
        final m = quiz is Map<String, dynamic>
            ? quiz
            : Map<String, dynamic>.from(quiz);
        quizEnabled = m['enabled'] == true;
        final mode = m['mode'];
        if (mode == 'practice' || mode == 'edition') quizMode = mode;
        quizTitleBn = _asStr(m['title_bn'], '');
        quizTitleEn = _asStr(m['title_en'], '');
        quizSubBn = _asStr(m['subtitle_bn'], '');
        quizSubEn = _asStr(m['subtitle_en'], '');
        // featured_mcq_no is IGNORED in v1 (no QuizScreen subset
        // parameter exists yet) — deliberately not parsed.
      }

      Map<String, String> textsBn = const {};
      Map<String, String> textsEn = const {};
      final texts = json['texts'];
      if (texts is Map) {
        final m = texts is Map<String, dynamic>
            ? texts
            : Map<String, dynamic>.from(texts);
        textsBn = _asTextMap(m['bn']);
        textsEn = _asTextMap(m['en']);
      }

      String token(dynamic v, List<String> allowed, String fallback) {
        if (v is String && allowed.contains(v)) return v;
        return fallback;
      }

      final colours = json['colours'];
      Map<String, dynamic> colourMap = const {};
      if (colours is Map<String, dynamic>) {
        colourMap = colours;
      } else if (colours is Map) {
        colourMap = Map<String, dynamic>.from(colours);
      }
      // Raw pink / pinkSoft are rejected in text roles (1.94:1 on
      // oat); only the darkened/lightened text tokens are allowed.
      final accent = token(
        colourMap['accent'],
        const [
          'pinkText',
          'pinkLight',
          'teal',
          'tealLight',
          'forest',
          'forestLight',
        ],
        'pinkText',
      );

      // --- Mission (§5): optional `mission` object. Every field is
      // defensive: a wrong shape or a value over the cap is dropped,
      // never crashes, and the getters fall back to featured story /
      // vocab of the day / first five MCQs.
      String? missionBriefDate;
      String? missionBriefId;
      String? missionConnDate;
      String? missionConnId;
      final missionWordList = <String>[];
      final missionQuestionList = <int>[];

      ({String? date, String? id}) storyRef(dynamic raw) {
        if (raw is! Map) return (date: null, id: null);
        final m = raw is Map<String, dynamic>
            ? raw
            : Map<String, dynamic>.from(raw);
        final d = m['edition_date'];
        final s = m['story_id'];
        return (
          date: d is String && d.trim().isNotEmpty ? d : null,
          id: s is String && s.trim().isNotEmpty ? s : null,
        );
      }

      final mission = json['mission'];
      if (mission is Map) {
        final m = mission is Map<String, dynamic>
            ? mission
            : Map<String, dynamic>.from(mission);
        final briefing = storyRef(m['briefing']);
        missionBriefDate = briefing.date;
        missionBriefId = briefing.id;
        final connection = storyRef(m['connection']);
        missionConnDate = connection.date;
        missionConnId = connection.id;
        final rawWords = m['words'];
        if (rawWords is List) {
          for (final item in rawWords) {
            String? w;
            if (item is String) {
              w = item;
            } else if (item is Map) {
              final wm = item is Map<String, dynamic>
                  ? item
                  : Map<String, dynamic>.from(item);
              final h = wm['headword'];
              if (h is String) w = h;
            }
            if (w != null && w.trim().isNotEmpty) missionWordList.add(w.trim());
            if (missionWordList.length >= 3) break;
          }
        }
        final rawQuestions = m['questions'];
        if (rawQuestions is List) {
          for (final item in rawQuestions) {
            int? n;
            if (item is int) {
              n = item;
            } else if (item is String) {
              n = int.tryParse(item);
            } else if (item is Map) {
              final qm = item is Map<String, dynamic>
                  ? item
                  : Map<String, dynamic>.from(item);
              final v = qm['mcq_no'];
              n = v is int ? v : int.tryParse('$v');
            }
            if (n != null && n > 0) missionQuestionList.add(n);
            if (missionQuestionList.length >= 5) break;
          }
        }
      }

      return UiConfig(
        configVersion: _asInt(json['config_version'], 0),
        updatedAt: _asStr(json['updated_at'], ''),
        homeSections: sections.isEmpty ? knownSections : sections,
        featuredEditionDate: featDate,
        featuredStoryId: featId,
        announcements: announcements.take(3).toList(),
        featuredTopics: topics,
        vocabEditionDate: vocabDate,
        vocabHeadword: vocabWord,
        quizOfDayEnabled: quizEnabled,
        quizOfDayMode: quizMode,
        quizTitleBn: quizTitleBn,
        quizTitleEn: quizTitleEn,
        quizSubtitleBn: quizSubBn,
        quizSubtitleEn: quizSubEn,
        textsBn: textsBn,
        textsEn: textsEn,
        primaryToken: token(
          colourMap['primary'],
          const ['teal', 'tealLight', 'forest', 'forestLight'],
          'teal',
        ),
        accentToken: accent,
        surfaceToken: token(
          colourMap['surface'],
          const ['oat', 'oatSoft'],
          'oat',
        ),
        heroAccentToken: token(
          colourMap['hero_accent'],
          const [
            'pinkText',
            'pinkLight',
            'teal',
            'tealLight',
            'forest',
            'forestLight',
          ],
          'pinkText',
        ),
        missionBriefingEditionDate: missionBriefDate,
        missionBriefingStoryId: missionBriefId,
        missionConnectionEditionDate: missionConnDate,
        missionConnectionStoryId: missionConnId,
        missionWords: missionWordList,
        missionQuestions: missionQuestionList,
      );
    } catch (_) {
      return null;
    }
  }
}

class UiConfigService {
  /// The one place the config URL lives: GitHub Pages, next to the
  /// editions feed and version.json.
  static const String configUrl =
      'https://amiroudro.github.io/nirjas-editions/ui-config.json';

  final UiConfigFetcher _fetch;

  /// Tests pass a fake fetcher; production uses the real HttpClient
  /// fetcher.
  const UiConfigService({UiConfigFetcher? fetcher})
      : _fetch = fetcher ?? _httpFetch;

  static Future<String> _httpFetch(Uri url) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(url);
      final response = await request.close().timeout(
            const Duration(seconds: 15),
          );
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('HTTP ${response.statusCode} for $url', uri: url);
      }
      return await response.transform(utf8.decoder).join().timeout(
            const Duration(seconds: 20),
          );
    } finally {
      client.close();
    }
  }

  /// Fetches and parses the remote config. Returns null on any
  /// failure or invalid file (caller falls back to cache/bundled/
  /// defaults). Never throws. A `?v=` cache-buster is appended so a
  /// fresh publish is not hidden by the Pages cache.
  Future<UiConfig?> fetchConfig({int? cacheBuster}) async {
    try {
      var uri = Uri.parse(configUrl);
      if (cacheBuster != null) {
        uri = uri.replace(queryParameters: {'v': '$cacheBuster'});
      }
      final raw = await _fetch(uri).timeout(const Duration(seconds: 20));
      if (raw.length > 16384) return null; // unbounded config rejected
      return UiConfig.parse(raw);
    } catch (_) {
      return null;
    }
  }
}
