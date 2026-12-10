import SwiftUI

/// Sound Library Tab (Tab 2):
/// Benchmarked to Things 3 x Apple Music Classical — Mint-Celadon porcelain whitespace,
/// editorial serif tracking & rhythm, circadian spotlight, and unified 40-work chamber repertoire entry.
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
                AmbientPaperBackdrop(palette: palette, tint: accent)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 32) {
                        circadianSpotlight(accent: accent)

                        archiveEntrySection(accent: accent)

                        VStack(alignment: .leading, spacing: 14) {
                            filterRibbon(accent: accent)
                            presetsSection(accent: accent)
                        }

                        frissonCapsulesSection(accent: accent)
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 12)
                    .padding(.bottom, (vm.isResonancePlaying || vm.isSpecimenPlaying) ? 96 : 38)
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

    // MARK: - Quiet Circadian Header (Editorial Mint-Celadon Lead)

    private func circadianSpotlight(accent: Color) -> some View {
        let banner = ResonanceKinematics.timeOfDayBanner(forHour: currentHour)
        let recommended = ResonanceKinematics.recommendedPresets(forHour: currentHour).first
        let active = (recommended != nil && vm.activePreset?.id == recommended?.id && vm.isResonancePlaying)

        return VStack(spacing: 15) {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 7) {
                        Circle()
                            .fill(accent)
                            .frame(width: 6, height: 6)
                        Text(banner.title)
                            .font(.system(.caption, design: .serif).weight(.semibold))
                            .tracking(0.4)
                            .foregroundStyle(palette.secondaryInk)
                    }
                    Text(recommended?.title ?? banner.subtitle)
                        .font(.system(.title3, design: .serif).weight(.bold))
                        .tracking(0.3)
                        .foregroundStyle(palette.primaryInk)
                        .lineLimit(2)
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
                        Image(systemName: active ? "pause.fill" : "play.fill")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(palette.contrastInkOnAccent)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(accent))
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
                    .accessibilityLabel(active
                                        ? String(format: String(localized: "lib_playing_preset_fmt", defaultValue: "正在聆听：%@"), recommended.title)
                                        : String(format: String(localized: "lib_quick_start_fmt", defaultValue: "一键开启此刻建议：%@"), recommended.title))
                }
            }

            Rectangle()
                .fill(palette.divider.opacity(0.70))
                .frame(height: 0.6)
        }
    }

    // MARK: - Borderless Ink-Underline Filter Ribbon

    private func filterRibbon(accent: Color) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 22) {
                ForEach(LibraryFilter.allCases) { item in
                    let selected = (selectedFilter == item)
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            selectedFilter = item
                        }
                    } label: {
                        VStack(spacing: 6) {
                            Text(item.label)
                                .font(.system(.subheadline, design: .serif).weight(selected ? .bold : .regular))
                                .tracking(0.25)
                                .foregroundStyle(selected ? palette.primaryInk : palette.secondaryInk.opacity(0.85))
                            Capsule()
                                .fill(selected ? accent : Color.clear)
                                .frame(width: 20, height: 2)
                        }
                        .frame(minHeight: ChimmoAffordance.minHitTarget)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.6))
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.trailing, 8)
        }
    }

    // MARK: - Borderless Zen Scene Rows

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
                     ? String(localized: "lib_empty_favorites", defaultValue: "轻点任意声景卡片右上角的心形图标，即可收集常听配方。")
                     : String(localized: "lib_empty_search", defaultValue: "没有匹配该关键词的声景"))
                    .font(.system(.subheadline, design: .serif))
                    .lineSpacing(ChimmoTypography.bodyLineSpacing)
                    .foregroundStyle(palette.secondaryInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 18)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(Array(filteredPresets.enumerated()), id: \.element.id) { idx, preset in
                        presetRow(preset)
                        if idx < filteredPresets.count - 1 {
                            Rectangle()
                                .fill(palette.divider.opacity(0.60))
                                .frame(height: 0.5)
                                .padding(.leading, 46)
                        }
                    }
                }
            }
        }
    }

    private func presetRow(_ preset: ResonancePreset) -> some View {
        let rowAccent = palette.celadonAccent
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
                HStack(spacing: 13) {
                    ZStack {
                        Circle()
                            .fill(active ? rowAccent : palette.insetStageSurface.opacity(0.85))
                            .frame(width: 34, height: 34)
                        Image(systemName: active ? "pause.fill" : preset.band.iconName)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(active ? palette.contrastInkOnAccent : rowAccent)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(preset.title)
                            .font(.system(.subheadline, design: .serif).weight(active ? .bold : .semibold))
                            .tracking(ChimmoTypography.titleTracking)
                            .foregroundStyle(active ? rowAccent : palette.primaryInk)
                            .lineLimit(type.isAccessibilitySize ? 3 : 1)
                            .multilineTextAlignment(.leading)

                        Text(preset.subtitle)
                            .font(.system(.caption, design: .serif))
                            .lineSpacing(1.5)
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
                .padding(.vertical, ChimmoTypography.rowVerticalPadding)
                .frame(minHeight: ChimmoAffordance.minHitTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.6))
            .accessibilityLabel(String(format: String(localized: "vo_pair_fmt", defaultValue: "%@ · %@"), preset.title, preset.subtitle))
            .accessibilityValue(active ? String(localized: "state_playing", defaultValue: "正在播放") : "")

            Button {
                vm.stats.toggleFavoritePreset(preset.id)
                if vm.hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
            } label: {
                Image(systemName: fav ? "heart.fill" : "heart")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(fav ? palette.homeAnchor : palette.secondaryInk.opacity(0.45))
                    .frame(width: 40, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
            .accessibilityLabel(fav
                                ? String(localized: "lib_unfav_vo", defaultValue: "取消收藏该声景")
                                : String(localized: "lib_fav_vo", defaultValue: "收藏该声景"))
        }
    }

    // MARK: - Single-Home Directory Links (40 Complete Chamber Works + 7 Note Friends)

    private func archiveEntrySection(accent: Color) -> some View {
        let favCount = SpecimenLibrary.all.filter { vm.stats.isFavoriteSpecimen($0.specimenKey) }.count
        let musicActive = vm.musicLevel > 0.02
        let statusBadge: String? = musicActive
            ? vm.currentAmbientSpecimen.shortDisplayTitle
            : (favCount > 0 ? String(format: String(localized: "lib_archive_fav_count_fmt", defaultValue: "已藏 %lld"), Int64(favCount)) : nil)

        return VStack(spacing: 0) {
            NavigationLink {
                SpecimenArchiveSheet(vm: vm, palette: palette)
            } label: {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(accent.opacity(palette.isNight ? 0.22 : 0.12))
                            .frame(width: 40, height: 40)
                        ChimmoCraftMark(.soundLibrary, color: accent)
                            .frame(width: 20, height: 20)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .center, spacing: 7) {
                            Text(String(localized: "lib_archive_link_title", defaultValue: "全部 40 首完整室内乐"))
                                .font(.system(.subheadline, design: .serif).weight(.bold))
                                .tracking(0.25)
                                .foregroundStyle(palette.primaryInk)
                                .lineLimit(1)

                            if let statusBadge {
                                Text(statusBadge)
                                    .font(.system(size: 10.5, weight: .semibold, design: .serif).monospacedDigit())
                                    .foregroundStyle(accent)
                                    .lineLimit(1)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(palette.mintMist.opacity(palette.isNight ? 0.56 : 0.78)))
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        Text(String(localized: "lib_archive_link_sub", defaultValue: "公版古典名作整曲与原创青瓷室内乐，钢琴、大提琴、竖琴与八音盒离线演奏"))
                            .font(.system(.caption, design: .serif))
                            .lineSpacing(2)
                            .foregroundStyle(palette.secondaryInk)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .lineLimit(2)
                    }
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(palette.secondaryInk.opacity(0.65))
                }
                .padding(.vertical, 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.6))

            Rectangle()
                .fill(palette.divider.opacity(0.60))
                .frame(height: 0.5)
                .padding(.leading, 54)

            NavigationLink {
                CharacterSoundTestView(palette: palette) { member in
                    vm.auditionChimmoMember(member)
                }
            } label: {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(palette.nightLampGold.opacity(palette.isNight ? 0.20 : 0.12))
                            .frame(width: 40, height: 40)
                        ChimmoCraftMark(.frissonSeed, color: palette.nightLampGold)
                            .frame(width: 20, height: 20)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(String(localized: "lib_friends_title", defaultValue: "音符朋友（7 位）"))
                            .font(.system(.subheadline, design: .serif).weight(.bold))
                            .tracking(0.25)
                            .foregroundStyle(palette.primaryInk)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(String(localized: "lib_friends_sub", defaultValue: "听 7 位音符朋友的琴声，还能一起合奏"))
                            .font(.system(.caption, design: .serif))
                            .lineSpacing(1.5)
                            .foregroundStyle(palette.secondaryInk)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .lineLimit(2)
                    }
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(palette.secondaryInk.opacity(0.65))
                }
                .padding(.vertical, 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.6))
        }
        .padding(.horizontal, 14)
        .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card, tint: accent)
    }

    // MARK: - Open Porcelain Chamber Highlights (Full-Length Works)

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
                    .font(.system(.subheadline, design: .serif))
                    .foregroundStyle(palette.secondaryInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 18)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(Array(filteredCapsules.enumerated()), id: \.element.id) { idx, cap in
                        let playing = (vm.activeCapsule?.id == cap.id && vm.isSpecimenPlaying)
                        let isLayeredInScene = (vm.selectedSpecimenKey == cap.specimen.specimenKey && vm.musicLevel > 0.02 && vm.isResonancePlaying && !vm.isSpecimenPlaying)
                        let highlighted = playing || isLayeredInScene
                        let isFav = vm.stats.isFavoriteSpecimen(cap.specimen.specimenKey)
                        let voiceLabel = cap.specimen.preferredVoice?.label ?? String(localized: "voice_piano", defaultValue: "毛毡钢琴")

                        HStack(spacing: 6) {
                            Button {
                                vm.toggleCapsule(cap)
                            } label: {
                                HStack(spacing: 13) {
                                    ZStack {
                                        Circle()
                                            .fill(playing ? accent : (isLayeredInScene ? accent.opacity(0.18) : palette.insetStageSurface.opacity(0.85)))
                                            .frame(width: 35, height: 35)
                                        Image(systemName: playing ? "pause.fill" : (isLayeredInScene ? "waveform" : "play.fill"))
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(playing ? palette.contrastInkOnAccent : accent)
                                    }

                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                                            Text(cap.title)
                                                .font(.system(.subheadline, design: .serif).weight(highlighted ? .bold : .semibold))
                                                .tracking(ChimmoTypography.titleTracking)
                                                .foregroundStyle(highlighted ? accent : palette.primaryInk)
                                                .lineLimit(1)

                                            if isLayeredInScene {
                                                Text(String(localized: "picker_layered_badge", defaultValue: "伴奏中"))
                                                    .font(.system(size: 10, weight: .semibold, design: .serif))
                                                    .foregroundStyle(accent)
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 1.5)
                                                    .background(Capsule().fill(accent.opacity(palette.isNight ? 0.22 : 0.12)))
                                            } else {
                                                Text("\(voiceLabel) · \(cap.specimen.formattedDurationLabel)")
                                                    .font(.system(size: 11, weight: .medium, design: .serif).monospacedDigit())
                                                    .foregroundStyle(accent.opacity(0.88))
                                                    .lineLimit(1)
                                            }
                                        }
                                        Text(cap.frissonNote)
                                            .font(.system(.caption, design: .serif))
                                            .lineSpacing(1.5)
                                            .foregroundStyle(palette.secondaryInk)
                                            .lineLimit(type.isAccessibilitySize ? 4 : 1)
                                            .multilineTextAlignment(.leading)
                                    }
                                    Spacer(minLength: 4)

                                    MiniMelodySparkline(
                                        points: cap.sparklinePoints,
                                        color: highlighted ? accent : palette.secondaryInk.opacity(0.48),
                                        isPlaying: playing || isLayeredInScene
                                    )
                                    .frame(width: 38, height: 18)
                                }
                                .padding(.vertical, ChimmoTypography.rowVerticalPadding)
                                .frame(minHeight: ChimmoAffordance.minHitTarget)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.6))
                            .accessibilityLabel("\(cap.title)，\(cap.specimen.formattedDurationLabel)，\(cap.frissonNote)")
                            .accessibilityValue(playing ? String(localized: "state_playing", defaultValue: "正在播放") : "")

                            Button {
                                vm.selectAmbientMusicSpecimen(cap.specimen, autoStart: true)
                            } label: {
                                Image(systemName: isLayeredInScene ? "checkmark.circle.fill" : "plus.circle")
                                    .font(.system(size: 14.5, weight: .semibold))
                                    .foregroundStyle(isLayeredInScene ? accent : palette.secondaryInk.opacity(0.60))
                                    .frame(width: 34, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.7))
                            .accessibilityLabel(String(localized: "picker_layer_into_scene", defaultValue: "伴入天光声景"))

                            if let key = cap.specimen.specimenKey {
                                Button {
                                    vm.stats.toggleFavoriteSpecimen(key)
                                    if vm.hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
                                } label: {
                                    Image(systemName: isFav ? "heart.fill" : "heart")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(isFav ? palette.homeAnchor : palette.secondaryInk.opacity(0.42))
                                        .frame(width: 34, height: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.7))
                                .accessibilityLabel(isFav
                                                    ? String(localized: "archive_unfav_vo", defaultValue: "取消收藏该乐曲")
                                                    : String(localized: "archive_fav_vo", defaultValue: "收藏该乐曲"))
                            }
                        }

                        if idx < filteredCapsules.count - 1 {
                            Rectangle()
                                .fill(palette.divider.opacity(0.60))
                                .frame(height: 0.5)
                                .padding(.leading, 48)
                        }
                    }
                }
            }
        }
    }
}

/// Smooth calligraphic Bezier melody pitch-contour sparkline with soft translucent Mint-Celadon wash.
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
            let padX: CGFloat = 3.0
            let padY: CGFloat = 3.0
            let coords: [CGPoint] = points.enumerated().map { idx, val in
                let x = CGFloat(idx) / CGFloat(points.count - 1) * (w - padX * 2) + padX
                let y = h - (CGFloat(max(0.06, min(0.94, val))) * (h - padY * 2) + padY)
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

            var area = curve
            if let last = coords.last, let first = coords.first {
                area.addLine(to: CGPoint(x: last.x, y: h))
                area.addLine(to: CGPoint(x: first.x, y: h))
                area.closeSubpath()
                ctx.fill(
                    area,
                    with: .linearGradient(
                        Gradient(colors: [color.opacity(isPlaying ? 0.28 : 0.14), color.opacity(0.0)]),
                        startPoint: CGPoint(x: w * 0.5, y: 0),
                        endPoint: CGPoint(x: w * 0.5, y: h)
                    )
                )
            }

            ctx.stroke(
                curve,
                with: .color(color),
                style: StrokeStyle(lineWidth: isPlaying ? 2.0 : 1.65, lineCap: .round, lineJoin: .round)
            )

            if isPlaying, let last = coords.last {
                let haloR: CGFloat = 4.2
                let beadR: CGFloat = 2.2
                ctx.fill(Path(ellipseIn: CGRect(x: last.x - haloR, y: last.y - haloR, width: haloR * 2, height: haloR * 2)), with: .color(color.opacity(0.28)))
                ctx.fill(Path(ellipseIn: CGRect(x: last.x - beadR, y: last.y - beadR, width: beadR * 2, height: beadR * 2)), with: .color(color))
            }
        }
        .accessibilityHidden(true)
    }
}
