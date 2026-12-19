/// Day-of-month tile (2.1): a sharp square tile with a 2 px ink
/// border and the day number in serif ('২০' in Bangla, '20' in
/// English). Used wherever a list has one row per edition date
/// (Current Affairs, English), so long date lists scan by number
/// instead of repeating an icon.
///
/// [filled] switches to the solid primary state (e.g. while that day
/// is expanded): Primary Dark fill, white text (11.11:1). Unfilled
/// is surface with accent text and the same 2 px frame. A malformed
/// date renders an empty tile rather than throwing.
library;

import 'package:flutter/material.dart';

import '../data/strings.dart';
import 'app_theme.dart';

/// Day of month as display text, or '' for a malformed date.
String dayOfMonthText(String isoDate, String lang) {
  final parts = isoDate.split('-');
  if (parts.length != 3) return '';
  final day = int.tryParse(parts[2]);
  if (day == null) return '';
  return lang == 'en' ? '$day' : toBnDigits('$day');
}

class DayTile extends StatelessWidget {
  final String isoDate;
  final String lang;
  final bool filled;

  const DayTile({
    super.key,
    required this.isoDate,
    required this.lang,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final primary = AppColors.primaryFor(brightness);
    return ExcludeSemantics(
      // The row's own text carries the full date; the tile is visual.
      child: AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.curve,
        width: 46,
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: filled
              ? primary
              : AppColors.surfaceFor(brightness),
          border: Border.all(
            color: AppColors.inkFor(brightness),
            width: AppShapes.hairlineWidth,
          ),
        ),
        child: Padding(
          // FittedBox scaleDown (sweep 2026-11-28): at 200% text a
          // two-digit day ("28", "26") is wider than the 46px tile
          // and clipped to its first digit. It now shrinks to fit
          // instead — the same pattern the Profile stat values
          // already use. At 1.0x every day fits, so nothing scales.
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              dayOfMonthText(isoDate, lang),
              style: AppType.rowHeadline.copyWith(
                height: 1.2,
                color: filled ? Colors.white : AppColors.accentFor(brightness),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
