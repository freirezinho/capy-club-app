import UIKit

public struct CPYNamespace<Base> {
	public let base: Base

	public init(_ base: Base) {
		self.base = base
	}
}

public protocol CPYCompatible {}

public extension CPYCompatible {
	var cpy: CPYNamespace<Self> { CPYNamespace(self) }
	static var cpy: CPYNamespace<Self.Type> { CPYNamespace(self) }
}

extension NSObject: CPYCompatible {}

public extension CPYNamespace where Base == UIColor.Type {
	var activeFill: UIColor { CPYColor.activeFill }
	var minimumDayRing: UIColor { CPYColor.minimumDayRing }
	var onActiveFill: UIColor { CPYColor.onActiveFill }
	var background: UIColor { CPYColor.background }
	var textPrimary: UIColor { CPYColor.textPrimary }
	var textSecondary: UIColor { CPYColor.textSecondary }
	var accentText: UIColor { CPYColor.accentText }
}
