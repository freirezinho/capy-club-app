import CapyClubShared
import CapyClubUI
import Foundation
import UserNotifications

/// Abstraction over `UNUserNotificationCenter` for authorization and pending-request management.
public protocol CPYNotificationCenterClient: Sendable {
	func authorizationStatus() async -> CPYNotificationPermissionStatus
	func requestAuthorization() async -> Bool
	func add(_ request: UNNotificationRequest) async throws
	func removePendingNotificationRequests(withIdentifiers identifiers: [String])
	func removeAllPendingNotificationRequests()
	func pendingNotificationIdentifiers() async -> [String]
}

/// Production ``CPYNotificationCenterClient`` backed by `UNUserNotificationCenter.current()`.
public struct CPYSystemNotificationCenterClient: CPYNotificationCenterClient {
	public init() {}

	public func authorizationStatus() async -> CPYNotificationPermissionStatus {
		let settings = await UNUserNotificationCenter.current().notificationSettings()
		switch settings.authorizationStatus {
		case .authorized, .provisional, .ephemeral:
			return .granted
		case .denied:
			return .denied
		case .notDetermined:
			return .notDetermined
		@unknown default:
			return .notDetermined
		}
	}

	public func requestAuthorization() async -> Bool {
		(try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
	}

	public func add(_ request: UNNotificationRequest) async throws {
		try await UNUserNotificationCenter.current().add(request)
	}

	public func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
		UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
	}

	public func removeAllPendingNotificationRequests() {
		UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
	}

	public func pendingNotificationIdentifiers() async -> [String] {
		await UNUserNotificationCenter.current().pendingNotificationRequests().map(\.identifier)
	}
}

/// Thin async wrapper around `UNUserNotificationCenter` delegating scheduling policy and
/// respectful-silence bounds to KMP's ``CPYNotificationSchedulingPolicy``.
public final class CPYNotificationScheduler: Sendable {
	private let client: CPYNotificationCenterClient
	private let calendar: Calendar
	private let policy: CPYNotificationSchedulingPolicy

	/// Consecutive inactive days before daily reminders stop, safely clamped by KMP.
	public var dailyReminderWindowDays: Int {
		Int(policy.config.dailyReminderWindowDays)
	}

	public init(
		client: CPYNotificationCenterClient = CPYSystemNotificationCenterClient(),
		dailyReminderWindowDays: Int = Int(CPYNotificationPolicyConfig.companion.DEFAULT_RESPECTFUL_SILENCE_MIN_DAYS),
		calendar: Calendar = .current
	) {
		self.client = client
		self.calendar = calendar
		let config = CPYNotificationPolicyConfig.companion.clamped(
			trialReminderLeadTimeMs: CPYNotificationPolicyConfig.companion.DEFAULT_TRIAL_REMINDER_LEAD_TIME_MS,
			respectfulSilenceMinDays: CPYNotificationPolicyConfig.companion.DEFAULT_RESPECTFUL_SILENCE_MIN_DAYS,
			respectfulSilenceMaxDays: CPYNotificationPolicyConfig.companion.DEFAULT_RESPECTFUL_SILENCE_MAX_DAYS,
			dailyReminderWindowDays: Int32(dailyReminderWindowDays)
		)
		self.policy = CPYNotificationSchedulingPolicy(config: config)
	}

	public func permissionStatus() async -> CPYNotificationPermissionStatus {
		await client.authorizationStatus()
	}

	public func requestPermission() async -> Bool {
		await client.requestAuthorization()
	}

	public func isRespectfulSilenceActive(consecutiveInactiveDays: Int) -> Bool {
		policy.isRespectfulSilenceActive(consecutiveInactiveDays: Int32(consecutiveInactiveDays))
	}

	public func scheduleTrialEndingReminder(
		optedIn: Bool,
		trialEndsAt: Date,
		now: Date = Date(),
		locale: Locale? = nil
	) async throws -> CPYNotificationScheduleResult {
		let status = await client.authorizationStatus()
		let result = policy.evaluateTrialEndingReminder(
			optedIn: optedIn,
			permissionStatus: status,
			trialEndsAtEpochMs: trialEndsAt.cpy.epochMs,
			nowEpochMs: now.cpy.epochMs
		)
		if case let .scheduled(scheduled) = onEnum(of: result) {
			try await client.add(makeUNRequest(from: scheduled.request, locale: locale))
		}
		return result
	}

	public func cancelTrialEndingReminder() {
		client.removePendingNotificationRequests(
			withIdentifiers: [CPYNotificationSchedulingPolicy.companion.TRIAL_REMINDER_ID]
		)
	}

	public func syncDailyReminders(
		consecutiveInactiveDays: Int,
		nextReminderDate: Date,
		now: Date = Date(),
		locale: Locale? = nil
	) async throws -> [CPYNotificationScheduleResult] {
		await cancelDailyReminders()

		let status = await client.authorizationStatus()
		guard status == .granted else {
			return [CPYNotificationScheduleResultSkippedPermissionNotGranted.shared]
		}

		let inactiveDays = max(consecutiveInactiveDays, 0)
		guard !isRespectfulSilenceActive(consecutiveInactiveDays: inactiveDays) else {
			return [CPYNotificationScheduleResultSkippedRespectfulSilence.shared]
		}

		let requests = policy.planDailyReminders(
			permissionStatus: status,
			consecutiveInactiveDays: Int32(inactiveDays),
			nextReminderEpochMs: nextReminderDate.cpy.epochMs,
			nowEpochMs: now.cpy.epochMs
		)
		guard !requests.isEmpty else {
			return [CPYNotificationScheduleResultSkippedInvalidScheduleTime.shared]
		}

		var results: [CPYNotificationScheduleResult] = []
		for request in requests {
			try await client.add(makeUNRequest(from: request, locale: locale))
			results.append(CPYNotificationScheduleResultScheduled(request: request))
		}
		return results
	}

	public func cancelDailyReminders() async {
		let prefix = CPYNotificationSchedulingPolicy.companion.DAILY_REMINDER_ID_PREFIX
		let pendingIDs = await client.pendingNotificationIdentifiers()
		let dailyIDs = pendingIDs.filter { $0.hasPrefix(prefix) }
		guard !dailyIDs.isEmpty else { return }
		client.removePendingNotificationRequests(withIdentifiers: dailyIDs)
	}

	public func cancelAll() {
		client.removeAllPendingNotificationRequests()
	}

	private func makeUNRequest(from request: CPYNotificationRequest, locale: Locale?) -> UNNotificationRequest {
		let content = UNMutableNotificationContent()
		content.title = CPYL10n.tr(request.titleKey, locale: locale)
		content.body = CPYL10n.tr(request.bodyKey, locale: locale)
		content.sound = .default
		content.userInfo = ["kind": request.kind.name]

		let fireDate = Date.cpy.from(epochMs: request.fireAtEpochMs)
		let components = calendar.dateComponents(
			[.year, .month, .day, .hour, .minute, .second],
			from: fireDate
		)
		let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
		return UNNotificationRequest(identifier: request.id, content: content, trigger: trigger)
	}
}
