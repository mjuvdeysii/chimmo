import Foundation
import SwiftUI

// MARK: - Core Calm Technology & Mie & Mou Meadow Skylight Domain Models

/// Three primary operational modes unifying White Noise, Focus Skylight, and Pomodoro Cycles.
public enum TidestoneMode: String, CaseIterable, Codable, Sendable, Identifiable {
    case focus
    case pomodoro
    case whiteNoise

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .focus:
            return String(localized: "ts_mode_focus", defaultValue: "专注时光")
        case .pomodoro:
            return String(localized: "ts_mode_pomodoro", defaultValue: "番茄节律")
        case .whiteNoise:
            return String(localized: "ts_mode_whitenoise", defaultValue: "白噪音")
        }
    }

    public var shortTitle: String {
        switch self {
        case .focus:
            return String(localized: "ts_mode_focus_short", defaultValue: "专注")
        case .pomodoro:
            return String(localized: "ts_mode_pomodoro_short", defaultValue: "番茄")
        case .whiteNoise:
            return String(localized: "ts_mode_whitenoise_short", defaultValue: "白噪")
        }
    }

    public var invitationLine: String {
        switch self {
        case .focus:
            return String(localized: "ts_invite_focus", defaultValue: "留一段时间给手边的事。抬眼，看天光漫过山坡。")
        case .pomodoro:
            return String(localized: "ts_invite_pomodoro", defaultValue: "天光移步时专注手边事，晴风回舒时松肩歇口气。")
        case .whiteNoise:
            return String(localized: "ts_invite_whitenoise", defaultValue: "不设倒计时。让山坡风声与咩哞安静陪在手边。")
        }
    }
}

/// Three-stage non-numeric peripheral skylight reading stages (三段天光感知：初晴 -> 云漫 -> 暮合).
public enum TidestoneStage: String, CaseIterable, Codable, Sendable, Identifiable {
    case flood
    case halfEbb
    case lowStrand

    public var id: String { rawValue }

    /// Standard thresholds along progress [0, 1] where Mid-Sky Cloud Drift (38%) and Amber Dusk (82%) unfold.
    public static let halfEbbThreshold: Double = 0.38
    public static let lowStrandThreshold: Double = 0.82

    public static func from(ebbProgress: Double) -> TidestoneStage {
        let p = ebbProgress.isFinite ? max(0.0, min(1.0, ebbProgress)) : 0.0
        if p < halfEbbThreshold {
            return .flood
        } else if p < lowStrandThreshold {
            return .halfEbb
        } else {
            return .lowStrand
        }
    }

    public var exposedStoneCount: Int {
        switch self {
        case .flood: return 1
        case .halfEbb: return 2
        case .lowStrand: return 3
        }
    }

    public var title: String {
        switch self {
        case .flood:
            return String(localized: "ts_stage_flood", defaultValue: "初晴")
        case .halfEbb:
            return String(localized: "ts_stage_half", defaultValue: "云漫")
        case .lowStrand:
            return String(localized: "ts_stage_strand", defaultValue: "暮合")
        }
    }

    public var readingCaption: String {
        switch self {
        case .flood:
            return String(localized: "ts_stage_flood_caption", defaultValue: "晨光刚漫过远山，咩与哞在草坡安坐。")
        case .halfEbb:
            return String(localized: "ts_stage_half_caption", defaultValue: "流云轻轻掠过半坡，风声与琴音正温润。")
        case .lowStrand:
            return String(localized: "ts_stage_strand_caption", defaultValue: "暮光柔和落在草甸尽头，初星微亮，等你抬眼。")
        }
    }

    public var compactReading: String {
        switch self {
        case .flood:
            return String(localized: "ts_stage_flood_short", defaultValue: "晨光初起")
        case .halfEbb:
            return String(localized: "ts_stage_half_short", defaultValue: "流云过半")
        case .lowStrand:
            return String(localized: "ts_stage_strand_short", defaultValue: "暮星微亮")
        }
    }

    public var representativeProgress: Double {
        switch self {
        case .flood: return 0.10
        case .halfEbb: return 0.58
        case .lowStrand: return 0.96
        }
    }
}

/// Lifecycle phase of the Mie & Mou skylight span clock.
public enum TidestonePhase: String, Codable, Sendable {
    case idle
    case runningEbb
    case pausedEbb
    case runningFloodRest
    case pausedFloodRest
    case completedStrand

    public var isRunning: Bool {
        self == .runningEbb || self == .runningFloodRest
    }

    public var isPaused: Bool {
        self == .pausedEbb || self == .pausedFloodRest
    }

    public var isRestFlood: Bool {
        self == .runningFloodRest || self == .pausedFloodRest
    }
}

/// Pomodoro cadence presets (Focus minutes / Rest minutes).
public struct TidestonePomodoroPreset: Identifiable, Equatable, Codable, Sendable {
    public let id: String
    public let focusMinutes: Int
    public let restMinutes: Int

    public init(id: String, focusMinutes: Int, restMinutes: Int) {
        self.id = id
        self.focusMinutes = focusMinutes
        self.restMinutes = restMinutes
    }

    public var badgeLabel: String {
        "\(focusMinutes)·\(restMinutes)"
    }

    public var detailLabel: String {
        switch id {
        case "classic_25_5":
            return String(localized: "ts_pomo_25_5", defaultValue: "经典番茄 25·5")
        case "deep_45_10":
            return String(localized: "ts_pomo_45_10", defaultValue: "深度长节 45·10")
        default:
            return String(localized: "ts_pomo_15_3", defaultValue: "轻快短节 15·3")
        }
    }

    public static let all: [TidestonePomodoroPreset] = [
        TidestonePomodoroPreset(id: "classic_25_5", focusMinutes: 25, restMinutes: 5),
        TidestonePomodoroPreset(id: "deep_45_10", focusMinutes: 45, restMinutes: 10),
        TidestonePomodoroPreset(id: "light_15_3", focusMinutes: 15, restMinutes: 3)
    ]
}

/// Lightweight cross-target soundscape descriptor mirrored with `AcousticWashKind` raw values.
public enum TidestoneWashDescriptor: String, CaseIterable, Codable, Sendable, Identifiable {
    case rainBrown
    case streamWater
    case breezePink
    case distantThunder
    case kilnOvertone
    case mistWhite

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .rainBrown: return String(localized: "wash_rain_brown", defaultValue: "细雨")
        case .streamWater: return String(localized: "wash_stream_water", defaultValue: "溪流")
        case .breezePink: return String(localized: "wash_breeze_pink", defaultValue: "山风")
        case .distantThunder: return String(localized: "wash_distant_thunder", defaultValue: "远雷")
        case .kilnOvertone: return String(localized: "wash_kiln_overtone", defaultValue: "海浪")
        case .mistWhite: return String(localized: "wash_mist_white", defaultValue: "白噪")
        }
    }

    public var symbolName: String {
        switch self {
        case .rainBrown: return "cloud.rain.fill"
        case .streamWater: return "drop.fill"
        case .breezePink: return "wind"
        case .distantThunder: return "cloud.bolt.rain.fill"
        case .kilnOvertone: return "water.waves"
        case .mistWhite: return "cloud.fog.fill"
        }
    }

    /// Four-character emotional micro-climate tag displayed on the prairie skylight stage when switching white noise modes.
    public var poeticMoodTag: String {
        switch self {
        case .rainBrown: return String(localized: "wash_mood_rain", defaultValue: "雨幕润坡")
        case .streamWater: return String(localized: "wash_mood_stream", defaultValue: "清涧绕坡")
        case .breezePink: return String(localized: "wash_mood_breeze", defaultValue: "长风拂苇")
        case .distantThunder: return String(localized: "wash_mood_thunder", defaultValue: "云低雷远")
        case .kilnOvertone: return String(localized: "wash_mood_waves", defaultValue: "潮声漫湾")
        case .mistWhite: return String(localized: "wash_mood_mist", defaultValue: "云雾漫坡")
        }
    }

    public func next() -> TidestoneWashDescriptor {
        let all = Self.allCases
        guard let idx = all.firstIndex(of: self) else { return .kilnOvertone }
        return all[(idx + 1) % all.count]
    }
}

/// Shared wall-clock skylight snapshot synchronized across Main App, Widgets, Live Activities, and Control Center.
public struct TidestoneSharedState: Codable, Equatable, Sendable {
    public var mode: TidestoneMode
    public var phase: TidestonePhase
    public var focusMinutes: Int
    public var restMinutes: Int
    public var pomodoroCycleIndex: Int
    public var totalPomodoroCycles: Int
    public var completedTidesToday: Int
    public var phaseStartEpoch: Double?
    public var phaseDurationSeconds: Double
    public var pausedProgress: Double
    public var manualScrubProgress: Double
    public var washRawValue: String
    public var bandRawValue: String
    public var isPlayingAudio: Bool
    public var isNightAppearance: Bool
    /// Explicit user theme preference (`"auto" | "day" | "night"`) so Home Screen & StandBy widgets
    /// honor explicit Day/Night overrides while dynamically following system Light/Dark when `"auto"`.
    public var appearanceModeRaw: String
    public var updatedAtEpoch: Double

    private enum CodingKeys: String, CodingKey {
        case mode
        case phase
        case focusMinutes
        case restMinutes
        case pomodoroCycleIndex
        case totalPomodoroCycles
        case completedTidesToday
        case phaseStartEpoch
        case phaseDurationSeconds
        case pausedProgress
        case manualScrubProgress
        case washRawValue
        case bandRawValue
        case isPlayingAudio
        case isNightAppearance
        case appearanceModeRaw
        case updatedAtEpoch
    }

    public init(
        mode: TidestoneMode = .focus,
        phase: TidestonePhase = .idle,
        focusMinutes: Int = 25,
        restMinutes: Int = 5,
        pomodoroCycleIndex: Int = 1,
        totalPomodoroCycles: Int = 4,
        completedTidesToday: Int = 0,
        phaseStartEpoch: Double? = nil,
        phaseDurationSeconds: Double = 25.0 * 60.0,
        pausedProgress: Double = 0.0,
        manualScrubProgress: Double = 0.0,
        washRawValue: String = TidestoneWashDescriptor.kilnOvertone.rawValue,
        bandRawValue: String = "alpha",
        isPlayingAudio: Bool = false,
        isNightAppearance: Bool = false,
        appearanceModeRaw: String = "auto",
        updatedAtEpoch: Double = Date().timeIntervalSince1970
    ) {
        self.mode = mode
        self.phase = phase
        self.focusMinutes = max(1, min(180, focusMinutes))
        self.restMinutes = max(1, min(60, restMinutes))
        self.pomodoroCycleIndex = max(1, min(12, pomodoroCycleIndex))
        self.totalPomodoroCycles = max(1, min(12, totalPomodoroCycles))
        self.completedTidesToday = max(0, min(999, completedTidesToday))
        self.phaseStartEpoch = phaseStartEpoch
        self.phaseDurationSeconds = phaseDurationSeconds.isFinite ? max(5.0, min(180.0 * 60.0, phaseDurationSeconds)) : 1500.0
        self.pausedProgress = pausedProgress.isFinite ? max(0.0, min(1.0, pausedProgress)) : 0.0
        self.manualScrubProgress = manualScrubProgress.isFinite ? max(0.0, min(1.0, manualScrubProgress)) : 0.0
        self.washRawValue = washRawValue
        self.bandRawValue = bandRawValue
        self.isPlayingAudio = isPlayingAudio
        self.isNightAppearance = isNightAppearance
        self.appearanceModeRaw = ["auto", "day", "night"].contains(appearanceModeRaw) ? appearanceModeRaw : "auto"
        self.updatedAtEpoch = updatedAtEpoch.isFinite ? updatedAtEpoch : 0.0
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let mode = try c.decodeIfPresent(TidestoneMode.self, forKey: .mode) ?? .focus
        let phase = try c.decodeIfPresent(TidestonePhase.self, forKey: .phase) ?? .idle
        let focusMinutes = try c.decodeIfPresent(Int.self, forKey: .focusMinutes) ?? 25
        let restMinutes = try c.decodeIfPresent(Int.self, forKey: .restMinutes) ?? 5
        let pomodoroCycleIndex = try c.decodeIfPresent(Int.self, forKey: .pomodoroCycleIndex) ?? 1
        let totalPomodoroCycles = try c.decodeIfPresent(Int.self, forKey: .totalPomodoroCycles) ?? 4
        let completedTidesToday = try c.decodeIfPresent(Int.self, forKey: .completedTidesToday) ?? 0
        let phaseStartEpoch = try c.decodeIfPresent(Double.self, forKey: .phaseStartEpoch)
        let phaseDurationSeconds = try c.decodeIfPresent(Double.self, forKey: .phaseDurationSeconds) ?? 1500.0
        let pausedProgress = try c.decodeIfPresent(Double.self, forKey: .pausedProgress) ?? 0.0
        let manualScrubProgress = try c.decodeIfPresent(Double.self, forKey: .manualScrubProgress) ?? 0.0
        let washRawValue = try c.decodeIfPresent(String.self, forKey: .washRawValue) ?? TidestoneWashDescriptor.kilnOvertone.rawValue
        let bandRawValue = try c.decodeIfPresent(String.self, forKey: .bandRawValue) ?? "alpha"
        let isPlayingAudio = try c.decodeIfPresent(Bool.self, forKey: .isPlayingAudio) ?? false
        let isNightAppearance = try c.decodeIfPresent(Bool.self, forKey: .isNightAppearance) ?? false
        let appearanceModeRaw = try c.decodeIfPresent(String.self, forKey: .appearanceModeRaw) ?? (isNightAppearance ? "night" : "auto")
        let updatedAtEpoch = try c.decodeIfPresent(Double.self, forKey: .updatedAtEpoch) ?? 0.0

        self.init(
            mode: mode,
            phase: phase,
            focusMinutes: focusMinutes,
            restMinutes: restMinutes,
            pomodoroCycleIndex: pomodoroCycleIndex,
            totalPomodoroCycles: totalPomodoroCycles,
            completedTidesToday: completedTidesToday,
            phaseStartEpoch: phaseStartEpoch,
            phaseDurationSeconds: phaseDurationSeconds,
            pausedProgress: pausedProgress,
            manualScrubProgress: manualScrubProgress,
            washRawValue: washRawValue,
            bandRawValue: bandRawValue,
            isPlayingAudio: isPlayingAudio,
            isNightAppearance: isNightAppearance,
            appearanceModeRaw: appearanceModeRaw,
            updatedAtEpoch: updatedAtEpoch
        )
    }

    /// Resolves Day vs. Night for Home Screen & StandBy widgets:
    /// Explicit `.day` / `.night` always wins; `.auto` follows the widget host's live system color scheme.
    public func resolvedWidgetIsNight(systemIsDark: Bool) -> Bool {
        switch appearanceModeRaw {
        case "day": return false
        case "night": return true
        default: return systemIsDark
        }
    }

    public var washDescriptor: TidestoneWashDescriptor {
        TidestoneWashDescriptor(rawValue: washRawValue) ?? .kilnOvertone
    }

    /// Computes normalized skylight progression [0.0 = Morning Glow, 1.0 = Amber Dusk] at any timestamp.
    public func ebbProgress(at date: Date = Date()) -> Double {
        if mode == .whiteNoise {
            return manualScrubProgress.isFinite ? max(0.0, min(1.0, manualScrubProgress)) : 0.48
        }
        switch phase {
        case .idle:
            return manualScrubProgress
        case .completedStrand:
            return 1.0
        case .pausedEbb:
            return max(0.0, min(1.0, pausedProgress))
        case .pausedFloodRest:
            return max(0.0, min(1.0, 1.0 - pausedProgress))
        case .runningEbb:
            let p = rawPhaseFraction(at: date)
            return max(0.0, min(1.0, p))
        case .runningFloodRest:
            let p = rawPhaseFraction(at: date)
            return max(0.0, min(1.0, 1.0 - p))
        }
    }

    /// Raw elapsed fraction [0, 1] within the active timed phase.
    public func rawPhaseFraction(at date: Date = Date()) -> Double {
        guard phaseDurationSeconds > 0 else { return 0.0 }
        if phase.isPaused {
            return max(0.0, min(1.0, pausedProgress))
        }
        guard phase.isRunning, let start = phaseStartEpoch else {
            return phase == .completedStrand ? 1.0 : 0.0
        }
        let elapsed = max(0.0, date.timeIntervalSince1970 - start)
        return max(0.0, min(1.0, elapsed / phaseDurationSeconds))
    }

    /// Remaining whole seconds in the active or paused timed phase (`0` for untimed White Noise).
    public func remainingSeconds(at date: Date = Date()) -> Int {
        guard mode != .whiteNoise else { return 0 }
        switch phase {
        case .idle:
            return focusMinutes * 60
        case .completedStrand:
            return 0
        case .pausedEbb, .pausedFloodRest:
            let rem = phaseDurationSeconds * (1.0 - max(0.0, min(1.0, pausedProgress)))
            return max(0, Int(ceil(rem)))
        case .runningEbb, .runningFloodRest:
            guard let start = phaseStartEpoch else { return Int(ceil(phaseDurationSeconds)) }
            let rem = phaseDurationSeconds - max(0.0, date.timeIntervalSince1970 - start)
            return max(0, Int(ceil(rem)))
        }
    }

    public func stage(at date: Date = Date()) -> TidestoneStage {
        TidestoneStage.from(ebbProgress: ebbProgress(at: date))
    }

    public func statusBadgeText(at date: Date = Date()) -> String {
        if mode == .whiteNoise {
            return isPlayingAudio
                ? String(localized: "ts_status_whitenoise_on", defaultValue: "山坡常伴")
                : String(localized: "ts_status_whitenoise_idle", defaultValue: "白噪音待命")
        }
        if phase.isRestFlood {
            return String(localized: "ts_status_flood_rest", defaultValue: "晴风小憩")
        }
        if phase == .completedStrand {
            return String(localized: "ts_stage_strand", defaultValue: "暮合")
        }
        return stage(at: date).title
    }

    /// Expected completion Date when a timed focus or rest phase is actively running.
    public var activePhaseEndDate: Date? {
        guard mode != .whiteNoise, phase.isRunning, let start = phaseStartEpoch else { return nil }
        return Date(timeIntervalSince1970: start + phaseDurationSeconds)
    }

    /// Builds battery-conscious WidgetKit timeline refresh dates aligned directly to skylight milestones (38% & 82%).
    public func widgetTimelineDates(from now: Date = Date()) -> [Date] {
        guard mode != .whiteNoise, phase.isRunning, let start = phaseStartEpoch, phaseDurationSeconds > 5 else {
            return [now, now.addingTimeInterval(30 * 60)]
        }
        let endEpoch = start + phaseDurationSeconds
        let nowEpoch = now.timeIntervalSince1970
        guard endEpoch > nowEpoch else {
            return [now]
        }

        var epochs: [Double] = [nowEpoch, endEpoch]

        let criticalFractions: [Double] = phase == .runningEbb
            ? [0.20, TidestoneStage.halfEbbThreshold, 0.60, TidestoneStage.lowStrandThreshold, 0.95]
            : [1.0 - TidestoneStage.lowStrandThreshold, 0.50, 1.0 - TidestoneStage.halfEbbThreshold]

        for frac in criticalFractions {
            let t = start + phaseDurationSeconds * frac
            if t > nowEpoch + 1.0 && t < endEpoch {
                epochs.append(t)
            }
        }

        let stepSeconds: Double = phaseDurationSeconds <= 1800 ? 120.0 : 180.0
        var cursor = nowEpoch + stepSeconds
        while cursor < endEpoch - 5.0 && epochs.count < 36 {
            epochs.append(cursor)
            cursor += stepSeconds
        }

        let sortedUnique = Array(Set(epochs.map { ($0 * 2.0).rounded() / 2.0 })).sorted()
        return sortedUnique.map { Date(timeIntervalSince1970: $0) }
    }
}

// MARK: - Cross-Process Persistence Store

public enum TidestoneSharedStore {
    public static let appGroupIdentifier = "group.app.chimmo"
    public static let storageKey = "app.chimmo.tidestone.sharedState.v3"

    public static var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: appGroupIdentifier) ?? .standard
    }

    public static func load(from overrideDefaults: UserDefaults? = nil) -> TidestoneSharedState {
        let primary = overrideDefaults ?? sharedDefaults
        if let data = primary.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(TidestoneSharedState.self, from: data) {
            return decoded
        }
        if overrideDefaults == nil,
           let fallbackData = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(TidestoneSharedState.self, from: fallbackData) {
            return decoded
        }
        return TidestoneSharedState()
    }

    public static func save(_ state: TidestoneSharedState, to overrideDefaults: UserDefaults? = nil) {
        var stamped = state
        stamped.updatedAtEpoch = Date().timeIntervalSince1970
        guard let data = try? JSONEncoder().encode(stamped) else { return }
        if let overrideDefaults {
            overrideDefaults.set(data, forKey: storageKey)
            return
        }
        sharedDefaults.set(data, forKey: storageKey)
        if sharedDefaults !== UserDefaults.standard {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
}

// MARK: - Calm Technology & Four Design Languages Specimen Metadata

public struct CalmAestheticPillar: Identifiable, Sendable {
    public let id: String
    public let englishTitle: String
    public let chineseTitle: String
    public let essence: String

    public static let all: [CalmAestheticPillar] = [
        CalmAestheticPillar(
            id: "humanistic",
            englishTitle: "Humanistic Minimalism",
            chineseTitle: String(localized: "calm_pillar_human_zh", defaultValue: "人文主义极简"),
            essence: String(localized: "calm_pillar_human_desc", defaultValue: "极简但不冰冷。以山坡草甸的天光云影与咩哞陪伴取代焦虑跳秒仪表。")
        ),
        CalmAestheticPillar(
            id: "editorial",
            englishTitle: "Editorial Design",
            chineseTitle: String(localized: "calm_pillar_edit_zh", defaultValue: "绘本式留白"),
            essence: String(localized: "calm_pillar_edit_desc", defaultValue: "借鉴经典自然绘本与艺术画册的呼吸秩序，把大面积视觉空间留给光影与风。")
        ),
        CalmAestheticPillar(
            id: "warm",
            englishTitle: "Warm Minimalism",
            chineseTitle: String(localized: "calm_pillar_warm_zh", defaultValue: "温暖器物质感"),
            essence: String(localized: "calm_pillar_warm_desc", defaultValue: "以温润素瓷、草木青绿、晨昏暖光与毛毡钢琴泛音建立真实可触的情感温度。")
        ),
        CalmAestheticPillar(
            id: "wabisabi",
            englishTitle: "Natural Cadence",
            chineseTitle: String(localized: "calm_pillar_wabi_zh", defaultValue: "自然呼吸节律"),
            essence: String(localized: "calm_pillar_wabi_desc", defaultValue: "顺应晨光、流云、暮色与雨风的柔和演进，让一段时间的流逝安静可感。")
        )
    ]
}

// MARK: - Deep Link URLs Shared by Widgets & App

public enum TidestoneLinks {
    public static let fullScreen = URL(string: "chimmo://fullscreen")!
    public static let focus = URL(string: "chimmo://focus")!
    public static let pomodoro = URL(string: "chimmo://pomodoro")!
    public static let whiteNoise = URL(string: "chimmo://whitenoise")!
    public static let postcard = URL(string: "chimmo://postcard")!
}
