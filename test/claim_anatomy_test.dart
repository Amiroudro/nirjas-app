/// Claim Anatomy tests (Rudro, 2026-11-27).
///
/// Required coverage:
/// * every claim traces to an existing field (key_facts /
///   verified_facts / exam_facts);
/// * every 'disputed' tag has two sides with sources;
/// * every 'interpretation' tag is marked as analysis, never a plain
///   fact (a plain fact is never tagged interpretation);
/// * no sentence tap invents a claim (a sentence with no matching
///   claim reports 'no verified claim');
/// * a claim with no source is labelled 'no source in this story';
/// * tags show 'not stated' / 'no dispute recorded' where the
///   sources do not support them.
///
/// Plus a real-data coverage test over all 26 bundled editions
/// (367 stories) and a widget test for the claim card + sentence
/// sheet. No network.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/claim_anatomy.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/widgets/claim_anatomy_cards.dart';

Future<String> _readAsset(String path) async {
  try {
    return await rootBundle.loadString(path);
  } catch (_) {
    return File(path).readAsStringSync();
  }
}

Future<List<Story>> _loadAllStories() async {
  final out = <Story>[];
  for (var day = 1; day <= 26; day++) {
    final raw = await _readAsset(
        'assets/editions/data-2026-11-${day.toString().padLeft(2, '0')}.json');
    final data = jsonDecode(raw) as Map<String, dynamic>;
    for (final s in (data['stories'] as List)) {
      out.add(Story.fromJson(s as Map<String, dynamic>));
    }
  }
  return out;
}

Story _story({
  String id = 'T01',
  String category = 'Economy & Banking',
  String summary = 'Test summary.',
  String? examFacts,
  String? keyPeople,
  String? oneLiner,
  List<KeyFact> keyFacts = const [],
  LearningModule? learningModule,
  List<SourceRef> sources = const [],
  List<StoryViewpoint> viewpoints = const [],
  OpinionComparison? opinionComparison,
  String? detail,
}) =>
    Story(
      id: id,
      headline: 'Test headline',
      category: category,
      summary: summary,
      examFacts: examFacts,
      keyPeople: keyPeople,
      sources: sources,
      oneLiner: oneLiner,
      keyFacts: keyFacts,
      learningModule: learningModule,
      viewpoints: viewpoints,
      opinionComparison: opinionComparison,
      detail: detail,
    );

const _dailyStar = SourceRef(
  publication: 'The Daily Star',
  headline: 'Test article',
  url: 'https://www.thedailystar.net/test',
);

void main() {
  group('derivation traces to real fields', () {
    test('key_fact claim keeps the original wording + source field', () {
      final story = _story(
        keyFacts: const [
          KeyFact(
            label: 'Youth unemployment',
            value: '8.07%',
            original: 'Youth unemployment (ages 15-29) 8.07% vs national 3.66%',
          ),
        ],
        keyPeople: 'M M Mahbub Hasan, columnist',
        sources: const [_dailyStar],
      );
      final claims = buildClaimAnatomy(story);
      expect(claims, hasLength(1));
      expect(claims.first.text,
          'Youth unemployment (ages 15-29) 8.07% vs national 3.66%');
      expect(claims.first.sourceKind, ClaimSourceKind.keyFact);
      expect(claims.first.sourceField, 'key_facts[0].original');
      expect(claims.first.who, contains('M M Mahbub Hasan, columnist'));
      expect(claims.first.hasSource, isTrue);
      expect(claims.first.documents.first.url,
          'https://www.thedailystar.net/test');
    });

    test('verified_fact claim traces to verified_facts with its source', () {
      final story = _story(
        learningModule: const LearningModule(
          verifiedFacts: [
            LmFact(
              label: 'Minimum wage demanded',
              value: 'Tk 30,000',
              source: 'The Daily Star, 1 November 2026',
            ),
          ],
        ),
        sources: const [_dailyStar],
      );
      final claims = buildClaimAnatomy(story);
      expect(claims, hasLength(1));
      expect(claims.first.sourceKind, ClaimSourceKind.verifiedFact);
      expect(claims.first.sourceField, 'verified_facts[0]');
      expect(claims.first.text, contains('Tk 30,000'));
      // The fact's source names the story source publication, so
      // the claim carries that publication's link.
      expect(claims.first.documents.first.url,
          'https://www.thedailystar.net/test');
    });

    test('verified_fact that duplicates a key_fact is dropped, not doubled',
        () {
      final story = _story(
        keyFacts: const [
          KeyFact(
            label: 'Wage demand',
            value: 'Tk 30,000',
            original: 'Workers demanded Tk 30,000 as minimum wage',
          ),
        ],
        learningModule: const LearningModule(
          verifiedFacts: [
            LmFact(
              label: 'দাবি করা সর্বনিম্ন মজুরি',
              value: 'Tk 30,000',
              source: 'দ্য ডেইলি স্টার, ১ নভেম্বর ২০২৬',
            ),
          ],
        ),
        sources: const [_dailyStar],
      );
      final claims = buildClaimAnatomy(story);
      expect(claims, hasLength(1));
      expect(claims.first.sourceKind, ClaimSourceKind.keyFact);
    });

    test('exam_facts is the fallback only when no key/verified facts exist',
        () {
      final story = _story(
        examFacts:
            'The LDC graduation date moved from 24 November 2026 to 24 November 2029. The decision was taken by the UN General Assembly.',
        sources: const [_dailyStar],
      );
      final claims = buildClaimAnatomy(story);
      expect(claims.length, 2);
      expect(
        claims.every((c) => c.sourceKind == ClaimSourceKind.examFact),
        isTrue,
      );
      expect(claims.first.sourceField, 'exam_facts[0]');
    });

    test('exam_facts never adds claims when key/verified facts exist', () {
      final story = _story(
        examFacts: 'Some exam fact sentence here for the test case.',
        keyFacts: const [
          KeyFact(label: 'Rate', value: '8.07%', original: 'Rate is 8.07%'),
        ],
        sources: const [_dailyStar],
      );
      final claims = buildClaimAnatomy(story);
      expect(claims, hasLength(1));
      expect(claims.first.sourceKind, ClaimSourceKind.keyFact);
    });
  });

  group('honest tags: not stated / no dispute / no source', () {
    test('plain news fact is never tagged interpretation', () {
      final story = _story(
        keyFacts: const [
          KeyFact(label: 'Rate', value: '8.07%', original: 'Rate is 8.07%'),
        ],
        sources: const [_dailyStar],
      );
      final claims = buildClaimAnatomy(story);
      expect(claims.first.hasInterpretation, isFalse);
      expect(claims.first.interpretation, isNull);
    });

    test('editorial story earns an interpretation from its own one-liner',
        () {
      final story = _story(
        category: 'Editorial & Opinion',
        oneLiner:
            'Young people should invest time as carefully as money.',
        keyFacts: const [
          KeyFact(label: 'Rate', value: '8.07%', original: 'Rate is 8.07%'),
        ],
        sources: const [_dailyStar],
      );
      final claims = buildClaimAnatomy(story);
      expect(claims.first.hasInterpretation, isTrue);
      expect(claims.first.interpretation,
          'Young people should invest time as carefully as money.');
    });

    test('no dispute recorded when viewpoints do not disagree', () {
      final story = _story(
        keyFacts: const [
          KeyFact(label: 'Rate', value: '8.07%', original: 'Rate is 8.07%'),
        ],
        sources: const [_dailyStar],
        viewpoints: const [
          StoryViewpoint(
            publication: 'The Daily Star',
            stanceBn: 'COP31 failed.',
            summaryBn: 'One paper view.',
          ),
        ],
      );
      final claims = buildClaimAnatomy(story);
      expect(claims.first.hasDispute, isFalse);
      expect(claims.first.dispute, isNull);
    });

    test('unknown is not stated when no unresolved list is passed', () {
      final story = _story(
        keyFacts: const [
          KeyFact(label: 'Rate', value: '8.07%', original: 'Rate is 8.07%'),
        ],
        sources: const [_dailyStar],
      );
      final claims = buildClaimAnatomy(story);
      expect(claims.first.hasUnknown, isFalse);
      expect(claims.first.unknown, isEmpty);
    });

    test('unknown comes verbatim from the Story DNA unresolved input', () {
      final story = _story(
        keyFacts: const [
          KeyFact(label: 'Rate', value: '8.07%', original: 'Rate is 8.07%'),
        ],
        sources: const [_dailyStar],
      );
      final claims = buildClaimAnatomy(story, unresolved: [
        'Whether the new rate applies to existing loans',
      ]);
      expect(claims.first.unknown,
          ['Whether the new rate applies to existing loans']);
    });

    test('claim with no source is labelled: documents empty, hasSource false',
        () {
      final story = _story(
        keyFacts: const [
          KeyFact(label: 'Rate', value: '8.07%', original: 'Rate is 8.07%'),
        ],
        sources: const [],
      );
      final claims = buildClaimAnatomy(story);
      expect(claims.first.hasSource, isFalse);
      expect(claims.first.documents, isEmpty);
    });
  });

  group('disputed needs two sides with sources', () {
    StoryViewpoint vp(String pub, String stance, String url) =>
        StoryViewpoint(
          publication: pub,
          stanceBn: stance,
          summaryBn: stance,
          sourceName: pub,
          sourceUrl: url,
        );

    test('two publications + differs => dispute with both sides + sources',
        () {
      final story = _story(
        keyFacts: const [
          KeyFact(label: 'Rate', value: '8.07%', original: 'Rate is 8.07%'),
        ],
        sources: const [_dailyStar],
        viewpoints: [
          vp('The Daily Star', 'The deal was a failure.',
              'https://www.thedailystar.net/a'),
          vp('Prothom Alo', 'The deal was a partial success.',
              'https://www.prothomalo.com/b'),
        ],
        opinionComparison: const OpinionComparison(
          matches: ['Both agree growth will slow.'],
          differs: ['The Daily Star calls it failure; Prothom Alo sees progress.'],
        ),
      );
      final claims = buildClaimAnatomy(story);
      final dispute = claims.first.dispute;
      expect(dispute, isNotNull);
      expect(dispute!.sideA.publication, 'The Daily Star');
      expect(dispute.sideB.publication, 'Prothom Alo');
      expect(dispute.sideA.sourceUrl, 'https://www.thedailystar.net/a');
      expect(dispute.sideB.sourceUrl, 'https://www.prothomalo.com/b');
      expect(dispute.differs, hasLength(1));
    });

    test('differs alone, without two publications, is not a dispute', () {
      final story = _story(
        keyFacts: const [
          KeyFact(label: 'Rate', value: '8.07%', original: 'Rate is 8.07%'),
        ],
        sources: const [_dailyStar],
        viewpoints: [
          vp('The Daily Star', 'View one.',
              'https://www.thedailystar.net/a'),
          vp('The Daily Star', 'View two.',
              'https://www.thedailystar.net/b'),
        ],
        opinionComparison: const OpinionComparison(
          differs: ['Two Daily Star pieces disagree.'],
        ),
      );
      expect(buildClaimAnatomy(story).first.dispute, isNull);
    });
  });

  group('sentence matching never invents a claim', () {
    late List<ClaimAnatomyClaim> claims;
    setUp(() {
      claims = buildClaimAnatomy(_story(
        keyFacts: const [
          KeyFact(
            label: 'Youth unemployment',
            value: '8.07%',
            original: 'Youth unemployment (ages 15-29) 8.07% vs national 3.66%',
          ),
          KeyFact(
            label: 'NEET share',
            value: '20.3%',
            original: 'NEET 20.3% of youth, about 8.56 million',
          ),
        ],
        sources: const [_dailyStar],
      ));
    });

    test('sentence carrying the figure + wording matches its claim', () {
      final matched = claimsForSentence(
        'Youth unemployment is 8.07% against a national rate of 3.66%.',
        claims,
      );
      expect(matched, isNotEmpty);
      expect(matched.first.text, contains('8.07%'));
    });

    test('Bengali digits match the Latin figure in the claim', () {
      final matched = claimsForSentence(
        'তরুণ বেকারত্ব ৮.০৭% এবং জাতীয় হার ৩.৬৬%।',
        claims,
      );
      expect(matched, isNotEmpty);
      expect(matched.first.text, contains('8.07%'));
    });

    test('unrelated sentence matches no claim', () {
      final matched = claimsForSentence(
        'The weather in Dhaka was pleasant and sunny all morning.',
        claims,
      );
      expect(matched, isEmpty);
    });

    test('a bare number with no shared word does not match', () {
      final matched = claimsForSentence(
        'The hall holds 8.07 people per square metre.',
        claims,
      );
      // "8.07" alone is not enough: rule 2 needs a shared word too,
      // rule 3 needs >=2 shared words. "hall/holds/people" share none.
      expect(matched, isEmpty);
    });

    test('sentence splitting keeps Bengali danda sentences apart', () {
      final sentences = splitArticleSentences(
          'প্রথম বাক্য। দ্বিতীয় বাক্য। তৃতীয় বাক্য');
      expect(sentences, hasLength(3));
    });
  });

  group('real-data coverage (26 bundled editions)', () {
    test('every story has claims; tag counts are as reported', () async {
      final stories = await _loadAllStories();
      expect(stories, hasLength(367));
      var totalClaims = 0;
      var storiesWithClaims = 0;
      var disputedStories = 0;
      var interpretationClaims = 0;
      var noSourceClaims = 0;
      var editorialStories = 0;
      var disputedClaimTotal = 0;
      for (final story in stories) {
        final claims = buildClaimAnatomy(story);
        if (claims.isNotEmpty) storiesWithClaims++;
        totalClaims += claims.length;
        final tags = countClaimTags(claims);
        if (tags['disputed']! > 0) disputedStories++;
        disputedClaimTotal += tags['disputed']!;
        interpretationClaims += tags['interpretation']!;
        noSourceClaims += tags['no_source']!;
        if (story.category == 'Editorial & Opinion') editorialStories++;
        // Every claim traces to a real field.
        for (final c in claims) {
          expect(
            c.sourceField.startsWith('key_facts[') ||
                c.sourceField.startsWith('verified_facts[') ||
                c.sourceField.startsWith('exam_facts['),
            isTrue,
            reason: 'claim ${c.id} sourceField ${c.sourceField}',
          );
          // Interpretation only on editorial stories.
          if (c.hasInterpretation) {
            expect(story.category, 'Editorial & Opinion');
          }
          // Dispute always has two sides with sources.
          if (c.dispute != null) {
            expect(c.dispute!.sideA.publication, isNotEmpty);
            expect(c.dispute!.sideB.publication, isNotEmpty);
            expect(c.dispute!.sideA.publication,
                isNot(c.dispute!.sideB.publication));
            expect(c.dispute!.sideA.sourceUrl, isNotNull);
            expect(c.dispute!.sideB.sourceUrl, isNotNull);
          }
        }
      }
      // ignore: avoid_print
      print('CLAIM-COVERAGE stories=${stories.length} '
          'storiesWithClaims=$storiesWithClaims totalClaims=$totalClaims '
          'disputedStories=$disputedStories disputedClaims=$disputedClaimTotal '
          'interpretationClaims=$interpretationClaims '
          'editorialStories=$editorialStories '
          'noSourceClaims=$noSourceClaims');
      expect(storiesWithClaims, 367);
      expect(totalClaims, greaterThan(3000));
      expect(disputedStories, 15);
      expect(noSourceClaims, 0);
      expect(editorialStories, 31);
      expect(interpretationClaims, greaterThan(0));
    });

    test('sentence-mapping coverage on a 75-story sample (first 5 editions)',
        () async {
      final stories = await _loadAllStories();
      final sample = stories.take(75).toList();
      var sentences = 0;
      var mapped = 0;
      for (final story in sample) {
        final claims = buildClaimAnatomy(story);
        for (final s in splitArticleSentences(articleTextFor(story))) {
          sentences++;
          if (claimsForSentence(s, claims).isNotEmpty) mapped++;
        }
      }
      // ignore: avoid_print
      print('SENTENCE-COVERAGE sample=${sample.length} '
          'sentences=$sentences mapped=$mapped');
      expect(sentences, greaterThan(300));
      expect(mapped, greaterThan(0));
      // Not everything maps: the matcher must not claim full coverage.
      expect(mapped, lessThan(sentences));
    });
  });

  group('widgets', () {
    testWidgets('claim card shows all seven questions + not stated',
        (tester) async {
      final claims = buildClaimAnatomy(_story(
        keyFacts: const [
          KeyFact(label: 'Rate', value: '8.07%', original: 'Rate is 8.07%'),
        ],
        sources: const [_dailyStar],
      ));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ClaimAnatomyCard(claim: claims.first, lang: 'en'),
            ),
          ),
        ),
      );
      for (final label in [
        'WHAT EXACTLY',
        'WHO SAID IT',
        'WHICH DOCUMENT CONFIRMS IT',
        'WHAT IS FACT',
        'WHAT IS INTERPRETATION',
        'WHAT IS STILL UNKNOWN',
        'WHAT IS DISPUTED',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('Not stated'), findsWidgets);
      expect(find.text('No dispute recorded'), findsOneWidget);
      expect(find.text('Rate is 8.07%'), findsWidgets);
    });

    testWidgets('claim card with no source shows the no-source line',
        (tester) async {
      final claims = buildClaimAnatomy(_story(
        keyFacts: const [
          KeyFact(label: 'Rate', value: '8.07%', original: 'Rate is 8.07%'),
        ],
        sources: const [],
      ));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ClaimAnatomyCard(claim: claims.first, lang: 'en'),
            ),
          ),
        ),
      );
      expect(find.text('No source in this story'), findsOneWidget);
    });

    testWidgets('sentence sheet with no match says so plainly',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showClaimSentenceSheet(
                  context,
                  sentence: 'The weather was pleasant.',
                  matchedClaims: const [],
                  lang: 'en',
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(
        find.text('No verified claim extracted from this sentence.'),
        findsOneWidget,
      );
    });
  });
}
