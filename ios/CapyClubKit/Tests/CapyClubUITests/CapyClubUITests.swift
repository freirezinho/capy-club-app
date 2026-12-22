@testable import CapyClubUI
import XCTest

final class SampleSceneTests: XCTestCase {
	func test_vipCycle_presentsLocalizedViewModel() {
		let controller = SampleViewController.make(locale: Locale(identifier: "pt-BR"), done: 2, goal: 4)
		XCTAssertEqual(controller.lastModel?.title, "Bem-vindo ao clube")
		XCTAssertEqual(controller.lastModel?.progress, "2 de 4 treinos nesta semana")
		XCTAssertTrue(controller.router?.viewController === controller)
	}

	func test_golden_english() {
		assertGolden(SampleViewController.make(locale: Locale(identifier: "en"), done: 3, goal: 4), named: "en")
	}

	func test_golden_portugueseBR() {
		assertGolden(SampleViewController.make(locale: Locale(identifier: "pt-BR"), done: 3, goal: 4), named: "ptBR")
	}
}

final class TokensTests: XCTestCase {
	private typealias Hex = CapyColor.Hex

	func test_textPairs_meetWCAGAA() {
		struct Pair { let name: String; let foreground: UInt32; let background: UInt32 }
		let pairs = [
			Pair(name: "primary/light", foreground: Hex.textPrimary, background: Hex.background),
			Pair(name: "secondary/light", foreground: Hex.textSecondary, background: Hex.background),
			Pair(name: "accent/light", foreground: Hex.accentTextLight, background: Hex.background),
			Pair(name: "onActiveFill", foreground: Hex.onActiveFill, background: Hex.activeFill),
			Pair(name: "primary/dark", foreground: Hex.textPrimaryDark, background: Hex.backgroundDark),
			Pair(name: "secondary/dark", foreground: Hex.textSecondaryDark, background: Hex.backgroundDark),
			Pair(name: "accent/dark", foreground: Hex.activeFillOnDark, background: Hex.backgroundDark)
		]
		for pair in pairs {
			XCTAssertGreaterThanOrEqual(Contrast.ratio(pair.foreground, pair.background), 4.5, pair.name)
		}
	}

	func test_minimumDayRing_meetsNonTextContrast() {
		XCTAssertGreaterThanOrEqual(Contrast.ratio(Hex.minimumDayRing, Hex.background), 3.0)
		XCTAssertGreaterThanOrEqual(Contrast.ratio(Hex.minimumDayRing, Hex.backgroundDark), 3.0)
	}

	func test_tdd_hexValues() {
		XCTAssertEqual(Hex.activeFill, 0xC4522E)
		XCTAssertEqual(Hex.minimumDayRing, 0xE26D47)
	}
}

final class L10nTests: XCTestCase {
	private let keys = [
		L10n.Key.appName, L10n.Key.sceneSampleTitle, L10n.Key.sceneSampleSubtitle,
		L10n.Key.sceneSampleCta
	]

	func test_everyKey_resolvesInBothLocales_andPtBRDiffers() {
		for key in keys {
			let english = L10n.tr(key, locale: Locale(identifier: "en"))
			let portuguese = L10n.tr(key, locale: Locale(identifier: "pt-BR"))
			XCTAssertNotEqual(english, key)
			XCTAssertNotEqual(portuguese, key)
			if key != L10n.Key.appName { XCTAssertNotEqual(english, portuguese, key) }
		}
	}

	func test_formatted() {
		let text = L10n.tr(L10n.Key.weeklyProgressFormat, 1, 3, locale: Locale(identifier: "en"))
		XCTAssertEqual(text, "1 of 3 workouts this week")
	}
}

final class MotionTests: XCTestCase {
	override func tearDown() {
		Motion.reduceMotionOverride = nil
		super.tearDown()
	}

	func test_reduceMotion_appliesChangesSynchronously() {
		Motion.reduceMotionOverride = true
		let view = UIView()
		var completed = false
		Motion.animate(animations: { view.alpha = 0 }, completion: { completed = $0 })
		XCTAssertEqual(view.alpha, 0)
		XCTAssertTrue(completed)
	}
}
