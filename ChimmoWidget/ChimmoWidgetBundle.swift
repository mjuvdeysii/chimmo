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
        if context.isPreview {
            completion(placeholder(in: context))
            return
        }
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
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.colorScheme) private var scheme

    private var isAccentedOrStandBy: Bool {
        renderingMode != .fullColor
    }

    private var isNight: Bool {
        entry.state.isNightAppearance || scheme == .dark
    }

    private var pal: TidestonePrintColors {
        TidestonePrintColors(isNight: isNight)
    }

    private var primaryInk: Color {
        isAccentedOrStandBy ? .primary : pal.color(isNight ? 0xECEBE4 : 0x223630)
    }

    private var secondaryInk: Color {
        isAccentedOrStandBy ? .secondary : pal.color(isNight ? 0x9BA69E : 0x565F57)
    }

    private var seaAccent: Color {
        isAccentedOrStandBy ? .primary : pal.color(isNight ? 0x7ECBC5 : 0x244D49)
    }

    private var rustAccent: Color {
        isAccentedOrStandBy ? .primary : pal.color(pal.chopRustHex)
    }

    private var chipSurface: Color {
        isAccentedOrStandBy ? Color.primary.opacity(0.10) : pal.color(isNight ? 0x1A2526 : 0xEAE8DD)
    }

    private var contrastOnAccent: Color {
        isAccentedOrStandBy ? .primary : pal.color(isNight ? 0x090E0F : 0xFAF8F1)
    }

    private var isActiveSession: Bool {
        entry.state.mode == .whiteNoise ? entry.state.isPlayingAudio : entry.state.phase.isRunning
    }

    private var primaryActionLabel: String {
        if isActiveSession {
            return String(localized: "action_pause", defaultValue: "暂停")
        }
        return entry.state.mode == .whiteNoise
            ? String(localized: "ts_begin_wn", defaultValue: "开启白噪音")
            : String(localized: "ts_begin_ebb", defaultValue: "开始退潮")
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

    @ViewBuilder
    private func widgetPlateGraphic(showChop: Bool) -> some View {
        if isAccentedOrStandBy {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.35), lineWidth: 1.2)
                VStack(spacing: 6) {
                    TidestoneThreeStonesGlyph(
                        exposedCount: entry.stage.exposedStoneCount,
                        accent: .primary,
                        submergedColor: .secondary.opacity(0.32)
                    )
                    .frame(width: family == .systemLarge ? 92 : 52, height: family == .systemLarge ? 62 : 35)
                    .widgetAccentable()
                    Text(entry.stage.compactReading)
                        .font(.system(size: family == .systemLarge ? 13 : 10.5, weight: .semibold, design: .serif))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .padding(8)
            }
        } else {
            ZStack(alignment: .bottomTrailing) {
                TidestonePlateCanvasView(
                    ebbProgress: entry.ebbProgress,
                    isNight: isNight,
                    wash: entry.state.washDescriptor,
                    isPlaying: false,
                    compactDetail: true,
                    deckledClip: true
                )
                if showChop {
                    TidestoneArtistChopView(size: family == .systemLarge ? 17 : 15, isNight: isNight)
                        .padding(family == .systemLarge ? 8 : 6)
                }
            }
        }
    }

    // Small Face: Framed woodcut plate + stage reading + 1-tap interactive Play/Pause
    private var smallFace: some View {
        VStack(spacing: 7) {
            Link(destination: TidestoneLinks.fullScreen) {
                widgetPlateGraphic(showChop: false)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(entry.statusBadge)
                        .font(.system(size: 13, weight: .bold, design: .serif))
                        .foregroundStyle(primaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text("\(entry.state.mode.shortTitle) · \(entry.state.washDescriptor.title)")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(secondaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer(minLength: 2)

                Button(intent: ToggleTidestonePlaybackIntent()) {
                    Image(systemName: isActiveSession ? "pause.fill" : "play.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(contrastOnAccent)
                        .frame(width: 36, height: 36)
                        .background {
                            if isAccentedOrStandBy {
                                Circle()
                                    .strokeBorder(Color.primary, lineWidth: 1.4)
                                    .widgetAccentable()
                            } else {
                                Circle().fill(isActiveSession ? rustAccent : seaAccent)
                            }
                        }
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(primaryActionLabel)
            }
        }
        .padding(11)
        .widgetURL(TidestoneLinks.fullScreen)
    }

    // Medium Face: Left woodcut print (taps to Full-Screen) + Right interactive calm desk console
    private var mediumFace: some View {
        HStack(spacing: 12) {
            Link(destination: TidestoneLinks.fullScreen) {
                widgetPlateGraphic(showChop: true)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    TidestoneThreeStonesGlyph(
                        exposedCount: entry.stage.exposedStoneCount,
                        accent: seaAccent,
                        submergedColor: secondaryInk.opacity(0.28)
                    )
                    .frame(width: 18, height: 13)
                    .widgetAccentable()

                    Text(entry.statusBadge)
                        .font(.system(size: 15, weight: .bold, design: .serif))
                        .foregroundStyle(primaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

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
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity, minHeight: 32)
                            .background {
                                if isAccentedOrStandBy {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .strokeBorder(Color.primary.opacity(0.42), lineWidth: 1)
                                } else {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous).fill(chipSurface)
                                }
                            }
                            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(entry.state.mode.shortTitle)

                    Button(intent: CycleTidestoneSoundIntent()) {
                        HStack(spacing: 3) {
                            Image(systemName: entry.state.washDescriptor.symbolName)
                                .font(.system(size: 10, weight: .semibold))
                            Text(entry.state.washDescriptor.title)
                                .font(.system(size: 11, weight: .bold, design: .serif))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .foregroundStyle(primaryInk)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background {
                            if isAccentedOrStandBy {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.42), lineWidth: 1)
                            } else {
                                RoundedRectangle(cornerRadius: 8, style: .continuous).fill(chipSurface)
                            }
                        }
                        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(entry.state.washDescriptor.title)
                }

                // Interactive Row 2: Primary Start/Pause Tide Button
                Button(intent: ToggleTidestonePlaybackIntent()) {
                    HStack(spacing: 5) {
                        Image(systemName: isActiveSession ? "pause.fill" : "play.fill")
                            .font(.system(size: 11.5, weight: .bold))
                        Text(primaryActionLabel)
                            .font(.system(size: 12, weight: .bold, design: .serif))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(contrastOnAccent)
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .background {
                        if isAccentedOrStandBy {
                            Capsule()
                                .strokeBorder(Color.primary, lineWidth: 1.4)
                                .widgetAccentable()
                        } else {
                            Capsule().fill(isActiveSession ? rustAccent : seaAccent)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(primaryActionLabel)
            }
            .frame(width: 146)
        }
        .padding(12)
        .widgetURL(TidestoneLinks.fullScreen)
    }

    // Large Face: Full Editorial Mounted Print + Mini Tide Ruler + 3-Mode & Soundscape Interactive Console
    private var largeFace: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .center) {
                HStack(spacing: 6) {
                    if !isAccentedOrStandBy {
                        TidestoneBrandCrestView(isNight: isNight, size: 19)
                    }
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
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Link(destination: TidestoneLinks.fullScreen) {
                widgetPlateGraphic(showChop: true)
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
            .widgetAccentable()

            // Interactive Bottom Bar: 3 Direct Modes + Sound Switcher + Play/Pause
            HStack(spacing: 6) {
                ForEach([TidestoneModeAppEnum.focus, .pomodoro, .whiteNoise], id: \.rawValue) { item in
                    let active = (entry.state.mode == item.domainMode)
                    Button(intent: SwitchTidestoneModeIntent(targetMode: item)) {
                        Text(item.domainMode.shortTitle)
                            .font(.system(size: 11.5, weight: .bold, design: .serif))
                            .foregroundStyle(active ? contrastOnAccent : primaryInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 34)
                            .background {
                                if isAccentedOrStandBy {
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .strokeBorder(Color.primary.opacity(active ? 1.0 : 0.35), lineWidth: active ? 1.4 : 1.0)
                                } else {
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .fill(active ? seaAccent : chipSurface)
                                }
                            }
                            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.domainMode.shortTitle)
                }

                Button(intent: CycleTidestoneSoundIntent()) {
                    HStack(spacing: 3) {
                        Image(systemName: entry.state.washDescriptor.symbolName)
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(entry.state.washDescriptor.title)
                            .font(.system(size: 11.5, weight: .bold, design: .serif))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(primaryInk)
                    .padding(.horizontal, 10)
                    .frame(minHeight: 34)
                    .background {
                        if isAccentedOrStandBy {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.35), lineWidth: 1)
                        } else {
                            RoundedRectangle(cornerRadius: 9, style: .continuous).fill(chipSurface)
                        }
                    }
                    .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(entry.state.washDescriptor.title)

                Spacer(minLength: 2)

                Button(intent: ToggleTidestonePlaybackIntent()) {
                    HStack(spacing: 4) {
                        Image(systemName: isActiveSession ? "pause.fill" : "play.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text(isActiveSession
                             ? String(localized: "action_pause", defaultValue: "暂停")
                             : String(localized: "ts_start_ebb", defaultValue: "退潮"))
                            .font(.system(size: 12, weight: .bold, design: .serif))
                            .lineLimit(1)
                    }
                    .foregroundStyle(contrastOnAccent)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 34)
                    .background {
                        if isAccentedOrStandBy {
                            Capsule()
                                .strokeBorder(Color.primary, lineWidth: 1.4)
                                .widgetAccentable()
                        } else {
                            Capsule().fill(isActiveSession ? rustAccent : seaAccent)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(primaryActionLabel)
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
                Circle()
                    .stroke(Color.secondary.opacity(0.25), lineWidth: 2.5)
                    .padding(2)
                Circle()
                    .trim(from: 0, to: CGFloat(max(0.06, min(1.0, entry.ebbProgress))))
                    .stroke(Color.primary, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(2)
                    .widgetAccentable()
                VStack(spacing: 1.5) {
                    TidestoneThreeStonesGlyph(
                        exposedCount: entry.stage.exposedStoneCount,
                        accent: .primary,
                        submergedColor: .secondary.opacity(0.32)
                    )
                    .frame(width: 26, height: 17)
                    Text(entry.stage.title)
                        .font(.system(size: 9.0, weight: .bold, design: .serif))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                        .padding(.horizontal, 4)
                }
            }
            .widgetURL(TidestoneLinks.fullScreen)

        default:
            VStack(alignment: .leading, spacing: 3.5) {
                HStack(spacing: 6) {
                    TidestoneThreeStonesGlyph(
                        exposedCount: entry.stage.exposedStoneCount,
                        accent: .primary,
                        submergedColor: .secondary.opacity(0.32)
                    )
                    .frame(width: 22, height: 15)
                    .widgetAccentable()

                    Text("\(String(localized: "ts_brand_short", defaultValue: "石候")) · \(entry.statusBadge)")
                        .font(.system(size: 13, weight: .bold, design: .serif))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                }

                Text("\(entry.state.mode.title) · \(entry.state.washDescriptor.title)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                Canvas { ctx, size in
                    let y = size.height - 1.5
                    var base = Path()
                    base.move(to: CGPoint(x: 0, y: y))
                    base.addLine(to: CGPoint(x: size.width, y: y))
                    ctx.stroke(base, with: .color(.secondary.opacity(0.32)), lineWidth: 1)
                    for i in 0...16 {
                        let tx = CGFloat(i) / 16.0 * size.width
                        let th: CGFloat = i.isMultiple(of: 4) ? 5.5 : 3.0
                        var tick = Path()
                        tick.move(to: CGPoint(x: tx, y: y - th))
                        tick.addLine(to: CGPoint(x: tx, y: y))
                        ctx.stroke(tick, with: .color(.secondary.opacity(i.isMultiple(of: 4) ? 0.72 : 0.36)), lineWidth: 1)
                    }
                    let px = CGFloat(max(0.0, min(1.0, entry.ebbProgress))) * size.width
                    var ptr = Path()
                    ptr.move(to: CGPoint(x: px - 3.5, y: 0.5))
                    ptr.addLine(to: CGPoint(x: px + 3.5, y: 0.5))
                    ptr.addLine(to: CGPoint(x: px, y: 5.5))
                    ptr.closeSubpath()
                    ctx.fill(ptr, with: .color(.primary))
                }
                .frame(height: 11)
                .widgetAccentable()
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
                    let isIslandActive = (shared.phase.isRunning || shared.isPlayingAudio)
                    HStack(spacing: 8) {
                        Text(stage.compactReading)
                            .font(.system(.caption, design: .serif))
                            .foregroundStyle(Color.white.opacity(0.75))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)

                        Spacer()

                        Button(intent: CycleTidestoneSoundIntent()) {
                            HStack(spacing: 4) {
                                Image(systemName: shared.washDescriptor.symbolName)
                                Text(shared.washDescriptor.title)
                            }
                            .font(.system(size: 11.5, weight: .bold, design: .serif))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 11)
                            .frame(minHeight: 34)
                            .background(Capsule().fill(Color.white.opacity(0.14)))
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(shared.washDescriptor.title)

                        if shared.mode == .pomodoro {
                            Button(intent: AdvanceTidestonePhaseIntent()) {
                                Image(systemName: "forward.end.fill")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 34, height: 34)
                                    .background(Circle().fill(Color.white.opacity(0.14)))
                                    .contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(
                                shared.phase.isRestFlood
                                    ? String(localized: "ts_begin_ebb", defaultValue: "开始退潮")
                                    : String(localized: "ts_island_rest_short", defaultValue: "休整")
                            )
                        }

                        Button(intent: ToggleTidestonePlaybackIntent()) {
                            Image(systemName: isIslandActive ? "pause.fill" : "play.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(Color.black)
                                .frame(width: 34, height: 34)
                                .background(Circle().fill(isIslandActive ? rust : seaTeal))
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(
                            isIslandActive
                                ? String(localized: "action_pause", defaultValue: "暂停")
                                : String(localized: "ts_begin_ebb", defaultValue: "开始退潮")
                        )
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
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(seaTeal)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Color.white.opacity(0.10)))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(shared.washDescriptor.title)

            Button(intent: ToggleTidestonePlaybackIntent()) {
                Image(systemName: active ? "pause.fill" : "play.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color.black)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(active ? rust : seaTeal))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
                active
                    ? String(localized: "action_pause", defaultValue: "暂停")
                    : (shared.mode == .whiteNoise
                       ? String(localized: "ts_begin_wn", defaultValue: "开启白噪音")
                       : String(localized: "ts_begin_ebb", defaultValue: "开始退潮"))
            )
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
