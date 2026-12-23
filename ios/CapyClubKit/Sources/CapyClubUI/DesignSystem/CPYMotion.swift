import UIKit

public enum CPYMotion {
	public nonisolated(unsafe) static var reduceMotionOverride: Bool?

	public static var isReduceMotionEnabled: Bool {
		reduceMotionOverride ?? UIAccessibility.isReduceMotionEnabled
	}

	public static func animate(
		duration: TimeInterval = 0.3,
		options: UIView.AnimationOptions = [.curveEaseInOut],
		animations: @escaping () -> Void,
		completion: ((Bool) -> Void)? = nil
	) {
		guard !isReduceMotionEnabled else {
			animations()
			completion?(true)
			return
		}
		UIView.animate(withDuration: duration, delay: 0, options: options, animations: animations, completion: completion)
	}

	public static func transition(
		_ view: UIView,
		duration: TimeInterval = 0.3,
		changes: @escaping () -> Void
	) {
		let effective = isReduceMotionEnabled ? 0.15 : duration
		UIView.transition(
			with: view,
			duration: effective,
			options: isReduceMotionEnabled ? [.transitionCrossDissolve] : [.transitionCrossDissolve, .allowAnimatedContent],
			animations: changes
		)
	}
}
