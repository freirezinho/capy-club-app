import UIKit

/// Animation helpers that honor the Reduce Motion accessibility setting.
public enum CPYMotion {
	/// Overrides `UIAccessibility.isReduceMotionEnabled` when non-nil (for tests and previews).
	public nonisolated(unsafe) static var reduceMotionOverride: Bool?

	/// Effective Reduce Motion state, preferring `reduceMotionOverride` when set.
	public static var isReduceMotionEnabled: Bool {
		reduceMotionOverride ?? UIAccessibility.isReduceMotionEnabled
	}

	/// Runs `animations` immediately when Reduce Motion is enabled, or animated over `duration` seconds otherwise.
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

	/// Performs a cross-dissolve transition on `view`, shortening duration to `0.15 s` when Reduce Motion is enabled.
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
