import Foundation
import UserNotifications

/// Current notification permission state reported by the platform.
public enum CPYNotificationPermissionStatus: Equatable, Sendable {
	case notDetermined
	case granted
	case denied
}

/// Category of local notification scheduled by the app.
public enum CPYNotificationKind: String, CaseIterable, Sendable {
	case dailyGentleReminder = "daily_gentle_reminder"
	case trialEndingReminder = "trial_ending_reminder"
	case restTimerComplete = "rest_timer_complete"
}

/// Localized descriptor for a single local notification to schedule on iOS.
public struct CPYNotificationRequest: Equatable, Sendable {
	/// Stable identifier used to deduplicate or cancel the notification.
	public let id: String
	/// Semantic category stored in notification metadata.
	public let kind: CPYNotificationKind
	/// Exact date and time when the notification should fire.
	public let fireDate: Date
	/// Localized title shown to the user.
	public let title: String
	/// Localized body text shown to the user.
	public let body: String

	public init(id: String, kind: CPYNotificationKind, fireDate: Date, title: String, body: String) {
		self.id = id
		self.kind = kind
		self.fireDate = fireDate
		self.title = title
		self.body = body
	}
}

/// Outcome of evaluating or submitting a notification schedule request.
public enum CPYNotificationScheduleResult: Equatable, Sendable {
	case scheduled(CPYNotificationRequest)
	case skippedPermissionNotGranted
	case skippedNotOptedIn
	case skippedRespectfulSilence
	case skippedInvalidScheduleTime
}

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

/// Schedules and cancels local trial and daily reminders while enforcing respectful silence.
public final class CPYNotificationScheduler: Sendable {
	/// Identifier used for the single trial-ending reminder request.
	public static let trialReminderID = "capyclub.trial_ending_reminder"
	/// Prefix applied to daily gentle reminder identifiers, followed by the 1-based inactive day number.
	public static let dailyReminderIDPrefix = "capyclub.daily_reminder."
	/// Lead time before trial expiration to fire the reminder, in seconds (48 hours).
	public static let trialReminderLeadTime: TimeInterval = 2 * 86_400
	/// Inclusive bounds (in consecutive inactive days) allowed for the respectful-silence threshold.
	public static let respectfulSilenceRange = 5...7
	/// Number of seconds in a nominal 24-hour day.
	public static let secondsPerDay: TimeInterval = 86_400

	private let client: CPYNotificationCenterClient
	private let calendar: Calendar
	/// Consecutive inactive days before daily reminders stop, clamped to ``respectfulSilenceRange``.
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
