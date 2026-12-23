@testable import CapyClubUI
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

	@Test func trialReminder_skipsWhenNotOptedIn() async throws {
		// Given
		let client = FakeNotificationCenterClient()
		let scheduler = CPYNotificationScheduler(client: client)
		let trialEnd = baseDate.addingTimeInterval(7 * CPYNotificationScheduler.secondsPerDay)

		// When
		let result = try await scheduler.scheduleTrialEndingReminder(
			optedIn: false, trialEndsAt: trialEnd, now: baseDate
		)

		// Then
		#expect(result == .skippedNotOptedIn)
		#expect(client.addedRequests.isEmpty)
	}

	@Test func trialReminder_skipsWhenPermissionDenied() async throws {
		// Given
		let client = FakeNotificationCenterClient()
		client.status = .denied
		let scheduler = CPYNotificationScheduler(client: client)
		let trialEnd = baseDate.addingTimeInterval(7 * CPYNotificationScheduler.secondsPerDay)

		// When
		let result = try await scheduler.scheduleTrialEndingReminder(
			optedIn: true, trialEndsAt: trialEnd, now: baseDate
		)

		// Then
		#expect(result == .skippedPermissionNotGranted)
		#expect(client.addedRequests.isEmpty)
	}

	@Test func trialReminder_skipsWhenPermissionNotDetermined() async throws {
		// Given
		let client = FakeNotificationCenterClient()
		client.status = .notDetermined
		let scheduler = CPYNotificationScheduler(client: client)
		let trialEnd = baseDate.addingTimeInterval(7 * CPYNotificationScheduler.secondsPerDay)

		// When
		let result = try await scheduler.scheduleTrialEndingReminder(
			optedIn: true, trialEndsAt: trialEnd, now: baseDate
		)

		// Then
		#expect(result == .skippedPermissionNotGranted)
		#expect(client.addedRequests.isEmpty)
	}

	@Test func trialReminder_skipsWhenLeadTimeAlreadyPassed() async throws {
		// Given
		let client = FakeNotificationCenterClient()
		let scheduler = CPYNotificationScheduler(client: client)
		let soonTrialEnd = baseDate.addingTimeInterval(CPYNotificationScheduler.secondsPerDay)

		// When
		let result = try await scheduler.scheduleTrialEndingReminder(
			optedIn: true, trialEndsAt: soonTrialEnd, now: baseDate
		)

		// Then
		#expect(result == .skippedInvalidScheduleTime)
		#expect(client.addedRequests.isEmpty)
	}

	@Test func trialReminder_schedulesTwoDaysPriorWithLocalizedCopy() async throws {
		// Given
		let client = FakeNotificationCenterClient()
		let scheduler = CPYNotificationScheduler(client: client)
		let trialEnd = baseDate.addingTimeInterval(7 * CPYNotificationScheduler.secondsPerDay)
		let expectedFire = baseDate.addingTimeInterval(5 * CPYNotificationScheduler.secondsPerDay)

		// When
		let result = try await scheduler.scheduleTrialEndingReminder(
			optedIn: true,
			trialEndsAt: trialEnd,
			now: baseDate,
			locale: Locale(identifier: "pt-BR")
		)

		// Then
		guard case .scheduled(let request) = result else {
			Issue.record("Expected .scheduled result, got \(result)")
			return
		}
		#expect(request.id == CPYNotificationScheduler.trialReminderID)
		#expect(request.kind == .trialEndingReminder)
		#expect(request.fireDate == expectedFire)
		#expect(request.title == "Seu teste grátis termina em 2 dias")
		#expect(client.addedRequests.count == 1)
		#expect(client.addedRequests.first?.content.userInfo["kind"] as? String == "trial_ending_reminder")
	}

	@Test func dailyReminders_scheduleFullWindowAlongsideTrialReminder() async throws {
		// Given
		let client = FakeNotificationCenterClient()
		let scheduler = CPYNotificationScheduler(client: client)
		let trialEnd = baseDate.addingTimeInterval(7 * CPYNotificationScheduler.secondsPerDay)
		let nextReminder = baseDate.addingTimeInterval(3_600)
		_ = try await scheduler.scheduleTrialEndingReminder(
			optedIn: true, trialEndsAt: trialEnd, now: baseDate, locale: Locale(identifier: "en")
		)

		// When
		let initial = try await scheduler.syncDailyReminders(
			consecutiveInactiveDays: 0,
			nextReminderDate: nextReminder,
			now: baseDate,
			locale: Locale(identifier: "en")
		)

		// Then
		#expect(initial.count == 5)
		#expect(client.addedRequests.count == 6)
	}

	@Test func dailyReminders_pauseAfterFiveInactiveDaysWithoutCancelingTrialReminder() async throws {
		// Given
		let client = FakeNotificationCenterClient()
		let scheduler = CPYNotificationScheduler(client: client)
		let trialEnd = baseDate.addingTimeInterval(7 * CPYNotificationScheduler.secondsPerDay)
		let nextReminder = baseDate.addingTimeInterval(3_600)
		_ = try await scheduler.scheduleTrialEndingReminder(
			optedIn: true, trialEndsAt: trialEnd, now: baseDate, locale: Locale(identifier: "en")
		)
		_ = try await scheduler.syncDailyReminders(
			consecutiveInactiveDays: 0,
			nextReminderDate: nextReminder,
			now: baseDate,
			locale: Locale(identifier: "en")
		)

		// When
		let paused = try await scheduler.syncDailyReminders(
			consecutiveInactiveDays: 5,
			nextReminderDate: nextReminder,
			now: baseDate,
			locale: Locale(identifier: "en")
		)

		// Then
		#expect(paused == [.skippedRespectfulSilence])
		#expect(client.addedRequests.map(\.identifier) == [CPYNotificationScheduler.trialReminderID])
	}

	@Test func dailyReminderWindow_clampsBelowMinimumToFiveDays() {
		// Given
		let client = FakeNotificationCenterClient()

		// When
		let scheduler = CPYNotificationScheduler(client: client, dailyReminderWindowDays: 2)

		// Then
		#expect(scheduler.dailyReminderWindowDays == 5)
	}

	@Test func dailyReminderWindow_preservesValidSevenDayWindow() {
		// Given
		let client = FakeNotificationCenterClient()

		// When
		let scheduler = CPYNotificationScheduler(client: client, dailyReminderWindowDays: 7)

		// Then
		#expect(scheduler.dailyReminderWindowDays == 7)
	}

	@Test func dailyReminderWindow_clampsAboveMaximumToSevenDays() {
		// Given
		let client = FakeNotificationCenterClient()

		// When
		let scheduler = CPYNotificationScheduler(client: client, dailyReminderWindowDays: 14)

		// Then
		#expect(scheduler.dailyReminderWindowDays == 7)
	}

	@Test func cancelAll_removesAllPendingRequests() async throws {
		// Given
		let client = FakeNotificationCenterClient()
		let scheduler = CPYNotificationScheduler(client: client)
		_ = try await scheduler.syncDailyReminders(
			consecutiveInactiveDays: 2,
			nextReminderDate: baseDate.addingTimeInterval(3_600),
			now: baseDate
		)
		#expect(client.addedRequests.count == 3)

		// When
		scheduler.cancelAll()

		// Then
		#expect(client.didCallRemoveAll)
		#expect(client.addedRequests.isEmpty)
	}
}
