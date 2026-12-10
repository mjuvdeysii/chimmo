import QuartzCore
import SwiftUI

/// Deterministic museum gallery layout metrics for Full-Screen Quiet Viewing across iPhone & iPad Portrait/Landscape.
public struct TidestoneDeskLayoutMetrics: Sendable, Equatable {
    /// Quiet inactivity window (4.0s) after which top & bottom HUD chrome dissolves into the pure prairie canvas.
    public static let autoHideIntervalSeconds: Double = 4.0

    public let isLandscape: Bool
    public let isRegularPad: Bool
    public let isCompactWidth: Bool
    public let plateMaxWidth: CGFloat
    public let topSpacerMin: CGFloat
    public let bottomSpacerMin: CGFloat
    public let horizontalPadding: CGFloat
    public let dockMaxWidth: CGFloat
    public let showSignature: Bool
    public let isOLEDAmberActive: Bool
    public let resolvedPaletteStyle: TidestonePaletteStyle

    public static func compute(
        viewportSize: CGSize,
        isNight: Bool,
        luminance: Double
    ) -> TidestoneDeskLayoutMetrics {
        let w = max(320, viewportSize.width)
        let h = max(320, viewportSize.height)
        let isLandscape = w > h
        let isRegularPad = min(w, h) >= 700
        let isCompactWidth = w < 395
        let clampedLum = luminance.isFinite ? max(0.15, min(1.0, luminance)) : 1.0
        let oledAmber = isNight && clampedLum <= 0.42
        let style: TidestonePaletteStyle = oledAmber ? .oledAmber : (isNight ? .nightBasalt : .dayPaper)

        let hPad: CGFloat = isRegularPad ? (isLandscape ? 48 : 36) : (isLandscape ? 28 : 16)
        let showSig = !isLandscape || h > 360
        let signatureReserve: CGFloat = showSig ? 44 : 18

        let plateMaxW: CGFloat
        let topMin: CGFloat
        let bottomMin: CGFloat
        if isLandscape {
            let availH = max(140, h - (isRegularPad ? 132 : 84) - signatureReserve)
            plateMaxW = min(w - hPad * 2, availH * 1.44, isRegularPad ? 1040 : 820)
            topMin = isRegularPad ? 22 : 14
            bottomMin = isRegularPad ? 48 : 36
        } else {
            let maxW = min(w - hPad * 2, isRegularPad ? 860 : 540)
            let plateH = maxW / 1.44 + signatureReserve
            let freeV = max(64, h - plateH - 48)
            plateMaxW = maxW
            topMin = max(36, freeV * 0.382)
            bottomMin = max(58, freeV * 0.618)
        }

        let dockMaxW: CGFloat = isRegularPad ? 720 : (isLandscape ? 680 : 580)
        return TidestoneDeskLayoutMetrics(
            isLandscape: isLandscape,
            isRegularPad: isRegularPad,
            isCompactWidth: isCompactWidth,
            plateMaxWidth: plateMaxW,
            topSpacerMin: topMin,
            bottomSpacerMin: bottomMin,
            horizontalPadding: hPad,
            dockMaxWidth: dockMaxW,
            showSignature: showSig,
            isOLEDAmberActive: oledAmber,
            resolvedPaletteStyle: style
        )
    }

    public static func dimmerDetentIndex(for luminance: Double) -> Int {
        let clamped = luminance.isFinite ? max(0.15, min(1.0, luminance)) : 1.0
        return Int((clamped * 10.0).rounded())
    }
}

/// Primary Full-Screen / Desk-Stand Ambient Interaction Surface:
/// Auto-dissolves top & bottom chrome after 4.0s of stillness into pure wind-bent Mint-Celadon prairie sky,
/// while supporting direct horizontal skylight sweeping, 10%-detent vertical optical dimming (15%–100%),
/// true-black OLED Amber bedside mode, unified 40-piece chamber music selection, and one-tap keepsake imprint.
public struct TidestoneFullScreenView: View {
    @ObservedObject public var vm: ResonanceViewModel
    public let palette: ChimmoPalette

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.colorScheme) private var systemScheme

    @State private var isHUDVisible: Bool = true
    @State private var isFullBleedCanvas: Bool = false
    @State private var isFullScreenMusicPickerPresented: Bool = false
    @State private var autoHideTask: Task<Void, Never>? = nil
    @State private var dimmerToastTask: Task<Void, Never>? = nil
    @State private var isShowingDimmerReadout: Bool = false
    @State private var dragAxisLocked: DragAxis? = nil
    @State private var dragStartProgress: Double? = nil
    @State private var dragStartLuminance: Double? = nil
    @State private var lastDimmerDetentIndex: Int = -1

    private enum DragAxis {
        case horizontalTide
        case verticalDimmer
    }

    private var hudSpring: Animation? {
        reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.86, blendDuration: 0.08)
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
            let layout = TidestoneDeskLayoutMetrics.compute(
                viewportSize: geo.size,
                isNight: theme.isNight,
                luminance: vm.fullScreenLuminance
            )

            ZStack {
                (layout.isOLEDAmberActive ? Color.black : theme.ambientViewingBackdrop)
                    .ignoresSafeArea()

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
                            paletteStyle: layout.resolvedPaletteStyle,
                            phaseTime: phaseT,
                            wash: washDesc,
                            isPlaying: vm.isResonancePlaying,
                            compactDetail: false,
                            deckledClip: false,
                            audioEnergy: vm.liveAcousticEnergy
                        )
                        .ignoresSafeArea()
                    } else {
                        VStack(spacing: 0) {
                            Spacer(minLength: layout.topSpacerMin)
                            TidestoneMountedPlateView(
                                ebbProgress: vm.tidestoneEbbProgress,
                                isNight: theme.isNight,
                                paletteStyle: layout.resolvedPaletteStyle,
                                phaseTime: phaseT,
                                wash: washDesc,
                                isPlaying: vm.isResonancePlaying,
                                showSignature: layout.showSignature,
                                compactDetail: false,
                                audioEnergy: vm.liveAcousticEnergy
                            )
                            .offset(x: oledShiftX, y: oledShiftY)
                            .padding(.horizontal, layout.horizontalPadding)
                            .frame(maxWidth: layout.plateMaxWidth + layout.horizontalPadding * 2)
                            Spacer(minLength: layout.bottomSpacerMin)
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
                                    lastDimmerDetentIndex = TidestoneDeskLayoutMetrics.dimmerDetentIndex(for: vm.fullScreenLuminance)
                                }
                                let baseLum = dragStartLuminance ?? vm.fullScreenLuminance
                                let deltaLum = Double(-dy) / Double(max(160, geo.size.height * 0.52))
                                let nextLum = max(0.15, min(1.0, baseLum + deltaLum))
                                vm.setFullScreenLuminance(nextLum)
                                let nextDetent = TidestoneDeskLayoutMetrics.dimmerDetentIndex(for: nextLum)
                                if nextDetent != lastDimmerDetentIndex {
                                    lastDimmerDetentIndex = nextDetent
                                    if vm.hapticsEnabled {
                                        AcousticHapticsEngine.shared.playScrubTick()
                                    }
                                }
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
                            lastDimmerDetentIndex = -1
                            if wasAxis != nil {
                                scheduleHUDAutoHide()
                            }
                        }
                )
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(String(localized: "ts_plate_vo_label", defaultValue: "咩哞山坡草甸天光绘本视窗"))
                .accessibilityValue(
                    TidestoneAccessibilityDescriptor.spatialTideAnnouncement(
                        ebbProgress: vm.tidestoneEbbProgress,
                        exposedStoneCount: vm.currentTidestoneStage.exposedStoneCount,
                        stageHeadline: vm.tidestoneStageHeadline,
                        readingDescription: vm.tidestoneReadingDescription,
                        soundTitle: vm.activeMasterTitle,
                        remainingLabel: vm.tidestoneMode == .whiteNoise ? nil : vm.formattedRemainingMinutesLabel,
                        showRemaining: vm.isShowingRemainingTime,
                        luminancePercent: Int((vm.fullScreenLuminance * 100.0).rounded())
                    )
                )
                .accessibilityHint(String(localized: "ts_fullscreen_plate_vo_hint", defaultValue: "轻点唤出或收起控制栏，上下轻扫调节静观亮度或天光"))
                .accessibilityAdjustableAction { dir in
                    if !vm.isTidestoneRulerLocked {
                        let delta = dir == .increment ? 0.10 : -0.10
                        vm.scrubTidestoneRuler(to: max(0.0, min(1.0, vm.tidestoneEbbProgress + delta)))
                    } else {
                        let delta = dir == .increment ? 0.10 : -0.10
                        vm.setFullScreenLuminance(vm.fullScreenLuminance + delta)
                        flashDimmerReadout()
                    }
                }
                .accessibilityAction(named: String(localized: "ts_vo_action_toggle_hud", defaultValue: "唤出或收起控制栏")) {
                    toggleHUDWithAutoHide()
                }
                .accessibilityAction(named: String(localized: "ts_vo_action_play_pause", defaultValue: "播放或暂停")) {
                    vm.toggleTidestoneSession()
                }
                .accessibilityAction(named: String(localized: "ts_vo_action_dim_down", defaultValue: "调暗静观亮度")) {
                    vm.setFullScreenLuminance(vm.fullScreenLuminance - 0.15)
                    flashDimmerReadout()
                }
                .accessibilityAction(named: String(localized: "ts_vo_action_dim_up", defaultValue: "调亮静观亮度")) {
                    vm.setFullScreenLuminance(vm.fullScreenLuminance + 0.15)
                    flashDimmerReadout()
                }
                .accessibilityAction(named: String(localized: "ts_vo_action_next_wash", defaultValue: "切换下一自然白噪音")) {
                    vm.cycleWashKind()
                }
                .accessibilityAction(named: String(localized: "action_next_track", defaultValue: "下一首")) {
                    vm.cycleMusicTrack(step: 1)
                }
                .accessibilityAction(named: String(localized: "trio_spark_vo", defaultValue: "弹一串轻柔琴声")) {
                    vm.triggerGentleMusicalSpark()
                }

                // Top & Bottom Auto-Dissolving Zen Controls
                VStack(spacing: 0) {
                    if isHUDVisible {
                        topControlBar(theme: theme, seaAccent: seaAccent, isCompactWidth: layout.isCompactWidth)
                            .padding(.horizontal, layout.isCompactWidth ? 14 : 20)
                            .padding(.top, layout.isLandscape ? 12 : 10)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    if isShowingDimmerReadout {
                        dimmerReadoutPill(theme: theme, isOLEDAmber: layout.isOLEDAmberActive)
                            .padding(.top, 10)
                            .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    } else if dragAxisLocked == .horizontalTide && !vm.isTidestoneRulerLocked {
                        scrubStagePill(theme: theme, seaAccent: seaAccent)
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
                        floatingBottomControlDock(
                            theme: theme,
                            seaAccent: seaAccent,
                            dockMaxWidth: layout.dockMaxWidth
                        )
                        .padding(.horizontal, layout.isLandscape ? 24 : 16)
                        .padding(.bottom, 10)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }

                    peripheralAmbientFooter(theme: theme, seaAccent: seaAccent)
                        .padding(.horizontal, 22)
                        .padding(.bottom, layout.isLandscape ? 10 : 14)
                }

                if vm.fullScreenLuminance < 0.995 {
                    Color.black
                        .opacity(max(0.0, min(0.85, 1.0 - vm.fullScreenLuminance)))
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                }

                keyboardShortcutBridge
            }
        }
        .sheet(isPresented: $isFullScreenMusicPickerPresented) {
            ChamberMusicPickerSheet(vm: vm, palette: theme)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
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
                withAnimation(hudSpring) {
                    isFullBleedCanvas.toggle()
                }
            }
            .keyboardShortcut("f", modifiers: [])

            Button("") {
                vm.setFullScreenLuminance(vm.fullScreenLuminance + 0.10)
                flashDimmerReadout()
            }
            .keyboardShortcut(.upArrow, modifiers: [])

            Button("") {
                vm.setFullScreenLuminance(vm.fullScreenLuminance - 0.10)
                flashDimmerReadout()
            }
            .keyboardShortcut(.downArrow, modifiers: [])
        }
        .frame(width: 0, height: 0)
        .opacity(0)
        .accessibilityHidden(true)
    }

    private func dimmerReadoutPill(theme: ChimmoPalette, isOLEDAmber: Bool) -> some View {
        let pct = Int64((vm.fullScreenLuminance * 100.0).rounded())
        let norm = max(0.0, min(1.0, (vm.fullScreenLuminance - 0.15) / 0.85))
        return HStack(spacing: 8) {
            Image(systemName: vm.fullScreenLuminance < 0.55 ? "sun.min.fill" : "sun.max.fill")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(isOLEDAmber ? Color(.sRGB, red: 228 / 255.0, green: 184 / 255.0, blue: 116 / 255.0, opacity: 1.0) : theme.nightLampGold)

            Text(String(format: String(localized: "ts_dimmer_pct_fmt", defaultValue: "静观亮度 %lld%%"), pct))
                .font(.system(.caption2, design: .serif).weight(.semibold).monospacedDigit())
                .foregroundStyle(theme.primaryInk)

            Canvas { ctx, size in
                let tickCount = 12
                let activeTicks = Int((norm * Double(tickCount)).rounded())
                for i in 0..<tickCount {
                    let x = CGFloat(i) / CGFloat(tickCount - 1) * (size.width - 2) + 1
                    let lit = i < max(1, activeTicks)
                    let h: CGFloat = i.isMultiple(of: 3) ? size.height : size.height * 0.62
                    var p = Path()
                    p.move(to: CGPoint(x: x, y: (size.height - h) * 0.5))
                    p.addLine(to: CGPoint(x: x, y: (size.height + h) * 0.5))
                    ctx.stroke(
                        p,
                        with: .color(lit ? theme.celadonAccent : theme.secondaryInk.opacity(0.30)),
                        style: StrokeStyle(lineWidth: lit ? 1.8 : 1.1, lineCap: .round)
                    )
                }
            }
            .frame(width: 54, height: 10)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 7)
        .background(Capsule().fill(theme.cardSurface.opacity(0.92)))
        .allowsHitTesting(false)
    }

    private func scrubStagePill(theme: ChimmoPalette, seaAccent: Color) -> some View {
        HStack(spacing: 7) {
            TidestoneThreeStonesGlyph(
                exposedCount: vm.currentTidestoneStage.exposedStoneCount,
                accent: seaAccent,
                submergedColor: theme.divider
            )
            .frame(width: 20, height: 14)
            Text("\(vm.tidestoneStageHeadline) · \(vm.currentTidestoneStage.compactReading)")
                .font(.system(.caption2, design: .serif).weight(.semibold))
                .foregroundStyle(theme.primaryInk)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 7)
        .background(Capsule().fill(theme.cardSurface.opacity(0.92)))
        .allowsHitTesting(false)
    }

    private func undoResetPill(theme: ChimmoPalette, seaAccent: Color) -> some View {
        HStack(spacing: 10) {
            Text(String(localized: "ts_undo_reset_msg", defaultValue: "已回到初晴晨光"))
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
        .background(Capsule().fill(theme.cardSurface.opacity(0.92)))
    }

    // MARK: - Minimalist Translucent Top Strip

    private func topControlBar(theme: ChimmoPalette, seaAccent: Color, isCompactWidth: Bool) -> some View {
        let increased = (contrast == .increased)
        let pillBg = theme.cardSurface.opacity(reduceTransparency || increased ? 0.96 : 0.80)
        let pillStroke = increased ? theme.primaryInk.opacity(0.45) : seaAccent.opacity(0.18)
        let stackedAX = TidestoneAccessibilityDescriptor.usesStackedAccessibilityLayout(for: type)

        let exitBtn = Button {
            dismiss()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(theme.primaryInk)
                Text(String(localized: "ts_ambient_exit", defaultValue: "返回操作"))
                    .font(.system(.caption, design: .serif).weight(.semibold))
                    .tracking(0.25)
                    .foregroundStyle(theme.primaryInk)
                    .lineLimit(1)
            }
            .padding(.horizontal, 13)
            .frame(minHeight: 40)
            .background(Capsule().fill(pillBg))
            .overlay(Capsule().strokeBorder(pillStroke, lineWidth: increased ? 1.2 : 0.7))
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))

        let frameBtn = Button {
            withAnimation(hudSpring) {
                isFullBleedCanvas.toggle()
            }
            scheduleHUDAutoHide()
        } label: {
            Image(systemName: isFullBleedCanvas ? "rectangle.inset.filled" : "arrow.up.left.and.arrow.down.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(theme.primaryInk)
                .frame(width: 40, height: 40)
                .background(Circle().fill(pillBg))
                .overlay(Circle().strokeBorder(pillStroke, lineWidth: increased ? 1.2 : 0.7))
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
        .accessibilityLabel(isFullBleedCanvas
                            ? String(localized: "ts_frame_mounted", defaultValue: "绘本视窗")
                            : String(localized: "ts_frame_bleed", defaultValue: "无界满屏"))

        let dimmerBtn = Button {
            vm.cycleFullScreenLuminancePreset()
            flashDimmerReadout()
            scheduleHUDAutoHide()
        } label: {
            Image(systemName: vm.fullScreenLuminance < 0.75 ? "sun.min.fill" : "sun.min")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(vm.fullScreenLuminance < 0.75 ? theme.nightLampGold : theme.primaryInk)
                .frame(width: 40, height: 40)
                .background(Circle().fill(pillBg))
                .overlay(Circle().strokeBorder(pillStroke, lineWidth: increased ? 1.2 : 0.7))
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
        .accessibilityLabel(String(localized: "ts_dimmer_vo", defaultValue: "切换满屏静观光学亮度（亦可上下轻滑画面无级调暗）"))

        let themeBtn = Button {
            vm.appearanceMode = theme.isNight ? .day : .night
            scheduleHUDAutoHide()
        } label: {
            Image(systemName: theme.isNight ? "sun.max.fill" : "moon.stars.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(theme.isNight ? theme.nightLampGold : theme.primaryInk)
                .frame(width: 40, height: 40)
                .background(Circle().fill(pillBg))
                .overlay(Circle().strokeBorder(pillStroke, lineWidth: increased ? 1.2 : 0.7))
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
        .accessibilityLabel(String(localized: "atelier_theme_label", defaultValue: "昼夜外观主题"))

        let imprintBtn = Button {
            dismiss()
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 250_000_000)
                vm.isCardSharePresented = true
            }
        } label: {
            ChimmoCraftMark(.cardSeal, color: seaAccent)
                .frame(width: 17, height: 17)
                .frame(width: 40, height: 40)
                .background(Circle().fill(pillBg))
                .overlay(Circle().strokeBorder(pillStroke, lineWidth: increased ? 1.2 : 0.7))
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
        .accessibilityLabel(String(localized: "ts_imprint_now", defaultValue: "留影"))

        return Group {
            if stackedAX {
                ChimmoFlowRow(spacing: 8, lineSpacing: 8) {
                    exitBtn
                    frameBtn
                    dimmerBtn
                    themeBtn
                    imprintBtn
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: isCompactWidth ? 6 : 8) {
                    exitBtn
                    Spacer(minLength: 4)
                    frameBtn
                    dimmerBtn
                    themeBtn
                    imprintBtn
                }
            }
        }
    }

    // MARK: - Airy Translucent Mint-Celadon Bottom Control Dock

    private func floatingBottomControlDock(theme: ChimmoPalette, seaAccent: Color, dockMaxWidth: CGFloat) -> some View {
        let increased = (contrast == .increased)
        let stackedAX = TidestoneAccessibilityDescriptor.usesStackedAccessibilityLayout(for: type)
        let dockBg = theme.cardSurface.opacity(reduceTransparency || increased ? 0.98 : 0.86)

        let row1Items = Group {
            ForEach(TidestoneMode.allCases) { mode in
                let active = (vm.tidestoneMode == mode)
                Button {
                    vm.selectTidestoneMode(mode, autoStart: vm.isResonancePlaying || vm.tidestonePhase.isRunning)
                    scheduleHUDAutoHide()
                } label: {
                    Text(mode.title)
                        .font(.system(.caption, design: .serif).weight(active ? .bold : .medium))
                        .tracking(0.2)
                        .foregroundStyle(active ? theme.contrastInkOnAccent : theme.primaryInk)
                        .padding(.horizontal, 11)
                        .frame(minHeight: 36)
                        .background(
                            Capsule()
                                .fill(active ? seaAccent : Color.clear)
                        )
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                .accessibilityAddTraits(active ? .isSelected : [])
            }

            if !stackedAX {
                Spacer(minLength: 4)
            }

            if vm.tidestoneMode == .focus {
                Menu {
                    ForEach([10, 25, 45, 60], id: \.self) { mins in
                        Button {
                            vm.setFocusDuration(minutes: mins)
                            vm.startTidestoneSession()
                            scheduleHUDAutoHide()
                        } label: {
                            Text(String(format: String(localized: "ts_focus_mins_opt_fmt", defaultValue: "%lld 分钟专注"), Int64(mins)))
                        }
                    }
                } label: {
                    Text("\(vm.tidestoneFocusMinutes)m")
                        .font(.system(.caption, design: .serif).weight(.semibold).monospacedDigit())
                        .foregroundStyle(theme.secondaryInk)
                        .padding(.horizontal, 10)
                        .frame(minHeight: 36)
                }
            } else if vm.tidestoneMode == .pomodoro {
                Button {
                    vm.advanceTidestonePhase()
                    scheduleHUDAutoHide()
                } label: {
                    Text(String(format: String(localized: "ts_pomo_cycle_short_fmt", defaultValue: "第%lld节 · 跳段"), Int64(vm.pomodoroCycleIndex)))
                        .font(.system(.caption2, design: .serif).weight(.semibold))
                        .foregroundStyle(seaAccent)
                        .padding(.horizontal, 9)
                        .frame(minHeight: 36)
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
            }

            if vm.tidestoneMode != .whiteNoise && (vm.tidestonePhase.isPaused || vm.tidestonePhase == .completedStrand) {
                Button {
                    vm.resetTidestoneToFullTide()
                    scheduleHUDAutoHide()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(theme.secondaryInk)
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                .accessibilityLabel(String(localized: "ts_reset_tide_vo", defaultValue: "重置回初晴晨光"))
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
                            ? String(localized: "ts_start_wn", defaultValue: "听风")
                            : String(localized: "ts_start_ebb", defaultValue: "专注")))
                        .font(.system(.caption, design: .serif).weight(.bold))
                        .tracking(0.25)
                }
                .foregroundStyle(theme.contrastInkOnAccent)
                .padding(.horizontal, 16)
                .frame(minHeight: 38)
                .background(Capsule().fill(seaAccent))
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
        }

        return VStack(spacing: 10) {
            if stackedAX {
                ChimmoFlowRow(spacing: 8, lineSpacing: 8) { row1Items }
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: 6) { row1Items }
            }

            Rectangle()
                .fill(theme.divider.opacity(0.45))
                .frame(height: 0.5)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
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
                                    .font(.system(.caption2, design: .serif).weight(selected ? .bold : .regular))
                                    .tracking(0.2)
                            }
                            .foregroundStyle(selected ? seaAccent : theme.secondaryInk)
                            .frame(minHeight: 32)
                        }
                        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.6))
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }

                    let musicOn = vm.musicLevel > 0.02
                    HStack(spacing: 5) {
                        Button {
                            isFullScreenMusicPickerPresented = true
                            scheduleHUDAutoHide()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: vm.currentAmbientSpecimen.preferredVoice?.iconName ?? "music.note")
                                    .font(.caption2.weight(.bold))
                                Text(musicOn ? vm.currentAmbientSpecimen.shortDisplayTitle : String(localized: "field_music_pill_off", defaultValue: "选配轻音乐"))
                                    .font(.system(.caption2, design: .serif).weight(musicOn ? .bold : .regular))
                                    .tracking(0.2)
                            }
                            .foregroundStyle(musicOn ? seaAccent : theme.secondaryInk)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 30)
                            .background(Capsule().fill(musicOn ? theme.mintMist.opacity(theme.isNight ? 0.55 : 0.70) : theme.insetStageSurface.opacity(0.75)))
                        }
                        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.6))
                        .accessibilityLabel(String(localized: "field_music_picker_vo", defaultValue: "打开 40 首完整室内乐选曲抽屉"))

                        if musicOn {
                            Button {
                                vm.cycleMusicTrack(step: 1)
                                scheduleHUDAutoHide()
                            } label: {
                                Image(systemName: "forward.end.fill")
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundStyle(seaAccent)
                                    .frame(width: 30, height: 30)
                                    .background(Circle().fill(theme.mintMist.opacity(theme.isNight ? 0.50 : 0.68)))
                            }
                            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.6))
                            .accessibilityLabel(String(localized: "action_next_track", defaultValue: "下一首"))
                        }
                    }
                }
                .padding(.horizontal, 4)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(maxWidth: dockMaxWidth)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(dockBg)
                .shadow(color: Color.black.opacity(theme.isNight ? 0.34 : 0.08), radius: 14, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(increased ? theme.primaryInk.opacity(0.45) : seaAccent.opacity(0.20), lineWidth: increased ? 1.2 : 0.8)
        )
    }

    // MARK: - Whisper-Quiet Peripheral Footer

    private func peripheralAmbientFooter(theme: ChimmoPalette, seaAccent: Color) -> some View {
        let stackedAX = TidestoneAccessibilityDescriptor.usesStackedAccessibilityLayout(for: type)

        let statusCluster = HStack(spacing: 7) {
            TidestoneThreeStonesGlyph(
                exposedCount: vm.currentTidestoneStage.exposedStoneCount,
                accent: seaAccent,
                submergedColor: theme.divider
            )
            .frame(width: 20, height: 14)

            Text(vm.tidestoneStageHeadline)
                .font(.system(.caption, design: .serif).weight(.semibold))
                .tracking(0.35)
                .foregroundStyle(theme.primaryInk)

            if vm.tidestoneMode == .pomodoro {
                Text(String(format: String(localized: "ts_pomo_badge_fmt", defaultValue: "第 %lld/%lld 节"), Int64(vm.pomodoroCycleIndex), Int64(vm.totalPomodoroCycles)))
                    .font(.system(.caption2, design: .serif).weight(.medium).monospacedDigit())
                    .foregroundStyle(seaAccent)
            }
        }

        let trailingSlot = Group {
            if vm.tidestoneMode != .whiteNoise {
                Button {
                    vm.toggleRevealRemainingTime()
                    scheduleHUDAutoHide()
                } label: {
                    HStack(spacing: 4) {
                        ChimmoCraftMark(.sleepTimer, color: vm.isShowingRemainingTime ? seaAccent : theme.secondaryInk)
                            .frame(width: 12, height: 12)
                        Text(vm.isShowingRemainingTime
                             ? vm.formattedRemainingMinutesLabel
                             : String(localized: "ts_reveal_time", defaultValue: "看余时"))
                            .font(.system(.caption, design: .serif).weight(.medium).monospacedDigit())
                            .foregroundStyle(vm.isShowingRemainingTime ? seaAccent : theme.secondaryInk)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .frame(minHeight: 34)
                    .contentShape(Rectangle())
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.6))
            } else if isHUDVisible {
                Text(vm.isResonancePlaying ? vm.activeMasterTitle : String(localized: "ts_tap_hint", defaultValue: "轻点唤出控制 · 上下滑调暗"))
                    .font(.system(.caption2, design: .serif))
                    .foregroundStyle(theme.secondaryInk)
                    .lineLimit(stackedAX ? 2 : 1)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }

        return Group {
            if stackedAX {
                VStack(alignment: .leading, spacing: 6) {
                    statusCluster
                    trailingSlot
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: 10) {
                    statusCluster
                    Spacer(minLength: 8)
                    trailingSlot
                }
            }
        }
        .opacity(isHUDVisible ? 0.92 : 0.42)
        .animation(hudSpring, value: isHUDVisible)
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
        withAnimation(hudSpring) {
            isHUDVisible.toggle()
        }
        if isHUDVisible {
            scheduleHUDAutoHide()
        }
    }

    private func scheduleHUDAutoHide() {
        autoHideTask?.cancel()
        let nanos = UInt64(TidestoneDeskLayoutMetrics.autoHideIntervalSeconds * 1_000_000_000)
        autoHideTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: nanos)
            guard !Task.isCancelled else { return }
            withAnimation(hudSpring) {
                isHUDVisible = false
            }
        }
    }
}
