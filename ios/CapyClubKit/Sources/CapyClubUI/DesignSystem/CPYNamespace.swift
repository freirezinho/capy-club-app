import UIKit

/// SnapKit-style namespace: `UIColor.cpy.activeFill`, `view.cpy.<extension>`.
public struct CPYNamespace<Base> {
	public let base: Base

	public init(_ base: Base) {
		self.base = base
	}
}

public protocol CPYCompatible {}

public extension CPYCompatible {
	/// Instance namespace (e.g. `view.cpy`).
	var cpy: CPYNamespace<Self> { CPYNamespace(self) }
	/// Type namespace (e.g. `UIColor.cpy`).
	static var cpy: CPYNamespace<Self.Type> { CPYNamespace(self) }
}

extension NSObject: CPYCompatible {}

public extension CPYNamespace where Base == UIColor.Type {
	/// Full active fill (workout day, primary buttons).
	var activeFill: UIColor { CPYColor.activeFill }
	/// Minimum Day ring. Non-text graphic (3:1 required); never used for text.
	var minimumDayRing: UIColor { CPYColor.minimumDayRing }
	var onActiveFill: UIColor { CPYColor.onActiveFill }
	var background: UIColor { CPYColor.background }
	var textPrimary: UIColor { CPYColor.textPrimary }
	var textSecondary: UIColor { CPYColor.textSecondary }
	var accentText: UIColor { CPYColor.accentText }
}
