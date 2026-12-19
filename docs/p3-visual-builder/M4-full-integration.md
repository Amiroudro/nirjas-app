# P3 Milestone 4 — Full Integration

Date: 2026-12-18 (night). Baseline: v1.6.1+2020 (tests 1067 pass /
96 skip / 78 pre-existing fail). Backup before edits:
`~/workspace/nirjas-backups/pre-p3-m4-2026-12-18/` (lib/, test/,
pubspec.yaml). Zero new dependencies. No bundled edition content
touched. No APK built in M4 (M6 owns release); nothing here is
device-verified yet.

Contract: `Transfer_Dock_Text_20261218222426.txt` §§4, 5, 7, 8,
15-M4. Builds on M1 audit, M2 session engine, M3 builder UI —
extended, not replaced.

## Final screen-coverage report

| Screen | Tier | What is customizable | Locked / fixed |
|---|---|---|---|
| Home | FULL | masthead, ticker, hero (count/depth), mission, story list (count/offset/depth), notices, explore; add containers/utility/search/action rows; duplicate story lists | masthead (edition switcher) locked singleton |
| Practice | FULL | challenge, groups (title/tag/fill/initiallyOpen), items (target), forecast (framed), search entry, action rows; add/remove/reorder/move/duplicate/hide/props/style | Saved tab (library) fixed |
| Exam Desk | FULL | about, pathway, weights, bank, notices, papers, map, living, echo — reorder/hide/remove/re-add/style; utility additions | track selector locked singleton |
| Vocabulary | LIMITED | word-of-day, flashcards entry, drills entry, garden — reorder/hide/style; utility additions | filter tabs fixed; word list locked singleton core |
| English | LIMITED | flashcards entry (addable), search/action/utility around the core; style | date list locked singleton core; EditionWords tabs/flows fixed |
| Remember | LIMITED | presentation + per-kind tile style (M3), semantics guard | tile content derived from story data |
| Knowledge | LIMITED | presentation props only: defaultView (index/canvas), density (comfortable/compact) | map/index content, node sheets, focus — data-derived, untouched |
| Profile/Me | LIMITED | stats, readiness, stamp book, hardest, saved — reorder/hide/style | profile/settings entry locked; settings rows are never components |
| Everything else | NONE | — (appearance only) | story detail/reading, quiz/flashcard/revision/written/challenge session flows, word detail, library/search/onboarding/splash/profile manager, etc. Absent from the selector. |

Honest-extraction notes (shipped screens had sections the M2
planned specs missed; specs were expanded to match reality, not
the other way round): `practice.challenge`, `practice.forecast`,
practice targets timeline/concept_chain/twin_compare,
`exam.about`, `vocab.word_list`, `english.date_list`,
`english.flashcard_entry`, `me.profile`,
`knowledge.presentation`. No planned (`implemented:false`) specs
remain; every implemented spec has a registered builder, verified
by `verifyBuilderAgreement` in tests.

LIMITED semantics: core sections are singleton, non-duplicable,
hideable/reorderable/styleable, generally non-removable (hiding
is the mechanism); they stay placeable so an import-omitted
singleton can be re-added. Utility/container/search/action-row
additions are allowed on tree-rendered LIMITED screens; core
components cannot be added or duplicated. Knowledge is stricter:
only `knowledge.presentation` may nest there, because the real
screen reads presentation props rather than rendering a tree —
a placed heading would silently vanish, so `canNest` blocks it.
English LIMITED is intentionally thin: the hub really is an
edition date-list core plus a flashcards entry in the app bar;
the default tree is only the locked date list, and the user adds
entries/utility above or below it.

## Architecture: shared builders, one truth

Each integrated screen exposes a `*SectionRegistries` factory used
by BOTH the real screen and the builder preview, so preview
fidelity is structural, not copied:

- `homeSectionRegistries` (`lib/widgets/home_sections.dart`,
  extracted from home_screen.dart, now ~314 LOC shell)
- `practiceSectionRegistries` + `PracticeAccordionScope`
  (exclusive group open state; first visible `initiallyOpen`
  group wins) and `lib/screens/practice_destinations.dart`
  (single source for target title/caption/live subtitle/
  availability/navigation, incl. live due counts)
- `ExamDeskSections` (stateful, owns shipped data loading/track/
  filters; `rootOverride` + `inert` + `embedded` for preview;
  parsed exam assets now cached across mounts via
  `preloadExamDeskData()` so preview shows real sections instead
  of a spinner)
- `vocabSectionRegistries`, `englishSectionRegistries`,
  `meSectionRegistries` (`lib/screens/me_hub_screen.dart`
  extracted from main.dart), `knowledgeSectionRegistries`
- `lib/widgets/utility_sections.dart`: shared `search.entry` and
  `ui.action_row` builders (inert in preview)
- `builderRegistriesFor(screenId, data)` in builder_preview.dart;
  exam miniatures render through real `ExamDeskSections` with a
  one-node staged root.

Preview safety: non-home/non-Remember preview renders the whole
staged tree through the screen's own builders, wrapped in
`AbsorbPointer`; hidden top-level children show as ghost strips;
tapping selects root, individual selection via structure list.
Exam preview carries a conditional-section note (weights/bank
depend on track; weights stays empty on bank track). Knowledge
preview carries a presentation-only note and uses labelled sample
nodes when no bundled story has a knowledge map (currently none
do — `knowledge_map` is absent from bundled editions, so the
sample fallback is the honest state, labelled as sample).

Default profile = shipped UI exactly: default trees reproduce
section order, composition, spacing (root spacing + small builder
padding where shipped gaps differed), conditional rows (practice
items render empty when unavailable; exam weights empty on bank
track), see-more behaviour (max 5 available practice items), and
numbering in rendered order. One deliberate deviation: an empty
practice group shows an honest bilingual empty line instead of
collapsing, so it stays findable/editable in preview.

Home props are exposed only where builders truly read them:
hero `count`/`depth`, story-list `count`/`offset`/`depth`.
Story-list show-all state is per instance (keyed by node id);
duplicated lists toggle independently. Default hero node carries
no props, so absent count = all stories, as shipped.

Remember Customize chip now deep-links: story detail passes
`onCustomize` opening `VisualBuilderScreen(initialScreen:
'remember')`; standalone editor remains for previews/tests.

## Design Profile integration

- Each profile independently retains every screen's layout,
  component configs, styles, visibility, ordering; switching
  restores the complete design. Learning data is never touched
  (tested across switch/apply/preview).
- Reset screen (per new screen) and reset profile work through
  the generic builder/controller paths.
- P2 backward compatibility: profiles with only home/remember
  merge missing defaults per new screen on load/import
  (`_mergeMissingDefaults`, tombstone-aware). Untouched
  merge-added screens do not bump format.
- Conditional format_version verified per screen: untouched/
  simple profile exports format 1 (v1.6.1-importable in
  principle); customizing any of practice/exam/vocab/english/
  knowledge/me exports format 2; format-2 import round-trips the
  customized tree exactly. This build parses 0/1/2 and rejects
  newer with an update message.
- Locked-node import repair: `validateUiTree` reports
  `locked-missing`; `sanitizeUiTree` restores an omitted locked
  singleton from the shipped default and reports it. Tested for
  home masthead, exam track, vocab word list, english date list,
  me profile, knowledge presentation. (Remember presentation/tile
  types are excluded — mosaic/classic are alternatives and tiles
  are per-kind templates.)
- Lockout impossibility tested: hide every hideable Me section
  and the profile/settings entry remains; inside Settings, the
  Design Profiles and Visual Builder rows are fixed
  infrastructure. Settings rows are not components.
- Export privacy test updated with rationale: M4 layout data
  legitimately contains component type/target names (vocab, quiz,
  flashcard…), so the test now forbids learning-data keys
  (`bookmarks`, `quiz_history`, `mistakes`, `streak_days`,
  `review_schedule`, `read_stories`, `word_known`, `saved_words`,
  account/password/history) instead of substrings. The export
  contains layout names, not learning records.

## Tests (exact)

- New `test/p3_m4_integration_test.dart`: **21/21 passed**.
  Default-tree composition/order per screen + builder agreement;
  builder ops per new screen (practice add/remove/reorder/move/
  duplicate/hide/props/style; exam reorder/hide/remove/re-add/
  style + track locked every way; limited reorder/hide/style +
  locked cores refuse; knowledge props + non-presentation
  placement refused); profile independence/switching/reset;
  P2 merge + format-1; conditional format round-trip per screen;
  locked-core import restoration; real-screen default +
  customized widget renders with real bundled editions (practice
  see-more + quiz/search navigation, exam hide/reorder with
  track present, vocab tabs, english added entry, me lockout,
  knowledge canvas-first, home hero count, per-instance story
  lists); builder opens every new screen; Remember chip callback;
  learning data untouched.
- Regression set (M2, M3, M4, ui_engine, ui_style_engine,
  design profiles, P2.1 stabilization, remember mosaic, M5
  security/a11y, M2 design system): **194/194 passed**
  (173 pre-M4 baseline + 21 new).
- `flutter analyze lib` + touched tests: **No issues found**.
- Updated assertions where M4 intentionally superseded M2/M3:
  planned-type/coming-later expectations flipped to implemented;
  browser placeable list gains search/action row; export privacy
  keys (above). No other test weakened.
- Full app suite not re-run in M4; baseline 1067/96/78 with 78
  pre-existing failures stands until M6 release verification.

## Visual QA

`test/p3_m4_visual_qa_test.dart` (gated `P3_M4_QA=1`): 21 shots,
0 rendering exceptions, eye-checked. Test-rendered with real
bundled edition data — NOT device screenshots. In
`~/workspace/nirjas-p3-visual-qa/` (manifest-m4.tsv):

- 09 selector all screens light/dark (FULL/LIMITED stamps, no
  coming-later rows)
- 10 practice editor light/dark; 11 practice customized (ghost
  strip for hidden challenge, forecast visible); 12 practice
  browser
- 13 exam editor light/dark (real track selector + about);
  14 exam customized (hidden notices ghost)
- 15 vocab, 16 english, 17 me, 18 knowledge editors light/dark
  (knowledge shows labelled sample nodes — no bundled
  knowledge_map exists)
- 19 real practice, 20 real exam, 21 real me defaults

Defects found and fixed during QA: story-list header overflow at
preview width (Flexible title); exam preview spinner (asset
cache + preload).

## Limitations

- English LIMITED is thin by design (see above); Knowledge uses
  the generic builder page (structure shows the locked
  presentation node, properties expose view/density, preview note
  explains) rather than a dedicated props page — functional and
  honest, but a dedicated panel could be nicer.
- Empty practice group remains visible with an empty line
  (deliberate, see above).
- Exam preview conditional sections reflect the reader's current
  track; weights/bank cannot both be previewed at once.
- Knowledge preview uses labelled sample nodes until bundled
  editions carry knowledge maps.
- Not device-verified: drag/touch feel, native behaviour, and
  on-phone rendering remain for Rudro's phone / M6.
- Builder preview selection on non-home screens is root-tap +
  structure list (no per-section tap targets in preview).

## M5 inputs

- Hostile-import expansion for new screens (wrong-screen types,
  singleton extras, bad practice target/action props, locked
  hidden) — partially covered; deepen fuzz-style.
- A11y: font scale, narrow width (360 preview exists), contrast
  of group fills/custom styles, semantics for ghost strips and
  locked rows, drag alternatives already present via arrows.
- Performance: preview rebuild scoping for large trees (practice
  19 items, english date list), exam miniature asset loads,
  profile-switch rebuild cost.
- Failure recovery: corrupted stored profile with new screens,
  session apply interruption, preview builder exception
  containment per section.
