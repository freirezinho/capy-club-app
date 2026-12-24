import Foundation

/// Localization lookup helpers backed by the module's `Localizable` strings table.
public enum CPYL10n {
	/// Known string keys in `Localizable.strings`.
	public enum Key {
		/// Application display name.
		public static let appName = "app.name"
		/// Sample scene headline text.
		public static let sceneSampleTitle = "scene.sample.title"
		/// Sample scene supporting copy.
		public static let sceneSampleSubtitle = "scene.sample.subtitle"
		/// Sample scene primary call-to-action button label.
		public static let sceneSampleCta = "scene.sample.cta"
		/// Format string for weekly progress summary copy.
		public static let weeklyProgressFormat = "scene.sample.weeklyProgress"
		/// Daily gentle reminder notification title.
		public static let notificationDailyTitle = "notification.daily.title"
		/// Daily gentle reminder notification body copy.
		public static let notificationDailyBody = "notification.daily.body"
		/// Trial expiration reminder notification title.
		public static let notificationTrialTitle = "notification.trial.title"
		/// Trial expiration reminder notification body copy.
		public static let notificationTrialBody = "notification.trial.body"
		/// Format string for plural workout counts displayed on a shareable card.
		public static let shareCardWorkoutsCountFormat = "shareCard.workoutsCount"
		/// Singular workout count label displayed on a shareable card.
		public static let shareCardSingleWorkout = "shareCard.singleWorkout"
		/// Discrete CapyClub watermark caption shown at the bottom of a shareable card.
		public static let shareCardWatermark = "shareCard.watermark"
		/// Default shareable card title for evolution stage 1.
		public static let shareCardStage1Title = "shareCard.stage.1"
		/// Default shareable card title for evolution stage 2.
		public static let shareCardStage2Title = "shareCard.stage.2"
		/// Default shareable card title for evolution stage 3A (Strength).
		public static let shareCardStage3ATitle = "shareCard.stage.3A"
		/// Default shareable card title for evolution stage 3B (Agility).
		public static let shareCardStage3BTitle = "shareCard.stage.3B"
	}

	/// Looks up a localized string for `key` in `bundle`, optionally pinned to a specific `locale`.
	public static func tr(_ key: String, bundle: Bundle? = nil, locale: Locale? = nil) -> String {
		let bundle = bundle ?? .module
		let table = "Localizable"
		guard let locale, let path = lprojPath(for: locale, in: bundle), let localized = Bundle(path: path) else {
			return bundle.localizedString(forKey: key, value: key, table: table)
		}
		return localized.localizedString(forKey: key, value: key, table: table)
	}

	/// Formats a localized string for `key` using `args` and `locale` (defaults to `Locale.current`).
	public static func tr(
		_ key: String, _ args: CVarArg..., bundle: Bundle? = nil, locale: Locale? = nil
	) -> String {
		String(format: tr(key, bundle: bundle, locale: locale), locale: locale ?? .current, arguments: args)
	}

	private static func lprojPath(for locale: Locale, in bundle: Bundle) -> String? {
		let identifier = locale.identifier.replacingOccurrences(of: "_", with: "-")
		let candidates = [identifier, locale.languageCode].compactMap { $0 }
		for candidate in candidates {
			if let path = bundle.path(forResource: candidate, ofType: "lproj") { return path }
		}
		return nil
	}
}
