package com.capyclub.app.notifications

import kotlin.native.ObjCName

/** Platform boundary for querying permission state and managing scheduled local notifications. */
@ObjCName(name = "CPYNotificationScheduler", swiftName = "CPYNotificationScheduler", exact = true)
interface NotificationScheduler {
	fun permissionStatus(): NotificationPermissionStatus

	fun schedule(request: NotificationRequest): NotificationScheduleResult

	fun scheduleAll(requests: List<NotificationRequest>): List<NotificationScheduleResult> = requests.map(::schedule)

	fun cancel(id: String)

	fun cancelByKind(kind: NotificationKind)

	fun cancelAll()
}

/**
 * Fallback [NotificationScheduler] that performs no scheduling and reports a fixed [status].
 *
 * @property status Permission status returned by [permissionStatus]; defaults to [NotificationPermissionStatus.NOT_DETERMINED].
 */
@ObjCName(name = "CPYNoOpNotificationScheduler", swiftName = "CPYNoOpNotificationScheduler", exact = true)
class NoOpNotificationScheduler(
	private val status: NotificationPermissionStatus = NotificationPermissionStatus.NOT_DETERMINED,
) : NotificationScheduler {
	override fun permissionStatus(): NotificationPermissionStatus = status

	override fun schedule(request: NotificationRequest): NotificationScheduleResult =
		NotificationScheduleResult.SkippedPermissionNotGranted

	override fun cancel(id: String) = Unit

	override fun cancelByKind(kind: NotificationKind) = Unit

	override fun cancelAll() = Unit
}
