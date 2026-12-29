import CapyClubShared
import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Abstraction over `WidgetCenter.shared.reloadAllTimelines()` for testable publishing.
public protocol CPYWidgetTimelineReloader: Sendable {
	/// Requests WidgetKit to reload all timelines belonging to the host app.
	func reloadAllTimelines()
}

/// Production ``CPYWidgetTimelineReloader`` backed by `WidgetCenter.shared`.
public struct CPYSystemWidgetTimelineReloader: CPYWidgetTimelineReloader {
	/// Creates a system timeline reloader.
	public init() {}

	public func reloadAllTimelines() {
		#if canImport(WidgetKit)
		WidgetCenter.shared.reloadAllTimelines()
		#endif
	}
}

/// Persists updated widget snapshots and triggers WidgetKit timeline reloads.
public struct CPYWidgetSnapshotPublisher: Sendable {
	/// Underlying App Group snapshot store.
	public let store: CPYWidgetSnapshotStore
	private let reloader: CPYWidgetTimelineReloader

	/// Creates a publisher writing to `store` and notifying `reloader`.
	public init(
		store: CPYWidgetSnapshotStore,
		reloader: CPYWidgetTimelineReloader = CPYSystemWidgetTimelineReloader()
	) {
		self.store = store
		self.reloader = reloader
	}

	/// Atomically writes `payload` and asks WidgetKit to reload all timelines.
	public func publish(_ payload: CPYWidgetSnapshotPayload) throws {
		try store.write(payload)
		reloader.reloadAllTimelines()
	}

	/// Converts a KMP `CPYWidgetSnapshot` to a wire payload, writes it, and triggers a reload.
	public func publish(_ snapshot: CPYWidgetSnapshot) throws {
		try publish(CPYWidgetSnapshotPayload(kmp: snapshot))
	}

	/// Builds a fresh snapshot via KMP `CPYBuildWidgetSnapshotUseCase`, persists it, and reloads timelines.
	@discardableResult
	public func refresh(
		using useCase: CPYBuildWidgetSnapshotUseCase,
		request: CPYBuildWidgetSnapshotRequest
	) throws -> CPYWidgetSnapshotPayload {
		let snapshot = useCase.execute(request: request)
		let payload = CPYWidgetSnapshotPayload(kmp: snapshot)
		try publish(payload)
		return payload
	}
}

/// Adapts ``CPYWidgetSnapshotPublisher`` to KMP's `CPYWidgetSnapshotHook` callback interface.
public final class CPYWidgetSnapshotHookAdapter: NSObject, CPYWidgetSnapshotHook, Sendable {
	private let publisher: CPYWidgetSnapshotPublisher
	private let onError: (@Sendable (Error) -> Void)?

	/// Creates a hook adapter forwarding updates to `publisher`.
	public init(
		publisher: CPYWidgetSnapshotPublisher,
		onError: (@Sendable (Error) -> Void)? = nil
	) {
		self.publisher = publisher
		self.onError = onError
	}

	public func onSnapshotUpdated(snapshot: CPYWidgetSnapshot) {
		do {
			try publisher.publish(snapshot)
		} catch {
			onError?(error)
		}
	}
}
