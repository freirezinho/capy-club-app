package com.capyclub.app.usecase

import com.capyclub.app.model.WidgetSnapshot

/** Synchronous callback invoked after a committed domain mutation produces a refreshed [WidgetSnapshot]. */
fun interface WidgetSnapshotHook {
	/** Receives the refreshed [snapshot] after its originating SQLite transaction commits. */
	fun onSnapshotUpdated(snapshot: WidgetSnapshot)
}
