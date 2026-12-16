import SwiftUI

/// Filter the windmill presets without leaving the landscape.
public enum AcousticLibraryView {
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
}

private enum SongPath: Hashable {
    case all, drafts, favorites, recent, route
    case era(SpecimenEra)
    case voice(MelodyVoice)

    var title: String {
        switch self {
        case .all: return String(localized: "archive_nav_title", defaultValue: "40 首完整室内乐")
        case .drafts: return String(localized: "suite_mine", defaultValue: "我的合奏")
        case .favorites: return String(localized: "archive_cat_favorites", defaultValue: "收藏曲目")
        case .recent: return String(localized: "sky_recent", defaultValue: "最近听过")
        case .route: return String(localized: "sky_route", defaultValue: "接下来")
        case .voice(let voice): return voice.label
        case .era(.romantic): return String(localized: "archive_cat_romantic", defaultValue: "浪漫与印象")
        case .era(.classical): return String(localized: "archive_cat_classical", defaultValue: "巴洛克古典")
        case .era(.original): return String(localized: "archive_cat_original", defaultValue: "原创青瓷")
        }
    }

    @MainActor func songs(_ vm: ResonanceViewModel, drafts: [MelodyDocument]) -> [MelodyDocument] {
        switch self {
        case .all: return SpecimenLibrary.all
        case .drafts: return drafts
        case .favorites: return vm.favoriteTrackDocuments
        case .recent: return vm.recentTrackDocuments
        case .route:
            let line = vm.musicRoute
            guard let i = line.firstIndex(where: { $0.id == vm.activeTrackDocument.id }) else { return line }
            return Array(line[i...]) + line[..<i]
        case .voice(let voice): return SpecimenLibrary.all.filter { ($0.preferredVoice ?? .concertPiano) == voice }
        case .era(let era): return SpecimenLibrary.all.filter { $0.specimenEra == era }
        }
    }
}

struct SkyButton: View {
    let symbol: String
    let title: String
    let action: () -> Void

    init(_ symbol: String, _ title: String, action: @escaping () -> Void) {
        self.symbol = symbol
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 17, weight: .medium))
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(FieldPressStyle())
        .accessibilityLabel(title)
    }
}

/// The same action and state wherever the current work is shown.
struct TrackHeart: View {
    @ObservedObject var vm: ResonanceViewModel
    var body: some View {
        let favorite = vm.isCurrentTrackFavorite
        SkyButton(favorite ? "heart.fill" : "heart",
                  favorite ? String(localized: "archive_unfav_vo", defaultValue: "取消收藏该乐曲")
                           : String(localized: "archive_fav_vo", defaultValue: "收藏该乐曲"),
                  action: vm.toggleCurrentTrackFavorite)
            .foregroundStyle(favorite ? Color(red: 1, green: 0.83, blue: 0.53) : .white.opacity(0.93))
            .accessibilityAddTraits(favorite ? .isSelected : [])
            .disabled(vm.activeTrackDocument.specimenKey == nil)
    }
}

/// A line of opening measures laid across the foreground. The current piece
/// can also set the pitches of the live board with its path left intact.
struct WindLibrary: View {
    @ObservedObject var vm: ResonanceViewModel
    let wide: Bool
    let accent: Color
    let session: StarPerformance
    let take: () -> Void
    let close: () -> Void
    @State private var drafts = [MelodyDocument]()
    @State private var path: SongPath = .all
    @State private var query = ""
    @State private var reading = false
    @State private var searching = false
    @FocusState private var typing: Bool

    private var songs: [MelodyDocument] {
        let key = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let line = path.songs(vm, drafts: drafts)
        guard !key.isEmpty else { return line }
        return line.filter { song in
            [song.title, song.subtitle, song.composerBadgeLabel, song.preferredVoice?.label ?? ""]
                .contains { $0.localizedStandardContains(key) }
        }
    }

    private var select: some View {
        Menu {
            Picker(selection: $path) {
                ForEach([SongPath.all, .favorites, .recent, .route] + (drafts.isEmpty ? [] : [.drafts]), id: \.self) { item in
                    Text(item.title).tag(item)
                }
                Divider()
                ForEach(MelodyVoice.allCases) { voice in
                    Label(voice.label, systemImage: voice.iconName).tag(SongPath.voice(voice))
                }
                Divider()
                ForEach(SpecimenEra.allCases) { era in
                    Text(SongPath.era(era).title).tag(SongPath.era(era))
                }
            } label: { Text(path.title) }
            Divider()
            Button {
                vm.playAllMusicInOrder()
                close()
            } label: { Label(String(localized: "sky_all", defaultValue: "顺序播放全部"), systemImage: "play") }
            Button {
                vm.shufflePlayAllMusic()
                close()
            } label: { Label(String(localized: "sky_shuffle", defaultValue: "随机播放全部"), systemImage: "shuffle") }
        } label: {
            HStack(spacing: 6) {
                Text(path.title).font(.system(size: 15, weight: .medium, design: .serif))
                Image(systemName: "chevron.down").font(.caption2)
            }.frame(minHeight: 44).foregroundStyle(accent)
        }
    }

    private var favorites: some View {
        let active = path == .favorites
        return Button { path = active ? .all : .favorites } label: {
            Text(active ? String(localized: "listen_all", defaultValue: "全部") : String(localized: "lib_filter_fav", defaultValue: "已收藏"))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(active ? accent : .white.opacity(0.87))
                .frame(minWidth: 48, minHeight: 44)
                .overlay(alignment: .bottom) {
                    if active { Capsule().fill(accent).frame(width: 20, height: 2).padding(.bottom, 5) }
                }
                .contentShape(Rectangle())
        }
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityHint(active ? String(localized: "archive_nav_title", defaultValue: "40 首完整室内乐")
                                  : String(localized: "archive_cat_favorites", defaultValue: "收藏曲目"))
    }

    var body: some View {
        let doc = vm.activeTrackDocument
        let collection = songs
        VStack(spacing: 0) {
            if reading {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(doc.title).font(.system(.title2, design: .serif))
                        Text([doc.composerBadgeLabel, doc.preferredVoice?.label, doc.formattedDurationLabel]
                            .compactMap { $0 }.joined(separator: "   ·   ")).font(.caption).foregroundStyle(accent)
                        if !doc.subtitle.isEmpty { Text(doc.subtitle) }
                        if let insight = doc.composerInsight { Text(insight) }
                    }
                    .font(.system(.body, design: .serif)).lineSpacing(5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: wide ? 112 : 244)
            } else {
                HStack(spacing: 0) {
                    if searching {
                        TextField(String(localized: "sky_search", defaultValue: "曲名、作曲家或乐器"), text: $query)
                            .focused($typing).textFieldStyle(.plain).submitLabel(.search)
                            .frame(minHeight: 44)
                            .onSubmit { typing = false }
                    } else {
                        select
                        Spacer(minLength: 4)
                        favorites
                        SkyButton(vm.playMode.iconName, vm.playMode.title, action: vm.cyclePlayMode)
                    }
                    SkyButton(searching ? "xmark" : "magnifyingglass",
                              searching ? String(localized: "listen_end_search", defaultValue: "退出搜索")
                                        : String(localized: "sky_search", defaultValue: "曲名、作曲家或乐器")) {
                        query = ""
                        searching.toggle()
                        typing = searching
                    }
                }.lineLimit(1).minimumScaleFactor(0.65)
                ribbon(collection)
            }
            HStack(spacing: 0) {
                Button {
                    typing = false
                    reading.toggle()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: reading ? "chevron.down" : "book").font(.system(size: 15))
                        Text(doc.shortDisplayTitle)
                            .font(.system(size: 16, weight: .medium, design: .serif))
                            .lineLimit(1).minimumScaleFactor(0.65)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(doc.shortDisplayTitle)
                .accessibilityHint(reading ? String(localized: "listen_back_songs", defaultValue: "返回曲目列表")
                                           : String(localized: "sky_notes", defaultValue: "曲目赏析"))
                TrackHeart(vm: vm)
                SkyButton("backward.fill", String(localized: "action_prev_track", defaultValue: "上一首")) { session.selectLibraryPlayback(); vm.playPreviousTrack() }
                SkyButton("forward.fill", String(localized: "action_next_track", defaultValue: "下一首")) { session.selectLibraryPlayback(); vm.playNextTrack() }
                SkyButton("scissors", String(localized: "wind_keep", defaultValue: "截取乐句"), action: take)
                    .foregroundStyle(.white.opacity(0.78))
            }
            if vm.isMusicLayerActive && !typing {
                WindProgress(clock: vm.playbackClock, song: vm.activeTrackDocument) { position in
                    session.selectLibraryPlayback()
                    vm.seekCurrentTrack(to: position)
                }
            }
        }
        .buttonStyle(FieldPressStyle())
        .frame(maxWidth: wide ? 660 : 466)
        .onAppear {
            drafts = SpecimenLibrary.all.filter { session.journal.hasDraft(for: $0.specimenKey) }
        }
    }

    private func ribbon(_ line: [MelodyDocument]) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(line) { song in
                        let active = song.id == vm.activeTrackDocument.id
                        let ink = active ? Color(red: 1, green: 0.855, blue: 0.6) : .white.opacity(0.91)
                        let marked = drafts.contains { $0.id == song.id }
                        Button {
                            if path == .drafts, let work = session.journal.draft(for: song.specimenKey) {
                                close()
                                session.recallSuite(work, at: .lake, play: false)
                            } else {
                                vm.follow(song, through: query.isEmpty ? line : path.songs(vm, drafts: drafts))
                                close()
                            }
                        } label: {
                            VStack(spacing: 4) {
                                OpeningBars(song: song, color: ink).frame(maxWidth: 87).frame(height: wide ? 14 : 27)
                                    .overlay(alignment: .topTrailing) {
                                        if marked {
                                            Image(systemName: "pencil").font(.system(size: 10, weight: .medium))
                                                .foregroundStyle(accent).offset(x: 6, y: -3)
                                        }
                                    }
                                Text(song.shortDisplayTitle).font(.system(size: 16, weight: .medium, design: .serif))
                                if !wide { Text(song.composerBadgeLabel).font(.caption2).opacity(0.81) }
                            }
                            .foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.64)
                            .containerRelativeFrame(.horizontal, count: wide ? 5 : 3, spacing: 12)
                            .frame(height: wide ? 48 : 82).contentShape(Rectangle())
                        }
                        .contextMenu {
                            if marked {
                                Button {
                                    guard let work = session.journal.draft(for: song.specimenKey) else { return }
                                    close()
                                    session.recallSuite(work, at: .lake, play: false)
                                } label: {
                                    Label(String(localized: "suite_reopen", defaultValue: "接着编写这版合奏"), systemImage: "music.quarternote.3")
                                }
                            }
                        }
                        .accessibilityAddTraits(active ? .isSelected : [])
                        .id(song.id)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .overlay {
                if line.isEmpty {
                    if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Button { query = ""; typing = true } label: {
                            Label(String(localized: "listen_no_match", defaultValue: "未找到曲目，清除搜索"), systemImage: "xmark.circle")
                                .font(.callout).frame(minHeight: 44)
                        }
                    } else if path == .favorites {
                        Button { path = .all } label: {
                            Label(String(localized: "listen_empty_favorites", defaultValue: "去全部曲目，点心形收藏"), systemImage: "heart")
                                .font(.callout).frame(minHeight: 44)
                        }
                    } else {
                        Text(String(localized: "sky_empty", defaultValue: "这里还没有曲目")).font(.callout)
                    }
                }
            }
            .frame(height: wide ? 50 : 88)
            .onChange(of: line.map(\.id), initial: true) { _, ids in
                if let id = ids.contains(vm.activeTrackDocument.id) ? vm.activeTrackDocument.id : ids.first {
                    proxy.scrollTo(id, anchor: .center)
                }
            }
            .onChange(of: vm.activeTrackDocument.id) { _, id in proxy.scrollTo(id, anchor: .center) }
        }
    }
}

struct WindPresets: View {
    @ObservedObject var vm: ResonanceViewModel
    let accent: Color
    let close: () -> Void
    @State private var filter = AcousticLibraryView.LibraryFilter.all
    @State private var query = ""

    var body: some View {
        let choices = ResonancePreset.all.filter { preset in
            guard query.isEmpty || [preset.title, preset.subtitle, preset.band.title, preset.band.chineseSubtitle]
                .contains(where: { $0.localizedStandardContains(query) }) else { return false }
            switch filter {
            case .all: return true
            case .favorites: return vm.stats.isFavorite(preset.id)
            default: return filter.rawValue == preset.hourWindow.rawValue
            }
        }
        VStack(spacing: 4) {
            HStack {
                Menu {
                    Picker(selection: $filter) {
                        ForEach(AcousticLibraryView.LibraryFilter.allCases) { item in Text(item.label).tag(item) }
                    } label: { Text(filter.label) }
                } label: {
                    HStack { Text(filter.label); Image(systemName: "chevron.down").font(.caption2) }
                        .frame(minHeight: 44).foregroundStyle(accent)
                }
                Spacer()
                TextField(String(localized: "sky_find_wind", defaultValue: "寻找声景"), text: $query)
                    .multilineTextAlignment(.trailing).textFieldStyle(.plain).submitLabel(.search)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 20) {
                    ForEach(choices) { preset in
                        let favorite = vm.stats.isFavorite(preset.id)
                        let active = vm.activePreset?.id == preset.id && vm.isResonancePlaying
                        VStack(spacing: 0) {
                            Button {
                                if active { vm.pauseResonancePlayback() }
                                else { vm.startPreset(preset) }
                                close()
                            } label: {
                                VStack(spacing: 5) {
                                    Image(systemName: active ? "pause.fill" : preset.washKind.iconName)
                                    Text(preset.title).font(.system(.headline, design: .serif))
                                    Text(preset.subtitle).font(.caption2).lineLimit(2)
                                }
                                .foregroundStyle(active ? accent : .white)
                                .frame(width: 136, height: 84)
                            }
                            SkyButton(favorite ? "heart.fill" : "heart", filterTitle) {
                                vm.stats.toggleFavoritePreset(preset.id)
                            }.accessibilityAddTraits(favorite ? .isSelected : [])
                        }
                    }
                }
            }
            .overlay {
                if choices.isEmpty { Text(String(localized: "sky_wind_empty", defaultValue: "这里还没有声景")) }
            }
            .frame(height: 128)
        }
        .buttonStyle(FieldPressStyle())
        .frame(maxWidth: 500)
    }

    private var filterTitle: String { String(localized: "sky_like_wind", defaultValue: "收藏或取消收藏声景") }
}
