// swift-tools-version:5.9
import PackageDescription

let package = Package(
	name: "CapyClubKit",
	defaultLocalization: "en",
	platforms: [.iOS(.v16)],
	products: [
		.library(name: "CapyClubUI", targets: ["CapyClubUI"])
	],
	dependencies: [
		.package(url: "https://github.com/pointfreeco/swift-snapshot-testing", from: "1.17.0")
	],
	targets: [
		.target(
			name: "CapyClubUI",
			resources: [.process("Resources")]
		),
		.testTarget(
			name: "CapyClubUITests",
			dependencies: [
				"CapyClubUI",
				.product(name: "SnapshotTesting", package: "swift-snapshot-testing")
			],
			exclude: ["__Snapshots__"]
		)
	]
)
