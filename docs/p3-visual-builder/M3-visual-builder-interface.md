# Nirjas P3 — Milestone 3: Visual Builder Interface

**Date:** 2026-12-18 · **Baseline:** v1.6.1+2020 + M2 session engine, tests 1067/96/78
**Contract:** `~/workspace/user/files/Transfer_Dock_Text_20261218222426.txt` §§4, 5, 6, 9, 10, 15-M3
**M1/M2 docs:** `M1-architecture-coverage-audit.md`, `M2-editing-session-engine.md`
**Scope:** builder UI wired fully for **Home (FULL)** + **Remember (LIMITED)** on the
M2 engine. Practice/Exam/Vocab/English/Knowledge/Me are **not** converted yet (M4);
the selector shows them stamped with tier + reason + "coming later", never as
customizable. NONE screens are absent.
**Backup:** `~/workspace/nirjas-backups/pre-p3-m3-2026-12-18/` (lib+test+pubspec)

**Baseline re-run before first edit:** p3_m2 + ui_engine + ui_style_engine +
m3_design_profiles + p2_1_stabilization + remember_mosaic + m5_security_a11y =
**146/146 pass**.

---

## 1. What was built

| File | Change |
|---|---|
| `lib/screens/visual_builder_screen.dart` | **New** (2,073 LOC): session shell, screen selector, preview pane, structure editor, component browser, properties bottom sheet, Remember limited editor, Back/Apply/Cancel/reset wiring |
| `lib/widgets/builder_preview.dart` | **New** (472 LOC): preview registries (real Nirjas widgets + real edition data, inert actions), labelled sample fallback, component-browser miniatures through the same `UiRenderer` |
| `lib/screens/profile_screen.dart` | Visual Builder row in Settings customization area; Home layout row kept as deep-link into the builder's Home editor (M1 fold decision; old `UiSectionEditorScreen` still exists in engine, no longer the entry) |
| `lib/screens/profile_manager_screen.dart` | Visual Builder chip in Design Profiles area (edits the active profile) |
| `test/p3_m3_visual_builder_test.dart` | **New**: 12 widget tests |
| `test/p3_m3_visual_qa_test.dart` | **New**: screenshot capture harness (skipped unless `P3_M3_QA=1`), 11 shots + exception gate |

Zero new dependencies. No edition content, navigation structure, learning data,
engine/session code, or existing editor behaviour touched. The builder entry
rows are fixed Settings/manager infrastructure — no profile can remove them, so
the reader can never lock themselves out. Editing while the Default profile is
active forks "My design" via the existing P2 rule (session bar shows the live
profile name; fork visible in shot 07).

## 2. Contract §4, area by area

### A. Screen selector
Editorial contents index (numbered rows, ink rules, tier stamps), grouped
FULL then LIMITED, driven by `nirjasScreenSpecs`. Implemented screens
(Home, Remember) open; planned screens (Practice, Exam, Vocabulary, English,
Knowledge, Me) render dimmed with tier stamp, tier reason in BN/EN, and
"পরে আসবে — এখন সাজানো যাবে না / Coming later — not customizable yet", and are
not tappable. A closing line states honestly that unlisted screens follow
colour/font/theme, not structure. Dirty dot per screen from
`session.dirtyScreens`. Footer: reset whole profile (staged, undoable,
confirmed).

### B. Visual preview
Staged tree rendered through the real `UiRenderer`. Home sections are
registered in `builder_preview.dart` mirroring `home_screen.dart`'s builders
(masthead sticker + streak tag + dateline, notices block, `NirjasTicker`,
hero block with real top story, mission block, numbered story list with real
headlines, explore block) reading the real selected edition; layout
containers and `ui.*` primitives are the renderer's own built-ins — no
separate mockup renderer. Remember preview is the real `RememberSection`
(real story facts, revealed, chrome hidden) reading the staged profile, so
per-kind style/replacement/presentation edits show live.

- Light/dark preview toggle (scoped `buildLightTheme`/`buildDarkTheme` with
  the active palette), independent of app theme.
- Phone-width preview 360/412: rendered at that width and scaled to fit the
  frame, so layout is the true width layout, never clipped by a narrower phone.
- Sample data only where a section would be empty (notices with no
  announcements; whole preview when no edition is loaded; Remember sample
  tiles when no story facts exist) — labelled in-place and, for whole-preview
  sample, with a visible "নমুনা তথ্য / SAMPLE DATA" stamp.
- Preview actions are inert (all action handlers no-op; taps select the
  top-level component, hidden components show a labelled ghost strip).
  Learning data is never read for writing and never modified (tested).

### C. Component browser
Destination-aware: header names the container new components land in
(selected container, else selected node's parent, else screen root; change by
selecting a container in Structure). Categories in contract order
(Editorial, Navigation, Learning, Progress, Knowledge visualization, Content
presentation, Utility, Containers — only non-empty ones shown). Entries are
exactly `uiSpecRegistry.placeableIn(screen, destinationType)` minus
singletons already present (so a removed Notices/Mission reappears for
re-adding; locked masthead, restricted stack/tabs, planned M4 types and
Remember tiles never appear). Each entry: BN/EN label, concise BN/EN
description from the spec, and a recognizable miniature rendered through the
same renderer/builders (containers get sample children). Add stages through
the session and jumps to Structure with the new node selected.

### D. Structure editor
Hierarchy list (indented by depth, BN/EN label, type + locked/hidden/singleton
marks, lock icon, selection rule + tint). Selected node expands its action
row: Up / Down (explicit move controls), Move to…, Hide/Show, Duplicate,
Properties & style, Remove (confirmed) — each shown only when the spec
permits it. Long-press drag reorders within a container and moves between
containers by dropping on a target row; hover shows an insertion rule
(accent = valid, error colour + bilingual reason = invalid destination,
from the same nesting/locked/own-subtree rules the M2 ops enforce; a drop on
an invalid target explains instead of failing silently). Move-to sheet lists
every container with valid targets tappable and invalid ones carrying the
reason (already here / cannot go in that container / cannot go inside
itself) in readable contrast. Invalid nesting is prevented before mutation
by M2 ops; rejections surface as bilingual snackbars. Root row explains it
cannot be moved/hidden.

### E. Properties editor
Bottom sheet (draggable, paper-coloured, no clipped panel) per selected
component: scope line ("this component only · type · previews immediately,
saves on Apply"), visibility switch when hideable, restricted properties
explained with lock notes instead of fake controls (locked infrastructure,
singleton, non-duplicable, fixed data source, fixed tap action), then
`propsSchema` controls by kind — text (commit on submit/focus-loss = one
undo step), toggle, choice chips with human BN/EN value labels, slider +
stepper for numbers (grid columns capped at 3 for phone widths with the
reason shown, per M1/M2). Style section embeds the existing P1
`UiStyleEditorPanel` directly (no nested staging): edits stage through
`session.setNodeStyle` with coalescing, so session undo/redo and Cancel
cover style; reset-style button included. Scope clarity: component style
here, screen reset in the editor, profile appearance/reset in the selector
and Design Profiles — global defaults are never overwritten (Default forks).

### §5 Style integration
Colours/typography/shape/border/shadow/spacing/sizing/backgrounds/gradients/
chart appearance all come from the existing StyleSpec panel (chart controls
enabled for Remember kinds). Semantic guard holds: Remember replacement
choices are exactly `rememberReplacementAllowed[kind]` (a growth rate is
never offered as a share donut), explained in the panel copy.

### §6 Session shell
One `UiEditingSession` spans selector + editors: Apply (validates via M2;
rejection dialog lists bilingual issues, session stays open), Cancel
(confirm-discard when dirty), undo/redo in the app bar across structural +
style edits, dirty text + profile name in the session bar, dirty dots in the
selector, screen switching preserves all staged edits, Back follows the M2
contract exactly (clean exits; dirty asks Apply/Discard/Stay, destructive
option explicit), reset screen / reset whole profile staged + confirmed +
undoable, save = Apply into the active Design Profile (one undo entry + one
persist, M2). Profile switching mid-session is blocked by the M2 guard.

### §9/§10 Design + usability
Editorial/neobrutalist grammar throughout: numbered contents rows, ink
rules, flat blocks, tier stamps, Anek Bangla display, restrained accent, no
card grid, no icon-per-label, no gradients/glass/blobs. Bengali-first copy
with English chrome following UI language; every label exists in both.
Touch-friendly rows/buttons, bottom sheet for properties, no overlapping
sticky controls (preview + tabs fixed, panel scrolls beneath), destructive
actions confirmed, semantics labels on selector rows and icon buttons.

## 3. Home FULL / Remember LIMITED, demonstrated

- **Home:** add (sections + `ui.*` primitives + containers), remove optional
  (tombstoned by M2), reorder (drag + arrows), move between containers
  (drag + Move-to), duplicate (ticker/hero/story list/explore/primitives),
  hide/restore, props (heading/text, container spacing/alignment, grid
  columns, accordion title, spacer size), per-component style — all staged,
  previewed live, applied into the profile.
- **Remember:** presentation Mosaic/Classic (staged appearance), per-kind
  style (chart controls on), per-kind presentation replacement under the
  semantics guard, scope stated as kind-only/Remember-only. No structure or
  add tabs — the limitation and its reason are the panel's first paragraph.
  The in-story Remember "Customize" chip still opens the existing
  `RememberStyleEditorScreen` (unchanged); the builder's Remember page is
  reached from the selector / Design Profiles. (Deep-linking the chip needs
  AppState inside `RememberSection`; deferred to M4 integration rather than
  widening that widget's API in M3.)

## 4. Tests

`test/p3_m3_visual_builder_test.dart` — **12 widget tests, all pass**
(real bundled editions drive preview):

- Selector tiers: all 8 specs listed with FULL/LIMITED stamps, planned rows
  stamped coming-later and non-opening, NONE absent, implemented open.
- Preview reflects staged hide (ghost strip), undo/redo restore/reapply.
- Browser only placeable: 12 placeable types present; masthead, present
  singletons, stack/tabs, planned practice/search, Remember tiles absent.
- Structure ops via UI: add heading (user id), duplicate ticker, reorder
  explore up, remove with confirmation.
- Invalid destination: story list → row container disabled with reason;
  locked masthead has no hide/remove/duplicate and properties explain why.
- Properties: heading text edit reaches the staged node; style panel +
  reset present; scope line shown.
- Cancel discards (profile stays Default, ticker visible); Apply commits
  (forks My design, change in profile).
- Back: clean exits silently; dirty asks, Stay keeps editing, Discard exits
  with nothing applied.
- Reset screen restores; screen switch preserves edits + dirty marker.
- Remember LIMITED: no add/structure tabs, presentation switch stages,
  donut replacements = allowed set only, replacement stages, guard copy.
- Preview inert + learning data untouched (quiz history/streak unchanged
  across preview taps, toggles, apply); sample stamp + sample headlines when
  no edition; dark/width toggles work.
- Drag reorder: long-press drag moves Explore up the structure.

**Regression:** baseline 7 suites 146/146 before edits; after edits the same
7 + new suite = **158/158 pass**; `m2_design_system` 15/15. `flutter analyze`
on all touched files: **no issues**. (`merged_ui_test` shows 2 failures in
timeline/ui-config tests unrelated to this milestone's files; not part of the
M2/M3 baseline set — M6 full-suite run classifies against 1067/96/78.)

## 5. Visual QA (test-rendered, real data — not device screenshots)

Harness `test/p3_m3_visual_qa_test.dart` (`P3_M3_QA=1`), Bengali-first,
390×844, real newest edition, exceptions asserted empty (0). Initial set in
`~/workspace/nirjas-p3-visual-qa/` (+ `manifest.tsv`):

| Shot | Shows |
|---|---|
| `01-selector-light/dark.png` | Editorial index, tier stamps, coming-later rows |
| `02-selector-en-light.png` | English chrome selector |
| `03-home-editor-light/dark.png` | Preview (real masthead/notices-sample/ticker/hero) + structure |
| `04-component-browser-light.png` | Destination line, Editorial category, heading miniature |
| `05-properties-sheet-light.png` | Scope, visibility, restriction notes, style panel swatches |
| `06-remember-editor-light/dark.png` | Real Remember tile preview, presentation chips |
| `07-customized-home-light.png` | Hidden-ticker ghost, dirty bar, forked "My design", undo enabled |
| `08-move-to-light.png` | Move-to sheet with invalid-destination reasons |

Every image eye-checked. Defects found and fixed before delivery: preview
toolbar overflow at phone width (now wraps), selector group-header wrap,
FULL stamp contrast (ink/paper), preview width clipping (scale-to-fit),
browser miniature edge clipping (padding/width), white sheet background
(now paper), move-to disabled-row contrast (custom rows, error-coloured
reasons), story-list miniature overflow. Re-captured after fixes; final set
is the fixed one.

## 6. Limitations / honest notes

- Preview Home builders mirror `home_screen.dart`'s section widgets rather
  than importing its private builders (`_HeroCarousel`, `_TodayMissionCard`,
  announcement cards are private and stateful). Same renderer, same tokens,
  same real data, inert actions — but hero is a static top-story block (no
  carousel paging) and mission shows the step line, not live progress.
  M4 should extract shared section builders so preview and app share one
  implementation; until then preview is faithful in layout/data, simplified
  in those two sections' internals.
- Duplicated story lists share the app's `_showAll` toggle state on the real
  Home screen (M1-flagged per-instance state is an M4 detail); preview is
  inert so it cannot diverge there.
- Home section props (hero/story-list count/depth) remain unexposed — the
  builders don't read them yet (M2 decision); M4 wires builders + schema
  together. No fake controls shown meanwhile.
- Remember Customize chip deep-link deferred (see §3).
- Not device-verified: drag feel, sheet gestures and touch targets are
  widget-tested + test-rendered only. APK not built in M3 (M6).

## 7. What M4 must integrate

1. Convert Practice + Exam to engine composition (FULL), Vocabulary/English/
   Me section nodes (LIMITED); flip `implemented` in `nirjasScreenSpecs` and
   register specs/builders so selector + browser light up with no builder-UI
   changes (destination/browser/structure/properties are already generic
   over screen id + spec registry). Knowledge presentation-only page.
2. Extract shared Home section builders (hero carousel, mission, notices)
   for preview/app parity; per-instance story-list toggle state; wire
   hero/story-list props into builders + `propsSchema` together.
3. Practice item/group + search entry + action row builders (specs already
   registered as planned); exam section builders with locked track selector
   and conditional-section preview notes; vocab/english/me section builders
   with locked cores.
4. Remember chip deep-link to the builder's Remember page.
5. New screens join stored profiles via merge-missing-defaults; conditional
   format_version already handles P3-only content (M2) — verify export/import
   round-trips per new screen in M4 tests.
