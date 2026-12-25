# CapyClubKit

SwiftPM package with the iOS UIKit VIP base, design tokens, L10n (EN + PT-BR), golden harness, and `CapyClubCore` KMP bridge.

Build and sync the simulator XCFramework before running `CapyClubKit` locally:

    ./gradlew :shared:syncIosSimulatorXCFramework

Then build or test the Swift package:

    cd ios/CapyClubKit
    xcodebuild test -scheme CapyClubKit-Package -destination "platform=iOS Simulator,name=iPhone 16 Pro,OS=18.4"
    # re-record goldens
    TEST_RUNNER_RECORD_SNAPSHOTS=1 xcodebuild test ... (then re-run without it)

Goldens are recorded on iPhone 16 Pro / iOS 18.4 (standard 390x844 + compact iPhone SE 375x667, light + dark).
