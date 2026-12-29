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
		/// Accessibility label for the onboarding back button.
		public static let onboardingBackAccessibility = "onboarding.back.accessibility"
		/// Format string describing onboarding step progress (expects current step and total steps).
		public static let onboardingStepIndicatorFormat = "onboarding.stepIndicator.format"
		/// Friendly default mascot name suggested during onboarding.
		public static let onboardingDefaultMascotName = "onboarding.name.default"
		/// Step 1 headline inviting the user to name their companion.
		public static let onboardingNameTitle = "onboarding.name.title"
		/// Step 1 supporting copy reassuring the user they can rename anytime.
		public static let onboardingNameSubtitle = "onboarding.name.subtitle"
		/// Step 1 text field placeholder.
		public static let onboardingNamePlaceholder = "onboarding.name.placeholder"
		/// Step 1 helper hint displayed below the text field.
		public static let onboardingNameHelper = "onboarding.name.helper"
		/// Step 1 accessibility label for the mascot name input field.
		public static let onboardingNameInputAccessibility = "onboarding.name.input.accessibility"
		/// Step 2 headline asking for a gentle weekly movement goal.
		public static let onboardingGoalTitle = "onboarding.goal.title"
		/// Step 2 anti-guilt subtitle copy.
		public static let onboardingGoalSubtitle = "onboarding.goal.subtitle"
		/// Step 2 format string for weekly goal pill labels (expects integer count).
		public static let onboardingGoalOptionFormat = "onboarding.goal.optionFormat"
		/// Step 2 format string summarizing the selected weekly goal (expects integer count).
		public static let onboardingGoalSelectedSummaryFormat = "onboarding.goal.selectedSummaryFormat"
		/// Step 2 anti-guilt reassurance note below the selector.
		public static let onboardingGoalReassurance = "onboarding.goal.reassurance"
		/// Step 3 headline introducing optional Apple Health integration.
		public static let onboardingHealthTitle = "onboarding.health.title"
		/// Step 3 supporting copy explaining read-only workout and step import.
		public static let onboardingHealthSubtitle = "onboarding.health.subtitle"
		/// Step 3 privacy note clarifying data stays local and users control permissions in Settings.
		public static let onboardingHealthPrivacyNote = "onboarding.health.privacyNote"
		/// Step 3 primary button label requesting Apple Health access.
		public static let onboardingHealthConnectCta = "onboarding.health.cta.connect"
		/// Step 3 secondary button label skipping Apple Health setup.
		public static let onboardingHealthSkipCta = "onboarding.health.cta.skip"
		/// Step 3 neutral status notice shown after the system permission prompt finishes.
		public static let onboardingHealthStatusPromptCompleted = "onboarding.health.status.promptCompleted"
		/// Step 3 status notice shown when Apple Health is unavailable on the device.
		public static let onboardingHealthStatusUnavailable = "onboarding.health.status.unavailable"
		/// Primary continue button label for Steps 1 and 2.
		public static let onboardingCtaContinue = "onboarding.cta.continue"
		/// Primary loading label displayed while finishing onboarding.
		public static let onboardingCtaFinishing = "onboarding.cta.finishing"
		/// Navigation title for the Vitrine storefront scene.
		public static let storefrontTitle = "storefront.title"
		/// Segmented tab label for head accessories.
		public static let storefrontTabHead = "storefront.tab.head"
		/// Segmented tab label for background scenes.
		public static let storefrontTabScene = "storefront.tab.scene"
		/// Segmented tab label for widget frames.
		public static let storefrontTabWidget = "storefront.tab.widget"
		/// Segmented tab label for share card themes.
		public static let storefrontTabCard = "storefront.tab.card"
		/// Format string for the Club Stamps balance pill (expects integer stamp count).
		public static let storefrontStampBalanceFormat = "storefront.stampBalance.format"
		/// Accessibility label format for the Club Stamps balance pill (expects integer stamp count).
		public static let storefrontStampBalanceA11yFormat = "storefront.stampBalance.accessibilityFormat"
		/// Badge label for a cosmetic item currently equipped on the mascot.
		public static let storefrontBadgeEquipped = "storefront.badge.equipped"
		/// Badge label for a cosmetic item owned by the user.
		public static let storefrontBadgeOwned = "storefront.badge.owned"
		/// Badge label for a cosmetic item gated behind Pro Pass.
		public static let storefrontBadgePro = "storefront.badge.pro"
		/// Format string for a stamp-priced cosmetic item badge (expects integer stamp cost).
		public static let storefrontBadgeStampsFormat = "storefront.badge.stampsFormat"
		/// Action button title to equip the currently previewed owned item.
		public static let storefrontActionEquip = "storefront.action.equip"
		/// Action button title shown when the previewed item is already equipped.
		public static let storefrontActionEquipped = "storefront.action.equipped"
		/// Caption format shown beneath the live preview stage (expects item title).
		public static let storefrontPreviewCaptionFormat = "storefront.preview.captionFormat"
		/// Default caption shown beneath the live preview stage when no override is selected.
		public static let storefrontPreviewDefaultCaption = "storefront.preview.defaultCaption"
		/// Placeholder message for the Pro-expiry banner hook.
		public static let storefrontBannerProExpired = "storefront.banner.proExpired"
		/// Empty state message shown when a storefront category has no items.
		public static let storefrontEmptyCategory = "storefront.empty.category"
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
