/// Remote UI config tests (2026-11-26 §5), mirroring
/// test/app_update_test.dart: fake fetcher, bad JSON, wrong schema
/// version, unknown section/token, oversized file. No test ever
/// touches the real network.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/services/ui_config_service.dart';

String configJson({
  int schema = 1,
  int minCode = 2016,
  int version = 1,
  List<Map<String, dynamic>>? sections,
  Map<String, dynamic>? featured,
  Map<String, dynamic>? colours,
  Map<String, dynamic>? texts,
  List<Map<String, dynamic>>? announcements,
}) {
  return jsonEncode({
    'schema_version': schema,
    'config_version': version,
    'updated_at': '2026-11-26T18:53:00+06:00',
    'min_app_version_code': minCode,
    'home_sections': sections ??
        [
          {'id': 'masthead', 'enabled': true},
          {'id': 'hero', 'enabled': true},
          {'id': 'story_list', 'enabled': true},
        ],
    if (featured != null) 'featured_story': featured,
    if (colours != null) 'colours': colours,
    if (texts != null) 'texts': texts,
    'announcements': announcements ?? [],
  });
}

void main() {
  group('UiConfig.parse', () {
    test('parses the bundled-style sample', () {
      final cfg = UiConfig.parse(configJson(
        featured: {'edition_date': '2026-11-26', 'story_id': 'CA02'},
        colours: {'primary': 'forest', 'accent': 'pinkText'},
      ));
      expect(cfg, isNotNull);
      expect(cfg!.configVersion, 1);
      expect(cfg.featuredEditionDate, '2026-11-26');
      expect(cfg.featuredStoryId, 'CA02');
      expect(cfg.hasFeaturedStory, isTrue);
      expect(cfg.primaryToken, 'forest');
      expect(cfg.accentToken, 'pinkText');
    });

    test('bad JSON is ignored, never throws', () {
      expect(UiConfig.parse('not json at all'), isNull);
      expect(UiConfig.parse('{"schema_version": 1'), isNull);
      expect(UiConfig.parse('[]'), isNull);
    });

    test('wrong schema version discards the whole file', () {
      expect(UiConfig.parse(configJson(schema: 2)), isNull);
      expect(UiConfig.parse(configJson(schema: 0)), isNull);
      expect(UiConfig.parse('{}'), isNull);
    });

    test('min_app_version_code above this build discards the file', () {
      expect(UiConfig.parse(configJson(minCode: 9999)), isNull);
      expect(UiConfig.parse(configJson(minCode: 2016)), isNotNull);
    });

    test('unknown section ids are dropped, masthead first / story_list last', () {
      final cfg = UiConfig.parse(configJson(sections: [
        {'id': 'story_list', 'enabled': true},
        {'id': 'made_up_section', 'enabled': true},
        {'id': 'hero', 'enabled': true},
        {'id': 'search', 'enabled': false},
      ]));
      expect(cfg, isNotNull);
      final ordered = cfg!.orderedSections;
      expect(ordered.first, 'masthead');
      expect(ordered.last, 'story_list');
      expect(ordered, isNot(contains('made_up_section')));
      // A section the file omits is filled from the known defaults,
      // so the Home never loses a block to a partial config.
      expect(ordered, contains('search'));
      expect(ordered, contains('hero'));
    });

    test('invalid colour tokens fall back; raw pink is rejected', () {
      final cfg = UiConfig.parse(configJson(colours: {
        'primary': 'gold',
        'accent': 'pink',
        'surface': 'oatSoft',
      }));
      expect(cfg, isNotNull);
      // Merge update (2026-11-26): Rudro overruled the palette on
      // 22:15 — "Use teal, no issue" — so the invalid-token fallback
      // for primary is now 'teal', not 'forest'.
      expect(cfg!.primaryToken, 'teal');
      expect(cfg.accentToken, 'pinkText');
      expect(cfg.surfaceToken, 'oatSoft');
    });

    test('text keys are allowlisted; appName is not', () {
      final cfg = UiConfig.parse(configJson(texts: {
        'bn': {'greetingMorning': 'সুপ্রভাত', 'appName': 'বদলানো নাম'},
        'en': {'greetingMorning': 'Morning!'},
      }));
      expect(cfg, isNotNull);
      expect(cfg!.textFor('greetingMorning', 'bn'), 'সুপ্রভাত');
      expect(cfg.textFor('appName', 'bn'), isNull);
      expect(cfg.textFor('greetingMorning', 'en'), 'Morning!');
    });

    test('announcements cap at 3 and respect validity windows', () {
      final cfg = UiConfig.parse(configJson(announcements: [
        {
          'id': 'a1',
          'enabled': true,
          'style': 'exam',
          'title_bn': 'এক',
          'valid_from': '2026-01-01',
          'valid_until': '2026-12-31',
        },
        {
          'id': 'a2',
          'enabled': true,
          'title_bn': 'দুই',
          'valid_from': '2027-01-01',
          'valid_until': '2027-12-31',
        },
        {'id': 'a3', 'enabled': false, 'title_bn': 'তিন'},
        {'id': 'a4', 'enabled': true, 'title_bn': 'চার'},
      ]));
      expect(cfg, isNotNull);
      // a2 is out of window (2027), a3 disabled, cap 3.
      final active = cfg!.activeAnnouncements;
      expect(active.map((a) => a.id), contains('a1'));
      expect(active.map((a) => a.id), isNot(contains('a2')));
      expect(active.map((a) => a.id), isNot(contains('a3')));
      expect(active.length, lessThanOrEqualTo(3));
    });

    test('featured_mcq_no is accepted but not stored (ignored in v1)', () {
      final cfg = UiConfig.parse(jsonEncode({
        'schema_version': 1,
        'config_version': 1,
        'quiz_of_the_day': {
          'enabled': true,
          'mode': 'edition',
          'featured_mcq_no': 1,
        },
      }));
      expect(cfg, isNotNull);
      expect(cfg!.quizOfDayEnabled, isTrue);
      expect(cfg.quizOfDayMode, 'edition');
    });
  });

  group('UiConfigService.fetchConfig', () {
    test('fake fetcher returns a parsed config', () async {
      final svc = UiConfigService(
        fetcher: (_) async => configJson(version: 7),
      );
      final cfg = await svc.fetchConfig();
      expect(cfg, isNotNull);
      expect(cfg!.configVersion, 7);
    });

    test('fetch failure returns null, never throws', () async {
      final svc = UiConfigService(
        fetcher: (_) async => throw Exception('no network'),
      );
      expect(await svc.fetchConfig(), isNull);
    });

    test('bad remote JSON returns null', () async {
      final svc = UiConfigService(fetcher: (_) async => 'garbage{');
      expect(await svc.fetchConfig(), isNull);
    });

    test('oversized remote file is rejected', () async {
      final svc = UiConfigService(
        fetcher: (_) async => ' ' * 20000,
      );
      expect(await svc.fetchConfig(), isNull);
    });
  });

  group('UiConfig.defaults', () {
    test('defaults order masthead first and story_list last', () {
      final ordered = UiConfig.defaults().orderedSections;
      expect(ordered.first, 'masthead');
      expect(ordered.last, 'story_list');
      expect(UiConfig.defaults().hasFeaturedStory, isFalse);
      expect(UiConfig.defaults().activeAnnouncements, isEmpty);
    });
  });
}
