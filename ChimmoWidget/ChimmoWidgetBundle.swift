import AppIntents
import SwiftUI
import WidgetKit
#if canImport(ActivityKit)
import ActivityKit
#endif

@main
struct ChimmoWidgetBundle: WidgetBundle {
    var body: some Widget {
        TidestoneHomeWidget()
        TidestoneLockWidget()
        #if canImport(ActivityKit)
        TidestoneLiveActivity()
        #endif
        TidestoneWhiteNoiseControl()
        TidestoneFocusControl()
    }
}

// MARK: - Timeline Entry & Provider

struct TidestoneWidgetEntry: TimelineEntry {
    let date: Date
    let state: TidestoneSharedState

    var ebbProgress: Double {
        state.ebbProgress(at: date)
    }

    var stage: TidestoneStage {
        state.stage(at: date)
    }

    var statusBadge: String {
        state.statusBadgeText(at: date)
    }

    var nextModeEnum: TidestoneModeAppEnum {
        switch state.mode {
        case .focus: return .pomodoro
        case .pomodoro: return .whiteNoise
        case .whiteNoise: return .focus
        }
    }
}

struct TidestoneTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> TidestoneWidgetEntry {
        TidestoneWidgetEntry(
            date: .now,
            state: TidestoneSharedState(
                mode: .pomodoro,
                phase: .runningEbb,
                focusMinutes: 25,
                restMinutes: 5,
                manualScrubProgress: 0.56,
                washRawValue: TidestoneWashDescriptor.kilnOvertone.rawValue,
                isPlayingAudio: true
            )
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (TidestoneWidgetEntry) -> Void) {
        let now = Date()
        let loaded = TidestoneSharedStore.load()
        completion(TidestoneWidgetEntry(date: now, state: loaded))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TidestoneWidgetEntry>) -> Void) {
        let now = Date()
        let state = TidestoneSharedStore.load()
        let dates = state.widgetTimelineDates(from: now)
        let entries = dates.map { TidestoneWidgetEntry(date: $0, state: state) }
        let nextReload: Date = {
            if let endDate = state.activePhaseEndDate, endDate > now {
                return endDate.addingTimeInterval(2)
            }
            return now.addingTimeInterval(30 * 60)
        }()
        completion(Timeline(entries: entries, policy: .after(nextReload)))
    }
}

// MARK: - Container Background Respecting FullColor & StandBy / Tinted Modes

private struct TidestoneWidgetPaperBackground: View {
    let isNight: Bool
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let night = isNight || (scheme == .dark)
        if renderingMode == .fullColor {
            if night {
                Color(.sRGB, red: 16 / 255.0, green: 23 / 255.0, blue: 24 / 255.0, opacity: 1.0)
            } else {
                Color(.sRGB, red: 248 / 255.0, green: 246 / 255.0, blue: 237 / 255.0, opacity: 1.0)
            }
        } else {
            Color.clear
        }
    }
}

// MARK: - 1. Home Screen & StandBy Interactive Widget (Small / Medium / Large)

struct TidestoneHomeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "tidestone.home", provider: TidestoneTimelineProvider()) { entry in
            TidestoneHomeWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    TidestoneWidgetPaperBackground(isNight: entry.state.isNightAppearance)
                }
        }
        .configurationDisplayName(String(localized: "ts_widget_home_name", defaultValue: "石候 · 潮汐与白噪音"))
        .description(String(localized: "ts_widget_home_desc", defaultValue: "三块礁石读出一段时间。直接在桌面或待机屏开始退潮专注、番茄循环或切换离线自然白噪音。"))
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

private struct TidestoneHomeWidgetView: View {
    let entry: TidestoneWidgetEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme

    private var isNight: Bool {
        entry.state.isNightAppearance || scheme == .dark
    }

    private var pal: TidestonePrintColors {
        TidestonePrintColors(isNight: isNight)
    }

    private var primaryInk: Color {
        pal.color(isNight ? 0xECEBE4 : 0x223630)
    }

    private var secondaryInk: Color {
        pal.color(isNight ? 0x9BA69E : 0x565F57)
    }

    private var seaAccent: Color {
        pal.color(isNight ? 0x7ECBC5 : 0x244D49)
    }

    private var rustAccent: Color {
        pal.color(pal.chopRustHex)
    }

    private var chipSurface: Color {
        pal.color(isNight ? 0x1A2526 : 0xEAE8DD)
    }

    private var contrastOnAccent: Color {
        pal.color(isNight ? 0x090E0F : 0xFAF8F1)
    }

    private var isActiveSession: Bool {
        entry.state.mode == .whiteNoise ? entry.state.isPlayingAudio : entry.state.phase.isRunning
    }

    var body: some View {
        switch family {
        case .systemSmall:
            smallFace
        case .systemLarge:
            largeFace
        default:
            mediumFace
        }
    }

    // Small Face: Framed woodcut plate + stage reading + 1-tap interactive Play/Pause
    private var smallFace: some View {
        VStack(spacing: 8) {
            Link(destination: TidestoneLinks.fullScreen) {
                TidestonePlateCanvasView(
                    ebbProgress: entry.ebbProgress,
                    isNight: isNight,
                    wash: entry.state.washDescriptor,
                    isPlaying: false,
                    compactDetail: true,
                    deckledClip: true
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(entry.statusBadge)
                        .font(.system(size: 13, weight: .bold, design: .serif))
                        .foregroundStyle(primaryInk)
                        .lineLimit(1)
                    Text("\(entry.state.mode.shortTitle) · \(entry.state.washDescriptor.title)")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(secondaryInk)
                        .lineLimit(1)
                }

                Spacer(minLength: 2)

                Button(intent: ToggleTidestonePlaybackIntent()) {
                    Image(systemName: isActiveSession ? "pause.fill" : "play.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(contrastOnAccent)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(isActiveSession ? rustAccent : seaAccent))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(11)
        .widgetURL(TidestoneLinks.fullScreen)
    }

    // Medium Face: Left woodcut print (taps to Full-Screen) + Right interactive calm desk console
    private var mediumFace: some View {
        HStack(spacing: 12) {
            Link(destination: TidestoneLinks.fullScreen) {
                ZStack(alignment: .bottomTrailing) {
                    TidestonePlateCanvasView(
                        ebbProgress: entry.ebbProgress,
                        isNight: isNight,
                        wash: entry.state.washDescriptor,
                        isPlaying: false,
                        compactDetail: true,
                        deckledClip: true
                    )
                    TidestoneArtistChopView(size: 15, isNight: isNight)
                        .padding(6)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 5) {
                    TidestoneThreeStonesGlyph(
                        exposedCount: entry.stage.exposedStoneCount,
                        accent: seaAccent,
                        submergedColor: secondaryInk.opacity(0.28)
                    )
                    .frame(width: 18, height: 13)

                    Text(entry.statusBadge)
                        .font(.system(size: 15, weight: .bold, design: .serif))
                        .foregroundStyle(primaryInk)
                        .lineLimit(1)

                    Spacer(minLength: 2)
                }

                Text(entry.stage.compactReading)
                    .font(.system(size: 11.5, weight: .regular, design: .serif))
                    .foregroundStyle(secondaryInk)
                    .lineLimit(1)

                Spacer(minLength: 2)

                // Interactive Row 1: Switch Mode + Cycle White Noise
                HStack(spacing: 6) {
                    Button(intent: SwitchTidestoneModeIntent(targetMode: entry.nextModeEnum)) {
                        Text(entry.state.mode.shortTitle)
                            .font(.system(size: 11, weight: .bold, design: .serif))
                            .foregroundStyle(primaryInk)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(chipSurface))
                    }
                    .buttonStyle(.plain)

                    Button(intent: CycleTidestoneSoundIntent()) {
                        HStack(spacing: 3) {
                            Image(systemName: entry.state.washDescriptor.symbolName)
                                .font(.system(size: 10, weight: .semibold))
                            Text(entry.state.washDescriptor.title)
                                .font(.system(size: 11, weight: .bold, design: .serif))
                                .lineLimit(1)
                        }
                        .foregroundStyle(primaryInk)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(chipSurface))
                    }
                    .buttonStyle(.plain)
                }

                // Interactive Row 2: Primary Start/Pause Tide Button
                Button(intent: ToggleTidestonePlaybackIntent()) {
                    HStack(spacing: 5) {
                        Image(systemName: isActiveSession ? "pause.fill" : "play.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text(isActiveSession
                             ? String(localized: "action_pause", defaultValue: "暂停")
                             : (entry.state.mode == .whiteNoise
                                ? String(localized: "ts_begin_wn", defaultValue: "开启白噪音")
                                : String(localized: "ts_begin_ebb", defaultValue: "开始退潮")))
                            .font(.system(size: 12, weight: .bold, design: .serif))
                            .lineLimit(1)
                    }
                    .foregroundStyle(contrastOnAccent)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(isActiveSession ? rustAccent : seaAccent))
                }
                .buttonStyle(.plain)
            }
            .frame(width: 142)
        }
        .padding(12)
        .widgetURL(TidestoneLinks.fullScreen)
    }

    // Large Face: Full Editorial Mounted Print + Mini Tide Ruler + 3-Mode & Soundscape Interactive Console
    private var largeFace: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline) {
                HStack(spacing: 6) {
                    Text(String(localized: "ts_brand_short", defaultValue: "石候"))
                        .font(.system(size: 16, weight: .bold, design: .serif))
                        .foregroundStyle(primaryInk)
                    Text("Tidestone")
                        .font(.system(size: 11.5, weight: .regular, design: .serif).italic())
                        .foregroundStyle(rustAccent)
                }

                Spacer()

                Text("\(entry.statusBadge) · \(entry.stage.compactReading)")
                    .font(.system(size: 12, weight: .semibold, design: .serif))
                    .foregroundStyle(secondaryInk)
            }

            Link(destination: TidestoneLinks.fullScreen) {
                TidestonePlateCanvasView(
                    ebbProgress: entry.ebbProgress,
                    isNight: isNight,
                    wash: entry.state.washDescriptor,
                    isPlaying: false,
                    compactDetail: false,
                    deckledClip: true
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            // Mini Non-Numeric Tide Ruler Gauge
            GeometryReader { geo in
                let w = max(1, geo.size.width)
                let x = CGFloat(max(0.0, min(1.0, entry.ebbProgress))) * w
                Canvas { ctx, size in
                    let y = size.height * 0.72
                    var line = Path()
                    line.move(to: CGPoint(x: 0, y: y))
                    line.addLine(to: CGPoint(x: size.width, y: y))
                    ctx.stroke(line, with: .color(secondaryInk.opacity(0.28)), lineWidth: 1)
                    for i in 0...20 {
                        let tx = CGFloat(i) / 20.0 * size.width
                        let th: CGFloat = i.isMultiple(of: 5) ? 7 : 3.5
                        var tick = Path()
                        tick.move(to: CGPoint(x: tx, y: y - th))
                        tick.addLine(to: CGPoint(x: tx, y: y))
                        ctx.stroke(tick, with: .color(secondaryInk.opacity(i.isMultiple(of: 5) ? 0.6 : 0.3)), lineWidth: 1)
                    }
                    var ptr = Path()
                    ptr.move(to: CGPoint(x: x - 4, y: y - 12))
                    ptr.addLine(to: CGPoint(x: x + 4, y: y - 12))
                    ptr.addLine(to: CGPoint(x: x, y: y - 5))
                    ptr.closeSubpath()
                    ctx.fill(ptr, with: .color(rustAccent))
                }
            }
            .frame(height: 16)

            // Interactive Bottom Bar: 3 Direct Modes + Sound Switcher + Play/Pause
            HStack(spacing: 6) {
                ForEach([TidestoneModeAppEnum.focus, .pomodoro, .whiteNoise], id: \.rawValue) { item in
                    let active = (entry.state.mode == item.domainMode)
                    Button(intent: SwitchTidestoneModeIntent(targetMode: item)) {
                        Text(item.domainMode.shortTitle)
                            .font(.system(size: 11.5, weight: .bold, design: .serif))
                            .foregroundStyle(active ? contrastOnAccent : primaryInk)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(active ? seaAccent : chipSurface)
                            )
                    }
                    .buttonStyle(.plain)
                }

                Button(intent: CycleTidestoneSoundIntent()) {
                    HStack(spacing: 3) {
                        Image(systemName: entry.state.washDescriptor.symbolName)
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(entry.state.washDescriptor.title)
                            .font(.system(size: 11.5, weight: .bold, design: .serif))
                    }
                    .foregroundStyle(primaryInk)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(chipSurface))
                }
                .buttonStyle(.plain)

                Spacer(minLength: 2)

                Button(intent: ToggleTidestonePlaybackIntent()) {
                    HStack(spacing: 4) {
                        Image(systemName: isActiveSession ? "pause.fill" : "play.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text(isActiveSession
                             ? String(localized: "action_pause", defaultValue: "暂停")
                             : String(localized: "ts_start_ebb", defaultValue: "退潮"))
                            .font(.system(size: 12, weight: .bold, design: .serif))
                    }
                    .foregroundStyle(contrastOnAccent)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(isActiveSession ? rustAccent : seaAccent))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .widgetURL(TidestoneLinks.fullScreen)
    }
}

// MARK: - 2. Lock Screen Three-Stone Peripheral Widget (Circular / Rectangular / Inline)

struct TidestoneLockWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "tidestone.lock", provider: TidestoneTimelineProvider()) { entry in
            TidestoneLockWidgetView(entry: entry)
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName(String(localized: "ts_widget_lock_name", defaultValue: "石候 · 锁屏三石读潮"))
        .description(String(localized: "ts_widget_lock_desc", defaultValue: "在锁屏以露出的礁石数量安静读出专注与番茄进度，点击直达满屏静观。"))
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

private struct TidestoneLockWidgetView: View {
    let entry: TidestoneWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryInline:
            Text("\(String(localized: "ts_brand_short", defaultValue: "石候")) · \(entry.statusBadge) · \(entry.state.washDescriptor.title)")
                .widgetURL(TidestoneLinks.fullScreen)

        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 2) {
                    TidestoneThreeStonesGlyph(
                        exposedCount: entry.stage.exposedStoneCount,
                        accent: .primary,
                        submergedColor: .secondary.opacity(0.32)
                    )
                    .frame(width: 28, height: 19)
                    Text(entry.stage.title)
                        .font(.system(size: 9.5, weight: .bold, design: .serif))
                }
            }
            .widgetURL(TidestoneLinks.fullScreen)

        default:
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    TidestoneThreeStonesGlyph(
                        exposedCount: entry.stage.exposedStoneCount,
                        accent: .primary,
                        submergedColor: .secondary.opacity(0.32)
                    )
                    .frame(width: 22, height: 15)

                    Text("\(String(localized: "ts_brand_short", defaultValue: "石候")) · \(entry.statusBadge)")
                        .font(.system(size: 13, weight: .bold, design: .serif))
                        .lineLimit(1)
                }

                Text("\(entry.state.mode.title) · \(entry.state.washDescriptor.title)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.secondary.opacity(0.28))
                        Capsule()
                            .fill(Color.primary)
                            .frame(width: max(6, geo.size.width * CGFloat(entry.ebbProgress)))
                    }
                }
                .frame(height: 4)
            }
            .widgetURL(TidestoneLinks.fullScreen)
        }
    }
}

// MARK: - 3. Live Activity & Dynamic Island Peripheral Reef Indicator

#if canImport(ActivityKit)
struct TidestoneLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TidestoneActivityAttributes.self) { context in
            TidestoneLockScreenBannerView(contentState: context.state)
                .widgetURL(TidestoneLinks.fullScreen)
        } dynamicIsland: { context in
            let shared = context.state.asSharedState
            let stage = shared.stage(at: Date())
            let seaTeal = Color(.sRGB, red: 126 / 255.0, green: 203 / 255.0, blue: 197 / 255.0, opacity: 1.0)
            let rust = Color(.sRGB, red: 217 / 255.0, green: 107 / 255.0, blue: 78 / 255.0, opacity: 1.0)

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        TidestoneThreeStonesGlyph(
                            exposedCount: stage.exposedStoneCount,
                            accent: seaTeal,
                            submergedColor: Color.white.opacity(0.22)
                        )
                        .frame(width: 24, height: 17)
                        Text(shared.statusBadgeText(at: Date()))
                            .font(.system(.subheadline, design: .serif).weight(.bold))
                            .foregroundStyle(.white)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if let end = shared.activePhaseEndDate, shared.phase.isRunning {
                        Text(timerInterval: Date()...end, countsDown: true)
                            .font(.system(.subheadline, design: .serif).monospacedDigit())
                            .foregroundStyle(seaTeal)
                            .frame(maxWidth: 68, alignment: .trailing)
                    } else {
                        Text(shared.washDescriptor.title)
                            .font(.system(.caption, design: .serif).weight(.semibold))
                            .foregroundStyle(seaTeal)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 10) {
                        Text(stage.compactReading)
                            .font(.system(.caption, design: .serif))
                            .foregroundStyle(Color.white.opacity(0.75))

                        Spacer()

                        Button(intent: CycleTidestoneSoundIntent()) {
                            HStack(spacing: 4) {
                                Image(systemName: shared.washDescriptor.symbolName)
                                Text(shared.washDescriptor.title)
                            }
                            .font(.system(size: 11.5, weight: .bold, design: .serif))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color.white.opacity(0.14)))
                        }
                        .buttonStyle(.plain)

                        if shared.mode == .pomodoro {
                            Button(intent: AdvanceTidestonePhaseIntent()) {
                                Image(systemName: "forward.end.fill")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 30, height: 30)
                                    .background(Circle().fill(Color.white.opacity(0.14)))
                            }
                            .buttonStyle(.plain)
                        }

                        Button(intent: ToggleTidestonePlaybackIntent()) {
                            Image(systemName: (shared.phase.isRunning || shared.isPlayingAudio) ? "pause.fill" : "play.fill")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundStyle(Color.black)
                                .frame(width: 30, height: 30)
                                .background(Circle().fill((shared.phase.isRunning || shared.isPlayingAudio) ? rust : seaTeal))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 4)
                }
            } compactLeading: {
                // Peripheral Reef Icon: 1, 2, or 3 emerging stones! Zero countdown anxiety while working in other apps!
                TidestoneThreeStonesGlyph(
                    exposedCount: stage.exposedStoneCount,
                    accent: seaTeal,
                    submergedColor: Color.white.opacity(0.24)
                )
                .frame(width: 22, height: 15)
            } compactTrailing: {
                Text(shared.phase.isRestFlood
                     ? String(localized: "ts_island_rest_short", defaultValue: "休整")
                     : stage.title)
                    .font(.system(size: 11.5, weight: .bold, design: .serif))
                    .foregroundStyle(seaTeal)
            } minimal: {
                TidestoneThreeStonesGlyph(
                    exposedCount: stage.exposedStoneCount,
                    accent: seaTeal,
                    submergedColor: Color.white.opacity(0.24)
                )
                .frame(width: 18, height: 13)
            }
            .widgetURL(TidestoneLinks.fullScreen)
        }
    }
}

private struct TidestoneLockScreenBannerView: View {
    let contentState: TidestoneActivityAttributes.ContentState
    @Environment(\.isLuminanceReduced) private var dim

    var body: some View {
        let shared = contentState.asSharedState
        let now = Date()
        let ebb = shared.ebbProgress(at: now)
        let stage = shared.stage(at: now)
        let seaTeal = Color(.sRGB, red: 126 / 255.0, green: 203 / 255.0, blue: 197 / 255.0, opacity: 1.0)
        let rust = Color(.sRGB, red: 217 / 255.0, green: 107 / 255.0, blue: 78 / 255.0, opacity: 1.0)
        let active = (shared.mode == .whiteNoise) ? shared.isPlayingAudio : shared.phase.isRunning

        HStack(spacing: 12) {
            TidestonePlateCanvasView(
                ebbProgress: ebb,
                isNight: true,
                wash: shared.washDescriptor,
                isPlaying: false,
                compactDetail: true,
                deckledClip: true
            )
            .frame(width: 84, height: 58)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text("\(String(localized: "ts_brand_short", defaultValue: "石候")) · \(shared.statusBadgeText(at: now))")
                        .font(.system(size: 15, weight: .bold, design: .serif))
                        .foregroundStyle(.white)
                    if shared.mode == .pomodoro {
                        Text(String(format: String(localized: "ts_pomo_cycle_tag_fmt", defaultValue: "第%lld潮"), Int64(shared.pomodoroCycleIndex)))
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(rust)
                    }
                }
                Text("\(stage.compactReading) · \(shared.washDescriptor.title)")
                    .font(.system(size: 12, weight: .regular, design: .serif))
                    .foregroundStyle(Color.white.opacity(0.75))
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Button(intent: CycleTidestoneSoundIntent()) {
                Image(systemName: shared.washDescriptor.symbolName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(seaTeal)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Color.white.opacity(0.10)))
            }
            .buttonStyle(.plain)

            Button(intent: ToggleTidestonePlaybackIntent()) {
                Image(systemName: active ? "pause.fill" : "play.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color.black)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(active ? rust : seaTeal))
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .opacity(dim ? 0.86 : 1.0)
        .activityBackgroundTint(Color(.sRGB, red: 11 / 255.0, green: 17 / 255.0, blue: 18 / 255.0, opacity: dim ? 0.96 : 0.94))
        .activitySystemActionForegroundColor(.white)
    }
}
#endif

// MARK: - 4. Control Center / Lock Screen Bottom / Action Button Controls

struct TidestoneWhiteNoiseValueProvider: ControlValueProvider {
    var previewValue: Bool { false }
    func currentValue() async throws -> Bool {
        let s = TidestoneSharedStore.load()
        return s.isPlayingAudio
    }
}

struct TidestoneFocusValueProvider: ControlValueProvider {
    var previewValue: Bool { false }
    func currentValue() async throws -> Bool {
        let s = TidestoneSharedStore.load()
        return s.mode != .whiteNoise && s.phase.isRunning
    }
}

struct TidestoneWhiteNoiseControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "tidestone.control.whitenoise", provider: TidestoneWhiteNoiseValueProvider()) { isOn in
            ControlWidgetToggle(
                String(localized: "ts_ctrl_wn_title", defaultValue: "石候白噪音"),
                isOn: isOn,
                action: SetTidestoneWhiteNoiseIntent()
            ) { running in
                Label(
                    running
                        ? String(localized: "ts_ctrl_wn_on", defaultValue: "听海中")
                        : String(localized: "ts_ctrl_wn_off", defaultValue: "白噪音"),
                    systemImage: "water.waves"
                )
            }
            .tint(Color(.sRGB, red: 36 / 255.0, green: 77 / 255.0, blue: 73 / 255.0, opacity: 1.0))
        }
        .displayName(LocalizedStringResource("石候白噪音"))
        .description(LocalizedStringResource("在控制中心、锁屏或操作按钮一键开关纯离线自然白噪音。"))
    }
}

struct TidestoneFocusControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "tidestone.control.focus", provider: TidestoneFocusValueProvider()) { isRunning in
            ControlWidgetToggle(
                String(localized: "ts_ctrl_focus_title", defaultValue: "石候退潮专注"),
                isOn: isRunning,
                action: SetTidestoneFocusIntent()
            ) { running in
                Label(
                    running
                        ? String(localized: "ts_ctrl_focus_on", defaultValue: "退潮中")
                        : String(localized: "ts_ctrl_focus_off", defaultValue: "开始退潮"),
                    systemImage: "hourglass"
                )
            }
            .tint(Color(.sRGB, red: 156 / 255.0, green: 75 / 255.0, blue: 50 / 255.0, opacity: 1.0))
        }
        .displayName(LocalizedStringResource("石候退潮专注"))
        .description(LocalizedStringResource("在控制中心、锁屏或操作按钮一键开启退潮专注并同步礁石进度。"))
    }
}
