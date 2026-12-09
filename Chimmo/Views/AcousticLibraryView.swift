import SwiftUI

/// Sound Library Tab (Tab 2):
/// Compact circadian spotlight, single-row horizontal filter pills, airy 2-column scene cards,
/// grouped chamber capsules list, and prominent 28-specimen archive entry.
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
        let accent = vm.selectedBand.accentColor(isNight: palette.isNight)

        NavigationStack {
            ZStack {
                AmbientPaperBackdrop(palette: palette, tint: accent)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        circadianSpotlight(accent: accent)

                        filterRibbon(accent: accent)

                        presetsSection(accent: accent)

                        archiveEntryCard(accent: accent)

                        frissonCapsulesSection(accent: accent)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, (vm.isResonancePlaying || vm.isSpecimenPlaying) ? 36 : 28)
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

    // MARK: - Compact Circadian Spotlight (Single-Row Actionable Header)

    private func circadianSpotlight(accent: Color) -> some View {
        let banner = ResonanceKinematics.timeOfDayBanner(forHour: currentHour)
        let recommended = ResonanceKinematics.recommendedPresets(forHour: currentHour).first
        let recAccent = recommended?.band.accentColor(isNight: palette.isNight) ?? accent
        let active = (recommended != nil && vm.activePreset?.id == recommended?.id && vm.isResonancePlaying)

        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Circle().fill(recAccent).frame(width: 7, height: 7)
                    Text(banner.title)
                        .font(.system(.subheadline, design: .serif).weight(.bold))
                        .foregroundStyle(palette.primaryInk)
                }
                Text(recommended?.title ?? banner.subtitle)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(palette.secondaryInk)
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
                        .background(Circle().fill(recAccent))
                }
                .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.2))
                .accessibilityLabel(active
                                    ? String(format: String(localized: "lib_playing_preset_fmt", defaultValue: "正在聆听：%@"), recommended.title)
                                    : String(format: String(localized: "lib_quick_start_fmt", defaultValue: "一键开启此刻建议：%@"), recommended.title))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card, tint: recAccent)
    }

    // MARK: - Single-Row Horizontal Filter Ribbon

    private func filterRibbon(accent: Color) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(LibraryFilter.allCases) { item in
                    let selected = (selectedFilter == item)
                    Button {
                        selectedFilter = item
                    } label: {
                        Text(item.label)
                            .font(.system(.caption, design: .rounded).weight(.bold))
                            .foregroundStyle(selected ? palette.contrastInkOnAccent : palette.primaryInk)
                            .padding(.horizontal, 14)
                            .frame(minHeight: ChimmoAffordance.minHitTarget)
                            .background(
                                Capsule()
                                    .fill(selected ? accent : palette.insetStageSurface)
                            )
                    }
                    .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }

    // MARK: - Airy 2-Column Circadian Scene Tiles

    @ViewBuilder
    private func presetsSection(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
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
                    .font(.subheadline)
                    .foregroundStyle(palette.secondaryInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card)
            } else {
                let columns = type >= .xxLarge
                    ? [GridItem(.flexible())]
                    : [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(filteredPresets) { preset in
                        presetTile(preset)
                    }
                }
            }
        }
    }

    private func presetTile(_ preset: ResonancePreset) -> some View {
        let cardAccent = preset.band.accentColor(isNight: palette.isNight)
        let active = (vm.activePreset?.id == preset.id && vm.isResonancePlaying)
        let fav = vm.stats.isFavorite(preset.id)

        let trio = preset.trioSignature

        return ZStack(alignment: .topTrailing) {
            Button {
                if active {
                    vm.pauseResonancePlayback()
                } else {
                    vm.startPreset(preset)
                }
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 5) {
                        Image(systemName: preset.band.iconName)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(cardAccent)
                        Text(preset.band.shortActionLabel)
                            .font(.system(.caption2, design: .rounded).weight(.bold))
                            .foregroundStyle(cardAccent)
                        Spacer(minLength: 32)
                    }

                    Text(preset.title)
                        .font(.system(.subheadline, design: .serif).weight(.bold))
                        .foregroundStyle(palette.primaryInk)
                        .lineLimit(type.isAccessibilitySize ? 3 : 2)
                        .multilineTextAlignment(.leading)

                    Spacer(minLength: 4)

                    HStack(alignment: .bottom) {
                        MiniTrioBarsView(
                            noise: trio.noise,
                            wave: trio.wave,
                            music: trio.music,
                            noiseColor: palette.celadonAccent,
                            waveColor: cardAccent,
                            musicColor: palette.nightLampGold,
                            trackColor: palette.insetStageSurface
                        )
                        Spacer()
                        Image(systemName: active ? "pause.circle.fill" : "play.circle.fill")
                            .font(.title3)
                            .foregroundStyle(active ? cardAccent : palette.secondaryInk.opacity(0.75))
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
                .padding(14)
                .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card, tint: active ? cardAccent : nil)
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.2))
            .accessibilityLabel(String(format: String(localized: "vo_pair_fmt", defaultValue: "%@ · %@"), preset.title, preset.subtitle))
            .accessibilityValue(active ? String(localized: "state_playing", defaultValue: "正在播放") : "")

            Button {
                vm.stats.toggleFavoritePreset(preset.id)
                if vm.hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
            } label: {
                Image(systemName: fav ? "heart.fill" : "heart")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(fav ? palette.homeAnchor : palette.secondaryInk.opacity(0.65))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.0))
            .accessibilityLabel(fav
                                ? String(localized: "lib_unfav_vo", defaultValue: "取消收藏该声景")
                                : String(localized: "lib_fav_vo", defaultValue: "收藏该声景"))
        }
    }

    // MARK: - Grouped Inset List for Chamber Capsules (Zero Card Spam)

    @ViewBuilder
    private func frissonCapsulesSection(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ChimmoSectionTitle(
                title: String(localized: "lib_section_capsules", defaultValue: "精选轻音乐"),
                detail: String(localized: "lib_capsules_detail", defaultValue: "点按即听"),
                isNight: palette.isNight,
                tint: palette.harmonyWash
            )

            if filteredCapsules.isEmpty {
                Text(String(localized: "lib_empty_capsules", defaultValue: "没有找到匹配的轻音乐"))
                    .font(.subheadline)
                    .foregroundStyle(palette.secondaryInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(filteredCapsules.enumerated()), id: \.element.id) { idx, cap in
                        let playing = (vm.activeCapsule?.id == cap.id && vm.isSpecimenPlaying)
                        Button {
                            vm.toggleCapsule(cap)
                        } label: {
                            HStack(spacing: 12) {
                                ZStack {
                                    Circle()
                                        .fill(playing ? accent : palette.insetStageSurface)
                                        .frame(width: 38, height: 38)
                                    Image(systemName: playing ? "pause.fill" : "play.fill")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(playing ? palette.contrastInkOnAccent : accent)
                                }

                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(cap.title)
                                            .font(.system(.subheadline, design: .serif).weight(.bold))
                                            .foregroundStyle(palette.primaryInk)
                                            .lineLimit(1)
                                        Text(cap.badgeTag)
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(palette.secondaryInk)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2)
                                            .background(Capsule().fill(palette.insetStageSurface))
                                    }
                                    Text(cap.frissonNote)
                                        .font(.caption)
                                        .foregroundStyle(palette.secondaryInk)
                                        .lineLimit(type.isAccessibilitySize ? 4 : 1)
                                        .multilineTextAlignment(.leading)
                                }
                                Spacer(minLength: 6)

                                MiniMelodySparkline(
                                    points: cap.sparklinePoints,
                                    color: playing ? accent : palette.secondaryInk.opacity(0.55),
                                    isPlaying: playing
                                )
                                .frame(width: 46, height: 22)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .frame(minHeight: ChimmoAffordance.minHitTarget)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.8))
                        .accessibilityLabel(String(format: String(localized: "vo_pair_fmt", defaultValue: "%@ · %@"), cap.title, cap.frissonNote))
                        .accessibilityValue(playing ? String(localized: "state_playing", defaultValue: "正在播放") : "")

                        if idx < filteredCapsules.count - 1 {
                            Divider()
                                .overlay(palette.divider)
                                .padding(.leading, 64)
                        }
                    }
                }
                .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card)
            }
        }
    }

    private func archiveEntryCard(accent: Color) -> some View {
        VStack(spacing: 10) {
            NavigationLink {
                CharacterSoundTestView(palette: palette) { member in
                    vm.auditionChimmoMember(member)
                }
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(palette.insetStageSurface)
                            .frame(width: 40, height: 40)
                        ChimmoCraftMark(.frissonSeed, color: palette.nightLampGold)
                            .frame(width: 20, height: 20)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "lib_friends_title", defaultValue: "音符朋友（7 位）"))
                            .font(.system(.subheadline, design: .serif).weight(.bold))
                            .foregroundStyle(palette.primaryInk)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(String(localized: "lib_friends_sub", defaultValue: "听 7 位音符朋友的琴声，还能一起合奏"))
                            .font(.caption)
                            .foregroundStyle(palette.secondaryInk)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .lineLimit(2)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(palette.secondaryInk)
                }
                .padding(14)
                .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card, tint: palette.nightLampGold)
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.2))

            NavigationLink {
                SpecimenArchiveSheet(vm: vm, palette: palette)
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(palette.insetStageSurface)
                            .frame(width: 40, height: 40)
                        ChimmoCraftMark(.soundLibrary, color: accent)
                            .frame(width: 20, height: 20)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "lib_archive_link_title", defaultValue: "全部 28 首轻音乐"))
                            .font(.system(.subheadline, design: .serif).weight(.bold))
                            .foregroundStyle(palette.primaryInk)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(String(localized: "lib_archive_link_sub", defaultValue: "古典与原创钢琴、大提琴和竖琴，随时离线播放"))
                            .font(.caption)
                            .foregroundStyle(palette.secondaryInk)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .lineLimit(2)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(palette.secondaryInk)
                }
                .padding(14)
                .chimmoAtelierCard(palette: palette, radius: ChimmoRadius.card, tint: accent)
            }
            .buttonStyle(StorybookTactileButtonStyle(sinkY: 1.2))
        }
    }
}

/// Smooth calligraphic Bezier melody pitch-contour sparkline with soft translucent wash.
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
