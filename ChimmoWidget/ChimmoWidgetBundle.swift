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
    let state: TidestoneSharedState
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let night = state.resolvedWidgetIsNight(systemIsDark: scheme == .dark)
        if renderingMode == .fullColor {
            if night {
                Color(.sRGB, red: 10 / 255.0, green: 19 / 255.0, blue: 21 / 255.0, opacity: 1.0)
            } else {
                Color(.sRGB, red: 241 / 255.0, green: 247 / 255.0, blue: 244 / 255.0, opacity: 1.0)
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
                    TidestoneWidgetPaperBackground(state: entry.state)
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
        entry.state.resolvedWidgetIsNight(systemIsDark: scheme == .dark)
    }

    private var pal: TidestonePrintColors {
        TidestonePrintColors(isNight: isNight)
    }

    private var primaryInk: Color {
        isAccentedOrStandBy ? .primary : pal.color(isNight ? 0xEAF3F0 : 0x142824)
    }

    private var secondaryInk: Color {
        isAccentedOrStandBy ? .secondary : pal.color(isNight ? 0x8FAEA7 : 0x45605A)
    }

    private var seaAccent: Color {
        isAccentedOrStandBy ? .primary : pal.color(isNight ? 0x7AD4C2 : 0x216E61)
    }

    private var chipSurface: Color {
        isAccentedOrStandBy ? Color.primary.opacity(0.10) : pal.color(isNight ? 0x132427 : 0xFAFDFB)
    }

    private var chipBorder: Color {
        isAccentedOrStandBy ? Color.primary.opacity(0.42) : seaAccent.opacity(isNight ? 0.36 : 0.26)
    }

    private var contrastOnAccent: Color {
        isAccentedOrStandBy ? .primary : pal.color(isNight ? 0x061011 : 0xFAFDFB)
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
                    TidestoneArtistChopView(size: family == .systemLarge ? 16 : 14, isNight: isNight)
                        .padding(family == .systemLarge ? 8 : 6)
                }
            }
        }
    }

    private var smallFace: some View {
        VStack(spacing: 7) {
            Link(destination: TidestoneLinks.fullScreen) {
                widgetPlateGraphic(showChop: false)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1.5) {
                    Text(entry.statusBadge)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(primaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text("\(entry.state.mode.shortTitle) · \(entry.state.washDescriptor.title)")
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundStyle(secondaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer(minLength: 2)

                Button(intent: ToggleTidestonePlaybackIntent()) {
                    Image(systemName: isActiveSession ? "pause.fill" : "play.fill")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(contrastOnAccent)
                        .frame(width: 36, height: 36)
                        .background {
                            if isAccentedOrStandBy {
                                Circle()
                                    .strokeBorder(Color.primary, lineWidth: 1.4)
                                    .widgetAccentable()
                            } else {
                                Circle()
                                    .fill(seaAccent)
                                    .overlay(Circle().strokeBorder(Color.white.opacity(0.28), lineWidth: 1.0))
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
                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                        .foregroundStyle(primaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Spacer(minLength: 2)
                }

                Text("\(entry.stage.compactReading) · \(entry.state.washDescriptor.poeticMoodTag)")
                    .font(.system(size: 11, weight: .regular, design: .serif))
                    .foregroundStyle(secondaryInk)
                    .lineLimit(1)

                Spacer(minLength: 2)

                HStack(spacing: 6) {
                    Button(intent: SwitchTidestoneModeIntent(targetMode: entry.nextModeEnum)) {
                        Text(entry.state.mode.shortTitle)
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(primaryInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity, minHeight: 32)
                            .background {
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(chipSurface)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .strokeBorder(chipBorder, lineWidth: 1.0)
                                    )
                            }
                            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(entry.state.mode.shortTitle)

                    Button(intent: CycleTidestoneSoundIntent()) {
                        HStack(spacing: 3) {
                            Image(systemName: entry.state.washDescriptor.symbolName)
                                .font(.system(size: 10, weight: .semibold))
                            Text(entry.state.washDescriptor.title)
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .foregroundStyle(primaryInk)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(chipSurface)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .strokeBorder(chipBorder, lineWidth: 1.0)
                                )
                        }
                        .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(entry.state.washDescriptor.title)
                }

                Button(intent: ToggleTidestonePlaybackIntent()) {
                    HStack(spacing: 5) {
                        Image(systemName: isActiveSession ? "pause.fill" : "play.fill")
                            .font(.system(size: 11.5, weight: .bold))
                        Text(primaryActionLabel)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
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
                            Capsule()
                                .fill(seaAccent)
                                .overlay(Capsule().strokeBorder(Color.white.opacity(0.28), lineWidth: 1.0))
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

    private var largeFace: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .center) {
                HStack(spacing: 7) {
                    if !isAccentedOrStandBy {
                        TidestoneBrandCrestView(isNight: isNight, size: 20)
                    }
                    Text(String(localized: "ts_brand_short", defaultValue: "咩哞"))
                        .font(.system(size: 16, weight: .bold, design: .serif))
                        .tracking(0.4)
                        .foregroundStyle(primaryInk)
                    Text("Mie & Mou")
                        .font(.system(size: 11.5, weight: .regular, design: .serif).italic())
                        .foregroundStyle(seaAccent)
                }

                Spacer()

                Text("\(entry.statusBadge) · \(entry.state.washDescriptor.poeticMoodTag)")
                    .font(.system(size: 12, weight: .medium, design: .serif))
                    .foregroundStyle(secondaryInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Link(destination: TidestoneLinks.fullScreen) {
                widgetPlateGraphic(showChop: true)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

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
                            Gradient(colors: [seaAccent.opacity(0.78), seaAccent]),
                            startPoint: CGPoint(x: 0, y: midY),
                            endPoint: CGPoint(x: max(8.0, x), y: midY)
                        )
                    )

                    let halo = CGRect(x: x - 6.5, y: midY - 6.5, width: 13.0, height: 13.0)
                    ctx.fill(Path(ellipseIn: halo), with: .color(seaAccent.opacity(0.22)))
                    let bead = CGRect(x: x - 4.0, y: midY - 4.0, width: 8.0, height: 8.0)
                    ctx.fill(Path(ellipseIn: bead), with: .color(seaAccent))
                    let core = CGRect(x: x - 1.8, y: midY - 1.8, width: 3.6, height: 3.6)
                    ctx.fill(Path(ellipseIn: core), with: .color(contrastOnAccent.opacity(0.92)))
                }
            }
            .frame(height: 16)
            .widgetAccentable()

            HStack(spacing: 6) {
                ForEach([TidestoneModeAppEnum.focus, .pomodoro, .whiteNoise], id: \.rawValue) { item in
                    let active = (entry.state.mode == item.domainMode)
                    Button(intent: SwitchTidestoneModeIntent(targetMode: item)) {
                        Text(item.domainMode.shortTitle)
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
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
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                .strokeBorder(active ? Color.white.opacity(0.28) : chipBorder, lineWidth: 1.0)
                                        )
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
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(primaryInk)
                    .padding(.horizontal, 10)
                    .frame(minHeight: 34)
                    .background {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(chipSurface)
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .strokeBorder(chipBorder, lineWidth: 1.0)
                            )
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
                            .font(.system(size: 12, weight: .bold, design: .rounded))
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
                            Capsule()
                                .fill(seaAccent)
                                .overlay(Capsule().strokeBorder(Color.white.opacity(0.28), lineWidth: 1.0))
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
                        .font(.system(size: 9.0, weight: .bold, design: .rounded))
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
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                }

                Text("\(entry.state.mode.title) · \(entry.state.washDescriptor.title)")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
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

// MARK: - 3. Live Activity & Dynamic Island Mint-Celadon Indicator

#if canImport(ActivityKit)
struct TidestoneLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TidestoneActivityAttributes.self) { context in
            TidestoneLockScreenBannerView(contentState: context.state)
                .widgetURL(TidestoneLinks.fullScreen)
        } dynamicIsland: { context in
            let shared = context.state.asSharedState
            let stage = shared.stage(at: Date())
            let seaTeal = Color(.sRGB, red: 122 / 255.0, green: 212 / 255.0, blue: 194 / 255.0, opacity: 1.0)
            let warmAmber = Color(.sRGB, red: 227 / 255.0, green: 173 / 255.0, blue: 123 / 255.0, opacity: 1.0)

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
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .foregroundStyle(.white)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if let end = shared.activePhaseEndDate, shared.phase.isRunning {
                        Text(timerInterval: Date()...end, countsDown: true)
                            .font(.system(.subheadline, design: .rounded).monospacedDigit())
                            .foregroundStyle(seaTeal)
                            .frame(maxWidth: 68, alignment: .trailing)
                    } else {
                        Text(shared.washDescriptor.title)
                            .font(.system(.caption, design: .rounded).weight(.semibold))
                            .foregroundStyle(seaTeal)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    let isIslandActive = (shared.phase.isRunning || shared.isPlayingAudio)
                    HStack(spacing: 8) {
                        Text(stage.compactReading)
                            .font(.system(.caption, design: .serif))
                            .foregroundStyle(Color.white.opacity(0.76))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)

                        Spacer()

                        Button(intent: CycleTidestoneSoundIntent()) {
                            HStack(spacing: 4) {
                                Image(systemName: shared.washDescriptor.symbolName)
                                Text(shared.washDescriptor.title)
                            }
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 11)
                            .frame(minHeight: 34)
                            .background(
                                Capsule()
                                    .fill(Color.white.opacity(0.14))
                                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.26), lineWidth: 1.0))
                            )
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(shared.washDescriptor.title)

                        if shared.mode == .pomodoro {
                            Button(intent: AdvanceTidestonePhaseIntent()) {
                                Image(systemName: "forward.end.fill")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(warmAmber)
                                    .frame(width: 34, height: 34)
                                    .background(
                                        Circle()
                                            .fill(Color.white.opacity(0.14))
                                            .overlay(Circle().strokeBorder(Color.white.opacity(0.26), lineWidth: 1.0))
                                    )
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
                                .foregroundStyle(Color(.sRGB, red: 6 / 255.0, green: 16 / 255.0, blue: 17 / 255.0, opacity: 1.0))
                                .frame(width: 34, height: 34)
                                .background(Circle().fill(seaTeal))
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
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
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

/// Day/Night synchronized Mint-Celadon 3-Stage Skylight Horizon Progress Strip (Timed Focus & Pomodoro Live Activity).
private struct TidestoneLockScreenBannerView: View {
    let contentState: TidestoneActivityAttributes.ContentState
    @Environment(\.isLuminanceReduced) private var dim

    var body: some View {
        let shared = contentState.asSharedState
        let now = Date()
        let ebb = max(0.0, min(1.0, shared.ebbProgress(at: now)))
        let stage = shared.stage(at: now)
        let isNight = shared.isNightAppearance
        let active = shared.phase.isRunning

        let primaryInk = isNight
            ? Color(.sRGB, red: 234 / 255.0, green: 243 / 255.0, blue: 240 / 255.0, opacity: 1.0)
            : Color(.sRGB, red: 20 / 255.0, green: 40 / 255.0, blue: 36 / 255.0, opacity: 1.0)
        let secondaryInk = isNight
            ? Color(.sRGB, red: 143 / 255.0, green: 174 / 255.0, blue: 167 / 255.0, opacity: 1.0)
            : Color(.sRGB, red: 69 / 255.0, green: 96 / 255.0, blue: 90 / 255.0, opacity: 1.0)
        let celadonJade = isNight
            ? Color(.sRGB, red: 122 / 255.0, green: 212 / 255.0, blue: 194 / 255.0, opacity: 1.0)
            : Color(.sRGB, red: 33 / 255.0, green: 110 / 255.0, blue: 97 / 255.0, opacity: 1.0)
        let chipBg = isNight
            ? Color(.sRGB, red: 24 / 255.0, green: 49 / 255.0, blue: 48 / 255.0, opacity: 0.78)
            : Color(.sRGB, red: 216 / 255.0, green: 237 / 255.0, blue: 229 / 255.0, opacity: 0.88)
        let contrastOnJade = isNight
            ? Color(.sRGB, red: 6 / 255.0, green: 16 / 255.0, blue: 17 / 255.0, opacity: 1.0)
            : Color(.sRGB, red: 250 / 255.0, green: 253 / 255.0, blue: 251 / 255.0, opacity: 1.0)
        let bannerTint = isNight
            ? Color(.sRGB, red: 10 / 255.0, green: 21 / 255.0, blue: 23 / 255.0, opacity: dim ? 0.96 : 0.93)
            : Color(.sRGB, red: 241 / 255.0, green: 248 / 255.0, blue: 245 / 255.0, opacity: dim ? 0.96 : 0.94)

        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .center, spacing: 8) {
                TidestoneBrandCrestView(isNight: isNight, size: 22)

                TidestoneThreeStonesGlyph(
                    exposedCount: stage.exposedStoneCount,
                    accent: celadonJade,
                    submergedColor: secondaryInk.opacity(0.28)
                )
                .frame(width: 19, height: 13)

                Text("\(shared.statusBadgeText(at: now)) · \(stage.compactReading)")
                    .font(.system(size: 14.5, weight: .bold, design: .serif))
                    .tracking(0.35)
                    .foregroundStyle(primaryInk)
                    .lineLimit(1)

                if shared.mode == .pomodoro {
                    Text(String(format: String(localized: "ts_pomo_cycle_tag_fmt", defaultValue: "第%lld节"), Int64(shared.pomodoroCycleIndex)))
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(celadonJade)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(chipBg))
                }

                Spacer(minLength: 4)

                if let end = shared.activePhaseEndDate, active {
                    Text(timerInterval: now...end, countsDown: true)
                        .font(.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(celadonJade)
                        .frame(maxWidth: 62, alignment: .trailing)
                }

                if shared.mode == .pomodoro {
                    Button(intent: AdvanceTidestonePhaseIntent()) {
                        Image(systemName: "forward.end.fill")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(celadonJade)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(chipBg))
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(
                        shared.phase.isRestFlood
                            ? String(localized: "ts_begin_ebb", defaultValue: "开始专注")
                            : String(localized: "ts_island_rest_short", defaultValue: "休整")
                    )
                }

                if !shared.isPlayingAudio {
                    Button(intent: ToggleTidestonePlaybackIntent()) {
                        Image(systemName: active ? "pause.fill" : "play.fill")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(contrastOnJade)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(celadonJade))
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(
                        active
                            ? String(localized: "action_pause", defaultValue: "暂停")
                            : String(localized: "ts_begin_ebb", defaultValue: "开始专注")
                    )
                }
            }

            HStack(spacing: 8) {
                Text(String(localized: "ts_stage_flood", defaultValue: "初晴"))
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(secondaryInk)

                GeometryReader { geo in
                    let w = max(1, geo.size.width)
                    let midY = geo.size.height * 0.5
                    let px = max(6, min(w - 6, CGFloat(ebb) * w))
                    Canvas { ctx, size in
                        let trackRect = CGRect(x: 0, y: midY - 2.2, width: size.width, height: 4.4)
                        ctx.fill(Path(roundedRect: trackRect, cornerRadius: 2.2), with: .color(secondaryInk.opacity(0.20)))

                        let fillRect = CGRect(x: 0, y: midY - 2.2, width: max(4.4, px), height: 4.4)
                        ctx.fill(
                            Path(roundedRect: fillRect, cornerRadius: 2.2),
                            with: .linearGradient(
                                Gradient(colors: [celadonJade.opacity(0.76), celadonJade]),
                                startPoint: CGPoint(x: 0, y: midY),
                                endPoint: CGPoint(x: max(10, px), y: midY)
                            )
                        )

                        for th in [TidestoneStage.halfEbbThreshold, TidestoneStage.lowStrandThreshold] {
                            let mx = CGFloat(th) * size.width
                            let passed = ebb >= th
                            let dot = CGRect(x: mx - 2.2, y: midY - 2.2, width: 4.4, height: 4.4)
                            ctx.fill(Path(ellipseIn: dot), with: .color(passed ? contrastOnJade : secondaryInk.opacity(0.35)))
                        }

                        let halo = CGRect(x: px - 7.0, y: midY - 7.0, width: 14.0, height: 14.0)
                        ctx.fill(Path(ellipseIn: halo), with: .color(celadonJade.opacity(0.26)))
                        let bead = CGRect(x: px - 4.4, y: midY - 4.4, width: 8.8, height: 8.8)
                        ctx.fill(Path(ellipseIn: bead), with: .color(contrastOnJade))
                        ctx.stroke(Path(ellipseIn: bead), with: .color(celadonJade), lineWidth: 2.2)
                    }
                }
                .frame(height: 15)

                Text(String(localized: "ts_stage_strand", defaultValue: "暮合"))
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(secondaryInk)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .opacity(dim ? 0.88 : 1.0)
        .activityBackgroundTint(bannerTint)
        .activitySystemActionForegroundColor(primaryInk)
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
            .tint(Color(.sRGB, red: 33 / 255.0, green: 110 / 255.0, blue: 97 / 255.0, opacity: 1.0))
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
            .tint(Color(.sRGB, red: 33 / 255.0, green: 110 / 255.0, blue: 97 / 255.0, opacity: 1.0))
        }
        .displayName(LocalizedStringResource("咩哞专注时光"))
        .description(LocalizedStringResource("在控制中心、锁屏或操作按钮一键开启专注时光并同步天光进度。"))
    }
}
