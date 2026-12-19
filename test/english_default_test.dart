/// English-default tests (Rudro, 2026-11-26: the app's main language
/// is English by default).
///
/// Covers the brief:
/// * fresh install (no saved preference) starts in English;
/// * a saved preference — Bengali or English — is always respected;
/// * toggling to Bengali and back persists across restarts;
/// * the English string table is complete (same keys as Bengali) and
///   no English value contains Bengali script or Bengali digits;
/// * story content in English mode comes from the English fields the
///   editions already carry (headlines, summaries, MCQ questions);
/// * practice questions and exam-type labels come in English when
///   asked for, and stay Bengali when asked for;
/// * the bundled remote config honours the English default (its
///   texts.en carry no Bengali; missing overrides fall back to the
///   English string table).
///
/// Exclusions from the "no Bengali in English mode" scan, and why:
/// * English word headwords are intentionally English in BOTH modes —
///   they are the vocabulary content, not UI copy.
/// * A word's Bengali meaning is data shown under a "Bengali meaning"
///   label in both modes; the spelling practice prompt quotes it as
///   the question prompt, so spelling questions may contain a Bengali
///   meaning string — only their framing ("which is the correct
///   spelling?") is asserted English.
/// * Learning-module / timeline / knowledge-map / connection-prompt
///   content is Bengali-only data (see the audit in the task report);
///   it is NOT covered here because no English version exists to
///   assert against — translating it is out of scope for this change.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/exam_patterns.dart';
import 'package:nirjas/data/loader.dart';
import 'package:nirjas/data/strings.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/screens/onboarding_screen.dart';
import 'package:nirjas/services/ui_config_service.dart';
import 'package:nirjas/state/app_state.dart';
import 'package:nirjas/widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

bool _hasBn(String s) =>
    s.runes.any((c) => c >= 0x0980 && c <= 0x09FF);
bool _hasBnDigits(String s) =>
    s.runes.any((c) => c >= 0x09E6 && c <= 0x09EF);

void main() {
  group('fresh-install default is English', () {
    test('AppState.lang is en with no saved preference', () async {
      SharedPreferences.setMockInitialValues({});
      final state = AppState();
      await state.init();
      expect(state.lang, 'en');
    });

    test('news defaults to Bengali with no saved preference', () async {
      SharedPreferences.setMockInitialValues({});
      final state = AppState();
      await state.init();
      // 29 Nov rule: chrome is English, news content is Bengali.
      expect(state.lang, 'en');
      expect(state.newsLang, 'bn');
    });

    test('a saved Bengali preference is respected', () async {
      SharedPreferences.setMockInitialValues({'lang': 'bn'});
      final state = AppState();
      await state.init();
      expect(state.lang, 'bn');
      // Migration: a stored 'lang' also seeded the news language.
      expect(state.newsLang, 'bn');
    });

    test('a saved English preference is respected', () async {
      SharedPreferences.setMockInitialValues({'lang': 'en'});
      final state = AppState();
      await state.init();
      expect(state.lang, 'en');
      expect(state.newsLang, 'en');
    });

    test('a saved news_lang wins over a stored lang', () async {
      SharedPreferences.setMockInitialValues(
          {'lang': 'bn', 'news_lang': 'en'});
      final state = AppState();
      await state.init();
      expect(state.lang, 'bn');
      expect(state.newsLang, 'en');
    });

    test('toggling the news language persists across restarts', () async {
      SharedPreferences.setMockInitialValues({});
      final state = AppState();
      await state.init();
      expect(state.lang, 'en');
      expect(state.newsLang, 'bn');

      // The Settings toggle now switches the NEWS language;
      // the interface stays English.
      await state.setNewsLang('en');
      expect(state.newsLang, 'en');
      expect(state.lang, 'en');
      final reloadedEn = AppState();
      await reloadedEn.init();
      expect(reloadedEn.newsLang, 'en');

      await reloadedEn.setNewsLang('bn');
      expect(reloadedEn.newsLang, 'bn');
      final reloadedBn = AppState();
      await reloadedBn.init();
      expect(reloadedBn.newsLang, 'bn');
    });

    test('fresh state serves the English string table', () async {
      SharedPreferences.setMockInitialValues({});
      final state = AppState();
      await state.init();
      expect(state.strings['greetingMorning'], 'Good morning');
      expect(state.t('greetingMorning'), 'Good morning');
      expect(state.t('reviewed'), 'Reviewed');
    });
  });

  group('English string table', () {
    test('every Bengali key has an English twin and vice versa', () {
      expect(stringsEn.keys.toSet(), stringsBn.keys.toSet());
      expect(stringsEn.length, stringsBn.length);
    });

    test('no English value contains Bengali script or Bengali digits',
        () {
      final leaking = stringsEn.entries
          .where((e) => _hasBn(e.value) || _hasBnDigits(e.value))
          .map((e) => e.key)
          .toList();
      expect(leaking, isEmpty,
          reason: 'English values leaking Bengali: $leaking');
    });

    test('no English value is empty', () {
      final empty = stringsEn.entries
          .where((e) => e.value.trim().isEmpty)
          .map((e) => e.key)
          .toList();
      expect(empty, isEmpty);
    });

    test('reviewed label has no tick character in either language '
        '(the button icon is the only tick)', () {
      expect(stringsEn['reviewed'], 'Reviewed');
      expect(stringsBn['reviewed'], 'পড়া হয়েছে');
      expect(stringsEn['reviewed']!.contains('✓'), isFalse);
      expect(stringsBn['reviewed']!.contains('✓'), isFalse);
    });

    test('English dates use Latin digits and English month names', () {
      expect(formatEditionDate('2026-11-26', 'en'), '26 November 2026');
      expect(
          formatEditionDateLong('2026-11-26', 'en'), contains('November'));
      expect(_hasBnDigits(formatEditionDate('2026-11-26', 'en')), isFalse);
      expect(_hasBn(formatEditionDateLong('2026-11-26', 'en')), isFalse);
    });

    test('stringsFor picks English for en and Bengali otherwise', () {
      expect(stringsFor('en')['home'], 'Home');
      expect(stringsFor('bn')['home'], 'হোম');
      expect(stringsFor('xx')['home'], 'হোম');
    });
  });

  group('onboarding presents the language choice, English pre-selected',
      () {
    testWidgets('welcome screen renders in English by default',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = AppState();
      await state.init();
      expect(state.lang, 'en');
      await tester.pumpWidget(
        MaterialApp(
          home: OnboardingScreen(state: state, onNext: () {}),
        ),
      );
      await tester.pump();
      // Phase 3 (§9.1): step 1 is the typographic cover + one
      // sentence + the language blocks — the old 'Welcome to
      // Nirjas' heading and the SegmentedButton picker are gone
      // (Group 5 hid the obWelcome/obIntro strings). The welcome
      // still renders in English by default: the sentence and the
      // button are English, both language options are offered, and
      // English is the selected one (the selected block is the only
      // one carrying the check icon).
      expect(
          find.text('Exam preparation from the news you read every day.'),
          findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      expect(find.text('বাংলা'), findsOneWidget);
      expect(find.byIcon(Icons.check), findsOneWidget);
    });
  });

  group('story content in English mode', () {
    late List<Edition> editions;

    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      final result = await loadEditions();
      editions = result.editions;
    });

    test('editions load', () {
      expect(editions, isNotEmpty);
    });

    test('every bundled story has an English headline and summary', () {
      final missing = <String>[];
      for (final edition in editions) {
        for (final story in edition.stories) {
          if (story.headlineIn('en').trim().isEmpty) {
            missing.add('${edition.date} ${story.id} headline');
          }
          if (story.summaryIn('en').trim().isEmpty) {
            missing.add('${edition.date} ${story.id} summary');
          }
        }
      }
      expect(missing, isEmpty);
    });

    test('every bundled MCQ has an English question', () {
      final missing = <String>[];
      for (final edition in editions) {
        for (final mcq in edition.mcqs) {
          if (mcq.questionIn('en').trim().isEmpty) {
            missing.add('${edition.date} MCQ ${mcq.no}');
          }
        }
      }
      expect(missing, isEmpty);
    });

    test('practice questions in English use English framing, never '
        'the Bengali templates', () {
      final edition = editions.first;
      final questions = buildPracticeQuestions(edition, 'en');
      expect(questions, isNotEmpty);
      for (final q in questions) {
        expect(q.question, isNot(contains('শব্দের')),
            reason: 'Bengali synonym/antonym template in: ${q.question}');
        expect(q.question, isNot(contains('সঠিক বানান')),
            reason: 'Bengali spelling template in: ${q.question}');
        expect(q.explanation, isNot(contains('শব্দের')));
        expect(q.explanation, isNot(contains('সঠিক বানান')));
      }
      // ... while the Bengali generator still produces Bengali framing.
      final bnQuestions = buildPracticeQuestions(edition, 'bn');
      expect(
          bnQuestions.any((q) =>
              q.question.contains('শব্দের') ||
              q.question.contains('সঠিক বানান')),
          isTrue);
    });

    test('exam-type labels are English in English mode', () {
      final edition = editions.first;
      final word = edition.words.first;
      final labels = examTypesFor(word, edition, 'en');
      expect(labels, isNotEmpty);
      expect(labels.any(_hasBn), isFalse);
      expect(labels, contains('Meaning'));
    });

    test('verified-pattern note is English in English mode', () {
      expect(verifiedExamPatternFor('mitigation', 'en'),
          'Bank previous-question family.');
      expect(verifiedExamPatternFor('mitigation', 'bn'),
          'ব্যাংকের আগের প্রশ্নের পরিবার।');
      expect(verifiedExamPatternFor('not-a-word', 'en'), isNull);
    });
  });

  group('bundled remote config honours the English default', () {
    test('bundled ui-config.json parses; texts.en carry no Bengali',
        () {
      final raw = File('assets/ui-config.json').readAsStringSync();
      final cfg = UiConfig.parse(raw);
      expect(cfg, isNotNull);
      final leaking = cfg!.textsEn.entries
          .where((e) => _hasBn(e.value))
          .map((e) => e.key)
          .toList();
      expect(leaking, isEmpty);
      // The bundled config carries no text overrides at all, so the
      // English string table governs — assert that explicitly.
      expect(cfg.textsEn, isEmpty);
      expect(cfg.textsBn, isEmpty);
    });

    test('announcements and quiz of the day carry English text', () {
      final raw = File('assets/ui-config.json').readAsStringSync();
      final cfg = UiConfig.parse(raw)!;
      for (final a in cfg.announcements) {
        expect(a.title('en'), isNotEmpty);
        expect(a.body('en'), isNotEmpty);
        expect(_hasBn(a.title('en')), isFalse);
      }
      expect(cfg.quizTitleEn, isNotEmpty);
      expect(cfg.quizSubtitleEn, isNotEmpty);
    });

    test('textFor falls back to the English string table when the '
        'config has no override', () {
      final cfg = UiConfig.defaults();
      expect(cfg.textFor('greetingMorning', 'en'), isNull);
      expect(stringsFor('en')['greetingMorning'], 'Good morning');
      expect(cfg.textFor('greetingMorning', 'bn'), isNull);
    });
  });
}
