import Foundation
import UIKit

/// Routing contract for the Home VIP scene.
@MainActor
public protocol CPYHomeRoutingLogic: CPYRoutingLogic {
	/// Routes to the requested adaptive dock destination.
	func route(to destination: CPYHomeDockDestination)
	/// Presents the 2-tap today-only workout modality picker sheet.
	func routeToModalityPicker(
		title: String,
		subtitle: String,
		cancelTitle: String,
		options: [CPYHomeModalityOptionViewModel],
		onSelect: @escaping (CPYHomeWorkoutModality) -> Void
	)
}

/// Host callbacks invoked by ``CPYHomeRouter`` for adaptive dock navigation.
public struct CPYHomeRouterCallbacks {
	/// Invoked when the user taps Train Together.
	public var onOpenTrainTogether: (@MainActor () -> Void)?
	/// Invoked when the user taps Calendar.
	public var onOpenCalendar: (@MainActor () -> Void)?
	/// Invoked when the user taps Club Album.
	public var onOpenClubAlbum: (@MainActor () -> Void)?
	/// Invoked when the user taps Storefront.
	public var onOpenStorefront: (@MainActor () -> Void)?
	/// Invoked when the user taps Settings.
	public var onOpenSettings: (@MainActor () -> Void)?
	/// Invoked when the user taps Pro Pass.
	public var onOpenProPass: (@MainActor () -> Void)?

	/// Creates a set of Home router callbacks.
	public init(
		onOpenTrainTogether: (@MainActor () -> Void)? = nil,
		onOpenCalendar: (@MainActor () -> Void)? = nil,
		onOpenClubAlbum: (@MainActor () -> Void)? = nil,
		onOpenStorefront: (@MainActor () -> Void)? = nil,
		onOpenSettings: (@MainActor () -> Void)? = nil,
		onOpenProPass: (@MainActor () -> Void)? = nil
	) {
		self.onOpenTrainTogether = onOpenTrainTogether
		self.onOpenCalendar = onOpenCalendar
		self.onOpenClubAlbum = onOpenClubAlbum
		self.onOpenStorefront = onOpenStorefront
		self.onOpenSettings = onOpenSettings
		self.onOpenProPass = onOpenProPass
	}
}

/// Pure UI VIP router coordinating Home dock navigation and modal sheets.
@MainActor
public final class CPYHomeRouter: CPYRouter<CPYHomeViewController>, CPYHomeRoutingLogic {
	/// Navigation callbacks registered by the host coordinator.
	public var callbacks: CPYHomeRouterCallbacks

	/// Creates a Home router with optional `callbacks`.
	public init(
		viewController: CPYHomeViewController? = nil,
		callbacks: CPYHomeRouterCallbacks = CPYHomeRouterCallbacks()
	) {
		self.callbacks = callbacks
		super.init(viewController: viewController)
	}

	/// Dispatches navigation for `destination` to the corresponding host callback.
	public func route(to destination: CPYHomeDockDestination) {
		switch destination {
		case .trainTogether: callbacks.onOpenTrainTogether?()
		case .calendar: callbacks.onOpenCalendar?()
		case .clubAlbum: callbacks.onOpenClubAlbum?()
		case .storefront: callbacks.onOpenStorefront?()
		case .settings: callbacks.onOpenSettings?()
		case .proPass: callbacks.onOpenProPass?()
		}
	}

	/// Presents the 2-tap today-only modality picker sheet modally.
	public func routeToModalityPicker(
		title: String,
		subtitle: String,
		cancelTitle: String,
		options: [CPYHomeModalityOptionViewModel],
		onSelect: @escaping (CPYHomeWorkoutModality) -> Void
	) {
		let sheet = CPYHomeModalityPickerViewController(
			title: title,
			subtitle: subtitle,
			cancelTitle: cancelTitle,
			options: options,
			onSelect: onSelect
		)
		if let presentation = sheet.sheetPresentationController {
			presentation.detents = [.medium(), .large()]
			presentation.prefersGrabberVisible = true
		}
		viewController?.present(sheet, animated: !CPYMotion.isReduceMotionEnabled)
	}
}
