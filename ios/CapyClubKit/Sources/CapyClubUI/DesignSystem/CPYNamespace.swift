import UIKit

/// Namespace wrapper used to expose CapyClub extensions via `.cpy`.
public struct CPYNamespace<Base> {
	/// Underlying value or metatype being extended.
	public let base: Base

	/// Wraps `base` in a `CPYNamespace`.
	public init(_ base: Base) {
		self.base = base
	}
}

/// Marker protocol granting conforming types access to the `.cpy` extension namespace.
public protocol CPYCompatible {}

public extension CPYCompatible {
	/// Instance-level `.cpy` extension namespace.
	var cpy: CPYNamespace<Self> { CPYNamespace(self) }
	/// Type-level `.cpy` extension namespace.
	static var cpy: CPYNamespace<Self.Type> { CPYNamespace(self) }
}

extension NSObject: CPYCompatible {}

public extension CPYNamespace where Base == UIColor.Type {
	/// Primary interactive fill color.
	var activeFill: UIColor { CPYColor.activeFill }
	/// Ring highlight color for minimum-day progress indicators.
	var minimumDayRing: UIColor { CPYColor.minimumDayRing }
	/// Foreground color rendered on top of `activeFill`.
	var onActiveFill: UIColor { CPYColor.onActiveFill }
	/// Adaptive surface background color for light and dark appearances.
	var background: UIColor { CPYColor.background }
	/// Adaptive primary text color.
	var textPrimary: UIColor { CPYColor.textPrimary }
	/// Adaptive secondary text color.
	var textSecondary: UIColor { CPYColor.textSecondary }
	/// Adaptive accent text color tuned for contrast on `background`.
	var accentText: UIColor { CPYColor.accentText }

	/// Creates a color from a 24-bit RGB hex literal (`0xRRGGBB`) and optional alpha (`0...1`).
	func color(hex: UInt32, alpha: CGFloat = 1) -> UIColor {
		UIColor(
			red: CGFloat((hex >> 16) & 0xFF) / 255,
			green: CGFloat((hex >> 8) & 0xFF) / 255,
			blue: CGFloat(hex & 0xFF) / 255,
			alpha: alpha
		)
	}
}
