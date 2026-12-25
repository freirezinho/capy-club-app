@testable import CapyClubCore
import CapyClubShared
import Foundation
import Testing
import UserNotifications

// swiftlint:disable:next no_unchecked_sendable
private final class FakeNotificationCenterClient: CPYNotificationCenterClient, @unchecked Sendable {
	var status: CPYNotificationPermissionStatus = .granted
	var grantedOnRequest = true
	var addedRequests: [UNNotificationRequest] = []
	var didCallRemoveAll = false

	func authorizationStatus() async -> CPYNotificationPermissionStatus { status }

	func requestAuthorization() async -> Bool {
		status = grantedOnRequest ? .granted : .denied
		return grantedOnRequest
	}

	func add(_ request: UNNotificationRequest) async throws {
		addedRequests.removeAll { $0.identifier == request.identifier }
		addedRequests.append(request)
	}

	func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
		let idSet = Set(identifiers)
		addedRequests.removeAll { idSet.contains($0.identifier) }
	}

	func removeAllPendingNotificationRequests() {
		didCallRemoveAll = true
		addedRequests.removeAll()
	}

	func pendingNotificationIdentifiers() async -> [String] {
		addedRequests.map(\.identifier)
	}
}

@Suite("Notification Scheduler")
struct NotificationSchedulerTests {
	private let baseDate = Date(timeIntervalSince1970: 1_700_000_000)
	private let secondsPerDay: TimeInterval = 86_400

	@Test func trialReminder_skipsWhenNotOptedIn() async throws {
		let client = FakeNotificationCenterClient()
		let scheduler = CPYNotificationScheduler(client: client)
		let trialEnd = baseDate.addingTimeInterval(7 * secondsPerDay)

		let result = try await scheduler.scheduleTrialEndingReminder(
			optedIn: false,
			trialEndsAt: trialEnd,
			now: baseDate
		)

		guard case .skippedNotOptedIn = onEnum(of: result) else {
			Issue.record("Expected .skippedNotOptedIn, got \(result)")
			return
		}
		#expect(client.addedRequests.isEmpty)
	}

	@Test func trialReminder_skipsWhenPermissionDenied() async throws {
		let client = FakeNotificationCenterClient()
		client.status = .denied
		let scheduler = CPYNotificationScheduler(client: client)
		let trialEnd = baseDate.addingTimeInterval(7 * secondsPerDay)

		let result = try await scheduler.scheduleTrialEndingReminder(
			optedIn: true,
			trialEndsAt: trialEnd,
			now: baseDate
		)

		guard case .skippedPermissionNotGranted = onEnum(of: result) else {
			Issue.record("Expected .skippedPermissionNotGranted, got \(result)")
			return
		}
		#expect(client.addedRequests.isEmpty)
	}

	@Test func trialReminder_skipsWhenPermissionNotDetermined() async throws {
		let client = FakeNotificationCenterClient()
		client.status = .notDetermined
		let scheduler = CPYNotificationScheduler(client: client)
		let trialEnd = baseDate.addingTimeInterval(7 * secondsPerDay)

		let result = try await scheduler.scheduleTrialEndingReminder(
			optedIn: true,
			trialEndsAt: trialEnd,
			now: baseDate
		)

		guard case .skippedPermissionNotGranted = onEnum(of: result) else {
			Issue.record("Expected .skippedPermissionNotGranted, got \(result)")
			return
		}
		#expect(client.addedRequests.isEmpty)
	}

	@Test func trialReminder_skipsWhenLeadTimeAlreadyPassed() async throws {
		let client = FakeNotificationCenterClient()
		let scheduler = CPYNotificationScheduler(client: client)
		let soonTrialEnd = baseDate.addingTimeInterval(secondsPerDay)

		let result = try await scheduler.scheduleTrialEndingReminder(
			optedIn: true,
			trialEndsAt: soonTrialEnd,
			now: baseDate
		)

		guard case .skippedInvalidScheduleTime = onEnum(of: result) else {
			Issue.record("Expected .skippedInvalidScheduleTime, got \(result)")
			return
		}
		#expect(client.addedRequests.isEmpty)
	}

	@Test func trialReminder_schedulesTwoDaysPriorWithLocalizedCopy() async throws {
		let client = FakeNotificationCenterClient()
		let scheduler = CPYNotificationScheduler(client: client)
		let trialEnd = baseDate.addingTimeInterval(7 * secondsPerDay)
		let expectedFire = baseDate.addingTimeInterval(5 * secondsPerDay)

		let result = try await scheduler.scheduleTrialEndingReminder(
			optedIn: true,
			trialEndsAt: trialEnd,
			now: baseDate,
			locale: Locale(identifier: "pt-BR")
		)

		guard case let .scheduled(scheduled) = onEnum(of: result) else {
			Issue.record("Expected .scheduled result, got \(result)")
			return
		}
		let request = scheduled.request
		#expect(request.id == CPYNotificationSchedulingPolicy.companion.TRIAL_REMINDER_ID)
		#expect(request.kind == .trialEndingReminder)
		#expect(request.fireAtEpochMs == expectedFire.cpy.epochMs)
		#expect(client.addedRequests.count == 1)
		#expect(client.addedRequests.first?.content.title == "Seu teste grátis termina em 2 dias")
		#expect(client.addedRequests.first?.content.userInfo["kind"] as? String == "TRIAL_ENDING_REMINDER")
	}

	@Test func dailyReminders_scheduleFullWindowAlongsideTrialReminder() async throws {
		let client = FakeNotificationCenterClient()
		let scheduler = CPYNotificationScheduler(client: client)
		let trialEnd = baseDate.addingTimeInterval(7 * secondsPerDay)
		let nextReminder = baseDate.addingTimeInterval(3_600)
		_ = try await scheduler.scheduleTrialEndingReminder(
			optedIn: true,
			trialEndsAt: trialEnd,
			now: baseDate,
			locale: Locale(identifier: "en")
		)

		let initial = try await scheduler.syncDailyReminders(
			consecutiveInactiveDays: 0,
			nextReminderDate: nextReminder,
			now: baseDate,
			locale: Locale(identifier: "en")
		)

		#expect(initial.count == 5)
		#expect(client.addedRequests.count == 6)
	}

	@Test func dailyReminders_pauseAfterFiveInactiveDaysWithoutCancelingTrialReminder() async throws {
		let client = FakeNotificationCenterClient()
		let scheduler = CPYNotificationScheduler(client: client)
		let trialEnd = baseDate.addingTimeInterval(7 * secondsPerDay)
		let nextReminder = baseDate.addingTimeInterval(3_600)
		_ = try await scheduler.scheduleTrialEndingReminder(
			optedIn: true,
			trialEndsAt: trialEnd,
			now: baseDate,
			locale: Locale(identifier: "en")
		)
		_ = try await scheduler.syncDailyReminders(
			consecutiveInactiveDays: 0,
			nextReminderDate: nextReminder,
			now: baseDate,
			locale: Locale(identifier: "en")
		)

		let paused = try await scheduler.syncDailyReminders(
			consecutiveInactiveDays: 5,
			nextReminderDate: nextReminder,
			now: baseDate,
			locale: Locale(identifier: "en")
		)

		#expect(paused.count == 1)
		if let first = paused.first, case .skippedRespectfulSilence = onEnum(of: first) {
			#expect(
				client.addedRequests.map(\.identifier) == [CPYNotificationSchedulingPolicy.companion.TRIAL_REMINDER_ID]
			)
		} else {
			Issue.record("Expected .skippedRespectfulSilence, got \(paused)")
		}
	}

	@Test func dailyReminderWindow_clampsBelowMinimumToFiveDays() {
		let client = FakeNotificationCenterClient()

		let scheduler = CPYNotificationScheduler(client: client, dailyReminderWindowDays: 2)

		#expect(scheduler.dailyReminderWindowDays == 5)
	}

	@Test func dailyReminderWindow_preservesValidSevenDayWindow() {
		let client = FakeNotificationCenterClient()

		let scheduler = CPYNotificationScheduler(client: client, dailyReminderWindowDays: 7)

		#expect(scheduler.dailyReminderWindowDays == 7)
	}

	@Test func dailyReminderWindow_clampsAboveMaximumToSevenDays() {
		let client = FakeNotificationCenterClient()

		let scheduler = CPYNotificationScheduler(client: client, dailyReminderWindowDays: 14)

		#expect(scheduler.dailyReminderWindowDays == 7)
	}

	@Test func policyConfigClamped_normalizesOutOfRangeValuesWithoutThrowing() {
		let lowConfig = CPYNotificationPolicyConfig.companion.clamped(
			trialReminderLeadTimeMs: -500,
			respectfulSilenceMinDays: 1,
			respectfulSilenceMaxDays: 20,
			dailyReminderWindowDays: 2
		)

		#expect(
			lowConfig.trialReminderLeadTimeMs == CPYNotificationPolicyConfig.companion.DEFAULT_TRIAL_REMINDER_LEAD_TIME_MS
		)
		#expect(lowConfig.respectfulSilenceMinDays == 5)
		#expect(lowConfig.respectfulSilenceMaxDays == 7)
		#expect(lowConfig.dailyReminderWindowDays == 5)
	}

	@Test func cancelAll_removesAllPendingRequests() async throws {
		let client = FakeNotificationCenterClient()
		let scheduler = CPYNotificationScheduler(client: client)
		_ = try await scheduler.syncDailyReminders(
			consecutiveInactiveDays: 2,
			nextReminderDate: baseDate.addingTimeInterval(3_600),
			now: baseDate
		)
		#expect(client.addedRequests.count == 3)

		scheduler.cancelAll()

		#expect(client.didCallRemoveAll)
		#expect(client.addedRequests.isEmpty)
	}
}
