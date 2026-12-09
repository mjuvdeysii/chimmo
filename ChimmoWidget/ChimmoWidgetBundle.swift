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
                Color(.sRGB, red: 12 / 255.0, green: 19 / 255.0, blue: 27 / 255.0, opacity: 1.0)
            } else {
                Color(.sRGB, red: 246 / 255.0, green: 243 / 255.0, blue: 235 / 255.0, opacity: 1.0)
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
        .configurationDisplayName(String(localized: "ts_widget_home_name", defaultValue: "咩哞 · 草甸天光与白噪音"))
        .description(String(localized: "ts_widget_home_desc", defaultValue: "天光与流云读出一段时间。直接在桌面或待机屏开启专注时光、番茄节律或切换离线自然白噪音。"))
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
        isAccentedOrStandBy ? .primary : pal.color(isNight ? 0xEEF2F5 : 0x20322C)
    }

    private var secondaryInk: Color {
        isAccentedOrStandBy ? .secondary : pal.color(isNight ? 0x9BB0BE : 0x56645D)
    }

    private var seaAccent: Color {
        isAccentedOrStandBy ? .primary : pal.color(isNight ? 0x7CD4C2 : 0x2E5E4E)
    }

    private var rustAccent: Color {
        isAccentedOrStandBy ? .primary : pal.color(isNight ? 0xF0A373 : 0xC46E42)
    }

    private var chipSurface: Color {
        isAccentedOrStandBy ? Color.primary.opacity(0.10) : pal.color(isNight ? 0x162230 : 0xECE8DC)
    }

    private var contrastOnAccent: Color {
        isAccentedOrStandBy ? .primary : pal.color(isNight ? 0x0A1017 : 0xFCFBF7)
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
            : String(localized: "ts_begin_ebb", defaultValue: "开始专注")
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
                    Text(String(localized: "ts_brand_short", defaultValue: "咩哞"))
                        .font(.system(size: 16, weight: .bold, design: .serif))
                        .foregroundStyle(primaryInk)
                    Text("Mie & Mou")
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

            // Smooth Meadow Skylight Progress Ribbon
            GeometryReader { geo in
                let w = max(1, geo.size.width)
                let p = CGFloat(max(0.0, min(1.0, entry.ebbProgress)))
                let x = max(5, min(w - 5, p * w))
                Canvas { ctx, size in
                    let midY = size.height * 0.5
                    let trackRect = CGRect(x: 0, y: midY - 2.0, width: size.width, height: 4.0)
                    ctx.fill(Path(roundedRect: trackRect, cornerRadius: 2.0), with: .color(secondaryInk.opacity(0.18)))

                    let fillRect = CGRect(x: 0, y: midY - 2.0, width: max(4.0, x), height: 4.0)
                    ctx.fill(
                        Path(roundedRect: fillRect, cornerRadius: 2.0),
                        with: .linearGradient(
                            Gradient(colors: [seaAccent.opacity(0.75), rustAccent]),
                            startPoint: CGPoint(x: 0, y: midY),
                            endPoint: CGPoint(x: max(8.0, x), y: midY)
                        )
                    )

                    let halo = CGRect(x: x - 6.5, y: midY - 6.5, width: 13.0, height: 13.0)
                    ctx.fill(Path(ellipseIn: halo), with: .color(rustAccent.opacity(0.24)))
                    let bead = CGRect(x: x - 4.0, y: midY - 4.0, width: 8.0, height: 8.0)
                    ctx.fill(Path(ellipseIn: bead), with: .color(rustAccent))
                    let core = CGRect(x: x - 1.8, y: midY - 1.8, width: 3.6, height: 3.6)
                    ctx.fill(Path(ellipseIn: core), with: .color(contrastOnAccent.opacity(0.90)))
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
                             : String(localized: "ts_start_ebb", defaultValue: "专注"))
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
        .configurationDisplayName(String(localized: "ts_widget_lock_name", defaultValue: "咩哞 · 锁屏天光进度"))
        .description(String(localized: "ts_widget_lock_desc", defaultValue: "在锁屏以三枚天光星点安静读出专注与番茄进度，点击直达满屏静观。"))
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

private struct TidestoneLockWidgetView: View {
    let entry: TidestoneWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryInline:
            Text("\(String(localized: "ts_brand_short", defaultValue: "咩哞")) · \(entry.statusBadge) · \(entry.state.washDescriptor.title)")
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

                    Text("\(String(localized: "ts_brand_short", defaultValue: "咩哞")) · \(entry.statusBadge)")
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
                    let midY = size.height * 0.5
                    let track = CGRect(x: 0, y: midY - 1.5, width: size.width, height: 3.0)
                    ctx.fill(Path(roundedRect: track, cornerRadius: 1.5), with: .color(.secondary.opacity(0.28)))
                    let p = CGFloat(max(0.0, min(1.0, entry.ebbProgress)))
                    let px = max(3.5, min(size.width - 3.5, p * size.width))
                    let filled = CGRect(x: 0, y: midY - 1.5, width: max(3.0, px), height: 3.0)
                    ctx.fill(Path(roundedRect: filled, cornerRadius: 1.5), with: .color(.primary.opacity(0.85)))
                    let bead = CGRect(x: px - 3.5, y: midY - 3.5, width: 7.0, height: 7.0)
                    ctx.fill(Path(ellipseIn: bead), with: .color(.primary))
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
            let seaTeal = Color(.sRGB, red: 124 / 255.0, green: 212 / 255.0, blue: 194 / 255.0, opacity: 1.0)
            let rust = Color(.sRGB, red: 240 / 255.0, green: 163 / 255.0, blue: 115 / 255.0, opacity: 1.0)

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
                                    ? String(localized: "ts_begin_ebb", defaultValue: "开始专注")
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
                                : String(localized: "ts_begin_ebb", defaultValue: "开始专注")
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
        let seaTeal = Color(.sRGB, red: 124 / 255.0, green: 212 / 255.0, blue: 194 / 255.0, opacity: 1.0)
        let rust = Color(.sRGB, red: 240 / 255.0, green: 163 / 255.0, blue: 115 / 255.0, opacity: 1.0)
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
                    Text("\(String(localized: "ts_brand_short", defaultValue: "咩哞")) · \(shared.statusBadgeText(at: now))")
                        .font(.system(size: 15, weight: .bold, design: .serif))
                        .foregroundStyle(.white)
                    if shared.mode == .pomodoro {
                        Text(String(format: String(localized: "ts_pomo_cycle_tag_fmt", defaultValue: "第%lld节"), Int64(shared.pomodoroCycleIndex)))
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
                       : String(localized: "ts_begin_ebb", defaultValue: "开始专注"))
            )
        }
        .padding(14)
        .opacity(dim ? 0.86 : 1.0)
        .activityBackgroundTint(Color(.sRGB, red: 12 / 255.0, green: 19 / 255.0, blue: 27 / 255.0, opacity: dim ? 0.96 : 0.94))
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
                String(localized: "ts_ctrl_wn_title", defaultValue: "咩哞白噪音"),
                isOn: isOn,
                action: SetTidestoneWhiteNoiseIntent()
            ) { running in
                Label(
                    running
                        ? String(localized: "ts_ctrl_wn_on", defaultValue: "聆听中")
                        : String(localized: "ts_ctrl_wn_off", defaultValue: "白噪音"),
                    systemImage: "wind"
                )
            }
            .tint(Color(.sRGB, red: 46 / 255.0, green: 94 / 255.0, blue: 78 / 255.0, opacity: 1.0))
        }
        .displayName(LocalizedStringResource("咩哞白噪音"))
        .description(LocalizedStringResource("在控制中心、锁屏或操作按钮一键开关纯离线自然白噪音。"))
    }
}

struct TidestoneFocusControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "tidestone.control.focus", provider: TidestoneFocusValueProvider()) { isRunning in
            ControlWidgetToggle(
                String(localized: "ts_ctrl_focus_title", defaultValue: "咩哞专注时光"),
                isOn: isRunning,
                action: SetTidestoneFocusIntent()
            ) { running in
                Label(
                    running
                        ? String(localized: "ts_ctrl_focus_on", defaultValue: "专注中")
                        : String(localized: "ts_ctrl_focus_off", defaultValue: "开始专注"),
                    systemImage: "sun.horizon.fill"
                )
            }
            .tint(Color(.sRGB, red: 196 / 255.0, green: 110 / 255.0, blue: 66 / 255.0, opacity: 1.0))
        }
        .displayName(LocalizedStringResource("咩哞专注时光"))
        .description(LocalizedStringResource("在控制中心、锁屏或操作按钮一键开启专注时光并同步天光进度。"))
    }
}
