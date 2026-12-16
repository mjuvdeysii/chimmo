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
    @GestureState private var drag: Double?

    var body: some View {
        let total = max(1, clock.totalDuration)
        let elapsed = min(total, drag ?? clock.elapsedSeconds)
        let ticks = attacks.isEmpty ? Self.density(song) : attacks
        let touchRadius = drag == nil ? 3.45 : 5.25
        GeometryReader { geo in
            let inset = 6.0
            let width = max(1, geo.size.width - 2 * inset)
            let position = width * max(0, elapsed / total)
            ZStack(alignment: .bottom) {
                Canvas { context, size in
                    context.translateBy(x: inset, y: 0)
                    let mid = size.height * 0.38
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
                HStack(spacing: 2) {
                    Text(concertTime(elapsed))
                    Spacer(minLength: 0)
                    Text(concertTime(total))
                }
                .font(.system(size: 11, weight: .medium, design: .rounded).monospacedDigit())
                .foregroundStyle(.white.opacity(drag == nil ? 0.8 : 1))
                .padding(.horizontal, 2)
                .padding(.bottom, 2)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .updating($drag) { value, preview, _ in
                    guard abs(value.translation.height) <= 44 else { preview = nil; return }
                    preview = total * min(1, max(0, (value.location.x - inset) / width))
                }
                .onEnded { value in
                    guard abs(value.translation.height) <= 44 else { return }
                    seek(total * min(1, max(0, (value.location.x - inset) / width)))
                })
        }
        .frame(height: 44)
        .id(song.id)
        .onChange(of: song.id, initial: true) { _, _ in attacks = Self.density(song) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "wind_progress", defaultValue: "曲目进度"))
        .accessibilityValue("\(concertTime(elapsed)) / \(concertTime(total))")
        .accessibilityHint(String(localized: "listen_scrub_hint", defaultValue: "上下轻扫，每次调整十秒"))
        .accessibilityAdjustableAction { direction in
            seek(min(total, max(0, elapsed + (direction == .increment ? 10 : -10))))
        }
    }
}

/// The same thumb positions lead playback and the five-voice ensemble.
/// The score alone observes the playhead. Ambient listening has no clock.
struct WindTransport: View {
    @ObservedObject var vm: ResonanceViewModel
    let wide: Bool
    let browse: () -> Void
    let collect: () -> Void
    var mixSounds: (() -> Void)? = nil
    private var mint: Color { Color(red: 0.7, green: 0.94, blue: 0.87) }
    private var library: String { String(localized: "tab_library", defaultValue: "曲库") }

    private var heading: some View {
        let music = vm.isMusicLayerActive
        let doc = vm.activeTrackDocument
        let field = String(localized: "sky_weather", defaultValue: "自然声与调音")
        return Button(action: music ? browse : (mixSounds ?? browse)) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(music ? doc.composerBadgeLabel : field)
                        .font(.system(size: 12, weight: .medium, design: .serif))
                    Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
                }.foregroundStyle(mint)
                Text(music ? doc.shortDisplayTitle : vm.activeMasterTitle)
                    .font(.system(size: 18, weight: .medium, design: .serif))
            }
            .lineLimit(1).minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .accessibilityHint(music || mixSounds == nil ? library : field)
    }

    private var track: some View {
        HStack(spacing: 12) {
            heading
                .accessibilityAction(named: String(localized: "wind_keep", defaultValue: "截取乐句"), collect)
            WindProgress(clock: vm.playbackClock, song: vm.activeTrackDocument, seek: vm.seekCurrentTrack)
                .frame(minWidth: 120, maxWidth: .infinity)
        }
    }

    private var play: some View {
        FieldPlayButton(playing: vm.isAnyAudioPlaying,
                        title: vm.isAnyAudioPlaying
                        ? String(localized: "action_pause_sound", defaultValue: "暂停播放")
                        : String(localized: "action_play_sound", defaultValue: "开始播放"),
                        action: vm.togglePrimaryPlayback)
    }

    private var controls: some View {
        HStack(spacing: 0) {
            SkyButton(vm.playMode.iconName, vm.playMode.title, action: vm.cyclePlayMode)
                .foregroundStyle(vm.playMode == .repeatAll ? .white.opacity(0.79) : mint)
                .accessibilityHint(String(localized: "listen_mode_hint", defaultValue: "切换列表循环、单曲循环和随机播放"))
            Spacer(minLength: 0)
            SkyButton("backward.fill", String(localized: "action_prev_track", defaultValue: "上一首"), action: vm.playPreviousTrack)
                .accessibilityHint(String(localized: "listen_previous_hint", defaultValue: "已播放超过四秒时，先回到曲首"))
            Spacer(minLength: 0)
            play
            Spacer(minLength: 0)
            SkyButton("forward.fill", String(localized: "action_next_track", defaultValue: "下一首")) { vm.playNextTrack() }
            Spacer(minLength: 0)
            TrackHeart(vm: vm)
        }
        .frame(minWidth: 232, maxWidth: wide ? 275 : 350)
    }

    var body: some View {
        Group {
            if !vm.isMusicLayerActive {
                HStack(spacing: 8) {
                    heading
                    play
                    HStack {
                        Spacer(minLength: 0)
                        Button(action: browse) {
                            Label(library, systemImage: "music.note.list")
                                .font(.system(size: 14, weight: .medium, design: .serif))
                                .foregroundStyle(mint)
                                .lineLimit(1).minimumScaleFactor(0.75)
                                .frame(minWidth: 44, minHeight: 44)
                        }
                    }.frame(maxWidth: .infinity)
                }
                .frame(maxWidth: 408)
            } else if wide {
                HStack(spacing: 14) {
                    track
                    controls
                }
            } else {
                VStack(spacing: 0) {
                    track
                    controls
                }
            }
        }
        .buttonStyle(FieldPressStyle())
        .frame(maxWidth: wide ? 730 : 408)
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
    @State private var feedback: String?
    private var stem: Int {
        get { session.fieldStem }
        nonmutating set { session.fieldStem = newValue }
    }
    private var mint: Color { Color(red: 0.64, green: 0.945, blue: 0.868) }

    private var honey: Color { Color(red: 1, green: 0.83, blue: 0.53) }
    private var selected: FieldVoice? { FieldVoice(rawValue: stem - 3) }

    private func choose(_ scene: FieldBookmark) {
        session.silencedField = nil
        vm.playField(scene)
        stem = vm.fieldMix.active.max { vm.fieldMix[$0] < vm.fieldMix[$1] }.map { $0.rawValue + 3 } ?? 1
    }

    private var ambient: Bool { vm.fieldMix.audible || vm.noiseLevel > 0.02 }

    private var scenes: some View {
        Menu {
            if ambient {
                Button {
                    session.silencedField = FieldBookmark(vm.fieldMix, weather: vm.washKind,
                                                          level: vm.noiseLevel, map: vm.fieldMap)
                    vm.clearField()
                    stem = 1
                    feedback = String(localized: "listen_cleared", defaultValue: "自然声已关闭，可在「声景」中恢复")
                } label: {
                    Label(String(localized: "field_clear", defaultValue: "关掉全部自然声"), systemImage: "speaker.slash")
                }
                Divider()
            } else if let silenced = session.silencedField {
                Button { choose(silenced) } label: {
                    Label(String(localized: "listen_restore", defaultValue: "恢复刚才的自然声"), systemImage: "arrow.uturn.backward")
                }
                Divider()
            }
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
            Button {
                vm.rememberField()
                feedback = String(localized: "listen_mix_saved", defaultValue: "已存为「我的声景」")
            } label: {
                Label(String(localized: "field_save", defaultValue: "把当前组合存为我的声景"), systemImage: "bookmark")
            }.disabled(!ambient)
            if vm.fieldMix.audible {
                Button {
                    feedback = vm.keepField(session.imprint, night: session.night)
                        ? String(localized: "field_saved", defaultValue: "已收进留影册")
                        : String(localized: "listen_mix_failed", defaultValue: "未能保存，请重新选择自然声")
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
            Button(action: presets) {
                Label(String(localized: "sky_breeze", defaultValue: "风候"), systemImage: "wind")
            }
        } label: {
            HStack(spacing: 4) {
                Text(String(localized: "field_palette", defaultValue: "声景"))
                    .font(.system(size: 14, weight: .medium, design: .serif))
                    .lineLimit(1).minimumScaleFactor(0.72)
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
            }.frame(width: 56, height: 44)
        }
    }

    private func select(_ sound: FieldSound, solo: Bool = false) {
        if let voice = vm.chooseField(sound, solo: solo) {
            stem = 3 + voice.rawValue
        } else {
            feedback = String(localized: "field_full", defaultValue: "已叠加六种声音，轻点关闭一种，或长按独听")
        }
    }

    private func sounds(_ sounds: [FieldSound]) -> some View {
        HStack(spacing: 0) {
            ForEach(sounds) { sound in
                let lane = vm.fieldMix.lane(sound)
                let level = lane.map { vm.fieldMix[$0] } ?? 0
                let on = level > 0.02 && vm.isResonancePlaying
                let full = lane == nil && vm.fieldMix.active.count == 6
                Button {
                    select(sound)
                } label: {
                    VStack(spacing: 3) {
                        Text(sound.title)
                            .font(.system(size: 13, weight: on ? .semibold : .regular, design: .serif))
                            .lineLimit(1).minimumScaleFactor(0.66)
                        Capsule().fill(.white.opacity(0.19)).frame(width: 26, height: 2)
                            .overlay(alignment: .leading) {
                                Capsule().fill(honey).frame(width: max(2, 26 * level), height: 2)
                            }
                            .opacity(on ? (vm.isResonancePlaying ? 1 : 0.48) : 0)
                    }
                    .frame(minWidth: 44, maxWidth: .infinity, minHeight: 44)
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
                .accessibilityValue(on ? (vm.isResonancePlaying ? "" : String(localized: "nav_paused", defaultValue: "已暂停") + " ") + level.formatted(.percent.precision(.fractionLength(0)))
                                       : String(localized: "listen_off", defaultValue: "已关闭"))
                .accessibilityHint(full ? String(localized: "field_full", defaultValue: "已叠加六种声音，轻点关闭一种，或长按独听") : tapHint)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityAction(named: String(localized: "field_solo", defaultValue: "只听这一种")) { select(sound, solo: true) }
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
                    .frame(minWidth: 44, maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(on ? mint : .white.opacity(0.8))
                    .overlay(alignment: .bottom) {
                        if on { Capsule().fill(mint).frame(width: 17, height: 2) }
                    }
                    .shadow(color: on ? mint : .clear, radius: 7)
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
                .accessibilityHint(tapHint)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityAction(named: String(localized: "field_solo", defaultValue: "只听这一种")) {
                    stem = 1
                    vm.soloWeather(kind)
                }
            }
        }
    }

    private var gainControl: some View {
        // Ignore late slider callbacks after another finger chooses another
        // source. A newly assigned recording may reuse the same spatial lane.
        let target = stem
        let sound = selected.map(vm.fieldMix.sound)
        let weather = vm.washKind
        let gain = Binding<Double>(get: { level }, set: { value in
            guard session.weatherVisible, stem == target, selected.map(vm.fieldMix.sound) == sound,
                  target != 1 || vm.washKind == weather else { return }
            adjust(value)
        })
        return Slider(value: gain, in: 0...1)
            .id(sound.map { $0.rawValue + 3 } ?? target)
            .id(target == 1 ? weather : nil)
            .frame(minWidth: stem == 2 ? 54 : 76, minHeight: 44)
            .accessibilityLabel(stemName)
            .accessibilityValue(level.formatted(.percent.precision(.fractionLength(0))))
    }

    private var adjustment: some View {
        HStack(spacing: 3) {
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
                .frame(width: stem == 2 ? 60 : 72, height: 44, alignment: .leading)
            }
            Button(action: toggle) {
                Image(systemName: level > 0.02 ? "speaker.wave.2.fill" : "speaker.slash")
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(stemName + " · " + (level > 0.02
                ? String(localized: "listen_mute", defaultValue: "静音")
                : String(localized: "listen_unmute", defaultValue: "开启声音")))
            gainControl
            if stem == 2 {
                Button(action: vm.cycleWaveMood) {
                    Text(vm.selectedBand.shortActionLabel).lineLimit(1).minimumScaleFactor(0.64)
                        .frame(width: 44, height: 44)
                }
                Button(action: hum) { Image(systemName: "mic").frame(width: 44, height: 44) }
                    .accessibilityLabel(String(localized: "hum_sheet_title", defaultValue: "跟着轻哼调音高"))
            } else {
                scenes
            }
        }
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(mint)
    }

    private var hint: some View {
        Text(feedback ?? (session.paintingPath
                ? String(localized: "field_path_hint", defaultValue: "从微景起笔，画线往返，画圈环行")
                : pathHint))
            .font(.system(size: 11)).foregroundStyle(.white.opacity(0.76))
            .lineLimit(1).minimumScaleFactor(0.75)
    }

    var body: some View {
        let wild: [FieldSound] = [.owl, .cranes, .loon, .wolves, .ice, .springs]
        let meadow: [FieldSound] = [.birds, .insects, .frogs, .fire, .bells, .drops]
        VStack(spacing: 1) {
            if wide {
                hint
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        weather.frame(minWidth: 264)
                        adjustment
                    }
                    VStack(spacing: 0) { weather; adjustment }
                }
                ViewThatFits(in: .horizontal) {
                    sounds(wild + meadow)
                    VStack(spacing: 0) { sounds(wild); sounds(meadow) }
                }
            } else {
                weather
                sounds(wild)
                sounds(meadow)
                hint
                adjustment
            }
        }
        .buttonStyle(FieldPressStyle())
        .tint(selected == nil ? mint : honey)
        .frame(maxWidth: wide ? 744 : 402)
        .onAppear {
            stem = vm.fieldMix.active.max { vm.fieldMix[$0] < vm.fieldMix[$1] }.map { $0.rawValue + 3 } ?? 1
        }
        .task(id: feedback) {
            guard feedback != nil else { return }
            do { try await Task.sleep(for: .seconds(2.5)) } catch { return }
            feedback = nil
        }
        // Reopening this panel after visiting presets must also notice
        // a new soundscape that started while the mixer was absent.
        .onChange(of: ambient && vm.isResonancePlaying, initial: true) { _, active in
            if active {
                session.silencedField = nil
                feedback = nil
            }
        }
    }

    private var tapHint: String {
        String(localized: "listen_tap_solo", defaultValue: "轻点开关，长按独听 · 下方调节选中声源的音量")
    }

    private var pathHint: String {
        guard vm.isResonancePlaying, vm.fieldMix.audible else { return tapHint }
        if vm.fieldMix.active.count == 6 {
            return String(localized: "field_full", defaultValue: "已叠加六种声音，轻点关闭一种，或长按独听")
        }
        if vm.fieldMix.active.contains(where: { vm.fieldMap[$0].travels }) {
            return String(localized: "field_beads", defaultValue: "点亮路上的珠子，经过时会响，再点熄灭")
        }
        return String(localized: "listen_move_solo", defaultValue: "长按名称独听 · 拖动声纹移位，向上推远")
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

    @GestureState private var preview: ClosedRange<Int>?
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
                        Image(systemName: "arrow.uturn.backward").frame(width: 44, height: 44)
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
                Button(action: session.returnToSong) { Image(systemName: "xmark").frame(width: 44, height: 44) }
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
                    // Trimming is local until lift. Interrupted strokes leave
                    // the previous selection and its audition intact.
                    .gesture(DragGesture(minimumDistance: 3)
                        .updating($preview) { drag, range, _ in
                            range = selection(for: drag, width: geometry.size.width)
                        }
                        .onEnded { drag in
                            guard let range = selection(for: drag, width: geometry.size.width) else { return }
                            select(range)
                        })
                    .id(geometry.size.width)
                    .accessibilityRepresentation {
                        HStack { boundary(first: true); boundary(first: false) }
                    }
                    .disabled(session.answering)
                }
                .frame(height: 44)
            }
        }
        .frame(maxWidth: wide ? 752 : 412)
        .buttonStyle(FieldPressStyle())
    }

    private func selection(for drag: DragGesture.Value, width: CGFloat) -> ClosedRange<Int>? {
        guard width > 16, abs(drag.translation.height) <= 44,
              !session.answering, session.original == source else { return nil }
        let a = nearest(drag.startLocation.x, width: width)
        let b = nearest(drag.location.x, width: width)
        return min(a, b)...max(a, b)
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
        let interval = preview ?? selected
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
    @State private var travelled = false

    var body: some View {
        GeometryReader { geo in
            Color.clear.contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .updating($down) { _, down, _ in down = true }
                    .onChanged { value in
                        if !travelled && hypot(value.translation.width, value.translation.height) > 10 {
                            travelled = true
                        }
                        session.traceField(value.location, in: geo.size)
                    }
                    .onEnded { value in
                        let tap = !travelled && hypot(value.translation.width, value.translation.height) <= 10
                        travelled = false
                        session.traceField(value.location, in: geo.size)
                        if session.endFieldTouch(), tap { close() }
                    })
        }
        .onChange(of: down) { _, active in
            if !active {
                travelled = false
                session.cancelFieldTouch()
            }
        }
        .onDisappear { session.cancelFieldTouch() }
        .accessibilityHidden(true)
    }
}
