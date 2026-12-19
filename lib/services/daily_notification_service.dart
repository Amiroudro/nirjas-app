/// Daily edition notification (2026-12-10, Rudro's request).
///
/// Local only — flutter_local_notifications, no Firebase, no server,
/// no paid service. One notification per genuinely new daily
/// newspaper ([EditionDownloadResult.notifiable]: newly added AND
/// newer than everything the phone already held), shown when the
/// update check ([EditionDownloadService.checkForUpdates]) saves
/// it. Corrections to old editions and backfilled older dates never
/// notify. Never on every launch or every check, never a repeat
/// for the same date.
///
/// * Title: "নির্যাস", body: "আজকের সংবাদপত্র এসেছে — পড়তে ট্যাপ করুন".
/// * Tapping opens the app (home, which shows the newest edition).
/// * Android channel: id 'nirjas_daily', name 'Daily newspaper'.
/// * POST_NOTIFICATIONS (Android 13+) is requested at startup and a
///   denial is handled gracefully: notifying is skipped, never a
///   crash, never a block on the download.
///
/// Every method never throws: a failure to initialise, a denied
/// permission, or a show failure just means no notification.
library;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class DailyNotificationService {
  DailyNotificationService._();

  static final DailyNotificationService instance = DailyNotificationService._();

  /// Android notification channel for the daily newspaper.
  static const String channelId = 'nirjas_daily';
  static const String channelName = 'Daily newspaper';

  static const String title = 'নির্যাস';
  static const String body = 'আজকের সংবাদপত্র এসেছে — পড়তে ট্যাপ করুন';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _ready = false;
  bool _canNotify = false;

  /// True once [init] has run successfully and the app may notify
  /// (plugin initialised and, on Android 13+, permission granted).
  bool get canNotify => _ready && _canNotify;

  /// Initialise the plugin, create the Android channel, and request
  /// the notification permission on Android 13+. Call once at app
  /// startup, before the first update check can fire. Never throws.
  Future<void> init() async {
    if (_ready) return; // one init (and one permission prompt) per run
    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      );
      final ok = await _plugin.initialize(settings);
      if (ok != true) {
        _ready = false;
        _canNotify = false;
        return;
      }
      _ready = true;
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        await android.createNotificationChannel(
          const AndroidNotificationChannel(
            channelId,
            channelName,
            description:
                'Notifies when a new daily newspaper (edition) is available.',
            importance: Importance.defaultImportance,
          ),
        );
        // Android 13+ (API 33+) needs a runtime permission. The call
        // returns null on older Android (no runtime permission there),
        // which counts as granted. A denial just disables notifying.
        final granted = await android.requestNotificationsPermission();
        _canNotify = granted != false;
      } else {
        // Non-Android platform: nothing to request; the plugin
        // handles its own permission flow (or has none).
        _canNotify = true;
      }
    } catch (_) {
      _ready = false;
      _canNotify = false;
    }
  }

  /// Show one notification for a newly downloaded edition [date]
  /// (YYYY-MM-DD). The notification id is derived from the date, so
  /// re-notifying the same date replaces (never duplicates) it.
  /// No-op when not initialised or permission was denied. Never throws.
  Future<void> notifyNewEdition(String date) async {
    if (!canNotify) return;
    try {
      final id = _notificationIdFor(date);
      await _plugin.show(
        id,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            channelDescription:
                'Notifies when a new daily newspaper (edition) is available.',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
        ),
        // The date rides as the payload so a future deep-link can
        // open that edition directly; today a tap opens the app.
        payload: date,
      );
    } catch (_) {
      // Never crash the download flow over a notification.
    }
  }

  /// One notification per newly downloaded edition date. Never throws.
  Future<void> notifyNewEditions(Iterable<String> dates) async {
    // Exactly one notification per date, oldest first, even if the
    // caller hands over a list with repeats.
    final unique = dates.toSet().toList()..sort();
    for (final date in unique) {
      await notifyNewEdition(date);
    }
  }

  /// Stable, unique id per edition date: YYYYMMDD as an int
  /// (e.g. 2026-12-10 -> 20261210). Falls back to a hash for a
  /// malformed date, so a bad date never crashes the call.
  static int _notificationIdFor(String date) {
    final digits = date.replaceAll('-', '');
    return int.tryParse(digits) ?? date.hashCode.abs();
  }
}
