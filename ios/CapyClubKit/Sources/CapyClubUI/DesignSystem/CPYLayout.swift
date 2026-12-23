import UIKit

/// Shared layout spacing scale in points.
public enum CPYSpacing {
	/// Extra-small spacing token (`4 pt`).
	public static let xs: CGFloat = 4
	/// Small spacing token (`8 pt`).
	public static let sm: CGFloat = 8
	/// Medium spacing token (`16 pt`).
	public static let md: CGFloat = 16
	/// Large spacing token (`24 pt`).
	public static let lg: CGFloat = 24
	/// Extra-large spacing token (`32 pt`).
	public static let xl: CGFloat = 32
	/// Minimum accessible touch target dimension (`44 pt`).
	public static let minTouchTarget: CGFloat = 44
}

/// Dynamic Type-scaled font helpers.
public enum CPYFont {
	/// Returns a system font scaled with `UIFontMetrics` for the given text style and weight.
	public static func scaled(_ style: UIFont.TextStyle, weight: UIFont.Weight = .regular) -> UIFont {
		let base = UIFont.preferredFont(forTextStyle: style)
		let font = UIFont.systemFont(ofSize: base.pointSize, weight: weight)
		return UIFontMetrics(forTextStyle: style).scaledFont(for: font)
	}
}
