// swift-tools-version:5.9
import PackageDescription

let package = Package(
	name: "CapyClubKit",
	defaultLocalization: "en",
	platforms: [.iOS(.v16)],
	products: [
		.library(name: "CapyClubUI", targets: ["CapyClubUI"]),
		.library(name: "CapyClubCore", targets: ["CapyClubCore"])
	],
	dependencies: [
		.package(url: "https://github.com/pointfreeco/swift-snapshot-testing", from: "1.17.0")
	],
	targets: [
		.binaryTarget(
			name: "CapyClubShared",
			path: "Frameworks/CapyClubShared.xcframework"
		),
		.target(
			name: "CapyClubUI",
			resources: [.process("Resources")]
		),
		.target(
			name: "CapyClubCore",
			dependencies: [
				"CapyClubShared",
				"CapyClubUI"
			],
			linkerSettings: [
				.linkedLibrary("sqlite3")
			]
		),
		.testTarget(
			name: "CapyClubUITests",
			dependencies: [
				"CapyClubUI",
				.product(name: "SnapshotTesting", package: "swift-snapshot-testing")
			],
			exclude: ["__Snapshots__"]
		),
		.testTarget(
			name: "CapyClubCoreTests",
			dependencies: [
				"CapyClubCore",
				"CapyClubShared"
			]
		)
	]
)
