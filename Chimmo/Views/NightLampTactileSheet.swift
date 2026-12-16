import QuartzCore
import SwiftUI

/// Pure deterministic kinematics for the OLED bedside night lamp:
/// 4-minute Lissajous burn-in drift, 6.2s slow amber ember breath, and 0.5 Hz blind-sweep haptic detents.
public enum NightLampKinematics {
    public static func oledBurnInOffset(at phaseTime: Double) -> CGSize {
        guard phaseTime.isFinite else { return .zero }
        let dx = sin(phaseTime * 2.0 * .pi / 240.0) * 2.2
        let dy = cos(phaseTime * 2.0 * .pi / 187.0) * 1.6
        return CGSize(width: dx, height: dy)
    }

    public static func emberBreathScale(at phaseTime: Double, isPlaying: Bool) -> Double {
        guard isPlaying, phaseTime.isFinite else { return 1.0 }
        return 1.0 + 0.12 * sin(phaseTime * 1.02)
    }

    public static func scrubDetentIndex(forBeatHz hz: Double) -> Int {
        guard hz.isFinite else { return 0 }
        let clamped = ResonanceKinematics.clampedBeatHz(hz)
        return Int((clamped * 2.0).rounded())
    }
}

/// Pure OLED Night Lamp Acoustic Sanctuary:
/// Pure `#000000` frameless OLED backdrop + dim warm amber standing-wave beacon + relative blind sweep (1.5–42 Hz)
/// + tactile amber bedside keycaps with universal symmetric On/Off toggles.
public struct NightLampTactileSheet: View {
    @ObservedObject public var vm: ResonanceViewModel

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type

    @State private var isPressingPad: Bool = false
    @State private var dragStartNorm: Double? = nil
    @State private var dragBeatPreview: Double? = nil
    @State private var didDragSweep: Bool = false
    @State private var didTriggerHoldBloom: Bool = false
    @State private var holdCharge: Double = 0.0
    @State private var holdChargeTask: Task<Void, Never>? = nil
    @State private var burstStartTime: TimeInterval = 0.0
    @State private var isBurstAnimating: Bool = false
    @State private var burstStopTask: Task<Void, Never>? = nil
    @State private var lastScrubDetent: Int = -1

    private let lampPalette = ChimmoPalette(isNight: true)
    private let amberGlow = Color(hex: 0xE89B38)
    private let lampSurface = Color.black

    public init(vm: ResonanceViewModel) {
        self.vm = vm
    }

    private var displayedBeatHz: Double {
        dragBeatPreview ?? vm.beatHz
    }

    private var activeBand: BrainwaveBand {
        ResonanceKinematics.band(forBeatHz: displayedBeatHz)
    }

    public var body: some View {
        ZStack {
            lampPalette.nightLampBackdrop.ignoresSafeArea()

            Group {
                if type.isAccessibilitySize {
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 16) {
                            topBar
                            sanctuaryCanvas.frame(minHeight: 320)
                            footerQuickControls
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 14)
                        .padding(.bottom, 24)
                    }
                } else {
                    VStack(spacing: 16) {
                        topBar
                        sanctuaryCanvas
                        footerQuickControls
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 14)
                    .padding(.bottom, 24)
                }
            }
        }
        .preferredColorScheme(.dark)
        .onDisappear {
            holdChargeTask?.cancel()
            holdChargeTask = nil
            burstStopTask?.cancel()
            burstStopTask = nil
            isBurstAnimating = false
            isPressingPad = false
            dragStartNorm = nil
            dragBeatPreview = nil
            lastScrubDetent = -1
            holdCharge = 0.0
        }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(String(localized: "night_lamp_title", defaultValue: "夜间暗屏"))
                    .font(ChimmoTypography.title(.subheadline, weight: .bold))
                    .foregroundStyle(Color(hex: 0xE6DAC8))
                if vm.sleepTimerMinutes != nil, vm.sleepRemainingSeconds > 0 {
                    let m = Int64(vm.sleepRemainingSeconds / 60)
                    let s = Int64(vm.sleepRemainingSeconds % 60)
                    Text(String(format: String(localized: "night_lamp_timer_fmt", defaultValue: "倒计时 %02lld:%02lld"), m, s))
                        .font(ChimmoTypography.metric(.caption2, weight: .semibold))
                        .foregroundStyle(amberGlow.opacity(0.90))
                } else {
                    Text(String(localized: "night_lamp_blind_hint", defaultValue: "上下滑动调缓急 · 轻点暂停 · 长按弹琴声"))
                        .font(ChimmoTypography.caption(.caption2))
                        .foregroundStyle(Color(hex: 0x8E8477))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer()

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color(hex: 0xE6DAC8))
                    .frame(width: 44, height: 44)
                    .background(
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: 0x1D140B), Color(hex: 0x0C0805)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .overlay(
                                Circle()
                                    .inset(by: 0.7)
                                    .strokeBorder(
                                        LinearGradient(
                                            colors: [Color(hex: 0xFAD898).opacity(0.32), Color.clear],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        ),
                                        lineWidth: 0.9
                                    )
                            )
                            .overlay(Circle().strokeBorder(amberGlow.opacity(0.32), lineWidth: 1.0))
                    )
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.2))
            .accessibilityLabel(String(localized: "night_lamp_close", defaultValue: "关闭琥珀夜灯"))
        }
    }

    private var sanctuaryCanvas: some View {
        let shouldTick = !reduceMotion && (vm.isResonancePlaying || isPressingPad || isBurstAnimating)

        return GeometryReader { geo in
            let h = max(1, geo.size.height)
            let norm = ResonanceKinematics.normalizedDialPosition(forBeatHz: displayedBeatHz)

            ZStack {
                lampSurface

                TimelineView(.animation(minimumInterval: 1.0 / 15.0, paused: !shouldTick)) { timeline in
                    let t = shouldTick ? timeline.date.timeIntervalSinceReferenceDate : 0.0
                    let drift = (!reduceMotion && shouldTick) ? NightLampKinematics.oledBurnInOffset(at: t) : .zero
                    let breathScale = (!reduceMotion) ? NightLampKinematics.emberBreathScale(at: t, isPlaying: vm.isResonancePlaying) : 1.0
                    let burstProgress: Double = {
                        guard isBurstAnimating, burstStartTime > 0, !reduceMotion else { return 0.0 }
                        let dt = CACurrentMediaTime() - burstStartTime
                        return (dt >= 0 && dt < 0.95) ? dt / 0.95 : 0.0
                    }()

                    Canvas { ctx, size in
                        let cw = size.width
                        let ch = size.height
                        let indicatorY = ch * (1.0 - (0.18 + norm * 0.64))
                        let beaconCenter = CGPoint(x: cw * 0.5 + drift.width, y: indicatorY + drift.height)

                        let deepEmber = Color(hex: 0x7A3D10)
                        let warmAmber = Color(hex: 0xD9872C)
                        let amberCore = Color(hex: 0xFBE0A8)
                        let activeBoost: Double = vm.isResonancePlaying ? 1.0 : 0.48
                        let pressBoost: Double = (!reduceMotion && isPressingPad) ? 1.18 : 1.0

                        // 1. Multi-layered breathing ember corona (zero harsh ring edges)
                        let baseR: CGFloat = (!reduceMotion && isPressingPad) ? 94 : 84
                        let ringR: CGFloat = baseR * CGFloat(breathScale)
                        let outerCoronaR = ringR * 2.15
                        ctx.fill(
                            Path(ellipseIn: CGRect(
                                x: beaconCenter.x - outerCoronaR,
                                y: beaconCenter.y - outerCoronaR,
                                width: outerCoronaR * 2,
                                height: outerCoronaR * 2
                            )),
                            with: .radialGradient(
                                Gradient(stops: [
                                    .init(color: amberGlow.opacity(0.20 * activeBoost * pressBoost), location: 0.0),
                                    .init(color: warmAmber.opacity(0.11 * activeBoost * pressBoost), location: 0.28),
                                    .init(color: deepEmber.opacity(0.055 * activeBoost), location: 0.56),
                                    .init(color: deepEmber.opacity(0.015 * activeBoost), location: 0.80),
                                    .init(color: Color.clear, location: 1.0)
                                ]),
                                center: beaconCenter,
                                startRadius: 2,
                                endRadius: outerCoronaR
                            )
                        )

                        // Feathered gossamer standing-wave luminous bands (silky optical corona, no hard wireframes)
                        let waveBand1R = ringR * 1.14
                        ctx.fill(
                            Path(ellipseIn: CGRect(
                                x: beaconCenter.x - waveBand1R,
                                y: beaconCenter.y - waveBand1R,
                                width: waveBand1R * 2,
                                height: waveBand1R * 2
                            )),
                            with: .radialGradient(
                                Gradient(stops: [
                                    .init(color: amberCore.opacity(0.09 * activeBoost), location: 0.0),
                                    .init(color: Color.clear, location: 0.56),
                                    .init(color: amberGlow.opacity(0.04 * activeBoost), location: 0.74),
                                    .init(color: amberCore.opacity(0.18 * activeBoost * pressBoost), location: 0.86),
                                    .init(color: amberGlow.opacity(0.06 * activeBoost), location: 0.94),
                                    .init(color: Color.clear, location: 1.0)
                                ]),
                                center: beaconCenter,
                                startRadius: 2,
                                endRadius: waveBand1R
                            )
                        )

                        let waveBand2R = ringR * 1.56
                        ctx.fill(
                            Path(ellipseIn: CGRect(
                                x: beaconCenter.x - waveBand2R,
                                y: beaconCenter.y - waveBand2R,
                                width: waveBand2R * 2,
                                height: waveBand2R * 2
                            )),
                            with: .radialGradient(
                                Gradient(stops: [
                                    .init(color: Color.clear, location: 0.72),
                                    .init(color: warmAmber.opacity(0.095 * activeBoost), location: 0.87),
                                    .init(color: deepEmber.opacity(0.03 * activeBoost), location: 0.95),
                                    .init(color: Color.clear, location: 1.0)
                                ]),
                                center: beaconCenter,
                                startRadius: 4,
                                endRadius: waveBand2R
                            )
                        )

                        // 2. Refined luminous precision dial ticks (right margin)
                        if !vm.pureAmbientWashOnly {
                            let tickCount = 17
                            let trackTop = ch * 0.18
                            let trackSpan = ch * 0.64
                            let rightX = cw - 11 + drift.width * 0.45

                            var spine = Path()
                            spine.move(to: CGPoint(x: rightX - 1.5, y: trackTop))
                            spine.addLine(to: CGPoint(x: rightX - 1.5, y: trackTop + trackSpan))
                            ctx.stroke(
                                spine,
                                with: .linearGradient(
                                    Gradient(stops: [
                                        .init(color: Color.clear, location: 0.0),
                                        .init(color: amberGlow.opacity(0.16), location: 0.18),
                                        .init(color: amberGlow.opacity(0.16), location: 0.82),
                                        .init(color: Color.clear, location: 1.0)
                                    ]),
                                    startPoint: CGPoint(x: rightX, y: trackTop),
                                    endPoint: CGPoint(x: rightX, y: trackTop + trackSpan)
                                ),
                                style: StrokeStyle(lineWidth: 0.75, lineCap: .round)
                            )

                            for idx in 0..<tickCount {
                                let frac = CGFloat(idx) / CGFloat(tickCount - 1)
                                let ty = trackTop + (1.0 - frac) * trackSpan + drift.height * 0.45
                                let distNorm = abs(Double(frac) - norm)
                                let proximity = exp(-pow(distNorm / 0.105, 2.0))
                                let isMajor = idx.isMultiple(of: 4)
                                let baseLen: CGFloat = isMajor ? 9.5 : 5.0
                                let tickLen: CGFloat = baseLen + CGFloat(proximity) * 10.5
                                let tickAlpha = (isMajor ? 0.24 : 0.11) + proximity * 0.62

                                var tick = Path()
                                tick.move(to: CGPoint(x: rightX - tickLen, y: ty))
                                tick.addLine(to: CGPoint(x: rightX, y: ty))
                                ctx.stroke(
                                    tick,
                                    with: .linearGradient(
                                        Gradient(colors: [
                                            amberCore.opacity(tickAlpha),
                                            amberGlow.opacity(tickAlpha * 0.48)
                                        ]),
                                        startPoint: CGPoint(x: rightX - tickLen, y: ty),
                                        endPoint: CGPoint(x: rightX, y: ty)
                                    ),
                                    style: StrokeStyle(lineWidth: 0.9 + CGFloat(proximity) * 1.05, lineCap: .round)
                                )
                            }

                            // Luminous active frequency pearl bead
                            let beadCenter = CGPoint(x: rightX - 20.5, y: indicatorY + drift.height * 0.45)
                            let beadHaloR: CGFloat = 8.0
                            ctx.fill(
                                Path(ellipseIn: CGRect(x: beadCenter.x - beadHaloR, y: beadCenter.y - beadHaloR, width: beadHaloR * 2, height: beadHaloR * 2)),
                                with: .radialGradient(
                                    Gradient(colors: [amberGlow.opacity(0.45), Color.clear]),
                                    center: beadCenter,
                                    startRadius: 1,
                                    endRadius: beadHaloR
                                )
                            )
                            let beadR: CGFloat = 2.6
                            ctx.fill(
                                Path(ellipseIn: CGRect(x: beadCenter.x - beadR, y: beadCenter.y - beadR, width: beadR * 2, height: beadR * 2)),
                                with: .radialGradient(
                                    Gradient(colors: [amberCore, amberGlow]),
                                    center: CGPoint(x: beadCenter.x - 0.8, y: beadCenter.y - 0.8),
                                    startRadius: 0.2,
                                    endRadius: beadR * 1.4
                                )
                            )
                        }

                        // 3. Horizon and amber wind harps
                        let hillY = ch * 0.885 + drift.height * 0.4
                        let crestControl = CGPoint(x: cw * 0.50, y: hillY - 18)

                        var hillFill = Path()
                        hillFill.move(to: CGPoint(x: -4, y: hillY + 14))
                        hillFill.addQuadCurve(to: CGPoint(x: cw + 4, y: hillY + 11), control: crestControl)
                        hillFill.addLine(to: CGPoint(x: cw + 4, y: ch + 4))
                        hillFill.addLine(to: CGPoint(x: -4, y: ch + 4))
                        hillFill.closeSubpath()

                        ctx.fill(
                            hillFill,
                            with: .radialGradient(
                                Gradient(stops: [
                                    .init(color: Color(hex: 0x1A1007).opacity(0.88), location: 0.0),
                                    .init(color: Color(hex: 0x0A0603).opacity(0.96), location: 0.55),
                                    .init(color: Color.black, location: 1.0)
                                ]),
                                center: CGPoint(x: cw * 0.50 + drift.width * 0.5, y: hillY - 6),
                                startRadius: 8,
                                endRadius: cw * 0.56
                            )
                        )

                        var crestPath = Path()
                        crestPath.move(to: CGPoint(x: 0, y: hillY + 14))
                        crestPath.addQuadCurve(to: CGPoint(x: cw, y: hillY + 11), control: crestControl)

                        // Soft atmospheric crest rim wash fading smoothly into pure OLED black at edges
                        ctx.stroke(
                            crestPath,
                            with: .linearGradient(
                                Gradient(stops: [
                                    .init(color: Color.clear, location: 0.0),
                                    .init(color: warmAmber.opacity(0.11 * activeBoost + 0.04), location: 0.25),
                                    .init(color: amberCore.opacity(0.20 * activeBoost + 0.06), location: 0.50),
                                    .init(color: warmAmber.opacity(0.11 * activeBoost + 0.04), location: 0.75),
                                    .init(color: Color.clear, location: 1.0)
                                ]),
                                startPoint: CGPoint(x: 0, y: hillY),
                                endPoint: CGPoint(x: cw, y: hillY)
                            ),
                            style: StrokeStyle(lineWidth: 6.0, lineCap: .round)
                        )
                        ctx.stroke(
                            crestPath,
                            with: .linearGradient(
                                Gradient(stops: [
                                    .init(color: Color.clear, location: 0.04),
                                    .init(color: amberGlow.opacity(0.22), location: 0.28),
                                    .init(color: amberCore.opacity(0.36), location: 0.50),
                                    .init(color: amberGlow.opacity(0.22), location: 0.72),
                                    .init(color: Color.clear, location: 0.96)
                                ]),
                                startPoint: CGPoint(x: 0, y: hillY),
                                endPoint: CGPoint(x: cw, y: hillY)
                            ),
                            style: StrokeStyle(lineWidth: 1.0, lineCap: .round)
                        )

                        // Amber light along the lower rim
                        let horizonGlowCenter = CGPoint(x: cw * 0.505 + drift.width * 0.5, y: hillY - 8)
                        let horizonGlowR: CGFloat = 58
                        ctx.fill(
                            Path(ellipseIn: CGRect(x: horizonGlowCenter.x - horizonGlowR, y: horizonGlowCenter.y - horizonGlowR * 0.72, width: horizonGlowR * 2, height: horizonGlowR * 1.44)),
                            with: .radialGradient(
                                Gradient(colors: [
                                    amberGlow.opacity(0.12 * activeBoost + 0.04),
                                    deepEmber.opacity(0.03),
                                    Color.clear
                                ]),
                                center: horizonGlowCenter,
                                startRadius: 4,
                                endRadius: horizonGlowR
                            )
                        )

                        drawWindStrings(in: &ctx, origin: CGPoint(x: cw * 0.5 + drift.width * 0.5, y: hillY - 2),
                                        scale: min(1.3, cw / 350, ch / 240), time: t,
                                        brass: amberCore, reflected: amberGlow)

                        // 4. Long-press hold-charge luminous amber arc + pearl tip
                        if holdCharge > 0.01 {
                            let clampedCharge = min(1.0, holdCharge)
                            let chargeR = ringR * 0.86
                            let endDeg = -90.0 + 360.0 * clampedCharge
                            var arc = Path()
                            arc.addArc(
                                center: beaconCenter,
                                radius: chargeR,
                                startAngle: .degrees(-90),
                                endAngle: .degrees(endDeg),
                                clockwise: false
                            )
                            ctx.stroke(arc, with: .color(amberGlow.opacity(0.24)), style: StrokeStyle(lineWidth: 7.5, lineCap: .round))
                            ctx.stroke(arc, with: .color(amberCore.opacity(0.92)), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))

                            let rad = endDeg * .pi / 180.0
                            let tip = CGPoint(x: beaconCenter.x + cos(rad) * chargeR, y: beaconCenter.y + sin(rad) * chargeR)
                            let tipR: CGFloat = 3.6
                            ctx.fill(
                                Path(ellipseIn: CGRect(x: tip.x - tipR, y: tip.y - tipR, width: tipR * 2, height: tipR * 2)),
                                with: .color(amberCore)
                            )
                        }

                        // 5. Silky expanding luminous ember acoustic wave on release
                        if burstProgress > 0.001 && burstProgress < 1.0 {
                            let burstR = ringR * 0.65 + CGFloat(burstProgress) * min(cw, ch) * 0.44
                            let fade = (1.0 - burstProgress) * (1.0 - burstProgress)
                            ctx.fill(
                                Path(ellipseIn: CGRect(x: beaconCenter.x - burstR, y: beaconCenter.y - burstR, width: burstR * 2, height: burstR * 2)),
                                with: .radialGradient(
                                    Gradient(stops: [
                                        .init(color: Color.clear, location: 0.72),
                                        .init(color: amberGlow.opacity(fade * 0.16), location: 0.87),
                                        .init(color: amberCore.opacity(fade * 0.42), location: 0.94),
                                        .init(color: Color.clear, location: 1.0)
                                    ]),
                                    center: beaconCenter,
                                    startRadius: 2,
                                    endRadius: burstR
                                )
                            )
                        }
                    }
                    .allowsHitTesting(false)
                }

                VStack(spacing: 8) {
                    Text(vm.effectiveWaveLevel <= 0.02
                         ? vm.washKind.title
                         : activeBand.shortActionLabel)
                        .font(ChimmoTypography.poetic(type.isAccessibilitySize ? .title2 : .largeTitle, weight: .bold))
                        .tracking(1.1)
                        .foregroundStyle(amberGlow)
                        .minimumScaleFactor(0.75)
                        .lineLimit(1)

                    Text(vm.isResonancePlaying
                         ? String(localized: "night_lamp_playing_state", defaultValue: "聆听中 · 轻点暂停")
                         : String(localized: "night_lamp_paused_state", defaultValue: "已暂停 · 轻点播放"))
                        .font(ChimmoTypography.control(.caption, weight: .medium))
                        .foregroundStyle(Color(hex: 0x9C9082))
                        .padding(.top, 2)
                }
                .padding(20)
                .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if !isPressingPad {
                            isPressingPad = true
                            didDragSweep = false
                            didTriggerHoldBloom = false
                            dragStartNorm = ResonanceKinematics.normalizedDialPosition(forBeatHz: vm.beatHz)
                            holdCharge = 0.0
                            holdChargeTask?.cancel()
                            holdChargeTask = Task { @MainActor in
                                let startMono = CACurrentMediaTime()
                                while isPressingPad && !didDragSweep && !didTriggerHoldBloom && !Task.isCancelled {
                                    let elapsed = CACurrentMediaTime() - startMono
                                    let progress = min(1.0, elapsed / 0.65)
                                    holdCharge = progress
                                    if progress >= 1.0 {
                                        didTriggerHoldBloom = true
                                        holdCharge = 0.0
                                        vm.releaseFrissonBloom(charged: 0.78)
                                        burstStartTime = CACurrentMediaTime()
                                        isBurstAnimating = true
                                        burstStopTask?.cancel()
                                        burstStopTask = Task { @MainActor in
                                            try? await Task.sleep(nanoseconds: 950_000_000)
                                            guard !Task.isCancelled else { return }
                                            isBurstAnimating = false
                                        }
                                        return
                                    }
                                    try? await Task.sleep(nanoseconds: 30_000_000)
                                }
                            }
                        }

                        let dist = hypot(value.translation.width, value.translation.height)
                        if dist > 12 {
                            if !didDragSweep {
                                didDragSweep = true
                                holdChargeTask?.cancel()
                                holdChargeTask = nil
                                holdCharge = 0.0
                            }
                            if !didTriggerHoldBloom && !vm.pureAmbientWashOnly {
                                let baseNorm = dragStartNorm ?? ResonanceKinematics.normalizedDialPosition(forBeatHz: vm.beatHz)
                                let deltaNorm = Double(-value.translation.height) / max(120.0, Double(h) * 0.64)
                                let nextNorm = max(0.0, min(1.0, baseNorm + deltaNorm))
                                let nextHz = ResonanceKinematics.beatHz(forNormalizedDialPosition: nextNorm)
                                dragBeatPreview = nextHz
                                let detent = NightLampKinematics.scrubDetentIndex(forBeatHz: nextHz)
                                if detent != lastScrubDetent {
                                    lastScrubDetent = detent
                                    AcousticHapticsEngine.shared.playScrubTick()
                                }
                                if abs(nextHz - vm.beatHz) >= 0.49 {
                                    vm.updateInteractiveDial(beatHz: nextHz)
                                }
                            }
                        }
                    }
                    .onEnded { _ in
                        holdChargeTask?.cancel()
                        holdChargeTask = nil
                        holdCharge = 0.0
                        let shouldToggle = !didDragSweep && !didTriggerHoldBloom
                        isPressingPad = false
                        dragStartNorm = nil
                        dragBeatPreview = nil
                        lastScrubDetent = -1
                        didDragSweep = false
                        didTriggerHoldBloom = false
                        if shouldToggle {
                            vm.toggleResonancePlayback()
                        }
                    }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(String(localized: "night_lamp_pad_vo_label", defaultValue: "夜灯触觉声场盘"))
            .accessibilityValue(
                vm.pureAmbientWashOnly
                    ? "\(vm.washKind.title)，\(String(localized: "wash_pure_sub", defaultValue: "纯自然声"))，\(vm.isResonancePlaying ? String(localized: "state_playing", defaultValue: "正在播放") : String(localized: "state_paused", defaultValue: "已暂停"))"
                    : String(
                        format: String(localized: "night_lamp_pad_vo_value", defaultValue: "%.1f 赫兹，%@，%@"),
                        displayedBeatHz,
                        activeBand.title,
                        vm.isResonancePlaying ? String(localized: "state_playing", defaultValue: "正在播放") : String(localized: "state_paused", defaultValue: "已暂停")
                    )
            )
            .accessibilityAddTraits(.isButton)
            .accessibilityAction {
                vm.toggleResonancePlayback()
            }
            .accessibilityAction(named: String(localized: "frisson_vo_label", defaultValue: "声学和声张力释放")) {
                vm.releaseFrissonBloom(charged: 0.78)
            }
            .accessibilityAction(named: String(localized: "ts_vo_action_next_wash", defaultValue: "切换到下一种自然声")) {
                vm.cycleWashKind()
            }
            .accessibilityAction(named: String(localized: "action_next_track", defaultValue: "下一首")) {
                vm.cycleMusicTrack(step: 1)
            }
            .accessibilityAdjustableAction { direction in
                guard !vm.pureAmbientWashOnly else { return }
                let delta = direction == .increment ? 0.5 : -0.5
                vm.updateInteractiveDial(beatHz: ResonanceKinematics.clampedBeatHz(vm.beatHz + delta))
            }
        }
    }

    /// Two tapered sweeps on the ridge. Each bridge is sampled from the
    /// same quadratic as its strings so the silhouette holds at any scale.
    private func drawWindStrings(in ctx: inout GraphicsContext, origin: CGPoint, scale: CGFloat,
                                 time: Double, brass: Color, reflected: Color) {
        for index in 0...1 {
            let left = index == 0
            let height: CGFloat = (left ? 39 : 27) * scale
            let width: CGFloat = (left ? 41 : -35) * scale
            let foot = CGPoint(x: origin.x + (left ? -3 : 4) * scale, y: origin.y)
            func bridge(_ u: CGFloat) -> CGPoint {
                CGPoint(x: foot.x - width * (1 - u * u), y: foot.y - height * (2 * u - u * u))
            }
            let top = bridge(1)
            var arc = Path()
            arc.move(to: bridge(0))
            arc.addQuadCurve(to: top, control: CGPoint(x: foot.x - width, y: top.y))
            arc.addQuadCurve(to: bridge(0), control: CGPoint(x: foot.x - 0.73 * width, y: top.y + 1))
            let edge = left ? brass : reflected
            ctx.fill(arc, with: .linearGradient(Gradient(colors: [reflected.opacity(0.40), edge.opacity(0.84)]),
                                               startPoint: bridge(0), endPoint: top))
            for i in 1...7 {
                let u = CGFloat(i) / 7
                let peg = bridge(u.squareRoot())
                var string = Path()
                string.move(to: peg)
                let wave = 0.5 + 0.5 * sin(time * 1.2 - Double(i) * 0.49)
                string.addQuadCurve(to: CGPoint(x: peg.x, y: foot.y),
                                    control: CGPoint(x: peg.x + wave * 1.1, y: (foot.y + peg.y) / 2))
                ctx.stroke(string, with: .color(edge.opacity(0.20 + wave * 0.38)), lineWidth: i == 7 ? 1.2 : 0.65)
            }
        }
    }

    private var footerQuickControls: some View {
        let musicOn = vm.musicLevel > 0.02
        let weatherOn = vm.noiseLevel > 0.02 && vm.isResonancePlaying

        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                amberActionButton(
                    title: String(localized: "night_lamp_quick_sleep", defaultValue: "深睡"),
                    active: vm.effectiveWaveLevel > 0.02 && vm.selectedBand == .delta && vm.isResonancePlaying
                ) {
                    vm.toggleBandPreset(.delta)
                }
                amberActionButton(
                    title: String(localized: "night_lamp_quick_unwind", defaultValue: "放空"),
                    active: vm.effectiveWaveLevel > 0.02 && vm.selectedBand == .theta && vm.isResonancePlaying
                ) {
                    vm.toggleBandPreset(.theta, customBeatHz: 5.5)
                }

                // Weather Symmetric On/Off Pill + Tactile Next-Weather Button
                HStack(spacing: 4) {
                    amberActionButton(
                        title: weatherOn ? vm.washKind.title : "\(vm.washKind.title)·关",
                        icon: weatherOn ? vm.washKind.iconName : "speaker.slash",
                        active: weatherOn
                    ) {
                        vm.toggleNoiseTrack()
                    }
                    Button {
                        vm.cycleWashKind()
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(amberGlow)
                            .frame(width: ChimmoAffordance.minHitTarget, height: ChimmoAffordance.minHitTarget)
                            .background(amberCircleSurface)
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
                    .accessibilityLabel(String(localized: "ts_vo_action_next_wash", defaultValue: "切换到下一种自然声"))
                }

                // Chamber Music Symmetric On/Off Pill + Tactile Next-Piece Button
                HStack(spacing: 4) {
                    amberActionButton(
                        title: musicOn ? vm.currentAmbientSpecimen.shortDisplayTitle : String(localized: "ts_music_off", defaultValue: "琴音关"),
                        icon: musicOn ? (vm.currentAmbientSpecimen.preferredVoice?.iconName ?? "music.note") : "speaker.slash",
                        active: musicOn
                    ) {
                        vm.toggleMusicTrack()
                    }
                    if musicOn {
                        Button {
                            vm.cycleMusicTrack(step: 1)
                        } label: {
                            Image(systemName: "forward.end.fill")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(amberGlow)
                                .frame(width: ChimmoAffordance.minHitTarget, height: ChimmoAffordance.minHitTarget)
                                .background(amberCircleSurface)
                        }
                        .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
                        .accessibilityLabel(String(localized: "action_next_track", defaultValue: "下一首"))
                    }
                }

                amberActionButton(
                    title: vm.sleepTimerMinutes == 15 ? String(localized: "timer_15_active", defaultValue: "15分定时中") : String(localized: "timer_15", defaultValue: "15 分关机"),
                    active: vm.sleepTimerMinutes == 15
                ) {
                    vm.toggleSleepTimer(minutes: 15)
                }
                amberActionButton(
                    title: vm.sleepTimerMinutes == 30 ? String(localized: "timer_30_active", defaultValue: "30分定时中") : String(localized: "timer_30", defaultValue: "30 分关机"),
                    active: vm.sleepTimerMinutes == 30
                ) {
                    vm.toggleSleepTimer(minutes: 30)
                }
            }
            .padding(.vertical, 2)
        }
    }

    private var amberCircleSurface: some View {
        Circle()
            .fill(
                LinearGradient(
                    colors: [Color(hex: 0x1D140B), Color(hex: 0x0C0805)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay(
                Circle()
                    .inset(by: 0.7)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color(hex: 0xFAD898).opacity(0.28), Color.clear],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.9
                    )
            )
            .overlay(Circle().strokeBorder(amberGlow.opacity(0.32), lineWidth: 1.0))
    }

    private func amberActionButton(title: String, icon: String? = nil, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon {
                    Image(systemName: icon)
                        .font(.caption2.weight(.semibold))
                }
                Text(title)
                    .font(ChimmoTypography.control(.caption, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(active ? Color(hex: 0x0A0C12) : Color(hex: 0xE2D5C2))
            .padding(.horizontal, 14)
            .frame(minHeight: ChimmoAffordance.minHitTarget)
            .background(
                Capsule()
                    .fill(
                        active
                            ? LinearGradient(
                                stops: [
                                    .init(color: Color(hex: 0xF5B558), location: 0.0),
                                    .init(color: amberGlow, location: 0.55),
                                    .init(color: Color(hex: 0xC87A24), location: 1.0)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            : LinearGradient(
                                colors: [Color(hex: 0x1A120A), Color(hex: 0x0D0905)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                    )
                    .overlay(
                        Capsule()
                            .inset(by: 0.7)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color(hex: 0xFCE0A6).opacity(active ? 0.55 : 0.24),
                                        Color.clear
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 0.9
                            )
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                active ? Color.white.opacity(0.34) : amberGlow.opacity(0.30),
                                lineWidth: 1.05
                            )
                    )
                    .shadow(color: active ? amberGlow.opacity(0.30) : .clear, radius: 7, y: 2.5)
            )
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}
