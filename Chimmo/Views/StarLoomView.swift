import AVFoundation
import Combine
import SwiftUI

extension StarMovement {
    var title: String {
        switch self {
        case .jade: return String(localized: "loom_jade", defaultValue: "青瓷夜航")
        case .apricot: return String(localized: "loom_apricot", defaultValue: "杏色慢车")
        case .iris: return String(localized: "loom_iris", defaultValue: "鸢尾初雪")
        }
    }
}

extension StarMovement {
    var worldName: String {
        switch self {
        case .jade: return String(localized: "stage_atlas", defaultValue: "天穹星盘")
        case .apricot: return String(localized: "stage_rail", defaultValue: "云上铁道")
        case .iris: return String(localized: "stage_reef", defaultValue: "玻璃潮汐")
        }
    }

    var symbol: String {
        switch self {
        case .jade: return "moon.stars"
        case .apricot: return "tram"
        case .iris: return "water.waves"
        }
    }

    var instructions: String {
        switch self {
        case .jade:
            return String(localized: "stage_map_guide", defaultValue: "试着从金环里的星出发。沿银线点按或滑向下一颗星，可以经过同一颗星多次，每条线只能走一次。\n\n点播放能看示范。金线走进死路时，撤销一步，或点灯泡帮你回到岔路。长线让音符多停留一会儿，重逢的星会带来低音。")
        case .apricot:
            return String(localized: "stage_rail_guide", defaultValue: "点浅色转盘，铁轨会顺时针转九十度。绿色车站固定不动。让列车途经所有车站，驶抵钟楼。\n\n金色轨道是已经接通的路。点播放试车，红灯亮起的地方就是断点。每块轨道有自己的音高。")
        case .iris:
            return String(localized: "stage_reef_guide", defaultValue: "点空处添一朵水母，最多八朵。上下拖动调音高，左右拖动改变每轮的拍数。轻点已有的水母，入拍就晚四分之一拍。拖至左右边缘再松手可以移除。\n\n点播放后边听边改。每轮十二秒。点左上角星弦可以切换三片海，或把走完的星图和铁道种进这一片海。")
        }
    }
}

private struct StarFilm: Identifiable {
    let url: URL
    var id: URL { url }
}

private struct StarShare: UIViewControllerRepresentable {
    let film: StarFilm

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [film.url], applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

struct StarLoomView: View {
    let engine: StarRenderer
    @ObservedObject var vm: ResonanceViewModel
    @ObservedObject var session: StarPerformance
    let night: Bool
    let listen: () -> Void
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.dynamicTypeSize) private var type
    @State private var sharing: StarFilm?
    @State private var finished: URL?
    @State private var export: Task<Void, Never>?
    @State private var request: UUID?
    @State private var fraction: Double = 0
    @State private var failed = false
    @State private var help = false
    @GestureState private var tracing = false
    @State private var suppressUntilLift = false

    @State private var library = false
    @State private var inviting = true
    private var live: Bool {
        phase == .active && export == nil && sharing == nil && !help
    }

    private var overture: String { String(localized: "wind_title", defaultValue: "风的乐谱") }
    private var lift: String { String(localized: "wind_keep", defaultValue: "摘下这句") }
    private var pearl: Color { Color(red: 1, green: 0.958, blue: 0.833) }
    private var title: String { String(localized: "loom_title", defaultValue: "星弦") }

    var body: some View {
        ZStack {
            canvas.ignoresSafeArea()
            GeometryReader { geometry in
                let wide = geometry.size.width > geometry.size.height
                VStack(spacing: 0) {
                    header
                    Spacer(minLength: 0)
                    if session.weatherVisible && export == nil {
                        WindWeather(vm: vm, wide: wide)
                            .shadow(color: .black.opacity(0.6), radius: 5, y: 1)
                    } else if session.meadow && export == nil {
                        meadowDeck(wide: wide, compact: geometry.size.height < 665)
                    } else if wide {
                        HStack(spacing: 10) {
                            caption
                            Spacer(minLength: 10)
                            tools
                        }
                    } else {
                        VStack(spacing: geometry.size.height > 650 ? 14 : 4) {
                            caption
                            tools
                        }
                    }
                }
                .opacity(session.unframed ? 0 : 1)
                .allowsHitTesting(!tracing && !help && !session.unframed)
                .animation(still ? nil : .easeInOut(duration: 0.45), value: session.unframed)
                .animation(still ? nil : .easeInOut(duration: 0.23), value: session.weatherVisible)
                .animation(still ? nil : .easeInOut(duration: 0.23), value: library)
                .animation(still ? nil : .easeInOut(duration: 0.23), value: session.pinned != nil)
                .animation(still ? nil : .easeInOut(duration: 0.32), value: session.meadow)
                .padding(.horizontal, wide ? 18 : 22)
                .padding(.top, 4)
                .padding(.bottom, wide ? 0 : 6)
                .frame(maxWidth: .infinity)
            }
            .accessibilityHidden(help || session.unframed)
            if help { instructions.transition(.opacity) }
        }
        .animation(still ? nil : .easeInOut(duration: 0.24), value: help)
        .foregroundStyle(pearl)
        .background(Color.black.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .onChange(of: night, initial: true) { _, value in
            session.night = value
            session.surface?.setNeedsDisplay()
        }
        .onChange(of: session.weatherVisible) { _, open in if open { library = false } }
        .onChange(of: session.meadow) { _, _ in library = false }
        .sheet(item: $sharing, onDismiss: discardFile) { StarShare(film: $0) }
        .onChange(of: tracing) { _, active in
            if active { library = false }
            else {
                suppressUntilLift = false
                session.finishStroke(answer: false)
            }
        }
        .onChange(of: phase) { _, next in
            if next != .active { interrupt() }
            if next == .background {
                cancelExport()
            }
        }
        .onReceive(interruptions.receive(on: DispatchQueue.main)) { _ in interrupt() }
        .onDisappear {
            session.stop()
            cancelExport()
            if sharing == nil { discardFile() }
        }
    }

    private var interruptions: AnyPublisher<Notification, Never> {
        let center = NotificationCenter.default
        let changes = center.publisher(for: AVAudioSession.routeChangeNotification).filter { notification in
            let code = (notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? NSNumber)?.uintValue
            return code == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue
        }
        let resets = center.publisher(for: AVAudioSession.mediaServicesWereResetNotification)
        if #available(iOS 27.0, *) {
            let inactive = center.publisher(for: AVAudioSession.didBecomeInactiveNotification).filter { notification in
                let context = notification.userInfo?[AVAudioSession.deactivationContextKey] as? AVAudioSession.DeactivationContext
                return context?.source != .app
            }
            return changes.merge(with: inactive, resets).eraseToAnyPublisher()
        } else {
            return changes.merge(with: center.publisher(for: AVAudioSession.interruptionNotification), resets)
                .eraseToAnyPublisher()
        }
    }

    private func interrupt() {
        // A finger still on the glass when headphones disconnect cannot start the speaker.
        suppressUntilLift = tracing
        session.stop()
    }

    private var canvas: some View {
        GeometryReader { geo in
            StarSurface(engine: engine, performance: session, active: live, reduceMotion: still)
                .overlay {
                    if still && live && session.meadow {
                        Color.clear.allowsHitTesting(false)
                            .onReceive(vm.playbackClock.$elapsedSeconds.receive(on: DispatchQueue.main)) { _ in
                                session.refreshStillScore()
                            }
                    }
                }
                .overlay(alignment: .bottom) {
                    LinearGradient(colors: [.clear, Color.black.opacity(0.35), Color.black.opacity(0.28)],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: min(geo.size.height * 0.28, 204))
                        .opacity(session.unframed ? 0 : 1)
                        .animation(still ? nil : .easeInOut(duration: 0.45), value: session.unframed)
                        .allowsHitTesting(false)
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .updating($tracing) { _, state, _ in state = true }
                    .onChanged { value in
                        guard live && !suppressUntilLift else { return }
                        if failed { failed = false }
                        session.trace(value.location, in: geo.size)
                    }
                    .onEnded { _ in session.finishStroke() })
                .accessibilityHidden(help)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(displayTitle)
                .accessibilityValue(accessibleTarget)
                .accessibilityHint(session.sketching
                    ? String(localized: "loom_access", defaultValue: "上下轻扫选音，轻点两下落下一颗星。")
                    : String(localized: "stage_access", defaultValue: "上下轻扫选位置，轻点两下操作。"))
                .accessibilityAdjustableAction { direction in
                    let last = max(0, session.targets.count - 1)
                    session.register = min(last, max(0, session.register + (direction == .increment ? 1 : -1)))
                }
                .accessibilityAction { if live { session.placeAccessibleStar() } }
                .accessibilityActions {
                    if live && session.meadow {
                        ForEach(StarMovement.allCases, id: \.rawValue) { world in
                            Button(world.worldName) { session.visit(world) }
                        }
                        Button(String(localized: "pass_mie", defaultValue: "咩，找回手绘")) { session.recall() }
                        Button(String(localized: "pass_mou", defaultValue: "哞，倒着演奏")) { session.turnAround() }
                        Button(lift, action: collect)
                        Button(String(localized: "pass_frame", defaultValue: "隐藏或显示控件")) { session.toggleFrame() }
                    }
                }
        }
    }

    private var accessibleTarget: String {
        if session.sketching {
            return String(format: String(localized: "loom_step", defaultValue: "第 %d 音"), session.register + 1)
        }
        let options = session.targets
        if session.solved || options.isEmpty { return status }
        let i = min(session.register, options.count - 1)
        let p = options[i]
        return String(format: String(localized: "stage_target", defaultValue: "位置 %d，共 %d 个，横向 %d%%，纵向 %d%%"),
                      i + 1, options.count, Int(p.x * 100), Int(p.y * 100))
    }

    private var displayTitle: String {
        if session.meadow { return overture }
        return session.sketching ? session.sky.title : session.sky.worldName
    }
    private var sketchName: String { String(localized: "stage_sketch", defaultValue: "自由手绘") }
    private var plant: String { String(localized: "stage_plant", defaultValue: "种进海里") }
    private var info: String { String(localized: "stage_info", defaultValue: "怎么玩") }
    private var accent: Color {
        if session.meadow { return Color(red: 0.66, green: 0.928, blue: 0.854) }
        switch session.sky {
        case .jade: return Color(red: 1, green: 0.829, blue: 0.543)
        case .apricot: return Color(red: 1, green: 0.714, blue: 0.54)
        case .iris: return Color(red: 0.567, green: 0.954, blue: 0.958)
        }
    }

    private var instructions: some View {
        ZStack {
            Color.black.opacity(0.74).ignoresSafeArea()
                .onTapGesture { help = false }
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 19) {
                    HStack {
                        Text(displayTitle).font(.system(.title, design: .serif))
                        Spacer()
                        Button { help = false } label: { Image(systemName: "xmark").frame(width: 44, height: 44) }
                            .accessibilityLabel(String(localized: "stage_close", defaultValue: "关闭"))
                    }
                    if session.meadow {
                        Text(String(localized: "pass_guide", defaultValue: "一只风筝就是一个音。沿线滑过几只，或从空白的天空起笔。拖到星盘、火车或水母上松手，旋律就跟你走。也可以直接点它们，继续上次的旅程。"))
                        Text(String(localized: "pass_duo", defaultValue: "点咩听以前的手绘，点哞让旋律倒着走。再点哞，旋律就回来了。点风车选天气，也可以从风车横划，松手让天气落下来。轻点湖面藏起或唤回控件，横划湖面推移天光。"))
                        Text(String(localized: "pass_cut", defaultValue: "点曲名换曲，点剪刀留下眼前这一句。在小谱上横滑选音，点草里的小景送出选段。左上角可以回到完整播放器。"))
                    } else {
                        Text(session.sketching
                            ? String(localized: "stage_sketch_guide", defaultValue: "在天空中画一段旋律，越高音越高。松手时，最后几颗星会倒着回应。在空白的天空点播放，可以听这一幕的序曲。三片天空各自保存你的手绘。")
                            : session.sky.instructions)
                        if !session.inGarden && !session.sketching {
                            Text(String(localized: "stage_reward", defaultValue: "完成后，点「种进海里」，把这段旋律变成会发光的水母。")).foregroundStyle(accent)
                        }
                    }
                }
                .font(.body).lineSpacing(6)
                .frame(maxWidth: 464)
                .padding(.horizontal, 28)
                .padding(.vertical, 22)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: 460)
        }
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { help = false }
    }

    private var indexMenu: some View {
        Menu {
            if !session.meadow {
                Button { session.showMeadow() } label: { Label(overture, systemImage: "sun.horizon") }
            }
            ForEach(StarMovement.allCases, id: \.rawValue) { world in
                Button {
                    failed = false
                    if session.meadow { session.visit(world) }
                    else { session.show(world) }
                } label: { Label(world.worldName, systemImage: world.symbol) }
            }
            Divider()
            Button(action: collect) { Label(lift, systemImage: "scissors") }
            if let last = session.improvisation {
                Button { session.hold(last, play: true) } label: {
                    Label(String(localized: "wind_take", defaultValue: "刚才的即兴"), systemImage: "scribble")
                }
            }
            if session.cut != nil {
                Button {
                    session.restoreOriginalScore()
                } label: {
                    Label(String(localized: "wind_original", defaultValue: "恢复原调"), systemImage: "tuningfork")
                }
            }
            if !session.sketching && !session.meadow {
                Menu(String(localized: "stage_index", defaultValue: "选页")) {
                    ForEach(1...session.journal.unlocked(session.sky), id: \.self) { n in
                        Button {
                            failed = false
                            session.show(session.sky, page: n)
                        } label: {
                            let name = "\(session.sky.worldName)  \(String(format: "%02d", n))"
                            if n == session.page { Label(name, systemImage: "checkmark") }
                            else { Text(name) }
                        }
                    }
                }
            }
            if session.inGarden {
                Menu(plant) {
                    ForEach([StarMovement.jade, .apricot], id: \.rawValue) { world in
                        Section(world.worldName) {
                            ForEach(1...session.journal.unlocked(world), id: \.self) { n in
                                let take = session.journal.take(world, page: n)
                                Button {
                                    if let take { session.transplant(take) }
                                } label: {
                                    Label("\(world.worldName)  \(String(format: "%02d", n))",
                                          systemImage: take == nil ? "lock" : "waveform")
                                }
                                .disabled(take == nil)
                            }
                        }
                    }
                }
            }
            Menu(sketchName) {
                ForEach(StarMovement.allCases, id: \.rawValue) { sky in
                    Button(sky.title) {
                        failed = false
                        session.show(sky, sketch: true)
                    }
                }
            }
            Divider()
            if !session.meadow {
                Button { session.stop(); help = true } label: {
                    Label(info, systemImage: "questionmark.circle")
                }
            }
            Button(action: vm.cyclePlayMode) {
                Label(vm.playMode.title, systemImage: vm.playMode.iconName)
            }
            Button {
                session.stop()
                listen()
            } label: {
                Label(String(localized: "pass_player", defaultValue: "完整播放器"), systemImage: "headphones")
            }
        } label: {
            HStack(spacing: 8) {
                TidestoneBrandCrestView(isNight: true, size: 24)
                Text(session.meadow ? String(localized: "ts_brand_short", defaultValue: "咩哞") : title)
                    .font(.system(size: 21, weight: .medium, design: .serif))
                    .tracking(1.6)
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .bold))
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .disabled(!live)
    }

    private var header: some View {
        HStack(spacing: 4) {
            if !session.meadow {
                Button {
                    failed = false
                    session.showMeadow()
                } label: {
                    Image(systemName: "chevron.left").frame(width: 40, height: 44)
                }
                .accessibilityLabel(overture)
                .disabled(!live)
            }
            indexMenu
            Spacer(minLength: 0)
            if session.meadow && session.pinned == nil && !session.weatherVisible && !library {
                Button(action: vm.toggleCurrentTrackFavorite) {
                    Image(systemName: vm.isCurrentTrackFavorite ? "heart.fill" : "heart")
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(String(localized: "wind_favorite", defaultValue: "收藏或取消收藏当前乐曲"))
            }
            if !session.meadow || session.pinned != nil || session.weatherVisible || library {
                Button(action: vm.togglePrimaryPlayback) {
                    Image(systemName: vm.isAnyAudioPlaying ? "pause.fill" : "music.note")
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(vm.isAnyAudioPlaying
                    ? String(localized: "loom_pause_music", defaultValue: "暂停背景播放")
                    : String(localized: "action_play_sound", defaultValue: "开始播放"))
            }
            Button {
                library = false
                session.toggleWeather()
            } label: {
                let on = vm.isWeatherWashActivelyPlaying(vm.washKind)
                Image(systemName: session.weatherVisible ? "xmark" : on ? vm.washKind.iconName : "cloud.sun")
                    .foregroundStyle(on || session.weatherVisible ? accent : pearl)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(session.weatherVisible ? String(localized: "stage_close", defaultValue: "关闭")
                                : String(localized: "wind_layers", defaultValue: "声景与定时"))
            .disabled(!live)
            if session.meadow {
                Button {
                    session.stop()
                    help = true
                } label: { Image(systemName: "questionmark.circle").frame(width: 40, height: 44) }
                .accessibilityLabel(info)
                .disabled(!live)
            }
        }
        .font(.system(size: 17, weight: .medium))
        .lineLimit(1)
        .minimumScaleFactor(0.72)
        .buttonStyle(.plain)
        .shadow(color: .black.opacity(0.52), radius: 4, y: 1)
    }

    private func collect() {
        failed = false
        library = false
        if session.sketching, let drawing = session.drawing(session.sky) {
            session.hold(drawing)
        } else if let clip = session.cut ?? session.currentClipping() {
            session.hold(clip)
        }
    }

    private var invitation: String {
        if failed || session.blocked { return status }
        if let breeze = session.turningWind { return breeze.title }
        if let world = session.hovered {
            return String(format: String(localized: "pass_drop", defaultValue: "松手送往%@"), world.worldName)
        }
        if session.pinned != nil {
            return String(localized: "pass_choose", defaultValue: "横滑选音，轻点草里的星盘、火车或水母")
        }
        return String(localized: "pass_hint", defaultValue: "在天空画一笔，拖给草丛里的小火车")
    }

    @ViewBuilder private func meadowDeck(wide: Bool, compact: Bool) -> some View {
        VStack(spacing: compact ? 0 : 5) {
            if library {
                WindLibrary(vm: vm, wide: wide) { library = false }
            } else if let source = session.original, let clip = session.pinned {
                WindEdit(session: session, source: source, clip: clip, wide: wide) {
                    session.stop()
                    render(.meadow(clip.kiteScore), phrase: nil)
                }
            } else {
                WindTransport(vm: vm, wide: wide, browse: { library = true }, collect: collect)
            }
            if !wide && !library {
                Text(invitation)
                    .font(.system(size: compact ? 11 : 12, weight: .regular))
                    .tracking(0.5)
                    .foregroundStyle(session.hovered == nil ? pearl.opacity(0.82) : accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .opacity(inviting || session.hovered != nil || session.turningWind != nil || failed || session.blocked ? 1 : 0)
                    .animation(still ? nil : .easeOut(duration: 0.65), value: inviting)
                    .allowsHitTesting(false)
                    .task(id: session.pinned != nil) {
                        inviting = true
                        do { try await Task.sleep(for: .seconds(8)) } catch { return }
                        inviting = false
                    }
            }
        }
        .shadow(color: .black.opacity(0.52), radius: 4, y: 1)
    }


    private var status: String {
        if failed { return String(localized: "loom_failed", defaultValue: "短片未完成，轻点分享再试") }
        if export != nil { return String(localized: "loom_rendering", defaultValue: "正在制作有声短片") }
        if session.blocked { return String(localized: "loom_blocked", defaultValue: "声音已中断，轻点播放重试") }
        if session.sketching {
            if session.score.isFull { return String(localized: "loom_full", defaultValue: "这一页已满，可撤销或换一片天") }
            if session.isEmpty { return String(localized: "loom_invite", defaultValue: "划过星空，画一段旋律") }
            return String(format: String(localized: "loom_count", defaultValue: "%d 颗星 · 已留在这片天"), session.score.notes.count)
        }
        if session.solved { return String(localized: "stage_solved", defaultValue: "演奏完成") }
        switch session.sky {
        case .jade:
            if session.preview { return String(localized: "stage_follow", defaultValue: "示范中 · 轻点任意星，换你来走") }
            if session.atlas.suggestion == nil {
                return String(localized: "stage_trapped", defaultValue: "这条路走不完，撤一步再试")
            }
            if session.rejected { return String(localized: "stage_missed", defaultValue: "从金环出发，只走相邻的银线") }
            if session.isEmpty { return String(localized: "stage_start", defaultValue: "从金环出发，每条银线只走一次") }
            return String(format: String(localized: "stage_left", defaultValue: "还剩 %d 条银线 · 星可以重复经过"), session.atlas.remaining.count)
        case .apricot:
            if session.rejected { return String(localized: "stage_locked", defaultValue: "点浅色转盘转轨，绿色车站固定") }
            if session.isEmpty { return String(localized: "stage_rotate", defaultValue: "点浅色转盘，让列车经过所有绿站") }
            return String(format: String(localized: "stage_station", defaultValue: "已接通 %d / %d 站 · 转轨 %d 次"),
                          session.rail.connectedCount, session.rail.stationCount, session.rail.moves)
        case .iris:
            if session.reef.removing { return String(localized: "stage_remove", defaultValue: "松手移除 · 向内拖回保留") }
            if let beats = session.reef.beats, let phase = session.reef.phaseIndex {
                return String(format: String(localized: "stage_beat", defaultValue: "每轮 %d 拍 · 延后 %d/4 拍 · 拖到边缘移除"), beats, phase)
            }
            if session.playing { return String(localized: "stage_live", defaultValue: "上下调音，左右变速，轻点错拍") }
            if session.reef.isFull { return String(localized: "stage_full", defaultValue: "八声部已齐 · 拖到边缘即可移除") }
            return String(localized: "stage_bloom", defaultValue: "点空处添水母，边播放边拖动编曲")
        }
    }

    private var folio: String {
        if session.meadow { return vm.activeTrackDocument.shortDisplayTitle }
        if let clip = session.cut { return "\(session.page)   ·   \(clip.title)" }
        let numeral = ["I", "II", "III"][session.sky.rawValue]
        if session.sketching { return "\(sketchName)   ·   \(numeral)" }
        let page = String(format: "%02d / %02d", session.page, session.journal.limit(session.sky))
        return "\(numeral)   ·   \(page)"
    }

    private var caption: some View {
        VStack(spacing: 3) {
            HStack(spacing: 5) {
                skyArrow(-1)
                VStack(spacing: 3) {
                    Text(folio)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                        .font(.system(size: 11, weight: .semibold, design: .serif))
                        .monospacedDigit()
                        .tracking(1.4)
                        .foregroundStyle(accent)
                    Text(displayTitle)
                        .font(.system(size: 23, weight: .medium, design: .serif))
                        .tracking(1.8)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(minWidth: 135)
                        .contentTransition(.opacity)
                }
                skyArrow(1)
            }
            if session.solved && export == nil {
                if failed || session.blocked {
                    Text(status).font(.caption).lineLimit(1).minimumScaleFactor(0.7)
                }
                HStack(spacing: 22) {
                    Button {
                        session.transplant(session.composition)
                    } label: {
                        Label(plant, systemImage: "water.waves")
                    }
                    Button(action: session.nextStage) {
                        HStack(spacing: 5) {
                            Text(session.page == session.journal.limit(session.sky)
                                 ? String(localized: "stage_next_world", defaultValue: "下一幕")
                                 : String(localized: "stage_next", defaultValue: "下一关"))
                            Image(systemName: "arrow.right")
                        }
                    }
                    .foregroundStyle(accent)
                }
                .font(.system(size: 15, weight: .semibold))
                .frame(minHeight: 40)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            } else {
                Text(status)
                    .font(.system(size: type.isAccessibilitySize ? 17 : 14, weight: .medium))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.88))
                    .lineLimit(2)
                    .minimumScaleFactor(0.76)
                    .contentTransition(.opacity)
            }
        }
        .animation(still ? nil : .easeInOut(duration: 0.24), value: session.sky)
        .shadow(color: .black.opacity(0.87), radius: 3, y: 1)
    }

    private func skyArrow(_ delta: Int) -> some View {
        Button {
            failed = false
            session.stepSky(delta)
        } label: {
            Image(systemName: delta < 0 ? "chevron.left" : "chevron.right")
                .font(.system(size: 14, weight: .medium))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .disabled(!live)
        .accessibilityLabel(delta < 0 ? String(localized: "stage_prev", defaultValue: "上一幕")
                                       : String(localized: "stage_next_world", defaultValue: "下一幕"))
    }

    private var playTitle: String {
        if session.playing { return String(localized: "stage_stop", defaultValue: "停止") }
        if session.sky == .apricot && !session.sketching { return String(localized: "stage_train", defaultValue: "发车") }
        if session.isEmpty { return String(localized: "stage_demo", defaultValue: "示范") }
        return String(localized: "stage_play", defaultValue: "演奏")
    }

    @ViewBuilder private var tools: some View {
        if export != nil {
            HStack {
                ProgressView(value: fraction).tint(accent)
                Button(String(localized: "action_cancel", defaultValue: "取消"), action: cancelExport)
                    .frame(minWidth: 64, minHeight: 44)
            }
            .frame(maxWidth: 310, minHeight: 62)
        } else {
            HStack(spacing: 0) {
                tool("arrow.uturn.backward", String(localized: "stage_undo", defaultValue: "撤销"),
                     enabled: session.canUndo, action: session.undo)
                Spacer(minLength: 0)
                tool("arrow.counterclockwise", String(localized: "stage_reset", defaultValue: "重来"),
                     enabled: !session.isEmpty || session.preview, action: session.clear)
                Spacer(minLength: 0)
                Button(action: session.togglePlay) {
                    VStack(spacing: 4) {
                        ZStack {
                            Circle().fill(RadialGradient(colors: [.white, pearl, accent],
                                                        center: .topLeading, startRadius: 2, endRadius: 52))
                                .frame(width: 44, height: 44)
                                .shadow(color: accent.opacity(0.31), radius: 12)
                            Image(systemName: session.playing ? "stop.fill" : "play.fill")
                                .font(.system(size: 17, weight: .semibold))
                                .offset(x: session.playing ? 0 : 1.5)
                                .foregroundStyle(Color(red: 0.048, green: 0.124, blue: 0.179))
                        }
                    }
                    .frame(width: 60)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(playTitle)
                Spacer(minLength: 0)
                if session.inGarden || session.sketching {
                    tool(session.repeating ? "repeat.circle.fill" : "repeat",
                         String(localized: "stage_loop", defaultValue: "循环")) { session.repeating.toggle() }
                        .foregroundStyle(session.repeating ? accent : pearl)
                        .accessibilityAddTraits(session.repeating ? .isSelected : [])
                } else {
                    tool("lightbulb", String(localized: "stage_help", defaultValue: "帮一步"),
                         enabled: !session.solved, action: session.hint)
                }
                Spacer(minLength: 0)
                tool("square.and.arrow.up", String(localized: "stage_share", defaultValue: "短片"), action: makeFilm)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.74)
            .frame(maxWidth: 340)
        }
    }

    private func tool(_ icon: String, _ label: String, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: 19, weight: .medium))
                    .frame(height: 24)
            }
            .frame(width: 49, height: 58)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.34)
    }

    private func makeFilm() {
        guard export == nil else { return }
        session.stop()
        render(session.composition, phrase: session.variation)
    }

    private func render(_ piece: StarPiece, phrase: StarPhrase?) {
        guard export == nil else { return }
        let sky = session.atmosphere
        let id = UUID()
        request = id
        failed = false
        fraction = 0
        export = Task {
            defer { if request == id { export = nil; request = nil } }
            do {
                let url = try await engine.film(piece: piece, phrase: phrase, atmosphere: sky) { value in
                    Task { @MainActor in
                        if request == id && value > fraction + 0.01 { fraction = value }
                    }
                }
                if Task.isCancelled || request != id {
                    StarMovie.remove(url)
                    return
                }
                finished = url
                sharing = StarFilm(url: url)
            } catch {
                if !Task.isCancelled && request == id { failed = true }
            }
        }
    }

    private func cancelExport() {
        request = nil
        export?.cancel()
        export = nil
    }

    private func discardFile() {
        if let finished { StarMovie.remove(finished) }
        finished = nil
    }
}
