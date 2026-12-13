import SwiftUI

/// Full 40-piece Complete Chamber Repertoire View (Tab 2 Navigation Destination):
/// Editorial Apple Music Classical porcelain gallery with whisper-clean filter ribbons,
/// one unified grouped tracklist container with 0.5pt inset hairline dividers,
/// luminous active row tint + live equalizer bars, and borderless favorite controls.
public struct SpecimenArchiveSheet: View {
    @ObservedObject public var vm: ResonanceViewModel
    public let palette: ChimmoPalette

    @State private var searchText: String = ""
    @State private var selectedEra: EraFilter
    @State private var selectedVoice: MelodyVoice?
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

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

    private var isIncreasedContrast: Bool {
        contrast == .increased
    }

    private var containerRimColor: Color {
        if isIncreasedContrast {
            return palette.celadonAccent.opacity(palette.isNight ? 0.56 : 0.44)
        }
        return palette.isNight
            ? palette.celadonAccent.opacity(0.18)
            : Color(hex: 0x216E61).opacity(0.11)
    }

    private var containerRimWidth: CGFloat {
        isIncreasedContrast ? 1.5 : (reduceTransparency ? 1.0 : 0.65)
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
        let specimens = filteredSpecimens

        ZStack {
            AmbientPaperBackdrop(palette: palette, tint: accent, weatherWash: vm.washKind)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    repertoireActionBar(accent: accent)

                    VStack(alignment: .leading, spacing: 2) {
                        categoryFilterRibbon(accent: accent)
                        instrumentFilterRibbon(accent: accent)
                    }

                    if specimens.isEmpty {
                        Text(selectedEra == .favorites
                             ? String(localized: "picker_fav_empty", defaultValue: "轻点曲目右侧心形按钮，即可将常听曲目收入此处。")
                             : String(localized: "archive_empty_search", defaultValue: "没有匹配该关键词的曲目范例"))
                            .font(ChimmoTypography.body(.subheadline))
                            .lineSpacing(ChimmoTypography.bodyLineSpacing)
                            .foregroundStyle(palette.secondaryInk)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 22)
                            .background {
                                editorialGalleryContainer(cornerRadius: 20)
                            }
                    } else {
                        let groupShape = RoundedRectangle(cornerRadius: 20, style: .continuous)
                        LazyVStack(spacing: 0) {
                            ForEach(Array(specimens.enumerated()), id: \.element.id) { index, doc in
                                specimenRow(doc, accent: accent)
                                if index < specimens.count - 1 {
                                    Rectangle()
                                        .fill(palette.divider)
                                        .frame(height: 0.5)
                                        .padding(.leading, 62)
                                }
                            }
                        }
                        .clipShape(groupShape)
                        .background {
                            editorialGalleryContainer(cornerRadius: 20)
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
            .background {
                Capsule()
                    .fill(accent)
                    .shadow(color: accent.opacity(palette.isNight ? 0.28 : 0.18), radius: 7, y: 2.5)
            }
            .contentShape(Capsule())
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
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
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(accent)
                Text(String(localized: "player_shuffle_all", defaultValue: "随机播放"))
                    .font(ChimmoTypography.control(.caption, weight: .semibold))
                    .foregroundStyle(palette.primaryInk)
                    .lineLimit(1)
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: type.isAccessibilitySize ? nil : .infinity)
            .frame(minHeight: 42)
            .background {
                whisperTranslucentCapsule
            }
            .contentShape(Capsule())
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
        .frame(minHeight: ChimmoAffordance.minHitTarget)

        let modePill = Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                vm.cyclePlayMode()
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: vm.playMode.iconName)
                    .font(.caption.weight(.semibold))
                Text(vm.playMode.title)
                    .font(ChimmoTypography.controlFixed(size: 11.5, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(modeHighlighted ? palette.contrastInkOnAccent : palette.primaryInk)
            .padding(.horizontal, 12)
            .frame(minHeight: 42)
            .background {
                if modeHighlighted {
                    Capsule().fill(accent)
                } else {
                    whisperTranslucentCapsule
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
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
            HStack(spacing: 6) {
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
                                .font(ChimmoTypography.controlFixed(size: 12.5, weight: active ? .bold : .medium))
                            if cat.filter != .all && count > 0 {
                                Text("\(count)")
                                    .font(ChimmoTypography.metricFixed(size: 11, weight: .semibold))
                                    .opacity(active ? 0.90 : 0.62)
                            }
                        }
                        .foregroundStyle(
                            active
                                ? palette.contrastInkOnAccent
                                : (isIncreasedContrast ? palette.primaryInk : palette.secondaryInk)
                        )
                        .padding(.horizontal, 12)
                        .frame(minHeight: 34)
                        .background {
                            whisperFilterCapsule(isActive: active, accent: accent)
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                    .frame(minHeight: ChimmoAffordance.minHitTarget)
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            .padding(.horizontal, 1)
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
            HStack(spacing: 6) {
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        selectedVoice = nil
                    }
                } label: {
                    Text(String(localized: "archive_all_instruments", defaultValue: "全部乐器"))
                        .font(ChimmoTypography.controlFixed(size: 12, weight: allSelected ? .bold : .medium))
                        .foregroundStyle(
                            allSelected
                                ? palette.contrastInkOnAccent
                                : (isIncreasedContrast ? palette.primaryInk : palette.secondaryInk)
                        )
                        .padding(.horizontal, 12)
                        .frame(minHeight: 32)
                        .background {
                            whisperFilterCapsule(isActive: allSelected, accent: accent)
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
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
                                .font(.system(size: 11, weight: .semibold))
                            Text(voice.label)
                                .font(ChimmoTypography.controlFixed(size: 12, weight: active ? .bold : .medium))
                            if count > 0 {
                                Text("\(count)")
                                    .font(ChimmoTypography.metricFixed(size: 10.5, weight: .semibold))
                                    .opacity(active ? 0.90 : 0.62)
                            }
                        }
                        .foregroundStyle(
                            active
                                ? palette.contrastInkOnAccent
                                : (isIncreasedContrast ? palette.primaryInk : palette.secondaryInk)
                        )
                        .padding(.horizontal, 12)
                        .frame(minHeight: 32)
                        .background {
                            whisperFilterCapsule(isActive: active, accent: accent)
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                    .frame(minHeight: ChimmoAffordance.minHitTarget)
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            .padding(.horizontal, 1)
        }
    }

    private func specimenRow(_ doc: MelodyDocument, accent: Color) -> some View {
        let isCurrent = vm.isMusicLayerActive && vm.activeTrackDocument.specimenKey == doc.specimenKey
        let isPlayingThis = isCurrent && vm.isAnyAudioPlaying
        let isFav = vm.stats.isFavoriteSpecimen(doc.specimenKey)
        let modeColor = doc.scaleMode.skyAuroraColor(isNight: palette.isNight)
        let voiceLabel = doc.preferredVoice?.label ?? String(localized: "voice_piano", defaultValue: "毛毡钢琴")

        return HStack(alignment: .center, spacing: 4) {
            Button {
                vm.toggleTrackPlayPause(doc)
            } label: {
                HStack(alignment: .center, spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(isCurrent ? accent : modeColor.opacity(palette.isNight ? 0.18 : 0.10))
                            .frame(width: 36, height: 36)
                        if isPlayingThis {
                            ChimmoLiveEqualizerBars(
                                isPlaying: true,
                                color: palette.contrastInkOnAccent,
                                barWidth: 2.3,
                                maxHeight: 12
                            )
                        } else {
                            Image(systemName: "play.fill")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(isCurrent ? palette.contrastInkOnAccent : modeColor)
                                .offset(x: 0.7)
                        }
                    }

                    VStack(alignment: .leading, spacing: 3.5) {
                        Text(doc.title)
                            .font(ChimmoTypography.titleFixed(size: 14.5, weight: isCurrent ? .bold : .semibold))
                            .foregroundStyle(isCurrent ? accent : palette.primaryInk)
                            .lineLimit(type.isAccessibilitySize ? 3 : 1)
                            .multilineTextAlignment(.leading)

                        HStack(spacing: 5) {
                            Text("\(voiceLabel) · \(doc.formattedDurationLabel)")
                                .font(ChimmoTypography.metricFixed(size: 11, weight: .semibold))
                                .foregroundStyle(isCurrent ? accent : palette.secondaryInk)
                            Text("·")
                                .font(.caption2)
                                .foregroundStyle(palette.secondaryInk.opacity(0.45))
                            Text(doc.composerInsight?.isEmpty == false ? (doc.composerInsight ?? doc.subtitle) : doc.subtitle)
                                .font(ChimmoTypography.caption(.caption))
                                .foregroundStyle(palette.secondaryInk.opacity(0.86))
                                .lineLimit(type.isAccessibilitySize ? 3 : 1)
                                .multilineTextAlignment(.leading)
                        }
                    }

                    Spacer(minLength: 4)

                    if !type.isAccessibilitySize {
                        MiniMelodySparkline(
                            points: doc.sparklinePoints,
                            color: isCurrent ? accent : palette.secondaryInk.opacity(0.36),
                            isPlaying: isPlayingThis
                        )
                        .frame(width: 30, height: 16)
                    }
                }
                .padding(.leading, 14)
                .padding(.trailing, 4)
                .padding(.vertical, 12)
                .frame(minHeight: 58)
                .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.7))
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
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(isFav ? palette.homeAnchor : palette.secondaryInk.opacity(0.52))
                        .frame(width: ChimmoAffordance.minHitTarget, height: ChimmoAffordance.minHitTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                .padding(.trailing, 4)
                .accessibilityLabel(isFav
                                    ? String(localized: "archive_unfav_vo", defaultValue: "取消收藏该乐曲")
                                    : String(localized: "archive_fav_vo", defaultValue: "收藏该乐曲"))
                .accessibilityAddTraits(isFav ? .isSelected : [])
            }
        }
        .background(
            isCurrent
                ? accent.opacity(palette.isNight ? 0.14 : 0.065)
                : Color.clear
        )
    }

    // MARK: - Editorial Porcelain & Whisper Pill Helpers

    private var whisperTranslucentCapsule: some View {
        Capsule()
            .fill(
                reduceTransparency
                    ? palette.cardSurface
                    : palette.cardSurface.opacity(palette.isNight ? 0.72 : 0.82)
            )
            .overlay {
                Capsule()
                    .strokeBorder(containerRimColor, lineWidth: containerRimWidth)
            }
    }

    @ViewBuilder
    private func whisperFilterCapsule(isActive: Bool, accent: Color) -> some View {
        if isActive {
            Capsule()
                .fill(accent)
        } else {
            Capsule()
                .fill(
                    reduceTransparency
                        ? palette.insetStageSurface
                        : palette.insetStageSurface.opacity(palette.isNight ? 0.50 : 0.60)
                )
                .overlay {
                    if isIncreasedContrast {
                        Capsule()
                            .strokeBorder(palette.primaryInk.opacity(0.32), lineWidth: 1.0)
                    }
                }
        }
    }

    private func editorialGalleryContainer(cornerRadius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return shape
            .fill(palette.cardSurface)
            .overlay {
                if !reduceTransparency {
                    shape.fill(
                        LinearGradient(
                            stops: [
                                .init(color: Color.white.opacity(palette.isNight ? 0.04 : 0.52), location: 0.0),
                                .init(color: Color.clear, location: 0.36)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
            }
            .overlay {
                shape.strokeBorder(containerRimColor, lineWidth: containerRimWidth)
            }
            .shadow(
                color: palette.elevationShadow(dayOpacity: 0.045, nightOpacity: 0.26),
                radius: 10,
                y: 3.5
            )
    }
}

// MARK: - Unified 40-Piece Mint-Celadon Music Queue & Picker Sheet (Shared by Home, Tuner & Full-Screen)

public struct ChamberMusicPickerSheet: View {
    @ObservedObject public var vm: ResonanceViewModel
    public let palette: ChimmoPalette

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var searchText: String = ""
    @State private var selectedEra: SpecimenArchiveSheet.EraFilter = .all

    public init(vm: ResonanceViewModel, palette: ChimmoPalette) {
        self.vm = vm
        self.palette = palette
    }

    private var isIncreasedContrast: Bool {
        contrast == .increased
    }

    private var containerRimColor: Color {
        if isIncreasedContrast {
            return palette.celadonAccent.opacity(palette.isNight ? 0.56 : 0.44)
        }
        return palette.isNight
            ? palette.celadonAccent.opacity(0.18)
            : Color(hex: 0x216E61).opacity(0.11)
    }

    private var containerRimWidth: CGFloat {
        isIncreasedContrast ? 1.5 : (reduceTransparency ? 1.0 : 0.65)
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
        let works = filteredWorks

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
                    VStack(alignment: .leading, spacing: 14) {
                        // Top Now-Playing Console (Track Info + Symmetric Music On/Off + Borderless Transport + Volume)
                        VStack(alignment: .leading, spacing: 14) {
                            HStack(alignment: .center, spacing: 12) {
                                ZStack {
                                    Circle()
                                        .fill(musicActive ? accent.opacity(palette.isNight ? 0.22 : 0.12) : palette.insetStageSurface)
                                        .frame(width: 40, height: 40)
                                    if musicActive && isPlaying {
                                        ChimmoLiveEqualizerBars(
                                            isPlaying: true,
                                            color: accent,
                                            barWidth: 2.3,
                                            maxHeight: 13
                                        )
                                    } else {
                                        Image(systemName: musicActive ? (currentDoc.preferredVoice?.iconName ?? "pianokeys") : "speaker.slash")
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(musicActive ? accent : palette.secondaryInk)
                                    }
                                }

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(statusEyebrow)
                                        .font(ChimmoTypography.controlFixed(size: 11, weight: .semibold))
                                        .foregroundStyle(musicActive && isPlaying ? accent : palette.secondaryInk)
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
                                            .font(.system(size: 10.5, weight: .semibold))
                                        Text(musicActive
                                             ? String(localized: "player_music_layer_on", defaultValue: "轻音乐已开")
                                             : String(localized: "player_music_layer_off", defaultValue: "轻音乐已关"))
                                            .font(ChimmoTypography.controlFixed(size: 11, weight: .semibold))
                                            .lineLimit(1)
                                    }
                                    .foregroundStyle(musicActive ? palette.contrastInkOnAccent : palette.secondaryInk)
                                    .padding(.horizontal, 10)
                                    .frame(minHeight: 32)
                                    .background {
                                        if musicActive {
                                            Capsule().fill(accent)
                                        } else {
                                            Capsule()
                                                .fill(palette.insetStageSurface.opacity(palette.isNight ? 0.65 : 0.80))
                                        }
                                    }
                                    .contentShape(Capsule())
                                }
                                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                                .frame(minHeight: ChimmoAffordance.minHitTarget)
                                .accessibilityLabel(String(localized: "trio_music_toggle_vo", defaultValue: "开启或关闭轻音乐声道"))
                                .accessibilityAddTraits(musicActive ? .isSelected : [])
                            }

                            // Calm Borderless Apple-Music Transport Bar (`PlayMode / Prev / Play-Pause / Next / Favorite`)
                            HStack(spacing: 6) {
                                Button {
                                    vm.cyclePlayMode()
                                } label: {
                                    VStack(spacing: 3) {
                                        Image(systemName: vm.playMode.iconName)
                                            .font(.system(size: 15, weight: .semibold))
                                            .foregroundStyle(modeHighlighted ? accent : palette.secondaryInk)
                                        Circle()
                                            .fill(modeHighlighted ? accent : Color.clear)
                                            .frame(width: 3.5, height: 3.5)
                                    }
                                    .frame(width: ChimmoAffordance.minHitTarget, height: ChimmoAffordance.minHitTarget)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                                .accessibilityLabel(String(localized: "player_cycle_mode_vo", defaultValue: "切换播放模式"))
                                .accessibilityValue(vm.playMode.title)
                                .accessibilityAddTraits(modeHighlighted ? .isSelected : [])

                                Spacer(minLength: 2)

                                Button {
                                    vm.playPreviousTrack()
                                } label: {
                                    Image(systemName: "backward.fill")
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundStyle(palette.primaryInk)
                                        .frame(width: ChimmoAffordance.minHitTarget, height: ChimmoAffordance.minHitTarget)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
                                .accessibilityLabel(String(localized: "action_prev_track", defaultValue: "上一首"))

                                Button {
                                    vm.togglePrimaryPlayback()
                                } label: {
                                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                                        .font(.system(size: 18, weight: .bold))
                                        .foregroundStyle(palette.contrastInkOnAccent)
                                        .offset(x: isPlaying ? 0 : 1.0)
                                        .frame(width: 48, height: 48)
                                        .background {
                                            Circle()
                                                .fill(accent)
                                                .shadow(color: accent.opacity(palette.isNight ? 0.34 : 0.24), radius: 8, y: 3)
                                        }
                                        .contentShape(Circle())
                                }
                                .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
                                .frame(minWidth: ChimmoAffordance.minHitTarget, minHeight: ChimmoAffordance.minHitTarget)
                                .accessibilityLabel(isPlaying
                                                    ? String(localized: "action_pause_sound", defaultValue: "暂停播放")
                                                    : String(localized: "action_play_sound", defaultValue: "开始播放"))

                                Button {
                                    vm.playNextTrack(autoPlay: true)
                                } label: {
                                    Image(systemName: "forward.fill")
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundStyle(palette.primaryInk)
                                        .frame(width: ChimmoAffordance.minHitTarget, height: ChimmoAffordance.minHitTarget)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
                                .accessibilityLabel(String(localized: "action_next_track", defaultValue: "下一首"))

                                Spacer(minLength: 2)

                                let isFav = vm.isCurrentTrackFavorite
                                Button {
                                    vm.toggleCurrentTrackFavorite()
                                } label: {
                                    Image(systemName: isFav ? "heart.fill" : "heart")
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(isFav ? palette.homeAnchor : palette.secondaryInk)
                                        .frame(width: ChimmoAffordance.minHitTarget, height: ChimmoAffordance.minHitTarget)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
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
                        .padding(16)
                        .background {
                            pickerGalleryContainer(cornerRadius: 20)
                        }

                        pickerFilterRibbon(accent: accent)

                        if works.isEmpty {
                            Text(selectedEra == .favorites
                                 ? String(localized: "picker_fav_empty", defaultValue: "轻点曲目右侧心形按钮，即可将常听曲目收入此处。")
                                 : String(localized: "archive_empty_search", defaultValue: "没有匹配该关键词的曲目范例"))
                                .font(ChimmoTypography.body(.subheadline))
                                .lineSpacing(ChimmoTypography.bodyLineSpacing)
                                .foregroundStyle(palette.secondaryInk)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 20)
                                .background {
                                    pickerGalleryContainer(cornerRadius: 20)
                                }
                        } else {
                            let groupShape = RoundedRectangle(cornerRadius: 20, style: .continuous)
                            LazyVStack(spacing: 0) {
                                ForEach(Array(works.enumerated()), id: \.element.id) { index, doc in
                                    pickerRow(doc, accent: accent)
                                    if index < works.count - 1 {
                                        Rectangle()
                                            .fill(palette.divider)
                                            .frame(height: 0.5)
                                            .padding(.leading, 62)
                                    }
                                }
                            }
                            .clipShape(groupShape)
                            .background {
                                pickerGalleryContainer(cornerRadius: 20)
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
            HStack(spacing: 6) {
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
                                .font(ChimmoTypography.controlFixed(size: 12.5, weight: active ? .bold : .medium))
                            if item.filter != .all && cnt > 0 {
                                Text("\(cnt)")
                                    .font(ChimmoTypography.metricFixed(size: 11, weight: .semibold))
                                    .opacity(active ? 0.90 : 0.62)
                            }
                        }
                        .foregroundStyle(
                            active
                                ? palette.contrastInkOnAccent
                                : (isIncreasedContrast ? palette.primaryInk : palette.secondaryInk)
                        )
                        .padding(.horizontal, 12)
                        .frame(minHeight: 34)
                        .background {
                            if active {
                                Capsule().fill(accent)
                            } else {
                                Capsule()
                                    .fill(
                                        reduceTransparency
                                            ? palette.insetStageSurface
                                            : palette.insetStageSurface.opacity(palette.isNight ? 0.50 : 0.60)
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
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            .padding(.horizontal, 1)
        }
    }

    private func pickerRow(_ doc: MelodyDocument, accent: Color) -> some View {
        let isCurrent = vm.isMusicLayerActive && vm.activeTrackDocument.specimenKey == doc.specimenKey
        let isPlayingThis = isCurrent && vm.isAnyAudioPlaying
        let isFav = vm.stats.isFavoriteSpecimen(doc.specimenKey)
        let voiceLabel = doc.preferredVoice?.label ?? String(localized: "voice_piano", defaultValue: "毛毡钢琴")

        return HStack(spacing: 4) {
            Button {
                vm.toggleTrackPlayPause(doc)
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(isCurrent ? accent : accent.opacity(palette.isNight ? 0.18 : 0.10))
                            .frame(width: 36, height: 36)
                        if isPlayingThis {
                            ChimmoLiveEqualizerBars(
                                isPlaying: true,
                                color: palette.contrastInkOnAccent,
                                barWidth: 2.3,
                                maxHeight: 12
                            )
                        } else {
                            Image(systemName: "play.fill")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(isCurrent ? palette.contrastInkOnAccent : accent)
                                .offset(x: 0.7)
                        }
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(doc.title)
                            .font(ChimmoTypography.titleFixed(size: 14.5, weight: isCurrent ? .bold : .semibold))
                            .foregroundStyle(isCurrent ? accent : palette.primaryInk)
                            .lineLimit(type.isAccessibilitySize ? 2 : 1)
                            .multilineTextAlignment(.leading)

                        Text("\(voiceLabel) · \(doc.formattedDurationLabel) · \(doc.subtitle)")
                            .font(ChimmoTypography.caption(.caption))
                            .foregroundStyle(palette.secondaryInk)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    if !type.isAccessibilitySize {
                        MiniMelodySparkline(
                            points: doc.sparklinePoints,
                            color: isCurrent ? accent : palette.secondaryInk.opacity(0.36),
                            isPlaying: isPlayingThis
                        )
                        .frame(width: 32, height: 16)
                    }
                }
                .padding(.leading, 14)
                .padding(.trailing, 4)
                .padding(.vertical, 11)
                .frame(minHeight: 56)
                .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.7))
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
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(isFav ? palette.homeAnchor : palette.secondaryInk.opacity(0.52))
                        .frame(width: ChimmoAffordance.minHitTarget, height: ChimmoAffordance.minHitTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                .padding(.trailing, 4)
                .accessibilityLabel(isFav
                                    ? String(localized: "archive_unfav_vo", defaultValue: "取消收藏该乐曲")
                                    : String(localized: "archive_fav_vo", defaultValue: "收藏该乐曲"))
                .accessibilityAddTraits(isFav ? .isSelected : [])
            }
        }
        .background(
            isCurrent
                ? accent.opacity(palette.isNight ? 0.14 : 0.065)
                : Color.clear
        )
    }

    private func pickerGalleryContainer(cornerRadius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return shape
            .fill(palette.cardSurface)
            .overlay {
                if !reduceTransparency {
                    shape.fill(
                        LinearGradient(
                            stops: [
                                .init(color: Color.white.opacity(palette.isNight ? 0.04 : 0.52), location: 0.0),
                                .init(color: Color.clear, location: 0.36)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
            }
            .overlay {
                shape.strokeBorder(containerRimColor, lineWidth: containerRimWidth)
            }
            .shadow(
                color: palette.elevationShadow(dayOpacity: 0.045, nightOpacity: 0.26),
                radius: 10,
                y: 3.5
            )
    }
}
