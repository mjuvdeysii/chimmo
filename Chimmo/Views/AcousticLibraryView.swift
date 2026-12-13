import SwiftUI

/// Sound Library Tab (Tab 2):
/// Editorial museum-gallery repertoire distilled into 3 calm breathing shelves:
/// 1. Chamber Repertoire Gallery (Play All / Shuffle, sculptural 40-piece entry, sleek horizontal Instrument Strip)
/// 2. Unified Personal Shelf (Favorites & Recently Played merged into one calm porcelain carousel)
/// 3. Curated Soundscapes (whisper filter strip + single Apple-Music grouped porcelain card) & quiet 7 Note Friends entry.
public struct AcousticLibraryView: View {
    @ObservedObject public var vm: ResonanceViewModel
    public let palette: ChimmoPalette

    @State private var searchText: String = ""
    @State private var selectedFilter: LibraryFilter = .all
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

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

    /// Unified Favorites-first + Recently Played shelf, deduplicated by specimenKey and capped at 10 works.
    private var personalTracks: [MelodyDocument] {
        var seen = Set<String>()
        var merged: [MelodyDocument] = []
        for doc in vm.favoriteTrackDocuments + vm.recentTrackDocuments {
            let key = doc.specimenKey ?? doc.id.uuidString
            if seen.insert(key).inserted {
                merged.append(doc)
                if merged.count == 10 { break }
            }
        }
        return merged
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

    private var isIncreasedContrast: Bool {
        contrast == .increased
    }

    private var galleryBorderColor: Color {
        if isIncreasedContrast {
            return palette.celadonAccent.opacity(palette.isNight ? 0.56 : 0.44)
        }
        return palette.isNight
            ? palette.celadonAccent.opacity(0.18)
            : Color(hex: 0x216E61).opacity(0.11)
    }

    private var galleryBorderWidth: CGFloat {
        isIncreasedContrast ? 1.5 : (reduceTransparency ? 1.0 : 0.70)
    }

    public var body: some View {
        let accent = palette.celadonAccent

        NavigationStack {
            ZStack {
                AmbientPaperBackdrop(palette: palette, tint: accent, weatherWash: vm.washKind)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 26) {
                        // Shelf 1: Chamber Repertoire Gallery (Play/Shuffle + 40-Piece Entry + Instrument Strip)
                        musicGalleryHero(accent: accent)

                        // Shelf 2: Single Smart Personal Shelf (Favorites & Recently Played unified)
                        if !personalTracks.isEmpty {
                            personalShelfSection(accent: accent)
                        }

                        // Shelf 3: Curated Soundscapes (Whisper Filter + Single Grouped Porcelain Card) + Quiet 7 Note Friends Entry
                        VStack(alignment: .leading, spacing: 14) {
                            presetsSection(accent: accent)
                            noteFriendsEntryRow
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 98)
                }
            }
            .navigationTitle(String(localized: "tab_library", defaultValue: "曲库"))
            .navigationBarTitleDisplayMode(.large)
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .automatic),
                prompt: String(localized: "lib_search_prompt", defaultValue: "搜索氛围或轻音乐")
            )
        }
    }

    // MARK: - Shelf 1: Chamber Repertoire Gallery

    private func musicGalleryHero(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            quickPlayActionPair(accent: accent)
            chamberCatalogEntryCard(accent: accent)
            instrumentStrip(accent: accent)
        }
    }

    @ViewBuilder
    private func quickPlayActionPair(accent: Color) -> some View {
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
            .frame(minHeight: ChimmoAffordance.minHitTarget)
            .background {
                Capsule()
                    .fill(accent)
                    .overlay {
                        if !reduceTransparency {
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        stops: [
                                            .init(color: Color.white.opacity(palette.isNight ? 0.22 : 0.18), location: 0.0),
                                            .init(color: Color.clear, location: 0.55)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                        }
                    }
                    .shadow(color: accent.opacity(palette.isNight ? 0.30 : 0.20), radius: 8, y: 3)
            }
            .contentShape(Capsule())
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))

        let shuffleAllBtn = Button {
            vm.shufflePlayAllMusic()
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "shuffle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(accent)
                Text(String(localized: "player_shuffle_all", defaultValue: "随机播放"))
                    .font(ChimmoTypography.control(.subheadline, weight: .semibold))
                    .foregroundStyle(palette.primaryInk)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: ChimmoAffordance.minHitTarget)
            .background {
                Capsule()
                    .fill(
                        reduceTransparency
                            ? palette.cardSurface
                            : palette.cardSurface.opacity(palette.isNight ? 0.72 : 0.82)
                    )
                    .overlay {
                        Capsule()
                            .strokeBorder(galleryBorderColor, lineWidth: galleryBorderWidth)
                    }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))

        if type.isAccessibilitySize {
            VStack(spacing: 10) {
                playAllBtn
                shuffleAllBtn
            }
        } else {
            HStack(spacing: 10) {
                playAllBtn
                shuffleAllBtn
            }
        }
    }

    private func chamberCatalogEntryCard(accent: Color) -> some View {
        let favCount = SpecimenLibrary.all.filter { vm.stats.isFavoriteSpecimen($0.specimenKey) }.count
        let musicActive = vm.isMusicLayerActive
        let isPlayingMusic = musicActive && vm.isAnyAudioPlaying
        let statusBadge: String = {
            if musicActive {
                return vm.activeTrackDocument.shortDisplayTitle
            }
            if favCount > 0 {
                return String(format: String(localized: "lib_archive_fav_count_fmt", defaultValue: "已藏 %lld"), Int64(favCount))
            }
            return String(format: String(localized: "lib_instrument_count_fmt", defaultValue: "%lld 首"), Int64(SpecimenLibrary.all.count))
        }()

        return NavigationLink {
            SpecimenArchiveSheet(vm: vm, palette: palette)
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(accent.opacity(palette.isNight ? 0.18 : 0.11))
                        .frame(width: 44, height: 44)
                    if isPlayingMusic {
                        ChimmoLiveEqualizerBars(
                            isPlaying: true,
                            color: accent,
                            barWidth: 2.5,
                            maxHeight: 15
                        )
                    } else {
                        ChimmoCraftMark(.soundLibrary, color: accent)
                            .frame(width: 20, height: 20)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .center, spacing: 7) {
                        Text(String(localized: "lib_archive_link_title", defaultValue: "全部 40 首完整室内乐"))
                            .font(ChimmoTypography.title(.subheadline, weight: .bold))
                            .foregroundStyle(palette.primaryInk)
                            .lineLimit(1)

                        Text(statusBadge)
                            .font(ChimmoTypography.controlFixed(size: 10.5, weight: .semibold))
                            .foregroundStyle(accent)
                            .lineLimit(1)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2.5)
                            .background(
                                Capsule()
                                    .fill(palette.mintMist.opacity(palette.isNight ? 0.56 : 0.78))
                            )
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Text(String(localized: "lib_archive_link_sub", defaultValue: "公版古典名作整曲与原创青瓷室内乐，钢琴、大提琴、竖琴与八音盒离线演奏"))
                        .font(ChimmoTypography.caption(.caption))
                        .lineSpacing(2.2)
                        .foregroundStyle(palette.secondaryInk)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .lineLimit(type.isAccessibilitySize ? 3 : 2)
                }

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.secondaryInk.opacity(0.52))
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 14)
            .background {
                galleryPorcelainSurface(cornerRadius: 20, activeTint: musicActive ? accent : nil)
            }
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
    }

    private func instrumentTint(for voice: MelodyVoice) -> Color {
        switch voice {
        case .concertPiano: return palette.celadonAccent
        case .singingCello: return palette.homeAnchor
        case .liquidHarp: return palette.harmonyWash
        case .celestaGlass: return palette.nightLampGold
        }
    }

    private func instrumentStrip(accent: Color) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(MelodyVoice.allCases) { voice in
                    let voiceTint = instrumentTint(for: voice)
                    let count = SpecimenLibrary.all.filter { ($0.preferredVoice ?? .concertPiano) == voice }.count
                    let countText = String(format: String(localized: "lib_instrument_count_fmt", defaultValue: "%lld 首"), Int64(count))
                    let isVoicePlaying = vm.isMusicLayerActive
                        && vm.isAnyAudioPlaying
                        && (vm.activeTrackDocument.preferredVoice ?? .concertPiano) == voice

                    NavigationLink {
                        SpecimenArchiveSheet(vm: vm, palette: palette, initialVoice: voice)
                    } label: {
                        HStack(spacing: 6) {
                            if isVoicePlaying {
                                ChimmoLiveEqualizerBars(
                                    isPlaying: true,
                                    color: voiceTint,
                                    barWidth: 2.0,
                                    maxHeight: 11
                                )
                            } else {
                                Image(systemName: voice.iconName)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(voiceTint)
                            }

                            Text(voice.label)
                                .font(ChimmoTypography.controlFixed(size: 12.5, weight: .semibold))
                                .foregroundStyle(palette.primaryInk)
                                .lineLimit(1)

                            Text(countText)
                                .font(ChimmoTypography.metricFixed(size: 11, weight: .medium))
                                .foregroundStyle(palette.secondaryInk)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 12)
                        .frame(minHeight: 38)
                        .background {
                            Capsule()
                                .fill(
                                    reduceTransparency
                                        ? palette.cardSurface
                                        : palette.cardSurface.opacity(palette.isNight ? 0.72 : 0.84)
                                )
                                .overlay {
                                    if !reduceTransparency {
                                        Capsule()
                                            .fill(voiceTint.opacity(palette.isNight ? (isVoicePlaying ? 0.16 : 0.08) : (isVoicePlaying ? 0.10 : 0.045)))
                                    }
                                }
                                .overlay {
                                    Capsule()
                                        .strokeBorder(
                                            isIncreasedContrast
                                                ? voiceTint.opacity(0.62)
                                                : voiceTint.opacity(palette.isNight ? (isVoicePlaying ? 0.42 : 0.22) : (isVoicePlaying ? 0.34 : 0.16)),
                                            lineWidth: isIncreasedContrast ? 1.35 : 0.70
                                        )
                                }
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.85))
                    .frame(minHeight: ChimmoAffordance.minHitTarget)
                    .accessibilityLabel("\(voice.label)，\(countText)")
                }
            }
            .padding(.horizontal, 1)
        }
    }

    // MARK: - Shelf 2: Single Unified Personal Shelf (`常听与收藏`)

    private func personalShelfSection(accent: Color) -> some View {
        let tracks = personalTracks
        return VStack(alignment: .leading, spacing: 10) {
            ChimmoSectionTitle(
                title: String(localized: "lib_personal_shelf_title", defaultValue: "常听与收藏"),
                detail: String(format: String(localized: "lib_instrument_count_fmt", defaultValue: "%lld 首"), Int64(tracks.count)),
                isNight: palette.isNight,
                tint: accent
            )

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 11) {
                    ForEach(tracks) { doc in
                        personalTrackCard(doc, accent: accent)
                    }
                }
                .padding(.horizontal, 1)
                .padding(.vertical, 2)
            }
        }
    }

    private func personalTrackCard(_ doc: MelodyDocument, accent: Color) -> some View {
        let isCurrent = vm.isMusicLayerActive && vm.activeTrackDocument.specimenKey == doc.specimenKey
        let isPlayingThis = isCurrent && vm.isAnyAudioPlaying
        let isFav = vm.stats.isFavoriteSpecimen(doc.specimenKey)
        let voice = doc.preferredVoice ?? .concertPiano
        let voiceTint = isCurrent ? accent : instrumentTint(for: voice)
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)

        return Button {
            vm.toggleTrackPlayPause(doc)
        } label: {
            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .center, spacing: 6) {
                    ZStack {
                        Circle()
                            .fill(isCurrent ? accent : voiceTint.opacity(palette.isNight ? 0.18 : 0.11))
                            .frame(width: 30, height: 30)
                        Image(systemName: isPlayingThis ? "pause.fill" : (isCurrent ? "play.fill" : voice.iconName))
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(isCurrent ? palette.contrastInkOnAccent : voiceTint)
                            .offset(x: (isCurrent && !isPlayingThis) ? 0.6 : 0)
                    }

                    Spacer(minLength: 4)

                    HStack(spacing: 4) {
                        if isFav {
                            Image(systemName: "heart.fill")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(palette.homeAnchor.opacity(0.86))
                        }
                        if isPlayingThis {
                            ChimmoLiveEqualizerBars(
                                isPlaying: true,
                                color: accent,
                                barWidth: 2.2,
                                maxHeight: 11
                            )
                        } else {
                            Text(doc.formattedDurationLabel)
                                .font(ChimmoTypography.metricFixed(size: 10.5, weight: .medium))
                                .foregroundStyle(palette.secondaryInk)
                        }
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
                        .font(ChimmoTypography.controlFixed(size: 10.5, weight: .medium))
                        .foregroundStyle(voiceTint)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    MiniMelodySparkline(
                        points: doc.sparklinePoints,
                        color: isCurrent ? accent : palette.secondaryInk.opacity(0.38),
                        isPlaying: isPlayingThis
                    )
                    .frame(width: 28, height: 14)
                }
            }
            .padding(12)
            .frame(width: type.isAccessibilitySize ? 196 : 152, alignment: .leading)
            .background {
                shape
                    .fill(palette.cardSurface)
                    .overlay {
                        if isCurrent && !reduceTransparency {
                            shape.fill(accent.opacity(palette.isNight ? 0.12 : 0.055))
                        }
                    }
                    .overlay {
                        shape.strokeBorder(
                            isCurrent
                                ? accent.opacity(isIncreasedContrast ? 0.85 : (palette.isNight ? 0.45 : 0.36))
                                : galleryBorderColor,
                            lineWidth: isIncreasedContrast ? 1.5 : 0.75
                        )
                    }
                    .shadow(
                        color: palette.elevationShadow(dayOpacity: 0.04, nightOpacity: 0.24),
                        radius: 7,
                        y: 2.5
                    )
            }
            .contentShape(shape)
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
        .accessibilityLabel("\(doc.title)，\(voice.label)，\(doc.formattedDurationLabel)")
        .accessibilityValue(
            isPlayingThis
                ? String(localized: "state_playing", defaultValue: "正在播放")
                : (isCurrent ? String(localized: "player_paused_label", defaultValue: "已暂停") : "")
        )
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }

    // MARK: - Shelf 3: Curated Soundscapes (`氛围搭配`) + Quiet 7 Note Friends Entry

    private func filterRibbon(accent: Color) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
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
                            .font(ChimmoTypography.control(.caption, weight: selected ? .bold : .medium))
                            .foregroundStyle(
                                selected
                                    ? palette.contrastInkOnAccent
                                    : (isIncreasedContrast ? palette.primaryInk : palette.secondaryInk)
                            )
                            .padding(.horizontal, 12)
                            .frame(minHeight: 34)
                            .background {
                                if selected {
                                    Capsule()
                                        .fill(accent)
                                } else {
                                    Capsule()
                                        .fill(
                                            reduceTransparency
                                                ? palette.insetStageSurface
                                                : palette.insetStageSurface.opacity(palette.isNight ? 0.52 : 0.62)
                                        )
                                        .overlay {
                                            if isIncreasedContrast {
                                                Capsule()
                                                    .strokeBorder(palette.primaryInk.opacity(0.32), lineWidth: 1.0)
                                            }
                                        }
                                }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                    .frame(minHeight: ChimmoAffordance.minHitTarget)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.horizontal, 1)
        }
    }

    @ViewBuilder
    private func presetsSection(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ChimmoSectionTitle(
                title: String(localized: "lib_section_presets", defaultValue: "氛围搭配"),
                detail: String(format: String(localized: "lib_count_fmt", defaultValue: "%lld 组"), filteredPresets.count),
                isNight: palette.isNight,
                tint: accent
            )

            filterRibbon(accent: accent)

            if filteredPresets.isEmpty {
                Text(selectedFilter == .favorites
                     ? String(localized: "lib_empty_favorites", defaultValue: "轻点任意声景卡片右侧心形按钮，即可收集常听配方。")
                     : String(localized: "lib_empty_search", defaultValue: "没有匹配该关键词的声景"))
                    .font(ChimmoTypography.body(.subheadline))
                    .lineSpacing(ChimmoTypography.bodyLineSpacing)
                    .foregroundStyle(palette.secondaryInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 20)
                    .background {
                        galleryPorcelainSurface(cornerRadius: 20, activeTint: nil)
                    }
            } else {
                let presets = filteredPresets
                let groupShape = RoundedRectangle(cornerRadius: 20, style: .continuous)

                LazyVStack(spacing: 0) {
                    ForEach(Array(presets.enumerated()), id: \.element.id) { index, preset in
                        presetRow(preset)
                        if index < presets.count - 1 {
                            Rectangle()
                                .fill(palette.divider)
                                .frame(height: 0.5)
                                .padding(.leading, 62)
                        }
                    }
                }
                .clipShape(groupShape)
                .background {
                    galleryPorcelainSurface(cornerRadius: 20, activeTint: nil)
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

        return HStack(spacing: 4) {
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
                            .fill(active ? rowAccent : rowAccent.opacity(palette.isNight ? 0.18 : 0.11))
                            .frame(width: 36, height: 36)
                        Image(systemName: active ? "pause.fill" : preset.washKind.iconName)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(active ? palette.contrastInkOnAccent : rowAccent)
                    }

                    VStack(alignment: .leading, spacing: 3) {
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
                        barWidth: 3.2,
                        barHeight: 15,
                        barSpacing: 2.8
                    )
                }
                .padding(.leading, 14)
                .padding(.trailing, 4)
                .padding(.vertical, 11)
                .frame(minHeight: 58)
                .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.7))
            .accessibilityLabel(String(format: String(localized: "vo_pair_fmt", defaultValue: "%@ · %@"), preset.title, preset.subtitle))
            .accessibilityValue(active ? String(localized: "state_playing", defaultValue: "正在播放") : "")

            Button {
                vm.stats.toggleFavoritePreset(preset.id)
                if vm.hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
            } label: {
                Image(systemName: fav ? "heart.fill" : "heart")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(fav ? palette.homeAnchor : palette.secondaryInk.opacity(0.55))
                    .frame(width: ChimmoAffordance.minHitTarget, height: ChimmoAffordance.minHitTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
            .padding(.trailing, 4)
            .accessibilityLabel(fav
                                ? String(localized: "lib_unfav_vo", defaultValue: "取消收藏该声景")
                                : String(localized: "lib_fav_vo", defaultValue: "收藏该声景"))
            .accessibilityAddTraits(fav ? .isSelected : [])
        }
        .background(
            active
                ? rowAccent.opacity(palette.isNight ? 0.14 : 0.065)
                : Color.clear
        )
    }

    private var noteFriendsEntryRow: some View {
        NavigationLink {
            CharacterSoundTestView(palette: palette) { member in
                vm.auditionChimmoMember(member)
            }
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(palette.nightLampGold.opacity(palette.isNight ? 0.16 : 0.10))
                        .frame(width: 36, height: 36)
                    ChimmoCraftMark(.frissonSeed, color: palette.nightLampGold)
                        .frame(width: 17, height: 17)
                }

                VStack(alignment: .leading, spacing: 2.5) {
                    Text(String(localized: "lib_friends_title", defaultValue: "音符朋友（7 位）"))
                        .font(ChimmoTypography.title(.subheadline, weight: .semibold))
                        .foregroundStyle(palette.primaryInk)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(String(localized: "lib_friends_sub", defaultValue: "听 7 位音符朋友的琴声，随时开启或停止温柔合奏"))
                        .font(ChimmoTypography.caption(.caption))
                        .foregroundStyle(palette.secondaryInk)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .lineLimit(type.isAccessibilitySize ? 3 : 1)
                }

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.secondaryInk.opacity(0.50))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(minHeight: 58)
            .background {
                galleryPorcelainSurface(cornerRadius: 18, activeTint: nil)
            }
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.85))
    }

    // MARK: - Editorial Porcelain Container Helper

    private func galleryPorcelainSurface(cornerRadius: CGFloat, activeTint: Color?) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return shape
            .fill(palette.cardSurface)
            .overlay {
                if !reduceTransparency {
                    shape.fill(
                        LinearGradient(
                            stops: [
                                .init(color: Color.white.opacity(palette.isNight ? 0.045 : 0.56), location: 0.0),
                                .init(color: Color.clear, location: 0.42),
                                .init(color: (activeTint ?? palette.celadonAccent).opacity(palette.isNight ? 0.045 : 0.02), location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
            }
            .overlay {
                shape.strokeBorder(
                    activeTint != nil && isIncreasedContrast
                        ? activeTint!.opacity(0.75)
                        : galleryBorderColor,
                    lineWidth: galleryBorderWidth
                )
            }
            .shadow(
                color: palette.elevationShadow(dayOpacity: 0.045, nightOpacity: 0.26),
                radius: 10,
                y: 3.5
            )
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
