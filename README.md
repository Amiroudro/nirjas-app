# Nirjas App — complete source (Amiroudro/nirjas-app)

This is the **real, working** Nirjas Flutter app: a Bengali-first daily
newspaper study app for BCS/Bank exam preparation in Bangladesh.
Completely offline reading, free, no login, no account system.
Flow: Splash → Onboarding → Goal Pick → Home.

Companion repos:

- Engine: `Amiroudro/nirjas-engine` (daily edition engine)
- Live editions + APK releases: `Amiroudro/nirjas-editions`
  (Pages: https://amiroudro.github.io/nirjas-editions/editions/index.json)

## Current state (2026-12-24)

- **Source version 1.7.4+2025**, package `com.nirjas.app`, arm64 APK
  ~26 MB (hard limit <30 MB). Release APKs live in `nirjas-editions`
  GitHub Releases.
- v1.7.4 (released 2026-12-23): render-time story dedupe (each fact
  appears once), compact story-first page. The ২ মিনিট / বিস্তারিত
  length tiers return properly in the **next** build at Rudro's order —
  do not silently remove or re-add user-facing options.
- 2026-12-24 merge: GPT Codex commit `5fd75ccd` (offline article
  references / knowledge links, passport stamp persistence — see
  `KNOWLEDGE_2026-12-22.md`) audited and merged with v1.7.4.
  **This merged code is not in the released v1.7.4 APK yet**; the next
  build must bump the version (see "Upgrading / releasing").
- News detail content in Bengali by default; English only for settings
  and feature names/app chrome. Headings Bengali always.
- Dynamic UI Engine (`lib/ui_engine/`): schema/registry/renderer,
  design profiles, visual builder (FULL Home/Practice/Exam,
  LIMITED Vocab/English/Remember/Knowledge/Me — never display a
  screen as customizable if not implemented). Remember Knowledge
  Mosaic is default; Classic Cards preserved.
- Minimal dependencies, keep it that way: `shared_preferences`,
  `url_launcher`, `path_provider` (+ pinned `path_provider_android`),
  `flutter_local_notifications`; HTTP via `dart:io`. No new dependency
  without a hard reason.
- Docs: `BUILD_NOTES.md` (assumptions/language rules),
  `docs/APP_HISTORY_BN.md` (full Bengali build history, the old
  README), `ADOPT-2026-12-19.md`, `docs/p2-design-profiles/`,
  `docs/p3-visual-builder/`, `docs/phase7-shadow/`,
  `KNOWLEDGE_2026-12-22.md`, `docs/ASSETS_MANIFEST.md`.

## Repository layout

```
lib/            all Dart source (142 files: data, design, screens,
                services, state, ui_engine, utils, widgets)
android/        Android project (Kotlin MainActivity, morning-check
                job service, manifest, resources, Gradle config)
assets/         data JSON (ui-config, syllabus weights, signals, …),
                engine-rules, font licence text
test/           Dart test suite (golden PNGs are binary, off-repo)
tools/          validators, bundle fetch, release build gate
docs/           design/phase docs, asset manifest, app history
pubspec.yaml    version + dependencies + asset/font declarations
pubspec.lock    pinned dependency versions — keep committed
analysis_options.yaml
```

## Build from a clean checkout

### Toolchain (production versions)

| Tool | Version |
|---|---|
| Flutter | 3.35.7 (stable), Dart 3.9.2 |
| JDK | 17 (production: `JAVA_HOME=~/tools/jdk17`) |
| Android Gradle Plugin | 8.9.2 |
| Kotlin | 2.1.0 |
| Gradle wrapper | 8.11.1 |
| CMake (NDK) | 3.31.6 (pinned in `android/app/build.gradle`) |

`pubspec.yaml` requires Dart `>=3.4.0 <4.0.0`, Flutter `>=3.22.0`,
but build with the table above — newer Flutter needs dependency bumps
(e.g. `flutter_local_notifications` 19.x is pinned for Flutter 3.35).

On the production machine Flutter lives at `~/tools/flutter/bin`,
`GRADLE_USER_HOME=~/.gradle`, and Gradle needs IPv4 loopback:
`JAVA_TOOL_OPTIONS=-Djava.net.preferIPv4Stack=true` (the release
script sets this itself).

### Steps

```sh
git clone https://github.com/Amiroudro/nirjas-app.git
cd nirjas-app

# 1. Edition bundle (~25 MB, not in repo — see "Binary assets")
python3 tools/fetch_bundle.py

# 2. Binary assets (fonts, brand art, launcher icons, wrapper jar,
#    local-maven jars): copy from Rudro/Trisha's asset bundle and
#    verify against docs/ASSETS_MANIFEST.md (SHA-256 per file).

# 3. Dependencies + static analysis (must be clean)
flutter pub get
flutter analyze lib

# 4. Tests (relevant subset; full suite has known pre-existing
#    stale-fixture/golden failures — never claim all pass)
flutter test test/reference_index_test.dart test/reference_cards_test.dart \
             test/story_dedupe_test.dart test/story_layout_test.dart

# 5. Debug build — works WITHOUT the release keystore
flutter build apk --debug

# 6. Release build (arm64; report the size, must stay <30 MB)
flutter build apk --release --target-platform android-arm64
```

The full release gate is `tools/build_release.sh`: edition validator,
Bengali validator, version-sync check, `flutter analyze`, full tests,
split-per-ABI release build. A bad edition — or a missing validator —
fails the build closed. The Gradle `validateEditions` task hooks
`preReleaseBuild` as a backstop, so even a direct
`flutter build apk --release` is gated.

### Signing — read before building a release

- The release keystore (`sarangsho-plus-release.keystore`) and
  `keystore.properties` live **outside this repo**, held by
  Rudro/Trisha. They must never be committed (`.gitignore` covers
  both). Losing them means no Play Store updates ever again — only a
  new listing.
- Certificate identity (CN/O=Sarangsho Plus) must not be renamed; a
  new cert breaks updates for installed users.
- Without `keystore.properties` the release build falls back to the
  debug key so local builds work — **such an APK must never be
  shipped or distributed**: installing it over the real app fails
  signature checks, and uninstall-first destroys user progress.
- To sign a real release, place `keystore.properties` at the repo
  root pointing at the keystore (see `android/app/build.gradle`
  `signingConfigs.release`), build, then remove both from the tree.

## Binary assets (not in this repo)

Snapshot pushes to this repo are UTF-8 only (≤2,000 files, ≤16 MiB),
so binaries are held off-repo. `docs/ASSETS_MANIFEST.md` lists every
excluded binary with its size and SHA-256 for byte-exact verification.

| Group | How to obtain |
|---|---|
| Edition bundle `assets/editions/` (109 JSON, ~25 MB) | `python3 tools/fetch_bundle.py` — downloads from the live `nirjas-editions` Pages site and verifies index hashes. Re-run to refresh before a release. |
| Fonts `assets/fonts/*.ttf` (11 files) | OFL fonts: Anek Bangla, Atma, Gelasio, Noto Sans/Serif Bengali from Google Fonts; Lipishree + Kalpana picker fonts. Exact instances are in the asset bundle from Rudro/Trisha — verify SHA-256 against the manifest (upstream variable-font files are not byte-identical). Licence text ships in-repo: `assets/fonts/OFL-Gelasio.txt`. |
| Brand art `assets/brand/nirjas-about-square.jpg` | Rudro's own artwork — asset bundle only. |
| Launcher icons `android/.../mipmap-*/*.png` (20 files) | Asset bundle. Do NOT run `tools/generate_icon.py` — superseded, it draws the old identity. |
| `android/gradle/wrapper/gradle-wrapper.jar` | Regenerate: `gradle wrapper --gradle-version 8.11.1` in `android/`, or copy from the bundle. |
| `android/local-maven/**/*.jar/.aar` | Vendored artifacts for `flutter_local_notifications` (androidx.media, desugar) so builds don't depend on Google Maven reachability. Online builds can resolve the same artifacts from `google()`/`mavenCentral()` (already in `android/build.gradle`); the `.pom` files are in-repo. |
| Golden images `test/goldens/*.png` | Regenerate: `flutter test --update-goldens`. |

Everything else needed to build **is** in the repo: all of `lib/`,
`android/` text config and Kotlin/Java sources, `assets/` data JSON,
`pubspec.yaml` + `pubspec.lock`, `analysis_options.yaml`, tests,
tools, and docs.

## Upgrading / releasing a new version

1. Make the change. Zero regression: default profile = current UI;
   appearance ≠ actions (stable IDs + action bindings); live updates,
   no restart; versioned/validated persistence with fallback.
2. Refresh the bundle: `python3 tools/fetch_bundle.py`, then
   `python3 tools/validate_editions.py` and
   `dart tools/validate_bangla.dart` must pass.
3. Bump the version in **both** places, keeping them in sync:
   `pubspec.yaml` `version: X.Y.Z+NNNN` and
   `lib/services/app_update_service.dart` `currentVersionCode = NNNN`.
   (`tools/build_release.sh` fails the build if they disagree.)
4. `flutter analyze lib` clean; run the relevant tests; eye-read the
   Bengali on a full story page — a gate pass alone is not proof.
5. Build the signed arm64 release APK (keystore from Rudro/Trisha,
   see above), confirm <30 MB, and publish it as a GitHub Release in
   `Amiroudro/nirjas-editions`. Update that repo's
   `app/version.json` so installed apps offer the update.
6. Push the source here so this repo always matches the shipped app.

## Rules

- Editorial identity: distinctive newspaper-learning product — never a
  generic Flutter template / AI SaaS dashboard look. Readability,
  performance, accessibility never sacrificed for a screenshot. Real
  phone screenshots govern over golden tests.
- Adaptive layouts size to content; no ellipsis on essential content.
  Headwords Title Case in display, lowercase in data.
- Never invent facts/numbers/statistics in app content. Remember
  visualizations only when data supports them; percentage semantics
  strict (share-of-total = donut, growth = indicator).
- **Publishing automation:** GitHub workflows in this repo are
  DISABLED and must stay disabled unless Rudro explicitly says
  otherwise. Only one engine publishes editions at a time, and it is
  not this repo.
- Free-only: no paid APIs/hosting, no card. No proprietary fonts.
  No login, ever.
