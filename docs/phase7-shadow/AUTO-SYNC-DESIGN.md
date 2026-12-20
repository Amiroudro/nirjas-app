# Nirjas Auto-Sync — Design (shadow, no code promotion)

**Status:** design only, 2026-12-20. Nothing here is implemented, scheduled, or
approved for build. Awaiting Rudro's decision on §10.
**App:** v1.7.2+2023 (`~/workspace/sarangsho-plus/app`), APK 26.2 MB, rule <30 MB.
**Trigger:** Rudro, 2026-12-20 — why does the latest day need a manual refresh;
why doesn't it sync and notify automatically?
**Constraints (standing):** free-only, no Firebase/server, no login, minimal deps
(`shared_preferences`, `url_launcher`, `path_provider`,
`flutter_local_notifications` 19.5.0), never nag for permissions, Bengali-first
copy, one notification per genuinely new edition, corrections/backfills never
notify.

## Recommendation in one paragraph

Ship in two zero-dependency stages. **Stage 1 (foreground):** a single-flight,
throttled sync coordinator driving (a) a lifecycle-resume check and (b) a
while-open periodic check — this alone fixes "app open/backgrounded across
08:00", which is the case Rudro actually hit. **Stage 2 (killed app):** a small
native Kotlin `JobScheduler` job (~08:15 Asia/Dhaka, inexact, network-constrained)
that fetches **only the index**, compares its newest date with the newest date
the phone holds, and posts the existing Bengali notification only if a newer
edition truly exists; the download itself still happens through the existing
Dart path on tap/resume. No new pub dependency, no exact-alarm permission, no
battery-optimization exemption, no duplicated download/validation logic.
`workmanager` (full background Dart download) is the fallback if device evidence
later shows Stage 2 unreliable on Rudro's phone or he wants the edition already
downloaded before tap — it is not needed to answer his question, and it is the
only option that adds a dependency.

---

## 1. Verified current state (file:line)

All paths relative to `~/workspace/sarangsho-plus/app`.

### 1.1 The only three triggers

| Trigger | Evidence |
|---|---|
| Cold start | `lib/main.dart:75` `_boot()` → `:81` `DailyNotificationService.instance.init()` → `:106` `await refreshEditions(_state)` |
| Home pull-to-refresh | `lib/screens/home_screen.dart:56-64` `_refresh()` → `:62` `refreshEditions(...)`; wired at `:238-239` `RefreshIndicator(onRefresh: _refresh)` |
| Profile manual check | `lib/screens/profile_screen.dart:1164` `refreshEditions(widget.state)` in `_DownloadCardState._check()` |

`refreshEditions` itself: `lib/data/loader.dart:253-292`. It calls
`EditionDownloadService.checkForUpdates` (`:266-270`), notifies for
`result.notifiable` (`:277-280`), then reloads and calls
`state.setEditions(...)` (`:281-287`).

Confirmed absent (grep over `lib/` + `android/`): no `WidgetsBindingObserver`,
no `didChangeAppLifecycleState`, no periodic sync `Timer` (the only
`Timer.periodic`s are the BCS challenge clock and a home carousel), no
`zonedSchedule`/`periodicallyShow`, no `WorkManager`/`AlarmManager`, no
`SCHEDULE_EXACT_ALARM`. The manifest (`android/app/src/main/AndroidManifest.xml`)
declares exactly two permissions: `INTERNET` (`:7`) and `POST_NOTIFICATIONS`
(`:9`) — no receivers, no services, no boot receiver.

### 1.2 What one check costs today

`checkForUpdates` (`lib/services/edition_download_service.dart:422`):

1. **Index fetch is unconditional** — `_fetch(indexUri)` at `:443` sends no
   `If-None-Match`; the index ETag is never stored. Index URL default
   `https://amiroudro.github.io/nirjas-editions/editions/index.json` (`:197-198`),
   Profile override in SharedPreferences.
2. Then it walks **every** index entry sequentially (`:490` loop, `:519`
   `await _downloadOne(...)` one at a time). Bundled-only editions are skipped
   cheaply, but **every already-downloaded edition is re-checked** with a
   conditional GET (stored ETag, `:574`) plus its Bengali overlay — that is how
   corrections to old editions arrive. Each unchanged file answers `304`.
3. So check cost grows with the downloaded archive: ~50 downloaded editions ⇒
   1 index GET + up to ~100 sequential conditional GETs (data + overlay).
   Individually tiny, but on a slow Bangladeshi mobile connection the sequential
   round-trips, not bytes, dominate — plausibly tens of seconds worst case.
   **This is the real budget constraint on check frequency**, not data volume.
   Any auto-sync design that checks every 15 minutes must first make the common
   "nothing changed" check cheap (§4.3), or it will burn battery/data goodwill.
4. Timeouts: 15 s connect / 15 s body in `_httpFetch` (`:220`), 20 s per fetch
   wrapper. Failures return an error result, never throw to UI.

### 1.3 Notification rules today (preserve exactly)

`lib/services/daily_notification_service.dart`:

- Copy: title `নির্যাস`, body `আজকের সংবাদপত্র এসেছে — পড়তে ট্যাপ করুন` (`:34-35`).
  Channel `nirjas_daily` / "Daily newspaper", default importance.
- `POST_NOTIFICATIONS` requested once per process at startup (`:78`); denial
  silently disables notifying, never blocks download.
- Fires only for `result.notifiable`: newly added **and** newer than everything
  held before the check (`edition_download_service.dart:526-533`). Corrections,
  backfills, and re-saved bundled editions never notify. First-sync archive
  cannot spam (only newest remote counts when nothing held).
- Notification id = `YYYYMMDD` (`:135-138`), so re-notifying a date replaces,
  never duplicates. `notifyNewEditions` dedupes + sorts (`:123-129`).
- Tap opens the app; payload is the date, not yet deep-linked.
- `init()` never throws; `canNotify` gates every show.

### 1.4 Two latent hazards auto-sync would expose

1. **No single-flight guard.** Nothing stops cold-start + pull-refresh (today),
   or resume + timer + pull (tomorrow), from running `checkForUpdates`
   concurrently. Worse, `_writeAtomically` (`:663-667`) uses a fixed temp name
   `file.path + '.tmp'` — two concurrent writers to the same edition share one
   temp file. Today this is hard to trigger; with three automatic triggers it
   becomes likely. A coordinator with an in-flight future is a prerequisite,
   not an optimisation.
2. **Arrival yanks the reader.** `AppState.setEditions`
   (`lib/state/app_state.dart:1043-1068`) moves `selectedEditionDate` to the
   newest whenever the selection is older (`:1059`) and notifies listeners.
   Correct at cold start; hostile if a periodic check lands while Rudro is
   mid-story in yesterday's edition or mid-quiz. Auto-sync must not steal the
   screen (§4.4).

### 1.5 Precedent to reuse

`AppState.loadUiConfig` (`lib/state/app_state.dart:2965`) already implements a
15-minute throttle with a `force` bypass for pull-to-refresh (`:2971`). The sync
coordinator should mirror that shape and vocabulary — same house style, no new
concepts for a future maintainer.

Native code precedent also exists: `MainActivity.kt` already hosts three
hand-written method channels (share, TTS, design profiles) with explicit
"no new dependency, no permission" comments. Stage 2's Kotlin is the same genre
of code the project already maintains.

---

## 2. Failure modes (what "automatic" must survive)

| # | Situation | Today | Required behaviour |
|---|---|---|---|
| F1 | App open (foreground) across 08:00 publish | Stale until pull-refresh — **Rudro's complaint** | New edition arrives by itself within minutes; reader not yanked (§4.4) |
| F2 | Backgrounded, process alive (switched app, screen off briefly) | Stale until cold restart or pull | Resume check catches it on return |
| F3 | Swiped away / process killed by system | Next cold start syncs; no notification until then | Morning notification if a new edition exists (Stage 2); sync on tap |
| F4 | Force-stopped (Settings → Force stop) | Nothing runs | Nothing *can* run — Android forbids all alarms/jobs/notifications until manual launch. Honest limit; every option shares it |
| F5 | Reboot overnight | Next launch syncs | Stage 2 job must survive reboot (persisted job / boot reschedule) |
| F6 | Doze (idle, unplugged, screen off hours) | n/a | Inexact, deferrable scheduling only; expect delivery in a maintenance window, minutes-to-tens-of-minutes late. Exactness is not purchasable without permissions we refuse to ask for |
| F7 | OEM battery killers — Xiaomi HyperOS/MIUI, Samsung One UI "sleeping apps", Oppo/Realme ColorOS, Vivo, and Transsion (Tecno/Infinix/Itel, common budget devices in Bangladesh) | n/a | Assume autostart/background restrictions may silently kill Stage 2 on some brands. Mitigation is self-healing (re-arm on every launch/resume) + honest settings copy, **never** an exemption nag loop |
| F8 | Pages CDN lag / late engine publish (gate failure, slow run) | Manual refresh may find nothing, no explanation | 08:15 check finding yesterday's index must **not** notify and must retry (ladder §5.3), not give up until tomorrow |
| F9 | Offline at 08:15 (data off, no signal, load-shedding router down) | Silent stale | Defer until connectivity (job network constraint / retry ladder); notify only after a successful index read |
| F10 | Metered / low-data mode on | Cold start downloads ~350 KB/edition regardless | Background stage fetches index only (KBs); edition download stays a foreground act. While-open auto-download vs low-data is Rudro's call (§10) |
| F11 | Notification permission denied | Sync works, no notification | Unchanged: sync must never depend on notification permission |
| F12 | Device timezone ≠ Asia/Dhaka (travel) or clock changed | n/a | Anchor schedule to Asia/Dhaka (fixed UTC+6, no DST since 2009 — computable without a timezone database); document that abroad the notification may arrive at an odd local hour |
| F13 | Correction to today's/old edition after notification | Next manual/cold check applies silently | Must stay silent: corrections never notify, in every stage |
| F14 | Two triggers race; check interrupted mid-download | Shared `.tmp` name (§1.4) | Single-flight coordinator; atomic writes already make interruption safe (last-good preserved) |

---

## 3. Design principles

1. **Truthful notification.** "আজকের সংবাদপত্র এসেছে" may only be shown after
   evidence a newer edition exists (downloaded, or at minimum present in a
   freshly fetched index). A clock-based guess that fires on engine-failure
   days trains Rudro to ignore it within a week.
2. **One per edition, corrections never.** Existing `notifiable` semantics
   (§1.3) are the contract; every stage reuses or mirrors them, deduped by the
   `YYYYMMDD` notification id.
3. **Never nag.** No `SCHEDULE_EXACT_ALARM` prompt, no
   `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` prompt, no repeated permission asks.
   At most: one honest line in Profile settings explaining that some phones
   delay background checks, with a tap-through to system settings if *he*
   chooses. (Play policy also restricts both permissions to narrow use cases;
   not asking keeps a future Play listing clean.)
4. **Silent failure, self-healing.** Every automatic path fails closed to
   today's behaviour (stale-but-working, manual refresh available) and re-arms
   itself on next launch/resume. No error UI for background failures.
5. **Cheap common case.** "Nothing new" must cost ~1 conditional request, not
   ~100 (§1.2), before frequency goes up.
6. **Zero new dependencies** unless evidence forces one. APK headroom is
   ~3.8 MB; size is not the binding constraint — supply-chain/maintenance risk
   and the project's demonstrated zero-dep house style are.

---

## 4. Stage 1 — foreground auto-sync (mechanisms a + b)

### 4.1 Sync coordinator (prerequisite for everything)

New `lib/services/sync_coordinator.dart` (name illustrative), owning all
automatic triggers; manual paths keep working through it:

- **Single-flight:** `Future<EditionDownloadResult> sync({required SyncReason reason})`
  returns the in-flight future if a check is already running (join, don't
  queue a second). Fixes §1.4.1 for all callers, including today's three.
- **Reasons:** `coldStart`, `resume`, `periodic`, `pullRefresh`, `manualProfile`,
  `notificationTap`. Pull/manual always run (user intent); automatic reasons
  are throttled.
- **Persisted throttle state** (SharedPreferences, new keys):
  `sync_last_attempt_at`, `sync_last_success_at`, `sync_last_newest_date`.
  Persisted, not in-memory, so process death doesn't reset the throttle and
  Stage 2 can read the same truth.
- **Throttle rule:** automatic check skipped if last *attempt* < 15 min ago
  (mirrors `loadUiConfig`), **except** the morning window: if newest held date
  < today (Asia/Dhaka) and local Dhaka time is 08:05–11:00, throttle shortens
  to 5 min — publish/CDN lag (F8) resolves in minutes, and this is exactly
  when Rudro is waiting. Outside the window / once today's edition is held,
  15 min is plenty; editions publish once a day.
- **Backoff on failure:** consecutive network failures double the automatic
  interval (15 → 30 → 60 min cap), reset on success. Offline phone in a pocket
  must not retry-storm (F9).
- Never throws; result handling identical to today's `refreshEditions`.

### 4.2 (a) Resume check

- `_NirjasAppState` mixes in `WidgetsBindingObserver`, registers in
  `initState`, unregisters in `dispose` (app root, so it covers all tabs and
  pushed routes).
- On `AppLifecycleState.resumed`: `unawaited(coordinator.sync(reason: resume))`.
  Throttle (§4.1) makes app-switching free: returning within 15 min costs zero
  network.
- Also re-arm Stage 2's job here (§5.3 self-healing) and refresh the
  native-side "newest held date" (§5.3) after any successful sync.
- Cold start keeps its existing unconditional check (`main.dart:106`) but
  routes through the coordinator so resume/periodic join rather than duplicate.

### 4.3 Making "nothing changed" cheap (index-ETag fast path)

Before raising frequency, store the index ETag and send `If-None-Match` on the
index fetch (`edition_download_service.dart:443` currently unconditional):

- Index `304` + newest held == last known newest remote ⇒ return "unchanged"
  immediately: **1 conditional request total**, vs ~100 today.
- Index `200` ⇒ full existing walk (new edition, correction, backfill —
  semantics untouched).
- **Assumption to verify before relying on this:** the engine regenerates
  `index.json` whenever any edition payload changes (true since payload
  `sha256`/`bn_sha256` entered the index 2026-12-19 — a correction changes the
  declared hash, hence the index bytes, hence its ETag). If a correction could
  ever change a payload *without* touching the index, the fast path would
  delay that correction until the next index change. Belt-and-braces: manual
  pull/Profile checks and the first cold-start check of each day always do the
  full walk; only resume/periodic use the fast path. Correction latency then
  degrades from "next check" to "next manual/daily check" in the worst,
  unverified case — acceptable, and stated honestly.
- GitHub Pages serves ETags and `Cache-Control: max-age=600` on index files;
  the 5-minute morning retry may still read a CDN-cached index for up to
  ~10 min after publish. That bounds F8 latency; the retry ladder absorbs it.
  (Verify actual headers on the live index during implementation.)

### 4.4 (b) Periodic while-open check + not stealing the screen

- `Timer.periodic(15 min)` started after boot, cancelled on dispose; each tick
  calls `coordinator.sync(reason: periodic)` — throttle/backoff inside the
  coordinator decide whether network happens. Timer only runs while the process
  is alive; no wake locks, no foreground service. When backgrounded, ticks may
  be suspended by the OS — harmless, resume check covers return.
- **Arrival UX (fixes §1.4.2):** if a new edition lands while the app is
  foregrounded:
  - If Rudro is on Home viewing the previous newest edition → switch to the new
    edition (today's `setEditions` behaviour) — this is the "it just appeared"
    delight he asked for.
  - If he is reading an older edition, in a story, quiz, or any pushed route →
    do **not** switch selection; show a quiet in-app notice
    (e.g. banner/snackbar: `আজকের সংবাদপত্র এসেছে` + `পড়ুন` action) and let him
    tap. Implementation: `setEditions` gains an `autoSelectNewest` flag;
    coordinator passes false when a route is pushed or selection ≠ previous
    newest. Exact surface (banner vs snackbar) is a UI decision for build time,
    mockup-governs rule applies.
  - **No system notification while foregrounded** — he is looking at the app;
    the in-app notice replaces it. Because `notifiable` derives from
    "not held before", the downloaded edition can never re-notify later
    (one-per-edition preserved across stages).
- While-open check also covers the "left open on desk across 08:00" case (F1)
  even with zero interaction: worst-case arrival ≈ publish + CDN lag + ≤15 min
  tick (≤5 min in morning window if a resume/tick aligns; timer phase is
  arbitrary, so state it as ≤15 min honestly, typically less).

**Stage 1 alone** resolves F1, F2, F8 (foreground), F9 (foreground), F13, F14.
It cannot notify a killed app (F3/F5) — that is Stage 2's whole job.

---

## 5. Stage 2 — background morning check (mechanism c), options compared

Goal: ~08:15 Asia/Dhaka, app possibly killed, decide truthfully whether a new
edition exists and notify once. Download-before-tap is *nice*, not required:
tap → cold start/resume sync already downloads in seconds.

### 5.1 Option C1 — `workmanager` plugin (background Dart sync)

Periodic/one-off WorkManager task runs a background Dart isolate
(`callbackDispatcher`, `@pragma('vm:entry-point')`) that calls the existing
`EditionDownloadService.checkForUpdates` + `DailyNotificationService` — full
download, validation, hash/rollback checks, `notifiable` semantics reused
verbatim. Network constraint defers until online; survives reboot and process
death (not force-stop); Doze-aware via JobScheduler underneath.

- **Pros:** only option that downloads+validates before notifying (notification
  maximally truthful); scheduling reliability is Google's problem; retry/backoff
  built in.
- **Cons:** new pub dependency + `androidx.work` transitive tree (measure APK
  delta; expect a few hundred KB, inside headroom but nonzero); background
  isolate cannot touch `AppState` — needs its own init of notifications/prefs/
  path_provider, and state reconciliation on next foreground launch (editions
  on disk changed under a live UI if app was backgrounded-alive); plugin
  version churn against pinned Flutter 3.35.7 / AGP 8.9.2 is a recurring tax
  this project has repeatedly paid with other plugins (see pubspec pinning
  comments); periodic minimum is 15 min and timing is inexact anyway, so it
  buys reliability of *execution*, not punctuality.
- **Permissions:** none new for the user (library manifest merges
  `RECEIVE_BOOT_COMPLETED` etc. — audit merged manifest). No exact alarm.

### 5.2 Option C2 — scheduled local notification + sync-on-tap (existing plugin)

`flutter_local_notifications` 19.5.0 already in the tree (with `timezone`
0.10.1 already transitive — verified in `pubspec.lock`), so
`zonedSchedule(..., matchDateTimeComponents: DateTimeComponents.time,
androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle)` costs zero
new deps. Requires adding the plugin's `ScheduledNotificationReceiver` +
`ScheduledNotificationBootReceiver` and `RECEIVE_BOOT_COMPLETED` to the
manifest (per plugin README; absent today because only `show()` is used).
Inexact mode avoids `SCHEDULE_EXACT_ALARM` entirely.

- **Pros:** smallest possible change; no background code at all; survives
  reboot via boot receiver; Doze-tolerant (`inexactAllowWhileIdle`).
- **Cons — fatal to principle 1:** the notification is a *guess*. It fires if
  the engine failed, if Pages lags, if the phone is offline, and even if
  Rudro already read today's edition at 08:05 (mitigable: cancel/reschedule
  after every successful sync that holds today's edition — but a killed app
  can't cancel, and yesterday's cancel state goes stale). Hedged copy
  (`আজকের সংবাদপত্রের সময় হয়েছে — দেখতে ট্যাপ করুন`, "it's time for today's
  newspaper") is honest but weaker, and a daily false alarm on failure days
  still trains ignoring. Sync-on-tap then finds nothing — the exact
  disappointment Rudro complained about, now push-delivered.
- Verdict: acceptable only as a stopgap; not recommended as the design.

### 5.3 Option C3 — native Kotlin job: index-check, then notify (zero-dep) ★

A `JobService` (framework `JobScheduler`, no AndroidX, no pub dep) scheduled
from Dart via a small method channel in the existing `MainActivity.kt` style:

- **Schedule:** one-shot job, `setMinimumLatency`/`setOverrideDeadline`
  bracketing 08:15–09:00 Asia/Dhaka next occurrence (fixed UTC+6 arithmetic,
  F12), `setRequiredNetworkType(NETWORK_TYPE_ANY)` (F9: system defers until
  online), `setPersisted(true)` + `RECEIVE_BOOT_COMPLETED` (F5). Inexact by
  design — no exact-alarm permission, Doze-friendly (F6).
- **Work (native, ~150 lines Kotlin):** `GET` the index URL (stored override
  mirrored to native prefs via channel on every sync/settings change, default
  otherwise), parse only `editions[].edition_date`, take max. Compare with
  `newestHeldDate` + `lastNotifiedDate` in a native SharedPreferences file
  (written by Dart through the channel after each successful sync — *not*
  by reading Flutter's `FlutterSharedPreferences.xml`, avoiding coupling to
  plugin storage format).
  - Newer remote date exists and ≠ last notified ⇒ post notification natively
    (`NotificationManager`, same channel id `nirjas_daily`, same
    `YYYYMMDD` id, same Bengali copy §1.3), record `lastNotifiedDate`.
    Tap intent → `MainActivity` → cold-start/resume sync downloads through
    the untouched Dart path. If Dart later downloads and would notify, the
    date is already held, so `notifiable` excludes it — and even in a race,
    identical notification id replaces rather than duplicates.
  - No newer date (late publish/CDN lag, F8) ⇒ reschedule retry +45 min, up
    to 3 attempts or 11:00 Dhaka, then tomorrow 08:15. Offline is handled by
    the network constraint; fetch failure uses the same retry ladder.
  - Success ⇒ schedule tomorrow 08:15. Every app launch/resume also re-arms
    the job (idempotent, same job id) — self-healing against OEM kills (F7)
    at the next natural open.
- **Truthfulness:** notification asserts "a newer edition exists in the
  published index" — one step short of C1's "downloaded and validated".
  Residual lie: index lists an edition whose payload then fails validation on
  tap. Given the engine's 18/18 gate before publish, this is rare; and the
  failure mode is "tap → still yesterday + manual retry", not data loss.
  Stated plainly so Rudro chooses with eyes open.
- **No logic duplication that matters:** native code compares date strings;
  it never downloads, validates, hashes, or writes edition files. The
  security-critical path stays single-sourced in Dart. Divergence risk is
  limited to "which date is newest", which is also re-derived by Dart on tap.
- **Battery/data:** one index GET/day (+≤3 retries on late days). Negligible.
- **APK delta:** a few KB of Kotlin. No manifest permission beyond
  `RECEIVE_BOOT_COMPLETED` (normal permission, no prompt).
- **Weaknesses:** OEM killers (F7) can still suppress it — as they can C1/C2,
  though WorkManager's persisted jobs are somewhat harder to kill than a
  plain job on some brands; force-stop (F4) kills everything; job timing
  under Doze/OEM may drift well past 09:00 on bad devices. All mitigations
  are honesty + self-healing, never exemption nags (principle 3).

### 5.4 Option C4 — native WorkManager / headless FlutterEngine (rejected)

Adding `androidx.work:work-runtime-ktx` directly in Gradle, or spawning a
headless `FlutterEngine` from a receiver/worker to run Dart: the first is a
dependency without the plugin's Dart-isolate plumbing (worker must then
reimplement download in Kotlin — duplicating validation/hash/rollback logic,
the exact divergence §5.3 avoids); the second is reimplementing the
`workmanager` plugin by hand (engine lifecycle, plugin registration,
background prefs) — maximum custom-code risk for zero user-visible gain over
C1/C3. Rejected. Exact alarms (`setExactAndAllowWhileIdle` /
`SCHEDULE_EXACT_ALARM`, Android 12+ gated, denied by default on 13+,
Play-restricted `USE_EXACT_ALARM`) likewise rejected: 08:15±45 min is fine
for a newspaper; punctuality is not worth a permission prompt.

### 5.5 Comparison

| | C1 workmanager | C2 scheduled notif | C3 native job ★ |
|---|---|---|---|
| New dependency | pub + AndroidX Work | none (plugin present) | none |
| APK delta | ~100s of KB (measure) | ~0 | ~KB |
| Downloads before notify | yes, validated | no | no (index only) |
| Notification truthful | fully | **no — clock guess** | yes, modulo payload validity |
| Offline behaviour | defers (constraint) | fires anyway ✗ | defers (constraint) |
| Late publish / CDN lag | retry via backoff | fires anyway ✗ | retry ladder |
| Reboot | survives | boot receiver | persisted job |
| Doze | deferred, runs in window | inexactAllowWhileIdle | deferred, runs in window |
| OEM killers | most resilient of the three | alarm may be killed | job may be killed; self-heals on open |
| New user permission | none | none (inexact) | none |
| Maintenance risk | plugin/Flutter/AGP version tax; bg-isolate state reconciliation | low code, high annoyance risk | ~150 lines Kotlin in existing house style |
| Logic duplication | none (reuses Dart) | none | date-compare only |

---

## 6. Notification copy & rules (all stages)

- Title `নির্যাস`, body `আজকের সংবাদপত্র এসেছে — পড়তে ট্যাপ করুন` — unchanged
  from `daily_notification_service.dart:34-35`; native Stage 2 uses identical
  strings (single source: pass via channel at arm time, or duplicate with a
  cross-reference comment — decide at build; channel-passed is cleaner).
- One per edition date, id `YYYYMMDD`; corrections/backfills never notify;
  foreground arrival uses in-app notice instead of system notification (§4.4).
- Profile toggle (new, default **on**): `সকালে নতুন সংস্করণের খবর`
  ("morning news of the new edition") controlling Stage 2 arming + automatic
  notifications. Turning it off cancels the job immediately. It does not
  affect manual/cold-start sync. Copy finalised with Rudro's Bengali eye at
  build time (standing rule: settings Bengali must be natural).
- If `POST_NOTIFICATIONS` denied: Stage 2 still arms (permission may be
  granted later in system settings), job still checks, notification post is
  a silent no-op; sync behaviour unaffected (F11). No re-prompting beyond
  today's single startup request.

---

## 7. Implementation plan (only on Rudro's go; staged, each shippable)

**Stage 1 — foreground (mechanisms a+b), zero deps**
1. `SyncCoordinator` (§4.1): single-flight, reasons, persisted throttle/
   backoff, morning window. Route cold start / pull / Profile through it
   (behaviour-preserving; pull/manual bypass throttle).
2. Index-ETag fast path (§4.3) in `EditionDownloadService`, with full-walk
   guarantee for manual + first-cold-start-of-day. Verify live Pages headers
   and engine index-regeneration assumption first.
3. `WidgetsBindingObserver` resume hook in `_NirjasAppState` (§4.2).
4. Periodic 15-min timer (§4.4) + `setEditions(autoSelectNewest:)` guard +
   in-app arrival notice; suppress system notification while foregrounded.
5. Unit tests (§8), analyze, full suite, APK size check, dark/light
   screenshots of arrival notice for Rudro before build (standing rule).

**Stage 2 — background job (mechanism c3), zero deps**
6. Kotlin `MorningCheckJobService` + channel methods in `MainActivity.kt`:
   `armMorningCheck(indexUrl, newestHeldDate, lastNotifiedDate, title, body)`,
   `cancelMorningCheck()`. Native prefs mirror; retry ladder; notification
   post with tap intent.
7. Manifest: `RECEIVE_BOOT_COMPLETED`, job service declaration
   (`BIND_JOB_SERVICE`). No other permission.
8. Dart: arm on boot + resume + after each successful sync; Profile toggle
   (§6) cancels/arms; settings honesty line re OEM delays.
9. Device checklist (§8) on Rudro's phone before claiming it works for him
   (standing rule: gate/emulator ≠ his phone).

**Stage 3 — only if evidence demands:** swap Stage 2 internals for C1
`workmanager` (download-before-notify) if Stage 2 proves unreliable on his
device or he asks for pre-downloaded mornings. Stage 1 is untouched by this
swap; coordinator/notifiable semantics carry over.

---

## 8. Test plan

**Unit/widget (extend `test/phase5_test.dart` patterns, fake fetcher):**
- Coordinator: concurrent triggers join one check; throttle skips automatic,
  never manual; morning-window 5-min rule; backoff doubles/caps/resets;
  persisted state survives coordinator recreation.
- Index-ETag: `304` ⇒ zero edition fetches; `200` ⇒ full walk; manual check
  ignores fast path; correction with changed index still lands + never notifies.
- Arrival: foreground + on-Home-at-newest ⇒ auto-switch; reading older/pushed
  route ⇒ no switch, in-app notice, no system notification; background ⇒
  system notification exactly once; re-check same edition ⇒ no re-notify.
- Dhaka arithmetic: next-08:15 computation across device timezones, month/
  year boundaries, already-past-08:15 ⇒ tomorrow.

**Device checklist (real phone, then one budget OEM device if available):**
- Open across a (simulated) publish: edition appears unaided, reader not yanked.
- Background 20 min → resume: syncs; background 2 min → resume: no network
  (throttle) — verify via coordinator debug log/`adb`.
- Swipe-kill evening → morning notification arrives, tap → today's edition.
- Reboot overnight → job still fires (`adb shell dumpsys jobscheduler`).
- Doze: `adb shell dumpsys deviceidle force-idle` → job deferred, fires on
  maintenance/exit, still truthful.
- Airplane mode at 08:15 → no notification; connectivity restored → deferred
  check notifies once.
- Late publish simulation (fake index without today, then with) → retry
  ladder notifies only after today appears; correction-only change → silence.
- Permission denied → sync fine, no notification, no nag on relaunch.
- Toggle off → job cancelled (`dumpsys jobscheduler` empty), no notification.
- OEM battery settings at default (not exempted) — test the honest path,
  not the exempted one.

---

## 9. Rollback & blast radius

- **Stage separation:** Stage 1 and Stage 2 ship/revert independently. Stage 1
  touches trigger plumbing + one flag on `setEditions`; download/validation/
  notification semantics unchanged. Stage 2 adds a job that only reads the
  index and posts a notification; it cannot corrupt editions, prefs, or SRS
  state — worst case is a missing or (rarely) premature notification.
- **Kill switches:** Profile toggle cancels Stage 2 instantly. A
  SharedPreferences flag can disable automatic triggers (resume/periodic)
  reverting to exactly today's three manual/cold triggers without an APK
  downgrade; remote ui-config could carry the same flag if ever needed.
- **No data migration:** new prefs keys only; old APK reading new prefs is
  unaffected; downloaded-edition format untouched. Downgrade-safe.
- **Size:** Stage 1 ≈ 0, Stage 2 ≈ KBs; 26.2 MB stays far under 30 MB.
  (C1 would need a measured delta before adoption.)
- **Risks that remain:** OEM suppression (F7, mitigated not solved);
  index-ETag assumption (§4.3, verified before reliance + full-walk
  backstop); arrival-notice UI taste (Rudro reviews screenshots pre-build);
  notification-before-download residual (§5.3, disclosed).

---

## 10. Decisions for Rudro (consolidated)

1. **Stage 1 + Stage 2 as designed** (zero new dependency), or Stage 1 only
   for now? — Recommendation: both; Stage 2 is the "notify me in the morning"
   half of his question.
2. **Notification before download** (Stage 2 tap downloads in seconds) vs
   **downloaded before notification** (needs `workmanager` dependency, C1)?
   — Recommendation: before-download; add the dependency only if his phone
   proves Stage 2 unreliable.
3. **Low-data mode:** should while-open auto-sync still download the edition
   (~350 KB) when low-data is on, or only notify in-app and wait for tap?
   — Recommendation: respect low-data for *automatic* downloads (manual/
   cold-start unchanged), since he turned it on for a reason.

**Open verifications at build time:** live Pages `ETag`/`Cache-Control`
headers on the index; engine regenerates index on any payload correction;
Rudro's device brand/Android version for the §8 checklist; final Bengali
settings copy with his eye on it.
