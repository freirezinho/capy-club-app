import CapyClubShared
import CapyClubUI
import Foundation

extension Date: CPYCompatible {}
extension Optional: CPYCompatible {}

public extension CPYNamespace where Base == Date {
	/// Returns this date represented as Unix epoch milliseconds (`Int64`).
	var epochMs: Int64 {
		Int64((base.timeIntervalSince1970 * 1_000.0).rounded())
	}
}

public extension CPYNamespace where Base == Date.Type {
	/// Creates a `Date` from a Unix epoch millisecond timestamp (`Int64`).
	func from(epochMs: Int64) -> Date {
		Date(timeIntervalSince1970: TimeInterval(epochMs) / 1_000.0)
	}
}

public extension CPYNamespace where Base == Int? {
	/// Converts an optional Swift `Int` into a nullable `KotlinInt` for KMP calls.
	var kotlinInt: KotlinInt? {
		base.map { KotlinInt(int: Int32($0)) }
	}
}

public extension CPYNamespace where Base == KotlinInt? {
	/// Converts a nullable `KotlinInt` from KMP into an optional Swift `Int`.
	var swiftInt: Int? {
		base.map { Int($0.int32Value) }
	}
}

public extension CPYNamespace where Base == Int64? {
	/// Converts an optional Swift `Int64` into a nullable `KotlinLong` for KMP calls.
	var kotlinLong: KotlinLong? {
		base.map { KotlinLong(longLong: $0) }
	}
}

public extension CPYNamespace where Base == KotlinLong? {
	/// Converts a nullable `KotlinLong` from KMP into an optional Swift `Int64`.
	var swiftInt64: Int64? {
		base.map { $0.int64Value }
	}
}

public extension CPYNamespace where Base == Date? {
	/// Converts an optional `Date` into a nullable Unix epoch millisecond `KotlinLong` for KMP calls.
	var epochMsKotlinLong: KotlinLong? {
		base.map { KotlinLong(longLong: $0.cpy.epochMs) }
	}
}
