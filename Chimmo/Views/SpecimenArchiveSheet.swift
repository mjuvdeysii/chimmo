import SwiftUI

/// Full 40-piece Complete Chamber Repertoire View (Tab 2 Navigation Destination):
/// Benchmarked to Apple Music Classical x (Not Boring) Weather x Things 3 —
/// Mint-Celadon porcelain layout, Dual-Voice humanist typography, 2.5D tactile filter & layer keycaps,
/// and universal symmetric On/Off toggles on solo audition, soundscape layering, and category filters.
public struct SpecimenArchiveSheet: View {
    @ObservedObject public var vm: ResonanceViewModel
    public let palette: ChimmoPalette

    @State private var searchText: String = ""
    @State private var selectedEra: EraFilter = .all
    @State private var isScrubbingSolo: Bool = false
    @State private var scrubDraftSeconds: Double = 0.0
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
                VStack(alignment: .leading, spacing: 18) {
                    if vm.isSpecimenPlaying, let activeDoc = vm.activeSpecimen {
                        soloAuditionPlayerCard(activeDoc, accent: accent)
                    }

                    categoryFilterRibbon(accent: accent)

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
                .padding(.bottom, (vm.isResonancePlaying || vm.isSpecimenPlaying) ? 98 : 40)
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

    private func formatMMSS(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    // MARK: - Interactive Solo Audition Chamber Console (Scrubbable Full-Length Progress + Symmetric Layer Bridge)

    private func soloAuditionPlayerCard(_ doc: MelodyDocument, accent: Color) -> some View {
        let totalDur = max(1.0, doc.totalDuration)
        let shownElapsed = isScrubbingSolo ? scrubDraftSeconds : min(totalDur, vm.specimenElapsedSeconds)
        let voiceLabel = doc.preferredVoice?.label ?? String(localized: "voice_piano", defaultValue: "毛毡钢琴")

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    Circle()
                        .fill(accent.opacity(palette.isNight ? 0.24 : 0.14))
                        .frame(width: 40, height: 40)
                    Image(systemName: doc.preferredVoice?.iconName ?? "pianokeys")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(accent)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(doc.title)
                        .font(ChimmoTypography.titleFixed(size: 15.5, weight: .bold))
                        .foregroundStyle(palette.primaryInk)
                        .lineLimit(1)
                    Text("\(voiceLabel) · \(doc.composerBadgeLabel)")
                        .font(ChimmoTypography.caption(.caption, weight: .medium))
                        .foregroundStyle(palette.secondaryInk)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Button {
                    vm.selectAmbientMusicSpecimen(doc, autoStart: true)
                } label: {
                    Text(String(localized: "picker_layer_into_scene", defaultValue: "伴入天光声景"))
                        .font(ChimmoTypography.controlFixed(size: 11.5, weight: .bold))
                        .foregroundStyle(palette.contrastInkOnAccent)
                        .padding(.horizontal, 11)
                        .frame(minHeight: 34)
                        .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: true, isCapsule: true)
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
            }

            VStack(spacing: 6) {
                Slider(
                    value: Binding(
                        get: { shownElapsed },
                        set: { newVal in
                            scrubDraftSeconds = newVal
                        }
                    ),
                    in: 0.0...totalDur,
                    onEditingChanged: { editing in
                        if editing {
                            scrubDraftSeconds = vm.specimenElapsedSeconds
                            isScrubbingSolo = true
                        } else {
                            let target = scrubDraftSeconds
                            isScrubbingSolo = false
                            vm.seekSpecimenAudition(to: target)
                        }
                    }
                )
                .tint(accent)
                .accessibilityLabel(String(localized: "np_scrub_progress_vo", defaultValue: "乐曲播放进度"))

                HStack {
                    Text(formatMMSS(shownElapsed))
                        .font(ChimmoTypography.metricFixed(size: 11, weight: .semibold))
                        .foregroundStyle(accent)
                    Spacer()
                    HStack(spacing: 12) {
                        Button {
                            vm.cycleSpecimenAudition(step: -1)
                        } label: {
                            Image(systemName: "backward.end.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(palette.primaryInk)
                                .frame(width: 34, height: 34)
                                .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: false, isCapsule: true)
                        }
                        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                        .accessibilityLabel(String(localized: "action_prev_track", defaultValue: "上一首"))

                        Button {
                            vm.stopSpecimenPlayback()
                        } label: {
                            Image(systemName: "stop.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(palette.contrastInkOnAccent)
                                .frame(width: 36, height: 36)
                                .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: true, isCapsule: true)
                        }
                        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
                        .accessibilityLabel(String(localized: "action_pause_specimen", defaultValue: "停止试听"))

                        Button {
                            vm.cycleSpecimenAudition(step: 1)
                        } label: {
                            Image(systemName: "forward.end.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(palette.primaryInk)
                                .frame(width: 34, height: 34)
                                .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: false, isCapsule: true)
                        }
                        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                        .accessibilityLabel(String(localized: "action_next_track", defaultValue: "下一首"))
                    }
                    Spacer()
                    Text(doc.formattedDurationLabel)
                        .font(ChimmoTypography.metricFixed(size: 11, weight: .medium))
                        .foregroundStyle(palette.secondaryInk)
                }
            }
        }
        .padding(15)
        .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card, tint: accent)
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

    private func specimenRow(_ doc: MelodyDocument, accent: Color) -> some View {
        let isSoloPlaying = (vm.activeSpecimen?.specimenKey == doc.specimenKey && vm.isSpecimenPlaying)
        let isLayeredInScene = (!vm.isSpecimenPlaying && vm.selectedSpecimenKey == doc.specimenKey && vm.musicLevel > 0.02)
        let highlighted = isSoloPlaying || (isLayeredInScene && vm.isResonancePlaying)
        let isFav = vm.stats.isFavoriteSpecimen(doc.specimenKey)
        let modeColor = doc.scaleMode.skyAuroraColor(isNight: palette.isNight)
        let voiceLabel = doc.preferredVoice?.label ?? String(localized: "voice_piano", defaultValue: "毛毡钢琴")

        return HStack(alignment: .center, spacing: 6) {
            Button {
                vm.toggleSpecimenPlayback(doc)
            } label: {
                HStack(alignment: .center, spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(isSoloPlaying ? accent : modeColor.opacity(palette.isNight ? 0.22 : 0.12))
                            .frame(width: 36, height: 36)
                        Image(systemName: isSoloPlaying ? "pause.fill" : "play.fill")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(isSoloPlaying ? palette.contrastInkOnAccent : modeColor)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(doc.title)
                            .font(ChimmoTypography.titleFixed(size: 14.5, weight: highlighted ? .bold : .semibold))
                            .foregroundStyle(highlighted ? accent : palette.primaryInk)
                            .lineLimit(type.isAccessibilitySize ? 3 : 1)
                            .multilineTextAlignment(.leading)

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
                }
                .padding(.leading, 12)
                .padding(.vertical, 12)
                .frame(minHeight: 58)
                .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
            .accessibilityLabel("\(doc.title)，\(voiceLabel)，\(doc.formattedDurationLabel)")
            .accessibilityValue(isSoloPlaying ? String(localized: "state_playing", defaultValue: "正在播放") : "")

            // Symmetric 1-Tap Layer / Unlayer Tactile Pill Button (`+ 伴景` <-> `已伴入`)
            Button {
                vm.toggleAmbientMusicSpecimen(doc, autoStart: true)
            } label: {
                Text(isLayeredInScene
                     ? String(localized: "picker_layered_on_short", defaultValue: "已伴入")
                     : String(localized: "picker_layer_add_short", defaultValue: "+ 伴景"))
                    .font(ChimmoTypography.controlFixed(size: 11, weight: .bold))
                    .foregroundStyle(isLayeredInScene ? palette.contrastInkOnAccent : accent)
                    .padding(.horizontal, 9)
                    .frame(height: 32)
                    .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: isLayeredInScene, isCapsule: true)
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.9))
            .frame(minHeight: ChimmoAffordance.minHitTarget)
            .accessibilityLabel(isLayeredInScene
                                ? String(localized: "picker_unlayer_vo", defaultValue: "取消伴入天光声景")
                                : String(localized: "picker_layer_into_scene", defaultValue: "伴入天光声景"))
            .accessibilityAddTraits(isLayeredInScene ? .isSelected : [])

            if let key = doc.specimenKey {
                Button {
                    vm.stats.toggleFavoriteSpecimen(key)
                    if vm.hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
                } label: {
                    Image(systemName: isFav ? "heart.fill" : "heart")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(isFav ? palette.homeAnchor : palette.secondaryInk)
                        .frame(width: 34, height: 34)
                        .chimmoTactileKeycap(palette: palette, tint: isFav ? palette.homeAnchor : accent, isSelected: false, isCapsule: true)
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                .padding(.trailing, 10)
                .frame(minHeight: ChimmoAffordance.minHitTarget)
                .accessibilityLabel(isFav
                                    ? String(localized: "archive_unfav_vo", defaultValue: "取消收藏该乐曲")
                                    : String(localized: "archive_fav_vo", defaultValue: "收藏该乐曲"))
            }
        }
        .chimmoAtelierCard(palette: palette, radius: 16, tint: highlighted ? accent : nil)
    }
}

// MARK: - Unified 40-Piece Mint-Celadon Chamber Music Picker Sheet (Shared by Home, Tuner & Full-Screen)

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
        let currentDoc = vm.isSpecimenPlaying ? (vm.activeSpecimen ?? vm.currentAmbientSpecimen) : vm.currentAmbientSpecimen
        let musicActive = vm.isSpecimenPlaying || vm.musicLevel > 0.02
        let voiceLabel = currentDoc.preferredVoice?.label ?? String(localized: "voice_piano", defaultValue: "毛毡钢琴")

        NavigationStack {
            ZStack {
                AmbientPaperBackdrop(palette: palette, tint: accent, weatherWash: vm.washKind)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        // Top Active Chamber Piece, Prev/Next Transport & Symmetric On/Off Console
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
                                    Text(vm.isSpecimenPlaying
                                         ? String(localized: "picker_solo_audition_badge", defaultValue: "正在独奏试听")
                                         : String(localized: "picker_current_ambient", defaultValue: "当前伴奏曲目"))
                                        .font(ChimmoTypography.controlFixed(size: 11, weight: .semibold))
                                        .foregroundStyle(vm.isSpecimenPlaying ? accent : palette.secondaryInk)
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

                                HStack(spacing: 5) {
                                    Button {
                                        if vm.isSpecimenPlaying {
                                            vm.cycleSpecimenAudition(step: -1)
                                        } else {
                                            vm.cycleMusicTrack(step: -1)
                                        }
                                    } label: {
                                        Image(systemName: "backward.end.fill")
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(palette.primaryInk)
                                            .frame(width: 32, height: 32)
                                            .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: false, isCapsule: true)
                                    }
                                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                                    .accessibilityLabel(String(localized: "action_prev_track", defaultValue: "上一首"))

                                    Button {
                                        if vm.isSpecimenPlaying {
                                            vm.stopSpecimenPlayback()
                                        } else {
                                            vm.toggleMusicTrack()
                                        }
                                    } label: {
                                        Text(musicActive
                                             ? String(localized: "ts_music_off", defaultValue: "关琴音")
                                             : String(localized: "action_play", defaultValue: "开琴音"))
                                            .font(ChimmoTypography.controlFixed(size: 11.5, weight: .bold))
                                            .foregroundStyle(musicActive ? palette.primaryInk : palette.contrastInkOnAccent)
                                            .padding(.horizontal, 11)
                                            .frame(minHeight: 32)
                                            .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: !musicActive, isCapsule: true)
                                    }
                                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))

                                    Button {
                                        if vm.isSpecimenPlaying {
                                            vm.cycleSpecimenAudition(step: 1)
                                        } else {
                                            vm.cycleMusicTrack(step: 1)
                                        }
                                    } label: {
                                        Image(systemName: "forward.end.fill")
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(palette.primaryInk)
                                            .frame(width: 32, height: 32)
                                            .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: false, isCapsule: true)
                                    }
                                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                                    .accessibilityLabel(String(localized: "action_next_track", defaultValue: "下一首"))
                                }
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
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 2)
        }
    }

    private func pickerRow(_ doc: MelodyDocument, accent: Color) -> some View {
        let isSolo = (vm.activeSpecimen?.specimenKey == doc.specimenKey && vm.isSpecimenPlaying)
        let selected = (!vm.isSpecimenPlaying && vm.selectedSpecimenKey == doc.specimenKey && vm.musicLevel > 0.02)
        let highlighted = isSolo || selected
        let isFav = vm.stats.isFavoriteSpecimen(doc.specimenKey)
        let voiceLabel = doc.preferredVoice?.label ?? String(localized: "voice_piano", defaultValue: "毛毡钢琴")

        return HStack(spacing: 6) {
            // Symmetric Toggle: Tapping an active selected piece unlayers/turns it OFF; tapping another piece turns it ON
            Button {
                vm.toggleAmbientMusicSpecimen(doc, autoStart: true)
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(highlighted ? accent : accent.opacity(palette.isNight ? 0.20 : 0.11))
                            .frame(width: 36, height: 36)
                        Image(systemName: selected ? "checkmark" : (isSolo ? "headphones" : (doc.preferredVoice?.iconName ?? "music.note")))
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(highlighted ? palette.contrastInkOnAccent : accent)
                    }

                    VStack(alignment: .leading, spacing: 3.5) {
                        Text(doc.title)
                            .font(ChimmoTypography.titleFixed(size: 14.5, weight: highlighted ? .bold : .semibold))
                            .foregroundStyle(highlighted ? accent : palette.primaryInk)
                            .lineLimit(type.isAccessibilitySize ? 2 : 1)
                            .multilineTextAlignment(.leading)

                        Text("\(voiceLabel) · \(doc.formattedDurationLabel) · \(doc.subtitle)")
                            .font(ChimmoTypography.caption(.caption))
                            .foregroundStyle(palette.secondaryInk)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    MiniMelodySparkline(
                        points: doc.sparklinePoints,
                        color: highlighted ? accent : palette.secondaryInk.opacity(0.45),
                        isPlaying: (selected && vm.isResonancePlaying) || isSolo
                    )
                    .frame(width: 36, height: 18)
                }
                .padding(.leading, 12)
                .padding(.vertical, 11)
                .frame(minHeight: 56)
                .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
            .accessibilityAddTraits(selected ? .isSelected : [])

            // Quick Pure Solo Audition Symmetric Toggle Button
            Button {
                vm.toggleSpecimenPlayback(doc)
            } label: {
                Image(systemName: isSolo ? "stop.fill" : "headphones")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(isSolo ? palette.contrastInkOnAccent : accent)
                    .frame(width: 34, height: 34)
                    .chimmoTactileKeycap(palette: palette, tint: accent, isSelected: isSolo, isCapsule: true)
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
            .frame(minHeight: ChimmoAffordance.minHitTarget)
            .accessibilityLabel(String(localized: "picker_solo_audition_vo", defaultValue: "独奏试听整曲"))

            if let key = doc.specimenKey {
                Button {
                    vm.stats.toggleFavoriteSpecimen(key)
                    if vm.hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
                } label: {
                    Image(systemName: isFav ? "heart.fill" : "heart")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(isFav ? palette.homeAnchor : palette.secondaryInk)
                        .frame(width: 34, height: 34)
                        .chimmoTactileKeycap(palette: palette, tint: isFav ? palette.homeAnchor : accent, isSelected: false, isCapsule: true)
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                .padding(.trailing, 10)
                .frame(minHeight: ChimmoAffordance.minHitTarget)
                .accessibilityLabel(isFav
                                    ? String(localized: "archive_unfav_vo", defaultValue: "取消收藏该乐曲")
                                    : String(localized: "archive_fav_vo", defaultValue: "收藏该乐曲"))
            }
        }
        .chimmoAtelierCard(palette: palette, radius: 16, tint: highlighted ? accent : nil)
    }
}
