import SwiftUI

/// Root 3-tab shell: Listen (聆听), Sound Library (曲库), and Atelier (我的).
public struct ResonanceRootView: View {
    @StateObject private var vm: ResonanceViewModel
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.scenePhase) private var scenePhase

    public init(preferences: UserDefaults = .standard) {
        _vm = StateObject(wrappedValue: ResonanceViewModel(preferences: preferences))
    }

    private var isNightResolved: Bool {
        vm.resolvedIsNight(systemScheme: systemScheme)
    }

    private var palette: ChimmoPalette {
        ChimmoPalette(isNight: isNightResolved)
    }

    public var body: some View {
        TabView(selection: $vm.selectedTab) {
            ResonanceFieldView(vm: vm, palette: palette)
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
        .onOpenURL { url in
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
            if newPhase == .active {
                vm.refreshFromSharedWidgetStateIfNewer()
            }
        }
        .onChange(of: vm.isTidestoneFullScreenPresented) { _, _ in
            vm.updateScreenIdleTimerPolicy()
        }
    }
}

/// Dock wrapper that feathers scrolling content cleanly behind the floating Mint-Celadon pill mini-bar.
private struct ResonanceMiniBarDock: View {
    @ObservedObject var vm: ResonanceViewModel
    let palette: ChimmoPalette

    var body: some View {
        ResonanceMiniBar(vm: vm, palette: palette)
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 10)
            .background {
                LinearGradient(
                    stops: [
                        .init(color: palette.paper.opacity(0.0), location: 0.0),
                        .init(color: palette.paper.opacity(0.92), location: 0.24),
                        .init(color: palette.paper, location: 0.45),
                        .init(color: palette.paper, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea(edges: .bottom)
            }
    }
}

/// Persistent Apple-Music style Mint-Celadon porcelain mini-player shown on Library and Atelier tabs.
private struct ResonanceMiniBar: View {
    @ObservedObject var vm: ResonanceViewModel
    let palette: ChimmoPalette

    var body: some View {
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

        HStack(spacing: 8) {
            Button {
                vm.selectedTab = .field
            } label: {
                HStack(spacing: 11) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        seaAccent.opacity(palette.isNight ? 0.28 : 0.16),
                                        seaAccent.opacity(palette.isNight ? 0.14 : 0.08)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .strokeBorder(
                                        LinearGradient(
                                            colors: [
                                                Color.white.opacity(palette.isNight ? 0.22 : 0.78),
                                                seaAccent.opacity(0.24)
                                            ],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        ),
                                        lineWidth: 0.85
                                    )
                            )
                            .frame(width: 38, height: 38)

                        Image(systemName: artworkIcon)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(seaAccent)
                    }

                    VStack(alignment: .leading, spacing: 2.5) {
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
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
            .accessibilityLabel(String(localized: "minibar_jump_vo", defaultValue: "返回聆听页"))
            .accessibilityValue("\(titleText)，\(subtitleText)")

            Button {
                vm.togglePrimaryPlayback()
            } label: {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(palette.contrastInkOnAccent)
                    .offset(x: isPlaying ? 0 : 0.8)
                    .frame(width: 38, height: 38)
                    .chimmoTactileKeycap(palette: palette, tint: seaAccent, isSelected: true, isCapsule: true)
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.2))
            .frame(minWidth: ChimmoAffordance.minHitTarget, minHeight: ChimmoAffordance.minHitTarget)
            .accessibilityLabel(isPlaying
                                ? String(localized: "action_pause_sound", defaultValue: "暂停播放")
                                : String(localized: "action_play_sound", defaultValue: "开始播放"))

            Button {
                vm.playNextTrack(autoPlay: true)
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(palette.primaryInk)
                    .frame(width: 36, height: 36)
                    .chimmoTactileKeycap(palette: palette, tint: seaAccent, isSelected: false, isCapsule: true)
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
            .frame(minWidth: ChimmoAffordance.minHitTarget, minHeight: ChimmoAffordance.minHitTarget)
            .accessibilityLabel(String(localized: "action_next_track", defaultValue: "下一首"))
        }
        .padding(.leading, 10)
        .padding(.trailing, 8)
        .padding(.vertical, 6)
        .background {
            ZStack(alignment: .bottom) {
                Capsule()
                    .fill(palette.cardSurface)
                    .shadow(color: palette.elevationShadow(dayOpacity: 0.12, nightOpacity: 0.38), radius: 14, y: 5)
                    .overlay(
                        Capsule()
                            .strokeBorder(seaAccent.opacity(palette.isNight ? 0.32 : 0.24), lineWidth: 1.1)
                    )

                if musicActive {
                    MiniBarProgressLine(clock: vm.playbackClock, accent: seaAccent)
                } else if vm.isTimedFocusActive {
                    GeometryReader { geo in
                        let innerW = max(12, geo.size.width - 48)
                        let frac = max(0.0, min(1.0, vm.tidestoneEbbProgress))
                        Capsule()
                            .fill(seaAccent.opacity(0.80))
                            .frame(width: max(8, innerW * CGFloat(frac)), height: 2.5)
                            .offset(x: 24, y: geo.size.height - 3.5)
                    }
                    .allowsHitTesting(false)
                }
            }
        }
    }
}

/// Isolated 1Hz progress bar observer so only this 2.5pt hairline ticks every second without redrawing ResonanceRootView.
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
                    .frame(width: innerW, height: 2.5)
                Capsule()
                    .fill(accent.opacity(0.86))
                    .frame(width: max(6, innerW * CGFloat(frac)), height: 2.5)
            }
            .offset(x: 24, y: geo.size.height - 3.5)
        }
        .allowsHitTesting(false)
    }
}
