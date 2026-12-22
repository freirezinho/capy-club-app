import SnapshotTesting
import UIKit

/// Golden harness (Swift Testing). Run with `TEST_RUNNER_RECORD_SNAPSHOTS=1` to (re)record goldens.
/// Standard viewport = iPhone 13 (390x844); compact = iPhone SE (375x667), per TDD §Testing.
enum Golden {
	enum Viewport: String, CaseIterable {
		case standard
		case compact

		var config: ViewImageConfig {
			switch self {
			case .standard: return .iPhone13
			case .compact: return .iPhoneSe
			}
		}
	}

	static var isRecording: Bool {
		ProcessInfo.processInfo.environment["RECORD_SNAPSHOTS"] == "1"
	}
}

/// Snapshots `controller` at each viewport in light and dark mode.
/// Pass `testName` explicitly: it determines the golden file name.
@MainActor
func assertGolden(
	_ controller: @autoclosure () -> UIViewController,
	named name: String,
	viewports: [Golden.Viewport] = Golden.Viewport.allCases,
	file: StaticString = #filePath,
	testName: String,
	line: UInt = #line
) {
	for viewport in viewports {
		for style in [UIUserInterfaceStyle.light, .dark] {
			let traits = UITraitCollection(userInterfaceStyle: style)
			assertSnapshot(
				of: controller(),
				as: .image(on: viewport.config, precision: 0.98, perceptualPrecision: 0.98, traits: traits),
				named: "\(name).\(viewport.rawValue).\(style == .dark ? "dark" : "light")",
				record: Golden.isRecording ? .all : nil,
				file: file,
				testName: testName,
				line: line
			)
		}
	}
}
