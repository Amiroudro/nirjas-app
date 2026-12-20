# Nirjas learner instrumentation — design (Phase 7, shadow)

Status: **design + shadow prototype only.** Nothing here is wired into the
app. No UI, behaviour, or storage change ships from this document. The
prototype computation lives in
`~/workspace/sarangsho-plus/app/test/phase7_shadow/` (pure Dart, synthetic
fixtures) and is not imported by `lib/`.

Date: 2026-12-20. App inspected: v1.7.2+2023
(`~/workspace/sarangsho-plus/app`). Taxonomy inspected:
`~/workspace/nirjas-engine-next/docs/taxonomy/bcs.json` + `bank.json`
(30 nodes each, stable IDs, shared IDs across profiles, `profile_weights`
differ; both files self-describe as SHADOW / not wired into live
selection).

---

## 1. Principles (non-negotiable)

1. **Local only.** No server, no analytics SDK, no account, no network
   call carries learner data. Free forever, works offline. This matches
   the app's existing stance (`app_state.dart`: "Everything persists
   locally with shared_preferences. No account, no network, no
   tracking.").
2. **Measure learning, not activity.** Streaks, opens and minutes are
   activity. The numbers that matter: per-node mastery (can they answer
   correctly?), coverage (how much of the syllabus has been touched?),
   delayed retention (is it still there after 7/30 days?). The existing
   readiness code already says this ("Readiness is durable mastery …
   never activity or streak"); instrumentation must not regress it.
3. **Abstain, don't invent.** Too little data ⇒ "not yet tested"
   (এখনো যাচাই হয়নি), never 0%. Every rate ships with its `n` and an
   uncertainty interval. This is the same honesty rule as the concept
   chains (no chain rather than a made-up one).
4. **Reuse before adding.** Most raw material already exists in
   `AppState`. New storage is justified only for what cannot be derived:
   a timestamped event log (for session/retention timing) and taxonomy
   node tags on attempts (today's quiz data has no node granularity).
5. **User-visible and deletable.** The learner can see exactly what is
   stored, export it as JSON (share sheet / file), and delete it in one
   tap, without touching their SRS/revision state unless they choose to.

## 2. What already exists (inspected, `lib/state/app_state.dart`, 3,191 LOC)

| Data | Storage key | Shape | Usable for |
|---|---|---|---|
| Quiz history | `quiz_history` (cap 50) | `QuizResult{editionDate, mode, score, total, timestamp, topicResults: ["english:1","current-affairs:0",…]}` | accuracy over time — but only 2 topic buckets; `current-affairs` is counted toward **both** Bangladesh + International affairs (documented approximation) |
| Quiz confidence | `quiz_confidence` | key `editionDate:mode:index` → `"guess\|maybe\|know:1\|0"` | calibration; guess-correct discount |
| Read stories | `read_stories`, `read_dates_v1` | story keys `date:CA##`, first-read date | coverage, exposure timing |
| Word SRS | `word_known`, `word_unknown_due`, `word_review_counts`, `guess_correct_words`, `reviewed_revision` | per `date:headword`, stage 1–3 (1/3/7 d) | word learning |
| Review schedule | `review_schedule_v1` | `{k, due, stage 0–3, kind: word\|recall\|mistake\|fact}`; intervals 1/7/30/30 | due load, retention scheduling |
| Retention log | `retention_checks_v1` (cap 500) | `{k, interval: 1\|7\|30, correct, at}` | delayed retention — **but no due date**, so actual delay cannot be audited |
| Mistake bank | `mistakes`, `mistake_streaks_v1`, `mistakes_cleared_v1` | question text, section, timestamp; 3-in-a-row clears | weak spots |
| Missed study cards | `missed_study_cards_v1` (cap 200) | verbatim Q/A + headline, stage 0→1 (+7 d)→2 (+30 d)→cleared, misses, lastMissed | practice-mark (মনে ছিল / আবার পড়ব) outcomes |
| Recall self-test | `recall_known`, `recall_unknown` | per cloze card | self-assessment |
| Map counter | `map_branches_opened` | int | activity only — do not build on it |

Already computed and shown: `topicMastery()` (accuracy × recency
1.0/0.85/0.7, null when untested), `readinessScore` (marks-weighted over
attempted topics), `readinessCoverage`, `marksWeightedCoverage()`
(stories read + quiz attempted vs linked, per syllabus subject),
`retentionSummary` (1/7/30 correct/attempted), `hardestThisWeek()`.
Surfaces: Profile readiness section, Me hub, Exam Desk coverage.

**Gaps this design fills**

- No taxonomy-node granularity anywhere: stories map to one of ~7
  syllabus subjects by category/keyword (`syllabusSubjectForStory`);
  MCQs carry only a section. The 30-node taxonomy (BD-BANK, BD-CONST,
  INT-ORG, …) is unused by the app.
- No event timestamps for story reads (only first-read *date*), practice
  marks, word answers, sessions, or edition syncs — so "time to first
  correct answer", session shape, and true delayed retention cannot be
  computed, only approximated.
- Retention rows can't be validated (no due date; an early answer is
  indistinguishable from an on-time one).
- Concept-chain quiz answers are widget-local state only
  (`concept_chain_section.dart` documents this follow-up itself).

## 3. Event catalogue (proposed, all local)

One append-only log, `learner_events_v1`. Every event:
`{v:1, seq, at (ISO-8601 local), type, …fields}`. Fields are IDs and
enums only — **never** question text, answers, search queries, written
drafts, or headlines (those already live in their own stores where the
feature needs them; the event log must stay content-free so it is safe
to show/export).

| Event | Fired from (existing call site) | Fields |
|---|---|---|
| `session_start` / `session_end` | app lifecycle (resume/pause), debounced; end carries `duration_s` capped at last interaction | `session_id` (random per launch, not persistent) |
| `edition_sync` | `EditionDownloadService.checkForUpdates` result | `result: new\|correction\|none\|error`, `newest_date`, `downloaded_count` |
| `story_open` | story detail init | `story_key`, `node_ids[]` (may be empty until engine tags stories), `tier` (30s/2min/detailed) |
| `story_read_marked` | `toggleStoryRead` (only on mark, not unmark; unmark = `story_read_unmarked`) | `story_key`, `node_ids[]` |
| `practice_mark` | মনে ছিল / আবার পড়ব in story practice + revision (`recordMissedStudyCard`, `recordMissedStudyCardReview`) | `story_key`, `node_ids[]`, `mark: remembered\|missed`, `stage_before`, `context: story\|revision` |
| `quiz_answer` | quiz runner per question (not just aggregate `recordQuizResult`) | `edition_date`, `mode`, `section`, `node_ids[]`, `correct`, `confidence?`, `mcq_no?` |
| `quiz_completed` | `recordQuizResult` | `edition_date`, `mode`, `score`, `total` |
| `revision_grade` | `recordReviewAnswer`, `recordMistakeAnswer` | `kind: word\|recall\|mistake\|fact`, `item_key_hash` (see §5), `correct`, `difficulty`, `interval_days`, `due`, `days_late` |
| `word_answer` | `setWordResult` | `word_key_hash`, `known`, `stage_after` |
| `word_learned` | derived transition: known && reviewCount reaches 2 (once per word) | `word_key_hash` |
| `chain_quiz_answer` | concept-chain node/bridge quiz | `story_key`, `node_name_hash`, `bridge: bool`, `correct` |
| `map_node_open` | knowledge map / constellation node tap | `story_key`, `node_kind` (no label text) |

Deliberately **not** events: every scroll/tap, search text, written
practice content, notification opens (no reliable local signal),
anything from other apps. If a metric can't be stated as a learning
question, it doesn't get an event.

## 4. Storage schema

- `learner_events_v1`: `List<String>` of JSON objects (the pattern every
  existing store uses). **Cap 5,000 events**, newest kept; a
  `learner_events_dropped_v1` counter records how many were pruned so
  the UI can say "showing your last N events" honestly. At a heavy
  ~60 events/day that is ~80 days; typical use far longer. Estimated
  size ≤ ~1 MB — acceptable for SharedPreferences; if it ever pinches,
  move to a JSONL file in the app documents dir (same schema, no
  migration of meaning).
- `learner_events_schema_v1`: int, starts at 1. Readers ignore unknown
  event types and unknown fields (forward-compatible); a future v2
  migrates by rewriting the list once, keeping `seq` monotonic.
- No existing key is renamed or repurposed. Deleting instrumentation =
  removing the two new keys; SRS, mistakes, missed cards, quiz history
  are untouched.
- Writes are fire-and-forget (`unawaited`, like existing persisters) and
  must never block or fail a learning interaction: a failed event write
  is dropped, not retried, not surfaced as an error.

## 5. Privacy

- Content-free by construction (§3): IDs, enums, counts, timestamps.
  Item keys that embed text (mistake keys contain the question) are
  stored as a stable hash (djb2, as already used for missed-card keys),
  never verbatim.
- No identifiers: no device ID, no install ID, `session_id` is random
  per launch and meaningless across launches. Nothing leaves the phone;
  there is no endpoint to send it to.
- Settings → "আমার পড়ার তথ্য" (My learning data): counts by event type,
  oldest/newest date, **Export JSON**, **Delete all learning events**
  (confirm dialog; separate from "reset progress" if that ever exists).
- Bengali-first copy, plain language: "এই তথ্য শুধু এই ফোনেই থাকে। কোথাও
  পাঠানো হয় না।" — and it must be true.

## 6. Mastery per syllabus node

**Prerequisite (engine, not app):** stories and MCQs need taxonomy tags.
The engine taxonomy already has stable IDs + keywords; selection is
shadow, but *tagging* published stories/MCQs with `node_ids[]` (0–3
nodes, with the tagger version recorded) is additive metadata and does
not change selection. Until tags exist, node mastery cannot be computed
honestly — the app must keep showing today's subject-level readiness and
say node view is not available, rather than keyword-guessing in the app
(the current category/keyword subject map is already the documented
approximation ceiling).

**Estimator** (prototype-proven, §9): for each node, over its
`quiz_answer` attempts (plus, later, chain-quiz and revision grades
tagged to the node):

- credit: correct = 1, correct-but-`guess` = 0.5, wrong = 0;
- recency weight per attempt: 1.0 (≤7 d), 0.85 (≤30 d), 0.7 (older) —
  same steps as shipped `topicMastery`, for comparability;
- mastery = (Σ w·credit + 1) / (Σ w + 2) — Beta(1,1) shrinkage, so 3/3
  reads 0.80, not a proven 100%;
- **abstain** below 3 attempts: mastery = null, UI "এখনো যাচাই হয়নি"
  with the attempt count;
- always carry `attempted`, `correct`, Wilson 95% interval on raw
  accuracy, and last-attempted date.

**Coverage** per node: stories read / stories linked (null when none
linked — a node the news never touches is "no material yet", not 0%).
**Open/due missed cards** per node ride along so "weak + due" is
visible. **Overall**: taxonomy-weight mean over measured nodes only,
always paired with measured-weight share ("BD-BANK + BD-FIN measured =
18% of bank-profile weight") — a high score on a sliver must never read
as exam readiness. Weights come from the taxonomy file for the active
profile (`exam_track`), never hardcoded; bank weights are judgement
allocations (the file says so) and the UI must not present them as an
official mark split.

**Calibration** (cheap, high value): from `quiz_confidence` — accuracy
when the reader said নিশ্চিত vs অনুমান. Overconfidence (নিশ্চিত + wrong)
is the single most actionable signal for a BCS/Bank candidate.

## 7. Delayed-retention measurement

Existing ladder already schedules 1/7/30-day checks
(`review_schedule_v1`, `recordReviewAnswer`) and missed cards advance
+7/+30 (`recordMissedStudyCardReview`). What's missing is auditability:

- Record `due` + `answered_at` on every retention outcome (event
  `revision_grade` / `practice_mark` in revision context). A check
  counts toward its interval bucket only if actual delay ≥ 80% of the
  interval; early answers are counted separately (`answeredEarly`),
  never merged. Late answers count (forgetting had longer) and the
  bucket is labelled nominal — a lower bound.
- Report per interval: correct/attempted, rate, Wilson interval,
  `reliable` flag at n ≥ 5; below that show counts only ("৭ দিনের
  যাচাই: ৩টির মধ্যে ২টি মনে ছিল — আরও তথ্য দরকার").
- Split by kind (word / recall / mistake / missed-card) once n allows;
  do not split into noise.
- Retention is measured on items the system scheduled — it estimates
  memory for *reviewed* material, not for everything read. The UI copy
  must say so.

## 8. Progress screen data contract

One immutable view-model, computed on open (no caching across days),
all fields nullable-with-reason. Bengali labels; English gloss small.

```
ProgressView {
  generatedAt, profile: bcs|bank, taxonomyVersion,
  overall: { weightedMastery?, measuredWeightShare, measuredNodes, totalNodes },
  nodes: [ { id, labelBn, labelEn, weight, attempted, correct,
             mastery?, accuracyCI, lastAttempted?,
             storiesLinked, storiesRead, storyCoverage?,
             openMissedCards, dueMissedCards } ],   // sorted: due+weak first
  retention: [ { intervalDays: 1|7|30, attempted, correct, rate?,
                 ci, reliable, answeredEarly } ],
  words: { total, known, learned, struggling },
  calibration: { know: {n, correct}, maybe: {...}, guess: {...} },
  dueToday: { words, recall, mistakes, missedCards },
  dataNote: { eventsStored, eventsDropped, oldestEventAt? }
}
```

Rules: `?` fields render as "এখনো যাচাই হয়নি" / counts, never 0%;
no number renders without its `n` somewhere on the same card; the
overall score never renders without measured-weight share beside it;
empty state (new user) explains what will appear and after what action
("একটি কুইজ দিলে এখানে বিষয়ভিত্তিক প্রস্তুতি দেখাবে").

## 9. Shadow prototype (proof, not product)

`test/phase7_shadow/learner_metrics_shadow.dart` — pure Dart
implementation of §6–§8 computation (node mastery + shrinkage +
abstention, coverage, overall renormalisation, retention buckets with
early-answer exclusion, word metrics, event pruning) over fixtures
shaped like `QuizResult.topicResults`, `MissedStudyCard`,
`RetentionCheck`, and word SRS state, extended only with the node tag /
due date this design adds. `learner_metrics_shadow_test.dart`: 10 tests.

Verified 2026-12-20:

```
$ cd ~/workspace/sarangsho-plus/app
$ ~/tools/flutter/bin/flutter test test/phase7_shadow/
00:07 +10: All tests passed!
$ ~/tools/flutter/bin/flutter analyze test/phase7_shadow/
No issues found!
```

## 10. Rollout order (when Rudro approves; each step independently safe)

1. Engine: emit `node_ids[]` (+ tagger version) on stories/MCQs in
   editions; app model parses, ignores if absent. No UI change.
2. App: event log (§3–§5) behind no flag — it is invisible until step 3;
   settings data page ships with it (visible + deletable from day one).
3. Progress screen (§8) replacing/extending the Profile readiness
   section; subject-level readiness stays until node coverage is real.
4. Chain-quiz persistence via `chain_quiz_answer` events (closes the
   follow-up documented in `concept_chain_section.dart`).

Explicitly out of scope: any server sync, cross-device, cohort
comparison, notifications driven by metrics, gamified streak pressure.
