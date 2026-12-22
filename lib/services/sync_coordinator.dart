/// Auto-sync coordinator (Stage 1 foreground, 2026-12-21).
///
/// One single-flight, throttled entry point for every edition sync
/// trigger: cold start, lifecycle resume, while-open periodic tick,
/// pull-to-refresh, Profile manual check, notification tap.
///
/// Rules (AUTO-SYNC-DESIGN §4):
/// * Concurrent triggers JOIN the in-flight check — never a second
///   concurrent download (the old code had no guard at all).
/// * Automatic reasons (resume/periodic) are throttled: 15 minutes,
///   shortened to 5 minutes in the morning window (07:30–10:30
///   Asia/Dhaka) while today's edition is not yet held — publish /
///   CDN lag then resolves in minutes.
/// * Consecutive failures back the automatic interval off
///   (15 → 30 → 60 min cap), reset on success.
/// * Manual reasons (pull/Profile/cold start/tap) always run.
/// * Resume/periodic use the index-ETag fast path; manual and the
///   first cold-start check of each Dhaka day always full-walk, so
///   corrections can never hide behind a 304 for more than a day.
/// * Low-data on + automatic reason = notify-only: the index is
///   read, a newer edition is reported, nothing is downloaded.
///   Manual/cold-start behaviour is unchanged.
/// * Throttle state is persisted, so process death does not reset
///   it and Stage 2 reads the same truth.
///
/// Never throws.
library;

import 'package:shared_preferences/shared_preferences.dart';

import 'edition_download_service.dart';

enum SyncReason {
  coldStart,
  resume,
  periodic,
  pullRefresh,
  manualProfile,
  notificationTap,
}

extension SyncReasonX on SyncReason {
  bool get isAutomatic =>
      this == SyncReason.resume || this == SyncReason.periodic;
}

/// What one coordinated sync should do, decided by the coordinator
/// and executed by the runner (loader.refreshEditions in prod).
class SyncPlan {
  final SyncReason reason;

  /// Index-ETag conditional check (one request when unchanged).
  final bool fastPath;

  /// False under low-data automatic sync: discover, don't download.
  final bool downloadNew;

  const SyncPlan({
    required this.reason,
    required this.fastPath,
    required this.downloadNew,
  });
}

typedef SyncRunner = Future<EditionDownloadResult> Function(SyncPlan plan);

class SyncCoordinator {
  SyncCoordinator({
    required SyncRunner runner,
    DateTime Function()? now,
    Future<bool> Function()? lowDataOn,
    String? Function()? newestHeldDate,
    Future<void> Function(EditionDownloadResult result, SyncPlan plan)?
        onComplete,
  })  : _runner = runner,
        _now = now ?? DateTime.now,
        _lowDataOn = lowDataOn ?? (() async => false),
        _newestHeldDate = newestHeldDate ?? (() => null),
        _onComplete = onComplete;

  final SyncRunner _runner;
  final DateTime Function() _now;
  final Future<bool> Function() _lowDataOn;
  final String? Function() _newestHeldDate;
  final Future<void> Function(EditionDownloadResult, SyncPlan)? _onComplete;

  Future<EditionDownloadResult?>? _inFlight;

  static const kLastAttempt = 'sync_last_attempt_at';
  static const kLastSuccess = 'sync_last_success_at';
  static const kLastNewest = 'sync_last_newest_date';
  static const kFailures = 'sync_consecutive_failures';
  static const kLastFullWalkDay = 'sync_last_full_walk_day';

  static const normalThrottle = Duration(minutes: 15);
  static const morningThrottle = Duration(minutes: 5);
  static const maxBackoff = Duration(minutes: 60);

  /// Asia/Dhaka is fixed UTC+6 (no DST since 2009), so Dhaka wall
  /// time is computable without a timezone database.
  static DateTime dhakaTime(DateTime instant) =>
      instant.toUtc().add(const Duration(hours: 6));

  static String dhakaDateString(DateTime instant) {
    final d = dhakaTime(instant);
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  /// Morning window 07:30–10:30 Dhaka while today's edition is not
  /// yet held: the publish-lag window where 5-minute retries pay.
  static bool inMorningWindow(DateTime instant, String? newestHeld) {
    final d = dhakaTime(instant);
    final minutes = d.hour * 60 + d.minute;
    if (minutes < 7 * 60 + 30 || minutes >= 10 * 60 + 30) return false;
    final today = dhakaDateString(instant);
    return newestHeld == null || newestHeld.compareTo(today) < 0;
  }

  /// Automatic-check interval given failure backoff + morning window.
  static Duration throttleFor({
    required DateTime instant,
    required String? newestHeld,
    required int consecutiveFailures,
  }) {
    var base = inMorningWindow(instant, newestHeld)
        ? morningThrottle
        : normalThrottle;
    for (var i = 0; i < consecutiveFailures && base < maxBackoff; i++) {
      base *= 2;
    }
    return base > maxBackoff ? maxBackoff : base;
  }

  bool get isSyncing => _inFlight != null;

  /// Runs (or joins) a sync. Returns null when an automatic check
  /// is throttled away — no network happened.
  Future<EditionDownloadResult?> sync({required SyncReason reason}) {
    final running = _inFlight;
    if (running != null) return running; // join, never duplicate
    late final Future<EditionDownloadResult?> future;
    future = () async {
      try {
        return await _sync(reason);
      } finally {
        // Clear BEFORE this future completes, so the next trigger
        // after an await starts fresh instead of joining a corpse.
        if (identical(_inFlight, future)) _inFlight = null;
      }
    }();
    _inFlight = future;
    return future;
  }

  Future<EditionDownloadResult?> _sync(SyncReason reason) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = _now();
      if (reason.isAutomatic) {
        final lastAttemptMs = prefs.getInt(kLastAttempt);
        if (lastAttemptMs != null) {
          final last = DateTime.fromMillisecondsSinceEpoch(lastAttemptMs);
          final interval = throttleFor(
            instant: now,
            newestHeld: _newestHeldDate(),
            consecutiveFailures: prefs.getInt(kFailures) ?? 0,
          );
          if (now.difference(last) < interval) return null;
        }
      }
      await prefs.setInt(kLastAttempt, now.millisecondsSinceEpoch);

      final todayDhaka = dhakaDateString(now);
      final firstFullWalkToday =
          prefs.getString(kLastFullWalkDay) != todayDhaka;
      final fastPath = reason.isAutomatic && !firstFullWalkToday;
      final lowData = reason.isAutomatic && await _lowDataOn();
      final plan = SyncPlan(
        reason: reason,
        fastPath: fastPath,
        downloadNew: !lowData,
      );
      final result = await _runner(plan);
      if (result.ok) {
        await prefs.setInt(kLastSuccess, _now().millisecondsSinceEpoch);
        await prefs.setInt(kFailures, 0);
        if (!fastPath && plan.downloadNew) {
          await prefs.setString(kLastFullWalkDay, todayDhaka);
        }
        final newest = result.newestRemoteDate ?? _newestHeldDate();
        if (newest != null && newest.isNotEmpty) {
          await prefs.setString(kLastNewest, newest);
        }
      } else {
        await prefs.setInt(kFailures, (prefs.getInt(kFailures) ?? 0) + 1);
      }
      if (_onComplete != null) {
        try {
          await _onComplete(result, plan);
        } catch (_) {
          // Arming Stage 2 must never break sync.
        }
      }
      return result;
    } catch (_) {
      return const EditionDownloadResult(error: 'network');
    }
  }
}
