import SwiftUI

/// Full 40-piece Complete Chamber Repertoire View (Tab 2 Navigation Destination):
/// Benchmarked to Apple Music Classical x (Not Boring) Weather x Things 3 —
/// Mint-Celadon porcelain layout, Dual-Voice humanist typography, 2.5D tactile action & filter keycaps,
/// and unified 1-tap play/pause preserving the listener's active natural soundscape.
public struct SpecimenArchiveSheet: View {
    @ObservedObject public var vm: ResonanceViewModel
    public let palette: ChimmoPalette

    @State private var searchText: String = ""
    @State private var selectedEra: EraFilter
    @State private var selectedVoice: MelodyVoice?
    @Environment(\.dynamicTypeSize) private var type

    public enum EraFilter: String, CaseIterable, Identifiable {
        case all
        case favorites
        case romantic
        case classical
        case original

        public var id: String { rawValue }
    }

    public init(
        vm: ResonanceViewModel,
        palette: ChimmoPalette,
        initialEra: EraFilter = .all,
        initialVoice: MelodyVoice? = nil
    ) {
        self.vm = vm
        self.palette = palette
        _selectedEra = State(initialValue: initialEra)
        _selectedVoice = State(initialValue: initialVoice)
    }

    private var filteredSpecimens: [MelodyDocument] {
        SpecimenLibrary.all.filter { doc in
            switch selectedEra {
            case .all: break
            case .favorites:
                if !vm.stats.isFavoriteSpecimen(doc.specimenKey) { return false }
            case .classical:
                if doc.specimenEra != .classical { return false }
            case .romantic:
                if doc.specimenEra != .romantic { return false }
            case .original:
                if doc.specimenEra != .original { return false }
            }
            if let voice = selectedVoice {
                if (doc.preferredVoice ?? .concertPiano) != voice { return false }
            }
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !query.isEmpty {
                return doc.title.localizedCaseInsensitiveContains(query)
                    || doc.subtitle.localizedCaseInsensitiveContains(query)
                    || doc.composerBadgeLabel.localizedCaseInsensitiveContains(query)
                    || (doc.preferredVoice?.label.localizedCaseInsensitiveContains(query) ?? false)
                    || (doc.specimenCategory?.localizedCaseInsensitiveContains(query) ?? false)
                    || (doc.composerInsight?.localizedCaseInsensitiveContains(query) ?? false)
            }
            return true
        }
    }

    public var body: some View {
        let accent = palette.celadonAccent

        ZStack {
            AmbientPaperBackdrop(palette: palette, tint: accent, weatherWash: vm.washKind)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    repertoireActionBar(accent: accent)

                    VStack(alignment: .leading, spacing: 6) {
                        categoryFilterRibbon(accent: accent)
                        instrumentFilterRibbon(accent: accent)
                    }

                    if filteredSpecimens.isEmpty {
                        Text(selectedEra == .favorites
                             ? String(localized: "picker_fav_empty", defaultValue: "轻点曲目右侧心形按钮，即可将常听曲目收入此处。")
                             : String(localized: "archive_empty_search", defaultValue: "没有匹配该关键词的曲目范例"))
                            .font(ChimmoTypography.body(.subheadline))
                            .lineSpacing(ChimmoTypography.bodyLineSpacing)
                            .foregroundStyle(palette.secondaryInk)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 24)
                    } else {
                        LazyVStack(spacing: 9) {
                            ForEach(filteredSpecimens) { doc in
                                specimenRow(doc, accent: accent)
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 98)
            }
        }
        .navigationTitle(String(localized: "archive_nav_title", defaultValue: "40 首完整室内乐"))
        .navigationBarTitleDisplayMode(.inline)
        .searchable(
            text: $searchText,
            placement: .navigationBarDrawer(displayMode: .automatic),
            prompt: String(localized: "archive_search_prompt", defaultValue: "搜索曲名、作曲家或乐器")
        )
    }

    // MARK: - Top Repertoire Quick-Play & Play-Mode Action Bar

    @ViewBuilder
    private func repertoireActionBar(accent: Color) -> some View {
        let modeHighlighted = (vm.playMode == .repeatOne || vm.playMode == .shuffle)

        let playAllBtn = Button {
            if let voice = selectedVoice {
                vm.playVoiceCollection(voice)
            } else if selectedEra == .favorites && !vm.favoriteTrackDocuments.isEmpty {
                vm.playFavoriteTracks(shuffled: false)
            } else {
                vm.playAllMusicInOrder()
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "play.fill")
                    .font(.caption.weight(.bold))
                Text(String(localized: "player_play_all", defaultValue: "全部播放"))
                    .font(ChimmoTypography.control(.caption, weight: .bold))
                    .lineLimit(1)
            }
            .foregroundStyle(palette.contrastInkOnAccent)
            .padding(.horizontal, 14)
            .frame(maxWidth: type.isAccessibilitySize ? nil : .infinity)
            .frame(minHeight: 42)
            .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: true, isCapsule: true)
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.1))
        .frame(minHeight: ChimmoAffordance.minHitTarget)

        let shuffleBtn = Button {
            if selectedEra == .favorites && !vm.favoriteTrackDocuments.isEmpty {
                vm.playFavoriteTracks(shuffled: true)
            } else {
                vm.shufflePlayAllMusic()
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "shuffle")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(accent)
                Text(String(localized: "player_shuffle_all", defaultValue: "随机播放"))
                    .font(ChimmoTypography.control(.caption, weight: .bold))
                    .foregroundStyle(palette.primaryInk)
                    .lineLimit(1)
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: type.isAccessibilitySize ? nil : .infinity)
            .frame(minHeight: 42)
            .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: false, isCapsule: true)
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.1))
        .frame(minHeight: ChimmoAffordance.minHitTarget)

        let modePill = Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                vm.cyclePlayMode()
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: vm.playMode.iconName)
                    .font(.caption.weight(.bold))
                Text(vm.playMode.title)
                    .font(ChimmoTypography.controlFixed(size: 11.5, weight: .bold))
                    .lineLimit(1)
            }
            .foregroundStyle(modeHighlighted ? palette.contrastInkOnAccent : palette.primaryInk)
            .padding(.horizontal, 12)
            .frame(minHeight: 42)
            .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: modeHighlighted, isCapsule: true)
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
        .frame(minHeight: ChimmoAffordance.minHitTarget)
        .accessibilityLabel(String(localized: "player_cycle_mode_vo", defaultValue: "切换播放模式"))
        .accessibilityValue(vm.playMode.title)
        .accessibilityAddTraits(modeHighlighted ? .isSelected : [])

        if type.isAccessibilitySize {
            ChimmoFlowRow(spacing: 8, lineSpacing: 8) {
                playAllBtn
                shuffleBtn
                modePill
            }
        } else {
            HStack(spacing: 8) {
                playAllBtn
                shuffleBtn
                modePill
            }
        }
    }

    private func eraCount(for filter: EraFilter) -> Int {
        switch filter {
        case .all: return SpecimenLibrary.all.count
        case .favorites: return SpecimenLibrary.all.filter { vm.stats.isFavoriteSpecimen($0.specimenKey) }.count
        case .classical: return SpecimenLibrary.all.filter { $0.specimenEra == .classical }.count
        case .romantic: return SpecimenLibrary.all.filter { $0.specimenEra == .romantic }.count
        case .original: return SpecimenLibrary.all.filter { $0.specimenEra == .original }.count
        }
    }

    private func categoryFilterRibbon(accent: Color) -> some View {
        let categories: [(filter: EraFilter, title: String)] = [
            (.all, String(localized: "filter_all", defaultValue: "全部 40 首")),
            (.favorites, String(localized: "archive_cat_favorites", defaultValue: "收藏曲目")),
            (.romantic, String(localized: "archive_cat_romantic", defaultValue: "浪漫与印象")),
            (.classical, String(localized: "archive_cat_classical", defaultValue: "巴洛克古典")),
            (.original, String(localized: "archive_cat_original", defaultValue: "原创青瓷"))
        ]
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(categories, id: \.filter) { cat in
                    let active = (selectedEra == cat.filter)
                    let count = eraCount(for: cat.filter)
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            if active && cat.filter != .all {
                                selectedEra = .all
                            } else {
                                selectedEra = cat.filter
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(cat.title)
                                .font(ChimmoTypography.controlFixed(size: 12.5, weight: active ? .bold : .semibold))
                            if cat.filter != .all && count > 0 {
                                Text("\(count)")
                                    .font(ChimmoTypography.metricFixed(size: 11, weight: .bold))
                                    .opacity(active ? 0.92 : 0.65)
                            }
                        }
                        .foregroundStyle(active ? palette.contrastInkOnAccent : palette.primaryInk)
                        .padding(.horizontal, 13)
                        .frame(minHeight: 36)
                        .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: active, isCapsule: true)
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
                    .frame(minHeight: ChimmoAffordance.minHitTarget)
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 2)
        }
    }

    private func voiceCount(for voice: MelodyVoice) -> Int {
        SpecimenLibrary.all.filter { doc in
            switch selectedEra {
            case .all: break
            case .favorites:
                if !vm.stats.isFavoriteSpecimen(doc.specimenKey) { return false }
            case .classical:
                if doc.specimenEra != .classical { return false }
            case .romantic:
                if doc.specimenEra != .romantic { return false }
            case .original:
                if doc.specimenEra != .original { return false }
            }
            return (doc.preferredVoice ?? .concertPiano) == voice
        }.count
    }

    private func instrumentFilterRibbon(accent: Color) -> some View {
        let allSelected = (selectedVoice == nil)
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        selectedVoice = nil
                    }
                } label: {
                    Text(String(localized: "archive_all_instruments", defaultValue: "全部乐器"))
                        .font(ChimmoTypography.controlFixed(size: 12, weight: allSelected ? .bold : .semibold))
                        .foregroundStyle(allSelected ? palette.contrastInkOnAccent : palette.primaryInk)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 33)
                        .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: allSelected, isCapsule: true)
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.85))
                .frame(minHeight: ChimmoAffordance.minHitTarget)
                .accessibilityAddTraits(allSelected ? .isSelected : [])

                ForEach(MelodyVoice.allCases) { voice in
                    let active = (selectedVoice == voice)
                    let count = voiceCount(for: voice)
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            selectedVoice = active ? nil : voice
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: voice.iconName)
                                .font(.system(size: 11, weight: .bold))
                            Text(voice.label)
                                .font(ChimmoTypography.controlFixed(size: 12, weight: active ? .bold : .semibold))
                            if count > 0 {
                                Text("\(count)")
                                    .font(ChimmoTypography.metricFixed(size: 10.5, weight: .bold))
                                    .opacity(active ? 0.92 : 0.65)
                            }
                        }
                        .foregroundStyle(active ? palette.contrastInkOnAccent : palette.primaryInk)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 33)
                        .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: active, isCapsule: true)
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.85))
                    .frame(minHeight: ChimmoAffordance.minHitTarget)
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 1)
        }
    }

    private func specimenRow(_ doc: MelodyDocument, accent: Color) -> some View {
        let isCurrent = vm.isMusicLayerActive && vm.activeTrackDocument.specimenKey == doc.specimenKey
        let isPlayingThis = isCurrent && vm.isAnyAudioPlaying
        let isFav = vm.stats.isFavoriteSpecimen(doc.specimenKey)
        let modeColor = doc.scaleMode.skyAuroraColor(isNight: palette.isNight)
        let voiceLabel = doc.preferredVoice?.label ?? String(localized: "voice_piano", defaultValue: "毛毡钢琴")

        return HStack(alignment: .center, spacing: 8) {
            Button {
                vm.toggleTrackPlayPause(doc)
            } label: {
                HStack(alignment: .center, spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(isCurrent ? accent : modeColor.opacity(palette.isNight ? 0.22 : 0.12))
                            .frame(width: 36, height: 36)
                        Image(systemName: isPlayingThis ? "pause.fill" : "play.fill")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(isCurrent ? palette.contrastInkOnAccent : modeColor)
                            .offset(x: isPlayingThis ? 0 : 0.6)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .center, spacing: 6) {
                            if isPlayingThis {
                                ChimmoLiveEqualizerBars(
                                    isPlaying: true,
                                    color: accent,
                                    barWidth: 2.3,
                                    maxHeight: 11.5
                                )
                            }
                            Text(doc.title)
                                .font(ChimmoTypography.titleFixed(size: 14.5, weight: isCurrent ? .bold : .semibold))
                                .foregroundStyle(isCurrent ? accent : palette.primaryInk)
                                .lineLimit(type.isAccessibilitySize ? 3 : 1)
                                .multilineTextAlignment(.leading)
                        }

                        HStack(spacing: 5) {
                            Text("\(voiceLabel) · \(doc.formattedDurationLabel)")
                                .font(ChimmoTypography.metricFixed(size: 11, weight: .semibold))
                                .foregroundStyle(accent)
                            Text("·")
                                .font(.caption2)
                                .foregroundStyle(palette.secondaryInk.opacity(0.5))
                            Text(doc.composerInsight?.isEmpty == false ? (doc.composerInsight ?? doc.subtitle) : doc.subtitle)
                                .font(ChimmoTypography.caption(.caption))
                                .foregroundStyle(palette.secondaryInk)
                                .lineLimit(type.isAccessibilitySize ? 3 : 1)
                                .multilineTextAlignment(.leading)
                        }
                    }

                    Spacer(minLength: 4)

                    if !type.isAccessibilitySize {
                        MiniMelodySparkline(
                            points: doc.sparklinePoints,
                            color: isCurrent ? accent : palette.secondaryInk.opacity(0.42),
                            isPlaying: isPlayingThis
                        )
                        .frame(width: 34, height: 18)
                    }
                }
                .padding(.leading, 12)
                .padding(.vertical, 12)
                .frame(minHeight: 58)
                .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
            .accessibilityLabel("\(doc.title)，\(voiceLabel)，\(doc.formattedDurationLabel)")
            .accessibilityValue(
                isPlayingThis
                    ? String(localized: "state_playing", defaultValue: "正在播放")
                    : (isCurrent ? String(localized: "player_paused_label", defaultValue: "已暂停") : "")
            )
            .accessibilityAddTraits(isCurrent ? .isSelected : [])

            if let key = doc.specimenKey {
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
        .chimmoAtelierCard(palette: palette, radius: 16, tint: isCurrent ? accent : nil)
    }
}

// MARK: - Unified 40-Piece Mint-Celadon Music Queue & Picker Sheet (Shared by Home, Tuner & Full-Screen)

public struct ChamberMusicPickerSheet: View {
    @ObservedObject public var vm: ResonanceViewModel
    public let palette: ChimmoPalette

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    @State private var searchText: String = ""
    @State private var selectedEra: SpecimenArchiveSheet.EraFilter = .all

    public init(vm: ResonanceViewModel, palette: ChimmoPalette) {
        self.vm = vm
        self.palette = palette
    }

    private var filteredWorks: [MelodyDocument] {
        SpecimenLibrary.all.filter { doc in
            switch selectedEra {
            case .all: break
            case .favorites:
                if !vm.stats.isFavoriteSpecimen(doc.specimenKey) { return false }
            case .classical:
                if doc.specimenEra != .classical { return false }
            case .romantic:
                if doc.specimenEra != .romantic { return false }
            case .original:
                if doc.specimenEra != .original { return false }
            }
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !query.isEmpty {
                return doc.title.localizedCaseInsensitiveContains(query)
                    || doc.subtitle.localizedCaseInsensitiveContains(query)
                    || doc.composerBadgeLabel.localizedCaseInsensitiveContains(query)
                    || (doc.preferredVoice?.label.localizedCaseInsensitiveContains(query) ?? false)
                    || (doc.composerInsight?.localizedCaseInsensitiveContains(query) ?? false)
            }
            return true
        }
    }

    public var body: some View {
        let accent = palette.celadonAccent
        let currentDoc = vm.activeTrackDocument
        let musicActive = vm.isMusicLayerActive
        let isPlaying = vm.isAnyAudioPlaying
        let modeHighlighted = (vm.playMode == .repeatOne || vm.playMode == .shuffle)
        let voiceLabel = currentDoc.preferredVoice?.label ?? String(localized: "voice_piano", defaultValue: "毛毡钢琴")

        let statusEyebrow: String = {
            if !musicActive {
                return String(localized: "player_pure_nature_badge", defaultValue: "纯自然白噪音")
            }
            return isPlaying
                ? String(localized: "player_now_playing_label", defaultValue: "正在播放")
                : String(localized: "player_paused_label", defaultValue: "已暂停")
        }()

        NavigationStack {
            ZStack {
                AmbientPaperBackdrop(palette: palette, tint: accent, weatherWash: vm.washKind)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        // Top Now-Playing Console (Track Info + Symmetric Music On/Off + Transport + Volume)
                        VStack(alignment: .leading, spacing: 13) {
                            HStack(alignment: .center, spacing: 12) {
                                ZStack {
                                    Circle()
                                        .fill(musicActive ? accent.opacity(palette.isNight ? 0.24 : 0.14) : palette.insetStageSurface)
                                        .frame(width: 42, height: 42)
                                    Image(systemName: musicActive ? (currentDoc.preferredVoice?.iconName ?? "pianokeys") : "speaker.slash")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(musicActive ? accent : palette.secondaryInk)
                                }

                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(alignment: .center, spacing: 6) {
                                        if musicActive && isPlaying {
                                            ChimmoLiveEqualizerBars(
                                                isPlaying: true,
                                                color: accent,
                                                barWidth: 2.2,
                                                maxHeight: 10.5
                                            )
                                        }
                                        Text(statusEyebrow)
                                            .font(ChimmoTypography.controlFixed(size: 11, weight: .semibold))
                                            .foregroundStyle(musicActive && isPlaying ? accent : palette.secondaryInk)
                                    }
                                    Text(musicActive
                                         ? currentDoc.title
                                         : String(localized: "picker_mute_music", defaultValue: "仅听自然白噪音（关闭琴音）"))
                                        .font(ChimmoTypography.titleFixed(size: 15.5, weight: .bold))
                                        .foregroundStyle(palette.primaryInk)
                                        .lineLimit(1)
                                    if musicActive {
                                        Text("\(voiceLabel) · \(currentDoc.composerBadgeLabel) · \(currentDoc.formattedDurationLabel)")
                                            .font(ChimmoTypography.caption(.caption))
                                            .foregroundStyle(palette.secondaryInk)
                                            .lineLimit(1)
                                    }
                                }

                                Spacer(minLength: 4)

                                // 1-Tap Symmetric Music Layer Toggle (`轻音乐已开` <-> `轻音乐已关`)
                                Button {
                                    withAnimation(.easeInOut(duration: 0.18)) {
                                        vm.toggleMusicTrack()
                                    }
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: musicActive ? "music.note" : "speaker.slash.fill")
                                            .font(.system(size: 10.5, weight: .bold))
                                        Text(musicActive
                                             ? String(localized: "player_music_layer_on", defaultValue: "轻音乐已开")
                                             : String(localized: "player_music_layer_off", defaultValue: "轻音乐已关"))
                                            .font(ChimmoTypography.controlFixed(size: 11, weight: .bold))
                                            .lineLimit(1)
                                    }
                                    .foregroundStyle(musicActive ? palette.contrastInkOnAccent : palette.primaryInk)
                                    .padding(.horizontal, 10)
                                    .frame(minHeight: 34)
                                    .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: musicActive, isCapsule: true)
                                }
                                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
                                .frame(minHeight: ChimmoAffordance.minHitTarget)
                                .accessibilityLabel(String(localized: "trio_music_toggle_vo", defaultValue: "开启或关闭轻音乐声道"))
                                .accessibilityAddTraits(musicActive ? .isSelected : [])
                            }

                            // Unified Music Transport Bar
                            HStack(spacing: 8) {
                                Button {
                                    vm.cyclePlayMode()
                                } label: {
                                    Image(systemName: vm.playMode.iconName)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(modeHighlighted ? palette.contrastInkOnAccent : palette.primaryInk)
                                        .frame(width: 36, height: 36)
                                        .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: modeHighlighted, isCapsule: true)
                                }
                                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                                .frame(minWidth: ChimmoAffordance.minHitTarget, minHeight: ChimmoAffordance.minHitTarget)
                                .accessibilityLabel(String(localized: "player_cycle_mode_vo", defaultValue: "切换播放模式"))
                                .accessibilityValue(vm.playMode.title)

                                Spacer(minLength: 2)

                                Button {
                                    vm.playPreviousTrack()
                                } label: {
                                    Image(systemName: "backward.fill")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(palette.primaryInk)
                                        .frame(width: 38, height: 38)
                                        .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: false, isCapsule: true)
                                }
                                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
                                .frame(minWidth: ChimmoAffordance.minHitTarget, minHeight: ChimmoAffordance.minHitTarget)
                                .accessibilityLabel(String(localized: "action_prev_track", defaultValue: "上一首"))

                                Button {
                                    vm.togglePrimaryPlayback()
                                } label: {
                                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(palette.contrastInkOnAccent)
                                        .offset(x: isPlaying ? 0 : 0.8)
                                        .frame(width: 44, height: 44)
                                        .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: true, isCapsule: true)
                                }
                                .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.1))
                                .frame(minWidth: ChimmoAffordance.minHitTarget, minHeight: ChimmoAffordance.minHitTarget)
                                .accessibilityLabel(isPlaying
                                                    ? String(localized: "action_pause_sound", defaultValue: "暂停播放")
                                                    : String(localized: "action_play_sound", defaultValue: "开始播放"))

                                Button {
                                    vm.playNextTrack(autoPlay: true)
                                } label: {
                                    Image(systemName: "forward.fill")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(palette.primaryInk)
                                        .frame(width: 38, height: 38)
                                        .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: false, isCapsule: true)
                                }
                                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
                                .frame(minWidth: ChimmoAffordance.minHitTarget, minHeight: ChimmoAffordance.minHitTarget)
                                .accessibilityLabel(String(localized: "action_next_track", defaultValue: "下一首"))

                                Spacer(minLength: 2)

                                let isFav = vm.isCurrentTrackFavorite
                                Button {
                                    vm.toggleCurrentTrackFavorite()
                                } label: {
                                    Image(systemName: isFav ? "heart.fill" : "heart")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(isFav ? palette.homeAnchor : palette.secondaryInk)
                                        .frame(width: 36, height: 36)
                                        .chimmoTactileKeycap(palette: palette, tint: isFav ? palette.homeAnchor : accent, isSelected: false, isCapsule: true)
                                }
                                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                                .frame(minWidth: ChimmoAffordance.minHitTarget, minHeight: ChimmoAffordance.minHitTarget)
                                .accessibilityLabel(String(localized: "player_toggle_fav_vo", defaultValue: "收藏或取消收藏当前曲目"))
                                .accessibilityAddTraits(isFav ? .isSelected : [])
                            }

                            HStack(spacing: 10) {
                                Image(systemName: "speaker.wave.1.fill")
                                    .font(.caption2)
                                    .foregroundStyle(palette.secondaryInk)
                                Slider(
                                    value: Binding(
                                        get: { vm.musicLevel },
                                        set: { vm.setMusicLevel($0, autoStart: true) }
                                    ),
                                    in: 0.0...1.0
                                )
                                .tint(accent)
                                .accessibilityLabel(String(localized: "trio_music_label", defaultValue: "轻音乐音量"))
                                Image(systemName: "speaker.wave.3.fill")
                                    .font(.caption2)
                                    .foregroundStyle(accent)
                            }
                        }
                        .padding(15)
                        .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card, tint: accent)

                        pickerFilterRibbon(accent: accent)

                        if filteredWorks.isEmpty {
                            Text(selectedEra == .favorites
                                 ? String(localized: "picker_fav_empty", defaultValue: "轻点曲目右侧心形按钮，即可将常听曲目收入此处。")
                                 : String(localized: "archive_empty_search", defaultValue: "没有匹配该关键词的曲目范例"))
                                .font(ChimmoTypography.body(.subheadline))
                                .lineSpacing(ChimmoTypography.bodyLineSpacing)
                                .foregroundStyle(palette.secondaryInk)
                                .padding(.vertical, 20)
                        } else {
                            LazyVStack(spacing: 8) {
                                ForEach(filteredWorks) { doc in
                                    pickerRow(doc, accent: accent)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 34)
                }
            }
            .navigationTitle(String(localized: "picker_nav_title", defaultValue: "选曲 · 40 首完整室内乐"))
            .navigationBarTitleDisplayMode(.inline)
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .automatic),
                prompt: String(localized: "archive_search_prompt", defaultValue: "搜索曲名、作曲家或乐器")
            )
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "action_done", defaultValue: "完成")) {
                        dismiss()
                    }
                    .font(ChimmoTypography.control(.subheadline, weight: .semibold))
                    .frame(minWidth: 44, minHeight: 44)
                }
            }
        }
    }

    private func eraCount(for filter: SpecimenArchiveSheet.EraFilter) -> Int {
        switch filter {
        case .all: return SpecimenLibrary.all.count
        case .favorites: return SpecimenLibrary.all.filter { vm.stats.isFavoriteSpecimen($0.specimenKey) }.count
        case .classical: return SpecimenLibrary.all.filter { $0.specimenEra == .classical }.count
        case .romantic: return SpecimenLibrary.all.filter { $0.specimenEra == .romantic }.count
        case .original: return SpecimenLibrary.all.filter { $0.specimenEra == .original }.count
        }
    }

    private func pickerFilterRibbon(accent: Color) -> some View {
        let tabs: [(filter: SpecimenArchiveSheet.EraFilter, title: String)] = [
            (.all, String(localized: "filter_all", defaultValue: "全部 40 首")),
            (.favorites, String(localized: "archive_cat_favorites", defaultValue: "收藏曲目")),
            (.romantic, String(localized: "archive_cat_romantic", defaultValue: "浪漫与印象")),
            (.classical, String(localized: "archive_cat_classical", defaultValue: "巴洛克古典")),
            (.original, String(localized: "archive_cat_original", defaultValue: "原创青瓷"))
        ]
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(tabs, id: \.filter) { item in
                    let active = (selectedEra == item.filter)
                    let cnt = eraCount(for: item.filter)
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            if active && item.filter != .all {
                                selectedEra = .all
                            } else {
                                selectedEra = item.filter
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(item.title)
                                .font(ChimmoTypography.controlFixed(size: 12.5, weight: active ? .bold : .semibold))
                            if item.filter != .all && cnt > 0 {
                                Text("\(cnt)")
                                    .font(ChimmoTypography.metricFixed(size: 11, weight: .bold))
                                    .opacity(active ? 0.92 : 0.65)
                            }
                        }
                        .foregroundStyle(active ? palette.contrastInkOnAccent : palette.primaryInk)
                        .padding(.horizontal, 13)
                        .frame(minHeight: 36)
                        .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: active, isCapsule: true)
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
                    .frame(minHeight: ChimmoAffordance.minHitTarget)
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 2)
        }
    }

    private func pickerRow(_ doc: MelodyDocument, accent: Color) -> some View {
        let isCurrent = vm.isMusicLayerActive && vm.activeTrackDocument.specimenKey == doc.specimenKey
        let isPlayingThis = isCurrent && vm.isAnyAudioPlaying
        let isFav = vm.stats.isFavoriteSpecimen(doc.specimenKey)
        let voiceLabel = doc.preferredVoice?.label ?? String(localized: "voice_piano", defaultValue: "毛毡钢琴")

        return HStack(spacing: 8) {
            Button {
                vm.toggleTrackPlayPause(doc)
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(isCurrent ? accent : accent.opacity(palette.isNight ? 0.20 : 0.11))
                            .frame(width: 36, height: 36)
                        Image(systemName: isPlayingThis ? "pause.fill" : "play.fill")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(isCurrent ? palette.contrastInkOnAccent : accent)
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
                            Text(doc.title)
                                .font(ChimmoTypography.titleFixed(size: 14.5, weight: isCurrent ? .bold : .semibold))
                                .foregroundStyle(isCurrent ? accent : palette.primaryInk)
                                .lineLimit(type.isAccessibilitySize ? 2 : 1)
                                .multilineTextAlignment(.leading)
                        }

                        Text("\(voiceLabel) · \(doc.formattedDurationLabel) · \(doc.subtitle)")
                            .font(ChimmoTypography.caption(.caption))
                            .foregroundStyle(palette.secondaryInk)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    if !type.isAccessibilitySize {
                        MiniMelodySparkline(
                            points: doc.sparklinePoints,
                            color: isCurrent ? accent : palette.secondaryInk.opacity(0.45),
                            isPlaying: isPlayingThis
                        )
                        .frame(width: 36, height: 18)
                    }
                }
                .padding(.leading, 12)
                .padding(.vertical, 11)
                .frame(minHeight: 56)
                .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
            .accessibilityLabel("\(doc.title)，\(voiceLabel)，\(doc.formattedDurationLabel)")
            .accessibilityValue(
                isPlayingThis
                    ? String(localized: "state_playing", defaultValue: "正在播放")
                    : (isCurrent ? String(localized: "player_paused_label", defaultValue: "已暂停") : "")
            )
            .accessibilityAddTraits(isCurrent ? .isSelected : [])

            if let key = doc.specimenKey {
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
        .chimmoAtelierCard(palette: palette, radius: 16, tint: isCurrent ? accent : nil)
    }
}
