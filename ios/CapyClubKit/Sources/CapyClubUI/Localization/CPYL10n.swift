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
		/// Pro Pass badge label displayed at the top of the paywall.
		public static let paywallBadgeProPass = "paywall.badge.proPass"
		/// Paywall primary headline text.
		public static let paywallHeaderTitle = "paywall.header.title"
		/// Paywall supporting description text.
		public static let paywallHeaderSubtitle = "paywall.header.subtitle"
		/// Accessibility label for the paywall close button.
		public static let paywallCloseAccessibility = "paywall.close.accessibility"
		/// Annual billing plan title.
		public static let paywallPlanAnnualTitle = "paywall.plan.annual.title"
		/// Annual billing period descriptor.
		public static let paywallPlanAnnualPeriod = "paywall.plan.annual.period"
		/// Monthly billing plan title.
		public static let paywallPlanMonthlyTitle = "paywall.plan.monthly.title"
		/// Monthly billing period descriptor.
		public static let paywallPlanMonthlyPeriod = "paywall.plan.monthly.period"
		/// Lifetime one-time plan title.
		public static let paywallPlanLifetimeTitle = "paywall.plan.lifetime.title"
		/// Lifetime one-time billing descriptor.
		public static let paywallPlanLifetimePeriod = "paywall.plan.lifetime.period"
		/// Format string for the dynamic annual savings badge (expects integer percent).
		public static let paywallBadgeSavingsFormat = "paywall.badge.savingsFormat"
		/// Format string for the introductory free trial badge (expects trial days count).
		public static let paywallBadgeFreeTrialFormat = "paywall.badge.freeTrialFormat"
		/// Title for the opt-in 2-day pre-trial-end reminder switch.
		public static let paywallTrialReminderTitle = "paywall.trialReminder.title"
		/// Supporting description for the opt-in trial reminder switch.
		public static let paywallTrialReminderSubtitle = "paywall.trialReminder.subtitle"
		/// Format string for the primary CTA when starting a free trial (expects trial days count).
		public static let paywallCtaStartTrialFormat = "paywall.cta.startTrialFormat"
		/// Primary CTA label for standard subscription plans.
		public static let paywallCtaContinue = "paywall.cta.continue"
		/// Primary CTA label for the lifetime unlock plan.
		public static let paywallCtaUnlockLifetime = "paywall.cta.unlockLifetime"
		/// Primary CTA label while a purchase request is in flight.
		public static let paywallCtaProcessing = "paywall.cta.processing"
		/// Button label shown to retry loading offerings after an error.
		public static let paywallCtaRetry = "paywall.cta.retry"
		/// Action link label for restoring prior StoreKit purchases.
		public static let paywallActionRestore = "paywall.action.restore"
		/// Action link label for opening Terms of Use.
		public static let paywallActionTerms = "paywall.action.terms"
		/// Action link label for opening the Privacy Policy.
		public static let paywallActionPrivacy = "paywall.action.privacy"
		/// Status banner message when a purchase requires Ask to Buy approval.
		public static let paywallBannerPendingApproval = "paywall.banner.pendingApproval"
		/// Status banner message when restoring purchases activates Pro Pass.
		public static let paywallBannerRestoreSuccess = "paywall.banner.restoreSuccess"
		/// Status banner message when restoring purchases finds no active entitlement.
		public static let paywallBannerRestoreEmpty = "paywall.banner.restoreEmpty"
		/// Fallback status banner message when restoring purchases fails.
		public static let paywallBannerRestoreError = "paywall.banner.restoreError"
		/// Fallback status banner message when a purchase fails.
		public static let paywallBannerPurchaseError = "paywall.banner.purchaseError"
		/// Error state message displayed when storefront offerings cannot be loaded.
		public static let paywallErrorOfferingsUnavailable = "paywall.error.offeringsUnavailable"
		/// Legal disclosure explaining auto-renewal and cancellation terms.
		public static let paywallLegalSubscriptionTerms = "paywall.legal.subscriptionTerms"
		/// Format string explaining free trial duration and subsequent annual price.
		public static let paywallLegalTrialDisclosureFormat = "paywall.legal.trialDisclosureFormat"
		/// Legal disclosure covering Lifetime Apple Account ownership and local-first storage.
		public static let paywallLegalLifetimeAndStorage = "paywall.legal.lifetimeAndStorage"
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
