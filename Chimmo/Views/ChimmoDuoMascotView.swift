import QuartzCore
import SwiftUI

/// Mie & Mou harmonic duo companions.
public struct ChimmoDuoCompanionState: Equatable, Sendable {
    public let sheepBouncePt: CGFloat
    public let sheepEarWiggleDeg: Double
    public let cowBreathScale: CGFloat
    public let cowSleeping: Bool
    public let cowGlowOpacity: Double

    public init(
        sheepBouncePt: CGFloat,
        sheepEarWiggleDeg: Double,
        cowBreathScale: CGFloat,
        cowSleeping: Bool,
        cowGlowOpacity: Double
    ) {
        self.sheepBouncePt = sheepBouncePt
        self.sheepEarWiggleDeg = sheepEarWiggleDeg
        self.cowBreathScale = cowBreathScale
        self.cowSleeping = cowSleeping
        self.cowGlowOpacity = cowGlowOpacity
    }

    public static func compute(
        melodyActive: Bool,
        cowAwake: Bool,
        isPlaying: Bool,
        reduceMotion: Bool
    ) -> ChimmoDuoCompanionState {
        let sleeping = !cowAwake
        let glow = cowAwake ? (isPlaying ? 0.85 : 0.48) : 0.0
        if reduceMotion {
            return ChimmoDuoCompanionState(
                sheepBouncePt: 0.0,
                sheepEarWiggleDeg: 0.0,
                cowBreathScale: 1.0,
                cowSleeping: sleeping,
                cowGlowOpacity: glow
            )
        }
        return ChimmoDuoCompanionState(
            sheepBouncePt: melodyActive ? -3.2 : 0.0,
            sheepEarWiggleDeg: melodyActive ? 7.5 : 0.0,
            cowBreathScale: (cowAwake && isPlaying) ? 1.04 : 1.0,
            cowSleeping: sleeping,
            cowGlowOpacity: glow
        )
    }
}

/// 实时呼吸、错峰眨眼、声部视线跟随与小憩呼吸弧的纯值运动学快照（100% 可单测、严格尊重减弱动态效果）。
public struct ChimmoDuoMotionKinematics: Equatable, Sendable {
    public let sheepBreathY: CGFloat
    public let sheepBreathScaleY: CGFloat
    public let sheepBlinkClosed: Bool
    public let cowBreathY: CGFloat
    public let cowBreathScale: CGFloat
    public let cowBlinkClosed: Bool
    public let sleepArcProgress: Double
    public let gazeOffsetX: CGFloat

    public init(
        sheepBreathY: CGFloat,
        sheepBreathScaleY: CGFloat,
        sheepBlinkClosed: Bool,
        cowBreathY: CGFloat,
        cowBreathScale: CGFloat,
        cowBlinkClosed: Bool,
        sleepArcProgress: Double,
        gazeOffsetX: CGFloat
    ) {
        self.sheepBreathY = sheepBreathY
        self.sheepBreathScaleY = sheepBreathScaleY
        self.sheepBlinkClosed = sheepBlinkClosed
        self.cowBreathY = cowBreathY
        self.cowBreathScale = cowBreathScale
        self.cowBlinkClosed = cowBlinkClosed
        self.sleepArcProgress = sleepArcProgress
        self.gazeOffsetX = gazeOffsetX
    }

    public static func compute(
        phaseTime: Double,
        melodyActive: Bool,
        cowAwake: Bool,
        isPlaying: Bool,
        gazeBias: Double = 0.0,
        reduceMotion: Bool
    ) -> ChimmoDuoMotionKinematics {
        let safeTime = phaseTime.isFinite ? max(0.0, phaseTime) : 0.0
        let safeGaze = gazeBias.isFinite ? max(-1.0, min(1.0, gazeBias)) : 0.0

        if reduceMotion || safeTime <= 0.0001 {
            return ChimmoDuoMotionKinematics(
                sheepBreathY: 0.0,
                sheepBreathScaleY: 1.0,
                sheepBlinkClosed: false,
                cowBreathY: 0.0,
                cowBreathScale: 1.0,
                cowBlinkClosed: false,
                sleepArcProgress: 0.0,
                gazeOffsetX: reduceMotion ? 0.0 : CGFloat(safeGaze)
            )
        }

        let sheepWave = sin(safeTime * (2.0 * Double.pi / 2.9))
        let sheepBreathY = CGFloat(-1.25 * sheepWave)
        let sheepBreathScaleY = CGFloat(1.0 + 0.018 * sheepWave)
        let sheepBlinkLocal = safeTime.truncatingRemainder(dividingBy: 4.7)
        let sheepBlinkClosed = !melodyActive && sheepBlinkLocal >= 0.0 && sheepBlinkLocal < 0.13

        let cowWave = sin(safeTime * (2.0 * Double.pi / 3.8) + 1.1)
        let cowBreathY = CGFloat(-0.95 * cowWave)
        let cowBreathScale = CGFloat(1.0 + ((cowAwake && isPlaying) ? 0.024 : 0.014) * cowWave)
        let cowBlinkLocal = (safeTime + 2.15).truncatingRemainder(dividingBy: 5.6)
        let cowBlinkClosed = cowAwake && cowBlinkLocal >= 0.0 && cowBlinkLocal < 0.13

        let sleepArcProgress = cowAwake ? 0.0 : (safeTime.truncatingRemainder(dividingBy: 3.2) / 3.2)

        return ChimmoDuoMotionKinematics(
            sheepBreathY: sheepBreathY,
            sheepBreathScaleY: sheepBreathScaleY,
            sheepBlinkClosed: sheepBlinkClosed,
            cowBreathY: cowBreathY,
            cowBreathScale: cowBreathScale,
            cowBlinkClosed: cowBlinkClosed,
            sleepArcProgress: sleepArcProgress,
            gazeOffsetX: CGFloat(safeGaze)
        )
    }
}

// MARK: - Private Sculpted Porcelain & Ceramic Drawing Helpers

private func fillEllipticalRadialBloom(
    in ctx: inout GraphicsContext,
    center: CGPoint,
    rx: CGFloat,
    ry: CGFloat,
    angle: CGFloat = 0,
    color: Color,
    centerOpacity: Double,
    midOpacityScale: Double = 0.42
) {
    guard rx > 0.3, ry > 0.3, centerOpacity > 0.002 else { return }
    var tCtx = ctx
    tCtx.translateBy(x: center.x, y: center.y)
    if abs(angle) > 0.0001 {
        tCtx.rotate(by: .radians(Double(angle)))
    }
    tCtx.scaleBy(x: rx, y: ry)
    tCtx.fill(
        Path(ellipseIn: CGRect(x: -1.0, y: -1.0, width: 2.0, height: 2.0)),
        with: .radialGradient(
            Gradient(stops: [
                .init(color: color.opacity(centerOpacity), location: 0.0),
                .init(color: color.opacity(centerOpacity * midOpacityScale), location: 0.48),
                .init(color: color.opacity(0.0), location: 1.0)
            ]),
            center: .zero,
            startRadius: 0,
            endRadius: 1.0
        )
    )
}

/// 「咩 · Mie」3D 德化白青瓷雕塑小羊组件（支持任意缩放与离线 ImageRenderer 渲染）。
public struct ChimmoSheepView: View {
    public let isNight: Bool
    public let accentColor: Color
    public var isSinging: Bool = false
    public var tiltProgress: Double = 0.0
    public var phaseTime: Double = 0.0
    public var gazeBias: Double = 0.0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        isNight: Bool,
        accentColor: Color,
        isSinging: Bool = false,
        tiltProgress: Double = 0.0,
        phaseTime: Double = 0.0,
        gazeBias: Double = 0.0
    ) {
        self.isNight = isNight
        self.accentColor = accentColor
        self.isSinging = isSinging
        self.tiltProgress = tiltProgress
        self.phaseTime = phaseTime
        self.gazeBias = gazeBias
    }

    public var body: some View {
        let clampedTilt = tiltProgress.isFinite ? max(-1.0, min(1.0, tiltProgress)) : 0.0
        let state = ChimmoDuoCompanionState.compute(
            melodyActive: isSinging,
            cowAwake: true,
            isPlaying: isSinging,
            reduceMotion: reduceMotion
        )
        let kin = ChimmoDuoMotionKinematics.compute(
            phaseTime: phaseTime,
            melodyActive: isSinging,
            cowAwake: true,
            isPlaying: isSinging,
            gazeBias: gazeBias,
            reduceMotion: reduceMotion
        )

        Canvas { ctx, size in
            drawSheep(ctx: &ctx, size: size, state: state, kin: kin)
        }
        .scaleEffect(x: 1.0, y: kin.sheepBreathScaleY, anchor: .bottom)
        .offset(y: state.sheepBouncePt + kin.sheepBreathY)
        .rotationEffect(.degrees(clampedTilt * 9.0 + state.sheepEarWiggleDeg * 0.35), anchor: .bottom)
        .animation(reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.62), value: isSinging)
        .accessibilityHidden(true)
    }

    private func drawSheep(
        ctx: inout GraphicsContext,
        size: CGSize,
        state: ChimmoDuoCompanionState,
        kin: ChimmoDuoMotionKinematics
    ) {
        let w = size.width
        let h = size.height
        let s = min(w, h)
        let cx = w * 0.5
        let cy = h * 0.54
        let lw = max(1.0, s * 0.050)

        // 1. 丝绒柔焦接地投影（多层径向柔影，无硬边椭圆）
        fillEllipticalRadialBloom(
            in: &ctx,
            center: CGPoint(x: cx + s * 0.015, y: cy + s * 0.375),
            rx: s * 0.34,
            ry: s * 0.085,
            color: Color(hex: 0x051412),
            centerOpacity: isNight ? 0.52 : 0.22
        )
        fillEllipticalRadialBloom(
            in: &ctx,
            center: CGPoint(x: cx, y: cy + s * 0.365),
            rx: s * 0.21,
            ry: s * 0.048,
            color: Color(hex: 0x040E0D),
            centerOpacity: isNight ? 0.42 : 0.16
        )

        // 2. 唱响时的多层半透明径向瓷光晕
        if isSinging {
            let haloR = s * 0.50
            ctx.fill(
                Path(ellipseIn: CGRect(x: cx - haloR, y: cy - haloR, width: haloR * 2, height: haloR * 2)),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: accentColor.opacity(isNight ? 0.32 : 0.24), location: 0.25),
                        .init(color: accentColor.opacity(isNight ? 0.14 : 0.10), location: 0.65),
                        .init(color: accentColor.opacity(0.0), location: 1.0)
                    ]),
                    center: CGPoint(x: cx, y: cy),
                    startRadius: s * 0.16,
                    endRadius: haloR
                )
            )
        }

        // 3. 德化白青瓷光影色阶（左上暖象牙高光 -> 温润素瓷 -> 影青暗部，柔化高光零过曝）
        let woolHi = isNight ? Color(hex: 0xDDEEE8) : Color(hex: 0xEDF6F3)
        let woolMid = isNight ? Color(hex: 0xBDD8D1) : Color(hex: 0xDAEBE5)
        let woolShade = isNight ? Color(hex: 0x73978F) : Color(hex: 0xA8C6BE)
        let rimBounce = isNight ? Color(hex: 0x90E2D1) : Color(hex: 0xDCEFE9)

        // 4. 立体瓷釉小蹄（底部先绘，零黑边）
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            let fx = cx + sx * s * 0.115
            let fy = cy + s * 0.305
            let hoofRect = CGRect(x: fx - s * 0.058, y: fy - s * 0.038, width: s * 0.116, height: s * 0.076)
            ctx.fill(
                Path(ellipseIn: hoofRect),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: isNight ? Color(hex: 0x647E87) : Color(hex: 0x566D76), location: 0.0),
                        .init(color: isNight ? Color(hex: 0x354952) : Color(hex: 0x2F414B), location: 0.58),
                        .init(color: isNight ? Color(hex: 0x1A2830) : Color(hex: 0x17242C), location: 1.0)
                    ]),
                    center: CGPoint(x: fx - s * 0.018, y: fy - s * 0.016),
                    startRadius: 0,
                    endRadius: s * 0.085
                )
            )
        }

        // 5. 德化白青瓷立体双耳 + 半透玫瑰瓷内耳
        let wiggleRad: Double = state.sheepEarWiggleDeg * (Double.pi / 180.0) * 0.35
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            let ex = cx + sx * s * 0.335
            let ey = cy - s * 0.035
            let angleRad = CGFloat(side * 0.34 + wiggleRad * side)
            let xform = CGAffineTransform(translationX: ex, y: ey)
                .rotated(by: angleRad)
                .translatedBy(x: -ex, y: -ey)
            let earRect = CGRect(x: ex - s * 0.105, y: ey - s * 0.060, width: s * 0.210, height: s * 0.120)
            let earPath = Path(ellipseIn: earRect).applying(xform)
            ctx.fill(
                earPath,
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: woolHi, location: 0.0),
                        .init(color: woolMid, location: 0.52),
                        .init(color: woolShade, location: 1.0)
                    ]),
                    center: CGPoint(x: ex - s * 0.025, y: ey - s * 0.024),
                    startRadius: 0,
                    endRadius: s * 0.135
                )
            )
            // 半透玫瑰象牙釉内耳
            fillEllipticalRadialBloom(
                in: &ctx,
                center: CGPoint(x: ex + sx * s * 0.005, y: ey + s * 0.004),
                rx: s * 0.068,
                ry: s * 0.034,
                angle: angleRad,
                color: isNight ? Color(hex: 0xC6938A) : Color(hex: 0xF0BDB0),
                centerOpacity: isNight ? 0.62 : 0.72,
                midOpacityScale: 0.55
            )
        }

        // 6. 叠层立体云朵羊毛瓷体（每团独立左上偏移径向光影，彻底消除粗黑卡通描边）
        let cloudPuffs: [CGRect] = [
            CGRect(x: cx - s * 0.32, y: cy - s * 0.16, width: s * 0.39, height: s * 0.39),
            CGRect(x: cx - s * 0.07, y: cy - s * 0.16, width: s * 0.39, height: s * 0.39),
            CGRect(x: cx - s * 0.30, y: cy - s * 0.08, width: s * 0.60, height: s * 0.44),
            CGRect(x: cx - s * 0.26, y: cy - s * 0.32, width: s * 0.52, height: s * 0.44)
        ]
        for (idx, puff) in cloudPuffs.enumerated() {
            let pPath = Path(ellipseIn: puff)
            let focalX = puff.midX - puff.width * 0.24
            let focalY = puff.midY - puff.height * 0.26
            ctx.fill(
                pPath,
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: woolHi, location: 0.0),
                        .init(color: woolMid, location: 0.52),
                        .init(color: woolShade, location: 1.0)
                    ]),
                    center: CGPoint(x: focalX, y: focalY),
                    startRadius: 0,
                    endRadius: max(puff.width, puff.height) * 0.80
                )
            )
            // 底部云团右下柔和影青反光
            if idx == 2 {
                var botClip = ctx
                botClip.clip(to: pPath)
                fillEllipticalRadialBloom(
                    in: &botClip,
                    center: CGPoint(x: puff.maxX - puff.width * 0.18, y: puff.maxY - puff.height * 0.14),
                    rx: puff.width * 0.38,
                    ry: puff.height * 0.28,
                    angle: -0.32,
                    color: rimBounce,
                    centerOpacity: isNight ? 0.26 : 0.42
                )
            }
        }

        // 左上瓷釉清漆柔光高光
        fillEllipticalRadialBloom(
            in: &ctx,
            center: CGPoint(x: cx - s * 0.09, y: cy - s * 0.22),
            rx: s * 0.145,
            ry: s * 0.062,
            angle: -0.24,
            color: Color(hex: 0xF5FBF8),
            centerOpacity: isNight ? 0.24 : 0.36
        )

        // 7. 云朵额绒与素瓷面部之间的柔和环境光遮蔽（AO）凹折影
        fillEllipticalRadialBloom(
            in: &ctx,
            center: CGPoint(x: cx, y: cy - s * 0.012),
            rx: s * 0.225,
            ry: s * 0.175,
            color: isNight ? Color(hex: 0x395854) : Color(hex: 0x7BA39B),
            centerOpacity: isNight ? 0.44 : 0.34,
            midOpacityScale: 0.50
        )

        // 8. 温润内凹德化素瓷面部（左上亮泽 -> 影青底韵，无粗黑线、零腮红）
        let faceRect = CGRect(x: cx - s * 0.185, y: cy - s * 0.150, width: s * 0.370, height: s * 0.300)
        let facePath = Path(ellipseIn: faceRect)
        ctx.fill(
            facePath,
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: isNight ? Color(hex: 0xD4E6E1) : Color(hex: 0xE8F3EF), location: 0.0),
                    .init(color: isNight ? Color(hex: 0xB8D2CB) : Color(hex: 0xD3E6DF), location: 0.58),
                    .init(color: isNight ? Color(hex: 0x8BAEA6) : Color(hex: 0xB2CBC3), location: 1.0)
                ]),
                center: CGPoint(x: cx - s * 0.055, y: cy - s * 0.055),
                startRadius: 0,
                endRadius: s * 0.26
            )
        )
        // 额顶绒毛落在面额上的极微环境遮蔽影
        var faceClip = ctx
        faceClip.clip(to: facePath)
        fillEllipticalRadialBloom(
            in: &faceClip,
            center: CGPoint(x: cx, y: faceRect.minY - s * 0.025),
            rx: s * 0.20,
            ry: s * 0.065,
            color: isNight ? Color(hex: 0x355350) : Color(hex: 0x7DA39B),
            centerOpacity: isNight ? 0.36 : 0.24
        )

        // 9. 立体琥珀金窑釉弯角（闭合渐细雕塑曲面 + 顶部高光釉脊，保持标志性琥珀金釉，唱响时柔暖提亮）
        let hornHi = isSinging ? Color(hex: 0xFBEAC0) : Color(hex: 0xF3DB9E)
        let hornMid = isSinging ? Color(hex: 0xE8AA44) : (isNight ? Color(hex: 0xE0A040) : Color(hex: 0xDA9635))
        let hornShade = isSinging ? Color(hex: 0xB56815) : (isNight ? Color(hex: 0x995412) : Color(hex: 0xA65D13))

        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            // 角根微小 AO 接触影
            fillEllipticalRadialBloom(
                in: &ctx,
                center: CGPoint(x: cx + sx * s * 0.13, y: cy - s * 0.245),
                rx: s * 0.055,
                ry: s * 0.030,
                color: isNight ? Color(hex: 0x2F4643) : Color(hex: 0x7A9C95),
                centerOpacity: 0.36
            )

            var horn = Path()
            horn.move(to: CGPoint(x: cx + sx * s * 0.095, y: cy - s * 0.295))
            horn.addCurve(
                to: CGPoint(x: cx + sx * s * 0.335, y: cy - s * 0.200),
                control1: CGPoint(x: cx + sx * s * 0.205, y: cy - s * 0.455),
                control2: CGPoint(x: cx + sx * s * 0.365, y: cy - s * 0.355)
            )
            horn.addCurve(
                to: CGPoint(x: cx + sx * s * 0.235, y: cy - s * 0.175),
                control1: CGPoint(x: cx + sx * s * 0.320, y: cy - s * 0.140),
                control2: CGPoint(x: cx + sx * s * 0.255, y: cy - s * 0.145)
            )
            horn.addCurve(
                to: CGPoint(x: cx + sx * s * 0.145, y: cy - s * 0.235),
                control1: CGPoint(x: cx + sx * s * 0.280, y: cy - s * 0.265),
                control2: CGPoint(x: cx + sx * s * 0.210, y: cy - s * 0.320)
            )
            horn.closeSubpath()

            ctx.fill(
                horn,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: hornHi, location: 0.0),
                        .init(color: hornMid, location: 0.46),
                        .init(color: hornShade, location: 1.0)
                    ]),
                    startPoint: CGPoint(x: cx + sx * s * 0.15, y: cy - s * 0.42),
                    endPoint: CGPoint(x: cx + sx * s * 0.30, y: cy - s * 0.16)
                )
            )

            // 羊角顶部釉面高光脊线
            var ridge = Path()
            ridge.move(to: CGPoint(x: cx + sx * s * 0.13, y: cy - s * 0.305))
            ridge.addQuadCurve(
                to: CGPoint(x: cx + sx * s * 0.295, y: cy - s * 0.245),
                control: CGPoint(x: cx + sx * s * 0.245, y: cy - s * 0.405)
            )
            ctx.stroke(
                ridge,
                with: .color(Color(hex: 0xFBF2D6).opacity(0.48)),
                style: StrokeStyle(lineWidth: max(0.75, lw * 0.34), lineCap: .round)
            )

            // 唱响柔和声波弧
            if isSinging {
                for waveIdx in 0..<2 {
                    let waveR = s * (0.14 + CGFloat(waveIdx) * 0.075)
                    let centerPt = CGPoint(x: cx + sx * s * 0.31, y: cy - s * 0.31)
                    var waveArc = Path()
                    let startDeg = side < 0 ? 138.0 : -42.0
                    let endDeg = side < 0 ? 222.0 : 42.0
                    waveArc.addArc(
                        center: centerPt,
                        radius: waveR,
                        startAngle: .degrees(startDeg),
                        endAngle: .degrees(endDeg),
                        clockwise: false
                    )
                    ctx.stroke(
                        waveArc,
                        with: .color(accentColor.opacity(waveIdx == 0 ? 0.46 : 0.22)),
                        style: StrokeStyle(lineWidth: max(0.85, lw * 0.48), lineCap: .round)
                    )
                }
            }
        }

        // 10. 黑曜釉圆眼（带双高光眼神光）/ 自然眨眼 / 陶醉弯笑眼
        let eyeDeep = Color(hex: 0x0C1816)
        let eyeMid = Color(hex: 0x263E3A)
        let eyeY = cy - s * 0.025
        let eyeDX = s * 0.094
        let gazeShiftX = kin.gazeOffsetX * s * 0.022
        for side in [-1.0, 1.0] {
            let ex = cx + CGFloat(side) * eyeDX
            if isSinging {
                var smileArc = Path()
                smileArc.move(to: CGPoint(x: ex - s * 0.038, y: eyeY + s * 0.015))
                smileArc.addQuadCurve(
                    to: CGPoint(x: ex + s * 0.038, y: eyeY + s * 0.015),
                    control: CGPoint(x: ex, y: eyeY - s * 0.038)
                )
                ctx.stroke(
                    smileArc,
                    with: .color(eyeDeep),
                    style: StrokeStyle(lineWidth: max(1.1, lw * 0.72), lineCap: .round)
                )
            } else if kin.sheepBlinkClosed {
                var blinkArc = Path()
                blinkArc.move(to: CGPoint(x: ex - s * 0.038, y: eyeY))
                blinkArc.addQuadCurve(
                    to: CGPoint(x: ex + s * 0.038, y: eyeY),
                    control: CGPoint(x: ex, y: eyeY + s * 0.012)
                )
                ctx.stroke(
                    blinkArc,
                    with: .color(eyeDeep),
                    style: StrokeStyle(lineWidth: max(1.1, lw * 0.70), lineCap: .round)
                )
            } else {
                let er = max(1.5, s * 0.043)
                let gx = ex + gazeShiftX
                ctx.fill(
                    Path(ellipseIn: CGRect(x: gx - er, y: eyeY - er, width: er * 2, height: er * 2)),
                    with: .radialGradient(
                        Gradient(colors: [eyeMid, eyeDeep]),
                        center: CGPoint(x: gx - er * 0.28, y: eyeY - er * 0.28),
                        startRadius: 0,
                        endRadius: er * 1.25
                    )
                )
                // 主高光点（左上）+ 次反光点（右下）
                let hr1 = max(0.65, er * 0.36)
                ctx.fill(
                    Path(ellipseIn: CGRect(x: gx - er * 0.34 - hr1, y: eyeY - er * 0.34 - hr1, width: hr1 * 2, height: hr1 * 2)),
                    with: .color(Color.white.opacity(0.96))
                )
                let hr2 = max(0.42, er * 0.18)
                ctx.fill(
                    Path(ellipseIn: CGRect(x: gx + er * 0.32 - hr2, y: eyeY + er * 0.32 - hr2, width: hr2 * 2, height: hr2 * 2)),
                    with: .color(Color(hex: 0xD8F2EC).opacity(0.72))
                )
            }
        }
    }
}

/// 「哞 · Mou」3D 深靛钴蓝窑釉陶小牛组件（伴奏开启睁眼共鸣、伴奏关闭安静闭眼小憩）。
public struct ChimmoCowView: View {
    public let isNight: Bool
    public let accentColor: Color
    public var isAwake: Bool = true
    public var isPlaying: Bool = false
    public var phaseTime: Double = 0.0
    public var gazeBias: Double = 0.0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        isNight: Bool,
        accentColor: Color,
        isAwake: Bool = true,
        isPlaying: Bool = false,
        phaseTime: Double = 0.0,
        gazeBias: Double = 0.0
    ) {
        self.isNight = isNight
        self.accentColor = accentColor
        self.isAwake = isAwake
        self.isPlaying = isPlaying
        self.phaseTime = phaseTime
        self.gazeBias = gazeBias
    }

    public var body: some View {
        let state = ChimmoDuoCompanionState.compute(
            melodyActive: false,
            cowAwake: isAwake,
            isPlaying: isPlaying,
            reduceMotion: reduceMotion
        )
        let kin = ChimmoDuoMotionKinematics.compute(
            phaseTime: phaseTime,
            melodyActive: false,
            cowAwake: isAwake,
            isPlaying: isPlaying,
            gazeBias: gazeBias,
            reduceMotion: reduceMotion
        )

        Canvas { ctx, size in
            drawCow(ctx: &ctx, size: size, state: state, kin: kin)
        }
        .scaleEffect(state.cowBreathScale * kin.cowBreathScale)
        .offset(y: kin.cowBreathY)
        .opacity(isAwake ? 1.0 : 0.84)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: isAwake)
        .accessibilityHidden(true)
    }

    private func drawCow(
        ctx: inout GraphicsContext,
        size: CGSize,
        state: ChimmoDuoCompanionState,
        kin: ChimmoDuoMotionKinematics
    ) {
        let w = size.width
        let h = size.height
        let s = min(w, h)
        let cx = w * 0.5
        let cy = h * 0.56
        let lw = max(1.0, s * 0.050)

        // 1. 丝绒柔焦接地投影
        fillEllipticalRadialBloom(
            in: &ctx,
            center: CGPoint(x: cx + s * 0.015, y: cy + s * 0.355),
            rx: s * 0.37,
            ry: s * 0.088,
            color: Color(hex: 0x04100E),
            centerOpacity: isNight ? 0.56 : 0.24
        )
        fillEllipticalRadialBloom(
            in: &ctx,
            center: CGPoint(x: cx, y: cy + s * 0.345),
            rx: s * 0.24,
            ry: s * 0.050,
            color: Color(hex: 0x030B0B),
            centerOpacity: isNight ? 0.44 : 0.18
        )

        // 2. 发声 / 伴奏唤醒柔和径向微光
        if state.cowGlowOpacity > 0.05 && isPlaying {
            let haloR = s * 0.49
            let glowStrength = min(1.0, state.cowGlowOpacity * 0.42)
            ctx.fill(
                Path(ellipseIn: CGRect(x: cx - haloR, y: cy - haloR * 0.96, width: haloR * 2, height: haloR * 1.92)),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: accentColor.opacity(glowStrength), location: 0.28),
                        .init(color: accentColor.opacity(glowStrength * 0.40), location: 0.68),
                        .init(color: accentColor.opacity(0.0), location: 1.0)
                    ]),
                    center: CGPoint(x: cx, y: cy),
                    startRadius: s * 0.16,
                    endRadius: haloR
                )
            )
        }

        // 3. 深靛钴蓝窑釉陶色阶（对齐 AppIcon-Light / Dark 陶瓷质感，克制清漆高光零白斑）
        let domeHi = isNight ? Color(hex: 0x6F8FB2) : Color(hex: 0x7996B6)
        let domeMid = isNight ? Color(hex: 0x334D70) : Color(hex: 0x3E5A7E)
        let domeDeep = isNight ? Color(hex: 0x111E31) : Color(hex: 0x17273E)
        let rimBounce = isNight ? Color(hex: 0x7AD4C2) : Color(hex: 0xCBE8E0)

        // 4. 立体釉陶双蹄（无黑边）
        for side in [-1.0, 1.0] {
            let hx = cx + CGFloat(side) * s * 0.145
            let hy = cy + s * 0.300
            let hoofRect = CGRect(x: hx - s * 0.068, y: hy - s * 0.038, width: s * 0.136, height: s * 0.076)
            ctx.fill(
                Path(ellipseIn: hoofRect),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: isNight ? Color(hex: 0x4A5E7C) : Color(hex: 0x4E5B6E), location: 0.0),
                        .init(color: isNight ? Color(hex: 0x222E45) : Color(hex: 0x263242), location: 0.56),
                        .init(color: isNight ? Color(hex: 0x111828) : Color(hex: 0x131B26), location: 1.0)
                    ]),
                    center: CGPoint(x: hx - s * 0.022, y: hy - s * 0.016),
                    startRadius: 0,
                    endRadius: s * 0.095
                )
            )
        }

        // 5. 深靛窑釉立体双耳
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            let ex = cx + sx * s * 0.335
            let ey = cy - s * 0.115
            let xform = CGAffineTransform(translationX: ex, y: ey)
                .rotated(by: sx * 0.30)
                .translatedBy(x: -ex, y: -ey)
            let earRect = CGRect(x: ex - s * 0.098, y: ey - s * 0.056, width: s * 0.196, height: s * 0.112)
            let earPath = Path(ellipseIn: earRect).applying(xform)
            ctx.fill(
                earPath,
                with: .radialGradient(
                    Gradient(colors: [domeMid, domeDeep]),
                    center: CGPoint(x: ex - s * 0.025, y: ey - s * 0.020),
                    startRadius: 0,
                    endRadius: s * 0.13
                )
            )
        }

        // 6. 温润象牙青白瓷新月弯角（日夜皆清晰可辨的斜切倒角立体渐变，零黑线）
        let hornHi = isAwake ? (isNight ? Color(hex: 0xE6F2EE) : Color(hex: 0xE9F3F0)) : Color(hex: 0xCCDAD7)
        let hornMid = isAwake ? (isNight ? Color(hex: 0xC8DDD7) : Color(hex: 0xBFD6CE)) : Color(hex: 0x9CB2B0)
        let hornShade = isAwake ? (isNight ? Color(hex: 0x8BA7A1) : Color(hex: 0x74928D)) : Color(hex: 0x6E8584)
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            var horn = Path()
            horn.move(to: CGPoint(x: cx + sx * s * 0.115, y: cy - s * 0.235))
            horn.addCurve(
                to: CGPoint(x: cx + sx * s * 0.305, y: cy - s * 0.425),
                control1: CGPoint(x: cx + sx * s * 0.235, y: cy - s * 0.255),
                control2: CGPoint(x: cx + sx * s * 0.300, y: cy - s * 0.345)
            )
            horn.addCurve(
                to: CGPoint(x: cx + sx * s * 0.185, y: cy - s * 0.205),
                control1: CGPoint(x: cx + sx * s * 0.255, y: cy - s * 0.340),
                control2: CGPoint(x: cx + sx * s * 0.220, y: cy - s * 0.255)
            )
            horn.closeSubpath()
            ctx.fill(
                horn,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: hornHi, location: 0.0),
                        .init(color: hornMid, location: 0.52),
                        .init(color: hornShade, location: 1.0)
                    ]),
                    startPoint: CGPoint(x: cx + sx * s * 0.28, y: cy - s * 0.42),
                    endPoint: CGPoint(x: cx + sx * s * 0.14, y: cy - s * 0.20)
                )
            )
        }

        // 7. 3D 深靛钴蓝窑釉陶身躯（左上偏移球面渐变 + 瓷釉清漆高光月牙 + 右下冷青反光 + 鼻吻下 AO）
        let bodyRect = CGRect(x: cx - s * 0.335, y: cy - s * 0.255, width: s * 0.670, height: s * 0.575)
        let bodyPath = RoundedRectangle(cornerRadius: s * 0.285, style: .continuous).path(in: bodyRect)
        ctx.fill(
            bodyPath,
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: domeHi, location: 0.0),
                    .init(color: domeMid, location: 0.48),
                    .init(color: domeDeep, location: 1.0)
                ]),
                center: CGPoint(x: cx - s * 0.135, y: cy - s * 0.135),
                startRadius: 0,
                endRadius: s * 0.58
            )
        )

        var bodyClip = ctx
        bodyClip.clip(to: bodyPath)
        // 顶部左上清漆瓷釉高光弯月
        fillEllipticalRadialBloom(
            in: &bodyClip,
            center: CGPoint(x: cx - s * 0.125, y: cy - s * 0.145),
            rx: s * 0.165,
            ry: s * 0.072,
            angle: -0.34,
            color: Color(hex: 0xE8F3F1),
            centerOpacity: isNight ? 0.18 : 0.24
        )
        // 右下柔和青瓷轮廓环境反光
        fillEllipticalRadialBloom(
            in: &bodyClip,
            center: CGPoint(x: cx + s * 0.24, y: cy + s * 0.19),
            rx: s * 0.21,
            ry: s * 0.13,
            angle: -0.45,
            color: rimBounce,
            centerOpacity: isNight ? 0.18 : 0.24
        )
        // 雕塑鼻吻下方柔和环境光遮蔽影
        fillEllipticalRadialBloom(
            in: &bodyClip,
            center: CGPoint(x: cx + s * 0.01, y: cy + s * 0.175),
            rx: s * 0.245,
            ry: s * 0.105,
            color: Color(hex: 0x091320),
            centerOpacity: 0.46
        )

        // 8. 缎面青白瓷雕塑鼻吻 + 微凹立体鼻点
        let snoutRect = CGRect(x: cx - s * 0.220, y: cy + s * 0.008, width: s * 0.440, height: s * 0.232)
        let snoutPath = Path(ellipseIn: snoutRect)
        ctx.fill(
            snoutPath,
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: isNight ? Color(hex: 0xD3E5E0) : Color(hex: 0xEBF4F1), location: 0.0),
                    .init(color: isNight ? Color(hex: 0xB4CFC8) : Color(hex: 0xD5E7E1), location: 0.56),
                    .init(color: isNight ? Color(hex: 0x809C97) : Color(hex: 0xABC5BE), location: 1.0)
                ]),
                center: CGPoint(x: cx - s * 0.065, y: cy + s * 0.055),
                startRadius: 0,
                endRadius: s * 0.30
            )
        )
        fillEllipticalRadialBloom(
            in: &ctx,
            center: CGPoint(x: cx - s * 0.070, y: cy + s * 0.062),
            rx: s * 0.095,
            ry: s * 0.036,
            angle: -0.18,
            color: Color(hex: 0xF2F9F6),
            centerOpacity: isNight ? 0.16 : 0.26
        )
        let nostrilCol = isNight ? Color(hex: 0x455D5B) : Color(hex: 0x5A7470)
        for side in [-1.0, 1.0] {
            let nx = cx + CGFloat(side) * s * 0.084
            let ny = cy + s * 0.118
            let nr = max(1.0, s * 0.024)
            ctx.fill(
                Path(ellipseIn: CGRect(x: nx - nr, y: ny - nr * 0.78, width: nr * 2, height: nr * 1.56)),
                with: .color(nostrilCol.opacity(0.68))
            )
        }

        // 9. 眼睛（唤醒时温厚黑曜釉圆眼与双高光 / 错峰眨眼 / 小憩柔光闭眼弧）
        let eyeY = cy - s * 0.082
        let eyeDX = s * 0.110
        let gazeShiftX = kin.gazeOffsetX * s * 0.022
        let eyeDeep = Color(hex: 0x0B1518)
        let eyeMid = isNight ? Color(hex: 0x3A4F5A) : Color(hex: 0x223642)
        for side in [-1.0, 1.0] {
            let ex = cx + CGFloat(side) * eyeDX
            if !isAwake {
                var sleepArc = Path()
                sleepArc.move(to: CGPoint(x: ex - s * 0.038, y: eyeY - s * 0.008))
                sleepArc.addQuadCurve(
                    to: CGPoint(x: ex + s * 0.038, y: eyeY - s * 0.008),
                    control: CGPoint(x: ex, y: eyeY + s * 0.034)
                )
                ctx.stroke(
                    sleepArc,
                    with: .color(Color(hex: 0xF2EFE9).opacity(0.92)),
                    style: StrokeStyle(lineWidth: max(1.05, lw * 0.72), lineCap: .round)
                )
            } else if kin.cowBlinkClosed {
                var blinkArc = Path()
                blinkArc.move(to: CGPoint(x: ex - s * 0.038, y: eyeY))
                blinkArc.addQuadCurve(
                    to: CGPoint(x: ex + s * 0.038, y: eyeY),
                    control: CGPoint(x: ex, y: eyeY + s * 0.012)
                )
                ctx.stroke(
                    blinkArc,
                    with: .color(isNight ? Color(hex: 0xF5D49B) : Color(hex: 0xE6F2EE)),
                    style: StrokeStyle(lineWidth: max(1.05, lw * 0.70), lineCap: .round)
                )
            } else {
                let er = max(1.5, s * 0.044)
                let gx = ex + gazeShiftX
                // 柔和浅瓷眼周柔光晕，确保深靛瓷面上眼神清晰灵动
                fillEllipticalRadialBloom(
                    in: &ctx,
                    center: CGPoint(x: gx, y: eyeY),
                    rx: er * 1.55,
                    ry: er * 1.55,
                    color: isNight ? Color(hex: 0xFCE0AC) : Color(hex: 0xE2F4EE),
                    centerOpacity: isNight ? 0.56 : 0.30
                )
                ctx.fill(
                    Path(ellipseIn: CGRect(x: gx - er, y: eyeY - er, width: er * 2, height: er * 2)),
                    with: .radialGradient(
                        Gradient(colors: [eyeMid, eyeDeep]),
                        center: CGPoint(x: gx - er * 0.25, y: eyeY - er * 0.25),
                        startRadius: 0,
                        endRadius: er * 1.25
                    )
                )
                let hr1 = max(0.65, er * 0.36)
                ctx.fill(
                    Path(ellipseIn: CGRect(x: gx - er * 0.34 - hr1, y: eyeY - er * 0.34 - hr1, width: hr1 * 2, height: hr1 * 2)),
                    with: .color(isNight ? Color(hex: 0xFFF7E8).opacity(0.95) : Color.white.opacity(0.96))
                )
                let hr2 = max(0.42, er * 0.18)
                ctx.fill(
                    Path(ellipseIn: CGRect(x: gx + er * 0.30 - hr2, y: eyeY + er * 0.30 - hr2, width: hr2 * 2, height: hr2 * 2)),
                    with: .color(Color(hex: 0xB8EAE0).opacity(0.70))
                )
            }
        }

        // 10. 小憩半透明渐隐轻柔呼吸雾丝（羽化气雾光晕 + 细柔弧线）
        if !isAwake && kin.sleepArcProgress > 0.01 {
            let wispColor = isNight ? Color(hex: 0xE8F3F0) : accentColor
            for arcIdx in 0..<2 {
                let localProg = (kin.sleepArcProgress + Double(arcIdx) * 0.45).truncatingRemainder(dividingBy: 1.0)
                let fade = sin(localProg * Double.pi)
                let bx = cx + s * (0.33 + CGFloat(arcIdx) * 0.065)
                let by = cy - s * (0.34 + CGFloat(localProg) * 0.15)
                let arcHalfW = s * (0.044 + CGFloat(arcIdx) * 0.016)
                fillEllipticalRadialBloom(
                    in: &ctx,
                    center: CGPoint(x: bx, y: by - s * 0.014),
                    rx: arcHalfW * 1.35,
                    ry: s * 0.030,
                    color: wispColor,
                    centerOpacity: 0.24 * fade
                )
                var breathArc = Path()
                breathArc.move(to: CGPoint(x: bx - arcHalfW, y: by))
                breathArc.addQuadCurve(
                    to: CGPoint(x: bx + arcHalfW, y: by),
                    control: CGPoint(x: bx, y: by - s * 0.042)
                )
                ctx.stroke(
                    breathArc,
                    with: .color(wispColor.opacity(0.56 * fade)),
                    style: StrokeStyle(lineWidth: max(0.85, lw * 0.46), lineCap: .round)
                )
            }
        }
    }
}

/// 紧凑双子徽章（「咩」在左轻盈、「哞」在右稳重；纯静态 Canvas 排版，安全用于顶栏、空画布与明信片离线截图）。
public struct ChimmoDuoBadgeView: View {
    public let isNight: Bool
    public let accentColor: Color
    public var melodyActive: Bool = false
    public var cowAwake: Bool = true
    public var phaseTime: Double = 0.0
    public var gazeBias: Double = 0.0

    public init(
        isNight: Bool,
        accentColor: Color,
        melodyActive: Bool = false,
        cowAwake: Bool = true,
        phaseTime: Double = 0.0,
        gazeBias: Double = 0.0
    ) {
        self.isNight = isNight
        self.accentColor = accentColor
        self.melodyActive = melodyActive
        self.cowAwake = cowAwake
        self.phaseTime = phaseTime
        self.gazeBias = gazeBias
    }

    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let itemW = w * 0.54
            let itemH = h * 0.94

            ZStack(alignment: .bottom) {
                ChimmoCowView(
                    isNight: isNight,
                    accentColor: accentColor,
                    isAwake: cowAwake,
                    isPlaying: melodyActive && cowAwake,
                    phaseTime: phaseTime,
                    gazeBias: gazeBias
                )
                .frame(width: itemW, height: itemH)
                .offset(x: w * 0.20, y: 0)

                ChimmoSheepView(
                    isNight: isNight,
                    accentColor: accentColor,
                    isSinging: melodyActive,
                    phaseTime: phaseTime,
                    gazeBias: gazeBias
                )
                .frame(width: itemW, height: itemH)
                .offset(x: -w * 0.20, y: -h * 0.03)
            }
            .frame(width: w, height: h)
        }
        .accessibilityHidden(true)
    }
}

/// 自带平滑局域 `TimelineView` 的活体双子徽章（唱响时 60fps、静息呼吸 30fps，严格响应减弱动态效果与离屏暂停）。
public struct LivingChimmoDuoBadgeView: View {
    public let isNight: Bool
    public let accentColor: Color
    public var melodyActive: Bool = false
    public var cowAwake: Bool = true
    public var gazeBias: Double = 0.0
    public var isActiveOnScreen: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        isNight: Bool,
        accentColor: Color,
        melodyActive: Bool = false,
        cowAwake: Bool = true,
        gazeBias: Double = 0.0,
        isActiveOnScreen: Bool = true
    ) {
        self.isNight = isNight
        self.accentColor = accentColor
        self.melodyActive = melodyActive
        self.cowAwake = cowAwake
        self.gazeBias = gazeBias
        self.isActiveOnScreen = isActiveOnScreen
    }

    public var body: some View {
        let shouldPause = reduceMotion || !isActiveOnScreen
        let interval = melodyActive ? (1.0 / 60.0) : (1.0 / 30.0)
        TimelineView(.animation(minimumInterval: interval, paused: shouldPause)) { timeline in
            ChimmoDuoBadgeView(
                isNight: isNight,
                accentColor: accentColor,
                melodyActive: melodyActive,
                cowAwake: cowAwake,
                phaseTime: shouldPause ? 0.0 : timeline.date.timeIntervalSinceReferenceDate,
                gazeBias: gazeBias
            )
        }
        .accessibilityHidden(true)
    }
}
