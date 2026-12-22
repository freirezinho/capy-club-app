import UIKit

/// SnapKit-style namespace: `UIColor.ccb.activeFill`, `view.ccb.<extension>`.
public struct CCBNamespace<Base> {
	public let base: Base

	public init(_ base: Base) {
		self.base = base
	}
}

public protocol CCBCompatible {}

public extension CCBCompatible {
	/// Instance namespace (e.g. `view.ccb`).
	var ccb: CCBNamespace<Self> { CCBNamespace(self) }
	/// Type namespace (e.g. `UIColor.ccb`).
	static var ccb: CCBNamespace<Self.Type> { CCBNamespace(self) }
}

extension NSObject: CCBCompatible {}

public extension CCBNamespace where Base == UIColor.Type {
	/// Full active fill (workout day, primary buttons).
	var activeFill: UIColor { CCBColor.activeFill }
	/// Minimum Day ring. Non-text graphic (3:1 required); never used for text.
	var minimumDayRing: UIColor { CCBColor.minimumDayRing }
	var onActiveFill: UIColor { CCBColor.onActiveFill }
	var background: UIColor { CCBColor.background }
	var textPrimary: UIColor { CCBColor.textPrimary }
	var textSecondary: UIColor { CCBColor.textSecondary }
	var accentText: UIColor { CCBColor.accentText }
}
