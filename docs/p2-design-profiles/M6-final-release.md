# Nirjas — Milestone 6: Final Release (P2 + Visual Transformation)

**Date:** 2026-12-18 · **Release:** v1.6.0+2019 (arm64 versionCode 4019)
**APK:** `~/workspace/nirjas-build-2026-12-18-p2/nirjas-v1.6.0-2019-arm64.apk`
**On-device checklist:** `~/workspace/nirjas-build-2026-12-18-p2/REVIEW-CHECKLIST.md`
**Snapshot before M6 edits:** `~/workspace/nirjas-backups/pre-m6-2026-12-18/`
(pubspec.yaml, assets/editions listing, 97 canonical edition JSONs,
app_update_service.dart, app_update_test.dart).
**Not uploaded anywhere.** Delivery/upload is Rudro's call.

**Testing-scope statement (honest):** No device or emulator was available.
Install/launch, native share/picker intents, on-device IPA glyph fallback,
frame performance and notification display are **NOT device-verified**.
Verification is: release validators, full automated test suite (actual run,
below), `flutter analyze`, in-build `validateEditions`, apksigner/aapt,
APK content inspection, and the M5 test-rendered visual QA package
(77 PNGs, eye-checked in M5 — golden/test renders, not device screenshots).

## 1. Bundle refresh — none needed, proven by byte-compare

Canonical editions: `~/workspace/nirjas-engine-next/editions/` — 48 editions,
2026-11-01…2026-12-18 (97 JSON: 48 `data-*.json` + 48 `bn-*.json` +
`index.json`). **No 2026-12-19 edition exists yet** (checked 2026-12-18
evening); Dec 18 is the latest verified edition and is bundled.
SHA-256 byte-compare of all 97 files:

- `app/assets/editions/` vs canonical: **97/97 identical, 0 diff, 0 missing,
  0 extra** — bundle was already current, nothing refreshed.
- `sarangsho-plus/editions/` vs canonical: **97/97 identical** — no drift.
- Validator copies: `sarangsho-plus/tools/validate_editions.py` +
  allowlist are byte-identical to the `nirjas-engine-next/tools/` copies.
  No content was altered and no check weakened.

## 2. Release validators — PASS

- `python3 tools/validate_editions.py` (sarangsho-plus): **exit 0,
  "ALL EDITIONS PASS"**, 35,714 PASS lines. 3 known non-failing FLAGS:
  Nov 2 HSC corrected-baseline; Nov 8 longest-correct 16/25; Nov 10
  longest-correct 14/25 (allowlisted content limits).
- `dart tools/validate_bangla.dart`: **exit 0, "PASS: no Bangla
  violations"** — 30,941 Bengali-display strings scanned in 96 edition
  files + stringsBn, 0 violations, 41 allowlist-suppressed.
- Both also ran **in-build** via the Gradle `validateEditions` task
  (hooked to `preReleaseBuild`, no bypass): build log shows
  "ALL EDITIONS PASS" and "PASS: no Bangla violations."

## 3. Version bump

`1.5.1+2018` → **`1.6.0+2019`** (arm64 versionCode 4018 → **4019**, installs
over the previous build; same package + certificate). Minor-version bump
justified: P2 is a major feature release (Design Profiles, app-wide design
system), not a patch. Updated in lockstep:
`app/pubspec.yaml`, `AppUpdateService.currentVersionCode` 2018→2019, and
the version test. One further legitimate test fix: the "newer version
advertised" fixture advertised code 2017, already stale against 2018
(pre-existing failure, M5-classified); it now advertises
`currentVersionCode + 1` so it cannot rot again. `app/app-version.json`
(the remote update advertisement, still naming 2016/1.5.0) was **not**
touched — updating/publishing it belongs to the upload step, not M6.

## 4. Tests — full suite ACTUAL run (twice) + analyze

`flutter test --machine`, machine-counted, non-hidden tests only
(177 hidden suite-loading events excluded):

- Run 1 (before fixture fix): **1048 pass / 96 skip / 79 fail**.
- Run 2 (final code, after fixture fix): **1049 pass / 96 skip / 78 fail**.
  The only delta is the fixed app-update test; zero new failures.

Reconciliation with M5's projection (≈1229/96/75): M5's pass count included
the 177 hidden loading events (1049+177=1226; +4 stage3 goldens below
−1 fixture fix = 1229) and skip 96 matches exactly. Failures 78 vs
projected 75 = +4 stage3 home goldens (below) −1 app-update fixture fixed.

Remaining 78 failures, all classified pre-existing, **no new functional
regressions** (every failing test name matches the M5 classification
families; full list in run log):

- Data-bundle/stale fixtures pinned to 26 editions/367 stories or Nov-26
  specifics: word_links 19, ui_directions 6, word_display 6,
  concept_chains 6, widget 3, renovation_17_26 3, syllabus 3,
  story_constellation 3, merge_wiring 3, story_layout 2, merged_ui 2,
  memory_tricks 2, precedent_explorer 2, story_lenses 2, + 8 singles
  (one_liner_gist, story_linking, forecast_fake_real, story_dna,
  claim_anatomy, memory_bridge, bistarit_deep_sections, word_detail).
- `remember_box_fix_renders` 2 — known M5 data fixtures ("2 / 14" vs
  15 stories; word no longer present). Render exceptions: 0.
- `stage3_golden` home ×4 — **new since M5 regen, explained**: bundle grew
  47→48 editions after M5 regenerated goldens; home golden diff is 0.09%
  (312px, edition-count/date text). Data drift, not a layout defect.
  Regenerating is a fixture decision, left for Rudro/next maintenance.
- `bangla_validator` snapshot 1 — checked-in snapshot is stale in the
  *good* direction (expects bn-2026-11-02: 16 suppressed, actual 14;
  bn-2026-11-25: 8, actual fewer); the validator itself passes with
  0 violations (§2). Snapshot regeneration left as maintenance.
- `justified_text` 1, `ui_directions` palette-hex 1 (inside its 6) —
  pre-M2/M4 expectations, M5-classified.

Vs original baseline 937/18/138: pass +112, skip +78 (screenshot/QA
harnesses added since, skipped by design), fail −60 (141 goldens
regenerated in M5 after eye-check). Profile CRUD/switch/import/export/
share-seam/security/migration, home+layout editor, Mosaic/Classic, style
editor, search/bookmarks/quiz/flashcards/vocabulary/exam/navigation suites
all pass within the 1049.

`flutter analyze` (whole app): **0 errors, 0 warnings, 10 info lints, all
in test files** (pre-existing style lints); `lib/` clean.

## 5. Build

`flutter build apk --release --split-per-abi --target-platform android-arm64`
— exit 0, `validateEditions` ran in-build (§2). One non-fatal note: the
Kotlin compile daemon failed to connect and Gradle fell back to in-process
compilation; build still succeeded. No new dependencies.

## 6. APK verification

| Check | Result |
|---|---|
| File | `nirjas-v1.6.0-2019-arm64.apk` |
| Size | **25,684,049 bytes** (25.7 MB) — below 30 MB; +130,292 vs 4018's 25,553,757 |
| APK SHA-256 | `1f7f1372db6ecee8b65912dc8a42975726d5dc3e29c439e8ace2214754c98276` |
| apksigner | **Verifies** (v2 scheme, 1 signer), exit 0 |
| Cert SHA-256 | `b8d0d003dc79ec7e28f86d8b61b9a4802c4dce573260f8fbace1239c537e1db7` — **matches required** |
| Cert DN | CN=Sarangsho Plus, OU=Sarangsho Plus, O=Sarangsho Plus, L=Dhaka, C=BD (RSA 2048) |
| aapt package | `com.nirjas.app`, versionCode **4019**, versionName **1.6.0** |
| SDK | minSdk 24, targetSdk 36, compileSdk 36 |
| Permissions | INTERNET, POST_NOTIFICATIONS, VIBRATE, DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION |
| Label | নির্যাস |
| Contents | 558 entries, zip integrity OK; 97 edition assets (48 data + 48 bn + index, latest data-2026-12-18); arm64-v8a only (`libapp.so`, `libflutter.so`, `libdatastore_shared_counter.so`); classes.dex + classes2.dex |
| Install/launch | **NOT device-verified** (no device/emulator) — see checklist |

## 7. Part 14 acceptance checklist

Evidence pointers: M1 `M1-visual-audit.md`, M2 `M2-design-system.md`,
M3 `M3-profile-architecture.md`, M4 `M4-app-wide-integration.md`,
M5 `M5-testing-visual-qa.md` + `~/workspace/nirjas-p2-visual-qa/` (77 PNGs).

### Design quality
- [x] All 35 screens audited — M1 (35 files + shell, ~45 surfaces).
- [x] Generic visual patterns identified — M1 §1 (block spam, one-volume,
  dashboard drift, icon-per-label).
- [~] Unnecessary decorative elements removed — **partial**: duplicate
  titles/legend/ellipsis removed (M4/M5), but story-hero bar-chart motif +
  word-detail waveform kept as pre-existing approved identity, flagged in
  M5 §1; profile garden/readiness compositions kept (M4 §6).
- [x] Consistent design system — M2 tokens/components, applied M4.
- [x] Bengali typography refined — M2 §2 (Anek Bangla/Gelasio, picker);
  IPA tofu in test renders, on-device fallback unverified (M5 §1).
- [x] Light/dark polished — M2 charcoal dark, M5 light+dark QA, 8 defects
  fixed; contrast ≥4.5:1 asserted both modes (M5 §6).
- [x] Screen-specific layouts differentiated — M4 §3 (reading/Remember/
  exam/hubs/reference rhythms).
- [x] No fabricated visual information — real data only; preview sample
  facts labelled in-app (M3/M5); donut semantics guarded (P1/M3).
- [x] Existing approved Mosaic preserved — Mosaic default, Classic
  selectable, QA shots 08/09 light+dark.

### Design Profiles
- [x] Profile gallery — M3 manager, QA shot 20.
- [x] Create / Duplicate / Rename — M3, tested (M3/M5 suites).
- [x] Delete with safeguards — confirmation, default undeletable, active
  delete falls back (M3).
- [x] Activate without restart — one-notify switch asserted (M5 §7).
- [x] Permanent default — virtual, synthesized, never stored (M3 §2).
- [x] Independent storage — one file per profile, atomic writes (M3 §2).
- [x] Persistent selection — prefs pointer + index; restart persistence
  in checklist for device confirmation.
- [x] Preview — preview sheet with real Remember miniature, QA shot 26.
- [x] Import / Export — M3 §5–6; security-tested M3+M5 §4 (oversized,
  malformed, tampered, injection, nesting/node bombs, future versions).
- [~] Native sharing — **implemented** (platform channel, ACTION_SEND +
  FileProvider, document picker/save, M3 §7) and contract-tested at the
  Dart seam; **not device-verified**.
- [x] Validation and sanitization — M3 + M5 §4 (14/14 new security tests).
- [x] Migration — P0/P1 + appearance migrate with backup; rollback
  procedure executed in test (M5 §5).

### Integration
- [x] P0 preserved — home via renderer, reorder/hide/restore/reset tested.
- [x] P1 preserved — style editor Apply/Cancel/undo/redo, semantics guard.
- [x] Style Editor integrated — inside profiles, QA shot 27.
- [~] Screen-specific customization works — **honest scope**: engine
  customization is home + Remember; other screens follow the profile via
  palette/font/theme/density/scale (M3 coverage note).
- [x] Profile switching preserves learning data — appearance-only
  documents; export contains appearance only (M3/M5 tests).
- [x] P3-compatible serialization — reserved fields, no format break
  needed (M3 §9); no absolute positioning.

### Quality
- [x] Automated tests — §4 actual runs.
- [x] Regression tests — §4 classification; no new functional failures.
- [x] Visual QA — 77 test-rendered PNGs eye-checked (M5), not device shots.
- [x] Accessibility checks — font scale 1.0/1.3/2.0 + 360dp, ≥48dp
  targets, contrast, reduced motion, semantics (M5 §6).
- [~] Performance checks — **test-level only** (one notify/switch,
  <32 KB profile/export, no new deps/network); no device profiling.
- [x] Release validator passes — §2, standalone + in-build.
- [x] APK signature verified — §6, cert matches required SHA-256.
- [ ] APK installs and launches — **UNVERIFIED**: no device/emulator.
  First item on the review checklist.
- [x] APK below 30 MB — 25,684,049 bytes.

## 8. Part 15 delivery mapping

1. Implementation report: M1–M6 docs in `~/workspace/nirjas-p2-docs/`.
2. Created/modified paths: per-milestone docs; M6 changes in §9.
3. Design audit: M1. 4. Design system: M2. 5. Profile architecture: M3.
6. Import/export format: M3 §5–6. 7. Migration: M3 + M5 §5.
8. Security validation: M3 + M5 §4. 9. Exact test results: §4.
10. Baseline comparison: §4. 11. Version/versionCode: 1.6.0 / 4019.
12. APK size: 25,684,049 bytes. 13. Signature: §6.
14. Screenshots: `~/workspace/nirjas-p2-visual-qa/` (77 PNGs + README,
test-rendered, labelled as such). 15. Known limitations: §7 partials +
§10. The APK itself is in the build folder, **not uploaded**.

## 9. Files modified in M6

- `app/pubspec.yaml` — version 1.5.1+2018 → 1.6.0+2019.
- `app/lib/services/app_update_service.dart` — currentVersionCode 2019.
- `app/test/app_update_test.dart` — version expectation 2019; stale
  advertised-newer fixture 2017 → currentVersionCode+1.
- `app/android/local.properties` — flutter.versionName/Code auto-updated
  by the build (1.6.0/2019).
- Created: this doc, build-folder APK + REVIEW-CHECKLIST.md, pre-M6
  snapshot. Bundle/editions/validators: **unchanged** (already identical).

## 10. Known limitations

- Install/launch/native intents/on-device IPA/performance/notifications:
  not device-verified (no device/emulator).
- 78 pre-existing test failures remain (stale fixtures/snapshot/goldens,
  §4) — fixing means fixture rewrites against the 48-edition bundle;
  recommended maintenance, not silently done in a release milestone.
- Decorative motif + hub compositions kept deliberately (§7).
- Engine customization scope is home + Remember (§7).
- `app-version.json` remote advertisement still names 1.5.0/2016;
  update it when/if this APK is published.
- Dec 19 edition does not exist yet; bundle is current through Dec 18.
