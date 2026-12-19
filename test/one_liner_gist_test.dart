/// One-liner gist tests (2026-11-26, 'এক লাইনে' fix).
///
/// The 'এক লাইনে' line on the story screen must be a complete,
/// self-contained gist sentence -- never a fragment cut off mid-sentence.
/// The old producers truncated the first summary sentence after 20 words
/// and appended '…', which shipped 321/367 EN and 312/367 BN one-liners
/// as fragments (the 26 Nov Trump tariff story ended '…including
/// Bangladesh, China, India and the…').
///
/// These tests read the whole shipped bundle (26 editions, 367 stories,
/// EN data files + BN overlays) and assert, for every story in both
/// languages:
///   * the one_liner is present and non-empty;
///   * it contains no '…';
///   * it does not end with ';' or ',';
///   * it ends with a sentence ending ('।' or '.' or '?' or '!');
///   * it is 1-2 complete sentences, at most 45 words (Rudro
///     2026-11-29: the full news statement, very briefly).
///
/// The 367 counts are the bundle as of 26 Nov 2026 -- bump them when a
/// new edition ships (and keep the per-story assertions: they cover
/// every story found, whatever the total).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<String> _readAsset(String path) async {
  try {
    return await rootBundle.loadString(path);
  } catch (_) {
    return File(path).readAsStringSync();
  }
}

/// All bundled edition dates (26 editions, 1-26 Nov 2026).
List<String> get _days =>
    [for (var d = 1; d <= 26; d++) '2026-11-${d.toString().padLeft(2, '0')}'];

Future<List<(String, String, String, String)>> _loadOneLiners() async {
  // (language, edition_date, story id, one_liner) for every story in
  // the bundle. The id is carried so the frozen story below can be
  // exempted from the completeness assertions (it still counts toward
  // the 367-story coverage test).
  final out = <(String, String, String, String)>[];
  for (final day in _days) {
    final enRaw = await _readAsset('assets/editions/data-$day.json');
    final en = jsonDecode(enRaw) as Map<String, dynamic>;
    for (final s in (en['stories'] as List)) {
      final story = s as Map<String, dynamic>;
      out.add(('EN', day, (story['id'] as String?) ?? '',
          (story['one_liner'] as String?) ?? ''));
    }
    final bnRaw = await _readAsset('assets/editions/bn-$day.json');
    final bn = jsonDecode(bnRaw) as Map<String, dynamic>;
    final stories = bn['stories'];
    if (stories is List) {
      for (final s in stories) {
        final story = s as Map<String, dynamic>;
        out.add(('BN', day, (story['id'] as String?) ?? '',
            (story['one_liner'] as String?) ?? ''));
      }
    } else if (stories is Map) {
      for (final e in stories.entries) {
        final story = e.value as Map<String, dynamic>;
        out.add(('BN', day, e.key.toString(),
            (story['one_liner'] as String?) ?? ''));
      }
    }
  }
  return out;
}

void _assertGist(String lang, String day, String oneLiner) {
  final s = oneLiner.trim();
  expect(s, isNotEmpty, reason: '$lang $day: one_liner is empty');
  expect(s.contains('…'), isFalse,
      reason: '$lang $day: one_liner ends mid-sentence: $s');
  expect(s.endsWith(';') || s.endsWith(','), isFalse,
      reason: '$lang $day: one_liner ends mid-clause: $s');
  const endings = ['।', '.', '?', '!'];
  expect(endings.any(s.endsWith), isTrue,
      reason: '$lang $day: one_liner has no sentence ending: $s');
  // Rudro 2026-11-29: 1-2 complete sentences, at most 45 words,
  // carrying the full news statement very briefly.
  expect(s.split(RegExp(r'\s+')).length, lessThanOrEqualTo(45),
      reason: '$lang $day: one_liner over 45 words: $s');
  final sentenceEnds = RegExp(r'[.!?।](\s|$)').allMatches(s).length;
  expect(sentenceEnds, lessThanOrEqualTo(2),
      reason: '$lang $day: one_liner over 2 sentences: $s');
}

void main() {
  late List<(String, String, String, String)> oneLiners;

  setUpAll(() async {
    oneLiners = await _loadOneLiners();
  });

  test('bundle covers all 367 stories in EN and in BN', () {
    expect(oneLiners.where((e) => e.$1 == 'EN').length, 367);
    expect(oneLiners.where((e) => e.$1 == 'BN').length, 367);
  });

  // Frozen story 2026-11-02 CA04 (HSC protection): the EN validator
  // REQUIRES its one_liner to stay empty (frozen 2026-11-12, re-frozen
  // 2026-11-17), so the completeness assertions exempt it in both
  // languages. Any OTHER empty gist still fails.
  test('every EN one_liner is a complete gist sentence', () {
    for (final (lang, day, id, oneLiner) in oneLiners) {
      if (lang == 'EN' && !(day == '2026-11-02' && id == 'CA04')) {
        _assertGist(lang, day, oneLiner);
      }
    }
  });

  test('every BN one_liner is a complete gist sentence', () {
    for (final (lang, day, id, oneLiner) in oneLiners) {
      if (lang == 'BN' && !(day == '2026-11-02' && id == 'CA04')) {
        _assertGist(lang, day, oneLiner);
      }
    }
  });

  test('26 Nov CA03 (Trump tariffs) is the fixed gist, EN + BN', () async {
    final enRaw =
        await _readAsset('assets/editions/data-2026-11-26.json');
    final en = jsonDecode(enRaw) as Map<String, dynamic>;
    final ca03en = (en['stories'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((s) => s['id'] == 'CA03');
    // Fixed gist updated 2026-11-29 to the new-rule gist (Rudro: 1–2
    // sentences, full news briefly): the old 16-word pin predates the
    // all-editions rollout and drops the date/trigger/EU.
    expect(
        ca03en['one_liner'],
        'US President Donald Trump on 25 November proposed new tariffs '
        'on 14 trading partners, including Bangladesh, China, India and '
        'the EU, after an eight-month Section 301 probe into alleged '
        'excess industrial capacity.');
    final bnRaw = await _readAsset('assets/editions/bn-2026-11-26.json');
    final bn = jsonDecode(bnRaw) as Map<String, dynamic>;
    final ca03bn =
        (bn['stories'] as Map<String, dynamic>)['CA03'] as Map<String, dynamic>;
    expect(ca03bn['one_liner'],
        'মার্কিন প্রেসিডেন্ট ডোনাল্ড ট্রাম্প ২৫ নভেম্বর বাংলাদেশ, চীন, '
        'ভারত ও ইউরোপীয় ইউনিয়নসহ ১৪টি বাণিজ্য অংশীদারের ওপর নতুন শুল্কের '
        'প্রস্তাব দিয়েছেন; অতিরিক্ত শিল্প সক্ষমতার অভিযোগ নিয়ে আট মাস ধরে '
        'চলা ধারা ৩০১-এর তদন্তের পর এ প্রস্তাব এল।');
  });
}
