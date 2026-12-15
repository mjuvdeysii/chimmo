import QuartzCore
import SwiftUI
#if os(iOS)
import UIKit
#endif

/// Primary `咩哞 · Mie & Mou` Music-Player & Prairie Skylight Sanctuary:
/// Benchmarked to Apple Music x Alto's Odyssey x (Not Boring) Weather x Things 3 —
/// Mint-Celadon porcelain negative space, live 3D Metal prairie artwork,
/// emotional Dual-Voice typography (poetic serif track titles + pillowy rounded tactile controls),
/// isolated 1Hz track scrubber, sculpted 2.5D porcelain play/pause dome, and unified nature soundscape dock.
public struct ResonanceFieldView: View {
    @ObservedObject public var vm: ResonanceViewModel
    public let palette: ChimmoPalette

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    @State private var isTunerSheetPresented: Bool = false
    @State private var isTimerSheetPresented: Bool = false
    @State private var isLinerNotesPresented: Bool = false
    @State private var customMinutesDraft: Int = 35
    @State private var canvasDragStartProgress: Double? = nil
    @State private var lastCanvasStageMilestone: Int = -1
    @Namespace private var weatherDockNamespace

    private let showStars: (() -> Void)?
    @State private var intentPresented = false

    public init(vm: ResonanceViewModel, palette: ChimmoPalette, showStars: (() -> Void)? = nil) {
        self.showStars = showStars
        self.vm = vm
        self.palette = palette
    }

    private var seaAccent: Color {
        palette.celadonAccent
    }

    private var activeWeatherAccent: Color {
        palette.weatherAccent(for: vm.washKind)
    }

    private var bandAccent: Color {
        vm.selectedBand.accentColor(isNight: palette.isNight)
    }

    private var isForegroundUnoccluded: Bool {
        scenePhase == .active
            && vm.selectedTab == .field
            && !vm.isTidestoneFullScreenPresented
            && !vm.isNightLampPresented
            && !vm.isHumSheetPresented
            && !vm.isCardSharePresented
            && !vm.isTidestoneGuidePresented
            && !vm.isMusicPickerPresented
            && !intentPresented
            && !isTunerSheetPresented
            && !isTimerSheetPresented
            && !isLinerNotesPresented
    }

    private var shouldAnimatePlate: Bool {
        !reduceMotion && isForegroundUnoccluded && (vm.isAnyAudioPlaying || vm.tidestonePhase.isRunning)
    }

    private var washDesc: TidestoneWashDescriptor {
        vm.currentTidestoneWashDescriptor
    }

    public var body: some View {
        ZStack {
            AmbientPaperBackdrop(
                palette: palette,
                tint: activeWeatherAccent,
                bandAccent: seaAccent,
                weatherWash: vm.washKind
            )

            if verticalSizeClass == .compact && !type.isAccessibilitySize {
                // The meadow and its transport share one horizontal spread on a rotated phone.
                GeometryReader { box in
                    HStack(spacing: 22) {
                        VStack(spacing: 8) {
                            zenHeaderBar
                            prairieArtworkSection
                            Spacer(minLength: 0)
                        }
                        .frame(width: min(box.size.width * 0.44, max(228, (box.size.height - 58) * 1.26)))
                        ScrollView(showsIndicators: false) {
                            VStack(spacing: 12) {
                                nowPlayingTrackHeaderRow
                                scrubberOrSkylightSection
                                musicTransportRow
                                if vm.canUndoTidestoneReset { undoResetBanner }
                                tactileWeatherKeycapStrip
                            }
                            .frame(minHeight: max(0, box.size.height - 18))
                        }
                        .scrollBounceBehavior(.basedOnSize)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                }
            } else if type.isAccessibilitySize {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        zenHeaderBar
                        prairieArtworkSection
                        nowPlayingTrackHeaderRow
                        scrubberOrSkylightSection
                        musicTransportRow
                        if vm.canUndoTidestoneReset {
                            undoResetBanner
                        }
                        tactileWeatherKeycapStrip
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 28)
                }
            } else {
                VStack(spacing: 0) {
                    zenHeaderBar
                        .padding(.top, 4)

                    Spacer(minLength: 6)

                    prairieArtworkSection

                    Spacer(minLength: 10)

                    nowPlayingTrackHeaderRow

                    Spacer(minLength: 6)

                    scrubberOrSkylightSection

                    Spacer(minLength: 8)

                    musicTransportRow

                    Spacer(minLength: 10)

                    if vm.canUndoTidestoneReset {
                        undoResetBanner
                            .padding(.bottom, 8)
                    }

                    tactileWeatherKeycapStrip
                        .padding(.bottom, 10)
                }
                .padding(.horizontal, 20)
            }
        }
        .sheet(isPresented: $intentPresented) {
            OnboardingIntentSheet(vm: vm, palette: palette)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $isTunerSheetPresented) {
            acousticLayerTunerSheet
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $isTimerSheetPresented) {
            focusAndTimerSheet
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $isLinerNotesPresented) {
            trackProgramNotesSheet
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $vm.isCustomDurationSheetPresented) {
            customDurationSheet
                .presentationDetents([.height(280)])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: - 1. Whisper-Quiet Minimal Top Bar (Brand Crest + Timer + Sanctuary More Menu)

    private var zenHeaderBar: some View {
        let timerBadge = vm.activeTimerBadgeText
        let hasActiveTimer = (timerBadge != nil)
        let dark = palette.isNight
        let increased = (contrast == .increased)

        return HStack(alignment: .center, spacing: 6) {
            HStack(spacing: 8) {
                TidestoneBrandCrestView(isNight: dark, size: 24)

                Text(String(localized: "ts_brand_short", defaultValue: "咩哞"))
                    .font(ChimmoTypography.poeticFixed(size: 20, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(palette.primaryInk)
                    .lineLimit(1)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 8)

            if let showStars, StarRenderer.shared != nil {
                Button(action: showStars) {
                    Label(String(localized: "loom_title", defaultValue: "星弦"), systemImage: "sparkles")
                        .labelStyle(.titleAndIcon)
                        .font(.system(size: 14, weight: .medium, design: .serif))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(minWidth: 44, minHeight: 44)
                        .foregroundStyle(seaAccent)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            // 1. Quiet Circular Timer -> Expands into Slim Celadon Capsule when Active
            Button {
                isTimerSheetPresented = true
            } label: {
                HStack(spacing: hasActiveTimer ? 5 : 0) {
                    ChimmoCraftMark(
                        .sleepTimer,
                        color: hasActiveTimer ? palette.contrastInkOnAccent : palette.primaryInk.opacity(0.76),
                        secondaryColor: hasActiveTimer ? palette.contrastInkOnAccent.opacity(0.55) : seaAccent.opacity(0.45)
                    )
                    .frame(width: hasActiveTimer ? 12.5 : 15, height: hasActiveTimer ? 12.5 : 15)

                    if let timerBadge {
                        Text(timerBadge)
                            .font(ChimmoTypography.metricFixed(size: 12, weight: .bold))
                            .foregroundStyle(palette.contrastInkOnAccent)
                            .lineLimit(1)
                            .transition(.opacity.combined(with: .scale(scale: 0.92)))
                    }
                }
                .padding(.horizontal, hasActiveTimer ? 11 : 0)
                .frame(minWidth: 36, minHeight: 36)
                .frame(height: 36)
                .background {
                    if hasActiveTimer {
                        Capsule()
                            .fill(seaAccent)
                            .overlay {
                                if !reduceTransparency {
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                stops: [
                                                    .init(color: Color.white.opacity(dark ? 0.24 : 0.20), location: 0.0),
                                                    .init(color: Color.clear, location: 0.55)
                                                ],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                }
                            }
                            .overlay(
                                Capsule()
                                    .strokeBorder(
                                        increased ? palette.primaryInk : Color.white.opacity(dark ? 0.24 : 0.26),
                                        lineWidth: increased ? 1.5 : 0.75
                                    )
                            )
                            .shadow(color: seaAccent.opacity(dark ? 0.34 : 0.24), radius: 6, y: 2.5)
                    } else {
                        whisperGlassCircleSurface
                    }
                }
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
            .frame(minWidth: ChimmoAffordance.minHitTarget, minHeight: ChimmoAffordance.minHitTarget)
            .contentShape(Rectangle())
            .animation(reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.82), value: hasActiveTimer)
            .accessibilityLabel(
                timerBadge.map {
                    String(format: String(localized: "player_timer_active_fmt", defaultValue: "定时 %@"), $0)
                } ?? String(localized: "player_timer_sheet_title", defaultValue: "定时与专注天光")
            )
            .accessibilityAddTraits(hasActiveTimer ? .isSelected : [])

            // 2. Sanctuary More Menu (`•••`)
            Menu {
                Button { intentPresented = true } label: {
                    Label(String(localized: "loom_intents", defaultValue: "选择聆听场景"), systemImage: "wand.and.stars")
                }
                if vm.isMusicLayerActive {
                    Button {
                        isLinerNotesPresented = true
                    } label: {
                        Label(
                            String(localized: "player_liner_note_title", defaultValue: "曲目赏析"),
                            systemImage: "text.quote"
                        )
                    }
                }

                Button {
                    isTunerSheetPresented = true
                } label: {
                    Label(
                        String(localized: "ts_mixer_summary_title", defaultValue: "声景层次细调"),
                        systemImage: "slider.horizontal.3"
                    )
                }

                Button {
                    vm.isTidestoneFullScreenPresented = true
                } label: {
                    Label(
                        String(localized: "ts_fullscreen_btn_short", defaultValue: "满屏"),
                        systemImage: "arrow.up.left.and.arrow.down.right"
                    )
                }

                Button {
                    vm.isNightLampPresented = true
                } label: {
                    Label(
                        String(localized: "player_night_lamp_menu", defaultValue: "夜间暗屏"),
                        systemImage: "moon.stars"
                    )
                }

                Button {
                    vm.isCardSharePresented = true
                } label: {
                    Label(
                        String(localized: "ts_imprint_now", defaultValue: "留影"),
                        systemImage: "seal"
                    )
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(palette.primaryInk.opacity(0.84))
                    .frame(width: 36, height: 36)
                    .background(whisperGlassCircleSurface)
                    .frame(minWidth: ChimmoAffordance.minHitTarget, minHeight: ChimmoAffordance.minHitTarget)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(String(localized: "player_more_menu_vo", defaultValue: "更多静观工具"))
        }
    }

    @ViewBuilder
    private var whisperGlassCircleSurface: some View {
        let dark = palette.isNight
        let increased = (contrast == .increased)
        if reduceTransparency || increased {
            Circle()
                .fill(palette.cardSurface.opacity(0.95))
                .overlay(
                    Circle()
                        .strokeBorder(
                            increased ? palette.primaryInk.opacity(0.60) : palette.divider,
                            lineWidth: increased ? 1.4 : 0.85
                        )
                )
        } else {
            Circle()
                .fill(.ultraThinMaterial)
                .overlay(
                    Circle()
                        .fill(palette.cardSurface.opacity(dark ? 0.34 : 0.48))
                )
                .overlay(
                    Circle()
                        .strokeBorder(
                            Color.white.opacity(dark ? 0.14 : 0.72),
                            lineWidth: 0.7
                        )
                )
        }
    }

    // MARK: - 2. Frameless-Feel Museum Centerpiece 3D Metal Prairie Artwork

    private var prairieArtworkSection: some View {
        GeometryReader { proxy in
            let canvasWidth = max(180, proxy.size.width)

            ZStack(alignment: .topTrailing) {
                prairieApertureWindow

                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.isNight ? Color.white.opacity(0.42) : palette.primaryInk.opacity(0.42))
                    .shadow(
                        color: palette.isNight ? Color.black.opacity(0.40) : Color.white.opacity(0.55),
                        radius: 2.5,
                        x: 0,
                        y: 1
                    )
                    .padding(12)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                vm.isTidestoneFullScreenPresented = true
            }
            .onLongPressGesture(minimumDuration: 0.55) {
                vm.triggerGentleMusicalSpark()
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 16)
                    .onChanged { drag in
                        guard !vm.isTidestoneRulerLocked else { return }
                        guard abs(drag.translation.width) > abs(drag.translation.height) else { return }
                        if canvasDragStartProgress == nil {
                            canvasDragStartProgress = vm.tidestoneEbbProgress
                            lastCanvasStageMilestone = vm.currentTidestoneStage.exposedStoneCount
                        }
                        let start = canvasDragStartProgress ?? vm.tidestoneEbbProgress
                        let delta = Double(drag.translation.width / (canvasWidth * 0.82))
                        let next = max(0.0, min(1.0, start + delta))
                        vm.scrubTidestoneRuler(to: next)
                        let milestone = TidestoneStage.from(ebbProgress: next).exposedStoneCount
                        if milestone != lastCanvasStageMilestone {
                            lastCanvasStageMilestone = milestone
                            if vm.hapticsEnabled {
                                AcousticHapticsEngine.shared.playScrubTick()
                            }
                        }
                    }
                    .onEnded { _ in
                        canvasDragStartProgress = nil
                        lastCanvasStageMilestone = -1
                    }
            )
        }
        .aspectRatio(1.26, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "ts_plate_vo_label", defaultValue: "咩哞山坡草甸天光绘本视窗"))
        .accessibilityValue(
            TidestoneAccessibilityDescriptor.spatialTideAnnouncement(
                ebbProgress: vm.tidestoneEbbProgress,
                exposedStoneCount: vm.currentTidestoneStage.exposedStoneCount,
                stageHeadline: vm.tidestoneStageHeadline,
                readingDescription: vm.tidestoneReadingDescription,
                soundTitle: vm.activeMasterTitle,
                remainingLabel: vm.isTimedFocusActive ? vm.formattedRemainingMinutesLabel : nil,
                showRemaining: vm.isShowingRemainingTime
            )
        )
        .accessibilityHint(String(localized: "ts_plate_vo_hint", defaultValue: "左右轻拂拨动天光，轻点进入满屏静观模式，长按弹奏一缕轻柔琴声"))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction {
            vm.isTidestoneFullScreenPresented = true
        }
        .accessibilityAction(named: String(localized: "trio_spark_vo", defaultValue: "弹一串轻柔琴声")) {
            vm.triggerGentleMusicalSpark()
        }
        .accessibilityAction(named: String(localized: "ts_vo_action_next_wash", defaultValue: "切换下一自然白噪音")) {
            vm.cycleWashKind()
        }
        .accessibilityAction(named: String(localized: "ts_reveal_time", defaultValue: "看余时")) {
            if vm.tidestoneMode != .whiteNoise {
                vm.toggleRevealRemainingTime()
            }
        }
        .accessibilityAction(named: String(localized: "ts_vo_action_next_milestone", defaultValue: "跳至下一天光阶段")) {
            guard !vm.isTidestoneRulerLocked else { return }
            let next = TidestoneAccessibilityDescriptor.nextMilestoneProgress(from: vm.tidestoneEbbProgress, forward: true)
            vm.scrubTidestoneRuler(to: next)
        }
        .accessibilityAction(named: String(localized: "ts_vo_action_prev_milestone", defaultValue: "回到上一天光阶段")) {
            guard !vm.isTidestoneRulerLocked else { return }
            let prev = TidestoneAccessibilityDescriptor.nextMilestoneProgress(from: vm.tidestoneEbbProgress, forward: false)
            vm.scrubTidestoneRuler(to: prev)
        }
    }

    private var prairieApertureWindow: some View {
        let highClarity = reduceTransparency || contrast == .increased
        let dark = palette.isNight
        let apertureShape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        let lowerRimBase = dark ? palette.celadonAccent : Color(hex: 0x216E61)

        return MeadowHeroCanvasView(
            ebbProgress: vm.tidestoneEbbProgress,
            isNight: dark,
            phaseTime: 0.0,
            wash: washDesc,
            isPlaying: vm.isAnyAudioPlaying,
            isAnimating: shouldAnimatePlate,
            compactDetail: false,
            deckledClip: true,
            audioEnergy: 0.0,
            audioEnergyProvider: { [weak vm] in vm?.currentAudioEnergySnapshot() ?? 0.0 }
        )
        .allowsHitTesting(false)
        .overlay {
            apertureShape
                .strokeBorder(
                    LinearGradient(
                        stops: [
                            .init(color: Color.white.opacity(dark ? 0.22 : 0.84), location: 0.0),
                            .init(color: activeWeatherAccent.opacity(dark ? 0.18 : 0.14), location: 0.54),
                            .init(color: lowerRimBase.opacity(dark ? 0.20 : 0.16), location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: highClarity ? 1.4 : 0.85
                )
                .allowsHitTesting(false)
        }
        .shadow(
            color: palette.elevationShadow(dayOpacity: 0.08, nightOpacity: 0.40),
            radius: 5,
            x: 0,
            y: 2.5
        )
        .shadow(
            color: activeWeatherAccent.opacity(dark ? 0.28 : 0.17),
            radius: 26,
            x: 0,
            y: 12
        )
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.36), value: vm.washKind)
    }

    // MARK: - 3. Serene Editorial Track Header Row (Title + Metadata | Borderless Heart & Mixer)

    private var nowPlayingTrackHeaderRow: some View {
        let track = vm.activeTrackDocument
        let musicOn = vm.isMusicLayerActive
        let voiceLabel = track.preferredVoice?.label ?? String(localized: "voice_piano", defaultValue: "毛毡钢琴")
        let titleText: String = musicOn
            ? track.title
            : "\(vm.washKind.title) · \(washDesc.poeticMoodTag)"
        let subtitleText: String = {
            if musicOn {
                let base = "\(voiceLabel) · \(track.composerBadgeLabel)"
                return vm.noiseLevel > 0.02 ? "\(base) · \(vm.washKind.title)" : base
            }
            return vm.tidestoneReadingDescription
        }()
        let hasCustomMix = (vm.effectiveWaveLevel > 0.02 || vm.matchedHumHz != nil)

        let trackIdentityButton = Button {
            vm.isMusicPickerPresented = true
        } label: {
            VStack(alignment: .leading, spacing: 3.5) {
                Text(titleText)
                    .font(ChimmoTypography.poeticFixed(size: 20, weight: .bold))
                    .tracking(0.35)
                    .foregroundStyle(palette.primaryInk)
                    .lineLimit(type.isAccessibilitySize ? 2 : 1)
                    .minimumScaleFactor(0.84)
                    .multilineTextAlignment(.leading)

                Text(subtitleText)
                    .font(ChimmoTypography.controlFixed(size: 12.5, weight: .medium))
                    .foregroundStyle(palette.secondaryInk.opacity(0.86))
                    .lineLimit(type.isAccessibilitySize ? 2 : 1)
                    .minimumScaleFactor(0.85)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(minHeight: ChimmoAffordance.minHitTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.6))
        .contextMenu {
            if musicOn {
                Button {
                    isLinerNotesPresented = true
                } label: {
                    Label(
                        String(localized: "player_liner_note_title", defaultValue: "曲目赏析"),
                        systemImage: "text.quote"
                    )
                }
            }
            Button {
                vm.isMusicPickerPresented = true
            } label: {
                Label(
                    String(localized: "player_queue_vo", defaultValue: "打开播放列表与 40 首完整室内乐"),
                    systemImage: "list.bullet"
                )
            }
        }
        .accessibilityLabel(String(localized: "player_queue_vo", defaultValue: "打开播放列表与 40 首完整室内乐"))
        .accessibilityValue("\(titleText)，\(subtitleText)")
        .accessibilityAction(named: String(localized: "player_liner_note_title", defaultValue: "曲目赏析")) {
            if musicOn {
                isLinerNotesPresented = true
            }
        }

        let trailingActions = HStack(spacing: 0) {
            if musicOn {
                let isFav = vm.isCurrentTrackFavorite
                Button {
                    withAnimation(reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.78)) {
                        vm.toggleCurrentTrackFavorite()
                    }
                } label: {
                    Image(systemName: isFav ? "heart.fill" : "heart")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(isFav ? palette.homeAnchor : palette.secondaryInk)
                        .frame(width: ChimmoAffordance.minHitTarget, height: ChimmoAffordance.minHitTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                .accessibilityLabel(String(localized: "player_toggle_fav_vo", defaultValue: "收藏或取消收藏当前曲目"))
                .accessibilityAddTraits(isFav ? .isSelected : [])
            }

            Button {
                isTunerSheetPresented = true
            } label: {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 16.5, weight: .semibold))
                        .foregroundStyle(hasCustomMix ? seaAccent : palette.secondaryInk)

                    if hasCustomMix {
                        Circle()
                            .fill(seaAccent)
                            .frame(width: 4, height: 4)
                            .offset(x: 4, y: -3)
                    }
                }
                .frame(width: ChimmoAffordance.minHitTarget, height: ChimmoAffordance.minHitTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
            .accessibilityLabel(String(localized: "ts_mixer_summary_title", defaultValue: "声景层次细调"))
        }

        return Group {
            if type.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 6) {
                    trackIdentityButton
                    trailingActions
                }
            } else {
                HStack(alignment: .center, spacing: 6) {
                    trackIdentityButton
                    trailingActions
                }
            }
        }
    }

    // MARK: - 4. Isolated Music Track Scrubber or Pure Nature Skylight Strip

    @ViewBuilder
    private var scrubberOrSkylightSection: some View {
        if vm.isMusicLayerActive {
            MusicTrackScrubberView(
                clock: vm.playbackClock,
                accent: seaAccent,
                palette: palette,
                stageCaption: "\(vm.tidestoneStageHeadline) · \(vm.washKind.title)",
                timerBadge: vm.activeTimerBadgeText,
                hapticsEnabled: vm.hapticsEnabled,
                onSeek: { target in
                    vm.seekCurrentTrack(to: target)
                }
            )
        } else {
            VStack(spacing: 4) {
                TidestoneRulerControl(
                    progress: vm.tidestoneEbbProgress,
                    isLocked: vm.isTidestoneRulerLocked,
                    isAmbientColorStrip: true,
                    accent: activeWeatherAccent,
                    palette: palette,
                    onScrub: { next in
                        vm.scrubTidestoneRuler(to: next)
                    }
                )
                .padding(.horizontal, 2)

                HStack(spacing: 6) {
                    Text(String(localized: "player_pure_nature_badge", defaultValue: "纯自然白噪音"))
                        .font(ChimmoTypography.controlFixed(size: 11, weight: .semibold))
                        .foregroundStyle(activeWeatherAccent)

                    Text("·")
                        .foregroundStyle(palette.secondaryInk.opacity(0.45))

                    Text(vm.tidestoneStageHeadline)
                        .font(ChimmoTypography.poeticFixed(size: 11, weight: .medium))
                        .foregroundStyle(palette.secondaryInk.opacity(0.68))

                    if let badge = vm.activeTimerBadgeText {
                        Text("·")
                            .foregroundStyle(palette.secondaryInk.opacity(0.45))
                        Text(badge)
                            .font(ChimmoTypography.metricFixed(size: 11, weight: .semibold))
                            .foregroundStyle(seaAccent)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .center)
            }
        }
    }

    // MARK: - 5. Pure Apple Music 5-Button Transport Row (Single Raised 62x62 Jewel + 4 Borderless Icons)

    private var musicTransportRow: some View {
        let modeHighlighted = (vm.playMode == .repeatOne || vm.playMode == .shuffle)
        let playing = vm.isAnyAudioPlaying
        let baseTint = vm.isMusicLayerActive ? seaAccent : activeWeatherAccent
        let domeFill = playing
            ? (palette.isNight ? Color(hex: 0x5CC2AE) : Color(hex: 0x18584D))
            : baseTint
        let dark = palette.isNight
        let increased = (contrast == .increased)

        return HStack(alignment: .center, spacing: 0) {
            // 1. Borderless Play Mode Cycle
            Button {
                withAnimation(reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.82)) {
                    vm.cyclePlayMode()
                }
            } label: {
                VStack(spacing: 3.5) {
                    Image(systemName: vm.playMode.iconName)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(modeHighlighted ? seaAccent : palette.secondaryInk)
                    Circle()
                        .fill(seaAccent)
                        .frame(width: 3.5, height: 3.5)
                        .opacity(modeHighlighted ? 1.0 : 0.0)
                }
                .frame(width: ChimmoAffordance.minHitTarget, height: ChimmoAffordance.minHitTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
            .accessibilityLabel(String(localized: "player_cycle_mode_vo", defaultValue: "切换播放模式"))
            .accessibilityValue(vm.playMode.title)
            .accessibilityAddTraits(modeHighlighted ? .isSelected : [])

            Spacer(minLength: 4)

            // 2. Borderless Previous Track
            Button {
                vm.playPreviousTrack()
            } label: {
                Image(systemName: "backward.fill")
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(palette.primaryInk)
                    .frame(width: ChimmoAffordance.minHitTarget, height: ChimmoAffordance.minHitTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
            .accessibilityLabel(String(localized: "action_prev_track", defaultValue: "上一首"))

            Spacer(minLength: 8)

            // 3. Sculpted 62x62 Mint-Celadon Porcelain Play / Pause Dome (Sole 2.5D Jewel)
            Button {
                withAnimation(reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.80)) {
                    vm.togglePrimaryPlayback()
                }
            } label: {
                ZStack {
                    Circle()
                        .fill(domeFill)
                        .overlay {
                            if !reduceTransparency {
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            stops: [
                                                .init(color: Color.white.opacity(dark ? 0.30 : 0.28), location: 0.0),
                                                .init(color: Color.white.opacity(dark ? 0.08 : 0.06), location: 0.30),
                                                .init(color: Color.clear, location: 0.56),
                                                .init(color: Color.black.opacity(dark ? 0.24 : 0.16), location: 1.0)
                                            ],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                            }
                        }
                        .overlay {
                            if !reduceTransparency && !increased {
                                Circle()
                                    .inset(by: 0.9)
                                    .strokeBorder(
                                        LinearGradient(
                                            stops: [
                                                .init(color: Color.white.opacity(dark ? 0.52 : 0.62), location: 0.0),
                                                .init(color: Color.white.opacity(dark ? 0.14 : 0.20), location: 0.36),
                                                .init(color: Color.clear, location: 0.68)
                                            ],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        ),
                                        lineWidth: 1.15
                                    )
                            }
                        }
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    increased
                                        ? palette.primaryInk
                                        : Color.white.opacity(dark ? 0.28 : 0.38),
                                    lineWidth: increased ? 2.0 : 1.0
                                )
                        )
                        .shadow(color: Color.black.opacity(dark ? 0.44 : 0.18), radius: 2.4, x: 0, y: 1.5)
                        .shadow(color: baseTint.opacity(dark ? 0.44 : 0.34), radius: 16, x: 0, y: 7)

                    Image(systemName: playing ? "pause.fill" : "play.fill")
                        .font(.system(size: 23, weight: .bold))
                        .foregroundStyle(palette.contrastInkOnAccent)
                        .offset(x: playing ? 0 : 1.8)
                }
                .frame(width: 62, height: 62)
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.6))
            .accessibilityLabel(
                playing
                    ? String(localized: "action_pause_sound", defaultValue: "暂停播放")
                    : String(localized: "action_play_sound", defaultValue: "开始播放")
            )
            .accessibilityValue(
                playing
                    ? String(localized: "player_now_playing_label", defaultValue: "正在播放")
                    : String(localized: "player_paused_label", defaultValue: "已暂停")
            )

            Spacer(minLength: 8)

            // 4. Borderless Next Track
            Button {
                vm.playNextTrack(autoPlay: true)
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(palette.primaryInk)
                    .frame(width: ChimmoAffordance.minHitTarget, height: ChimmoAffordance.minHitTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
            .accessibilityLabel(String(localized: "action_next_track", defaultValue: "下一首"))

            Spacer(minLength: 4)

            // 5. Borderless Queue & Full 40-Work Repertoire
            Button {
                vm.isMusicPickerPresented = true
            } label: {
                Image(systemName: "list.bullet")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(palette.secondaryInk)
                    .frame(width: ChimmoAffordance.minHitTarget, height: ChimmoAffordance.minHitTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
            .accessibilityLabel(String(localized: "player_queue_vo", defaultValue: "打开播放列表与 40 首完整室内乐"))
        }
        .padding(.horizontal, 6)
    }

    // MARK: - 6. Unified Recessed Porcelain Ambient Weather Dock

    @ViewBuilder
    private var tactileWeatherKeycapStrip: some View {
        let columnsCount = TidestoneAccessibilityDescriptor.naturalPebbleColumnCount(for: type)
        let stackedAX = TidestoneAccessibilityDescriptor.usesStackedAccessibilityLayout(for: type)
        let dark = palette.isNight
        let increased = (contrast == .increased)
        let highClarity = reduceTransparency || increased
        let trayShape = RoundedRectangle(cornerRadius: 18, style: .continuous)

        let items = ForEach(AcousticWashKind.allCases) { kind in
            let isActivelyPlaying = vm.isWeatherWashActivelyPlaying(kind)
            let isArmedIdle = (!vm.isAnyAudioPlaying && vm.washKind == kind && vm.noiseLevel > 0.02)
            let weatherTint = palette.weatherAccent(for: kind)

            Button {
                withAnimation(reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.82)) {
                    vm.toggleWashKind(kind)
                }
            } label: {
                VStack(spacing: 3.5) {
                    Image(systemName: kind.iconName)
                        .font(.system(size: 14, weight: isActivelyPlaying ? .semibold : .medium))
                        .foregroundStyle(
                            isActivelyPlaying
                                ? palette.contrastInkOnAccent
                                : (isArmedIdle ? weatherTint : palette.secondaryInk)
                        )
                        .frame(width: 20, height: 17)

                    Text(kind.title)
                        .font(ChimmoTypography.controlFixed(size: 11, weight: isActivelyPlaying ? .bold : .medium))
                        .foregroundStyle(
                            isActivelyPlaying
                                ? palette.contrastInkOnAccent
                                : (isArmedIdle ? palette.primaryInk : palette.secondaryInk)
                        )
                        .lineLimit(stackedAX ? 2 : 1)
                        .minimumScaleFactor(0.82)
                }
                .frame(maxWidth: .infinity)
                .frame(minHeight: 46)
                .padding(.vertical, 2)
                .background {
                    if isActivelyPlaying {
                        activeWeatherPorcelainBead(tint: weatherTint, dark: dark, increased: increased)
                            .matchedGeometryEffect(id: "activeWeatherBead", in: weatherDockNamespace)
                    }
                }
                .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
            .accessibilityLabel("\(String(localized: "player_ambient_layer_label", defaultValue: "自然声景"))：\(kind.title)")
            .accessibilityValue(isActivelyPlaying
                                ? String(localized: "state_playing", defaultValue: "正在播放")
                                : String(localized: "state_off", defaultValue: "已关闭"))
            .accessibilityHint(isActivelyPlaying
                               ? String(localized: "weather_toggle_off_hint", defaultValue: "再次轻点即可关闭此自然声")
                               : String(localized: "weather_toggle_on_hint", defaultValue: "轻点开启此自然白噪音并切换天光微气候"))
            .accessibilityAddTraits(isActivelyPlaying ? .isSelected : [])
        }

        Group {
            if columnsCount < 6 {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: columnsCount), spacing: 4) {
                    items
                }
            } else {
                HStack(spacing: 2) {
                    items
                }
            }
        }
        .padding(4)
        .background {
            trayShape
                .fill(palette.insetStageSurface.opacity(highClarity ? 0.92 : (dark ? 0.65 : 0.72)))
                .overlay {
                    trayShape.strokeBorder(
                        increased
                            ? palette.primaryInk.opacity(0.42)
                            : (dark ? Color.white.opacity(0.10) : Color(hex: 0x216E61).opacity(0.12)),
                        lineWidth: highClarity ? 1.2 : 0.75
                    )
                }
        }
    }

    private func activeWeatherPorcelainBead(tint: Color, dark: Bool, increased: Bool) -> some View {
        let pillShape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return pillShape
            .fill(tint)
            .overlay {
                if !reduceTransparency {
                    pillShape.fill(
                        LinearGradient(
                            stops: [
                                .init(color: Color.white.opacity(dark ? 0.26 : 0.22), location: 0.0),
                                .init(color: Color.white.opacity(dark ? 0.06 : 0.05), location: 0.30),
                                .init(color: Color.clear, location: 0.58),
                                .init(color: Color.black.opacity(dark ? 0.20 : 0.12), location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
            }
            .overlay {
                pillShape.strokeBorder(
                    increased ? palette.primaryInk : Color.white.opacity(dark ? 0.30 : 0.34),
                    lineWidth: increased ? 1.6 : 0.85
                )
            }
            .shadow(color: Color.black.opacity(dark ? 0.36 : 0.12), radius: 2, x: 0, y: 1)
            .shadow(color: tint.opacity(dark ? 0.34 : 0.26), radius: 7, x: 0, y: 3)
    }

    private var pomodoroCycleBadge: some View {
        HStack(spacing: 4) {
            ForEach(1...vm.totalPomodoroCycles, id: \.self) { idx in
                Circle()
                    .fill(idx <= vm.pomodoroCycleIndex ? seaAccent : palette.divider)
                    .frame(width: idx == vm.pomodoroCycleIndex ? 6.5 : 5, height: idx == vm.pomodoroCycleIndex ? 6.5 : 5)
            }
            Text("\(vm.pomodoroCycleIndex)/\(vm.totalPomodoroCycles)")
                .font(ChimmoTypography.metricFixed(size: 10.5, weight: .bold))
                .foregroundStyle(seaAccent)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4.5)
        .background(
            Capsule()
                .fill(palette.insetStageSurface)
                .overlay(Capsule().strokeBorder(seaAccent.opacity(0.28), lineWidth: 0.85))
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(format: String(localized: "ts_pomo_badge_fmt", defaultValue: "第 %lld/%lld 节"), Int64(vm.pomodoroCycleIndex), Int64(vm.totalPomodoroCycles)))
    }

    private var undoResetBanner: some View {
        HStack(spacing: 10) {
            ChimmoCraftMark(.appearanceDial, color: seaAccent)
                .frame(width: 15, height: 15)
            Text(String(localized: "ts_undo_reset_msg", defaultValue: "已回到初晴晨光"))
                .font(ChimmoTypography.body(.caption, weight: .medium))
                .foregroundStyle(palette.primaryInk)
            Spacer(minLength: 8)
            Button {
                vm.undoResetTidestone()
            } label: {
                Text(String(localized: "ts_undo_action", defaultValue: "撤销"))
                    .font(ChimmoTypography.control(.caption, weight: .bold))
                    .foregroundStyle(palette.contrastInkOnAccent)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 32)
                    .chimmoTactileKeycap(palette: palette, tint: seaAccent, isSelected: true, isCapsule: true)
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .frame(minHeight: 42)
        .chimmoAtelierCard(palette: palette, radius: 21, tint: seaAccent)
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    // MARK: - Dedicated Half-Sheet Sleep Timer & Focus / Pomodoro Skylight Console

    private var focusAndTimerSheet: some View {
        let isFocusRunning = (vm.tidestoneMode != .whiteNoise && vm.tidestonePhase.isRunning)
        let focusActionLabel: String = {
            if isFocusRunning {
                return String(localized: "action_pause", defaultValue: "暂停")
            }
            switch vm.tidestoneMode {
            case .focus:
                return vm.tidestonePhase.isPaused
                    ? String(localized: "ts_resume_ebb", defaultValue: "继续专注")
                    : String(localized: "ts_begin_ebb", defaultValue: "开始专注")
            case .pomodoro:
                return vm.tidestonePhase.isPaused
                    ? String(localized: "ts_resume_pomo", defaultValue: "继续番茄")
                    : String(localized: "ts_begin_pomo", defaultValue: "开启番茄")
            case .whiteNoise:
                return String(localized: "ts_begin_wn", defaultValue: "开启白噪音")
            }
        }()

        return NavigationStack {
            ZStack {
                AmbientPaperBackdrop(palette: palette, tint: seaAccent, weatherWash: vm.washKind)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        // Section 1: Sleep Timer
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 8) {
                                ChimmoCraftMark(.sleepTimer, color: seaAccent)
                                    .frame(width: 15, height: 15)
                                Text(String(localized: "player_timer_sleep_title", defaultValue: "睡眠定时关闭"))
                                    .font(ChimmoTypography.title(.subheadline, weight: .bold))
                                    .foregroundStyle(palette.primaryInk)
                                Spacer(minLength: 4)
                                Text(
                                    vm.sleepTimerMinutes.map {
                                        String(format: String(localized: "ts_sleep_mins_opt_fmt", defaultValue: "%lld 分钟"), Int64($0))
                                    } ?? String(localized: "player_timer_off", defaultValue: "关闭定时")
                                )
                                .font(ChimmoTypography.metricFixed(size: 12, weight: .semibold))
                                .foregroundStyle(vm.sleepTimerMinutes != nil ? seaAccent : palette.secondaryInk)
                            }

                            HStack(spacing: 8) {
                                let endlessSelected = (vm.sleepTimerMinutes == nil)
                                Button {
                                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
                                        vm.setSleepTimer(minutes: nil)
                                    }
                                } label: {
                                    Text(String(localized: "ts_wn_endless", defaultValue: "常伴"))
                                        .font(ChimmoTypography.controlFixed(size: 12.5, weight: endlessSelected ? .bold : .semibold))
                                        .foregroundStyle(endlessSelected ? palette.contrastInkOnAccent : palette.primaryInk)
                                        .frame(maxWidth: .infinity)
                                        .frame(minHeight: 40)
                                        .chimmoTactileKeycap(palette: palette, tint: seaAccent, isSelected: endlessSelected, isCapsule: true)
                                }
                                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
                                .frame(minHeight: ChimmoAffordance.minHitTarget)
                                .accessibilityAddTraits(endlessSelected ? .isSelected : [])

                                ForEach([15, 30, 60], id: \.self) { mins in
                                    let selected = (vm.sleepTimerMinutes == mins)
                                    Button {
                                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
                                            vm.toggleSleepTimer(minutes: mins)
                                        }
                                    } label: {
                                        Text("\(mins)m")
                                            .font(ChimmoTypography.metricFixed(size: 12.5, weight: selected ? .bold : .semibold))
                                            .foregroundStyle(selected ? palette.contrastInkOnAccent : palette.primaryInk)
                                            .frame(maxWidth: .infinity)
                                            .frame(minHeight: 40)
                                            .chimmoTactileKeycap(palette: palette, tint: seaAccent, isSelected: selected, isCapsule: true)
                                    }
                                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
                                    .frame(minHeight: ChimmoAffordance.minHitTarget)
                                    .accessibilityLabel(String(format: String(localized: "ts_sleep_mins_opt_fmt", defaultValue: "%lld 分钟"), Int64(mins)))
                                    .accessibilityAddTraits(selected ? .isSelected : [])
                                }
                            }
                        }
                        .padding(16)
                        .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card, tint: vm.sleepTimerMinutes != nil ? seaAccent : nil)

                        // Section 2: Focus & Pomodoro Clock
                        VStack(alignment: .leading, spacing: 14) {
                            HStack(spacing: 8) {
                                TidestoneThreeStonesGlyph(
                                    exposedCount: vm.currentTidestoneStage.exposedStoneCount,
                                    accent: seaAccent,
                                    submergedColor: palette.divider
                                )
                                .frame(width: 20, height: 14)

                                Text(String(localized: "player_timer_focus_title", defaultValue: "专注与番茄时钟"))
                                    .font(ChimmoTypography.title(.subheadline, weight: .bold))
                                    .foregroundStyle(palette.primaryInk)

                                Spacer(minLength: 4)

                                if vm.tidestoneMode == .pomodoro {
                                    pomodoroCycleBadge
                                }
                            }

                            // 3-Mode Segmented Selector
                            HStack(spacing: 4) {
                                ForEach(TidestoneMode.allCases) { mode in
                                    let selected = (vm.tidestoneMode == mode)
                                    let modeTint = (mode == .whiteNoise) ? activeWeatherAccent : seaAccent
                                    Button {
                                        withAnimation(reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.82)) {
                                            vm.selectTidestoneMode(mode, autoStart: false)
                                        }
                                    } label: {
                                        Text(mode.shortTitle)
                                            .font(ChimmoTypography.controlFixed(size: 12.5, weight: selected ? .bold : .semibold))
                                            .foregroundStyle(selected ? palette.contrastInkOnAccent : palette.primaryInk)
                                            .frame(maxWidth: .infinity)
                                            .frame(minHeight: 36)
                                            .chimmoTactileKeycap(palette: palette, tint: modeTint, isSelected: selected, isCapsule: true)
                                    }
                                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                                    .frame(minHeight: ChimmoAffordance.minHitTarget)
                                    .accessibilityLabel(mode.title)
                                    .accessibilityAddTraits(selected ? .isSelected : [])
                                }
                            }
                            .padding(4)
                            .background(
                                Capsule()
                                    .fill(palette.insetStageSurface)
                                    .overlay(Capsule().strokeBorder(palette.divider, lineWidth: 0.9))
                            )

                            if vm.tidestoneMode == .focus {
                                ChimmoFlowRow(spacing: 8, lineSpacing: 8) {
                                    ForEach([15, 25, 45, 60], id: \.self) { mins in
                                        let selected = (vm.tidestoneFocusMinutes == mins)
                                        Button {
                                            vm.setFocusDuration(minutes: mins)
                                        } label: {
                                            Text("\(mins)m")
                                                .font(ChimmoTypography.metricFixed(size: 12.5, weight: selected ? .bold : .semibold))
                                                .foregroundStyle(selected ? palette.contrastInkOnAccent : palette.primaryInk)
                                                .padding(.horizontal, 14)
                                                .frame(minHeight: 38)
                                                .chimmoTactileKeycap(palette: palette, tint: seaAccent, isSelected: selected, isCapsule: true)
                                        }
                                        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
                                        .frame(minHeight: ChimmoAffordance.minHitTarget)
                                        .accessibilityLabel(String(format: String(localized: "ts_focus_mins_opt_fmt", defaultValue: "%lld 分钟专注"), Int64(mins)))
                                        .accessibilityAddTraits(selected ? .isSelected : [])
                                    }

                                    Button {
                                        customMinutesDraft = vm.tidestoneFocusMinutes
                                        isTimerSheetPresented = false
                                        Task { @MainActor in
                                            try? await Task.sleep(nanoseconds: 220_000_000)
                                            vm.isCustomDurationSheetPresented = true
                                        }
                                    } label: {
                                        Text(String(localized: "ts_duration_custom", defaultValue: "自定"))
                                            .font(ChimmoTypography.controlFixed(size: 12.5, weight: .semibold))
                                            .foregroundStyle(seaAccent)
                                            .padding(.horizontal, 14)
                                            .frame(minHeight: 38)
                                            .chimmoTactileKeycap(palette: palette, tint: seaAccent, isSelected: false, isCapsule: true)
                                    }
                                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
                                    .frame(minHeight: ChimmoAffordance.minHitTarget)
                                }
                            } else if vm.tidestoneMode == .pomodoro {
                                VStack(alignment: .leading, spacing: 8) {
                                    ChimmoFlowRow(spacing: 8, lineSpacing: 8) {
                                        ForEach(TidestonePomodoroPreset.all) { preset in
                                            let selected = (vm.tidestonePomodoroPresetID == preset.id)
                                            Button {
                                                vm.selectPomodoroPreset(preset)
                                            } label: {
                                                Text(preset.detailLabel)
                                                    .font(ChimmoTypography.controlFixed(size: 12, weight: selected ? .bold : .semibold))
                                                    .foregroundStyle(selected ? palette.contrastInkOnAccent : palette.primaryInk)
                                                    .padding(.horizontal, 12)
                                                    .frame(minHeight: 38)
                                                    .chimmoTactileKeycap(palette: palette, tint: seaAccent, isSelected: selected, isCapsule: true)
                                            }
                                            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
                                            .frame(minHeight: ChimmoAffordance.minHitTarget)
                                            .accessibilityAddTraits(selected ? .isSelected : [])
                                        }
                                    }

                                    Text(
                                        String(
                                            format: String(localized: "ts_pomo_status_fmt", defaultValue: "第 %lld/%lld 节 · 今日已完成 %lld 节"),
                                            Int64(vm.pomodoroCycleIndex),
                                            Int64(vm.totalPomodoroCycles),
                                            Int64(vm.completedTidesToday)
                                        )
                                    )
                                    .font(ChimmoTypography.metricFixed(size: 11.5, weight: .medium))
                                    .foregroundStyle(palette.secondaryInk)
                                }
                            } else {
                                Text(String(localized: "ts_wn_legend", defaultValue: "常伴模式 · 可选渐弱停止"))
                                    .font(ChimmoTypography.caption(.caption))
                                    .foregroundStyle(palette.secondaryInk)
                            }

                            if vm.tidestoneMode != .whiteNoise {
                                VStack(spacing: 8) {
                                    TidestoneRulerControl(
                                        progress: vm.tidestoneEbbProgress,
                                        isLocked: vm.isTidestoneRulerLocked,
                                        isAmbientColorStrip: false,
                                        accent: seaAccent,
                                        palette: palette,
                                        onScrub: { next in
                                            vm.scrubTidestoneRuler(to: next)
                                        }
                                    )

                                    HStack {
                                        Text("\(vm.tidestoneStageHeadline) · \(vm.tidestoneReadingDescription)")
                                            .font(ChimmoTypography.poeticFixed(size: 12, weight: .medium))
                                            .foregroundStyle(palette.secondaryInk)
                                            .lineLimit(1)
                                        Spacer(minLength: 6)
                                        Text(vm.formattedRemainingMinutesLabel)
                                            .font(ChimmoTypography.metricFixed(size: 12, weight: .bold))
                                            .foregroundStyle(seaAccent)
                                    }
                                }

                                HStack(spacing: 10) {
                                    Button {
                                        vm.toggleTidestoneSession()
                                    } label: {
                                        HStack(spacing: 6) {
                                            Image(systemName: isFocusRunning ? "pause.fill" : "play.fill")
                                                .font(.caption.weight(.bold))
                                            Text(focusActionLabel)
                                                .font(ChimmoTypography.control(.subheadline, weight: .bold))
                                        }
                                        .foregroundStyle(palette.contrastInkOnAccent)
                                        .frame(maxWidth: .infinity)
                                        .frame(minHeight: 46)
                                        .chimmoTactileKeycap(palette: palette, tint: seaAccent, isSelected: true, isCapsule: true)
                                    }
                                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.2))

                                    if vm.tidestoneMode == .pomodoro && vm.tidestonePhase.isRunning {
                                        Button {
                                            vm.advanceTidestonePhase()
                                        } label: {
                                            Text(String(format: String(localized: "ts_pomo_cycle_short_fmt", defaultValue: "第%lld节 · 跳段"), Int64(vm.pomodoroCycleIndex)))
                                                .font(ChimmoTypography.controlFixed(size: 11.5, weight: .bold))
                                                .foregroundStyle(seaAccent)
                                                .padding(.horizontal, 12)
                                                .frame(minHeight: 46)
                                                .chimmoTactileKeycap(palette: palette, tint: seaAccent, isSelected: false, isCapsule: true)
                                        }
                                        .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
                                    }

                                    if vm.tidestonePhase.isPaused || vm.tidestonePhase == .completedStrand || vm.tidestoneEbbProgress > 0.01 {
                                        Button {
                                            vm.resetTidestoneToFullTide()
                                        } label: {
                                            Image(systemName: "arrow.counterclockwise")
                                                .font(.subheadline.weight(.bold))
                                                .foregroundStyle(palette.primaryInk)
                                                .frame(width: 46, height: 46)
                                                .chimmoTactileKeycap(palette: palette, tint: seaAccent, isSelected: false, isCapsule: true)
                                        }
                                        .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
                                        .accessibilityLabel(String(localized: "ts_reset_tide_vo", defaultValue: "重置回初晴晨光"))
                                    }
                                }
                            }
                        }
                        .padding(16)
                        .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card, tint: vm.isTimedFocusActive ? seaAccent : nil)
                    }
                    .padding(20)
                }
            }
            .navigationTitle(String(localized: "player_timer_sheet_title", defaultValue: "定时与专注天光"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "action_done", defaultValue: "完成")) {
                        isTimerSheetPresented = false
                    }
                    .font(ChimmoTypography.control(.subheadline, weight: .semibold))
                    .frame(minWidth: 44, minHeight: 44)
                }
            }
        }
    }

    // MARK: - Dedicated Half-Sheet 3-Track Acoustic Layer Tuner (With 1-Tap Symmetric On/Off Track Switches)

    private var acousticLayerTunerSheet: some View {
        let activeTrack = vm.activeTrackDocument

        return NavigationStack {
            ZStack {
                AmbientPaperBackdrop(palette: palette, tint: activeWeatherAccent, weatherWash: vm.washKind)

                VStack(alignment: .leading, spacing: 18) {
                    Text(vm.activeMasterTitle)
                        .font(ChimmoTypography.control(.subheadline, weight: .semibold))
                        .foregroundStyle(palette.secondaryInk)
                        .padding(.horizontal, 8)

                    VStack(spacing: 12) {
                        VisualTrioFaderRow(
                            iconName: vm.washKind.iconName,
                            shortLabel: vm.washKind.title,
                            value: vm.noiseLevel,
                            accent: activeWeatherAccent,
                            pattern: .noise(vm.washKind),
                            palette: palette,
                            onToggleMute: { vm.toggleNoiseTrack() },
                            onLabelTap: { vm.cycleWashKind() },
                            onValueChange: { vm.setNoiseLevel($0, autoStart: true) },
                            trailingAction: (
                                icon: "arrow.triangle.2.circlepath",
                                label: String(format: String(localized: "trio_noise_switch_vo", defaultValue: "切换自然声，当前：%@"), vm.washKind.title),
                                handler: { vm.cycleWashKind() }
                            ),
                            toggleAccessibilityLabel: String(localized: "trio_noise_toggle_vo", defaultValue: "开启或关闭白噪音声道"),
                            sliderAccessibilityLabel: String(localized: "trio_noise_label", defaultValue: "白噪音音量")
                        )

                        VisualTrioFaderRow(
                            iconName: "waveform.path",
                            shortLabel: vm.effectiveWaveLevel > 0.02
                                ? vm.selectedBand.shortActionLabel
                                : String(localized: "trio_wave_short", defaultValue: "柔波"),
                            value: vm.effectiveWaveLevel,
                            accent: bandAccent,
                            pattern: .wave(lobes: 2 + vm.selectedBand.bandIndex),
                            palette: palette,
                            onToggleMute: { vm.toggleWaveTrack() },
                            onLabelTap: { vm.cycleWaveMood() },
                            onValueChange: { vm.setWaveLevel($0, autoStart: true) },
                            trailingAction: (
                                icon: "mic.fill",
                                label: String(localized: "hum_sheet_title", defaultValue: "跟着轻哼调音高"),
                                handler: {
                                    isTunerSheetPresented = false
                                    Task { @MainActor in
                                        try? await Task.sleep(nanoseconds: 220_000_000)
                                        vm.isHumSheetPresented = true
                                    }
                                }
                            ),
                            toggleAccessibilityLabel: String(localized: "trio_wave_toggle_vo", defaultValue: "开启或关闭柔和声波声道"),
                            sliderAccessibilityLabel: String(localized: "trio_wave_label", defaultValue: "声波强度")
                        )

                        VisualTrioFaderRow(
                            iconName: activeTrack.preferredVoice?.iconName ?? "music.note",
                            shortLabel: activeTrack.shortDisplayTitle,
                            value: vm.musicLevel,
                            accent: palette.nightLampGold,
                            pattern: .music(activeTrack.sparklinePoints),
                            palette: palette,
                            onToggleMute: { vm.toggleMusicTrack() },
                            onLabelTap: {
                                isTunerSheetPresented = false
                                Task { @MainActor in
                                    try? await Task.sleep(nanoseconds: 200_000_000)
                                    vm.isMusicPickerPresented = true
                                }
                            },
                            onValueChange: { vm.setMusicLevel($0, autoStart: true) },
                            trailingAction: (
                                icon: "forward.end.fill",
                                label: String(format: String(localized: "trio_music_switch_vo", defaultValue: "切换轻音乐，当前：%@"), activeTrack.shortDisplayTitle),
                                handler: { vm.playNextTrack(autoPlay: true) }
                            ),
                            toggleAccessibilityLabel: String(localized: "trio_music_toggle_vo", defaultValue: "开启或关闭轻音乐声道"),
                            sliderAccessibilityLabel: String(localized: "trio_music_label", defaultValue: "轻音乐音量")
                        )
                    }
                    .padding(.vertical, 6)

                    // Explicit Full 40-Work Catalog Picker Tactile Button Row
                    Button {
                        isTunerSheetPresented = false
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 200_000_000)
                            vm.isMusicPickerPresented = true
                        }
                    } label: {
                        HStack(spacing: 10) {
                            ChimmoCraftMark(.soundLibrary, color: seaAccent)
                                .frame(width: 17, height: 17)
                            Text(String(localized: "picker_browse_all_btn", defaultValue: "从 40 首完整曲库选曲"))
                                .font(ChimmoTypography.control(.subheadline, weight: .semibold))
                                .foregroundStyle(palette.primaryInk)
                            Spacer()
                            Text("\(activeTrack.preferredVoice?.label ?? String(localized: "voice_piano", defaultValue: "毛毡钢琴")) · \(activeTrack.formattedDurationLabel)")
                                .font(ChimmoTypography.metricFixed(size: 11.5, weight: .medium))
                                .foregroundStyle(seaAccent)
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(palette.secondaryInk.opacity(0.75))
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 46)
                        .chimmoTactileKeycap(palette: palette, tint: seaAccent, isSelected: false, cornerRadius: ChimmoRadius.inner)
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
                    .padding(.horizontal, 6)

                    Spacer(minLength: 0)
                }
                .padding(20)
            }
            .navigationTitle(String(localized: "ts_mixer_summary_title", defaultValue: "声景层次细调"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "action_done", defaultValue: "完成")) {
                        isTunerSheetPresented = false
                    }
                    .font(ChimmoTypography.control(.subheadline, weight: .semibold))
                    .frame(minWidth: 44, minHeight: 44)
                }
            }
        }
    }

    private var customDurationSheet: some View {
        NavigationStack {
            ZStack {
                palette.paper.ignoresSafeArea()
                VStack(spacing: 18) {
                    Text(String(localized: "ts_custom_sheet_desc", defaultValue: "设定一段专注天光（1 至 180 分钟）"))
                        .font(ChimmoTypography.body(.subheadline))
                        .foregroundStyle(palette.secondaryInk)

                    Stepper(value: $customMinutesDraft, in: 1...180, step: 5) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("\(customMinutesDraft)")
                                .font(ChimmoTypography.metricFixed(size: 36, weight: .bold))
                                .foregroundStyle(palette.primaryInk)
                            Text(String(localized: "stat_minutes", defaultValue: "累计分钟").replacingOccurrences(of: "累计", with: ""))
                                .font(ChimmoTypography.control(.subheadline, weight: .medium))
                                .foregroundStyle(palette.secondaryInk)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(palette.insetStageSurface))

                    Button {
                        vm.setFocusDuration(minutes: customMinutesDraft)
                        vm.isCustomDurationSheetPresented = false
                    } label: {
                        Text(String(localized: "action_done", defaultValue: "完成"))
                            .font(ChimmoTypography.control(.headline, weight: .bold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.chimmoVinyl(palette: palette, tint: seaAccent, prominent: true, large: true))
                }
                .padding(20)
            }
            .navigationTitle(String(localized: "ts_duration_custom", defaultValue: "自定"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "action_cancel", defaultValue: "取消")) {
                        vm.isCustomDurationSheetPresented = false
                    }
                    .font(ChimmoTypography.control(.subheadline, weight: .medium))
                }
            }
        }
    }

    // MARK: - Apple-Music-Classical Program Notes Half-Sheet (`曲目赏析`)

    private var trackProgramNotesSheet: some View {
        let track = vm.activeTrackDocument
        let voice = track.preferredVoice ?? .concertPiano
        let isPlaying = vm.isAnyAudioPlaying
        let isFav = vm.isCurrentTrackFavorite
        let eraLabel: String = {
            switch track.specimenEra {
            case .classical:
                return String(localized: "era_badge_classical", defaultValue: "巴洛克与古典")
            case .original:
                return String(localized: "era_badge_original", defaultValue: "原创室内乐")
            case .romantic, .none:
                return String(localized: "era_badge_romantic", defaultValue: "浪漫与印象")
            }
        }()
        let composerEraLine: String = (track.composerBadgeLabel == eraLabel)
            ? eraLabel
            : "\(track.composerBadgeLabel) · \(eraLabel)"

        return NavigationStack {
            ZStack {
                AmbientPaperBackdrop(palette: palette, tint: seaAccent, weatherWash: vm.washKind)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        // Editorial Liner Note Card
                        VStack(alignment: .leading, spacing: 14) {
                            HStack(alignment: .center, spacing: 8) {
                                HStack(spacing: 5) {
                                    Image(systemName: voice.iconName)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(seaAccent)
                                    Text(voice.label)
                                        .font(ChimmoTypography.controlFixed(size: 11.5, weight: .bold))
                                        .foregroundStyle(seaAccent)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(
                                    Capsule()
                                        .fill(palette.mintMist.opacity(palette.isNight ? 0.56 : 0.80))
                                )

                                Text(track.formattedDurationLabel)
                                    .font(ChimmoTypography.metricFixed(size: 11.5, weight: .semibold))
                                    .foregroundStyle(palette.secondaryInk)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(
                                        Capsule()
                                            .fill(palette.insetStageSurface)
                                    )

                                if isPlaying {
                                    ChimmoLiveEqualizerBars(
                                        isPlaying: true,
                                        color: seaAccent,
                                        barWidth: 2.4,
                                        maxHeight: 12
                                    )
                                    .padding(.leading, 2)
                                }

                                Spacer(minLength: 4)

                                Button {
                                    withAnimation(reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.78)) {
                                        vm.toggleCurrentTrackFavorite()
                                    }
                                } label: {
                                    Image(systemName: isFav ? "heart.fill" : "heart")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(isFav ? palette.homeAnchor : palette.secondaryInk)
                                        .frame(width: 36, height: 36)
                                        .chimmoTactileKeycap(
                                            palette: palette,
                                            tint: isFav ? palette.homeAnchor : seaAccent,
                                            isSelected: false,
                                            isCapsule: true
                                        )
                                }
                                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
                                .frame(minWidth: ChimmoAffordance.minHitTarget, minHeight: ChimmoAffordance.minHitTarget)
                                .accessibilityLabel(String(localized: "player_toggle_fav_vo", defaultValue: "收藏或取消收藏当前曲目"))
                                .accessibilityAddTraits(isFav ? .isSelected : [])
                            }

                            VStack(alignment: .leading, spacing: 5) {
                                Text(track.shortDisplayTitle)
                                    .font(ChimmoTypography.poetic(.title2, weight: .bold))
                                    .tracking(0.45)
                                    .foregroundStyle(palette.primaryInk)
                                    .fixedSize(horizontal: false, vertical: true)

                                Text(composerEraLine)
                                    .font(ChimmoTypography.control(.subheadline, weight: .semibold))
                                    .foregroundStyle(seaAccent)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            MiniMelodySparkline(
                                points: track.sparklinePoints,
                                color: seaAccent,
                                isPlaying: isPlaying
                            )
                            .frame(height: 36)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: ChimmoRadius.inner, style: .continuous)
                                    .fill(palette.insetStageSurface.opacity(0.75))
                            )
                            .accessibilityHidden(true)

                            if !track.subtitle.isEmpty {
                                Text(track.subtitle)
                                    .font(ChimmoTypography.control(.footnote, weight: .semibold))
                                    .foregroundStyle(palette.primaryInk.opacity(0.88))
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            if let insight = track.composerInsight, !insight.isEmpty {
                                Text(insight)
                                    .font(ChimmoTypography.body(.subheadline))
                                    .lineSpacing(ChimmoTypography.bodyLineSpacing)
                                    .foregroundStyle(palette.secondaryInk)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(18)
                        .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card, tint: seaAccent)

                        // Up Next Preview Row with 1-Tap Play
                        if let nextTrack = vm.nextUpTrackDocument {
                            let nextVoice = nextTrack.preferredVoice ?? .concertPiano
                            VStack(alignment: .leading, spacing: 10) {
                                ChimmoSectionTitle(
                                    title: String(localized: "player_up_next_label", defaultValue: "下一首"),
                                    detail: nextTrack.formattedDurationLabel,
                                    isNight: palette.isNight,
                                    tint: seaAccent
                                )

                                Button {
                                    vm.toggleTrackPlayPause(nextTrack)
                                } label: {
                                    HStack(spacing: 12) {
                                        ZStack {
                                            Circle()
                                                .fill(seaAccent.opacity(palette.isNight ? 0.24 : 0.14))
                                                .frame(width: 40, height: 40)
                                            Image(systemName: nextVoice.iconName)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(seaAccent)
                                        }

                                        VStack(alignment: .leading, spacing: 3.5) {
                                            Text(nextTrack.title)
                                                .font(ChimmoTypography.title(.subheadline, weight: .bold))
                                                .foregroundStyle(palette.primaryInk)
                                                .lineLimit(type.isAccessibilitySize ? 2 : 1)
                                                .multilineTextAlignment(.leading)

                                            Text("\(nextVoice.label) · \(nextTrack.composerBadgeLabel)")
                                                .font(ChimmoTypography.caption(.caption))
                                                .foregroundStyle(palette.secondaryInk)
                                                .lineLimit(1)
                                        }

                                        Spacer(minLength: 6)

                                        Image(systemName: "play.fill")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(palette.contrastInkOnAccent)
                                            .offset(x: 0.7)
                                            .frame(width: 34, height: 34)
                                            .chimmoTactileKeycap(
                                                palette: palette,
                                                tint: seaAccent,
                                                isSelected: true,
                                                isCapsule: true
                                            )
                                    }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 12)
                                    .frame(minHeight: 62)
                                    .chimmoTactileKeycap(
                                        palette: palette,
                                        tint: seaAccent,
                                        isSelected: false,
                                        cornerRadius: 16
                                    )
                                }
                                .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
                                .accessibilityLabel("\(String(localized: "player_up_next_label", defaultValue: "下一首"))：\(nextTrack.title)，\(nextVoice.label)，\(nextTrack.formattedDurationLabel)")
                            }
                        }
                    }
                    .padding(20)
                }
            }
            .navigationTitle(String(localized: "player_liner_note_title", defaultValue: "曲目赏析"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "action_done", defaultValue: "完成")) {
                        isLinerNotesPresented = false
                    }
                    .font(ChimmoTypography.control(.subheadline, weight: .semibold))
                    .frame(minWidth: 44, minHeight: 44)
                }
            }
        }
    }
}

// MARK: - Isolated 1Hz Apple-Music Tactile Porcelain Track Scrubber (Zero Redraw Impact on Parent View)

private struct MusicTrackScrubberView: View {
    @ObservedObject var clock: TrackPlaybackClock
    let accent: Color
    let palette: ChimmoPalette
    let stageCaption: String
    let timerBadge: String?
    var hapticsEnabled: Bool = true
    let onSeek: (Double) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast

    @State private var isDragging: Bool = false
    @State private var draftSeconds: Double = 0.0

    private func formatMMSS(_ seconds: Double) -> String {
        let s = max(0, Int(seconds.rounded()))
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    var body: some View {
        let duration = max(1.0, clock.totalDuration)
        let displayed = isDragging
            ? max(0.0, min(duration, draftSeconds))
            : max(0.0, min(duration, clock.elapsedSeconds))
        let fraction = max(0.0, min(1.0, displayed / duration))
        let dark = palette.isNight
        let increased = (contrast == .increased)
        let grooveHeight: CGFloat = isDragging ? 7.0 : (increased ? 5.2 : 4.0)
        let showBead = isDragging || increased

        VStack(spacing: 1) {
            GeometryReader { geo in
                let trackW = max(1.0, geo.size.width)
                let fillW = max(grooveHeight, trackW * CGFloat(fraction))
                let beadRadius: CGFloat = 7.2
                let beadX = max(beadRadius, min(trackW - beadRadius, trackW * CGFloat(fraction)))

                ZStack(alignment: .leading) {
                    // Recessed translucent porcelain groove
                    Capsule()
                        .fill(palette.insetStageSurface.opacity(dark ? 0.88 : 0.94))
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [
                                            Color.black.opacity(dark ? 0.36 : 0.11),
                                            Color.white.opacity(dark ? 0.12 : 0.74)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    lineWidth: increased ? 1.2 : 0.75
                                )
                        )
                        .frame(height: grooveHeight)

                    // Luminous Mint-Celadon filled progress capsule with subtle top specular sheen
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    accent.opacity(0.76),
                                    accent,
                                    dark ? Color(hex: 0xA8E7D8) : accent.opacity(0.95)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .overlay(
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        stops: [
                                            .init(color: Color.white.opacity(dark ? 0.36 : 0.44), location: 0.0),
                                            .init(color: Color.clear, location: 0.56)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                        )
                        .shadow(
                            color: accent.opacity(isDragging ? (dark ? 0.48 : 0.32) : 0.0),
                            radius: isDragging ? 6 : 0,
                            y: 1
                        )
                        .frame(width: min(trackW, fillW), height: grooveHeight)

                    // Crisp glowing porcelain bead thumb appearing smoothly on drag
                    ZStack {
                        Circle()
                            .fill(
                                RadialGradient(
                                    stops: [
                                        .init(color: Color.white, location: 0.0),
                                        .init(color: dark ? Color(hex: 0xD8F1E9) : Color(hex: 0xF5FBF8), location: 0.54),
                                        .init(color: dark ? Color(hex: 0x6DBCAE) : Color(hex: 0xBCE0D6), location: 1.0)
                                    ],
                                    center: UnitPoint(x: 0.32, y: 0.28),
                                    startRadius: 0.5,
                                    endRadius: beadRadius * 1.4
                                )
                            )
                            .overlay(
                                Circle()
                                    .strokeBorder(accent.opacity(increased ? 1.0 : 0.90), lineWidth: increased ? 2.0 : 1.4)
                            )
                            .shadow(color: Color.black.opacity(dark ? 0.44 : 0.18), radius: 2.2, y: 1.2)
                            .shadow(color: accent.opacity(dark ? 0.42 : 0.28), radius: 6, y: 2)
                            .frame(width: beadRadius * 2, height: beadRadius * 2)
                    }
                    .scaleEffect(isDragging ? 1.0 : (increased ? 0.78 : 0.01))
                    .opacity(showBead ? 1.0 : 0.0)
                    .position(x: beadX, y: geo.size.height * 0.5)
                    .allowsHitTesting(false)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .animation(reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.78), value: isDragging)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            if !isDragging {
                                isDragging = true
                                if hapticsEnabled {
                                    AcousticHapticsEngine.shared.playScrubTick()
                                }
                            }
                            let frac = max(0.0, min(1.0, Double(drag.location.x / trackW)))
                            draftSeconds = frac * duration
                        }
                        .onEnded { drag in
                            let frac = max(0.0, min(1.0, Double(drag.location.x / trackW)))
                            let target = frac * duration
                            draftSeconds = target
                            isDragging = false
                            if hapticsEnabled {
                                AcousticHapticsEngine.shared.playScrubTick()
                            }
                            onSeek(target)
                        }
                )
            }
            .frame(height: 36)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(String(localized: "np_scrub_progress_vo", defaultValue: "乐曲播放进度"))
            .accessibilityValue("\(formatMMSS(displayed)) / \(formatMMSS(duration))")
            .accessibilityAdjustableAction { direction in
                let step: Double = (direction == .increment) ? 10.0 : -10.0
                let base = isDragging ? draftSeconds : clock.elapsedSeconds
                let target = max(0.0, min(duration, base + step))
                onSeek(target)
            }

            HStack(spacing: 6) {
                Text(formatMMSS(displayed))
                    .font(ChimmoTypography.metricFixed(size: 11, weight: isDragging ? .bold : .semibold))
                    .foregroundStyle(isDragging ? accent : palette.secondaryInk)

                Spacer(minLength: 4)

                if let timerBadge {
                    HStack(spacing: 4) {
                        ChimmoCraftMark(.sleepTimer, color: accent)
                            .frame(width: 10.5, height: 10.5)
                        Text(timerBadge)
                            .font(ChimmoTypography.metricFixed(size: 10.5, weight: .bold))
                            .foregroundStyle(accent)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(palette.mintMist.opacity(palette.isNight ? 0.55 : 0.78)))
                } else {
                    Text(stageCaption)
                        .font(ChimmoTypography.poeticFixed(size: 11, weight: .medium))
                        .foregroundStyle(palette.secondaryInk.opacity(increased ? 0.92 : 0.58))
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Text(formatMMSS(duration))
                    .font(ChimmoTypography.metricFixed(size: 11, weight: .medium))
                    .foregroundStyle(palette.secondaryInk)
            }
            .padding(.horizontal, 2)
        }
    }
}

// MARK: - Skylight Horizon Track (`初晴 <-> 暮合` for Focus/Pomodoro, `晨光 <-> 暮色` Color-Temperature Strip for White Noise)

public struct TidestoneRulerControl: View {
    public let progress: Double
    public let isLocked: Bool
    public var isAmbientColorStrip: Bool
    public var accent: Color?
    public let palette: ChimmoPalette
    public let onScrub: (Double) -> Void

    @Environment(\.colorSchemeContrast) private var contrast

    public init(
        progress: Double,
        isLocked: Bool,
        isAmbientColorStrip: Bool = false,
        accent: Color? = nil,
        palette: ChimmoPalette,
        onScrub: @escaping (Double) -> Void
    ) {
        self.progress = progress
        self.isLocked = isLocked
        self.isAmbientColorStrip = isAmbientColorStrip
        self.accent = accent
        self.palette = palette
        self.onScrub = onScrub
    }

    public var body: some View {
        let clamped = progress.isFinite ? max(0.0, min(1.0, progress)) : 0.0
        let increased = (contrast == .increased)
        let stage = TidestoneStage.from(ebbProgress: clamped)
        let resolvedAccent = accent ?? palette.celadonAccent

        let leadingText = isAmbientColorStrip
            ? String(localized: "ts_strip_dawn", defaultValue: "晨光")
            : String(localized: "ts_stage_flood", defaultValue: "初晴")
        let trailingText = isAmbientColorStrip
            ? String(localized: "ts_strip_dusk", defaultValue: "暮色")
            : String(localized: "ts_stage_strand", defaultValue: "暮合")

        HStack(spacing: 10) {
            Text(leadingText)
                .font(ChimmoTypography.controlFixed(size: 11.5, weight: .semibold))
                .foregroundStyle(increased ? palette.primaryInk : palette.secondaryInk)

            GeometryReader { geo in
                let w = max(1, geo.size.width)
                let h = geo.size.height
                let midY = h * 0.5
                let thumbX = max(8, min(w - 8, CGFloat(clamped) * w))

                ZStack {
                    Canvas { ctx, size in
                        let trackH: CGFloat = isAmbientColorStrip ? (increased ? 8.0 : 6.4) : (increased ? 6.2 : 5.0)
                        let trackRect = CGRect(x: 4, y: midY - trackH * 0.5, width: max(2, size.width - 8), height: trackH)
                        let trackPath = Capsule().path(in: trackRect)

                        if isAmbientColorStrip {
                            // Continuous Sunrise-to-Dusk Ambient Porcelain Color-Temperature Spectrum
                            ctx.fill(
                                trackPath,
                                with: .linearGradient(
                                    Gradient(colors: [
                                        palette.isNight ? Color(hex: 0x3A958A) : Color(hex: 0x8BD5C7),
                                        resolvedAccent,
                                        palette.isNight ? Color(hex: 0xB89B6E) : Color(hex: 0xDFBF8A),
                                        palette.isNight ? Color(hex: 0xDF9F59) : Color(hex: 0xEFA868)
                                    ]),
                                    startPoint: CGPoint(x: 4, y: midY),
                                    endPoint: CGPoint(x: size.width - 4, y: midY)
                                )
                            )
                        } else {
                            // Recessed porcelain channel groove
                            ctx.fill(trackPath, with: .color(palette.insetStageSurface))

                            let activeW = max(trackH, thumbX - 4)
                            let activeRect = CGRect(x: 4, y: midY - trackH * 0.5, width: activeW, height: trackH)
                            ctx.fill(
                                Capsule().path(in: activeRect),
                                with: .linearGradient(
                                    Gradient(colors: [
                                        resolvedAccent.opacity(0.64),
                                        resolvedAccent,
                                        palette.isNight ? Color(hex: 0xA8E7D8) : resolvedAccent.opacity(0.92)
                                    ]),
                                    startPoint: CGPoint(x: 4, y: midY),
                                    endPoint: CGPoint(x: size.width - 4, y: midY)
                                )
                            )

                            for th in [TidestoneStage.halfEbbThreshold, TidestoneStage.lowStrandThreshold] {
                                let mx = 4 + CGFloat(th) * (size.width - 8)
                                let passed = clamped >= th
                                let r: CGFloat = increased ? 3.8 : 2.8
                                let dot = CGRect(x: mx - r, y: midY - r, width: r * 2, height: r * 2)
                                ctx.fill(
                                    Path(ellipseIn: dot),
                                    with: .color(passed ? Color.white.opacity(palette.isNight ? 0.86 : 0.94) : palette.secondaryInk.opacity(0.32))
                                )
                            }
                        }

                        // Subtle recessed rim on horizon ribbon
                        ctx.stroke(
                            trackPath,
                            with: .linearGradient(
                                Gradient(colors: [
                                    Color.black.opacity(palette.isNight ? 0.34 : 0.10),
                                    Color.white.opacity(palette.isNight ? 0.12 : 0.68)
                                ]),
                                startPoint: CGPoint(x: size.width * 0.5, y: trackRect.minY),
                                endPoint: CGPoint(x: size.width * 0.5, y: trackRect.maxY)
                            ),
                            lineWidth: 0.75
                        )

                        // Luminous 3D Porcelain Sun / Moon Pearl Indicator
                        let haloR: CGFloat = 13.0
                        ctx.fill(
                            Path(ellipseIn: CGRect(x: thumbX - haloR, y: midY - haloR, width: haloR * 2, height: haloR * 2)),
                            with: .radialGradient(
                                Gradient(colors: [
                                    resolvedAccent.opacity(palette.isNight ? 0.36 : 0.26),
                                    resolvedAccent.opacity(0.0)
                                ]),
                                center: CGPoint(x: thumbX, y: midY),
                                startRadius: 3.0,
                                endRadius: haloR
                            )
                        )

                        let coreR: CGFloat = 7.4
                        let shadowRect = CGRect(x: thumbX - coreR * 0.92, y: midY - coreR * 0.72 + 2.0, width: coreR * 1.84, height: coreR * 1.72)
                        ctx.fill(
                            Path(ellipseIn: shadowRect),
                            with: .color(Color.black.opacity(palette.isNight ? 0.48 : 0.18))
                        )

                        let coreRect = CGRect(x: thumbX - coreR, y: midY - coreR, width: coreR * 2, height: coreR * 2)
                        let pearlMid: Color = palette.isNight
                            ? Color(hex: 0xD8F1E9)
                            : (isAmbientColorStrip ? Color(hex: 0xFDF2DB) : Color(hex: 0xF5FBF8))
                        let pearlEdge: Color = palette.isNight
                            ? Color(hex: 0x6DBCAE)
                            : (isAmbientColorStrip ? Color(hex: 0xE6B97D) : Color(hex: 0xBCE0D6))

                        ctx.fill(
                            Path(ellipseIn: coreRect),
                            with: .radialGradient(
                                Gradient(stops: [
                                    .init(color: Color.white, location: 0.0),
                                    .init(color: pearlMid, location: 0.52),
                                    .init(color: pearlEdge, location: 1.0)
                                ]),
                                center: CGPoint(x: thumbX - coreR * 0.34, y: midY - coreR * 0.34),
                                startRadius: 0.5,
                                endRadius: coreR * 1.35
                            )
                        )
                        ctx.stroke(
                            Path(ellipseIn: coreRect),
                            with: .color(resolvedAccent.opacity(increased ? 1.0 : 0.88)),
                            lineWidth: increased ? 2.4 : 1.55
                        )

                        let glintR: CGFloat = 1.65
                        ctx.fill(
                            Path(ellipseIn: CGRect(x: thumbX - coreR * 0.36 - glintR, y: midY - coreR * 0.36 - glintR, width: glintR * 2, height: glintR * 2)),
                            with: .color(Color.white.opacity(0.95))
                        )
                    }
                    .allowsHitTesting(false)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            guard !isLocked else { return }
                            let next = max(0.0, min(1.0, Double(drag.location.x / w)))
                            onScrub(next)
                        }
                )
            }
            .frame(height: 30)
            .frame(minHeight: ChimmoAffordance.minHitTarget)
            .opacity(isLocked ? 0.88 : 1.0)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(isAmbientColorStrip
                                ? String(localized: "ts_color_strip_vo", defaultValue: "白噪音天光色温滑轨")
                                : String(localized: "ts_ruler_vo_label", defaultValue: "天光进度滑轨"))
            .accessibilityValue("\(Int((clamped * 100).rounded()))%，\(stage.title)，\(stage.exposedStoneCount)/3")
            .accessibilityAdjustableAction { dir in
                guard !isLocked else { return }
                let step = dir == .increment ? 0.10 : -0.10
                onScrub(max(0.0, min(1.0, clamped + step)))
            }

            Text(trailingText)
                .font(ChimmoTypography.controlFixed(size: 11.5, weight: .semibold))
                .foregroundStyle(increased ? palette.primaryInk : palette.secondaryInk)
        }
    }
}

// MARK: - Tactile Visual Fader Row (Symmetric 1-Tap Mute Toggle + Label Switcher + Custom Textured Scrub Bar)

private struct VisualTrioFaderRow: View {
    enum VisualPattern {
        case noise(AcousticWashKind)
        case wave(lobes: Int)
        case music([Double])
    }

    let iconName: String
    let shortLabel: String
    let value: Double
    let accent: Color
    let pattern: VisualPattern
    let palette: ChimmoPalette
    let onToggleMute: () -> Void
    let onLabelTap: () -> Void
    let onValueChange: (Double) -> Void
    let trailingAction: (icon: String, label: String, handler: () -> Void)?
    let toggleAccessibilityLabel: String
    let sliderAccessibilityLabel: String

    @State private var lastEdgeHaptic: Int = 0
    @Environment(\.dynamicTypeSize) private var type

    private var isActive: Bool { value > 0.02 }

    var body: some View {
        HStack(spacing: 8) {
            // Dedicated 1-Tap Symmetric On/Off Power Keycap
            Button(action: onToggleMute) {
                Image(systemName: isActive ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(isActive ? palette.contrastInkOnAccent : palette.secondaryInk)
                    .frame(width: 36, height: 38)
                    .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: isActive, cornerRadius: 11)
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
            .frame(minHeight: ChimmoAffordance.minHitTarget)
            .accessibilityLabel(toggleAccessibilityLabel)
            .accessibilityValue(isActive
                                ? String(localized: "state_on", defaultValue: "已开启")
                                : String(localized: "state_off", defaultValue: "已关闭"))

            // Tactile Sound / Voice Selector Keycap
            Button(action: onLabelTap) {
                HStack(spacing: 4.5) {
                    Image(systemName: iconName)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(isActive ? accent : palette.secondaryInk)
                    Text(shortLabel)
                        .font(ChimmoTypography.control(.caption, weight: .bold))
                        .foregroundStyle(isActive ? palette.primaryInk : palette.secondaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .padding(.horizontal, 9)
                .frame(width: type >= .xxLarge ? 98 : 82, height: 38, alignment: .leading)
                .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: false, cornerRadius: 11)
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
            .frame(minHeight: ChimmoAffordance.minHitTarget)

            GeometryReader { geo in
                let width = max(1, geo.size.width)
                let height = geo.size.height
                let clamped = max(0.0, min(1.0, value))
                let fillW = max(clamped > 0.02 ? 16 : 0, width * CGFloat(clamped))

                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(palette.insetStageSurface)
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(palette.divider, lineWidth: 0.9)
                        )

                    Canvas { ctx, size in
                        let w = size.width
                        let h = size.height
                        let midY = h * 0.5
                        let activeRect = CGRect(x: 0, y: 0, width: fillW, height: h)
                        let pill = RoundedRectangle(cornerRadius: 11, style: .continuous).path(in: activeRect)

                        if clamped > 0.02 {
                            ctx.fill(pill, with: .color(accent.opacity(palette.isNight ? 0.28 : 0.18)))
                        }

                        var clipped = ctx
                        clipped.clip(to: RoundedRectangle(cornerRadius: 11, style: .continuous).path(in: CGRect(origin: .zero, size: size)))

                        switch pattern {
                        case .noise:
                            let count = 14
                            for idx in 0..<count {
                                let x = (CGFloat(idx) + 0.5) / CGFloat(count) * w
                                let inside = x <= fillW
                                let lineH: CGFloat = idx.isMultiple(of: 2) ? 10 : 6
                                var drop = Path()
                                drop.move(to: CGPoint(x: x + 1.5, y: midY - lineH * 0.5))
                                drop.addLine(to: CGPoint(x: x - 1.5, y: midY + lineH * 0.5))
                                clipped.stroke(
                                    drop,
                                    with: .color(inside ? accent.opacity(0.85) : palette.secondaryInk.opacity(0.22)),
                                    style: StrokeStyle(lineWidth: 1.6, lineCap: .round)
                                )
                            }

                        case .wave(let lobes):
                            var wave = Path()
                            let steps = 42
                            let amp = max(2.2, (h * 0.28) * CGFloat(max(0.18, clamped)))
                            for s in 0...steps {
                                let u = CGFloat(s) / CGFloat(steps)
                                let x = u * w
                                let y = midY + sin(u * .pi * 2.0 * CGFloat(lobes)) * amp
                                if s == 0 { wave.move(to: CGPoint(x: x, y: y)) } else { wave.addLine(to: CGPoint(x: x, y: y)) }
                            }
                            clipped.stroke(
                                wave,
                                with: .color(clamped > 0.02 ? accent.opacity(0.82) : palette.secondaryInk.opacity(0.26)),
                                style: StrokeStyle(lineWidth: 1.8, lineCap: .round)
                            )

                        case .music(let points):
                            let count = max(1, points.count)
                            let barW: CGFloat = 3.0
                            for (idx, ptVal) in points.enumerated() {
                                let x = (CGFloat(idx) + 0.5) / CGFloat(count) * w
                                let inside = x <= fillW
                                let barH = max(5.0, (h - 12.0) * CGFloat(ptVal))
                                let rect = CGRect(x: x - barW * 0.5, y: midY - barH * 0.5, width: barW, height: barH)
                                clipped.fill(
                                    Capsule().path(in: rect),
                                    with: .color(inside ? accent.opacity(0.90) : palette.secondaryInk.opacity(0.24))
                                )
                            }
                        }
                    }
                    .allowsHitTesting(false)

                    let thumbX = max(10, min(width - 10, width * CGFloat(clamped)))
                    Capsule()
                        .fill(isActive ? accent : palette.secondaryInk.opacity(0.45))
                        .frame(width: 5, height: max(16, height * 0.52))
                        .position(x: thumbX, y: height * 0.5)
                        .allowsHitTesting(false)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            let raw = Double(drag.location.x / width)
                            let snapped = raw < 0.05 ? 0.0 : min(1.0, raw)
                            onValueChange(snapped)
                            let edge: Int = snapped <= 0.001 ? -1 : (snapped >= 0.99 ? 1 : 0)
                            if edge != 0 && edge != lastEdgeHaptic {
                                lastEdgeHaptic = edge
                                AcousticHapticsEngine.shared.playScrubTick()
                            } else if edge == 0 {
                                lastEdgeHaptic = 0
                            }
                        }
                        .onEnded { _ in
                            lastEdgeHaptic = 0
                        }
                )
            }
            .frame(height: 38)
            .frame(minHeight: ChimmoAffordance.minHitTarget)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(sliderAccessibilityLabel)
            .accessibilityValue("\(Int((value * 100).rounded()))%")
            .accessibilityAdjustableAction { dir in
                let delta = dir == .increment ? 0.15 : -0.15
                onValueChange(max(0.0, min(1.0, value + delta)))
            }

            if let trailing = trailingAction {
                Button(action: trailing.handler) {
                    Image(systemName: trailing.icon)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(accent)
                        .frame(width: 38, height: 38)
                        .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: false, cornerRadius: 11)
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.2))
                .frame(minWidth: 40, minHeight: ChimmoAffordance.minHitTarget)
                .accessibilityLabel(trailing.label)
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 2)
    }
}

// MARK: - Live Hum Capture & Symmetric Vocal Pitch Calibration Sheet

struct HumResonanceSheet: View {
    @ObservedObject var vm: ResonanceViewModel
    @ObservedObject var capturePipeline: HumCapturePipeline
    let palette: ChimmoPalette
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let quickPresets: [(hz: Double, key: String, fallback: String)] = [
        (131.0, "hum_preset_low", "低沉暖音"),
        (174.0, "hum_preset_warm", "柔和中音"),
        (220.0, "hum_preset_soft", "轻柔女声"),
        (256.0, "hum_preset_bright", "清亮高音")
    ]

    var body: some View {
        let accent = palette.celadonAccent

        NavigationStack {
            ZStack {
                AmbientPaperBackdrop(palette: palette, tint: accent)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(String(localized: "hum_sheet_intro", defaultValue: "轻轻哼 2–3 秒任意舒服的单音，本机离线记住你的嗓音高度，让声波贴合你的声音。"))
                            .font(ChimmoTypography.body(.subheadline))
                            .lineSpacing(ChimmoTypography.bodyLineSpacing)
                            .foregroundStyle(palette.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)

                        VStack(spacing: 12) {
                            let animateRipples = capturePipeline.isRecording && !reduceMotion
                            TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !animateRipples)) { timeline in
                                let t = animateRipples ? timeline.date.timeIntervalSinceReferenceDate : 0.0
                                ZStack(alignment: .topTrailing) {
                                    Canvas { ctx, size in
                                        let w = size.width
                                        let h = size.height
                                        let trace = capturePipeline.livePitchTrace
                                        let midY = h * 0.5
                                        let level = capturePipeline.isRecording ? capturePipeline.inputLevel : 0.08

                                        if capturePipeline.isRecording {
                                            let cx = w * 0.5
                                            let cy = midY
                                            let maxRx = w * 0.46
                                            let maxRy = h * 0.44
                                            for ring in 0..<3 {
                                                let phase = (t * 0.55 + Double(ring) / 3.0).truncatingRemainder(dividingBy: 1.0)
                                                let scale = CGFloat(0.22 + phase * 0.78) * CGFloat(0.72 + min(0.55, level * 0.65))
                                                let alpha = (1.0 - phase) * (1.0 - phase) * (0.20 + min(0.28, level * 0.35))
                                                let rx = maxRx * scale
                                                let ry = maxRy * scale
                                                let rect = CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2)
                                                ctx.stroke(Path(ellipseIn: rect), with: .color(accent.opacity(alpha)), lineWidth: 1.3)
                                            }
                                        }

                                        var baseline = Path()
                                        baseline.move(to: CGPoint(x: 10, y: midY))
                                        baseline.addLine(to: CGPoint(x: w - 10, y: midY))
                                        ctx.stroke(baseline, with: .color(palette.divider), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))

                                        if trace.count >= 2 {
                                            var curve = Path()
                                            for (idx, val) in trace.enumerated() {
                                                let x = 12 + (w - 24) * CGFloat(idx) / CGFloat(max(1, trace.count - 1))
                                                let y = h - (14 + CGFloat(val) * (h - 28))
                                                if idx == 0 { curve.move(to: CGPoint(x: x, y: y)) } else { curve.addLine(to: CGPoint(x: x, y: y)) }
                                            }
                                            ctx.stroke(curve, with: .color(accent), style: StrokeStyle(lineWidth: 3.0, lineCap: .round, lineJoin: .round))
                                        } else {
                                            let barCount = 18
                                            for b in 0..<barCount {
                                                let frac = CGFloat(b) / CGFloat(barCount - 1)
                                                let env = sin(frac * .pi)
                                                let bh = max(6.0, (h - 24) * CGFloat(level) * env)
                                                let bx = 14 + frac * (w - 28)
                                                let rect = CGRect(x: bx - 2.5, y: midY - bh * 0.5, width: 5, height: bh)
                                                ctx.fill(Capsule().path(in: rect), with: .color(accent.opacity(capturePipeline.isRecording ? 0.78 : 0.25)))
                                            }
                                        }
                                    }

                                    if capturePipeline.isRecording, let hz = capturePipeline.liveDetectedHz {
                                        Text(String(format: "~%.0f Hz", hz))
                                            .font(ChimmoTypography.metric(.caption2, weight: .bold))
                                            .foregroundStyle(accent)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(Capsule().fill(palette.cardSurface.opacity(0.90)))
                                            .padding(8)
                                    }
                                }
                            }
                            .frame(height: 92)
                            .background(RoundedRectangle(cornerRadius: ChimmoRadius.inner, style: .continuous).fill(palette.insetStageSurface))
                            .accessibilityHidden(true)

                            if !capturePipeline.statusMessage.isEmpty {
                                Text(capturePipeline.statusMessage)
                                    .font(ChimmoTypography.caption(.caption, weight: .medium))
                                    .foregroundStyle(palette.homeAnchor)
                                    .fixedSize(horizontal: false, vertical: true)
                            } else if let msg = vm.humMatchMessage {
                                Text(msg)
                                    .font(ChimmoTypography.control(.caption, weight: .semibold))
                                    .foregroundStyle(accent)
                            }

                            HStack(spacing: 10) {
                                if capturePipeline.isRecording {
                                    Button {
                                        Task {
                                            let matched = await vm.finishHumResonance()
                                            if matched {
                                                dismiss()
                                            }
                                        }
                                    } label: {
                                        Text(String(localized: "hum_btn_finish", defaultValue: "完成匹配"))
                                            .font(ChimmoTypography.control(.subheadline, weight: .bold))
                                            .frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: true))

                                    Button {
                                        vm.cancelHumCapture()
                                    } label: {
                                        Text(String(localized: "action_cancel", defaultValue: "取消"))
                                            .font(ChimmoTypography.control(.subheadline, weight: .bold))
                                    }
                                    .buttonStyle(.chimmoVinyl(palette: palette, tint: palette.secondaryInk, prominent: false))
                                } else {
                                    Button {
                                        vm.beginHumCalibration()
                                    } label: {
                                        Label(
                                            capturePipeline.isStartingCapture
                                                ? String(localized: "hum_btn_starting", defaultValue: "正在准备麦克风...")
                                                : String(localized: "hum_btn_start", defaultValue: "开始轻哼"),
                                            systemImage: "mic.fill"
                                        )
                                        .font(ChimmoTypography.control(.subheadline, weight: .bold))
                                        .frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: true))
                                    .disabled(capturePipeline.isStartingCapture)
                                }
                            }
                        }
                        .padding(16)
                        .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card)

                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(String(localized: "hum_quick_vocal_header", defaultValue: "直接选一种舒服的音高（再次轻点可恢复默认）"))
                                    .font(ChimmoTypography.control(.caption, weight: .bold))
                                    .foregroundStyle(palette.secondaryInk)
                                Spacer()
                                if vm.matchedHumHz != nil {
                                    Button {
                                        vm.clearMatchedHum()
                                    } label: {
                                        Text(String(localized: "hum_reset_default_btn", defaultValue: "恢复默认"))
                                            .font(ChimmoTypography.controlFixed(size: 11.5, weight: .bold))
                                            .foregroundStyle(accent)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: false, isCapsule: true)
                                    }
                                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                                }
                            }

                            ChimmoFlowRow(spacing: 8, lineSpacing: 8) {
                                ForEach(quickPresets, id: \.hz) { preset in
                                    let isPresetOn = vm.isQuickHumPresetActive(preset.hz)
                                    Button {
                                        vm.toggleQuickHumPresetHz(preset.hz)
                                    } label: {
                                        HStack(spacing: 4) {
                                            if isPresetOn {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .font(.caption2.weight(.bold))
                                            }
                                            Text(Bundle.main.localizedString(forKey: preset.key, value: preset.fallback, table: nil))
                                                .font(ChimmoTypography.control(.caption, weight: .bold))
                                        }
                                    }
                                    .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: isPresetOn))
                                    .accessibilityAddTraits(isPresetOn ? .isSelected : [])
                                }
                            }
                        }
                    }
                    .padding(18)
                }
            }
            .navigationTitle(String(localized: "hum_sheet_title", defaultValue: "跟着轻哼调音高"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "action_done", defaultValue: "完成")) {
                        dismiss()
                    }
                    .font(ChimmoTypography.control(.subheadline, weight: .semibold))
                    .frame(minWidth: 44, minHeight: 44)
                }
            }
            .onDisappear {
                if capturePipeline.isRecording || capturePipeline.isStartingCapture {
                    vm.cancelHumCapture()
                }
            }
        }
    }
}

// MARK: - Meadow Keepsake Postcard Sheet (`草甸留影 · 一段时光` 1200x1540 PNG Export)

struct ResonanceCardShareSheet: View {
    @ObservedObject var vm: ResonanceViewModel
    let palette: ChimmoPalette

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    @State private var generatedDate: Date = Date()
    @State private var renderedImage: UIImage? = nil
    @State private var exportedURL: URL? = nil
    @State private var feedbackMessage: String? = nil
    @State private var isSavingPhotos: Bool = false

    private var postcardSpec: ResonanceCardExporter.TidestonePostcardSpec {
        ResonanceCardExporter.TidestonePostcardSpec(
            mode: vm.tidestoneMode,
            ebbProgress: vm.tidestoneEbbProgress,
            durationMinutes: vm.tidestoneFocusMinutes,
            completedCycles: max(1, vm.completedTidesToday),
            washKind: vm.washKind,
            activeSoundTitle: vm.activeMasterTitle,
            inscription: vm.tidestonePostcardInscription,
            isNight: palette.isNight,
            generatedDate: generatedDate
        )
    }

    var body: some View {
        let accent = palette.celadonAccent

        NavigationStack {
            ZStack {
                AmbientPaperBackdrop(palette: palette, tint: accent, weatherWash: vm.washKind)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        Group {
                            if let img = renderedImage {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFit()
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .shadow(color: palette.elevationShadow(dayOpacity: 0.14, nightOpacity: 0.36), radius: 14, y: 6)
                                    .accessibilityLabel(String(localized: "ts_postcard_preview_vo", defaultValue: "咩哞草甸留影卡片预览"))
                            } else {
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(palette.cardSurface)
                                    .aspectRatio(1200.0 / 1540.0, contentMode: .fit)
                                    .overlay(ProgressView().tint(accent))
                            }
                        }
                        .frame(maxHeight: 390)

                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(String(localized: "ts_postcard_note_label", defaultValue: "给此刻留一句话"))
                                    .font(ChimmoTypography.control(.caption, weight: .bold))
                                    .foregroundStyle(palette.primaryInk)
                                Spacer()
                                Text("\(vm.tidestonePostcardInscription.count)/80")
                                    .font(ChimmoTypography.metric(.caption2))
                                    .foregroundStyle(palette.secondaryInk)
                            }

                            TextField(
                                String(localized: "ts_postcard_note_placeholder", defaultValue: "也可以留白。"),
                                text: Binding(
                                    get: { vm.tidestonePostcardInscription },
                                    set: { vm.tidestonePostcardInscription = String($0.prefix(80)) }
                                )
                            )
                            .font(ChimmoTypography.poetic(.subheadline, weight: .regular))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.insetStageSurface))
                        }
                        .padding(14)
                        .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card)

                        if let feedbackMessage {
                            Text(feedbackMessage)
                                .font(ChimmoTypography.control(.caption, weight: .semibold))
                                .foregroundStyle(accent)
                                .multilineTextAlignment(.center)
                        }

                        actionButtons(accent: accent)
                    }
                    .padding(18)
                }
            }
            .navigationTitle(String(localized: "ts_postcard_sheet_title", defaultValue: "草甸留影 · 一段时光"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "action_done", defaultValue: "完成")) {
                        dismiss()
                    }
                    .font(ChimmoTypography.control(.subheadline, weight: .semibold))
                    .frame(minWidth: 44, minHeight: 44)
                }
            }
            .task(id: postcardSpec) {
                let currentSpec = postcardSpec
                let img = await ResonanceCardExporter.renderTidestonePostcardImage(spec: currentSpec)
                guard !Task.isCancelled else { return }
                renderedImage = img
                do {
                    exportedURL = try await ResonanceCardExporter.writePNGFile(
                        from: img,
                        band: vm.selectedBand,
                        date: currentSpec.generatedDate
                    )
                } catch {
                    feedbackMessage = error.localizedDescription
                }
            }
        }
    }

    @ViewBuilder
    private func actionButtons(accent: Color) -> some View {
        let saveBtn = Button {
            guard let img = renderedImage, !isSavingPhotos else { return }
            isSavingPhotos = true
            Task {
                do {
                    try await ResonanceCardExporter.saveImageToPhotos(img)
                    let currentSpec = postcardSpec
                    vm.stats.recordPostcardImprint(
                        ResonanceStatsStore.TidestonePostcardRecord(
                            createdAt: currentSpec.generatedDate,
                            modeRawValue: currentSpec.mode.rawValue,
                            ebbProgress: currentSpec.ebbProgress,
                            durationMinutes: currentSpec.durationMinutes,
                            washRawValue: currentSpec.washKind.rawValue,
                            soundTitle: currentSpec.activeSoundTitle,
                            inscription: currentSpec.inscription,
                            isNight: currentSpec.isNight
                        )
                    )
                    feedbackMessage = String(localized: "card_saved_ok", defaultValue: "已保存到手机相册")
                } catch {
                    feedbackMessage = error.localizedDescription
                }
                isSavingPhotos = false
            }
        } label: {
            Label(
                isSavingPhotos
                    ? String(localized: "card_saving", defaultValue: "保存中...")
                    : String(localized: "ts_postcard_save_btn", defaultValue: "保存留影"),
                systemImage: "square.and.arrow.down"
            )
            .font(ChimmoTypography.control(.subheadline, weight: .bold))
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: true))
        .disabled(renderedImage == nil || isSavingPhotos)

        let shareSlot: AnyView = {
            if let url = exportedURL {
                return AnyView(
                    ShareLink(item: url) {
                        Label(String(localized: "card_share_btn", defaultValue: "分享卡片"), systemImage: "square.and.arrow.up")
                            .font(ChimmoTypography.control(.subheadline, weight: .bold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: false))
                )
            } else {
                return AnyView(
                    Button {} label: {
                        Label(String(localized: "card_share_btn", defaultValue: "分享卡片"), systemImage: "square.and.arrow.up")
                            .font(ChimmoTypography.control(.subheadline, weight: .bold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: false))
                    .disabled(true)
                )
            }
        }()

        if type >= .xxLarge {
            VStack(spacing: 10) {
                saveBtn
                shareSlot
            }
        } else {
            HStack(spacing: 12) {
                saveBtn
                shareSlot
            }
        }
    }
}

// MARK: - 5-Second Visual-First Tactile Intent Picker

struct OnboardingIntentSheet: View {
    @ObservedObject var vm: ResonanceViewModel
    let palette: ChimmoPalette
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let accent = palette.celadonAccent

        ZStack {
            AmbientPaperBackdrop(palette: palette, tint: accent)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            TidestoneBrandCrestView(isNight: palette.isNight, size: 32)
                            Text(String(localized: "onboard_eyebrow", defaultValue: "咩哞 · 100% 本地离线"))
                                .font(ChimmoTypography.control(.caption, weight: .bold))
                                .foregroundStyle(accent)
                        }

                        Text(String(localized: "ts_onboard_title", defaultValue: "留一段时间给手边的事。"))
                            .font(ChimmoTypography.poetic(.title2, weight: .bold))
                            .tracking(0.45)
                            .foregroundStyle(palette.primaryInk)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(String(localized: "ts_onboard_sub", defaultValue: "点选当下心情：用山坡天光与流云感知时间，或开启纯离线白噪音与室内乐。"))
                            .font(ChimmoTypography.body(.subheadline))
                            .lineSpacing(ChimmoTypography.bodyLineSpacing)
                            .foregroundStyle(palette.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 14)

                    VStack(spacing: 10) {
                        intentCard(
                            intent: .focus,
                            icon: "wind",
                            title: String(localized: "ts_onboard_pomo_title", defaultValue: "番茄节律 · 25 分专注"),
                            subtitle: String(localized: "ts_onboard_pomo_sub", defaultValue: "天光专注 · 晴风小憩 · 山风与温暖琴音"),
                            bars: (noise: 0.58, wave: 0.32, music: 0.44),
                            tint: palette.weatherAccent(for: .breezePink)
                        )
                        intentCard(
                            intent: .unwind,
                            icon: "drop.fill",
                            title: String(localized: "onboard_unwind_title", defaultValue: "溪流放空"),
                            subtitle: String(localized: "onboard_unwind_sub", defaultValue: "山涧溪流 · 缓波 · 轻柔大提琴"),
                            bars: (noise: 0.64, wave: 0.32, music: 0.50),
                            tint: palette.weatherAccent(for: .streamWater)
                        )
                        intentCard(
                            intent: .sleep,
                            icon: "cloud.rain.fill",
                            title: String(localized: "onboard_sleep_title", defaultValue: "夜雨伴眠"),
                            subtitle: String(localized: "onboard_sleep_sub", defaultValue: "细雨声 · 极轻慢波 · 温暖钢琴"),
                            bars: (noise: 0.72, wave: 0.30, music: 0.38),
                            tint: palette.weatherAccent(for: .rainBrown)
                        )
                        intentCard(
                            intent: .pureRain,
                            icon: "cloud.bolt.rain.fill",
                            title: String(localized: "onboard_rain_title", defaultValue: "夜雨远雷"),
                            subtitle: String(localized: "onboard_rain_sub", defaultValue: "夜雨配天边远雷 · 纯自然声不加声波"),
                            bars: (noise: 0.78, wave: 0.0, music: 0.0),
                            tint: palette.weatherAccent(for: .distantThunder)
                        )
                    }

                    Button {
                        vm.hasCompletedOnboarding = true
                        dismiss()
                    } label: {
                        Text(String(localized: "onboard_skip", defaultValue: "先自己逛逛"))
                            .font(ChimmoTypography.control(.subheadline, weight: .semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: false))
                    .padding(.top, 4)
                }
                .padding(22)
            }
        }
    }

    private func intentCard(
        intent: ResonanceViewModel.OnboardingIntent,
        icon: String,
        title: String,
        subtitle: String,
        bars: (noise: Double, wave: Double, music: Double),
        tint: Color
    ) -> some View {
        Button {
            vm.applyOnboardingIntent(intent)
            dismiss()
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(tint.opacity(palette.isNight ? 0.22 : 0.13))
                        .frame(width: 44, height: 44)
                    Image(systemName: icon)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(tint)
                }
                VStack(alignment: .leading, spacing: 3.5) {
                    Text(title)
                        .font(ChimmoTypography.title(.headline, weight: .bold))
                        .foregroundStyle(palette.primaryInk)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(subtitle)
                        .font(ChimmoTypography.caption(.caption))
                        .foregroundStyle(palette.secondaryInk)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                MiniTrioBarsView(
                    noise: bars.noise,
                    wave: bars.wave,
                    music: bars.music,
                    noiseColor: tint,
                    waveColor: palette.harmonyWash,
                    musicColor: palette.nightLampGold,
                    trackColor: palette.insetStageSurface
                )
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .chimmoTactileKeycap(palette: palette, tint: tint, isSelected: false, cornerRadius: 16)
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.2))
    }
}

/// Compact 3-bar visual signature (White Noise · Wave · Music) reusable across onboarding, library & mini bar.
public struct MiniTrioBarsView: View {
    public let noise: Double
    public let wave: Double
    public let music: Double
    public let noiseColor: Color
    public let waveColor: Color
    public let musicColor: Color
    public let trackColor: Color
    public var barWidth: CGFloat = 5
    public var barHeight: CGFloat = 24
    public var barSpacing: CGFloat = 4

    public init(
        noise: Double,
        wave: Double,
        music: Double,
        noiseColor: Color,
        waveColor: Color,
        musicColor: Color,
        trackColor: Color,
        barWidth: CGFloat = 5,
        barHeight: CGFloat = 24,
        barSpacing: CGFloat = 4
    ) {
        self.noise = noise
        self.wave = wave
        self.waveColor = waveColor
        self.music = music
        self.noiseColor = noiseColor
        self.musicColor = musicColor
        self.trackColor = trackColor
        self.barWidth = barWidth
        self.barHeight = barHeight
        self.barSpacing = barSpacing
    }

    public var body: some View {
        HStack(alignment: .bottom, spacing: barSpacing) {
            bar(value: noise, color: noiseColor)
            bar(value: wave, color: waveColor)
            bar(value: music, color: musicColor)
        }
        .frame(height: barHeight, alignment: .bottom)
        .accessibilityHidden(true)
    }

    private func bar(value: Double, color: Color) -> some View {
        let clamped = max(0.0, min(1.0, value))
        let minH = max(3, barHeight * 0.22)
        return RoundedRectangle(cornerRadius: barWidth * 0.5, style: .continuous)
            .fill(clamped > 0.02 ? color : trackColor)
            .frame(width: barWidth, height: max(minH, barHeight * CGFloat(clamped)))
    }
}
