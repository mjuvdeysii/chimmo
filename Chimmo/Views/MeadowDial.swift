import SwiftUI

/// The same arc sets minutes while idle and follows the travelling light while
/// running. Keep drags local until lift, so they never start or reset 60 timers.
struct MeadowDial: View {
    @ObservedObject var vm: ResonanceViewModel
    let accent: Color
    let wide: Bool
    @State private var draft: Int?
    @GestureState private var dragging = false

    private var running: Bool {
        vm.tidestoneMode == .whiteNoise ? vm.isResonancePlaying : vm.tidestonePhase.isRunning
    }

    private var legend: String {
        if vm.tidestoneMode == .whiteNoise { return vm.washKind.title }
        if let draft { return String(format: String(localized: "wind_mins", defaultValue: "%d 分钟"), draft) }
        if vm.isTimedFocusActive { return concertTime(Double(vm.tidestoneRemainingSeconds)) }
        return String(format: String(localized: "wind_mins", defaultValue: "%d 分钟"), vm.tidestoneFocusMinutes)
    }

    private var times: some View {
        Menu {
            ForEach([5, 10, 15, 20, 30, 45, 60, 90, 120, 180], id: \.self) { m in
                Button(String(format: String(localized: "wind_mins", defaultValue: "%d 分钟"), m)) {
                    vm.setSleepTimer(minutes: m)
                }
            }
            if vm.sleepTimerMinutes != nil {
                Button(String(localized: "wind_timer_off", defaultValue: "关闭定时")) {
                    vm.setSleepTimer(minutes: nil)
                }
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "moon.zzz")
                if vm.sleepTimerMinutes != nil {
                    Text(concertTime(Double(vm.sleepRemainingSeconds))).monospacedDigit()
                } else {
                    Text(String(localized: "wind_sleep", defaultValue: "定时停止"))
                }
            }.frame(minHeight: 44)
        }
    }

    var body: some View {
        VStack(spacing: wide ? 0 : 6) {
            HStack(spacing: 6) {
                ForEach(TidestoneMode.allCases) { mode in
                    Button {
                        if vm.tidestoneMode != mode { vm.selectTidestoneMode(mode) }
                    } label: {
                        Text(mode.shortTitle).frame(minWidth: 42, minHeight: 44)
                            .foregroundStyle(vm.tidestoneMode == mode ? accent : .white.opacity(0.77))
                    }
                    .accessibilityAddTraits(vm.tidestoneMode == mode ? .isSelected : [])
                }
                Spacer(minLength: 0)
                times
            }
            .font(.system(size: 14, weight: .medium))
            if vm.tidestoneMode == .focus {
                arc.frame(height: wide ? 48 : 78)
            } else if vm.tidestoneMode == .pomodoro {
                HStack {
                    ForEach(TidestonePomodoroPreset.all) { preset in
                        Button {
                            vm.selectPomodoroPreset(preset)
                        } label: {
                            Text(preset.badgeLabel).font(.system(.title3, design: .serif))
                                .foregroundStyle(vm.tidestonePomodoroPresetID == preset.id ? accent : .white)
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .accessibilityLabel(preset.detailLabel)
                    }
                }
            }
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(legend).font(.system(size: 24, design: .serif)).monospacedDigit()
                    if vm.tidestoneMode == .pomodoro {
                        Text("\(vm.pomodoroCycleIndex) / \(vm.totalPomodoroCycles)   ·   \(vm.tidestoneStageHeadline)")
                    } else {
                        Text(vm.tidestoneMode == .focus && !vm.isTimedFocusActive
                             ? String(localized: "sky_dial", defaultValue: "沿弧线滑动，选 1 至 180 分钟")
                             : vm.tidestoneStageHeadline)
                    }
                }.font(.caption).foregroundStyle(accent)
                Spacer(minLength: 0)
                if vm.canUndoTidestoneReset {
                    SkyButton("arrow.uturn.backward", String(localized: "stage_undo", defaultValue: "撤销"),
                              action: vm.undoResetTidestone)
                } else if vm.tidestoneMode != .whiteNoise {
                    SkyButton("arrow.counterclockwise", String(localized: "stage_reset", defaultValue: "重来"),
                              action: vm.resetTidestoneToFullTide)
                }
                if vm.tidestoneMode == .pomodoro && vm.tidestonePhase.isRunning {
                    SkyButton("forward.end", String(localized: "sky_skip", defaultValue: "跳至下一段"),
                              action: vm.advanceTidestonePhase)
                }
                SkyButton(running ? "pause.fill" : "play.fill", running
                          ? String(localized: "sky_pause", defaultValue: "暂停计时")
                          : String(localized: "sky_start", defaultValue: "开始计时"), action: vm.toggleTidestoneSession)
                    .background(accent.opacity(0.17), in: Circle())
            }
        }
        .frame(maxWidth: 444)
        .lineLimit(1).minimumScaleFactor(0.64)
        .onChange(of: dragging) { _, active in if !active { draft = nil } }
    }

    private var arc: some View {
        let locked = vm.isTimedFocusActive
        let progress = locked ? vm.tidestoneEbbProgress : Double((draft ?? vm.tidestoneFocusMinutes) - 1) / 179
        return GeometryReader { geo in
            let width = max(1, geo.size.width - 32)
            Canvas { context, size in
                func point(_ u: Double) -> CGPoint {
                    CGPoint(x: 16 + width * u, y: size.height - 14 - (size.height - 29) * sin(.pi * u))
                }
                var orbit = Path()
                for i in 0...120 {
                    let pt = point(Double(i) / 120)
                    if i == 0 { orbit.move(to: pt) } else { orbit.addLine(to: pt) }
                    if i.isMultiple(of: 2) {
                        let r: Double = i.isMultiple(of: 10) ? 1.7 : 0.62
                        context.fill(Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y + 6 - r, width: 2*r, height: 2*r)),
                                     with: .color(.white.opacity(0.78)))
                    }
                }
                context.stroke(orbit, with: .linearGradient(Gradient(colors: [accent, .white, .orange]),
                               startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0)), lineWidth: 0.8)
                let center = point(progress)
                let glow = Path(ellipseIn: CGRect(x: center.x - 32, y: center.y - 32, width: 64, height: 64))
                context.fill(glow, with: .radialGradient(Gradient(colors: [.orange.opacity(0.65), .clear]),
                                                         center: center, startRadius: 3, endRadius: 32))
                let sun = Path(ellipseIn: CGRect(x: center.x - 7, y: center.y - 7, width: 14, height: 14))
                context.fill(sun, with: .color(Color(red: 1, green: 0.91, blue: 0.63)))
                context.stroke(sun, with: .color(.white), lineWidth: 1)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .updating($dragging) { _, state, _ in state = true }
                .onChanged { value in
                    guard !locked else { return }
                    let minutes = 1 + Int((179 * min(1, max(0, (value.location.x - 16) / width))).rounded())
                    if draft != minutes, minutes.isMultiple(of: 5), vm.hapticsEnabled {
                        AcousticHapticsEngine.shared.playScrubTick()
                    }
                    draft = minutes
                }
                .onEnded { _ in
                    if let draft, !locked { vm.setFocusDuration(minutes: draft) }
                    draft = nil
                })
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(vm.tidestoneMode.title)
        .accessibilityValue(legend)
        .accessibilityAdjustableAction { direction in
            if !locked { vm.setFocusDuration(minutes: vm.tidestoneFocusMinutes + (direction == .increment ? 1 : -1)) }
        }
    }
}

struct MeadowKeys: View {
    @ObservedObject var vm: ResonanceViewModel
    @ObservedObject var session: StarPerformance
    let accent: Color
    let done: (StarCut) -> Void
    @State private var choir = MeadowChoir()
    @State private var struck: Int?
    @State private var stroke = 0
    @Environment(\.accessibilityReduceMotion) private var still
    private var music: MeadowChoir { choir.notes.isEmpty ? .welcome(vm.activeTrackDocument) : choir }
    private var clip: StarCut { StarCut(score: music.score, track: nil, sketch: nil, offset: 0) }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                SkyButton("arrow.uturn.backward", String(localized: "stage_undo", defaultValue: "撤销")) {
                    session.stopListening()
                    choir.undo()
                }.disabled(choir.notes.isEmpty)
                Spacer()
                Text(choir.notes.isEmpty ? String(localized: "sky_choir", defaultValue: "敲一串音，放到天上")
                     : String(format: String(localized: "loom_step", defaultValue: "第 %d 音"), choir.notes.count))
                    .font(.subheadline).lineLimit(1).minimumScaleFactor(0.65)
                Spacer()
                SkyButton("arrow.up.right", String(localized: "sky_send", defaultValue: "放上天空")) { done(clip) }
                    .foregroundStyle(accent)
            }
            TimelineView(.animation(minimumInterval: 1 / 16, paused: !session.listeningToCut || still)) { _ in
                let notes = music.notes
                let head = session.selectionTime ?? -1
                let sounding = notes.last { $0.time <= head }.map { Int(($0.x * 8).rounded()) }
                let live = session.listeningToCut && !still ? sounding : struck
                GeometryReader { geo in
                    let slot = geo.size.width / CGFloat(ChimmoMember.allCases.count)
                    let scale = min(1, slot / 58)
                    HStack(spacing: 0) {
                        ForEach(ChimmoMember.allCases) { member in
                            Button {
                                let now = CACurrentMediaTime()
                                if let note = choir.press(member.degree, in: vm.activeTrackDocument, at: now) {
                                    session.playKey(note)
                                    struck = member.degree
                                    stroke += 1
                                }
                            } label: {
                                VStack(spacing: 4) {
                                    ChimmoFigureView(member: member, isNight: true,
                                        isMinor: vm.activeTrackDocument.scaleMode.isMinorFlavored,
                                        isSinging: live == member.degree, focusedDegree: live, time: max(0, head))
                                        .scaleEffect(scale)
                                        .frame(width: slot, height: 64 * scale)
                                        .offset(y: live == member.degree && !still ? -5 : 0)
                                    Text(member.solfege).font(.caption2)
                                }
                                .frame(width: slot).frame(minHeight: 60).contentShape(Rectangle())
                            }
                            .accessibilityLabel("\(member.localizedName) · \(member.solfege)")
                        }
                    }
                }.frame(height: 84)
            }
            HStack {
                SkyButton(session.listeningToCut ? "stop.fill" : "play.fill", session.listeningToCut
                          ? String(localized: "stage_stop", defaultValue: "停止")
                          : String(localized: "stage_play", defaultValue: "演奏")) { session.hear(clip) }
                Canvas { context, size in
                    let notes = music.notes
                    for (i, note) in notes.enumerated() {
                        let x = 3 + (size.width - 6) * Double(i) / Double(max(7, notes.count - 1))
                        let y = size.height * (0.08 + 0.84 * (note.x - 0.125) / 0.75)
                        let place = CGRect(x: x - 2, y: size.height - y - 2, width: 4, height: 4)
                        context.fill(Path(ellipseIn: place), with: .color(accent))
                    }
                }.frame(height: 32)
                SkyButton("arrow.counterclockwise", String(localized: "stage_reset", defaultValue: "重来")) {
                    session.stopListening()
                    choir = MeadowChoir()
                }
            }
        }
        .frame(maxWidth: 492)
        .task(id: stroke) {
            do { try await Task.sleep(for: .milliseconds(340)) } catch { return }
            struck = nil
        }
        .onChange(of: music.score, initial: true) { _, score in session.projectKeys(score) }
        .onDisappear {
            session.projectKeys(nil)
            session.stopListening()
        }
    }
}
