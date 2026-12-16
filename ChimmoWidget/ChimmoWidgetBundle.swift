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
                Color(.sRGB, red: 247 / 255.0, green: 245 / 255.0, blue: 235 / 255.0, opacity: 1.0)
            }
        } else {
            Color.clear
        }
    }
}

/// A taut line with two brass bridges and a travelling sun. The marks
/// use the same phase thresholds as the text and the lock-screen harp.
private struct FieldProgress: View {
    let progress: Double
    let ink: Color
    let faded: Color

    var body: some View {
        Canvas { ctx, size in
            let middle = size.height * 0.50
            let radius = min(3.5, size.height * 0.28)
            let span = max(0, size.width - 2 * radius)
            func position(_ t: Double) -> CGPoint { CGPoint(x: radius + span * t, y: middle) }
            let head = position(max(0, min(1, progress)))
            var wire = Path()
            wire.move(to: position(0))
            wire.addLine(to: position(1))
            ctx.stroke(wire, with: .color(faded.opacity(0.36)), lineWidth: 1)
            var done = Path()
            done.move(to: position(0))
            done.addLine(to: head)
            ctx.stroke(done, with: .color(ink), lineWidth: 1.5)
            for phase in [TidestoneStage.halfEbbThreshold, TidestoneStage.lowStrandThreshold] {
                let x = position(phase).x
                var peg = Path()
                peg.move(to: CGPoint(x: x, y: middle - 2.75))
                peg.addLine(to: CGPoint(x: x, y: middle + 2.75))
                ctx.stroke(peg, with: .color(progress >= phase ? ink : faded), lineWidth: 1)
            }
            let disc = CGRect(x: head.x - radius, y: middle - radius, width: 2 * radius, height: 2 * radius)
            ctx.fill(Path(ellipseIn: disc), with: .color(ink))
        }
        .accessibilityHidden(true)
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
        .configurationDisplayName(String(localized: "ts_widget_home_name", defaultValue: "野序 · 山谷风弦"))
        .description(String(localized: "ts_widget_home_desc", defaultValue: "在主屏幕或待机显示里听自然声、切换声景，或开始一段专注。"))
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
        isAccentedOrStandBy ? .primary : pal.color(isNight ? 0xE7C184 : 0x174C4F)
    }

    private var chipSurface: Color {
        isAccentedOrStandBy ? Color.primary.opacity(0.10) : pal.color(isNight ? 0x162B2D : 0xEAE9DD)
    }

    private var chipBorder: Color {
        isAccentedOrStandBy ? Color.primary.opacity(0.42) : .clear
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
            ? String(localized: "ts_begin_wn", defaultValue: "开启自然声")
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
    private var widgetPlateGraphic: some View {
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
            TidestonePlateCanvasView(
                ebbProgress: entry.ebbProgress, isNight: isNight,
                wash: entry.state.washDescriptor, isPlaying: false,
                compactDetail: family != .systemLarge, deckledClip: true
            )
        }
    }

    private var smallFace: some View {
        VStack(spacing: 7) {
            Link(destination: TidestoneLinks.fullScreen) {
                widgetPlateGraphic
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1.5) {
                    Text(entry.statusBadge)
                        .font(.system(size: 13, weight: .semibold, design: .serif))
                        .foregroundStyle(primaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text("\(entry.state.mode.shortTitle) · \(entry.state.washDescriptor.title)")
                        .font(.system(size: 10.5, weight: .medium, design: .default))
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
                widgetPlateGraphic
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
                        .font(.system(size: 14.5, weight: .semibold, design: .serif))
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
                            .font(.system(size: 11, weight: .medium, design: .default))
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
                                .font(.system(size: 11, weight: .medium, design: .default))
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
                            .font(.system(size: 12, weight: .bold, design: .default))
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
                    Text(String(localized: "ts_brand_short", defaultValue: "野序"))
                        .font(.system(size: 16, weight: .bold, design: .serif))
                        .tracking(0.4)
                        .foregroundStyle(primaryInk)
                }

                Spacer()

                Text("\(entry.statusBadge) · \(entry.state.washDescriptor.poeticMoodTag)")
                    .font(.system(size: 12, weight: .medium, design: .serif))
                    .foregroundStyle(secondaryInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Link(destination: TidestoneLinks.fullScreen) {
                widgetPlateGraphic
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            FieldProgress(progress: entry.ebbProgress, ink: seaAccent, faded: secondaryInk)
            .frame(height: 16)
            .widgetAccentable()

            HStack(spacing: 6) {
                ForEach([TidestoneModeAppEnum.focus, .pomodoro, .whiteNoise], id: \.rawValue) { item in
                    let active = (entry.state.mode == item.domainMode)
                    Button(intent: SwitchTidestoneModeIntent(targetMode: item)) {
                        Text(item.domainMode.shortTitle)
                            .font(.system(size: 11.5, weight: .medium, design: .default))
                            .foregroundStyle(active ? contrastOnAccent : primaryInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .padding(.horizontal, 6)
                            .frame(maxWidth: .infinity, minHeight: 36)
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
                            .font(.system(size: 11.5, weight: .medium, design: .default))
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
                    Image(systemName: isActiveSession ? "pause.fill" : "play.fill")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(contrastOnAccent)
                    .frame(width: 38, height: 38)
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

// MARK: - 2. Lock Screen Wind Harp Widget (Circular / Rectangular / Inline)

struct TidestoneLockWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "tidestone.lock", provider: TidestoneTimelineProvider()) { entry in
            TidestoneLockWidgetView(entry: entry)
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName(String(localized: "ts_widget_lock_name", defaultValue: "野序 · 风弦进度"))
        .description(String(localized: "ts_widget_lock_desc", defaultValue: "三根弦依次亮起，记录专注进度。轻点进入满屏静观。"))
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

private struct TidestoneLockWidgetView: View {
    let entry: TidestoneWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryInline:
            Text("\(String(localized: "ts_brand_short", defaultValue: "野序")) · \(entry.statusBadge) · \(entry.state.washDescriptor.title)")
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
                        .font(.system(size: 9.0, weight: .bold, design: .default))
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

                    Text("\(String(localized: "ts_brand_short", defaultValue: "野序")) · \(entry.statusBadge)")
                        .font(.system(size: 13, weight: .semibold, design: .serif))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                }

                Text("\(entry.state.mode.title) · \(entry.state.washDescriptor.title)")
                    .font(.system(size: 11, weight: .medium, design: .default))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                FieldProgress(progress: entry.ebbProgress, ink: .primary, faded: .secondary)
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
            let now = Date()
            let stage = shared.stage(at: now)
            let brass = Color(.sRGB, red: 236 / 255.0, green: 202 / 255.0, blue: 137 / 255.0, opacity: 1.0)
            let warmAmber = Color(.sRGB, red: 227 / 255.0, green: 173 / 255.0, blue: 123 / 255.0, opacity: 1.0)

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        TidestoneThreeStonesGlyph(
                            exposedCount: stage.exposedStoneCount,
                            accent: brass,
                            submergedColor: Color.white.opacity(0.22)
                        )
                        .frame(width: 24, height: 17)
                        Text(shared.statusBadgeText(at: now))
                            .font(.system(.subheadline, design: .default).weight(.bold))
                            .foregroundStyle(.white)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if let end = shared.activePhaseEndDate, shared.phase.isRunning, end > now {
                        Text(timerInterval: now...end, countsDown: true)
                            .font(.system(.subheadline, design: .default).monospacedDigit())
                            .foregroundStyle(brass)
                            .frame(maxWidth: 68, alignment: .trailing)
                    } else {
                        Text(shared.washDescriptor.title)
                            .font(.system(.caption, design: .default).weight(.semibold))
                            .foregroundStyle(brass)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    let isIslandActive = shared.mode == .whiteNoise ? shared.isPlayingAudio : shared.phase.isRunning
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
                            .font(.system(size: 11.5, weight: .medium, design: .default))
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
                                .background(Circle().fill(brass))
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
                    accent: brass,
                    submergedColor: Color.white.opacity(0.24)
                )
                .frame(width: 22, height: 15)
            } compactTrailing: {
                Text(shared.phase.isRestFlood
                     ? String(localized: "ts_island_rest_short", defaultValue: "休整")
                     : stage.title)
                    .font(.system(size: 11.5, weight: .medium, design: .default))
                    .foregroundStyle(brass)
            } minimal: {
                TidestoneThreeStonesGlyph(
                    exposedCount: stage.exposedStoneCount,
                    accent: brass,
                    submergedColor: Color.white.opacity(0.24)
                )
                .frame(width: 18, height: 13)
            }
            .widgetURL(TidestoneLinks.fullScreen)
        }
    }
}

/// Timed focus and interval sessions share the same three-string mark.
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
        let accent = isNight
            ? Color(.sRGB, red: 236 / 255.0, green: 202 / 255.0, blue: 137 / 255.0, opacity: 1.0)
            : Color(.sRGB, red: 21 / 255.0, green: 74 / 255.0, blue: 75 / 255.0, opacity: 1.0)
        let chipBg = isNight
            ? Color(.sRGB, red: 24 / 255.0, green: 49 / 255.0, blue: 48 / 255.0, opacity: 0.78)
            : Color(.sRGB, red: 216 / 255.0, green: 237 / 255.0, blue: 229 / 255.0, opacity: 0.88)
        let onAccent = isNight
            ? Color(.sRGB, red: 6 / 255.0, green: 16 / 255.0, blue: 17 / 255.0, opacity: 1.0)
            : Color(.sRGB, red: 250 / 255.0, green: 253 / 255.0, blue: 251 / 255.0, opacity: 1.0)
        let bannerTint = isNight
            ? Color(.sRGB, red: 10 / 255.0, green: 21 / 255.0, blue: 23 / 255.0, opacity: dim ? 0.96 : 0.93)
            : Color(.sRGB, red: 247 / 255.0, green: 245 / 255.0, blue: 235 / 255.0, opacity: dim ? 0.96 : 0.94)

        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .center, spacing: 8) {
                TidestoneThreeStonesGlyph(
                    exposedCount: stage.exposedStoneCount,
                    accent: accent,
                    submergedColor: secondaryInk.opacity(0.28)
                )
                .frame(width: 19, height: 13)

                Text(shared.statusBadgeText(at: now))
                    .font(.system(size: 14.5, weight: .bold, design: .serif))
                    .tracking(0.35)
                    .foregroundStyle(primaryInk)
                    .lineLimit(1)

                if shared.mode == .pomodoro {
                    Text(String(format: String(localized: "ts_pomo_cycle_tag_fmt", defaultValue: "第%lld节"), Int64(shared.pomodoroCycleIndex)))
                        .font(.system(size: 10.5, weight: .semibold, design: .default))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(chipBg))
                }

                Spacer(minLength: 4)

                if let end = shared.activePhaseEndDate, active, end > now {
                    Text(timerInterval: now...end, countsDown: true)
                        .font(.system(size: 13, weight: .semibold, design: .default).monospacedDigit())
                        .foregroundStyle(accent)
                        .frame(maxWidth: 62, alignment: .trailing)
                }

                if shared.mode == .pomodoro {
                    Button(intent: AdvanceTidestonePhaseIntent()) {
                        Image(systemName: "forward.end.fill")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(accent)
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

                Button(intent: ToggleTidestonePlaybackIntent()) {
                    Image(systemName: active ? "pause.fill" : "play.fill")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(onAccent)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(accent))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(
                    active
                        ? String(localized: "action_pause", defaultValue: "暂停")
                        : String(localized: "ts_begin_ebb", defaultValue: "开始专注")
                )
            }

            HStack(spacing: 8) {
                Text(String(localized: "ts_stage_flood", defaultValue: "初晴"))
                    .font(.system(size: 10.5, weight: .semibold, design: .default))
                    .foregroundStyle(secondaryInk)

                FieldProgress(progress: ebb, ink: accent, faded: secondaryInk)
                .frame(height: 15)

                Text(String(localized: "ts_stage_strand", defaultValue: "暮合"))
                    .font(.system(size: 10.5, weight: .semibold, design: .default))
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
                String(localized: "ts_ctrl_wn_title", defaultValue: "野序自然声"),
                isOn: isOn,
                action: SetTidestoneWhiteNoiseIntent()
            ) { running in
                Label(
                    running
                        ? String(localized: "ts_ctrl_wn_on", defaultValue: "聆听中")
                        : String(localized: "ts_ctrl_wn_off", defaultValue: "自然声"),
                    systemImage: "wind"
                )
            }
            .tint(Color(.sRGB, red: 21 / 255.0, green: 74 / 255.0, blue: 75 / 255.0, opacity: 1.0))
        }
        .displayName(LocalizedStringResource("野序自然声"))
        .description(LocalizedStringResource("从控制中心、锁定屏幕或操作按钮开关离线自然声。"))
    }
}

struct TidestoneFocusControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "tidestone.control.focus", provider: TidestoneFocusValueProvider()) { isRunning in
            ControlWidgetToggle(
                String(localized: "ts_ctrl_focus_title", defaultValue: "野序专注时光"),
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
            .tint(Color(.sRGB, red: 21 / 255.0, green: 74 / 255.0, blue: 75 / 255.0, opacity: 1.0))
        }
        .displayName(LocalizedStringResource("野序专注时光"))
        .description(LocalizedStringResource("在控制中心、锁屏或操作按钮一键开启专注时光并同步天光进度。"))
    }
}
