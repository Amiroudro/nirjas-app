# Nirjas Phase 7 IA Audit (shadow, read-only)

App: `~/workspace/sarangsho-plus/app` v1.7.2+2023 (`pubspec.yaml:5`). 132 Dart files,
81,531 LOC, 38 files in `lib/screens/` (~47 screen/hub classes). Bundled data audited:
50 editions (`assets/editions/data-2026-11-01…12-20.json` + 50 `bn-` overlays), 747 stories.
Spec: Master Prompt Phase 7 (Today / Drill / Review / Library / Progress / Settings;
story-lesson checklist; offline, Bengali, text size, targets, screen reader, predictable
nav, user reminders). No code changed. All citations `file:line` in the app tree unless noted.

## Verdict in one paragraph

The app is content-rich and mechanically strong (SRS queue, mastery math, evidence drawer,
offline bundle, accessible shared components) but its IA is organised by *feature inventory*,
not by the Phase 7 learner loop. The six target areas map onto 5 tabs as: Today≈Read,
Drill+Review≈Practice (19 destinations in 3 accordions), Library≈buried (Saved in Me +
Search in Explore), Progress≈split across Me/Exam/Profile, Settings≈bottom of a long
Profile scroll. The three highest-severity gaps are all "exists in code, invisible in IA":
(1) due-review count and next-best-action never appear on Today; (2) syllabus-node mastery
is impossible — 0/747 stories carry `syllabus_topic`, the 30+30-node taxonomy is consumed
nowhere, and mastery can only ever populate 3 of 10 subjects; (3) low-data mode and
notification control are dead/unreachable — `setLowData` has zero callers, so banner images
always load. The 15-minute loop is *possible* via the mission card but has no session glue:
each step dumps the learner into a full surface (25-MCQ quiz for a 5-question mission step)
and returns them to a menu, not to the next step.

## 1. Current structure mapped to target

Shell: 5 tabs, `IndexedStack`, labels Read / Practice / Exam / Me / Words
(`lib/main.dart:238-285`, pages at :254-260). Tab order puts Words last, after Me.

| Target area | Current home | Fit |
|---|---|---|
| Today | Read tab = `HomeScreen` (`lib/screens/home_screen.dart:312` lines; layout from UI-engine default profile) | Partial — see §2 |
| Drill | Practice tab, "Check yourself" + "Connect" groups | Partial — §3 |
| Review | Practice tab, "Remember" group → `RevisionDeckScreen` (pushed route, not a tab) | Partial — §4 |
| Library | No tab. Saved = Me → Library (4 saved/history tabs); Search = Read → Explore (below story list) → Search | Weak — §5 |
| Progress | Me tab (stats + readiness %) + Exam tab (syllabus coverage map) + Profile (per-topic readiness, next step) | Split 3 ways — §6 |
| Settings | Me → Profile (pushed, 1,798-line screen; settings card ~1/4 down, goal chips near bottom) | Buried — §7 |

Screen inventory by tab (default profile, `lib/ui_engine/default_profile.dart`):

- **Read** (7 sections, :125-176): masthead, notices, ticker, hero carousel, mission,
  story list (5 + show-more), Explore entry. Explore hub (`topics_world_screen.dart:516`)
  pushes 12+ screens: All News, Current Affairs, Editorial, Opinion, Bangladesh Topics,
  World Explorer, Research Sources, Timeline Hub, Vocabulary Lab, Search, Concept Chain,
  Memory Palace, Twin Compare, Stamp Book, Knowledge Map.
- **Practice** (:206-280): daily-challenge card + 3 accordion groups, 19 items —
  Remember (forecast, flashcards, word garden, memory palace, revision, today's review,
  English), Check yourself (quiz, true/false, look-alike pairs, practice quiz, BCS/Bank
  challenge, case challenge, recall-from-context, written practice, mistake bank,
  hardest), Connect (timeline, concept chain, twin compare). Catalogue:
  `lib/screens/practice_destinations.dart:60-296`.
- **Exam** (:281-296): track selector, about, pathway, weights, bank profiles, notices,
  past papers, syllabus map, living facts, exam echo (`exam_desk_screen.dart`, 1,471 lines).
- **Me** (:369-379): stats, readiness, stamp book, hardest, saved, profile
  (`me_hub_screen.dart:157-205`).
- **Words**: `VocabularyLabScreen` (1,215 lines) — word of day, flashcard entry, drills
  entry, garden, word list (:300-330). Duplicates Practice's word garden/English/flashcards.
- Detail/flow (never tab roots): Story Detail (4,869 lines), Word Detail, Quiz runner,
  Revision Deck, Library, Search, Profile, Visual Builder, onboarding/splash/goal-pick.

Duplication is the IA smell: Vocabulary Lab is reachable from Words tab, Practice
(word_garden), Explore, mission step 2, and story bottom actions — 5 entries, one surface.
Revision is reachable from Practice ×2 (revision + today's review, same screen different
tab), forecast card, and mission step 4. Library/Saved from Me and Profile.

## 2. Today (Read tab)

Default section order: masthead → notices → ticker → hero → mission → story list → Explore
(`default_profile.dart:125-176`). Mission is *below* the hero carousel, not above the fold
guarantee the header comment claims (`home_screen.dart:1-4`).

- **Core briefing: partial.** Hero is a carousel over *all* edition stories
  (`home_sections.dart:225-255`, count defaults to `all.length`), starting at the featured/
  first story; story list shows 5 more. There is no curated short core set (e.g. 5 core /
  rest optional) — a 25-story edition presents as 25 equal stories. The mission's "Read"
  step opens exactly one story (featured or `stories.first`, `home_sections.dart:883-890`).
- **Due-review count: absent on Today.** `HomeMissionProgress` computes only
  `revisionDone = dueReviewQueue().isEmpty` (`home_sections.dart:928`); the count is never
  rendered. Ticker shows word of day, mission n/4, story count (`home_sections.dart:372-398`)
  — no due number. The count exists one tab away (Practice subtitles
  `practice_destinations.dart:97-124`, forecast card `practice_screen.dart:236-249`,
  Revision header `revision_deck_screen.dart:78-104`).
- **Time estimate: hardcoded copy, not an estimate.** "A 20-minute daily plan"
  (`home_sections.dart:1056-1057`) regardless of due load, story count, or user budget.
  No time-budget setting exists anywhere (grep: only that string).
- **One obvious next action: implicit only.** Mission card shows 4 steps with done flags
  and `currentIndex` = first open step (`home_sections.dart:944-954, 1069-1085`), but all
  four are equally tappable and nothing says "start here" in words. A real next-best-action
  engine exists — `AppState.nextBestAction` (`app_state.dart:2653-2685`, weakest-topic →
  mistakes → due) — but its only render site is deep in Profile's readiness card
  (`profile_screen.dart:1672`). Today never shows it.
- **Search entry: absent by default.** No `search.entry` in the default home profile;
  search is Read → scroll past story list → Explore → Search (3 taps + scroll), or via a
  user-added utility row (`utility_sections.dart:57-76`).

## 3. Drill (Practice)

- **Topic practice: absent.** No drill is selectable by syllabus subject/topic. Quiz modes
  are edition MCQs / generated word practice / numeric cloze (`quiz_screen.dart:1-13, 89-160`);
  BCS Challenge is the edition's 25 MCQs in order (`bcs_challenge_screen.dart:1-3`).
  Nothing drills "Bangladesh affairs" or a taxonomy node — unsurprising, since questions
  carry only a coarse section (see §6).
- **Mixed retrieval: partial.** Modes are siloed by type; there is no mixed session across
  editions/topics/types. Closest: Mistake Bank + Hardest-for-you (error-driven mix) and
  free recall in Revision. Generated practice is honestly labelled as generated
  (`quiz_screen.dart:5-11`) — good.
- **Labeled mocks: absent as mocks.** The word "mock" never appears in UI copy (grep hits
  are all "mockup" comments). BCS & Bank Challenge is a 25-question timed-*display* run —
  "Time is only shown. It has no effect on the score" (`bcs_challenge_screen.dart:43, 67`) —
  not a 200-question/2-hour mock, and not labelled with what it is/isn't relative to the
  real paper. A learner cannot tell challenge ≠ mock.
- Volume vs guidance: 19 destinations, 3 accordions, only Remember open by default
  (`default_profile.dart:216-280`). No "do this today" ordering inside Practice; the daily
  challenge card is the only prioritised entry.

## 4. Review (SRS queue)

Mechanically the strongest area. Unified queue `dueReviewQueue()` (`app_state.dart:1628-1737`):
word SRS + 1/7/30-day ladder (wrong→1d, hard→same stage, medium→+1, easy→+2,
`app_state.dart:1560-1615`) + recall prompts + mistakes + missed story cards + changed
facts, overdue first. Revision screen: 3 tabs (Due today / Free recall / Mistake Bank),
header "Due N • Next N • Mistakes N" (`revision_deck_screen.dart:78-179`), upcoming list
with dates (`:607-665`), forecast card in Practice with overdue split
(`lib/data/forgetting_forecast.dart:63-120`).

Gaps are presentational:
- **Why-due is thin.** Extra-queue cards say "A recall prompt is due today" / "This word is
  due for review today" (`revision_deck_screen.dart:520-549`) — kind label only. The model
  carries `intervalDays` and `due` (`app_state.dart:339-361`) but neither the interval
  ("7-day check"), the origin ("you missed this on 12 Dec"), nor overdue-ness is shown on
  the card. Fact-changed cards are the exception (old → new, `:494-519`).
- **Review is not a tab** and its count is invisible from Today/Me (see §2); a learner who
  never opens Practice never learns reviews are due, except via mission step state.
- Two Practice rows (Revision / Today's review) open the same screen — IA noise
  (`practice_destinations.dart:227-235`).

## 5. Library / Search

- **Library = saved only.** `LibraryScreen` (`library_screen.dart:32-107`): 4 tabs — Saved
  Stories, Saved Words, My Mistakes, Quiz History. No browsing of all stories/vocab/
  explainers/questions, no facets, no sort. Reachable Me → Saved, or Profile → Saved.
- **Search = stories + words, 1 facet.** `SearchScreen` (`search_screen.dart:34-160`):
  substring match over headline+summary (both languages) and headword+meanings, across all
  loaded editions; filter chips = All / Bangladesh / World / Economy & Banking only
  (`:41-46, 104-117`) — 3 of 7 categories, applied to stories only. Missing facets vs spec:
  exam, topic, date, source, saved status — all absent. Explainers and questions are not
  searchable at all. Story `keywords` are parsed but explicitly "not shown" and not searched
  (`models.dart:1692`; haystack `search_screen.dart:85-96`). Recents (max 8) and section
  suggestion chips exist (`:142-230, 322-360`) — good, but buried behind Explore.

## 6. Progress / mastery / syllabus nodes

- **Taxonomy consumption: zero.** `nirjas-engine-next/docs/taxonomy/bcs.json` + `bank.json`
  define 30 + 30 nodes (BD-CONST…DATA-STAT; BNK-REG…BNK-GSEC), status "SHADOW". Grep of
  `lib/` + `assets/*.json` for node IDs / `taxonomy` / `syllabus_node`: no hits (only
  unrelated concept-chain/UI node ids). The app cannot display, filter, or aggregate by node.
- **Story topic fields: category only, in practice.** Model has `category`, `syllabusTopic`,
  `marksBucket`, `examRelevanceWhy` (`models.dart:1723-1727`, parsed :1840-1843), but bundled
  data: `syllabus_topic` present on **0/747** stories (also 0 marks_bucket / exam_relevance_why;
  the code comment at `app_state.dart:2250-2253` already knew: "0 of 367"). Categories:
  Economy & Banking 237, Bangladesh 179, World 131, Politics 73, Editorial & Opinion 64,
  Technology 39, Jobs & Education 24. Runtime fallback maps category+keywords → one of ~5
  subjects for coverage only (`app_state.dart:2260-2312`), never shown on the story.
- **Mastery: 2 buckets wearing a 10-subject table.** Quiz answers record topicResults as
  `english` or `current-affairs` only (`app_state.dart:2197-2213`, `quiz_screen.dart:402-415`);
  current-affairs counts toward *both* Bangladesh + International affairs (`:2565-2574`).
  `topicMastery()` (`:2548-2603`, accuracy × recency 1.0/0.85/0.7) therefore can only ever
  populate English, BD Affairs, Intl Affairs; Bangla, Geography, Science, ICT, Math, Mental
  Ability, Ethics are permanently "not yet tested" no matter how much the learner studies.
  Bank track has no weights table and falls back to 50th BCS with an honest note
  (`:2122-2143, 2179-2190`) — honest, but bank mastery is BCS-shaped.
- **Where progress lives:** Me tab = 4 aggregate stats (quizzes, avg %, streak, read count)
  + readiness %/coverage line (`me_hub_screen.dart:100-205, 263-292`) — no per-subject rows,
  no review load, no recent practice list. Per-topic rows + weakest topic + next step:
  Profile readiness card (`profile_screen.dart:1472-1680`). Marks-weighted syllabus coverage
  map: Exam tab (`exam_desk_screen.dart:671-760`, `app_state.dart:2337-2420`). Recent
  practice: Library → Quiz History tab. Review load: Practice forecast + Revision header.
  Spec's single Progress surface is scattered across 4 places in 3 tabs.

## 7. Settings / profile

Profile is one 1,798-line scroll mixing stats, nav rows, settings, streak, garden,
readiness, tracker, GK, about, identity, goal, config (`profile_screen.dart:132-370`).
Settings card (`:520-772`) contains: news language, theme (light/dark/system), colour
palette, Bangla font family, font size (0.9/1.0/1.15/1.3, `:530, 626-646`), density,
design profiles, visual builder, home layout, edition download URL card (`:1107-1276`).

- **Exam/cycle: split and partly disconnected.** Onboarding goal-pick sets goal
  (bcs/bank/current, `onboarding_screen.dart:269-310`) + exam track
  (bcs-general/bcs-51st-special/bank, `:313-453`). Profile goal chips (`profile_screen.dart:309-324`)
  call `setUserGoal` only — they do **not** change `exam_track`, so readiness weights don't
  follow. Track can be changed in Exam desk chips (`exam_desk_screen.dart:504, 549`) or
  onboarding; Profile only displays it (`profile_screen.dart:1490-1502`). No cycle date /
  exam countdown setting.
- **Language: news-only in Settings.** The language chips set `newsLang` (story language);
  UI language `lang` is set only at onboarding (`app_state.dart:1066-1083`,
  `profile_screen.dart:537-560`, `onboarding_screen.dart:222-230`). A learner who picked
  English UI cannot switch chrome to Bengali later, and vice versa.
- **Time budget: absent** (see §2).
- **Offline settings: download URL only.** No storage size, no clear-downloads, no
  download-on-Wi-Fi-only, no per-edition management. **Low-data toggle: missing entirely** —
  `LowDataService` (`lib/services/low_data_service.dart:22-56`) is read by story detail
  (`story_detail_screen.dart:231-232`) but `setLowData` has zero callers in `lib/` or
  `test/`; default off forever. Its own doc says Profile was to host the toggle (`:7-9`).
- **Accessibility settings:** font size + density + theme + font family. No reduced-motion
  setting (OS flag honoured in places, `app_theme.dart:893`, `flashcard_screen.dart:289`),
  no TTS voice/rate setting (device TTS, word + story narration,
  `lib/services/tts_service.dart:23-49`), no high-contrast toggle beyond palettes.
- **Reminders: not user-controlled.** Notification fires only when a new edition downloads
  (`lib/services/daily_notification_service.dart:1-20, 94-140`); permission requested at
  startup (`main.dart:82-86`). No on/off, no time choice, no due-review reminder. Spec's
  "user-controlled reminders" is unmet; the only control is the OS permission.

## 8. Story lesson vs checklist

Story Detail (4,869 lines) with 3 reading tiers 30s/2min/deep (`story_detail_screen.dart:90,
153-156, 1714-1760`), parallel bilingual toggle (`:3738+`), TTS narration with duration
estimate (`:1643-1660`), bookmark/share/mark-read, bottom actions practice-words/next-story
(`:3673-3736`). Deep sections: Remember facts, What happened, Why it matters, Exam
appearance Q→A, Self-test cloze, Story DNA, Full summary, See more, Learning module, Exam
prep (`:1832-2116`). Data coverage (747 stories): summary/why/exam_facts/exam_qa/sources
100%, one_liner/what_happened/key_facts ~100%, recall_cards 94%, learning_module 95%
(verified_facts/topic_gk/mcq_practice 100% of those), LM vocabulary 43%, key_people 26%,
image_url 30%, bn headline overlay 747/747.

| Lesson element | Exists | Evidence / gap |
|---|---|---|
| What happened | Yes | what_happened bullets 746/747; deep section :1891-1916 |
| When | Yes | event_date + article_date 100% (`models.dart:1669-1670`); meta line date :2798+ |
| From whom | Partial | Source publications in meta line; key_people only 26%; claim-anatomy "who said it" in deep (`claim_anatomy_cards.dart:187-192`) |
| Why exam-relevant | Yes, generic | Why section + relevance dots + badge (`:4295-4354`); but reason falls back to "Current affairs, linked to the exam syllabus" for effectively all stories since syllabus_topic/marks_bucket/why are 0/747 (`:4260-4282`) |
| Established vs uncertain | Deep only | Evidence drawer uncertainty list (`evidence_drawer.dart:183-200, 369-385`), claim anatomy disputed tags; nothing at quick/2-min tier, no established/uncertain split in main flow |
| Bilingual explanation | Yes | bn overlay 100% headlines; parallel reading toggle; simple-explanation block (`:4510+`, used :1694) |
| Syllabus tags | **No (data)** | Field exists (`models.dart:1723`), 0/747 populated; category tag shown instead |
| Retrieval question | Yes | exam_qa 100%, recall cloze 94%, comprehension MCQ from LM (`:556-590`), missed-card → SRS |
| Vocabulary | Partial | LM vocabulary 43% of stories; tap-a-word popover (`:325-396, 3238+`); practice-words button goes to whole Vocabulary Lab, not this story's words |
| Source links | Yes | sources 100% with URLs 747/747; source rows in full summary (`:3998, 4007+`), evidence drawer publisher/headline/time/URL (`evidence_drawer.dart:3-16`) — but 1 tap deep (evidence button :4378-4403) or collapsed summary; multi-publisher corroboration only 41/747 stories |
| Correction history | **No (per story)** | No correction field in story JSON/model. Only fact-ledger entries (3 total, all with correction_history) matched by topic keyword in evidence drawer (`evidence_drawer.dart:461-465`). A corrected story shows no correction note |

Net: the lesson is the app's best surface; its gaps are data-contract gaps (syllabus tags,
corrections, vocab coverage), not UI gaps.

## 9. Accessibility

- Shared components carry the load: `NirjasBlock/Button/IconButton/Chip/BottomNav` enforce
  48dp min targets + button semantics + selected state (`nirjas_components.dart:156-167,
  767-772, 855-860, 969-986, 1792-1801`); 34 explicit 48dp constraints in lib.
- Counts: `Semantics` 83, `semanticLabel` 19, `tooltip:` 28 across 132 files / 81.5k LOC.
  **28 of 38 screen files contain zero `Semantics`** — including Story Detail, Quiz,
  Revision, Library, Search, Vocabulary Lab — relying entirely on component/Text defaults.
  Custom gesture surfaces (65 `GestureDetector`/`InkWell` sites) are the risk area;
  masthead edition switcher is labelled (`home_sections.dart:117-152`), category link in
  story meta line is not (`story_detail_screen.dart:2848-2866`).
- Text scaling: OS scaler × in-app fontScale clamped 0.5–3.0 (`main.dart:146-151`);
  layouts have documented 200% fixes (meta line wrap, Me stats 2×2 at >1.3,
  `me_hub_screen.dart:129-155`). Bengali: bundled fonts, no runtime fetch
  (`pubspec.yaml:44-60`); digits follow UI language.
- Tests: `test/m5_security_a11y_test.dart:222-295` — contrast pairs 4.5:1, touch targets +
  semantics on key controls, reduced motion. Sample-based; no full screen-reader traversal
  test of the loop (Today → story → quiz → revision).

## 10. Offline / low-bandwidth

- Strong base: 50 bundled editions + bn overlays in assets (`pubspec.yaml:28`); downloaded
  editions overlay bundled by date, invalid files ignored, bundled always fallback
  (`lib/data/loader.dart:78-150, 152-246`); index fetch with ETag + SHA-256 verification
  (`edition_download_service.dart:12-74, 284-380`); refresh on cold start + pull-to-refresh
  only (`main.dart:108-121`, `home_screen.dart:56-64`) — no resume/background sync.
- Weak edge: banner images are hotlinked `Image.network`, never cached to disk
  (`story_detail_screen.dart:2541, 2572`), on 30% of stories; the low-data switch that
  would suppress them is unreachable (§7), so on a metered connection every story open
  fetches an image with no user control. Offline, typographic banner fallback works.
- No bandwidth accounting: no edition size shown, no "downloaded N editions, X MB".

## 11. Gap table

Severity: P0 = blocks Phase 7 claim · P1 = major IA gap · P2 = polish/coherence.

| # | Target | Exists | Evidence | Gap | Sev |
|---|---|---|---|---|---|
| 1 | Today: due-review count | No | home_sections.dart:928, 372-398 | Count computed, never shown on Today | P0 |
| 2 | Today: one next action | Implicit | home_sections.dart:944-954; app_state.dart:2653-2685; profile_screen.dart:1672 | nextBestAction exists, rendered only in Profile | P0 |
| 3 | Today: time estimate | Hardcoded | home_sections.dart:1056-1057 | "20-minute" copy; no budget setting, no computed estimate | P1 |
| 4 | Today: core briefing | Partial | home_sections.dart:225-255 | Hero = all stories; no core/optional curation | P1 |
| 5 | Drill: topic practice | No | quiz_screen.dart:89-160 | No subject/node-selectable drill | P0 |
| 6 | Drill: mixed retrieval | Partial | practice_destinations.dart:60-296 | Siloed modes; no mixed session | P1 |
| 7 | Drill: labeled mocks | No | bcs_challenge_screen.dart:1-3, 43 | 25Q challenge, timer display-only, never called mock/not-mock | P1 |
| 8 | Review: queue + why | Partial | app_state.dart:1628-1737; revision_deck_screen.dart:520-549 | Queue strong; why-due = kind label only, interval/origin/overdue hidden | P1 |
| 9 | Library: searchable all + facets | No | library_screen.dart:32-107; search_screen.dart:41-46 | Saved-only library; search stories+words, 3 section chips; no exam/topic/date/source/saved facets, no explainers/questions | P0 |
| 10 | Progress: mastery by syllabus node | No | taxonomy bcs/bank.json (30+30 nodes); 0 hits in lib; syllabus_topic 0/747 | Nodes unconsumed; mastery = english + current-affairs buckets only (3/10 subjects reachable) | P0 |
| 11 | Progress: recent practice + review load | Scattered | me_hub_screen.dart:100-205; library quiz-history tab; practice forecast | No single Progress surface; Me lacks per-subject, recent, load | P1 |
| 12 | Settings: exam/cycle | Partial | profile_screen.dart:309-324; exam_desk_screen.dart:504 | Goal chips don't change track/weights; no cycle date | P1 |
| 13 | Settings: language | Partial | app_state.dart:1066-1083 | Settings = news language only; UI language locked after onboarding | P1 |
| 14 | Settings: time budget | No | — | Absent | P1 |
| 15 | Settings: offline/low-data | Dead | low_data_service.dart:22-56; zero setLowData callers | Toggle never wired; images always load | P0 |
| 16 | Reminders user-controlled | No | daily_notification_service.dart:94-140 | New-edition only; no on/off/time/due reminder | P1 |
| 17 | Lesson: syllabus tags | No (data) | models.dart:1723; 0/747 | Generic relevance reason for all stories | P0 |
| 18 | Lesson: correction history | No | evidence_drawer.dart:461-465; fact-ledger 3 entries | No per-story correction field/UI | P1 |
| 19 | Lesson: established vs uncertain | Deep only | evidence_drawer.dart:183-200 | Not in quick/2-min tiers | P2 |
| 20 | A11y: screen reader | Partial | 83 Semantics / 28 of 38 screens zero; m5 test samples | Custom surfaces unlabelled; no loop traversal test | P1 |
| 21 | Nav predictability | Partial | main.dart:254-260; 5 entries to Vocab Lab | Duplicated destinations; Library/Search buried; Words after Me | P2 |
| 22 | Offline core | Yes | loader.dart:78-246; edition_download_service.dart:284-380 | Cold-start/pull sync only; no storage management | P2 |

## 12. 15-minute loop trace

Shortest path today (mission card, Read tab):

1. **Home** — mission card below hero; 4 steps, no due count, "20-minute plan" copy.
   Tap **Read** (1) → briefing story, deep tier from list / quick from hero.
2. **Story** — read; bottom actions = Practice words / Next story
   (`story_detail_screen.dart:3690-3732`). No "done → next mission step" action; learner
   must back out (2) and tap **Words** (3).
3. **Vocabulary Lab** — full lab, not the mission's 3 words (`home_sections.dart:891-912`
   counts 3; nothing presents those 3 as a session). Learner self-navigates, backs out (4),
   taps **Quiz** (5).
4. **Quiz mode list** — tap Start on Edition quiz (6) → **25 MCQs**, although mission
   completes at 5 answered (`home_sections.dart:914-925, 933`). No 5-question quick mode.
   Result → Done pops to mode list (`quiz_screen.dart:1000-1012`), not to mission/revision.
   Back (7), tap **Revision** (8).
5. **Revision deck** — due words + extras; answer with difficulty; header counts update.
   Back (9) → mission shows n/4.

Totals: ~9 navigation taps + reading + 25 answers + word/revision answers, across
7 surfaces (Home, Story, Vocab Lab, Quiz list, Quiz runner, Result, Revision).
Feasibility: **the loop fits 15 minutes only if the learner self-limits** — skips most of
the 25 MCQs' weight, treats Vocab Lab as 3 words, and knows to return to the mission card
between steps. As shipped, the quiz step alone (25 MCQs + review) can consume the budget,
and nothing sequences, times, or resumes the session. Missing glue, in order:
(a) session state (which step, resume after interruption); (b) step-sized surfaces
(3-word session, 5-question quiz); (c) completion hand-off (result → next step, story →
quiz); (d) due count + remaining-time on the mission card; (e) end-of-loop summary
(what was due, what's next, tomorrow's load — forecast data exists, §4).

## 13. Ordered fixes (blast radius 1–5)

Blast radius: 1 = copy/one widget · 2 = one screen · 3 = cross-screen state/IA ·
4 = data contract + app · 5 = tab restructure. Ordered by severity ÷ radius.

| # | Fix | Sev | Radius | Notes |
|---|---|---|---|---|
| 1 | Wire low-data toggle in Profile settings + honour in hero/list images | P0 | 1 | Service + story gate already exist; add switch row |
| 2 | Show due count on mission Revision step + ticker; render nextBestAction as Today's one next action | P0 | 1–2 | Data exists (`dueReviewQueue().length`, `nextBestAction`); home_sections only |
| 3 | Search entry on Home default profile (utility row exists) | P1 | 1 | default_profile + registry already support it |
| 4 | Why-due line on review cards: interval ("7-day check"), overdue, origin date | P1 | 2 | `intervalDays`/`due` already on ReviewQueueItem |
| 5 | Label BCS Challenge honestly ("25-question challenge — not a full mock; timer for pace only") | P1 | 1 | Copy in bcs_challenge + practice subtitle |
| 6 | Mission-sized surfaces: 3-word session from Words step; 5-question quick quiz mode | P1 | 2–3 | Reuse quiz runner with take(5); vocab session from mission words |
| 7 | Completion hand-offs: quiz result → Revision/mission; story bottom → mission next step | P1 | 2 | Navigation only |
| 8 | Settings coherence: goal chips set exam_track too; UI-language toggle in Settings; notification on/off + time; time-budget setting feeding mission estimate | P1 | 2–3 | Each small; bundle as one settings pass. Reminder scheduling is the largest piece |
| 9 | Library facets: extend Search to date/source/saved/category(all 7) + questions/explainers; merge Saved into same surface | P0 | 3 | SearchScreen + LibraryScreen; keywords already parsed |
| 10 | Progress surface: per-subject rows + recent practice + review load on Me (move, don't duplicate) | P1 | 3 | Widgets exist in Profile/Exam/Practice |
| 11 | Syllabus tags in data contract: engine emits `syllabus_topic` (+ node id) per story; app badge/filter/mastery consume | P0 | 4 | Engine + editions + app; unlocks #5 topic drill and #10 node mastery |
| 12 | Per-story correction history field + lesson line; established/uncertain summary at 2-min tier | P1 | 4 | Data contract; evidence drawer UI pattern exists |
| 13 | Topic drill + mixed retrieval session (needs #11 for topics; mixed can ship first) | P0/P1 | 3 | Quiz runner generalisation |
| 14 | A11y pass: label custom gesture surfaces on loop screens; traversal test Today→Revision | P1 | 2 | Story/Quiz/Revision/Search/Library first |
| 15 | Tab restructure to Today/Drill/Review/Library/Progress (+Settings in Progress) | P2 | 5 | Only after 1–14; current tabs can host most fixes. Words folds into Drill/Library. Highest risk, lowest marginal gain — do last or never |

## 14. What is already Phase-7-grade (keep)

Offline bundle + verified downloads; unified SRS queue with 1/7/30 ladder, mistakes,
missed cards, changed facts; honest labelling of generated practice and bank-weights
fallback; mastery that refuses 0% for untested topics; evidence drawer (publisher, URL,
uncertainty, report-error); bilingual overlay at 100% headline coverage + parallel reading;
48dp component system with contrast/target tests; Bengali digit discipline. The audit's
P0s are wiring and data-contract gaps on top of sound machinery, not missing machinery —
except topic/node identity, which must come from the engine.
