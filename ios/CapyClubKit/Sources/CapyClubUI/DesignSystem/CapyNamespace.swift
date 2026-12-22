import UIKit

/// SnapKit-style namespace: `UIColor.capy.activeFill`, `view.capy.<extension>`.
public struct CapyNamespace<Base> {
	public let base: Base

	public init(_ base: Base) {
		self.base = base
	}
}

public protocol CapyCompatible {}

public extension CapyCompatible {
	/// Instance namespace (e.g. `view.capy`).
	var capy: CapyNamespace<Self> { CapyNamespace(self) }
	/// Type namespace (e.g. `UIColor.capy`).
	static var capy: CapyNamespace<Self.Type> { CapyNamespace(self) }
}

extension NSObject: CapyCompatible {}

public extension CapyNamespace where Base == UIColor.Type {
	/// Full active fill (workout day, primary buttons).
	var activeFill: UIColor { CapyColor.activeFill }
	/// Minimum Day ring. Non-text graphic (3:1 required); never used for text.
	var minimumDayRing: UIColor { CapyColor.minimumDayRing }
	var onActiveFill: UIColor { CapyColor.onActiveFill }
	var background: UIColor { CapyColor.background }
	var textPrimary: UIColor { CapyColor.textPrimary }
	var textSecondary: UIColor { CapyColor.textSecondary }
	var accentText: UIColor { CapyColor.accentText }
}
