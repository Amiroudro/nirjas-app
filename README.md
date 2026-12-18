# Nirjas Android

A Bangla-first editorial intelligence and exam-preparation app for Bangladesh.

The **দৈনিক সংস্করণ** card opens a live bilingual reader. The [engine](https://github.com/Amiroudro/nirjas-engine) prepares a mobile edition from approved published material. Android reads the [delivery channel](https://raw.githubusercontent.com/Amiroudro/nirjas-engine/delivery/latest.json) over HTTPS. It does not scrape newspapers.

See the [0.2.0 upgrade report and publisher results](https://github.com/Amiroudro/nirjas-engine/blob/main/UPGRADE_REPORT.md) and [delivery instructions](https://github.com/Amiroudro/nirjas-engine/blob/main/docs/DAILY.md).

## Using the daily reader

1. Open **দৈনিক সংস্করণ** from Home. The card shows the date and marks offline content.
2. Switch between বাংলা and English. News shows the original sources and any comparison signals. Single-source stories have no independent match.
3. Use Words for definitions and examples. Quiz gives four choices, an explanation and a score. Restart clears the current answers.
4. Use Refresh to check for a newer edition. The reader also refreshes at entry and on resume after 15 minutes. It checks the digest, publication status, structure and date before replacing the local copy. If offline, it falls back to the newest valid cached or bundled edition.

## Verified Android build

[Signed 0.2.0 APK archive](https://github.com/Amiroudro/nirjas-app/actions/runs/50340367678/artifacts/17246681519) · [Build and verification](https://github.com/Amiroudro/nirjas-app/actions/runs/50340367678) · [Source](https://github.com/Amiroudro/nirjas-app/tree/76dc3fc1810d4f6fabd914b83a7eee62a0082e01)

Sign in to GitHub and extract the ZIP. GitHub lists the artifact expiry as 17 January 2027. The APK inside has SHA-256 `42647504e558663ae7a8af6923a5a803e1e8cfd31e2db445fc0a1b60573f9c24`. The normal Direct APK Release workflow remains manual. This build has no Play Store rollout.

## Product experience

Nirjas helps readers move from a reported event to understanding, context, and exam practice.

The app combines the daily reader with prototype screens for these tasks.
- First-run goals and topic interests
- Today briefing, Learn hub, feed, archive, edition and article reading
- Three-depth summaries, timelines, publication perspectives, sources
- Bangladesh and world affairs, topic detail, knowledge graph and data explorer
- Vocabulary, practice setup, question session, answer feedback and result shell
- Written practice, revision deck and study planning
- Search, saved items, notifications and profile
- Reading preferences, downloads, settings, help, about and feedback

This is an expanding screen inventory, not a required count. A route is added only when it represents a distinct user task or a necessary state. Related content should remain in a focused detail section when that is clearer than another page.

## Technical direction

- Kotlin + Jetpack Compose
- Material 3 and Navigation Compose
- Kotlin 2.0.21, Android Gradle Plugin 8.7.3, Gradle 8.9, JDK 17
- Semantic light/dark theme tokens in NirjasTheme.kt
- Unit and Compose instrumentation test dependencies
- GitHub Actions build, unit-test and emulator smoke-test workflow

Open the project in Android Studio, allow Gradle sync and run the app configuration on a device or emulator. The Gradle Wrapper is committed and the GitHub Actions workflow uses it. The routine pull-request workflow runs JVM tests, compiles the Android instrumentation test APK, and assembles debug and unsigned release APKs. The [API 28 emulator run](https://github.com/Amiroudro/nirjas-app/actions/runs/50338572122) used KVM acceleration and passed all 47 instrumentation tests.

## Design principles

- Bengali-first typography with readable line-height choices; font fallback, enlarged text and device rendering still require a hardware accessibility pass.
- A restrained ink / warm-paper / deep-teal palette; no generic gradient-heavy dashboard.
- Strong editorial hierarchy: headlines, metadata, evidence, context and learning actions remain distinct.
- Reading surfaces prioritize line length, contrast, spacing and adjustable text size.
- Charts show units, periods, source and whether values are preliminary or revised.
- Never display invented progress, source comparisons, ratings or learning analytics.
- Every interactive control must work or be visibly disabled with a clear reason.
- Respect system font scaling, reduced motion, TalkBack semantics and 48dp touch targets.

## Product and UX documentation

- [Product brief](PRODUCT.md)
- [Design system](DESIGN.md)
- [Screen architecture](docs/SCREEN_ARCHITECTURE.md)
- [UX state contract](docs/UX_STATES.md)

## Current limitations

The daily reader is connected. Other screens still include labelled samples. Account sync, push notifications, live knowledge-graph data and production analytics remain outside this release. Several settings are saved locally. Physical-device visual and accessibility checks remain outstanding.

## Related projects and guidance

- Editorial engine: [Amiroudro/nirjas-engine](https://github.com/Amiroudro/nirjas-engine)
- [UI UX Pro Max](https://github.com/nextlevelbuilder/ui-ux-pro-max-skill)
- [Impeccable](https://github.com/pbakaus/impeccable)
