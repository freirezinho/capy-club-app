import Foundation

/// Shared App Group container defaults used by the host app and WidgetKit extension.
public enum CPYWidgetContainerDefaults {
	/// Default App Group identifier shared between host app and widgets.
	public static let appGroupIdentifier = "group.com.capyclub.app"
	/// Default JSON filename holding the serialized widget snapshot payload.
	public static let snapshotFileName = "widget_snapshot.json"
	/// Default `UserDefaults` key storing the last observed WidgetKit rendering mode.
	public static let renderingModeKey = "widget_rendering_mode"
}

/// Errors produced when resolving or persisting the shared widget snapshot container.
public enum CPYWidgetSnapshotStoreError: Error, Sendable, Equatable {
	/// The requested App Group container URL could not be resolved by the system.
	case appGroupContainerUnavailable(String)
}

/// Persists and reads ``CPYWidgetSnapshotPayload`` and `widgetRenderingMode` inside an App Group container.
public struct CPYWidgetSnapshotStore: Sendable {
	/// Root directory containing the serialized snapshot file.
	public let containerURL: URL
	/// Filename for the serialized JSON snapshot within ``containerURL``.
	public let snapshotFileName: String
	/// `UserDefaults` suite name used for lightweight metadata such as `widgetRenderingMode`.
	public let userDefaultsSuiteName: String
	/// Key under which `widgetRenderingMode` is persisted.
	public let renderingModeKey: String

	/// Full file URL pointing to the serialized widget snapshot JSON file.
	public var snapshotURL: URL {
		containerURL.appendingPathComponent(snapshotFileName, isDirectory: false)
	}

	/// Creates a store rooted at an explicit directory URL.
	public init(
		containerURL: URL,
		snapshotFileName: String = CPYWidgetContainerDefaults.snapshotFileName,
		userDefaultsSuiteName: String = CPYWidgetContainerDefaults.appGroupIdentifier,
		renderingModeKey: String = CPYWidgetContainerDefaults.renderingModeKey
	) {
		self.containerURL = containerURL
		self.snapshotFileName = snapshotFileName
		self.userDefaultsSuiteName = userDefaultsSuiteName
		self.renderingModeKey = renderingModeKey
	}

	/// Creates a store backed by the system App Group container for the given identifier.
	public static func appGroup(
		identifier: String = CPYWidgetContainerDefaults.appGroupIdentifier,
		snapshotFileName: String = CPYWidgetContainerDefaults.snapshotFileName,
		renderingModeKey: String = CPYWidgetContainerDefaults.renderingModeKey
	) throws -> CPYWidgetSnapshotStore {
		guard let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier) else {
			throw CPYWidgetSnapshotStoreError.appGroupContainerUnavailable(identifier)
		}
		return CPYWidgetSnapshotStore(
			containerURL: url,
			snapshotFileName: snapshotFileName,
			userDefaultsSuiteName: identifier,
			renderingModeKey: renderingModeKey
		)
	}

	/// Atomically writes `payload` as JSON with `completeUntilFirstUserAuthentication` protection.
	public func write(_ payload: CPYWidgetSnapshotPayload) throws {
		let fileManager = FileManager.default
		try fileManager.createDirectory(at: containerURL, withIntermediateDirectories: true)
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.sortedKeys]
		let data = try encoder.encode(payload)
		try data.write(to: snapshotURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
		try? fileManager.setAttributes(
			[.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
			ofItemAtPath: snapshotURL.path
		)
	}

	/// Reads and decodes the currently persisted snapshot payload, or returns `nil` when absent or unreadable.
	public func read() -> CPYWidgetSnapshotPayload? {
		guard let data = try? Data(contentsOf: snapshotURL) else {
			return nil
		}
		return try? JSONDecoder().decode(CPYWidgetSnapshotPayload.self, from: data)
	}

	/// Reads the persisted snapshot payload, falling back to a pre-onboarding state when unavailable.
	public func readOrPreOnboarding(
		mascotName: String = "Capy",
		weeklyGoal: Int = 3,
		tier: CPYWidgetSubscriptionTier = .free
	) -> CPYWidgetSnapshotPayload {
		guard let existing = read() else {
			return .preOnboarding(mascotName: mascotName, weeklyGoal: weeklyGoal, tier: tier)
		}
		return existing
	}

	/// Persists the last observed WidgetKit rendering mode for host-app telemetry syncing.
	public func writeRenderingMode(_ renderingMode: String) {
		UserDefaults(suiteName: userDefaultsSuiteName)?.set(renderingMode, forKey: renderingModeKey)
	}

	/// Reads the last observed WidgetKit rendering mode, or `nil` if none has been recorded.
	public func readRenderingMode() -> String? {
		UserDefaults(suiteName: userDefaultsSuiteName)?.string(forKey: renderingModeKey)
	}
}
