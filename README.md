# Nirjas App — current working app (handover 2026-12-19)

This is the **real, working** Nirjas Flutter app, pushed 2026-12-19 at Rudro's
explicit order so GPT Codex (or any collaborator) can work with it completely.
It replaces/coexists with earlier experimental code in this repo; where they
conflict, **this tree is the truth**.

Companion repos:
- Engine: `Amiroudro/nirjas-engine` (daily edition engine, gate 16/16)
- Live editions + APK releases: `Amiroudro/nirjas-editions`
  (Pages: https://amiroudro.github.io/nirjas-editions/editions/index.json)

## Current state
- **v1.7.2, arm64 versionCode 4023**, package `com.nirjas.app`, ~26 MB APK
  (hard limit <30 MB). Release APKs live in `nirjas-editions` GitHub Releases.
- Bengali-first daily newspaper study app for BCS/Bank exam preparation.
  News detail content in Bengali by default; English only for settings and
  feature names/app chrome. Headings Bengali always.
- No login, no account system. Flow: Splash → Onboarding → Goal Pick → Home.
- Dynamic UI Engine (`lib/ui_engine/`): schema/registry/renderer, Style
  Engine, Design Profiles, Visual Builder (FULL Home/Practice/Exam Desk,
  LIMITED Vocab/English/Remember/Knowledge/Profile — never display a screen
  as customizable if not implemented). Remember Knowledge Mosaic is default;
  Classic Cards preserved.
- v1.7.2 (2026-12-19, Rudro's decisions): practice box on all stories
  incl. old editions; missed practice cards (আবার পড়ব) persist into
  Revision (own storage `missed_study_cards_v1`, due today, মনে ছিল
  reschedules 7 → 30 days then clears, cap 200); single-source label
  hidden (only মিল/অমিল source lines shown); bundled editions refreshed
  byte-identical from live nirjas-editions (49 editions, Dec 19 = 30
  stories; assets/editions not in this repo snapshot).
- Tests: full suite 1138 pass / 151 skip / 141 fail on 2026-12-19;
  same failing files on the pre-v1.7.2 backup give 138 failures, so
  ~all are pre-existing stale-fixture/golden failures (2 new are
  bundle-content counts). Never claim all pass.
  `flutter analyze lib` clean. Zero new dependencies across recent phases;
  keep it that way (minimal deps: shared_preferences, url_launcher,
  path_provider, flutter_local_notifications; HTTP via dart:io).
- Docs: `docs/p2-design-profiles/`, `docs/p3-visual-builder/`,
  `ADOPT-2026-12-19.md`, `BUILD_NOTES.md`.

## Build
- Flutter SDK (production machine): `~/tools/flutter/bin/flutter`,
  `JAVA_HOME=~/tools/jdk17`, `GRADLE_USER_HOME=~/.gradle`.
- Build arm64 release APK; report size; must stay <30 MB.
- **Signing keystore is NOT in this repo and must never be:** release keystore
  + `keystore.properties` are held off-repo by Rudro/Trisha. Certificate
  identity (CN/O=Sarangsho Plus) must not be renamed — a new cert breaks
  updates for installed users. Without the keystore you can build debug/
  unsigned builds only; release signing happens on the production machine.
- Binary assets excluded from this push (push_files is UTF-8 only): fonts in
  `assets/fonts/`, brand image, launcher mipmaps, `gradle-wrapper.jar`
  (regenerate with `flutter create`/gradle wrapper), bundled edition JSON in
  `assets/editions/` (live truth is `nirjas-editions`; bundle is a snapshot).
  Ask Rudro/Trisha for the asset bundle if you need a pixel-identical build.

## Rules
- Zero regression: default profile = current UI. Appearance ≠ actions
  (stable IDs + action bindings). Live updates, no restart. Versioned/
  validated persistence with fallback.
- Editorial identity: distinctive newspaper-learning product — never a
  generic Flutter template / AI SaaS dashboard look. Readability, performance,
  accessibility never sacrificed for a screenshot. Real phone screenshots
  govern over golden tests.
- Adaptive layouts size to content; no ellipsis on essential content.
  Headwords Title Case in display, lowercase in data.
- Never invent facts/numbers/statistics in app content. Remember
  visualizations only when data supports them; percentage semantics strict
  (share-of-total = donut, growth = indicator, never label growth as share).
- **Publishing automation:** GitHub workflows in this repo are DISABLED and
  must stay disabled unless Rudro explicitly says otherwise. Never distribute
  a build with package `com.nirjas.app` signed by a different certificate —
  installing over the real app fails signature checks and uninstall-first
  destroys user progress.
- Free-only: no paid APIs/hosting. No proprietary fonts.

## Article knowledge links

See [the 22 December 2026 upgrade notes](KNOWLEDGE_2026-12-22.md) for sources, feature changes, matching rules and replay results.
