import CapyClubShared
import Foundation

public extension Date {
	/// Returns this date represented as Unix epoch milliseconds (`Int64`).
	var cpyEpochMs: Int64 {
		Int64((timeIntervalSince1970 * 1_000.0).rounded())
	}

	/// Creates a `Date` from a Unix epoch millisecond timestamp (`Int64`).
	init(cpyEpochMs: Int64) {
		self.init(timeIntervalSince1970: TimeInterval(cpyEpochMs) / 1_000.0)
	}
}

public extension Optional where Wrapped == Int {
	/// Converts an optional Swift `Int` into a nullable `KotlinInt` for KMP calls.
	var cpyKotlinInt: KotlinInt? {
		map { KotlinInt(int: Int32($0)) }
	}
}

public extension Optional where Wrapped == KotlinInt {
	/// Converts a nullable `KotlinInt` from KMP into an optional Swift `Int`.
	var cpySwiftInt: Int? {
		map { Int($0.int32Value) }
	}
}

public extension Optional where Wrapped == Int64 {
	/// Converts an optional Swift `Int64` into a nullable `KotlinLong` for KMP calls.
	var cpyKotlinLong: KotlinLong? {
		map { KotlinLong(longLong: $0) }
	}
}

public extension Optional where Wrapped == KotlinLong {
	/// Converts a nullable `KotlinLong` from KMP into an optional Swift `Int64`.
	var cpySwiftInt64: Int64? {
		map { $0.int64Value }
	}
}

public extension Optional where Wrapped == Date {
	/// Converts an optional `Date` into a nullable Unix epoch millisecond `KotlinLong` for KMP calls.
	var cpyEpochMsKotlinLong: KotlinLong? {
		map { KotlinLong(longLong: $0.cpyEpochMs) }
	}
}
