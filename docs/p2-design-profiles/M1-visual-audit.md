# Nirjas — Milestone 1: Repository + Full Visual Audit

**Date:** 2026-12-18 · **Baseline:** v1.5.1+2018 (`pubspec.yaml:4`, `com.nirjas.app`)
**Scope:** READ-ONLY audit. No app source modified. Backup verified present:
`~/workspace/nirjas-backups/pre-p2-master-2026-12-18/` (lib/, pubspec.yaml, AndroidManifest.xml).
**Spec read:** Master Directive Parts 1–4 + Part 13/Milestone 1 in full; Parts 5–12, 14–15 skimmed for P2 context.
**Method:** structural inspection of every file in `lib/screens/` + shell (`lib/main.dart`, 561 lines),
design foundations, `lib/widgets/` components, `lib/ui_engine/`; grep-sampled token/pattern counts;
visual grounding from test-rendered review packages `~/workspace/nirjas-visual-review-2026-12-18/`
(mosaic light/dark, classic cards) and `.../p1/` (style editor). Screenshots are test renders with real
data, **not** device verification. Large files sampled by structure (story_detail 4,888 lines).

**Inventory correction:** `lib/screens/` holds **35 files = 33 `*_screen.dart` + `hub_widgets.dart`
(207) + `learning_module_section.dart` (1,249)**. All 35 + shell audited below. Several files host
multiple screens (e.g. topics_world = 3, english = 2, vocabulary_lab = 3, confusable = 2), so the
true screen count is ~45 surfaces.

---

## 1. Executive verdict

Nirjas does **not** look like a generic AI template in the usual ways. The prohibited shortcuts are
largely absent by construction:

| Pattern | Evidence (screens+main, 28,456 lines) |
|---|---|
| Material `Card(` | **0** |
| `LinearGradient`/`RadialGradient` | **0** (only 2 in `ui_style.dart`, user-chosen style option) |
| Glassmorphism (`BackdropFilter`) | **0** |
| Decorative blobs / neon glow | none found; flat fills only |
| Raw hex `Color(0x…)` in screens | **0** — colour goes through `AppColors.*For(brightness)` (inkFor 298, secondaryFor 224, accentFor 38…) |
| `BorderRadius.circular(` in screens | **0** — shape via shape engine / `AppShapes` |
| `fontSize:` literals in screens | **2** — type via `AppType` (989 refs app-wide) |
| `AppSpacing.` refs app-wide | 1,463 |
| ALL-CAPS string literals | 33, mostly real acronyms (BGMEA, IBRD); few labels (WORDS ADDED, MEANING) |
| `toUpperCase()` | 4 in screens |

The identity is a deliberate **neobrutalist editorial** system (cream canvas, ink borders, hard offset
shadows, square corners, Anek Bangla display + Gelasio/Noto Sans Bengali body), transcribed from a
named Figma kit and documented with measured WCAG ratios in `widgets/app_theme.dart:1-72`. That is a
real, recognisable identity — **Keep** as the foundation.

The generic risk is different, and it is real:

1. **Block spam instead of card spam.** `NirjasBlock` (`widgets/nirjas_components.dart:78-118`)
   defaults to `shadow: true`, 2px ink border, square corners — every content unit becomes an equally
   loud bordered+shadowed box. Profile alone instantiates 14 blocks; exam_desk 10; confusable 6;
   quiz/revision/knowledge/story 6 each. When everything is emphasised, hierarchy flattens — the
   neobrutalist equivalent of dashboard card spam. Reading surfaces already have the antidote
   (`NirjasReadingBlock`, no shadow) but it is under-used outside story/quiz.
2. **One visual volume for every task.** Discovery (home), focus (quiz/exam), reference (exam desk,
   knowledge map) and settings (profile) all use the same block+tag+chip grammar at the same density.
   Directive Part 3 §7 (consistency without monotony) is the main M2/M4 work, not de-genericising.
3. **Dashboard-metric drift in hubs.** Profile "four stamped squares" stats row, `_ProgressHub`
   readiness card, home mission steps, vocabulary "garden" — real data, honestly labelled, but the
   *composition* (stat squares + progress bars + stamp marks) is the closest thing to generic
   dashboard aesthetics. Keep the data, refine the composition toward editorial ledger/index forms.
4. **Icon-per-label in hubs.** practice_screen references 20 `Icons.` for a menu; topics_world 25;
   profile 18; word_detail 13. Icons are a consistent Material outlined family (good), sizes cluster
   16/18/20/24 (no icon-size token), but hub rows pair an icon with every label regardless of meaning.
5. **Editor surfaces look like dev tools.** P1 style editor screenshot: raw English enum labels
   (`box/tag/small/medium/soft/round/leaf/cut/circle/brutal`, `compact/regular/large/full`) inside a
   Bengali UI, a generic 21-swatch grid, literal `#RRGGBB` field. Functionally complete; visually it
   breaks the product illusion. Highest-value polish target for M4 because P2's Profile Manager will
   inherit this grammar.
6. **Mosaic tiles are text-heavy and self-duplicating** (screenshot-grounded): question + poster
   figure + full source sentence + a truncated repeat of the same sentence + "ট্যাপ করে লুকান" on every
   tile. Tiles run very tall; the corner-triangle motif is decorative. Classic cards are the opposite:
   sparse, uneven white space. Mosaic stays default (approved); refine tile text economy.
7. **Dark mode is AMOLED-black + saturated accents.** Screenshot: yellow borders/shadows, neon-green
   poster figures on true black. Contrast passes (documented), but the *feel* is high-voltage rather
   than "dark professional". Accent harmony work in P1 helped Remember; app-wide dark still shouts.

**Classification totals (35 files): Keep 9 · Refine 24 · Replace 1 · Remove 1** (shell: Refine;
"Keep + Refine" files counted under Refine). No screen needs wholesale replacement; the one
file-level Replace is the knowledge-map canvas composition (style-editor grammar is a component-level
Replace, §3).

---

## 2. Design-token consistency (M2 input)

Foundations: `design/shape_style.dart` (433), `design/theme_palettes.dart` (434, 9 palettes:
neobrutalist, acid-study, ink-cobalt, rose-pistachio, clay-slate, blueprint, marker-red,
violet-press, carbon), `design/app_fonts.dart` (78), `design/neobrutalist_tokens.dart` (627),
`widgets/app_theme.dart` (2,077: AppColors/AppSpacing/AppRadii/AppShadows/ShapeRole/AppShapes/
AppMotion/AppFocus/AppType), `widgets/nirjas_components.dart` (2,586), `widgets/brutalist.dart` (378).

Strengths: semantic `*For(brightness)` colour accessors; spacing scale 4/8/12/16/20/24/32/48 +
screen/sectionGap/cardPadding; radii deliberately few (0/8/14/999); one stroke weight (2px, 3px
focus); hard shadows 2/3/5 no blur; motion tokens (press 90ms, expand 180ms, page 360ms, ticker 20s,
reduce-motion → instant); measured contrast table; accent-as-fill vs accent-as-text separation;
dark category fills deepened so cream text passes. **Keep all.**

Bypasses / drift (grep-sampled, app-wide excluding `.bak`):

- `EdgeInsets` ≈368 constructions; ~262 use `AppSpacing`, **~105 pure-numeric** (16/12/8 literals).
- `SizedBox(height/width: N)` numeric: **241** (12×48, 4×34, 8×33, 6×32, 16×24, 2×20, 10×19, 14×13…)
  — 6/10/14/2 are off-scale; spacing discipline leaks through gaps, not padding.
- `NeoColors.` referenced 50× outside design/app_theme — screens reaching past the semantic layer.
- Legacy deprecated palette (teal/oat/pink in app_theme) now has **0 call sites** — safe to delete in M2.
- Two parallel component dialects: `Nirjas*` (main) vs `Brutal*` (`brutalist.dart`: BrutalBox/Tag/
  SectionLabel/SquareButton, used mainly word_detail 7× section labels + main). Same look, two APIs —
  merge into one in M2; `BrutalColors` has 1 ref.
- `fontSize` literals app-wide 68, concentrated in app_theme (50, legitimate token definitions) and
  neobrutalist_tokens (14); screens clean.
- Icon sizes untokenised (14–34, five common values). No elevation token beyond shadow sizes; no
  z-index/layer token (fine). Density exists (`NirjasDensityScope`, compact) — good P2 hook.
- `.bak-*` files litter lib/ (≈40) — not compiled, but they pollute audits/search; archive outside lib/ in M2 housekeeping (not visual, noted only).

Typography: display Anek Bangla 600/800; body Gelasio (Latin) with per-glyph Bengali fallback to
picker family (default Noto Sans Bengali; Lipishree/Kalpana/Atma/Noto Serif Bengali offered; Hind
Siliguri removed per Rudro). Body 16/1.7, compact 15/1.7 — generous Bengali leading, correct priority.
Risks: (a) Gelasio serif Latin beside Bengali sans in mixed lines (word detail, exam desk) can look
like two documents; needs screenshot QA per screen in M5, not a token change. (b) `AppType` aliases
(display=displayL, headline=displayM, title=section) invite drift. (c) Overline/label styles +
uppercase English labels in a Bengali-first UI — keep labels sentence-case Bengali or English per
chrome rule (news Bengali, chrome English).

Dark mode: true-black ground/surface in **every** palette; only accent varies per palette
(`darkAccent`/`darkTextAccent`); cream offset shadows replace black. Coherent and documented, but
palette choice barely changes dark feel — P2 profiles that promise "Dark Professional" vs "Newspaper"
cannot deliver that through palette alone; profile must carry dark-surface tokens too (see §6).

Accessibility by inspection: touch targets mostly ≥48 (bottom nav minHeight 48 + Semantics
button/selected; 7× minHeight:48, one 44, one 40 — find/fix those two); `Semantics(` 17 in screens +
19 in widgets, `tooltip:` 20, `semanticLabel` 5 — thin for ~45 surfaces; `NirjasBlock.onTap` uses bare
`GestureDetector` (no button semantics, no ripple/focus) — every tappable block inherits this;
font scaling handled centrally in main (textScaler clamp 0.5–3.0 × user fontScale) and mosaic verified
at 1.3/2.0 in review package; `FittedBox(scaleDown)` 20× (nav labels, stat values) silently shrinks
text at large scales instead of wrapping — acceptable for labels, wrong for content; ellipsis 45× /
maxLines 52× needs per-screen check against adaptive-layout rule (no ellipsis on essential content).
Contrast: documented ≥4.5:1 for shipping pairings; user-chosen P1 colours/gradients can break it —
style editor needs contrast guardrails in M3/M4 (warn, don't forbid).

States: `NirjasEmptyState`/`NirjasErrorState` exist and are used (bcs, flashcard, hardest, home,
revision×2, vocabulary×3); loading is mostly absent by design (offline bundled data; only 4
CircularProgress in screens: splash, quiz, exam_desk, story) — honest, but edition-download and
search have no designed loading/error surface. Dialogs: 1 `showDialog` in screens (story share
preview) + editor; bottom sheets 4 (home, knowledge, story×2) + 3 in widgets. SnackBars 6. State
design is adequate, not systematic — M4 should add a state matrix per screen rather than new widgets.

Navigation: 5-tab shell (Read/Practice/Exam/Me/Words) via `IndexedStack` (scroll preserved),
custom `NirjasBottomNav` (outlined icons, sand fill + 2px border on active, labels Bengali/English by
UI lang). Pushed full-screen routes cover nav during quiz/flashcard (correct focus behaviour).
AppBar appears 63× across screens (many states per file) — title/back/action grammar is consistent
but plain Material AppBar inside a neobrutalist system is the most "stock Flutter" surface left;
a shared editorial app-bar component is an M2 candidate. No drawer. Deep-linking: none (fine offline).

---

## 3. Component inventory — Keep / Refine / Replace / Remove

| Component (file) | Verdict | Rationale |
|---|---|---|
| Shape engine `design/shape_style.dart`, ShapeRole/AppShapes | **Keep** | Approved foundation; role-based radius/border/shadow; P2 style hook |
| 9 palettes `design/theme_palettes.dart` | **Keep** | Approved; add dark-surface variance for P2 (see §6) |
| AppType/AppFonts (Anek+Gelasio+Bengali picker) | **Keep** | Bengali-first, lawful fonts, per-glyph fallback |
| Remember Mosaic `widgets/remember_mosaic.dart` (1,497) | **Keep + Refine** | Approved default; 8 tile kinds, % semantics, 27 Semantics (best in app). Refine: dedupe explanation text, drop corner motif or make it semantic, cap tile height economy |
| Classic Cards `remember_fact_cards.dart` (457) | **Keep + Refine** | Approved alternative; refine sparse/uneven tile fill |
| `NirjasBlock` / `NirjasReadingBlock` | **Refine** | Default shadow→opt-in; add semantics/focus/ripple to onTap; reading block becomes default for text |
| NirjasButton/IconButton/Tag/Chip/Sticker/TierSwitch | **Keep + Refine** | Coherent; chip/tag/sticker overlap — document when each is used |
| NirjasAccordion(+Group) | **Keep** | Workhorse for hubs/story; custom render objects are risk but tested |
| NirjasBottomNav / SearchField / AnswerOption / ExplanationBlock / ProgressBar / MissionSteps / Toast / DialogContent / Empty/ErrorState / Ticker / Density | **Keep** (ProgressBar/MissionSteps: Refine composition, §1.3) | Complete, consistent kit; ticker is distinctive newspaper identity |
| NirjasStampMark | **Refine** | Charming but dashboard-adjacent; restrict to genuine achievement moments |
| `Brutal*` (`brutalist.dart`, 378) | **Replace** (merge into Nirjas*) | Duplicate dialect; one API for P2 styling |
| StoryCard/TopStoryHero/NumberedStoryRow `story_card.dart` (380) | **Keep** | Divider rows + numbered rows = real editorial grammar; hero strong |
| WordCard/PhraseCard/rows `word_card.dart` (939) | **Keep + Refine** | Growth-plant painter is distinctive; check it never implies fake progress |
| Masthead/PaperRule `masthead.dart` (164) | **Keep** | Newspaper identity anchor |
| Hub widgets (SampleBadge/FilterChips/HubHeader) | **Refine** | SampleBadge honesty is good; unify header with editorial app-bar |
| Knowledge-map canvas/painters (in knowledge_data_screen) | **Replace composition** | Centre+branch chips + painted edges reads generic mind-map; list view already exists — make editorial index primary |
| Style editor controls `ui_style_editor.dart` (867) + `remember_style_editor.dart` (252) | **Replace grammar** | English enum chips, swatch grid, raw hex — needs Bengali labels, named presets, contrast feedback; P2 manager inherits this |
| Section editor `ui_section_editor.dart` (403) | **Refine** | Functional reorder/hide; preview is sample-only, needs real-data preview for P2 |
| Banner art `design/banner_art.dart` (361) | **Keep** | Typographic fallback when no og:image; no decorative stock |
| Legacy deprecated colours in app_theme | **Remove** | 0 call sites verified |
| `.bak-*` files under lib/ | **Remove from lib/** | Audit/search pollution (housekeeping) |

---

## 4. Screen-by-screen audit (35 files + shell)

Legend — Class: **K**eep / **R**efine / **Re**place / **Rm** Remove. "States" = empty/loading/error
as inspected. All screens: light/dark via `*For(brightness)` + palette unless noted; type via AppType
unless noted; navigation = pushed route from hub/tab unless noted.

### Shell — `main.dart` (561) — **Refine**
Purpose: boot (splash→onboarding→goal→shell), 5-tab IndexedStack, Me hub (`_ProgressHub` in-file).
Layout: SafeArea + floating bordered bottom nav; Me = stat squares + readiness card + hub rows.
Components: NirjasBottomNav/Block, BrutalSquareButton (dialect leak). Generic findings: stat-square
dashboard row; readiness card composition. Hierarchy: nav excellent (semantics, 48dp, grows at XL);
Me hub mixes stats/settings entry. States: boot error→splash retry (good). M4: editorial ledger for
Me stats; move `_ProgressHub` to screens/ for P2 screen registry completeness.

### 1. `splash_screen.dart` (126) — **Keep**
Typographic wordmark cover (black sticker on sand), no poster/gradient; loading + error/retry states
designed. Distinctive, honest. Minor: brandPaper cream is artwork-matching, exempt from palette —
document as brand exception in P2 (profiles must not recolour it silently).

### 2. `onboarding_screen.dart` (453) — **Refine**
Language → goal pick, big selectable blocks, step dots. Clear, low-density, good first-run. Findings:
option blocks = same block grammar as everywhere (acceptable here — choice needs affordance);
check Bengali chrome wording against natural-Bangladeshi rule. No empty/error needed.

### 3. `home_screen.dart` (1,482) — **Keep + Refine**
Renderer-driven sections masthead→notices→ticker→hero→mission→story_list→explore (default profile).
Editorial discovery done right: masthead, ticker, hero, numbered/divider story rows. Findings:
mission block + streak tag = mild dashboard; notices/announcement/update banners can stack three
loud blocks above hero; empty state exists. P2: already profile-driven — reference implementation.

### 4. `story_detail_screen.dart` (4,888) — **Refine** (highest M4 effort)
Layered reading: banner (image/typographic), meta line, stickers (statements), summary tiers,
Remember mosaic/classic, learning module, DNA/connections/deep disclosures, capsule MCQs, cloze,
shadowing, share preview dialog, related stories. Strengths: question-first cards, tap-to-reveal,
source/evidence lines, honest absence handling. Findings: sheer section count = accordion/block
monotony over a very long scroll; `_BarChart` + badges + chips compete; 106 `Colors.` refs (all
semantic accessors, but density signals local styling decisions); 2 Hero, 2 bottom sheets, 1 dialog.
Hierarchy within sections good; across sections flat. M4: section rhythm (reading block default,
shadow only for interactive), typographic section openers, sticky tier switch. Do not split file as
part of visual work (risk); extract only if P4 registers story sections in engine.

### 5. `learning_module_section.dart` (1,249) — **Refine**
11-section learning module inside story detail. Block/answer/explanation components reused well.
Findings: heading/label duplication with story_detail's own `_LabelHeading/_SectionHeading` (two
heading systems on one screen); marker/dot/bullet micro-grammar is bespoke. Unify headings in M2.

### 6. `all_news_screen.dart` (226) — **Keep**
Category chips + divider story rows, accordion grouping. Textbook editorial list; no card spam.
Empty state present. Model for other list screens.

### 7. `current_affairs_screen.dart` (304) — **Keep**
Date-collapsed edition rows with counts, expand to stories. Distinctive archive grammar, honest
counts. Minor: expansion affordance discoverability.

### 8. `editorial_screen.dart` (121) — **Keep**
Honest empty state when no opinion content exists — exemplary no-fake-content behaviour. Keep as
pattern reference.

### 9. `newspaper_opinion_screen.dart` (311) — **Refine**
Editorial list + per-paper viewpoint tabs + comparison footer. Findings: tabs+chips+blocks triple
filter grammar; sample badge usage check. Simplify to one filter row.

### 10. `topics_world_screen.dart` (742) — **Refine**
Bangladesh Topics + World Explorer + Explore hub in one file. 25 icon refs — icon-per-topic menu
feel; 11 dividers (good). Findings: hub rows generic; three surfaces, one file complicates P2
registration. Editorial index treatment (numbered rows, no icons) fits topics.

### 11. `search_screen.dart` (430) — **Keep + Refine**
Custom search field, recent-search chips (max 8, persisted), grouped story/word results, show-more
rows. Findings: suggestion chips + filter chips overlap; no designed loading (instant local search —
fine) but no-results state should match EmptyState component.

### 12. `library_screen.dart` (416) — **Keep + Refine**
Saved stories/words, mistakes, history; divider rows. Honest, quiet. Findings: four lists, one
grammar — add typographic differentiation (words vs stories); verdict colours already fixed (§11).

### 13. `practice_screen.dart` (583) — **Refine**
Practice hub + Saved hub: daily-challenge block + 3 exclusive accordions of hub rows. 20 icon refs —
the clearest icon-per-label menu in the app. Findings: accordion-of-menus hides depth; challenge
block dashboard-adjacent. M4: editorial contents-page treatment, icons only where they disambiguate.

### 14. `quiz_screen.dart` (1,349) — **Keep + Refine**
Edition quiz + modes, one question at a time, answer options, confidence summary, weak-topics
report, review. Focus behaviour correct (covers nav). Findings: result view = metric cards +
confidence counts (real data; composition generic); answer dots. Refine results into editorial
report; keep runner untouched functionally.

### 15. `bcs_challenge_screen.dart` (747) — **Keep + Refine**
Challenge runner on real 25 MCQs, timer display (UI-only, honestly so), case-challenge runner,
empty state. Findings: intro screen block stack; timer prominence vs exam realism. Minor.

### 16. `flashcard_screen.dart` (477) — **Keep**
3D flip deck, front headword/pronunciation, back Bengali meaning; progress bar, stamp mark, empty
state. Single-purpose, tactile, distinctive. Check flip respects reduce-motion.

### 17. `revision_deck_screen.dart` (989) — **Refine**
Due words / free recall / mistake bank tabs; 13 buttons, 6 blocks, 2 empty states, progress bars.
Findings: tab+block+button density high; three sub-flows share one loud grammar. Differentiate
recall (quiet, reading) from mistake bank (ledger).

### 18. `vocabulary_lab_screen.dart` (1,218) — **Refine**
Words tab root: word of day, BCS/Bank/All tabs, word rows, flashcards/drills entries, Word Garden
review, Context Recall (3 surfaces, 8 scaffolds). Findings: stage squares + garden metaphor =
dashboard/gamification drift risk (verify every visual maps to real progress); hub+list+drill in one
file. Keep word rows; refine garden/stage composition.

### 19. `english_screen.dart` (783) — **Refine**
Date-first word/phrase/revision lists + edition-words page. Findings: bespoke `_TokenIconButton`,
row grammars duplicate word_card rows; 28 colour refs. Reuse CollapsedWordRow/PhraseCard.

### 20. `word_detail_screen.dart` (1,309) — **Keep + Refine**
Mockup-governed: position app-bar, POS line, meaning, examples, exam info, pronunciation waveform
(painter), phrase detail page. Findings: Brutal dialect (7 section labels, 3 square buttons) vs
Nirjas elsewhere; waveform decorative if not real audio data — verify or remove; ALL-CAPS labels
(MEANING etc.) ×3 toUpperCase. Strong screen; dialect merge fixes most.

### 21. `confusable_pairs_screen.dart` (656) — **Refine**
Pairs drill + Twin Compare + pair detail. 6 blocks, semantics present (2). Findings: twin-row
comparison could be typographic (two-column ledger) instead of paired blocks.

### 22. `fake_or_real_screen.dart` (331) — **Keep**
One claim a day, true/false verdict. Minimal, focused, honest. Model single-task screen.

### 23. `hardest_week_screen.dart` (182) — **Keep**
Honest personal hardest list (no fake social stats), empty state. Exemplary §5 compliance.

### 24. `written_practice_screen.dart` (536) — **Keep + Refine**
Prompt + outline, text box, 0/300 word count, local save, rubric rows, snackbars, semantics (3).
Findings: rubric rows block-ified; writing surface should be quietest in app (reading block, no shadow).

### 25. `exam_desk_screen.dart` (1,335) — **Refine**
Exam tab: pathways, syllabus weights, bank profiles, notices, past-paper bank, Living Facts.
10 blocks, 5 chips, 4 tags, 2 progress bars, semantics 7 (good). Findings: densest reference screen;
syllabus-weight bars must stay data-true (they are, per weights file); block/chip/tag triple grammar
flattens reference hierarchy. Editorial reference treatment: tables/ledgers, fewer boxes.

### 26. `knowledge_data_screen.dart` (1,639) — **Replace (composition)**
Knowledge Map: centre chip + 5–7 branch chips + painted edges + node bottom sheet + list view.
Findings: radial mind-map is the most generic-visualisation surface in the app; painted edges carry
little information; sample badges ×3. List/index view already exists — promote it, demote canvas to
optional overview or remove. Data honesty fine; composition is the issue.

### 27. `event_timeline_screen.dart` (1,443) — **Refine**
Timeline hub + event timeline: date rail, event cards, comparison panel, expandable text, deep links.
Findings: date-rail idea is editorial and good; event cards block-ified; 32 colour refs. Ledger/rail
with divider rows would strengthen identity.

### 28. `concept_chain_screen.dart` (86) — **Keep**
Thin full-screen wrapper over concept_chain_section widget (808). Vertical flow, no decoration.
Audit note: real surface lives in widgets/ — P2 registry must include widget-hosted screens.

### 29. `memory_palace_screen.dart` (608) — **Refine**
Palace cards, path painter, walk page, spot rows, recall card. Findings: path painter decorative
risk; palace metaphor needs typographic wayfinding more than illustration. Verify painter encodes
real progress or simplify.

### 30. `signal_board_screen.dart` (349) — **Refine**
Trends board behind Read; 5 tags, story link rows. Findings: tag-heavy; "board" framing invites
dashboard reading — ensure every signal is real edition data with source line.

### 31. `research_sources_screen.dart` (236) — **Keep + Refine**
Search + section chips + trusted-sources list from real `sources`, external links. Quiet reference
screen. Minor: chip row + search duplication with search_screen grammar — unify.

### 32. `explanation_screen.dart` (162) — **Keep**
Standalone answer+explanation, honest degradation without learning module. Quiet, correct.

### 33. `summary_levels_screen.dart` (55) — **Remove**
Folded into layered reading by decision (2026-11-26); alias of story detail. Remove file/route alias
in M4 housekeeping so P2 screen registry has no phantom screen. (Functionality already lives in story detail.)

### 34. `profile_screen.dart` (1,867) — **Refine** (P2-critical)
Me/settings: stats squares, streak card, download card, knowledge garden, settings card (language,
theme, palette row, font row, density, font scale…), 14 blocks, 8 chips, 14 dividers, 66 colour refs.
Findings: settings-as-blocks; palette/font pickers are P2 profile antecedents but visually chip-rows;
garden/streak dashboard drift; Bengali settings wording already flagged by Rudro as poor — M4 must
fix copy with native phrasing, not just layout. This screen becomes Profile Manager's neighbour —
redesign together in M3/M4.

### 35. `hub_widgets.dart` (207) — **Refine**
SampleBadge/SampleNote/FilterChips/HubHeader shared helpers. Honest sample labelling is a strength.
Findings: HubHeader vs AppBar vs Masthead = three header grammars; unify in M2.

**Counts (35 files): Keep 9** (splash, all_news, current_affairs, editorial, flashcard, fake_or_real,
hardest_week, concept_chain, explanation) · **Refine 24** (incl. all "Keep + Refine") ·
**Replace 1** (knowledge_data composition) · **Remove 1** (summary_levels). Shell: Refine.

---

## 5. Prioritised improvement list (M2/M4)

| # | Change | Where | Effort | Risk |
|---|---|---|---|---|
| P1 | `NirjasBlock`: shadow opt-in, semantics/focus on tap; reading block default for text | nirjas_components + call sites | M | Low — visual diff broad, screenshot QA |
| P2 | Style-editor grammar: Bengali labels, named presets, contrast warning, no raw enum/hex-first UI | ui_style_editor, remember_style_editor | M | Low — P2 manager depends on it |
| P3 | Merge Brutal* into Nirjas*; delete legacy colours; archive `.bak` out of lib/ | brutalist.dart, word_detail, app_theme | S–M | Low |
| P4 | Editorial app-bar + single header grammar (AppBar/HubHeader/Masthead roles defined) | new component + screens | M | Medium — touches every screen |
| P5 | Hub de-dashboarding: practice/topics/profile/Me stats → contents-page/ledger; icons only when disambiguating | practice, topics_world, profile, main | M | Low |
| P6 | Knowledge map: index-first, canvas demoted/removed | knowledge_data_screen | M | Low (list exists) |
| P7 | Mosaic tile text economy (no duplicated sentence, motif semantic or gone); classic tile fill | remember_mosaic, remember_fact_cards | S–M | Low — approved look preserved |
| P8 | Story-detail section rhythm: typographic openers, shadow only interactive, unify headings with learning module | story_detail, learning_module_section | L | Medium — 4,888-line file, sample-verify |
| P9 | Token leak cleanup: 241 numeric SizedBox gaps, ~105 numeric EdgeInsets, 50 NeoColors refs, icon-size token | app-wide sweep | M | Low — mechanical, golden-diff |
| P10 | Dark-mode feel: per-palette dark surface/accent harmony beyond Remember; reduce neon saturation | theme_palettes, app_theme | M | Medium — contrast re-measure required |
| P11 | State matrix: designed empty/loading/error per screen using existing components | all screens | M | Low |
| P12 | A11y pass: tappable-block semantics, 40/44dp targets, ellipsis audit, FittedBox content audit | components + screens | M | Low |
| P13 | Profile/settings Bengali copy rewrite (native phrasing) with layout | profile_screen | S | Low — needs Rudro eye |
| P14 | Remove summary_levels alias; move _ProgressHub into screens/ | summary_levels, main | S | Low |

Explicitly **not** recommended: new gradients/glass/illustration system, rounded-card conversion,
icon family change, font change, mosaic replacement, per-screen bespoke themes. The identity is
already distinctive; M2/M4 is hierarchy, rhythm and restraint.

---

## 6. P2 architecture readiness

**Verdict: ready to build on — the seams are the right ones. P2 is an extension, not a rewrite.**
What exists (`lib/ui_engine/`, ~3,348 lines):

- Schema v2 (`ui_node.dart:418`, `kUiSchemaVersion=2`): `UiProfile{profileId,name,screens,themeOverrides,nav}`,
  node tree with stable ids, props, style map, data/action bindings, visibility; limits
  (500 nodes/depth 12/string 512); parse never throws; fatal vs repaired issues; v1→v2 style validation.
- `StyleSpec` (`ui_style.dart:686`): typed, validated — colours/gradient, font, shape/radius, border,
  shadow, padding/margin/spacing, width/size preset, opacity, decorative, chart. Invalid fields drop
  with warnings. Raw map persisted for lossless round-trip.
- Registries (`ui_registry.dart:186`): component/action/data-binding allowlists; config can only
  compose registered types. Renderer (`ui_renderer.dart:330`) recursive, unknown types handled.
- Controller (`ui_profile_controller.dart:382`): ChangeNotifier, undo/redo (50 snapshots), staged
  editing (live preview, Apply commits one undo entry, Cancel restores exact snapshot), reset
  screen/profile, import seam `applyProfileJson`, missing-default merge on load.
- Persistence: single file `ui_profiles/active_profile.json` in app documents, atomic temp+rename
  write, SharedPreferences pointer `ui_engine_active_profile` (currently just `'custom'`).
- Coverage: only **home + remember** screens in default profile; home sections registered in
  home_screen, remember tiles/presentation in remember_mosaic. Editors: section editor + style editor.

**What must change for P2 (M3):**

1. **Storage:** `UiProfileStore` is single-document (`read/write/clear`). Needs multi-profile store:
   directory of `<profileId>.json` + index/manifest (id, name, description, created/modified,
   schema/format version, isDefault) + active-id pointer (pointer key exists; value must become the
   real id). Keep atomic writes; add per-profile files so one corrupt profile can't kill others.
2. **Model:** `UiProfile` lacks description, timestamps, format version, integrity field. Add as
   optional fields with defaults so v2 files parse unchanged; bump format version separately from
   schema version. `copyWith` must carry new fields (currently drops nothing, but themeOverrides/nav
   are carried — verify on every new field).
3. **The profile must capture appearance that currently lives outside the engine** — this is the
   biggest gap. Palette (`colorTheme`), Bengali font (`banglaFont`), theme mode, font scale and
   compact density live in `AppState` + SharedPreferences (`state/app_state.dart:503-542,709-765`),
   applied via mutable globals (`activePalette`, `AppFonts`). A P2 profile that doesn't snapshot
   these is not "a complete application appearance" (Directive Part 5). Design decision for M3:
   store them in `themeOverrides` (reserved for exactly this) and apply through AppState setters on
   activation; editing palette/font while a profile is active must write back to that profile or
   fork — define explicitly, or profiles will silently diverge from what the user sees.
4. **Default protection:** first edit renames default→`custom` in-place (`_apply`). For P2, default
   must be immutable and permanent; first edit forks a new profile. `reset()` clears storage —
   becomes "activate default", never delete.
5. **Import/export:** `applyProfileJson` validates structure; still needed — file picker, share
   sheet, export serialisation (strip nothing personal — profile contains none by construction;
   assert it), import preview + explicit confirm, unknown component/action handling policy
   (currently kept + renderer-handled — for import, warn-list them), size caps before parse,
   semantic rules (presentation replacement guard exists in P1 — reuse), integrity checksum optional.
   No new dependency decision yet: check pubspec for existing share/file-picker capability before adding.
6. **Manager UI:** gallery/create/duplicate/rename/delete/preview — new screen; previews should be
   real rendered thumbnails (home+remember at minimum) not fake mockups. Inherits style-editor
   grammar → P2 in §5 first.
7. **Migration:** existing `active_profile.json` → becomes a named profile ("Custom" / migrated)
   + active pointer; AppState palette/font/density snapshot folded into it; backup copy before
   migration; rollback = keep old file untouched until new store verified. Test against a copy of
   real current config.
8. **Coverage honesty:** only home+remember are engine-rendered; other 33 files follow tokens but
   are not profile-composable. P2 profiles therefore control: home layout/styles, Remember
   presentation/styles, palette, font, theme, density, font scale. Directive Part 4 §9/M4 applies
   the design system app-wide but does not require registering every screen — M4 should register
   section-level nodes only where customisation is meaningful (profile/settings, practice hub),
   not force all screens through the renderer. State this scope plainly in M3 docs so "complete
   appearance" isn't oversold.
9. **Isolation:** profile JSON contains no learning data by construction; AppState learning keys are
   separate prefs — switching profiles must only call appearance setters. Add a regression test
   asserting bookmarks/progress untouched across switch (Directive Part 5).
10. **P3 compatibility:** node tree already supports hierarchy/order/visibility/width presets;
    keep serialisation stable; no absolute positioning. Duplicate/insert operations are controller
    additions, not schema changes.

**Blockers:** none for M2. For M3, two decisions needed before coding: (a) palette/font/density
ownership (profile vs global setting) per §6.3; (b) file-picker/share dependency (free-only, APK
<30MB). Neither blocks M2 design-system work.

---

## 7. Evidence index

- Line counts: screens+main 28,456; story_detail 4,888; profile 1,867; knowledge_data 1,639;
  home 1,482; nirjas_components 2,586; app_theme 2,077; remember_mosaic 1,497; ui_engine ≈3,348.
- Pattern counts in §1/§2 from grep sampling over `lib/**/*.dart` excluding `.bak*`, 2026-12-18.
- Screenshots inspected: `nirjas-visual-review-2026-12-18/01-mosaic-light.png`, `02-mosaic-dark.png`,
  `08a-classic-cards.png`, `p1/07-style-editor.png` (test-rendered, real data — not device proof).
- No app source modified; only this report written.
