import SwiftUI

/// Sound Library Tab (Tab 2):
/// Benchmarked to (Not Boring) Weather x Apple Music Classical x Things 3 —
/// Mint-Celadon porcelain whitespace, Dual-Voice typography (poetic serif circadian quote + soft rounded controls + breathable prose),
/// 2.5D tactile filter & layer buttons, and universal symmetric On/Off toggles.
public struct AcousticLibraryView: View {
    @ObservedObject public var vm: ResonanceViewModel
    public let palette: ChimmoPalette

    @State private var searchText: String = ""
    @State private var selectedFilter: LibraryFilter = .all
    @State private var currentHour: Int = Calendar.current.component(.hour, from: Date())
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.scenePhase) private var scenePhase

    public enum LibraryFilter: String, CaseIterable, Identifiable {
        case all
        case favorites
        case morning
        case afternoon
        case evening
        case midnight

        public var id: String { rawValue }

        public var label: String {
            switch self {
            case .all: return String(localized: "lib_filter_all", defaultValue: "全部场景")
            case .favorites: return String(localized: "lib_filter_fav", defaultValue: "已收藏")
            case .morning: return String(localized: "lib_filter_morning", defaultValue: "晨间")
            case .afternoon: return String(localized: "lib_filter_afternoon", defaultValue: "午后")
            case .evening: return String(localized: "lib_filter_evening", defaultValue: "傍晚")
            case .midnight: return String(localized: "lib_filter_midnight", defaultValue: "深夜")
            }
        }
    }

    public init(vm: ResonanceViewModel, palette: ChimmoPalette) {
        self.vm = vm
        self.palette = palette
    }

    private var filteredPresets: [ResonancePreset] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return ResonancePreset.all.filter { preset in
            switch selectedFilter {
            case .all: break
            case .favorites:
                if !vm.stats.isFavorite(preset.id) { return false }
            case .morning:
                if preset.hourWindow != .morning { return false }
            case .afternoon:
                if preset.hourWindow != .afternoon { return false }
            case .evening:
                if preset.hourWindow != .evening { return false }
            case .midnight:
                if preset.hourWindow != .midnight { return false }
            }
            if !query.isEmpty {
                return preset.title.localizedCaseInsensitiveContains(query)
                    || preset.subtitle.localizedCaseInsensitiveContains(query)
                    || preset.band.title.localizedCaseInsensitiveContains(query)
                    || preset.band.chineseSubtitle.localizedCaseInsensitiveContains(query)
            }
            return true
        }
    }

    private var filteredCapsules: [FrissonCapsule] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return FrissonCapsule.all.filter { cap in
            if query.isEmpty { return true }
            return cap.title.localizedCaseInsensitiveContains(query)
                || cap.subtitle.localizedCaseInsensitiveContains(query)
                || cap.frissonNote.localizedCaseInsensitiveContains(query)
                || cap.badgeTag.localizedCaseInsensitiveContains(query)
        }
    }

    public var body: some View {
        let accent = palette.celadonAccent

        NavigationStack {
            ZStack {
                AmbientPaperBackdrop(palette: palette, tint: accent, weatherWash: vm.washKind)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 22) {
                        quickPlayHeroBar(accent: accent)

                        if !vm.favoriteTrackDocuments.isEmpty {
                            trackCarouselSection(
                                title: String(localized: "lib_fav_tracks_title", defaultValue: "我喜欢的乐曲"),
                                tracks: vm.favoriteTrackDocuments,
                                accent: accent,
                                sectionTint: palette.homeAnchor
                            )
                        }

                        if !vm.recentTrackDocuments.isEmpty {
                            trackCarouselSection(
                                title: String(localized: "lib_recent_tracks_title", defaultValue: "最近播放"),
                                tracks: vm.recentTrackDocuments,
                                accent: accent,
                                sectionTint: accent
                            )
                        }

                        instrumentsGridSection(accent: accent)

                        archiveEntrySection(accent: accent)

                        circadianSpotlight(accent: accent)

                        VStack(alignment: .leading, spacing: 14) {
                            filterRibbon(accent: accent)
                            presetsSection(accent: accent)
                        }

                        frissonCapsulesSection(accent: accent)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 96)
                }
            }
            .navigationTitle(String(localized: "tab_library", defaultValue: "曲库"))
            .navigationBarTitleDisplayMode(.large)
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .automatic),
                prompt: String(localized: "lib_search_prompt", defaultValue: "搜索氛围或轻音乐")
            )
            .onAppear {
                currentHour = Calendar.current.component(.hour, from: Date())
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    currentHour = Calendar.current.component(.hour, from: Date())
                }
            }
        }
    }

    // MARK: - Top Music-Library Quick-Play Hero Bar (Play All & Shuffle)

    @ViewBuilder
    private func quickPlayHeroBar(accent: Color) -> some View {
        let playAllBtn = Button {
            vm.playAllMusicInOrder()
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "play.fill")
                    .font(.subheadline.weight(.bold))
                Text(String(localized: "player_play_all", defaultValue: "全部播放"))
                    .font(ChimmoTypography.control(.subheadline, weight: .bold))
                    .lineLimit(1)
            }
            .foregroundStyle(palette.contrastInkOnAccent)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 46)
            .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: true, isCapsule: true)
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.2))

        let shuffleAllBtn = Button {
            vm.shufflePlayAllMusic()
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "shuffle")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(accent)
                Text(String(localized: "player_shuffle_all", defaultValue: "随机播放"))
                    .font(ChimmoTypography.control(.subheadline, weight: .bold))
                    .foregroundStyle(palette.primaryInk)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 46)
            .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: false, isCapsule: true)
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.2))

        if type.isAccessibilitySize {
            VStack(spacing: 10) {
                playAllBtn
                shuffleAllBtn
            }
        } else {
            HStack(spacing: 12) {
                playAllBtn
                shuffleAllBtn
            }
        }
    }

    // MARK: - Recently Played & Favorites Horizontal Porcelain Carousels

    private func trackCarouselSection(
        title: String,
        tracks: [MelodyDocument],
        accent: Color,
        sectionTint: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ChimmoSectionTitle(
                title: title,
                detail: String(format: String(localized: "lib_instrument_count_fmt", defaultValue: "%lld 首"), Int64(tracks.count)),
                isNight: palette.isNight,
                tint: sectionTint
            )

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 11) {
                    ForEach(tracks) { doc in
                        carouselTrackCard(doc, accent: accent, sectionTint: sectionTint)
                    }
                }
                .padding(.horizontal, 2)
                .padding(.vertical, 3)
            }
        }
    }

    private func carouselTrackCard(
        _ doc: MelodyDocument,
        accent: Color,
        sectionTint: Color
    ) -> some View {
        let isCurrent = vm.isMusicLayerActive && vm.activeTrackDocument.specimenKey == doc.specimenKey
        let isPlayingThis = isCurrent && vm.isAnyAudioPlaying
        let voice = doc.preferredVoice ?? .concertPiano
        let cardTint = isCurrent ? accent : sectionTint

        return Button {
            vm.toggleTrackPlayPause(doc)
        } label: {
            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .center, spacing: 8) {
                    ZStack {
                        Circle()
                            .fill(
                                isCurrent
                                    ? LinearGradient(
                                        colors: [accent.opacity(0.88), accent],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                    : LinearGradient(
                                        colors: [
                                            cardTint.opacity(palette.isNight ? 0.26 : 0.16),
                                            cardTint.opacity(palette.isNight ? 0.14 : 0.08)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                            )
                            .frame(width: 32, height: 32)
                        Image(systemName: isPlayingThis ? "pause.fill" : voice.iconName)
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(isCurrent ? palette.contrastInkOnAccent : cardTint)
                    }

                    Spacer(minLength: 4)

                    if isPlayingThis {
                        ChimmoLiveEqualizerBars(
                            isPlaying: true,
                            color: accent,
                            barWidth: 2.4,
                            maxHeight: 12
                        )
                    } else {
                        Text(doc.formattedDurationLabel)
                            .font(ChimmoTypography.metricFixed(size: 10.5, weight: .semibold))
                            .foregroundStyle(palette.secondaryInk)
                    }
                }

                VStack(alignment: .leading, spacing: 2.5) {
                    Text(doc.shortDisplayTitle)
                        .font(ChimmoTypography.title(.subheadline, weight: isCurrent ? .bold : .semibold))
                        .foregroundStyle(isCurrent ? accent : palette.primaryInk)
                        .lineLimit(1)
                        .multilineTextAlignment(.leading)

                    Text(doc.composerBadgeLabel)
                        .font(ChimmoTypography.caption(.caption))
                        .foregroundStyle(palette.secondaryInk)
                        .lineLimit(1)
                        .multilineTextAlignment(.leading)
                }

                HStack(alignment: .center, spacing: 6) {
                    Text(voice.label)
                        .font(ChimmoTypography.controlFixed(size: 10.5, weight: .semibold))
                        .foregroundStyle(cardTint)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    MiniMelodySparkline(
                        points: doc.sparklinePoints,
                        color: isCurrent ? accent : palette.secondaryInk.opacity(0.42),
                        isPlaying: isPlayingThis
                    )
                    .frame(width: 28, height: 14)
                }
            }
            .padding(12)
            .frame(width: type.isAccessibilitySize ? 196 : 158, alignment: .leading)
            .chimmoTactileKeycap(
                palette: palette,
                tint: cardTint,
                isSelected: false,
                cornerRadius: 16
            )
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
        .accessibilityLabel("\(doc.title)，\(voice.label)，\(doc.formattedDurationLabel)")
        .accessibilityValue(
            isPlayingThis
                ? String(localized: "state_playing", defaultValue: "正在播放")
                : (isCurrent ? String(localized: "player_paused_label", defaultValue: "已暂停") : "")
        )
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }

    // MARK: - Browse by Instrument (`按乐器漫游`) 2x2 Tactile Porcelain Grid

    private func instrumentTint(for voice: MelodyVoice) -> Color {
        switch voice {
        case .concertPiano: return palette.celadonAccent
        case .singingCello: return palette.homeAnchor
        case .liquidHarp: return palette.harmonyWash
        case .celestaGlass: return palette.nightLampGold
        }
    }

    private func instrumentsGridSection(accent: Color) -> some View {
        let columns: [GridItem] = type.isAccessibilitySize
            ? [GridItem(.flexible())]
            : [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

        return VStack(alignment: .leading, spacing: 10) {
            ChimmoSectionTitle(
                title: String(localized: "lib_instruments_title", defaultValue: "按乐器漫游"),
                detail: nil,
                isNight: palette.isNight,
                tint: accent
            )

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(MelodyVoice.allCases) { voice in
                    let voiceTint = instrumentTint(for: voice)
                    let count = SpecimenLibrary.all.filter { ($0.preferredVoice ?? .concertPiano) == voice }.count
                    let isVoicePlaying = vm.isMusicLayerActive
                        && vm.isAnyAudioPlaying
                        && (vm.activeTrackDocument.preferredVoice ?? .concertPiano) == voice

                    NavigationLink {
                        SpecimenArchiveSheet(vm: vm, palette: palette, initialVoice: voice)
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .center, spacing: 8) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: [
                                                    voiceTint.opacity(palette.isNight ? 0.28 : 0.16),
                                                    voiceTint.opacity(palette.isNight ? 0.14 : 0.08)
                                                ],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .strokeBorder(
                                                    Color.white.opacity(palette.isNight ? 0.18 : 0.72),
                                                    lineWidth: 0.8
                                                )
                                        )
                                        .frame(width: 34, height: 34)

                                    Image(systemName: voice.iconName)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(voiceTint)
                                }

                                Spacer(minLength: 4)

                                if isVoicePlaying {
                                    ChimmoLiveEqualizerBars(
                                        isPlaying: true,
                                        color: voiceTint,
                                        barWidth: 2.3,
                                        maxHeight: 11.5
                                    )
                                } else {
                                    Image(systemName: "chevron.right")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(voiceTint.opacity(0.75))
                                }
                            }

                            VStack(alignment: .leading, spacing: 2.5) {
                                Text(voice.label)
                                    .font(ChimmoTypography.title(.subheadline, weight: .bold))
                                    .foregroundStyle(palette.primaryInk)
                                    .lineLimit(1)
                                Text(String(format: String(localized: "lib_instrument_count_fmt", defaultValue: "%lld 首"), Int64(count)))
                                    .font(ChimmoTypography.metric(.caption, weight: .semibold))
                                    .foregroundStyle(voiceTint)
                                    .lineLimit(1)
                            }
                        }
                        .padding(13)
                        .frame(maxWidth: .infinity, minHeight: 84, alignment: .leading)
                        .chimmoTactileKeycap(
                            palette: palette,
                            tint: voiceTint,
                            isSelected: false,
                            cornerRadius: 16
                        )
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
                    .accessibilityLabel("\(voice.label)，\(String(format: String(localized: "lib_instrument_count_fmt", defaultValue: "%lld 首"), Int64(count)))")
                }
            }
        }
    }

    // MARK: - Quiet Circadian Spotlight Card (Symmetric Play / Pause)

    private func circadianSpotlight(accent: Color) -> some View {
        let banner = ResonanceKinematics.timeOfDayBanner(forHour: currentHour)
        let recommended = ResonanceKinematics.recommendedPresets(forHour: currentHour).first
        let active = (recommended != nil && vm.activePreset?.id == recommended?.id && vm.isAnyAudioPlaying)

        return HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 7) {
                    ChimmoResonanceBead(size: 9, isNight: palette.isNight, tint: accent)
                    Text(banner.title)
                        .font(ChimmoTypography.control(.caption, weight: .semibold))
                        .foregroundStyle(palette.secondaryInk)
                }
                Text(recommended?.title ?? banner.subtitle)
                    .font(ChimmoTypography.poetic(.title3, weight: .bold))
                    .tracking(0.35)
                    .foregroundStyle(palette.primaryInk)
                    .lineLimit(2)
                if let sub = recommended?.subtitle {
                    Text(sub)
                        .font(ChimmoTypography.caption(.caption))
                        .foregroundStyle(palette.secondaryInk)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            if let recommended {
                Button {
                    if active {
                        vm.pauseResonancePlayback()
                    } else {
                        vm.startPreset(recommended)
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: active ? "pause.fill" : "play.fill")
                            .font(.caption.weight(.bold))
                        Text(active
                             ? String(localized: "action_pause", defaultValue: "暂停")
                             : String(localized: "action_listen_now", defaultValue: "聆听"))
                            .font(ChimmoTypography.control(.caption, weight: .bold))
                    }
                    .foregroundStyle(palette.contrastInkOnAccent)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 42)
                    .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: true, isCapsule: true)
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.1))
                .accessibilityLabel(active
                                    ? String(format: String(localized: "lib_playing_preset_fmt", defaultValue: "正在聆听：%@"), recommended.title)
                                    : String(format: String(localized: "lib_quick_start_fmt", defaultValue: "一键开启此刻建议：%@"), recommended.title))
            }
        }
        .padding(16)
        .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card, tint: accent)
    }

    // MARK: - 2.5D Tactile Filter Pill Buttons (Symmetric Toggle Back to `.all`)

    private func filterRibbon(accent: Color) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(LibraryFilter.allCases) { item in
                    let selected = (selectedFilter == item)
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            if selected && item != .all {
                                selectedFilter = .all
                            } else {
                                selectedFilter = item
                            }
                        }
                    } label: {
                        Text(item.label)
                            .font(ChimmoTypography.control(.caption, weight: selected ? .bold : .semibold))
                            .foregroundStyle(selected ? palette.contrastInkOnAccent : palette.primaryInk)
                            .padding(.horizontal, 13)
                            .frame(minHeight: 36)
                            .chimmoTactileKeycap(
                                palette: palette,
                                tint: accent,
                                isSelected: selected,
                                isCapsule: true
                            )
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
                    .frame(minHeight: ChimmoAffordance.minHitTarget)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 2)
        }
    }

    // MARK: - Tactile Scene Preset Cards (Symmetric On/Off Playback & Favorite Toggle)

    @ViewBuilder
    private func presetsSection(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ChimmoSectionTitle(
                title: String(localized: "lib_section_presets", defaultValue: "氛围搭配"),
                detail: String(format: String(localized: "lib_count_fmt", defaultValue: "%lld 组"), filteredPresets.count),
                isNight: palette.isNight,
                tint: accent
            )

            if filteredPresets.isEmpty {
                Text(selectedFilter == .favorites
                     ? String(localized: "lib_empty_favorites", defaultValue: "轻点任意声景卡片右侧心形按钮，即可收集常听配方。")
                     : String(localized: "lib_empty_search", defaultValue: "没有匹配该关键词的声景"))
                    .font(ChimmoTypography.body(.subheadline))
                    .lineSpacing(ChimmoTypography.bodyLineSpacing)
                    .foregroundStyle(palette.secondaryInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 16)
            } else {
                LazyVStack(spacing: 9) {
                    ForEach(filteredPresets) { preset in
                        presetRow(preset)
                    }
                }
            }
        }
    }

    private func presetRow(_ preset: ResonancePreset) -> some View {
        let rowAccent = palette.weatherAccent(for: preset.washKind)
        let bandColor = preset.band.accentColor(isNight: palette.isNight)
        let sig = preset.trioSignature
        let active = (vm.activePreset?.id == preset.id && vm.isResonancePlaying)
        let fav = vm.stats.isFavorite(preset.id)

        return HStack(spacing: 8) {
            Button {
                if active {
                    vm.pauseResonancePlayback()
                } else {
                    vm.startPreset(preset)
                }
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(
                                active
                                    ? LinearGradient(
                                        colors: [rowAccent.opacity(0.88), rowAccent],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                    : LinearGradient(
                                        colors: [
                                            rowAccent.opacity(palette.isNight ? 0.26 : 0.16),
                                            rowAccent.opacity(palette.isNight ? 0.14 : 0.08)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                            )
                            .overlay(
                                Circle()
                                    .strokeBorder(
                                        LinearGradient(
                                            colors: [
                                                Color.white.opacity(active ? 0.45 : (palette.isNight ? 0.18 : 0.72)),
                                                rowAccent.opacity(active ? 0.22 : 0.24)
                                            ],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        ),
                                        lineWidth: 0.9
                                    )
                            )
                            .shadow(color: active ? rowAccent.opacity(palette.isNight ? 0.36 : 0.24) : .clear, radius: 5, y: 2)
                            .frame(width: 38, height: 38)
                        Image(systemName: active ? "pause.fill" : preset.washKind.iconName)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(active ? palette.contrastInkOnAccent : rowAccent)
                    }

                    VStack(alignment: .leading, spacing: 3.5) {
                        Text(preset.title)
                            .font(ChimmoTypography.title(.subheadline, weight: active ? .bold : .semibold))
                            .foregroundStyle(active ? rowAccent : palette.primaryInk)
                            .lineLimit(type.isAccessibilitySize ? 3 : 1)
                            .multilineTextAlignment(.leading)

                        Text(preset.subtitle)
                            .font(ChimmoTypography.caption(.caption))
                            .foregroundStyle(palette.secondaryInk)
                            .lineLimit(type.isAccessibilitySize ? 3 : 1)
                            .multilineTextAlignment(.leading)
                    }

                    Spacer(minLength: 6)

                    MiniTrioBarsView(
                        noise: sig.noise,
                        wave: sig.wave,
                        music: sig.music,
                        noiseColor: rowAccent,
                        waveColor: bandColor,
                        musicColor: palette.nightLampGold,
                        trackColor: palette.insetStageSurface,
                        barWidth: 3.5,
                        barHeight: 16,
                        barSpacing: 3
                    )
                }
                .padding(.leading, 12)
                .padding(.trailing, 8)
                .padding(.vertical, 11)
                .frame(minHeight: 58)
                .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
            .accessibilityLabel(String(format: String(localized: "vo_pair_fmt", defaultValue: "%@ · %@"), preset.title, preset.subtitle))
            .accessibilityValue(active ? String(localized: "state_playing", defaultValue: "正在播放") : "")

            Button {
                vm.stats.toggleFavoritePreset(preset.id)
                if vm.hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
            } label: {
                Image(systemName: fav ? "heart.fill" : "heart")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(fav ? palette.homeAnchor : palette.secondaryInk)
                    .frame(width: 36, height: 36)
                    .chimmoTactileKeycap(palette: palette, tint: fav ? palette.homeAnchor : palette.celadonAccent, isSelected: false, isCapsule: true)
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
            .padding(.trailing, 10)
            .frame(minWidth: ChimmoAffordance.minHitTarget, minHeight: ChimmoAffordance.minHitTarget)
            .accessibilityLabel(fav
                                ? String(localized: "lib_unfav_vo", defaultValue: "取消收藏该声景")
                                : String(localized: "lib_fav_vo", defaultValue: "收藏该声景"))
        }
        .chimmoAtelierCard(palette: palette, radius: 16, tint: active ? rowAccent : nil)
    }

    // MARK: - Single-Home Directory Links (40 Complete Chamber Works + 7 Note Friends)

    private func archiveEntrySection(accent: Color) -> some View {
        let favCount = SpecimenLibrary.all.filter { vm.stats.isFavoriteSpecimen($0.specimenKey) }.count
        let musicActive = vm.isMusicLayerActive
        let statusBadge: String? = musicActive
            ? vm.activeTrackDocument.shortDisplayTitle
            : (favCount > 0 ? String(format: String(localized: "lib_archive_fav_count_fmt", defaultValue: "已藏 %lld"), Int64(favCount)) : nil)

        return VStack(spacing: 10) {
            NavigationLink {
                SpecimenArchiveSheet(vm: vm, palette: palette)
            } label: {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        accent.opacity(palette.isNight ? 0.26 : 0.16),
                                        accent.opacity(palette.isNight ? 0.14 : 0.08)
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
                                                Color.white.opacity(palette.isNight ? 0.18 : 0.75),
                                                accent.opacity(0.24)
                                            ],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        ),
                                        lineWidth: 0.85
                                    )
                            )
                            .frame(width: 42, height: 42)
                        ChimmoCraftMark(.soundLibrary, color: accent)
                            .frame(width: 20, height: 20)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .center, spacing: 7) {
                            Text(String(localized: "lib_archive_link_title", defaultValue: "全部 40 首完整室内乐"))
                                .font(ChimmoTypography.title(.subheadline, weight: .bold))
                                .foregroundStyle(palette.primaryInk)
                                .lineLimit(1)

                            if let statusBadge {
                                Text(statusBadge)
                                    .font(ChimmoTypography.controlFixed(size: 10.5, weight: .semibold))
                                    .foregroundStyle(accent)
                                    .lineLimit(1)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 2.5)
                                    .background(Capsule().fill(palette.mintMist.opacity(palette.isNight ? 0.56 : 0.82)))
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        Text(String(localized: "lib_archive_link_sub", defaultValue: "公版古典名作整曲与原创青瓷室内乐，钢琴、大提琴、竖琴与八音盒离线演奏"))
                            .font(ChimmoTypography.caption(.caption))
                            .lineSpacing(2)
                            .foregroundStyle(palette.secondaryInk)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .lineLimit(2)
                    }
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(accent)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 13)
                .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: false, cornerRadius: 16)
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))

            NavigationLink {
                CharacterSoundTestView(palette: palette) { member in
                    vm.auditionChimmoMember(member)
                }
            } label: {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        palette.nightLampGold.opacity(palette.isNight ? 0.24 : 0.16),
                                        palette.nightLampGold.opacity(palette.isNight ? 0.12 : 0.07)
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
                                                Color.white.opacity(palette.isNight ? 0.18 : 0.75),
                                                palette.nightLampGold.opacity(0.26)
                                            ],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        ),
                                        lineWidth: 0.85
                                    )
                            )
                            .frame(width: 42, height: 42)
                        ChimmoCraftMark(.frissonSeed, color: palette.nightLampGold)
                            .frame(width: 20, height: 20)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(String(localized: "lib_friends_title", defaultValue: "音符朋友（7 位）"))
                            .font(ChimmoTypography.title(.subheadline, weight: .bold))
                            .foregroundStyle(palette.primaryInk)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(String(localized: "lib_friends_sub", defaultValue: "听 7 位音符朋友的琴声，随时开启或停止温柔合奏"))
                            .font(ChimmoTypography.caption(.caption))
                            .lineSpacing(1.5)
                            .foregroundStyle(palette.secondaryInk)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .lineLimit(2)
                    }
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(palette.nightLampGold)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 13)
                .chimmoTactileKeycap(palette: palette, tint: palette.nightLampGold, isSelected: false, cornerRadius: 16)
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
        }
    }

    // MARK: - Featured Full-Length Chamber Highlights (Unified 1-Tap Play/Pause Keeping Nature Layer)

    @ViewBuilder
    private func frissonCapsulesSection(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ChimmoSectionTitle(
                title: String(localized: "lib_section_capsules", defaultValue: "精选轻音乐"),
                detail: String(localized: "lib_capsules_detail", defaultValue: "整曲聆听"),
                isNight: palette.isNight,
                tint: palette.harmonyWash
            )

            if filteredCapsules.isEmpty {
                Text(String(localized: "lib_empty_capsules", defaultValue: "没有找到匹配的轻音乐"))
                    .font(ChimmoTypography.body(.subheadline))
                    .foregroundStyle(palette.secondaryInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 18)
            } else {
                LazyVStack(spacing: 9) {
                    ForEach(filteredCapsules) { cap in
                        let isCurrentTrack = vm.isMusicLayerActive && vm.activeTrackDocument.specimenKey == cap.specimen.specimenKey
                        let isPlayingThis = isCurrentTrack && vm.isAnyAudioPlaying
                        let isFav = vm.stats.isFavoriteSpecimen(cap.specimen.specimenKey)
                        let voiceLabel = cap.specimen.preferredVoice?.label ?? String(localized: "voice_piano", defaultValue: "毛毡钢琴")

                        HStack(spacing: 8) {
                            Button {
                                vm.toggleTrackPlayPause(cap.specimen)
                            } label: {
                                HStack(spacing: 12) {
                                    ZStack {
                                        Circle()
                                            .fill(
                                                isCurrentTrack
                                                    ? LinearGradient(
                                                        colors: [accent.opacity(0.88), accent],
                                                        startPoint: .top,
                                                        endPoint: .bottom
                                                    )
                                                    : LinearGradient(
                                                        colors: [
                                                            accent.opacity(palette.isNight ? 0.24 : 0.15),
                                                            accent.opacity(palette.isNight ? 0.13 : 0.07)
                                                        ],
                                                        startPoint: .top,
                                                        endPoint: .bottom
                                                    )
                                            )
                                            .overlay(
                                                Circle()
                                                    .strokeBorder(
                                                        LinearGradient(
                                                            colors: [
                                                                Color.white.opacity(isCurrentTrack ? 0.44 : (palette.isNight ? 0.18 : 0.72)),
                                                                accent.opacity(0.24)
                                                            ],
                                                            startPoint: .top,
                                                            endPoint: .bottom
                                                        ),
                                                        lineWidth: 0.85
                                                    )
                                            )
                                            .shadow(color: isPlayingThis ? accent.opacity(palette.isNight ? 0.36 : 0.24) : .clear, radius: 5, y: 2)
                                            .frame(width: 36, height: 36)
                                        Image(systemName: isPlayingThis ? "pause.fill" : "play.fill")
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(isCurrentTrack ? palette.contrastInkOnAccent : accent)
                                            .offset(x: isPlayingThis ? 0 : 0.6)
                                    }

                                    VStack(alignment: .leading, spacing: 3.5) {
                                        HStack(alignment: .center, spacing: 6) {
                                            if isPlayingThis {
                                                ChimmoLiveEqualizerBars(
                                                    isPlaying: true,
                                                    color: accent,
                                                    barWidth: 2.3,
                                                    maxHeight: 11.5
                                                )
                                            }
                                            Text(cap.title)
                                                .font(ChimmoTypography.title(.subheadline, weight: isCurrentTrack ? .bold : .semibold))
                                                .foregroundStyle(isCurrentTrack ? accent : palette.primaryInk)
                                                .lineLimit(1)
                                        }

                                        Text("\(voiceLabel) · \(cap.specimen.formattedDurationLabel) · \(cap.frissonNote)")
                                            .font(ChimmoTypography.caption(.caption))
                                            .foregroundStyle(palette.secondaryInk)
                                            .lineLimit(type.isAccessibilitySize ? 3 : 1)
                                            .multilineTextAlignment(.leading)
                                    }
                                    Spacer(minLength: 4)

                                    if !type.isAccessibilitySize {
                                        MiniMelodySparkline(
                                            points: cap.specimen.sparklinePoints,
                                            color: isCurrentTrack ? accent : palette.secondaryInk.opacity(0.42),
                                            isPlaying: isPlayingThis
                                        )
                                        .frame(width: 34, height: 18)
                                    }
                                }
                                .padding(.leading, 12)
                                .padding(.vertical, 11)
                                .frame(minHeight: 58)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                            .accessibilityLabel("\(cap.title)，\(cap.specimen.formattedDurationLabel)，\(cap.frissonNote)")
                            .accessibilityValue(
                                isPlayingThis
                                    ? String(localized: "state_playing", defaultValue: "正在播放")
                                    : (isCurrentTrack ? String(localized: "player_paused_label", defaultValue: "已暂停") : "")
                            )

                            if let key = cap.specimen.specimenKey {
                                Button {
                                    vm.stats.toggleFavoriteSpecimen(key)
                                    if vm.hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
                                } label: {
                                    Image(systemName: isFav ? "heart.fill" : "heart")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(isFav ? palette.homeAnchor : palette.secondaryInk)
                                        .frame(width: 36, height: 36)
                                        .chimmoTactileKeycap(palette: palette, tint: isFav ? palette.homeAnchor : accent, isSelected: false, isCapsule: true)
                                }
                                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                                .padding(.trailing, 10)
                                .frame(minWidth: ChimmoAffordance.minHitTarget, minHeight: ChimmoAffordance.minHitTarget)
                                .accessibilityLabel(isFav
                                                    ? String(localized: "archive_unfav_vo", defaultValue: "取消收藏该乐曲")
                                                    : String(localized: "archive_fav_vo", defaultValue: "收藏该乐曲"))
                            }
                        }
                        .chimmoAtelierCard(palette: palette, radius: 16, tint: isCurrentTrack ? accent : nil)
                    }
                }
            }
        }
    }
}

/// Silky glowing harmonic melody pitch-contour sparkline with multi-stop porcelain glaze wash and 3D pearl pulse.
public struct MiniMelodySparkline: View {
    public let points: [Double]
    public let color: Color
    public var isPlaying: Bool = false

    public init(points: [Double], color: Color, isPlaying: Bool = false) {
        self.points = points
        self.color = color
        self.isPlaying = isPlaying
    }

    public var body: some View {
        Canvas { ctx, size in
            guard points.count >= 2 else { return }
            let w = size.width
            let h = size.height
            let padX: CGFloat = 3.5
            let padY: CGFloat = 3.5
            let coords: [CGPoint] = points.enumerated().map { idx, val in
                let x = CGFloat(idx) / CGFloat(points.count - 1) * (w - padX * 2) + padX
                let y = h - (CGFloat(max(0.08, min(0.92, val))) * (h - padY * 2) + padY)
                return CGPoint(x: x, y: y)
            }

            var curve = Path()
            curve.move(to: coords[0])
            if coords.count == 2 {
                curve.addLine(to: coords[1])
            } else {
                for i in 1..<(coords.count - 1) {
                    let mid = CGPoint(
                        x: (coords[i].x + coords[i + 1].x) * 0.5,
                        y: (coords[i].y + coords[i + 1].y) * 0.5
                    )
                    curve.addQuadCurve(to: mid, control: coords[i])
                }
                if let last = coords.last {
                    curve.addLine(to: last)
                }
            }

            // Soft multi-stop translucent harmonic wash beneath melody ribbon
            var area = curve
            if let last = coords.last, let first = coords.first {
                area.addLine(to: CGPoint(x: last.x, y: h))
                area.addLine(to: CGPoint(x: first.x, y: h))
                area.closeSubpath()
                ctx.fill(
                    area,
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: color.opacity(isPlaying ? 0.34 : 0.16), location: 0.0),
                            .init(color: color.opacity(isPlaying ? 0.11 : 0.045), location: 0.62),
                            .init(color: color.opacity(0.0), location: 1.0)
                        ]),
                        startPoint: CGPoint(x: w * 0.5, y: 0),
                        endPoint: CGPoint(x: w * 0.5, y: h)
                    )
                )
            }

            // Silky outer harmonic glow when actively playing
            if isPlaying {
                ctx.stroke(
                    curve,
                    with: .color(color.opacity(0.26)),
                    style: StrokeStyle(lineWidth: 4.6, lineCap: .round, lineJoin: .round)
                )
            }

            // Luminous tapered harmonic curve stroke
            ctx.stroke(
                curve,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: color.opacity(isPlaying ? 0.62 : 0.55), location: 0.0),
                        .init(color: color, location: 0.58),
                        .init(color: isPlaying ? color : color.opacity(0.84), location: 1.0)
                    ]),
                    startPoint: CGPoint(x: padX, y: h * 0.5),
                    endPoint: CGPoint(x: w - padX, y: h * 0.5)
                ),
                style: StrokeStyle(lineWidth: isPlaying ? 2.05 : 1.55, lineCap: .round, lineJoin: .round)
            )

            // Luminous 3D porcelain pearl pulse at the active phrase crest
            if isPlaying, let last = coords.last {
                let outerHaloR: CGFloat = 5.6
                ctx.fill(
                    Path(ellipseIn: CGRect(x: last.x - outerHaloR, y: last.y - outerHaloR, width: outerHaloR * 2, height: outerHaloR * 2)),
                    with: .radialGradient(
                        Gradient(colors: [color.opacity(0.42), color.opacity(0.0)]),
                        center: last,
                        startRadius: 1.0,
                        endRadius: outerHaloR
                    )
                )
                let beadR: CGFloat = 2.45
                ctx.fill(
                    Path(ellipseIn: CGRect(x: last.x - beadR, y: last.y - beadR, width: beadR * 2, height: beadR * 2)),
                    with: .radialGradient(
                        Gradient(stops: [
                            .init(color: Color.white, location: 0.0),
                            .init(color: color, location: 0.58),
                            .init(color: color.opacity(0.85), location: 1.0)
                        ]),
                        center: CGPoint(x: last.x - beadR * 0.32, y: last.y - beadR * 0.32),
                        startRadius: 0.2,
                        endRadius: beadR * 1.3
                    )
                )
            }
        }
        .accessibilityHidden(true)
    }
}
