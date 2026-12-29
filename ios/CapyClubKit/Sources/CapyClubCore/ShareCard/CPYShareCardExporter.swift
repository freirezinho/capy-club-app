import CapyClubShared
import CapyClubUI
import Foundation
import UIKit

/// Result reported when the system share sheet finishes or is dismissed.
public struct CPYShareSheetOutcome: Equatable, Sendable {
	/// Whether the user completed sharing to a destination.
	public let completed: Bool
	/// Raw activity identifier of the chosen share destination, or `nil` if cancelled.
	public let destinationType: String?

	/// Creates a share sheet completion outcome.
	public init(completed: Bool, destinationType: String?) {
		self.completed = completed
		self.destinationType = destinationType
	}
}

/// Injectable abstraction over `UIActivityViewController` presentation for sharing exported cards.
@MainActor
public protocol CPYShareSheetPresenting {
	/// Presents the share sheet with `items` from `presenter` and invokes `completion` on dismissal.
	func presentShareSheet(
		items: [Any],
		from presenter: UIViewController,
		completion: @escaping @MainActor (CPYShareSheetOutcome) -> Void
	)
}

/// Production ``CPYShareSheetPresenting`` backed by `UIActivityViewController`.
@MainActor
public struct CPYSystemShareSheetPresenter: CPYShareSheetPresenting {
	/// Creates a system share sheet presenter.
	public nonisolated init() {}

	/// Presents `UIActivityViewController` with `items` from `presenter`.
	public func presentShareSheet(
		items: [Any],
		from presenter: UIViewController,
		completion: @escaping @MainActor (CPYShareSheetOutcome) -> Void
	) {
		let activityController = UIActivityViewController(activityItems: items, applicationActivities: nil)
		activityController.popoverPresentationController?.sourceView = presenter.view
		activityController.completionWithItemsHandler = { activityType, completed, _, _ in
			let destination = completed ? activityType?.rawValue : nil
			let outcome = CPYShareSheetOutcome(completed: completed, destinationType: destination)
			Task { @MainActor in
				completion(outcome)
			}
		}
		presenter.present(activityController, animated: !CPYMotion.isReduceMotionEnabled)
	}
}

/// Renders a 9:16 shareable card offline, presents the share sheet, and emits KMP `ShareCardExported`.
@MainActor
public final class CPYShareCardExporter {
	private let renderer: CPYShareCardRenderer
	private let presenter: CPYShareSheetPresenting
	private let analytics: CPYAnalyticsProvider

	/// Creates a shareable card exporter with injectable renderer, share-sheet presenter, and KMP analytics provider.
	public init(
		renderer: CPYShareCardRenderer = CPYShareCardRenderer(),
		presenter: CPYShareSheetPresenting = CPYSystemShareSheetPresenter(),
		analytics: CPYAnalyticsProvider = CPYNoOpAnalyticsAdapter()
	) {
		self.renderer = renderer
		self.presenter = presenter
		self.analytics = analytics
	}

	/// Renders `payload` offline, presents the share sheet from `viewController`, and tracks the export outcome.
	@discardableResult
	public func export(
		payload: CPYShareCardPayload,
		surface: CPYShareCardSurface,
		from viewController: UIViewController,
		onComplete: (@MainActor (CPYShareSheetOutcome) -> Void)? = nil
	) -> UIImage {
		let image = renderer.renderImage(for: payload)
		presenter.presentShareSheet(items: [image], from: viewController) { [analytics] outcome in
			let normalizedDestination = outcome.completed ? outcome.destinationType : nil
			let normalizedOutcome = CPYShareSheetOutcome(
				completed: outcome.completed,
				destinationType: normalizedDestination
			)
			let event = CPYAnalyticsEventShareCardExported(
				surface: surface.rawValue,
				shareCompleted: normalizedOutcome.completed,
				destinationType: normalizedOutcome.destinationType
			)
			analytics.track(event: event)
			onComplete?(normalizedOutcome)
		}
		return image
	}
}
