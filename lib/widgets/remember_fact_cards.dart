/// "মনে রাখুন" (Remember) fact flashcards (redesign 2026-12-15).
///
/// Each card is a tap-to-reveal flashcard: it first shows ONLY the
/// question (the tile's question-first label), and a tap reveals
/// the big answer plus its explanation. A second tap hides it
/// again, so the reader can self-test repeatedly. Cards are
/// coloured by fact type — money green, dates blue, percentages
/// orange, people purple, anything else the story text accent —
/// with a small type chip so the colour is never the only signal.
///
/// Adaptive (Rudro 2026-11-29): question, answer and explanation
/// all wrap in full — no maxLines, no ellipsis on essential
/// content — and the card sizes to its content. Above 1.3x text
/// scale the 2-column grid goes single-column, as before. The
/// whole card is one accessible tap target (button semantics with
/// the question and the reveal/hide action named).
library;

import 'package:flutter/material.dart';

import '../data/story_layout.dart';
import '../data/strings.dart';
import 'app_theme.dart';

/// The fact type a Remember card is coloured by.
enum RememberFactType { money, date, percent, people, other }

const _bnMonths = [
  'জানুয়ারি',
  'ফেব্রুয়ারি',
  'মার্চ',
  'এপ্রিল',
  'মে',
  'জুন',
  'জুলাই',
  'আগস্ট',
  'সেপ্টেম্বর',
  'অক্টোবর',
  'নভেম্বর',
  'ডিসেম্বর',
];
const _enMonths = [
  'january',
  'february',
  'march',
  'april',
  'may',
  'june',
  'july',
  'august',
  'september',
  'october',
  'november',
  'december',
];

/// Classifies one fact tile for colouring. Pure and deterministic;
/// reads the label (question), the value (answer) and the source
/// sentence. Order matters: a percentage of money is a percentage,
/// a money figure with a year in its sentence is money, and a
/// "কবে/কখন/when" question is a date even when its answer is a
/// bare year.
RememberFactType rememberFactType(FactTile tile) {
  final label = tile.label.toLowerCase();
  final value = tile.displayValue.toLowerCase();
  final all = '$label $value ${tile.original?.toLowerCase() ?? ''}';

  if (value.contains('%') ||
      value.contains('শতাংশ') ||
      all.contains('percent')) {
    return RememberFactType.percent;
  }
  const moneyWords = [
    'টাকা',
    'ডলার',
    '৳',
    r'$',
    '€',
    '£',
    'taka',
    'dollar',
    'euro',
    'pound',
    'billion',
    'million',
    'বিলিয়ন',
    'মিলিয়ন',
    'কোটি',
    'লাখ',
    'lakh',
    'crore',
    ' tk',
    'usd',
    'bdt',
  ];
  // 'কোটি/লাখ/billion/million' alone can count people or things, so
  // they only count as money with a currency word nearby; the
  // currency words themselves always count.
  const currencyWords = [
    'টাকা',
    'ডলার',
    '৳',
    r'$',
    '€',
    '£',
    'taka',
    'dollar',
    'euro',
    'pound',
    'usd',
    'bdt',
  ];
  if (currencyWords.any(all.contains) ||
      (moneyWords.any(value.contains) &&
          (all.contains('বাজেট') ||
              all.contains('budget') ||
              all.contains('ঋণ') ||
              all.contains('loan') ||
              all.contains('রিজার্ভ') ||
              all.contains('reserve')))) {
    return RememberFactType.money;
  }
  final asksWhen = label.contains('কবে') ||
      label.contains('কখন') ||
      label.contains('তারিখ') ||
      label.contains('when') ||
      label.contains('date') ||
      label.contains('deadline');
  // Month/year must be in the ANSWER: a month named in the question
  // ("রেকর্ড নভেম্বর কত? ২ ডিগ্রি") does not make the fact a date.
  final hasMonth = _bnMonths.any(value.contains) ||
      _enMonths.any((m) => RegExp('\\b$m\\b').hasMatch(value));
  final hasYear = RegExp(r'(19|20|১৯|২০)[0-9০-৯]{2}').hasMatch(value);
  if (asksWhen || hasMonth || hasYear) return RememberFactType.date;

  const peopleWords = [
    'মানুষ',
    'ব্যক্তি',
    'জনগণ',
    'মন্ত্রী',
    'প্রধানমন্ত্রী',
    'রাষ্ট্রপতি',
    'চেয়ারম্যান',
    'নেতা',
    'কর্মকর্তা',
    'শিক্ষার্থী',
    'ছাত্র',
    'রোগী',
    'শ্রমিক',
    'কৃষক',
    'people',
    'person',
    'minister',
    'president',
    'chairman',
    'leader',
    'students',
    'workers',
    'patients',
  ];
  final asksWho = label.contains('কে?') ||
      label.endsWith(' কে') ||
      label.contains('কারা') ||
      label.contains('কতজন') ||
      RegExp(r'\bwho\b').hasMatch(label) ||
      RegExp(r'\bhow many (people|students|workers|patients)\b')
          .hasMatch(label);
  if (asksWho || peopleWords.any('$label $value'.contains)) {
    return RememberFactType.people;
  }
  return RememberFactType.other;
}

/// Card colour for a fact type, readable as text/border on the
/// card surface in both themes.
///
/// Light colours are the approved originals, unchanged. Dark
/// colours are harmonized with the active palette (P1): the
/// type hue is blended toward the palette's dark text accent so
/// tiles sit with the theme instead of glowing against it, then
/// lightened if needed to keep ≥4.5:1 contrast on the dark
/// surface (readability is never traded for harmony).
Color rememberFactColor(RememberFactType type, Brightness brightness) {
  if (brightness == Brightness.light) {
    return switch (type) {
      RememberFactType.money => const Color(0xFF177245),
      RememberFactType.date => const Color(0xFF1D4ED8),
      RememberFactType.percent => const Color(0xFFB45309),
      RememberFactType.people => const Color(0xFF6D28D9),
      RememberFactType.other => AppColors.storyTextAccentFor(brightness),
    };
  }
  final base = switch (type) {
    RememberFactType.money => const Color(0xFF4ADE80),
    RememberFactType.date => const Color(0xFF7FB2FF),
    RememberFactType.percent => const Color(0xFFFFB020),
    RememberFactType.people => const Color(0xFFC4A6FF),
    RememberFactType.other => AppColors.storyTextAccentFor(brightness),
  };
  final harmonized =
      Color.lerp(base, AppColors.currentPalette.darkTextAccent, 0.28)!;
  return _ensureContrast(
      harmonized, AppColors.surfaceFor(brightness), 4.5);
}

/// WCAG contrast ratio between two colours.
double rememberContrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

Color _ensureContrast(Color color, Color background, double minRatio) {
  var result = color;
  // Lighten toward white in small steps until readable. Bounded:
  // white on the dark surface always passes.
  for (var i = 0; i < 20; i++) {
    if (rememberContrastRatio(result, background) >= minRatio) break;
    result = Color.lerp(result, Colors.white, 0.12)!;
  }
  return result;
}

String _typeLabel(RememberFactType type, String lang) {
  final bn = lang == 'bn';
  return switch (type) {
    RememberFactType.money => bn ? 'টাকা' : 'Money',
    RememberFactType.date => bn ? 'তারিখ' : 'Date',
    RememberFactType.percent => bn ? 'শতাংশ' : 'Percent',
    RememberFactType.people => bn ? 'মানুষ' : 'People',
    RememberFactType.other => bn ? 'তথ্য' : 'Fact',
  };
}

/// True when [value] reads as a figure (starts with a digit or a
/// currency sign) and so takes the big-answer layout.
bool _isFigureValue(String value) {
  var t = value.trim();
  if (t.startsWith('প্রায় ')) t = t.substring('প্রায় '.length).trimLeft();
  if (t.toLowerCase().startsWith('around ')) {
    t = t.substring('around '.length).trimLeft();
  }
  if (t.isEmpty) return false;
  final first = t[0];
  final code = first.codeUnitAt(0);
  return (code >= 0x30 && code <= 0x39) ||
      '০১২৩৪৫৬৭৮৯'.contains(first) ||
      r'$৳€£'.contains(first);
}

/// The Remember flashcards grid. Replaces the old always-visible
/// fact tiles; the stickers under "In one line" are unchanged.
class RememberFactCards extends StatefulWidget {
  final List<FactTile> tiles;
  final String lang;

  const RememberFactCards({super.key, required this.tiles, required this.lang});

  @override
  State<RememberFactCards> createState() => _RememberFactCardsState();
}

class _RememberFactCardsState extends State<RememberFactCards> {
  final Set<int> _revealed = {};

  String get _tilesKey =>
      widget.tiles.map((t) => '${t.label}|${t.displayValue}').join('~');

  @override
  void didUpdateWidget(RememberFactCards oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A different story's tiles start hidden again.
    final oldKey =
        oldWidget.tiles.map((t) => '${t.label}|${t.displayValue}').join('~');
    if (oldKey != _tilesKey) _revealed.clear();
  }

  @override
  Widget build(BuildContext context) {
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    if (largeText) {
      return Column(
        children: [
          for (var i = 0; i < widget.tiles.length; i++)
            Padding(
              padding: EdgeInsets.only(
                bottom: i + 1 < widget.tiles.length ? AppSpacing.s12 : 0,
              ),
              child: _card(i),
            ),
        ],
      );
    }
    final rows = <Widget>[];
    for (var i = 0; i < widget.tiles.length; i += 2) {
      final pair = widget.tiles.skip(i).take(2).toList();
      rows.add(
        Padding(
          padding: EdgeInsets.only(
            bottom: i + AppSpacing.s2 < widget.tiles.length ? AppSpacing.s12 : 0,
          ),
          // IntrinsicHeight: the Row lives inside a scroll view
          // (unbounded height), so stretch alone crashes layout.
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var j = 0; j < pair.length; j++) ...[
                  if (j > 0) const SizedBox(width: AppSpacing.s12),
                  Expanded(child: _card(i + j)),
                ],
                if (pair.length == 1) const Expanded(child: SizedBox.shrink()),
              ],
            ),
          ),
        ),
      );
    }
    return Column(children: rows);
  }

  Widget _card(int index) {
    final tile = widget.tiles[index];
    final lang = widget.lang;
    final bn = lang == 'bn';
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final secondary = AppColors.secondaryFor(brightness);
    final type = rememberFactType(tile);
    final color = rememberFactColor(type, brightness);
    final revealed = _revealed.contains(index);
    final question = tile.label.trim();
    final hint = revealed
        ? (bn ? 'ট্যাপ করে লুকান' : 'Tap to hide')
        : (bn ? 'ট্যাপ করে উত্তর দেখুন' : 'Tap to reveal answer');
    final isFigure = tile.isNumeric && _isFigureValue(tile.displayValue);

    void toggle() => setState(() {
          if (revealed) {
            _revealed.remove(index);
          } else {
            _revealed.add(index);
          }
        });

    return Semantics(
      button: true,
      label: [
        if (question.isNotEmpty) storyDigits(question, lang),
        _typeLabel(type, lang),
        hint,
        if (revealed) storyDigits(tile.displayValue, lang),
      ].join('. '),
      onTap: toggle,
      child: Material(
        color: AppColors.surfaceFor(brightness),
        child: InkWell(
          onTap: toggle,
          child: Container(
            constraints: const BoxConstraints(minHeight: 72),
            decoration: BoxDecoration(
              // Fill is required: without it the opaque hard
              // shadow paints through the whole card interior
              // and swallows the ink text.
              color: AppColors.surfaceFor(brightness),
              border: Border.all(color: color, width: 2),
              boxShadow: [
                BoxShadow(
                  color: AppColors.shadowColorFor(brightness),
                  offset: const Offset(3, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(height: 6, color: color),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.cardPadding),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Type chip: colour is never the only signal.
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.s8,
                          vertical: AppSpacing.s2,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(color: color, width: 1.5),
                        ),
                        child: Text(
                          _typeLabel(type, lang),
                          style: AppType.label.copyWith(color: color),
                        ),
                      ),
                      if (question.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.s8),
                        Text(
                          storyDigits(question, lang),
                          style: AppType.title.copyWith(color: ink),
                        ),
                      ],
                      // No AnimatedSize here: it mis-measures inside
                      // the IntrinsicHeight grid row and overflows.
                      // The reveal is instant; the card grows to fit.
                      if (revealed) ...[
                        const SizedBox(height: AppSpacing.s8),
                        Text(
                          storyDigits(tile.displayValue, lang),
                          style: isFigure
                              ? AppType.display.copyWith(color: color)
                              : AppType.title.copyWith(
                                  color: color,
                                  fontWeight: FontWeight.w800,
                                ),
                        ),
                        if (tile.explanation != null) ...[
                          const SizedBox(height: AppSpacing.s4),
                          Text(
                            storyDigits(tile.explanation!, lang),
                            style: AppType.caption.copyWith(color: secondary),
                          ),
                        ],
                      ],
                      const SizedBox(height: AppSpacing.s8),
                      Row(
                        children: [
                          Icon(
                            revealed
                                ? Icons.visibility_off_outlined
                                : Icons.touch_app_outlined,
                            size: 16,
                            color: secondary,
                          ),
                          const SizedBox(width: AppSpacing.s4),
                          Expanded(
                            child: Text(
                              hint,
                              style: AppType.caption.copyWith(color: secondary),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
