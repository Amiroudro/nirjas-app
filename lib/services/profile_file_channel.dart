/// Android file picker / share sheet / save-as for design
/// profiles (M3), via a platform channel — no new dependency.
///
/// Channel contract (`com.nirjas.app/profiles`, MainActivity):
/// * `pickProfileFile` → String? file contents (ACTION_OPEN_DOCUMENT,
///   read through ContentResolver, 512 KB native cap), null when
///   the reader cancels. Contents are untrusted: always run
///   `importDesignProfile` validation before use.
/// * `shareProfileFile` {name, content} → bool (writes to app
///   cache, ACTION_SEND application/json via the existing
///   FileProvider, native share sheet).
/// * `saveProfileFile` {name, content} → bool
///   (ACTION_CREATE_DOCUMENT; reader picks the destination).
/// All offline; no permission is required for any of these.
library;

import 'package:flutter/services.dart';

class ProfileFileChannel {
  static const MethodChannel _channel =
      MethodChannel('com.nirjas.app/profiles');

  const ProfileFileChannel();

  /// Opens the Android file picker; returns the chosen file's
  /// text, or null on cancel/unavailable.
  Future<String?> pickProfileFile() async {
    try {
      return await _channel.invokeMethod<String>('pickProfileFile');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Shares [content] as a file named [name] via the native
  /// share sheet. Returns false when unavailable.
  Future<bool> shareProfileFile(String name, String content) async {
    try {
      return await _channel.invokeMethod<bool>(
              'shareProfileFile', {'name': name, 'content': content}) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Saves [content] to a reader-chosen document (offline
  /// export to file). Returns false on cancel/unavailable.
  Future<bool> saveProfileFile(String name, String content) async {
    try {
      return await _channel.invokeMethod<bool>(
              'saveProfileFile', {'name': name, 'content': content}) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
