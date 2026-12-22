import UIKit

/// Reduce Motion helpers: animate normally, or apply the end state instantly / cross-fade.
public enum CCBMotion {
	/// Override for tests; `nil` follows the system setting.
	public nonisolated(unsafe) static var reduceMotionOverride: Bool?

	public static var isReduceMotionEnabled: Bool {
		reduceMotionOverride ?? UIAccessibility.isReduceMotionEnabled
	}

	/// Runs `animations` with `duration`, or immediately when Reduce Motion is on.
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

	/// Spring/translation effects are replaced by a short cross-fade under Reduce Motion.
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
