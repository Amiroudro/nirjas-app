/// Low-data mode (Addendum §7/§8, Worker 4, 2026-11-26).
///
/// A small persisted on/off switch. When ON, the story screen must
/// not load banner images (the typographic banner is shown instead)
/// and must prefer text-first rendering.
///
/// API for other screens (Worker 6's Profile/Progress screen calls
/// the same API for its toggle — no second copy of this switch):
/// ```dart
/// await LowDataService.instance.init(); // once, before first read
/// final on = LowDataService.instance.isLowData;
/// await LowDataService.instance.setLowData(true);
/// LowDataService.instance.notifier.addListener(...); // rebuild on change
/// ```
/// Persisted in SharedPreferences under key 'low_data_mode'
/// (default off). No network, no backend.
library;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LowDataService {
  /// SharedPreferences key. Other code must read through this
  /// service, never the raw key, so the switch stays single-source.
  static const String prefsKey = 'low_data_mode';

  static final LowDataService instance = LowDataService._();

  LowDataService._();

  /// Notifies listeners whenever the mode changes (toggle UI can
  /// listen instead of polling [isLowData]).
  final ValueNotifier<bool> notifier = ValueNotifier<bool>(false);

  SharedPreferences? _prefs;
  bool _loaded = false;

  /// True when low-data mode is on. False until [init] has run —
  /// callers that need the stored value must await [init] first.
  bool get isLowData => notifier.value;

  /// Loads the stored value once. Safe to call repeatedly.
  Future<void> init() async {
    if (_loaded) return;
    _prefs = await SharedPreferences.getInstance();
    notifier.value = _prefs!.getBool(prefsKey) ?? false;
    _loaded = true;
  }

  /// Persists and publishes the new value.
  Future<void> setLowData(bool value) async {
    await init();
    notifier.value = value;
    await _prefs!.setBool(prefsKey, value);
  }
}
