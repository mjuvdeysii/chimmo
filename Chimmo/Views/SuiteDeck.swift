import SwiftUI

extension SuiteScene {
    var name: String {
        switch self {
        case .atlas, .rail, .reef: return movement?.worldName ?? ""
        case .house: return String(localized: "suite_house", defaultValue: "和声花房")
        case .lake: return String(localized: "suite_lake", defaultValue: "湖上合奏")
        }
    }

    var symbol: String {
        switch self {
        case .atlas: return "sparkles"
        case .rail: return "tram"
        case .reef: return "water.waves"
        case .house: return "camera.macro"
        case .lake: return "music.quarternote.3"
        }
    }

    var role: String {
        switch self {
        case .atlas: return String(localized: "suite_lead", defaultValue: "旋律")
        case .rail: return String(localized: "suite_rhythm", defaultValue: "节奏")
        case .reef: return String(localized: "suite_reply", defaultValue: "对唱")
        case .house: return String(localized: "suite_chords", defaultValue: "和声")
        case .lake: return String(localized: "suite_mix", defaultValue: "合奏")
        }
    }

    var tip: String {
        switch self {
        case .atlas: return String(localized: "suite_a_tip", defaultValue: "划过亮星编花音 · 拖动下方声部相连")
        case .rail: return String(localized: "suite_r_tip", defaultValue: "沿轨道划奏风铃 · 点车站换节拍")
        case .reef: return String(localized: "suite_d_tip", defaultValue: "把水母牵到另一只上，听它隔半拍回应")
        case .house: return String(localized: "suite_h_tip", defaultValue: "点按换和弦，上下开合，拖到另一朵交换")
        case .lake: return String(localized: "suite_l_tip", defaultValue: "上下推灯，轻点静音 · 拖到另一盏交替领奏")
        }
    }

    var tint: Color {
        switch self {
        case .atlas: return Color(red: 1, green: 0.829, blue: 0.543)
        case .rail: return Color(red: 1, green: 0.714, blue: 0.54)
        case .reef: return Color(red: 0.567, green: 0.954, blue: 0.958)
        case .house: return Color(red: 0.71, green: 0.96, blue: 0.76)
        case .lake: return Color(red: 1, green: 0.836, blue: 0.65)
        }
    }
}

private extension SuiteMix {
    func label(_ scene: SuiteScene) -> String {
        switch scene {
        case .atlas:
            return [String(localized: "suite_straight", defaultValue: "原句"),
                    String(localized: "suite_back", defaultValue: "倒奏"),
                    String(localized: "suite_mirror", defaultValue: "镜像")][shapes[0]]
        case .rail:
            return [String(localized: "suite_even", defaultValue: "齐拍"),
                    String(localized: "suite_swing", defaultValue: "摇摆"),
                    String(localized: "suite_offbeat", defaultValue: "切分")][shapes[1]]
        case .reef:
            return [String(localized: "suite_unison", defaultValue: "同唱"),
                    String(localized: "suite_late", defaultValue: "迟一拍"),
                    String(localized: "suite_invert", defaultValue: "反唱")][shapes[2]]
        case .house: return String(localized: "suite_rotate", defaultValue: "轮转")
        case .lake: return String(localized: "suite_write", defaultValue: "记起伏")
        }
    }
}

/// Small engraved maps of the five instruments. The same silhouettes sit on
/// the distant shore, where the hand can drop its first phrase.
struct ScoreSeal: View {
    let place: SuiteScene
    let ink: Color
    var body: some View {
        Canvas { context, size in
            let unit = min(size.width, size.height) / 28
            context.translateBy(x: size.width/2, y: size.height/2)
            context.scaleBy(x: unit, y: unit)
            func line(_ p: Path, _ weight: CGFloat = 1.35, _ opacity: Double = 1) {
                context.stroke(p, with: .color(ink.opacity(opacity)),
                               style: StrokeStyle(lineWidth: weight, lineCap: .round, lineJoin: .round))
            }
            func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: x-w/2, y: y-h/2, width: w, height: h))
            }
            func dot(_ x: CGFloat, _ y: CGFloat, _ d: CGFloat) {
                context.fill(oval(x,y,d,d), with: .color(ink))
            }
            func stroke(_ a: CGPoint, _ b: CGPoint, width: CGFloat = 1.25) {
                var p = Path()
                p.move(to: a)
                p.addLine(to: b)
                line(p, width)
            }
            switch place {
            case .atlas:
                line(oval(0,0,20,20), 1.15)
                line(oval(0,0,26,9).applying(CGAffineTransform(rotationAngle: -0.54)), 1.15)
                dot(0,0,5)
                dot(3,-9.5,3.6)
            case .rail:
                var bridge = Path()
                bridge.move(to: CGPoint(x: -12, y: 8))
                for x: CGFloat in [-12, -4, 4] {
                    bridge.addCurve(to: CGPoint(x: x+8, y: 8), control1: CGPoint(x: x, y: -4),
                                    control2: CGPoint(x: x+8, y: -4))
                }
                line(bridge)
                stroke(CGPoint(x:-12,y:-3),CGPoint(x:12,y:-3))
                line(Path(roundedRect: CGRect(x:-9,y:-9,width:11,height:4),cornerRadius:1.2))
                dot(6,-7,3)
                dot(10,-9,1.65)
            case .reef:
                var bell = Path()
                bell.move(to: CGPoint(x:-10,y:0))
                bell.addCurve(to: CGPoint(x:10,y:0), control1: CGPoint(x:-10,y:-14), control2: CGPoint(x:10,y:-14))
                bell.addQuadCurve(to: CGPoint(x:-10,y:0), control: CGPoint(x:0,y:3))
                line(bell)
                for x: CGFloat in [-6, 0, 6] {
                    let bottom = 11 - abs(x) * 0.44
                    var arm = Path()
                    arm.move(to: CGPoint(x:x,y:2))
                    arm.addCurve(to: CGPoint(x:x-1,y:bottom), control1: CGPoint(x:x-4,y:5),
                                 control2: CGPoint(x:x+3,y:bottom-2))
                    line(arm, 1.25)
                }
                dot(-3,-5,2.7)
            case .house:
                for i in 0..<6 {
                    line(oval(0,-6.6,6,10).applying(CGAffineTransform(rotationAngle: CGFloat(i) * .pi/3)),1.2)
                }
                dot(0,0,4)
            case .lake:
                line(oval(0,-1,16,18))
                line(oval(0,-1,7,18), 1.1, 0.8)
                dot(0,0,4)
                for y: CGFloat in [-10, 8, 11] {
                    let w: CGFloat = y == 11 ? 2 : 5
                    stroke(CGPoint(x:-w,y:y), CGPoint(x:w,y:y))
                }
                stroke(CGPoint(x:0,y:-13),CGPoint(x:0,y:-10))
            }
        }
        .accessibilityHidden(true)
    }
}

private extension SuiteThread {
    var name: String { from.role + " → " + to.role }

    func action(_ mix: SuiteMix) -> String {
        guard let installed = mix.threads.first(where: { $0.to == to }) else {
            return String(localized: "relay_echo", defaultValue: "应答")
        }
        guard installed.from == from else {
            return String(localized: "bridge_replace", defaultValue: "替换原应答")
        }
        return installed.contrary ? String(localized: "relay_remove", defaultValue: "解开")
            : String(localized: "relay_contrary", defaultValue: "反向应答")
    }

    var state: String {
        contrary ? String(localized: "relay_contrary", defaultValue: "反向应答")
            : String(localized: "relay_echo", defaultValue: "应答")
    }

    func label(_ mix: SuiteMix) -> String {
        name + "  ·  " + action(mix)
    }
}

/// A tap and a crossing share one recognizer. Once a finger has travelled,
/// lifting over the starting voice cancels, even after visiting other voices.
private struct VoiceTouch {
    let from: SuiteScene
    let bounds: CGSize
    var travelled = false

    init?(point: CGPoint, size: CGSize) {
        guard size.width > 0, size.height > 0, CGRect(origin: .zero, size: size).contains(point),
              let place = SuiteScene(rawValue: Int(point.x * 5 / size.width)) else { return nil }
        from = place
        bounds = size
    }

    mutating func move(_ distance: CGSize) {
        if !travelled && hypot(distance.width, distance.height) > 10 { travelled = true }
    }

    func route(at point: CGPoint, translation: CGSize) -> SuiteThread? {
        guard travelled, abs(translation.width) >= bounds.width / 10,
              (-12...bounds.height + 12).contains(point.y),
              (0..<bounds.width).contains(point.x),
              let to = SuiteScene(rawValue: Int(point.x * 5 / bounds.width)),
              from != to else { return nil }
        return SuiteThread(from: from, to: to)
    }
}

private struct VoiceBridge: View {
    @ObservedObject var session: StarPerformance
    let mix: SuiteMix
    let wide: Bool
    @Binding var travelling: Bool
    let join: (SuiteThread) -> Void
    @GestureState private var touching = false
    @State private var touch: VoiceTouch?
    @Environment(\.accessibilityReduceMotion) private var quiet

    private func cancel() {
        touch = nil
        travelling = false
        session.previewThread(nil)
    }

    private func update(_ drag: DragGesture.Value, size: CGSize) {
        guard var finger = touch ?? VoiceTouch(point: drag.startLocation, size: size),
              size == finger.bounds else { return }
        finger.move(drag.translation)
        if touch == nil || finger.travelled != travelling {
            touch = finger
            travelling = finger.travelled
        }
        session.previewThread(finger.route(at: drag.location, translation: drag.translation), tracking: true)
    }

    private func end(_ drag: DragGesture.Value, size: CGSize) {
        defer { cancel() }
        guard var finger = touch, finger.bounds == size else { return }
        finger.move(drag.translation)
        if !finger.travelled {
            if session.room != finger.from { session.go(finger.from) }
        } else if let route = finger.route(at: drag.location, translation: drag.translation),
                  session.relayPreview == route {
            join(route)
        }
    }

    private var wires: some View {
        let preview = session.relayPreview
        var lines = mix.threads
        if let preview {
            var pending = mix
            pending.cross(preview.from, to: preview.to)
            lines = pending.threads
        }
        let frozen = lines
        return Canvas { ctx, size in
            let step = size.width / 5
            for thread in frozen {
                let active = preview?.to == thread.to
                let x = step * (CGFloat(thread.from.rawValue) + 0.5)
                let end = step * (CGFloat(thread.to.rawValue) + 0.5)
                let sign: CGFloat = x < end ? 1 : -1
                let startY: CGFloat = 11
                let h = min(18, 5 + abs(end-x) / step * 2 + (sign < 0 ? 4 : 0))
                let ink = thread.to.tint
                let control = CGPoint(x:(x+end)/2, y:startY-h)
                let origin = CGPoint(x:x+sign*8,y:startY)
                let final = CGPoint(x:end-sign*8,y:startY)
                var wire = Path()
                wire.move(to: origin)
                wire.addQuadCurve(to: final, control: control)
                let style = StrokeStyle(lineWidth: active ? 1.75 : 1.15, lineCap: .round,
                                        dash: thread.contrary ? [3,2] : [])
                ctx.stroke(wire, with:.color(ink.opacity(active ? 1 : preview == nil ? 0.85 : 0.39)), style:style)
                let bead = CGRect(x:final.x-2,y:final.y-2,width:4,height:4)
                ctx.fill(Path(ellipseIn:bead.insetBy(dx:-2,dy:-2)),with:.color(ink.opacity(0.16)))
                ctx.fill(Path(ellipseIn:bead),with:.color(ink))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func seal(_ place: SuiteScene) -> some View {
        let picked = session.room == place
        let hovered = session.relayPreview?.to == place
        let pressed = touch?.from == place
        let bright = picked || hovered || pressed
        let ink = bright ? place.tint : Color.white.opacity(0.84)
        let link = mix.threads.first { $0.to == place }
        return VStack(spacing: 1) {
            ScoreSeal(place: place, ink: ink)
                .frame(width: 23, height: 23)
                .scaleEffect(quiet ? 1 : hovered ? 1.13 : pressed && !travelling ? 0.91 : 1)
                .shadow(color: bright ? ink.opacity(0.49) : .clear, radius: 6)
            Text(place.role)
                .font(.system(size: 11, weight: bright ? .semibold : .medium, design: .serif))
                .lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal, 2)
            Capsule().fill(ink).frame(width: 15, height: 2).opacity(picked ? 1 : 0)
        }
        .padding(.top, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(ink)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(place.name + " · " + place.role)
        .accessibilityValue(link.map { $0.name + " · " + $0.state } ?? "")
        .accessibilityAddTraits(picked ? [.isSelected, .isButton] : .isButton)
        .accessibilityAction { if !picked { session.go(place) } }
        .accessibilityActions {
            ForEach(SuiteScene.allCases.filter { $0 != place }, id: \.rawValue) { target in
                let route = SuiteThread(from: place, to: target)
                Button(route.label(mix)) { join(route) }
            }
        }
    }

    var body: some View {
        GeometryReader { box in
            HStack(spacing: 0) {
                ForEach(SuiteScene.allCases, id: \.rawValue) { place in seal(place) }
            }
            .overlay { wires }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .updating($touching) { _, active, _ in active = true }
                .onChanged { update($0, size: box.size) }
                .onEnded { end($0, size: box.size) })
            .animation(quiet ? nil : .easeOut(duration: 0.16), value: session.relayPreview)
            .animation(quiet ? nil : .easeOut(duration: 0.16), value: session.room)
        }
        .frame(minWidth: 220, maxWidth: wide ? 252 : 346, minHeight: 53, maxHeight: 53)
        .onChange(of: touching) { _, active in if !active && touch != nil { cancel() } }
        .onDisappear { cancel() }
    }
}

/// The same five instruments stay within reach as the camera moves. Only the
/// clock ornament below subscribes to time, keeping the hosting tree at rest.
struct SuiteDeck: View {
    @ObservedObject var session: StarPerformance
    let work: StarSuite
    let wide: Bool
    let short: Bool
    let guidance: String
    let failed: Bool
    let keep: () -> Void
    @Environment(\.accessibilityReduceMotion) private var still

    @State private var travelling = false
    @State private var confirmation: Confirmation?

    private struct Confirmation {
        let id = UUID()
        let room: SuiteScene
        let section: Int
        let text: String
    }

    private var room: SuiteScene { session.room }
    private var tint: Color { room.tint }
    private var seats: some View {
        VoiceBridge(session: session, mix: work.mix, wide: wide, travelling: $travelling, join: join)
    }

    private func report(_ text: String) {
        guard let current = session.work else { return }
        confirmation = Confirmation(room: session.room, section: current.sectionIndex, text: text)
        AccessibilityNotification.Announcement(text).post()
    }

    private func join(_ thread: SuiteThread) {
        session.cross(thread.from, to: thread.to)
        let result = session.work?.mix.threads.first { $0.from == thread.from && $0.to == thread.to }
        let message: String
        if let result {
            message = result.contrary
                ? String(localized: "bridge_flipped", defaultValue: "已反向，再拖一次解开")
                : String(localized: "bridge_added", defaultValue: "已连接，再拖一次反向")
        } else {
            message = String(localized: "bridge_released", defaultValue: "已解开，撤销可恢复")
        }
        report(thread.name + " · " + message)
    }

    private func key(_ symbol: String, _ name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: symbol).font(.system(size: 16, weight: .medium)).frame(height: 18)
                Text(name).font(.system(size: 11, weight: .medium)).lineLimit(1).minimumScaleFactor(0.78)
            }
            .frame(minWidth: 44, maxWidth: .infinity, minHeight: 46)
            .contentShape(Rectangle())
        }
        .buttonStyle(FieldPressStyle())
        .accessibilityLabel(name)
    }

    private var pattern: some View {
        let name = session.writing ? String(localized: "suite_finish", defaultValue: "收笔") : work.mix.label(room)
        let symbol = room == .lake ? (session.writing ? "checkmark" : "pencil.and.outline") :
            room == .house ? "arrow.triangle.2.circlepath" : "waveform"
        return key(symbol, name) {
            session.changePattern()
            if room == .house {
                report(String(localized: "bridge_rotated", defaultValue: "和声从下一朵花开始，撤销可恢复"))
            } else if room == .lake && !session.writing {
                report(String(localized: "bridge_finished", defaultValue: "已收笔，拖灯可改回固定音量"))
            } else if !room.isInstrument, let changed = session.work {
                report(room.role + " · " + changed.mix.label(room))
            }
        }
        .foregroundStyle(session.writing ? Color(red: 1, green: 0.68, blue: 0.48) : tint)
        .accessibilityHint(room.isInstrument ? "" : String(localized: "bridge_pattern", defaultValue: "轻点切换演奏方式"))
    }

    private var tempo: some View {
        Menu {
            ForEach([56, 64, 72, 80, 88, 96, 108, 120], id: \.self) { tempo in
                Button { session.editMix { $0.tempo = tempo } } label: {
                    if tempo == work.mix.tempo { Label("\(tempo) BPM", systemImage: "checkmark") }
                    else { Text("\(tempo) BPM") }
                }
            }
        } label: {
            VStack(spacing: 3) {
                Text(verbatim: String(work.mix.tempo))
                    .font(.system(size: 17, weight: .medium, design: .serif)).monospacedDigit()
                    .frame(height: 18)
                HStack(spacing: 3) {
                    Text(verbatim: "BPM").font(.system(size: 10, weight: .medium)).tracking(0.6)
                    Image(systemName: "chevron.down").font(.system(size: 8, weight: .semibold))
                }
            }
            .frame(minWidth: 44, maxWidth: .infinity, minHeight: 46)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(String(localized: "suite_tempo", defaultValue: "速度"))
        .accessibilityValue("\(work.mix.tempo) BPM")
    }

    private var transport: some View {
        HStack(spacing: 0) {
            key("arrow.uturn.backward", String(localized: "stage_undo", defaultValue: "撤销")) {
                session.undoSuite()
                report(String(localized: "bridge_undone", defaultValue: "已撤销上一步"))
            }
            .disabled(!session.canUndo).opacity(session.canUndo ? 1 : 0.36)
            pattern
            FieldPlayButton(playing: session.playing, title: session.playing
                ? String(localized: "suite_pause", defaultValue: "暂停合奏")
                : String(localized: "suite_play", defaultValue: "开始合奏"), action: session.playTogether)
                .overlay {
                    if session.playing && !still {
                        SuiteClock(session: session, tint: tint).allowsHitTesting(false)
                    }
                }
            tempo
            key("bookmark", String(localized: "bridge_save", defaultValue: "留存"), action: keep)
                .accessibilityLabel(String(localized: "suite_copy", defaultValue: "留存这一版合奏"))
        }
        .frame(minWidth: 236, maxWidth: wide ? 266 : 338)
    }

    private var caption: String {
        if session.blocked || failed { return guidance }
        if let route = session.relayPreview { return route.label(work.mix) }
        if travelling { return String(localized: "bridge_cancel", defaultValue: "拖到另一声部，或松手取消") }
        if session.exchangeTarget != nil {
            return room == .house ? String(localized: "relay_swap", defaultValue: "松手交换两朵花的和声")
                : String(localized: "relay_swell", defaultValue: "松手让两盏灯轮流领奏")
        }
        if session.writing { return String(localized: "suite_drawing", defaultValue: "拖灯记下起伏，下一轮会照着演奏。点收笔结束") }
        if let part = session.focus, room == .lake { return SuiteScene.allCases[part].role }
        if room == .reef && (session.reef.duetPreview != nil || session.reef.beats != nil || session.reef.removing) {
            return guidance
        }
        if let confirmation, confirmation.room == room, confirmation.section == work.sectionIndex {
            return confirmation.text
        }
        if room == .atlas || room == .rail {
            if !session.solved || session.bell != nil || session.ornament != nil { return guidance }
        }
        if session.showDiscovery { return session.discoveryText }
        if let link = work.mix.threads.first(where: { $0.to == room }) {
            return link.name + " · " + link.state
        }
        return room.tip
    }

    private var cue: some View {
        Text(caption)
            .font(.system(size: short || wide ? 12 : 13, weight: .medium))
            .foregroundStyle(session.relayPreview == nil ? Color.white.opacity(0.91) : tint)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.8)
    }

    var body: some View {
        Group {
            if wide && !short {
                HStack(spacing: 4) {
                    seats
                    VStack(spacing: 3) {
                        Text(room.name).font(.system(size: 15, weight: .medium, design: .serif))
                            .foregroundStyle(tint).lineLimit(1)
                        cue
                    }
                    .frame(maxWidth: .infinity)
                    transport
                }
            } else if wide {
                VStack(spacing: 1) {
                    cue
                    HStack(spacing: 4) {
                        seats
                        Spacer(minLength: 0)
                        transport
                    }
                }
            } else {
                VStack(spacing: short ? 0 : 5) {
                    HStack(spacing: 9) {
                        Text(room.name).font(.system(size: short ? 16 : 19, weight: .medium, design: .serif))
                            .foregroundStyle(tint).layoutPriority(1)
                        Text(verbatim: "·").opacity(0.55)
                        Text(work.source.title).font(.system(size: 14, design: .serif)).opacity(0.87)
                    }
                    .lineLimit(1).minimumScaleFactor(0.72)
                    cue
                    seats
                    transport
                }
            }
        }
        .buttonStyle(.plain)
        .task(id: confirmation?.id) {
            guard let current = confirmation else { return }
            do { try await Task.sleep(for: .seconds(4)) } catch { return }
            if confirmation?.id == current.id { confirmation = nil }
        }
        .shadow(color: .black.opacity(0.8), radius: 4, y: 1)
    }
}

private struct SuiteClock: View {
    let session: StarPerformance
    let tint: Color

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.125)) { _ in
            Circle().trim(from: 0, to: session.suitePhase).stroke(tint, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(-90)).frame(width: 54, height: 54)
        }
        .accessibilityHidden(true)
    }
}

extension SuiteVoicing {
    var title: String {
        switch self {
        case .answer: String(localized: "form_answer", defaultValue: "应答")
        case .canon: String(localized: "form_canon", defaultValue: "追逐")
        case .nocturne: String(localized: "form_night", defaultValue: "夜曲")
        case .reprise: String(localized: "form_reprise", defaultValue: "归来")
        }
    }
}

struct SuiteRibbon: View {
    @ObservedObject var session: StarPerformance
    let work: StarSuite
    @GestureState private var preview: Int?
    private var tint: Color { session.room.tint }
    private var theme: String { String(localized: "form_theme", defaultValue: "主题") }
    private var sectionTitle: String { String(localized: "form_edit", defaultValue: "编排乐段") }
    private var index: Int { min(preview ?? work.sectionIndex, work.sectionCount - 1) }

    private var strip: some View {
        let pages = work.pages
        let count = pages.count
        let name = pages[index].voicing?.title ?? theme
        let position = "\(index + 1) / \(count)"
        return GeometryReader { box in
            let width = box.size.width / CGFloat(count)
            let pageAt: (CGPoint) -> Int? = { point in
                guard width > 0, (-12...box.size.height+12).contains(point.y),
                      (0..<box.size.width).contains(point.x) else { return nil }
                return min(count - 1, Int(point.x / width))
            }
            VStack(spacing: 1) {
                Canvas { ctx, size in
                    for (i, page) in pages.enumerated() {
                        let start = CGFloat(i) * width
                        let selected = i == index
                        let color = selected ? tint : Color.white.opacity(0.59)
                        let base = CGRect(x: start + 2, y: size.height - 2, width: max(0, width - 4), height: selected ? 1.5 : 0.6)
                        ctx.fill(Path(roundedRect: base, cornerRadius: 1), with: .color(color.opacity(selected ? 1 : 0.6)))
                        let notes = page.source.score.notes
                        let low = notes.map(\.midi).min() ?? 0
                        let span = CGFloat(max(5, (notes.map(\.midi).max() ?? 0) - low))
                        let samples = min(notes.count, max(2, Int(width / 3)))
                        for j in 0..<samples {
                            let offset = j * (notes.count - 1) / max(1, samples - 1)
                            let n = notes[page.mix.shapes[0] == 1 ? notes.count - offset - 1 : offset]
                            let x = start + 3 + (CGFloat(j) + 0.5) / CGFloat(samples) * max(0, width - 6)
                            let pitch = CGFloat(n.midi - low) / span
                            let y = 2 + (page.mix.shapes[0] == 2 ? pitch : 1 - pitch) * (size.height - 9)
                            let r = CGFloat(n.strength) * 0.62 + (selected ? 0.96 : 0.65)
                            ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2*r, height: 2*r)), with: .color(color))
                        }
                    }
                }.frame(height: 18)
                HStack(spacing: 4) {
                    if !pages[index].mix.threads.isEmpty { Image(systemName: "point.3.connected.trianglepath.dotted").font(.system(size: 11)) }
                    if session.repeatPage { Image(systemName: "repeat.1").font(.system(size: 10)) }
                    Text(name).font(.system(size: 13, weight: .semibold, design: .serif))
                    Text(verbatim: position).font(.system(size: 10).monospacedDigit()).opacity(0.82)
                }.foregroundStyle(Color.white).shadow(color: .black.opacity(0.86), radius: 2, y: 1)
            }
            .frame(height: 44)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .updating($preview) { value, page, _ in page = pageAt(value.location) }
                .onEnded { value in
                    if let page = pageAt(value.location) { session.turn(to: page) }
                })
        }
        .frame(maxWidth: 400, minHeight: 44, maxHeight: 44)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(position)
        .accessibilityHint(String(localized: "bridge_scrub", defaultValue: "上下轻扫切换乐段"))
        .accessibilityAdjustableAction { direction in
            session.turn(to: index + (direction == .increment ? 1 : -1))
        }
    }

    private var menu: some View {
        Menu {
            if !work.mix.threads.isEmpty {
                Button(action: session.clearThreads) {
                    Label(String(localized: "relay_clear", defaultValue: "解开这一段的所有应答"), systemImage: "scissors")
                }
            }
            if work.sectionCount > 1 {
                Button(action: session.loopPage) {
                    Label(session.repeatPage ? String(localized: "form_all", defaultValue: "整曲循环") :
                            String(localized: "form_loop", defaultValue: "只循环这一段"),
                          systemImage: session.repeatPage ? "repeat" : "repeat.1")
                }
            }
            if work.sectionCount < StarSuite.sectionLimit {
                Button {
                    var next = work.arranging(nil)
                    next.source = work.followingCut
                    session.replace(work.appending(next))
                } label: {
                    Label(work.source.track == nil ? String(localized: "form_reply", defaultValue: "接上倒奏的旋律") :
                            String(localized: "form_continue", defaultValue: "续写原曲的下一句"), systemImage: "text.append")
                }
                Button { session.replace(work.appending(work)) } label: {
                    Label(String(localized: "form_copy", defaultValue: "复制这段到曲尾"), systemImage: "plus.square.on.square")
                }
            }
            Menu(String(localized: "form_voice", defaultValue: "这一段的织体")) {
                Button { session.replace(work.arranging(nil)) } label: {
                    if work.voicing == nil { Label(theme, systemImage: "checkmark") }
                    else { Text(theme) }
                }
                ForEach(SuiteVoicing.allCases, id: \.rawValue) { v in
                    Button { session.replace(work.arranging(v)) } label: {
                        if v == work.voicing { Label(v.title, systemImage: "checkmark") }
                        else { Text(v.title) }
                    }
                }
            }
            if work.sectionCount > 1 {
                Divider()
                Button { session.replace(work.moving(by: -1)) } label: {
                    Label(String(localized: "form_left", defaultValue: "前移一段"), systemImage: "arrow.left")
                }.disabled(work.sectionIndex == 0)
                Button { session.replace(work.moving(by: 1)) } label: {
                    Label(String(localized: "form_right", defaultValue: "后移一段"), systemImage: "arrow.right")
                }.disabled(work.sectionIndex == work.sectionCount - 1)
                Button(role: .destructive) { session.replace(work.removingSection()) } label: {
                    Label(String(localized: "form_remove", defaultValue: "移除这一段"), systemImage: "minus.circle")
                }
            }
        } label: {
            Image(systemName: "slider.horizontal.3").font(.system(size: 16, weight: .medium))
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }.accessibilityLabel(sectionTitle)
    }

    var body: some View {
        HStack(spacing: 0) {
            if work.sectionCount == 1 {
                Button(action: session.compose) {
                    HStack(spacing: 4) {
                        Image(systemName: "music.quarternote.3")
                            .font(.system(size: 13))
                        Text(String(localized: "form_expand", defaultValue: "谱成一曲"))
                            .font(.system(size: 15, weight: .medium, design: .serif))
                    }
                    .foregroundStyle(tint)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(FieldPressStyle())
            } else { strip }
            Spacer(minLength: 4)
            menu
            Button(action: session.perform) {
                HStack(spacing: 5) {
                    Image(systemName: "play.rectangle").font(.system(size: 16, weight: .medium))
                    Text(String(localized: "bridge_play_all", defaultValue: "演出"))
                        .font(.system(size: 13, weight: .medium, design: .serif))
                        .lineLimit(1).minimumScaleFactor(0.84)
                }
                .frame(minHeight: 44).padding(.horizontal, 5).contentShape(Rectangle())
            }
            .buttonStyle(FieldPressStyle())
            .accessibilityLabel(String(localized: "form_perform", defaultValue: "全屏演奏整首作品"))
        }
        .frame(maxWidth: 544)
    }
}

struct RecitalCurtain: View {
    let stop: () -> Void
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var visible = true
    private var hint: String { String(localized: "form_exit", defaultValue: "轻触画面，回到乐谱") }
    var body: some View {
        Button(action: stop) {
            Color.clear.contentShape(Rectangle()).ignoresSafeArea()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(hint)
        .overlay(alignment: .bottom) {
            Text(hint).font(.system(size: 13, design: .serif)).tracking(1)
                .shadow(color: .black, radius: 4, y: 1)
                .padding(.bottom, 32).opacity(visible ? 0.86 : 0)
                .allowsHitTesting(false).accessibilityHidden(true)
        }
        .task {
            do { try await Task.sleep(for: .seconds(2.5)) } catch { return }
            withAnimation(still ? nil : .easeOut(duration: 0.65)) { visible = false }
        }
    }
}
