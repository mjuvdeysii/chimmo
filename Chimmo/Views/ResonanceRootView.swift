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
                    if vm.isResonancePlaying || vm.isSpecimenPlaying || vm.tidestonePhase.isRunning {
                        ResonanceMiniBarDock(vm: vm, palette: palette)
                    }
                }
                .tag(ResonanceTab.library)
                .tabItem {
                    Label(ResonanceTab.library.title, systemImage: ResonanceTab.library.iconName)
                }

            AtelierSettingsView(vm: vm, palette: palette)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if vm.isResonancePlaying || vm.isSpecimenPlaying || vm.tidestonePhase.isRunning {
                        ResonanceMiniBarDock(vm: vm, palette: palette)
                    }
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

/// Compact floating Mint-Celadon porcelain playback bar shown on Library and Atelier tabs.
private struct ResonanceMiniBar: View {
    @ObservedObject var vm: ResonanceViewModel
    let palette: ChimmoPalette

    private func formatMMSS(_ seconds: Double) -> String {
        let s = max(0, Int(seconds.rounded()))
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    var body: some View {
        let seaAccent = palette.weatherAccent(for: vm.washKind)
        let isPlaying = vm.isResonancePlaying || vm.isSpecimenPlaying
        let progressFraction: Double? = {
            if vm.isSpecimenPlaying, let spec = vm.activeSpecimen {
                return max(0.0, min(1.0, vm.specimenElapsedSeconds / max(1.0, spec.totalDuration)))
            }
            if vm.tidestoneMode != .whiteNoise && (vm.tidestonePhase.isRunning || vm.tidestonePhase.isPaused) {
                return max(0.0, min(1.0, vm.tidestoneEbbProgress))
            }
            return nil
        }()

        HStack(spacing: 8) {
            Button {
                vm.selectedTab = .field
            } label: {
                HStack(spacing: 11) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(seaAccent.opacity(palette.isNight ? 0.22 : 0.12))
                            .frame(width: 38, height: 38)
                        TidestoneThreeStonesGlyph(
                            exposedCount: vm.currentTidestoneStage.exposedStoneCount,
                            accent: seaAccent,
                            submergedColor: palette.divider
                        )
                        .frame(width: 22, height: 17)
                    }

                    VStack(alignment: .leading, spacing: 2.5) {
                        Text(vm.isSpecimenPlaying ? vm.activeMasterTitle : "\(vm.tidestoneStageHeadline) · \(vm.activeMasterTitle)")
                            .font(ChimmoTypography.title(.subheadline, weight: .bold))
                            .foregroundStyle(palette.primaryInk)
                            .multilineTextAlignment(.leading)
                            .lineLimit(1)

                        if vm.isSpecimenPlaying, let spec = vm.activeSpecimen {
                            Text("\(spec.preferredVoice?.label ?? "室内乐") · \(formatMMSS(vm.specimenElapsedSeconds))/\(spec.formattedDurationLabel)")
                                .font(ChimmoTypography.metricFixed(size: 11, weight: .semibold))
                                .foregroundStyle(seaAccent)
                                .lineLimit(1)
                        } else {
                            HStack(alignment: .center, spacing: 6) {
                                MiniTrioBarsView(
                                    noise: vm.noiseLevel,
                                    wave: vm.effectiveWaveLevel,
                                    music: vm.musicLevel,
                                    noiseColor: seaAccent,
                                    waveColor: palette.harmonyWash,
                                    musicColor: palette.nightLampGold,
                                    trackColor: palette.insetStageSurface,
                                    barWidth: 3,
                                    barHeight: 11,
                                    barSpacing: 2.5
                                )

                                Text(vm.musicLevel > 0.02
                                     ? "\(vm.tidestoneMode.shortTitle) · \(vm.currentAmbientSpecimen.shortDisplayTitle)"
                                     : vm.tidestoneMode.title)
                                    .font(ChimmoTypography.caption(.caption2, weight: .medium))
                                    .foregroundStyle(palette.secondaryInk)
                                    .lineLimit(1)
                            }
                        }
                    }
                    Spacer(minLength: 2)
                }
                .frame(minHeight: ChimmoAffordance.minHitTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
            .accessibilityLabel(String(localized: "minibar_jump_vo", defaultValue: "返回聆听页"))

            if vm.isSpecimenPlaying {
                Button {
                    vm.cycleSpecimenAudition(step: -1)
                } label: {
                    Image(systemName: "backward.end.fill")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(palette.primaryInk)
                        .frame(width: 34, height: 34)
                        .chimmoTactileKeycap(palette: palette, tint: seaAccent, isSelected: false, isCapsule: true)
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
                .frame(minWidth: 34, minHeight: ChimmoAffordance.minHitTarget)
                .accessibilityLabel(String(localized: "action_prev_track", defaultValue: "上一首"))

                Button {
                    vm.cycleSpecimenAudition(step: 1)
                } label: {
                    Image(systemName: "forward.end.fill")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(seaAccent)
                        .frame(width: 34, height: 34)
                        .chimmoTactileKeycap(palette: palette, tint: seaAccent, isSelected: false, isCapsule: true)
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
                .frame(minWidth: 34, minHeight: ChimmoAffordance.minHitTarget)
                .accessibilityLabel(String(localized: "action_next_track", defaultValue: "下一首"))
            }

            Button {
                if vm.isSpecimenPlaying {
                    vm.stopSpecimenPlayback()
                } else {
                    vm.toggleTidestoneSession()
                }
            } label: {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(palette.contrastInkOnAccent)
                    .frame(width: 40, height: 40)
                    .chimmoTactileKeycap(palette: palette, tint: seaAccent, isSelected: true, isCapsule: true)
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.3))
            .frame(minWidth: ChimmoAffordance.minHitTarget, minHeight: ChimmoAffordance.minHitTarget)
            .accessibilityLabel(isPlaying
                                ? String(localized: "action_pause_sound", defaultValue: "暂停播放")
                                : String(localized: "action_play_sound", defaultValue: "开始播放"))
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

                if let frac = progressFraction {
                    GeometryReader { geo in
                        let innerW = max(12, geo.size.width - 48)
                        Capsule()
                            .fill(seaAccent.opacity(0.80))
                            .frame(width: max(8, innerW * CGFloat(frac)), height: 2.4)
                            .offset(x: 24, y: geo.size.height - 3.4)
                    }
                    .allowsHitTesting(false)
                }
            }
        }
    }
}
