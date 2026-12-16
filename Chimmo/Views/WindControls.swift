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
    let song: MelodyDocument
    let seek: (Double) -> Void
    @State private var attacks: [Double] = []

    // Engrave the density of actual note attacks once per piece. A slight
    // overlap between bins keeps adjacent beats together when scrubbing.
    static func density(_ song: MelodyDocument) -> [Double] {
        let n = 68
        let scale = Double(n - 1) / song.totalDuration
        var values = [Double](repeating: 0, count: n)
        for note in song.notes {
            let onset = note.displayOnset(grooveStrength: song.grooveStrength) * scale
            guard onset.isFinite else { continue }
            let at = max(0, min(Double(n - 1), onset))
            let i = Int(at)
            let w = at - Double(i)
            values[i] += 1 - w
            if i + 1 < n { values[i + 1] += w }
        }
        let peak = max(1, values.max() ?? 0)
        return values.map { pow($0 / peak, 0.78) }
    }
    @State private var drag: Double?
    @GestureState private var touching = false

    var body: some View {
        let total = max(1, clock.totalDuration)
        let elapsed = min(total, drag ?? clock.elapsedSeconds)
        let ticks = attacks.isEmpty ? Self.density(song) : attacks
        let touchRadius = touching ? 6.0 : 3.45
        HStack(spacing: 11) {
            Text(concertTime(elapsed))
            GeometryReader { geo in
                let width = max(1, geo.size.width)
                let position = width * max(0, elapsed / total)
                Canvas { context, size in
                    let mid = size.height * 0.5
                    let step = width / Double(max(1, ticks.count))
                    let paper = Color(red: 1, green: 0.908, blue: 0.731)
                    let bar = CGRect(x: 0, y: mid - 0.45, width: width, height: 0.9)
                    context.fill(Path(bar), with: .color(paper.opacity(0.28)))
                    context.fill(Path(CGRect(x: 0, y: mid - 0.52, width: position, height: 1.04)),
                                 with: .color(paper.opacity(0.89)))
                    var played = Path()
                    var ahead = Path()
                    for (index, density) in ticks.enumerated() {
                        let x = (Double(index) + 0.5) * step
                        let top = mid - 1 - density * 7.7
                        let end = mid + 0.7 + density * 3.7
                        if x < position {
                            played.move(to: CGPoint(x: x, y: top))
                            played.addLine(to: CGPoint(x: x, y: end))
                        } else {
                            ahead.move(to: CGPoint(x: x, y: top))
                            ahead.addLine(to: CGPoint(x: x, y: end))
                        }
                    }
                    let stroke = StrokeStyle(lineWidth: min(1.35, step * 0.48), lineCap: .round)
                    context.stroke(ahead, with: .color(paper.opacity(0.39)), style: stroke)
                    context.stroke(played, with: .color(paper), style: stroke)
                    let r = touchRadius
                    let disc = Path(ellipseIn: CGRect(x: position - r, y: mid - r, width: r * 2, height: r * 2))
                    context.stroke(disc, with: .color(.black.opacity(0.7)), lineWidth: 2.6)
                    context.fill(disc, with: .color(paper))
                }
                .frame(width: width, height: geo.size.height)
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
        .onChange(of: song.id, initial: true) { _, _ in attacks = Self.density(song) }
        .onChange(of: touching) { _, down in if !down { drag = nil } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "wind_progress", defaultValue: "曲目进度"))
        .accessibilityValue("\(concertTime(elapsed)) / \(concertTime(total))")
        .accessibilityAdjustableAction { direction in
            seek(min(total, max(0, elapsed + (direction == .increment ? 10 : -10))))
        }
    }
}

/// A single line of music at the bottom of the painting. Title, score, and
/// weather share the same space, leaving the landscape playable throughout.
struct WindTransport: View {
    @ObservedObject var vm: ResonanceViewModel
    let wide: Bool
    let browse: () -> Void
    let collect: () -> Void

    var body: some View {
        let doc = vm.activeTrackDocument
        let music = vm.isMusicLayerActive
        let title = Button(action: browse) {
            VStack(alignment: .leading, spacing: 3) {
                Text(music ? doc.composerBadgeLabel : String(localized: "wind_title", defaultValue: "远汀"))
                    .font(.system(size: 12, weight: .medium, design: .serif)).tracking(1)
                    .foregroundStyle(Color(red: 0.67, green: 0.91, blue: 0.846))
                HStack(spacing: 4) {
                    Text(music ? doc.shortDisplayTitle : vm.activeMasterTitle)
                        .font(.system(size: 21, weight: .medium, design: .serif))
                    Image(systemName: "chevron.down").font(.system(size: 10, weight: .medium)).opacity(0.8)
                }
                .lineLimit(1).minimumScaleFactor(0.56)
            }
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .contentShape(Rectangle())
        }
        .accessibilityHint(String(localized: "tab_library", defaultValue: "曲库"))
        let progress = WindProgress(clock: vm.playbackClock, song: doc, seek: vm.seekCurrentTrack)
        let instruments = HStack(spacing: 0) {
            glyph("backward.fill", String(localized: "action_prev_track", defaultValue: "上一首"), { vm.playPreviousTrack() })
            Button(action: vm.togglePrimaryPlayback) {
                ZStack {
                    Circle().fill(Color(red: 1, green: 0.941, blue: 0.809))
                    Circle().strokeBorder(Color.white.opacity(0.59), lineWidth: 0.8)
                    Image(systemName: vm.isAnyAudioPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color(red: 0.044, green: 0.165, blue: 0.185))
                        .offset(x: vm.isAnyAudioPlaying ? 0 : 1.2)
                }
                .frame(width: 44, height: 44)
                .shadow(color: Color(red: 1, green: 0.78, blue: 0.49).opacity(0.19), radius: 11)
            }
            .accessibilityLabel(vm.isAnyAudioPlaying
                ? String(localized: "action_pause_sound", defaultValue: "暂停播放")
                : String(localized: "action_play_sound", defaultValue: "开始播放"))
            glyph("forward.fill", String(localized: "action_next_track", defaultValue: "下一首"), { vm.playNextTrack() })
            glyph("scissors", String(localized: "wind_keep", defaultValue: "截取乐句"), collect)
        }
        VStack(spacing: 0) {
            HStack(spacing: wide ? 16 : 0) {
                title
                if wide && music { progress.frame(maxWidth: 246) }
                instruments
            }
            if !wide && music { progress }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: wide ? 730 : 420)
    }

    private func glyph(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }
}

/// This small, lazily drawn score is the actual opening of the selected work.
struct OpeningBars: View {
    let song: MelodyDocument
    let color: Color
    var body: some View {
        Canvas { context, size in
            guard let line = StarPhrase(document: song, at: 0) else { return }
            var thread = Path()
            for (i, n) in line.notes.enumerated() {
                let x = n.x * size.width
                let y = 2 + (n.y - 0.205) / 0.20 * (size.height - 4)
                if i == 0 { thread.move(to: CGPoint(x: x, y: y)) }
                else { thread.addLine(to: CGPoint(x: x, y: y)) }
                context.fill(Path(ellipseIn: CGRect(x: x - 1.65, y: y - 1.65, width: 3.3, height: 3.3)),
                             with: .color(color))
            }
            context.stroke(thread, with: .color(color.opacity(0.56)), lineWidth: 0.7)
        }
    }
}

struct WindWeather: View {
    @ObservedObject var vm: ResonanceViewModel
    let wide: Bool
    let presets: () -> Void
    let hum: () -> Void
    @ObservedObject var session: StarPerformance
    @State private var saved = false
    private var stem: Int {
        get { session.fieldStem }
        nonmutating set { session.fieldStem = newValue }
    }
    private var mint: Color { Color(red: 0.64, green: 0.945, blue: 0.868) }

    private var honey: Color { Color(red: 1, green: 0.83, blue: 0.53) }
    private var selected: FieldVoice? { FieldVoice(rawValue: stem - 3) }

    private func choose(_ scene: FieldBookmark) {
        vm.playField(scene)
        stem = vm.fieldMix.active.max { vm.fieldMix[$0] < vm.fieldMix[$1] }.map { $0.rawValue + 3 } ?? 1
    }

    private var scenes: some View {
        Menu {
            ForEach(WildScene.allCases) { recipe in
                Button(recipe.title) { choose(recipe.scene) }
            }
            Divider()
            ForEach(FieldRecipe.allCases) { recipe in
                Button(recipe.title) { choose(recipe.scene) }
            }
            Divider()
            if let saved = vm.fieldBookmark {
                Button { choose(saved) } label: {
                    Label(String(localized: "field_recall", defaultValue: "听我的声景"), systemImage: "bookmark.fill")
                }
            }
            Button(action: vm.rememberField) {
                Label(String(localized: "field_save", defaultValue: "把当前组合存为我的声景"), systemImage: "bookmark")
            }.disabled(!vm.fieldMix.audible && vm.noiseLevel <= 0.02)
            if vm.fieldMix.audible {
                Button {
                    saved = vm.keepField(session.imprint, night: session.night)
                } label: {
                    Label(String(localized: "field_keep", defaultValue: "把声音和路径收进留影册"), systemImage: "photo.on.rectangle")
                }
            }
            if let selected, vm.fieldMap[selected].travels {
                Button { session.settleField(selected) } label: {
                    Label(String(localized: "field_stop_path", defaultValue: "让声音停在这里"), systemImage: "mappin")
                }
            }
            if vm.fieldMap != FieldMap() {
                Button { session.changeField(FieldMap()) } label: {
                    Label(String(localized: "field_reset", defaultValue: "所有声音回到原位"), systemImage: "arrow.counterclockwise")
                }
            }
            Button { vm.clearField(); stem = 1 } label: {
                Label(String(localized: "field_clear", defaultValue: "关掉全部自然声"), systemImage: "speaker.slash")
            }
            Button(action: presets) {
                Label(String(localized: "sky_breeze", defaultValue: "风候"), systemImage: "wind")
            }
        } label: {
            Text(String(localized: "field_palette", defaultValue: "声景"))
                .font(.system(size: 14, weight: .medium, design: .serif))
                .lineLimit(1).minimumScaleFactor(0.75).frame(minWidth: 46, minHeight: 44)
        }
    }

    private func select(_ sound: FieldSound, solo: Bool = false) {
        if let voice = vm.chooseField(sound, solo: solo) { stem = 3 + voice.rawValue }
    }

    private func sounds(_ sounds: [FieldSound]) -> some View {
        HStack(spacing: 0) {
            ForEach(sounds) { sound in
                let lane = vm.fieldMix.lane(sound)
                let level = lane.map { vm.fieldMix[$0] } ?? 0
                let on = level > 0 && vm.isResonancePlaying
                let full = lane == nil && vm.isResonancePlaying && vm.fieldMix.active.count == 6
                Button {
                    select(sound)
                } label: {
                    VStack(spacing: 3) {
                        Text(sound.title)
                            .font(.system(size: 13, weight: on ? .semibold : .regular, design: .serif))
                            .lineLimit(1).minimumScaleFactor(0.66)
                        Capsule().fill(honey).frame(width: 28 * level, height: 1.5).opacity(on ? 1 : 0)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(on ? honey : .white.opacity(full ? 0.44 : 0.88))
                    .shadow(color: on ? honey.opacity(0.74) : .clear, radius: 7)
                    .contentShape(Rectangle())
                }
                .contextMenu {
                    Button { select(sound, solo: true) } label: {
                        Label(String(localized: "field_solo", defaultValue: "只听这一种"), systemImage: "ear")
                    }
                    if let lane {
                        Button {
                            stem = 3 + lane.rawValue
                            vm.callField(lane)
                        } label: {
                            Label(String(localized: "field_call", defaultValue: "唤一声"), systemImage: sound.icon)
                        }
                        if vm.fieldMap[lane].travels {
                            Button { session.settleField(lane) } label: {
                                Label(String(localized: "field_stop_path", defaultValue: "让声音停在这里"), systemImage: "mappin")
                            }
                        }
                        Button { stem = 3 + lane.rawValue } label: {
                            Label(String(localized: "field_level", defaultValue: "调节音量"), systemImage: "slider.horizontal.3")
                        }
                    }
                }
                .accessibilityLabel(sound.title)
                .accessibilityValue(on ? level.formatted(.percent.precision(.fractionLength(0))) : "")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }

    private var weather: some View {
        HStack(spacing: 0) {
            ForEach(AcousticWashKind.allCases) { kind in
                let on = vm.isWeatherWashActivelyPlaying(kind)
                Button {
                    stem = 1
                    vm.toggleWashKind(kind)
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: kind.iconName).font(.system(size: 16)).frame(height: 20)
                        Text(kind.title).font(.system(size: 11)).lineLimit(1).minimumScaleFactor(0.66)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(on ? mint : .white.opacity(0.8))
                    .shadow(color: on ? mint : .clear, radius: 8)
                    .contentShape(Rectangle())
                }
                .contextMenu {
                    Button {
                        stem = 1
                        vm.soloWeather(kind)
                    } label: {
                        Label(String(localized: "field_solo", defaultValue: "只听这一种"), systemImage: "ear")
                    }
                }
                .accessibilityLabel(kind.title)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }

    private var adjustment: some View {
        HStack(spacing: 7) {
            Menu {
                Button(String(localized: "wind_music", defaultValue: "乐曲")) { stem = 0 }
                Button(vm.washKind.title) { stem = 1 }
                ForEach(vm.fieldMix.active) { voice in
                    Button(vm.fieldMix.sound(voice).title) { stem = 3 + voice.rawValue }
                }
                Button(String(localized: "wind_wave", defaultValue: "柔和声波")) { stem = 2 }
            } label: {
                HStack(spacing: 4) {
                    Text(stemName).lineLimit(1).minimumScaleFactor(0.62)
                    Image(systemName: "chevron.down").font(.system(size: 9))
                }
                .frame(minWidth: 44, minHeight: 44)
            }
            Button(action: toggle) {
                Image(systemName: level > 0.02 ? "speaker.wave.2.fill" : "speaker.slash")
                    .frame(width: 38, height: 44)
            }
            .accessibilityLabel(stemName)
            .accessibilityAddTraits(level > 0.02 ? .isSelected : [])
            Slider(value: Binding(get: { level }, set: adjust), in: 0...1)
                .accessibilityLabel(stemName)
            if stem == 2 {
                Button(action: vm.cycleWaveMood) {
                    Text(vm.selectedBand.shortActionLabel).lineLimit(1).minimumScaleFactor(0.64)
                        .frame(minWidth: 40, minHeight: 44)
                }
                Button(action: hum) { Image(systemName: "mic").frame(width: 40, height: 44) }
                    .accessibilityLabel(String(localized: "hum_sheet_title", defaultValue: "跟着轻哼调音高"))
            } else {
                scenes
            }
        }
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(mint)
    }

    private var hint: some View {
        Text(saved ? String(localized: "field_saved", defaultValue: "已收进留影册")
             : session.paintingPath
                ? String(localized: "field_path_hint", defaultValue: "从微景起笔，画线往返，画圈环行")
                : pathHint)
            .font(.system(size: 11)).foregroundStyle(.white.opacity(0.76))
            .lineLimit(1).minimumScaleFactor(0.75)
    }

    var body: some View {
        let wild: [FieldSound] = [.owl, .cranes, .loon, .wolves, .ice, .springs]
        let meadow: [FieldSound] = [.birds, .insects, .frogs, .fire, .bells, .drops]
        VStack(spacing: 1) {
            if wide {
                if saved || vm.fieldMix.active.count == 6 { hint }
                HStack(spacing: 12) {
                    weather.frame(minWidth: 249)
                    adjustment
                }
                sounds(wild + meadow)
            } else {
                weather
                sounds(wild)
                sounds(meadow)
                hint
                adjustment
            }
        }
        .buttonStyle(.plain)
        .tint(selected == nil ? mint : honey)
        .frame(maxWidth: wide ? 744 : 402)
        .onAppear {
            stem = vm.fieldMix.active.max { vm.fieldMix[$0] < vm.fieldMix[$1] }.map { $0.rawValue + 3 } ?? 1
        }
        .task(id: saved) {
            guard saved else { return }
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { saved = false }
        }
    }

    private var pathHint: String {
        if vm.fieldMix.active.count == 6 {
            return String(localized: "field_full", defaultValue: "已叠加六种声音，轻点关闭一种，或长按独听")
        }
        if vm.fieldMix.active.contains(where: { vm.fieldMap[$0].travels }) {
            return String(localized: "field_beads", defaultValue: "点亮路上的珠子，经过时会响，再点熄灭")
        }
        return String(localized: "field_hint", defaultValue: "拖动声纹调整方位，向上推远")
    }

    private var stemName: String {
        if let selected { return vm.fieldMix.sound(selected).title }
        return switch stem {
        case 0: String(localized: "wind_music", defaultValue: "乐曲")
        case 1: vm.washKind.title
        default: String(localized: "wind_wave", defaultValue: "柔和声波")
        }
    }
    private var level: Double {
        if let selected { return vm.fieldMix[selected] }
        return switch stem {
        case 0: vm.musicLevel
        case 1: vm.noiseLevel
        default: vm.effectiveWaveLevel
        }
    }
    private func adjust(_ value: Double) {
        if let selected { vm.setField(selected, level: value); return }
        switch stem {
        case 0: vm.setMusicLevel(value, autoStart: true)
        case 1: vm.setNoiseLevel(value, autoStart: true)
        default: vm.setWaveLevel(value, autoStart: true)
        }
    }
    private func toggle() {
        if let selected { vm.toggleField(selected); return }
        switch stem {
        case 0: vm.toggleMusicTrack()
        case 1: vm.toggleNoiseTrack()
        default: vm.toggleWaveTrack()
        }
    }
}

struct WindEdit: View {
    @ObservedObject var session: StarPerformance
    let source: StarCut
    let clip: StarCut
    let wide: Bool
    let film: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var fullRange: ClosedRange<Int> { 0...max(0, source.score.notes.count - 1) }
    private var selected: ClosedRange<Int> { session.answering ? fullRange : session.selection ?? fullRange }
    private var gold: Color { Color(red: 0.991, green: 0.831, blue: 0.571) }

    var body: some View {
        let layout = wide ? AnyLayout(HStackLayout(spacing: 10)) : AnyLayout(VStackLayout(spacing: 0))
        layout {
            HStack(spacing: 8) {
                Menu {
                    Button(action: session.turnAround) {
                        Label(String(localized: "pass_mou", defaultValue: "反向演奏"), systemImage: "arrow.left.arrow.right")
                    }
                    Button(action: film) {
                        Label(String(localized: "wind_film", defaultValue: "导出乐句短片"), systemImage: "film")
                    }
                    Divider()
                    if let harvest = StarHarvest(session) {
                        ForEach(harvest.sources.indices, id: \.self) { i in
                            Button(harvest.sources[i].title) { session.hold(harvest.sources[i]) }
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        if session.reflected { Image(systemName: "arrow.left") }
                        Text(clip.title).font(.system(size: 16, weight: .medium, design: .serif))
                        Image(systemName: "chevron.down").font(.system(size: 10))
                    }
                    .frame(minHeight: 44)
                    .lineLimit(1).minimumScaleFactor(0.6)
                }
                if !wide { Spacer(minLength: 0) }
                if session.selection != nil && !session.answering {
                    Button { session.trim(nil) } label: {
                        Image(systemName: "arrow.uturn.backward").frame(width: 36, height: 44)
                    }
                    .accessibilityLabel(String(localized: "wind_whole", defaultValue: "恢复整句"))
                } else if !wide && !session.canAnswer {
                    Text(concertTime(clip.offset) + " – " + concertTime(clip.offset + (clip.score.notes.last?.time ?? 0)))
                        .font(.caption.monospacedDigit())
                }
                if session.canAnswer {
                    Button(action: session.answerAcrossWater) {
                        HStack(spacing: 4) {
                            Image(systemName: session.answering ? "checkmark" : "water.waves")
                            Text(String(localized: "lake_answer", defaultValue: "对岸"))
                        }
                        .font(.system(size: 14, weight: .medium, design: .serif))
                        .lineLimit(1).minimumScaleFactor(0.72).frame(minWidth: 54, minHeight: 44)
                    }
                    .accessibilityAddTraits(session.answering ? .isSelected : [])
                }
                Button(action: session.returnToSong) { Image(systemName: "xmark").frame(width: 40, height: 44) }
                    .accessibilityLabel(String(localized: "pass_song", defaultValue: "回到原曲"))
            }
            .foregroundStyle(gold)
            HStack(spacing: 10) {
                Button { session.hear(clip) } label: {
                    Image(systemName: session.listeningToCut ? "stop.fill" : "play.fill")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(gold)
                        .frame(width: 40, height: 40)
                        .background(gold.opacity(0.13), in: Circle())
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(session.listeningToCut
                                    ? String(localized: "loom_stop", defaultValue: "停止重奏")
                                    : String(localized: "wind_audition", defaultValue: "试听选段"))
                GeometryReader { geometry in
                    TimelineView(.animation(minimumInterval: 1 / 24, paused: reduceMotion || !session.listeningToCut)) { _ in
                        contour(elapsed: reduceMotion ? nil : session.selectionTime)
                    }
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 3)
                        .onChanged { drag in
                            let a = nearest(drag.startLocation.x, width: geometry.size.width)
                            let b = nearest(drag.location.x, width: geometry.size.width)
                            select(min(a, b)...max(a, b))
                        })
                    .accessibilityRepresentation {
                        HStack { boundary(first: true); boundary(first: false) }
                    }
                    .disabled(session.answering)
                }
                .frame(height: 44)
            }
        }
        .frame(maxWidth: wide ? 752 : 412)
        .buttonStyle(.plain)
    }

    private func nearest(_ x: CGFloat, width: CGFloat) -> Int {
        let notes = source.score.notes
        let time = (x - 8) / max(1, width - 16) * (notes.last?.time ?? 0)
        return notes.indices.min { abs(notes[$0].time - time) < abs(notes[$1].time - time) } ?? 0
    }

    private func select(_ interval: ClosedRange<Int>) {
        guard interval != selected else { return }
        session.trim(interval == fullRange ? nil : interval)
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
        let reflected = session.reflected && !session.answering
        return Canvas { context, size in
            guard !notes.isEmpty, notes.indices.contains(interval.upperBound) else { return }
            let last = max(0.01, notes.last?.time ?? 0)
            let low = notes.map(\.midi).min() ?? 48
            let span = max(6, (notes.map(\.midi).max() ?? 72) - low)
            let position = elapsed.map { reflected
                ? max(notes[interval.lowerBound].time, notes[interval.upperBound].time - $0)
                : $0 + notes[interval.lowerBound].time
            }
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
                if let position, active,
                   (reflected
                    ? (position <= note.time && (i == interval.lowerBound || position > notes[i - 1].time))
                    : (position >= note.time && (i == interval.upperBound || position < notes[i + 1].time))) {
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

/// Clear hit surface over the Metal art, below the transport and voice controls.
struct FieldTouchArea: View {
    let session: StarPerformance
    let close: () -> Void
    @GestureState private var down = false

    var body: some View {
        GeometryReader { geo in
            Color.clear.contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .updating($down) { _, down, _ in down = true }
                    .onChanged { value in session.traceField(value.location, in: geo.size) }
                    .onEnded { value in
                        session.traceField(value.location, in: geo.size)
                        if session.endFieldTouch() { close() }
                    })
        }
        .onChange(of: down) { _, active in if !active { session.cancelFieldTouch() } }
        .onDisappear { session.cancelFieldTouch() }
        .accessibilityHidden(true)
    }
}
