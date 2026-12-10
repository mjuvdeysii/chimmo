import QuartzCore
import SwiftUI

/// Pure deterministic kinematics for the OLED bedside night lamp:
/// 4-minute Lissajous burn-in drift, 6.2s slow amber ember breath, and 0.5 Hz blind-sweep haptic detents.
public enum NightLampKinematics {
    /// Gentle 4-minute Lissajous micro-drift (<= 2.2 pt X, <= 1.6 pt Y) preventing static OLED pixel retention.
    public static func oledBurnInOffset(at phaseTime: Double) -> CGSize {
        guard phaseTime.isFinite else { return .zero }
        let dx = sin(phaseTime * 2.0 * .pi / 240.0) * 2.2
        let dy = cos(phaseTime * 2.0 * .pi / 187.0) * 1.6
        return CGSize(width: dx, height: dy)
    }

    /// Slow 6.2-second ember breath scale (0.88...1.12) while playing; calm 1.0 baseline when paused.
    public static func emberBreathScale(at phaseTime: Double, isPlaying: Bool) -> Double {
        guard isPlaying, phaseTime.isFinite else { return 1.0 }
        return 1.0 + 0.12 * sin(phaseTime * 1.02)
    }

    /// Discrete 0.5 Hz detent index for eyes-closed tactile sweep ticks.
    public static func scrubDetentIndex(forBeatHz hz: Double) -> Int {
        guard hz.isFinite else { return 0 }
        let clamped = ResonanceKinematics.clampedBeatHz(hz)
        return Int((clamped * 2.0).rounded())
    }
}

/// Pure OLED Night Lamp Acoustic Sanctuary:
/// Pure `#000000` frameless OLED backdrop + dim warm amber standing-wave beacon + relative blind sweep (1.5–42 Hz)
/// + eyes-closed bedside weather & 40-piece chamber music quick tactile pills.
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
                    .font(.system(.subheadline, design: .serif).weight(.bold))
                    .tracking(0.45)
                    .foregroundStyle(Color(hex: 0xE6DAC8))
                if vm.sleepTimerMinutes != nil, vm.sleepRemainingSeconds > 0 {
                    let m = Int64(vm.sleepRemainingSeconds / 60)
                    let s = Int64(vm.sleepRemainingSeconds % 60)
                    Text(String(format: String(localized: "night_lamp_timer_fmt", defaultValue: "倒计时 %02lld:%02lld"), m, s))
                        .font(.system(.caption2, design: .serif).monospacedDigit())
                        .tracking(0.3)
                        .foregroundStyle(amberGlow.opacity(0.88))
                } else {
                    Text(String(localized: "night_lamp_blind_hint", defaultValue: "上下滑动调缓急 · 轻点暂停 · 长按弹琴声"))
                        .font(.system(.caption2, design: .serif))
                        .tracking(0.25)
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
                    .background(Circle().fill(Color.white.opacity(0.08)))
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

                        // Soft warm amber ember radial core (zero harsh blue light, pure OLED black outer falloff)
                        let baseR: CGFloat = (!reduceMotion && isPressingPad) ? 94 : 84
                        let ringR: CGFloat = baseR * CGFloat(breathScale)
                        let emberR = ringR * 1.65
                        let emberRect = CGRect(x: beaconCenter.x - emberR, y: beaconCenter.y - emberR, width: emberR * 2, height: emberR * 2)
                        ctx.fill(
                            Path(ellipseIn: emberRect),
                            with: .radialGradient(
                                Gradient(colors: [
                                    amberGlow.opacity(vm.isResonancePlaying ? 0.18 : 0.08),
                                    amberGlow.opacity(vm.isResonancePlaying ? 0.05 : 0.02),
                                    Color.clear
                                ]),
                                center: beaconCenter,
                                startRadius: 4,
                                endRadius: emberR
                            )
                        )

                        // Minimalist precision amber concentric rings on pure OLED black
                        for (idx, mult) in [CGFloat(1.0), 1.32, 1.66].enumerated() {
                            let r = ringR * mult
                            let rect = CGRect(x: beaconCenter.x - r, y: beaconCenter.y - r, width: r * 2, height: r * 2)
                            let alpha = idx == 0 ? 0.44 : (idx == 1 ? 0.21 : 0.09)
                            ctx.stroke(
                                Path(ellipseIn: rect),
                                with: .color(amberGlow.opacity(alpha)),
                                lineWidth: idx == 0 ? 1.8 : 1.0
                            )
                        }

                        // Right-edge dim analog cadence scale ticks for eyes-closed vertical sweep orientation
                        if !vm.pureAmbientWashOnly {
                            let tickCount = 11
                            let trackTop = ch * 0.18
                            let trackSpan = ch * 0.64
                            let rightX = cw - 12 + drift.width * 0.5
                            for idx in 0..<tickCount {
                                let frac = CGFloat(idx) / CGFloat(tickCount - 1)
                                let ty = trackTop + (1.0 - frac) * trackSpan + drift.height * 0.5
                                let distNorm = abs(Double(frac) - norm)
                                let isNear = distNorm < 0.09
                                let tickLen: CGFloat = isNear ? 16 : (idx % 5 == 0 ? 10 : 6)
                                var tick = Path()
                                tick.move(to: CGPoint(x: rightX - tickLen, y: ty))
                                tick.addLine(to: CGPoint(x: rightX, y: ty))
                                ctx.stroke(
                                    tick,
                                    with: .color(amberGlow.opacity(isNear ? 0.72 : (idx % 5 == 0 ? 0.24 : 0.12))),
                                    style: StrokeStyle(lineWidth: isNear ? 1.8 : 1.0, lineCap: .round)
                                )
                            }
                        }

                        // Whisper-dim sleeping meadow horizon + Mie & Mou amber-outline silhouettes at bottom edge
                        let hillY = ch * 0.89 + drift.height * 0.4
                        var hill = Path()
                        hill.move(to: CGPoint(x: 0, y: hillY + 12))
                        hill.addQuadCurve(to: CGPoint(x: cw, y: hillY + 8), control: CGPoint(x: cw * 0.48, y: hillY - 12))
                        ctx.stroke(hill, with: .color(amberGlow.opacity(0.14)), style: StrokeStyle(lineWidth: 1.1, lineCap: .round))

                        let mieCenter = CGPoint(x: cw * 0.44 + drift.width * 0.5, y: hillY - 2)
                        let mouCenter = CGPoint(x: cw * 0.57 + drift.width * 0.5, y: hillY - 3)
                        // Sleeping Mie (rounded ceramic sheep contour)
                        ctx.stroke(
                            Path(ellipseIn: CGRect(x: mieCenter.x - 11, y: mieCenter.y - 7, width: 22, height: 14)),
                            with: .color(amberGlow.opacity(0.22)),
                            lineWidth: 1.1
                        )
                        ctx.stroke(
                            Path(ellipseIn: CGRect(x: mieCenter.x - 15, y: mieCenter.y - 6, width: 8, height: 7)),
                            with: .color(amberGlow.opacity(0.20)),
                            lineWidth: 1.0
                        )
                        // Sleeping Mou (calm indigo-glaze cow contour with tiny horns)
                        ctx.stroke(
                            Path(ellipseIn: CGRect(x: mouCenter.x - 13, y: mouCenter.y - 8, width: 26, height: 16)),
                            with: .color(amberGlow.opacity(0.20)),
                            lineWidth: 1.1
                        )
                        var mouHorn = Path()
                        mouHorn.move(to: CGPoint(x: mouCenter.x + 10, y: mouCenter.y - 7))
                        mouHorn.addQuadCurve(to: CGPoint(x: mouCenter.x + 15, y: mouCenter.y - 11), control: CGPoint(x: mouCenter.x + 13, y: mouCenter.y - 8))
                        ctx.stroke(mouHorn, with: .color(amberGlow.opacity(0.18)), style: StrokeStyle(lineWidth: 1.0, lineCap: .round))

                        if holdCharge > 0.01 {
                            let chargeR = ringR * 0.86
                            var arc = Path()
                            arc.addArc(
                                center: beaconCenter,
                                radius: chargeR,
                                startAngle: .degrees(-90),
                                endAngle: .degrees(-90 + 360 * min(1.0, holdCharge)),
                                clockwise: false
                            )
                            ctx.stroke(arc, with: .color(amberGlow.opacity(0.90)), style: StrokeStyle(lineWidth: 3.0, lineCap: .round))
                        }

                        if burstProgress > 0.001 && burstProgress < 1.0 {
                            let burstR = ringR * 0.65 + CGFloat(burstProgress) * min(cw, ch) * 0.42
                            let burstAlpha = (1.0 - burstProgress) * 0.68
                            ctx.stroke(
                                Path(ellipseIn: CGRect(x: beaconCenter.x - burstR, y: beaconCenter.y - burstR, width: burstR * 2, height: burstR * 2)),
                                with: .color(amberGlow.opacity(burstAlpha)),
                                style: StrokeStyle(lineWidth: 2.8 * (1.0 - CGFloat(burstProgress) * 0.45), lineCap: .round)
                            )
                        }
                    }
                    .allowsHitTesting(false)
                }

                VStack(spacing: 8) {
                    Text(vm.effectiveWaveLevel <= 0.02
                         ? vm.washKind.title
                         : activeBand.shortActionLabel)
                        .font(.system(type.isAccessibilitySize ? .title2 : .largeTitle, design: .serif).weight(.bold))
                        .tracking(1.2)
                        .foregroundStyle(amberGlow)
                        .minimumScaleFactor(0.75)
                        .lineLimit(1)

                    Text(vm.isResonancePlaying
                         ? String(localized: "night_lamp_playing_state", defaultValue: "聆听中 · 轻点暂停")
                         : String(localized: "night_lamp_paused_state", defaultValue: "已暂停 · 轻点播放"))
                        .font(.system(.caption, design: .serif).weight(.medium))
                        .tracking(0.35)
                        .foregroundStyle(Color(hex: 0x8E8477))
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
                    ? "\(vm.washKind.title)，\(String(localized: "wash_pure_sub", defaultValue: "纯自然声床 · 无脉冲"))，\(vm.isResonancePlaying ? String(localized: "state_playing", defaultValue: "正在播放") : String(localized: "state_paused", defaultValue: "已暂停"))"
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
            .accessibilityAction(named: String(localized: "ts_vo_action_next_wash", defaultValue: "切换下一自然白噪音")) {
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

    private var footerQuickControls: some View {
        let musicOn = vm.musicLevel > 0.02

        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                amberActionButton(
                    title: String(localized: "night_lamp_quick_sleep", defaultValue: "深睡"),
                    active: vm.effectiveWaveLevel > 0.02 && vm.selectedBand == .delta && vm.isResonancePlaying
                ) {
                    vm.selectBand(.delta)
                }
                amberActionButton(
                    title: String(localized: "night_lamp_quick_unwind", defaultValue: "放空"),
                    active: vm.effectiveWaveLevel > 0.02 && vm.selectedBand == .theta && vm.isResonancePlaying
                ) {
                    vm.selectBand(.theta, startPlayingIfIdle: true)
                    vm.updateInteractiveDial(beatHz: 5.5)
                }
                amberActionButton(
                    title: vm.washKind.title,
                    icon: vm.washKind.iconName,
                    active: vm.noiseLevel > 0.02 && vm.isResonancePlaying
                ) {
                    vm.cycleWashKind()
                }
                amberActionButton(
                    title: musicOn ? vm.currentAmbientSpecimen.shortDisplayTitle : String(localized: "ts_music_off", defaultValue: "琴音关"),
                    icon: musicOn ? (vm.currentAmbientSpecimen.preferredVoice?.iconName ?? "music.note") : "speaker.slash",
                    active: musicOn
                ) {
                    if musicOn {
                        vm.setMusicLevel(0.0, autoStart: false)
                    } else {
                        vm.setMusicLevel(0.42, autoStart: true)
                    }
                }
                if musicOn {
                    Button {
                        vm.cycleMusicTrack(step: 1)
                    } label: {
                        Image(systemName: "forward.end.fill")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(amberGlow)
                            .frame(width: ChimmoAffordance.minHitTarget, height: ChimmoAffordance.minHitTarget)
                            .background(Circle().fill(Color.white.opacity(0.08)))
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
                    .accessibilityLabel(String(localized: "action_next_track", defaultValue: "下一首"))
                }
                amberActionButton(
                    title: vm.sleepTimerMinutes == 15 ? String(localized: "timer_15_active", defaultValue: "15分定时中") : String(localized: "timer_15", defaultValue: "15 分关机"),
                    active: vm.sleepTimerMinutes == 15
                ) {
                    vm.setSleepTimer(minutes: vm.sleepTimerMinutes == 15 ? nil : 15)
                }
                amberActionButton(
                    title: vm.sleepTimerMinutes == 30 ? String(localized: "timer_30_active", defaultValue: "30分定时中") : String(localized: "timer_30", defaultValue: "30 分关机"),
                    active: vm.sleepTimerMinutes == 30
                ) {
                    vm.setSleepTimer(minutes: vm.sleepTimerMinutes == 30 ? nil : 30)
                }
            }
        }
    }

    private func amberActionButton(title: String, icon: String? = nil, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon {
                    Image(systemName: icon)
                        .font(.caption2.weight(.semibold))
                }
                Text(title)
                    .font(.system(.caption, design: .serif).weight(.semibold))
                    .tracking(0.25)
                    .lineLimit(1)
            }
            .foregroundStyle(active ? Color(hex: 0x0A0C12) : Color(hex: 0xD8CCB8))
            .padding(.horizontal, 14)
            .frame(minHeight: ChimmoAffordance.minHitTarget)
            .background(
                Capsule()
                    .fill(active ? amberGlow : Color.white.opacity(0.08))
            )
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}
