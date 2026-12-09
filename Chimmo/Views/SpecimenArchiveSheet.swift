import SwiftUI

/// Single-NavigationStack destination listing all 28 curated public-domain & original specimens
/// on open vellum paper with ink-underline era tabs and hairline-separated calligraphic rows.
public struct SpecimenArchiveSheet: View {
    @ObservedObject public var vm: ResonanceViewModel
    public let palette: ChimmoPalette

    @State private var searchText: String = ""
    @State private var selectedEra: EraFilter = .all
    @Environment(\.dynamicTypeSize) private var type

    public enum EraFilter: String, CaseIterable, Identifiable {
        case all
        case classical
        case romantic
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
                    || (doc.specimenCategory?.localizedCaseInsensitiveContains(query) ?? false)
                    || (doc.composerInsight?.localizedCaseInsensitiveContains(query) ?? false)
            }
            return true
        }
    }

    public var body: some View {
        let accent = vm.selectedBand.accentColor(isNight: palette.isNight)

        ZStack {
            AmbientPaperBackdrop(palette: palette, tint: accent)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    categoryFilterRibbon(accent: accent)

                    if filteredSpecimens.isEmpty {
                        Text(String(localized: "archive_empty_search", defaultValue: "没有匹配该关键词的曲目范例"))
                            .font(.subheadline)
                            .foregroundStyle(palette.secondaryInk)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 20)
                    } else {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(filteredSpecimens.enumerated()), id: \.element.id) { idx, doc in
                                specimenRow(doc, accent: accent)
                                if idx < filteredSpecimens.count - 1 {
                                    Rectangle()
                                        .fill(palette.divider.opacity(0.50))
                                        .frame(height: 0.5)
                                        .padding(.leading, 48)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, (vm.isResonancePlaying || vm.isSpecimenPlaying) ? 92 : 36)
            }
        }
        .navigationTitle(String(localized: "archive_nav_title", defaultValue: "28 首轻音乐"))
        .navigationBarTitleDisplayMode(.inline)
        .searchable(
            text: $searchText,
            placement: .navigationBarDrawer(displayMode: .automatic),
            prompt: String(localized: "archive_search_prompt", defaultValue: "搜索曲名或作曲家")
        )
    }

    private func eraCount(for filter: EraFilter) -> Int {
        switch filter {
        case .all: return SpecimenLibrary.all.count
        case .classical: return SpecimenLibrary.all.filter { $0.specimenEra == .classical }.count
        case .romantic: return SpecimenLibrary.all.filter { $0.specimenEra == .romantic }.count
        case .original: return SpecimenLibrary.all.filter { $0.specimenEra == .original }.count
        }
    }

    private func categoryFilterRibbon(accent: Color) -> some View {
        let categories: [(filter: EraFilter, title: String)] = [
            (.all, String(localized: "filter_all", defaultValue: "全部 28 首")),
            (.classical, String(localized: "archive_cat_classical", defaultValue: "古典公版")),
            (.romantic, String(localized: "archive_cat_romantic", defaultValue: "浪漫印象")),
            (.original, String(localized: "archive_cat_original", defaultValue: "原创舒缓"))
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
                                if cat.filter != .all {
                                    Text("\(count)")
                                        .font(.system(.caption2, design: .rounded).weight(.semibold).monospacedDigit())
                                        .opacity(active ? 0.88 : 0.55)
                                }
                            }
                            .foregroundStyle(active ? palette.primaryInk : palette.secondaryInk.opacity(0.85))
                            Capsule()
                                .fill(active ? accent : Color.clear)
                                .frame(width: 18, height: 2)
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
        let isPlayingThis = (vm.activeSpecimen?.id == doc.id && vm.isSpecimenPlaying)
        let modeColor = doc.scaleMode.skyAuroraColor(isNight: palette.isNight)

        return Button {
            vm.toggleSpecimenPlayback(doc)
        } label: {
            HStack(alignment: .center, spacing: 14) {
                ZStack {
                    Circle()
                        .fill(isPlayingThis ? accent : palette.insetStageSurface.opacity(0.75))
                        .frame(width: 34, height: 34)
                    Image(systemName: isPlayingThis ? "pause.fill" : "play.fill")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(isPlayingThis ? palette.contrastInkOnAccent : modeColor)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(doc.title)
                        .font(.system(.subheadline, design: .serif).weight(isPlayingThis ? .bold : .semibold))
                        .foregroundStyle(isPlayingThis ? accent : palette.primaryInk)
                        .lineLimit(type.isAccessibilitySize ? 3 : 1)
                        .multilineTextAlignment(.leading)

                    Text(doc.composerInsight?.isEmpty == false ? (doc.composerInsight ?? doc.subtitle) : doc.subtitle)
                        .font(.caption)
                        .foregroundStyle(palette.secondaryInk)
                        .lineLimit(type.isAccessibilitySize ? 4 : 2)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 8)

                MiniMelodySparkline(
                    points: doc.sparklinePoints,
                    color: isPlayingThis ? accent : modeColor.opacity(0.55),
                    isPlaying: isPlayingThis
                )
                .frame(width: 44, height: 20)
            }
            .padding(.vertical, 14)
            .frame(minHeight: ChimmoAffordance.minHitTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(StorybookTactileButtonStyle(sinkY: 0.6))
        .accessibilityLabel(String(format: String(localized: "vo_pair_fmt", defaultValue: "%@ · %@"), doc.title, doc.subtitle))
        .accessibilityValue(isPlayingThis ? String(localized: "state_playing", defaultValue: "正在播放") : "")
        .accessibilityHint(isPlayingThis
                           ? String(localized: "archive_pause_hint", defaultValue: "轻点停止试听")
                           : String(localized: "archive_play_hint", defaultValue: "轻点离线播放该轻音乐"))
    }
}
