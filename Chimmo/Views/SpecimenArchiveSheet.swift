import SwiftUI

/// Full 40-piece Complete Chamber Repertoire View (Tab 2 Navigation Destination):
/// Editorial open-porcelain layout with Mint-Celadon ink-underline era & favorites tabs,
/// instrument & full-length duration badges (`1:24`), solo listening, and 1-tap soundscape layering.
public struct SpecimenArchiveSheet: View {
    @ObservedObject public var vm: ResonanceViewModel
    public let palette: ChimmoPalette

    @State private var searchText: String = ""
    @State private var selectedEra: EraFilter = .all
    @Environment(\.dynamicTypeSize) private var type

    public enum EraFilter: String, CaseIterable, Identifiable {
        case all
        case favorites
        case romantic
        case classical
        case original

        public var id: String { rawValue }
    }

    public init(vm: ResonanceViewModel, palette: ChimmoPalette) {
        self.vm = vm
        self.palette = palette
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
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !query.isEmpty {
                return doc.title.localizedCaseInsensitiveContains(query)
                    || doc.subtitle.localizedCaseInsensitiveContains(query)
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
            AmbientPaperBackdrop(palette: palette, tint: accent)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    categoryFilterRibbon(accent: accent)

                    if filteredSpecimens.isEmpty {
                        Text(selectedEra == .favorites
                             ? String(localized: "picker_fav_empty", defaultValue: "轻点曲目右侧心形图标，即可将常听曲目收入此处。")
                             : String(localized: "archive_empty_search", defaultValue: "没有匹配该关键词的曲目范例"))
                            .font(.system(.subheadline, design: .serif))
                            .lineSpacing(ChimmoTypography.bodyLineSpacing)
                            .foregroundStyle(palette.secondaryInk)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 24)
                    } else {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(filteredSpecimens.enumerated()), id: \.element.id) { idx, doc in
                                specimenRow(doc, accent: accent)
                                if idx < filteredSpecimens.count - 1 {
                                    Rectangle()
                                        .fill(palette.divider.opacity(0.65))
                                        .frame(height: 0.5)
                                        .padding(.leading, 50)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 10)
                .padding(.bottom, (vm.isResonancePlaying || vm.isSpecimenPlaying) ? 96 : 38)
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
            HStack(spacing: 22) {
                ForEach(categories, id: \.filter) { cat in
                    let active = (selectedEra == cat.filter)
                    let count = eraCount(for: cat.filter)
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            selectedEra = cat.filter
                        }
                    } label: {
                        VStack(spacing: 6) {
                            HStack(spacing: 4) {
                                Text(cat.title)
                                    .font(.system(.subheadline, design: .serif).weight(active ? .bold : .regular))
                                    .tracking(0.25)
                                if cat.filter != .all && count > 0 {
                                    Text("\(count)")
                                        .font(.system(.caption2, design: .rounded).weight(.semibold).monospacedDigit())
                                        .opacity(active ? 0.90 : 0.55)
                                }
                            }
                            .foregroundStyle(active ? palette.primaryInk : palette.secondaryInk.opacity(0.85))
                            Capsule()
                                .fill(active ? accent : Color.clear)
                                .frame(width: 20, height: 2)
                        }
                        .frame(minHeight: ChimmoAffordance.minHitTarget)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.6))
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            .padding(.trailing, 8)
        }
    }

    private func specimenRow(_ doc: MelodyDocument, accent: Color) -> some View {
        let isSoloPlaying = (vm.activeSpecimen?.specimenKey == doc.specimenKey && vm.isSpecimenPlaying)
        let isLayeredInScene = (vm.selectedSpecimenKey == doc.specimenKey && vm.musicLevel > 0.02 && vm.isResonancePlaying && !vm.isSpecimenPlaying)
        let isFav = vm.stats.isFavoriteSpecimen(doc.specimenKey)
        let modeColor = doc.scaleMode.skyAuroraColor(isNight: palette.isNight)
        let voiceLabel = doc.preferredVoice?.label ?? String(localized: "voice_piano", defaultValue: "毛毡钢琴")

        return HStack(alignment: .center, spacing: 10) {
            Button {
                vm.toggleSpecimenPlayback(doc)
            } label: {
                HStack(alignment: .center, spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(isSoloPlaying ? accent : (isLayeredInScene ? accent.opacity(0.18) : palette.insetStageSurface.opacity(0.82)))
                            .frame(width: 36, height: 36)
                        Image(systemName: isSoloPlaying ? "pause.fill" : (isLayeredInScene ? "waveform" : "play.fill"))
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(isSoloPlaying ? palette.contrastInkOnAccent : (isLayeredInScene ? accent : modeColor))
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 7) {
                            Text(doc.title)
                                .font(.system(.subheadline, design: .serif).weight((isSoloPlaying || isLayeredInScene) ? .bold : .semibold))
                                .tracking(ChimmoTypography.titleTracking)
                                .foregroundStyle((isSoloPlaying || isLayeredInScene) ? accent : palette.primaryInk)
                                .lineLimit(type.isAccessibilitySize ? 3 : 1)
                                .multilineTextAlignment(.leading)

                            if isLayeredInScene {
                                Text(String(localized: "picker_layered_badge", defaultValue: "伴奏中"))
                                    .font(.system(size: 10, weight: .semibold, design: .serif))
                                    .foregroundStyle(accent)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1.5)
                                    .background(Capsule().fill(accent.opacity(palette.isNight ? 0.22 : 0.12)))
                            }
                        }

                        HStack(spacing: 6) {
                            Text("\(voiceLabel) · \(doc.formattedDurationLabel)")
                                .font(.system(size: 11, weight: .medium, design: .rounded).monospacedDigit())
                                .foregroundStyle(accent.opacity(0.90))
                            Text("·")
                                .font(.caption2)
                                .foregroundStyle(palette.secondaryInk.opacity(0.5))
                            Text(doc.composerInsight?.isEmpty == false ? (doc.composerInsight ?? doc.subtitle) : doc.subtitle)
                                .font(.caption)
                                .foregroundStyle(palette.secondaryInk)
                                .lineLimit(type.isAccessibilitySize ? 4 : 1)
                                .multilineTextAlignment(.leading)
                        }
                    }

                    Spacer(minLength: 4)
                }
                .padding(.vertical, ChimmoTypography.rowVerticalPadding)
                .frame(minHeight: ChimmoAffordance.minHitTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.6))
            .accessibilityLabel("\(doc.title)，\(voiceLabel)，\(doc.formattedDurationLabel)")
            .accessibilityValue(isSoloPlaying ? String(localized: "state_playing", defaultValue: "正在播放") : "")

            // 1-Tap Layer into Prairie Soundscape button
            Button {
                vm.selectAmbientMusicSpecimen(doc, autoStart: true)
            } label: {
                Image(systemName: isLayeredInScene ? "checkmark.circle.fill" : "plus.circle")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(isLayeredInScene ? accent : palette.secondaryInk.opacity(0.62))
                    .frame(width: 36, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.7))
            .accessibilityLabel(String(localized: "picker_layer_into_scene", defaultValue: "伴入天光声景"))

            // Shared Favorite Heart button
            if let key = doc.specimenKey {
                Button {
                    vm.stats.toggleFavoriteSpecimen(key)
                    if vm.hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
                } label: {
                    Image(systemName: isFav ? "heart.fill" : "heart")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(isFav ? palette.homeAnchor : palette.secondaryInk.opacity(0.42))
                        .frame(width: 36, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.7))
                .accessibilityLabel(isFav
                                    ? String(localized: "archive_unfav_vo", defaultValue: "取消收藏该乐曲")
                                    : String(localized: "archive_fav_vo", defaultValue: "收藏该乐曲"))
            }
        }
    }
}

// MARK: - Unified 40-Piece Mint-Celadon Chamber Music Picker Sheet (Shared by Home, Tuner & Full-Screen)

/// Benchmarked to Endel x Apple Music Classical:
/// Allows picking any of the 40 complete classical & original chamber works directly from Home or Full-Screen,
/// adjusting chamber music volume inline, muting music for pure white noise, and sharing favorites with the Library tab.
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
                    || (doc.preferredVoice?.label.localizedCaseInsensitiveContains(query) ?? false)
                    || (doc.composerInsight?.localizedCaseInsensitiveContains(query) ?? false)
            }
            return true
        }
    }

    public var body: some View {
        let accent = palette.celadonAccent
        let currentDoc = vm.currentAmbientSpecimen
        let musicActive = vm.musicLevel > 0.02

        NavigationStack {
            ZStack {
                AmbientPaperBackdrop(palette: palette, tint: accent)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        // Top Active Chamber Piece & Inline Music Level Console
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(alignment: .center, spacing: 12) {
                                ZStack {
                                    Circle()
                                        .fill(musicActive ? accent.opacity(palette.isNight ? 0.24 : 0.14) : palette.insetStageSurface)
                                        .frame(width: 40, height: 40)
                                    Image(systemName: musicActive ? (currentDoc.preferredVoice?.iconName ?? "pianokeys") : "speaker.slash")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(musicActive ? accent : palette.secondaryInk)
                                }

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(String(localized: "picker_current_ambient", defaultValue: "当前伴奏曲目"))
                                        .font(.system(size: 11, weight: .semibold, design: .serif))
                                        .tracking(0.35)
                                        .foregroundStyle(palette.secondaryInk)
                                    Text(musicActive
                                         ? currentDoc.title
                                         : String(localized: "picker_mute_music", defaultValue: "仅听自然白噪音（关闭琴音）"))
                                        .font(.system(.subheadline, design: .serif).weight(.bold))
                                        .tracking(0.2)
                                        .foregroundStyle(palette.primaryInk)
                                        .lineLimit(1)
                                }

                                Spacer(minLength: 6)

                                Button {
                                    if musicActive {
                                        vm.setMusicLevel(0.0, autoStart: false)
                                    } else {
                                        vm.setMusicLevel(0.50, autoStart: true)
                                    }
                                } label: {
                                    Text(musicActive
                                         ? String(localized: "ts_music_off", defaultValue: "琴音关")
                                         : String(localized: "action_play", defaultValue: "开启"))
                                        .font(.system(.caption, design: .serif).weight(.bold))
                                        .foregroundStyle(musicActive ? palette.secondaryInk : palette.contrastInkOnAccent)
                                        .padding(.horizontal, 12)
                                        .frame(minHeight: 34)
                                        .background(
                                            Capsule()
                                                .fill(musicActive ? palette.insetStageSurface : accent)
                                        )
                                }
                                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.7))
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
                        .padding(14)
                        .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card, tint: accent)

                        pickerFilterRibbon(accent: accent)

                        if filteredWorks.isEmpty {
                            Text(selectedEra == .favorites
                                 ? String(localized: "picker_fav_empty", defaultValue: "轻点曲目右侧心形图标，即可将常听曲目收入此处。")
                                 : String(localized: "archive_empty_search", defaultValue: "没有匹配该关键词的曲目范例"))
                                .font(.system(.subheadline, design: .serif))
                                .foregroundStyle(palette.secondaryInk)
                                .padding(.vertical, 20)
                        } else {
                            LazyVStack(spacing: 0) {
                                ForEach(Array(filteredWorks.enumerated()), id: \.element.id) { idx, doc in
                                    pickerRow(doc, accent: accent)
                                    if idx < filteredWorks.count - 1 {
                                        Rectangle()
                                            .fill(palette.divider.opacity(0.65))
                                            .frame(height: 0.5)
                                            .padding(.leading, 48)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 32)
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
            HStack(spacing: 20) {
                ForEach(tabs, id: \.filter) { item in
                    let active = (selectedEra == item.filter)
                    let cnt = eraCount(for: item.filter)
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            selectedEra = item.filter
                        }
                    } label: {
                        VStack(spacing: 5) {
                            HStack(spacing: 4) {
                                Text(item.title)
                                    .font(.system(.subheadline, design: .serif).weight(active ? .bold : .regular))
                                    .tracking(0.2)
                                if item.filter != .all && cnt > 0 {
                                    Text("\(cnt)")
                                        .font(.system(.caption2, design: .rounded).weight(.semibold).monospacedDigit())
                                        .opacity(active ? 0.90 : 0.55)
                                }
                            }
                            .foregroundStyle(active ? palette.primaryInk : palette.secondaryInk)
                            Capsule()
                                .fill(active ? accent : Color.clear)
                                .frame(width: 18, height: 2)
                        }
                        .frame(minHeight: 40)
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.6))
                }
            }
        }
    }

    private func pickerRow(_ doc: MelodyDocument, accent: Color) -> some View {
        let selected = (vm.selectedSpecimenKey == doc.specimenKey && vm.musicLevel > 0.02)
        let isFav = vm.stats.isFavoriteSpecimen(doc.specimenKey)
        let voiceLabel = doc.preferredVoice?.label ?? String(localized: "voice_piano", defaultValue: "毛毡钢琴")

        return HStack(spacing: 10) {
            Button {
                vm.selectAmbientMusicSpecimen(doc, autoStart: true)
            } label: {
                HStack(spacing: 13) {
                    ZStack {
                        Circle()
                            .fill(selected ? accent : palette.insetStageSurface.opacity(0.85))
                            .frame(width: 34, height: 34)
                        Image(systemName: selected ? "waveform" : (doc.preferredVoice?.iconName ?? "music.note"))
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(selected ? palette.contrastInkOnAccent : accent)
                    }

                    VStack(alignment: .leading, spacing: 3.5) {
                        Text(doc.title)
                            .font(.system(.subheadline, design: .serif).weight(selected ? .bold : .semibold))
                            .tracking(0.2)
                            .foregroundStyle(selected ? accent : palette.primaryInk)
                            .lineLimit(type.isAccessibilitySize ? 2 : 1)
                            .multilineTextAlignment(.leading)

                        Text("\(voiceLabel) · \(doc.formattedDurationLabel) · \(doc.subtitle)")
                            .font(.caption)
                            .foregroundStyle(palette.secondaryInk)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    MiniMelodySparkline(
                        points: doc.sparklinePoints,
                        color: selected ? accent : palette.secondaryInk.opacity(0.45),
                        isPlaying: selected && vm.isResonancePlaying
                    )
                    .frame(width: 40, height: 18)
                }
                .padding(.vertical, 13)
                .frame(minHeight: ChimmoAffordance.minHitTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.6))
            .accessibilityAddTraits(selected ? .isSelected : [])

            if let key = doc.specimenKey {
                Button {
                    vm.stats.toggleFavoriteSpecimen(key)
                    if vm.hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
                } label: {
                    Image(systemName: isFav ? "heart.fill" : "heart")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(isFav ? palette.homeAnchor : palette.secondaryInk.opacity(0.40))
                        .frame(width: 38, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.7))
                .accessibilityLabel(isFav
                                    ? String(localized: "archive_unfav_vo", defaultValue: "取消收藏该乐曲")
                                    : String(localized: "archive_fav_vo", defaultValue: "收藏该乐曲"))
            }
        }
    }
}
