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
        case .jade: return String(localized: "stage_atlas", defaultValue: "星轨")
        case .apricot: return String(localized: "stage_rail", defaultValue: "行旅")
        case .iris: return String(localized: "stage_reef", defaultValue: "潮汐")
        }
    }

    var symbol: String {
        switch self {
        case .jade: return "moon.stars"
        case .apricot: return "tram"
        case .iris: return "water.waves"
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
    let engine: StarRenderer?
    @ObservedObject var vm: ResonanceViewModel
    @ObservedObject var session: StarPerformance
    let night: Bool
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.dynamicTypeSize) private var type
    @State private var sharing: StarFilm?
    @State private var finished: URL?
    @State private var export: Task<Void, Never>?
    @State private var request: UUID?
    @State private var fraction: Double = 0
    @State private var failed = false
    @State private var exportingAudio = false
    @State private var guide: FieldGuideTopic?
    @State private var helpRevision = 0
    @State private var lastReplay = 0
    private var help: Bool { guide != nil }

    private struct Reading: Equatable {
        let lesson: FieldLesson?
        let revision: Int
    }
    private var reading: Reading {
        Reading(lesson: live && !activeFeature && !desk && !hidden ? session.lesson : nil,
                revision: helpRevision)
    }
    @GestureState private var tracing = false
    @State private var suppressUntilLift = false

    private var feature: FieldPanel? { session.panel }
    @State private var album = false
    @GestureState private var exposure: Double?
    @State private var ambientTouch = 0
    @State private var hiding = false
    private var desk: Bool { vm.isTidestoneFullScreenPresented }
    private var hidden: Bool { desk ? hiding : (session.unframed || session.performing) }
    private var palette: ChimmoPalette { ChimmoPalette(isNight: night) }
    private var obscured: Bool { album || vm.isHumSheetPresented || vm.isNightLampPresented || vm.isCardSharePresented }
    private var activeFeature: Bool { feature != nil }
    private var live: Bool {
        phase == .active && export == nil && sharing == nil && !help && !obscured
    }

    private var overture: String { String(localized: "wind_title", defaultValue: "远汀") }
    private var lift: String { String(localized: "wind_keep", defaultValue: "截取乐句") }
    private var pearl: Color { Color(red: 1, green: 0.958, blue: 0.833) }

    var body: some View {
        ZStack {
            canvas.ignoresSafeArea()
                .opacity(desk ? exposure ?? vm.fullScreenLuminance : 1)
                .overlay(alignment: .top) {
                    if !hidden && !desk {
                        LinearGradient(colors: [.black.opacity(0.50), .black.opacity(0.27), .clear],
                                       startPoint: .top, endPoint: .bottom)
                            .frame(height: 154)
                            .allowsHitTesting(false)
                    }
                }
                .ignoresSafeArea()
            if session.meadow && !activeFeature && !desk && !hidden && export == nil {
                shoreDestinations
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            if desk {
                deskGlass.id(session.interactionEpoch).ignoresSafeArea()
            } else if activeFeature {
                GeometryReader { field in
                    let wide = field.size.width > field.size.height
                    let start: CGFloat = wide ? (session.weatherVisible ? 0.49 : 0.22) : (feature == .music ? 0.45 : 0.55)
                    let shadow = Color(red: 0.015, green: 0.041, blue: 0.068)
                    LinearGradient(stops: [
                        .init(color: .black.opacity(0.25), location: 0),
                        .init(color: .clear, location: start),
                        .init(color: shadow.opacity(wide ? 0.76 : 0.65), location: wide ? (session.weatherVisible ? 0.72 : 0.46) : 0.69),
                        .init(color: shadow.opacity(0.89), location: 0.95)
                    ], startPoint: .top, endPoint: .bottom)
                }
                    .ignoresSafeArea()
                    .onTapGesture { closeFeature() }
                    .accessibilityHidden(true)
                if session.weatherVisible && live {
                    FieldTouchArea(session: session, close: closeFeature)
                        .id(session.interactionEpoch).ignoresSafeArea()
                }
            }
            GeometryReader { geometry in
                let wide = geometry.size.width > geometry.size.height
                VStack(spacing: 0) {
                    if desk { deskHeader.padding(.horizontal, 18) }
                    else { header(width: geometry.size.width, wide: wide) }
                    Spacer(minLength: 0)
                    Group {
                        if !desk && activeFeature && export == nil {
                            instruments(wide: wide)
                                .buttonStyle(.plain)
                                .shadow(color: .black.opacity(0.6), radius: 5, y: 1)
                        } else if desk {
                            deskFooter
                        } else if session.meadow && export == nil {
                            meadowDeck(wide: wide, compact: geometry.size.height < 665)
                        } else if session.conducting && export != nil {
                            VStack {
                                Text(String(localized: "suite_printing", defaultValue: "正在写入立体声音频")).font(.caption)
                                tools
                            }
                        } else if let work = session.work, export == nil {
                            SuiteDeck(session: session, work: work, wide: wide,
                                      short: wide ? geometry.size.width < 640 : geometry.size.height < 665,
                                      guidance: status, failed: failed) { vm.isCardSharePresented = true }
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
                    // Keep search focus and results when the keyboard changes the safe area.
                    .id(feature == .music || feature == .wind ? 0 : session.interactionEpoch)
                    .padding(.horizontal, wide ? 16 : (geometry.size.width < 360 ? 10 : 18))
                }
                .opacity(hidden ? 0 : 1)
                .allowsHitTesting(!tracing && !help && !hidden)
                .animation(still ? nil : .easeInOut(duration: 0.45), value: hidden)
                .animation(still ? nil : .easeInOut(duration: 0.23), value: session.weatherVisible)
                .animation(still ? nil : .easeInOut(duration: 0.23), value: feature)
                .animation(still ? nil : .easeInOut(duration: 0.23), value: session.pinned != nil)
                .animation(still ? nil : .easeInOut(duration: 0.32), value: session.meadow)
                .padding(.top, 4)
                .padding(.bottom, wide ? 0 : 6)
                .frame(maxWidth: .infinity)
            }
            .accessibilityHidden(help || hidden)
            if session.performing {
                RecitalCurtain(stop: session.stop)
            }
        }
        .animation(still ? nil : .easeInOut(duration: 0.26), value: activeFeature)
        .statusBarHidden(hidden)
        .accessibilityAction(.escape) {
            if desk { vm.isTidestoneFullScreenPresented = false }
            else if session.performing { session.stop() }
            else if help { guide = nil }
            else if let feature { session.setPanel(feature.parent) }
            else if session.unframed { session.toggleFrame() }
            else if session.pinned != nil { session.returnToSong() }
            else if !session.meadow { session.showMeadow() }
        }
        .foregroundStyle(pearl)
        .background(Color.black.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .onChange(of: night, initial: true) { _, value in
            session.night = value
            session.surface?.setNeedsDisplay()
        }
        .onChange(of: activeFeature || desk, initial: true) { _, hidden in
            session.hideMiniatures = hidden
            session.surface?.setNeedsDisplay()
        }
        .onChange(of: session.room) { _, _ in failed = false }
        .onChange(of: session.conducting) { _, _ in failed = false }
        .onReceive(vm.sleepTimerDidExpire) { session.stop() }
        .task(id: reading) {
            let request = reading
            let replay = request.revision != lastReplay && request.lesson != nil
            if replay { lastReplay = request.revision }
            await session.revealLesson(request.lesson, replay: replay)
        }
        .onChange(of: obscured) { _, shown in
            if shown { session.stop() }
            else if desk { ambientTouch += 1 }
        }
        .onChange(of: desk, initial: true) { _, active in
            hiding = false
            if active {
                guide = nil
                closeFeature()
                session.stop()
                if session.unframed { session.toggleFrame() }
                ambientTouch += 1
            }
        }
        .onChange(of: desk && night && (exposure ?? vm.fullScreenLuminance) <= 0.42, initial: true) { _, amber in
            session.amber = amber
            session.surface?.setNeedsDisplay()
        }
        .task(id: ambientTouch) {
            guard desk, !hiding else { return }
            do { try await Task.sleep(for: .seconds(TidestoneDeskLayoutMetrics.autoHideIntervalSeconds)) }
            catch { return }
            if desk && !obscured { hiding = true }
        }
        .sheet(item: $guide, onDismiss: {
            if !activeFeature { helpRevision += 1 }
        }) { topic in
            FieldGuideView(topic: topic)
                .presentationDragIndicator(.visible)
                .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $album) {
            AtelierSettingsView(vm: vm, palette: palette) { record in
                album = false
                let imprint = StarImprint.read(record.scoreData)
                if case let .suite(work, scene) = imprint?.piece {
                    session.recallSuite(work, at: scene, play: false)
                    if !vm.isTidestoneRulerLocked { vm.scrubTidestoneRuler(to: record.ebbProgress) }
                    if imprint?.habitat == nil { vm.applyWashKind(record.washKind) }
                } else if let melody = imprint?.melody {
                    session.hold(melody)
                } else {
                    session.showMeadow()
                    session.returnToSong()
                    if !vm.isTidestoneRulerLocked { vm.scrubTidestoneRuler(to: record.ebbProgress) }
                    if imprint?.habitat == nil { vm.applyWashKind(record.washKind) }
                    session.surface?.setNeedsDisplay()
                }
                if let habitat = imprint?.habitat {
                    vm.playField(habitat)
                    if !session.weatherVisible { session.toggleWeather() }
                }
            }
        }
        .sheet(isPresented: $vm.isHumSheetPresented) {
            HumResonanceSheet(vm: vm, capturePipeline: vm.capturePipeline, palette: palette)
        }
        .sheet(isPresented: $vm.isCardSharePresented) {
            ResonanceCardShareSheet(vm: vm, palette: palette, imprint: session.imprint)
        }
        .fullScreenCover(isPresented: $vm.isNightLampPresented) { NightLampTactileSheet(vm: vm) }
        .sheet(item: $sharing, onDismiss: discardFile) { StarShare(film: $0) }
        .onChange(of: tracing) { _, active in
            if !active {
                suppressUntilLift = false
                session.finishStroke(answer: false)
            }
        }
        .onChange(of: vm.tidestoneEbbProgress) { _, _ in
            if still && session.meadow { session.surface?.setNeedsDisplay() }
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
        session.cancelInteraction()
        session.stop()
    }

    private var canvas: some View {
        GeometryReader { geo in
            Group {
                if let engine {
                    StarSurface(engine: engine, performance: session, active: live, reduceMotion: still)
                } else {
                    TidestonePlateCanvasView(ebbProgress: vm.tidestoneEbbProgress, isNight: night,
                                             wash: vm.currentTidestoneWashDescriptor, isPlaying: false,
                                             compactDetail: true, deckledClip: false)
                }
            }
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
                        .opacity(hidden ? 0 : 1)
                        .animation(still ? nil : .easeInOut(duration: 0.45), value: hidden)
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
                    .onEnded { _ in session.finishStroke(answer: live && !suppressUntilLift) })
                .onChange(of: geo.size) { _, _ in
                    if tracing { suppressUntilLift = true }
                    session.cancelInteraction()
                }
                .allowsHitTesting(!desk && !activeFeature && !session.performing)
                .accessibilityHidden(help || desk || activeFeature || session.performing)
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
                        Button(String(localized: "pass_mie", defaultValue: "重听手绘")) { session.recall() }
                        Button(String(localized: "pass_mou", defaultValue: "反向演奏")) { session.turnAround() }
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
        if options.isEmpty { return status }
        let i = min(session.register, options.count - 1)
        let p = options[i]
        return String(format: String(localized: "stage_target", defaultValue: "位置 %d，共 %d 个，横向 %d%%，纵向 %d%%"),
                      i + 1, options.count, Int(p.x * 100), Int(p.y * 100))
    }

    private var displayTitle: String {
        switch feature {
        case .sound: return String(localized: "field_palette", defaultValue: "声景")
        case .music: return String(localized: "tab_library", defaultValue: "曲库")
        case .time: return String(localized: "nav_timer", defaultValue: "定时")
        case .choir: return String(localized: "lib_friends_title", defaultValue: "七弦")
        case .wind: return String(localized: "nav_presets", defaultValue: "声景组合")
        case nil: break
        }
        if session.conducting { return session.scene.name }
        if session.meadow { return overture }
        return session.sketching ? session.sky.title : session.sky.worldName
    }
    private var sketchName: String { String(localized: "stage_sketch", defaultValue: "自由手绘") }
    private var plant: String { String(localized: "stage_plant", defaultValue: "种进海里") }
    private var info: String { String(localized: "stage_info", defaultValue: "演奏指引") }
    private var accent: Color {
        if session.conducting { return session.scene.tint }
        if session.meadow { return Color(red: 0.66, green: 0.928, blue: 0.854) }
        switch session.sky {
        case .jade: return Color(red: 1, green: 0.829, blue: 0.543)
        case .apricot: return Color(red: 1, green: 0.714, blue: 0.54)
        case .iris: return Color(red: 0.567, green: 0.954, blue: 0.958)
        }
    }

    private func indexMenu(wordmark: Bool) -> some View {
        Menu {
            if !session.conducting {
                if session.meadow && session.pinned == nil {
                    Button(action: collect) { Label(lift, systemImage: "scissors") }
                }
                if session.journal.hasDraft(for: nil), session.journal.lastSuite?.0.source.track != nil {
                    Button {
                        if let hand = session.journal.draft(for: nil) {
                            session.recallSuite(hand, at: .lake, play: false)
                        }
                    } label: {
                        Label(String(localized: "suite_hand", defaultValue: "续写即兴合奏"), systemImage: "scribble")
                    }
                }
                if let (work, scene) = session.journal.lastSuite {
                    Button { session.recallSuite(work, at: scene, play: false) } label: {
                        Label(String(localized: "suite_resume", defaultValue: "续写上次的合奏") + " · " + work.source.title, systemImage: "pencil")
                    }
                }
            } else {
                if let movement = session.room.movement {
                    Menu(String(localized: "suite_pages", defaultValue: "换一页乐谱")) {
                        ForEach(1...session.journal.limit(movement), id: \.self) { n in
                            Button(movement.worldName + "  " + String(format: "%02d", n)) { session.changePage(n) }
                        }
                    }
                    Button { session.show(movement) } label: {
                        Label(String(localized: "suite_single", defaultValue: "打开这个声部的独奏手稿"), systemImage: "pencil.line")
                    }
                }
                Button(action: shareSound) {
                    Label(String(localized: "suite_audio", defaultValue: "导出合奏音频 · WAV"), systemImage: "waveform")
                }
                Button { session.editMix { mix in
                    let saved = mix.correspondence
                    mix = SuiteMix()
                    mix.correspondence = saved
                } } label: {
                    Label(String(localized: "suite_reset", defaultValue: "还原和弦、音量与节拍"), systemImage: "arrow.counterclockwise")
                }
            }
            if !session.meadow && !session.conducting {
                Button(action: session.clear) {
                    Label(String(localized: "nav_clear", defaultValue: "重来 · 可撤销"), systemImage: "arrow.counterclockwise")
                }
                .disabled(session.isEmpty && !session.preview)
                Button(action: makeFilm) {
                    Label(String(localized: "stage_share", defaultValue: "短片"), systemImage: "square.and.arrow.up")
                }
            }
            Divider()
            if let last = session.improvisation {
                Button { session.hold(last, play: true) } label: {
                    Label(String(localized: "wind_take", defaultValue: "刚才的即兴"), systemImage: "scribble")
                }
            }
            if !session.conducting && session.cut != nil {
                Button {
                    session.restoreOriginalScore()
                } label: {
                    Label(String(localized: "wind_original", defaultValue: "恢复原调"), systemImage: "tuningfork")
                }
            }
            if !session.conducting && !session.sketching && !session.meadow {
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
            if !session.conducting && session.inGarden {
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
            if session.conducting {
                Button(action: session.carryHome) { Label(homeMelody, systemImage: "sunrise") }
            }
            if session.meadow {
                Button(action: session.recall) {
                    Label(String(localized: "pass_mie", defaultValue: "重听手绘"), systemImage: "scribble.variable")
                }
                Button(action: session.turnAround) {
                    Label(String(localized: "pass_mou", defaultValue: "反向演奏"), systemImage: "arrow.left.arrow.right")
                }
                Button { open(.choir) } label: {
                    Label(String(localized: "lib_friends_title", defaultValue: "七弦"), systemImage: "pianokeys")
                }
            }
            if session.meadow {
                Button { vm.isCardSharePresented = true } label: { Label(photoTitle, systemImage: "camera") }
            }
            Button { album = true } label: {
                Label(String(localized: "sky_album", defaultValue: "留影、足迹与偏好"), systemImage: "book.closed")
            }
            if session.meadow {
                Button { vm.isTidestoneFullScreenPresented = true } label: {
                    Label(String(localized: "sky_desk", defaultValue: "静观天光"), systemImage: "sun.horizon.circle")
                }
            }
            Button { vm.isNightLampPresented = true } label: {
                Label(String(localized: "player_night_lamp_menu", defaultValue: "夜间暗屏"), systemImage: "moon")
            }
        } label: {
            HStack(spacing: 5) {
                if wordmark {
                    TidestoneBrandCrestView(isNight: true, size: 23)
                    Text(String(localized: "ts_brand_short", defaultValue: "野序"))
                        .font(.system(size: 18, weight: .medium, design: .serif))
                        .tracking(1.2).lineLimit(1).minimumScaleFactor(0.72)
                }
                Image(systemName: wordmark ? "chevron.down" : "ellipsis.circle")
                    .font(.system(size: wordmark ? 11 : 20, weight: .medium))
            }
            .frame(minWidth: 44, maxWidth: wordmark ? 119 : 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(String(localized: "nav_more", defaultValue: "更多操作"))
        .disabled(!live)
    }

    private var homeMelody: String { String(localized: "sky_home", defaultValue: "带回远汀") }
    private var photoTitle: String { String(localized: "sky_photo", defaultValue: "留下这一幕") }
    private var closeTitle: String { String(localized: "stage_close", defaultValue: "关闭") }

    private func closeFeature() { session.setPanel(nil) }

    private func open(_ next: FieldPanel) {
        failed = false
        session.togglePanel(next)
    }

    @ViewBuilder private func instruments(wide: Bool) -> some View {
        switch feature {
        case .music:
            WindLibrary(vm: vm, wide: wide, accent: accent, session: session) {
                closeFeature()
                if let clip = session.currentClipping() {
                    if session.conducting {
                        let destination = session.room
                        session.hold(clip)
                        session.conduct(destination)
                    } else if !session.sketching && !session.meadow { session.use(clip, in: session.sky) }
                    else { session.hold(clip) }
                }
            } close: {
                session.selectLibraryPlayback()
                if !session.meadow { session.showMeadow() }
                if session.meadow { session.returnToSong() }
                closeFeature()
            }
        case .time: MeadowDial(vm: vm, accent: accent, wide: wide)
        case .choir:
            MeadowKeys(vm: vm, session: session, accent: accent) { clip in
                closeFeature()
                session.hold(clip)
            }
        case .wind: WindPresets(vm: vm, accent: accent, close: closeFeature)
        case nil: EmptyView()
        case .sound:
            WindWeather(vm: vm, wide: wide, presets: { open(.wind) }, hum: { vm.isHumSheetPresented = true }, session: session)
        }
    }

    private var shoreDestinations: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = max(1, geo.size.height)
            let wide = width > height
            ForEach(StarMovement.allCases, id: \.rawValue) { part in
                let site = StarLanding.point(for: part, aspect: width / height)
                let selected = part == session.hovered
                let ink = selected ? Color(red: 1, green: 0.81, blue: 0.51) : pearl
                VStack(spacing: 3) {
                    ScoreSeal(place: .part(part), ink: ink)
                        .frame(width: wide ? 17 : 21, height: wide ? 17 : 21)
                    Text(part.worldName)
                        .font(.system(size: wide ? 14 : 15, weight: .medium, design: .serif))
                        .tracking(wide ? 1.2 : 2)
                        .lineLimit(1).minimumScaleFactor(0.68)
                    if selected { Capsule().fill(ink).frame(width: 28, height: 1) }
                }
                .foregroundStyle(ink.opacity(selected ? 1 : 0.89))
                .shadow(color: .black.opacity(0.86), radius: 4, y: 1)
                .frame(width: min(124, width * (wide ? 0.19 : 0.27)), height: 44)
                .position(x: site.x * width, y: (site.y - (wide ? 0.024 : 0.017)) * height)
            }
        }
    }

    private var soundActive: Bool {
        (vm.isResonancePlaying && vm.fieldMix.audible) || vm.isWeatherWashActivelyPlaying(vm.washKind)
    }

    private var panelPlayback: some View {
        let foreground = session.controlsPerformance
        let playing = foreground ? session.playing : vm.isAnyAudioPlaying
        let title = playing ? String(localized: "nav_pause", defaultValue: "暂停")
                            : String(localized: "nav_play", defaultValue: "播放")
        let layer = foreground ? session.conducting ? SuiteScene.lake.role : displayPerformance
            : String(localized: "nav_background", defaultValue: "背景")
        return FieldShortcut(symbol: playing ? "pause.fill" : "play.fill", title: title, width: 44,
                             action: session.togglePanelPlayback)
            .accessibilityLabel(title + " · " + layer)
    }

    private var displayPerformance: String {
        session.meadow ? String(localized: "nav_excerpt", defaultValue: "选段") : session.sky.worldName
    }

    private func header(width: CGFloat, wide: Bool) -> some View {
        let plan = FieldToolbarLayout(width: width)
        let slot = plan.slot
        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                if activeFeature {
                    if feature == .wind {
                        SkyButton("chevron.left", String(localized: "nav_return_sound", defaultValue: "返回声景")) {
                            session.setPanel(.sound)
                        }
                    } else {
                        SkyButton("xmark", closeTitle, action: closeFeature)
                    }
                    if session.weatherVisible {
                        if !plan.detachedUndo { fieldUndo }
                        Button(action: session.togglePathBrush) {
                            VStack(spacing: 3) {
                                Image(systemName: session.paintingPath ? "checkmark" : "pencil.and.outline")
                                    .frame(height: 20)
                                Text(session.paintingPath ? String(localized: "field_done", defaultValue: "收笔")
                                     : String(localized: "field_draw", defaultValue: "画路"))
                                    .font(.system(size: 11, weight: .medium))
                                    .lineLimit(1).minimumScaleFactor(0.72)
                            }
                            .frame(width: 44, height: 46).contentShape(Rectangle())
                            .foregroundStyle(session.paintingPath ? Color(red: 1, green: 0.82, blue: 0.51) : pearl)
                        }
                        .accessibilityAddTraits(session.paintingPath ? .isSelected : [])
                    } else {
                        Text(displayTitle)
                            .font(.system(size: 17, weight: .medium, design: .serif))
                            .lineLimit(1).minimumScaleFactor(0.66)
                            .allowsTightening(true)
                    }
                } else {
                    if !session.meadow {
                        SkyButton("chevron.left", String(localized: "nav_to_meadow", defaultValue: "返回远汀")) {
                            failed = false
                            session.showMeadow()
                        }
                    }
                    indexMenu(wordmark: plan.roomForWordmark && session.meadow)
                }
                Spacer(minLength: 0)
                if activeFeature {
                    if feature != .time || session.controlsPerformance { panelPlayback }
                } else if !session.conducting {
                    FieldShortcut(symbol: "music.quarternote.3", title: SuiteScene.lake.role, width: slot) {
                        failed = false
                        session.conduct()
                    }
                    .accessibilityLabel(SuiteScene.lake.name)
                }
                FieldShortcut(symbol: "questionmark.circle", title: String(localized: "nav_help", defaultValue: "指引"),
                              width: slot) {
                    session.cancelInteraction()
                    guide = session.guideTopic
                }
                .accessibilityLabel(info)
                FieldShortcut(symbol: "music.note.list", title: String(localized: "tab_library", defaultValue: "曲库"),
                              width: slot, selected: feature == .music) { open(.music) }
                FieldShortcut(symbol: "clock", title: String(localized: "nav_timer", defaultValue: "定时"),
                              width: slot, selected: feature == .time, detail: vm.activeTimerBadgeText,
                              active: vm.activeTimerBadgeText != nil) { open(.time) }
                FieldShortcut(symbol: "water.waves", title: String(localized: "field_palette", defaultValue: "声景"),
                              width: slot, selected: feature == .sound, active: soundActive) { open(.sound) }
            }
            .frame(height: 46)
            .overlay(alignment: .topLeading) {
                if plan.detachedUndo && session.weatherVisible && session.canUndoField {
                    fieldUndo.offset(y: 47)
                }
            }
            .padding(.horizontal, plan.inset)
            if wide, session.meadow, !activeFeature, session.showDiscovery || session.hovered != nil || failed || session.blocked || session.answering {
                Text(invitation).font(.system(size: 12, weight: .medium))
                    .foregroundStyle(session.hovered == nil ? pearl : accent)
                    .frame(height: 19).allowsHitTesting(false)
            }
            if let work = session.work, !activeFeature {
                SuiteRibbon(session: session, work: work)
                    .frame(maxWidth: wide ? 540 : 470)
                    .padding(.horizontal, plan.inset)
            }
        }
        .disabled(!live)
        .font(.system(size: 17, weight: .medium))
        .lineLimit(1).minimumScaleFactor(0.74)
        .buttonStyle(FieldPressStyle())
        .shadow(color: .black.opacity(0.62), radius: 4, y: 1)

    }

    private var fieldUndo: some View {
        SkyButton("arrow.uturn.backward", String(localized: "field_undo", defaultValue: "撤销上一次移动"),
                  action: session.undoField)
            .disabled(!session.canUndoField).opacity(session.canUndoField ? 1 : 0.32)
    }

    private func collect() {
        failed = false
        closeFeature()
        if session.sketching, let drawing = session.drawing(session.sky) {
            session.hold(drawing)
        } else if let clip = session.cut ?? session.currentClipping() {
            session.hold(clip)
        }
    }

    private var invitation: String {
        if failed || session.blocked { return status }
        if let world = session.hovered {
            return String(format: String(localized: "pass_drop", defaultValue: "松手送往%@"), world.worldName)
        }
        if session.pinned != nil {
            if session.answering {
                return String(localized: "lake_added", defaultValue: "已接上回应，再点对岸还原")
            }
            return String(localized: "pass_choose", defaultValue: "划选乐句，带到星轨、行旅或潮汐中")
        }
        return session.discoveryText
    }

    @ViewBuilder private func meadowDeck(wide: Bool, compact: Bool) -> some View {
        VStack(spacing: compact ? 0 : 5) {
            if let source = session.original, let clip = session.pinned {
                WindEdit(session: session, source: session.answering ? clip : source, clip: clip, wide: wide) {
                    session.stop()
                    render(.meadow(clip.kiteScore), phrase: nil)
                }
            } else {
                WindTransport(vm: vm, wide: wide, browse: { open(.music) }, collect: collect, mixSounds: { open(.sound) })
            }
        }
        .overlay(alignment: .top) {
            if (!wide && (session.showDiscovery || session.hovered != nil || failed || session.blocked || session.answering)) {
                Text(invitation)
                    .font(.system(size: compact ? 12 : 13, weight: .medium))
                    .foregroundStyle(session.hovered == nil ? pearl.opacity(0.94) : accent)
                    .lineLimit(1).minimumScaleFactor(0.76)
                    .offset(y: wide ? -20 : -22)
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }
        }
        .animation(still ? nil : .easeOut(duration: 0.34), value: session.showDiscovery)
        .shadow(color: .black.opacity(0.52), radius: 4, y: 1)
    }


    private var status: String {
        if failed && exportingAudio {
            return String(localized: "suite_export_fail", defaultValue: "未能导出，请确认至少有一盏灯亮着，再试一次")
        }
        if session.scene.isInstrument && !session.blocked { return session.scene.tip }
        if failed { return String(localized: "loom_failed", defaultValue: "短片未完成，轻点分享再试") }
        if export != nil { return String(localized: "loom_rendering", defaultValue: "正在制作有声短片") }
        if session.blocked { return String(localized: "loom_blocked", defaultValue: "声音已中断，轻点播放重试") }
        if session.sketching {
            if session.score.isFull { return String(localized: "loom_full", defaultValue: "这一页已满，可撤销或换一片天") }
            if session.isEmpty { return String(localized: "loom_invite", defaultValue: "划过星空，画一段旋律") }
            return String(format: String(localized: "loom_count", defaultValue: "%d 颗星 · 已留在这片天"), session.score.notes.count)
        }
        if let mode = session.ornament {
            if mode == 1 { return String(localized: "sky_rise", defaultValue: "上行琶音") }
            if mode == 2 { return String(localized: "sky_echo", defaultValue: "低声回响") }
            return String(localized: "sky_plain", defaultValue: "原音")
        }
        if let bell = session.bell {
            if bell == 1 { return String(localized: "sky_gold", defaultValue: "金穗 · 快拍") }
            if bell == 2 { return String(localized: "sky_rain", defaultValue: "青雨 · 摇拍") }
            if bell == 3 { return String(localized: "sky_lamp", defaultValue: "星灯 · 慢拍") }
            return String(localized: "sky_plain", defaultValue: "原音")
        }
        if session.solved {
            return session.sky == .jade ? String(localized: "sky_tune", defaultValue: "点任意星，编入琶音或回响")
                : String(localized: "sky_bells", defaultValue: "点沿途的轨道，挂上风铃")
        }
        switch session.sky {
        case .jade:
            if session.preview { return String(localized: "stage_follow", defaultValue: "示范中 · 轻点任意星，换你来走") }
            if session.atlas.suggestion == nil {
                return String(localized: "stage_trapped", defaultValue: "这条路走不完，撤一步再试")
            }
            if session.rejected { return String(localized: "stage_missed", defaultValue: "从金环出发，只走相邻的银线") }
            if session.isEmpty { return String(localized: "stage_start", defaultValue: "从金环出发，每条银线只走一次") }
            return String(format: String(localized: "stage_left", defaultValue: "还剩 %d 条银线 · 再点亮星可调音"), session.atlas.remaining.count)
        case .apricot:
            if session.rejected { return String(localized: "stage_locked", defaultValue: "点浅色转盘转轨，点绿站换节拍") }
            if session.isEmpty { return String(localized: "stage_rotate", defaultValue: "转动浅轨，途经所有绿站。点绿站换节拍") }
            return String(format: String(localized: "stage_station", defaultValue: "已接通 %d / %d 站 · 改动 %d 次"),
                          session.rail.connectedCount, session.rail.stationCount, session.rail.moves)
        case .iris:
            if let duet = session.reef.duetPreview {
                if duet == 1 { return String(localized: "sky_duet", defaultValue: "松手随唱 · 再拖一次反唱") }
                if duet == 2 { return String(localized: "sky_invert", defaultValue: "松手反唱 · 再拖一次解开") }
                return String(localized: "sky_untie", defaultValue: "松手解开光丝")
            }
            if session.reef.removing { return String(localized: "stage_remove", defaultValue: "松手移除 · 向内拖回保留") }
            if let beats = session.reef.beats, let phase = session.reef.phaseIndex {
                return String(format: String(localized: "stage_beat", defaultValue: "每轮 %d 拍 · 延后 %d/4 拍 · 拖到边缘移除"), beats, phase)
            }
            if session.playing { return String(localized: "stage_live", defaultValue: "上下调音，左右变速，拖到另一朵上对唱") }
            if session.reef.isFull { return String(localized: "stage_full", defaultValue: "八声部已齐 · 拖到边缘即可移除") }
            return String(localized: "stage_bloom", defaultValue: "点空处添水母，拖到另一朵上开始对唱")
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
                Text(status).font(.caption).lineLimit(1).minimumScaleFactor(0.7)
                HStack(spacing: 18) {
                    Button {
                        session.transplant(session.composition)
                    } label: {
                        Label(plant, systemImage: "water.waves").frame(minHeight: 44)
                    }
                    Button(action: session.nextStage) {
                        HStack(spacing: 5) {
                            Text(session.page == session.journal.limit(session.sky)
                                 ? String(localized: "stage_next_world", defaultValue: "下一幕")
                                 : String(localized: "suite_next", defaultValue: "下一页"))
                            Image(systemName: "arrow.right")
                        }
                    }
                    .frame(minHeight: 44)
                    .foregroundStyle(accent)
                }
                .font(.system(size: 15, weight: .semibold))
                .frame(minHeight: 44)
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
        .buttonStyle(FieldPressStyle())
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
                tool("sunrise", homeMelody, enabled: !session.isEmpty, action: session.carryHome)
                Spacer(minLength: 0)
                FieldPlayButton(playing: session.playing, title: playTitle,
                                action: session.togglePlay, stops: true)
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
                tool("bookmark", photoTitle) { vm.isCardSharePresented = true }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.74)
            .frame(maxWidth: 340)
        }
    }

    private func tool(_ icon: String, _ label: String, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .medium))
                    .frame(height: 21)
                Text(label).font(.system(size: 11, weight: .medium))
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(minWidth: 44, maxWidth: 60, minHeight: 54)
            .contentShape(Rectangle())
        }
        .buttonStyle(FieldPressStyle())
        .accessibilityLabel(label)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.34)
    }

    private func shareSound() {
        guard let work = session.work, export == nil else { return }
        session.stop()
        let id = UUID()
        request = id
        exportingAudio = true
        failed = false
        fraction = 0
        export = Task {
            defer { if request == id { export = nil; request = nil } }
            do {
                let url = try await StarInstrument.wave(work) { value in
                    Task { @MainActor in
                        if request == id && value > fraction + 0.015 { fraction = value }
                    }
                }
                guard !Task.isCancelled, request == id else {
                    StarInstrument.removeWave(url)
                    return
                }
                finished = url
                sharing = StarFilm(url: url)
            } catch {
                if !Task.isCancelled && request == id { failed = true }
            }
        }
    }

    private func makeFilm() {
        guard export == nil else { return }
        session.stop()
        render(session.composition, phrase: session.variation)
    }

    private func render(_ piece: StarPiece, phrase: StarPhrase?) {
        guard export == nil else { return }
        guard let engine else { failed = true; return }
        exportingAudio = false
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
        if let finished {
            if finished.pathExtension == "wav" { StarInstrument.removeWave(finished) }
            else { StarMovie.remove(finished) }
        }
        finished = nil
    }
}

private extension StarLoomView {
    var deskGlass: some View {
        GeometryReader { geo in
            Color.clear.contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .updating($exposure) { value, preview, _ in
                        let dy = value.translation.height
                        if abs(dy) > max(8, abs(value.translation.width)) {
                            preview = min(1, max(0.15, vm.fullScreenLuminance - dy / max(1, geo.size.height)))
                        } else { preview = nil }
                    }
                    .onEnded { value in
                        let dy = value.translation.height
                        if abs(dy) > max(8, abs(value.translation.width)) {
                            vm.setFullScreenLuminance(min(1, max(0.15, vm.fullScreenLuminance - dy / max(1, geo.size.height))))
                        } else if abs(value.translation.width) > 10 {
                            if !vm.isTidestoneRulerLocked {
                                let dx = value.translation.width / max(1, geo.size.width)
                                vm.scrubTidestoneRuler(to: min(1, max(0.011, session.atmosphere.sun + dx)))
                                session.surface?.setNeedsDisplay()
                            }
                        } else { hiding.toggle() }
                        ambientTouch += 1
                    })
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(String(localized: "pass_frame", defaultValue: "隐藏或显示控件"))
                .accessibilityAction { hiding.toggle(); ambientTouch += 1 }
                .accessibilityAdjustableAction { direction in
                    vm.setFullScreenLuminance(vm.fullScreenLuminance + (direction == .increment ? 0.1 : -0.1))
                }
        }
    }

    var deskHeader: some View {
        HStack {
            SkyButton("xmark", closeTitle) { vm.isTidestoneFullScreenPresented = false }
                .keyboardShortcut(.cancelAction)
            Spacer()
            Button {
                vm.cycleFullScreenLuminancePreset()
                ambientTouch += 1
            } label: {
                Image(systemName: "sun.max")
                Text((exposure ?? vm.fullScreenLuminance).formatted(.percent.precision(.fractionLength(0))))
                    .monospacedDigit().frame(minHeight: 44)
            }
            SkyButton("camera", photoTitle) { vm.isCardSharePresented = true }
        }
        .buttonStyle(.plain).shadow(radius: 4)
    }

    var deskFooter: some View {
        HStack(spacing: 10) {
            SkyButton(vm.isAnyAudioPlaying ? "pause.fill" : "play.fill", vm.isAnyAudioPlaying
                      ? String(localized: "action_pause_sound", defaultValue: "暂停播放")
                      : String(localized: "action_play_sound", defaultValue: "开始播放")) {
                vm.togglePrimaryPlayback()
                ambientTouch += 1
            }
            .keyboardShortcut(.space, modifiers: [])
            Text(vm.activeMasterTitle).lineLimit(1)
            Spacer(minLength: 8)
            if let badge = vm.activeTimerBadgeText { Text(badge).monospacedDigit() }
            SkyButton("forward.fill", String(localized: "action_next_track", defaultValue: "下一首")) {
                vm.playNextTrack()
                ambientTouch += 1
            }
        }
        .font(.system(.callout, design: .serif)).buttonStyle(.plain).shadow(radius: 4)
        .frame(maxWidth: 500)
    }
}
