import AVFAudio
import Combine
import Foundation
import QuartzCore
import SwiftUI
#if os(iOS)
import UIKit
#endif

/// Appearance mode across Day, Night, and System Automatic themes.
public enum ChimmoAppearanceMode: String, CaseIterable, Codable, Sendable, Identifiable {
    case auto
    case day
    case night

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .auto: return String(localized: "appearance_auto", defaultValue: "随系统")
        case .day: return String(localized: "appearance_day", defaultValue: "浅色白天")
        case .night: return String(localized: "appearance_night", defaultValue: "深色夜间")
        }
    }

    public var badgeText: String {
        switch self {
        case .auto: return String(localized: "appearance_auto_short", defaultValue: "自动")
        case .day: return String(localized: "appearance_day_short", defaultValue: "白天")
        case .night: return String(localized: "appearance_night_short", defaultValue: "夜间")
        }
    }

    public var iconName: String {
        switch self {
        case .auto: return "circle.lefthalf.filled"
        case .day: return "sun.max.fill"
        case .night: return "moon.stars.fill"
        }
    }

    public var colorScheme: ColorScheme? {
        switch self {
        case .auto: return nil
        case .day: return .light
        case .night: return .dark
        }
    }
}

public enum ChimmoPlayMode: String, CaseIterable, Codable, Sendable, Identifiable {
    case repeatAll
    case repeatOne
    case shuffle

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .repeatAll: return String(localized: "player_mode_repeat_all", defaultValue: "列表循环")
        case .repeatOne: return String(localized: "player_mode_repeat_one", defaultValue: "单曲循环")
        case .shuffle: return String(localized: "player_mode_shuffle", defaultValue: "随机播放")
        }
    }

    public var iconName: String {
        switch self {
        case .repeatAll: return "repeat"
        case .repeatOne: return "repeat.1"
        case .shuffle: return "shuffle"
        }
    }
}

@MainActor
public final class TrackPlaybackClock: ObservableObject {
    @Published public var elapsedSeconds: Double = 0.0
    @Published public var totalDuration: Double = 60.0
    private var sampledAt = CACurrentMediaTime()

    // Only the Metal callback interpolates. SwiftUI continues to observe whole seconds.
    func position(at instant: Double, advancing: Bool) -> Double {
        guard advancing else { return elapsedSeconds }
        return min(totalDuration, elapsedSeconds + max(0, min(1.08, instant - sampledAt)))
    }

    public init() {}

    public func update(elapsed: Double, duration: Double) {
        let safeDur = duration.isFinite ? max(1.0, duration) : 60.0
        let safeEl = elapsed.isFinite ? max(0.0, min(safeDur, elapsed)) : 0.0
        if abs(totalDuration - safeDur) > 0.05 {
            totalDuration = safeDur
        }
        sampledAt = CACurrentMediaTime()
        if abs(elapsedSeconds - safeEl) > 0.05 {
            elapsedSeconds = safeEl
        }
    }
}

/// Unified single-source-of-truth ViewModel for Fieldscore v3.1:
/// Coordinates the 3-stage prairie skylight clock (Focus, Pomodoro, Nature Sounds),
/// unified 40-piece full-length chamber music catalog shared across Home, Full-Screen & Library,
/// universal symmetric On/Off toggles across every layer and preset,
/// 1024px full-bleed Lock Screen artwork, day/night synced Live Activity, and 44-voice offline DSP audio.
@MainActor
public final class ResonanceViewModel: ObservableObject {
    public let router: HalfDuplexAudioRouter
    public let synth: FeltPianoSynth
    public let capturePipeline: HumCapturePipeline
    public let stats: ResonanceStatsStore
    public let playbackClock = TrackPlaybackClock()

    @Published public var selectedBand: BrainwaveBand = .alpha
    @Published public var beatHz: Double = BrainwaveBand.alpha.defaultBeatHz
    @Published public var carrierHz: Double = BrainwaveBand.alpha.defaultCarrierHz
    @Published public var washKind: AcousticWashKind = .kilnOvertone
    @Published private(set) var fieldMix = FieldMix.wilderness
    @Published private(set) var fieldMap = FieldMap()
    private(set) var fieldRevision: UInt64 = 0
    @Published private(set) var fieldBookmark: FieldBookmark?
    @Published public var noiseGain: Double = AcousticWashKind.kilnOvertone.noiseGain
    @Published public var overtoneWarmth: Double = AcousticWashKind.kilnOvertone.overtoneWarmth
    @Published public var waveLevel: Double = BrainwaveBand.alpha.defaultTrioBalance.wave
    @Published public var musicLevel: Double = BrainwaveBand.alpha.defaultTrioBalance.music
    @Published public var selectedMusicIndex: Int = 2
    @Published public var selectedSpecimenKey: String = "satie_gymnopedie" {
        didSet {
            preferences.set(selectedSpecimenKey, forKey: Keys.selectedSpecimenKey)
            if oldValue != selectedSpecimenKey {
                if pausedTrackSpecimenKey != selectedSpecimenKey {
                    pausedTrackOffsetSeconds = 0.0
                    ambientMusicElapsedSeconds = 0.0
                    pausedTrackSpecimenKey = selectedSpecimenKey
                }
                if !isSpecimenPlaying {
                    playbackClock.update(
                        elapsed: pausedTrackSpecimenKey == selectedSpecimenKey ? pausedTrackOffsetSeconds : 0.0,
                        duration: currentAmbientSpecimen.totalDuration
                    )
                }
            }
        }
    }
    public private(set) var musicNotePulse: Int = 0
    @Published public var playMode: ChimmoPlayMode {
        didSet {
            preferences.set(playMode.rawValue, forKey: Keys.playMode)
        }
    }

    // MARK: - Skylight & Timer Core State

    @Published public var tidestoneMode: TidestoneMode = .focus
    @Published public private(set) var tidestonePhase: TidestonePhase = .idle
    @Published public var tidestoneFocusMinutes: Int = 25
    @Published public var tidestoneRestMinutes: Int = 5
    @Published public var tidestonePomodoroPresetID: String = "classic_25_5"
    @Published public private(set) var pomodoroCycleIndex: Int = 1
    public let totalPomodoroCycles: Int = 4
    @Published public private(set) var completedTidesToday: Int = 0

    @Published public private(set) var tidestoneEbbProgress: Double = 0.0
    @Published public private(set) var tidestoneRemainingSeconds: Int = 25 * 60
    @Published public var isDemo24sActive: Bool = false

    @Published public var isShowingRemainingTime: Bool = false

    @Published public var isTidestoneFullScreenPresented: Bool = false
    @Published public var isTidestoneGuidePresented: Bool = false
    @Published public var tidestonePostcardInscription: String = ""

    public private(set) var liveAcousticEnergy: Double = 0.0
    @Published public private(set) var canUndoTidestoneReset: Bool = false

    @Published public var fullScreenLuminance: Double {
        didSet {
            let clamped = fullScreenLuminance.isFinite ? max(0.15, min(1.0, fullScreenLuminance)) : 1.0
            if abs(fullScreenLuminance - clamped) > 0.0001 {
                fullScreenLuminance = clamped
                return
            }
            preferences.set(clamped, forKey: Keys.fullScreenLuminance)
        }
    }

    @Published public var tidalMilestoneChimesEnabled: Bool {
        didSet {
            preferences.set(tidalMilestoneChimesEnabled, forKey: Keys.tidalMilestoneChimesEnabled)
        }
    }

    @Published public var pureAmbientWashOnly: Bool {
        didSet {
            preferences.set(pureAmbientWashOnly, forKey: Keys.pureAmbientWashOnly)
            if isResonancePlaying {
                pushSynthBedState()
            }
            syncNowPlaying()
        }
    }

    @Published public private(set) var isResonancePlaying: Bool = false
    @Published public private(set) var activePreset: ResonancePreset? = nil
    @Published public private(set) var activeCapsule: FrissonCapsule? = nil
    @Published public private(set) var activeSpecimen: MelodyDocument? = nil
    @Published public private(set) var isSpecimenPlaying: Bool = false
    public private(set) var specimenElapsedSeconds: Double = 0.0
    public private(set) var ambientMusicElapsedSeconds: Double = 0.0

    @Published public var matchedHumHz: Double? = nil
    @Published public var humMatchMessage: String? = nil

    @Published public var isHeadphonesConnected: Bool = false
    @Published public var frissonCharge: Double = 0.0
    @Published public var isFrissonCharging: Bool = false
    @Published public var frissonBurstPulse: Int = 0

    @Published public var sleepTimerMinutes: Int? = nil
    @Published public private(set) var sleepRemainingSeconds: Int = 0
    let sleepTimerDidExpire = PassthroughSubject<Void, Never>()

    @Published public var isNightLampPresented: Bool = false
    @Published public var isHumSheetPresented: Bool = false
    @Published public var isCardSharePresented: Bool = false

    @Published public var appearanceMode: ChimmoAppearanceMode {
        didSet {
            preferences.set(appearanceMode.rawValue, forKey: Keys.appearanceMode)
            resolvedDarkMode = resolvedIsNight(systemScheme: lastSystemScheme)
            syncTidestoneSharedSnapshot()
            syncNowPlaying()
        }
    }

    @Published public var hapticsEnabled: Bool {
        didSet {
            preferences.set(hapticsEnabled, forKey: Keys.hapticsEnabled)
            AcousticHapticsEngine.shared.isEnabled = hapticsEnabled
        }
    }

    @Published public var hasCompletedOnboarding: Bool {
        didSet {
            preferences.set(hasCompletedOnboarding, forKey: Keys.hasCompletedOnboarding)
        }
    }

    public enum OnboardingIntent: String, CaseIterable, Identifiable, Sendable {
        case sleep
        case unwind
        case focus
        case pureRain

        public var id: String { rawValue }
    }

    private struct TidestoneResetUndoSnapshot {
        let capturedAtMonotonic: Double
        let mode: TidestoneMode
        let phase: TidestonePhase
        let elapsedBeforeReset: Double
        let phaseDurationSeconds: Double
        let pausedFraction: Double
        let manualScrub: Double
        let ebbProgress: Double
        let remainingSeconds: Int
        let pomodoroCycleIndex: Int
        let lastAnnouncedStage: TidestoneStage
        let wasPlayingAudio: Bool
        let wasDemo24s: Bool
    }

    private enum Keys {
        static let appearanceMode = "app.chimmo.appearanceMode"
        static let hapticsEnabled = "app.chimmo.hapticsEnabled"
        static let tidalMilestoneChimesEnabled = "app.chimmo.tidalMilestoneChimesEnabled"
        static let fullScreenLuminance = "app.chimmo.fullScreenLuminance"
        static let fieldBookmark = "app.chimmo.field.bookmark.v1"
        static let pureAmbientWashOnly = "app.chimmo.pureAmbientWashOnly"
        static let hasCompletedOnboarding = "app.chimmo.hasCompletedOnboarding.v1"
        static let selectedSpecimenKey = "app.chimmo.selectedSpecimenKey.v3"
        static let playMode = "app.chimmo.playMode.v1"
    }

    private let preferences: UserDefaults
    private let enableLiveSystemIntegration: Bool
    private let nowPlaying: NowPlayingResonanceController
    private var sleepTimerTask: Task<Void, Never>?
    private var sleepMonotonicDeadline: Double?
    private var performancePlaying = false
    var sleepTimerCountingDown: Bool { sleepMonotonicDeadline != nil }
    private var tidestonePhaseStartEpoch: Double?
    private var tidestonePhaseDurationSeconds: Double = 25.0 * 60.0
    private var tidestonePausedFraction: Double = 0.0
    private var tidestoneManualScrub: Double = 0.0
    private var lastAnnouncedEbbStage: TidestoneStage = .flood
    private var pendingResetUndoSnapshot: TidestoneResetUndoSnapshot?
    private var resetUndoExpireTask: Task<Void, Never>?
    private var revealTimeHideTask: Task<Void, Never>?
    private var frissonChargeTask: Task<Void, Never>?
    private var specimenPlaybackTask: Task<Void, Never>?
    private var ambientMusicTask: Task<Void, Never>?
    private var lastAcousticTickMonotonic: Double = CACurrentMediaTime()
    private var isSceneActive: Bool = true
    private var wasInterruptedBySystem: Bool = false
    private var routeObserverToken: NSObjectProtocol?
    private var statsCancellable: AnyCancellable?
    private var audioReady: Bool = false
    private var lastSystemScheme: ColorScheme = .light
    private var resolvedDarkMode: Bool = false

    private var lastNonZeroNoiseLevel: Double = 0.55
    private var lastNonZeroWaveLevel: Double = 0.36
    private var lastNonZeroMusicLevel: Double = 0.48
    private var startedFromWeatherTapWhileIdle: Bool = false
    private var pausedTrackOffsetSeconds: Double = 0.0
    private var pausedTrackSpecimenKey: String? = nil

    public init(
        preferences: UserDefaults = .standard,
        statsStore: ResonanceStatsStore? = nil,
        enableSystemNowPlaying: Bool = true
    ) {
        self.preferences = preferences
        self.enableLiveSystemIntegration = enableSystemNowPlaying
        let r = HalfDuplexAudioRouter()
        let s = FeltPianoSynth(router: r)
        let cap = HumCapturePipeline(router: r, synth: s)
        self.router = r
        self.synth = s
        self.capturePipeline = cap
        self.stats = statsStore ?? ResonanceStatsStore(preferences: preferences)
        self.nowPlaying = NowPlayingResonanceController(enabled: enableSystemNowPlaying)

        if let rawAppearance = preferences.string(forKey: Keys.appearanceMode),
           let savedMode = ChimmoAppearanceMode(rawValue: rawAppearance) {
            self.appearanceMode = savedMode
        } else {
            self.appearanceMode = .auto
        }

        if preferences.object(forKey: Keys.hapticsEnabled) != nil {
            self.hapticsEnabled = preferences.bool(forKey: Keys.hapticsEnabled)
        } else {
            self.hapticsEnabled = true
        }

        if preferences.object(forKey: Keys.tidalMilestoneChimesEnabled) != nil {
            self.tidalMilestoneChimesEnabled = preferences.bool(forKey: Keys.tidalMilestoneChimesEnabled)
        } else {
            self.tidalMilestoneChimesEnabled = true
        }

        if preferences.object(forKey: Keys.fullScreenLuminance) != nil {
            let savedLum = preferences.double(forKey: Keys.fullScreenLuminance)
            self.fullScreenLuminance = savedLum.isFinite ? max(0.15, min(1.0, savedLum)) : 1.0
        } else {
            self.fullScreenLuminance = 1.0
        }

        self.pureAmbientWashOnly = preferences.bool(forKey: Keys.pureAmbientWashOnly)
        self.hasCompletedOnboarding = preferences.bool(forKey: Keys.hasCompletedOnboarding)
        if let savedSpecKey = preferences.string(forKey: Keys.selectedSpecimenKey),
           SpecimenLibrary.specimen(forKey: savedSpecKey) != nil {
            self.selectedSpecimenKey = savedSpecKey
        } else {
            self.selectedSpecimenKey = "satie_gymnopedie"
        }

        if let rawPlayMode = preferences.string(forKey: Keys.playMode),
           let savedPlayMode = ChimmoPlayMode(rawValue: rawPlayMode) {
            self.playMode = savedPlayMode
        } else {
            self.playMode = .repeatAll
        }

        AcousticHapticsEngine.shared.isEnabled = self.hapticsEnabled
        self.isHeadphonesConnected = r.isHeadphonesConnected
        self.resolvedDarkMode = (self.appearanceMode == .night)

        self.statsCancellable = self.stats.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }

        s.onPlaybackInterruptedBySystem = { [weak self] in
            Task { @MainActor [weak self] in
                self?.pauseFromSystemInterruption()
            }
        }
        s.onPlaybackResumedBySystem = { [weak self] in
            Task { @MainActor [weak self] in
                self?.resumeFromSystemInterruption()
            }
        }

        if let data = preferences.data(forKey: Keys.fieldBookmark), data.count < 16_384,
           let saved = try? PropertyListDecoder().decode(FieldBookmark.self, from: data), saved.mix != nil {
            fieldBookmark = saved
        }
        restorePersistedTidestoneState(from: preferences)
        if self.noiseLevel > 0.05 {
            self.lastNonZeroNoiseLevel = self.noiseLevel
        }
        self.lastNonZeroWaveLevel = max(0.28, self.waveLevel)
        self.lastNonZeroMusicLevel = max(0.35, self.musicLevel)
        self.pausedTrackSpecimenKey = self.selectedSpecimenKey
        self.playbackClock.update(elapsed: 0.0, duration: self.currentAmbientSpecimen.totalDuration)
        s.setTidalHorizonProgress(self.tidestoneEbbProgress)
        installRouteObserver()
        bindRemoteCommands()
        if enableSystemNowPlaying {
            bindTidestoneWidgetRuntimeBridge()
        }
    }

    deinit {
        if let token = routeObserverToken {
            NotificationCenter.default.removeObserver(token)
        }
    }

    // MARK: - Skylight Computed Properties & Controls

    public var currentTidestoneStage: TidestoneStage {
        TidestoneStage.from(ebbProgress: tidestoneEbbProgress)
    }

    public var currentTidestoneWashDescriptor: TidestoneWashDescriptor {
        TidestoneWashDescriptor(rawValue: washKind.rawValue) ?? .kilnOvertone
    }

    public var isTidestoneRulerLocked: Bool {
        tidestoneMode != .whiteNoise && (tidestonePhase.isRunning || tidestonePhase.isPaused)
    }

    public var tidestoneStageHeadline: String {
        if tidestoneMode == .whiteNoise {
            return isResonancePlaying
                ? "\(washKind.title) · \(currentTidestoneWashDescriptor.poeticMoodTag)"
                : "\(currentTidestoneStage.title) · \(washKind.title)"
        }
        if tidestonePhase.isRestFlood {
            return String(localized: "ts_status_flood_rest", defaultValue: "晴风小憩")
        }
        return currentTidestoneStage.title
    }

    public var tidestoneReadingDescription: String {
        if tidestoneMode == .whiteNoise {
            return isResonancePlaying
                ? washKind.companionNote
                : TidestoneMode.whiteNoise.invitationLine
        }
        if tidestonePhase.isRestFlood {
            return String(localized: "ts_flood_rest_caption", defaultValue: "天光正轻缓回舒，放松视线与肩膀，等下一段专注。")
        }
        return currentTidestoneStage.readingCaption
    }

    public var formattedRemainingMinutesLabel: String {
        let secs = max(0, tidestoneRemainingSeconds)
        if isDemo24sActive || secs < 60 {
            return String(format: String(localized: "ts_rem_seconds_fmt", defaultValue: "余 %lld 秒"), Int64(secs))
        }
        let mins = Int64(ceil(Double(secs) / 60.0))
        return String(format: String(localized: "ts_rem_minutes_fmt", defaultValue: "余 %lld 分"), mins)
    }

    /// True only when `kind` is actively producing sound right now (eliminating false "lit while paused" states).
    public func isWeatherWashActivelyPlaying(_ kind: AcousticWashKind) -> Bool {
        isResonancePlaying && washKind == kind && noiseLevel > 0.02
    }

    public func setFullScreenLuminance(_ value: Double) {
        let clamped = value.isFinite ? max(0.15, min(1.0, value)) : 1.0
        fullScreenLuminance = clamped
    }

    public func cycleFullScreenLuminancePreset() {
        let presets: [Double] = [1.0, 0.68, 0.38, 0.18]
        let current = fullScreenLuminance
        if let idx = presets.firstIndex(where: { abs($0 - current) < 0.09 }) {
            fullScreenLuminance = presets[(idx + 1) % presets.count]
        } else {
            fullScreenLuminance = 1.0
        }
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playScrubTick()
        }
    }

    public func toggleRevealRemainingTime() {
        revealTimeHideTask?.cancel()
        revealTimeHideTask = nil
        isShowingRemainingTime.toggle()
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playScrubTick()
        }
        if isShowingRemainingTime {
            revealTimeHideTask = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 6_000_000_000)
                guard !Task.isCancelled, let self else { return }
                withAnimation(.easeInOut(duration: 0.25)) {
                    self.isShowingRemainingTime = false
                }
            }
        }
    }

    public func scrubTidestoneRuler(to progress: Double) {
        guard !isTidestoneRulerLocked else { return }
        clearResetUndoBanner()
        let clamped = progress.isFinite ? max(0.0, min(1.0, progress)) : 0.0
        let prevStage = currentTidestoneStage
        tidestoneManualScrub = clamped
        tidestoneEbbProgress = clamped
        synth.setTidalHorizonProgress(clamped)
        if tidestonePhase == .completedStrand {
            tidestonePhase = .idle
        }
        let nextStage = currentTidestoneStage
        if nextStage != prevStage && hapticsEnabled {
            AcousticHapticsEngine.shared.playScrubTick()
        }
        syncTidestoneSharedSnapshot()
    }

    public func selectTidestoneMode(_ mode: TidestoneMode, autoStart: Bool = false) {
        clearResetUndoBanner()
        isDemo24sActive = false
        tidestoneMode = mode
        switch mode {
        case .focus:
            if tidestonePhase.isRestFlood {
                tidestonePhase = .idle
            }
            if !tidestonePhase.isRunning && !tidestonePhase.isPaused {
                tidestonePhaseDurationSeconds = Double(tidestoneFocusMinutes * 60)
                tidestoneRemainingSeconds = tidestoneFocusMinutes * 60
                tidestoneEbbProgress = tidestoneManualScrub
                lastAnnouncedEbbStage = TidestoneStage.from(ebbProgress: tidestoneEbbProgress)
            }
        case .pomodoro:
            if let preset = TidestonePomodoroPreset.all.first(where: { $0.id == tidestonePomodoroPresetID }) {
                tidestoneFocusMinutes = preset.focusMinutes
                tidestoneRestMinutes = preset.restMinutes
            }
            if !tidestonePhase.isRunning && !tidestonePhase.isPaused {
                tidestonePhaseDurationSeconds = Double(tidestoneFocusMinutes * 60)
                tidestoneRemainingSeconds = tidestoneFocusMinutes * 60
                tidestoneEbbProgress = 0.0
                lastAnnouncedEbbStage = .flood
            }
        case .whiteNoise:
            tidestonePhase = .idle
            tidestonePhaseStartEpoch = nil
            tidestonePausedFraction = 0.0
            if tidestoneManualScrub < 0.08 || tidestoneManualScrub > 0.92 {
                tidestoneManualScrub = 0.48
            }
            tidestoneEbbProgress = tidestoneManualScrub
            tidestoneRemainingSeconds = 0
            lastAnnouncedEbbStage = TidestoneStage.from(ebbProgress: tidestoneEbbProgress)
        }
        synth.setTidalHorizonProgress(tidestoneEbbProgress)

        if autoStart {
            startTidestoneSession()
        } else {
            syncTidestoneSharedSnapshot()
        }
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playScrubTick()
        }
    }

    public func setFocusDuration(minutes: Int) {
        clearResetUndoBanner()
        let clamped = max(1, min(180, minutes))
        isDemo24sActive = false
        tidestoneFocusMinutes = clamped
        if tidestoneMode != .focus {
            tidestoneMode = .focus
        }
        tidestonePhase = .idle
        tidestonePhaseStartEpoch = nil
        tidestonePausedFraction = 0.0
        tidestoneManualScrub = 0.0
        tidestoneEbbProgress = 0.0
        lastAnnouncedEbbStage = .flood
        tidestonePhaseDurationSeconds = Double(clamped * 60)
        tidestoneRemainingSeconds = clamped * 60
        synth.setTidalHorizonProgress(0.0)
        syncTidestoneSharedSnapshot()
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playScrubTick()
        }
    }

    public func selectPomodoroPreset(_ preset: TidestonePomodoroPreset) {
        clearResetUndoBanner()
        isDemo24sActive = false
        tidestoneMode = .pomodoro
        tidestonePomodoroPresetID = preset.id
        tidestoneFocusMinutes = preset.focusMinutes
        tidestoneRestMinutes = preset.restMinutes
        pomodoroCycleIndex = 1
        tidestonePhase = .idle
        tidestonePhaseStartEpoch = nil
        tidestonePausedFraction = 0.0
        tidestoneEbbProgress = 0.0
        lastAnnouncedEbbStage = .flood
        tidestonePhaseDurationSeconds = Double(preset.focusMinutes * 60)
        tidestoneRemainingSeconds = preset.focusMinutes * 60
        synth.setTidalHorizonProgress(0.0)
        syncTidestoneSharedSnapshot()
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playScrubTick()
        }
    }

    public func startTidestoneDemo24Seconds() {
        clearResetUndoBanner()
        startedFromWeatherTapWhileIdle = false
        isDemo24sActive = true
        if tidestoneMode == .whiteNoise {
            tidestoneMode = .focus
        }
        let nowEpoch = Date().timeIntervalSince1970
        tidestonePhase = .runningEbb
        tidestonePhaseDurationSeconds = 24.0
        tidestonePhaseStartEpoch = nowEpoch
        tidestonePausedFraction = 0.0
        tidestoneManualScrub = 0.0
        tidestoneEbbProgress = 0.0
        lastAnnouncedEbbStage = .flood
        tidestoneRemainingSeconds = 24
        synth.setTidalHorizonProgress(0.0)
        startResonancePlayback()
        syncTidestoneSharedSnapshot()
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playScrubTick()
        }
    }

    public func toggleTidestoneSession() {
        if tidestoneMode == .whiteNoise {
            toggleResonancePlayback()
            syncTidestoneSharedSnapshot()
            return
        }
        if tidestonePhase.isRunning {
            pauseTidestoneSession()
        } else {
            startTidestoneSession()
        }
    }

    public func startTidestoneSession() {
        clearResetUndoBanner()
        startedFromWeatherTapWhileIdle = false
        if tidestoneMode == .whiteNoise {
            if !fieldMix.audible && noiseLevel <= 0.02 && effectiveWaveLevel <= 0.02 && musicLevel <= 0.02 {
                noiseGain = max(0.18, washKind.noiseGain)
            }
            startResonancePlayback()
            syncTidestoneSharedSnapshot()
            return
        }

        let nowEpoch = Date().timeIntervalSince1970
        switch tidestonePhase {
        case .idle, .completedStrand:
            isDemo24sActive = false
            tidestonePhase = .runningEbb
            tidestonePhaseDurationSeconds = Double(tidestoneFocusMinutes * 60)
            tidestonePhaseStartEpoch = nowEpoch
            tidestonePausedFraction = 0.0
            tidestoneManualScrub = 0.0
            tidestoneEbbProgress = 0.0
            lastAnnouncedEbbStage = .flood
            tidestoneRemainingSeconds = tidestoneFocusMinutes * 60
        case .pausedEbb:
            let clamped = max(0.0, min(0.999, tidestonePausedFraction))
            tidestonePhase = .runningEbb
            tidestonePhaseStartEpoch = nowEpoch - clamped * tidestonePhaseDurationSeconds
            lastAnnouncedEbbStage = TidestoneStage.from(ebbProgress: tidestoneEbbProgress)
        case .pausedFloodRest:
            let clamped = max(0.0, min(0.999, tidestonePausedFraction))
            tidestonePhase = .runningFloodRest
            tidestonePhaseStartEpoch = nowEpoch - clamped * tidestonePhaseDurationSeconds
        case .runningEbb, .runningFloodRest:
            break
        }

        if !fieldMix.audible && noiseLevel <= 0.02 && effectiveWaveLevel <= 0.02 && musicLevel <= 0.02 {
            noiseGain = max(0.18, washKind.noiseGain)
        }
        synth.setTidalHorizonProgress(tidestoneEbbProgress)
        startResonancePlayback()
        syncTidestoneSharedSnapshot()
    }

    public func pauseTidestoneSession() {
        if tidestonePhase == .runningEbb {
            tidestonePausedFraction = currentRawTidestoneFraction(at: Date())
            tidestonePhase = .pausedEbb
            tidestonePhaseStartEpoch = nil
        } else if tidestonePhase == .runningFloodRest {
            tidestonePausedFraction = currentRawTidestoneFraction(at: Date())
            tidestonePhase = .pausedFloodRest
            tidestonePhaseStartEpoch = nil
        }
        pauseResonancePlayback()
        syncTidestoneSharedSnapshot()
    }

    public func resetTidestoneToFullTide() {
        let now = Date()
        let hasActiveProgress = tidestonePhase != .idle || tidestoneEbbProgress > 0.01
        if hasActiveProgress {
            let elapsedBeforeReset: Double = {
                if let start = tidestonePhaseStartEpoch, tidestonePhase.isRunning {
                    return max(0.0, now.timeIntervalSince1970 - start)
                }
                return tidestonePausedFraction * tidestonePhaseDurationSeconds
            }()
            pendingResetUndoSnapshot = TidestoneResetUndoSnapshot(
                capturedAtMonotonic: CACurrentMediaTime(),
                mode: tidestoneMode,
                phase: tidestonePhase,
                elapsedBeforeReset: elapsedBeforeReset,
                phaseDurationSeconds: tidestonePhaseDurationSeconds,
                pausedFraction: tidestonePausedFraction,
                manualScrub: tidestoneManualScrub,
                ebbProgress: tidestoneEbbProgress,
                remainingSeconds: tidestoneRemainingSeconds,
                pomodoroCycleIndex: pomodoroCycleIndex,
                lastAnnouncedStage: lastAnnouncedEbbStage,
                wasPlayingAudio: isResonancePlaying,
                wasDemo24s: isDemo24sActive
            )
            canUndoTidestoneReset = true
            armResetUndoExpiryTimer()
        }

        isDemo24sActive = false
        tidestonePhase = .idle
        tidestonePhaseStartEpoch = nil
        tidestonePausedFraction = 0.0
        tidestoneManualScrub = 0.0
        tidestoneEbbProgress = 0.0
        lastAnnouncedEbbStage = .flood
        pomodoroCycleIndex = 1
        tidestonePhaseDurationSeconds = Double(tidestoneFocusMinutes * 60)
        tidestoneRemainingSeconds = tidestoneMode == .whiteNoise ? 0 : tidestoneFocusMinutes * 60
        synth.setTidalHorizonProgress(0.0)
        pauseResonancePlayback()
        syncTidestoneSharedSnapshot()
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playScrubTick()
        }
    }

    public func undoResetTidestone() {
        guard let snap = pendingResetUndoSnapshot else { return }
        clearResetUndoBanner()

        let undoDelay = max(0.0, min(6.0, CACurrentMediaTime() - snap.capturedAtMonotonic))
        tidestoneMode = snap.mode
        tidestonePhase = snap.phase
        tidestonePhaseDurationSeconds = snap.phaseDurationSeconds
        tidestonePausedFraction = snap.pausedFraction
        tidestoneManualScrub = snap.manualScrub
        tidestoneEbbProgress = snap.ebbProgress
        tidestoneRemainingSeconds = snap.remainingSeconds
        pomodoroCycleIndex = snap.pomodoroCycleIndex
        lastAnnouncedEbbStage = snap.lastAnnouncedStage
        isDemo24sActive = snap.wasDemo24s

        if snap.phase.isRunning {
            let resumedElapsed = min(max(0.0, snap.phaseDurationSeconds - 0.5), snap.elapsedBeforeReset + undoDelay)
            tidestonePhaseStartEpoch = Date().timeIntervalSince1970 - resumedElapsed
            stepTidestoneWallClock(now: Date())
        } else {
            tidestonePhaseStartEpoch = nil
        }

        synth.setTidalHorizonProgress(tidestoneEbbProgress)
        if snap.wasPlayingAudio {
            startResonancePlayback()
        } else {
            syncTidestoneSharedSnapshot()
            syncNowPlaying()
        }
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playConsonantGlow(intensity: 0.45)
        }
    }

    private func armResetUndoExpiryTimer() {
        resetUndoExpireTask?.cancel()
        resetUndoExpireTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard !Task.isCancelled, let self else { return }
            withAnimation(.easeInOut(duration: 0.22)) {
                self.canUndoTidestoneReset = false
                self.pendingResetUndoSnapshot = nil
            }
        }
    }

    private func clearResetUndoBanner() {
        resetUndoExpireTask?.cancel()
        resetUndoExpireTask = nil
        pendingResetUndoSnapshot = nil
        if canUndoTidestoneReset {
            canUndoTidestoneReset = false
        }
    }

    public func advanceTidestonePhase() {
        clearResetUndoBanner()
        let nowEpoch = Date().timeIntervalSince1970
        isDemo24sActive = false
        if tidestoneMode == .pomodoro {
            if tidestonePhase.isRestFlood {
                pomodoroCycleIndex = (pomodoroCycleIndex % totalPomodoroCycles) + 1
                tidestonePhase = .runningEbb
                tidestonePhaseDurationSeconds = Double(tidestoneFocusMinutes * 60)
                tidestonePhaseStartEpoch = nowEpoch
                tidestonePausedFraction = 0.0
                tidestoneEbbProgress = 0.0
                lastAnnouncedEbbStage = .flood
                tidestoneRemainingSeconds = tidestoneFocusMinutes * 60
                synth.setTidalHorizonProgress(0.0)
                if !isResonancePlaying {
                    startResonancePlayback()
                }
                if tidalMilestoneChimesEnabled {
                    prepareAudioEngineIfNeeded()
                    synth.playTidalMilestoneChime(.halfEbbStone2, rootHz: carrierHz)
                }
            } else {
                completedTidesToday += 1
                tidestonePhase = .runningFloodRest
                tidestonePhaseDurationSeconds = Double(tidestoneRestMinutes * 60)
                tidestonePhaseStartEpoch = nowEpoch
                tidestonePausedFraction = 0.0
                tidestoneEbbProgress = 1.0
                tidestoneRemainingSeconds = tidestoneRestMinutes * 60
                synth.setTidalHorizonProgress(1.0)
                if !isResonancePlaying {
                    startResonancePlayback()
                }
                if tidalMilestoneChimesEnabled {
                    prepareAudioEngineIfNeeded()
                    synth.playTidalMilestoneChime(.floodRestBegin, rootHz: carrierHz)
                }
            }
            if hapticsEnabled {
                AcousticHapticsEngine.shared.playResolutionExhale()
            }
            syncTidestoneSharedSnapshot()
            syncNowPlaying()
        } else {
            resetTidestoneToFullTide()
        }
    }

    public func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == "chimmo" else { return }
        let host = (url.host ?? url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))).lowercased()
        refreshFromSharedWidgetStateIfNewer()

        switch host {
        case "fullscreen":
            isTidestoneFullScreenPresented = true
        case "focus":
            selectTidestoneMode(.focus, autoStart: !tidestonePhase.isRunning)
            isTidestoneFullScreenPresented = true
        case "pomodoro":
            selectTidestoneMode(.pomodoro, autoStart: !tidestonePhase.isRunning)
            isTidestoneFullScreenPresented = true
        case "whitenoise":
            selectTidestoneMode(.whiteNoise, autoStart: !isResonancePlaying)
            isTidestoneFullScreenPresented = true
        case "postcard":
            isCardSharePresented = true
        default: break
        }
    }

    private func currentRawTidestoneFraction(at date: Date) -> Double {
        guard tidestonePhaseDurationSeconds > 0 else { return 0.0 }
        if tidestonePhase.isPaused {
            return max(0.0, min(1.0, tidestonePausedFraction))
        }
        guard tidestonePhase.isRunning, let start = tidestonePhaseStartEpoch else {
            return tidestonePhase == .completedStrand ? 1.0 : 0.0
        }
        let elapsed = max(0.0, date.timeIntervalSince1970 - start)
        return max(0.0, min(1.0, elapsed / tidestonePhaseDurationSeconds))
    }

    private func announceTidalMilestone(kind: TidestoneMilestoneChimeKind, stoneCount: Int?) {
        if tidalMilestoneChimesEnabled {
            prepareAudioEngineIfNeeded()
            synth.playTidalMilestoneChime(kind, rootHz: carrierHz)
        }
        if let count = stoneCount, hapticsEnabled {
            AcousticHapticsEngine.shared.playTidalStoneEmergence(stoneCount: count)
        }
    }

    private func stepTidestoneWallClock(now: Date = Date()) {
        guard tidestoneMode != .whiteNoise, tidestonePhase.isRunning, let start = tidestonePhaseStartEpoch else {
            return
        }
        let elapsed = max(0.0, now.timeIntervalSince1970 - start)
        let dur = max(1.0, tidestonePhaseDurationSeconds)

        if elapsed >= dur {
            if tidestonePhase == .runningEbb {
                tidestoneEbbProgress = 1.0
                tidestoneRemainingSeconds = 0
                lastAnnouncedEbbStage = .lowStrand
                synth.setTidalHorizonProgress(1.0)
                if !isDemo24sActive {
                    completedTidesToday += 1
                    stats.recordSessionCompleted(band: selectedBand)
                }
                let completedFullPomodoroSet = (tidestoneMode == .pomodoro && pomodoroCycleIndex >= totalPomodoroCycles)
                isDemo24sActive = false

                announceTidalMilestone(
                    kind: completedFullPomodoroSet ? .pomodoroSetComplete : .lowStrandThreeStones,
                    stoneCount: 3
                )

                if tidestoneMode == .pomodoro {
                    tidestonePhase = .runningFloodRest
                    tidestonePhaseDurationSeconds = Double(tidestoneRestMinutes * 60)
                    tidestonePhaseStartEpoch = now.timeIntervalSince1970
                    tidestonePausedFraction = 0.0
                    tidestoneRemainingSeconds = tidestoneRestMinutes * 60
                } else {
                    tidestonePhase = .completedStrand
                    tidestonePhaseStartEpoch = nil
                    tidestonePausedFraction = 1.0
                    pauseResonancePlayback()
                }
                syncTidestoneSharedSnapshot()
                syncNowPlaying()
            } else if tidestonePhase == .runningFloodRest {
                pomodoroCycleIndex = (pomodoroCycleIndex % totalPomodoroCycles) + 1
                tidestonePhase = .runningEbb
                tidestonePhaseDurationSeconds = Double(tidestoneFocusMinutes * 60)
                tidestonePhaseStartEpoch = now.timeIntervalSince1970
                tidestonePausedFraction = 0.0
                tidestoneEbbProgress = 0.0
                lastAnnouncedEbbStage = .flood
                tidestoneRemainingSeconds = tidestoneFocusMinutes * 60
                synth.setTidalHorizonProgress(0.0)
                announceTidalMilestone(kind: .halfEbbStone2, stoneCount: nil)
                if hapticsEnabled {
                    AcousticHapticsEngine.shared.playResolutionExhale()
                }
                syncTidestoneSharedSnapshot()
                syncNowPlaying()
            }
            return
        }

        let frac = max(0.0, min(1.0, elapsed / dur))
        let rem = max(0, Int(ceil(dur - elapsed)))
        if tidestoneRemainingSeconds != rem {
            tidestoneRemainingSeconds = rem
        }
        if tidestonePhase == .runningEbb {
            tidestoneEbbProgress = frac
            synth.setTidalHorizonProgress(frac)
            let stageNow = TidestoneStage.from(ebbProgress: frac)
            if lastAnnouncedEbbStage == .flood && stageNow == .halfEbb {
                lastAnnouncedEbbStage = .halfEbb
                announceTidalMilestone(kind: .halfEbbStone2, stoneCount: 2)
                syncNowPlaying()
            } else if stageNow == .lowStrand && lastAnnouncedEbbStage != .lowStrand {
                lastAnnouncedEbbStage = .lowStrand
            }
        } else if tidestonePhase == .runningFloodRest {
            let floodProgress = 1.0 - frac
            tidestoneEbbProgress = floodProgress
            synth.setTidalHorizonProgress(floodProgress)
        }
    }

    private func restorePersistedTidestoneState(from defaults: UserDefaults) {
        let saved = TidestoneSharedStore.load(from: enableLiveSystemIntegration ? nil : defaults)
        tidestoneMode = saved.mode
        tidestoneFocusMinutes = saved.focusMinutes
        tidestoneRestMinutes = saved.restMinutes
        pomodoroCycleIndex = saved.pomodoroCycleIndex
        completedTidesToday = saved.completedTidesToday
        tidestoneManualScrub = saved.manualScrubProgress
        if let savedWash = AcousticWashKind(rawValue: saved.washRawValue) {
            washKind = savedWash
            noiseGain = savedWash.noiseGain
            overtoneWarmth = savedWash.overtoneWarmth
        }
        tidestonePhase = saved.phase
        tidestonePhaseStartEpoch = saved.phaseStartEpoch
        tidestonePhaseDurationSeconds = saved.phaseDurationSeconds
        tidestonePausedFraction = saved.pausedProgress

        let now = Date()
        if tidestonePhase.isRunning {
            if let start = tidestonePhaseStartEpoch, now.timeIntervalSince1970 >= start + tidestonePhaseDurationSeconds {
                tidestonePhase = .completedStrand
                tidestonePhaseStartEpoch = nil
                tidestoneEbbProgress = 1.0
                tidestoneRemainingSeconds = 0
                lastAnnouncedEbbStage = .lowStrand
            } else {
                tidestoneEbbProgress = saved.ebbProgress(at: now)
                tidestoneRemainingSeconds = saved.remainingSeconds(at: now)
                lastAnnouncedEbbStage = TidestoneStage.from(ebbProgress: tidestoneEbbProgress)
                ensureAcousticProgressLoopIfPlaying()
            }
        } else {
            tidestoneEbbProgress = saved.ebbProgress(at: now)
            tidestoneRemainingSeconds = saved.remainingSeconds(at: now)
            lastAnnouncedEbbStage = TidestoneStage.from(ebbProgress: tidestoneEbbProgress)
        }
    }

    public func refreshFromSharedWidgetStateIfNewer() {
        guard enableLiveSystemIntegration else { return }
        let ext = TidestoneSharedStore.load()
        tidestoneMode = ext.mode
        tidestoneFocusMinutes = ext.focusMinutes
        tidestoneRestMinutes = ext.restMinutes
        pomodoroCycleIndex = ext.pomodoroCycleIndex
        completedTidesToday = ext.completedTidesToday
        tidestonePhase = ext.phase
        tidestonePhaseStartEpoch = ext.phaseStartEpoch
        tidestonePhaseDurationSeconds = ext.phaseDurationSeconds
        tidestonePausedFraction = ext.pausedProgress
        tidestoneManualScrub = ext.manualScrubProgress
        if let w = AcousticWashKind(rawValue: ext.washRawValue), w != washKind {
            washKind = w
            noiseGain = max(0.18, w.noiseGain)
            overtoneWarmth = w.overtoneWarmth
            if isResonancePlaying {
                pushSynthBedState()
            }
        }
        let now = Date()
        tidestoneEbbProgress = ext.ebbProgress(at: now)
        tidestoneRemainingSeconds = ext.remainingSeconds(at: now)
        lastAnnouncedEbbStage = TidestoneStage.from(ebbProgress: tidestoneEbbProgress)
        synth.setTidalHorizonProgress(tidestoneEbbProgress)
        if ext.isPlayingAudio && !isResonancePlaying {
            startResonancePlayback()
        } else if !ext.isPlayingAudio && isResonancePlaying && !ext.phase.isRunning {
            pauseResonancePlayback()
        }
    }

    private func syncTidestoneSharedSnapshot() {
        let snap = TidestoneSharedState(
            mode: tidestoneMode,
            phase: tidestonePhase,
            focusMinutes: tidestoneFocusMinutes,
            restMinutes: tidestoneRestMinutes,
            pomodoroCycleIndex: pomodoroCycleIndex,
            totalPomodoroCycles: totalPomodoroCycles,
            completedTidesToday: completedTidesToday,
            phaseStartEpoch: tidestonePhaseStartEpoch,
            phaseDurationSeconds: tidestonePhaseDurationSeconds,
            pausedProgress: tidestonePausedFraction,
            manualScrubProgress: tidestoneManualScrub,
            washRawValue: washKind.rawValue,
            bandRawValue: selectedBand.rawValue,
            isPlayingAudio: isResonancePlaying,
            isNightAppearance: resolvedDarkMode,
            appearanceModeRaw: appearanceMode.rawValue
        )
        TidestoneSharedStore.save(snap, to: enableLiveSystemIntegration ? nil : preferences)
        guard enableLiveSystemIntegration else { return }
        Task {
            await TidestoneLiveActivityCoordinator.shared.sync(with: snap)
        }
    }

    private func bindTidestoneWidgetRuntimeBridge() {
        let bridge = TidestoneRuntimeBridge.shared
        bridge.onTogglePlayback = { [weak self] in
            self?.toggleTidestoneSession()
        }
        bridge.onSwitchMode = { [weak self] mode in
            self?.selectTidestoneMode(mode, autoStart: true)
        }
        bridge.onCycleSound = { [weak self] in
            self?.cycleWashKind()
        }
        bridge.onAdvancePhase = { [weak self] in
            self?.advanceTidestonePhase()
        }
        bridge.onSetWhiteNoiseRunning = { [weak self] running in
            guard let self else { return }
            if running {
                self.selectTidestoneMode(.whiteNoise, autoStart: true)
            } else {
                self.pauseTidestoneSession()
            }
        }
        bridge.onSetFocusRunning = { [weak self] running in
            guard let self else { return }
            if running {
                self.selectTidestoneMode(.focus, autoStart: true)
            } else {
                self.pauseTidestoneSession()
            }
        }
    }

    // MARK: - Appearance, Unified 40-Piece Repertoire & Audio Readiness

    public func resolvedIsNight(systemScheme: ColorScheme) -> Bool {
        switch appearanceMode {
        case .auto: return systemScheme == .dark
        case .day: return false
        case .night: return true
        }
    }

    public func updateSystemColorScheme(_ scheme: ColorScheme) {
        lastSystemScheme = scheme
        resolvedDarkMode = resolvedIsNight(systemScheme: scheme)
        syncTidestoneSharedSnapshot()
        if isResonancePlaying || activeSpecimen != nil {
            syncNowPlaying()
        }
    }

    public func prepareAudioEngineIfNeeded() {
        guard !audioReady else { return }
        audioReady = true
        synth.ensureRunning(clearUserInterruption: true)
        refreshHeadphonesState()
    }

    public func refreshHeadphonesState() {
        let connected = router.isHeadphonesConnected
        if isHeadphonesConnected != connected {
            isHeadphonesConnected = connected
        }
    }

    public func currentAudioEnergySnapshot() -> Double {
        guard isSceneActive && (isResonancePlaying || isSpecimenPlaying) else {
            return 0.0
        }
        let env = synth.currentAcousticEnvelope()
        return min(1.0, max(0.0, env.rmsEnergy * 0.65 + env.shimmerEnergy * 0.35))
    }

    // MARK: - Unified Music Player State & Controls

    public var isAnyAudioPlaying: Bool {
        isResonancePlaying || isSpecimenPlaying
    }

    public var isMusicLayerActive: Bool {
        isSpecimenPlaying || musicLevel > 0.02
    }

    public var activeTrackDocument: MelodyDocument {
        isSpecimenPlaying ? (activeSpecimen ?? currentAmbientSpecimen) : currentAmbientSpecimen
    }

    public var isCurrentTrackFavorite: Bool {
        stats.isFavoriteSpecimen(activeTrackDocument.specimenKey)
    }

    public var recentTrackDocuments: [MelodyDocument] {
        stats.snapshot.recentSpecimenKeys.compactMap { SpecimenLibrary.specimen(forKey: $0) }
    }

    public var favoriteTrackDocuments: [MelodyDocument] {
        SpecimenLibrary.all.filter { stats.isFavoriteSpecimen($0.specimenKey) }
    }

    // Freeze a filtered queue when the listener chooses a work. Reordering
    // Recent on each play must not change the route under the listener.
    private var route = [MelodyDocument]()
    var musicRoute: [MelodyDocument] {
        guard !route.isEmpty, route.contains(where: { $0.id == activeTrackDocument.id }) else {
            return SpecimenLibrary.all
        }
        return route
    }

    func follow(_ work: MelodyDocument, through collection: [MelodyDocument]) {
        route = collection
        playTrack(work)
    }

    public var nextUpTrackDocument: MelodyDocument? {
        let all = musicRoute
        guard !all.isEmpty else { return nil }
        if playMode == .repeatOne {
            return activeTrackDocument
        }
        let currentIdx = all.firstIndex(where: { $0.specimenKey == activeTrackDocument.specimenKey }) ?? 0
        return all[(currentIdx + 1) % all.count]
    }

    public var isTimedFocusActive: Bool {
        tidestoneMode != .whiteNoise && (tidestonePhase.isRunning || tidestonePhase.isPaused)
    }

    public var activeTimerBadgeText: String? {
        if isTimedFocusActive {
            return formattedRemainingMinutesLabel
        }
        if let mins = sleepTimerMinutes {
            if sleepRemainingSeconds > 0 {
                return "\(max(1, Int(ceil(Double(sleepRemainingSeconds) / 60.0))))m"
            }
            return "\(mins)m"
        }
        return nil
    }

    public func cyclePlayMode() {
        switch playMode {
        case .repeatAll:
            playMode = .repeatOne
        case .repeatOne:
            playMode = .shuffle
        case .shuffle:
            playMode = .repeatAll
        }
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playScrubTick()
        }
    }

    public func toggleCurrentTrackFavorite() {
        if let key = activeTrackDocument.specimenKey {
            stats.toggleFavoriteSpecimen(key)
            if hapticsEnabled {
                AcousticHapticsEngine.shared.playScrubTick()
            }
        }
    }

    public func playTrack(_ document: MelodyDocument, keepNatureLayer: Bool = true) {
        stopSpecimenPlayback()
        activeCapsule = nil
        startedFromWeatherTapWhileIdle = false
        if let key = document.specimenKey, !key.isEmpty {
            selectedSpecimenKey = key
        }
        stats.recordRecentSpecimen(document.specimenKey)
        if let capIdx = FrissonCapsule.all.firstIndex(where: { $0.specimen.specimenKey == document.specimenKey }) {
            selectedMusicIndex = capIdx
        }
        if !keepNatureLayer {
            fieldMix.clear()
            noiseGain = 0.0
            pureAmbientWashOnly = false
            if isResonancePlaying {
                pushSynthBedState()
            }
        }
        if musicLevel <= 0.04 {
            musicLevel = max(0.50, lastNonZeroMusicLevel)
        }
        lastNonZeroMusicLevel = max(0.38, musicLevel)
        synth.setMusicMixGain(musicOutputGain(for: musicLevel))

        pausedTrackOffsetSeconds = 0.0
        pausedTrackSpecimenKey = document.specimenKey
        ambientMusicElapsedSeconds = 0.0
        playbackClock.update(elapsed: 0.0, duration: document.totalDuration)

        if isResonancePlaying {
            updateAmbientMusicLoopForCurrentState(restartTrack: true, startOffsetSeconds: 0.0)
        } else {
            startResonancePlayback()
        }
        syncNowPlaying()
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playScrubTick()
        }
    }

    public func toggleTrackPlayPause(_ document: MelodyDocument) {
        let isSameTrack = (activeTrackDocument.specimenKey != nil && activeTrackDocument.specimenKey == document.specimenKey)
            || activeTrackDocument.id == document.id
        if isSameTrack && isMusicLayerActive {
            togglePrimaryPlayback()
        } else {
            playTrack(document, keepNatureLayer: true)
        }
    }

    public func togglePrimaryPlayback() {
        if isSpecimenPlaying {
            let offset = specimenElapsedSeconds
            let key = activeSpecimen?.specimenKey
            if let key, !key.isEmpty {
                selectedSpecimenKey = key
            }
            if musicLevel <= 0.04 {
                musicLevel = max(0.50, lastNonZeroMusicLevel)
                lastNonZeroMusicLevel = max(0.38, musicLevel)
            }
            pausedTrackOffsetSeconds = offset
            pausedTrackSpecimenKey = key
            ambientMusicElapsedSeconds = offset
            stopSpecimenPlayback()
            playbackClock.update(elapsed: offset, duration: activeTrackDocument.totalDuration)
            syncNowPlaying()
        } else if isResonancePlaying {
            if tidestonePhase.isRunning {
                pauseTidestoneSession()
            } else {
                pauseResonancePlayback()
            }
        } else {
            if isTimedFocusActive {
                startTidestoneSession()
            } else {
                if !fieldMix.audible && noiseLevel <= 0.02 && effectiveWaveLevel <= 0.02 && musicLevel <= 0.02 {
                    musicLevel = max(0.48, lastNonZeroMusicLevel)
                    lastNonZeroMusicLevel = max(0.38, musicLevel)
                    synth.setMusicMixGain(musicOutputGain(for: musicLevel))
                }
                startResonancePlayback()
            }
        }
    }

    public func playNextTrack(autoPlay: Bool = true) {
        let all = musicRoute
        guard !all.isEmpty else { return }
        let currentIdx = all.firstIndex(where: { $0.specimenKey == activeTrackDocument.specimenKey }) ?? 0
        let nextIdx: Int
        if playMode == .shuffle && all.count > 1 {
            var candidates = Array(0..<all.count)
            candidates.remove(at: currentIdx)
            nextIdx = candidates.randomElement() ?? ((currentIdx + 1) % all.count)
        } else {
            nextIdx = (currentIdx + 1) % all.count
        }
        let nextDoc = all[nextIdx]
        pausedTrackOffsetSeconds = 0.0
        pausedTrackSpecimenKey = nextDoc.specimenKey
        ambientMusicElapsedSeconds = 0.0
        if let key = nextDoc.specimenKey, !key.isEmpty {
            selectedSpecimenKey = key
        }
        if let capIdx = FrissonCapsule.all.firstIndex(where: { $0.specimen.specimenKey == nextDoc.specimenKey }) {
            selectedMusicIndex = capIdx
        }
        playbackClock.update(elapsed: 0.0, duration: nextDoc.totalDuration)

        if autoPlay || isAnyAudioPlaying {
            playTrack(nextDoc, keepNatureLayer: true)
        } else {
            syncNowPlaying()
        }
    }

    public func playPreviousTrack() {
        if isMusicLayerActive && playbackClock.elapsedSeconds > 4.0 {
            seekCurrentTrack(to: 0.0)
            return
        }
        let all = musicRoute
        guard !all.isEmpty else { return }
        let currentIdx = all.firstIndex(where: { $0.specimenKey == activeTrackDocument.specimenKey }) ?? 0
        let prevIdx = (currentIdx - 1 + all.count) % all.count
        let prevDoc = all[prevIdx]
        playTrack(prevDoc, keepNatureLayer: true)
    }

    public func seekCurrentTrack(to targetSeconds: Double) {
        if isSpecimenPlaying {
            seekSpecimenAudition(to: targetSeconds)
        } else {
            let doc = currentAmbientSpecimen
            let clamped = targetSeconds.isFinite ? max(0.0, min(max(0.0, doc.totalDuration - 0.5), targetSeconds)) : 0.0
            pausedTrackOffsetSeconds = clamped
            pausedTrackSpecimenKey = doc.specimenKey
            ambientMusicElapsedSeconds = clamped
            playbackClock.update(elapsed: clamped, duration: doc.totalDuration)
            if isResonancePlaying && musicLevel > 0.02 {
                updateAmbientMusicLoopForCurrentState(restartTrack: true, startOffsetSeconds: clamped)
            }
            syncNowPlaying()
        }
    }

    public func shufflePlayAllMusic() {
        route = []
        playMode = .shuffle
        let all = SpecimenLibrary.all
        guard !all.isEmpty else { return }
        let currentKey = activeTrackDocument.specimenKey
        let candidates = all.count > 1 ? all.filter { $0.specimenKey != currentKey } : all
        let picked = candidates.randomElement() ?? all[0]
        playTrack(picked, keepNatureLayer: true)
    }

    public func playAllMusicInOrder() {
        route = []
        playMode = .repeatAll
        let first = SpecimenLibrary.all.first ?? currentAmbientSpecimen
        playTrack(first, keepNatureLayer: true)
    }

    public func playFavoriteTracks(shuffled: Bool = false) {
        let favs = favoriteTrackDocuments
        if favs.isEmpty {
            if shuffled {
                shufflePlayAllMusic()
            } else {
                playAllMusicInOrder()
            }
            return
        }
        playMode = shuffled ? .shuffle : .repeatAll
        route = favs
        let target = shuffled ? (favs.randomElement() ?? favs[0]) : favs[0]
        playTrack(target, keepNatureLayer: true)
    }

    public func playVoiceCollection(_ voice: MelodyVoice) {
        let matches = SpecimenLibrary.all.filter { $0.preferredVoice == voice }
        guard !matches.isEmpty else { return }
        route = matches
        let currentKey = activeTrackDocument.specimenKey
        let target: MelodyDocument
        if let currentIdx = matches.firstIndex(where: { $0.specimenKey == currentKey }), matches.count > 1 {
            target = matches[(currentIdx + 1) % matches.count]
        } else {
            target = matches[0]
        }
        playTrack(target, keepNatureLayer: true)
    }

    public var isochronicDepthForCurrentRoute: Double {
        if pureAmbientWashOnly { return 0.0 }
        if isHeadphonesConnected {
            return 0.0
        }
        switch selectedBand {
        case .delta: return 0.24
        case .theta: return 0.22
        case .alpha: return 0.18
        case .gamma: return 0.12
        }
    }

    public var noiseLevel: Double {
        max(0.0, min(1.0, noiseGain / 0.45))
    }

    public var effectiveWaveLevel: Double {
        pureAmbientWashOnly ? 0.0 : waveLevel
    }

    public var currentMusicCapsule: FrissonCapsule {
        let all = FrissonCapsule.all
        guard !all.isEmpty else {
            return FrissonCapsule(
                id: "fallback",
                titleKey: "cap_gymno_title",
                defaultTitle: "吉诺佩蒂 · 萨蒂",
                subtitleKey: "cap_gymno_sub",
                defaultSubtitle: "轻柔慢速钢琴",
                noteKey: "cap_gymno_note",
                defaultNote: "慢悠悠晃动的温暖钢琴声。",
                specimen: SpecimenLibrary.satieGymnopedieSeed
            )
        }
        let idx = ((selectedMusicIndex % all.count) + all.count) % all.count
        return all[idx]
    }

    /// The active full-length work from the 40-piece `SpecimenLibrary` shared seamlessly across Home, Full-Screen & Library.
    public var currentAmbientSpecimen: MelodyDocument {
        SpecimenLibrary.specimen(forKey: selectedSpecimenKey) ?? currentMusicCapsule.specimen
    }

    public var activeMasterTitle: String {
        if let specimen = activeSpecimen, isSpecimenPlaying {
            return specimen.title
        }
        if fieldMix.audible { return fieldTitle }
        let musicShort = currentAmbientSpecimen.shortDisplayTitle
        if pureAmbientWashOnly || effectiveWaveLevel <= 0.02 {
            if musicLevel > 0.02 && noiseLevel <= 0.02 {
                return currentAmbientSpecimen.title
            }
            if musicLevel > 0.02 {
                return "\(washKind.title) · \(musicShort)"
            }
            return washKind.title
        }
        if let preset = activePreset {
            if musicLevel > 0.02 {
                return "\(preset.title) · \(musicShort)"
            }
            return preset.title
        }
        if let capsule = activeCapsule {
            return capsule.title
        }
        if musicLevel > 0.02 {
            return "\(washKind.title) · \(musicShort)"
        }
        return "\(selectedBand.shortActionLabel) · \(washKind.title)"
    }

    // MARK: - Scene Lifecycle

    public func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .active:
            isSceneActive = true
            refreshHeadphonesState()
            AcousticHapticsEngine.shared.isEnabled = hapticsEnabled
            stepTidestoneWallClock(now: Date())
            updateScreenIdleTimerPolicy()
        case .inactive:
            isSceneActive = false
            liveAcousticEnergy = 0.0
            AcousticHapticsEngine.shared.stopForBackground()
            stats.flush()
            if capturePipeline.isRecording || capturePipeline.isStartingCapture {
                cancelHumCapture()
            }
        case .background:
            isSceneActive = false
            liveAcousticEnergy = 0.0
            AcousticHapticsEngine.shared.stopForBackground()
            stats.flush()
            syncTidestoneSharedSnapshot()
            if !isResonancePlaying && !isSpecimenPlaying {
                synth.stopAndDeactivate()
                audioReady = false
                nowPlaying.clearNowPlayingInfo()
            }
        @unknown default:
            break
        }
    }

    public func updateScreenIdleTimerPolicy() {
        #if os(iOS)
        let keepAwake = isTidestoneFullScreenPresented && (isResonancePlaying || tidestonePhase.isRunning)
        if UIApplication.shared.isIdleTimerDisabled != keepAwake {
            UIApplication.shared.isIdleTimerDisabled = keepAwake
        }
        #endif
    }

    private func pauseFromSystemInterruption() {
        wasInterruptedBySystem = isResonancePlaying || tidestonePhase.isRunning
        if tidestonePhase == .runningEbb {
            tidestonePausedFraction = currentRawTidestoneFraction(at: Date())
            tidestonePhase = .pausedEbb
            tidestonePhaseStartEpoch = nil
        } else if tidestonePhase == .runningFloodRest {
            tidestonePausedFraction = currentRawTidestoneFraction(at: Date())
            tidestonePhase = .pausedFloodRest
            tidestonePhaseStartEpoch = nil
        }
        isResonancePlaying = false
        isSpecimenPlaying = false
        liveAcousticEnergy = 0.0
        specimenPlaybackTask?.cancel()
        specimenPlaybackTask = nil
        if ambientMusicTask != nil || pausedTrackSpecimenKey == currentAmbientSpecimen.specimenKey {
            pausedTrackOffsetSeconds = ambientMusicElapsedSeconds
            pausedTrackSpecimenKey = currentAmbientSpecimen.specimenKey
        }
        ambientMusicTask?.cancel()
        ambientMusicTask = nil
        frissonChargeTask?.cancel()
        frissonChargeTask = nil
        isFrissonCharging = false
        frissonCharge = 0.0
        sleepTimerTask?.cancel()
        sleepTimerTask = nil
        sleepMonotonicDeadline = nil
        if sleepTimerMinutes == nil {
            sleepRemainingSeconds = 0
        }
        activeCapsule = nil
        stats.flush()
        syncTidestoneSharedSnapshot()
        syncNowPlaying()
        updateScreenIdleTimerPolicy()
    }

    private func resumeFromSystemInterruption() {
        guard wasInterruptedBySystem, !capturePipeline.isRecording else { return }
        wasInterruptedBySystem = false
        let nowEpoch = Date().timeIntervalSince1970
        if tidestonePhase == .pausedEbb {
            tidestonePhaseStartEpoch = nowEpoch - tidestonePausedFraction * tidestonePhaseDurationSeconds
            tidestonePhase = .runningEbb
        } else if tidestonePhase == .pausedFloodRest {
            tidestonePhaseStartEpoch = nowEpoch - tidestonePausedFraction * tidestonePhaseDurationSeconds
            tidestonePhase = .runningFloodRest
        }
        isResonancePlaying = true
        lastAcousticTickMonotonic = CACurrentMediaTime()
        resumeArmedSleepDeadlineIfNeeded()
        synth.setSleepFadeMultiplier(1.0)
        synth.setTidalHorizonProgress(tidestoneEbbProgress)
        pushSynthBedState()
        let resumeOffset = (pausedTrackSpecimenKey == currentAmbientSpecimen.specimenKey) ? pausedTrackOffsetSeconds : 0.0
        updateAmbientMusicLoopForCurrentState(restartTrack: false, startOffsetSeconds: resumeOffset)
        ensureAcousticProgressLoopIfPlaying()
        syncTidestoneSharedSnapshot()
        syncNowPlaying()
        updateScreenIdleTimerPolicy()
    }

    // MARK: - Playback, Symmetric On/Off Toggles & Unified Music Selection Controls

    public func toggleResonancePlayback() {
        if isResonancePlaying {
            pauseResonancePlayback()
        } else {
            if !fieldMix.audible && noiseLevel <= 0.02 && effectiveWaveLevel <= 0.02 && musicLevel <= 0.02 {
                noiseGain = max(0.18, washKind.noiseGain)
            }
            startResonancePlayback()
        }
    }

    private func autoPauseIfAllTracksSilent() {
        if isResonancePlaying && !isSpecimenPlaying && !tidestonePhase.isRunning &&
           !fieldMix.audible && noiseLevel <= 0.02 && effectiveWaveLevel <= 0.02 && musicLevel <= 0.02 {
            pauseResonancePlayback()
        }
    }

    public func startPreset(_ preset: ResonancePreset) {
        fieldMix.clear()
        startedFromWeatherTapWhileIdle = false
        stopSpecimenPlayback()
        prepareAudioEngineIfNeeded()
        if pureAmbientWashOnly {
            pureAmbientWashOnly = false
        }
        activeCapsule = nil
        activePreset = preset
        selectedBand = preset.band
        beatHz = ResonanceKinematics.clampedBeatHz(preset.beatHz)
        carrierHz = matchedHumHz ?? preset.carrierHz
        washKind = preset.washKind
        noiseGain = preset.washKind.noiseGain
        lastNonZeroNoiseLevel = max(0.35, noiseLevel)
        overtoneWarmth = preset.washKind.overtoneWarmth
        let trio = preset.trioSignature
        waveLevel = trio.wave
        lastNonZeroWaveLevel = max(0.28, trio.wave)
        if musicLevel > 0.02 {
            musicLevel = trio.music
            lastNonZeroMusicLevel = max(0.35, trio.music)
        }
        syncDefaultMusicTrack(for: preset.band)

        isResonancePlaying = true
        lastAcousticTickMonotonic = CACurrentMediaTime()
        resumeArmedSleepDeadlineIfNeeded()
        synth.setSleepFadeMultiplier(1.0)
        synth.setTidalHorizonProgress(tidestoneEbbProgress)
        pushSynthBedState()
        updateAmbientMusicLoopForCurrentState(restartTrack: true)
        stats.recordRecentPreset(preset.id)
        ensureAcousticProgressLoopIfPlaying()
        syncTidestoneSharedSnapshot()
        syncNowPlaying()
        updateScreenIdleTimerPolicy()
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playBrainwaveDetent(bandIndex: preset.band.bandIndex)
        }
    }

    public func startResonancePlayback() {
        wasInterruptedBySystem = false
        stopSpecimenPlayback()
        prepareAudioEngineIfNeeded()
        isResonancePlaying = true
        lastAcousticTickMonotonic = CACurrentMediaTime()
        resumeArmedSleepDeadlineIfNeeded()
        if let deadline = sleepMonotonicDeadline {
            let rem = max(0.0, deadline - CACurrentMediaTime())
            if rem <= 15.0 {
                let linear = max(0.0, min(1.0, rem / 15.0))
                synth.setSleepFadeMultiplier(max(0.015, linear * linear))
            } else {
                synth.setSleepFadeMultiplier(1.0)
            }
        } else {
            synth.setSleepFadeMultiplier(1.0)
        }
        synth.setTidalHorizonProgress(tidestoneEbbProgress)
        pushSynthBedState()
        let resumeOffset = (pausedTrackSpecimenKey == currentAmbientSpecimen.specimenKey) ? pausedTrackOffsetSeconds : 0.0
        updateAmbientMusicLoopForCurrentState(restartTrack: false, startOffsetSeconds: resumeOffset)
        ensureAcousticProgressLoopIfPlaying()
        syncTidestoneSharedSnapshot()
        syncNowPlaying()
        updateScreenIdleTimerPolicy()
    }

    public func pauseResonancePlayback() {
        wasInterruptedBySystem = false
        startedFromWeatherTapWhileIdle = false
        isResonancePlaying = false
        liveAcousticEnergy = 0.0
        stopAmbientMusicLoop()
        stopSpecimenPlayback()
        synth.stopBrainwaveBed()
        suspendSleepTimerIfSilent()
        stats.flush()
        syncTidestoneSharedSnapshot()
        syncNowPlaying()
        updateScreenIdleTimerPolicy()
    }

    // An ensemble, a hand-drawn loop or an excerpt has its own transport.
    // Muting the background leaves its countdown and the final fade intact.
    func performancePlaybackChanged(_ active: Bool) {
        performancePlaying = active
        guard sleepTimerMinutes != nil, !isResonancePlaying else { return }
        if active {
            resumeArmedSleepDeadlineIfNeeded()
            ensureAcousticProgressLoopIfPlaying()
        } else {
            suspendSleepTimerIfSilent()
        }
    }

    private func suspendSleepTimerIfSilent() {
        guard !performancePlaying || sleepTimerMinutes == nil else { return }
        if !tidestonePhase.isRunning {
            sleepTimerTask?.cancel()
            sleepTimerTask = nil
        }
        if let deadline = sleepMonotonicDeadline {
            // Pause may race the last 160 ms tick. Keep a resumable final
            // second instead of leaving a timer armed permanently at zero.
            sleepRemainingSeconds = max(1, Int(ceil(deadline - CACurrentMediaTime())))
        }
        sleepMonotonicDeadline = nil
        // Restore headroom for the independent instrument while the timer is paused.
        synth.setSleepFadeMultiplier(1.0)
        if sleepTimerMinutes == nil {
            sleepRemainingSeconds = 0
        }
    }

    private func resumeArmedSleepDeadlineIfNeeded() {
        if sleepTimerMinutes != nil && sleepRemainingSeconds > 0 && sleepMonotonicDeadline == nil {
            sleepMonotonicDeadline = CACurrentMediaTime() + Double(sleepRemainingSeconds)
        }
    }

    public func selectBand(_ band: BrainwaveBand, startPlayingIfIdle: Bool = true) {
        startedFromWeatherTapWhileIdle = false
        let wasPureWash = pureAmbientWashOnly
        let keepWashMuted = !wasPureWash && isAmbientWashMuted
        let keepMusicMuted = (musicLevel <= 0.02)
        if wasPureWash {
            pureAmbientWashOnly = false
        }

        selectedBand = band
        activePreset = nil
        beatHz = band.defaultBeatHz
        carrierHz = matchedHumHz ?? band.defaultCarrierHz

        let recommendedWash = band.defaultWashKind
        let trio = band.defaultTrioBalance
        washKind = recommendedWash
        overtoneWarmth = recommendedWash.overtoneWarmth
        noiseGain = keepWashMuted ? 0.0 : recommendedWash.noiseGain
        waveLevel = trio.wave
        lastNonZeroWaveLevel = max(0.28, trio.wave)
        if !keepMusicMuted {
            musicLevel = trio.music
            lastNonZeroMusicLevel = max(0.35, trio.music)
        }
        syncDefaultMusicTrack(for: band)

        if isResonancePlaying {
            synth.setSleepFadeMultiplier(1.0)
            pushSynthBedState()
            updateAmbientMusicLoopForCurrentState(restartTrack: true)
        } else if startPlayingIfIdle {
            startResonancePlayback()
        }
        syncTidestoneSharedSnapshot()
        syncNowPlaying()
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playBrainwaveDetent(bandIndex: band.bandIndex)
        }
    }

    /// Symmetric On/Off toggle for Night Lamp & Bedside band presets (`深睡` / `放空`).
    public func toggleBandPreset(_ band: BrainwaveBand, customBeatHz: Double? = nil) {
        if isResonancePlaying && effectiveWaveLevel > 0.02 && selectedBand == band {
            setWaveLevel(0.0, autoStart: false)
            autoPauseIfAllTracksSilent()
            if hapticsEnabled {
                AcousticHapticsEngine.shared.playScrubTick()
            }
            return
        }
        selectBand(band, startPlayingIfIdle: true)
        if let customBeatHz {
            updateInteractiveDial(beatHz: customBeatHz)
        }
    }

    public func cycleBand(step: Int) {
        let all = BrainwaveBand.allCases
        guard let idx = all.firstIndex(of: selectedBand) else { return }
        let next = (idx + step + all.count) % all.count
        selectBand(all[next], startPlayingIfIdle: true)
    }

    var fieldTitle: String {
        var parts = fieldMix.active.map { fieldMix.sound($0).title }
        if noiseLevel > 0.02 { parts.insert(washKind.title, at: 0) }
        if musicLevel > 0.02 { parts.insert(currentAmbientSpecimen.shortDisplayTitle, at: 0) }
        return parts.joined(separator: " · ")
    }

    private func prepareFieldSolo() {
        startedFromWeatherTapWhileIdle = false
        activePreset = nil
        activeCapsule = nil
        if musicLevel > 0.05 { lastNonZeroMusicLevel = musicLevel }
        if effectiveWaveLevel > 0.05 { lastNonZeroWaveLevel = effectiveWaveLevel }
        if noiseLevel > 0.05 { lastNonZeroNoiseLevel = noiseLevel }
        stopAmbientMusicLoop()
        musicLevel = 0
        waveLevel = 0
        noiseGain = 0
        synth.setMusicMixGain(0)
        fieldMix.clear()
    }

    private func applyFieldChange(_ refresh: Bool) {
        if isResonancePlaying {
            pushSynthBedState()
            autoPauseIfAllTracksSilent()
            if refresh {
                syncTidestoneSharedSnapshot()
                syncNowPlaying()
            }
        } else if fieldMix.audible || noiseLevel > 0.02 {
            startResonancePlayback()
        }
    }

    @discardableResult
    func chooseField(_ sound: FieldSound, solo: Bool = false) -> FieldVoice? {
        // Editing a paused mix must not audition a muted voice or discard
        // neighbouring sounds. Explicit solo keeps its immediate audition.
        if !solo && !isResonancePlaying && fieldMix.audible {
            guard let lane = fieldMix.place(sound) else { return nil }
            fieldMix.toggle(lane)
            if hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
            return lane
        }
        if solo || !isResonancePlaying { prepareFieldSolo() }
        guard let lane = fieldMix.place(sound) else { return nil }
        startedFromWeatherTapWhileIdle = false
        fieldMix.toggle(lane)
        applyFieldChange(true)
        if hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
        return lane
    }

    func toggleField(_ voice: FieldVoice, solo: Bool = false) {
        chooseField(fieldMix.sound(voice), solo: solo)
    }

    func setField(_ voice: FieldVoice, level: Double) {
        guard level.isFinite else { return }
        if !isResonancePlaying {
            if fieldMix.audible {
                fieldMix.set(voice, to: level)
                return
            }
            guard level > 0.02 else { return }
            prepareFieldSolo()
        }
        startedFromWeatherTapWhileIdle = false
        let before = fieldMix[voice] > 0
        fieldMix.set(voice, to: level)
        applyFieldChange(before != (fieldMix[voice] > 0))
    }

    var fieldPrint: FieldBookmark? {
        guard fieldMix.audible else { return nil }
        return FieldBookmark(fieldMix, weather: washKind, level: noiseLevel, map: fieldMap)
    }

    func putField(_ map: FieldMap, restart: Bool = false) {
        guard map.valid else { return }
        fieldRevision &+= 1
        synth.installField(map, revision: fieldRevision, restart: restart)
        fieldMap = map
    }

    func callField(_ voice: FieldVoice) {
        if !isResonancePlaying && fieldMix.audible {
            if fieldMix[voice] == 0 { fieldMix.toggle(voice) }
            startResonancePlayback()
        } else if fieldMix[voice] == 0 || !isResonancePlaying {
            toggleField(voice)
        } else if hapticsEnabled {
            AcousticHapticsEngine.shared.playScrubTick()
        }
        synth.inviteField(voice, strength: 0.84)
    }

    func keepField(_ imprint: StarImprint, night: Bool) -> Bool {
        guard imprint.habitat != nil, let data = imprint.data else { return false }
        stats.recordPostcardImprint(.init(modeRawValue: tidestoneMode.rawValue, ebbProgress: imprint.sun,
                                         durationMinutes: tidestoneFocusMinutes, washRawValue: washKind.rawValue,
                                         soundTitle: fieldTitle, inscription: "", isNight: night, scoreData: data))
        if hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
        return true
    }

    func rememberField() {
        let saved = FieldBookmark(fieldMix, weather: washKind, level: noiseLevel, map: fieldMap)
        guard saved.mix != nil, let data = try? PropertyListEncoder().encode(saved) else { return }
        fieldBookmark = saved
        preferences.set(data, forKey: Keys.fieldBookmark)
    }

    func playField(_ scene: FieldBookmark) {
        guard let mix = scene.mix else { return }
        if !isResonancePlaying { prepareFieldSolo() }
        startedFromWeatherTapWhileIdle = false
        putField(scene.map ?? FieldMap(), restart: true)
        fieldMix = mix
        washKind = scene.weather
        noiseGain = scene.level * 0.45
        if scene.level > 0.05 { lastNonZeroNoiseLevel = scene.level }
        applyFieldChange(true)
    }

    func clearField() {
        fieldMix.clear()
        noiseGain = 0
        if isResonancePlaying { applyFieldChange(true) }
    }

    public func applyWashKind(_ kind: AcousticWashKind, updateSynth: Bool = true) {
        washKind = kind
        noiseGain = kind.noiseGain
        lastNonZeroNoiseLevel = max(0.35, noiseLevel)
        overtoneWarmth = kind.overtoneWarmth
        if updateSynth && isResonancePlaying {
            pushSynthBedState()
        }
        if updateSynth {
            syncTidestoneSharedSnapshot()
            syncNowPlaying()
        }
        if updateSynth && hapticsEnabled {
            AcousticHapticsEngine.shared.playScrubTick()
        }
    }

    public func selectWashKind(_ kind: AcousticWashKind) {
        let nextGain = noiseLevel > 0.05 ? noiseGain : max(0.18, kind.noiseGain)
        washKind = kind
        noiseGain = nextGain
        lastNonZeroNoiseLevel = max(0.35, noiseLevel)
        overtoneWarmth = kind.overtoneWarmth
        if isResonancePlaying {
            pushSynthBedState()
        } else {
            startResonancePlayback()
        }
        syncTidestoneSharedSnapshot()
        syncNowPlaying()
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playScrubTick()
        }
    }

    /// Symmetric On/Off toggle for the 6 natural weather soundscapes:
    /// - Tapping an inactive or different weather turns it ON (and transforms the skylight painting immediately).
    /// - Tapping the currently active playing weather turns it OFF cleanly (pausing playback if started from idle weather or if no other timed session/music is active, or muting the weather layer if a timed Focus/Pomodoro session or chamber music is running).
    public func toggleWashKind(_ kind: AcousticWashKind) {
        if isWeatherWashActivelyPlaying(kind) {
            if !fieldMix.audible && !tidestonePhase.isRunning && (startedFromWeatherTapWhileIdle || (musicLevel <= 0.02 && effectiveWaveLevel <= 0.02)) {
                pauseResonancePlayback()
            } else {
                setNoiseLevel(0.0, autoStart: false)
            }
            if hapticsEnabled {
                AcousticHapticsEngine.shared.playScrubTick()
            }
            return
        }

        let wasIdle = !isResonancePlaying && !tidestonePhase.isRunning
        if wasIdle {
            prepareFieldSolo()
            startedFromWeatherTapWhileIdle = true
        }
        let restoredGain = noiseLevel > 0.05 ? noiseGain : max(0.18, max(kind.noiseGain, lastNonZeroNoiseLevel * 0.45))
        washKind = kind
        noiseGain = min(0.45, restoredGain)
        lastNonZeroNoiseLevel = max(0.35, noiseLevel)
        overtoneWarmth = kind.overtoneWarmth
        if isResonancePlaying {
            pushSynthBedState()
        } else {
            startResonancePlayback()
        }
        syncTidestoneSharedSnapshot()
        syncNowPlaying()
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playScrubTick()
        }
    }

    func soloWeather(_ kind: AcousticWashKind) {
        let level = washKind == kind && noiseLevel > 0.02 ? noiseGain : kind.noiseGain
        prepareFieldSolo()
        washKind = kind
        noiseGain = level
        overtoneWarmth = kind.overtoneWarmth
        applyFieldChange(true)
    }

    public func cycleWashKind() {
        let all = AcousticWashKind.allCases
        guard let idx = all.firstIndex(of: washKind) else { return }
        let next = all[(idx + 1) % all.count]
        selectWashKind(next)
    }

    public func setNoiseLevel(_ level: Double, autoStart: Bool = false) {
        let clamped = level.isFinite ? max(0.0, min(1.0, level)) : 0.3
        let audibleChanged = (noiseLevel > 0.02) != (clamped > 0.02)
        if clamped > 0.05 {
            lastNonZeroNoiseLevel = clamped
        }
        noiseGain = clamped * 0.45
        if autoStart && clamped > 0.03 && !isResonancePlaying {
            startResonancePlayback()
            return
        }
        if isResonancePlaying {
            pushSynthBedState()
        }
        if clamped <= 0.02 {
            autoPauseIfAllTracksSilent()
        }
        // The widget and lock screen display the selected layers, never individual slider ticks.
        if audibleChanged {
            syncTidestoneSharedSnapshot()
            syncNowPlaying()
        }
    }

    public func toggleNoiseTrack() {
        if noiseLevel > 0.02 {
            setNoiseLevel(0.0, autoStart: false)
        } else {
            let restored = max(0.40, lastNonZeroNoiseLevel)
            setNoiseLevel(restored, autoStart: true)
        }
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playScrubTick()
        }
    }

    public func setWaveLevel(_ level: Double, autoStart: Bool = false) {
        let clamped = level.isFinite ? max(0.0, min(1.0, level)) : 0.65
        let audibleChanged = (effectiveWaveLevel > 0.02) != (clamped > 0.02)
        if clamped > 0.05 {
            lastNonZeroWaveLevel = clamped
        }
        waveLevel = clamped
        if clamped > 0.02 { startedFromWeatherTapWhileIdle = false }
        if clamped > 0.02 && pureAmbientWashOnly {
            pureAmbientWashOnly = false
        }
        if autoStart && clamped > 0.03 && !isResonancePlaying {
            startResonancePlayback()
            return
        }
        if isResonancePlaying {
            pushSynthBedState()
        }
        if clamped <= 0.02 {
            autoPauseIfAllTracksSilent()
        }
        if audibleChanged { syncNowPlaying() }
    }

    public func toggleWaveTrack() {
        if effectiveWaveLevel > 0.02 {
            setWaveLevel(0.0, autoStart: false)
        } else {
            let restored = max(0.28, lastNonZeroWaveLevel)
            setWaveLevel(restored, autoStart: true)
        }
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playScrubTick()
        }
    }

    public func cycleWaveMood() {
        if effectiveWaveLevel <= 0.02 {
            pureAmbientWashOnly = false
            waveLevel = max(0.28, lastNonZeroWaveLevel)
            if isResonancePlaying {
                pushSynthBedState()
            } else {
                startResonancePlayback()
            }
            syncNowPlaying()
            if hapticsEnabled {
                AcousticHapticsEngine.shared.playBrainwaveDetent(bandIndex: selectedBand.bandIndex)
            }
            return
        }

        let all = BrainwaveBand.allCases
        guard let idx = all.firstIndex(of: selectedBand) else { return }
        let next = all[(idx + 1) % all.count]
        selectedBand = next
        beatHz = next.defaultBeatHz
        carrierHz = next.defaultCarrierHz
        waveLevel = max(0.28, next.defaultTrioBalance.wave)
        lastNonZeroWaveLevel = waveLevel
        activePreset = nil
        pureAmbientWashOnly = false

        if isResonancePlaying {
            synth.setSleepFadeMultiplier(1.0)
            pushSynthBedState()
        } else {
            startResonancePlayback()
        }
        syncTidestoneSharedSnapshot()
        syncNowPlaying()
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playBrainwaveDetent(bandIndex: next.bandIndex)
        }
    }

    public func setMusicLevel(_ level: Double, autoStart: Bool = false) {
        let clamped = level.isFinite ? max(0.0, min(1.0, level)) : 0.45
        let audibleChanged = (musicLevel > 0.02) != (clamped > 0.02)
        if clamped > 0.05 {
            lastNonZeroMusicLevel = clamped
        }
        musicLevel = clamped
        synth.setMusicMixGain(musicOutputGain(for: clamped))
        if clamped <= 0.02 {
            stopAmbientMusicLoop()
            autoPauseIfAllTracksSilent()
            if audibleChanged { syncNowPlaying() }
            return
        }
        startedFromWeatherTapWhileIdle = false
        if autoStart && !isResonancePlaying {
            startResonancePlayback()
            return
        }
        if isResonancePlaying && !isSpecimenPlaying && ambientMusicTask == nil {
            let resumeOffset = (pausedTrackSpecimenKey == currentAmbientSpecimen.specimenKey) ? pausedTrackOffsetSeconds : 0.0
            updateAmbientMusicLoopForCurrentState(restartTrack: false, startOffsetSeconds: resumeOffset)
        }
        if audibleChanged { syncNowPlaying() }
    }

    public func toggleMusicTrack() {
        if musicLevel > 0.02 {
            setMusicLevel(0.0, autoStart: false)
        } else {
            startedFromWeatherTapWhileIdle = false
            let restored = max(0.38, lastNonZeroMusicLevel)
            setMusicLevel(restored, autoStart: true)
        }
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playScrubTick()
        }
    }

    /// Selects any of the 40 complete chamber works directly into the Home/Full-Screen ambient soundscape layer.
    public func selectAmbientMusicSpecimen(_ doc: MelodyDocument, autoStart: Bool = true) {
        startedFromWeatherTapWhileIdle = false
        stopSpecimenPlayback()
        if let key = doc.specimenKey, !key.isEmpty {
            selectedSpecimenKey = key
        }
        stats.recordRecentSpecimen(doc.specimenKey)
        if let capIdx = FrissonCapsule.all.firstIndex(where: { $0.specimen.specimenKey == doc.specimenKey }) {
            selectedMusicIndex = capIdx
        }
        if musicLevel <= 0.04 {
            musicLevel = max(0.45, lastNonZeroMusicLevel)
        }
        lastNonZeroMusicLevel = max(0.38, musicLevel)
        synth.setMusicMixGain(musicOutputGain(for: musicLevel))
        pausedTrackOffsetSeconds = 0.0
        pausedTrackSpecimenKey = doc.specimenKey
        ambientMusicElapsedSeconds = 0.0
        playbackClock.update(elapsed: 0.0, duration: doc.totalDuration)
        if isResonancePlaying {
            updateAmbientMusicLoopForCurrentState(restartTrack: true, startOffsetSeconds: 0.0)
        } else if autoStart {
            startResonancePlayback()
        }
        syncNowPlaying()
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playScrubTick()
        }
    }

    /// Symmetric On/Off toggle for chamber music pieces in Library & Picker:
    /// If `doc` is already layered (`selectedSpecimenKey == doc.specimenKey && musicLevel > 0.02 && !isSpecimenPlaying`),
    /// tapping it again unlayers/mutes chamber music cleanly; otherwise it layers `doc` ON.
    public func toggleAmbientMusicSpecimen(_ doc: MelodyDocument, autoStart: Bool = true) {
        if !isSpecimenPlaying && selectedSpecimenKey == doc.specimenKey && musicLevel > 0.02 {
            setMusicLevel(0.0, autoStart: false)
            if hapticsEnabled {
                AcousticHapticsEngine.shared.playScrubTick()
            }
            return
        }
        selectAmbientMusicSpecimen(doc, autoStart: autoStart)
    }

    /// Cycles through the full 40-piece chamber music repertoire (with backward-compatible `selectedMusicIndex` advancement).
    public func cycleMusicTrack(step: Int = 1) {
        startedFromWeatherTapWhileIdle = false
        let allDocs = SpecimenLibrary.all
        guard !allDocs.isEmpty else { return }
        let capsules = FrissonCapsule.all
        if !capsules.isEmpty {
            selectedMusicIndex = ((selectedMusicIndex + step) % capsules.count + capsules.count) % capsules.count
        }
        let currentIdx = allDocs.firstIndex(where: { $0.specimenKey == selectedSpecimenKey }) ?? 0
        let nextIdx = ((currentIdx + step) % allDocs.count + allDocs.count) % allDocs.count
        let nextDoc = allDocs[nextIdx]
        if let key = nextDoc.specimenKey {
            selectedSpecimenKey = key
        }
        if musicLevel <= 0.02 {
            musicLevel = max(0.45, lastNonZeroMusicLevel)
        }
        pausedTrackOffsetSeconds = 0.0
        pausedTrackSpecimenKey = nextDoc.specimenKey
        ambientMusicElapsedSeconds = 0.0
        playbackClock.update(elapsed: 0.0, duration: nextDoc.totalDuration)
        if isResonancePlaying {
            updateAmbientMusicLoopForCurrentState(restartTrack: true, startOffsetSeconds: 0.0)
        } else {
            startResonancePlayback()
        }
        syncNowPlaying()
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playScrubTick()
        }
    }

    public func triggerGentleMusicalSpark() {
        prepareAudioEngineIfNeeded()
        synth.setMusicMixGain(max(0.75, musicOutputGain(for: musicLevel)))
        releaseFrissonBloom(charged: 0.78)
    }

    private func syncDefaultMusicTrack(for band: BrainwaveBand) {
        let targetID = band.defaultMusicCapsuleID
        if let idx = FrissonCapsule.all.firstIndex(where: { $0.id == targetID }) {
            selectedMusicIndex = idx
            if let key = FrissonCapsule.all[idx].specimen.specimenKey {
                selectedSpecimenKey = key
            }
        }
    }

    private func musicOutputGain(for level: Double) -> Double {
        guard level.isFinite, level > 0.02 else { return 0.0 }
        return max(0.0, min(1.0, 0.14 + level * 0.72))
    }

    public var isAmbientWashMuted: Bool {
        noiseLevel <= 0.02
    }

    public func muteAmbientWashForPureWave() {
        fieldMix.clear()
        pureAmbientWashOnly = false
        noiseGain = 0.0
        if isResonancePlaying {
            pushSynthBedState()
        }
        if hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
    }

    public func applyOnboardingIntent(_ intent: OnboardingIntent) {
        fieldMix.clear()
        hasCompletedOnboarding = true
        startedFromWeatherTapWhileIdle = false
        switch intent {
        case .sleep:
            selectBand(.delta, startPlayingIfIdle: false)
            pureAmbientWashOnly = false
            washKind = .rainBrown
            overtoneWarmth = AcousticWashKind.rainBrown.overtoneWarmth
            noiseGain = 0.28
            waveLevel = 0.30
            musicLevel = 0.38
            selectedSpecimenKey = "brahms_lullaby"
            selectTidestoneMode(.whiteNoise, autoStart: false)
            startResonancePlayback()
        case .unwind:
            selectBand(.theta, startPlayingIfIdle: false)
            pureAmbientWashOnly = false
            washKind = .streamWater
            overtoneWarmth = AcousticWashKind.streamWater.overtoneWarmth
            noiseGain = 0.26
            waveLevel = 0.32
            musicLevel = 0.50
            selectedSpecimenKey = "orig_celadon_mist"
            selectTidestoneMode(.whiteNoise, autoStart: false)
            startResonancePlayback()
        case .focus:
            selectBand(.alpha, startPlayingIfIdle: false)
            pureAmbientWashOnly = false
            washKind = .breezePink
            overtoneWarmth = AcousticWashKind.breezePink.overtoneWarmth
            noiseGain = 0.26
            waveLevel = 0.32
            musicLevel = 0.44
            selectedSpecimenKey = "satie_gymnopedie"
            selectTidestoneMode(.pomodoro, autoStart: false)
            startTidestoneSession()
        case .pureRain:
            activePreset = nil
            washKind = .distantThunder
            overtoneWarmth = AcousticWashKind.distantThunder.overtoneWarmth
            noiseGain = 0.32
            waveLevel = 0.0
            musicLevel = 0.0
            pureAmbientWashOnly = true
            selectTidestoneMode(.whiteNoise, autoStart: false)
            startResonancePlayback()
            if hapticsEnabled {
                AcousticHapticsEngine.shared.playScrubTick()
            }
        }
    }

    public func setNoiseGain(_ gain: Double) {
        let clamped = gain.isFinite ? max(0.0, min(0.45, gain)) : 0.18
        noiseGain = clamped
        if clamped > 0.03 {
            lastNonZeroNoiseLevel = clamped / 0.45
        }
        if isResonancePlaying {
            pushSynthBedState()
        }
    }

    public func setOvertoneWarmth(_ warmth: Double) {
        let clamped = warmth.isFinite ? max(0.0, min(1.0, warmth)) : 0.55
        overtoneWarmth = clamped
        if isResonancePlaying {
            pushSynthBedState()
        }
    }

    public func triggerTactileClick(index: Int = 0) {
        prepareAudioEngineIfNeeded()
        synth.playTactileKilnClick(variantIndex: index, bright: 0.72 + Double(index % 4) * 0.05)
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playScrubTick()
        }
    }

    public func updateInteractiveDial(beatHz newBeatHz: Double, carrierShiftHz: Double? = nil) {
        let clampedBeat = ResonanceKinematics.clampedBeatHz(newBeatHz)
        let prevBand = selectedBand
        let nextBand = ResonanceKinematics.band(forBeatHz: clampedBeat)
        beatHz = clampedBeat
        if nextBand != prevBand {
            selectedBand = nextBand
            activePreset = nil
            if hapticsEnabled {
                AcousticHapticsEngine.shared.playBrainwaveDetent(bandIndex: nextBand.bandIndex)
            }
        }
        if let c = carrierShiftHz, c.isFinite {
            carrierHz = max(110.0, min(320.0, c))
        }
        if isResonancePlaying {
            pushSynthBedState()
        }
        syncNowPlaying()
    }

    // MARK: - Frisson Hold & Release

    public func beginFrissonHold() {
        guard !isFrissonCharging else { return }
        prepareAudioEngineIfNeeded()
        isFrissonCharging = true
        frissonCharge = 0.0
        frissonChargeTask?.cancel()
        frissonChargeTask = Task { @MainActor [weak self] in
            let start = CACurrentMediaTime()
            while let self, self.isFrissonCharging && !Task.isCancelled {
                let elapsed = CACurrentMediaTime() - start
                let nextCharge = min(1.0, elapsed / 1.45)
                self.frissonCharge = nextCharge
                if self.isResonancePlaying {
                    self.pushSynthBedState()
                }
                if self.hapticsEnabled {
                    AcousticHapticsEngine.shared.playFrissonBuildTick(progress: nextCharge)
                }
                if nextCharge >= 1.0 {
                    self.releaseFrissonBloom(charged: 1.0)
                    return
                }
                try? await Task.sleep(nanoseconds: 55_000_000)
            }
        }
    }

    public func releaseFrissonHold() {
        guard isFrissonCharging else { return }
        let current = frissonCharge
        isFrissonCharging = false
        frissonChargeTask?.cancel()
        frissonChargeTask = nil
        if current >= 0.25 {
            releaseFrissonBloom(charged: current)
        } else {
            frissonCharge = 0.0
            if isResonancePlaying {
                pushSynthBedState()
            }
        }
    }

    public func releaseFrissonBloom(charged: Double = 0.88) {
        let safeCharged = charged.isFinite ? max(0.45, min(1.0, charged)) : 0.88
        isFrissonCharging = false
        frissonChargeTask?.cancel()
        frissonChargeTask = nil
        frissonCharge = 0.0
        frissonBurstPulse &+= 1
        prepareAudioEngineIfNeeded()
        synth.setMusicMixGain(max(0.75, musicOutputGain(for: musicLevel)))
        synth.triggerFrissonRelease(rootHz: carrierHz, intensity: safeCharged)
        if isResonancePlaying {
            pushSynthBedState()
        }
        stats.recordFrissonPeak()
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playFrissonCascade(intensity: Float(0.62 + safeCharged * 0.36))
        }
    }

    // MARK: - Sleep Fade Timer + Symmetric Toggle

    public func toggleSleepTimer(minutes: Int) {
        if sleepTimerMinutes == minutes {
            setSleepTimer(minutes: nil)
        } else {
            setSleepTimer(minutes: minutes)
        }
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playScrubTick()
        }
    }

    public func setSleepTimer(minutes: Int?) {
        sleepTimerTask?.cancel()
        sleepTimerTask = nil
        guard let minutes, minutes > 0 else {
            sleepTimerMinutes = nil
            sleepRemainingSeconds = 0
            sleepMonotonicDeadline = nil
            synth.setSleepFadeMultiplier(1.0)
            if isResonancePlaying || tidestonePhase.isRunning {
                ensureAcousticProgressLoopIfPlaying()
            }
            syncNowPlaying()
            return
        }

        let clamped = max(5, min(180, minutes))
        sleepTimerMinutes = clamped
        sleepRemainingSeconds = clamped * 60
        sleepMonotonicDeadline = CACurrentMediaTime() + Double(clamped * 60)
        synth.setSleepFadeMultiplier(1.0)

        if !performancePlaying && !isResonancePlaying && !isSpecimenPlaying {
            startResonancePlayback()
        } else {
            startSleepAndProgressLoop()
        }
        syncNowPlaying()
    }

    private func ensureAcousticProgressLoopIfPlaying() {
        if sleepTimerTask == nil {
            startSleepAndProgressLoop()
        }
    }

    private func startSleepAndProgressLoop() {
        sleepTimerTask?.cancel()
        lastAcousticTickMonotonic = CACurrentMediaTime()
        sleepTimerTask = Task { @MainActor [weak self] in
            var secondCounter = 0
            var subTicks = 0
            while let self, !Task.isCancelled {
                let inFinalFade: Bool = {
                    if let dl = self.sleepMonotonicDeadline {
                        return (dl - CACurrentMediaTime()) <= 16.0
                    }
                    return false
                }()
                let fastDemo = self.isDemo24sActive && self.tidestonePhase.isRunning
                let sleepNs: UInt64 = (inFinalFade || fastDemo) ? 160_000_000 : 1_000_000_000
                try? await Task.sleep(nanoseconds: sleepNs)
                guard !Task.isCancelled else { return }

                let nowMono = CACurrentMediaTime()
                let delta = min(5.0, max(0.0, nowMono - self.lastAcousticTickMonotonic))
                self.lastAcousticTickMonotonic = nowMono
                if self.isResonancePlaying && delta > 0.0 {
                    self.stats.recordResonanceSeconds(delta, band: self.selectedBand)
                }

                if self.tidestonePhase.isRunning {
                    self.stepTidestoneWallClock(now: Date())
                }

                if let deadline = self.sleepMonotonicDeadline {
                    let remDouble = deadline - nowMono
                    if remDouble <= 0 {
                        self.sleepRemainingSeconds = 0
                        self.sleepMonotonicDeadline = nil
                        self.sleepTimerMinutes = nil
                        self.sleepTimerDidExpire.send()
                        self.stats.recordSessionCompleted(band: self.selectedBand)
                        self.pauseTidestoneSession()
                        self.synth.stopAndDeactivate()
                        self.audioReady = false
                        self.nowPlaying.clearNowPlayingInfo()
                        return
                    }
                    let nextRem = Int(ceil(remDouble))
                    if self.sleepRemainingSeconds != nextRem {
                        self.sleepRemainingSeconds = nextRem
                    }
                    if remDouble <= 15.0 {
                        let linear = max(0.0, min(1.0, remDouble / 15.0))
                        self.synth.setSleepFadeMultiplier(max(0.015, linear * linear))
                    } else {
                        self.synth.setSleepFadeMultiplier(1.0)
                    }
                } else if !self.isResonancePlaying && !self.tidestonePhase.isRunning {
                    return
                }

                subTicks += (inFinalFade || fastDemo) ? 1 : 5
                if subTicks >= 5 {
                    subTicks = 0
                    secondCounter += 1
                    if self.isResonancePlaying && secondCounter % 3 == 0 {
                        self.refreshHeadphonesState()
                        self.syncNowPlaying()
                        if self.hapticsEnabled && self.isNightLampPresented {
                            AcousticHapticsEngine.shared.playBrainwavePulse(intensity: 0.24)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Hum Capture Calibration & Symmetric Vocal Pitch Toggle

    public func beginHumCalibration() {
        pauseResonancePlayback()
        humMatchMessage = nil
        capturePipeline.startRecording()
    }

    public func cancelHumCapture() {
        capturePipeline.cancelRecording()
        humMatchMessage = nil
    }

    public func finishHumResonance() async -> Bool {
        guard let rawHz = await capturePipeline.stopAndExtractFundamentalHz() else {
            return false
        }
        if pureAmbientWashOnly {
            pureAmbientWashOnly = false
        }
        let folded = ResonanceKinematics.foldHumFrequencyToCarrier(rawHz)
        matchedHumHz = folded
        carrierHz = folded
        selectedBand = .theta
        beatHz = BrainwaveBand.theta.defaultBeatHz
        overtoneWarmth = 0.85
        noiseGain = AcousticWashKind.kilnOvertone.noiseGain
        washKind = .kilnOvertone
        humMatchMessage = String(localized: "hum_locked_format", defaultValue: "已贴合你的声音高度")
        startResonancePlayback()
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playResolutionExhale()
        }
        return true
    }

    public func isQuickHumPresetActive(_ hz: Double) -> Bool {
        guard let current = matchedHumHz else { return false }
        let folded = ResonanceKinematics.foldHumFrequencyToCarrier(hz)
        return abs(current - folded) < 1.5
    }

    public func toggleQuickHumPresetHz(_ hz: Double) {
        if isQuickHumPresetActive(hz) {
            clearMatchedHum()
            if hapticsEnabled {
                AcousticHapticsEngine.shared.playScrubTick()
            }
        } else {
            applyQuickHumPresetHz(hz)
        }
    }

    public func applyQuickHumPresetHz(_ hz: Double) {
        if pureAmbientWashOnly {
            pureAmbientWashOnly = false
        }
        let folded = ResonanceKinematics.foldHumFrequencyToCarrier(hz)
        matchedHumHz = folded
        carrierHz = folded
        humMatchMessage = String(localized: "hum_preset_locked_format", defaultValue: "已切换为你选中的声音高度")
        startResonancePlayback()
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playConsonantGlow(intensity: 0.55)
        }
    }

    public func clearMatchedHum() {
        matchedHumHz = nil
        humMatchMessage = nil
        carrierHz = selectedBand.defaultCarrierHz
        if isResonancePlaying {
            pushSynthBedState()
        }
        syncNowPlaying()
    }

    // MARK: - Full-Length Specimen & Capsule Acoustic Playback

    public func toggleCapsule(_ capsule: FrissonCapsule) {
        if activeCapsule?.id == capsule.id && isSpecimenPlaying {
            stopSpecimenPlayback()
            activeCapsule = nil
        } else {
            playFrissonCapsule(capsule)
        }
    }

    public func playFrissonCapsule(_ capsule: FrissonCapsule) {
        activeCapsule = capsule
        if let key = capsule.specimen.specimenKey {
            selectedSpecimenKey = key
        }
        startSpecimenAudition(capsule.specimen)
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playSeedBloom()
        }
    }

    public func toggleSpecimenPlayback(_ specimen: MelodyDocument) {
        let samePiece = (activeSpecimen?.id == specimen.id)
            || (activeSpecimen?.specimenKey != nil && activeSpecimen?.specimenKey == specimen.specimenKey)
        if samePiece && isSpecimenPlaying {
            stopSpecimenPlayback()
        } else {
            activeCapsule = nil
            if let key = specimen.specimenKey {
                selectedSpecimenKey = key
            }
            startSpecimenAudition(specimen)
        }
    }

    public func cycleSpecimenAudition(step: Int) {
        let all = SpecimenLibrary.all
        guard !all.isEmpty else { return }
        let currentIdx = all.firstIndex(where: { $0.id == activeSpecimen?.id || $0.specimenKey == activeSpecimen?.specimenKey }) ?? 0
        let nextIdx = ((currentIdx + step) % all.count + all.count) % all.count
        let nextDoc = all[nextIdx]
        if let key = nextDoc.specimenKey {
            selectedSpecimenKey = key
        }
        startSpecimenAudition(nextDoc)
    }

    public func seekSpecimenAudition(to targetSeconds: Double) {
        guard let doc = activeSpecimen else { return }
        let clamped = targetSeconds.isFinite ? max(0.0, min(max(0.0, doc.totalDuration - 0.5), targetSeconds)) : 0.0
        startSpecimenAudition(doc, startOffsetSeconds: clamped)
    }

    public func seekAmbientMusic(to targetSeconds: Double) {
        guard isResonancePlaying, !isSpecimenPlaying, musicLevel > 0.02 else { return }
        seekCurrentTrack(to: targetSeconds)
    }

    public func startSpecimenAudition(_ document: MelodyDocument, startOffsetSeconds: Double = 0.0) {
        if isResonancePlaying {
            pauseResonancePlayback()
        } else {
            synth.softStopChamberVoices()
        }
        prepareAudioEngineIfNeeded()
        let totalDuration = max(2.0, document.totalDuration)
        let startOffset = startOffsetSeconds.isFinite ? max(0.0, min(totalDuration - 0.25, startOffsetSeconds)) : 0.0
        activeSpecimen = document
        stats.recordRecentSpecimen(document.specimenKey)
        specimenElapsedSeconds = startOffset
        playbackClock.update(elapsed: startOffset, duration: totalDuration)
        isSpecimenPlaying = true
        synth.setMusicMixGain(1.0)
        synth.applySpaceProfile(AcousticSpaceProfile.profile(for: document.scaleMode))
        synth.setSleepFadeMultiplier(1.0)
        syncNowPlaying()

        specimenPlaybackTask?.cancel()
        specimenPlaybackTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let resolvedVoice = document.preferredVoice ?? .singingCello
            let timbre = FeltPianoSynth.Timbre.from(voice: resolvedVoice)
            let preferredTexture = document.preferredTexture ?? .swanRipple
            let spans = TheoryLensEngine.buildChordSpans(document: document, preset: .autoMatch)
            let groove = document.grooveStrength
            let notes = document.notes.sorted {
                $0.displayOnset(grooveStrength: groove) < $1.displayOnset(grooveStrength: groove)
            }

            var nextNoteIdx = notes.firstIndex(where: { $0.displayOnset(grooveStrength: groove) >= startOffset - 0.01 }) ?? notes.count
            var nextSpanIdx = spans.firstIndex(where: { $0.startTime >= startOffset - 0.01 }) ?? spans.count
            if startOffset > 0.05, let activeSpan = spans.last(where: { $0.startTime < startOffset && $0.endTime > startOffset + 0.35 }) {
                self.synth.playDiatonicChord(
                    rootMIDI: document.rootMIDI,
                    mode: document.scaleMode,
                    chord: activeSpan.chord,
                    texture: preferredTexture,
                    spanDuration: max(0.75, activeSpan.endTime - startOffset),
                    intensity: 0.64
                )
            }

            let timelineStart = CACurrentMediaTime() - startOffset
            var lastElapsedWholeSec = Int(startOffset) - 1

            while self.isSpecimenPlaying && !Task.isCancelled {
                let elapsed = CACurrentMediaTime() - timelineStart
                let wholeSec = Int(elapsed)
                if wholeSec != lastElapsedWholeSec {
                    lastElapsedWholeSec = wholeSec
                    let clampedElapsed = min(totalDuration, max(0.0, elapsed))
                    self.specimenElapsedSeconds = clampedElapsed
                    self.playbackClock.update(elapsed: clampedElapsed, duration: totalDuration)
                    if wholeSec > 0 && wholeSec % 4 == 0 {
                        self.syncNowPlaying()
                    }
                }

                while nextSpanIdx < spans.count && spans[nextSpanIdx].startTime <= elapsed {
                    let span = spans[nextSpanIdx]
                    nextSpanIdx += 1
                    self.synth.playDiatonicChord(
                        rootMIDI: document.rootMIDI,
                        mode: document.scaleMode,
                        chord: span.chord,
                        texture: preferredTexture,
                        spanDuration: max(0.75, span.endTime - span.startTime),
                        intensity: 0.72
                    )
                }
                while nextNoteIdx < notes.count && notes[nextNoteIdx].displayOnset(grooveStrength: groove) <= elapsed {
                    let bead = notes[nextNoteIdx]
                    nextNoteIdx += 1
                    let onset = bead.displayOnset(grooveStrength: groove)
                    let dur = bead.displayDuration(grooveStrength: groove)
                    let hz = document.scaleMode.frequencyHz(
                        rootMIDI: document.rootMIDI,
                        degree: bead.degree,
                        octaveOffset: bead.octaveOffset
                    )
                    let pan = AcousticSpatialPanMapper.pan(
                        forBeatOnset: onset,
                        totalDuration: totalDuration,
                        visualMode: .orbitalDisc
                    )
                    let member = ChimmoMember.from(degree: bead.degree)
                    let dyn = FeltPianoSynth.expressiveNoteDynamics(
                        noteIndex: nextNoteIdx - 1,
                        totalNotes: notes.count,
                        isDownbeat: nextNoteIdx == 1,
                        isTriadPillar: member.isTriadPillar,
                        baseVelocity: 0.62,
                        baseBrightness: 0.96
                    )
                    self.synth.playNote(
                        frequency: hz,
                        velocity: dyn.velocity,
                        decay: max(0.85, dur * 1.45),
                        brightness: dyn.brightness,
                        timbre: timbre,
                        delaySeconds: dyn.microRubatoSeconds,
                        pan: pan
                    )
                    if self.hapticsEnabled {
                        AcousticHapticsEngine.shared.playPlaybackNotePulse(
                            laneIndex: bead.degree - 1,
                            isHome: member.isTriadPillar,
                            isTension: member.isTensionDegree,
                            isDownbeat: nextNoteIdx == 1
                        )
                    }
                }
                if elapsed >= totalDuration + 1.4 {
                    break
                }
                try? await Task.sleep(nanoseconds: 28_000_000)
            }

            if !Task.isCancelled {
                self.isSpecimenPlaying = false
                self.specimenElapsedSeconds = 0.0
                self.playbackClock.update(elapsed: 0.0, duration: totalDuration)
                self.activeCapsule = nil
                self.syncNowPlaying()
            }
        }
    }

    public func stopSpecimenPlayback() {
        specimenPlaybackTask?.cancel()
        specimenPlaybackTask = nil
        if isSpecimenPlaying {
            isSpecimenPlaying = false
            specimenElapsedSeconds = 0.0
            liveAcousticEnergy = 0.0
            activeCapsule = nil
            let restoredElapsed = (pausedTrackSpecimenKey == currentAmbientSpecimen.specimenKey) ? pausedTrackOffsetSeconds : 0.0
            playbackClock.update(elapsed: restoredElapsed, duration: currentAmbientSpecimen.totalDuration)
            synth.softStopChamberVoices()
            syncNowPlaying()
        }
    }

    public func auditionChimmoMember(_ member: ChimmoMember) {
        prepareAudioEngineIfNeeded()
        synth.setMusicMixGain(1.0)
        let mode = ScaleMode.brightMajor
        let hz = mode.frequencyHz(rootMIDI: 60, degree: member.degree, octaveOffset: 0)
        synth.playNote(
            frequency: hz,
            velocity: 0.65,
            decay: 1.45,
            brightness: 0.94,
            timbre: .feltPiano,
            delaySeconds: 0.0,
            pan: 0.0
        )
        if hapticsEnabled {
            AcousticHapticsEngine.shared.playPitchTouch(
                laneIndex: member.degree - 1,
                isHome: member.isTriadPillar,
                isTension: member.isTensionDegree
            )
        }
    }

    // MARK: - Continuous Ambient Music Track Loop (Full 40-Piece Shared Repertoire)

    private func updateAmbientMusicLoopForCurrentState(restartTrack: Bool, startOffsetSeconds: Double = 0.0) {
        guard isResonancePlaying, !isSpecimenPlaying, musicLevel > 0.02 else {
            stopAmbientMusicLoop()
            return
        }
        synth.setMusicMixGain(musicOutputGain(for: musicLevel))
        if restartTrack {
            ambientMusicTask?.cancel()
            ambientMusicTask = nil
            synth.softStopChamberVoices()
        }
        guard ambientMusicTask == nil else { return }

        let document = currentAmbientSpecimen
        let totalDuration = max(4.0, document.totalDuration)
        var initialOffset = startOffsetSeconds.isFinite ? max(0.0, min(totalDuration - 0.4, startOffsetSeconds)) : 0.0
        ambientMusicElapsedSeconds = initialOffset
        pausedTrackOffsetSeconds = initialOffset
        pausedTrackSpecimenKey = document.specimenKey
        playbackClock.update(elapsed: initialOffset, duration: totalDuration)
        synth.applySpaceProfile(AcousticSpaceProfile.profile(for: document.scaleMode))

        ambientMusicTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let resolvedVoice = document.preferredVoice ?? .concertPiano
            let timbre = FeltPianoSynth.Timbre.from(voice: resolvedVoice)
            let preferredTexture = document.preferredTexture ?? .swanRipple
            let spans = TheoryLensEngine.buildChordSpans(document: document, preset: .autoMatch)
            let groove = document.grooveStrength
            let notes = document.notes.sorted {
                $0.displayOnset(grooveStrength: groove) < $1.displayOnset(grooveStrength: groove)
            }

            while self.isResonancePlaying && !self.isSpecimenPlaying && self.musicLevel > 0.02 && !Task.isCancelled {
                let cycleOffset = initialOffset
                initialOffset = 0.0
                let cycleStart = CACurrentMediaTime() - cycleOffset
                var nextNoteIdx = notes.firstIndex(where: { $0.displayOnset(grooveStrength: groove) >= cycleOffset - 0.01 }) ?? notes.count
                var nextSpanIdx = spans.firstIndex(where: { $0.startTime >= cycleOffset - 0.01 }) ?? spans.count
                if cycleOffset > 0.05, let activeSpan = spans.last(where: { $0.startTime < cycleOffset && $0.endTime > cycleOffset + 0.35 }) {
                    self.synth.playDiatonicChord(
                        rootMIDI: document.rootMIDI,
                        mode: document.scaleMode,
                        chord: activeSpan.chord,
                        texture: preferredTexture,
                        spanDuration: max(0.85, activeSpan.endTime - cycleOffset),
                        intensity: 0.44
                    )
                }
                var lastWhole = Int(cycleOffset) - 1
                var reachedPieceEnd = false

                while self.isResonancePlaying && !self.isSpecimenPlaying && self.musicLevel > 0.02 && !Task.isCancelled {
                    let elapsed = CACurrentMediaTime() - cycleStart
                    let whole = Int(elapsed)
                    if whole != lastWhole {
                        lastWhole = whole
                        let clampedElapsed = min(totalDuration, max(0.0, elapsed))
                        self.ambientMusicElapsedSeconds = clampedElapsed
                        self.pausedTrackOffsetSeconds = clampedElapsed
                        self.pausedTrackSpecimenKey = document.specimenKey
                        self.playbackClock.update(elapsed: clampedElapsed, duration: totalDuration)
                    }
                    while nextSpanIdx < spans.count && spans[nextSpanIdx].startTime <= elapsed {
                        let span = spans[nextSpanIdx]
                        nextSpanIdx += 1
                        self.synth.playDiatonicChord(
                            rootMIDI: document.rootMIDI,
                            mode: document.scaleMode,
                            chord: span.chord,
                            texture: preferredTexture,
                            spanDuration: max(0.85, span.endTime - span.startTime),
                            intensity: 0.46
                        )
                    }
                    while nextNoteIdx < notes.count && notes[nextNoteIdx].displayOnset(grooveStrength: groove) <= elapsed {
                        let bead = notes[nextNoteIdx]
                        nextNoteIdx += 1
                        let onset = bead.displayOnset(grooveStrength: groove)
                        let dur = bead.displayDuration(grooveStrength: groove)
                        let hz = document.scaleMode.frequencyHz(
                            rootMIDI: document.rootMIDI,
                            degree: bead.degree,
                            octaveOffset: bead.octaveOffset
                        )
                        let pan = AcousticSpatialPanMapper.pan(
                            forBeatOnset: onset,
                            totalDuration: totalDuration,
                            visualMode: .orbitalDisc
                        )
                        let member = ChimmoMember.from(degree: bead.degree)
                        let dyn = FeltPianoSynth.expressiveNoteDynamics(
                            noteIndex: nextNoteIdx - 1,
                            totalNotes: notes.count,
                            isDownbeat: nextNoteIdx == 1,
                            isTriadPillar: member.isTriadPillar,
                            baseVelocity: 0.48,
                            baseBrightness: 0.88
                        )
                        self.synth.playNote(
                            frequency: hz,
                            velocity: dyn.velocity,
                            decay: max(1.0, dur * 1.55),
                            brightness: dyn.brightness,
                            timbre: timbre,
                            delaySeconds: dyn.microRubatoSeconds,
                            pan: pan
                        )
                        self.musicNotePulse &+= 1
                    }
                    if elapsed >= totalDuration + 1.6 {
                        reachedPieceEnd = true
                        break
                    }
                    try? await Task.sleep(nanoseconds: 36_000_000)
                }

                if reachedPieceEnd && !Task.isCancelled && self.isResonancePlaying && !self.isSpecimenPlaying && self.musicLevel > 0.02 {
                    if self.playMode == .repeatOne {
                        continue
                    } else {
                        self.ambientMusicTask = nil
                        self.playNextTrack(autoPlay: true)
                        return
                    }
                }
            }
        }
    }

    private func stopAmbientMusicLoop(resetOffset: Bool = false) {
        let hadTask = (ambientMusicTask != nil)
        if resetOffset {
            pausedTrackOffsetSeconds = 0.0
            pausedTrackSpecimenKey = currentAmbientSpecimen.specimenKey
            ambientMusicElapsedSeconds = 0.0
            playbackClock.update(elapsed: 0.0, duration: currentAmbientSpecimen.totalDuration)
        } else if hadTask || pausedTrackSpecimenKey == currentAmbientSpecimen.specimenKey {
            pausedTrackOffsetSeconds = ambientMusicElapsedSeconds
            pausedTrackSpecimenKey = currentAmbientSpecimen.specimenKey
        }
        ambientMusicTask?.cancel()
        ambientMusicTask = nil
        if hadTask {
            synth.softStopChamberVoices()
        }
    }

    // MARK: - Audio Synthesis & System Observers

    private func pushSynthBedState() {
        let effWave = effectiveWaveLevel
        if effWave <= 0.02 {
            synth.setBrainwaveBed(
                carrierHz: carrierHz,
                beatHz: beatHz,
                gain: 0.0,
                isochronicDepth: 0.0,
                overtoneWarmth: 0.0,
                noiseGain: noiseGain,
                noiseColor: washKind.noiseColor,
                frissonTension: 0.0,
                pureWashOnly: true,
                washMode: washKind.synthModeIndex,
                fieldLevels: fieldMix.levels, fieldSources: fieldMix.sources
            )
            return
        }

        let baseGain: Double
        switch selectedBand {
        case .delta: baseGain = 0.18
        case .theta: baseGain = 0.17
        case .alpha: baseGain = 0.16
        case .gamma: baseGain = 0.13
        }
        let scaledGain = baseGain * (0.24 + 0.76 * effWave)
        synth.setBrainwaveBed(
            carrierHz: carrierHz,
            beatHz: beatHz,
            gain: scaledGain,
            isochronicDepth: isochronicDepthForCurrentRoute,
            overtoneWarmth: overtoneWarmth,
            noiseGain: noiseGain,
            noiseColor: washKind.noiseColor,
            frissonTension: frissonCharge,
            pureWashOnly: false,
            washMode: washKind.synthModeIndex,
            fieldLevels: fieldMix.levels, fieldSources: fieldMix.sources
        )
    }

    private func installRouteObserver() {
        #if os(iOS)
        routeObserverToken = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let reasonRaw = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? NSNumber)?.uintValue
            let reason = reasonRaw.flatMap(AVAudioSession.RouteChangeReason.init(rawValue:))
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.refreshHeadphonesState()
                if reason == .oldDeviceUnavailable {
                    if self.isResonancePlaying || self.isSpecimenPlaying {
                        self.pauseTidestoneSession()
                    }
                    return
                }
                if self.isResonancePlaying {
                    self.pushSynthBedState()
                }
            }
        }
        #endif
    }

    private func bindRemoteCommands() {
        nowPlaying.bindCommands(
            onPlay: { [weak self] in
                guard let self, !self.isAnyAudioPlaying else { return }
                self.togglePrimaryPlayback()
            },
            onPause: { [weak self] in
                guard let self, self.isAnyAudioPlaying else { return }
                self.togglePrimaryPlayback()
            },
            onToggle: { [weak self] in
                self?.togglePrimaryPlayback()
            },
            onNextBand: { [weak self] in
                guard let self else { return }
                if self.isMusicLayerActive {
                    self.playNextTrack(autoPlay: true)
                } else {
                    self.cycleWashKind()
                }
            },
            onPreviousBand: { [weak self] in
                guard let self else { return }
                if self.isMusicLayerActive {
                    self.playPreviousTrack()
                } else {
                    self.cycleBand(step: -1)
                }
            },
            onSeek: { [weak self] targetTime in
                self?.seekCurrentTrack(to: targetTime)
            }
        )
    }

    private func syncNowPlaying() {
        if !isAnyAudioPlaying && !isTimedFocusActive && sleepTimerMinutes == nil && activePreset == nil && pausedTrackOffsetSeconds <= 0.01 {
            nowPlaying.clearNowPlayingInfo()
            return
        }

        let isTimedFocusRunning = tidestoneMode != .whiteNoise && tidestonePhase.isRunning
        let showTrackTiming = !isTimedFocusRunning && isMusicLayerActive

        let duration: Double? = {
            if isSpecimenPlaying, let spec = activeSpecimen {
                return spec.totalDuration
            }
            if isTimedFocusRunning {
                return tidestonePhaseDurationSeconds
            }
            if showTrackTiming {
                return currentAmbientSpecimen.totalDuration
            }
            if isTimedFocusActive {
                return tidestonePhaseDurationSeconds
            }
            if let mins = sleepTimerMinutes {
                return Double(mins * 60)
            }
            return nil
        }()

        let elapsed: Double? = {
            if isSpecimenPlaying {
                return specimenElapsedSeconds
            }
            if isTimedFocusRunning {
                return max(0.0, tidestonePhaseDurationSeconds - Double(tidestoneRemainingSeconds))
            }
            if showTrackTiming {
                return ambientMusicElapsedSeconds
            }
            if isTimedFocusActive {
                return max(0.0, tidestonePhaseDurationSeconds - Double(tidestoneRemainingSeconds))
            }
            if let mins = sleepTimerMinutes {
                return max(0.0, Double(mins * 60) - Double(sleepRemainingSeconds))
            }
            return nil
        }()

        let isNight = resolvedDarkMode
        let brandShort = String(localized: "ts_brand_short", defaultValue: "野序")

        let lockTitle: String = {
            if isSpecimenPlaying, let spec = activeSpecimen {
                return spec.title
            }
            if fieldMix.audible { return fieldTitle }
            if musicLevel > 0.02 {
                if noiseLevel > 0.02 {
                    return "\(currentAmbientSpecimen.shortDisplayTitle) · \(washKind.title)"
                }
                return currentAmbientSpecimen.title
            }
            if let preset = activePreset {
                return preset.title
            }
            if !pureAmbientWashOnly && effectiveWaveLevel > 0.02 {
                return "\(washKind.title) · \(selectedBand.shortActionLabel)"
            }
            return "\(washKind.title) · \(currentTidestoneStage.title)"
        }()

        let artistLine: String = {
            if isSpecimenPlaying, let spec = activeSpecimen {
                let voiceName = spec.preferredVoice?.label ?? String(localized: "voice_piano", defaultValue: "毛毡钢琴")
                return "\(voiceName) · \(spec.composerBadgeLabel) · \(brandShort)"
            }
            if !isTimedFocusActive {
                if musicLevel > 0.02 {
                    let voiceName = currentAmbientSpecimen.preferredVoice?.label ?? String(localized: "voice_piano", defaultValue: "毛毡钢琴")
                    return "\(brandShort) · \(voiceName) · \(currentAmbientSpecimen.composerBadgeLabel)"
                }
                return "\(brandShort) · \(String(localized: "np_offline_nature", defaultValue: "纯离线自然声景"))"
            }
            return "\(brandShort) · \(currentTidestoneStage.title) · \(tidestoneMode.title)"
        }()

        let albumLine: String = (isSpecimenPlaying || (!isTimedFocusActive && isMusicLayerActive))
            ? String(localized: "archive_nav_title", defaultValue: "40 首完整室内乐")
            : tidestoneMode.title

        nowPlaying.updateNowPlaying(
            title: lockTitle,
            artist: artistLine,
            bandLabel: albumLine,
            isPlaying: isAnyAudioPlaying,
            durationSeconds: duration,
            elapsedSeconds: elapsed,
            accentHex: isNight ? 0x7AD4C2 : 0x216E61,
            isNight: isNight,
            ebbProgress: tidestoneEbbProgress,
            wash: currentTidestoneWashDescriptor,
            canScrubPosition: showTrackTiming
        )
    }
}
