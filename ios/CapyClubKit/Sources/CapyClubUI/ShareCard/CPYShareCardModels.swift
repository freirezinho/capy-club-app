import CoreGraphics
import Foundation
import UIKit

/// Canonical geometry constants for the offline 9:16 shareable card canvas and compositing stage.
public enum CPYShareCardMetrics {
	/// Logical point dimensions for the 9:16 card view (`360×640 pt`).
	public static let canvasSize = CGSize(width: 360, height: 640)
	/// Backing pixel scale factor (`@3x`), yielding `1080×1920` output pixels.
	public static let renderScale: CGFloat = 3.0
	/// Canonical exported pixel dimensions (`1080×1920 px`).
	public static let exportPixelSize = CGSize(width: 1080, height: 1920)
	/// Logical point dimensions of the centered mascot compositing stage (`260×260 pt`).
	public static let stageSize = CGSize(width: 260, height: 260)
	/// Reference draw order of the mascot silhouette; lower `zIndex` draws behind and higher draws above.
	public static let mascotZIndex = 0
}

/// Cosmetic slot determining procedural artwork routing and default layer ordering.
public enum CPYShareCardLayerSlot: String, Equatable, Sendable {
	/// Background scene layer composited behind the mascot silhouette by default.
	case scene
	/// Head accessory layer composited in front of the mascot silhouette by default.
	case head
}

/// Pure rendering instruction for compositing a single cosmetic layer onto the share card stage.
public struct CPYShareCardRenderLayer: Equatable, Sendable {
	/// Slot kind used for procedural artwork routing and sizing.
	public let slot: CPYShareCardLayerSlot
	/// Stable cosmetic item identifier used for accessibility labels and deterministic tie-breaking.
	public let itemId: String
	/// Bundled or procedural vector asset identifier for offline rendering.
	public let assetName: String
	/// Draw order relative to the mascot silhouette (`0`); lower values draw behind, higher values draw in front.
	public let zIndex: Int
	/// Precomputed affine transform combining translation, clockwise rotation, and uniform scale.
	public let transform: CGAffineTransform

	/// Creates a pure share card render layer.
	public init(
		slot: CPYShareCardLayerSlot,
		itemId: String,
		assetName: String,
		zIndex: Int,
		transform: CGAffineTransform = .identity
	) {
		self.slot = slot
		self.itemId = itemId
		self.assetName = assetName
		self.zIndex = zIndex
		self.transform = transform
	}
}

/// Color palette values backing a shareable card visual theme.
public struct CPYShareCardPalette: Equatable, Sendable {
	/// Primary card canvas background color as 24-bit RGB hex.
	public let backgroundHex: UInt32
	/// Secondary elevated surface color as 24-bit RGB hex.
	public let surfaceHex: UInt32
	/// Primary headline and mascot name color as 24-bit RGB hex.
	public let foregroundHex: UInt32
	/// Secondary caption and stage badge text color as 24-bit RGB hex.
	public let secondaryForegroundHex: UInt32
	/// Accent pill fill and highlight color as 24-bit RGB hex.
	public let accentHex: UInt32
	/// Foreground text color rendered on top of ``accentHex`` as 24-bit RGB hex.
	public let onAccentHex: UInt32
	/// Discrete bottom watermark text color as 24-bit RGB hex.
	public let watermarkHex: UInt32
	/// Soft backdrop halo behind the mascot stage as 24-bit RGB hex.
	public let stageHaloHex: UInt32
	/// Mascot silhouette body fill color as 24-bit RGB hex.
	public let mascotBodyHex: UInt32
	/// Mascot silhouette facial and outline detail color as 24-bit RGB hex.
	public let mascotDetailHex: UInt32

	/// Creates a shareable card color palette.
	public init(
		backgroundHex: UInt32,
		surfaceHex: UInt32,
		foregroundHex: UInt32,
		secondaryForegroundHex: UInt32,
		accentHex: UInt32,
		onAccentHex: UInt32,
		watermarkHex: UInt32,
		stageHaloHex: UInt32,
		mascotBodyHex: UInt32,
		mascotDetailHex: UInt32
	) {
		self.backgroundHex = backgroundHex
		self.surfaceHex = surfaceHex
		self.foregroundHex = foregroundHex
		self.secondaryForegroundHex = secondaryForegroundHex
		self.accentHex = accentHex
		self.onAccentHex = onAccentHex
		self.watermarkHex = watermarkHex
		self.stageHaloHex = stageHaloHex
		self.mascotBodyHex = mascotBodyHex
		self.mascotDetailHex = mascotDetailHex
	}

	/// Primary card canvas background color.
	public var background: UIColor { UIColor.cpy.color(hex: backgroundHex) }
	/// Secondary elevated surface color.
	public var surface: UIColor { UIColor.cpy.color(hex: surfaceHex) }
	/// Primary headline and mascot name color.
	public var foreground: UIColor { UIColor.cpy.color(hex: foregroundHex) }
	/// Secondary caption and stage badge text color.
	public var secondaryForeground: UIColor { UIColor.cpy.color(hex: secondaryForegroundHex) }
	/// Accent pill fill and highlight color.
	public var accent: UIColor { UIColor.cpy.color(hex: accentHex) }
	/// Foreground text color rendered on top of ``accent``.
	public var onAccent: UIColor { UIColor.cpy.color(hex: onAccentHex) }
	/// Discrete bottom watermark text color.
	public var watermark: UIColor { UIColor.cpy.color(hex: watermarkHex) }
	/// Soft backdrop halo behind the mascot stage.
	public var stageHalo: UIColor { UIColor.cpy.color(hex: stageHaloHex) }
	/// Mascot silhouette body fill color.
	public var mascotBody: UIColor { UIColor.cpy.color(hex: mascotBodyHex) }
	/// Mascot silhouette facial and outline detail color.
	public var mascotDetail: UIColor { UIColor.cpy.color(hex: mascotDetailHex) }
}

/// Visual theme options for an offline 9:16 shareable card.
public enum CPYShareCardTheme: String, CaseIterable, Equatable, Sendable {
	/// Light warm cream stationery theme matching the default club aesthetic.
	case warmCream = "warm_cream"
	/// Deep roasted terracotta theme with sunlit coral accents.
	case sunsetTerracotta = "sunset_terracotta"
	/// Calm twilight slate theme inspired by evening hot springs.
	case onsenNight = "onsen_night"

	/// WCAG AA-compliant palette associated with this card theme.
	public var palette: CPYShareCardPalette {
		switch self {
		case .warmCream:
			return CPYShareCardPalette(
				backgroundHex: 0xFFF8F0,
				surfaceHex: 0xF5E9DC,
				foregroundHex: 0x2B1D16,
				secondaryForegroundHex: 0x5C4A3F,
				accentHex: 0xC4522E,
				onAccentHex: 0xFFFFFF,
				watermarkHex: 0x6B584C,
				stageHaloHex: 0xEED8C2,
				mascotBodyHex: 0x9B6745,
				mascotDetailHex: 0x452A1B
			)
		case .sunsetTerracotta:
			return CPYShareCardPalette(
				backgroundHex: 0x3E1E16,
				surfaceHex: 0x542B20,
				foregroundHex: 0xFFF6EC,
				secondaryForegroundHex: 0xF0D2BC,
				accentHex: 0xF29161,
				onAccentHex: 0x24110C,
				watermarkHex: 0xDFBEA7,
				stageHaloHex: 0x6C3828,
				mascotBodyHex: 0xC68358,
				mascotDetailHex: 0x3A2015
			)
		case .onsenNight:
			return CPYShareCardPalette(
				backgroundHex: 0x161E24,
				surfaceHex: 0x212E37,
				foregroundHex: 0xF7F3EC,
				secondaryForegroundHex: 0xC7D4DC,
				accentHex: 0xEB8A63,
				onAccentHex: 0x17120F,
				watermarkHex: 0xB3C4CE,
				stageHaloHex: 0x2B3C48,
				mascotBodyHex: 0xB17D5A,
				mascotDetailHex: 0x2B1C13
			)
		}
	}
}

/// Product surface from which a 9:16 shareable card export was initiated.
public enum CPYShareCardSurface: String, CaseIterable, Equatable, Sendable {
	/// Post-workout club receipt card export.
	case clubReceipt = "club_receipt"
	/// Evolution gallery album card export.
	case clubAlbum = "club_album"
	/// Stage evolution celebration reveal export.
	case evolutionReveal = "evolution_reveal"
}

/// Complete offline rendering input for a 9:16 shareable card; private check-in photos are intentionally excluded.
public struct CPYShareCardPayload: Equatable, Sendable {
	/// Display name chosen for the user's capybara companion.
	public let mascotName: String
	/// Evolution stage identifier (`"1"`, `"2"`, `"3A"`, or `"3B"`).
	public let stageId: String
	/// Localized stage display title shown above the mascot stage.
	public let stageTitle: String
	/// Total completed workouts highlighted on the card.
	public let workoutCount: Int
	/// Optional supporting milestone or club note displayed beneath the workout pill.
	public let subtitle: String?
	/// Selected card color theme.
	public let theme: CPYShareCardTheme
	/// Pre-resolved cosmetic render layers composited around the mascot silhouette.
	public let layers: [CPYShareCardRenderLayer]
	/// Locale used to localize card labels and the discrete CapyClub watermark.
	public let locale: Locale

	/// Creates a shareable card rendering payload.
	public init(
		mascotName: String,
		stageId: String,
		stageTitle: String,
		workoutCount: Int,
		subtitle: String? = nil,
		theme: CPYShareCardTheme = .warmCream,
		layers: [CPYShareCardRenderLayer] = [],
		locale: Locale = .current
	) {
		self.mascotName = mascotName
		self.stageId = stageId
		self.stageTitle = stageTitle
		self.workoutCount = workoutCount
		self.subtitle = subtitle
		self.theme = theme
		self.layers = layers
		self.locale = locale
	}

	/// Returns the default localized stage title for a known evolution `stageId`.
	public static func defaultStageTitle(for stageId: String, locale: Locale = .current) -> String {
		let key: String
		switch stageId {
		case "1": key = CPYL10n.Key.shareCardStage1Title
		case "2": key = CPYL10n.Key.shareCardStage2Title
		case "3A": key = CPYL10n.Key.shareCardStage3ATitle
		case "3B": key = CPYL10n.Key.shareCardStage3BTitle
		default: key = CPYL10n.Key.shareCardStage1Title
		}
		return CPYL10n.tr(key, locale: locale)
	}
}
