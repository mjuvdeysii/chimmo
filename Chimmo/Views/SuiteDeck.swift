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
        case .atlas: return String(localized: "suite_a_tip", defaultValue: "轻点星辰，给旋律添上琶音或低声回响")
        case .rail: return String(localized: "suite_r_tip", defaultValue: "沿轨道挂风铃，轻点车站换节拍")
        case .reef: return String(localized: "suite_d_tip", defaultValue: "把水母牵到另一朵上，听它隔半拍回应")
        case .house: return String(localized: "suite_h_tip", defaultValue: "一花一小节，点按换和弦，上下滑动让花开合")
        case .lake: return String(localized: "suite_l_tip", defaultValue: "上下推灯调音量，轻点静音，再点恢复")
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

    private var room: SuiteScene { session.room }
    private var tint: Color { room.tint }

    private var seats: some View {
        HStack(spacing: 0) {
            ForEach(SuiteScene.allCases, id: \.rawValue) { place in
                let selected = room == place
                Button { session.go(place) } label: {
                    VStack(spacing: 4) {
                        Image(systemName: place.symbol)
                            .font(.system(size: selected ? 18 : 16, weight: .medium))
                            .frame(height: 20)
                            .shadow(color: selected ? tint.opacity(0.55) : .clear, radius: 7)
                        if !wide {
                            Text(place.role).font(.system(size: 11, weight: .medium, design: .serif))
                                .tracking(0.5).lineLimit(1).minimumScaleFactor(0.7)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
                    .foregroundStyle(selected ? tint : .white.opacity(0.77))
                }
                .accessibilityLabel(place.name + " · " + place.role)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }.frame(maxWidth: wide ? 256 : 346)
    }

    @ViewBuilder private var pattern: some View {
        let name = session.writing ? String(localized: "suite_finish", defaultValue: "收笔") : work.mix.label(room)
        Button(action: session.changePattern) {
            VStack(spacing: 3) {
                Image(systemName: room == .lake ? (session.writing ? "stop.circle" : "pencil.and.outline") :
                        room == .house ? "arrow.triangle.2.circlepath" : "waveform")
                    .font(.system(size: 16, weight: .medium)).frame(height: 18)
                Text(name).font(.system(size: 10, weight: .medium)).minimumScaleFactor(0.6).lineLimit(1)
            }
            .foregroundStyle(session.writing ? Color(red: 1, green: 0.58, blue: 0.4) : tint)
            .frame(width: 53, height: 44).contentShape(Rectangle())
        }
        .accessibilityLabel(name)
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
            VStack(spacing: 2) {
                Text(verbatim: String(work.mix.tempo))
                    .font(.system(size: 17, weight: .medium, design: .serif)).monospacedDigit()
                Text(verbatim: "BPM").font(.system(size: 9, weight: .medium)).tracking(1.2)
            }
            .frame(width: 46, height: 44).contentShape(Rectangle())
        }.accessibilityLabel(String(localized: "suite_tempo", defaultValue: "速度"))
    }

    private var transport: some View {
        HStack(spacing: 0) {
            SkyButton("arrow.uturn.backward", String(localized: "stage_undo", defaultValue: "撤销"),
                      action: session.undoSuite).disabled(!session.canUndo).opacity(session.canUndo ? 1 : 0.33)
            Spacer(minLength: 0)
            pattern
            Spacer(minLength: 0)
            Button(action: session.playTogether) {
                ZStack {
                    Circle().fill(LinearGradient(colors: [.white, tint], startPoint: .topLeading,
                                                  endPoint: .bottomTrailing))
                        .shadow(color: tint.opacity(0.27), radius: 9)
                        .frame(width: 42, height: 42)
                    if session.playing && !still {
                        SuiteClock(session: session, tint: tint)
                    }
                    Image(systemName: session.playing ? "pause.fill" : "play.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color(red: 0.04, green: 0.11, blue: 0.16))
                        .offset(x: session.playing ? 0 : 1)
                }.frame(width: 54, height: 54).contentShape(Rectangle())
            }
            .accessibilityLabel(session.playing ? String(localized: "suite_pause", defaultValue: "暂停合奏") :
                                    String(localized: "suite_play", defaultValue: "开始合奏"))
            Spacer(minLength: 0)
            tempo
            Spacer(minLength: 0)
            SkyButton("bookmark", String(localized: "suite_copy", defaultValue: "留存这一版合奏"), action: keep)
        }
        .frame(maxWidth: wide ? 266 : 338)
    }

    private var caption: String {
        if session.blocked || failed { return guidance }
        if session.writing { return String(localized: "suite_drawing", defaultValue: "拖灯记下起伏，下一轮会照着演奏。点收笔结束") }
        if let part = session.focus, room == .lake { return SuiteScene.allCases[part].role }
        if room == .atlas || room == .rail {
            if !session.solved || session.bell != nil || session.ornament != nil { return guidance }
        }
        if room == .reef && (session.reef.duetPreview != nil || session.reef.beats != nil) { return guidance }
        return room.tip
    }

    var body: some View {
        Group {
            if wide {
                HStack(spacing: 4) {
                    seats
                    Spacer(minLength: 0)
                    if !short {
                        Text(failed || session.blocked || session.writing ? caption : room.name)
                            .font(.system(size: failed || session.writing ? 11 : 15, design: .serif))
                            .lineLimit(2).minimumScaleFactor(0.65)
                    }
                    Spacer(minLength: 0)
                    transport
                }
            } else {
                VStack(spacing: short ? 0 : 6) {
                    HStack(spacing: 9) {
                        Text(room.name).font(.system(size: short ? 16 : 19, weight: .medium, design: .serif))
                            .foregroundStyle(tint).layoutPriority(1)
                        Text(verbatim: "·").opacity(0.55)
                        Text(work.source.title).font(.system(size: 14, design: .serif)).opacity(0.87)
                    }
                    .lineLimit(1).minimumScaleFactor(0.72)
                    Text(caption).font(.system(size: short ? 11 : 12)).opacity(0.84)
                        .lineLimit(1).minimumScaleFactor(0.67)
                    seats
                    transport
                }
            }
        }
        .buttonStyle(.plain)
        .shadow(color: .black.opacity(0.8), radius: 4, y: 1)
    }
}

private struct SuiteClock: View {
    let session: StarPerformance
    let tint: Color

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.125)) { _ in
            Circle().trim(from: 0, to: session.suitePhase).stroke(tint, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(-90)).frame(width: 49, height: 49)
        }
        .accessibilityHidden(true)
    }
}
