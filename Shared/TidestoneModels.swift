import Foundation
import SwiftUI

// MARK: - Core Calm Technology & Tidestone Domain Models

/// Three primary operational modes unifying White Noise, Focus Ebb, and Pomodoro Tidal Cycles.
public enum TidestoneMode: String, CaseIterable, Codable, Sendable, Identifiable {
    case focus
    case pomodoro
    case whiteNoise

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .focus:
            return String(localized: "ts_mode_focus", defaultValue: "专注退潮")
        case .pomodoro:
            return String(localized: "ts_mode_pomodoro", defaultValue: "番茄潮汐")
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
            return String(localized: "ts_invite_focus", defaultValue: "留一段时间给手边的事。抬眼，看潮退了多远。")
        case .pomodoro:
            return String(localized: "ts_invite_pomodoro", defaultValue: "退潮时专注手边事，涨潮时松肩歇口气。")
        case .whiteNoise:
            return String(localized: "ts_invite_whitenoise", defaultValue: "不设倒计时。让这片海与自然声安静留在视野一角。")
        }
    }
}

/// Three-stone non-numeric peripheral time reading stages (三石读潮法).
public enum TidestoneStage: String, CaseIterable, Codable, Sendable, Identifiable {
    case flood
    case halfEbb
    case lowStrand

    public var id: String { rawValue }

    /// Standard thresholds along ebbProgress [0, 1] where Stone 2 and Stone 3+Causeway emerge.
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
            return String(localized: "ts_stage_flood", defaultValue: "满潮")
        case .halfEbb:
            return String(localized: "ts_stage_half", defaultValue: "半潮")
        case .lowStrand:
            return String(localized: "ts_stage_strand", defaultValue: "潮尽")
        }
    }

    public var readingCaption: String {
        switch self {
        case .flood:
            return String(localized: "ts_stage_flood_caption", defaultValue: "孤礁露在水面。")
        case .halfEbb:
            return String(localized: "ts_stage_half_caption", defaultValue: "中间的石脊露出，近岸的小石仍在水下。")
        case .lowStrand:
            return String(localized: "ts_stage_strand_caption", defaultValue: "三块石头与岸相连。画面停在这里，等你抬眼。")
        }
    }

    public var compactReading: String {
        switch self {
        case .flood:
            return String(localized: "ts_stage_flood_short", defaultValue: "孤礁初露")
        case .halfEbb:
            return String(localized: "ts_stage_half_short", defaultValue: "中脊显露")
        case .lowStrand:
            return String(localized: "ts_stage_strand_short", defaultValue: "三石连岸")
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

/// Lifecycle phase of the Tidestone clock.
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

/// Pomodoro tidal cadence presets (Focus Ebb minutes / Rest Flood minutes).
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
            return String(localized: "ts_pomo_45_10", defaultValue: "深度长潮 45·10")
        default:
            return String(localized: "ts_pomo_15_3", defaultValue: "轻快短潮 15·3")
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

    public func next() -> TidestoneWashDescriptor {
        let all = Self.allCases
        guard let idx = all.firstIndex(of: self) else { return .kilnOvertone }
        return all[(idx + 1) % all.count]
    }
}

/// Shared wall-clock Tidestone snapshot synchronized across Main App, Widgets, Live Activities, and Control Center.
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
    public var updatedAtEpoch: Double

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
        self.updatedAtEpoch = updatedAtEpoch.isFinite ? updatedAtEpoch : 0.0
    }

    public var washDescriptor: TidestoneWashDescriptor {
        TidestoneWashDescriptor(rawValue: washRawValue) ?? .kilnOvertone
    }

    /// Computes normalized ebb water recession [0.0 = Full Tide / 1 stone, 1.0 = Low Strand / 3 stones connected] at any timestamp.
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
            // During rest flood, phase progress 0->1 maps water rising back from 1.0 (low strand) -> 0.0 (full tide).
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
                ? String(localized: "ts_status_whitenoise_on", defaultValue: "静潮常伴")
                : String(localized: "ts_status_whitenoise_idle", defaultValue: "白噪音待命")
        }
        if phase.isRestFlood {
            return String(localized: "ts_status_flood_rest", defaultValue: "涨潮休整")
        }
        if phase == .completedStrand {
            return String(localized: "ts_stage_strand", defaultValue: "潮尽")
        }
        return stage(at: date).title
    }

    /// Expected completion Date when a timed ebb or flood phase is actively running.
    public var activePhaseEndDate: Date? {
        guard mode != .whiteNoise, phase.isRunning, let start = phaseStartEpoch else { return nil }
        return Date(timeIntervalSince1970: start + phaseDurationSeconds)
    }

    /// Builds battery-conscious WidgetKit timeline refresh dates aligned directly to stone emergence milestones.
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

        // Exact instants when Stone 2 (38%) and Stone 3 (82%) cross the water surface!
        let criticalFractions: [Double] = phase == .runningEbb
            ? [0.20, TidestoneStage.halfEbbThreshold, 0.60, TidestoneStage.lowStrandThreshold, 0.95]
            : [1.0 - TidestoneStage.lowStrandThreshold, 0.50, 1.0 - TidestoneStage.halfEbbThreshold]

        for frac in criticalFractions {
            let t = start + phaseDurationSeconds * frac
            if t > nowEpoch + 1.0 && t < endEpoch {
                epochs.append(t)
            }
        }

        // Smooth 2-minute ticks for short sessions (<= 30m) or 3-minute ticks for longer sessions so the water line visibly recedes.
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
            essence: String(localized: "calm_pillar_human_desc", defaultValue: "极简但不冷漠，克制但不失去个性。以三块礁石与温润声景取代冰冷仪表。")
        ),
        CalmAestheticPillar(
            id: "editorial",
            englishTitle: "Editorial Design",
            chineseTitle: String(localized: "calm_pillar_edit_zh", defaultValue: "编辑式设计"),
            essence: String(localized: "calm_pillar_edit_desc", defaultValue: "借鉴书籍、画册与版画装裱的排版秩序，留出安静呼吸的纸边与题记。")
        ),
        CalmAestheticPillar(
            id: "warm",
            englishTitle: "Warm Minimalism",
            chineseTitle: String(localized: "calm_pillar_warm_zh", defaultValue: "温暖极简主义"),
            essence: String(localized: "calm_pillar_warm_desc", defaultValue: "通过宣纸肌理、矿石青绿、朱砂印泥与毛毡琴音建立真实可触的情感温度。")
        ),
        CalmAestheticPillar(
            id: "wabisabi",
            englishTitle: "Wabi-Sabi Aesthetics",
            chineseTitle: String(localized: "calm_pillar_wabi_zh", defaultValue: "侘寂美学"),
            essence: String(localized: "calm_pillar_wabi_desc", defaultValue: "接纳手工撕边、不规则等高岩纹与版画刀触痕迹，让时间自然显露。")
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
