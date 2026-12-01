import QuartzCore
import SwiftUI

/// Pure OLED Night Lamp Acoustic Sanctuary:
/// Pure `#000000` frameless OLED backdrop + dim warm amber standing-wave beacon + relative blind sweep (1.5–42 Hz).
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
            holdCharge = 0.0
        }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(String(localized: "night_lamp_title", defaultValue: "琥珀夜灯暗屏场"))
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(Color(hex: 0xE6DAC8))
                if vm.sleepTimerMinutes != nil, vm.sleepRemainingSeconds > 0 {
                    let m = Int64(vm.sleepRemainingSeconds / 60)
                    let s = Int64(vm.sleepRemainingSeconds % 60)
                    Text(String(format: String(localized: "night_lamp_timer_fmt", defaultValue: "渐弱倒计时 %02lld:%02lld"), m, s))
                        .font(.system(.caption2, design: .rounded).monospacedDigit())
                        .foregroundStyle(amberGlow.opacity(0.88))
                } else {
                    Text(String(localized: "night_lamp_blind_hint", defaultValue: "上下滑动盲调 1.5–42 Hz · 轻点启停 · 长按释放和声"))
                        .font(.caption2)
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
                    let breatheDelta: CGFloat = (!reduceMotion && vm.isResonancePlaying) ? CGFloat(sin(t * 1.4) * 5.0) : 0.0
                    let burstProgress: Double = {
                        guard isBurstAnimating, burstStartTime > 0, !reduceMotion else { return 0.0 }
                        let dt = CACurrentMediaTime() - burstStartTime
                        return (dt >= 0 && dt < 0.95) ? dt / 0.95 : 0.0
                    }()

                    Canvas { ctx, size in
                        let cw = size.width
                        let ch = size.height
                        let indicatorY = ch * (1.0 - (0.18 + norm * 0.64))
                        let beaconCenter = CGPoint(x: cw * 0.5, y: indicatorY)

                        // Minimalist precision amber concentric rings on pure OLED black
                        let ringR: CGFloat = ((!reduceMotion && isPressingPad) ? 94 : 84) + breatheDelta
                        for (idx, mult) in [CGFloat(1.0), 1.32, 1.66].enumerated() {
                            let r = ringR * mult
                            let rect = CGRect(x: beaconCenter.x - r, y: beaconCenter.y - r, width: r * 2, height: r * 2)
                            let alpha = idx == 0 ? 0.42 : (idx == 1 ? 0.20 : 0.09)
                            ctx.stroke(
                                Path(ellipseIn: rect),
                                with: .color(amberGlow.opacity(alpha)),
                                lineWidth: idx == 0 ? 1.8 : 1.0
                            )
                        }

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
                    Text(vm.pureAmbientWashOnly
                         ? vm.washKind.title
                         : activeBand.chineseSubtitle)
                        .font(.system(type.isAccessibilitySize ? .title2 : .largeTitle, design: .rounded).weight(.bold))
                        .foregroundStyle(amberGlow)
                        .minimumScaleFactor(0.75)
                        .lineLimit(1)

                    Text(vm.pureAmbientWashOnly
                         ? String(localized: "wash_pure_sub", defaultValue: "纯自然声床 · 无脉冲")
                         : String(format: String(localized: "field_beat_rate_fmt", defaultValue: "%.1f 拍/秒 · %@"), displayedBeatHz, activeBand.title))
                        .font(.system(.subheadline, design: .rounded).weight(.semibold).monospacedDigit())
                        .foregroundStyle(Color(hex: 0xD8CCB8))
                        .lineLimit(1)

                    Text(vm.isResonancePlaying
                         ? String(localized: "night_lamp_playing_state", defaultValue: "柔和共鸣中 · 轻点暂停")
                         : String(localized: "night_lamp_paused_state", defaultValue: "已静息 · 轻点开启夜灯声场"))
                        .font(.caption.weight(.medium))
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
            .accessibilityAdjustableAction { direction in
                guard !vm.pureAmbientWashOnly else { return }
                let delta = direction == .increment ? 0.5 : -0.5
                vm.updateInteractiveDial(beatHz: ResonanceKinematics.clampedBeatHz(vm.beatHz + delta))
            }
        }
    }

    private var footerQuickControls: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                amberActionButton(
                    title: String(localized: "night_lamp_quick_sleep", defaultValue: "深睡 · 2.5 拍"),
                    active: !vm.pureAmbientWashOnly && vm.selectedBand == .delta && vm.isResonancePlaying
                ) {
                    vm.selectBand(.delta)
                }
                amberActionButton(
                    title: String(localized: "night_lamp_quick_unwind", defaultValue: "放空 · 5.5 拍"),
                    active: !vm.pureAmbientWashOnly && vm.selectedBand == .theta && vm.isResonancePlaying
                ) {
                    vm.selectBand(.theta, startPlayingIfIdle: true)
                    vm.updateInteractiveDial(beatHz: 5.5)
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

    private func amberActionButton(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(.caption, design: .rounded).weight(.semibold))
                .foregroundStyle(active ? Color(hex: 0x0A0C12) : Color(hex: 0xD8CCB8))
                .lineLimit(1)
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
