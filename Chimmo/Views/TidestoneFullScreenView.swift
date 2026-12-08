import QuartzCore
import SwiftUI

/// Primary Full-Screen / Desk-Stand Ambient Interaction Surface (`屏幕满屏静观交互`):
/// Adapts across Portrait and Landscape, keeping the woodcut intertidal plate as 90%+ of the viewport,
/// with peripheral 3-stone time reading, auto-hiding translucent paper controls, direct White Noise / Focus / Pomodoro switching,
/// horizontal tide scrubbing, long-press harmonic bloom, and one-tap `潮笺` keepsake imprint.
public struct TidestoneFullScreenView: View {
    @ObservedObject public var vm: ResonanceViewModel
    public let palette: ChimmoPalette

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var systemScheme

    @State private var isHUDVisible: Bool = true
    @State private var isFullBleedCanvas: Bool = false
    @State private var autoHideTask: Task<Void, Never>? = nil
    @State private var dragStartProgress: Double? = nil
    @State private var didScrubHorizontal: Bool = false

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

                // Central Living Woodcut Plate (Full-Bleed or Gallery-Mounted)
                TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: !shouldTick)) { timeline in
                    let phaseT = shouldTick ? timeline.date.timeIntervalSinceReferenceDate : 0.0

                    if isFullBleedCanvas {
                        TidestonePlateCanvasView(
                            ebbProgress: vm.tidestoneEbbProgress,
                            isNight: theme.isNight,
                            phaseTime: phaseT,
                            wash: washDesc,
                            isPlaying: vm.isResonancePlaying,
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
                                showSignature: !isLandscape || geo.size.height > 360,
                                compactDetail: false
                            )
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
                    DragGesture(minimumDistance: 18)
                        .onChanged { drag in
                            guard abs(drag.translation.width) > abs(drag.translation.height) else { return }
                            if !vm.isTidestoneRulerLocked {
                                if dragStartProgress == nil {
                                    dragStartProgress = vm.tidestoneEbbProgress
                                }
                                didScrubHorizontal = true
                                let base = dragStartProgress ?? vm.tidestoneEbbProgress
                                let delta = Double(drag.translation.width) / Double(max(180, geo.size.width * 0.72))
                                vm.scrubTidestoneRuler(to: max(0.0, min(1.0, base + delta)))
                            }
                        }
                        .onEnded { _ in
                            dragStartProgress = nil
                            if didScrubHorizontal {
                                didScrubHorizontal = false
                                scheduleHUDAutoHide()
                            }
                        }
                )

                // Top Bar (Auto-Hiding in Calm Peripheral Style)
                VStack(spacing: 0) {
                    if isHUDVisible {
                        topControlBar(theme: theme, seaAccent: seaAccent)
                            .padding(.horizontal, 18)
                            .padding(.top, isLandscape ? 12 : 10)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    Spacer(minLength: 12)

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
            vm.updateScreenIdleTimerPolicy()
        }
    }

    // MARK: - Top Control Strip

    private func topControlBar(theme: ChimmoPalette, seaAccent: Color) -> some View {
        let pillBg = theme.cardSurface.opacity(0.90)

        return HStack(spacing: 10) {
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
                .padding(.horizontal, 14)
                .frame(minHeight: ChimmoAffordance.minHitTarget)
                .background(Capsule().fill(pillBg))
                .overlay(Capsule().strokeBorder(theme.divider, lineWidth: 1))
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))

            Spacer(minLength: 8)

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
                    .font(.system(.caption, design: .rounded).weight(.semibold))
                    .foregroundStyle(theme.primaryInk)
                    .padding(.horizontal, 12)
                    .frame(minHeight: ChimmoAffordance.minHitTarget)
                    .background(Capsule().fill(pillBg))
                    .overlay(Capsule().strokeBorder(theme.divider, lineWidth: 1))
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))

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
                .padding(.horizontal, 13)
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
            // Row 1: Mode Switcher + Duration / Cycle Controls + Primary Play/Pause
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
                            .font(.system(.caption2, design: .rounded).weight(.bold))
                            .foregroundStyle(theme.homeAnchor)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 38)
                            .background(Capsule().fill(theme.insetStageSurface))
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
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
                                    .font(.system(.caption2, design: .rounded).weight(.bold))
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
                                .font(.system(.caption2, design: .rounded).weight(.bold))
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
                    .font(.system(.caption2, design: .rounded).weight(.semibold).monospacedDigit())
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
                Text(vm.isResonancePlaying ? vm.activeMasterTitle : String(localized: "ts_tap_hint", defaultValue: "轻点画面唤出控制"))
                    .font(.caption2)
                    .foregroundStyle(theme.secondaryInk)
                    .lineLimit(1)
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
