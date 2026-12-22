import Foundation

/// Localization helpers backed by `Resources/Localizable.xcstrings` (EN source, PT-BR translation).
public enum CPYL10n {
	public enum Key {
		public static let appName = "app.name"
		public static let sceneSampleTitle = "scene.sample.title"
		public static let sceneSampleSubtitle = "scene.sample.subtitle"
		public static let sceneSampleCta = "scene.sample.cta"
		public static let weeklyProgressFormat = "scene.sample.weeklyProgress"
	}

	/// Looks up `key` in `bundle` (default: this module) for the given locale.
	/// Falls back to the key itself so missing strings are visible in QA.
	public static func tr(_ key: String, bundle: Bundle? = nil, locale: Locale? = nil) -> String {
		let bundle = bundle ?? .module
		let table = "Localizable"
		guard let locale, let path = lprojPath(for: locale, in: bundle), let localized = Bundle(path: path) else {
			return bundle.localizedString(forKey: key, value: key, table: table)
		}
		return localized.localizedString(forKey: key, value: key, table: table)
	}

	/// Formatted lookup (`%d`, `%@`, ...).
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
