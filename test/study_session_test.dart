import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/models.dart';
import 'package:nirjas/data/numeric_cloze.dart';
import 'package:nirjas/widgets/study_session.dart';

Story sample({Object? brief, bool old = true}) => Story.fromJson({
      'id': 'CA-1',
      'headline': 'Test',
      if (old)
        'exam_qa': [
          {'q': 'First?', 'a': 'One'},
          {'q': 'Second?', 'a': 'Two'},
          {'q': 'First?', 'a': 'One'}
        ],
      'study_brief': brief,
    });

final payload = {
  'version': 1,
  'status': 'conflict',
  'reports': [
    {
      'url': 'https://example.org/report',
      'reason': 'figures',
      'anchor': 'lead'
    },
    {'url': 'http://bad.test', 'reason': 'figures', 'anchor': 'lead'},
  ],
  'lesson': {
    'url': 'https://example.org/context',
    'publisher': 'Sample',
    'en': {'question': 'Question?', 'answer': 'Answer', 'distinction': 'Tip'},
    'bn': {
      'question': 'প্রশ্নটি কী?',
      'answer': 'উত্তর',
      'distinction': 'পার্থক্য'
    },
  },
};

Widget screen(Story story, {String lang = 'en', double scale = 1}) =>
    MaterialApp(
        home: Scaffold(
            body: MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: SingleChildScrollView(
                    child: StudySession(story: story, lang: lang)))));

Future<void> tap(WidgetTester t, String text) async {
  final f = find.text(text);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  test('reject partial amounts, substrings and duplicate answer leaks', () {
    for (final pair in [
      ['১ হাজার', 'মোট ১ হাজার ৫১৩ কোটি ইউরো।'],
      ['10', 'A total of 110 people voted.'],
      ['9', 'Revenue rose by 9.25 percent.'],
      ['10 voters', 'There were 10 voters among 10 residents.'],
    ]) {
      final e = Edition.fromJson({
        'stories': [
          {
            'id': 'CA01',
            'key_facts': [
              {'value': pair.first, 'original': pair.last}
            ]
          }
        ]
      });
      expect(buildNumericClozeQuestions(e, lang: 'en'), isEmpty,
          reason: pair.last);
    }
  });

  test('corrupt and unknown optional versions leave old stories readable', () {
    for (final v in [
      null,
      'x',
      {},
      {'version': 2, 'status': 'conflict'}
    ]) {
      expect(sample(brief: v).studyBrief, isNull);
    }
  });
  test('unsafe and mismatched links cannot support a signal', () {
    for (final u in [
      'javascript:alert(1)',
      'https://x@example.org',
      'http://example.org',
      'https://localhost',
      'file:///tmp'
    ]) {
      final s = sample(brief: {
        ...payload,
        'reports': [
          {'url': u, 'anchor': 'lead', 'reason': 'figures'}
        ],
        'lesson': {...(payload['lesson'] as Map), 'url': u}
      }).studyBrief!;
      expect(s.status, 'unconfirmed');
      expect(s.prompts, isEmpty);
      expect(s.reports, isEmpty);
    }
    expect(
        sample(brief: {...payload, 'status': 'corroborated'})
            .studyBrief!
            .reports,
        isEmpty);
  });
  test('valid report survives invalid rows ahead of it; control chars rejected',
      () {
    final s = sample(brief: {
      ...payload,
      'reports': [
        {'url': 'http://a.test', 'anchor': 'lead', 'reason': 'figures'},
        {'url': 'http://b.test', 'anchor': 'lead', 'reason': 'figures'},
        {'url': 'http://c.test', 'anchor': 'lead', 'reason': 'figures'},
        {'url': 'https://example.org/r', 'anchor': 'lead', 'reason': 'figures'},
      ],
      'lesson': {...(payload['lesson'] as Map), 'publisher': 'Bad\nName'},
    }).studyBrief!;
    expect(s.status, 'conflict');
    expect(s.reports.single.uri.host, 'example.org');
    expect(s.prompts, isEmpty);
  });
  testWidgets('old story, duplicate prompts, missed-only retry and reset',
      (t) async {
    await t.pumpWidget(screen(sample()));
    await tap(t, 'Practise · 2 cards');
    expect(find.text('One'), findsNothing);
    await tap(t, 'Reveal answer');
    expect(find.text('One'), findsOneWidget);
    await tap(t, 'Review again');
    await tap(t, 'Reveal answer');
    await tap(t, 'Got it');
    expect(find.text('Remembered 1 · Review 1'), findsOneWidget);
    await tap(t, 'Retry missed cards');
    expect(find.text('First?'), findsOneWidget);
    expect(find.text('One'), findsNothing);
    await tap(t, 'Reveal answer');
    await tap(t, 'Got it');
    expect(find.text('Remembered 1 · Review 0'), findsOneWidget);
    await tap(t, 'Start again');
    expect(find.textContaining('1/2'), findsOneWidget);
  });
  for (final lang in ['bn', 'en']) {
    testWidgets('comparison and lesson at 320px and double text size in $lang',
        (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final bn = lang == 'bn';
      await t.pumpWidget(screen(sample(brief: payload), lang: lang, scale: 2));
      expect(find.textContaining(bn ? 'অমিল' : 'Possible disagreement'),
          findsOneWidget);
      await tap(t, bn ? 'নিজেকে যাচাই করুন · ৩টি কার্ড' : 'Practise · 3 cards');
      expect(find.textContaining('example.org'), findsOneWidget);
      await tap(t, bn ? 'উত্তর দেখুন' : 'Reveal answer');
      expect(find.text(bn ? 'পার্থক্য' : 'Tip'), findsOneWidget);
      expect(find.textContaining('example.org'), findsNWidgets(2));
      expect(t.takeException(), isNull);
    });
  }
  testWidgets('no dead controls for empty or single-source story', (t) async {
    await t.pumpWidget(screen(sample(old: false)));
    expect(find.byType(TextButton), findsNothing);
    await t.pumpWidget(screen(
        sample(brief: {'version': 1, 'status': 'single-source'}, old: false)));
    // Rudro 2026-12-19: single-source label is noise — hidden.
    expect(find.textContaining('One source'), findsNothing);
    expect(find.textContaining('একটি উৎস'), findsNothing);
    expect(find.byType(TextButton), findsNothing);
  });
  testWidgets('switching story clears answers and review queue', (t) async {
    await t.pumpWidget(screen(sample()));
    await tap(t, 'Practise · 2 cards');
    await tap(t, 'Reveal answer');
    await t.pumpWidget(screen(sample(brief: payload)));
    expect(find.text('One'), findsNothing);
    expect(find.text('Practise · 3 cards'), findsOneWidget);
  });
}
