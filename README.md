# CapyClub

Local-first mobile fitness gamification app built around a capybara companion — no social competition, no guilt streaks, no backend.

Remote repository: https://github.com/freirezinho/capy-club-app

See [`docs/TDD.md`](docs/TDD.md) for the full architecture, data model, state engines, and PR plan.

## Repository Layout

```text
.
├── shared/                 # Kotlin Multiplatform (KMP) core & SQLDelight (PR 1+)
├── ios/                    # UIKit (VIP + Router), WidgetKit & ActivityKit (PR 4a+)
├── android/                # Jetpack Compose + MVVM + Clean (PR 12a+)
├── fastlane/
│   ├── Appfile             # Env-driven app & team identifiers
│   ├── Matchfile           # Match config (enabled in PR 9b)
│   ├── Fastfile            # Local/CI lanes (no Apple account required)
│   └── lanes/
│       └── publishing.rb   # Signing, Match, TestFlight & App Store lanes (PR 9b)
├── .github/workflows/
│   └── ci.yml              # GitHub Actions CI (tool validation, SwiftLint, ktlint)
└── docs/
    └── TDD.md              # Technical Design Document & PR roadmap
```

## Tooling & Linting

- **Swift:** Configured via [`.swiftlint.yml`](.swiftlint.yml) (`swiftlint lint --strict --config .swiftlint.yml`).
- **Kotlin / KMP:** Configured via [`.editorconfig`](.editorconfig) (read natively by `ktlint`).
- **Fastlane:** Installed via `bundle install` using [`Gemfile`](Gemfile).

### Local Lanes (No Apple Developer Account Required)

```bash
bundle exec fastlane ios doctor
bundle exec fastlane ios lint
bundle exec fastlane ios test
```

### Signing & Publishing Lanes (Deferred to PR 9b)

No Apple Developer account is connected yet. Certificate management (`match`), TestFlight (`beta`), and App Store Connect (`release`) lanes are isolated in [`fastlane/lanes/publishing.rb`](fastlane/lanes/publishing.rb) and require the environment variables documented in [`.env.example`](.env.example).

Revisit and enable those lanes in **PR 9b: Apple Developer Signing, Match & Publishing Lanes** right before **PR 10: Pre-Launch Polish & v0.9.1 Release**.
