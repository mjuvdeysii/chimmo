import AppIntents
import Foundation
import SwiftUI
#if canImport(WidgetKit)
import WidgetKit
#endif
#if canImport(ActivityKit)
import ActivityKit
#endif

// MARK: - ActivityKit Live Activity & Dynamic Island Schema

#if canImport(ActivityKit)
public struct TidestoneActivityAttributes: ActivityAttributes, Sendable {
    public struct ContentState: Codable, Hashable, Sendable {
        public var modeRaw: String
        public var phaseRaw: String
        public var washRaw: String
        public var focusMinutes: Int
        public var restMinutes: Int
        public var cycleIndex: Int
        public var phaseStartEpoch: Double?
        public var phaseDurationSeconds: Double
        public var pausedProgress: Double
        public var manualScrubProgress: Double
        public var isPlayingAudio: Bool
        public var isNightAppearance: Bool
        public var appearanceModeRaw: String

        private enum CodingKeys: String, CodingKey {
            case modeRaw
            case phaseRaw
            case washRaw
            case focusMinutes
            case restMinutes
            case cycleIndex
            case phaseStartEpoch
            case phaseDurationSeconds
            case pausedProgress
            case manualScrubProgress
            case isPlayingAudio
            case isNightAppearance
            case appearanceModeRaw
        }

        public init(from shared: TidestoneSharedState) {
            self.modeRaw = shared.mode.rawValue
            self.phaseRaw = shared.phase.rawValue
            self.washRaw = shared.washRawValue
            self.focusMinutes = shared.focusMinutes
            self.restMinutes = shared.restMinutes
            self.cycleIndex = shared.pomodoroCycleIndex
            self.phaseStartEpoch = shared.phaseStartEpoch
            self.phaseDurationSeconds = shared.phaseDurationSeconds
            self.pausedProgress = shared.pausedProgress
            self.manualScrubProgress = shared.manualScrubProgress
            self.isPlayingAudio = shared.isPlayingAudio
            self.isNightAppearance = shared.isNightAppearance
            self.appearanceModeRaw = shared.appearanceModeRaw
        }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            self.modeRaw = try c.decode(String.self, forKey: .modeRaw)
            self.phaseRaw = try c.decode(String.self, forKey: .phaseRaw)
            self.washRaw = try c.decode(String.self, forKey: .washRaw)
            self.focusMinutes = try c.decode(Int.self, forKey: .focusMinutes)
            self.restMinutes = try c.decode(Int.self, forKey: .restMinutes)
            self.cycleIndex = try c.decode(Int.self, forKey: .cycleIndex)
            self.phaseStartEpoch = try c.decodeIfPresent(Double.self, forKey: .phaseStartEpoch)
            self.phaseDurationSeconds = try c.decode(Double.self, forKey: .phaseDurationSeconds)
            self.pausedProgress = try c.decode(Double.self, forKey: .pausedProgress)
            self.manualScrubProgress = try c.decodeIfPresent(Double.self, forKey: .manualScrubProgress) ?? 0.48
            self.isPlayingAudio = try c.decode(Bool.self, forKey: .isPlayingAudio)
            let decodedNight = try c.decodeIfPresent(Bool.self, forKey: .isNightAppearance) ?? false
            self.isNightAppearance = decodedNight
            self.appearanceModeRaw = try c.decodeIfPresent(String.self, forKey: .appearanceModeRaw) ?? (decodedNight ? "night" : "auto")
        }

        public var asSharedState: TidestoneSharedState {
            TidestoneSharedState(
                mode: TidestoneMode(rawValue: modeRaw) ?? .focus,
                phase: TidestonePhase(rawValue: phaseRaw) ?? .idle,
                focusMinutes: focusMinutes,
                restMinutes: restMinutes,
                pomodoroCycleIndex: cycleIndex,
                phaseStartEpoch: phaseStartEpoch,
                phaseDurationSeconds: phaseDurationSeconds,
                pausedProgress: pausedProgress,
                manualScrubProgress: manualScrubProgress,
                washRawValue: washRaw,
                isPlayingAudio: isPlayingAudio,
                isNightAppearance: isNightAppearance,
                appearanceModeRaw: appearanceModeRaw
            )
        }
    }

    public var instrumentName: String

    public init(instrumentName: String = "Mie & Mou") {
        self.instrumentName = instrumentName
    }
}
#endif

/// Serialized coordinator keeping at most one active Tidestone Live Activity synchronized with Widget & Control Center.
/// Benchmarked to Endel x Things 3: suppresses duplicate Live Activity cards during untimed `.whiteNoise` playback
/// (where `MPNowPlayingInfoCenter` already serves as the Lock Screen media player), reserving Live Activity strictly
/// for timed `.focus` and `.pomodoro` skylight spans on Dynamic Island and Lock Screen.
public actor TidestoneLiveActivityCoordinator {
    public static let shared = TidestoneLiveActivityCoordinator()
    private var isSyncing = false
    private var hasPending = false

    public func sync(with state: TidestoneSharedState) async {
        if isSyncing {
            hasPending = true
            return
        }
        isSyncing = true
        defer { isSyncing = false }

        repeat {
            hasPending = false
            await performSync(state: TidestoneSharedStore.load())
        } while hasPending
    }

    private func performSync(state: TidestoneSharedState) async {
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        if #available(iOS 18.0, *) {
            ControlCenter.shared.reloadAllControls()
        }
        #endif

        #if canImport(ActivityKit) && os(iOS)
        let shouldKeepLive: Bool = {
            guard state.mode != .whiteNoise else {
                return false
            }
            return state.phase.isRunning || state.phase.isPaused
        }()

        let existing = Activity<TidestoneActivityAttributes>.activities
        if !shouldKeepLive {
            for activity in existing {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
            return
        }

        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let contentState = TidestoneActivityAttributes.ContentState(from: state)
        let staleDate = state.activePhaseEndDate?.addingTimeInterval(60)
        let content = ActivityContent(state: contentState, staleDate: staleDate)

        if let primary = existing.first {
            await primary.update(content)
            for duplicate in existing.dropFirst() {
                await duplicate.end(nil, dismissalPolicy: .immediate)
            }
        } else {
            _ = try? Activity.request(
                attributes: TidestoneActivityAttributes(),
                content: content,
                pushType: nil
            )
        }
        #endif
    }
}

// MARK: - In-App Live Audio Bridge (Invoked When AudioPlaybackIntent Runs in Host App Process)

@MainActor
public final class TidestoneRuntimeBridge {
    public static let shared = TidestoneRuntimeBridge()

    public var onTogglePlayback: (() -> Void)?
    public var onSwitchMode: ((TidestoneMode) -> Void)?
    public var onCycleSound: (() -> Void)?
    public var onAdvancePhase: (() -> Void)?
    public var onSetWhiteNoiseRunning: ((Bool) -> Void)?
    public var onSetFocusRunning: ((Bool) -> Void)?

    private init() {}

    public var isAttachedToAudioEngine: Bool {
        onTogglePlayback != nil
    }
}

// MARK: - AppEnum Definitions for Interactive Widgets, Control Center & Shortcuts

public enum TidestoneModeAppEnum: String, AppEnum {
    case focus
    case pomodoro
    case whiteNoise

    public static var typeDisplayRepresentation: TypeDisplayRepresentation = "咩哞模式"
    public static var caseDisplayRepresentations: [TidestoneModeAppEnum: DisplayRepresentation] = [
        .focus: "专注时光",
        .pomodoro: "番茄节律",
        .whiteNoise: "白噪音"
    ]

    public var domainMode: TidestoneMode {
        switch self {
        case .focus: return .focus
        case .pomodoro: return .pomodoro
        case .whiteNoise: return .whiteNoise
        }
    }
}

// MARK: - Shared Pure State Mutation Fallbacks (When Host ViewModel Is Not Yet Instantiated)

public enum TidestoneIntentStateMutator {
    public static func togglePlayback(now: Date = Date()) -> TidestoneSharedState {
        var state = TidestoneSharedStore.load()
        let nowEpoch = now.timeIntervalSince1970

        if state.mode == .whiteNoise {
            state.isPlayingAudio.toggle()
            TidestoneSharedStore.save(state)
            return state
        }

        switch state.phase {
        case .idle, .completedStrand:
            state.phase = .runningEbb
            state.phaseDurationSeconds = Double(state.focusMinutes * 60)
            state.phaseStartEpoch = nowEpoch
            state.pausedProgress = 0.0
            state.isPlayingAudio = true
        case .runningEbb:
            state.pausedProgress = state.rawPhaseFraction(at: now)
            state.phase = .pausedEbb
            state.phaseStartEpoch = nil
            state.isPlayingAudio = false
        case .pausedEbb:
            let clamped = max(0.0, min(0.999, state.pausedProgress))
            state.phase = .runningEbb
            state.phaseStartEpoch = nowEpoch - clamped * state.phaseDurationSeconds
            state.isPlayingAudio = true
        case .runningFloodRest:
            state.pausedProgress = state.rawPhaseFraction(at: now)
            state.phase = .pausedFloodRest
            state.phaseStartEpoch = nil
            state.isPlayingAudio = false
        case .pausedFloodRest:
            let clamped = max(0.0, min(0.999, state.pausedProgress))
            state.phase = .runningFloodRest
            state.phaseStartEpoch = nowEpoch - clamped * state.phaseDurationSeconds
            state.isPlayingAudio = true
        }
        TidestoneSharedStore.save(state)
        return state
    }

    public static func switchMode(_ nextMode: TidestoneMode, now: Date = Date()) -> TidestoneSharedState {
        var state = TidestoneSharedStore.load()
        state.mode = nextMode
        let nowEpoch = now.timeIntervalSince1970
        switch nextMode {
        case .focus:
            state.phase = .runningEbb
            state.phaseDurationSeconds = Double(state.focusMinutes * 60)
            state.phaseStartEpoch = nowEpoch
            state.pausedProgress = 0.0
            state.isPlayingAudio = true
        case .pomodoro:
            state.phase = .runningEbb
            state.pomodoroCycleIndex = 1
            state.phaseDurationSeconds = Double(state.focusMinutes * 60)
            state.phaseStartEpoch = nowEpoch
            state.pausedProgress = 0.0
            state.isPlayingAudio = true
        case .whiteNoise:
            state.phase = .idle
            state.phaseStartEpoch = nil
            state.pausedProgress = 0.0
            if state.manualScrubProgress < 0.1 || state.manualScrubProgress > 0.9 {
                state.manualScrubProgress = 0.48
            }
            state.isPlayingAudio = true
        }
        TidestoneSharedStore.save(state)
        return state
    }

    public static func cycleSound() -> TidestoneSharedState {
        var state = TidestoneSharedStore.load()
        state.washRawValue = state.washDescriptor.next().rawValue
        TidestoneSharedStore.save(state)
        return state
    }

    public static func advancePhase(now: Date = Date()) -> TidestoneSharedState {
        var state = TidestoneSharedStore.load()
        let nowEpoch = now.timeIntervalSince1970
        if state.mode == .pomodoro {
            if state.phase.isRestFlood {
                state.pomodoroCycleIndex = (state.pomodoroCycleIndex % max(1, state.totalPomodoroCycles)) + 1
                state.phase = .runningEbb
                state.phaseDurationSeconds = Double(state.focusMinutes * 60)
                state.phaseStartEpoch = nowEpoch
                state.pausedProgress = 0.0
                state.isPlayingAudio = true
            } else {
                state.completedTidesToday += 1
                state.phase = .runningFloodRest
                state.phaseDurationSeconds = Double(state.restMinutes * 60)
                state.phaseStartEpoch = nowEpoch
                state.pausedProgress = 0.0
                state.isPlayingAudio = true
            }
        } else {
            state.phase = .idle
            state.phaseStartEpoch = nil
            state.pausedProgress = 0.0
            state.manualScrubProgress = 0.0
            state.isPlayingAudio = false
        }
        TidestoneSharedStore.save(state)
        return state
    }
}

// MARK: - Interactive Widget, Dynamic Island & Control Center Intents

/// Starts or pauses the active Tidestone tide & offline soundscape directly from a Widget or Live Activity.
public struct ToggleTidestonePlaybackIntent: AudioPlaybackIntent, LiveActivityIntent {
    public static var title: LocalizedStringResource = "开始或暂停咩哞声景"
    public static var description = IntentDescription("在桌面小组件、锁屏或灵动岛一键开始或暂停专注时光与自然白噪音。")

    public init() {}

    public func perform() async throws -> some IntentResult {
        let updated: TidestoneSharedState = await MainActor.run {
            if TidestoneRuntimeBridge.shared.isAttachedToAudioEngine {
                TidestoneRuntimeBridge.shared.onTogglePlayback?()
                return TidestoneSharedStore.load()
            } else {
                return TidestoneIntentStateMutator.togglePlayback()
            }
        }
        await TidestoneLiveActivityCoordinator.shared.sync(with: updated)
        return .result()
    }
}

/// Switches Tidestone directly between Focus Ebb, Pomodoro Tidal Cycles, and Ambient White Noise from a Widget.
public struct SwitchTidestoneModeIntent: AudioPlaybackIntent, LiveActivityIntent {
    public static var title: LocalizedStringResource = "切换咩哞模式"
    public static var description = IntentDescription("在专注时光、番茄节律与常伴白噪音三种模式间一键切换。")

    @Parameter(title: "模式", default: .focus)
    public var targetMode: TidestoneModeAppEnum

    public init() {
        self.targetMode = .focus
    }

    public init(targetMode: TidestoneModeAppEnum) {
        self.targetMode = targetMode
    }

    public func perform() async throws -> some IntentResult {
        let mode = targetMode.domainMode
        let updated: TidestoneSharedState = await MainActor.run {
            if TidestoneRuntimeBridge.shared.isAttachedToAudioEngine {
                TidestoneRuntimeBridge.shared.onSwitchMode?(mode)
                return TidestoneSharedStore.load()
            } else {
                return TidestoneIntentStateMutator.switchMode(mode)
            }
        }
        await TidestoneLiveActivityCoordinator.shared.sync(with: updated)
        return .result()
    }
}

/// Cycles through the 6 physical-modeled natural white noise soundscapes right on the Home Screen Widget.
public struct CycleTidestoneSoundIntent: AudioPlaybackIntent, LiveActivityIntent {
    public static var title: LocalizedStringResource = "切换咩哞自然白噪音"
    public static var description = IntentDescription("在细雨、溪流、山风、远雷、海浪与白噪之间循环切换。")

    public init() {}

    public func perform() async throws -> some IntentResult {
        let updated: TidestoneSharedState = await MainActor.run {
            if TidestoneRuntimeBridge.shared.isAttachedToAudioEngine {
                TidestoneRuntimeBridge.shared.onCycleSound?()
                return TidestoneSharedStore.load()
            } else {
                return TidestoneIntentStateMutator.cycleSound()
            }
        }
        await TidestoneLiveActivityCoordinator.shared.sync(with: updated)
        return .result()
    }
}

/// Advances Pomodoro between Focus Ebb and Rest Flood (or resets a finished single tide).
public struct AdvanceTidestonePhaseIntent: AudioPlaybackIntent, LiveActivityIntent {
    public static var title: LocalizedStringResource = "推进或重置专注阶段"
    public static var isDiscoverable: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult {
        let updated: TidestoneSharedState = await MainActor.run {
            if TidestoneRuntimeBridge.shared.isAttachedToAudioEngine {
                TidestoneRuntimeBridge.shared.onAdvancePhase?()
                return TidestoneSharedStore.load()
            } else {
                return TidestoneIntentStateMutator.advancePhase()
            }
        }
        await TidestoneLiveActivityCoordinator.shared.sync(with: updated)
        return .result()
    }
}

/// Control Center / Action Button stateful toggle for White Noise.
public struct SetTidestoneWhiteNoiseIntent: SetValueIntent, AudioPlaybackIntent, LiveActivityIntent {
    public static var title: LocalizedStringResource = "咩哞白噪音开关"
    public static var isDiscoverable: Bool = false

    @Parameter(title: "开启")
    public var value: Bool

    public init() {
        self.value = false
    }

    public func perform() async throws -> some IntentResult {
        let desired = value
        let updated: TidestoneSharedState = await MainActor.run {
            if TidestoneRuntimeBridge.shared.isAttachedToAudioEngine {
                TidestoneRuntimeBridge.shared.onSetWhiteNoiseRunning?(desired)
                return TidestoneSharedStore.load()
            } else {
                var s = TidestoneSharedStore.load()
                if desired {
                    s = TidestoneIntentStateMutator.switchMode(.whiteNoise)
                } else {
                    s.isPlayingAudio = false
                    if s.phase.isRunning {
                        s = TidestoneIntentStateMutator.togglePlayback()
                    } else {
                        TidestoneSharedStore.save(s)
                    }
                }
                return s
            }
        }
        await TidestoneLiveActivityCoordinator.shared.sync(with: updated)
        return .result()
    }
}

/// Control Center / Action Button stateful toggle for 25-minute Focus Tide.
public struct SetTidestoneFocusIntent: SetValueIntent, AudioPlaybackIntent, LiveActivityIntent {
    public static var title: LocalizedStringResource = "咩哞专注时光开关"
    public static var isDiscoverable: Bool = false

    @Parameter(title: "专注中")
    public var value: Bool

    public init() {
        self.value = false
    }

    public func perform() async throws -> some IntentResult {
        let desired = value
        let updated: TidestoneSharedState = await MainActor.run {
            if TidestoneRuntimeBridge.shared.isAttachedToAudioEngine {
                TidestoneRuntimeBridge.shared.onSetFocusRunning?(desired)
                return TidestoneSharedStore.load()
            } else {
                var s = TidestoneSharedStore.load()
                if desired {
                    s = TidestoneIntentStateMutator.switchMode(.focus)
                } else if s.phase.isRunning {
                    s = TidestoneIntentStateMutator.togglePlayback()
                }
                return s
            }
        }
        await TidestoneLiveActivityCoordinator.shared.sync(with: updated)
        return .result()
    }
}

/// Launches the app directly into Full-Screen Tidestone Ambient Viewing Mode (`chimmo://fullscreen`).
public struct OpenTidestoneFullScreenIntent: AppIntent {
    public static var title: LocalizedStringResource = "打开咩哞满屏静观"
    public static var description = IntentDescription("直接进入满屏山坡草甸光影静观界面，作为桌边天光伴侣与离线自然白噪音背景。")
    public static var openAppWhenRun: Bool = true

    public init() {}

    public func perform() async throws -> some IntentResult & OpensIntent {
        return .result(opensIntent: OpenURLIntent(TidestoneLinks.fullScreen))
    }
}
