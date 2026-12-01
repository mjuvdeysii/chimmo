import SwiftUI

/// Root 3-tab shell: Resonance Field, Sound Library, and Kiln Atelier.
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

    private var bandAccent: Color {
        vm.selectedBand.accentColor(isNight: isNightResolved)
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
                    if vm.isResonancePlaying || vm.isSpecimenPlaying {
                        ResonanceMiniBarDock(vm: vm, palette: palette)
                    }
                }
                .tag(ResonanceTab.library)
                .tabItem {
                    Label(ResonanceTab.library.title, systemImage: ResonanceTab.library.iconName)
                }

            AtelierSettingsView(vm: vm, palette: palette)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if vm.isResonancePlaying || vm.isSpecimenPlaying {
                        ResonanceMiniBarDock(vm: vm, palette: palette)
                    }
                }
                .tag(ResonanceTab.atelier)
                .tabItem {
                    Label(ResonanceTab.atelier.title, systemImage: ResonanceTab.atelier.iconName)
                }
        }
        .tint(bandAccent)
        .preferredColorScheme(vm.appearanceMode.colorScheme)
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
        .fullScreenCover(isPresented: $vm.isNightLampPresented) {
            NightLampTactileSheet(vm: vm)
        }
        .onAppear {
            vm.updateSystemColorScheme(systemScheme)
        }
        .onChange(of: systemScheme) { _, newScheme in
            vm.updateSystemColorScheme(newScheme)
        }
        .onChange(of: scenePhase) { _, newPhase in
            vm.handleScenePhase(newPhase)
        }
    }
}

/// Dock wrapper that feathers scrolling content cleanly behind the floating pill mini-bar and tab bar.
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

/// Compact floating pill playback bar shown on Library and More tabs when sound is active.
private struct ResonanceMiniBar: View {
    @ObservedObject var vm: ResonanceViewModel
    let palette: ChimmoPalette

    var body: some View {
        let bandAccent = vm.selectedBand.accentColor(isNight: palette.isNight)
        let isPlaying = vm.isResonancePlaying || vm.isSpecimenPlaying

        HStack(spacing: 12) {
            Button {
                vm.selectedTab = .field
            } label: {
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(bandAccent.opacity(palette.isNight ? 0.22 : 0.14))
                            .frame(width: 34, height: 34)
                        Circle()
                            .fill(bandAccent)
                            .frame(width: 10, height: 10)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(vm.activeMasterTitle)
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .foregroundStyle(palette.primaryInk)
                            .multilineTextAlignment(.leading)
                            .lineLimit(1)

                        if vm.isSpecimenPlaying {
                            Text(String(localized: "minibar_specimen_playing", defaultValue: "正在试听 · 轻点返回聆听页"))
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(palette.secondaryInk)
                                .multilineTextAlignment(.leading)
                                .lineLimit(1)
                        } else {
                            HStack(alignment: .center, spacing: 6) {
                                MiniTrioBarsView(
                                    noise: vm.noiseLevel,
                                    wave: vm.effectiveWaveLevel,
                                    music: vm.musicLevel,
                                    noiseColor: palette.celadonAccent,
                                    waveColor: bandAccent,
                                    musicColor: palette.nightLampGold,
                                    trackColor: palette.insetStageSurface,
                                    barWidth: 3,
                                    barHeight: 11,
                                    barSpacing: 2.5
                                )

                                Text(vm.selectedBand.shortActionLabel)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(palette.secondaryInk)
                                    .lineLimit(1)
                            }
                        }
                    }
                    Spacer(minLength: 4)
                }
                .frame(minHeight: ChimmoAffordance.minHitTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
            .accessibilityLabel(String(localized: "minibar_jump_vo", defaultValue: "返回聆听页"))
            .accessibilityValue(
                vm.isSpecimenPlaying
                    ? "\(vm.activeMasterTitle) · \(String(localized: "minibar_specimen_playing", defaultValue: "正在试听 · 轻点返回聆听页"))"
                    : "\(vm.activeMasterTitle) · \(vm.selectedBand.shortActionLabel)"
            )

            Button {
                if vm.isSpecimenPlaying {
                    vm.stopSpecimenPlayback()
                } else {
                    vm.toggleResonancePlayback()
                }
            } label: {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(palette.contrastInkOnAccent)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(bandAccent))
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.4))
            .frame(minWidth: ChimmoAffordance.minHitTarget, minHeight: ChimmoAffordance.minHitTarget)
            .accessibilityLabel(isPlaying
                                ? String(localized: "action_pause_sound", defaultValue: "暂停播放")
                                : String(localized: "action_play_sound", defaultValue: "开始播放"))
        }
        .padding(.leading, 10)
        .padding(.trailing, 8)
        .padding(.vertical, 6)
        .background {
            Capsule()
                .fill(palette.cardSurface)
                .shadow(color: palette.elevationShadow(dayOpacity: 0.12, nightOpacity: 0.40), radius: 14, y: 5)
                .overlay(
                    Capsule()
                        .strokeBorder(bandAccent.opacity(palette.isNight ? 0.30 : 0.22), lineWidth: 1)
                )
        }
    }
}
