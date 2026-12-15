import SwiftUI

/// Root 3-tab shell: Listen (聆听), Sound Library (曲库), and Atelier (我的).
public struct ResonanceRootView: View {
    @StateObject private var vm: ResonanceViewModel
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage private var opensWithStars: Bool
    private let preferences: UserDefaults

    public init(preferences: UserDefaults = .standard) {
        self.preferences = preferences
        _opensWithStars = AppStorage(wrappedValue: true, "app.chimmo.star.home.v4", store: preferences)
        _vm = StateObject(wrappedValue: ResonanceViewModel(preferences: preferences))
    }

    private var isNightResolved: Bool {
        vm.resolvedIsNight(systemScheme: systemScheme)
    }

    private var palette: ChimmoPalette {
        ChimmoPalette(isNight: isNightResolved)
    }

    public var body: some View {
        ConcertHost(vm: vm, preferences: preferences, opensWithStars: $opensWithStars,
                    isNight: isNightResolved) {
            player
        }
        .onOpenURL { url in
            guard url.scheme?.lowercased() == "chimmo" else { return }
            opensWithStars = false
            vm.handleDeepLink(url)
        }
        .onAppear {
            vm.updateSystemColorScheme(systemScheme)
            vm.refreshFromSharedWidgetStateIfNewer()
        }
        .onChange(of: systemScheme) { _, newScheme in
            vm.updateSystemColorScheme(newScheme)
        }
        .onChange(of: scenePhase) { _, newPhase in
            vm.handleScenePhase(newPhase)
            if newPhase == .active { vm.refreshFromSharedWidgetStateIfNewer() }
        }
        .onChange(of: vm.isTidestoneFullScreenPresented) { _, _ in
            vm.updateScreenIdleTimerPolicy()
        }
    }

    private var player: some View {
        TabView(selection: $vm.selectedTab) {
            ResonanceFieldView(vm: vm, palette: palette, showStars: { opensWithStars = true })
                .tag(ResonanceTab.field)
                .tabItem {
                    Label(ResonanceTab.field.title, systemImage: ResonanceTab.field.iconName)
                }

            AcousticLibraryView(vm: vm, palette: palette)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    ResonanceMiniBarDock(vm: vm, palette: palette)
                }
                .tag(ResonanceTab.library)
                .tabItem {
                    Label(ResonanceTab.library.title, systemImage: ResonanceTab.library.iconName)
                }

            AtelierSettingsView(vm: vm, palette: palette)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    ResonanceMiniBarDock(vm: vm, palette: palette)
                }
                .tag(ResonanceTab.atelier)
                .tabItem {
                    Label(ResonanceTab.atelier.title, systemImage: ResonanceTab.atelier.iconName)
                }
        }
        .tint(palette.celadonAccent)
        .preferredColorScheme(vm.appearanceMode.colorScheme)
        .sheet(isPresented: $vm.isMusicPickerPresented) {
            ChamberMusicPickerSheet(vm: vm, palette: palette)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $vm.isHumSheetPresented) {
            HumResonanceSheet(vm: vm, capturePipeline: vm.capturePipeline, palette: palette)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $vm.isCardSharePresented) {
            ResonanceCardShareSheet(vm: vm, palette: palette)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $vm.isTidestoneGuidePresented) {
            TidestoneGuideSheet(vm: vm, palette: palette)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .fullScreenCover(isPresented: $vm.isTidestoneFullScreenPresented) {
            TidestoneFullScreenView(vm: vm, palette: palette)
        }
        .fullScreenCover(isPresented: $vm.isNightLampPresented) {
            NightLampTactileSheet(vm: vm)
        }
    }
}

/// Keep one performance when moving between the full player and the stage. Only
/// the visible branch has a Metal surface, and disappearing still ends live notes.
private struct ConcertHost<Player: View>: View {
    @ObservedObject var vm: ResonanceViewModel
    @StateObject private var session: StarPerformance
    @Binding var opensWithStars: Bool
    let isNight: Bool
    let player: () -> Player

    init(vm: ResonanceViewModel, preferences: UserDefaults, opensWithStars: Binding<Bool>,
         isNight: Bool, @ViewBuilder player: @escaping () -> Player) {
        self.vm = vm
        self._session = StateObject(wrappedValue: StarPerformance(vm: vm, preferences: preferences))
        self._opensWithStars = opensWithStars
        self.isNight = isNight
        self.player = player
    }

    var body: some View {
        if opensWithStars, let engine = StarRenderer.shared {
            StarLoomView(engine: engine, vm: vm, session: session, night: isNight) {
                vm.selectedTab = .field
                opensWithStars = false
            }
        } else {
            player()
        }
    }
}

/// Dock wrapper that feathers scrolling content gently behind the floating frosted porcelain glass mini-bar.
private struct ResonanceMiniBarDock: View {
    @ObservedObject var vm: ResonanceViewModel
    let palette: ChimmoPalette

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ResonanceMiniBar(vm: vm, palette: palette)
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 10)
            .background {
                LinearGradient(
                    stops: reduceTransparency
                        ? [
                            .init(color: palette.paper.opacity(0.0), location: 0.0),
                            .init(color: palette.paper.opacity(0.95), location: 0.28),
                            .init(color: palette.paper, location: 1.0)
                        ]
                        : [
                            .init(color: palette.paper.opacity(0.0), location: 0.0),
                            .init(color: palette.paper.opacity(0.42), location: 0.36),
                            .init(color: palette.paper.opacity(0.78), location: 0.72),
                            .init(color: palette.paper.opacity(0.92), location: 1.0)
                        ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea(edges: .bottom)
            }
    }
}

/// Persistent Apple-Music iOS 18 frosted porcelain glass mini-player shown on Library and Atelier tabs.
private struct ResonanceMiniBar: View {
    @ObservedObject var vm: ResonanceViewModel
    let palette: ChimmoPalette

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let dark = palette.isNight
        let increased = (contrast == .increased)
        let seaAccent = vm.isMusicLayerActive ? palette.celadonAccent : palette.weatherAccent(for: vm.washKind)
        let isPlaying = vm.isAnyAudioPlaying
        let musicActive = vm.isMusicLayerActive
        let track = vm.activeTrackDocument

        let artworkIcon: String = musicActive
            ? (track.preferredVoice?.iconName ?? "music.note")
            : vm.washKind.iconName

        let titleText: String = musicActive
            ? track.title
            : vm.activeMasterTitle

        let subtitleText: String = {
            if !isPlaying {
                let paused = String(localized: "player_paused_label", defaultValue: "已暂停")
                if musicActive {
                    return "\(paused) · \(track.composerBadgeLabel)"
                }
                return "\(paused) · \(vm.washKind.title)"
            }
            if musicActive {
                if vm.noiseLevel > 0.02 {
                    return "\(track.composerBadgeLabel) · \(vm.washKind.title)"
                }
                return track.composerBadgeLabel
            }
            return "\(String(localized: "player_pure_nature_badge", defaultValue: "纯自然白噪音")) · \(vm.washKind.title)"
        }()

        HStack(spacing: 4) {
            Button {
                vm.selectedTab = .field
            } label: {
                HStack(spacing: 11) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10.5, style: .continuous)
                            .fill(seaAccent.opacity(dark ? (isPlaying ? 0.26 : 0.20) : (isPlaying ? 0.16 : 0.12)))
                            .overlay {
                                RoundedRectangle(cornerRadius: 10.5, style: .continuous)
                                    .strokeBorder(
                                        Color.white.opacity(dark ? 0.18 : 0.65),
                                        lineWidth: 0.65
                                    )
                            }
                            .frame(width: 38, height: 38)

                        if isPlaying {
                            ChimmoLiveEqualizerBars(
                                isPlaying: true,
                                color: seaAccent,
                                barWidth: 2.6,
                                maxHeight: 14
                            )
                        } else {
                            Image(systemName: artworkIcon)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(seaAccent)
                        }
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(titleText)
                            .font(ChimmoTypography.title(.subheadline, weight: .bold))
                            .foregroundStyle(palette.primaryInk)
                            .multilineTextAlignment(.leading)
                            .lineLimit(1)

                        Text(subtitleText)
                            .font(ChimmoTypography.caption(.caption2, weight: .medium))
                            .foregroundStyle(isPlaying ? seaAccent : palette.secondaryInk)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 2)
                }
                .frame(minHeight: ChimmoAffordance.minHitTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
            .accessibilityLabel(String(localized: "minibar_jump_vo", defaultValue: "返回聆听页"))
            .accessibilityValue("\(titleText)，\(subtitleText)")

            HStack(spacing: 0) {
                Button {
                    vm.togglePrimaryPlayback()
                } label: {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(palette.primaryInk)
                        .offset(x: isPlaying ? 0 : 0.8)
                        .frame(width: ChimmoAffordance.minHitTarget, height: ChimmoAffordance.minHitTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
                .accessibilityLabel(isPlaying
                                    ? String(localized: "action_pause_sound", defaultValue: "暂停播放")
                                    : String(localized: "action_play_sound", defaultValue: "开始播放"))

                Button {
                    vm.playNextTrack(autoPlay: true)
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(palette.primaryInk.opacity(0.86))
                        .frame(width: ChimmoAffordance.minHitTarget, height: ChimmoAffordance.minHitTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
                .accessibilityLabel(String(localized: "action_next_track", defaultValue: "下一首"))
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, 6)
        .padding(.vertical, 6)
        .background {
            ZStack(alignment: .bottom) {
                Group {
                    if reduceTransparency {
                        Capsule()
                            .fill(palette.cardSurface)
                            .overlay {
                                Capsule()
                                    .strokeBorder(
                                        increased
                                            ? seaAccent.opacity(0.75)
                                            : seaAccent.opacity(dark ? 0.34 : 0.22),
                                        lineWidth: increased ? 1.6 : 1.0
                                    )
                            }
                    } else {
                        Capsule()
                            .fill(.ultraThinMaterial)
                            .overlay {
                                Capsule()
                                    .fill(palette.cardSurface.opacity(dark ? 0.56 : 0.72))
                            }
                            .overlay {
                                Capsule()
                                    .strokeBorder(
                                        LinearGradient(
                                            stops: [
                                                .init(
                                                    color: increased
                                                        ? seaAccent.opacity(0.72)
                                                        : Color.white.opacity(dark ? 0.24 : 0.88),
                                                    location: 0.0
                                                ),
                                                .init(
                                                    color: seaAccent.opacity(increased ? 0.56 : (dark ? 0.26 : 0.18)),
                                                    location: 0.55
                                                ),
                                                .init(
                                                    color: seaAccent.opacity(increased ? 0.48 : (dark ? 0.18 : 0.12)),
                                                    location: 1.0
                                                )
                                            ],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        ),
                                        lineWidth: increased ? 1.5 : 0.75
                                    )
                            }
                    }
                }
                .shadow(color: palette.elevationShadow(dayOpacity: 0.055, nightOpacity: 0.28), radius: 3, y: 1)
                .shadow(color: palette.elevationShadow(dayOpacity: 0.11, nightOpacity: 0.42), radius: 16, y: 6)

                if musicActive {
                    MiniBarProgressLine(clock: vm.playbackClock, accent: seaAccent)
                } else if vm.isTimedFocusActive {
                    GeometryReader { geo in
                        let innerW = max(12, geo.size.width - 48)
                        let frac = max(0.0, min(1.0, vm.tidestoneEbbProgress))
                        Capsule()
                            .fill(seaAccent.opacity(0.84))
                            .frame(width: max(8, innerW * CGFloat(frac)), height: 2.0)
                            .offset(x: 24, y: geo.size.height - 3.0)
                    }
                    .allowsHitTesting(false)
                }
            }
        }
    }
}

/// Isolated 1Hz progress bar observer so only this 2pt celadon hairline ticks every second without redrawing ResonanceRootView.
private struct MiniBarProgressLine: View {
    @ObservedObject var clock: TrackPlaybackClock
    let accent: Color

    var body: some View {
        let total = max(1.0, clock.totalDuration)
        let frac = max(0.0, min(1.0, clock.elapsedSeconds / total))

        GeometryReader { geo in
            let innerW = max(12, geo.size.width - 48)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(accent.opacity(0.14))
                    .frame(width: innerW, height: 2.0)
                Capsule()
                    .fill(accent.opacity(0.88))
                    .frame(width: max(6, innerW * CGFloat(frac)), height: 2.0)
            }
            .offset(x: 24, y: geo.size.height - 3.0)
        }
        .allowsHitTesting(false)
    }
}

/// Lightweight reusable 3-bar porcelain equalizer driven purely by implicit SwiftUI scale animations
/// (zero Timer, zero ViewModel redraws, flat calm silhouette when paused or Reduce Motion is enabled).
public struct ChimmoLiveEqualizerBars: View {
    public let isPlaying: Bool
    public let color: Color
    public var barWidth: CGFloat
    public var maxHeight: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPulsing: Bool = false

    public init(
        isPlaying: Bool,
        color: Color,
        barWidth: CGFloat = 2.6,
        maxHeight: CGFloat = 13
    ) {
        self.isPlaying = isPlaying
        self.color = color
        self.barWidth = barWidth
        self.maxHeight = maxHeight
    }

    private var shouldAnimate: Bool {
        isPlaying && !reduceMotion
    }

    private func scaleFraction(for index: Int) -> CGFloat {
        if shouldAnimate {
            switch index {
            case 0: return isPulsing ? 0.94 : 0.28
            case 1: return isPulsing ? 0.34 : 0.98
            default: return isPulsing ? 0.86 : 0.32
            }
        }
        if isPlaying {
            switch index {
            case 0: return 0.56
            case 1: return 0.92
            default: return 0.68
            }
        }
        switch index {
        case 0: return 0.36
        case 1: return 0.58
        default: return 0.44
        }
    }

    private func barAnimation(for index: Int) -> Animation {
        guard shouldAnimate else {
            return .easeOut(duration: 0.18)
        }
        switch index {
        case 0:
            return .easeInOut(duration: 0.50).repeatForever(autoreverses: true)
        case 1:
            return .easeInOut(duration: 0.62).delay(0.08).repeatForever(autoreverses: true)
        default:
            return .easeInOut(duration: 0.44).delay(0.16).repeatForever(autoreverses: true)
        }
    }

    public var body: some View {
        let spacing = max(1.6, barWidth * 0.65)
        HStack(alignment: .bottom, spacing: spacing) {
            ForEach(0..<3, id: \.self) { idx in
                Capsule()
                    .fill(color)
                    .frame(width: barWidth, height: maxHeight)
                    .scaleEffect(x: 1.0, y: scaleFraction(for: idx), anchor: .bottom)
                    .animation(barAnimation(for: idx), value: isPulsing)
            }
        }
        .frame(height: maxHeight, alignment: .bottom)
        .task(id: shouldAnimate) {
            if shouldAnimate {
                isPulsing = false
                await Task.yield()
                guard !Task.isCancelled else { return }
                isPulsing = true
            } else {
                isPulsing = false
            }
        }
        .onDisappear {
            isPulsing = false
        }
        .accessibilityHidden(true)
    }
}
