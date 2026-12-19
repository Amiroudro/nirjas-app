/// Forgetting Forecast (2026-11-27): the morning card on Today that
/// turns the due review queue into one personal number.
///
/// HONESTY RULE — the number is NOT a prediction of the future and
/// NOT neuroscience. It is a count, computed from the reader's own
/// SRS model, of items due for review today:
///
///   due today + overdue + items whose 1/7/30-day interval expires
///   today (words, recall prompts, Mistake Bank items, Living Facts).
///
/// It IS the due queue ([AppState.dueReviewQueue]) — same items,
/// same order, same dedup — only counted and labelled. The card
/// labels it "due for review today" and says plainly where the
/// number comes from. The weather style (sun/cloud + a risk word)
/// is presentation only.
///
/// Pure functions over [AppState]; nothing here edits state.
library;

import '../data/word_display.dart';
import '../models.dart';
import '../state/app_state.dart';

/// One row of the forecast: one due queue item, with a display
/// title and whether it is overdue (due before today).
class ForecastItem {
  /// 'word' | 'recall' | 'mistake' | 'fact' — same kinds as
  /// [ReviewQueueItem.kind].
  final String kind;

  /// The queue item's key (word key, recall key, mistake key…).
  final String key;

  /// Display title: headword (Title Case) for words, the question
  /// for recall prompts and mistakes, the fact id for facts.
  final String title;

  /// Small second line: edition date / due date context.
  final String subtitle;

  /// 'yyyy-MM-dd' due date from the queue.
  final String due;

  /// True when [due] is before today.
  final bool isOverdue;

  /// The underlying queue item, so the card can open its review
  /// directly (the coordinator wires the tap to the Revision Deck).
  final ReviewQueueItem queueItem;

  const ForecastItem({
    required this.kind,
    required this.key,
    required this.title,
    required this.subtitle,
    required this.due,
    required this.isOverdue,
    required this.queueItem,
  });
}

/// The whole morning forecast for one day.
class ForgettingForecast {
  /// Every item due for review today, overdue first (same order as
  /// [AppState.dueReviewQueue]).
  final List<ForecastItem> items;

  /// Items whose due date is today (interval expires today).
  final int dueTodayCount;

  /// Items whose due date is already past.
  final int overdueCount;

  /// The day this forecast is for ('yyyy-MM-dd').
  final String date;

  const ForgettingForecast({
    required this.items,
    required this.dueTodayCount,
    required this.overdueCount,
    required this.date,
  });

  /// The headline number: due today + overdue. Nothing else.
  int get total => items.length;

  /// True when nothing is due — a clear morning.
  bool get isClear => items.isEmpty;

  /// Counts per kind, e.g. {'word': 3, 'mistake': 1}.
  Map<String, int> get countsByKind {
    final out = <String, int>{};
    for (final item in items) {
      out[item.kind] = (out[item.kind] ?? 0) + 1;
    }
    return out;
  }

  /// Weather-style risk word. Presentation only — it describes how
  /// many items are due, never a chance of forgetting.
  String get riskLevel => forecastRiskLevel(total);
}

/// Risk word for a due count. Thresholds are arbitrary display
/// bands, stated in the UI as "N things due", never as a
/// probability.
String forecastRiskLevel(int total) {
  if (total <= 0) return 'clear';
  if (total <= 4) return 'low';
  if (total <= 9) return 'moderate';
  return 'high';
}

String _isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// Builds the forecast for [now] (default: today) from the state's
/// own due queue. The count equals [AppState.dueReviewQueue]
/// exactly — the forecast adds labels, never items.
ForgettingForecast buildForgettingForecast(
  AppState state, {
  DateTime? now,
}) {
  final today = DateTime(
    (now ?? DateTime.now()).year,
    (now ?? DateTime.now()).month,
    (now ?? DateTime.now()).day,
  );
  final todayIso = _isoDate(today);
  final queue = state.dueReviewQueue(now: now);
  // Prompt text for recall items, looked up once from the state's
  // own free-recall prompts (verbatim story data, nothing invented).
  final prompts = <String, FreeRecallPrompt>{};
  for (final p in state.freeRecallPrompts()) {
    prompts[p.key] = p;
  }
  final items = <ForecastItem>[];
  var dueToday = 0;
  var overdue = 0;
  for (final q in queue) {
    final dueDate = DateTime.tryParse(q.due);
    final isOverdue =
        dueDate != null && DateTime(dueDate.year, dueDate.month, dueDate.day)
            .isBefore(today);
    if (isOverdue) {
      overdue++;
    } else {
      dueToday++;
    }
    String title;
    String subtitle;
    switch (q.kind) {
      case 'word':
        title = titleCase(q.headword ?? q.key);
        subtitle = q.editionDate ?? '';
      case 'recall':
        final prompt = prompts[q.key];
        title = prompt?.question ?? q.key;
        subtitle = q.editionDate ?? '';
      case 'mistake':
        title = q.mistake?.question ?? q.key;
        subtitle = q.editionDate ?? '';
      case 'fact':
        // A Living Fact due for revision: show the fact's own claim
        // in the current language — NEVER the internal queue key
        // ('fact:garment-min-wage-v1'), which leaked onto Home as
        // visible Latin text (phase4 tab pumps, 2026-11-27).
        final factId =
            q.key.startsWith('fact:') ? q.key.substring(5) : q.key;
        FactLedgerEntry? factEntry;
        for (final e in state.factLedger) {
          if (e.id == factId) {
            factEntry = e;
            break;
          }
        }
        if (factEntry == null) {
          title = q.key;
        } else if (state.lang == 'bn') {
          title = factEntry.claimBn;
        } else {
          final en = factEntry.claimEn;
          title = en != null && en.trim().isNotEmpty
              ? en
              : factEntry.claimBn;
        }
        subtitle = q.editionDate ?? '';
      default:
        title = q.key;
        subtitle = q.editionDate ?? '';
    }
    items.add(ForecastItem(
      kind: q.kind,
      key: q.key,
      title: title,
      subtitle: subtitle,
      due: q.due,
      isOverdue: isOverdue,
      queueItem: q,
    ));
  }
  return ForgettingForecast(
    items: items,
    dueTodayCount: dueToday,
    overdueCount: overdue,
    date: todayIso,
  );
}
