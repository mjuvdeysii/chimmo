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
    let listen: () -> Void
    @ObservedObject private var vm: ResonanceViewModel
    @StateObject private var session: StarPerformance
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.dynamicTypeSize) private var type
    @State private var sharing: StarFilm?
    @State private var finished: URL?
    @State private var export: Task<Void, Never>?
    @State private var request: UUID?
    @State private var fraction: Double = 0
    @State private var failed = false
    @GestureState private var tracing = false
    @State private var suppressUntilLift = false

    init(vm: ResonanceViewModel, engine: StarRenderer, preferences: UserDefaults, listen: @escaping () -> Void) {
        self.vm = vm
        self.engine = engine
        self.listen = listen
        _session = StateObject(wrappedValue: StarPerformance(vm: vm, preferences: preferences))
    }

    private var live: Bool { phase == .active && export == nil && sharing == nil }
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
                    if wide {
                        HStack(spacing: 10) {
                            caption
                            Spacer(minLength: 10)
                            tools
                        }
                    } else {
                        VStack(spacing: geometry.size.height > 650 ? 14 : 5) {
                            caption
                            tools
                        }
                    }
                }
                .padding(.horizontal, wide ? 18 : 22)
                .padding(.top, 4)
                .padding(.bottom, wide ? 0 : 12)
                .frame(maxWidth: .infinity)
            }
        }
        .foregroundStyle(pearl)
        .background(Color.black.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .sheet(item: $sharing, onDismiss: discardFile) { StarShare(film: $0) }
        .onChange(of: tracing) { _, active in
            if !active {
                suppressUntilLift = false
                session.finishStroke()
            }
        }
        .onChange(of: phase) { _, next in
            if next != .active { interrupt() }
            if next == .background { cancelExport() }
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
                .overlay(alignment: .bottom) {
                    LinearGradient(colors: [.clear, Color.black.opacity(0.35), Color.black.opacity(0.28)],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: min(geo.size.height * 0.28, 204))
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
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(title)
                .accessibilityValue(String(format: String(localized: "loom_step", defaultValue: "第 %d 音"), session.register + 1))
                .accessibilityHint(String(localized: "loom_access", defaultValue: "上下轻扫选音，轻点两下落下一颗星。"))
                .accessibilityAdjustableAction { direction in
                    session.register = min(10, max(0, session.register + (direction == .increment ? 1 : -1)))
                }
                .accessibilityAction { if live { session.placeAccessibleStar() } }
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                TidestoneBrandCrestView(isNight: true, size: 24)
                Text(title)
                    .font(.system(size: 21, weight: .medium, design: .serif))
                    .tracking(2)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 2)
            if vm.isAnyAudioPlaying {
                Button {
                    vm.togglePrimaryPlayback()
                } label: {
                    Image(systemName: "pause.fill").frame(width: 44, height: 44)
                }
                .accessibilityLabel(String(localized: "loom_pause_music", defaultValue: "暂停背景播放"))
            }
            Button {
                session.stop()
                cancelExport()
                listen()
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "waveform")
                    Text(String(localized: "action_listen_now", defaultValue: "聆听"))
                }
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .padding(.horizontal, 14)
                .frame(height: 35)
                .background(.white.opacity(0.09), in: Capsule())
                .overlay(Capsule().strokeBorder(pearl.opacity(0.28), lineWidth: 0.7))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
        }
        .shadow(color: .black.opacity(0.52), radius: 4, y: 1)
    }

    private var status: String {
        if failed { return String(localized: "loom_failed", defaultValue: "短片未完成，轻点分享再试") }
        if export != nil { return String(localized: "loom_rendering", defaultValue: "正在制作有声短片") }
        if session.blocked { return String(localized: "loom_blocked", defaultValue: "声音已中断，轻点播放重试") }
        if session.playing {
            return session.preview ? String(localized: "loom_prelude", defaultValue: "序曲 · 落笔就能开始创作")
                : String(localized: "loom_playing", defaultValue: "正在重奏你的星轨")
        }
        if session.isFull { return String(localized: "loom_full", defaultValue: "这一页已满，可撤销或换一片天") }
        if session.isEmpty { return String(localized: "loom_invite", defaultValue: "划过星空，画一段旋律") }
        return String(format: String(localized: "loom_count", defaultValue: "%d 颗星 · 已留在这片天"), session.count)
    }

    private var caption: some View {
        VStack(spacing: 2) {
            HStack(spacing: 12) {
                skyArrow(-1)
                VStack(spacing: 2) {
                    Text(["I", "II", "III"][session.sky.rawValue])
                        .font(.system(size: 10, weight: .semibold, design: .serif))
                        .tracking(2)
                        .opacity(0.75)
                        .accessibilityHidden(true)
                    Text(session.sky.title)
                        .font(.system(size: 22, weight: .medium, design: .serif))
                        .tracking(1.8)
                        .lineLimit(1)
                        .minimumScaleFactor(0.68)
                        .frame(minWidth: 114)
                        .contentTransition(.opacity)
                }
                skyArrow(1)
            }
            Text(status)
                .font(.system(size: type.isAccessibilitySize ? 17 : 13, weight: .medium))
                .tracking(0.6)
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.84))
                .lineLimit(2)
                .minimumScaleFactor(0.78)
                .contentTransition(.opacity)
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
        .disabled(export != nil)
        .accessibilityLabel(delta < 0 ? String(localized: "loom_prev", defaultValue: "上一片天")
                                       : String(localized: "loom_next", defaultValue: "下一片天"))
    }

    @ViewBuilder private var tools: some View {
        if export != nil {
            HStack {
                ProgressView(value: fraction).tint(pearl)
                Button(String(localized: "action_cancel", defaultValue: "取消"), action: cancelExport)
                    .frame(minWidth: 64, minHeight: 44)
            }
            .frame(maxWidth: 310, minHeight: 62)
        } else {
            HStack(spacing: 0) {
                tool("arrow.uturn.backward", String(localized: "loom_undo", defaultValue: "撤销上一笔或恢复清空前的星轨"),
                     enabled: session.canUndo, action: session.undo)
                Spacer(minLength: 0)
                tool("eraser", String(localized: "loom_clear", defaultValue: "清空这片天"),
                     enabled: !session.isEmpty || session.preview, action: session.clear)
                Spacer(minLength: 2)
                Button(action: session.togglePlay) {
                    ZStack {
                        Circle().fill(RadialGradient(colors: [.white, pearl, Color(red: 0.85, green: 0.727, blue: 0.487)],
                                                    center: .topLeading, startRadius: 4, endRadius: 74))
                            .frame(width: 50, height: 50)
                            .shadow(color: pearl.opacity(0.31), radius: 12)
                        Circle().strokeBorder(pearl.opacity(0.63), lineWidth: 0.8).frame(width: 61, height: 61)
                        Image(systemName: session.playing ? "stop.fill" : "play.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .offset(x: session.playing ? 0 : 1.5)
                            .foregroundStyle(Color(red: 0.048, green: 0.144, blue: 0.179))
                    }
                    .frame(width: 64, height: 64)
                    .contentShape(Circle())
                }
                .accessibilityLabel(session.playing ? String(localized: "loom_stop", defaultValue: "停止重奏")
                    : session.isEmpty ? String(localized: "loom_demo", defaultValue: "聆听这片天的序曲")
                    : String(localized: "loom_play", defaultValue: "重奏星轨"))
                Spacer(minLength: 2)
                tool(session.repeating ? "repeat.circle.fill" : "repeat",
                     String(localized: "loom_loop", defaultValue: "循环重奏")) { session.repeating.toggle() }
                    .accessibilityAddTraits(session.repeating ? .isSelected : [])
                Spacer(minLength: 0)
                tool("square.and.arrow.up", session.isEmpty
                     ? String(localized: "loom_share_demo", defaultValue: "分享序曲短片")
                     : String(localized: "loom_share", defaultValue: "分享有声星轨短片"),
                     action: makeFilm)
            }
            .frame(maxWidth: 340)
        }
    }

    private func tool(_ icon: String, _ label: String, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 19, weight: .medium))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.32)
    }

    private func makeFilm() {
        guard export == nil else { return }
        session.stop()
        let piece = session.composition
        let sky = session.sky
        let id = UUID()
        request = id
        failed = false
        fraction = 0
        export = Task {
            defer { if request == id { export = nil; request = nil } }
            do {
                let url = try await engine.film(score: piece, sky: sky) { value in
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
