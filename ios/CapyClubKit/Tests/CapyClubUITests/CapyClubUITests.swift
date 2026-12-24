@testable import CapyClubUI
import Foundation
import Testing
import UIKit

@MainActor
@Suite("Sample VIP scene")
struct SampleSceneTests {
	@Test func vipCycle_presentsLocalizedViewModel() {
		let locale = Locale(identifier: "pt-BR")

		let controller = SampleViewController.make(locale: locale, done: 2, goal: 4)

		#expect(controller.lastModel?.title == "Bem-vindo ao clube")
		#expect(controller.lastModel?.progress == "2 de 4 treinos nesta semana")
		#expect(controller.router?.viewController === controller)
	}

	@Test func golden_english() {
		let locale = Locale(identifier: "en")

		let controller = SampleViewController.make(locale: locale, done: 3, goal: 4)

		assertGolden(controller, named: "en", testName: "test_golden_english")
	}

	@Test func golden_portugueseBR() {
		let locale = Locale(identifier: "pt-BR")

		let controller = SampleViewController.make(locale: locale, done: 3, goal: 4)

		assertGolden(controller, named: "ptBR", testName: "test_golden_portugueseBR")
	}
}

@Suite("Design tokens")
struct TokensTests {
	private typealias Hex = CPYColor.Hex

	private struct Pair: CustomTestStringConvertible, Sendable {
		let name: String
		let foreground: UInt32
		let background: UInt32
		var testDescription: String { name }
	}

	private static let textPairs = [
		Pair(name: "primary/light", foreground: Hex.textPrimary, background: Hex.background),
		Pair(name: "secondary/light", foreground: Hex.textSecondary, background: Hex.background),
		Pair(name: "accent/light", foreground: Hex.accentTextLight, background: Hex.background),
		Pair(name: "onActiveFill", foreground: Hex.onActiveFill, background: Hex.activeFill),
		Pair(name: "primary/dark", foreground: Hex.textPrimaryDark, background: Hex.backgroundDark),
		Pair(name: "secondary/dark", foreground: Hex.textSecondaryDark, background: Hex.backgroundDark),
		Pair(name: "accent/dark", foreground: Hex.activeFillOnDark, background: Hex.backgroundDark)
	]

	@Test(arguments: textPairs)
	private func textPair_meetsWCAGAA(_ pair: Pair) {
		let minimumRatio = 4.5

		let ratio = CPYContrast.ratio(pair.foreground, pair.background)

		#expect(ratio >= minimumRatio)
	}

	@Test func minimumDayRing_meetsNonTextContrast() {
		let minimumRatio = 3.0

		let lightRatio = CPYContrast.ratio(Hex.minimumDayRing, Hex.background)
		let darkRatio = CPYContrast.ratio(Hex.minimumDayRing, Hex.backgroundDark)

		#expect(lightRatio >= minimumRatio)
		#expect(darkRatio >= minimumRatio)
	}

	@Test func tdd_hexValues() {
		let expectedActiveFill: UInt32 = 0xC4522E
		let expectedMinimumDayRing: UInt32 = 0xE26D47

		let actualActiveFill = Hex.activeFill
		let actualMinimumDayRing = Hex.minimumDayRing

		#expect(actualActiveFill == expectedActiveFill)
		#expect(actualMinimumDayRing == expectedMinimumDayRing)
	}
}

@Suite("Localization")
struct L10nTests {
	private static let keys = [
		CPYL10n.Key.appName, CPYL10n.Key.sceneSampleTitle, CPYL10n.Key.sceneSampleSubtitle,
		CPYL10n.Key.sceneSampleCta,
		CPYL10n.Key.notificationDailyTitle, CPYL10n.Key.notificationDailyBody,
		CPYL10n.Key.notificationTrialTitle, CPYL10n.Key.notificationTrialBody
	]

	@Test(arguments: keys)
	func key_resolvesInBothLocales_andPtBRDiffers(_ key: String) {
		let englishLocale = Locale(identifier: "en")
		let portugueseLocale = Locale(identifier: "pt-BR")

		let english = CPYL10n.tr(key, locale: englishLocale)
		let portuguese = CPYL10n.tr(key, locale: portugueseLocale)

		#expect(english != key)
		#expect(portuguese != key)
		if key != CPYL10n.Key.appName { #expect(english != portuguese) }
	}

	@Test func formatted() {
		let locale = Locale(identifier: "en")

		let text = CPYL10n.tr(CPYL10n.Key.weeklyProgressFormat, 1, 3, locale: locale)

		#expect(text == "1 of 3 workouts this week")
	}
}

@MainActor
@Suite("Reduce Motion", .serialized)
struct MotionTests {
	@Test func reduceMotion_appliesChangesSynchronously() {
		CPYMotion.reduceMotionOverride = true
		defer { CPYMotion.reduceMotionOverride = nil }
		let view = UIView()
		var completed = false

		CPYMotion.animate(animations: { view.alpha = 0 }, completion: { completed = $0 })

		#expect(view.alpha == 0)
		#expect(completed)
	}
}
