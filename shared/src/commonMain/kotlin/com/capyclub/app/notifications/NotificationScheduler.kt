package com.capyclub.app.notifications

interface NotificationScheduler {
	fun permissionStatus(): NotificationPermissionStatus

	fun schedule(request: NotificationRequest): NotificationScheduleResult

	fun scheduleAll(requests: List<NotificationRequest>): List<NotificationScheduleResult> = requests.map(::schedule)

	fun cancel(id: String)

	fun cancelByKind(kind: NotificationKind)

	fun cancelAll()
}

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
