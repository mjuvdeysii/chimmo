import SwiftUI

extension StarCut {
    var title: String {
        if let track, let doc = SpecimenLibrary.specimen(forKey: track) { return doc.shortDisplayTitle }
        return sketch?.title ?? String(localized: "wind_take", defaultValue: "刚才的即兴")
    }
}

struct StarHarvest: Identifiable {
    let id = UUID()
    let sources: [StarCut]

    @MainActor
    init?(_ session: StarPerformance) {
        var items = [StarCut]()
        if session.sketching, let hand = session.drawing(session.sky) { items.append(hand) }
        if let last = session.improvisation, session.prefersImprovisation { items.append(last) }
        if let track = session.currentClipping() { items.append(track) }
        if let last = session.improvisation, !session.prefersImprovisation { items.append(last) }
        for sky in StarMovement.allCases where !session.sketching || sky != session.sky {
            if let hand = session.drawing(sky) { items.append(hand) }
        }
        guard !items.isEmpty else { return nil }
        sources = items
    }
}

func concertTime(_ seconds: Double) -> String {
    let value = Int(seconds.isFinite ? min(10800, max(0, seconds)) : 0)
    return String(format: "%d:%02d", value / 60, value % 60)
}

/// Keep the only clock subscription below the scene and track title.
struct WindProgress: View {
    @ObservedObject var clock: TrackPlaybackClock
    let seek: (Double) -> Void
    @State private var drag: Double?
    @GestureState private var touching = false

    var body: some View {
        let total = max(1, clock.totalDuration)
        let elapsed = min(total, drag ?? clock.elapsedSeconds)
        HStack(spacing: 11) {
            Text(concertTime(elapsed))
            GeometryReader { geo in
                let width = max(1, geo.size.width)
                let position = width * max(0, elapsed / total)
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.26)).frame(height: 2)
                    Capsule().fill(.white.opacity(0.94)).frame(width: position, height: 2)
                    Circle().fill(.white)
                        .frame(width: 7, height: 7)
                        .scaleEffect(touching ? 1.75 : 1)
                        .offset(x: position - 3.5)
                }
                .frame(height: geo.size.height)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .updating($touching) { _, state, _ in state = true }
                    .onChanged { drag = total * min(1, max(0, $0.location.x / width)) }
                    .onEnded { value in
                        seek(total * min(1, max(0, value.location.x / width)))
                        drag = nil
                    })
            }
            Text(concertTime(total))
        }
        .frame(height: 32)
        .font(.system(size: 11, weight: .medium, design: .rounded).monospacedDigit())
        .foregroundStyle(.white.opacity(0.84))
        .onChange(of: touching) { _, down in if !down { drag = nil } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "wind_progress", defaultValue: "曲目进度"))
        .accessibilityValue("\(concertTime(elapsed)) / \(concertTime(total))")
        .accessibilityAdjustableAction { direction in
            seek(min(total, max(0, elapsed + (direction == .increment ? 10 : -10))))
        }
    }
}

struct WindTransport: View {
    @ObservedObject var vm: ResonanceViewModel
    var library: () -> Void
    var mix: (() -> Void)?
    private let ivory = Color(red: 1, green: 0.972, blue: 0.854)

    var body: some View {
        HStack(spacing: 0) {
            button("music.note.list", String(localized: "tab_library", defaultValue: "曲库"), library)
            Spacer(minLength: 0)
            button("backward.fill", String(localized: "action_prev_track", defaultValue: "上一首")) { vm.playPreviousTrack() }
            Spacer(minLength: 0)
            Button(action: vm.togglePrimaryPlayback) {
                ZStack {
                    Circle().fill(LinearGradient(colors: [ivory, .white, Color(red: 0.64, green: 0.891, blue: 0.831)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 51, height: 51)
                        .shadow(color: .mint.opacity(0.22), radius: 10)
                    Circle().strokeBorder(ivory.opacity(0.61), lineWidth: 0.75)
                        .frame(width: 58, height: 58)
                    Image(systemName: vm.isAnyAudioPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Color(red: 0.047, green: 0.184, blue: 0.189))
                        .offset(x: vm.isAnyAudioPlaying ? 0 : 1.5)
                }
                .frame(width: 60, height: 60)
                .contentShape(Circle())
            }
            .accessibilityLabel(vm.isAnyAudioPlaying
                                ? String(localized: "action_pause_sound", defaultValue: "暂停播放")
                                : String(localized: "action_play_sound", defaultValue: "开始播放"))
            Spacer(minLength: 0)
            button("forward.fill", String(localized: "action_next_track", defaultValue: "下一首")) { vm.playNextTrack() }
            Spacer(minLength: 0)
            if let mix {
                button(vm.isWeatherWashActivelyPlaying(vm.washKind) ? vm.washKind.iconName : "cloud.sun",
                       String(localized: "wind_layers", defaultValue: "声景与定时"), mix)
            } else {
                button(vm.playMode.iconName, vm.playMode.title, vm.cyclePlayMode)
            }
        }
        .frame(maxWidth: 354)
        .foregroundStyle(ivory)
        .buttonStyle(.plain)
    }

    private func button(_ image: String, _ name: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: image)
                .font(.system(size: 19, weight: .medium))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(name)
    }
}

/// The drawer edits the same local mixer and transport as Listen and the lock screen.
struct WindMixer: View {
    @ObservedObject var vm: ResonanceViewModel
    let collect: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var library = false
    private let glaze = Color(red: 0.61, green: 0.891, blue: 0.82)

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 15) {
                HStack {
                    Button(action: vm.toggleCurrentTrackFavorite) {
                        Image(systemName: vm.isCurrentTrackFavorite ? "heart.fill" : "heart").frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(String(localized: "wind_favorite", defaultValue: "收藏或取消收藏当前乐曲"))
                    Spacer()
                    VStack(spacing: 4) {
                        Text(vm.activeTrackDocument.shortDisplayTitle)
                            .font(.system(.title3, design: .serif, weight: .medium)).lineLimit(1).minimumScaleFactor(0.75)
                        Text(vm.activeTrackDocument.composerBadgeLabel)
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    Button { dismiss() } label: { Image(systemName: "xmark").frame(width: 44, height: 44) }
                        .accessibilityLabel(String(localized: "stage_close", defaultValue: "关闭"))
                }
                WindProgress(clock: vm.playbackClock, seek: vm.seekCurrentTrack)
                    .padding(.vertical, -7)
                WindTransport(vm: vm, library: { library = true }, mix: nil)
                Divider().opacity(0.56)
                HStack(spacing: 0) {
                    ForEach(AcousticWashKind.allCases) { kind in
                        let active = vm.isWeatherWashActivelyPlaying(kind)
                        Button {
                            vm.toggleWashKind(kind)
                        } label: {
                            VStack(spacing: 7) {
                                Image(systemName: kind.iconName).font(.system(size: 17)).frame(height: 20)
                                Text(kind.title).font(.system(size: 11, weight: .medium)).lineLimit(1).minimumScaleFactor(0.65)
                            }
                            .frame(maxWidth: .infinity, minHeight: 56)
                            .foregroundStyle(active ? glaze : .white.opacity(0.72))
                            .background(active ? glaze.opacity(0.13) : .clear, in: RoundedRectangle(cornerRadius: 15))
                            .contentShape(Rectangle())
                        }
                        .accessibilityAddTraits(active ? .isSelected : [])
                    }
                }
                level("music.note", String(localized: "wind_music", defaultValue: "乐曲"), vm.musicLevel,
                      toggle: vm.toggleMusicTrack, change: { vm.setMusicLevel($0) })
                level(vm.washKind.iconName, vm.washKind.title, vm.noiseLevel,
                      toggle: vm.toggleNoiseTrack, change: { vm.setNoiseLevel($0) })
                level("waveform", String(localized: "wind_wave", defaultValue: "柔和声波"), vm.effectiveWaveLevel,
                      toggle: vm.toggleWaveTrack, change: { vm.setWaveLevel($0) })
                HStack {
                    Menu {
                        ForEach([10, 20, 30, 45, 60, 90], id: \.self) { minutes in
                            Button(String(format: String(localized: "wind_mins", defaultValue: "%d 分钟"), minutes)) {
                                vm.setSleepTimer(minutes: minutes)
                            }
                        }
                        if vm.sleepTimerMinutes != nil {
                            Button(String(localized: "wind_timer_off", defaultValue: "关闭定时")) {
                                vm.setSleepTimer(minutes: nil)
                            }
                        }
                    } label: {
                        Label(vm.sleepTimerMinutes == nil ? String(localized: "wind_sleep", defaultValue: "定时停止")
                              : concertTime(Double(vm.sleepRemainingSeconds)), systemImage: "moon.zzz")
                            .frame(minHeight: 44)
                    }
                    Spacer()
                    Button(action: collect) {
                        Label(String(localized: "wind_keep", defaultValue: "摘下这句"), systemImage: "music.quarternote.3")
                            .frame(minHeight: 44)
                    }
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(glaze)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 24)
            .frame(maxWidth: 500)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .tint(glaze)
        .preferredColorScheme(.dark)
        .presentationBackground(Color(red: 0.039, green: 0.111, blue: 0.138))
        .presentationDetents([.height(506), .large])
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $library) {
            ChamberMusicPickerSheet(vm: vm, palette: ChimmoPalette(isNight: true))
        }
    }

    private func level(_ image: String, _ label: String, _ value: Double, toggle: @escaping () -> Void,
                       change: @escaping (Double) -> Void) -> some View {
        HStack(spacing: 8) {
            Button(action: toggle) {
                Image(systemName: image).frame(width: 28, height: 36)
                    .foregroundStyle(value > 0.02 ? glaze : .secondary)
            }
            .accessibilityLabel(label)
            .accessibilityAddTraits(value > 0.02 ? .isSelected : [])
            Text(label).font(.caption).lineLimit(1).minimumScaleFactor(0.75).frame(width: 65, alignment: .leading)
            Slider(value: Binding(get: { value }, set: change), in: 0...1)
                .accessibilityLabel(label)
        }
        .padding(.vertical, -4)
    }
}

struct WindVariations: View {
    @ObservedObject var session: StarPerformance
    let collection: StarHarvest
    let pick: (StarCut, StarMovement) -> Void
    let film: (StarCut) -> Void
    @State private var index = 0
    @Environment(\.dismiss) private var dismiss
    @State private var range: ClosedRange<Int>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var source: StarCut { collection.sources[index] }
    private var clip: StarCut { range.map { source.excerpt($0) } ?? source }
    private var fullRange: ClosedRange<Int> { 0...max(0, source.score.notes.count - 1) }
    private var selected: ClosedRange<Int> { range ?? fullRange }
    private let gold = Color(red: 0.991, green: 0.831, blue: 0.571)

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 15) {
                HStack {
                    Text(String(localized: "wind_variations", defaultValue: "星弦变奏"))
                        .font(.system(.title2, design: .serif, weight: .medium))
                    Spacer()
                    Button { dismiss() } label: { Image(systemName: "xmark").frame(width: 44, height: 44) }
                        .accessibilityLabel(String(localized: "stage_close", defaultValue: "关闭"))
                }
                Menu {
                    ForEach(collection.sources.indices, id: \.self) { i in
                        Button {
                            session.stopListening()
                            range = nil
                            index = i
                        } label: {
                            if index == i { Label(collection.sources[i].title, systemImage: "checkmark") }
                            else { Text(collection.sources[i].title) }
                        }
                    }
                } label: {
                    HStack {
                        Text(clip.title).lineLimit(1).minimumScaleFactor(0.77)
                        if collection.sources.count > 1 { Image(systemName: "chevron.down").font(.caption) }
                        Spacer()
                        Text(concertTime(clip.offset)).font(.caption.monospacedDigit())
                        Text("–").accessibilityHidden(true)
                        Text(concertTime(clip.offset + (clip.score.notes.last?.time ?? 0))).font(.caption.monospacedDigit())
                    }
                    .foregroundStyle(gold)
                    .frame(minHeight: 36)
                    .contentShape(Rectangle())
                }
                .allowsHitTesting(collection.sources.count > 1)
                phraseEditor
                ForEach(StarMovement.allCases, id: \.rawValue) { world in
                    Button {
                        pick(clip, world)
                    } label: {
                        HStack(spacing: 15) {
                            Image(systemName: world.symbol).foregroundStyle(gold).font(.title3).frame(width: 28)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(world.worldName).font(.system(.headline, design: .serif))
                                Text(action(world)).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "arrow.up.right").foregroundStyle(.secondary).font(.caption)
                        }
                        .frame(maxWidth: .infinity, minHeight: 49)
                        .contentShape(Rectangle())
                    }
                }
                Divider()
                Button { film(clip) } label: {
                    Label(String(localized: "wind_film", defaultValue: "制作风筝短片"), systemImage: "film")
                        .font(.subheadline).foregroundStyle(gold)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 21)
            .frame(maxWidth: 510)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .preferredColorScheme(.dark)
        .presentationBackground(Color(red: 0.033, green: 0.088, blue: 0.149))
        .presentationDetents([.height(524), .large])
        .presentationDragIndicator(.visible)
    }

    private func action(_ world: StarMovement) -> String {
        switch world {
        case .jade: return String(localized: "wind_give_map", defaultValue: "让每一步星路奏出这句旋律")
        case .apricot: return String(localized: "wind_give_train", defaultValue: "让列车沿途敲响这段乐句")
        case .iris: return String(localized: "wind_give_sea", defaultValue: "种进当前海域，可撤销")
        }
    }

    private var phraseEditor: some View {
        VStack(spacing: 2) {
            HStack(spacing: 12) {
                Button { session.hear(clip) } label: {
                    Image(systemName: session.listeningToCut ? "stop.fill" : "play.fill")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(gold)
                        .frame(width: 44, height: 44)
                        .background(gold.opacity(0.12), in: Circle())
                }
                .accessibilityLabel(session.listeningToCut
                                    ? String(localized: "loom_stop", defaultValue: "停止重奏")
                                    : String(localized: "wind_audition", defaultValue: "试听选段"))
                GeometryReader { geometry in
                    TimelineView(.animation(minimumInterval: 1 / 24, paused: reduceMotion || !session.listeningToCut)) { _ in
                        contour(elapsed: reduceMotion ? nil : session.selectionTime)
                    }
                    .contentShape(Rectangle())
                    .simultaneousGesture(DragGesture(minimumDistance: 5)
                        .onChanged { drag in
                            guard abs(drag.translation.width) > abs(drag.translation.height) else { return }
                            let a = nearest(drag.startLocation.x, width: geometry.size.width)
                            let b = nearest(drag.location.x, width: geometry.size.width)
                            select(min(a, b)...max(a, b))
                        })
                    .accessibilityRepresentation {
                        HStack {
                            boundary(first: true)
                            boundary(first: false)
                        }
                    }
                }
                .frame(height: 55)
            }
            if session.blocked {
                Text(String(localized: "loom_blocked", defaultValue: "声音已中断，轻点播放重试"))
                    .font(.caption).foregroundStyle(gold)
            } else if range != nil {
                Button { select(fullRange) } label: {
                    Label(String(localized: "wind_whole", defaultValue: "恢复整句"), systemImage: "arrow.uturn.backward")
                        .font(.caption).foregroundStyle(gold).frame(minHeight: 32)
                }
            } else if source.score.notes.count > 1 {
                Text(String(localized: "wind_trim", defaultValue: "在谱上横滑，选出几个音"))
                    .font(.caption).foregroundStyle(.secondary).frame(minHeight: 32)
            }
        }
    }

    private func nearest(_ x: CGFloat, width: CGFloat) -> Int {
        let notes = source.score.notes
        let time = (x - 8) / max(1, width - 16) * (notes.last?.time ?? 0)
        return notes.indices.min { abs(notes[$0].time - time) < abs(notes[$1].time - time) } ?? 0
    }

    private func select(_ interval: ClosedRange<Int>) {
        guard interval != selected else { return }
        session.stopListening()
        range = interval == fullRange ? nil : interval
    }

    private func boundary(first: Bool) -> some View {
        let position = first ? selected.lowerBound : selected.upperBound
        return Text(first ? String(localized: "wind_first", defaultValue: "起音")
                          : String(localized: "wind_last", defaultValue: "尾音"))
            .accessibilityValue(String(format: String(localized: "loom_step", defaultValue: "第 %d 音"), position + 1))
            .accessibilityAdjustableAction { direction in
                let next = max(0, min(fullRange.upperBound, position + (direction == .increment ? 1 : -1)))
                if first { select(min(next, selected.upperBound)...selected.upperBound) }
                else { select(selected.lowerBound...max(next, selected.lowerBound)) }
            }
    }

    private func contour(elapsed: Double?) -> some View {
        let notes = source.score.notes
        let interval = selected
        let dye = gold
        return Canvas { context, size in
            guard !notes.isEmpty, notes.indices.contains(interval.upperBound) else { return }
            let last = max(0.01, notes.last?.time ?? 0)
            let low = notes.map(\.midi).min() ?? 48
            let span = max(6, (notes.map(\.midi).max() ?? 72) - low)
            let position = elapsed.map { $0 + notes[interval.lowerBound].time }
            var previous: CGPoint?
            for (i, note) in notes.enumerated() {
                let x = notes.count == 1 ? size.width / 2 : 8 + (size.width - 16) * note.time / last
                let y = 8 + (size.height - 16) * (1 - Double(note.midi - low) / Double(span))
                let p = CGPoint(x: x, y: y)
                let active = interval.contains(i)
                if let previous {
                    var cord = Path()
                    cord.move(to: previous)
                    cord.addLine(to: p)
                    let alpha = active && i > interval.lowerBound ? 0.64 : 0.14
                    context.stroke(cord, with: .color(dye.opacity(alpha)), lineWidth: 1)
                }
                previous = p
                if let position, active, position >= note.time,
                   i == interval.upperBound || position < notes[i + 1].time {
                    let halo = CGRect(x: x - 7, y: y - 7, width: 14, height: 14)
                    context.stroke(Path(ellipseIn: halo), with: .color(.white), lineWidth: 1.1)
                }
                var diamond = Path()
                diamond.move(to: CGPoint(x: x - 3, y: y))
                diamond.addLine(to: CGPoint(x: x, y: y - 4))
                diamond.addLine(to: CGPoint(x: x + 3, y: y))
                diamond.addLine(to: CGPoint(x: x, y: y + 4.5))
                diamond.closeSubpath()
                context.fill(diamond, with: .color(dye.opacity(active ? 1 : 0.26)))
            }
        }
    }
}
