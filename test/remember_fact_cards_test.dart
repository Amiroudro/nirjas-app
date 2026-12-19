/// Remember flashcards (2026-12-15): tap-to-reveal + colour by type.
/// Run with `flutter test test/remember_fact_cards_test.dart`.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirjas/data/story_layout.dart';
import 'package:nirjas/widgets/remember_fact_cards.dart';

FactTile tile(String label, String value,
        {String? original, String? explanation}) =>
    FactTile(
      label: label,
      value: value,
      original: original,
      isNumeric: true,
      displayValue: value,
      explanation: explanation,
    );

void main() {
  group('remember fact type classification', () {
    test('money is green type', () {
      expect(
        rememberFactType(tile('চলতি হিসাবের ঘাটতি কত?', '২ বিলিয়ন ডলার')),
        RememberFactType.money,
      );
      expect(
        rememberFactType(tile('বাজেট কত?', '৫০০ কোটি টাকা')),
        RememberFactType.money,
      );
      expect(
        rememberFactType(tile('How much?', r'$428 million')),
        RememberFactType.money,
      );
    });

    test('percent wins over money and year', () {
      expect(
        rememberFactType(tile('মূল্যস্ফীতি কত?', '১০.৯%')),
        RememberFactType.percent,
      );
      expect(
        rememberFactType(tile('চলতি অর্থবছর কত?', '৪.৪%')),
        RememberFactType.percent,
      );
    });

    test('dates: when-question, month name, bare year', () {
      expect(
        rememberFactType(tile('নির্বাচন কবে?', '১২ ফেব্রুয়ারি ২০২৭')),
        RememberFactType.date,
      );
      expect(
        rememberFactType(tile('When is the deadline?', '30 June 2027')),
        RememberFactType.date,
      );
      expect(
        rememberFactType(tile('কোন সালে?', '২০২৭')),
        RememberFactType.date,
      );
    });

    test('people: who-question and people counts', () {
      expect(
        rememberFactType(tile('নতুন চেয়ারম্যান কে?', 'ড. আহসান মনসুর')),
        RememberFactType.people,
      );
      expect(
        rememberFactType(tile('কতজন মানুষ?', '১,৫০০-এর বেশি')),
        RememberFactType.people,
      );
    });

    test('other facts fall back', () {
      expect(
        rememberFactType(tile('রেকর্ড নভেম্বর কত?', '২ ডিগ্রি সেলসিয়াস',
            original: '২ ডিগ্রি সেলসিয়াস')),
        RememberFactType.other,
      );
    });

    test('colours differ per type in light and dark', () {
      for (final brightness in Brightness.values) {
        final colors = {
          for (final t in RememberFactType.values)
            rememberFactColor(t, brightness),
        };
        expect(colors.length, RememberFactType.values.length,
            reason: 'every type has its own colour ($brightness)');
      }
      expect(
        rememberFactColor(RememberFactType.money, Brightness.light),
        isNot(rememberFactColor(RememberFactType.money, Brightness.dark)),
      );
    });
  });

  group('remember flashcards widget', () {
    Future<void> pumpCards(
      WidgetTester tester,
      List<FactTile> tiles, {
      Brightness brightness = Brightness.light,
      String lang = 'bn',
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: Scaffold(
            body: SingleChildScrollView(
              child: RememberFactCards(tiles: tiles, lang: lang),
            ),
          ),
        ),
      );
    }

    testWidgets('question first, answer hidden until tap, tap hides again',
        (tester) async {
      await pumpCards(tester, [
        tile('চলতি হিসাবের ঘাটতি কত?', '২ বিলিয়ন ডলার',
            explanation: 'আগের বছর ছিল ১.০৩ বিলিয়ন ডলার।'),
        tile('মূল্যস্ফীতি কত?', '১০.৯%'),
      ]);
      // Question + hint + type chip visible; answers hidden.
      expect(find.text('চলতি হিসাবের ঘাটতি কত?'), findsOneWidget);
      expect(find.text('টাকা'), findsOneWidget);
      expect(find.text('শতাংশ'), findsOneWidget);
      expect(find.text('ট্যাপ করে উত্তর দেখুন'), findsNWidgets(2));
      expect(find.text('২ বিলিয়ন ডলার'), findsNothing);
      expect(find.text('১০.৯%'), findsNothing);

      // Tap the money card: big answer + explanation appear, the
      // other card stays hidden.
      await tester.tap(find.text('চলতি হিসাবের ঘাটতি কত?'));
      await tester.pumpAndSettle();
      expect(find.text('২ বিলিয়ন ডলার'), findsOneWidget);
      expect(find.text('আগের বছর ছিল ১.০৩ বিলিয়ন ডলার।'), findsOneWidget);
      expect(find.text('১০.৯%'), findsNothing);
      expect(find.text('ট্যাপ করে লুকান'), findsOneWidget);

      // Tap again: hidden again (self-test loop).
      await tester.tap(find.text('চলতি হিসাবের ঘাটতি কত?'));
      await tester.pumpAndSettle();
      expect(find.text('২ বিলিয়ন ডলার'), findsNothing);
    });

    testWidgets('long question/answer wrap in full, no ellipsis',
        (tester) async {
      const longQuestion =
          'চলতি অর্থবছরের প্রথম চার মাসে আমদানি ঋণপত্র খোলার পরিমাণ আগের বছরের একই সময়ের তুলনায় কত শতাংশ বেড়েছে?';
      const longAnswer = '৪০.৭৫ শতাংশ বেড়ে ২৮.৫০ বিলিয়ন ডলারে দাঁড়িয়েছে';
      await pumpCards(tester, [tile(longQuestion, longAnswer)]);
      final questionText = tester.widget<Text>(find.text(longQuestion));
      expect(questionText.maxLines, isNull);
      expect(questionText.overflow, isNot(TextOverflow.ellipsis));
      await tester.tap(find.text(longQuestion));
      await tester.pumpAndSettle();
      final answerText = tester.widget<Text>(find.text(longAnswer));
      expect(answerText.maxLines, isNull);
      expect(answerText.overflow, isNot(TextOverflow.ellipsis));
      expect(tester.takeException(), isNull);
    });

    testWidgets('works in dark mode and English', (tester) async {
      await pumpCards(
        tester,
        [tile('When is the deadline?', '30 June 2027')],
        brightness: Brightness.dark,
        lang: 'en',
      );
      expect(find.text('Date'), findsOneWidget);
      expect(find.text('Tap to reveal answer'), findsOneWidget);
      await tester.tap(find.text('When is the deadline?'));
      await tester.pumpAndSettle();
      expect(find.text('30 June 2027'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('card exposes button semantics naming question + action',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pumpCards(tester, [tile('মূল্যস্ফীতি কত?', '১০.৯%')]);
      expect(
        find.bySemanticsLabel(RegExp('মূল্যস্ফীতি কত.*ট্যাপ করে উত্তর দেখুন')),
        findsOneWidget,
      );
      handle.dispose();
    });
  });
}
