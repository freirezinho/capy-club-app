import UIKit

public enum CapySpacing {
	public static let xs: CGFloat = 4
	public static let sm: CGFloat = 8
	public static let md: CGFloat = 16
	public static let lg: CGFloat = 24
	public static let xl: CGFloat = 32
	/// Minimum touch target (HIG).
	public static let minTouchTarget: CGFloat = 44
}

public enum CapyFont {
	/// Dynamic Type-aware font that scales with the user's content size category.
	public static func scaled(_ style: UIFont.TextStyle, weight: UIFont.Weight = .regular) -> UIFont {
		let base = UIFont.preferredFont(forTextStyle: style)
		let font = UIFont.systemFont(ofSize: base.pointSize, weight: weight)
		return UIFontMetrics(forTextStyle: style).scaledFont(for: font)
	}
}
