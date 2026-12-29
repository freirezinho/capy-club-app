@testable import CapyClubUI
import Foundation
import Testing
import UIKit

@MainActor
@Suite("Onboarding Golden Snapshots")
struct CPYOnboardingSnapshotTests {
	@Test func golden_step1_english() {
		let controller = makeController(step: .mascotName, mascotName: "Capy", locale: Locale(identifier: "en"))
		assertGolden(controller, named: "step1.en", testName: "test_golden_step1_english")
	}

	@Test func golden_step1_portugueseBR() {
		let controller = makeController(step: .mascotName, mascotName: "Capi", locale: Locale(identifier: "pt-BR"))
		assertGolden(controller, named: "step1.ptBR", testName: "test_golden_step1_portugueseBR")
	}

	@Test func golden_step2_english() {
		let controller = makeController(step: .weeklyGoal, weeklyGoal: 3, locale: Locale(identifier: "en"))
		assertGolden(controller, named: "step2.en", testName: "test_golden_step2_english")
	}

	@Test func golden_step2_portugueseBR() {
		let controller = makeController(step: .weeklyGoal, weeklyGoal: 3, locale: Locale(identifier: "pt-BR"))
		assertGolden(controller, named: "step2.ptBR", testName: "test_golden_step2_portugueseBR")
	}

	@Test func golden_step3_english() {
		let controller = makeController(step: .healthPermission, locale: Locale(identifier: "en"))
		assertGolden(controller, named: "step3.en", testName: "test_golden_step3_english")
	}

	@Test func golden_step3_portugueseBR() {
		let controller = makeController(step: .healthPermission, locale: Locale(identifier: "pt-BR"))
		assertGolden(controller, named: "step3.ptBR", testName: "test_golden_step3_portugueseBR")
	}

	private func makeController(
		step: CPYOnboardingStep,
		mascotName: String = "",
		weeklyGoal: Int = CPYOnboardingDefaults.defaultWeeklyGoal,
		locale: Locale
	) -> CPYOnboardingViewController {
		let controller = CPYOnboardingViewController(autoStartOnViewDidLoad: false)
		controller.loadViewIfNeeded()
		let presenter = CPYOnboardingPresenter(locale: locale)
		let state = CPYOnboardingState(
			currentStep: step,
			mascotNameInput: mascotName,
			defaultMascotName: CPYL10n.tr(CPYL10n.Key.onboardingDefaultMascotName, locale: locale),
			weeklyGoal: weeklyGoal
		)
		controller.display(presenter.makeViewModel(from: state))
		return controller
	}
}
