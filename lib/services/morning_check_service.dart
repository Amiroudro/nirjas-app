/// Stage 2 background morning check — Dart side (2026-12-21).
///
/// Arms a native Kotlin JobScheduler job (~08:15 Asia/Dhaka daily,
/// inexact, network-constrained, persisted across reboot) that
/// fetches ONLY the editions index and posts the daily notification
/// only when a genuinely newer edition exists than the phone holds.
/// The download itself still happens through the existing Dart path
/// when the reader taps / next opens the app. No exact-alarm or
/// battery-optimization prompt, ever; a denied notification
/// permission makes the native post a silent no-op.
///
/// Zero new dependencies: a hand-written method channel in the
/// existing MainActivity house style.
library;

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'daily_notification_service.dart';
import 'edition_download_service.dart';
import 'low_data_service.dart';

class MorningCheckService {
  MorningCheckService._();
  static final MorningCheckService instance = MorningCheckService._();

  static const _channel = MethodChannel('com.nirjas.app/morning_check');

  /// Profile toggle: "সকালে নতুন সংস্করণের খবর" (default on).
  static const prefsKeyEnabled = 'morning_check_enabled';

  Future<bool> isEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(prefsKeyEnabled) ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Next 08:15 Asia/Dhaka strictly after [instant], as a UTC
  /// instant. Dhaka is fixed UTC+6. Mirrored in Kotlin
  /// (MorningCheckJobService) — keep the two in step.
  static DateTime nextMorningCheckUtc(DateTime instant) {
    final dhaka = instant.toUtc().add(const Duration(hours: 6));
    var candidateDhaka =
        DateTime.utc(dhaka.year, dhaka.month, dhaka.day, 8, 15);
    if (!candidateDhaka.isAfter(dhaka)) {
      candidateDhaka = candidateDhaka.add(const Duration(days: 1));
    }
    return candidateDhaka.subtract(const Duration(hours: 6));
  }

  /// (Re-)arms the native job with the current truth: index URL,
  /// newest held date, low-data flag, notification copy. Idempotent
  /// (same native job id) — called on boot, resume and after every
  /// successful sync, so OEM kills self-heal on next open.
  /// Never throws; on non-Android it is a silent no-op.
  Future<void> arm({required String? newestHeldDate}) async {
    try {
      if (!await isEnabled()) {
        await cancel();
        return;
      }
      await LowDataService.instance.init();
      await _channel.invokeMethod<void>('armMorningCheck', {
        'indexUrl': await EditionDownloadService.getEffectiveIndexUrl(),
        'newestHeldDate': newestHeldDate ?? '',
        'lowData': LowDataService.instance.isLowData,
        'title': DailyNotificationService.title,
        'body': DailyNotificationService.body,
        'channelId': DailyNotificationService.channelId,
        'channelName': DailyNotificationService.channelName,
      });
    } catch (_) {
      // No native side (tests/desktop) or channel failure: Stage 1
      // foreground sync still covers the reader.
    }
  }

  Future<void> cancel() async {
    try {
      await _channel.invokeMethod<void>('cancelMorningCheck');
    } catch (_) {}
  }

  /// Profile toggle. Off cancels the job immediately.
  Future<void> setEnabled(bool enabled,
      {required String? newestHeldDate}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefsKeyEnabled, enabled);
    } catch (_) {}
    if (enabled) {
      await arm(newestHeldDate: newestHeldDate);
    } else {
      await cancel();
    }
  }
}
