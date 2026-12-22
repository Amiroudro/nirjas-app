/// Loads the bundled editions (English source JSON + Bengali overlays)
/// from assets, then overlays any valid downloaded editions from the
/// app documents directory (Phase 5 — see
/// [EditionDownloadService]). The default index URL is Rudro's
/// public GitHub Pages host (see [EditionDownloadService.defaultIndexUrl]);
/// a URL stored in Profile overrides it. Downloaded editions override
/// the bundled edition with the same date; a newer downloaded edition
/// joins the list.
///
/// Adding a new edition:
/// 1. Drop `data-YYYY-MM-DD.json` into assets/editions/.
/// 2. Add its entry to assets/editions/index.json.
/// 3. Optionally add `bn-YYYY-MM-DD.json` with the same story ids / MCQ
///    numbers for the Bengali translation overlay.
/// The loader picks up any entry in index.json automatically.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../models.dart';
import '../services/edition_download_service.dart';
import '../services/low_data_service.dart';
import '../services/morning_check_service.dart';
import '../services/sync_coordinator.dart';
import '../utils/sha256.dart';
import '../state/app_state.dart';

class EditionLoadResult {
  final List<Edition> editions;
  final int correctConsecutive;
  final String? correctRule;

  /// Dates of the bundled editions that actually loaded from assets.
  /// The download check uses this (not the merged edition list) to
  /// tell bundled-only dates from downloaded/missing ones. A bundled
  /// index entry whose file is missing or corrupt is NOT in here,
  /// so the download check fetches it instead of skipping it.
  final Set<String> bundledDates;

  const EditionLoadResult({
    required this.editions,
    required this.correctConsecutive,
    this.correctRule,
    this.bundledDates = const {},
  });
}

/// Applies a Bengali overlay JSON (stories + mcqs) onto [edition].
/// One implementation for bundled and downloaded editions, so a
/// downloaded edition's Bengali MCQs are never dropped.
void applyBnOverlay(Edition edition, Map<String, dynamic> bnJson) {
  final bnStories = bnJson['stories'];
  if (bnStories is Map) {
    for (final story in edition.stories) {
      final bs = bnStories[story.id];
      if (bs is Map<String, dynamic>) {
        story.bn = BnStory.fromJson(bs);
      } else if (bs is Map) {
        story.bn = BnStory.fromJson(Map<String, dynamic>.from(bs));
      }
    }
  }
  final bnMcqs = bnJson['mcqs'];
  if (bnMcqs is Map) {
    for (final mcq in edition.mcqs) {
      final bm = bnMcqs['${mcq.no}'];
      if (bm is Map<String, dynamic>) {
        mcq.bn = BnMcq.fromJson(bm);
      } else if (bm is Map) {
        mcq.bn = BnMcq.fromJson(Map<String, dynamic>.from(bm));
      }
    }
  }
}

Future<EditionLoadResult> loadEditions() async {
  final indexRaw = await rootBundle.loadString('assets/editions/index.json');
  final indexJson = jsonDecode(indexRaw) as Map<String, dynamic>;

  final entries = <EditionIndexEntry>[];
  final rawEntries = indexJson['editions'];
  if (rawEntries is List) {
    for (final e in rawEntries) {
      if (e is Map<String, dynamic>) {
        entries.add(EditionIndexEntry.fromJson(e));
      } else if (e is Map) {
        entries.add(EditionIndexEntry.fromJson(Map<String, dynamic>.from(e)));
      }
    }
  }

  final correctConsecutive = indexJson['correct_consecutive_editions'] is int
      ? indexJson['correct_consecutive_editions'] as int
      : 0;
  final correctRule = indexJson['correct_rule'] as String?;

  var editions = <Edition>[];
  final bundledDates = <String>{};
  for (final entry in entries) {
    if (entry.date.isEmpty || entry.file.isEmpty) continue;
    if (!bundledDates.add(entry.date)) continue; // duplicate index entry
    final Edition edition;
    try {
      final raw = await rootBundle.loadString('assets/editions/${entry.file}');
      final data = jsonDecode(raw) as Map<String, dynamic>;
      edition = Edition.fromJson(data, statusOverride: entry.status);
    } catch (_) {
      // A bundled entry whose file is missing/corrupt must not take
      // the whole library down with it. Drop it from bundledDates
      // too, so the download check fetches that date from the
      // remote index instead of treating it as bundled-only.
      bundledDates.remove(entry.date);
      continue;
    }

    // Bengali overlay is optional: a missing overlay file simply means
    // the edition shows in English (with the language toggle).
    try {
      final bnRaw =
          await rootBundle.loadString('assets/editions/${entry.bnFile}');
      applyBnOverlay(edition, jsonDecode(bnRaw) as Map<String, dynamic>);
    } catch (_) {
      // No Bengali overlay for this edition — English source is used.
    }

    editions.add(edition);
  }

  // Newest first.
  editions.sort((a, b) => b.date.compareTo(a.date));

  // Phase 5: downloaded editions (from the configured remote index)
  // override the bundled edition with the same date, and a newer
  // downloaded edition joins the list. Invalid files are ignored —
  // the bundled editions always remain the fallback.
  editions = mergeDownloadedEditions(
    editions,
    await loadDownloadedEditions(),
  );
  editions.sort((a, b) => b.date.compareTo(a.date));

  return EditionLoadResult(
    editions: editions,
    correctConsecutive: correctConsecutive,
    correctRule: correctRule,
    bundledDates: bundledDates,
  );
}

/// Merges downloaded editions over bundled ones: same date replaces,
/// a newer date joins. Pure (no I/O) so tests can check the preference
/// rule directly.
List<Edition> mergeDownloadedEditions(
  List<Edition> bundled,
  List<Edition> downloaded,
) {
  final out = [...bundled];
  for (final d in downloaded) {
    final i = out.indexWhere((e) => e.date == d.date);
    if (i >= 0) {
      out[i] = d;
    } else {
      out.add(d);
    }
  }
  return out;
}

/// Reads valid downloaded editions from the app documents directory
/// (see [EditionDownloadService.downloadedDir]). Never throws: a
/// missing directory, an unreadable file or an invalid edition simply
/// yields no entry. [downloadDirOverride] exists for tests.
Future<List<Edition>> loadDownloadedEditions({
  Directory? downloadDirOverride,
}) async {
  try {
    final Directory dir;
    if (downloadDirOverride != null) {
      dir = downloadDirOverride;
    } else {
      final base = await getApplicationDocumentsDirectory();
      dir = Directory(
        '${base.path}/${EditionDownloadService.downloadedDirName}',
      );
    }
    if (!await dir.exists()) return const [];
    final out = <Edition>[];
    await for (final f in dir.list()) {
      if (f is! File) continue;
      final name = f.path.split('/').last;
      if (!name.startsWith('data-') || !name.endsWith('.json')) continue;
      try {
        final raw = await f.readAsString();
        final json = jsonDecode(raw) as Map<String, dynamic>;
        final edition = validateDownloadedEdition(json);
        if (edition == null) continue;
        // The file must be the edition its name claims: a
        // misplaced/older payload can never replace a newer date.
        final fileDate = name.substring(5, name.length - 5);
        if (edition.date != fileDate) continue;
        // Payload integrity (adopt item 4): when a hash was
        // recorded at download time, a file that no longer
        // matches it is corrupt — ignore it and keep the bundled
        // edition (last good) instead of trusting it. No stored
        // hash (older downloads) keeps the previous behaviour.
        final storedHash =
            await EditionDownloadService.storedPayloadHash(edition.date);
        if (storedHash != null && storedHash != sha256HexOfString(raw)) {
          continue;
        }
        // Bengali overlay next to the download, same rule as bundled
        // (stories AND mcqs — see applyBnOverlay).
        try {
          final bnFile = File(
            '${dir.path}/bn-${edition.date}.json',
          );
          if (await bnFile.exists()) {
            final bnRaw = await bnFile.readAsString();
            final storedBnHash = await EditionDownloadService
                .storedPayloadHash(edition.date, bn: true);
            if (storedBnHash == null ||
                storedBnHash == sha256HexOfString(bnRaw)) {
              applyBnOverlay(
                edition,
                jsonDecode(bnRaw) as Map<String, dynamic>,
              );
            }
          }
        } catch (_) {
          // No / bad overlay — the edition still shows in English.
        }
        out.add(edition);
      } catch (_) {
        // Invalid downloaded file — ignored, never trusted.
      }
    }
    return out;
  } catch (_) {
    return const [];
  }
}

/// --- Auto-sync wiring (2026-12-21) ---------------------------------
/// main.dart registers whether the reader is mid-story/quiz (a
/// pushed route is open). While busy, a landed edition is deferred
/// (AppState.pendingEditionLoad) instead of swapping the edition
/// list under them; it applies on return to the shell.
bool Function()? _syncBusyChecker;

void registerSyncBusyChecker(bool Function() checker) {
  _syncBusyChecker = checker;
}

SyncCoordinator? _coordinator;
AppState? _coordinatorState;

/// The one sync coordinator for [state]: every trigger (cold start,
/// resume, periodic, pull, Profile, notice tap) goes through it, so
/// checks single-flight and automatic ones throttle/back off.
SyncCoordinator editionSyncCoordinator(AppState state) {
  if (_coordinator != null && identical(_coordinatorState, state)) {
    return _coordinator!;
  }
  _coordinatorState = state;
  _coordinator = SyncCoordinator(
    runner: (plan) => refreshEditions(state, plan: plan),
    lowDataOn: () async {
      await LowDataService.instance.init();
      return LowDataService.instance.isLowData;
    },
    newestHeldDate: () => state.editions.isEmpty
        ? null
        : state.editions
            .map((e) => e.date)
            .reduce((a, b) => a.compareTo(b) > 0 ? a : b),
    onComplete: (result, plan) async {
      // Re-arm Stage 2 with the freshest truth after every sync.
      if (result.ok) {
        await MorningCheckService.instance.arm(
          newestHeldDate: state.editions.isEmpty
              ? result.newestRemoteDate
              : state.editions
                  .map((e) => e.date)
                  .reduce((a, b) => a.compareTo(b) > 0 ? a : b),
        );
      }
    },
  );
  return _coordinator!;
}

/// Phase 5: checks the configured remote index (the stored URL when
/// set, otherwise the default Pages URL) and reloads the editions
/// into [state], preferring downloaded files. Returns the check
/// result (an error when the check failed). Never throws: any failure
/// leaves the bundled editions exactly as they were.
///
/// [service] is injectable so tests can pass a fake fetcher; production
/// passes nothing and gets the real HttpClient service. [plan] comes
/// from [SyncCoordinator] (fast-path / low-data notify-only); a direct
/// call with no plan is a manual full check, as before.
Future<EditionDownloadResult> refreshEditions(
  AppState state, {
  EditionDownloadService? service,
  SyncPlan? plan,
}) async {
  try {
    final bundledDates = state.bundledEditionDates.isNotEmpty
        ? state.bundledEditionDates
        : state.editions.map((e) => e.date).toSet();
    final previousNewest = state.editions.isEmpty
        ? null
        : state.editions
            .map((e) => e.date)
            .reduce((a, b) => a.compareTo(b) > 0 ? a : b);
    final previousSelected = state.selectedEditionDate;
    final svc = service ?? EditionDownloadService();
    final result = await svc.checkForUpdates(
      bundledDates: bundledDates,
      fastPath: plan?.fastPath ?? false,
      downloadNew: plan?.downloadNew ?? true,
    );
    // Index-ETag fast path: nothing published changed — one
    // conditional request was the whole check.
    if (result.unchangedFastPath) return result;
    // Low-data automatic sync: discovered, not downloaded. Quiet
    // in-app notice; tapping it downloads through the manual path.
    if (result.availableNewer.isNotEmpty) {
      state.showNewEditionNotice(result.availableNewer.last,
          needsDownload: true);
      return result;
    }
    if (!result.ok) return result;
    final loaded = await loadEditions();
    final automatic = plan?.reason.isAutomatic ?? false;
    // Never yank: mid-story/quiz (pushed route) defers the apply
    // until the reader returns to the shell. The notice waits
    // behind their current screen, it does not steal it.
    if (automatic &&
        result.downloaded.isNotEmpty &&
        (_syncBusyChecker?.call() ?? false)) {
      state.deferEditionLoad(PendingEditionLoad(
        editions: loaded.editions,
        correctConsecutive: loaded.correctConsecutive,
        correctRule: loaded.correctRule,
        bundledDates: loaded.bundledDates,
      ));
      if (result.notifiable.isNotEmpty) {
        state.showNewEditionNotice(result.notifiable.last);
      }
      return result;
    }
    // Automatic arrival switches selection only when the reader was
    // already on the previous newest (the "it just appeared" case).
    // Browsing an older edition keeps their place + gets the notice.
    final autoSelect = !automatic ||
        previousSelected == null ||
        previousSelected == previousNewest;
    await state.setEditions(
      loaded.editions,
      loaded.correctConsecutive,
      loaded.correctRule,
      bundledDates: loaded.bundledDates,
      autoSelectNewest: autoSelect,
    );
    if (result.notifiable.isNotEmpty) {
      if (automatic && !autoSelect) {
        // Foreground arrival: in-app notice instead of a system
        // notification (they are looking at the app).
        state.showNewEditionNotice(result.notifiable.last);
      }
      // No system notification while foregrounded (design §4.4):
      // they are looking at the app. The background Stage 2 job is
      // the notifier when the app is closed; its YYYYMMDD id means
      // even a race replaces, never duplicates. A date now held can
      // never be notifiable again, so one-per-edition holds.
    }
    // A notice for an edition now downloaded + selected is done.
    if (state.newEditionNoticeDate != null &&
        state.selectedEditionDate == state.newEditionNoticeDate &&
        result.downloaded.contains(state.newEditionNoticeDate)) {
      state.dismissNewEditionNotice();
    }
    return result;
  } catch (_) {
    return const EditionDownloadResult(error: 'network');
  }
}
