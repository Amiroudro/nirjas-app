# Nirjas P3 — Milestone 2: Editing-Session Engine + Spec Registry

**Date:** 2026-12-18 · **Baseline:** v1.6.1+2020, tests 1067/96/78
**Contract:** `~/workspace/user/files/Transfer_Dock_Text_20261218222426.txt` §§6, 8, 13, 15-M2
**M1 audit:** `~/workspace/nirjas-p3-docs/M1-architecture-coverage-audit.md` (tiers approved;
conditional format_version; Home layout editor folds into builder in M3, keeps working now;
search-entry spec included, builder in M4)
**Scope:** engine/session layer + tests. **No new builder screens**; existing Home Layout,
Style, Remember and Profile Manager editors unchanged and working.
**Backup:** `~/workspace/nirjas-backups/pre-p3-m2-2026-12-18/` (lib+test+pubspec)

**Baseline re-run before first edit** (M1 had not re-run): ui_engine + ui_style_engine +
m3_design_profiles + p2_1_stabilization + remember_mosaic + m5_security_a11y =
**110/110 pass**. Live tree diffed identical to the frozen v1.6.1 snapshot.

---

## 1. What was built

| File | Change |
|---|---|
| `lib/ui_engine/ui_component_spec.dart` | **New** (1,336 LOC): spec registry, screen specs/tiers, nesting matrix, tree validation, import tree sanitization, user-node ids, conditional format version |
| `lib/ui_engine/ui_editing_session.dart` | **New** (924 LOC): pure structural ops + transactional `UiEditingSession` |
| `lib/ui_engine/ui_profile_controller.dart` | +`stageEdit`/`restoreStaged` session seams, `stagingDepth`, `profileSwitchGuard`, removed-default tombstones in merge-missing-defaults |
| `lib/ui_engine/ui_profile_transfer.dart` | Export stamps conditional format version; import accepts format ≤2 and runs spec sanitization (nesting/singleton/locked/props/bindings/meta) with dropped report |
| `lib/ui_engine/ui_node.dart` | Parser accepts format_version ≤2 (preserves a 2 stamp); `copyWith(formatVersion:)`; schema stays v2 |
| `lib/ui_engine/default_profile.dart` | `ui.text/heading/divider/spacer` join the component allowlist (real renderer builders, clamped props) |
| `lib/ui_engine/ui_engine.dart` | Barrel exports for the two new files |
| `test/p3_m2_editing_session_test.dart` | **New**: 36 tests |

Zero new dependencies. No edition content, navigation, learning data, or existing
editor behaviour touched.

## 2. Component spec registry

`UiComponentSpec` per type: category (editorial/navigation/learning/progress/
knowledge/content/utility/container), EN+BN label and description, `implemented`,
`placeable`, `isContainer`, `allowedParents`, `screens`, `singleton`, `duplicable`,
`hideable`, `removable`, `locked`, `propsSchema` (typed `UiPropSpec`: string/int/
decimal/bool/enum with ranges, length caps, allowlists, defaults), compatible
`dataSources`, `actionEvents` (event → allowed action ids), default bindings for
fresh nodes, `consumesStyle`.

Registered: the 26 previously allowlisted types + 4 `ui.*` primitives (implemented,
placeable) + planned M4 types — `practice.group/item`, `search.entry`,
`ui.action_row`, 9 `exam.*` sections, 4 `vocab.*`, 5 `me.*` — all
`implemented: false, placeable: false`, excluded from every derived allowlist, so
nothing unimplemented is exposed as customizable or accepted from an import.
`search.entry` registered cleanly as a spec (action `search.open` planned); its
builder + allowlist entry land in M4 with the other planned types. English hub
section specs are deferred to M4 (hub extraction defines them); the English screen
spec/tier already exists.

**Derived allowlists** (`knownComponentTypes/Actions/DataSources/Screens` on the
registry) are computed from implemented specs only and sync-tested equal to the
legacy `kUiKnown*` constants. `verifyBuilderAgreement(registeredTypes,
rendererBuiltIns:)` checks spec↔builder agreement both ways; the test mirrors the
two real registration sites from independent sources (`homeSectionMeta` ids,
`rememberKindNames`) and `UiTypes` constants, so drift fails loudly. M4 hosts can
call it with their real registries.

**Screen specs** (`nirjasScreenSpecs`): approved tiers — FULL home/practice/exam;
LIMITED vocab/english/remember/knowledge/me — each with EN/BN label, tier reason
for the M3 selector, required root type(s), and `implemented` flag (home/remember
today). NONE screens are absent by construction.

## 3. Nesting matrix + validation

- Screen roots: `layout.column` (remember: presentation mosaic/classic). Wrong
  root on import drops that screen with a report.
- `layout.column/list/accordion`: sections, groups, utility, containers.
- `layout.row`: small blocks only (heading/text/spacer/action row/search entry) —
  no story list/mission/exam sections.
- `layout.grid`: practice items / action rows / search entry / heading / text
  (props `columns` 1–6 in schema; M3 palette caps at 3 for phone widths).
- `practice.group`: practice items + utility. Remember tiles only under a
  Remember presentation. Leaves contain nothing. Screen restriction per spec
  (home sections cannot land on Practice, etc.).
- Builder depth ≤6 (`kUiBuilderMaxDepth`), ≤120 nodes/screen; parser hard caps
  (12 / 500) unchanged.
- `layout.stack`/`layout.tabs`: implemented and importable where they already
  are, but **not placeable** (overlap/tab state is easy to make inaccessible).

`validateUiTree(screen, root)` returns coded bilingual issues (root-type,
nesting, singleton, locked-hidden, leaf-children, prop, data-binding, action,
depth, node-cap, unknown-type). `sanitizeUiTree(...)` is the import-time repair
variant: invalid nesting/singleton extras/unknown or planned types drop with a
report; locked nodes are forced visible; props clamp/drop per schema; bindings
and actions must be spec-compatible; host-authority meta keys strip (below).

## 4. Schema extensions

- **User node ids:** `u.<screen>.<base36-stamp><sequence>`, sequence only grows
  within an ops instance (never reused → undo-safe). `meta.origin: "user"` on
  added/duplicated nodes; `meta.duplicate_of: <source id>` on every node of a
  duplicated subtree.
- **Locked/hideable/removable/duplicable/singleton are host metadata in code,
  never stored in a profile.** Import strips `meta.locked/hideable/removable/
  duplicable/singleton/protected` claims and reports them; a file can neither
  unlock the masthead/track selector/settings/nav nor lock the reader out.
  Test asserts none of these keys appear in default profile JSON.
- **Removed-default tombstones:** removing a shipped root child records its id in
  root `meta.removed_defaults`; `_mergeMissingDefaults` respects tombstones, so
  a removed section stays removed across reloads (previously merge would
  resurrect it). Profiles without tombstones merge exactly as before; resetting
  a screen clears tombstones with the tree. New P3 screens still join stored P2
  profiles via the same merge-missing-defaults seam in M4.
- **Versions:** `schema_version` stays **2**. `format_version` is **conditional**
  (coordinator decision): export stamps **2 only when the profile uses P3-only
  content** — a non-legacy component type (e.g. `ui.heading`) on home/remember,
  or a P3 screen whose tree differs from the shipped default. Untouched
  merge-added P3 screens therefore don't bump the version; simple profiles stay
  format 1 and importable by v1.6.1, while format-2 profiles hit v1.6.1's
  existing newer-format gate ("update the app") instead of silently losing
  screens. This build parses/imports format 0/1/2, rejects 3+ with the bilingual
  update message. `requiredProfileFormatVersion(profile)` is the single source.

## 5. Structural operations API

`UiStructuralOps` — pure functions over `UiProfile`, each validating **before**
producing a new profile and rejecting with `UiEditRejection {code, messageEn,
messageBn}` for M3 invalid-destination indicators:

- `addNode` (placeable+implemented only, nesting, singleton, depth/node caps,
  props sanitized, default data/action bindings from spec)
- `removeNode` (locked/not-removable/root refuse; tombstone for shipped root
  children)
- `reorderNode` (ReorderableListView index semantics, matching controller)
- `moveNode` (between containers; own-subtree, nesting, depth refuse)
- `duplicateNode` (deep copy, fresh user ids, `duplicate_of`; any
  locked/singleton/non-duplicable node in the subtree refuses)
- `setNodeVisible` (locked/non-hideable refuse hiding)
- `setNodeProps` (schema merge; unknown drop + clamp, warnings returned)
- `setNodeStyle` (StyleSpec-validated; invalid fields drop with warnings)

Home section props (hero/story-list count/depth) are intentionally **not** in the
schema yet: today's builders don't read them, and exposing a no-op prop would be
dishonest. M4 wires the builders and extends the schema together.

## 6. Editing session

`UiEditingSession` over the P2.1 staging stack — no parallel transaction system.

**Lifecycle:** `begin(controller)` awaits `ensureLoaded()` first (edits can never
snapshot the default and be clobbered by load), pushes staging, installs the
profile-switch guard. Ops stage through `controller.stageEdit` (fork-on-edit and
notify preserved; no history, no persistence while staging). `apply()` validates
the whole staged profile (spec tree validation per screen + parse round-trip);
valid → `applyStaging()` = one controller undo entry + one serialized persist.
Invalid → rejected with issues, session stays open, nothing persisted, and the
last valid (pre-session) layout remains recoverable via `cancel()` — an invalid
configuration can never replace it. `cancel()` restores the exact pre-session
profile including deleting an in-session fork. `dispose()` without apply
cancels: abandoned changes never leak into the active profile or storage.

**Undo/redo:** session-local snapshot stack (cap 50) across structural **and**
style ops; redo cleared on new edit; style edits coalesce by key (slider drag =
one undo step). Undoing past the fork point rolls back content while preserving
fork identity/bookkeeping (`restoreStaged`). Post-Apply undo still works via the
controller stack.

**Change tracking:** `changes` log (kind structural/style/undo/redo, screen, node,
EN/BN description), `isDirty` by content fingerprint (identity/timestamps
excluded — forking alone is not dirty), `dirtyScreens` per-screen fingerprints
for M3 markers.

**Screen switching:** `switchScreen(id)` preserves all staged edits (the profile
is the unit of Apply) and returns the dirty set.

**Profile switching:** blocked while a session is open. The session installs
`controller.profileSwitchGuard` (chained for nesting); `activateProfile`,
`reset`, and deleting the active profile refuse instead of silently cancelling
staging. No guard installed → P2.1 behaviour exactly.

**Nested sessions:** inner `begin` stages inside the outer session (and skips
re-running load over staged edits — a failed load retries on `ensureLoaded` and
would reset the profile; found by test, guarded). Inner Cancel restores only the
inner snapshot; inner Apply merges into the outer session; outer Cancel discards
everything including inner-applied edits. Note: outer undo snapshots predate
inner edits, so outer Undo after an inner Apply undoes the inner edits as part
of that step — coherent, documented for M3.

**Races:** load gated at begin; persistence serialized by the existing queue;
preview rebuilds scoped via controller notify (as Home does today).

### Back-behaviour contract (reusable logic for M3)

| State | `backDecision()` | Dialog | `resolveBack(choice)` |
|---|---|---|---|
| Clean | `exit` | none | exits (session cancelled cleanly) |
| Dirty | `confirmDiscard` | Apply / Discard / Stay (`kUiBackConfirmEn/Bn`) | apply → commit+exit, or `applyRejected` + stay open; discard → cancel+exit; stay → remain |

No silent discard anywhere. Nested editors pop one staging level only (existing
P2.1 semantics, now session-tested).

## 7. Import validation extensions

Existing pipeline order unchanged (size → JSON → format/schema gates → integrity
→ parse limits → sanitization → dropped report → confirmation). Sanitization now
runs `sanitizeUiTree` per screen: allowlists **plus** root-type, nesting matrix,
singleton extras, locked-visibility repair, props schema, spec data/action
compatibility, host-authority meta stripping, leaf-children drop. The Remember
semantic presentation guard hooks in as a pre-transform, unchanged in effect.
P2 profiles import clean (default export: format 1, zero dropped — tested).
Planned types/actions/screens in a file drop with a report, never render.

Behaviour change to note: a hand-written profile nesting a section inside a row
(now invalid per matrix) previously imported intact; it now drops that node with
a report. Real P2 profiles (reorder/hide/style of shipped sections) are
unaffected.

## 8. Tests

`test/p3_m2_editing_session_test.dart` — **36 tests, all pass**:

- Sync: derived allowlists == legacy constants; builder agreement (incl. broken
  registry detection); `UiTypes` mirror; planned never placeable/allowlisted;
  tiers; default trees validate clean; locked metadata absent from JSON.
- Nesting matrix + `validateUiTree` issue codes.
- Ops valid/invalid: add (user ids, defaults), planned/locked-placeable/
  singleton/nesting/unknown rejections, remove + tombstone + locked refusal,
  duplicate + `duplicate_of` + mission refusal, move + own-subtree + nesting
  refusal, reorder/hide/props clamp, depth cap.
- Session: apply-once + controller undo; cancel exactness + fork deletion;
  undo/redo structural+style + redo clearing; style coalescing; nested
  isolation both directions; abandoned dispose leak; invalid-commit rejection
  with nothing persisted; profile-switch guard; screen-switch dirty markers;
  Back matrix all branches; removed section stays removed after reload; ops
  after close rejected.
- Import: P2 compat clean; hidden masthead repaired + lock claims stripped;
  singleton/nesting/props/action/planned drops; wrong root drops screen;
  conditional format 1 vs 2 both directions; parse format 2 accept / 3 reject;
  user ids + `duplicate_of` survive import.

**Regression:** baseline 6 suites 110/110 before edits; after edits the same 6 +
m2_design_system + new suite = **161/161 pass**. `flutter analyze lib/ui_engine/
test/p3_m2_editing_session_test.dart`: **no issues**. Full suite not re-run in M2
(baseline 1067/96/78 stands; M6 runs it whole).

## 9. Decisions, deviations, limitations

- `ui.*` primitives allowlisted now (M1 §5 planned this for P3; real builders
  exist). Consequence: profiles using them export format 2 — correct, v1.6.1
  would strip them silently.
- Search entry: spec registered (`search.entry`, planned); builder/allowlist in
  M4. Not exposed anywhere yet.
- Grid `columns` schema allows 1–6 (renderer range, import compat); M3 palette
  caps at 3.
- Session commit validates depth ≤6: an imported tree deeper than 6 (parser
  allows 12) can be previewed but Apply rejects until flattened or cancelled.
  Ops can never create such a tree.
- Outer-session Undo after inner Apply also undoes inner edits (snapshot
  semantics, §6).
- Restoring one removed shipped section individually is not an op yet (reset
  screen covers recovery); M3 may add restore-from-tombstone if the UX needs it.
- Practice target ids in `kPracticeTargets` mirror today's catalogue names; M4
  must verify them against the extracted builders.
- Not device-verified (engine layer; no UI changed). APK not built in M2.

## 10. What M3 can build on

- Screen selector data: `nirjasScreenSpecs` (tiers, reasons, implemented flags).
- Component browser: `registry.placeableIn(screenId, parentType)` context
  filter; spec labels/descriptions/categories; planned types automatically
  absent.
- Structure editor: ops + bilingual rejection reasons for invalid indicators;
  `validateUiTree` for live tree checks.
- Properties editor: `propsSchema` controls + existing `UiStyleEditorPanel`;
  session `setNodeProps/setNodeStyle` with coalescing.
- Session shell: begin/apply/cancel, undo/redo, dirty markers, Back contract,
  profile-switch guard — M3 renders dialogs/preview over this, wiring Home
  (FULL) + Remember (LIMITED) first, Home layout row as deep-link.
