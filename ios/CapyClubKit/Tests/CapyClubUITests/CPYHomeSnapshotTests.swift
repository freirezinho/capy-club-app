@testable import CapyClubUI
import Foundation
import Testing
import UIKit

@MainActor
@Suite("Home Golden Snapshots")
struct CPYHomeSnapshotTests {
	private static let equippedLayers: [CPYShareCardRenderLayer] = [
		CPYShareCardRenderLayer(slot: .scene, itemId: "scene_onsen", assetName: "scene_onsen", zIndex: -1),
		CPYShareCardRenderLayer(
			slot: .head,
			itemId: "head_yuzu",
			assetName: "head_yuzu",
			zIndex: 1,
			transform: CGAffineTransform(translationX: 46, y: -56)
		)
	]

	@Test func golden_defaultEnglish() {
		let controller = makeController(
			state: CPYHomeState(
				mascotName: "Boba",
				stageId: "1",
				moodKind: .chilling,
				weeklyCompleted: 1,
				weeklyGoal: 3,
				stampBalance: 25,
				priorityCandidates: [.stepsMinimumDay(currentSteps: 3400, goalSteps: 5000, isClaimed: false)]
			),
			locale: Locale(identifier: "en")
		)

		assertGolden(controller, named: "default.en", testName: "test_golden_defaultEnglish")
	}

	@Test func golden_defaultPortugueseBR() {
		let controller = makeController(
			state: CPYHomeState(
				mascotName: "Boba",
				stageId: "1",
				moodKind: .chilling,
				weeklyCompleted: 1,
				weeklyGoal: 3,
				stampBalance: 25,
				priorityCandidates: [.stepsMinimumDay(currentSteps: 3400, goalSteps: 5000, isClaimed: false)]
			),
			locale: Locale(identifier: "pt-BR")
		)

		assertGolden(controller, named: "default.ptBR", testName: "test_golden_defaultPortugueseBR")
	}

	@Test func golden_glowRestedEnglish() {
		let controller = makeController(
			state: CPYHomeState(
				mascotName: "Boba",
				stageId: "2",
				moodKind: .vibrant,
				weeklyCompleted: 3,
				weeklyGoal: 3,
				stampBalance: 80,
				isGlowActive: true,
				restedBonusReady: true,
				renderLayers: Self.equippedLayers,
				priorityCandidates: [.stepsMinimumDay(currentSteps: 6200, goalSteps: 5000, isClaimed: false)],
				isProUser: true
			),
			locale: Locale(identifier: "en")
		)

		assertGolden(controller, named: "glowRested.en", testName: "test_golden_glowRestedEnglish")
	}

	@Test func golden_glowRestedPortugueseBR() {
		let controller = makeController(
			state: CPYHomeState(
				mascotName: "Boba",
				stageId: "2",
				moodKind: .vibrant,
				weeklyCompleted: 3,
				weeklyGoal: 3,
				stampBalance: 80,
				isGlowActive: true,
				restedBonusReady: true,
				renderLayers: Self.equippedLayers,
				priorityCandidates: [.stepsMinimumDay(currentSteps: 6200, goalSteps: 5000, isClaimed: false)],
				isProUser: true
			),
			locale: Locale(identifier: "pt-BR")
		)

		assertGolden(controller, named: "glowRested.ptBR", testName: "test_golden_glowRestedPortugueseBR")
	}

	@Test func golden_undoBannerEnglish() {
		let controller = makeController(
			state: CPYHomeState(
				mascotName: "Boba",
				stageId: "1",
				moodKind: .vibrant,
				weeklyCompleted: 2,
				weeklyGoal: 3,
				stampBalance: 45,
				isGlowActive: true,
				undoBanner: .active(sessionId: "s-1", modality: .running, stampsEarned: 20)
			),
			locale: Locale(identifier: "en")
		)

		assertGolden(controller, named: "undoBanner.en", testName: "test_golden_undoBannerEnglish")
	}

	private func makeController(state: CPYHomeState, locale: Locale) -> CPYHomeViewController {
		let controller = CPYHomeViewController(autoLoadOnViewDidLoad: false)
		controller.loadViewIfNeeded()
		let presenter = CPYHomePresenter(locale: locale)
		controller.display(presenter.makeViewModel(from: state))
		return controller
	}
}
