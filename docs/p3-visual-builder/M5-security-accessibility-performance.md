# P3 Milestone 5 — Security, Accessibility, Performance Hardening

Date: 2026-12-18 (night). Baseline: v1.6.1+2020 + P3 M2–M4
(regression set 194/194 before edits, re-verified). Backup:
`~/workspace/nirjas-backups/pre-p3-m5-2026-12-18/` (lib/, test/,
pubspec.yaml). Zero new dependencies (pubspec unchanged). No
bundled edition content touched. No APK built in M5 (M6 owns
release); nothing here is device-verified yet.

Contract: `Transfer_Dock_Text_20261218222426.txt` §§8, 11, 12,
13, 15-M5.

## Defects found and fixed (each with a regression test)

| # | Severity | Defect | Fix |
|---|---|---|---|
| 1 | High | `importDesignProfile` **threw** on non-finite numbers: JSON `1e999` decodes to Infinity and `canonicalJson` crashed encoding it during the integrity check, violating the documented never-throws contract. | Iterative non-finite scan rejects bilingually before digest/parse; `canonicalJson` made total (non-finite → `null`). |
| 2 | High | Deeply nested import files (30k brackets, well under the 256 KB cap) **stack-overflowed** the decoder/canonicalizer. | String-aware iterative depth pre-scan (cap 64; real profiles nest <30) rejects before any recursive parsing. Brackets inside strings don't count. |
| 3 | High | Locked-singleton restoration could create **duplicate node ids**: a node squatting on `home.masthead` (etc.) with a different type survived sanitization, the real masthead was restored beside it, and the imported profile then failed re-parse (`duplicate node id` fatal) — silently lost on reload. Reproduced for home/exam/vocab/english/me/knowledge. | Locked-id impostors are renamed (`u.imported.*`, content kept) during import sanitization and during load-time merge (`renameLockedIdImpostors`), with a dropped-report entry. Remember tiles excluded (replacement types under kind ids are legitimate — caught by existing tests, regression test added). |
| 4 | High | `theme_overrides` unknown keys rode through import → re-export untouched: a file carrying `bookmarks`/`quiz_history` in theme overrides would be **re-exported with them**, breaking the export-privacy guarantee. `nav` was cleared but unreported. | Import keeps only the validated `appearance` snapshot; every other theme-override key and any nav structure drops with a report entry. Export scan test covers learning/personal keys on every accepted import incl. fuzz. |
| 5 | Medium | Import accepted trees beyond builder caps (302 nodes on Home, depth 10): the profile then failed `validateUiTree`, so **every later builder Apply was rejected** — editing effectively locked. | `sanitizeUiTree` enforces builder depth (6) and per-screen node cap (120, reserving room for restored locked singletons), dropping extras with a report. Every accepted import now validates on every screen (asserted in tests incl. fuzz). |
| 6 | Medium | Action/data-binding **params were unsanitized**: `practice.open` params could carry arbitrary `target`/`route` values into dispatch; data params arbitrary keys. | Per-action/per-source param allowlists (`story.open` depth/readingTier, `practice.open` target ∈ practice destinations, `remember.fact` index clamped); everything else drops with a report. Meta likewise allowlisted to validated `origin`/`duplicate_of`/root `removed_defaults`. |
| 7 | Medium | Store-level reserved-id hole: `saveProfile('index')` / `('active_profile')` would have overwritten `index.json`/the legacy mirror (only `default` was guarded). Stored profile files were read unboundedly. | `isSafeProfileId` excludes reserved + default ids everywhere (file + memory stores); stored reads capped at 1 MB. |
| 8 | Medium | Failed persistence was swallowed: in-memory profile silently diverged from disk and would vanish/change on restart with no signal. | Controller tracks last-persisted (last-valid) documents; a failed write rolls the in-memory entry back to last-valid (or removes a never-saved profile, reactivating Default if needed), surfaces `persistError`, and clears it on the next successful write. Atomic temp+rename already protected the on-disk copy. Index-write failure records the error only (index is a cache; load rescans). |
| 9 | Medium | Last-valid recovery gap: if the active stored profile was corrupt (index pointing at it), load stranded the reader on Default even when a valid legacy mirror existed. | When no stored profile loads, legacy-mirror migration/recovery runs regardless of the stale active id. Corrupt-among-valid already skipped bad files and kept the rest (tested). |
| 10 | Medium | Builder accessibility: preview toggles and tabs were <48dp with no button/selected semantics; structure rows, ghost strips, preview blocks and move-to rows had no button/selected/locked semantics. | All ≥48dp where tappable; Semantics(button, selected, label incl. locked/hidden/only-one) on tabs, toggles, structure rows, ghost strips, preview blocks, move-to rows. |
| 11 | Medium | Contrast guardrail only judged when **both** colours were explicit: a dark custom background under default dark ink warned about nothing. No safe alternative was offered. | One-sided colours are judged against the theme default they sit with; warning now carries a one-tap "Use a readable text colour" (BN/EN) that applies black/white, whichever contrasts ≥ the other. Warn-never-forbid preserved. |
| 12 | Medium | Builder overflow/clipping at large text / narrow widths (eye-checked): fixed 300dp preview overflowed the editor column at 2.0×; session-bar Apply truncated; editor reason squeezed to a sliver; accordion header and masthead streak tag overflowed rows at 320dp; Me stats labels broke mid-word four-across at 2.0×. | Adaptive preview height (30% of editor, capped 135dp at large text); session bar wraps with full button labels; header stamp/button wrap under title at large text; tab/preview-toggle rows scroll horizontally with Reset pinned; accordion tag/meta and masthead tag flexible; Me stats go 2×2 above 1.3×. |

## Security test report

New `test/p3_m5_hardening_test.dart` (26 tests). Hostile-import
matrix across **all** builder screens including M4 types:
malformed JSON, oversized (>256 KB), invalid/clamped props
(practice target/fill, action-row action/target, flex, title
length), unsupported envelope/profile format and schema
versions (newer, zero, fractional, negative), deep nesting
(60k brackets; 30k-deep map in envelope), excessive nodes
(300 on one screen), invalid data bindings and params, unsafe
action injection (`javascript:` target, `/admin` route,
`../../etc` data param), locked-core unlock attempts
(host-authority meta, hidden locked, omitted locked,
locked-id impostors on all six locked screens), singleton
duplication, nesting violations (wrong-screen types, heading
on Knowledge, leaf children), non-finite numbers (envelope +
bare), reserved/traversal/Default profile ids, integrity-hash
mismatch/missing, Default-overwrite attempt, theme/nav/meta
smuggling. Every case is rejected bilingually or sanitized
with a dropped-report entry; every accepted import is
asserted builder-valid on every screen, re-parseable, and
export-scanned free of learning/personal keys.

Seeded mutation fuzz (deterministic, seed 20261218): 300
mutated profile documents (value junking, key deletion,
child duplication, `bookmarks` smuggling) through both
envelope and bare import — **13 accepted (all clean per the
assertions above), 287 rejected bilingually, zero throws**.

Compatibility: P2 home/remember-only format-1 profile imports
and re-exports as format 1; customizing a P3 screen exports
format 2 and round-trips exactly; this build reads 0/1/2 and
rejects newer with an update message (both envelope and
profile stamps). Preview+confirm flow unchanged (import
returns a sanitized profile + report; nothing is stored or
activated until the caller confirms; `addImportedProfile`
assigns a fresh id).

Failure recovery: corrupt active profile → last-valid mirror
recovered; corrupt profiles among valid ones skipped with
issues recorded; failed persist → rollback + `persistError`
+ recovery on next write; never-saved profile removed on
failed first persist; session dispose (interruption) discards
staged edits with zero writes; invalid staged layout
(locked-hidden) rejected on Apply, last valid untouched;
Remember replacement survives load merge.

## Accessibility report

Widget tests (`p3_m5_hardening_test.dart`, real fonts loaded
so geometry measures shipped Bengali typography): builder
renders with **zero exceptions** at font scale 1.0/1.3/2.0 ×
width 320/360dp × light/dark (Home), plus selector and
Practice at 320dp/2.0× and Me (EN) at 320dp/2.0×. Touch
targets ≥48×48dp asserted for tabs, preview toggles,
undo/redo, Cancel/Apply. Semantics asserted: selected tab
(button+selected), structure row (button + label), locked row
label contains "locked". Contrast: one-sided dark background
warns and the safe-alternative applies `#FFFFFF`; readable
pair shows no warning; palette/ink contrast pairs already
covered by M2/P2-M5 suites (≥4.5:1). Reduced motion: builder
renders with `disableAnimations`; `AppMotion.duration`
collapses to zero; ticker already honours reduce-motion;
builder has no custom animations.

Screenshots (test-rendered, real bundled data + real fonts,
**not** device screenshots), eye-checked, in
`~/workspace/nirjas-p3-visual-qa/` (`manifest-m5.tsv`),
0 rendering exceptions:

- 22 selector 320dp 2.0× dark BN
- 23 home editor 320dp 2.0× light BN
- 24 home editor 360dp 1.3× dark BN
- 25 practice editor 320dp 2.0× light BN
- 26 me editor 360dp 2.0× dark EN (stats 2×2, labels whole)
- 27 home editor 320dp 1.3× light BN
- 28 exam editor 360dp 1.0× light BN (real track selector)

Eye-check notes: at 2.0×/320dp the structure list shows its
hint and first rows only — header, preview, tabs and session
bar legitimately consume the screen; everything scrolls and
nothing clips. The app-bar title ellipsises at 320dp with two
actions (by design: fixed bar height, scaler clamped 1.5×;
semantics carry the full title). Preview width toggles
(412) scroll horizontally at 320dp/2.0×.

## Performance report

Test-level measurements (host VM, indicative only):

- Persistence coalescing: 20 staged edits → **0 writes**;
  Apply → exactly 1 profile write + 1 index write.
- Undo history bounded at cap 50 (120 edits → ≤50 undos).
- Near-cap tree (119 nodes on Home): import+sanitize
  ~12–18 ms; 50× `validateUiTree` ~3–10 ms; 50× export
  ~220–300 ms producing 45,643 bytes (well under the
  256 KB import cap).
- Profile switching: exactly one notify per switch (no
  intermediate half-switched frame).
- Scoped rebuilds: builder edits rebuild the builder page
  (preview + structure) via session listener; staged edits
  notify the controller (screens behind the builder rebuild
  with staged state — existing P3 behaviour, unchanged);
  only the active builder tab is built. No whole-app rebuild
  per keystroke beyond controller listeners.
- Scroll: structure list is a lazy `ListView`
  (cacheExtent 3000); preview scrolls independently.
- APK size estimate: source delta +~19 KB across 9 lib
  files, zero new dependencies, pubspec unchanged; compiled
  delta will be smaller. Baseline APK 25,749,665 bytes —
  comfortably under 30 MB. Final measure is M6's.

Honest limits: no device/emulator frame timing, scroll
jank, or memory profiling was possible here; numbers above
are host-VM test timings, not on-phone performance.

## Tests (exact)

- New `test/p3_m5_hardening_test.dart`: **26/26 passed**
  (12 security, 7 recovery incl. Remember-merge regression,
  3 performance, 4 accessibility).
- New `test/p3_m5_visual_qa_test.dart` (gated `P3_M5_QA=1`):
  **7/7 shots, 0 exceptions**.
- Regression set (M2, M3, M4, ui_engine, ui_style_engine,
  design profiles, P2.1, remember mosaic, P2-M5
  security/a11y, M2 design system) + M5: **220/220 passed**
  (194 baseline + 26 new). One intermediate regression
  (Remember replacement renamed as impostor) was caught by
  this set, fixed, and covered by a new test.
- `flutter analyze lib` + M5 tests: **No issues found**.
- Full app suite not re-run in M5; baseline 1067/96/78 with
  78 pre-existing failures stands until M6.

Changed files (9 lib + 2 test): `ui_profile_transfer.dart`,
`ui_component_spec.dart`, `ui_profile_controller.dart`,
`ui_profile_store.dart`, `ui_style_editor.dart`,
`visual_builder_screen.dart`, `home_sections.dart`,
`nirjas_components.dart`, `me_hub_screen.dart`;
`test/p3_m5_hardening_test.dart`,
`test/p3_m5_visual_qa_test.dart`.

## Remaining limitations / M6 inputs

- Not device-verified: TalkBack traversal order, real
  320dp hardware, drag feel, frame timing/scroll jank,
  process-death during Apply (simulated by dispose only).
- App-bar title ellipsises at 320dp with two actions
  (semantics full); preview 412 toggle scrolls off at
  320dp/2.0×; structure list is short at 2.0× (scrolls).
- `persistError` is surfaced on the controller but has no
  dedicated UI banner yet — M6 may wire a snackbar in the
  profile manager/builder.
- Index-write failure has no rollback (by design; files are
  truth, load rescans) but also no retry until next write.
- M6: full suite + validators, signed APK + size/signing
  verification, final visual QA sweep incl. M5 a11y set,
  on-phone check by Rudro.
