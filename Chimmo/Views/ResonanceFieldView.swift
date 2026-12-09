import QuartzCore
import SwiftUI
#if os(iOS)
import UIKit
#endif

/// Primary `咩哞 · Mie & Mou` Meadow Skylight Home Sanctuary:
/// Unites the zero-pixel smooth vector picture-book landscape (`山坡与天光`), living Mie & Mou companions,
/// integrated Skylight Horizon Track (`初晴 -> 云漫 -> 暮合`), 6 live weather soundscapes, and unified tactile rhythm console.
public struct ResonanceFieldView: View {
    @ObservedObject public var vm: ResonanceViewModel
    public let palette: ChimmoPalette

    @Namespace private var moodNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.scenePhase) private var scenePhase

    @State private var isMixerExpanded: Bool = false
    @State private var customMinutesDraft: Int = 35

    public init(vm: ResonanceViewModel, palette: ChimmoPalette) {
        self.vm = vm
        self.palette = palette
    }

    private var seaAccent: Color {
        palette.celadonAccent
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
    }

    private var shouldAnimatePlate: Bool {
        !reduceMotion && isForegroundUnoccluded && (vm.isResonancePlaying || vm.tidestonePhase.isRunning)
    }

    private var washDesc: TidestoneWashDescriptor {
        TidestoneWashDescriptor(rawValue: vm.washKind.rawValue) ?? .kilnOvertone
    }

    public var body: some View {
        ZStack {
            AmbientPaperBackdrop(palette: palette, tint: seaAccent, bandAccent: seaAccent)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 15) {
                    mieMouHeaderBar

                    if vm.isSpecimenPlaying {
                        activeSpecimenBanner
                    }

                    meadowSkylightHeroCard

                    naturalSoundPebbleStrip

                    unifiedRhythmAndMixerCard

                    if vm.canUndoTidestoneReset {
                        undoResetBanner
                    }

                    primaryActionRow
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
        }
        .sheet(isPresented: Binding(get: { !vm.hasCompletedOnboarding }, set: { if !$0 { vm.hasCompletedOnboarding = true } })) {
            OnboardingIntentSheet(vm: vm, palette: palette)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $vm.isCustomDurationSheetPresented) {
            customDurationSheet
                .presentationDetents([.height(280)])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: - 1. Original `咩哞 · Mie & Mou` Header with Living Ceramic Duo Badge

    private var mieMouHeaderBar: some View {
        let increased = (contrast == .increased)
        let brandCluster = HStack(spacing: 10) {
            LivingChimmoDuoBadgeView(
                isNight: palette.isNight,
                accentColor: seaAccent,
                melodyActive: vm.isResonancePlaying && vm.musicLevel > 0.02,
                cowAwake: vm.isResonancePlaying || vm.tidestonePhase.isRunning,
                isActiveOnScreen: isForegroundUnoccluded
            )
            .frame(width: 40, height: 32)

            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(String(localized: "ts_brand_short", defaultValue: "咩哞"))
                        .font(.system(.title3, design: .serif).weight(.bold))
                        .foregroundStyle(palette.primaryInk)
                    Text("Mie & Mou")
                        .font(.system(.caption, design: .serif).italic())
                        .foregroundStyle(palette.homeAnchor)
                }
                Text(String(localized: "ts_instrument_subtitle", defaultValue: "山坡天光与离线自然声景"))
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(palette.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)

        let controlsCluster = HStack(spacing: 8) {
            Button {
                vm.isTidestoneGuidePresented = true
            } label: {
                ChimmoCraftMark(.readingGuide, color: palette.primaryInk)
                    .frame(width: 17, height: 17)
                    .frame(width: 40, height: 40)
                    .background(
                        Circle()
                            .fill(palette.cardSurface)
                            .overlay(Circle().strokeBorder(increased ? palette.primaryInk.opacity(0.55) : palette.divider, lineWidth: increased ? 1.5 : 1.0))
                    )
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
            .frame(minWidth: ChimmoAffordance.minHitTarget, minHeight: ChimmoAffordance.minHitTarget)
            .accessibilityLabel(String(localized: "ts_guide_nav_title", defaultValue: "咩哞手记 · 天光与静听"))

            Button {
                vm.isNightLampPresented = true
            } label: {
                ChimmoCraftMark(.nightLampHalo, color: palette.nightLampGold)
                    .frame(width: 18, height: 18)
                    .frame(width: 40, height: 40)
                    .background(
                        Circle()
                            .fill(palette.cardSurface)
                            .overlay(Circle().strokeBorder(increased ? palette.primaryInk.opacity(0.55) : palette.divider, lineWidth: increased ? 1.5 : 1.0))
                    )
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
            .frame(minWidth: ChimmoAffordance.minHitTarget, minHeight: ChimmoAffordance.minHitTarget)
            .accessibilityLabel(String(localized: "field_night_lamp_vo", defaultValue: "开启夜间暗屏模式"))

            Button {
                vm.isTidestoneFullScreenPresented = true
            } label: {
                HStack(spacing: 5) {
                    ChimmoCraftMark(.fullScreenFrame, color: seaAccent)
                        .frame(width: 14, height: 14)
                    Text(String(localized: "ts_fullscreen_short", defaultValue: "满屏"))
                        .font(.system(.caption, design: .serif).weight(.bold))
                        .foregroundStyle(palette.primaryInk)
                        .fixedSize(horizontal: true, vertical: false)
                }
                .padding(.horizontal, 12)
                .frame(minHeight: 40)
                .background(
                    Capsule()
                        .fill(palette.cardSurface)
                        .overlay(Capsule().strokeBorder(increased ? seaAccent : seaAccent.opacity(0.30), lineWidth: increased ? 1.8 : 1.0))
                )
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
            .frame(minHeight: ChimmoAffordance.minHitTarget)
            .accessibilityLabel(String(localized: "ts_fullscreen_open_vo", defaultValue: "进入山坡满屏静观"))
        }

        return Group {
            if TidestoneAccessibilityDescriptor.usesStackedAccessibilityLayout(for: type) {
                VStack(alignment: .leading, spacing: 10) {
                    brandCluster
                    controlsCluster
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: 8) {
                    brandCluster
                    Spacer(minLength: 6)
                    controlsCluster
                }
            }
        }
    }

    private var activeSpecimenBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "music.note")
                .font(.caption.weight(.bold))
                .foregroundStyle(seaAccent)

            Text(String(format: String(localized: "field_specimen_banner_fmt", defaultValue: "正在试听：%@"), vm.activeMasterTitle))
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.primaryInk)
                .lineLimit(1)

            Spacer(minLength: 4)

            Button {
                vm.stopSpecimenPlayback()
            } label: {
                Image(systemName: "pause.circle.fill")
                    .font(.title3)
                    .foregroundStyle(seaAccent)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
            .accessibilityLabel(String(localized: "action_pause_specimen", defaultValue: "停止试听"))
        }
        .padding(.leading, 14)
        .padding(.trailing, 4)
        .frame(minHeight: 44)
        .background(
            Capsule()
                .fill(palette.cardSurface)
                .overlay(Capsule().strokeBorder(seaAccent.opacity(0.28), lineWidth: 1))
        )
    }

    // MARK: - 2. Unified Storybook Meadow Window + Skylight Horizon Track (Zero Cluttered Double-Boxes!)

    private var meadowSkylightHeroCard: some View {
        let stackedAX = TidestoneAccessibilityDescriptor.usesStackedAccessibilityLayout(for: type)

        let revealPill = Group {
            if vm.tidestoneMode != .whiteNoise {
                Button {
                    vm.toggleRevealRemainingTime()
                } label: {
                    HStack(spacing: 4) {
                        ChimmoCraftMark(.sleepTimer, color: vm.isShowingRemainingTime ? palette.homeAnchor : palette.secondaryInk)
                            .frame(width: 13, height: 13)
                        Text(vm.isShowingRemainingTime
                             ? vm.formattedRemainingMinutesLabel
                             : String(localized: "ts_reveal_time", defaultValue: "看余时"))
                            .font(.system(.caption, design: .serif).weight(.semibold).monospacedDigit())
                            .foregroundStyle(vm.isShowingRemainingTime ? palette.homeAnchor : palette.secondaryInk)
                    }
                    .padding(.horizontal, 10)
                    .frame(minHeight: 34)
                    .background(
                        Capsule()
                            .fill(palette.insetStageSurface)
                            .overlay(Capsule().strokeBorder(contrast == .increased ? palette.primaryInk.opacity(0.45) : Color.clear, lineWidth: 1.3))
                    )
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
            }
        }

        return VStack(alignment: .leading, spacing: 12) {
            // Living Smooth Vector Picture-Book Meadow Window
            TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !shouldAnimatePlate)) { timeline in
                let phaseT = shouldAnimatePlate ? timeline.date.timeIntervalSinceReferenceDate : 0.0

                ZStack(alignment: .top) {
                    TidestonePlateCanvasView(
                        ebbProgress: vm.tidestoneEbbProgress,
                        isNight: palette.isNight,
                        phaseTime: phaseT,
                        wash: washDesc,
                        isPlaying: vm.isResonancePlaying,
                        compactDetail: false,
                        deckledClip: true,
                        audioEnergy: vm.liveAcousticEnergy
                    )
                    .aspectRatio(1440.0 / 980.0, contentMode: .fit)
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(Color.white.opacity(palette.isNight ? 0.10 : 0.42), lineWidth: 1)
                    )

                    // Floating translucent skylight status & full-screen cue atop sky
                    HStack(spacing: 8) {
                        HStack(spacing: 6) {
                            TidestoneThreeStonesGlyph(
                                exposedCount: vm.currentTidestoneStage.exposedStoneCount,
                                accent: Color(hex: 0xFAF8F1),
                                submergedColor: Color.white.opacity(0.32)
                            )
                            .frame(width: 18, height: 13)

                            Text("\(vm.tidestoneStageHeadline) · \(vm.currentTidestoneStage.compactReading)")
                                .font(.system(size: 11.5, weight: .semibold, design: .serif))
                                .foregroundStyle(Color(hex: 0xFAF8F1))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.black.opacity(0.28)))

                        Spacer(minLength: 6)

                        HStack(spacing: 4) {
                            ChimmoCraftMark(.fullScreenFrame, color: Color(hex: 0xFAF8F1))
                                .frame(width: 11, height: 11)
                            Text(String(localized: "ts_ambient_label", defaultValue: "满屏静观"))
                                .font(.system(size: 11, weight: .semibold, design: .serif))
                                .foregroundStyle(Color(hex: 0xFAF8F1))
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.black.opacity(0.28)))
                    }
                    .padding(12)
                    .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                vm.isTidestoneFullScreenPresented = true
            }
            .onLongPressGesture(minimumDuration: 0.55) {
                vm.triggerGentleMusicalSpark()
            }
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
                    showRemaining: vm.isShowingRemainingTime
                )
            )
            .accessibilityHint(String(localized: "ts_plate_vo_hint", defaultValue: "轻点进入满屏静观模式，长按弹奏一缕轻柔琴声"))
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

            // Story Caption & Optional Remaining-Time Disclosure
            if stackedAX {
                VStack(alignment: .leading, spacing: 8) {
                    Text(vm.tidestoneReadingDescription)
                        .font(.system(.footnote, design: .serif))
                        .foregroundStyle(palette.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                    revealPill
                }
                .padding(.horizontal, 4)
            } else {
                HStack(alignment: .center, spacing: 8) {
                    Text(vm.tidestoneReadingDescription)
                        .font(.system(.footnote, design: .serif))
                        .foregroundStyle(palette.secondaryInk)
                        .lineLimit(1)

                    Spacer(minLength: 6)

                    revealPill
                }
                .padding(.horizontal, 4)
            }

            // Poetic Skylight Horizon Track (`初晴` -> `云漫` -> `暮合`, replacing dense caliper ruler!)
            TidestoneRulerControl(
                progress: vm.tidestoneEbbProgress,
                isLocked: vm.isTidestoneRulerLocked,
                palette: palette,
                onScrub: { next in
                    vm.scrubTidestoneRuler(to: next)
                }
            )
            .padding(.horizontal, 4)
        }
        .padding(11)
        .chimmoAtelierCard(palette: palette, radius: 26)
    }

    // MARK: - 3. Six Live Weather & Natural Sound Stones (`细雨 · 溪流 · 山风 · 远雷 · 海浪 · 白噪`)

    @ViewBuilder
    private var naturalSoundPebbleStrip: some View {
        let increased = (contrast == .increased)
        let columnsCount = TidestoneAccessibilityDescriptor.naturalPebbleColumnCount(for: type)
        let stackedAX = TidestoneAccessibilityDescriptor.usesStackedAccessibilityLayout(for: type)

        let pebbles = ForEach(AcousticWashKind.allCases) { kind in
            let selected = (vm.washKind == kind && vm.noiseLevel > 0.02)

            Button {
                withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.78)) {
                    vm.selectWashKind(kind)
                }
            } label: {
                VStack(spacing: 4) {
                    Image(systemName: kind.iconName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(selected ? palette.contrastInkOnAccent : seaAccent)
                    Text(kind.title)
                        .font(.system(.caption2, design: .serif).weight(.bold))
                        .foregroundStyle(selected ? palette.contrastInkOnAccent : palette.primaryInk)
                        .lineLimit(stackedAX ? 2 : 1)
                        .minimumScaleFactor(0.75)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
                .frame(minHeight: 50)
                .padding(.horizontal, 4)
                .padding(.vertical, stackedAX ? 6 : 0)
                .background {
                    if selected {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(seaAccent)
                            .matchedGeometryEffect(id: "ActiveMoodPill", in: moodNamespace)
                            .shadow(color: palette.elevationShadow(dayOpacity: 0.14, nightOpacity: 0.28), radius: 6, y: 2)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(increased ? palette.primaryInk : Color.clear, lineWidth: increased ? 2.0 : 0)
                            )
                    } else {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(palette.cardSurface)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(increased ? palette.primaryInk.opacity(0.32) : palette.divider, lineWidth: increased ? 1.2 : 0.8)
                            )
                    }
                }
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
            .accessibilityLabel(kind.title)
            .accessibilityAddTraits(selected ? .isSelected : [])
        }

        if columnsCount < 6 {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: columnsCount), spacing: 7) {
                pebbles
            }
        } else {
            HStack(spacing: 6) {
                pebbles
            }
        }
    }

    // MARK: - 4. Unified Rhythm & Acoustic Layer Console (Mode + Span + Collapsible 3-Track Mixer in One Clean Card)

    private var unifiedRhythmAndMixerCard: some View {
        let stackedAX = TidestoneAccessibilityDescriptor.usesStackedAccessibilityLayout(for: type)
        let wrapChips = type >= .xxLarge

        let modeButtons = ForEach(TidestoneMode.allCases) { mode in
            let selected = (vm.tidestoneMode == mode)
            Button {
                withAnimation(reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.8)) {
                    vm.selectTidestoneMode(mode, autoStart: false)
                }
            } label: {
                Text(mode.title)
                    .font(.system(.caption, design: .serif).weight(.bold))
                    .foregroundStyle(selected ? palette.contrastInkOnAccent : palette.primaryInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 38)
                    .padding(.horizontal, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(selected ? seaAccent : Color.clear)
                    )
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
            .accessibilityAddTraits(selected ? .isSelected : [])
        }

        return VStack(alignment: .leading, spacing: 12) {
            Group {
                if stackedAX {
                    VStack(spacing: 6) { modeButtons }
                } else {
                    HStack(spacing: 6) { modeButtons }
                }
            }
            .padding(4)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(palette.insetStageSurface))

            switch vm.tidestoneMode {
            case .focus:
                let focusChips = Group {
                    ForEach([10, 25, 45], id: \.self) { mins in
                        let active = (!vm.isDemo24sActive && vm.tidestoneFocusMinutes == mins)
                        Button {
                            vm.setFocusDuration(minutes: mins)
                        } label: {
                            Text("\(mins)")
                                .font(.system(.subheadline, design: .serif).weight(.bold).monospacedDigit())
                                .foregroundStyle(active ? palette.contrastInkOnAccent : palette.primaryInk)
                                .padding(.horizontal, 10)
                                .frame(minWidth: 42, minHeight: 36)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(active ? palette.homeAnchor : palette.insetStageSurface)
                                )
                        }
                        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                    }

                    let isCustom = (!vm.isDemo24sActive && ![10, 25, 45].contains(vm.tidestoneFocusMinutes))
                    Button {
                        customMinutesDraft = vm.tidestoneFocusMinutes
                        vm.isCustomDurationSheetPresented = true
                    } label: {
                        Text(isCustom ? "\(vm.tidestoneFocusMinutes)m" : String(localized: "ts_duration_custom", defaultValue: "自定"))
                            .font(.system(.caption, design: .serif).weight(.bold).monospacedDigit())
                            .foregroundStyle(isCustom ? palette.contrastInkOnAccent : palette.primaryInk)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 36)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(isCustom ? palette.homeAnchor : palette.insetStageSurface)
                            )
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))

                    Button {
                        vm.startTidestoneDemo24Seconds()
                    } label: {
                        Text(String(localized: "ts_demo_24s", defaultValue: "24秒试映"))
                            .font(.system(.caption2, design: .serif).weight(.semibold))
                            .foregroundStyle(vm.isDemo24sActive ? palette.homeAnchor : palette.secondaryInk)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 36)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(vm.isDemo24sActive ? palette.homeAnchor : palette.divider, lineWidth: contrast == .increased ? 1.6 : 1)
                            )
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                }

                if wrapChips {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(String(localized: "ts_duration_legend", defaultValue: "留多久 / 分钟"))
                            .font(.system(.caption, design: .serif))
                            .foregroundStyle(palette.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                        ChimmoFlowRow(spacing: 8, lineSpacing: 8) { focusChips }
                    }
                } else {
                    HStack(spacing: 8) {
                        Text(String(localized: "ts_duration_legend", defaultValue: "留多久 / 分钟"))
                            .font(.system(.caption, design: .serif))
                            .foregroundStyle(palette.secondaryInk)
                        Spacer(minLength: 4)
                        focusChips
                    }
                }

            case .pomodoro:
                let pomoPresets = ForEach(TidestonePomodoroPreset.all) { preset in
                    let active = (vm.tidestonePomodoroPresetID == preset.id)
                    Button {
                        vm.selectPomodoroPreset(preset)
                    } label: {
                        VStack(spacing: 2) {
                            Text(preset.badgeLabel)
                                .font(.system(.subheadline, design: .serif).weight(.bold).monospacedDigit())
                            Text(preset.detailLabel)
                                .font(.caption2.weight(.medium))
                                .lineLimit(stackedAX ? nil : 1)
                                .minimumScaleFactor(0.8)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .foregroundStyle(active ? palette.contrastInkOnAccent : palette.primaryInk)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 6)
                        .frame(minHeight: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(active ? palette.homeAnchor : palette.insetStageSurface)
                        )
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                }

                VStack(alignment: .leading, spacing: 8) {
                    if stackedAX {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(String(localized: "ts_pomo_legend", defaultValue: "专注天光 · 晴风小憩（分钟）"))
                                .font(.system(.caption, design: .serif))
                                .foregroundStyle(palette.secondaryInk)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(String(
                                format: String(localized: "ts_pomo_status_fmt", defaultValue: "第 %lld/%lld 节 · 今日已完成 %lld 节"),
                                Int64(vm.pomodoroCycleIndex),
                                Int64(vm.totalPomodoroCycles),
                                Int64(vm.completedTidesToday)
                            ))
                            .font(.system(.caption2, design: .rounded).weight(.semibold).monospacedDigit())
                            .foregroundStyle(palette.homeAnchor)
                            .fixedSize(horizontal: false, vertical: true)
                        }
                        VStack(spacing: 8) { pomoPresets }
                    } else {
                        HStack {
                            Text(String(localized: "ts_pomo_legend", defaultValue: "专注天光 · 晴风小憩（分钟）"))
                                .font(.system(.caption, design: .serif))
                                .foregroundStyle(palette.secondaryInk)
                            Spacer()
                            Text(String(
                                format: String(localized: "ts_pomo_status_fmt", defaultValue: "第 %lld/%lld 节 · 今日已完成 %lld 节"),
                                Int64(vm.pomodoroCycleIndex),
                                Int64(vm.totalPomodoroCycles),
                                Int64(vm.completedTidesToday)
                            ))
                            .font(.system(.caption2, design: .rounded).weight(.semibold).monospacedDigit())
                            .foregroundStyle(palette.homeAnchor)
                        }
                        HStack(spacing: 8) { pomoPresets }
                    }
                }

            case .whiteNoise:
                let wnChips = ForEach([0, 15, 30, 60], id: \.self) { mins in
                    let selected = (mins == 0 ? vm.sleepTimerMinutes == nil : vm.sleepTimerMinutes == mins)
                    Button {
                        vm.setSleepTimer(minutes: mins == 0 ? nil : mins)
                    } label: {
                        Text(mins == 0
                             ? String(localized: "ts_wn_endless", defaultValue: "常伴")
                             : "\(mins)m")
                            .font(.system(.caption, design: .serif).weight(.bold).monospacedDigit())
                            .foregroundStyle(selected ? palette.contrastInkOnAccent : palette.primaryInk)
                            .padding(.horizontal, 11)
                            .frame(minHeight: 36)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(selected ? seaAccent : palette.insetStageSurface)
                            )
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                }

                if wrapChips {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(String(localized: "ts_wn_legend", defaultValue: "常伴模式 · 可选渐弱停止"))
                            .font(.system(.caption, design: .serif))
                            .foregroundStyle(palette.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                        ChimmoFlowRow(spacing: 8, lineSpacing: 8) { wnChips }
                    }
                } else {
                    HStack(spacing: 8) {
                        Text(String(localized: "ts_wn_legend", defaultValue: "常伴模式 · 可选渐弱停止"))
                            .font(.system(.caption, design: .serif))
                            .foregroundStyle(palette.secondaryInk)
                        Spacer(minLength: 4)
                        wnChips
                    }
                }
            }

            Divider().overlay(palette.divider)

            // Integrated Collapsible 3-Track Acoustic Layer Drawer
            Button {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
                    isMixerExpanded.toggle()
                }
            } label: {
                HStack(spacing: 10) {
                    MiniTrioBarsView(
                        noise: vm.noiseLevel,
                        wave: vm.effectiveWaveLevel,
                        music: vm.musicLevel,
                        noiseColor: seaAccent,
                        waveColor: bandAccent,
                        musicColor: palette.nightLampGold,
                        trackColor: palette.insetStageSurface,
                        barWidth: 4,
                        barHeight: 15,
                        barSpacing: 3
                    )

                    Text(String(localized: "ts_mixer_summary_title", defaultValue: "声景层次细调"))
                        .font(.system(.caption, design: .serif).weight(.bold))
                        .foregroundStyle(palette.primaryInk)

                    Text(vm.activeMasterTitle)
                        .font(.caption)
                        .foregroundStyle(palette.secondaryInk)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    Image(systemName: isMixerExpanded ? "chevron.up" : "slider.horizontal.3")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(palette.secondaryInk)
                }
                .frame(minHeight: 36)
                .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.6))

            if isMixerExpanded {
                VStack(spacing: 4) {
                    VisualTrioFaderRow(
                        iconName: vm.washKind.iconName,
                        shortLabel: vm.washKind.title,
                        value: vm.noiseLevel,
                        accent: seaAccent,
                        pattern: .noise(vm.washKind),
                        palette: palette,
                        onIconTap: { vm.cycleWashKind() },
                        onValueChange: { vm.setNoiseLevel($0, autoStart: true) },
                        trailingAction: nil,
                        iconAccessibilityLabel: String(format: String(localized: "trio_noise_switch_vo", defaultValue: "切换自然声，当前：%@"), vm.washKind.title),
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
                        onIconTap: { vm.cycleWaveMood() },
                        onValueChange: { vm.setWaveLevel($0, autoStart: true) },
                        trailingAction: (
                            icon: "mic.fill",
                            label: String(localized: "hum_sheet_title", defaultValue: "跟着轻哼调音高"),
                            handler: { vm.isHumSheetPresented = true }
                        ),
                        iconAccessibilityLabel: String(
                            format: String(localized: "trio_wave_switch_vo", defaultValue: "切换柔和声波节奏，当前：%@"),
                            vm.selectedBand.shortActionLabel
                        ),
                        sliderAccessibilityLabel: String(localized: "trio_wave_label", defaultValue: "声波强度")
                    )

                    VisualTrioFaderRow(
                        iconName: "music.note",
                        shortLabel: vm.currentMusicCapsule.shortName,
                        value: vm.musicLevel,
                        accent: palette.nightLampGold,
                        pattern: .music(vm.currentMusicCapsule.sparklinePoints),
                        palette: palette,
                        onIconTap: { vm.cycleMusicTrack() },
                        onValueChange: { vm.setMusicLevel($0, autoStart: true) },
                        trailingAction: (
                            icon: "sparkles",
                            label: String(localized: "trio_spark_vo", defaultValue: "弹一串轻柔琴声"),
                            handler: { vm.triggerGentleMusicalSpark() }
                        ),
                        iconAccessibilityLabel: String(format: String(localized: "trio_music_switch_vo", defaultValue: "切换轻音乐，当前：%@"), vm.currentMusicCapsule.shortName),
                        sliderAccessibilityLabel: String(localized: "trio_music_label", defaultValue: "轻音乐音量")
                    )
                }
                .padding(.horizontal, -8)
            }
        }
        .padding(14)
        .chimmoAtelierCard(palette: palette, radius: 22)
    }

    // MARK: - 5. Non-Modal 5-Second Undo & Primary Bottom Action Row

    private var undoResetBanner: some View {
        HStack(spacing: 10) {
            ChimmoCraftMark(.appearanceDial, color: palette.homeAnchor)
                .frame(width: 16, height: 16)
            Text(String(localized: "ts_undo_reset_msg", defaultValue: "已回到初晴晨光"))
                .font(.system(.caption, design: .serif).weight(.medium))
                .foregroundStyle(palette.primaryInk)
            Spacer(minLength: 8)
            Button {
                vm.undoResetTidestone()
            } label: {
                Text(String(localized: "ts_undo_action", defaultValue: "撤销"))
                    .font(.system(.caption, design: .serif).weight(.bold))
                    .foregroundStyle(seaAccent)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 34)
                    .background(Capsule().fill(palette.insetStageSurface))
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .frame(minHeight: 44)
        .background(
            Capsule()
                .fill(palette.cardSurface)
                .overlay(Capsule().strokeBorder(palette.homeAnchor.opacity(0.32), lineWidth: 1))
        )
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    private var primaryActionRow: some View {
        let isRunning: Bool = (vm.tidestoneMode == .whiteNoise) ? vm.isResonancePlaying : vm.tidestonePhase.isRunning
        let increased = (contrast == .increased)
        let stackedAX = TidestoneAccessibilityDescriptor.usesStackedAccessibilityLayout(for: type)
        let primaryLabel: String = {
            if isRunning {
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

        let primaryButton = Button {
            vm.toggleTidestoneSession()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: isRunning ? "pause.fill" : "play.fill")
                    .font(.body.weight(.bold))
                Text(primaryLabel)
                    .font(.system(.headline, design: .serif).weight(.bold))
                    .lineLimit(stackedAX ? 2 : 1)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, stackedAX ? 10 : 0)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 52)
            .foregroundStyle(palette.contrastInkOnAccent)
            .background(
                Capsule()
                    .fill(seaAccent)
                    .shadow(color: seaAccent.opacity(palette.isNight ? 0.28 : 0.20), radius: 10, y: 4)
                    .overlay(Capsule().strokeBorder(increased ? palette.primaryInk : Color.clear, lineWidth: increased ? 2.0 : 0))
            )
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.4))

        let secondaryButtons = HStack(spacing: 10) {
            if vm.tidestoneMode != .whiteNoise && (vm.tidestonePhase.isPaused || vm.tidestonePhase == .completedStrand) {
                Button {
                    vm.resetTidestoneToFullTide()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(palette.primaryInk)
                        .frame(width: 50, height: 52)
                        .background(Capsule().fill(palette.cardSurface))
                        .overlay(Capsule().strokeBorder(increased ? palette.primaryInk.opacity(0.65) : palette.divider, lineWidth: increased ? 1.8 : 1))
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
                .accessibilityLabel(String(localized: "ts_reset_tide_vo", defaultValue: "重置回初晴晨光"))
            }

            Button {
                vm.isCardSharePresented = true
            } label: {
                HStack(spacing: 6) {
                    ChimmoCraftMark(.cardSeal, color: palette.homeAnchor)
                        .frame(width: 17, height: 17)
                    Text(String(localized: "ts_imprint_now", defaultValue: "留影"))
                        .font(.system(.subheadline, design: .serif).weight(.bold))
                        .foregroundStyle(palette.primaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 16)
                .frame(maxWidth: stackedAX ? .infinity : nil)
                .frame(minHeight: 52)
                .background(Capsule().fill(palette.cardSurface))
                .overlay(Capsule().strokeBorder(increased ? palette.primaryInk.opacity(0.65) : palette.divider, lineWidth: increased ? 1.8 : 1))
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.2))
            .accessibilityLabel(String(localized: "ts_imprint_vo", defaultValue: "记下此刻草甸留影卡片"))
        }

        return Group {
            if stackedAX {
                VStack(spacing: 10) {
                    primaryButton
                    secondaryButtons
                }
            } else {
                HStack(spacing: 10) {
                    primaryButton
                    secondaryButtons
                }
            }
        }
    }

    // MARK: - Custom Focus Duration Sheet (1-180 Minutes)

    private var customDurationSheet: some View {
        NavigationStack {
            ZStack {
                palette.paper.ignoresSafeArea()
                VStack(spacing: 18) {
                    Text(String(localized: "ts_custom_sheet_desc", defaultValue: "设定一段专注天光（1 至 180 分钟）"))
                        .font(.system(.subheadline, design: .serif))
                        .foregroundStyle(palette.secondaryInk)

                    Stepper(value: $customMinutesDraft, in: 1...180, step: 5) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("\(customMinutesDraft)")
                                .font(.system(size: 36, weight: .bold, design: .serif).monospacedDigit())
                                .foregroundStyle(palette.primaryInk)
                            Text(String(localized: "stat_minutes", defaultValue: "累计分钟").replacingOccurrences(of: "累计", with: ""))
                                .font(.subheadline)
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
                            .font(.system(.headline, design: .serif).weight(.bold))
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
                }
            }
        }
    }
}

// MARK: - Smooth Skylight Horizon Track (`初晴` <-> `云漫` <-> `暮合`, replacing dense 50-tick caliper ruler)

public struct TidestoneRulerControl: View {
    public let progress: Double
    public let isLocked: Bool
    public let palette: ChimmoPalette
    public let onScrub: (Double) -> Void

    @Environment(\.colorSchemeContrast) private var contrast

    public init(
        progress: Double,
        isLocked: Bool,
        palette: ChimmoPalette,
        onScrub: @escaping (Double) -> Void
    ) {
        self.progress = progress
        self.isLocked = isLocked
        self.palette = palette
        self.onScrub = onScrub
    }

    public var body: some View {
        let clamped = progress.isFinite ? max(0.0, min(1.0, progress)) : 0.0
        let increased = (contrast == .increased)
        let stage = TidestoneStage.from(ebbProgress: clamped)

        HStack(spacing: 10) {
            Text(String(localized: "ts_stage_flood", defaultValue: "初晴"))
                .font(.system(.caption2, design: .serif).weight(.semibold))
                .foregroundStyle(increased ? palette.primaryInk : palette.secondaryInk)

            GeometryReader { geo in
                let w = max(1, geo.size.width)
                let h = geo.size.height
                let midY = h * 0.5
                let thumbX = max(8, min(w - 8, CGFloat(clamped) * w))

                ZStack {
                    Canvas { ctx, size in
                        let trackH: CGFloat = increased ? 6.0 : 4.5
                        let trackRect = CGRect(x: 4, y: midY - trackH * 0.5, width: max(2, size.width - 8), height: trackH)
                        ctx.fill(
                            Capsule().path(in: trackRect),
                            with: .color(palette.insetStageSurface)
                        )

                        let activeW = max(trackH, thumbX - 4)
                        let activeRect = CGRect(x: 4, y: midY - trackH * 0.5, width: activeW, height: trackH)
                        ctx.fill(
                            Capsule().path(in: activeRect),
                            with: .linearGradient(
                                Gradient(colors: [palette.celadonAccent, palette.homeAnchor]),
                                startPoint: CGPoint(x: 4, y: midY),
                                endPoint: CGPoint(x: size.width - 4, y: midY)
                            )
                        )

                        // Milestone pearls at Mid-Sky Cloud Drift (38%) and Amber Dusk (82%)
                        for th in [TidestoneStage.halfEbbThreshold, TidestoneStage.lowStrandThreshold] {
                            let mx = 4 + CGFloat(th) * (size.width - 8)
                            let passed = clamped >= th
                            let r: CGFloat = increased ? 4.2 : 3.2
                            let dot = CGRect(x: mx - r, y: midY - r, width: r * 2, height: r * 2)
                            ctx.fill(
                                Path(ellipseIn: dot),
                                with: .color(passed ? palette.cardSurface : palette.secondaryInk.opacity(0.35))
                            )
                        }

                        // Warm glowing Skylight Sun-Pearl Thumb
                        let haloR: CGFloat = 10.5
                        ctx.fill(
                            Path(ellipseIn: CGRect(x: thumbX - haloR, y: midY - haloR, width: haloR * 2, height: haloR * 2)),
                            with: .color(palette.homeAnchor.opacity(palette.isNight ? 0.28 : 0.18))
                        )
                        let coreR: CGFloat = 6.2
                        let coreRect = CGRect(x: thumbX - coreR, y: midY - coreR, width: coreR * 2, height: coreR * 2)
                        ctx.fill(Path(ellipseIn: coreRect), with: .color(palette.cardSurface))
                        ctx.stroke(
                            Path(ellipseIn: coreRect),
                            with: .color(palette.homeAnchor),
                            lineWidth: increased ? 2.8 : 2.2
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
            .accessibilityLabel(String(localized: "ts_ruler_vo_label", defaultValue: "天光进度滑轨"))
            .accessibilityValue("\(Int((clamped * 100).rounded()))%，\(stage.title)，\(stage.exposedStoneCount)/3")
            .accessibilityAdjustableAction { dir in
                guard !isLocked else { return }
                let step = dir == .increment ? 0.10 : -0.10
                onScrub(max(0.0, min(1.0, clamped + step)))
            }

            Text(String(localized: "ts_stage_strand", defaultValue: "暮合"))
                .font(.system(.caption2, design: .serif).weight(.semibold))
                .foregroundStyle(increased ? palette.primaryInk : palette.secondaryInk)
        }
    }
}

// MARK: - Tactile Visual Fader Row (Icon Switcher + Custom Textured Scrub Bar)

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
    let onIconTap: () -> Void
    let onValueChange: (Double) -> Void
    let trailingAction: (icon: String, label: String, handler: () -> Void)?
    let iconAccessibilityLabel: String
    let sliderAccessibilityLabel: String

    @State private var lastEdgeHaptic: Int = 0
    @Environment(\.dynamicTypeSize) private var type

    private var isActive: Bool { value > 0.02 }

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onIconTap) {
                HStack(spacing: 5) {
                    Image(systemName: iconName)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(isActive ? accent : palette.secondaryInk)
                    Text(shortLabel)
                        .font(.system(.caption, design: .rounded).weight(.bold))
                        .foregroundStyle(isActive ? palette.primaryInk : palette.secondaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .padding(.horizontal, 10)
                .frame(width: type >= .xxLarge ? 98 : 80, height: 38, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(isActive ? accent.opacity(palette.isNight ? 0.18 : 0.11) : palette.insetStageSurface)
                )
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
            .frame(minHeight: ChimmoAffordance.minHitTarget)
            .accessibilityLabel(iconAccessibilityLabel)

            GeometryReader { geo in
                let width = max(1, geo.size.width)
                let height = geo.size.height
                let clamped = max(0.0, min(1.0, value))
                let fillW = max(clamped > 0.02 ? 16 : 0, width * CGFloat(clamped))

                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(palette.insetStageSurface)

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
                            let count = 16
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
                            let steps = 48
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
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(accent)
                        .frame(width: 38, height: 38)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(accent.opacity(palette.isNight ? 0.18 : 0.11))
                        )
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.2))
                .frame(minWidth: 40, minHeight: ChimmoAffordance.minHitTarget)
                .accessibilityLabel(trailing.label)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
    }
}

// MARK: - Live Hum Capture & Root Calibration Sheet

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
                            .font(.subheadline)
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
                                            .font(.system(.caption2, design: .serif).weight(.bold).monospacedDigit())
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
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(palette.homeAnchor)
                                    .fixedSize(horizontal: false, vertical: true)
                            } else if let msg = vm.humMatchMessage {
                                Text(msg)
                                    .font(.caption.weight(.semibold))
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
                                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                                            .frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: true))

                                    Button {
                                        vm.cancelHumCapture()
                                    } label: {
                                        Text(String(localized: "action_cancel", defaultValue: "取消"))
                                            .font(.system(.subheadline, design: .rounded).weight(.bold))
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
                                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                                        .frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: true))
                                    .disabled(capturePipeline.isStartingCapture)
                                }
                            }
                        }
                        .padding(16)
                        .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card)

                        VStack(alignment: .leading, spacing: 8) {
                            Text(String(localized: "hum_quick_vocal_header", defaultValue: "直接选一种舒服的音高（无需麦克风）"))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(palette.secondaryInk)

                            ChimmoFlowRow(spacing: 8, lineSpacing: 8) {
                                ForEach(quickPresets, id: \.hz) { preset in
                                    Button {
                                        vm.applyQuickHumPresetHz(preset.hz)
                                        dismiss()
                                    } label: {
                                        Text(Bundle.main.localizedString(forKey: preset.key, value: preset.fallback, table: nil))
                                            .font(.system(.caption, design: .rounded).weight(.bold))
                                    }
                                    .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: false))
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

// MARK: - Meadow Keepsake Postcard Sheet (`草甸留影 · 一段时光的留印` 1200x1540 PNG Export)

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
                AmbientPaperBackdrop(palette: palette, tint: accent)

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
                                    .font(.system(.caption, design: .serif).weight(.bold))
                                    .foregroundStyle(palette.primaryInk)
                                Spacer()
                                Text("\(vm.tidestonePostcardInscription.count)/80")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(palette.secondaryInk)
                            }

                            TextField(
                                String(localized: "ts_postcard_note_placeholder", defaultValue: "也可以留白。"),
                                text: Binding(
                                    get: { vm.tidestonePostcardInscription },
                                    set: { vm.tidestonePostcardInscription = String($0.prefix(80)) }
                                )
                            )
                            .font(.system(.subheadline, design: .serif))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.insetStageSurface))
                        }
                        .padding(14)
                        .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card)

                        if let feedbackMessage {
                            Text(feedbackMessage)
                                .font(.caption.weight(.semibold))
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
            .font(.system(.subheadline, design: .serif).weight(.bold))
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: true))
        .disabled(renderedImage == nil || isSavingPhotos)

        let shareSlot: AnyView = {
            if let url = exportedURL {
                return AnyView(
                    ShareLink(item: url) {
                        Label(String(localized: "card_share_btn", defaultValue: "分享卡片"), systemImage: "square.and.arrow.up")
                            .font(.system(.subheadline, design: .serif).weight(.bold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.chimmoVinyl(palette: palette, tint: accent, prominent: false))
                )
            } else {
                return AnyView(
                    Button {} label: {
                        Label(String(localized: "card_share_btn", defaultValue: "分享卡片"), systemImage: "square.and.arrow.up")
                            .font(.system(.subheadline, design: .serif).weight(.bold))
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

// MARK: - 5-Second Visual-First Intent Picker

struct OnboardingIntentSheet: View {
    @ObservedObject var vm: ResonanceViewModel
    let palette: ChimmoPalette
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let accent = palette.celadonAccent

        ZStack {
            AmbientPaperBackdrop(palette: palette, tint: accent)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            ChimmoDuoBadgeView(isNight: palette.isNight, accentColor: accent, melodyActive: true, cowAwake: true)
                                .frame(width: 40, height: 32)
                            Text(String(localized: "onboard_eyebrow", defaultValue: "咩哞 · 100% 本地离线"))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(accent)
                        }

                        Text(String(localized: "ts_onboard_title", defaultValue: "留一段时间给手边的事。"))
                            .font(.system(.title2, design: .serif).weight(.bold))
                            .foregroundStyle(palette.primaryInk)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(String(localized: "ts_onboard_sub", defaultValue: "点选当下场景：用山坡天光与流云感知时间，或开启纯离线白噪音与室内乐。"))
                            .font(.subheadline)
                            .foregroundStyle(palette.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 8)

                    VStack(spacing: 12) {
                        intentCard(
                            intent: .focus,
                            icon: "sun.haze.fill",
                            title: String(localized: "ts_onboard_pomo_title", defaultValue: "番茄节律 · 25 分专注"),
                            subtitle: String(localized: "ts_onboard_pomo_sub", defaultValue: "天光专注 · 晴风小憩 · 山风与温暖琴音"),
                            bars: (noise: 0.58, wave: 0.32, music: 0.44),
                            tint: accent
                        )
                        intentCard(
                            intent: .unwind,
                            icon: "drop.fill",
                            title: String(localized: "onboard_unwind_title", defaultValue: "溪流放空"),
                            subtitle: String(localized: "onboard_unwind_sub", defaultValue: "山涧溪流 · 缓波 · 轻柔大提琴"),
                            bars: (noise: 0.64, wave: 0.32, music: 0.50),
                            tint: palette.homeAnchor
                        )
                        intentCard(
                            intent: .sleep,
                            icon: "cloud.rain.fill",
                            title: String(localized: "onboard_sleep_title", defaultValue: "夜雨伴眠"),
                            subtitle: String(localized: "onboard_sleep_sub", defaultValue: "细雨声 · 极轻慢波 · 温暖钢琴"),
                            bars: (noise: 0.72, wave: 0.30, music: 0.38),
                            tint: BrainwaveBand.delta.accentColor(isNight: palette.isNight)
                        )
                        intentCard(
                            intent: .pureRain,
                            icon: "cloud.bolt.rain.fill",
                            title: String(localized: "onboard_rain_title", defaultValue: "夜雨远雷"),
                            subtitle: String(localized: "onboard_rain_sub", defaultValue: "夜雨配天边远雷 · 纯自然声不加声波"),
                            bars: (noise: 0.78, wave: 0.0, music: 0.0),
                            tint: BrainwaveBand.gamma.accentColor(isNight: palette.isNight)
                        )
                    }

                    Button {
                        vm.hasCompletedOnboarding = true
                        dismiss()
                    } label: {
                        Text(String(localized: "onboard_skip", defaultValue: "先自己逛逛"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.secondaryInk)
                            .frame(maxWidth: .infinity, minHeight: ChimmoAffordance.minHitTarget)
                    }
                    .padding(.top, 2)
                }
                .padding(20)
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
                        .fill(tint.opacity(palette.isNight ? 0.22 : 0.14))
                        .frame(width: 46, height: 46)
                    Image(systemName: icon)
                        .font(.body.weight(.bold))
                        .foregroundStyle(tint)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(.headline, design: .serif).weight(.bold))
                        .foregroundStyle(palette.primaryInk)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(palette.secondaryInk)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                MiniTrioBarsView(
                    noise: bars.noise,
                    wave: bars.wave,
                    music: bars.music,
                    noiseColor: palette.celadonAccent,
                    waveColor: tint,
                    musicColor: palette.nightLampGold,
                    trackColor: palette.insetStageSurface
                )
            }
            .padding(14)
            .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card, tint: tint)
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
        self.music = music
        self.noiseColor = noiseColor
        self.waveColor = waveColor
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
