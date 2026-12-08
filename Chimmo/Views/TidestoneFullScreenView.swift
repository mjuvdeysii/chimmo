import QuartzCore
import SwiftUI

/// Primary Full-Screen / Desk-Stand Ambient Interaction Surface (`屏幕满屏静观交互`):
/// Adapts across Portrait and Landscape, keeping the woodcut intertidal plate as 90%+ of the viewport,
/// with peripheral 3-stone time reading, auto-hiding translucent paper controls, vertical-swipe bedside optical dimmer (15%–100%),
/// imperceptible 4-minute OLED Lissajous pixel-shift protection, non-modal 5s reset undo, and one-tap `潮笺` keepsake imprint.
public struct TidestoneFullScreenView: View {
    @ObservedObject public var vm: ResonanceViewModel
    public let palette: ChimmoPalette

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var systemScheme

    @State private var isHUDVisible: Bool = true
    @State private var isFullBleedCanvas: Bool = false
    @State private var autoHideTask: Task<Void, Never>? = nil
    @State private var dimmerToastTask: Task<Void, Never>? = nil
    @State private var isShowingDimmerReadout: Bool = false
    @State private var dragAxisLocked: DragAxis? = nil
    @State private var dragStartProgress: Double? = nil
    @State private var dragStartLuminance: Double? = nil

    private enum DragAxis {
        case horizontalTide
        case verticalDimmer
    }

    public init(vm: ResonanceViewModel, palette: ChimmoPalette) {
        self.vm = vm
        self.palette = palette
    }

    private var isNightResolved: Bool {
        vm.resolvedIsNight(systemScheme: systemScheme)
    }

    private var activeTheme: ChimmoPalette {
        ChimmoPalette(isNight: isNightResolved)
    }

    private var washDesc: TidestoneWashDescriptor {
        TidestoneWashDescriptor(rawValue: vm.washKind.rawValue) ?? .kilnOvertone
    }

    public var body: some View {
        let theme = activeTheme
        let seaAccent = theme.celadonAccent
        let shouldTick = !reduceMotion && (vm.isResonancePlaying || vm.tidestonePhase.isRunning)

        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height

            ZStack {
                theme.ambientViewingBackdrop
                    .ignoresSafeArea()

                // Central Living Woodcut Plate (Full-Bleed or Gallery-Mounted with 4-minute OLED Lissajous micro-shift)
                TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: !shouldTick)) { timeline in
                    let phaseT = shouldTick ? timeline.date.timeIntervalSinceReferenceDate : 0.0
                    let oledShiftX: CGFloat = (theme.isNight && !isFullBleedCanvas && shouldTick)
                        ? CGFloat(sin(phaseT * 2.0 * .pi / 240.0) * 2.4)
                        : 0.0
                    let oledShiftY: CGFloat = (theme.isNight && !isFullBleedCanvas && shouldTick)
                        ? CGFloat(cos(phaseT * 2.0 * .pi / 187.0) * 1.8)
                        : 0.0

                    if isFullBleedCanvas {
                        TidestonePlateCanvasView(
                            ebbProgress: vm.tidestoneEbbProgress,
                            isNight: theme.isNight,
                            phaseTime: phaseT,
                            wash: washDesc,
                            isPlaying: vm.isResonancePlaying,
                            audioEnergy: vm.liveAcousticEnergy,
                            compactDetail: false,
                            deckledClip: false
                        )
                        .ignoresSafeArea()
                    } else {
                        VStack {
                            Spacer(minLength: isLandscape ? 16 : 44)
                            TidestoneMountedPlateView(
                                ebbProgress: vm.tidestoneEbbProgress,
                                isNight: theme.isNight,
                                phaseTime: phaseT,
                                wash: washDesc,
                                isPlaying: vm.isResonancePlaying,
                                audioEnergy: vm.liveAcousticEnergy,
                                showSignature: !isLandscape || geo.size.height > 360,
                                compactDetail: false
                            )
                            .offset(x: oledShiftX, y: oledShiftY)
                            .padding(.horizontal, isLandscape ? 28 : 16)
                            .frame(maxWidth: isLandscape ? min(geo.size.width - 56, (geo.size.height - 84) * 1.44) : 920)
                            Spacer(minLength: isLandscape ? 42 : 68)
                        }
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    toggleHUDWithAutoHide()
                }
                .onLongPressGesture(minimumDuration: 0.58) {
                    vm.triggerGentleMusicalSpark()
                }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 16)
                        .onChanged { drag in
                            let dx = drag.translation.width
                            let dy = drag.translation.height
                            if dragAxisLocked == nil {
                                dragAxisLocked = abs(dx) >= abs(dy) ? .horizontalTide : .verticalDimmer
                            }
                            switch dragAxisLocked {
                            case .horizontalTide:
                                guard !vm.isTidestoneRulerLocked else { return }
                                if dragStartProgress == nil {
                                    dragStartProgress = vm.tidestoneEbbProgress
                                }
                                let base = dragStartProgress ?? vm.tidestoneEbbProgress
                                let delta = Double(dx) / Double(max(180, geo.size.width * 0.72))
                                vm.scrubTidestoneRuler(to: max(0.0, min(1.0, base + delta)))

                            case .verticalDimmer:
                                if dragStartLuminance == nil {
                                    dragStartLuminance = vm.fullScreenLuminance
                                }
                                let baseLum = dragStartLuminance ?? vm.fullScreenLuminance
                                let deltaLum = Double(-dy) / Double(max(160, geo.size.height * 0.52))
                                vm.setFullScreenLuminance(baseLum + deltaLum)
                                flashDimmerReadout()

                            case .none:
                                break
                            }
                        }
                        .onEnded { _ in
                            let wasAxis = dragAxisLocked
                            dragAxisLocked = nil
                            dragStartProgress = nil
                            dragStartLuminance = nil
                            if wasAxis != nil {
                                scheduleHUDAutoHide()
                            }
                        }
                )

                // Top & Bottom Calm Peripheral Controls
                VStack(spacing: 0) {
                    if isHUDVisible {
                        topControlBar(theme: theme, seaAccent: seaAccent)
                            .padding(.horizontal, 18)
                            .padding(.top, isLandscape ? 12 : 10)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    if isShowingDimmerReadout {
                        dimmerReadoutPill(theme: theme)
                            .padding(.top, 10)
                            .transition(.opacity)
                    }

                    Spacer(minLength: 12)

                    if vm.canUndoTidestoneReset {
                        undoResetPill(theme: theme, seaAccent: seaAccent)
                            .padding(.bottom, 10)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }

                    if isHUDVisible {
                        floatingBottomControlDock(theme: theme, seaAccent: seaAccent, isLandscape: isLandscape)
                            .padding(.horizontal, isLandscape ? 24 : 16)
                            .padding(.bottom, 10)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }

                    // Whisper-quiet peripheral status line (Always legible at glance, zero countdown anxiety)
                    peripheralAmbientFooter(theme: theme, seaAccent: seaAccent)
                        .padding(.horizontal, 20)
                        .padding(.bottom, isLandscape ? 10 : 14)
                }

                // Pure Black Bedside Optical Dimmer Veil (never alters system iOS brightness; pass-through hit testing)
                if vm.fullScreenLuminance < 0.995 {
                    Color.black
                        .opacity(max(0.0, min(0.85, 1.0 - vm.fullScreenLuminance)))
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                }

                // Hidden Hardware Keyboard Shortcuts for iPad / Desk Dock Ergonomics
                keyboardShortcutBridge
            }
        }
        .statusBarHidden(!isHUDVisible)
        .persistentSystemOverlays(isHUDVisible ? .automatic : .hidden)
        .onAppear {
            vm.updateScreenIdleTimerPolicy()
            scheduleHUDAutoHide()
        }
        .onDisappear {
            autoHideTask?.cancel()
            autoHideTask = nil
            dimmerToastTask?.cancel()
            dimmerToastTask = nil
            vm.updateScreenIdleTimerPolicy()
        }
    }

    private var keyboardShortcutBridge: some View {
        ZStack {
            Button("") {
                vm.toggleTidestoneSession()
            }
            .keyboardShortcut(.space, modifiers: [])

            Button("") {
                if vm.tidestoneMode != .whiteNoise {
                    vm.toggleRevealRemainingTime()
                }
            }
            .keyboardShortcut("r", modifiers: [])

            Button("") {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.24)) {
                    isFullBleedCanvas.toggle()
                }
            }
            .keyboardShortcut("f", modifiers: [])
        }
        .frame(width: 0, height: 0)
        .opacity(0)
        .accessibilityHidden(true)
    }

    private func dimmerReadoutPill(theme: ChimmoPalette) -> some View {
        let pct = Int64((vm.fullScreenLuminance * 100.0).rounded())
        return HStack(spacing: 6) {
            Image(systemName: vm.fullScreenLuminance < 0.55 ? "sun.min.fill" : "sun.max.fill")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(theme.nightLampGold)
            Text(String(format: String(localized: "ts_dimmer_pct_fmt", defaultValue: "静观亮度 %lld%%"), pct))
                .font(.system(.caption2, design: .serif).weight(.semibold).monospacedDigit())
                .foregroundStyle(theme.primaryInk)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Capsule().fill(theme.cardSurface.opacity(0.92)))
        .overlay(Capsule().strokeBorder(theme.divider, lineWidth: 1))
        .allowsHitTesting(false)
    }

    private func undoResetPill(theme: ChimmoPalette, seaAccent: Color) -> some View {
        HStack(spacing: 10) {
            Text(String(localized: "ts_undo_reset_msg", defaultValue: "已复归满潮"))
                .font(.system(.caption, design: .serif))
                .foregroundStyle(theme.primaryInk)

            Button {
                vm.undoResetTidestone()
                scheduleHUDAutoHide()
            } label: {
                Text(String(localized: "ts_undo_action", defaultValue: "撤销"))
                    .font(.system(.caption, design: .serif).weight(.bold))
                    .foregroundStyle(seaAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(theme.insetStageSurface))
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .frame(minHeight: 38)
        .background(Capsule().fill(theme.cardSurface.opacity(0.94)))
        .overlay(Capsule().strokeBorder(theme.divider, lineWidth: 1))
    }

    // MARK: - Top Control Strip

    private func topControlBar(theme: ChimmoPalette, seaAccent: Color) -> some View {
        let pillBg = theme.cardSurface.opacity(0.90)

        return HStack(spacing: 8) {
            Button {
                dismiss()
            } label: {
                HStack(spacing: 6) {
                    ChimmoCraftMark(.fullScreenFrame, color: theme.primaryInk)
                        .frame(width: 15, height: 15)
                    Text(String(localized: "ts_ambient_exit", defaultValue: "返回操作"))
                        .font(.system(.caption, design: .serif).weight(.semibold))
                        .foregroundStyle(theme.primaryInk)
                }
                .padding(.horizontal, 13)
                .frame(minHeight: ChimmoAffordance.minHitTarget)
                .background(Capsule().fill(pillBg))
                .overlay(Capsule().strokeBorder(theme.divider, lineWidth: 1))
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))

            Spacer(minLength: 6)

            // Toggle Mounted Gallery Frame vs. Edge-to-Edge Full Bleed
            Button {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.24)) {
                    isFullBleedCanvas.toggle()
                }
                scheduleHUDAutoHide()
            } label: {
                Text(isFullBleedCanvas
                     ? String(localized: "ts_frame_mounted", defaultValue: "纸框装裱")
                     : String(localized: "ts_frame_bleed", defaultValue: "无界满屏"))
                    .font(.system(.caption, design: .serif).weight(.semibold))
                    .foregroundStyle(theme.primaryInk)
                    .padding(.horizontal, 11)
                    .frame(minHeight: ChimmoAffordance.minHitTarget)
                    .background(Capsule().fill(pillBg))
                    .overlay(Capsule().strokeBorder(theme.divider, lineWidth: 1))
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))

            // Quick Optical Dimmer Preset Cycle (`100% -> 68% -> 38% -> 18%`)
            Button {
                vm.cycleFullScreenLuminancePreset()
                flashDimmerReadout()
                scheduleHUDAutoHide()
            } label: {
                Image(systemName: vm.fullScreenLuminance < 0.75 ? "sun.min.fill" : "sun.min")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(vm.fullScreenLuminance < 0.75 ? theme.nightLampGold : theme.primaryInk)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(pillBg))
                    .overlay(Circle().strokeBorder(theme.divider, lineWidth: 1))
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
            .accessibilityLabel(String(localized: "ts_dimmer_vo", defaultValue: "切换满屏静观光学亮度（亦可上下轻滑画面无级调暗）"))

            // Quick Day Paper / Basalt Night Switch
            Button {
                vm.appearanceMode = theme.isNight ? .day : .night
                scheduleHUDAutoHide()
            } label: {
                Image(systemName: theme.isNight ? "sun.max.fill" : "moon.stars.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.isNight ? theme.nightLampGold : theme.primaryInk)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(pillBg))
                    .overlay(Circle().strokeBorder(theme.divider, lineWidth: 1))
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
            .accessibilityLabel(String(localized: "atelier_theme_label", defaultValue: "昼夜外观主题"))

            // Imprint `潮笺` right from Full-Screen
            Button {
                dismiss()
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    vm.isCardSharePresented = true
                }
            } label: {
                HStack(spacing: 5) {
                    ChimmoCraftMark(.cardSeal, color: theme.homeAnchor)
                        .frame(width: 15, height: 15)
                    Text(String(localized: "ts_imprint_now", defaultValue: "收在此刻"))
                        .font(.system(.caption, design: .serif).weight(.semibold))
                        .foregroundStyle(theme.primaryInk)
                }
                .padding(.horizontal, 12)
                .frame(minHeight: ChimmoAffordance.minHitTarget)
                .background(Capsule().fill(pillBg))
                .overlay(Capsule().strokeBorder(theme.divider, lineWidth: 1))
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
        }
    }

    // MARK: - Auto-Hiding Translucent Paper Control Dock (Mode + 6 White Noises + Play/Pause)

    private func floatingBottomControlDock(theme: ChimmoPalette, seaAccent: Color, isLandscape: Bool) -> some View {
        VStack(spacing: 10) {
            // Row 1: Mode Switcher + Duration / Cycle Controls + Reset + Primary Play/Pause
            HStack(spacing: 8) {
                ForEach(TidestoneMode.allCases) { mode in
                    let active = (vm.tidestoneMode == mode)
                    Button {
                        vm.selectTidestoneMode(mode, autoStart: vm.isResonancePlaying || vm.tidestonePhase.isRunning)
                        scheduleHUDAutoHide()
                    } label: {
                        Text(mode.title)
                            .font(.system(.caption, design: .serif).weight(.bold))
                            .foregroundStyle(active ? theme.contrastInkOnAccent : theme.primaryInk)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 38)
                            .background(
                                Capsule()
                                    .fill(active ? seaAccent : theme.insetStageSurface.opacity(0.85))
                            )
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
                }

                Spacer(minLength: 4)

                if vm.tidestoneMode == .focus {
                    Menu {
                        ForEach([10, 25, 45, 60], id: \.self) { mins in
                            Button {
                                vm.setFocusDuration(minutes: mins)
                                vm.startTidestoneSession()
                                scheduleHUDAutoHide()
                            } label: {
                                Text(String(format: String(localized: "ts_focus_mins_opt_fmt", defaultValue: "%lld 分钟退潮"), Int64(mins)))
                            }
                        }
                    } label: {
                        Text("\(vm.tidestoneFocusMinutes)m")
                            .font(.system(.caption, design: .serif).weight(.bold).monospacedDigit())
                            .foregroundStyle(theme.primaryInk)
                            .padding(.horizontal, 11)
                            .frame(minHeight: 38)
                            .background(Capsule().fill(theme.insetStageSurface))
                    }
                } else if vm.tidestoneMode == .pomodoro {
                    Button {
                        vm.advanceTidestonePhase()
                        scheduleHUDAutoHide()
                    } label: {
                        Text(String(format: String(localized: "ts_pomo_cycle_short_fmt", defaultValue: "第%lld潮 · 跳段"), Int64(vm.pomodoroCycleIndex)))
                            .font(.system(.caption2, design: .serif).weight(.bold))
                            .foregroundStyle(theme.homeAnchor)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 38)
                            .background(Capsule().fill(theme.insetStageSurface))
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
                }

                if vm.tidestoneMode != .whiteNoise && (vm.tidestonePhase.isPaused || vm.tidestonePhase == .completedStrand) {
                    Button {
                        vm.resetTidestoneToFullTide()
                        scheduleHUDAutoHide()
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(theme.primaryInk)
                            .frame(width: 38, height: 38)
                            .background(Circle().fill(theme.insetStageSurface))
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
                    .accessibilityLabel(String(localized: "ts_reset_tide_vo", defaultValue: "重置回满潮"))
                }

                Button {
                    vm.toggleTidestoneSession()
                    scheduleHUDAutoHide()
                } label: {
                    let active = vm.tidestoneMode == .whiteNoise ? vm.isResonancePlaying : vm.tidestonePhase.isRunning
                    HStack(spacing: 5) {
                        Image(systemName: active ? "pause.fill" : "play.fill")
                            .font(.caption.weight(.bold))
                        Text(active
                             ? String(localized: "action_pause", defaultValue: "暂停")
                             : (vm.tidestoneMode == .whiteNoise
                                ? String(localized: "ts_start_wn", defaultValue: "听海")
                                : String(localized: "ts_start_ebb", defaultValue: "退潮")))
                            .font(.system(.caption, design: .serif).weight(.bold))
                    }
                    .foregroundStyle(theme.contrastInkOnAccent)
                    .padding(.horizontal, 15)
                    .frame(minHeight: 40)
                    .background(Capsule().fill(theme.homeAnchor))
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.2))
            }

            // Row 2: 6 Physical-Modeled Natural White Noise Stones + Music Toggle
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(AcousticWashKind.allCases) { kind in
                        let selected = (vm.washKind == kind && vm.noiseLevel > 0.02)
                        Button {
                            vm.selectWashKind(kind)
                            scheduleHUDAutoHide()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: kind.iconName)
                                    .font(.caption2.weight(.semibold))
                                Text(kind.title)
                                    .font(.system(.caption2, design: .serif).weight(.bold))
                            }
                            .foregroundStyle(selected ? theme.contrastInkOnAccent : theme.primaryInk)
                            .padding(.horizontal, 11)
                            .frame(minHeight: 36)
                            .background(
                                Capsule()
                                    .fill(selected ? seaAccent : theme.insetStageSurface.opacity(0.75))
                            )
                        }
                        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                    }

                    // Chamber Music Toggle Pill
                    let musicOn = vm.musicLevel > 0.02
                    Button {
                        vm.setMusicLevel(musicOn ? 0.0 : 0.46, autoStart: true)
                        scheduleHUDAutoHide()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "music.note")
                                .font(.caption2.weight(.bold))
                            Text(musicOn ? vm.currentMusicCapsule.shortName : String(localized: "ts_music_off", defaultValue: "琴音关"))
                                .font(.system(.caption2, design: .serif).weight(.bold))
                        }
                        .foregroundStyle(musicOn ? theme.contrastInkOnAccent : theme.secondaryInk)
                        .padding(.horizontal, 11)
                        .frame(minHeight: 36)
                        .background(
                            Capsule()
                                .fill(musicOn ? theme.nightLampGold : theme.insetStageSurface.opacity(0.75))
                        )
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                }
            }
        }
        .padding(12)
        .frame(maxWidth: isLandscape ? 700 : 620)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(theme.cardSurface.opacity(0.92))
                .shadow(color: Color.black.opacity(theme.isNight ? 0.45 : 0.12), radius: 16, y: 6)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(theme.divider, lineWidth: 1)
                )
        )
    }

    // MARK: - Peripheral Calm Status Footer (Always Present, Zero Countdown Anxiety)

    private func peripheralAmbientFooter(theme: ChimmoPalette, seaAccent: Color) -> some View {
        HStack(spacing: 10) {
            TidestoneThreeStonesGlyph(
                exposedCount: vm.currentTidestoneStage.exposedStoneCount,
                accent: seaAccent,
                submergedColor: theme.divider
            )
            .frame(width: 22, height: 16)

            Text(String(localized: "ts_ambient_label", defaultValue: "满屏静观"))
                .font(.system(.caption, design: .serif))
                .foregroundStyle(theme.secondaryInk)

            Text("·")
                .foregroundStyle(theme.secondaryInk.opacity(0.6))

            Text(vm.tidestoneStageHeadline)
                .font(.system(.caption, design: .serif).weight(.bold))
                .foregroundStyle(theme.primaryInk)

            if vm.tidestoneMode == .pomodoro {
                Text(String(format: String(localized: "ts_pomo_badge_fmt", defaultValue: "第 %lld/%lld 潮"), Int64(vm.pomodoroCycleIndex), Int64(vm.totalPomodoroCycles)))
                    .font(.system(.caption2, design: .serif).weight(.semibold).monospacedDigit())
                    .foregroundStyle(theme.homeAnchor)
            }

            Spacer(minLength: 8)

            if vm.tidestoneMode != .whiteNoise {
                Button {
                    vm.toggleRevealRemainingTime()
                } label: {
                    HStack(spacing: 4) {
                        ChimmoCraftMark(.sleepTimer, color: vm.isShowingRemainingTime ? theme.homeAnchor : theme.secondaryInk)
                            .frame(width: 13, height: 13)
                        Text(vm.isShowingRemainingTime
                             ? vm.formattedRemainingMinutesLabel
                             : String(localized: "ts_reveal_time", defaultValue: "看余时"))
                            .font(.system(.caption, design: .serif).weight(.medium).monospacedDigit())
                            .foregroundStyle(vm.isShowingRemainingTime ? theme.homeAnchor : theme.secondaryInk)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .frame(minHeight: 36)
                    .contentShape(Rectangle())
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
            } else {
                Text(vm.isResonancePlaying ? vm.activeMasterTitle : String(localized: "ts_tap_hint", defaultValue: "轻点唤出控制 · 上下滑调暗"))
                    .font(.caption2)
                    .foregroundStyle(theme.secondaryInk)
                    .lineLimit(1)
            }
        }
    }

    private func flashDimmerReadout() {
        dimmerToastTask?.cancel()
        if !isShowingDimmerReadout {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) {
                isShowingDimmerReadout = true
            }
        }
        dimmerToastTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                isShowingDimmerReadout = false
            }
        }
    }

    private func toggleHUDWithAutoHide() {
        autoHideTask?.cancel()
        autoHideTask = nil
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
            isHUDVisible.toggle()
        }
        if isHUDVisible {
            scheduleHUDAutoHide()
        }
    }

    private func scheduleHUDAutoHide() {
        autoHideTask?.cancel()
        guard vm.isResonancePlaying || vm.tidestonePhase.isRunning else { return }
        autoHideTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 4_800_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) {
                isHUDVisible = false
            }
        }
    }
}
