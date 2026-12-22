import Foundation
import UserNotifications

public enum CPYNotificationPermissionStatus: Equatable, Sendable {
	case notDetermined
	case granted
	case denied
}

public enum CPYNotificationKind: String, CaseIterable, Sendable {
	case dailyGentleReminder = "daily_gentle_reminder"
	case trialEndingReminder = "trial_ending_reminder"
	case restTimerComplete = "rest_timer_complete"
}

public struct CPYNotificationRequest: Equatable, Sendable {
	public let id: String
	public let kind: CPYNotificationKind
	public let fireDate: Date
	public let title: String
	public let body: String

	public init(id: String, kind: CPYNotificationKind, fireDate: Date, title: String, body: String) {
		self.id = id
		self.kind = kind
		self.fireDate = fireDate
		self.title = title
		self.body = body
	}
}

public enum CPYNotificationScheduleResult: Equatable, Sendable {
	case scheduled(CPYNotificationRequest)
	case skippedPermissionNotGranted
	case skippedNotOptedIn
	case skippedRespectfulSilence
	case skippedInvalidScheduleTime
}

/// Injectable abstraction over `UNUserNotificationCenter` for testability.
public protocol CPYNotificationCenterClient: Sendable {
	func authorizationStatus() async -> CPYNotificationPermissionStatus
	func requestAuthorization() async -> Bool
	func add(_ request: UNNotificationRequest) async throws
	func removePendingNotificationRequests(withIdentifiers identifiers: [String])
	func removeAllPendingNotificationRequests()
	func pendingNotificationIdentifiers() async -> [String]
}

/// Default `CPYNotificationCenterClient` backed by `UNUserNotificationCenter.current()`.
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

/// iOS adapter implementing CapyClub's local notification scheduling policy:
/// - Opt-in 2-day pre-trial-end reminder (only when notification permission is granted).
/// - Automatic pause of daily reminders after 5-7 consecutive inactive days ("respectful silence").
public final class CPYNotificationScheduler: Sendable {
	public static let trialReminderID = "capyclub.trial_ending_reminder"
	public static let dailyReminderIDPrefix = "capyclub.daily_reminder."
	public static let trialReminderLeadTime: TimeInterval = 2 * 86_400
	public static let respectfulSilenceRange = 5...7
	public static let secondsPerDay: TimeInterval = 86_400

	private let client: CPYNotificationCenterClient
	private let calendar: Calendar
	public let dailyReminderWindowDays: Int

	public init(
		client: CPYNotificationCenterClient = CPYSystemNotificationCenterClient(),
		dailyReminderWindowDays: Int = 5,
		calendar: Calendar = .current
	) {
		self.client = client
		self.calendar = calendar
		self.dailyReminderWindowDays = min(
			max(dailyReminderWindowDays, Self.respectfulSilenceRange.lowerBound),
			Self.respectfulSilenceRange.upperBound
		)
	}

	public func permissionStatus() async -> CPYNotificationPermissionStatus {
		await client.authorizationStatus()
	}

	public func requestPermission() async -> Bool {
		await client.requestAuthorization()
	}

	public func isRespectfulSilenceActive(consecutiveInactiveDays: Int) -> Bool {
		consecutiveInactiveDays >= dailyReminderWindowDays
	}

	public func scheduleTrialEndingReminder(
		optedIn: Bool,
		trialEndsAt: Date,
		now: Date = Date(),
		locale: Locale? = nil
	) async throws -> CPYNotificationScheduleResult {
		guard optedIn else { return .skippedNotOptedIn }
		let status = await client.authorizationStatus()
		guard status == .granted else { return .skippedPermissionNotGranted }

		let fireDate = trialEndsAt.addingTimeInterval(-Self.trialReminderLeadTime)
		guard fireDate > now else { return .skippedInvalidScheduleTime }

		let request = CPYNotificationRequest(
			id: Self.trialReminderID,
			kind: .trialEndingReminder,
			fireDate: fireDate,
			title: CPYL10n.tr(CPYL10n.Key.notificationTrialTitle, locale: locale),
			body: CPYL10n.tr(CPYL10n.Key.notificationTrialBody, locale: locale)
		)
		try await client.add(makeUNRequest(from: request))
		return .scheduled(request)
	}

	public func cancelTrialEndingReminder() {
		client.removePendingNotificationRequests(withIdentifiers: [Self.trialReminderID])
	}

	public func syncDailyReminders(
		consecutiveInactiveDays: Int,
		nextReminderDate: Date,
		now: Date = Date(),
		locale: Locale? = nil
	) async throws -> [CPYNotificationScheduleResult] {
		await cancelDailyReminders()

		let status = await client.authorizationStatus()
		guard status == .granted else { return [.skippedPermissionNotGranted] }

		let inactiveDays = max(consecutiveInactiveDays, 0)
		guard !isRespectfulSilenceActive(consecutiveInactiveDays: inactiveDays) else {
			return [.skippedRespectfulSilence]
		}

		let title = CPYL10n.tr(CPYL10n.Key.notificationDailyTitle, locale: locale)
		let body = CPYL10n.tr(CPYL10n.Key.notificationDailyBody, locale: locale)
		let remainingDays = dailyReminderWindowDays - inactiveDays

		var results: [CPYNotificationScheduleResult] = []
		for offset in 0..<remainingDays {
			let fireDate = nextReminderDate.addingTimeInterval(TimeInterval(offset) * Self.secondsPerDay)
			guard fireDate > now else { continue }

			let dayNumber = inactiveDays + offset + 1
			let request = CPYNotificationRequest(
				id: "\(Self.dailyReminderIDPrefix)\(dayNumber)",
				kind: .dailyGentleReminder,
				fireDate: fireDate,
				title: title,
				body: body
			)
			try await client.add(makeUNRequest(from: request))
			results.append(.scheduled(request))
		}

		return results.isEmpty ? [.skippedInvalidScheduleTime] : results
	}

	public func cancelDailyReminders() async {
		let pendingIDs = await client.pendingNotificationIdentifiers()
		let dailyIDs = pendingIDs.filter { $0.hasPrefix(Self.dailyReminderIDPrefix) }
		guard !dailyIDs.isEmpty else { return }
		client.removePendingNotificationRequests(withIdentifiers: dailyIDs)
	}

	public func cancelAll() {
		client.removeAllPendingNotificationRequests()
	}

	private func makeUNRequest(from request: CPYNotificationRequest) -> UNNotificationRequest {
		let content = UNMutableNotificationContent()
		content.title = request.title
		content.body = request.body
		content.sound = .default
		content.userInfo = ["kind": request.kind.rawValue]

		let components = calendar.dateComponents(
			[.year, .month, .day, .hour, .minute, .second],
			from: request.fireDate
		)
		let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
		return UNNotificationRequest(identifier: request.id, content: content, trigger: trigger)
	}
}
