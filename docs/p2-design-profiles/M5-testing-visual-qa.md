# Nirjas — Milestone 5: Testing, Refinement, Visual QA

**Date:** 2026-12-18 · **Baseline:** v1.5.1+2018, M1–M4 done.
**Snapshot:** `~/workspace/nirjas-backups/pre-m5-2026-12-18/` (lib/, test/, pubspec.yaml).
**Screenshots:** test-rendered only (no device/emulator), `~/workspace/nirjas-p2-visual-qa/`
— 77 PNGs + README index + manifest.tsv. Harness: `test/m5_visual_qa_test.dart`
(skipped in normal runs; `M5_QA=1 flutter test test/m5_visual_qa_test.dart`).
No new dependencies. M6 release not started.

## 1. Visual QA package (77 shots, all eye-checked)

Coverage: tab shell/home, practice, exam desk, words, english, story detail
(longest-headline story of the newest bundled edition), Remember Mosaic +
Classic (revealed, real facts), quiz, flashcards, revision, word detail,
search, library, Bangladesh topics, world explorer, knowledge index,
profile+settings, Profile Manager gallery (default + customized "Study
desk" + imported "Imported rose"), profile preview sheet (real Remember
miniature, labelled sample facts), Remember style editor (Bengali copy),
home layout editor, onboarding, goal pick, all news, current affairs,
splash/loading, empty + error states — each light **and** dark. Plus
1.3×/2.0× font samples (home, practice, story, quiz, profile, manager),
360dp phone-geometry 2.0× (home, profile), customized-profile home
(ink-cobalt, light+dark), imported-profile Remember. Bengali news content
throughout; no fabricated data (preview sample facts are labelled as such
in-app). Final run: **78/78 tests, 0 render exceptions**.

### Defects found by eye-check → fixed → re-rendered

1. **Profile Manager 2.0×: app bar overflowed 9px**, title ellipsised
   ("Design pro…"). `NirjasAppBar` height is fixed by PreferredSize;
   its text scaler is now clamped to 1.5× inside the bar (body keeps
   full scale). Title reads in full.
2. **Library dark: selected tab label invisible** (muted gold on gold
   fill). A local `labelColor: accentFor` override defeated the theme's
   black-on-fill pairing; override removed.
3. **Home hero 2.0×: headline clipped, gist hidden** inside the fixed
   300px carousel page. Page height now grows with text scale
   (×clamp(scale, 1, 2.2)); 1.0× unchanged.
4. **Home hero 360dp/2.0×: row overflowed 19px right** (tag + "1 / 15"
   counter) — the same overflow the remember_box harness had been
   reporting. Tag is now Flexible, row space-between.
5. **Current Affairs duplicate title** (app bar + in-body
   "Timeline / Current Affairs" header, missed in M4). In-body header
   removed.
6. **Quiz hub justified short lines** opened huge word gaps at scale
   ("25   Questions   •"). Meta/note lines left-aligned; long prose
   justification elsewhere untouched.
7. **Knowledge index showed the canvas edge-line legend** under the
   index list, explaining lines not on screen. Legend now map-view only.
8. **NirjasTag stretched full-width** in Wrap/Column contexts (word
   detail "NOUN" pill across the screen) — `alignment: center` on the
   Container expanded it. Tag is intrinsic-width now.

### Observed, not changed (honest list)

- IPA tofu in test renders (`/ˈsæb.ə.tɑːʒ/` → boxes for ɑ/ː): **no
  bundled font covers U+0251/U+02D0** (verified via cmap inspection).
  Android system fallback likely covers it on device — unverified,
  M6 device check. No font added (size/no-deps rule).
- Story hero decorative bar-chart motif + word-detail waveform:
  data-viz-looking decoration with no data behind it. Pre-existing
  approved identity elements; flagged, not unilaterally removed.
- Remember Mosaic tiles remain text-tall; onboarding has a large empty
  middle; gallery order puts the active profile last; style-editor
  swatch labels ellipsise. Noted for M6/polish, not defects blocking QA.
- Exam Desk initially rendered as a spinner in the harness (real-async
  asset loads); with proper settling it renders fully — harness issue,
  not app.

## 2. Goldens

141 golden PNGs regenerated (of 162) across component_gallery, phase3
g1/g3/g4/g5/g6, phase4, stage3, story_screen, token_sheet,
remember_box renders — **after** eye-checking a 16-image evenly-spaced
sample of the failing test-images plus the full QA package of the same
screens: diffs are the intentional M2 design system + M4 integration
(headers, ledgers, charcoal dark, index-first knowledge) and the M5
fixes above, not defects. Golden suites now pass except
`remember_box_fix_renders` 2 tests, which fail on data fixtures
(expects "2 / 14", bundle now has 15 stories; a firstWhere on a word no
longer present) — its render-exception list is now **0** after fix 4.
Skipped golden harnesses (remember_p1, remember_visual_review,
phase3_g2) left skipped as designed.

## 3. Full suite + failure classification

Machine-counted full run (before golden regen): **1088 pass / 94 skip /
216 fail**. Counting note: this includes the reskin screenshot harness
(126 renders, all passing) and the M5 QA harness skipped (76 then, 78
now); the M4-reported 898/18/215 used a different exclusion, so the
fail count is the comparable figure: 216 ≈ 215 + 1. Of the 216:
**143 golden** (above) + **73 non-golden**, all classified pre-existing
data-bundle/stale-fixture: count fixtures pinned to 26 editions/367
stories (word_links 19, concept_chains 6, word_display 6, ui_directions
6, story_constellation 3, syllabus 3, renovation 3, …), Nov-26-specific
story fixtures, palette-hex expectation predating M2 dark softening,
app-update fixture, justified-text/word-detail expectations predating
M4. Spot-verified none is caused by M5 edits (e.g. widget current-affairs
fails on newest-edition headline lookup, not the removed duplicate
header). Projected after golden regen: **≈1229 pass / 96 skip / 75 fail**
(73 + 2 remember_box fixtures); full suite not re-run end-to-end after
regen (golden suites + regression subset re-run instead, below).

Regression subset re-run after all fixes: m3 profiles + m2 design +
ui_engine + ui_style_engine + remember_mosaic + m5 security/a11y =
**107/107 pass**. `flutter analyze lib/` + new tests: **no issues**.
Profile CRUD/activate/switch/persist/import/export/share-seam/
validation/migration/rollback/default-restore, home + layout editor,
Remember Mosaic/Classic, style Apply/Cancel/undo/redo, replacement +
semantics guard, search/bookmarks/quiz/flashcards/review/vocabulary/
exam/profile/settings/navigation are covered by those suites plus the
QA renders; no real regression found.

## 4. Import/export security (M3 + new `test/m5_security_a11y_test.dart`, 14/14)

M3 already proved: oversized, malformed, wrong format, future
format version, tampered integrity, unknown screen/component/action/
data-source, growth→donut semantic violation, nav injection,
default-id claim, unknown palette/font, font-scale 99, export contains
appearance only, fresh id on import. M5 adds: deep nesting (60 levels →
bounded/rejected, no crash), duplicate node ids (fatal), node-count
bomb (5000 → bounded/rejected), future **schema** version with valid
digest (clear "newer" refusal, bilingual), 500-char markup name /
5000-char description capped (80/280, inert text), wrong-typed fields
(7 shapes, never throw, Bengali error always), export compact
(<32 KB) and re-importable.

## 5. Migration + rollback

M3: P0/P1 document + appearance prefs migrate with backup; appearance-
only migrates; pure default does not; corrupt legacy doesn't block.
M5 adds: **documented rollback procedure executed** — delete
index+profiles, keep the `active_profile.json` mirror → mirror
migrates back as a preserved profile with identical layout (ticker
hidden state intact); P0-shape document (no appearance/nav/metadata/
format_version) migrates with backup, home+remember screens present.

## 6. Accessibility

- Font scale: 1.0/1.3/2.0 renders, 0 exceptions after fixes (incl.
  360dp). App-bar clamp documented in §1.1.
- Touch targets (sample, measured): NirjasChip, NirjasButton,
  NirjasIconButton all ≥48dp height with button semantics + labels.
- Contrast (computed, asserted): text primary/secondary/accent ≥4.5:1
  on background and surface, light and dark; black on selected-fill
  ≥4.5:1 in **all 9 palettes**, both modes; ink on background ≥4.5:1
  all palettes.
- Reduced motion: `AppMotion.duration` collapses to zero under
  disableAnimations (asserted); flashcard flip already respects it (M4).
- Screen-reader: semantics labels asserted on key controls; state is
  never colour-alone (M2 rule, visible in shots: check + word).

## 7. Performance (test-level, honest limits)

Profile switch = exactly one controller notify per switch (asserted;
scoped AnimatedBuilder rebuild, no full-tree restart). Per-profile
storage and export each <32 KB single-line JSON. No new network calls,
no new dependencies (pubspec untouched). Scrolling sanity via renders
only — **no device profiling** (no device/emulator): frame times,
jank, and on-device IPA fallback remain M6 verification items.

## 8. Files modified

Lib (7): `widgets/nirjas_header.dart`, `widgets/nirjas_components.dart`,
`screens/home_screen.dart`, `screens/library_screen.dart`,
`screens/current_affairs_screen.dart`, `screens/quiz_screen.dart`,
`screens/knowledge_data_screen.dart`.
Tests: new `test/m5_visual_qa_test.dart`, `test/m5_security_a11y_test.dart`;
141 regenerated goldens under `test/goldens/`. Docs: this file +
visual-QA README. pubspec/version untouched (M6).

## 9. Limitations

No device/emulator verification of anything above; native share/picker
intents still Dart-seam only (M3). 75 pre-existing fixture failures
remain (data-bundle drift; fixing them means rewriting fixtures to the
47-edition bundle — out of M5 scope, recommended before/with M6).
IPA glyph coverage on device unverified. Projected post-regen full
counts are arithmetic, not a fresh full run.
