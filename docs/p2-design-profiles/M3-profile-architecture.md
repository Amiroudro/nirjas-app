# Nirjas — Milestone 3: Design Profile Architecture + Import/Export Format

**Date:** 2026-12-18 · **Baseline:** v1.5.1+2018 · **Input:** Master Directive Parts 5–8, 10,
Milestone 3; M1 audit §6 (P2 readiness); M2 design system §12 (token references).
M3 is profile architecture + manager + transfer + migration. Screen-by-screen design
application is M4; M3 touches screens only for the manager entry (Profile/Settings).

## 1. Model

One document model, extended — no competing renderer/config. `UiProfile`
(`lib/ui_engine/ui_node.dart`) gained M3 metadata; every field is optional with a
default, so P0/P1 documents parse unchanged:

| Field | JSON | Notes |
|---|---|---|
| schema version | `schema_version` (2) | node-tree schema (P0/P1) |
| format version | `format_version` (1) | profile document/metadata format (M3), versioned independently |
| unique id | `profile_id` | filename-safe; `default` is reserved |
| name / description | `name` / `description` | ≤80 / ≤280 chars on parse |
| created / modified | `created_at` / `modified_at` | ISO-8601 UTC |
| screens | `screens.{home,remember}` | layout + component styles + presentation replacement (P0/P1) |
| appearance | `theme_overrides.appearance` | palette, Bengali font, theme mode, font scale, density, Mosaic/Classic |
| nav | `nav` | reserved (P5); stripped on import |

**Complete appearance.** A profile snapshots everything that defines the supported
look: home section order/visibility/styles, Remember presentation (Mosaic/Classic),
per-kind Remember styles + presentation replacements, palette, Bengali font family,
theme mode, font scale, compact density (`UiAppearance`,
`lib/ui_engine/design_profile.dart`, stored in the reserved `theme_overrides`).
Fields equal to the shipped default normalize to absent, so the default profile
stores no snapshot and *is* the approved original experience.

**Ownership rule (no split-brain): the active profile is the source of truth.**
Global pickers (Settings palette/font/theme/density/font-size, Remember
Mosaic/Classic chips) edit the active profile — forking a custom profile first when
the immutable default is active — via `AppState.onAppearanceEdited` →
`controller.updateAppearanceField`. AppState prefs are still written as a
**rollback mirror**. Activating a profile applies its snapshot through
`controller.onAppearanceActivated` → `AppState.applyDesignAppearance` (sink
suppressed, so applying never writes back). Host allowlists/defaults live in
`lib/services/design_profile_host.dart`; the engine stays decoupled.

**Coverage honesty:** engine-rendered customization is home + Remember; other
screens follow the profile through palette/font/theme/density/scale. M4 applies
the design system app-wide and registers more screens only where customization is
meaningful.

## 2. Storage

App documents `ui_profiles/` (`lib/ui_engine/ui_profile_store.dart`):

```
index.json                  gallery metadata + active id (cache; files are truth)
<profileId>.json            one file per custom profile, atomic temp+rename
active_profile.json         legacy P0/P1 mirror of the active profile (rollback)
backup-pre-m3/              one-time pre-migration backup + README, never overwritten
```

Prefs pointer `ui_engine_active_profile` now holds the real active id (absent =
default). The **default profile is virtual** — synthesized in code, never stored,
renamed, or deleted; editing while it is active forks "My design" and activates
the fork. Staging Cancel after a fork deletes the fork, restoring the exact prior
state. One corrupt profile file is skipped on load; the rest survive. Compact:
single-line JSON, no bundled assets, no new dependencies.

## 3. Isolation guarantees

Profile code reads/writes only: profile files, the index, the active-id pointer,
and appearance mirror prefs (palette/font/theme/density/scale/Remember
presentation). Bookmarks, reading history, streaks, quiz history, mistakes,
flashcard/review schedules, vocabulary progress, article content and account data
are never read or written. Proven by test: learning prefs seeded, then
create/edit/duplicate/rename/switch/export/import/delete/reset, byte-compared
(`test/m3_design_profiles_test.dart`, "learning-data isolation").

## 4. Profile Manager

`lib/screens/profile_manager_screen.dart`, entry from Profile/Settings
("Design profiles" row showing the active profile). M2 grammar: `NirjasAppBar`,
flat `NirjasBlock`s, the active profile raised, chips ≥48dp, Bengali-first copy
with English chrome per UI language.

- **Gallery:** real palette strip, name, description, Active/Permanent tags,
  appearance summary, last-modified date, actions.
- **Preview before activating:** bottom sheet with a miniature **real**
  `RememberSection` (labelled sample facts, candidate profile applied) + the
  profile's real home section order/visibility. Not a mockup.
- **Create:** blank (original design) / copy current / copy any existing, named.
- **Duplicate** (fully independent), **rename** (name+description, config
  untouched), **delete** with confirmation (default protected; deleting the
  active profile activates the default), **activate** live without restart —
  one notify + appearance callback, no half-switched frame.
- **Share / Save to file / Import** (§5–6).

## 5. Export format

Portable JSON (`.nirjas-profile.json`), offline, no server:

```json
{
  "format": "nirjas-design-profile",
  "format_version": 1,
  "exported_at": "2026-12-18T12:00:00.000Z",
  "app": "nirjas",
  "profile": { "schema_version": 2, "format_version": 1,
               "profile_id": "profile-…", "name": "Study desk",
               "description": "…", "created_at": "…", "modified_at": "…",
               "screens": { "home": {"root": {…}}, "remember": {"root": {…}} },
               "theme_overrides": {"appearance": {"palette": "ink-cobalt",
                 "remember_presentation": "classic"}} },
  "integrity": { "algorithm": "sha256", "digest": "<hex>" }
}
```

Digest = SHA-256 (pure Dart, `ui_profile_transfer.dart`, FIPS 180-4, verified
against known vectors) over the canonical JSON (sorted keys) of `profile`.
Export contains appearance data only — no personal, account, bookmark, learning,
history, or article data (proven by test scanning for those keys). The exported
id is provenance only; import always assigns a fresh local id. Format is ready
for a future public gallery (metadata + versions + integrity, no server assumed).

## 6. Import validation / sanitization

Imported files are never trusted (`importDesignProfile`). Order: size cap
(256 KB) → JSON structure → format + format/schema version gates (newer =
clear "update the app" error, Bengali + English) → integrity digest →
`parseUiProfile` (node ≤500, depth ≤12, duplicate-id fatal, style fields
validated by `StyleSpec`, props/meta/theme maps bounded: depth ≤4, ≤64 entries,
strings ≤512) → allowlist sanitization:

- screens: only registered screens (`home`, `remember` today);
- component types: `kUiKnownComponentTypes` (layout containers, home sections,
  Remember presentations/tiles) — unknown components dropped + reported;
- action ids / data sources: registered sets only — arbitrary actions stripped;
- **semantic presentation rules:** a Remember kind template may only be replaced
  by a presentation its meaning allows (`rememberReplacementAllowed`, mirrored
  from `supportedPresentationsFor` and test-asserted in sync) — a growth rate
  can never become a share donut;
- appearance: palette/font against host allowlists, theme/presentation enums,
  font scale 0.8–1.6 — unsupported values dropped + reported;
- `nav` stripped; an import claiming `profile_id: "default"` is renamed — it can
  never become or overwrite the default;
- no code execution path exists: data is only ever composed through registered
  builders/handlers/resolvers.

The manager shows the sanitized preview + the dropped-parts list and requires
explicit confirmation ("Import and use" / "Import only" / Cancel). Malformed or
incompatible files get a clear Bengali/English error dialog; nothing is stored.

## 7. Native sharing / picker (platform channel)

No new dependency. `lib/services/profile_file_channel.dart` ↔ `MainActivity.kt`,
channel `com.nirjas.app/profiles`:

| Method | Android mechanism | Returns |
|---|---|---|
| `pickProfileFile` | `ACTION_OPEN_DOCUMENT` + ContentResolver read, 512 KB native cap | file text or null (cancel) |
| `shareProfileFile {name, content}` | cache file + existing FileProvider + `ACTION_SEND` `application/json` chooser | bool |
| `saveProfileFile {name, content}` | `ACTION_CREATE_DOCUMENT` + ContentResolver write | bool |

**Manifest changes: none.** The FileProvider (`${applicationId}.fileprovider`,
cache-path) already existed for the share image; document intents are
user-mediated and need no permission. All offline.

## 8. Migration + rollback

First M3 launch (no index/profiles yet), `UiProfileController._migrateLegacy`:

1. Read legacy `active_profile.json` (home layout + Remember styles) and
   appearance prefs (palette/font/theme/scale/density/Mosaic-Classic).
2. If nothing was ever customized (no legacy custom document and appearance =
   shipped defaults) → stay on the virtual default; no profile invented.
3. Otherwise: one-time backup to `backup-pre-m3/` (legacy file + README), then a
   preserved profile ("My design", or the legacy name) carrying layout, styles,
   presentation and appearance snapshot; it becomes active and its appearance
   applies. A corrupt legacy document doesn't block appearance migration.
   Learning data is never read.
4. The legacy file stays as the **mirror** of the active profile on every save.

**Rollback:** install the older build — it reads `active_profile.json` (the
mirror) and the appearance mirror prefs, i.e. the current look. Or manually:
delete `index.json` + per-profile `*.json` in `ui_profiles/` (keep/restore
`active_profile.json` from `backup-pre-m3/`). Tested against constructed
actual-shape P0/P1 documents (custom id, Remember replacement + style) and
appearance-only / pure-default / corrupt cases.

## 9. P3 compatibility

Same serialization + registry for the future builder: node tree already carries
hierarchy (children), ordering (children order), visibility, width/size presets
(style `sizePreset`/`widthFraction`), replacement (node type), duplication (new
id + `meta.duplicate_of`). M3 adds bounded node `meta` for insertion origin,
duplicate-of, replacement history, presets and responsive variants — renderer
ignores it today, so P3 needs no format break. No absolute positioning anywhere;
layouts stay responsive (constrained editing, per P0 decision). No P3 builder UI
in M3.

## 10. Workflow proof (spec §16)

Automated at controller level (`m3_design_profiles_test.dart`): create profile →
staged Remember customization → style change → visualization replacement
(donut→progress bar) → Apply → persisted file contains the replacement → second
profile with different palette/theme/presentation/layout → switch → return →
byte-identical profile document and exact node style/type recovered. Manager
basics covered by widget tests (gallery, activate, preview miniature, Bengali).

## 11. Limitations

- On-device unverified (no device/emulator): native picker/share/save intents
  are compile-checked and contract-tested at the Dart seam only.
- Preview miniature renders Remember + home order; palette/font/theme apply on
  activation, not inside the preview sheet (strip shows the real palette).
- Appearance edits fork the default immediately (spec rule); the fork is named
  "My design" and can be renamed in the manager.
- Screen goldens still carry M2's intentional diffs (regeneration is M4/M5 with
  eye-check); M3 adds no golden changes of its own.
