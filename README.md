# CapyClub

Local-first mobile fitness gamification app built around a capybara companion — no social competition, no guilt streaks, no backend.

Remote repository: https://github.com/freirezinho/capy-club-app

## Repository Layout

```text
.
├── shared/                 # Kotlin Multiplatform (KMP) core & SQLDelight
├── ios/                    # UIKit (VIP + Router), WidgetKit & ActivityKit
├── android/                # Jetpack Compose + MVVM + Clean
├── fastlane/
│   ├── Appfile             # Env-driven app & team identifiers
│   ├── Matchfile           # Match config (enabled before iOS launch)
│   ├── Fastfile            # Local/CI lanes (no Apple account required)
│   └── lanes/
│       └── publishing.rb   # Signing, Match, TestFlight & App Store lanes
└── .github/workflows/
    └── ci.yml              # GitHub Actions CI (tool validation, SwiftLint, ktlint)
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

### Signing & Publishing Lanes (Deferred Until Launch)

No Apple Developer account is connected yet. Certificate management (`match`), TestFlight (`beta`), and App Store Connect (`release`) lanes are isolated in [`fastlane/lanes/publishing.rb`](fastlane/lanes/publishing.rb) and require the environment variables documented in [`.env.example`](.env.example).

Revisit and enable those lanes before the iOS launch.
