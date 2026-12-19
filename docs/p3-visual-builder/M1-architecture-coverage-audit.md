# Nirjas P3 — Milestone 1: Architecture + Coverage Audit

**Date:** 2026-12-18 · **Baseline:** v1.6.1+2020 (arm64 versionCode 4020), `com.nirjas.app`
**Contract:** `~/workspace/user/files/Transfer_Dock_Text_20261218222426.txt` §§2, 3, 4, 15-M1
**Scope:** READ-ONLY audit + design. No app code changed. P2 docs read:
`~/workspace/nirjas-p2-docs/M1…M6`.
**Method:** structural inspection of `lib/ui_engine/`, registries at their two call
sites, shell/navigation, the eight contract-named surfaces, profile
storage/transfer, editors, and relevant tests. LOC counted 2026-12-18.

**Verdict in one line:** P3 extends a real, working engine — it does not need a
new renderer, schema shape, or persistence system. The missing pieces are
(1) component *metadata* (today the registry knows builders only, nothing about
valid nesting/duplication/locking), (2) engine-rendered section composition for
screens beyond Home, and (3) a builder UI + structural editing session on top
of the existing staging stack. Coverage must be tiered honestly: **3 screens
FULL, 5 surfaces LIMITED, the rest appearance-only** (§4).

---

## 1. Baseline verification (§2)

| Item | Actual (verified 2026-12-18) |
|---|---|
| Source tree | `~/workspace/sarangsho-plus/app`, Flutter/Dart, 120 Dart files / 73,354 LOC in `lib/`; `lib/screens/` 35 files / 28,372 LOC (33 `*_screen.dart` + `hub_widgets.dart` + `learning_module_section.dart`; ~45 surfaces, several files host multiple screens) |
| Package / version | `com.nirjas.app` (`android/app/build.gradle:61`, versionCode/Name from Flutter); `pubspec.yaml` `version: 1.6.1+2020` |
| Release state | v1.6.1+2020 on-device tested good by Rudro (parent report); GitHub Releases tag `v1.6.1-nirjas-arm64-2020` |
| Frozen snapshot | `~/workspace/nirjas-backups/frozen-v1.6.1-2026-12-18/` (lib/, test/, pubspec.yaml). **`diff -rq` of live `lib/` vs snapshot: no differences; pubspec identical** — live tree still equals the protected baseline |
| APK | `~/workspace/nirjas-build-2026-12-18-p2.1/nirjas-v1.6.1-2020-arm64.apk`, **25,749,665 bytes** (matches contract exactly) |
| Signing cert | SHA-256 `b8d0d003…e1db7` per contract/parent. **Not re-verified in M1** — no `apksigner`/`aapt` on this machine; re-verify at M6 before any release claim |
| Tests | Baseline **1067 pass / 96 skip / 78 pre-existing fail** (parent/P2.1 report). Not re-run in M1 (read-only audit); M2 must re-run the engine/profile suites before first edit and record actuals |
| Bundled editions | 97 files in `assets/editions/` (48 editions ×2 + index, per P2 M6 byte-compare). P3 must not touch edition content |
| Dependencies | 4 runtime deps (shared_preferences, url_launcher, path_provider + pinned android, flutter_local_notifications). P3 adds **zero** new dependencies |

Note: `app-version.json` still advertises 1.5.0/2016 — pre-existing, belongs to
the upload step, not P3 (P2 M6 §3).

## 2. Existing systems inventory (§3)

### 2.1 `lib/ui_engine/` — 12 files, 5,527 LOC

| File | LOC | Responsibility |
|---|---|---|
| `ui_node.dart` | 560 | Schema: `UiProfile`/`UiScreenLayout`/`UiNode`, parser+validator, limits, migration seam |
| `ui_registry.dart` | 186 | Component / action / data-binding registries; `UiRenderContext` |
| `ui_renderer.dart` | 337 | Recursive renderer; built-in `layout.*` containers + `ui.*` primitives; generic style wrapper |
| `ui_style.dart` | 686 | `StyleSpec` (P1): typed, validated style; colour/gradient/border/shadow/chart specs; `UiStyleScope` |
| `default_profile.dart` | 245 | Shipped default profile (home + remember trees), home section meta, Remember replacement rules, **import allowlists** |
| `design_profile.dart` | 270 | `UiAppearance` snapshot (palette/font/theme/scale/density/presentation), profile meta, id generation |
| `ui_profile_controller.dart` | 863 | Active profile, staging stack, undo/redo, fork-on-edit, activation, migration, persist queue |
| `ui_profile_store.dart` | 237 | File store: per-profile JSON, index, legacy mirror, pre-migration backup, atomic writes |
| `ui_profile_transfer.dart` | 448 | Export envelope + pure-Dart SHA-256 integrity, import validation/sanitization |
| `ui_section_editor.dart` | 437 | Home Layout Editor (reorder/hide/style entry, staged) |
| `ui_style_editor.dart` | 1,237 | Style editor screen + reusable panel (chips/sliders/colour/gradient) |
| `ui_engine.dart` | 21 | Barrel exports |

Outside the engine: `lib/widgets/remember_mosaic.dart` (1,533 LOC — Remember
presentation + its registries), `lib/widgets/remember_style_editor.dart`
(278 LOC), `lib/screens/profile_manager_screen.dart` (703 LOC),
`lib/services/design_profile_host.dart` (host allowlists/defaults; engine stays
decoupled), `lib/services/profile_file_channel.dart` (platform channel
`com.nirjas.app/profiles` ↔ MainActivity; no manifest change, no new dep).

### 2.2 Registries — what is actually registered today

Registration is **per-screen, at render time**, not global. Only two call sites
construct `UiEngineRegistries`: `home_screen.dart:340` and
`remember_mosaic.dart:765`. The import allowlists in `default_profile.dart`
mirror them and are the security boundary for untrusted profiles.

**Component types — 26 allowlisted** (`kUiKnownComponentTypes`):
- Containers (7, renderer-built-in): `layout.column/row/stack/grid/list/accordion/tabs`
- Home sections (7): `home.masthead/notices/ticker/hero/mission/story_list/explore`
- Remember (12): `remember.presentation.mosaic/classic` + 10 tiles
  `remember.tile.{donutPercent,growthPercent,changePercent,comparisonBars,posterFigure,peopleDots,dateBadge,statement,progressBar,editorialQuote}`
- Renderer also implements `ui.text/heading/divider/spacer` but these are
  **not allowlisted** — an imported profile referencing them is stripped today.
  P3 utility components must allowlist them deliberately (§5).

**Action ids — 6** (`kUiKnownActionIds`): `edition.switcher.open`, `story.open`,
`mission.step.open`, `home.storyList.toggleMore`, `explore.open`,
`remember.fact.toggleReveal`. Handlers live with the owning screen; unknown ids
are recorded + ignored, never crash.

**Data sources — 7** (`kUiKnownDataSources`): `edition.selected`,
`edition.today.summary`, `edition.today.stories`, `notices.active`,
`progress.mission`, `remember.facts`, `remember.fact`.

**Screens — 2** (`kUiKnownScreens`): `home`, `remember`.

Critical gap for P3: the registry stores **builders only** (plus a
`consumesStyle` flag). There is no metadata about category, label, valid
parents/children, duplicability, hideability, required props, or which data
bindings/actions a type accepts. The builder cannot be built on builder-maps
alone — §6.1 adds a spec registry beside it.

### 2.3 Renderer capabilities

`UiRenderer.render` (recursive) + `renderSlivers` (home's CustomScrollView).
Containers: column/list (spaced children), row (Flexible + `flex` prop 1–12),
stack, grid (1–6 cols, shrink-wrapped, non-scrollable), accordion
(ExpansionTile), tabs (DefaultTabController, height-clamped). Primitives:
text/heading/divider/spacer with clamped props. Invisible node →
`SizedBox.shrink`; unknown type → empty placeholder + recorded issue, never a
crash. Generic style wrapper applies StyleSpec (margin/padding/background/
border/shadow/opacity/widthFraction/text overrides) unless the type
`consumesStyle` (Remember tiles paint their own). **No absolute positioning
anywhere** — constrained editing, per the P0 decision Rudro approved; P3 keeps
it (contract §4D drag = reorder/move between containers, not free placement).

### 2.4 Schema + migration chain

- Node: `id` (stable, unique per profile, regex-validated), `type`, `props`,
  `style`, `children`, `data_binding {source, params}`, `actions {event → {id,
  params}}`, `visible`, `meta` (bounded free-form; renderer ignores it — M3
  reserved it exactly for P3: origin, duplicate-of, presets, responsive
  variants).
- Profile: `schema_version` **2** (node tree; v1→v2 = style maps validated
  field-by-field on parse, shape unchanged), `format_version` **1** (document
  envelope: description/timestamps/appearance; absent = format 0, migrates on
  load), `profile_id` (`default` reserved/virtual; `index`/`active_profile`
  reserved filenames), `screens{}`, `theme_overrides.appearance`, `nav`
  (reserved, stripped on import).
- Hard limits (parse): ≤500 nodes/profile, depth ≤12, strings ≤512; props/meta
  maps depth ≤4, ≤64 entries, lists ≤32. Fatal: bad/newer version, no screens,
  duplicate node ids, limit breach → whole profile rejected, caller falls back
  to default. Non-fatal: malformed optional fields repaired + reported.
- Migration: P0/P1 single-profile → M3 multi-profile on first launch
  (backup to `backup-pre-m3/`, preserved "My design" profile, legacy
  `active_profile.json` kept as rollback mirror). `_mergeMissingDefaults`
  fills screens a stored profile lacks from the current default — this is the
  seam P3 uses when new screens join (§6.4).

### 2.5 StyleSpec fields (P1, `ui_style.dart`)

All optional; empty = shipped token defaults exactly. Colour refs are
`token:` (palette-resolved, dark-harmonised ≥4.5:1) or `#RRGGBB[AA]` hex.
Fields: `background`, `gradient {stops, direction}`, `textColor`,
`accentColor`, `chartColor`, `chartSecondaryColor`, `fontFamily`, `fontScale`,
`fontWeight` (400–900), `textAlign`, `shape`, `radius`, `border {width,color,style}`,
`shadow {enabled,offsetX,offsetY,blur,color}`, `padding`, `margin`, `spacing`,
`widthFraction`, `sizePreset`, `opacity`, `decorative {visible,style}`,
`chart {ringThickness,barHeight,trackOpacity}`. Parse is total: invalid fields
drop with a warning, never throw. Semantic guard: presentation replacement is
constrained per Remember kind (`rememberReplacementAllowed`, test-asserted in
sync with `supportedPresentationsFor`) — a growth rate can never become a
share donut. P3 property editing reuses this wholesale; it must not grow a
second style system.

### 2.6 Profiles: storage, activation, import/export security

- Storage (app documents `ui_profiles/`): `index.json` (gallery cache; files
  are truth), `<id>.json` per custom profile (atomic temp+rename, unique temp
  per write), `active_profile.json` legacy mirror, `backup-pre-m3/` one-time.
  Default profile is **virtual** — synthesized, never stored/renamed/deleted;
  editing while active forks "My design" and activates the fork; staging
  Cancel deletes a fork created inside the session.
- Ownership: active profile is source of truth for appearance; global pickers
  edit it (forking default first); AppState prefs are a rollback mirror;
  activation applies appearance via callback with sink suppressed (no
  write-back loop). Persist operations are serialized through a queue
  (P2.1 race fixes); one corrupt profile file is skipped, the rest survive.
- Isolation (test-proven, `m3_design_profiles_test.dart`): profile code touches
  only profile files/index/pointer/appearance mirror prefs. Bookmarks, streaks,
  quiz history, vocabulary progress, revision schedules are never read/written.
  P3 inherits this boundary unchanged.
- Export: `.nirjas-profile.json`, envelope `{format, format_version,
  exported_at, app, profile, integrity{sha256}}`, digest over canonical
  (sorted-key) JSON, pure Dart. Appearance data only.
- Import (never trusted, in order): 256 KB cap (512 KB native picker cap) →
  JSON structure → format/schema version gates (newer = clear bilingual
  "update the app") → integrity digest → `parseUiProfile` limits →
  allowlist sanitization (screens, component types, action ids, data sources,
  semantic replacement rules, appearance palette/font/enums, font scale
  0.8–1.6; `nav` stripped; `profile_id:"default"` renamed) → dropped-parts
  report → explicit confirmation before store/activate. No code-execution
  path exists: data composes only registered builders/handlers/resolvers.
- Native share/pick/save via platform channel, user-mediated document
  intents, no permission, no manifest change. On-device unverified (Dart-seam
  contract tests only) — still true at v1.6.1 per P2 docs; Rudro's on-phone
  testing of v1.6.1 was "everything good" generally, not an intent-by-intent
  verification. P3 M5/M6 must not claim more.

### 2.7 Editors that exist

- **Home Layout Editor** (`ui_section_editor.dart`, entry: Profile → "Home
  layout" row, `profile_screen.dart:703`): drag-reorder + hide/restore of the
  7 home sections (masthead not hideable — carries edition switcher), per-section
  style entry, staged Apply/Cancel, reset with confirmation, sample preview.
  Labels/hideable set are passed in by the host (`homeSectionMeta`), engine
  stays generic.
- **Style Editor** (`ui_style_editor.dart`): screen + reusable panel; staged
  live preview, Cancel/Apply, presentation replacement with semantics guard,
  swatches/fonts injected by host. Nested staging: opened from the layout
  editor it stages *inside* the outer session (P2.1 stack).
- **Remember Style Editor** (`remember_style_editor.dart`, entry: Remember
  section "Customize" chip): per-kind style + presentation, scoped to
  Remember only, reuses `UiStyleEditorPanel` with real sample tiles.
- **Profile Manager** (`profile_manager_screen.dart`, entry: Profile →
  "Design profiles" row): gallery, preview-before-activate (real miniature
  Remember + real home order), create/duplicate/rename/delete/activate,
  share/save/import with sanitized preview + dropped list.

### 2.8 Navigation / screen composition

5-tab shell (`main.dart` AppShell, IndexedStack): **Read** (Home), **Practice**,
**Exam** (ExamDesk), **Me** (_ProgressHub → Profile/Settings pushed),
**Words** (VocabularyLab). Everything else is pushed routes; quiz/flashcard
routes cover the shell (nav hidden by construction). Bottom nav is **not**
engine-rendered and must stay protected infrastructure in P3 (contract §4D) —
`nav` in the profile stays reserved/stripped.

Engine-rendered today: **Home** (root `layout.column`, 7 section children,
slivers) and **Remember presentation** (inside story detail; node tree built
per-render from facts — presentation → rows → tiles — with per-kind
style/replacement merged from the profile `remember` screen; tile order/rows
are *derived from data*, not stored layout). All other 33 screen files are
hardcoded widget trees that follow the profile only through palette/font/
theme/density/scale.

### 2.9 Persistence / rollback

Atomic writes + serialized persist queue + legacy mirror + pre-migration
backup + virtual default = rollback story already exists: older build reads
the mirror; deleting index+profile files restores default; invalid config
falls back to default tree at render (`home_screen` uses
`controller.screen('home') ?? default…`). P3 adds per-screen layouts into the
same documents — no new store.

### 2.10 Relevant test suites

`ui_engine_test.dart` (389 LOC), `ui_style_engine_test.dart` (565),
`m3_design_profiles_test.dart` (670 — incl. learning-data isolation,
import sanitization, migration), `m2_design_system_test.dart` (286),
`m5_security_a11y_test.dart` (337), `p2_1_stabilization_test.dart` (625 —
staging stack, editor leaks, races, hostile import), `remember_mosaic_test.dart`
(497), `remember_p1_visual_test.dart` (247). Full suite baseline §1. P3 adds
suites per contract §13; existing suites must stay green at their baseline
counts (78 pre-existing failures classified in P2 M6 — do not "fix" by
rewriting tests).

## 3. Coverage definitions (honest tiers)

- **FULL** — structure editing: add / remove / reorder / duplicate / move
  between containers / hide / per-component props+style, saved per profile.
  Screen renders its section composition from registry nodes; default profile
  reproduces today's UI exactly.
- **LIMITED** — reorder/hide/style of *existing* sections and/or presentation
  choice; no adding/duplicating core components. Shown in the builder
  explicitly labelled limited, with the reason.
- **NONE** — not in the builder's screen selector at all. Follows the profile
  through appearance (palette/font/theme/density/scale) only. Never displayed
  as customizable (contract §4A).

## 4. Coverage table — per screen, with reasons + conversion cost

| Screen (file, LOC) | Today | P3 tier | Architectural reason / conversion assessment |
|---|---|---|---|
| **Home** (`home_screen.dart`, 1,495) | Engine-rendered, 7 sections | **FULL** | Already nodes+registries+editor. P3 adds add/duplicate/remove/props. Masthead locked (edition switcher = critical nav): reorder+style only, never hide/remove/duplicate. Story list/hero duplicable only with distinct props (count/depth) — see §5 |
| **Practice** (`practice_screen.dart`, 594) | Hardcoded grouped menu: 3 groups (remember/check/connect), numbered rows, each row = title/subtitle(due counts)/push action | **FULL** | Best conversion candidate after Home: static item catalogue, one action shape (`practice.open` + target allowlist), dynamic subtitles resolved per item id. Groups become containers; items reorder/hide/duplicate-as-shortcut/move between groups. Risk low–medium: due-count subtitles must stay live per item, empty-group state needed. Default = current groups/order exactly |
| **Exam Desk** (`exam_desk_screen.dart`, 1,328) | Hardcoded ListView, ~9 titled sections (track, pathway, bank, weights, notices, papers, map, living, echo), some conditional on selected track | **FULL** (section composition) | Sections are already discrete titled blocks; convert composition to nodes, section internals stay hardcoded builders. Track selector **locked** (drives conditional sections; hiding it strands state). Conditional sections: node present but builder renders empty when inapplicable — builder preview must say so. Cost medium: extract 9 section builders, data resolvers for notices/papers/weights |
| **Vocabulary / Words** (`vocabulary_lab_screen.dart`, 1,188) | Stateful: BCS/Bank/All filter tabs, word list builder, word-of-day, Word Garden ledger, flashcard entry | **LIMITED** | Top sections (word-of-day, garden, flashcard entry, drills entry) can reorder/hide/style as nodes; the filter-tab + list core is stateful and singleton — duplicating it would fork filter state and scroll. No add/duplicate of core. Cost medium; list itself never becomes user-composed |
| **English** (`english_screen.dart`, 776; hub + EditionWords tabs) | Hub list + tabbed words/phrases with own TabController | **LIMITED** | Hub entry sections reorder/hide/style; EditionWords tab core locked like Vocabulary. Cost low–medium (hub only) |
| **Remember** (`remember_mosaic.dart`, 1,533; section inside story detail) | Engine presentation; per-kind style/replacement | **LIMITED** (presentation/style) | Tile order/rows are derived from the fact set and reveal state is index-keyed; user structure editing would break fact semantics. Keep exactly P1 scope: Mosaic/Classic, per-kind style, guarded replacement. Builder lists it as limited with that reason; entry stays the existing Customize chip + builder deep-link |
| **Knowledge / reference** (`knowledge_data_screen.dart` 1,670 map+index; `topics_world` 748; `research_sources` 235; `event_timeline` 1,441; `signal_board` 349) | Data-driven index/canvas/list compositions | **LIMITED** (presentation only) | Knowledge map: default view (index/canvas), density — presentation props, not structure; canvas layout is computed from data. Others: appearance only in P3; converting data-list screens to nodes buys reorder of almost nothing and risks the reading/reference flows. Revisit post-P3 |
| **Profile / Me** (`main.dart` _ProgressHub; `profile_screen.dart` 1,808 settings) | Hardcoded hub + settings rows | **LIMITED** | Me-hub sections (stats ledger, readiness, stamp book, hardest, saved) reorder/hide/style as nodes — cost low. **Settings rows are NOT customizable**: language, download, Design Profiles and the builder's own entry must be un-removable (a user must never be able to lock themselves out of recovery); duplicating a settings control forks its state. Appearance editing already lives there |
| Story detail + learning module (`story_detail_screen.dart` 4,820; `learning_module_section.dart` 1,221) | Layered reading flow, depth tiers, embedded Remember | **NONE** | Reading order is editorial/factual structure, not decoration; largest, most fragile screen; Remember inside it is the LIMITED surface above. Appearance only |
| Quiz / Flashcards / Revision / Written / BCS Challenge / Fake-or-Real (`quiz` 1,318; `flashcard` 478; `revision_deck` 1,117; `written_practice` 534; `bcs_challenge` 748; `fake_or_real` 332) | Stateful, timed/scored learning flows | **NONE** | Session integrity: structure editing mid-flow risks answer state, timers, scoring. Appearance only. Never in selector |
| Word detail (1,279), Confusable pairs (657), Memory palace (608), Concept chain (85), Explanation (156) | Data-conditional detail sections | **NONE** (P3) | Sections appear/disappear with data; reorder is conceivable later, value low vs regression risk now. Appearance only |
| Library (398), All news (226), Current affairs (274), Editorial (116), Newspaper opinion (310), Search (428), Hardest week (180), Onboarding (453), Splash (126), Profile manager (703) | Lists / flows / system | **NONE** | List composition is the data; onboarding/splash are system surfaces; profile manager is the customization infrastructure itself. Appearance only |

**Totals: FULL 3 (Home, Practice, Exam) · LIMITED 5 (Vocabulary, English,
Remember, Knowledge, Profile/Me) · NONE everything else.** This is the honest
maximum for one milestone chain without converting stateful learning flows.
Anything beyond it must be a later, separately-approved phase — and the
builder UI must label tiers exactly as above.

Conversion rule for every newly engine-rendered screen (P0 non-negotiables,
still binding): additive registration only, default profile tree = current UI
byte-for-byte in behaviour, existing widgets reused as builders, scoped
rebuild via `AnimatedBuilder` on the profile controller (as Home does), no
AppState refactor.

## 5. Component library plan (§4C)

Categories per contract. "Registered" = builder + allowlist exist today.
Every P3 component needs: spec metadata (§6.1), data binding (or none),
action events (or none), duplication validity, lock rules. Only components
with a real builder + config schema are exposed — no placeholder entries.

### Editorial
| Component | Status | Data / actions | Duplicate? | Lock |
|---|---|---|---|---|
| Masthead (`home.masthead`) | Registered | `edition.selected` / `edition.switcher.open` | No (singleton) | **Locked**: no hide/remove; reorder+style only |
| Notices (`home.notices`) | Registered | `notices.active` / — | No | Hideable; renders empty when no notices (preview must show sample, labelled) |
| Ticker (`home.ticker`) | Registered | `edition.today.summary` / — | Yes (same summary) | Hideable/removable |
| Featured story / hero (`home.hero`) | Registered | `edition.today.stories` / `story.open` | Yes, with props (depth/tier) | Hideable; at most one *default* hero — duplicates are additional featured blocks |
| Story list (`home.story_list`) | Registered | `edition.today.stories` / `story.open`, toggle-more | Yes, with props (`count`, `depth`; future category filter only if data supports it) | Hideable; toggle-more state is per-instance — builder-created instances need instance-scoped state, not the screen's `_showAll` (M4 detail) |
| Section heading (`ui.heading`) | Renderer-only, **not allowlisted** | props `text` / — | Yes | Free; text prop length-capped, Bengali+English |
| Statement / editorial quote | Registered as Remember tiles only | `remember.fact` / reveal | Within Remember only | Semantic guard applies; not a free-floating home block in P3 (no data source) |

### Navigation
| Component | Status | Notes |
|---|---|---|
| Explore entry (`home.explore`) | Registered | `explore.open`; duplicable, hideable |
| Practice item (`practice.item`) | **New** | Props: `target` from allowlist of practice destinations; action `practice.open {target}`; subtitle/due-count resolved by target id. Duplicable (shortcut), movable between groups, hideable |
| Practice group (`practice.group`) | **New container** | Title prop; children = practice items (+ heading/divider/spacer). Empty group renders heading only in builder, collapses in app |
| Search entry | **New, optional** | Action `search.open` → existing SearchScreen. Only if M4 wires it on Home/Practice; otherwise do not expose (no dead components) |
| Action row (`ui.action_row`) | **New, constrained** | Label prop + action from a *small* allowlist (`explore.open`, `search.open`, `practice.open`…). Never arbitrary routes; import strips unknown actions already |
| Bottom nav / tab bar | **Never a component** | Protected infrastructure (§2.8) |

### Learning
| Component | Status | Notes |
|---|---|---|
| Mission tracker (`home.mission`) | Registered | `progress.mission` / `mission.step.open`; singleton (one mission), hideable, not duplicable — two trackers would show identical state and invite confusion |
| Vocabulary card / word-of-day (`vocab.word_of_day`) | **New** (extract from VocabularyLab) | Data `vocab.today`; action `word.open`. Duplicable on Vocabulary screen only in P3 (LIMITED tier: reorder/hide, no add — so effectively singleton there) |
| Flashcard entry (`vocab.flashcard_entry`) | **New** | Action `flashcards.open`; entry point only — the flashcard *session* is never a component |
| Quiz entry | Via `practice.item` target | No separate component; quiz runner never composable |

### Progress
| Component | Status | Notes |
|---|---|---|
| Progress indicator | Exists as Remember `progressBar` tile + mission internals | No generic free-floating progress component in P3 — no honest data source to bind it to outside mission/Remember. Do not invent stats (standing rule) |
| Stats ledger (Me hub) | **New** (`me.stats`) | Real counts only, same values as today; singleton, hideable in LIMITED tier |

### Knowledge visualization
| Component | Status | Notes |
|---|---|---|
| Knowledge Mosaic / Classic (`remember.presentation.*`) | Registered | Presentation choice, LIMITED tier (§4) |
| 10 Remember tiles incl. comparison, date badge, statement, donut, people dots | Registered | Per-kind style/replacement only; semantic guard; never user-placed individually |
| Knowledge map index/canvas | Presentation prop only | Not a placeable component in P3 |

### Content presentation
| Component | Status | Notes |
|---|---|---|
| Exam sections (`exam.track/pathway/bank/weights/notices/papers/map/living/echo`) | **New** (extract builders) | `exam.track` locked singleton; others hideable/reorderable, not duplicable (each binds a unique dataset; duplicates would repeat identical reference content) |
| Me-hub sections (`me.readiness/stamp_book/hardest/saved`) | **New** | Singleton each, reorder/hide (LIMITED) |
| Vocabulary sections (`vocab.garden/drills_entry`) | **New** | Singleton, reorder/hide (LIMITED); tab+list core locked, not a node the user can remove |

### Utility
| Component | Status | Notes |
|---|---|---|
| Divider / spacer / text (`ui.divider/spacer/text`) | Renderer-only → **allowlist in P3** | Props clamped already (spacer ≤240, text ≤512 chars). Duplicable, free placement in column containers |
| Containers (`layout.column/row/grid/list/accordion/tabs/stack`) | Registered | User-creatable only where the nesting matrix allows (§6.2); `layout.stack`/`tabs` restricted — overlap/tab state is easy to make inaccessible; recommend column/row/grid/list/accordion only in the builder palette |

## 6. Schema extensions needed

### 6.1 Component spec registry (new, beside builder registry)
`UiComponentSpec { type, category, labelEn, labelBn, descriptionEn/Bn,
isContainer, allowedParents, allowedChildren, singleton, duplicable,
hideable, removable, locked, propsSchema (key → type/range/enum/default),
dataSources (allowed), actionEvents (allowed), consumesStyle }`.
Host screens register spec+builder together; allowlists
(`kUiKnownComponentTypes/Actions/DataSources/Screens`) are then *derived or
test-asserted* against specs so import security can never drift from what the
builder offers. This is the single most important M2/M4 enabler.

### 6.2 Container compatibility (nesting matrix, enforced in builder + import)
- Screen roots: `layout.column` only (home/practice/exam/me/vocab/english roots).
- `layout.column/list`: sections, groups, utility, row/grid/accordion.
- `layout.row`: utility + small blocks only (heading/text/spacer/action row);
  **no** story list/mission/exam sections (width semantics break).
- `layout.grid`: practice items / action rows only, 1–3 cols in builder
  (renderer allows 6; builder caps for phone widths).
- `practice.group`: practice items + utility. `layout.accordion`: column
  content. No container inside a leaf; no screen root inside anything;
  Remember tiles only under Remember presentation (unchanged).
- Depth cap for user trees: builder enforces ≤6 (parser hard cap stays 12);
  node cap per screen ≤120 in builder (parser 500/profile stays).

### 6.3 Node identity + locked/protected
- Shipped nodes keep stable semantic ids (`home.hero`, `practice.group.check`…).
- User-added/duplicated nodes: `u.<screen>.<base36-stamp><counter>` (same
  generation pattern as profile ids, `design_profile.dart:268`), unique per
  profile (parser already fatals on duplicates); `meta.origin: "user"`,
  `meta.duplicate_of: <source id>` on duplicates. Ids are never reused after
  deletion within a session (undo safety).
- **Locked/protected is host metadata, never stored in the profile.**
  `meta.locked` in an imported file is stripped/ignored — an import can never
  unlock the masthead, track selector, settings, or nav, and can never lock
  the user out either. Hideable/removable/duplicable likewise come from the
  spec, not the document. (Today's precedent: `homeSectionMeta.hideable`
  lives in code, passed to the editor.)

### 6.4 Per-screen layouts + versioning + migration
- New screens join `screens{}` (`practice`, `exam`, `vocab`, `english`, `me`)
  with default trees in `defaultUiProfile()`. Stored P2 profiles lack them →
  `_mergeMissingDefaults` fills defaults on load: **P2 profiles open in P3
  with today's Practice/Exam/etc. exactly**, no migration prompt.
- Node shape is unchanged (props/meta already bounded), so
  `schema_version` **stays 2**. `format_version` **1 → 2 only when a profile
  actually contains P3-only screens/components**; a profile using only
  home/remember exports as format 1 and remains importable by v1.6.1. A
  format-2 profile imported into v1.6.1 hits the existing newer-format gate
  and gets the clear "update the app" error instead of silently dropping
  screens. P3 parser accepts format 0/1/2. *(Decision for Rudro, §9 — this is
  the recommended option.)*
- Reset granularity already exists (`resetScreen`, `resetNodeStyle`, full
  `reset`); P3 wires per-screen reset for the new screens. Default profile
  remains virtual/immutable; editing forks.

### 6.5 Import validation extensions
Existing pipeline (§2.6) extends, not replaced:
- Allowlists grow by the new types/actions/sources/screens — derived from
  specs (§6.1) with a sync test.
- New checks: nesting matrix (§6.2) — invalid parent/child pairs dropped +
  reported; singleton types appearing twice → extras dropped; locked-type
  nodes with `visible:false` → visibility repaired + reported; props
  validated against `propsSchema` (unknown keys dropped, ranges clamped —
  same philosophy as StyleSpec); `practice.item.target` and action-row
  actions against their allowlists; user-node id pattern accepted, reserved
  ids rejected.
- Limits unchanged: 256 KB, 500 nodes, depth 12, string 512. Integrity
  digest unchanged. Dropped-parts report + confirmation unchanged.

## 7. Editing-session design (for M2)

Build on the P2.1 staging stack — do not invent a parallel transaction system.

- **Model:** builder opens `beginStaging()` (snapshot + fork tracking).
  Every structural/style edit mutates the staged profile through controller
  methods (new: `addNode`, `removeNode`, `moveNode`, `duplicateNode`,
  `setNodeProps`, alongside existing `reorder/setVisible/setNodeStyle/
  replaceNodeType/resetScreen`). Preview renders the staged tree with real
  builders; the committed app layout is untouched until Apply.
  `applyStaging()` = one undo entry + one serialized persist.
  `cancelStaging()` = exact restore, including deleting a fork created
  in-session. This already works for home/style editors; M2 generalizes it.
- **Undo/redo:** today controller-level, whole-profile snapshots, capped,
  disabled while staging. P3 needs undo/redo *inside* the session across
  structural+style edits: session-local snapshot stack (profiles are small
  immutable trees; `mapNode` is pure — snapshot per edit is cheap; cap ~50,
  coalesce slider drags). Apply pushes the pre-session snapshot onto the
  existing controller undo stack, so post-Apply undo still works. Redo
  cleared on new edit. Undo never crosses a profile switch (existing rule:
  activation clears history + cancels staging).
- **Back behaviour:** predictable, one rule — Back with no unsaved changes
  exits; Back with unsaved changes asks Apply / Discard / Stay (bilingual,
  destructive option explicit). Nested editors (style panel inside builder)
  pop one staging level only; inner Cancel never cancels the outer session
  (P2.1-proven). No silent discard anywhere.
- **Screen switching inside builder:** one staging session spans screens
  (profile is the unit of Apply); switching screen tabs keeps staged edits,
  shows a dirty marker per screen. Switching *profile* mid-session is
  blocked until Apply/Discard (activation already cancels staging — builder
  must intercept and ask, never let it happen silently).
- **Races:** edits before `ensureLoaded()` completes are gated (existing
  `_ready` pattern in both editors); persist queue serializes writes;
  preview rebuilds are scoped (`AnimatedBuilder` on controller, as Home).
  Invalid staged tree (should be impossible via spec checks) → Apply
  validates with `parseUiProfile` round-trip + nesting/singleton checks;
  on failure, keep last valid layout, report, stay in session.
- **Validation on every edit:** spec matrix + singleton + locked rules
  checked *before* mutating, so the staged tree is always renderable;
  invalid drop targets are refused in UI, not repaired after.

## 8. Builder UX architecture (for M3)

- **Entry point:** Profile/Settings customization surface, beside the two
  existing rows — "Design profiles" and "Home layout" become one coherent
  area: **Visual Builder** (new, primary), Design profiles (unchanged),
  Home layout editor folds into the builder as Home's structure editor
  (keep the row as a deep-link during transition; do not strand muscle
  memory). Remember Customize chip deep-links to Remember's limited page.
  Builder entry itself is locked infrastructure (§4, Profile row).
- **Screen selector:** editorial index, not a card grid — numbered contents
  rows (Practice-hub grammar) grouped FULL / LIMITED with the tier and a
  one-line reason in Bengali+English. NONE screens absent. Dirty markers
  when staged edits exist.
- **Preview:** real builders + real registries rendering the staged tree
  (same code path as the app — no mockup renderer). Real edition/progress
  data where available; where a component would render empty (notices,
  mission complete), labelled sample data with a visible "sample / নমুনা"
  marker, never mixed silently with real data. Light/dark toggle previews
  via scoped theme; phone-width toggle (e.g. 360/412 dp) via constrained
  width. Preview interactions are inert except selection (tapping a
  component selects it; actions do not fire, learning data untouched).
- **Structure editor:** hierarchy list (indented, type label + lock/hidden
  marks) synced with preview selection; drag-reorder within a container,
  move-to-container via explicit "move" affordance where drag is unreliable
  on small screens; hide/restore, duplicate, remove (confirmation for
  remove), add via component browser. Invalid destinations visibly refused.
- **Component browser:** categories from §5, each entry = name (Bn+En),
  one-line description, small real preview rendered from the actual builder
  with sample data. Only spec-registered, currently-placeable components
  appear (context-filtered by selected container).
- **Properties editor:** bottom sheet / dedicated page per component
  (contract §10 — no crammed panel): props from `propsSchema` with
  appropriate controls, then StyleSpec via the existing
  `UiStyleEditorPanel`. Restricted properties are explained, not shown
  disabled without reason. Scope is explicit: component / screen / profile
  (appearance) — global defaults never overwritten.
- **Design identity:** editorial/neobrutalist, same grammar as P2 (flat
  blocks, ink rules, Anek Bangla display, numbered rows, restrained accent).
  Anti-generic rules from contract §9 are binding: no identical rounded
  cards, no icon-per-label, no gradient/glass, no stat decoration. The
  builder must look like a Nirjas contents page with editing controls, not
  a website-builder clone. Bengali-first copy; English chrome per UI
  language; no raw enum labels (P2 M1 flagged this in the old style editor —
  builder copy must be human in both languages).

## 9. Risks, sequencing, decisions

### Risks (ranked)
1. **Regression on Home/Remember** — the two surfaces Rudro uses daily.
   Mitigation: default-tree identity tests (default profile renders current
   UI), existing suites at baseline, additive-only registration.
2. **Practice/Exam conversion bugs** — due-count subtitles, conditional exam
   sections, per-instance story-list state. Mitigation: extract builders
   without behaviour change first (M4a), node composition second (M4b),
   each with widget tests on real data.
3. **Staging/undo corruption** — the exact class P2.1 just stabilized.
   Mitigation: extend the stack, never bypass it; session tests for nested
   cancel, fork-cancel, profile-switch block, Back matrix.
4. **Import attack surface grows** with every new type/action. Mitigation:
   spec-derived allowlists + sync test, nesting/singleton/locked repair,
   hostile-import tests per new component (contract §13).
5. **Preview ≠ app drift** if preview takes shortcuts. Mitigation: same
   builders/registries; sample data labelled; visual QA compares builder
   preview vs committed screen renders.
6. **Scope creep** — converting story/quiz/vocab-core "while we're here".
   Mitigation: tiers in §4 are the contract for P3; NONE means none.
7. **APK size** — 25.75 MB now, <30 MB ceiling, zero new deps; builder is
   Dart-only. Low risk; measure at M6.
8. **On-device verification gap** — native intents + builder touch/drag
   cannot be device-verified here; goldens are test renders, labelled as
   such (contract §14). Rudro's phone remains the final gate.

### Sequencing M2–M6 (contract §15)
- **M2** Editing-session engine: spec registry (§6.1), controller structural
  ops, session undo/redo, validation, Back/switch rules (§7). No new screens.
- **M3** Builder UI: selector, preview, browser, structure + properties
  editors (§8), wired to Home (FULL) + Remember (LIMITED) first.
- **M4** Integration: Practice + Exam conversion to FULL; Vocabulary/English/
  Me LIMITED section nodes; profile/reset/import extensions (§6.4–6.5).
- **M5** Security/a11y/performance hardening: hostile imports, font-scale
  1.0/1.3/2.0, narrow widths, contrast warnings, preview rebuild scoping.
- **M6** QA + release: full suite vs baseline, visual QA package (labelled
  test renders), validators, version bump from 1.6.1+2020, signed APK,
  cert/size verification (incl. the M1-unverified cert), docs.

### Decisions needed from Rudro
1. **Coverage tiers (§4)** — approve FULL = Home/Practice/Exam, LIMITED =
   Vocabulary/English/Remember/Knowledge/Me, rest appearance-only?
2. **Format versioning (§6.4)** — bump `format_version` to 2 only for
   profiles using P3-only screens (keeps simple profiles importable by
   v1.6.1), vs always bump?
3. **Home layout row** — fold into builder with a deep-link row kept, or
   replace the row outright?
4. **Search entry component** — add `search.open` placeable entry on
   Home/Practice, or skip for P3?

### What must remain unchanged
Default profile = current UI exactly · learning data isolation · semantic
presentation guard · import security pipeline + limits · staging stack
semantics · bottom nav + settings infrastructure locked · edition content +
validators · package/cert/upgrade path · editorial identity · zero new
dependencies · constrained (non-absolute) layout.
