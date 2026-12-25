import CapyClubCore
import CapyClubShared
import Foundation
import Testing

struct CapyClubSharedSmokeTests {
	@Test func stageAnchorAndSubscriptionTierExportWithCpyPrefix() {
		let anchor = CPYStageAnchor(
			stageId: "stage_1",
			offsetX: 0.25,
			offsetY: -0.5,
			scale: 1.2,
			rotationDeg: 10.0,
			zIndex: 2
		)

		let tier: CPYSubscriptionTier = .pro

		#expect(anchor.stageId == "stage_1")
		#expect(anchor.scale == 1.2)
		#expect(tier == .pro)
	}

	@Test func entitlementResolverResolvesActiveProRecord() {
		let nowMs: Int64 = 1_700_000_000_000
		let record = CPYEntitlementRecord(
			productId: "capyclub.pro.annual",
			planType: .annual,
			expirationEpochMs: KotlinLong(longLong: nowMs + 86_400_000),
			revocationEpochMs: nil,
			isInGracePeriod: false
		)

		let state = CPYEntitlementResolver.shared.resolve(records: [record], nowEpochMs: nowMs)

		#expect(state.hasProAccess)
		#expect(state.tier == .pro)
	}

	@Test func healthSyncWindowClampsToOnboardingTime() {
		let onboardedMs: Int64 = 1_700_000_000_000
		let nowMs = onboardedMs + CPYHealthSyncWindow.shared.MILLIS_PER_DAY

		let effective = CPYHealthSyncWindow.shared.effectiveSinceEpochMs(
			nowEpochMs: nowMs,
			onboardedAtEpochMs: onboardedMs,
			anchorSinceEpochMs: nil,
			lookbackDays: 7
		)

		#expect(effective == onboardedMs)
	}

	@Test func notificationSchedulingPolicyEvaluatesRespectfulSilence() {
		let config = CPYNotificationPolicyConfig(
			trialReminderLeadTimeMs: CPYNotificationPolicyConfig.companion.DEFAULT_TRIAL_REMINDER_LEAD_TIME_MS,
			respectfulSilenceMinDays: 5,
			respectfulSilenceMaxDays: 7,
			dailyReminderWindowDays: 5
		)
		let policy = CPYNotificationSchedulingPolicy(config: config)

		let silentAtFive = policy.isRespectfulSilenceActive(consecutiveInactiveDays: 5)
		let activeAtFour = policy.isRespectfulSilenceActive(consecutiveInactiveDays: 4)

		#expect(silentAtFive)
		#expect(!activeAtFour)
	}

	@Test func databaseFactoryOpensInMemoryDatabase() {
		let factory = CPYDatabaseFactory()

		let database = factory.create(path: ":memory:")

		_ = database.userProfileQueries
	}

	@Test func kmpHelpersRoundTripDateAndNullablePrimitives() {
		let originalDate = Date(timeIntervalSince1970: 1_700_000_123.456)
		let optionalInt: Int? = 42
		let optionalInt64: Int64? = 99_999

		let roundTrippedDate = Date.cpy.from(epochMs: originalDate.cpy.epochMs)
		let roundTrippedInt = optionalInt.cpy.kotlinInt.cpy.swiftInt
		let roundTrippedInt64 = optionalInt64.cpy.kotlinLong.cpy.swiftInt64

		#expect(abs(roundTrippedDate.timeIntervalSince1970 - originalDate.timeIntervalSince1970) < 0.001)
		#expect(roundTrippedInt == 42)
		#expect(roundTrippedInt64 == 99_999)
	}
}
