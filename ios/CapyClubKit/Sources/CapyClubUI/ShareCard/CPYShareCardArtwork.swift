import CoreGraphics
import UIKit

final class CPYMascotSilhouetteView: UIView {
	private let stageId: String
	private let palette: CPYShareCardPalette

	init(stageId: String, palette: CPYShareCardPalette) {
		self.stageId = stageId
		self.palette = palette
		super.init(frame: .zero)
		isOpaque = false
		backgroundColor = .clear
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported")
	}

	override func draw(_ rect: CGRect) {
		if let bundled = UIImage(named: "mascot_stage_\(stageId)", in: .module, with: nil) {
			let imageSize = bundled.size
			let scale = min(rect.width / imageSize.width, rect.height / imageSize.height)
			let drawSize = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
			let drawOrigin = CGPoint(x: rect.midX - drawSize.width / 2, y: rect.midY - drawSize.height / 2)
			bundled.draw(in: CGRect(origin: drawOrigin, size: drawSize))
			return
		}
		guard let ctx = UIGraphicsGetCurrentContext() else { return }
		ctx.saveGState()
		switch stageId {
		case "2":
			drawStage2Strider(in: ctx, rect: rect)
		case "3A":
			drawStage3AMighty(in: ctx, rect: rect)
		case "3B":
			drawStage3BAgile(in: ctx, rect: rect)
		default:
			drawStage1Loaf(in: ctx, rect: rect)
		}
		ctx.restoreGState()
	}

	private func drawStage1Loaf(in ctx: CGContext, rect: CGRect) {
		drawGroundShadow(in: ctx, rect: CGRect(x: rect.midX - 66, y: rect.midY + 46, width: 132, height: 18))

		let bodyRect = CGRect(x: rect.midX - 64, y: rect.midY - 12, width: 128, height: 64)
		let bodyPath = UIBezierPath(roundedRect: bodyRect, cornerRadius: 32)
		palette.mascotBody.setFill()
		bodyPath.fill()

		let headRect = CGRect(x: rect.midX + 12, y: rect.midY - 38, width: 64, height: 52)
		let headPath = UIBezierPath(roundedRect: headRect, cornerRadius: 24)
		palette.mascotBody.setFill()
		headPath.fill()

		drawEar(in: ctx, center: CGPoint(x: rect.midX + 26, y: rect.midY - 36), radius: 10)
		drawEar(in: ctx, center: CGPoint(x: rect.midX + 46, y: rect.midY - 38), radius: 9)
		drawSnout(in: ctx, rect: CGRect(x: rect.midX + 54, y: rect.midY - 20, width: 26, height: 22))
		drawClosedEye(in: ctx, center: CGPoint(x: rect.midX + 44, y: rect.midY - 18))
		drawBlush(in: ctx, center: CGPoint(x: rect.midX + 36, y: rect.midY - 6))
		drawTuckedPaws(in: ctx, y: rect.midY + 44, xs: [rect.midX - 32, rect.midX + 22])
	}

	private func drawStage2Strider(in ctx: CGContext, rect: CGRect) {
		drawGroundShadow(in: ctx, rect: CGRect(x: rect.midX - 60, y: rect.midY + 62, width: 120, height: 16))

		drawLeg(in: ctx, rect: CGRect(x: rect.midX - 42, y: rect.midY + 24, width: 18, height: 42))
		drawLeg(in: ctx, rect: CGRect(x: rect.midX - 16, y: rect.midY + 26, width: 18, height: 40))
		drawLeg(in: ctx, rect: CGRect(x: rect.midX + 18, y: rect.midY + 24, width: 18, height: 42))

		let bodyRect = CGRect(x: rect.midX - 54, y: rect.midY - 16, width: 108, height: 54)
		palette.mascotBody.setFill()
		UIBezierPath(roundedRect: bodyRect, cornerRadius: 26).fill()

		let headRect = CGRect(x: rect.midX + 14, y: rect.midY - 52, width: 62, height: 50)
		palette.mascotBody.setFill()
		UIBezierPath(roundedRect: headRect, cornerRadius: 22).fill()

		drawEar(in: ctx, center: CGPoint(x: rect.midX + 26, y: rect.midY - 52), radius: 10)
		drawEar(in: ctx, center: CGPoint(x: rect.midX + 46, y: rect.midY - 53), radius: 9)
		drawSnout(in: ctx, rect: CGRect(x: rect.midX + 54, y: rect.midY - 34, width: 26, height: 22))
		drawOpenEye(in: ctx, center: CGPoint(x: rect.midX + 44, y: rect.midY - 32))
		drawBlush(in: ctx, center: CGPoint(x: rect.midX + 34, y: rect.midY - 20))
	}

	private func drawStage3AMighty(in ctx: CGContext, rect: CGRect) {
		let auraRect = CGRect(x: rect.midX - 88, y: rect.midY - 76, width: 176, height: 152)
		palette.accent.withAlphaComponent(0.18).setStroke()
		let auraPath = UIBezierPath(ovalIn: auraRect)
		auraPath.lineWidth = 4
		auraPath.stroke()

		drawGroundShadow(in: ctx, rect: CGRect(x: rect.midX - 68, y: rect.midY + 64, width: 136, height: 18))
		drawLeg(in: ctx, rect: CGRect(x: rect.midX - 48, y: rect.midY + 22, width: 22, height: 46))
		drawLeg(in: ctx, rect: CGRect(x: rect.midX - 18, y: rect.midY + 26, width: 20, height: 42))
		drawLeg(in: ctx, rect: CGRect(x: rect.midX + 20, y: rect.midY + 22, width: 22, height: 46))

		let torsoRect = CGRect(x: rect.midX - 60, y: rect.midY - 26, width: 118, height: 64)
		palette.mascotBody.setFill()
		UIBezierPath(roundedRect: torsoRect, cornerRadius: 30).fill()

		let chestHighlight = CGRect(x: rect.midX + 8, y: rect.midY - 12, width: 38, height: 34)
		palette.surface.withAlphaComponent(0.24).setFill()
		UIBezierPath(ovalIn: chestHighlight).fill()

		let headRect = CGRect(x: rect.midX + 12, y: rect.midY - 62, width: 66, height: 54)
		palette.mascotBody.setFill()
		UIBezierPath(roundedRect: headRect, cornerRadius: 23).fill()

		drawEar(in: ctx, center: CGPoint(x: rect.midX + 26, y: rect.midY - 62), radius: 10)
		drawEar(in: ctx, center: CGPoint(x: rect.midX + 46, y: rect.midY - 63), radius: 9)
		drawSnout(in: ctx, rect: CGRect(x: rect.midX + 56, y: rect.midY - 42, width: 26, height: 22))
		drawOpenEye(in: ctx, center: CGPoint(x: rect.midX + 46, y: rect.midY - 42))
		drawBlush(in: ctx, center: CGPoint(x: rect.midX + 35, y: rect.midY - 29))
	}

	private func drawStage3BAgile(in ctx: CGContext, rect: CGRect) {
		drawMotionArcs(in: ctx, origin: CGPoint(x: rect.midX - 88, y: rect.midY - 12))
		drawGroundShadow(in: ctx, rect: CGRect(x: rect.midX - 64, y: rect.midY + 64, width: 128, height: 14))

		drawAngledLeg(in: ctx, center: CGPoint(x: rect.midX - 42, y: rect.midY + 42), angle: 0.35)
		drawAngledLeg(in: ctx, center: CGPoint(x: rect.midX + 24, y: rect.midY + 42), angle: -0.35)

		ctx.saveGState()
		ctx.translateBy(x: rect.midX - 4, y: rect.midY + 4)
		ctx.rotate(by: -0.1)
		let sleekBody = CGRect(x: -56, y: -24, width: 112, height: 48)
		palette.mascotBody.setFill()
		UIBezierPath(roundedRect: sleekBody, cornerRadius: 24).fill()
		ctx.restoreGState()

		let headRect = CGRect(x: rect.midX + 18, y: rect.midY - 56, width: 62, height: 48)
		palette.mascotBody.setFill()
		UIBezierPath(roundedRect: headRect, cornerRadius: 22).fill()

		drawEar(in: ctx, center: CGPoint(x: rect.midX + 30, y: rect.midY - 56), radius: 10)
		drawEar(in: ctx, center: CGPoint(x: rect.midX + 48, y: rect.midY - 57), radius: 9)
		drawSnout(in: ctx, rect: CGRect(x: rect.midX + 58, y: rect.midY - 38, width: 25, height: 21))
		drawOpenEye(in: ctx, center: CGPoint(x: rect.midX + 48, y: rect.midY - 36))
		drawBlush(in: ctx, center: CGPoint(x: rect.midX + 38, y: rect.midY - 24))
	}

	private func drawGroundShadow(in ctx: CGContext, rect: CGRect) {
		palette.mascotDetail.withAlphaComponent(0.18).setFill()
		UIBezierPath(ovalIn: rect).fill()
	}

	private func drawLeg(in ctx: CGContext, rect: CGRect) {
		palette.mascotBody.setFill()
		UIBezierPath(roundedRect: rect, cornerRadius: rect.width / 2).fill()
	}

	private func drawAngledLeg(in ctx: CGContext, center: CGPoint, angle: CGFloat) {
		ctx.saveGState()
		ctx.translateBy(x: center.x, y: center.y)
		ctx.rotate(by: angle)
		palette.mascotBody.setFill()
		UIBezierPath(roundedRect: CGRect(x: -8, y: -22, width: 16, height: 44), cornerRadius: 8).fill()
		ctx.restoreGState()
	}

	private func drawEar(in ctx: CGContext, center: CGPoint, radius: CGFloat) {
		let outer = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
		palette.mascotBody.setFill()
		UIBezierPath(ovalIn: outer).fill()
		let inner = outer.insetBy(dx: 3.5, dy: 3.5)
		palette.mascotDetail.withAlphaComponent(0.45).setFill()
		UIBezierPath(ovalIn: inner).fill()
	}

	private func drawSnout(in ctx: CGContext, rect: CGRect) {
		palette.mascotDetail.withAlphaComponent(0.28).setFill()
		UIBezierPath(roundedRect: rect, cornerRadius: 10).fill()
		let nose = CGRect(x: rect.maxX - 10, y: rect.minY + 4, width: 7, height: 5)
		palette.mascotDetail.setFill()
		UIBezierPath(ovalIn: nose).fill()
	}

	private func drawClosedEye(in ctx: CGContext, center: CGPoint) {
		let path = UIBezierPath()
		path.move(to: CGPoint(x: center.x - 6, y: center.y))
		path.addQuadCurve(
			to: CGPoint(x: center.x + 6, y: center.y),
			controlPoint: CGPoint(x: center.x, y: center.y + 5)
		)
		path.lineWidth = 2.6
		path.lineCapStyle = .round
		palette.mascotDetail.setStroke()
		path.stroke()
	}

	private func drawOpenEye(in ctx: CGContext, center: CGPoint) {
		let eye = CGRect(x: center.x - 3.5, y: center.y - 3.5, width: 7, height: 7)
		palette.mascotDetail.setFill()
		UIBezierPath(ovalIn: eye).fill()
		let glint = CGRect(x: center.x - 1.5, y: center.y - 2.5, width: 2.2, height: 2.2)
		UIColor.white.setFill()
		UIBezierPath(ovalIn: glint).fill()
	}

	private func drawBlush(in ctx: CGContext, center: CGPoint) {
		let cheek = CGRect(x: center.x - 6, y: center.y - 3.5, width: 12, height: 7)
		palette.accent.withAlphaComponent(0.45).setFill()
		UIBezierPath(ovalIn: cheek).fill()
	}

	private func drawTuckedPaws(in ctx: CGContext, y: CGFloat, xs: [CGFloat]) {
		palette.mascotDetail.withAlphaComponent(0.32).setFill()
		for x in xs {
			let paw = CGRect(x: x - 11, y: y - 5, width: 22, height: 10)
			UIBezierPath(roundedRect: paw, cornerRadius: 5).fill()
		}
	}

	private func drawMotionArcs(in ctx: CGContext, origin: CGPoint) {
		palette.accent.withAlphaComponent(0.5).setStroke()
		for index in 0..<3 {
			let yOffset = CGFloat(index) * 14
			let length = CGFloat(28 - index * 6)
			let path = UIBezierPath()
			path.move(to: CGPoint(x: origin.x, y: origin.y + yOffset))
			path.addLine(to: CGPoint(x: origin.x + length, y: origin.y + yOffset))
			path.lineWidth = 3
			path.lineCapStyle = .round
			path.stroke()
		}
	}
}

final class CPYCosmeticArtworkView: UIView {
	private let slot: CPYShareCardLayerSlot
	private let assetName: String
	private let palette: CPYShareCardPalette

	init(slot: CPYShareCardLayerSlot, assetName: String, palette: CPYShareCardPalette) {
		self.slot = slot
		self.assetName = assetName
		self.palette = palette
		super.init(frame: .zero)
		isOpaque = false
		backgroundColor = .clear
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported")
	}

	override func draw(_ rect: CGRect) {
		if let bundled = UIImage(named: assetName, in: .module, compatibleWith: nil) {
			bundled.draw(in: rect)
			return
		}
		guard let ctx = UIGraphicsGetCurrentContext() else { return }
		ctx.saveGState()
		switch slot {
		case .scene:
			drawSceneCosmetic(in: ctx, rect: rect)
		case .head:
			drawHeadCosmetic(in: ctx, rect: rect)
		}
		ctx.restoreGState()
	}

	private func drawSceneCosmetic(in ctx: CGContext, rect: CGRect) {
		let lower = assetName.lowercased()
		if lower.contains("onsen") {
			drawOnsenScene(in: ctx, rect: rect)
		} else if lower.contains("sunrise") || lower.contains("meadow") {
			drawSunriseMeadowScene(in: ctx, rect: rect)
		} else {
			drawClubArchScene(in: ctx, rect: rect)
		}
	}

	private func drawOnsenScene(in ctx: CGContext, rect: CGRect) {
		let poolRect = CGRect(x: rect.minX + 18, y: rect.midY + 26, width: rect.width - 36, height: 64)
		UIColor.cpy.color(hex: 0x5B9AA9, alpha: 0.42).setFill()
		UIBezierPath(roundedRect: poolRect, cornerRadius: 32).fill()

		let rimRect = poolRect.insetBy(dx: -6, dy: -6)
		UIColor.cpy.color(hex: 0x8B6447, alpha: 0.45).setStroke()
		let rim = UIBezierPath(roundedRect: rimRect, cornerRadius: 36)
		rim.lineWidth = 5
		rim.stroke()

		palette.foreground.withAlphaComponent(0.26).setStroke()
		for offsetX in [-54.0, 0.0, 56.0] {
			let baseX = rect.midX + CGFloat(offsetX)
			let steam = UIBezierPath()
			steam.move(to: CGPoint(x: baseX, y: rect.midY + 18))
			steam.addCurve(
				to: CGPoint(x: baseX + 6, y: rect.midY - 56),
				controlPoint1: CGPoint(x: baseX - 16, y: rect.midY - 12),
				controlPoint2: CGPoint(x: baseX + 18, y: rect.midY - 34)
			)
			steam.lineWidth = 4
			steam.lineCapStyle = .round
			steam.stroke()
		}
	}

	private func drawSunriseMeadowScene(in ctx: CGContext, rect: CGRect) {
		ctx.saveGState()
		UIBezierPath(ovalIn: rect.insetBy(dx: 18, dy: 18)).addClip()

		let sunRect = CGRect(x: rect.midX - 52, y: rect.minY + 26, width: 104, height: 104)
		palette.accent.withAlphaComponent(0.28).setFill()
		UIBezierPath(ovalIn: sunRect).fill()

		let hillBack = CGRect(x: rect.minX - 10, y: rect.midY + 22, width: rect.width + 20, height: 96)
		UIColor.cpy.color(hex: 0x6B9A68, alpha: 0.34).setFill()
		UIBezierPath(ovalIn: hillBack).fill()

		let hillFront = CGRect(x: rect.minX + 20, y: rect.midY + 42, width: rect.width - 10, height: 84)
		UIColor.cpy.color(hex: 0x4F7D52, alpha: 0.36).setFill()
		UIBezierPath(ovalIn: hillFront).fill()
		ctx.restoreGState()
	}

	private func drawClubArchScene(in ctx: CGContext, rect: CGRect) {
		let archRect = rect.insetBy(dx: 28, dy: 24)
		palette.accent.withAlphaComponent(0.22).setStroke()
		let arch = UIBezierPath(roundedRect: archRect, cornerRadius: archRect.width / 2)
		arch.lineWidth = 6
		arch.stroke()
	}

	private func drawHeadCosmetic(in ctx: CGContext, rect: CGRect) {
		let lower = assetName.lowercased()
		if lower.contains("sweatband") || lower.contains("headband") {
			drawSweatband(in: ctx, rect: rect)
		} else if lower.contains("crown") {
			drawCrown(in: ctx, rect: rect)
		} else {
			drawYuzuCitrus(in: ctx, rect: rect)
		}
	}

	private func drawYuzuCitrus(in ctx: CGContext, rect: CGRect) {
		let fruitRect = CGRect(x: rect.midX - 16, y: rect.midY - 14, width: 32, height: 28)
		UIColor.cpy.color(hex: 0xF5B335).setFill()
		UIBezierPath(ovalIn: fruitRect).fill()

		let highlight = CGRect(x: fruitRect.minX + 6, y: fruitRect.minY + 5, width: 8, height: 5)
		UIColor.cpy.color(hex: 0xFFE38F).setFill()
		UIBezierPath(ovalIn: highlight).fill()

		let leaf = UIBezierPath()
		leaf.move(to: CGPoint(x: fruitRect.midX, y: fruitRect.minY + 1))
		leaf.addQuadCurve(
			to: CGPoint(x: fruitRect.midX + 14, y: fruitRect.minY - 8),
			controlPoint: CGPoint(x: fruitRect.midX + 4, y: fruitRect.minY - 10)
		)
		leaf.addQuadCurve(
			to: CGPoint(x: fruitRect.midX, y: fruitRect.minY + 1),
			controlPoint: CGPoint(x: fruitRect.midX + 12, y: fruitRect.minY)
		)
		UIColor.cpy.color(hex: 0x4E8E4B).setFill()
		leaf.fill()
	}

	private func drawSweatband(in ctx: CGContext, rect: CGRect) {
		let bandRect = CGRect(x: rect.midX - 28, y: rect.midY - 8, width: 56, height: 14)
		palette.accent.setFill()
		UIBezierPath(roundedRect: bandRect, cornerRadius: 7).fill()

		let stripeRect = CGRect(x: bandRect.minX + 4, y: bandRect.midY - 2, width: bandRect.width - 8, height: 4)
		palette.onAccent.withAlphaComponent(0.9).setFill()
		UIBezierPath(roundedRect: stripeRect, cornerRadius: 2).fill()
	}

	private func drawCrown(in ctx: CGContext, rect: CGRect) {
		let path = UIBezierPath()
		path.move(to: CGPoint(x: rect.midX - 18, y: rect.midY + 10))
		path.addLine(to: CGPoint(x: rect.midX - 20, y: rect.midY - 10))
		path.addLine(to: CGPoint(x: rect.midX - 8, y: rect.midY))
		path.addLine(to: CGPoint(x: rect.midX, y: rect.midY - 14))
		path.addLine(to: CGPoint(x: rect.midX + 8, y: rect.midY))
		path.addLine(to: CGPoint(x: rect.midX + 20, y: rect.midY - 10))
		path.addLine(to: CGPoint(x: rect.midX + 18, y: rect.midY + 10))
		path.close()
		UIColor.cpy.color(hex: 0xF2BA3B).setFill()
		path.fill()
	}
}
