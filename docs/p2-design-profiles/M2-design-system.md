# Nirjas — Milestone 2: Design System

**Date:** 2026-12-18 · **Baseline:** v1.5.1+2018 · **Input:** Master Directive Parts 1–3, 9;
M1 visual audit priorities P1–P14. M2 is tokens + reusable components + editor grammar.
Applying the system screen-by-screen is M4; profiles are M3.

Identity is unchanged and deliberate: **neobrutalist editorial** — cream paper, ink borders,
hard offset shadows, square corners, Anek Bangla display, Gelasio Latin / Bengali-picker body.
M2 does not redecorate; it gives the identity a hierarchy so not everything shouts at once.

---

## 1. Colour semantics

One system, two vocabularies. Historic names (`AppColors.ink/ground/sage…`) stay so existing
screens compile; **new code and M3 profiles use the semantic facade** in
`lib/widgets/app_theme.dart`. Values live in `lib/design/neobrutalist_tokens.dart`
(`NeoColors`) and `lib/design/theme_palettes.dart` (9 palettes, active-palette holder).
Screens never write raw hex (0 occurrences at M1; keep it that way).

| Semantic role | Accessor | Light (default palette) | Dark |
|---|---|---|---|
| Primary (fill, white text) | `primaryFor` | Primary Dark `#23318C` | same blue |
| Secondary (fill, black text) | `secondaryFillFor` | sand `#FFCD29` | muted gold `#E3C878` |
| Accent fill (black text) | `accentFillFor` | pink `#FF5C8D` | softened rose `#E58AAA` |
| Accent **text** | `accentFor` | Primary Dark (pink text fails 2.93:1) | muted gold `#E3C878` |
| Background | `backgroundFor` | cream `#FFF6E5` | warm charcoal `#121110` |
| Surface | `surfaceFor` | white | `#1B1916` |
| Elevated surface | `elevatedSurfaceFor` | `#FFF3D6` | `#24211D` |
| Text primary | `textPrimaryFor` | black | soft cream `#F2EAD8` |
| Text secondary / muted | `textSecondaryFor` / `textMutedFor` | `#4D4D4D` | `#B8B2A6` |
| Border | `borderFor` | black | soft cream |
| Border subtle | `borderSubtleFor` | muted | muted |
| Success / warning / error / info fill | `successFillFor` … | sage / amber / blush / sky | deep tones / softened hues |
| Success / warning / error / info **text** | `successFor` / `warningFor` / `errorFor` / `infoFor` | dark text versions | softened light versions |

Rules that never bend:

- **Fill ≠ text.** Bright fills take black text; white text only on Primary Dark family.
  Accent pink is fill-only, never text on a ground.
- **State is never colour alone** — correct/wrong always carry ✓/✗ + word, in every palette.
- **Contrast ≥4.5:1** for every text pairing, measured against canvas **and** surface
  (dark pairings re-measured in M2; enforced by `test/m2_design_system_test.dart` +
  `test/neobrutalist_tokens_test.dart`). Focus ring ≥3:1 (Primary Dark light / muted gold dark).
- **Brand paper exception:** splash/About sit on `AppColors.brandPaper` (the artwork's own
  cream). Profiles must not recolour it silently.
- Legacy teal/oat/pink constants were **deleted in M2** (verified 0 call sites in `lib/`).

### Dark mode (M2 change)

Was AMOLED true black + signal yellow + full-cream borders/shadows: contrast passed, feel
shouted, canvas and surface were indistinguishable. Now a warm-charcoal ladder
(canvas `#121110` < surface `#1B1916` < elevated `#24211D`), soft-cream ink, desaturated
accent/state hues, taupe offset shadows (`#CFC4B0`), muted-gold selected tab/switch/focus.
Carbon palette's neon acid dark accent softened `#DDEB4E → #C4CF7A`. Light mode is untouched.
Dialogs/sheets use the elevated step. Measured dark ratios (canvas/surface): ink 15.75/14.65,
muted 8.94/8.32, accent text 11.50/10.69, success 8.47/7.88, error 7.21/6.71, info 8.65/8.04,
warning 8.64/8.04; black on dark accent fill 8.55, on secondary fill 12.80.

## 2. Typography

Bundled fonts only, offline. Display/headlines **Anek Bangla 600/800**; body Latin
**Gelasio**, Bengali glyphs fall through per-glyph to the reader's picker family
(default Noto Sans Bengali; Lipishree/Kalpana/Atma/Noto Serif Bengali offered;
Hind Siliguri removed at Rudro's word — never re-add).

| Role | Token | Spec |
|---|---|---|
| Display | `AppType.displayRole` (= `display`) | Anek 800, 28/1.3 (hero sizes `displayXL/LKit/heading1` once per screen) |
| Headline | `AppType.headlineRole` | Anek 800, 22/1.35 |
| Title/section | `AppType.title` | Anek 600, 18/1.45 |
| Body | `AppType.bodyRole` | 16/1.7 — Bengali leading first |
| Body small / caption | `bodySmall` / `captionRole` | 14/1.6 · 13/1.5 |
| Metadata | `AppType.metadata` (= `meta`) | 12/1.4 — dates/sources/counts, never essential content alone |
| Label/kicker | `label` / `kicker` | 12 w700; letter-spacing only on Latin kicker |
| Numerical | `AppType.numerical` / `numeral` / `heroNumber` | Anek 800, 20 / 40 / 72 — one hero figure per screen |

Rules: no letter-spacing on Bengali (breaks conjuncts); no faux bold beyond bundled weights;
minimum running size 12; layouts adapt to text length (wrap/grow, no ellipsis on essential
content); font scaling composes (system × user × style), never replaces.

## 3. Spacing

4pt scale `AppSpacing`/`NeoSpacing` (same numbers; engine files use `NeoSpacing` to stay
decoupled from the widget layer): **4 · 8 · 12 · 16 · 20 · 24 · 32 · 48 · 64**, plus micro
`s2` (rule gaps) and optical half-steps `s6/s10/s14` for component-internal insets only.
Semantic aliases: `screen` 16, `sectionGap` 24 (M2: was 16, now matches `NeoSpacing`),
`blockGap` 16, `cardPadding` 16, `inlineGap` 8, `stackGap` 12.

M2 swept shared widgets + editor files: numeric `SizedBox` gaps / `EdgeInsets` /
`Wrap` spacing **128 → 1** (the donut-centre optical padding 18 in the approved mosaic).
Screen-level leaks (~241 gaps app-wide at M1) are M4.

## 4. Shape hierarchy

Not one radius for everything (`AppShapes` roles + shape engine `SurfaceRole`):

| Family | Shape | Role |
|---|---|---|
| Containers / blocks / infographic frames | square (0) | `AppShapes.container` / `.infographic` |
| Reading containers | square, subtle border | `AppShapes.readingContainer` |
| Buttons | 14 (md) in theme; square in `NirjasButton` sticker grammar | `AppShapes.button` |
| Inputs | 8 (sm) | `AppShapes.input` |
| Chips / small controls | pill (999) | `AppShapes.control` (= chip) |
| Dialogs | 14 | `AppShapes.dialog` |
| Bottom sheets | square | `AppShapes.sheet` |
| Navigation | square ruled bar | `AppShapes.navigation` |
| Dots/avatars | circle | `AppShapes.dot` |

Screens never write a radius; they ask for a role. User-chosen shapes (P1 `StyleSpec.shape`)
are the reader's explicit choice and may differ — that is customization, not drift.

## 5. Elevation, borders, shadow intent

Flat editorial surfaces, subtle borders and controlled hard shadows **coexist**; shadow is
opt-in (`NirjasElevation`, `NirjasBorderIntent` in `app_theme.dart`):

- `NirjasElevation.flat` — **default for content**. `raised` — the one interactive/emphasised
  block. `hero` — once per screen. Hard shadows only (2×2 / 3×3 / 5×5, no blur, ever);
  pressed state drops the shadow + 3px translate, 90ms.
- `NirjasBorderIntent.none/subtle/standard/emphasis` — 0 / 1.5px muted / 2px ink / 3px ink.
  Reading surfaces default to subtle; nested groups go subtle or none.

`NirjasBlock` is flat by default in M2 (was shadow+2px on every block — M1 "block spam").
Legacy `shadow: true` still raises exactly as before; `elevation:` is the new spelling;
`shadow: false` forces flat. `NirjasReadingBlock` defaults to subtle border.
Tappable blocks are real buttons: button semantics (+ label), keyboard focus/activation,
ink feedback, ≥48dp height. M4 decides per screen which blocks earn `raised`.

## 6. Components (one dialect)

The `Brutal*` duplicate dialect was merged into `Nirjas*` in M2 and
`lib/widgets/brutalist.dart` deleted:

| Was | Now | Notes |
|---|---|---|
| `BrutalBox` | `NirjasPressableBlock` | caller fill, raised by default (sticker identity), press translate, button semantics |
| `BrutalTag` | `NirjasRectTag` | square stamp (POS/difficulty); `NirjasTag` pill stays for category/state |
| `BrutalSectionLabel` | `NirjasSectionLabel` | label + rule; wraps at large scales instead of shrinking |
| `BrutalSquareButton` | `NirjasIconButton` (+ `shadow:` param) | flat in header bars, sticker shadow standalone |
| `BrutalColors/Borders` | semantic tokens / `AppShapes.hairlineWidth` | deleted |
| `brutalHeaderDate/brutalFullDate` | `editionHeaderDate/editionFullDate` (`data/strings.dart`) | |

Tag vs chip vs sticker: **tag** = display-only label; **chip** = selectable (48dp target
in M2, was 44; selected = sand fill + check + shadow, never colour alone);
**sticker** = tilted key-fact strip, ≤3 per screen. `NirjasStampMark` only for genuine
achievement moments. Buttons/icon buttons/chips/blocks all expose button semantics with
labels and tap actions. Compact density keeps 44dp buttons — that is the reader's explicit
density choice, documented, not an oversight.

## 7. Header grammar (single)

Three roles, no more (`lib/widgets/nirjas_header.dart`):

1. **`NirjasAppBar`** — pushed screens: ground background, flat, flat square icon buttons,
   Anek headline title, optional accent kicker, 2px newspaper rule beneath. Left-aligned,
   never centred, no elevation/shadow.
2. **`NirjasHeader`** — in-body tab/hub header (title, subtitle, kicker, trailing, optional
   rule). `HubHeader` now delegates to it.
3. **Masthead** — home only; the newspaper nameplate is a deliberate one-off sharing the
   rule/icon grammar, not a template.

M2 proof subset migrated: Remember style editor (app bar), hub headers (delegate).
Stock `AppBar` remains on other screens until M4; the style/section editors inside
`ui_engine` keep the themed `AppBar` because the engine must not import the widget layer —
M4 may inject a header builder from the host.

## 8. Iconography

One family (Material, outlined where a choice exists), one visual weight, size by role
(`AppIconSizes`: inline 16, small 18, control 20, standard 24, hero 34). Every icon must
communicate — action, state, or category. **No icon-per-label menus** (M1 P5): hub rows
get an icon only where it disambiguates; editorial index/ledger forms carry the rest (M4).

## 9. Motion

Purposeful only (`AppMotion`): press 90ms, expand/collapse 180ms ease-out, tier/reveal/
profile-switch cross-fade 150ms, page 360ms fade+rise, ticker 20s loop (the only loop).
Semantic aliases: `reveal`, `profileSwitch`, `preview`. Transform/opacity/height only —
nothing that fights scrolling or reading. Reduce-motion collapses every duration to zero
via `AppMotion.duration`. No parallax, no bounce, no decorative animation.

## 10. Editor grammar (inherited by M3 Profile Manager)

The style editor must not look like a dev tool (M1 P2):

- **Human labels in the reader's language** for every stored value — shape, size,
  decorative style, gradient direction, alignment, font weight, font family, sliders.
  Raw enum values (`box`, `compact`, `diagonalUp`) never reach the UI.
  `UiStyleEditorCopy.bengali()` is the Bengali-first copy; hosts pick by language.
- **Colours are named swatches grouped semantically** — theme colours (follow palette/
  theme) always visible vs more colours collapsed behind a toggle (named rows are tall;
  opens automatically when the current value is custom) — name under each swatch,
  ≥48dp target height, check mark + selected semantics. Swatch labels localized
  (`nirjasStyleSwatchesFor(lang)`).
- **Hex is advanced-only**: `#RRGGBB` field collapsed behind "Custom colour code
  (advanced)" / "নিজের রঙের কোড (উন্নত)", shown open only when the current value is a code.
- **Contrast guardrail**: an explicitly chosen text/background pair below 4.5:1 shows a
  warning in the reader's language. Warn, never forbid — it is the reader's design.
- Staged editing unchanged: live preview, Apply commits, Cancel restores exactly,
  undo/redo in session. Presentation replacement stays semantics-guarded by the host.

## 11. Do / don't

**Do:** typographic hierarchy first; divider/numbered editorial rows for lists; one
emphasised block per screen; data-true charts with source lines; Bengali news text,
English chrome (settings/feature names); honest empty states; sample content labelled.

**Don't (prohibited shortcuts):** card/block spam; nested containers; gradients/glass/
blobs/glow as decoration (user-chosen style gradients are the reader's choice, not ours);
dashboard metric squares and progress rings without real data; icon beside every label;
raw hex / raw radius / raw font size in screens; uppercase Bengali labels; neon on black;
fake statistics, achievements, or chart relationships. A shadow, radius, or chart is
welcome when it genuinely improves comprehension — the rationale must be sayable in
one sentence.

## 12. How M3 profiles reference tokens

Profiles store **references, not copies**, wherever the design system owns the value:

- Colour: `token:<name>` refs (`token:accent`, `token:surface`, …) resolve at render time
  against the active palette + brightness (`nirjasColorToken`), so a profile follows
  palette/theme changes. Hex refs are the reader's explicit custom colours and stay exact.
- Shape/size/decorative/direction: stored enum values (`box`, `compact`, …) — stable
  serialization; only their **labels** are localized (editor grammar above).
- Spacing/type/motion: components read `AppSpacing`/`AppType`/`AppMotion`; a profile
  retunes rhythm through style fields (padding/margin/fontScale) and theme overrides
  (palette, Bengali font, theme mode, density, font scale — M3 ownership decision),
  never by forking token values per screen.
- Elevation/border intent are component API, not profile data, until a screen registers
  nodes whose style exposes them; `StyleSpec.shadow/border` already covers user choice.
- The permanent default profile = this document's defaults (flat blocks, standard
  borders, charcoal dark, cream light). Editing forks; default never mutates.

## 13. M2 visual deltas vs approved baseline (honest list)

1. Every default `NirjasBlock` lost its hard shadow (flat); borders unchanged. Screens
   are quieter; emphasis returns per-block in M4 where hierarchy demands it.
2. `NirjasReadingBlock` border 2px ink → 1.5px muted.
3. Dark mode: charcoal ladder, soft-cream ink, desaturated accents, taupe shadows,
   gold tab/switch/focus, elevated dialogs/sheets. Light mode unchanged.
4. Chips 44 → 48dp tall; mosaic presentation chip 40 → 48dp; masthead edition switcher
   44 → 48dp. MetaPill icon 13 → 16.
5. `sectionGap` 16 → 24 (learning-module section rhythm breathes more).
6. Style editor: Bengali human labels, grouped named swatches (taller colour rows),
   hex collapsed, contrast warning; Remember editor header is the new editorial bar.
7. Component-gallery goldens regenerated (light/dark/XL) after eye-checking the diffs.

## 14. What M4 must still apply screen-by-screen

- Adopt `NirjasAppBar` on pushed screens; retire stock `AppBar` (63 uses).
- Per-screen elevation/border decisions (which block is `raised`, reading vs standard),
  hub de-dashboarding (practice/topics/profile/Me → contents-page/ledger, icons only
  where meaningful), knowledge-map index-first, mosaic tile text economy, story-detail
  section rhythm + unified headings.
- Screen-level token leaks (numeric gaps/insets, `NeoColors.` refs, icon sizes).
- State matrix (empty/loading/error) per screen; ellipsis/FittedBox audit at 2.0×;
  profile/settings Bengali copy rewrite; summary_levels alias removal.
