/// Downloads new editions from a remote index.json (Phase 5).
///
/// The URL is CONFIGURABLE, with a DEFAULT pointing at Rudro's
/// public GitHub Pages repo for editions:
/// https://amiroudro.github.io/nirjas-editions/editions/index.json
/// A URL stored in SharedPreferences (set in Profile) overrides the
/// default; clearing the stored URL restores the default. With the
/// default in place the app checks for new editions on launch and on
/// pull-to-refresh — no manual step needed.
///
/// Flow:
/// 1. Fetch the remote index.json (same shape as the bundled
///    assets/editions/index.json: {"editions": [{edition_date, file,
///    status, ...}]}).
/// 2. For each entry newer than the newest bundled edition, download
///    its file (relative URLs resolve against the index URL).
/// 2b. The NEWEST remote edition is always re-fetched, even when it
///    is already bundled or downloaded: a correction to today's
///    edition (same date, new content) must reach the phone, and the
///    loader prefers the downloaded copy over the bundled one.
///    Identical content is not rewritten and is not reported as
///    downloaded.
/// 2b2. An edition in the remote index that the phone does not hold
///    at all (not bundled, not downloaded) is always downloaded,
///    even when it is older than the newest edition — a backfilled
///    date (Dec 4-7, published after Dec 8 existed) must not leave
///    a permanent gap in the Editions list.
/// 2c. An edition ALREADY DOWNLOADED is re-checked on every update
///    check with a conditional GET (If-None-Match, using the ETag
///    stored from its last download). The server answers 304 when
///    nothing changed — a tiny response instead of a ~350 KB
///    re-download — and the new content is saved when it did change.
///    This is how a correction to an OLDER edition (same date, new
///    content) reaches the phone. Bundled-only editions (never
///    downloaded) still update via APK builds, not download, unless
///    they are the newest remote edition.
/// 3. Validate each download before saving: it must parse as JSON,
///    carry the required top-level keys, and parse through the same
///    [Edition.fromJson] the loader uses. Invalid downloads are
///    discarded, never saved.
/// 3b. Payload integrity (adopt item 4, 2026-12-19): every payload
///    is SHA-256 hashed. When the index declares a hash
///    (`sha256`/`bn_sha256`), a mismatch — or a malformed declared
///    hash — refuses the payload and keeps the last good copy.
///    The live index declares no hashes yet, so the hash of the
///    first good download is computed and stored instead, and a
///    short history of superseded hashes is kept per date: a
///    later payload that reverts to a superseded hash (rollback
///    to an older copy of the same date) is refused, while a
///    never-seen hash is accepted as a same-date correction.
///    The payload's own `edition_date` must equal the index
///    entry's date, so an older edition can never replace a
///    newer one. The loader re-checks the stored hash on disk,
///    so a corrupt downloaded file falls back to the bundled
///    edition instead of being trusted.
/// 4. Valid editions are saved under the app documents directory
///    (`downloaded_editions/data-YYYY-MM-DD.json`, plus the Bengali
///    overlay `bn-YYYY-MM-DD.json` when the server offers one — a
///    missing overlay is fine, it is optional like the bundled one).
/// 5. [loadEditions] (loader.dart) prefers a downloaded edition over
///    the bundled one with the same date.
///
/// On ANY failure — no connection, bad URL, non-200, invalid JSON,
/// invalid edition — the check returns a failure result and the app
/// keeps showing the bundled editions. Nothing here ever throws to
/// the UI: [checkForUpdates] catches everything and reports it.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/quiz_option_validity.dart';
import '../models.dart';
import '../utils/sha256.dart';

/// Result of one fetch: HTTP status, body text, and the ETag the
/// server sent (if any). A 304 (not modified) carries no body.
class FetchResult {
  final int statusCode;
  final String body;
  final String? etag;

  const FetchResult({
    required this.statusCode,
    required this.body,
    this.etag,
  });
}

/// The fetch function, injectable so tests can use a fake instead of
/// the real network. The default uses dart:io HttpClient (no `http`
/// package dependency). [ifNoneMatch] is the ETag from a previous
/// download of the same URL; the server answers 304 when the content
/// is unchanged.
typedef EditionFetcher = Future<FetchResult> Function(
  Uri url, {
  String? ifNoneMatch,
});

/// Result of one update check. Never throws; inspect the fields.
class EditionDownloadResult {
  /// Dates of editions downloaded and saved in this check. Includes
  /// corrections to editions the phone already held.
  final List<String> downloaded;

  /// Subset of [downloaded] the phone did not hold at all before
  /// this check (not bundled, not previously downloaded). A
  /// correction to an old edition is never in here.
  final List<String> newlyAdded;

  /// Subset of [newlyAdded] that is a genuinely new daily newspaper:
  /// newer than every edition the phone held before this check.
  /// Backfilled older dates (e.g. Dec 4-7 arriving after Dec 8) are
  /// newly added but NOT notifiable — the reader is not told
  /// "today's newspaper has arrived" for an old backfill or a
  /// correction. This is the list the daily notification uses.
  final List<String> notifiable;

  /// Dates of remote editions skipped (already bundled / already
  /// downloaded / not newer).
  final List<String> skipped;

  /// Human-readable reason when the check could not run at all
  /// (no URL, bad URL, no connection, bad index). Null on success.
  final String? error;

  /// True when no index URL is configured at all. Unreachable in
  /// practice now that [getEffectiveIndexUrl] always falls back to
  /// the default Pages URL; kept so a check can still report it.
  final bool notConfigured;

  /// True when the index-ETag fast path answered 304: the published
  /// index is byte-identical to the last full walk, so no edition
  /// file was fetched at all (auto-sync Stage 1, 2026-12-21).
  final bool unchangedFastPath;

  /// Newest edition date in the fetched remote index, when known.
  final String? newestRemoteDate;

  /// Dates newer than everything held that were NOT downloaded
  /// because this was a notify-only check (low-data automatic sync).
  /// The reader is told they exist; tapping / a manual check
  /// downloads through the normal validated path.
  final List<String> availableNewer;

  const EditionDownloadResult({
    this.downloaded = const [],
    this.newlyAdded = const [],
    this.notifiable = const [],
    this.skipped = const [],
    this.error,
    this.notConfigured = false,
    this.unchangedFastPath = false,
    this.newestRemoteDate,
    this.availableNewer = const [],
  });

  bool get ok => error == null;
  bool get foundNew => downloaded.isNotEmpty;
}

/// Shape check for one downloaded edition file. The same strictness
/// the app applies when parsing bundled editions, plus the
/// requirements a remote file must meet before it is trusted:
/// * parses as a JSON object;
/// * carries `edition_date` (String) and the `stories`, `words`,
///   `phrases`, `mcqs` lists;
/// * parses through [Edition.fromJson] and the parsed date matches
///   `edition_date`.
/// Returns the parsed [Edition] on success, null on any failure.
Edition? validateDownloadedEdition(Map<String, dynamic> json) {
  try {
    final date = json['edition_date'];
    if (date is! String || date.isEmpty) return null;
    for (final key in ['stories', 'words', 'phrases', 'mcqs']) {
      if (json[key] is! List) return null;
    }
    final edition = Edition.fromJson(json);
    if (edition.date != date) return null;
    // A downloaded edition replaces the bundled one, so its
    // questions must meet the same fairness bar: every MCQ has
    // normalized-distinct options and a correct key that exists,
    // and no two words share a normalized headword (duplicate
    // headwords become duplicate quiz options).
    for (final mcq in edition.mcqs) {
      final options = [for (final k in mcq.optionKeys) mcq.options[k] ?? ''];
      if (!isValidQuizOptions(options, mcq.optionKeys.indexOf(mcq.correct))) {
        return null;
      }
    }
    final headwords = <String>{};
    for (final word in edition.words) {
      final key = normalizeQuizOption(word.headword);
      if (key.isEmpty || !headwords.add(key)) return null;
    }
    return edition;
  } catch (_) {
    return null;
  }
}

class EditionDownloadService {
  /// SharedPreferences key for the configurable index URL.
  static const prefsKey = 'edition_index_url';

  /// Default index URL (Rudro-approved 2026-11-12): the public
  /// GitHub Pages host for the published editions. Used whenever
  /// nothing is stored under [prefsKey]. The ONE place this URL
  /// lives — do not hard-code it anywhere else.
  static const defaultIndexUrl =
      'https://amiroudro.github.io/nirjas-editions/editions/index.json';

  /// Subdirectory of the app documents directory holding downloads.
  static const downloadedDirName = 'downloaded_editions';

  static final RegExp _datePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  final EditionFetcher _fetch;

  /// Tests pass a fake fetcher and/or a temp directory; production
  /// uses the real HttpClient fetcher and the real documents dir.
  EditionDownloadService({
    EditionFetcher? fetcher,
    Future<Directory> Function()? documentsDir,
  })  : _fetch = fetcher ?? _httpFetch,
        _documentsDir = documentsDir;

  final Future<Directory> Function()? _documentsDir;

  /// Default fetcher: plain dart:io HttpClient, 15s timeouts.
  /// Sends If-None-Match when an ETag is given; a 304 is returned
  /// as a [FetchResult] (not thrown), any other non-200 is an error.
  static Future<FetchResult> _httpFetch(
    Uri url, {
    String? ifNoneMatch,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(url);
      if (ifNoneMatch != null && ifNoneMatch.isNotEmpty) {
        request.headers.set(HttpHeaders.ifNoneMatchHeader, ifNoneMatch);
      }
      final response = await request.close().timeout(
            const Duration(seconds: 15),
          );
      final etag = response.headers.value(HttpHeaders.etagHeader);
      if (response.statusCode == HttpStatus.notModified) {
        return FetchResult(statusCode: 304, body: '', etag: etag);
      }
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'HTTP ${response.statusCode} for $url',
          uri: url,
        );
      }
      final body = await response.transform(utf8.decoder).join().timeout(
            const Duration(seconds: 15),
          );
      return FetchResult(statusCode: 200, body: body, etag: etag);
    } finally {
      client.close();
    }
  }

  // --- Configured URL (SharedPreferences) ----------------------------

  static Future<String> getStoredIndexUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(prefsKey) ?? '';
  }

  static Future<void> setStoredIndexUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(prefsKey, url.trim());
  }

  /// The URL actually used for update checks: the stored URL when
  /// one is set, otherwise the default Pages URL. Never empty.
  static Future<String> getEffectiveIndexUrl() async {
    final stored = await getStoredIndexUrl();
    return stored.isEmpty ? defaultIndexUrl : stored;
  }

  // --- ETags (conditional re-downloads) ------------------------------

  /// SharedPreferences keys for the ETag of the last good download
  /// of an edition's data file and its Bengali overlay, keyed by
  /// date. A stored ETag lets the next check send If-None-Match so
  /// the server answers 304 (no body) when nothing changed — the
  /// cheap way to notice a corrected older edition without
  /// re-downloading ~350 KB per file. GitHub Pages serves an ETag
  /// for every file, so this works on the live host.
  static String _etagKey(String date) => 'edition_etag_$date';
  static String _etagBnKey(String date) => 'edition_etag_bn_$date';

  static Future<String?> _getStoredEtag(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key);
  }

  static Future<void> _setStoredEtag(String key, String? etag) async {
    final prefs = await SharedPreferences.getInstance();
    if (etag == null || etag.isEmpty) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, etag);
    }
  }

  // --- Index ETag (auto-sync fast path) ------------------------------
  // Stored alongside the URL it belongs to: an override URL change
  // must never send the old host's ETag to the new host.
  static const _indexEtagKey = 'edition_index_etag';
  static const _indexEtagUrlKey = 'edition_index_etag_url';
  static const _indexNewestKey = 'edition_index_newest_date';

  static Future<String?> _storedIndexEtag(String url) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_indexEtagUrlKey) != url) return null;
    return prefs.getString(_indexEtagKey);
  }

  static Future<String?> _storedIndexNewest(String url) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_indexEtagUrlKey) != url) return null;
    return prefs.getString(_indexNewestKey);
  }

  static Future<void> _storeIndexEtag(
      String url, String? etag, String newestRemote) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_indexEtagUrlKey, url);
    if (etag == null || etag.isEmpty) {
      await prefs.remove(_indexEtagKey);
    } else {
      await prefs.setString(_indexEtagKey, etag);
    }
    await prefs.setString(_indexNewestKey, newestRemote);
  }

  // --- Payload hashes (integrity + rollback refusal) -----------------

  /// SharedPreferences keys for the SHA-256 of the last good
  /// payload per date (data file and Bengali overlay), plus a
  /// short history of superseded hashes. See the library doc 3b.
  static String _hashKey(String date, {bool bn = false}) =>
      bn ? 'edition_sha256_bn_$date' : 'edition_sha256_$date';
  static String _hashHistoryKey(String date, {bool bn = false}) =>
      bn ? 'edition_sha256_bn_hist_$date' : 'edition_sha256_hist_$date';

  /// How many superseded hashes are remembered per date. A
  /// rollback to any of them is refused; older than that, a
  /// payload is indistinguishable from a fresh correction.
  static const _hashHistoryCap = 4;

  /// The stored SHA-256 of the last good downloaded payload for
  /// [date] (or its Bengali overlay), or null when none was
  /// recorded yet (pre-2026-12-19 downloads, bundled editions).
  /// The loader uses this to refuse a corrupt file on disk.
  static Future<String?> storedPayloadHash(String date,
      {bool bn = false}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_hashKey(date, bn: bn));
    } catch (_) {
      return null;
    }
  }

  /// Decides whether [raw] may replace the last good payload for
  /// [date]. [declaredHash] is the index entry's optional hash.
  /// Refuses: a malformed declared hash, a declared-hash
  /// mismatch (corrupt/tampered payload), and a rollback to a
  /// superseded hash when the index declares no hash of its own.
  /// Returns the payload's computed hash when accepted, null
  /// when refused. Recording happens in [_recordPayloadHash]
  /// after the file is safely written.
  static Future<String?> _acceptPayloadHash(
    String date,
    String raw,
    String? declaredHash, {
    bool bn = false,
  }) async {
    final computed = sha256HexOfString(raw);
    final declared = normalizeSha256(declaredHash);
    if (declared != null) {
      // '' = present but malformed: fail closed, never ignore.
      if (declared.isEmpty || declared != computed) return null;
      return computed;
    }
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_hashKey(date, bn: bn));
    if (stored != null && stored != computed) {
      final history =
          prefs.getStringList(_hashHistoryKey(date, bn: bn)) ?? const [];
      if (history.contains(computed)) return null; // rollback
    }
    return computed;
  }

  /// Records [hash] as the last good payload hash for [date],
  /// pushing the previous hash onto the superseded history.
  static Future<void> _recordPayloadHash(
    String date,
    String hash, {
    bool bn = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _hashKey(date, bn: bn);
    final stored = prefs.getString(key);
    if (stored == hash) return;
    if (stored != null && stored.isNotEmpty) {
      final histKey = _hashHistoryKey(date, bn: bn);
      final history = <String>[
        stored,
        ...(prefs.getStringList(histKey) ?? const []),
      ].where((h) => h != hash).toSet().take(_hashHistoryCap).toList();
      await prefs.setStringList(histKey, history);
    }
    await prefs.setString(key, hash);
  }

  // --- Download directory --------------------------------------------

  Future<Directory> downloadedDir() async {
    final base = _documentsDir != null
        ? await _documentsDir()
        : await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/$downloadedDirName');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Dates of editions already saved in the download directory
  /// (valid files only — an invalid file is ignored, never trusted).
  Future<Set<String>> downloadedDates() async {
    try {
      final dir = await downloadedDir();
      final out = <String>{};
      await for (final f in dir.list()) {
        if (f is! File) continue;
        final name = f.path.split('/').last;
        if (!name.startsWith('data-') || !name.endsWith('.json')) continue;
        try {
          final json =
              jsonDecode(await f.readAsString()) as Map<String, dynamic>;
          final edition = validateDownloadedEdition(json);
          if (edition != null) out.add(edition.date);
        } catch (_) {
          // Invalid saved file — ignored, never trusted.
        }
      }
      return out;
    } catch (_) {
      return {};
    }
  }

  /// Fetches the remote index, downloads any edition newer than the
  /// newest bundled date, validates and saves it. [bundledDates] are
  /// the dates of the bundled editions (the loader's index). The
  /// effective URL is used: a stored URL when set, otherwise the
  /// default Pages URL — so a check always runs. Never throws: every
  /// failure is reported in the returned result.
  /// [fastPath]: send the stored index ETag; a 304 returns
  /// [EditionDownloadResult.unchangedFastPath] after ONE conditional
  /// request (resume/periodic auto-sync). Manual, pull and the
  /// first cold-start check of a day pass false and always walk.
  /// [downloadNew] false = notify-only (low-data automatic sync):
  /// the index is read, newer dates are reported in
  /// [EditionDownloadResult.availableNewer], nothing is downloaded.
  Future<EditionDownloadResult> checkForUpdates({
    required Set<String> bundledDates,
    bool fastPath = false,
    bool downloadNew = true,
  }) async {
    final url = await getEffectiveIndexUrl();
    if (url.isEmpty) {
      return const EditionDownloadResult(notConfigured: true);
    }
    final Uri indexUri;
    try {
      indexUri = Uri.parse(url);
      if (!indexUri.hasScheme ||
          (indexUri.scheme != 'http' && indexUri.scheme != 'https') ||
          indexUri.host.isEmpty) {
        return const EditionDownloadResult(error: 'bad_url');
      }
    } catch (_) {
      return const EditionDownloadResult(error: 'bad_url');
    }

    String indexRaw;
    String? indexEtag;
    try {
      final storedEtag = fastPath ? await _storedIndexEtag(url) : null;
      final indexResult = await _fetch(indexUri, ifNoneMatch: storedEtag)
          .timeout(const Duration(seconds: 20));
      if (indexResult.statusCode == HttpStatus.notModified && fastPath) {
        // Nothing published changed since the last full walk: the
        // whole check cost one conditional request.
        return EditionDownloadResult(
          unchangedFastPath: true,
          newestRemoteDate: await _storedIndexNewest(url),
        );
      }
      if (indexResult.statusCode != HttpStatus.ok) {
        return const EditionDownloadResult(error: 'network');
      }
      indexRaw = indexResult.body;
      indexEtag = indexResult.etag;
    } catch (_) {
      return const EditionDownloadResult(error: 'network');
    }

    final List<EditionIndexEntry> entries;
    try {
      final indexJson = jsonDecode(indexRaw) as Map<String, dynamic>;
      final raw = indexJson['editions'];
      if (raw is! List) {
        return const EditionDownloadResult(error: 'bad_index');
      }
      entries = raw
          .whereType<Map<String, dynamic>>()
          .map(EditionIndexEntry.fromJson)
          .toList();
    } catch (_) {
      return const EditionDownloadResult(error: 'bad_index');
    }

    final newestBundled = bundledDates.isEmpty
        ? ''
        : bundledDates.reduce((a, b) => a.compareTo(b) > 0 ? a : b);
    final newestRemote = entries.isEmpty
        ? ''
        : entries.map((e) => e.date).reduce(
              (a, b) => a.compareTo(b) > 0 ? a : b,
            );
    final already = await downloadedDates();
    // Newest edition the phone held BEFORE this check (bundled or
    // downloaded). Only a newly added date after this is a new daily
    // newspaper worth notifying about.
    final heldBefore = {...bundledDates, ...already};
    final newestHeldBefore = heldBefore.isEmpty
        ? ''
        : heldBefore.reduce((a, b) => a.compareTo(b) > 0 ? a : b);
    if (!downloadNew) {
      final available = <String>{
        for (final e in entries)
          if (_datePattern.hasMatch(e.date) &&
              (newestHeldBefore.isEmpty
                  ? e.date == newestRemote
                  : e.date.compareTo(newestHeldBefore) > 0))
            e.date,
      }.toList()
        ..sort();
      return EditionDownloadResult(
        availableNewer: available,
        newestRemoteDate: newestRemote.isEmpty ? null : newestRemote,
      );
    }
    final downloaded = <String>[];
    final newlyAdded = <String>[];
    final notifiable = <String>[];
    final skipped = <String>[];
    final seenDates = <String>{};
    var anyFailed = false;
    for (final entry in entries) {
      // A malformed date is never trusted: it is used to build the
      // on-disk filename, so anything but YYYY-MM-DD is skipped.
      if (!_datePattern.hasMatch(entry.date) || entry.file.isEmpty) {
        continue;
      }
      // A duplicated index entry is processed once, so a date can
      // never be saved (or notified) twice in one check.
      if (!seenDates.add(entry.date)) continue;
      // The newest remote edition is always re-fetched, even when
      // already present, so a same-date correction lands. It is
      // skipped only when the phone already holds a NEWER edition
      // than the remote index (stale index).
      final isNewest = entry.date == newestRemote &&
          entry.date.compareTo(newestBundled) >= 0;
      // Bundled-only editions (in the APK, never downloaded) update
      // via APK builds, not download — unless they are the newest
      // remote edition, which is always re-fetched.
      final isBundledOnly =
          bundledDates.contains(entry.date) && !already.contains(entry.date);
      if (isBundledOnly && !isNewest) {
        skipped.add(entry.date);
        continue;
      }
      // Everything else is attempted: the newest edition, any
      // edition already downloaded (re-checked conditionally via
      // its stored ETag, so an unchanged one costs a 304), and any
      // edition newer than the newest bundled one. _downloadOne
      // byte-compares and only writes when the server copy changed.
      final outcome = await _downloadOne(indexUri, entry);
      if (outcome == _DownloadOutcome.saved) {
        downloaded.add(entry.date);
        final isNewToPhone =
            !bundledDates.contains(entry.date) && !already.contains(entry.date);
        if (isNewToPhone) {
          newlyAdded.add(entry.date);
          // Notify only for a genuinely new daily newspaper: newer
          // than everything held before. With nothing held before
          // (no bundle at all), only the newest remote date counts,
          // so a first sync of the whole archive cannot spam.
          final isNewDaily = newestHeldBefore.isEmpty
              ? entry.date == newestRemote
              : entry.date.compareTo(newestHeldBefore) > 0;
          if (isNewDaily) notifiable.add(entry.date);
        }
      } else {
        if (outcome == _DownloadOutcome.failed) anyFailed = true;
        skipped.add(entry.date);
      }
    }
    // Record the index ETag only after a fully successful walk:
    // a notify-only (low-data) read or a failed download must not
    // mark the index "seen", or the next fast-path check would
    // 304 past an edition that was never downloaded.
    if (!anyFailed) {
      await _storeIndexEtag(url, indexEtag, newestRemote);
    }
    return EditionDownloadResult(
      downloaded: downloaded,
      newlyAdded: newlyAdded,
      notifiable: notifiable,
      skipped: skipped,
      newestRemoteDate: newestRemote.isEmpty ? null : newestRemote,
    );
  }

  /// Downloads, validates and saves one edition (+ its Bengali
  /// overlay when the server offers one). Sends If-None-Match with
  /// the stored ETag when the file is already on disk, so an
  /// unchanged edition answers 304 and costs no download. Returns
  /// [saved] when new or changed content was written, [unchanged]
  /// when the server copy is byte-identical to the file already on
  /// disk (or answered 304), and [failed] on any failure; a failed
  /// download never leaves a file behind.
  Future<_DownloadOutcome> _downloadOne(
      Uri indexUri, EditionIndexEntry entry) async {
    try {
      final dir = await downloadedDir();
      final file = File('${dir.path}/data-${entry.date}.json');
      // Only send If-None-Match when the file is actually on disk;
      // otherwise a 304 would wrongly report an absent file as
      // unchanged. The stored ETag is kept alongside the file.
      final hasFile = await file.exists();
      var storedEtag =
          hasFile ? await _getStoredEtag(_etagKey(entry.date)) : null;
      final fileUri = indexUri.resolve(entry.file);
      // At most two fetches: a conditional one, plus one
      // unconditional re-fetch when the copy on disk fails its
      // hash check (corrupt locally, or the index now declares a
      // different hash) even though the server answered 304.
      for (var attempt = 0; attempt < 2; attempt++) {
        final result = await _fetch(
          fileUri,
          ifNoneMatch: storedEtag,
        ).timeout(
          const Duration(seconds: 20),
        );
        if (result.statusCode == HttpStatus.notModified) {
          if (!hasFile) {
            // A 304 for a file we do not hold must never be reported
            // as "unchanged": the edition is still missing.
            return _DownloadOutcome.failed;
          }
          // Integrity of the copy already on disk: hash it. A
          // mismatch against the stored/declared hash means the
          // local copy is corrupt (or superseded) — re-fetch
          // unconditionally once to heal it; never trust it.
          final diskRaw = await file.readAsString();
          final diskHash = sha256HexOfString(diskRaw);
          final declared = normalizeSha256(entry.sha256);
          final storedHash = await storedPayloadHash(entry.date);
          final diskBad = (declared != null && declared != diskHash) ||
              (storedHash != null && storedHash != diskHash);
          if (diskBad && attempt == 0) {
            storedEtag = null;
            continue;
          }
          if (diskBad) return _DownloadOutcome.failed;
          // First good copy seen by this app version: record its
          // hash so later corruption/rollback can be detected.
          await _recordPayloadHash(entry.date, diskHash);
          // Server copy unchanged — but the overlay may still have
          // changed, so check it too before reporting unchanged.
          final bnChanged = await _downloadOverlay(indexUri, entry, dir);
          return bnChanged
              ? _DownloadOutcome.saved
              : _DownloadOutcome.unchanged;
        }
        if (result.statusCode != HttpStatus.ok) {
          return _DownloadOutcome.failed;
        }
        final raw = result.body;
        final json = jsonDecode(raw);
        if (json is! Map<String, dynamic>) return _DownloadOutcome.failed;
        final edition = validateDownloadedEdition(json);
        // The payload must be the edition the index entry claims:
        // an older (or any other) date can never replace this one.
        if (edition == null || edition.date != entry.date) {
          return _DownloadOutcome.failed;
        }
        // Integrity + rollback refusal, BEFORE anything is
        // written: a refused payload leaves the last good copy
        // (and its ETag/hash) exactly as it was.
        final payloadHash =
            await _acceptPayloadHash(entry.date, raw, entry.sha256);
        if (payloadHash == null) return _DownloadOutcome.failed;
        var changed = false;
        try {
          final existing = await file.readAsString();
          if (existing != raw) {
            await _writeAtomically(file, raw);
            changed = true;
          }
        } catch (_) {
          // No usable file on disk yet — write it.
          await _writeAtomically(file, raw);
          changed = true;
        }
        // Remember the hash of the last good payload and the ETag
        // so the next check can verify and ask conditionally.
        await _recordPayloadHash(entry.date, payloadHash);
        await _setStoredEtag(_etagKey(entry.date), result.etag);
        // Bengali overlay: optional — a missing one is fine, the
        // edition still shows (in English, like a bundled edition
        // without an overlay). A bad overlay is discarded, never saved.
        // A changed overlay is written even when the English file was
        // already identical.
        final bnChanged = await _downloadOverlay(indexUri, entry, dir);
        if (bnChanged) changed = true;
        return changed ? _DownloadOutcome.saved : _DownloadOutcome.unchanged;
      }
      return _DownloadOutcome.failed;
    } catch (_) {
      return _DownloadOutcome.failed;
    }
  }

  /// Writes [content] to [file] via a temp file + rename, so a
  /// crash mid-write can never leave a truncated edition behind
  /// (the loader would ignore it, but the date would look missing
  /// until the next check). The temp name never matches the
  /// `data-*.json` / `bn-*.json` patterns the loader scans.
  static Future<void> _writeAtomically(File file, String content) async {
    final tmp = File('${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp');
    await tmp.writeAsString(content, flush: true);
    await tmp.rename(file.path);
  }

  /// Downloads the Bengali overlay for one edition, conditionally
  /// (own stored ETag). Returns true when a changed overlay was
  /// written. A missing or bad overlay is fine and returns false.
  Future<bool> _downloadOverlay(
    Uri indexUri,
    EditionIndexEntry entry,
    Directory dir,
  ) async {
    try {
      final bnFile = File('${dir.path}/bn-${entry.date}.json');
      final hasBnFile = await bnFile.exists();
      final storedBnEtag =
          hasBnFile ? await _getStoredEtag(_etagBnKey(entry.date)) : null;
      final bnUri = indexUri.resolve(entry.bnFile);
      final bnResult = await _fetch(
        bnUri,
        ifNoneMatch: storedBnEtag,
      ).timeout(
        const Duration(seconds: 20),
      );
      if (bnResult.statusCode == HttpStatus.notModified) {
        // Record the on-disk overlay's hash on first sight (when
        // it matches any stored/declared hash) so later
        // corruption or rollback is detectable.
        if (hasBnFile) {
          final diskHash = sha256HexOfString(await bnFile.readAsString());
          final declared = normalizeSha256(entry.bnSha256);
          final storedHash =
              await storedPayloadHash(entry.date, bn: true);
          if ((declared == null || declared == diskHash) &&
              (storedHash == null || storedHash == diskHash)) {
            await _recordPayloadHash(entry.date, diskHash, bn: true);
          }
        }
        return false;
      }
      if (bnResult.statusCode != HttpStatus.ok) {
        return false;
      }
      final bnJson = jsonDecode(bnResult.body);
      if (bnJson is! Map<String, dynamic>) return false;
      // An overlay for a different date never replaces this one.
      final bnDate = bnJson['edition_date'];
      if (bnDate is String && bnDate.isNotEmpty && bnDate != entry.date) {
        return false;
      }
      // Integrity + rollback refusal before writing: a refused
      // overlay leaves the last good overlay untouched.
      final bnHash = await _acceptPayloadHash(
          entry.date, bnResult.body, entry.bnSha256,
          bn: true);
      if (bnHash == null) return false;
      try {
        final existingBn = await bnFile.readAsString();
        if (existingBn != bnResult.body) {
          await _writeAtomically(bnFile, bnResult.body);
          await _recordPayloadHash(entry.date, bnHash, bn: true);
          await _setStoredEtag(_etagBnKey(entry.date), bnResult.etag);
          return true;
        }
        // Identical overlay: still remember its hash + ETag so
        // the next check can verify and ask conditionally.
        await _recordPayloadHash(entry.date, bnHash, bn: true);
        await _setStoredEtag(_etagBnKey(entry.date), bnResult.etag);
      } catch (_) {
        await _writeAtomically(bnFile, bnResult.body);
        await _recordPayloadHash(entry.date, bnHash, bn: true);
        await _setStoredEtag(_etagBnKey(entry.date), bnResult.etag);
        return true;
      }
      return false;
    } catch (_) {
      // No overlay — fine.
      return false;
    }
  }
}

/// Outcome of one edition download attempt (see [_downloadOne]).
enum _DownloadOutcome {
  /// New or changed content was written to disk.
  saved,

  /// The server copy is byte-identical to the file already on disk.
  unchanged,

  /// The download or validation failed; nothing was written.
  failed,
}
