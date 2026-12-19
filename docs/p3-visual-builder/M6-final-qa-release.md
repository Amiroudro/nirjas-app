# P3 Milestone 6 — Final QA and Release

Date: 2026-12-18 (night) / 19 (Dhaka). Baseline: v1.6.1+2020
(tests 1067 pass / 96 skip / 78 pre-existing fail; APK 25,749,665
bytes, arm64 versionCode 4020). Contract:
`Transfer_Dock_Text_20261218222426.txt` §§13, 14, 15-M6, 16, 17, 18.
Release: **v1.7.0+2021**, arm64 versionCode **4021**.

A previous M6 worker was killed by a runtime restart mid-task.
This milestone was completed by inspecting its partial state,
verifying every piece of it with fresh evidence, and finishing
the rest. Nothing was taken on trust from the partial state.

## Partial M6 work found, verified, and reused

Found in place: pubspec already `1.7.0+2021`;
`~/workspace/nirjas-build-2026-12-18-p3/REVIEW-CHECKLIST.md`
(no APK); `~/workspace/nirjas-p3-visual-qa/manifest-m6.tsv` +
14 PNGs (29–42) + package README; backup
`~/workspace/nirjas-backups/pre-p3-m6-2026-12-18/`; no M6 doc.
Diffing against that backup showed the killed worker had also:

- bumped `AppUpdateService.currentVersionCode` 2020 → 2021
  (+ its test expectation);
- fixed a real Practice bug: the exclusive-accordion scope
  returned the identical child widget from `build`, so tapping a
  closed group did nothing (`practice_screen.dart`, now an
  InheritedWidget; regression test added to
  `p3_m4_integration_test.dart`);
- fixed accordion-header squeeze at narrow widths
  (`nirjas_components.dart`: stack tag/title/meta below 290dp
  inner width; normal widths unchanged);
- fixed builder tab-row clipping at large text
  (`visual_builder_screen.dart`: short visible labels যোগ/রিসেট
  at ≥1.15×, semantics keep the full label);
- adjusted one `phase3_shots_g5_test.dart` finder
  (`.first` → `.last`, same subject, explained in-code: the P3
  exam tree renders as one column so both matches are in-tree);
- regenerated 10 home goldens (phase3-g1 ×2, phase4 ×8).

All of the above was **reused after verification**, not redone:
the 14 M6 PNGs were eye-checked again in full (below), the QA
harness was re-run on current code and reproduced the PNGs
byte-identically, the regenerated goldens were eye-compared
against the frozen v1.6.1 goldens (same layout/content, Dec 18
edition, no garble — pixel-level rendering difference only),
and the full suite / validators / analyze / build were run
fresh in this completion pass. The checklist was kept and
amended (M6-fix verification section + APK hash).

## 1. Full test suite — exact counts, zero new regressions

`flutter test --machine`, exit 1 (expected: pre-existing
failures), parsed from the machine log
(`m6-logs/full-suite-machine.jsonl`, failures listed in
`m6-logs/full-suite-failures.txt`):

| | v1.6.1 baseline | v1.7.0 (P3) | Delta |
|---|---|---|---|
| Pass | 1067 | **1163** | +96 |
| Skip | 96 | **151** | +55 |
| Fail | 78 | **78** | 0 |

The deltas account **exactly** for the new P3 tests, which
proves no baseline test changed status:

- +96 passes = M2 editing-session 36 + M3 builder 12 +
  M4 integration 22 (incl. the M6 accordion regression test) +
  M5 hardening 26.
- +55 skips = gated visual-QA harnesses, skipped in normal
  runs by design: M3 12 + M4 21 + M5 7 + M6 15. (Baseline
  96 skips = m5_visual_qa 78 + remember renders 16 + phase3
  shots 2, unchanged.)
- 78 failures, **all pre-existing**: every one is in 26 test
  files byte-identical to the frozen v1.6.1 snapshot
  (word_links 19, concept_chains 6, ui_directions 6,
  word_display 6, stage3 goldens 4, widget 3, merged_ui 2 —
  the pair M3 already flagged pre-existing — etc.; themes are
  stale bundle-count expectations from the 26-edition era,
  old goldens, and the Bangla snapshot). No P3 test file
  fails. No test was rewritten to obtain a pass; the single
  finder adjustment above preserves its test's intent and is
  documented in-code.

Regression+M5 set from M5 (220/220) is subsumed by this run:
all P3 suites pass within the full suite.

`flutter analyze`: `lib/` — **No issues found** (exit 0).
Whole project: 10 info-level lints, all in four old test files
byte-identical to v1.6.1 (remember_box_fix_renders,
syllabus_living_hardest, ui_directions, word_display); none in
`lib/`, none from P3.

## 2. Visual QA final (contract §14)

Package: `~/workspace/nirjas-p3-visual-qa/` — **52 PNGs, all
Flutter golden/test-rendered, NOT device or emulator
screenshots** (no device/emulator available), real bundled
edition data (latest 2026-12-18) + real shipped fonts,
Bengali-first. `manifest-all.tsv` indexes all 52;
`manifest.tsv` / `-m4` / `-m5` / `-m6` per milestone; README
labels the package honestly.

M6 set (29–42, `manifest-m6.tsv`): customized Home/Practice/
Exam/Vocab editors dark; real Home default vs customized
(light, and customized dark); real customized Practice dark /
Me light; editing state with selection; component browser +
properties dark; narrow 320dp/1.3× and 360dp/2.0× customized
editors. Coverage across the package: light + dark, default +
customized, different arrangements, editing/preview states,
font scaling 1.0/1.3/2.0×, narrow 320dp geometry.

Verification in this pass: all 14 M6 images eye-checked
individually — clean, Bengali reads naturally, no clipping
mid-word, ghost strips labelled, locked cores explained.
Known minor items, accepted and documented in the package
README: app-bar title ellipsises at 320dp (semantics carry the
full title), preview 412 toggle scrolls horizontally at
320dp/2.0×, structure list shows first rows only at 2.0×
(everything scrolls), hidden-section ghost strips on non-Home
screens sit above the preview tree (deliberate M4 design),
Knowledge preview uses labelled sample nodes (no bundled
edition carries a knowledge map). Harness re-run
(`P3_M6_QA=1`): **15/15, 0 rendering exceptions**, PNGs
byte-identical to the eye-checked set. No new defects found,
so no re-capture was needed beyond the killed worker's
already-fixed set (tab-label clipping, harness background).

## 3. Validators

Canonical editions byte-compared first:
`~/workspace/nirjas-engine-next/editions/` vs bundled
`assets/editions/` — identical (97 JSON: 48 data + 48 bn +
index, latest 2026-12-18); no sync needed, no content
altered, no check weakened.

- `python3 tools/validate_editions.py`: exit 0,
  **ALL EDITIONS PASS**, 35,714 PASS lines, 3 known
  non-failing FLAGS (Nov 2 HSC corrected baseline; Nov 8
  longest-correct 16/25; Nov 10 14/25 — allowlisted).
- `dart tools/validate_bangla.dart`: exit 0,
  **PASS: no Bangla violations** — 30,941 Bengali strings in
  96 edition files + stringsBn, 0 violations, 41
  allowlist-suppressed.
- Both also ran **in-build** via the Gradle `validateEditions`
  task hooked to `preReleaseBuild` (build log shows both PASS
  lines; no bypass).

## 4. Release APK

`flutter build apk --release --split-per-abi
--target-platform android-arm64` — exit 0, validators in-build
(above). Placed at
`~/workspace/nirjas-build-2026-12-18-p3/nirjas-v1.7.0-2021-arm64.apk`.
**Not uploaded** (per instruction; delivery route is Rudro's
call — GitHub Releases is his stated preference for app builds).

| Check | Result |
|---|---|
| Size | **25,946,061 bytes** (25.9 MB) — under 30 MB; +196,396 vs v1.6.1's 25,749,665 |
| SHA-256 | `6aebb261e66dc28974524ac0cd47a8c77eb6b6bebab60ba314a969572eafce99` |
| apksigner | **Verifies** (v2 scheme, 1 signer), exit 0 |
| Cert SHA-256 | `b8d0d003dc79ec7e28f86d8b61b9a4802c4dce573260f8fbace1239c537e1db7` — matches v1.6.1 / required |
| Cert DN | CN=Sarangsho Plus, OU=Sarangsho Plus, O=Sarangsho Plus, L=Dhaka, C=BD (RSA 2048) |
| aapt package | `com.nirjas.app`, versionCode **4021**, versionName **1.7.0** (installs over 4020) |
| SDK | minSdk 24, targetSdk 36, compileSdk 36 |
| Permissions | INTERNET, POST_NOTIFICATIONS, VIBRATE, DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION |
| Label | নির্যাস |
| Contents | 558 entries, zip integrity OK; 97 edition assets (48 data + 48 bn + index, latest data-2026-12-18); arm64-v8a only (`libapp.so`, `libflutter.so`, `libdatastore_shared_counter.so`); classes.dex + classes2.dex |
| Install/launch | **NOT device-verified** (no device/emulator) — see checklist |

Zero new dependencies: `pubspec.yaml` differs from frozen
v1.6.1 in the version line only.

## 5. Review checklist

`~/workspace/nirjas-build-2026-12-18-p3/REVIEW-CHECKLIST.md`
covers install-over-v1.6.1 + data preservation, builder entry/
selector, editing flows (hide/reorder/add/duplicate/move/
locked/properties/contrast warning/Back/reset), LIMITED
screens, profiles (fork/switch/duplicate/delete, learning-data
isolation), import/export native intents (share sheet, save-to-
file, file picker, wrong-file and old-P2-file handling),
TalkBack, font scaling, dark mode, reduced motion, restart
persistence, mid-edit kill, rotation/split-screen, and
regression spot-checks. Amended in this pass with an
M6-fix verification section (practice accordion tap, narrow
headers, builder short labels, update-check loop) and the APK
size/SHA-256. Everything on it is for Rudro's phone; none of
it is claimed verified here.

## 6. P3 changed files (complete, vs frozen v1.6.1)

Measured by diff against
`~/workspace/nirjas-backups/frozen-v1.6.1-2026-12-18/`
(`m6-logs/p3-lib-diff.txt`, `p3-test-diff.txt`):
**30 lib files (8 new), 11 test files (8 new), 10 regenerated
goldens, pubspec version line only.**

New lib: `screens/visual_builder_screen.dart`,
`screens/me_hub_screen.dart`, `screens/practice_destinations.dart`,
`ui_engine/ui_component_spec.dart`,
`ui_engine/ui_editing_session.dart`,
`widgets/builder_preview.dart`, `widgets/home_sections.dart`,
`widgets/utility_sections.dart`.
Modified lib: `main.dart`; screens english / exam_desk / home /
knowledge_data / practice / profile_manager / profile /
story_detail / vocabulary_lab; `services/app_update_service.dart`
(version code); ui_engine default_profile / ui_engine / ui_node /
ui_profile_controller / ui_profile_store / ui_profile_transfer /
ui_registry / ui_renderer / ui_style_editor;
`widgets/nirjas_components.dart`, `widgets/remember_mosaic.dart`.
New tests: p3_m2_editing_session, p3_m3_visual_builder,
p3_m3_visual_qa, p3_m4_integration, p3_m4_visual_qa,
p3_m5_hardening, p3_m5_visual_qa, p3_m6_visual_qa.
Modified tests: app_update (version expectation),
m3_design_profiles (export-privacy keys, M4-documented),
phase3_shots_g5 (finder, above). Goldens: phase3-g1 home ×2,
phase4 today ×8 (eye-compared, no visible change).

Per-milestone detail: M1 audit, M2 session engine, M3 builder
UI, M4 integration + coverage report, M5 security/a11y/perf —
in this folder.

## 7. Acceptance mapping — contract §18

| Criterion | Status | Evidence |
|---|---|---|
| Visual Builder integrated into Nirjas | Met | Settings + Design Profiles entries; M3/M4; QA shots 01–42 |
| Users can visually modify supported screen structures | Met | FULL Home/Practice/Exam, LIMITED Vocab/English/Remember/Knowledge/Me (M4 coverage table); NONE screens absent, never shown customizable |
| Components added/removed/reordered/configured | Met | M2 ops + M3/M4 UI tests (add/remove/reorder/move/duplicate/hide/props/style per screen) |
| Preview reflects committed and staged designs | Met | Shared section builders for preview + real screens (M4); ghost strips; QA 29–42 |
| Undo/redo/Cancel/Apply reliable | Met (test-level) | M2 session tests (Back matrix, nested, fork-cancel, invalid-commit rejection); M3 widget tests; device feel unverified |
| Profiles retain independent layouts/styles | Met | M4 independence/switch/reset tests; M5 persistence rollback |
| Existing profiles remain compatible | Met | P2 format-1 import/export; conditional format 2 only for P3 screens; merge-missing-defaults (M2/M4/M5 tests) |
| Import/export secure | Met (test-level) | M5 hostile matrix + 300-case seeded fuzz, zero throws, export privacy scan; native intents NOT device-verified |
| Learning data untouched | Met | Tested across switch/apply/preview/import (M3/M4/M5); export contains no learning keys |
| P0–P2.1 functionality intact | Met | Full suite: exact-delta accounting, 0 new regressions (§1) |
| Automated + visual QA complete | Met | 1163/151/78 exact; 52 test-rendered PNGs eye-checked, honestly labelled |
| Signed installable release APK delivered | Met, upload pending Rudro's call | §4; installs over 4020 by package/cert/versionCode; not device-installed by us |
| All limitations disclosed | Met | §9 below + milestone docs + checklist |

Partial/unverified within the above: everything device-only
(install, TalkBack order, drag feel, native share/file
intents, frame timing, process-death during Apply) — listed
in §9, covered by the on-device checklist, not claimed.

## 8. Deliverables — contract §17

1. Production-ready Visual Builder — in APK (device check pending).
2. Integrated component library — spec registry + browser (M2/M3/M4).
3. Supported screen coverage report — M4 doc table.
4. Architecture/schema documentation — M1 + M2 docs.
5. Editing-session/undo-redo documentation — M2 doc.
6. Design Profile integration documentation — M4 doc.
7. Migration/compatibility report — M2 §7, M4, M5 (format 0/1/2, P2 compat).
8. Security + import/export test report — M5 doc.
9. Accessibility report — M5 doc + M6 QA geometries.
10. Performance report — M5 doc (host-VM indicative; no device profiling).
11. Visual QA screenshots — 52 PNGs, test-rendered, labelled.
12. Complete changed-files list — §6 above.
13. Exact automated test results — §1 above.
14. Comparison vs v1.6.1 baseline — §1, §4 (tests + APK size).
15. Release APK — built and placed; **not uploaded** per instruction.
16. APK size/version/signing verification — §4 above.
17. Known limitations/unfinished — §9 below.

## 9. Limitations and unfinished items (explicit)

- **Not device-verified at all**: install-over-v1.6.1, launch,
  TalkBack traversal, drag/touch feel, native share-sheet /
  save-to-file / file-picker intents, notification display,
  frame timing/scroll jank, real 320dp hardware, process-death
  during Apply (simulated by dispose only). Rudro's phone is
  the remaining gate; checklist provided.
- APK not uploaded anywhere; no GitHub release created.
- `persistError` (failed profile write) is tracked and rolled
  back but has no dedicated UI banner yet (M5 note, still open).
- English LIMITED is thin by design (locked date-list core +
  addable entries); Knowledge is presentation-props only and
  its preview uses labelled sample nodes until bundled
  editions carry knowledge maps.
- Exam preview reflects the current track; weights/bank cannot
  both be previewed at once. Non-Home preview selection is
  root-tap + structure list (no per-section tap targets);
  hidden ghost strips sit above the tree on non-Home screens.
- Empty practice group shows an honest empty line instead of
  collapsing (deliberate, stays findable/editable).
- App-bar title ellipsises at 320dp; preview 412 toggle
  scrolls at 320dp/2.0×; structure list is short at 2.0×.
- 78 pre-existing test failures and 10 info lints remain,
  untouched (out of P3 scope; fixing them means rewriting
  stale expectations, which needs its own decision).
- Performance numbers are host-VM test timings only.

## Honest testing scope

Automated: full suite exact counts with arithmetic proof of
zero regressions; analyze; both validators standalone and
in-build; M6 QA harness re-run; apksigner/aapt/zip inspection;
byte-compares for editions, changed files, and PNG identity.
Visual: all 14 M6 images eye-read; 2 regenerated goldens
eye-compared to frozen (rest same set). Not done: any device
or emulator run, any native-intent exercise, any upload.
