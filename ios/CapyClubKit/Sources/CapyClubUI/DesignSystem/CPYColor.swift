import UIKit

/// Design tokens. Every text/background pair below is verified >= WCAG AA (4.5:1) in `ContrastTests`.
/// `#C4522E` (full active fill) and `#E26D47` (Minimum Day ring) come from TDD §Calendar Precedence.
enum CPYColor {
	enum Hex {
		static let activeFill: UInt32 = 0xC4522E
		static let minimumDayRing: UInt32 = 0xE26D47
		static let background: UInt32 = 0xFFF8F0
		static let backgroundDark: UInt32 = 0x1E1612
		static let textPrimary: UInt32 = 0x2B1D16
		static let textPrimaryDark: UInt32 = 0xFFF8F0
		static let textSecondary: UInt32 = 0x5C4A3F
		static let textSecondaryDark: UInt32 = 0xD9C8BB
		static let onActiveFill: UInt32 = 0xFFFFFF
		/// Active-fill hue darkened for text on the light background (#C4522E alone is 4.34:1).
		static let accentTextLight: UInt32 = 0xB04526
		/// Active fill used as text/icon on dark surfaces (lightened to keep >= 4.5:1).
		static let activeFillOnDark: UInt32 = 0xF08A68
	}

	/// Full active fill (workout day, primary buttons).
	static let activeFill = UIColor(hex: Hex.activeFill)
	/// Minimum Day ring. Non-text graphic (3:1 required); never used for text.
	static let minimumDayRing = UIColor(hex: Hex.minimumDayRing)
	static let onActiveFill = UIColor(hex: Hex.onActiveFill)

	static let background = dynamic(light: Hex.background, dark: Hex.backgroundDark)
	static let textPrimary = dynamic(light: Hex.textPrimary, dark: Hex.textPrimaryDark)
	static let textSecondary = dynamic(light: Hex.textSecondary, dark: Hex.textSecondaryDark)
	static let accentText = dynamic(light: Hex.accentTextLight, dark: Hex.activeFillOnDark)

	private static func dynamic(light: UInt32, dark: UInt32) -> UIColor {
		UIColor { traits in
			UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
		}
	}
}

public extension UIColor {
	convenience init(hex: UInt32, alpha: CGFloat = 1) {
		self.init(
			red: CGFloat((hex >> 16) & 0xFF) / 255,
			green: CGFloat((hex >> 8) & 0xFF) / 255,
			blue: CGFloat(hex & 0xFF) / 255,
			alpha: alpha
		)
	}
}

/// WCAG 2.x contrast math.
enum CPYContrast {
	static func luminance(hex: UInt32) -> Double {
		func channel(_ shift: UInt32) -> Double {
			let value = Double((hex >> shift) & 0xFF) / 255
			return value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
		}
		return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
	}

	static func ratio(_ first: UInt32, _ second: UInt32) -> Double {
		let lumA = luminance(hex: first)
		let lumB = luminance(hex: second)
		return (max(lumA, lumB) + 0.05) / (min(lumA, lumB) + 0.05)
	}
}
