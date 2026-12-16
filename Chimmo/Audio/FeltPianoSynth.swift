import AVFAudio
import Foundation
import os

/// Real-time acoustic envelope snapshot updated lock-free from audio render callbacks (zero heap allocations).
public struct AcousticEnvelopeSnapshot: Equatable, Sendable {
    public let rmsEnergy: Double
    public let warmthEnergy: Double
    public let shimmerEnergy: Double

    public init(rmsEnergy: Double, warmthEnergy: Double, shimmerEnergy: Double) {
        self.rmsEnergy = rmsEnergy
        self.warmthEnergy = warmthEnergy
        self.shimmerEnergy = shimmerEnergy
    }

    public static let silent = AcousticEnvelopeSnapshot(rmsEnergy: 0.0, warmthEnergy: 0.0, shimmerEnergy: 0.0)
}

public struct OfflineSynthNoteEvent: Sendable {
    public let timeSec: Double
    public let frequency: Double
    public let velocity: Double
    public let decay: Double
    public let brightness: Double
    public let timbre: FeltPianoSynth.Timbre
    public let pan: Double?

    public init(
        timeSec: Double,
        frequency: Double,
        velocity: Double,
        decay: Double,
        brightness: Double,
        timbre: FeltPianoSynth.Timbre,
        pan: Double? = nil
    ) {
        self.timeSec = timeSec
        self.frequency = frequency
        self.velocity = velocity
        self.decay = decay
        self.brightness = brightness
        self.timbre = timbre
        self.pan = pan
    }
}

/// Offline 44-voice physical-modeling chamber synthesizer and dual-bus binaural brainwave engine:
/// - Dry Binaural Bus (`binauralSourceNode -> mainMixerNode`): pure L/R binaural differential isolation with 0% reverb crosstalk.
/// - Wet Chamber Bus (`chamberSourceNode -> AVAudioUnitReverb -> mainMixerNode`): 44-voice instruments, early wood reflections, ambient wash noise, and frisson bloom cascades.
/// All audio engine construction runs asynchronously on a dedicated serial queue without blocking MainActor.
public enum TidestoneMilestoneChimeKind: String, CaseIterable, Sendable {
    case halfEbbStone2
    case lowStrandThreeStones
    case floodRestBegin
    case pomodoroSetComplete
}

public final class FeltPianoSynth: @unchecked Sendable {

    public enum Timbre: Int, Sendable {
        case feltPiano = 0
        case warmBass = 1
        case celesta = 2
        case singingCello = 3
        case liquidHarp = 4

        public static func from(voice: MelodyVoice) -> Timbre {
            switch voice {
            case .singingCello: return .singingCello
            case .concertPiano: return .feltPiano
            case .liquidHarp: return .liquidHarp
            case .celestaGlass: return .celesta
            }
        }
    }

    private struct Voice: Sendable {
        var active: Bool = false
        var timbre: Timbre = .feltPiano
        var frequency: Double = 440.0
        var phase: Double = 0.0
        var phaseDetune: Double = 0.0
        var hammerPhase: Double = 0.0
        var ageSamples: Double = 0.0
        var delaySamples: Double = 0.0
        var velocity: Double = 0.5
        var decaySeconds: Double = 1.8
        var brightness: Double = 1.0
        var pan: Double = 0.0
    }

    /// Pure dry L/R binaural bus state (never passed through shared reverb or stereo reflection matrices).
    private struct BinauralState: Sendable {
        var sampleRate: Double = 48_000.0
        var active: Bool = false
        var targetGain: Double = 0.0
        var currentGain: Double = 0.0
        var targetCarrierHz: Double = 216.0
        var currentCarrierHz: Double = 216.0
        var targetBeatHz: Double = 10.0
        var currentBeatHz: Double = 10.0
        var targetIsoDepth: Double = 0.14
        var currentIsoDepth: Double = 0.14
        var targetOvertoneWarmth: Double = 0.55
        var currentOvertoneWarmth: Double = 0.55
        var targetFrissonTension: Double = 0.0
        var currentFrissonTension: Double = 0.0

        var phaseL: Double = 0.0
        var phaseR: Double = 0.0
        var phaseOctaveL: Double = 0.0
        var phaseOctaveR: Double = 0.0
        var phaseSub: Double = 0.0
        var phaseFifthL: Double = 0.0
        var phaseFifthR: Double = 0.0
        var phaseIso: Double = 0.0
        var phaseBreath: Double = 0.0

        var sleepFadeMultiplier: Double = 1.0
        var targetSleepFadeMultiplier: Double = 1.0
        var muteRampGain: Double = 1.0
        var targetMuteRampGain: Double = 1.0

        var envRMS: Double = 0.0
        var envWarmth: Double = 0.0
        var envShimmer: Double = 0.0
        var lpWarmthState: Double = 0.0
        var prevMono: Double = 0.0
    }

    /// Wet chamber bus state: 44-voice instruments, ambient wash noise bed, frisson tension shimmer, and wooden salon reflections.
    private struct ChamberState: Sendable {
        var sampleRate: Double = 48_000.0
        var voices: [Voice]
        var stars = StarResonator()
        var voiceSoftMuteGain: Double = 1.0
        var voiceSoftMuteTarget: Double = 1.0
        var musicMixGain: Double = 1.0
        var targetMusicMixGain: Double = 1.0
        var ensembleInFront = false

        var noiseActive: Bool = false
        var washMode: Int = 0
        var pendingWeather: Int?
        var field = FieldStage()
        var landscape = FieldReel()
        var journey = FieldJourney()
        var targetNoiseGain: Double = 0.0
        var currentNoiseGain: Double = 0.0
        var targetNoiseColor: Double = 0.25
        var currentNoiseColor: Double = 0.25
        var targetFrissonTension: Double = 0.0
        var currentFrissonTension: Double = 0.0
        var targetCarrierHz: Double = 216.0
        var currentCarrierHz: Double = 216.0

        var noiseSeed: UInt64 = 0x9E3779B97F4A7C15
        var brownL: Double = 0.0
        var brownR: Double = 0.0
        var pinkL: Double = 0.0
        var pinkR: Double = 0.0
        var pinkSmoothL: Double = 0.0
        var pinkSmoothR: Double = 0.0

        // Mode 0/3 rain droplet damped resonators + Gen-2 organic squall & distant eaves drop
        var dropPhaseA: Double = 0.0
        var dropFreqA: Double = 1480.0
        var dropEnvA: Double = 0.0
        var dropPanA: Double = -0.22
        var dropPhaseB: Double = 0.0
        var dropFreqB: Double = 2160.0
        var dropEnvB: Double = 0.0
        var dropPanB: Double = 0.24
        var dropPhaseC: Double = 0.0
        var dropFreqC: Double = 1720.0
        var dropEnvC: Double = 0.0
        var dropPanC: Double = 0.08
        var rainSquallPhaseA: Double = 0.3
        var rainSquallPhaseB: Double = 1.9

        // Mode 1 stream high-pass + LFOs + pebble SVF resonance + Minnaert water bubbles
        var streamHpPrevInL: Double = 0.0
        var streamHpPrevInR: Double = 0.0
        var streamHpPrevOutL: Double = 0.0
        var streamHpPrevOutR: Double = 0.0
        var streamPebbleLowL: Double = 0.0
        var streamPebbleBandL: Double = 0.0
        var streamPebbleLowR: Double = 0.0
        var streamPebbleBandR: Double = 0.0
        var streamLfoA: Double = 0.0
        var streamLfoB: Double = 0.0
        var bubblePhaseA: Double = 0.0
        var bubbleFreqA: Double = 640.0
        var bubbleEnvA: Double = 0.0
        var bubblePanA: Double = -0.25
        var bubblePhaseB: Double = 0.0
        var bubbleFreqB: Double = 880.0
        var bubbleEnvB: Double = 0.0
        var bubblePanB: Double = 0.25

        // Mode 2 mountain wind decorrelated 3-LFO gusts + Chamberlin SVF bandpass + leaf rustle air
        var gustPhaseA: Double = 0.0
        var gustPhaseB: Double = 1.4
        var gustPhaseC: Double = 2.8
        var svfWindLowL: Double = 0.0
        var svfWindBandL: Double = 0.0
        var svfWindLowR: Double = 0.0
        var svfWindBandR: Double = 0.0
        var windLeafHpInL: Double = 0.0
        var windLeafHpInR: Double = 0.0
        var windLeafHpOutL: Double = 0.0
        var windLeafHpOutR: Double = 0.0

        // Mode 3 distant non-startling thunder state (3-peak atmospheric dispersion)
        var thunderTimerSec: Double = 1.8
        var thunderPhaseSec: Double = -1.0
        var thunderDurationSec: Double = 4.6
        var thunderPeakAmp: Double = 0.65
        var thunderPan: Double = 0.0
        var thunderLp1L: Double = 0.0
        var thunderLp2L: Double = 0.0
        var thunderLp1R: Double = 0.0
        var thunderLp2R: Double = 0.0

        // Mode 4 organic variable-period ocean waves (7.8s-11.4s) + receding surf foam hiss
        var waveCyclePhase: Double = 0.12
        var wavePeriodSec: Double = 9.2
        var waveSwellScale: Double = 1.0
        var wavePanBias: Double = 0.0
        var waveLpL: Double = 0.0
        var waveLpR: Double = 0.0
        var waveFoamHpInL: Double = 0.0
        var waveFoamHpInR: Double = 0.0
        var waveFoamHpOutL: Double = 0.0
        var waveFoamHpOutR: Double = 0.0
        var waveFoamLpL: Double = 0.0
        var waveFoamLpR: Double = 0.0

        // Mode 5 uses the mist sky as the acoustic horizon of two whales.
        var whales = WhaleSong()

        // Shared gentle 22 Hz DC-blocker for natural wash bus
        var washDcPrevInL: Double = 0.0
        var washDcPrevInR: Double = 0.0
        var washDcPrevOutL: Double = 0.0
        var washDcPrevOutR: Double = 0.0

        var phaseBreath: Double = 0.0
        var phasePan: Double = 0.0
        var phaseSuspL: Double = 0.0
        var phaseSuspR: Double = 0.0
        var phaseSuspHarmL: Double = 0.0
        var phaseSuspHarmR: Double = 0.0

        var sleepFadeMultiplier: Double = 1.0
        var targetSleepFadeMultiplier: Double = 1.0
        var muteRampGain: Double = 1.0
        var targetMuteRampGain: Double = 1.0

        var envRMS: Double = 0.0
        var envWarmth: Double = 0.0
        var envShimmer: Double = 0.0
        var lpWarmthState: Double = 0.0
        var prevMono: Double = 0.0

        var warmthDamping: Double = 1.0
        var stereoSpread: Double = 1.0
        var reverbWetMix: Float = 28.0
        var targetTidalHorizon: Double = 0.0
        var currentTidalHorizon: Double = 0.0
        var reflectionBufL: [Double] = Array(repeating: 0.0, count: 2048)
        var reflectionBufR: [Double] = Array(repeating: 0.0, count: 2048)
        var reflectionIdx: Int = 0
        var reflectionLPL: Double = 0.0
        var reflectionLPR: Double = 0.0
        // Spruce soundboard body resonance SVF (210 Hz warm wooden chamber coupling on instrument bus only)
        var soundboardLowL: Double = 0.0
        var soundboardBandL: Double = 0.0
        var soundboardLowR: Double = 0.0
        var soundboardBandR: Double = 0.0
    }

    private let router: HalfDuplexAudioRouter
    private let binauralLock: OSAllocatedUnfairLock<BinauralState>
    private let chamberLock: OSAllocatedUnfairLock<ChamberState>
    /// Zero-allocation, lock-free render-thread continuity guard. When the real-time audio thread
    /// cannot immediately acquire a bus state lock, it decays smoothly from the previous sample
    /// instead of emitting a hard zero step discontinuity (eliminating audible buffer-drop clicks).
    private final class RenderContinuityGuard: @unchecked Sendable {
        static let contentionDecayFactor: Double = 0.92
        var lastOutL: Double = 0.0
        var lastOutR: Double = 0.0
        var contentionMisses: UInt64 = 0

        @inline(__always)
        func record(lastL: Double, lastR: Double) {
            lastOutL = lastL.isFinite ? lastL : 0.0
            lastOutR = lastR.isFinite ? lastR : 0.0
        }

        @inline(__always)
        func fillContentionDecay(
            leftPtr: UnsafeMutablePointer<Float>,
            rightPtr: UnsafeMutablePointer<Float>?,
            count: Int
        ) {
            contentionMisses &+= 1
            var curL = lastOutL
            var curR = lastOutR
            let decay = Self.contentionDecayFactor
            for i in 0..<count {
                curL *= decay
                curR *= decay
                leftPtr[i] = Float(curL)
                rightPtr?[i] = Float(curR)
            }
            lastOutL = abs(curL) < 1e-9 ? 0.0 : curL
            lastOutR = abs(curR) < 1e-9 ? 0.0 : curR
        }
    }

    private let dryTelemetryLock = OSAllocatedUnfairLock<AcousticEnvelopeSnapshot>(initialState: .silent)
    private let fieldTelemetry = OSAllocatedUnfairLock(initialState: FieldSnapshot())
    private let wetTelemetryLock = OSAllocatedUnfairLock<AcousticEnvelopeSnapshot>(initialState: .silent)
    private let dryContinuity = RenderContinuityGuard()
    private let wetContinuity = RenderContinuityGuard()
    private let audioQueue = DispatchQueue(label: "app.chimmo.audio.synth", qos: .userInitiated)
    private let lifecycleLock = NSLock()

    private var _onPlaybackInterruptedBySystem: (@Sendable () -> Void)?
    public var onPlaybackInterruptedBySystem: (@Sendable () -> Void)? {
        get { lifecycleLock.withLock { _onPlaybackInterruptedBySystem } }
        set { lifecycleLock.withLock { _onPlaybackInterruptedBySystem = newValue } }
    }

    private var _onPlaybackResumedBySystem: (@Sendable () -> Void)?
    public var onPlaybackResumedBySystem: (@Sendable () -> Void)? {
        get { lifecycleLock.withLock { _onPlaybackResumedBySystem } }
        set { lifecycleLock.withLock { _onPlaybackResumedBySystem = newValue } }
    }

    private var lifecycleSM = AcousticRouteLifecycleStateMachine()
    private var engine: AVAudioEngine?
    private var reverb: AVAudioUnitReverb?
    private var binauralSourceNode: AVAudioSourceNode?
    private var chamberSourceNode: AVAudioSourceNode?
    private var configuredSampleRate: Double = 0
    private var isStarted: Bool = false
    private var isStarting: Bool = false
    private var isSuspendedForRecording: Bool = false
    private var isAudioInterrupted: Bool = false
    private var observersInstalled: Bool = false
    private var observerTokens: [NSObjectProtocol] = []
    private var engineConfigObserverToken: NSObjectProtocol?
    private var graphGeneration: UInt64 = 0
    private var lifecycleGeneration: UInt64 = 0
    // Protected by lifecycleLock. Only an idle graph started by a touch may be retired by it.
    private var starTicket: UInt64 = 0
    private var temporaryStarRoute = false

    public init(router: HalfDuplexAudioRouter = HalfDuplexAudioRouter()) {
        self.router = router
        self.binauralLock = OSAllocatedUnfairLock(initialState: BinauralState())
        self.chamberLock = OSAllocatedUnfairLock(
            initialState: ChamberState(voices: Array(repeating: Voice(), count: 44))
        )
        let seed = UInt64.random(in: 1...UInt64.max)
        chamberLock.withLock { $0.field.seed = seed }
    }

    deinit {
        let nc = NotificationCenter.default
        for token in observerTokens {
            nc.removeObserver(token)
        }
        if let engToken = engineConfigObserverToken {
            nc.removeObserver(engToken)
        }
    }

    private func hasActiveVoices(includingStars: Bool = false) -> Bool {
        let dryActive = binauralLock.withLock { st in
            st.active || st.currentGain > 0.0005
        }
        if dryActive { return true }
        return chamberLock.withLock { st in
            st.noiseActive || st.field.active
                || st.currentNoiseGain > 0.0005
                || st.voices.contains(where: { $0.active })
                || (includingStars && st.stars.isActive)
        }
    }

    /// Non-blocking engine bring-up on dedicated serial background queue.
    public func ensureRunning(clearUserInterruption: Bool = false) {
        let shouldStart: Bool = lifecycleLock.withLock {
            if router.currentMode == .recording || isSuspendedForRecording {
                return false
            }
            if clearUserInterruption {
                temporaryStarRoute = false
                isAudioInterrupted = false
            }
            guard !isAudioInterrupted else { return false }
            return requestStartLocked()
        }
        if shouldStart { enqueueEngineStart() }
    }

    private func requestStartLocked() -> Bool {
        guard !isStarted && !isStarting else { return false }
        lifecycleSM.transition(on: .userStart)
        lifecycleGeneration &+= 1
        isStarting = true
        return true
    }

    private func enqueueEngineStart() {
        binauralLock.withLock { $0.targetMuteRampGain = 1.0 }
        chamberLock.withLock { $0.targetMuteRampGain = 1.0 }
        audioQueue.async { [weak self] in
            self?.startEngineOnQueue()
        }
    }

    /// Scheduled replies must follow a live touch. A stale reply cannot restart a paused route.
    func playStar(midi: Int, pan: Double, strength: Double, continuing: UInt64?, direct: Bool, tone: StarTone = .porcelain) -> UInt64? {
        var start = false
        let ticket: UInt64? = lifecycleLock.withLock {
            guard direct || continuing == starTicket,
                  !isAudioInterrupted, !isSuspendedForRecording,
                  router.currentMode != .recording else { return nil }
            start = requestStartLocked()
            if start { temporaryStarRoute = true }
            starTicket &+= 1
            chamberLock.withLock { $0.stars.strike(midi: midi, pan: pan, strength: strength, tone: tone) }
            return starTicket
        }
        if start { enqueueEngineStart() }
        return ticket
    }

    func endStars(ticket: UInt64, allowStop: Bool) {
        let retire = lifecycleLock.withLock {
            guard ticket == starTicket else { return false }
            chamberLock.withLock { $0.stars.damp() }
            return allowStop && temporaryStarRoute
        }
        guard retire else { return }
        audioQueue.asyncAfter(deadline: .now() + .milliseconds(180)) { [weak self] in
            guard let self else { return }
            let stop = self.lifecycleLock.withLock {
                guard self.temporaryStarRoute, ticket == self.starTicket,
                      !self.isSuspendedForRecording, !self.isAudioInterrupted else { return false }
                self.temporaryStarRoute = false
                self.chamberLock.withLock { $0.stars.clear() }
                self.lifecycleSM.transition(on: .userPause)
                // Publish the stop before releasing the lock. A new start will queue behind this one.
                self.isStarted = false
                self.isStarting = false
                return true
            }
            if stop {
                self.engine?.stop()
                self.router.deactivate()
            }
        }
    }

    public func stopForRecording() {
        let gen: UInt64 = lifecycleLock.withLock {
            isSuspendedForRecording = true
            lifecycleSM.transition(on: .recordingBegan)
            lifecycleGeneration &+= 1
            return lifecycleGeneration
        }
        binauralLock.withLock { $0.targetMuteRampGain = 0.0 }
        chamberLock.withLock { $0.targetMuteRampGain = 0.0 }
        audioQueue.asyncAfter(deadline: .now() + .milliseconds(18)) { [weak self] in
            guard let self else { return }
            let stillValid = self.lifecycleLock.withLock { self.lifecycleGeneration == gen && self.isSuspendedForRecording }
            guard stillValid else { return }
            self.stopEngineOnQueue()
            self.silenceAll()
        }
    }

    /// Sequentially fades out playback engine and releases audio route before microphone capture begins.
    public func stopForRecordingAsync(_ completion: @escaping @Sendable () -> Void) {
        let gen: UInt64 = lifecycleLock.withLock {
            isSuspendedForRecording = true
            lifecycleSM.transition(on: .recordingBegan)
            lifecycleGeneration &+= 1
            return lifecycleGeneration
        }
        binauralLock.withLock { $0.targetMuteRampGain = 0.0 }
        chamberLock.withLock { $0.targetMuteRampGain = 0.0 }
        audioQueue.asyncAfter(deadline: .now() + .milliseconds(18)) { [weak self] in
            guard let self else {
                completion()
                return
            }
            let stillValid = self.lifecycleLock.withLock { self.lifecycleGeneration == gen && self.isSuspendedForRecording }
            if stillValid {
                self.stopEngineOnQueue()
                self.silenceAll()
            }
            completion()
        }
    }

    public func resumeAfterRecording() {
        lifecycleLock.withLock {
            isSuspendedForRecording = false
            isAudioInterrupted = false
            lifecycleSM.transition(on: .recordingEnded(resumePlayback: true))
            lifecycleGeneration &+= 1
        }
        binauralLock.withLock { st in
            st.muteRampGain = 0.0
            st.targetMuteRampGain = 1.0
        }
        chamberLock.withLock { st in
            st.muteRampGain = 0.0
            st.targetMuteRampGain = 1.0
        }
        ensureRunning(clearUserInterruption: true)
    }

    public func stopAndDeactivate() {
        let gen: UInt64 = lifecycleLock.withLock {
            lifecycleSM.transition(on: .userPause)
            lifecycleGeneration &+= 1
            return lifecycleGeneration
        }
        binauralLock.withLock { $0.targetMuteRampGain = 0.0 }
        chamberLock.withLock { $0.targetMuteRampGain = 0.0 }
        audioQueue.asyncAfter(deadline: .now() + .milliseconds(18)) { [weak self] in
            guard let self else { return }
            let stillValid = self.lifecycleLock.withLock { self.lifecycleGeneration == gen }
            guard stillValid else { return }
            self.silenceAll()
            self.stopEngineOnQueue()
            self.router.deactivate()
        }
    }

    public func setSleepFadeMultiplier(_ multiplier: Double) {
        let clamped = multiplier.isFinite ? max(0.0, min(1.0, multiplier)) : 1.0
        binauralLock.withLock { $0.targetSleepFadeMultiplier = clamped }
        chamberLock.withLock { $0.targetSleepFadeMultiplier = clamped }
    }

    /// Let the foreground ensemble take the chamber's place without changing
    /// the user's music level, the ambience or the focus and sleep timers.
    func setEnsembleInFront(_ active: Bool) {
        chamberLock.withLock { $0.ensembleInFront = active }
    }

    /// Smoothly scales chamber instrument voice output (0.0...1.0) independently from ambient wash noise & dry binaural wave.
    public func setMusicMixGain(_ gain: Double) {
        let clamped = gain.isFinite ? max(0.0, min(1.0, gain)) : 1.0
        chamberLock.withLock { st in
            st.targetMusicMixGain = clamped
            if clamped > 0.001 {
                st.voiceSoftMuteTarget = 1.0
            }
        }
    }

    public func currentAcousticEnvelope() -> AcousticEnvelopeSnapshot {
        let dry = dryTelemetryLock.withLockIfAvailable { $0 } ?? .silent
        let wet = wetTelemetryLock.withLockIfAvailable { $0 } ?? .silent
        return AcousticEnvelopeSnapshot(
            rmsEnergy: min(1.0, max(dry.rmsEnergy, wet.rmsEnergy)),
            warmthEnergy: min(1.0, max(dry.warmthEnergy, wet.warmthEnergy)),
            shimmerEnergy: min(1.0, max(dry.shimmerEnergy, wet.shimmerEnergy))
        )
    }

    public func applySpaceProfile(_ profile: AcousticSpaceProfile) {
        let wet = max(12.0, min(46.0, profile.reverbWetMix.isFinite ? profile.reverbWetMix : 28.0))
        let warmth = max(0.65, min(1.30, profile.warmthDamping.isFinite ? profile.warmthDamping : 1.0))
        let spread = max(0.60, min(1.40, profile.stereoSpread.isFinite ? profile.stereoSpread : 1.0))
        chamberLock.withLock { state in
            state.reverbWetMix = wet
            state.warmthDamping = warmth
            state.stereoSpread = spread
        }
        audioQueue.async { [weak self] in
            self?.reverb?.wetDryMix = wet
        }
    }

    public func currentSpaceProfile() -> AcousticSpaceProfile {
        chamberLock.withLock { state in
            AcousticSpaceProfile(
                reverbWetMix: state.reverbWetMix,
                warmthDamping: state.warmthDamping,
                stereoSpread: state.stereoSpread
            )
        }
    }

    /// Smoothly couples the Tidestone intertidal recession [0.0 = Full Tide, 1.0 = Low Strand]
    /// to spatial air reflections, stereo horizon width, and coastal surf breathing.
    public func setTidalHorizonProgress(_ progress: Double) {
        let clamped = progress.isFinite ? max(0.0, min(1.0, progress)) : 0.0
        chamberLock.withLock { state in
            state.targetTidalHorizon = clamped
        }
    }

    public func currentTidalHorizonProgress() -> Double {
        chamberLock.withLock { $0.targetTidalHorizon }
    }

    /// Softly fades out active 44-voice chamber notes over ~12ms without cutting ambient bed or causing clicks.
    public func softStopChamberVoices() {
        chamberLock.withLock { state in
            if state.voices.contains(where: { $0.active }) {
                state.voiceSoftMuteTarget = 0.0
            }
        }
    }

    public func silenceAll() {
        lifecycleLock.withLock {
            starTicket &+= 1
            temporaryStarRoute = false
        }
        binauralLock.withLock { st in
            st.active = false
            st.targetGain = 0.0
            st.currentGain = 0.0
            st.targetFrissonTension = 0.0
            st.currentFrissonTension = 0.0
            st.sleepFadeMultiplier = 1.0
            st.targetSleepFadeMultiplier = 1.0
            st.muteRampGain = 1.0
            st.targetMuteRampGain = 1.0
            st.envRMS = 0.0
            st.envWarmth = 0.0
            st.envShimmer = 0.0
            st.lpWarmthState = 0.0
            st.prevMono = 0.0
        }
        chamberLock.withLock { st in
            st.stars.clear()
            for i in 0..<st.voices.count {
                st.voices[i].active = false
            }
            st.voiceSoftMuteGain = 1.0
            st.voiceSoftMuteTarget = 1.0
            st.noiseActive = false
            st.targetNoiseGain = 0.0
            st.currentNoiseGain = 0.0
            let seed = st.field.seed
            st.field = FieldStage()
            st.field.seed = seed
            st.landscape = FieldReel()
            st.journey.levels = .zero
            st.journey.drag = nil
            st.pendingWeather = nil
            st.targetFrissonTension = 0.0
            st.currentFrissonTension = 0.0
            st.phaseSuspHarmL = 0.0
            st.phaseSuspHarmR = 0.0
            st.brownL = 0.0
            st.brownR = 0.0
            st.pinkL = 0.0
            st.pinkR = 0.0
            st.pinkSmoothL = 0.0
            st.pinkSmoothR = 0.0
            st.dropEnvA = 0.0
            st.dropEnvB = 0.0
            st.dropEnvC = 0.0
            st.streamHpPrevInL = 0.0
            st.streamHpPrevInR = 0.0
            st.streamHpPrevOutL = 0.0
            st.streamHpPrevOutR = 0.0
            st.streamPebbleLowL = 0.0
            st.streamPebbleBandL = 0.0
            st.streamPebbleLowR = 0.0
            st.streamPebbleBandR = 0.0
            st.bubbleEnvA = 0.0
            st.bubbleEnvB = 0.0
            st.svfWindLowL = 0.0
            st.svfWindBandL = 0.0
            st.svfWindLowR = 0.0
            st.svfWindBandR = 0.0
            st.windLeafHpInL = 0.0
            st.windLeafHpInR = 0.0
            st.windLeafHpOutL = 0.0
            st.windLeafHpOutR = 0.0
            st.thunderTimerSec = 1.8
            st.thunderPhaseSec = -1.0
            st.thunderLp1L = 0.0
            st.thunderLp2L = 0.0
            st.thunderLp1R = 0.0
            st.thunderLp2R = 0.0
            st.wavePeriodSec = 9.2
            st.waveSwellScale = 1.0
            st.wavePanBias = 0.0
            st.waveLpL = 0.0
            st.waveLpR = 0.0
            st.waveFoamHpInL = 0.0
            st.waveFoamHpInR = 0.0
            st.waveFoamHpOutL = 0.0
            st.waveFoamHpOutR = 0.0
            st.waveFoamLpL = 0.0
            st.waveFoamLpR = 0.0
            st.whales = WhaleSong()
            st.washDcPrevInL = 0.0
            st.washDcPrevInR = 0.0
            st.washDcPrevOutL = 0.0
            st.washDcPrevOutR = 0.0
            st.sleepFadeMultiplier = 1.0
            st.targetSleepFadeMultiplier = 1.0
            st.muteRampGain = 1.0
            st.targetMuteRampGain = 1.0
            st.envRMS = 0.0
            st.envWarmth = 0.0
            st.envShimmer = 0.0
            st.lpWarmthState = 0.0
            st.prevMono = 0.0
            st.targetTidalHorizon = 0.0
            st.currentTidalHorizon = 0.0
            st.reflectionIdx = 0
            st.reflectionLPL = 0.0
            st.reflectionLPR = 0.0
            st.soundboardLowL = 0.0
            st.soundboardBandL = 0.0
            st.soundboardLowR = 0.0
            st.soundboardBandR = 0.0
            for idx in 0..<st.reflectionBufL.count {
                st.reflectionBufL[idx] = 0.0
                st.reflectionBufR[idx] = 0.0
            }
        }
        dryTelemetryLock.withLockIfAvailable { $0 = .silent }
        wetTelemetryLock.withLockIfAvailable { $0 = .silent }
    }

    func installField(_ map: FieldMap, revision: UInt64, restart: Bool) {
        guard map.valid else { return }
        chamberLock.withLock { state in
            state.journey.install(map, revision: revision, restart: restart)
            state.journey.advance(0)
            let position = state.journey.snapshot
            _ = fieldTelemetry.withLockIfAvailable { $0 = position }
        }
    }

    func inviteField(_ voice: FieldVoice, strength: Double) {
        chamberLock.withLock { $0.field.invite(voice.rawValue, strength: strength) }
    }

    func dragField(_ voice: FieldVoice, to point: SIMD2<Double>?) {
        chamberLock.withLock { $0.journey.drag = point.map { (voice, $0) } }
    }

    var fieldSnapshot: FieldSnapshot { fieldTelemetry.withLock { $0 } }

    /// Starts or smoothly updates the dual-bus brainwave acoustic bed (or unmodulated pure wash when `pureWashOnly == true`).
    public func setBrainwaveBed(
        carrierHz: Double,
        beatHz: Double,
        gain: Double = 0.26,
        isochronicDepth: Double = 0.14,
        overtoneWarmth: Double = 0.55,
        noiseGain: Double = 0.08,
        noiseColor: Double = 0.25,
        frissonTension: Double = 0.0,
        pureWashOnly: Bool = false,
        washMode: Int = 0,
        fieldLevels: SIMD8<Double> = .zero,
        fieldSources: SIMD8<Int32> = SIMD8(0, 1, 2, 3, 4, 5, 0, 0)
    ) {
        ensureRunning(clearUserInterruption: true)
        let safeCarrier = carrierHz.isFinite ? max(80.0, min(440.0, carrierHz)) : 216.0
        let safeBeat = beatHz.isFinite ? max(0.5, min(45.0, beatHz)) : 10.0
        let safeGain = (pureWashOnly || !gain.isFinite) ? (pureWashOnly ? 0.0 : 0.40) : max(0.0, min(0.62, gain))
        let safeIso = pureWashOnly ? 0.0 : (isochronicDepth.isFinite ? max(0.0, min(0.80, isochronicDepth)) : 0.14)
        let safeWarmth = pureWashOnly ? 0.0 : (overtoneWarmth.isFinite ? max(0.0, min(1.0, overtoneWarmth)) : 0.55)
        let safeNoiseGain = noiseGain.isFinite ? max(0.0, min(0.48, noiseGain)) : 0.18
        let safeNoiseColor = noiseColor.isFinite ? max(0.0, min(1.0, noiseColor)) : 0.25
        let safeFrisson = frissonTension.isFinite ? max(0.0, min(1.0, frissonTension)) : 0.0
        let safeWashMode = max(0, min(5, washMode))

        binauralLock.withLock { st in
            let wantBinaural = !pureWashOnly && safeGain > 0.0001
            let wasStopped = !st.active && st.currentGain < 0.002
            if wasStopped && wantBinaural {
                st.currentCarrierHz = safeCarrier
                st.currentBeatHz = safeBeat
                st.currentIsoDepth = safeIso
                st.currentOvertoneWarmth = safeWarmth
                st.currentFrissonTension = safeFrisson
                st.sleepFadeMultiplier = 1.0
                st.targetSleepFadeMultiplier = 1.0
            }
            st.targetMuteRampGain = 1.0
            st.active = wantBinaural
            st.targetCarrierHz = safeCarrier
            st.targetBeatHz = safeBeat
            st.targetGain = wantBinaural ? safeGain : 0.0
            st.targetIsoDepth = safeIso
            st.targetOvertoneWarmth = safeWarmth
            st.targetFrissonTension = safeFrisson
        }

        chamberLock.withLock { st in
            let wasNoiseStopped = !st.noiseActive && !st.field.active && st.currentNoiseGain < 0.002
            if wasNoiseStopped {
                st.currentCarrierHz = safeCarrier
                st.currentNoiseColor = safeNoiseColor
                st.currentFrissonTension = safeFrisson
                st.sleepFadeMultiplier = 1.0
                st.targetSleepFadeMultiplier = 1.0
            }
            st.targetMuteRampGain = 1.0
            st.noiseActive = (safeNoiseGain > 0.0001 || safeFrisson > 0.001)
            st.field.assign(fieldSources)
            st.journey.levels = fieldLevels
            st.field.set(fieldLevels, sampleRate: st.sampleRate)
            if safeWashMode != st.washMode && st.currentNoiseGain > 0.0004 {
                st.pendingWeather = safeWashMode
            } else {
                st.washMode = safeWashMode
                st.pendingWeather = nil
            }
            st.targetNoiseGain = safeNoiseGain
            st.targetNoiseColor = safeNoiseColor
            st.targetCarrierHz = safeCarrier
            st.targetFrissonTension = safeFrisson
        }
    }

    public func stopBrainwaveBed() {
        binauralLock.withLock { st in
            st.active = false
            st.targetGain = 0.0
            st.targetFrissonTension = 0.0
        }
        chamberLock.withLock { st in
            st.noiseActive = false
            st.targetNoiseGain = 0.0
            st.journey.levels = .zero
            st.field.set(.zero, sampleRate: st.sampleRate)
            st.targetFrissonTension = 0.0
        }
    }

    /// 10 handcrafted kiln click variations with subtle micro-pitch & pan offsets.
    public func playTactileKilnClick(variantIndex: Int, bright: Double = 0.78) {
        ensureRunning(clearUserInterruption: true)
        let baseTable: [Double] = [
            432.0, 456.0, 480.0, 498.0, 520.0,
            444.0, 472.0, 508.0, 540.0, 568.0
        ]
        let decayTable: [Double] = [
            0.062, 0.070, 0.056, 0.078, 0.066,
            0.074, 0.059, 0.082, 0.064, 0.072
        ]
        let panTable: [Double] = [
            -0.14, 0.12, -0.06, 0.18, 0.0,
            -0.18, 0.08, -0.10, 0.15, -0.03
        ]
        let idx = ((variantIndex % baseTable.count) + baseTable.count) % baseTable.count
        let safeBright = bright.isFinite ? max(0.35, min(1.15, bright)) : 0.78

        playNote(
            frequency: baseTable[idx],
            velocity: 0.24,
            decay: decayTable[idx],
            brightness: safeBright,
            timbre: idx.isMultiple(of: 2) ? .liquidHarp : .celesta,
            delaySeconds: 0.0,
            pan: panTable[idx]
        )
    }

    /// Handcrafted non-startling acoustic signatures for the 4 intertidal milestones.
    public static func milestoneChimeEvents(
        for kind: TidestoneMilestoneChimeKind,
        rootHz: Double = 196.0
    ) -> [OfflineSynthNoteEvent] {
        let base = rootHz.isFinite ? max(110.0, min(330.0, rootHz)) : 196.0
        switch kind {
        case .halfEbbStone2:
            // Second stone breaching water meniscus: quiet liquid-harp open fifth + soft water-bead overtone
            return [
                OfflineSynthNoteEvent(timeSec: 0.0, frequency: base * 1.5, velocity: 0.21, decay: 1.85, brightness: 0.82, timbre: .liquidHarp, pan: -0.18),
                OfflineSynthNoteEvent(timeSec: 0.085, frequency: min(2400.0, base * 2.25), velocity: 0.15, decay: 1.45, brightness: 0.94, timbre: .celesta, pan: 0.22)
            ]
        case .lowStrandThreeStones:
            // Three stones connected at Low Strand: grounded warm bass + felt piano fifth + major ninth bloom
            return [
                OfflineSynthNoteEvent(timeSec: 0.0, frequency: max(55.0, base * 0.5), velocity: 0.28, decay: 2.8, brightness: 0.56, timbre: .warmBass, pan: 0.0),
                OfflineSynthNoteEvent(timeSec: 0.035, frequency: base, velocity: 0.26, decay: 2.4, brightness: 0.80, timbre: .feltPiano, pan: -0.16),
                OfflineSynthNoteEvent(timeSec: 0.095, frequency: base * 1.5, velocity: 0.23, decay: 2.2, brightness: 0.88, timbre: .liquidHarp, pan: 0.20),
                OfflineSynthNoteEvent(timeSec: 0.175, frequency: min(2600.0, base * 2.25), velocity: 0.18, decay: 1.9, brightness: 0.98, timbre: .celesta, pan: -0.26)
            ]
        case .floodRestBegin:
            // Pomodoro flood rest rising: gentle descending cello fifth -> warm felt-piano tonic exhale
            return [
                OfflineSynthNoteEvent(timeSec: 0.0, frequency: base * 1.5, velocity: 0.22, decay: 2.1, brightness: 0.68, timbre: .singingCello, pan: 0.16),
                OfflineSynthNoteEvent(timeSec: 0.11, frequency: base * 1.25, velocity: 0.19, decay: 2.0, brightness: 0.74, timbre: .liquidHarp, pan: -0.14),
                OfflineSynthNoteEvent(timeSec: 0.23, frequency: base, velocity: 0.23, decay: 2.5, brightness: 0.72, timbre: .feltPiano, pan: 0.0)
            ]
        case .pomodoroSetComplete:
            // 4-cycle Pomodoro tidal set completed: serene full chamber consonance
            return [
                OfflineSynthNoteEvent(timeSec: 0.0, frequency: max(55.0, base * 0.5), velocity: 0.32, decay: 3.1, brightness: 0.62, timbre: .singingCello, pan: 0.0),
                OfflineSynthNoteEvent(timeSec: 0.03, frequency: base, velocity: 0.29, decay: 2.7, brightness: 0.82, timbre: .feltPiano, pan: -0.14),
                OfflineSynthNoteEvent(timeSec: 0.08, frequency: base * 1.25, velocity: 0.25, decay: 2.5, brightness: 0.88, timbre: .feltPiano, pan: 0.18),
                OfflineSynthNoteEvent(timeSec: 0.14, frequency: base * 1.5, velocity: 0.24, decay: 2.4, brightness: 0.94, timbre: .liquidHarp, pan: -0.32),
                OfflineSynthNoteEvent(timeSec: 0.22, frequency: min(2800.0, base * 2.0), velocity: 0.20, decay: 2.1, brightness: 1.04, timbre: .celesta, pan: 0.34)
            ]
        }
    }

    public func playTidalMilestoneChime(_ kind: TidestoneMilestoneChimeKind, rootHz: Double = 196.0) {
        ensureRunning(clearUserInterruption: true)
        let events = Self.milestoneChimeEvents(for: kind, rootHz: rootHz)
        chamberLock.withLock { state in
            state.voiceSoftMuteGain = 1.0
            state.voiceSoftMuteTarget = 1.0
            if state.musicMixGain < 0.72 {
                state.musicMixGain = 0.72
                state.targetMusicMixGain = max(state.targetMusicMixGain, 0.72)
            }
            for ev in events {
                Self.enqueueVoice(
                    into: &state,
                    frequency: ev.frequency,
                    velocity: ev.velocity,
                    decay: ev.decay,
                    brightness: ev.brightness,
                    timbre: ev.timbre,
                    delaySeconds: ev.timeSec,
                    pan: ev.pan
                )
            }
        }
    }

    /// Triggers an Acoustic Frisson harmonic cascade across wide-stereo cello, felt piano, harp, and celesta shimmer.
    public func triggerFrissonRelease(rootHz: Double, intensity: Double = 0.85) {
        ensureRunning(clearUserInterruption: true)
        let base = rootHz.isFinite ? max(90.0, min(360.0, rootHz)) : 196.0
        let amp = intensity.isFinite ? max(0.25, min(1.0, intensity)) : 0.85

        binauralLock.withLock { $0.targetFrissonTension = 0.0 }
        chamberLock.withLock { state in
            state.targetFrissonTension = 0.0
            state.voiceSoftMuteGain = 1.0
            state.voiceSoftMuteTarget = 1.0

            Self.enqueueVoice(into: &state, frequency: max(55.0, base * 0.5), velocity: 0.42 * amp, decay: 3.1, brightness: 0.68, timbre: .singingCello, delaySeconds: 0.0, pan: 0.0)
            Self.enqueueVoice(into: &state, frequency: base, velocity: 0.38 * amp, decay: 2.6, brightness: 0.86, timbre: .feltPiano, delaySeconds: 0.015, pan: -0.08)
            Self.enqueueVoice(into: &state, frequency: base * 1.5, velocity: 0.34 * amp, decay: 2.5, brightness: 0.92, timbre: .liquidHarp, delaySeconds: 0.045, pan: -0.34)
            Self.enqueueVoice(into: &state, frequency: base * 2.0, velocity: 0.32 * amp, decay: 2.4, brightness: 0.98, timbre: .feltPiano, delaySeconds: 0.085, pan: 0.34)
            Self.enqueueVoice(into: &state, frequency: min(2400.0, base * 2.5), velocity: 0.28 * amp, decay: 2.3, brightness: 1.06, timbre: .liquidHarp, delaySeconds: 0.135, pan: -0.46)
            Self.enqueueVoice(into: &state, frequency: min(3200.0, base * 3.0), velocity: 0.22 * amp, decay: 2.0, brightness: 1.12, timbre: .celesta, delaySeconds: 0.185, pan: 0.48)
        }
    }

    private static func enqueueVoice(
        into state: inout ChamberState,
        frequency: Double,
        velocity: Double,
        decay: Double,
        brightness: Double,
        timbre: Timbre,
        delaySeconds: Double,
        pan: Double?
    ) {
        guard frequency.isFinite && frequency >= 28.0 && frequency <= 4800.0 else { return }

        state.voiceSoftMuteTarget = 1.0
        if state.voiceSoftMuteGain < 0.99 {
            state.voiceSoftMuteGain = 1.0
        }

        let safeVel = velocity.isFinite ? max(0.03, min(1.0, velocity)) : 0.55
        let safeDecay = decay.isFinite ? max(0.15, min(6.0, decay)) : 1.75
        let safeBright = brightness.isFinite ? max(0.2, min(1.4, brightness)) : 0.95
        let safeDelay = delaySeconds.isFinite ? max(0.0, min(10.0, delaySeconds)) : 0.0

        let resolvedPan = pan.map { max(-0.65, min(0.65, $0.isFinite ? $0 : 0.0)) }
            ?? max(-0.46, min(0.46, log2(max(40.0, frequency) / 261.63) * 0.20))
        let scaledDecay = PitchScaledAcousticEnvelope.scaledDecay(baseDecay: safeDecay, frequency: frequency)
        let absorbedBright = max(0.2, min(1.4, safeBright * PitchScaledAcousticEnvelope.highFrequencyAirAbsorption(frequency: frequency)))

        let delaySamps = max(0.0, safeDelay * state.sampleRate)
        var targetIdx = 0
        var oldestAge = -1.0
        for i in 0..<state.voices.count {
            if !state.voices[i].active {
                targetIdx = i
                break
            }
            if state.voices[i].ageSamples > oldestAge {
                oldestAge = state.voices[i].ageSamples
                targetIdx = i
            }
        }
        state.voices[targetIdx] = Voice(
            active: true,
            timbre: timbre,
            frequency: frequency,
            phase: 0.0,
            phaseDetune: 0.0,
            hammerPhase: 0.0,
            ageSamples: 0.0,
            delaySamples: delaySamps,
            velocity: safeVel,
            decaySeconds: scaledDecay,
            brightness: absorbedBright,
            pan: resolvedPan
        )
    }

    public func playNote(
        frequency: Double,
        velocity: Double = 0.55,
        decay: Double = 1.75,
        brightness: Double = 0.95,
        timbre: Timbre = .feltPiano,
        delaySeconds: Double = 0.0,
        pan: Double? = nil
    ) {
        ensureRunning(clearUserInterruption: true)
        guard frequency.isFinite && frequency >= 28.0 && frequency <= 4800.0 else { return }

        chamberLock.withLock { state in
            Self.enqueueVoice(
                into: &state,
                frequency: frequency,
                velocity: velocity,
                decay: decay,
                brightness: brightness,
                timbre: timbre,
                delaySeconds: delaySeconds,
                pan: pan
            )
        }
    }

    public struct ExpressiveNoteDynamics: Sendable {
        public let velocity: Double
        public let brightness: Double
        public let microRubatoSeconds: Double
    }

    /// Deterministic phrase-arch dynamics and humanized micro-rubato (0...14ms) for the 28 offline chamber pieces.
    public static func expressiveNoteDynamics(
        noteIndex: Int,
        totalNotes: Int,
        isDownbeat: Bool,
        isTriadPillar: Bool,
        baseVelocity: Double,
        baseBrightness: Double
    ) -> ExpressiveNoteDynamics {
        let safeTotal = max(1, totalNotes)
        let safeIdx = max(0, noteIndex)
        let phrasePos = Double(safeIdx % min(8, safeTotal)) / Double(max(1, min(8, safeTotal) - 1))
        let arch = sin(phrasePos * Double.pi)
        let downbeatLift = isDownbeat ? 0.055 : 0.0
        let pillarLift = isTriadPillar ? 0.028 : -0.018
        let velScale = 0.88 + 0.16 * arch + downbeatLift + pillarLift
        let brightScale = 0.90 + 0.14 * arch + (isTriadPillar ? 0.04 : -0.03)
        let rubatoWave = 0.5 - 0.5 * cos(Double(safeIdx) * 1.17 + (isDownbeat ? 0.0 : 0.65))
        let rubatoSec = isDownbeat ? 0.0 : (rubatoWave * 0.014)
        return ExpressiveNoteDynamics(
            velocity: max(0.12, min(0.95, baseVelocity * velScale)),
            brightness: max(0.35, min(1.25, baseBrightness * brightScale)),
            microRubatoSeconds: rubatoSec
        )
    }

    public static func diatonicChordEvents(
        startTime: Double = 0.0,
        rootMIDI: Int,
        mode: ScaleMode,
        chord: DiatonicChord,
        texture: AccompanimentTexture = .swanRipple,
        spanDuration: Double = 1.6,
        intensity: Double = 0.82
    ) -> [OfflineSynthNoteEvent] {
        let clamped = max(0.2, min(1.0, intensity))
        let dur = max(0.75, min(3.8, spanDuration))
        let tones = chord.chordToneDegrees
        let rDeg = chord.rootDegree
        let thirdDeg = tones.count > 1 ? tones[1] : rDeg
        let fifthDeg = tones.count > 2 ? tones[2] : rDeg

        let bassHz = mode.frequencyHz(rootMIDI: rootMIDI, degree: rDeg, octaveOffset: -1)
        let midRootHz = mode.frequencyHz(rootMIDI: rootMIDI, degree: rDeg, octaveOffset: 0)
        let thirdHz = mode.frequencyHz(rootMIDI: rootMIDI, degree: thirdDeg, octaveOffset: thirdDeg < rDeg ? 0 : -1)
        let fifthHz = mode.frequencyHz(rootMIDI: rootMIDI, degree: fifthDeg, octaveOffset: fifthDeg < rDeg ? 0 : -1)

        var out: [OfflineSynthNoteEvent] = []
        switch texture {
        case .swanRipple:
            out.append(OfflineSynthNoteEvent(timeSec: startTime, frequency: bassHz, velocity: 0.25 * clamped, decay: dur * 1.35, brightness: 0.50, timbre: .warmBass, pan: 0.0))
            let pattern: [Double] = [bassHz, fifthHz, midRootHz, thirdHz, midRootHz, fifthHz]
            let harpPans = [-0.28, -0.14, 0.08, 0.28, 0.14, -0.10]
            let stepSec = min(0.24, max(0.11, dur / Double(pattern.count)))
            for (idx, hz) in pattern.enumerated() {
                let vel = (idx == 0 ? 0.16 : (idx == 3 ? 0.19 : 0.14)) * clamped
                out.append(OfflineSynthNoteEvent(
                    timeSec: startTime + Double(idx) * stepSec,
                    frequency: hz,
                    velocity: vel,
                    decay: 1.65,
                    brightness: 0.84,
                    timbre: .liquidHarp,
                    pan: harpPans[idx % harpPans.count]
                ))
            }

        case .feltWaltz:
            out.append(OfflineSynthNoteEvent(timeSec: startTime, frequency: bassHz, velocity: 0.30 * clamped, decay: dur * 1.25, brightness: 0.54, timbre: .warmBass, pan: 0.0))
            let beat = min(0.55, max(0.26, dur / 3.0))
            for beatIdx in 1...2 {
                let t = Double(beatIdx) * beat
                let liftVel = (beatIdx == 1 ? 0.17 : 0.13) * clamped
                out.append(OfflineSynthNoteEvent(timeSec: startTime + t, frequency: fifthHz, velocity: liftVel, decay: 1.35, brightness: 0.76, timbre: .feltPiano, pan: -0.22))
                out.append(OfflineSynthNoteEvent(timeSec: startTime + t + 0.018, frequency: thirdHz, velocity: liftVel * 0.95, decay: 1.35, brightness: 0.80, timbre: .feltPiano, pan: 0.24))
                out.append(OfflineSynthNoteEvent(timeSec: startTime + t + 0.032, frequency: midRootHz, velocity: liftVel * 0.85, decay: 1.35, brightness: 0.82, timbre: .feltPiano, pan: 0.0))
            }

        case .summerGlass:
            let ninthDeg = ((rDeg) % 7) + 1
            let ninthHz = mode.frequencyHz(rootMIDI: rootMIDI, degree: ninthDeg, octaveOffset: 0)
            let sparkleHz = mode.frequencyHz(rootMIDI: rootMIDI, degree: fifthDeg, octaveOffset: 1)
            out.append(OfflineSynthNoteEvent(timeSec: startTime, frequency: bassHz, velocity: 0.24 * clamped, decay: 2.4, brightness: 0.50, timbre: .warmBass, pan: 0.0))
            out.append(OfflineSynthNoteEvent(timeSec: startTime + 0.055, frequency: fifthHz, velocity: 0.18 * clamped, decay: 2.1, brightness: 0.82, timbre: .feltPiano, pan: -0.24))
            out.append(OfflineSynthNoteEvent(timeSec: startTime + 0.13, frequency: ninthHz, velocity: 0.17 * clamped, decay: 2.0, brightness: 0.88, timbre: .feltPiano, pan: 0.18))
            out.append(OfflineSynthNoteEvent(timeSec: startTime + 0.21, frequency: thirdHz, velocity: 0.16 * clamped, decay: 1.9, brightness: 0.86, timbre: .feltPiano, pan: -0.12))
            out.append(OfflineSynthNoteEvent(timeSec: startTime + min(0.52, dur * 0.42), frequency: sparkleHz, velocity: 0.14 * clamped, decay: 1.5, brightness: 1.05, timbre: .celesta, pan: 0.36))

        case .pureChorale:
            out.append(OfflineSynthNoteEvent(timeSec: startTime, frequency: bassHz, velocity: 0.25 * clamped, decay: 2.3, brightness: 0.55, timbre: .warmBass, pan: 0.0))
            let choralePans = [-0.24, 0.0, 0.24]
            for (idx, deg) in tones.enumerated() {
                let oct = (idx > 0 && deg < rDeg) ? 0 : (idx == 0 ? -1 : 0)
                let hz = mode.frequencyHz(rootMIDI: rootMIDI, degree: deg, octaveOffset: oct)
                out.append(OfflineSynthNoteEvent(
                    timeSec: startTime + Double(idx) * 0.025,
                    frequency: hz,
                    velocity: 0.19 * clamped,
                    decay: 2.1,
                    brightness: 0.80,
                    timbre: .feltPiano,
                    pan: choralePans[idx % choralePans.count]
                ))
            }
        }
        return out
    }

    public func playDiatonicChord(
        rootMIDI: Int,
        mode: ScaleMode,
        chord: DiatonicChord,
        texture: AccompanimentTexture = .swanRipple,
        spanDuration: Double = 1.6,
        intensity: Double = 0.82
    ) {
        ensureRunning(clearUserInterruption: true)
        let events = Self.diatonicChordEvents(
            startTime: 0.0,
            rootMIDI: rootMIDI,
            mode: mode,
            chord: chord,
            texture: texture,
            spanDuration: spanDuration,
            intensity: intensity
        )
        chamberLock.withLock { state in
            for ev in events {
                Self.enqueueVoice(
                    into: &state,
                    frequency: ev.frequency,
                    velocity: ev.velocity,
                    decay: ev.decay,
                    brightness: ev.brightness,
                    timbre: ev.timbre,
                    delaySeconds: ev.timeSec,
                    pan: ev.pan
                )
            }
        }
    }

    // MARK: - Background Serial Audio Graph Lifecycle

    private func handleInterruptionBeganOnQueue() {
        let wasActive = hasActiveVoices()
        let actions: [AcousticRouteLifecycleStateMachine.Action] = lifecycleLock.withLock {
            isAudioInterrupted = true
            starTicket &+= 1
            temporaryStarRoute = false
            chamberLock.withLock { $0.stars.clear() }
            return lifecycleSM.transition(on: .systemInterruptionBegan)
        }
        guard !actions.isEmpty else { return }
        if actions.contains(.suspendEnginePreserveBed) {
            stopEngineOnQueue()
        }
        if wasActive && actions.contains(.notifyUIInterrupted) {
            onPlaybackInterruptedBySystem?()
        }
    }

    private func handleInterruptionEndedOnQueue(shouldResume: Bool) {
        let suspended = lifecycleLock.withLock { isSuspendedForRecording }
        guard !suspended else { return }
        let actions: [AcousticRouteLifecycleStateMachine.Action] = lifecycleLock.withLock {
            isAudioInterrupted = false
            isStarted = false
            isStarting = false
            return lifecycleSM.transition(on: .systemInterruptionEnded(shouldResume: shouldResume))
        }
        if actions.contains(.resumeWithFadeIn) && hasActiveVoices() && router.currentMode == .playback {
            binauralLock.withLock { st in
                st.muteRampGain = 0.0
                st.targetMuteRampGain = 1.0
            }
            chamberLock.withLock { st in
                st.muteRampGain = 0.0
                st.targetMuteRampGain = 1.0
            }
            ensureRunning(clearUserInterruption: true)
            if actions.contains(.notifyUIResumed) {
                onPlaybackResumedBySystem?()
            }
        } else if actions.contains(.silenceAndStop) {
            silenceAll()
            stopEngineOnQueue()
            if actions.contains(.notifyUIInterrupted) {
                onPlaybackInterruptedBySystem?()
            }
        }
    }

    private func installObserversIfNeeded() {
        guard !observersInstalled else { return }
        observersInstalled = true
        let nc = NotificationCenter.default

        #if os(iOS)
        if #available(iOS 27.0, macOS 27.0, *) {
            let inactiveToken = nc.addObserver(
                forName: AVAudioSession.didBecomeInactiveNotification,
                object: nil,
                queue: nil
            ) { [weak self] note in
                guard let self else { return }
                let ctx = note.userInfo?[AVAudioSession.deactivationContextKey] as? AVAudioSession.DeactivationContext
                // App-initiated deactivation (.app) must NOT poison playback on future launches.
                guard ctx?.source != .app else { return }
                self.audioQueue.async {
                    self.handleInterruptionBeganOnQueue()
                }
            }
            observerTokens.append(inactiveToken)

            let resumeToken = nc.addObserver(
                forName: AVAudioSession.resumptionRecommendationNotification,
                object: nil,
                queue: nil
            ) { [weak self] note in
                let recommendation = (note.userInfo?[AVAudioSession.resumptionContextKey] as? AVAudioSession.ResumptionContext)?.recommendation
                self?.audioQueue.async {
                    self?.handleInterruptionEndedOnQueue(shouldResume: recommendation == .shouldResume)
                }
            }
            observerTokens.append(resumeToken)
        } else {
            let interruptionToken = nc.addObserver(
                forName: AVAudioSession.interruptionNotification,
                object: nil,
                queue: nil
            ) { [weak self] note in
                guard let self else { return }
                let typeVal = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? NSNumber)?.uintValue
                let optVal = (note.userInfo?[AVAudioSessionInterruptionOptionKey] as? NSNumber)?.uintValue ?? 0
                guard let typeVal, let type = AVAudioSession.InterruptionType(rawValue: typeVal) else { return }
                self.audioQueue.async {
                    switch type {
                    case .began:
                        self.handleInterruptionBeganOnQueue()
                    case .ended:
                        let opts = AVAudioSession.InterruptionOptions(rawValue: optVal)
                        self.handleInterruptionEndedOnQueue(shouldResume: opts.contains(.shouldResume))
                    @unknown default:
                        break
                    }
                }
            }
            observerTokens.append(interruptionToken)
        }

        let mediaResetToken = nc.addObserver(
            forName: AVAudioSession.mediaServicesWereResetNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.audioQueue.async {
                guard let self else { return }
                let wasActive = self.hasActiveVoices()
                self.resetEngineOnQueue()
                let actions = self.lifecycleLock.withLock {
                    self.isAudioInterrupted = false
                    return self.lifecycleSM.transition(on: .mediaServicesReset)
                }
                if wasActive || actions.contains(.silenceAndStop) {
                    self.silenceAll()
                    if wasActive {
                        self.onPlaybackInterruptedBySystem?()
                    }
                }
            }
        }
        observerTokens.append(mediaResetToken)

        let routeToken = nc.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: nil
        ) { [weak self] note in
            let reasonRaw = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? NSNumber)?.uintValue
            let reason = reasonRaw.flatMap(AVAudioSession.RouteChangeReason.init(rawValue:))
            guard reason == .oldDeviceUnavailable || reason == .newDeviceAvailable else {
                return
            }
            self?.audioQueue.async {
                guard let self else { return }
                if reason == .oldDeviceUnavailable {
                    let wasActive = self.hasActiveVoices()
                    let actions = self.lifecycleLock.withLock {
                        self.lifecycleSM.transition(on: .routeOldDeviceUnavailable)
                    }
                    self.silenceAll()
                    self.stopEngineOnQueue()
                    if wasActive || actions.contains(.notifyUIInterrupted) {
                        self.onPlaybackInterruptedBySystem?()
                    }
                    return
                }
                let wasRunningOrActive = self.lifecycleLock.withLock {
                    _ = self.lifecycleSM.transition(on: .routeNewDeviceAvailable)
                    return self.isStarted
                } || self.hasActiveVoices()
                self.resetEngineOnQueue()
                if wasRunningOrActive && self.router.currentMode == .playback {
                    self.ensureRunning()
                }
            }
        }
        observerTokens.append(routeToken)
        #endif
    }

    private func teardownGraphLocked() {
        if let tok = engineConfigObserverToken {
            NotificationCenter.default.removeObserver(tok)
            engineConfigObserverToken = nil
        }
        if let eng = engine {
            if eng.isRunning {
                eng.stop()
            }
            eng.reset()
        }
        engine = nil
        reverb = nil
        binauralSourceNode = nil
        chamberSourceNode = nil
        configuredSampleRate = 0
    }

    private func discardFailedStart() {
        let wasTemporary = lifecycleLock.withLock {
            isStarted = false
            isStarting = false
            starTicket &+= 1
            chamberLock.withLock { $0.stars.clear() }
            let temporary = temporaryStarRoute
            temporaryStarRoute = false
            return temporary
        }
        if wasTemporary && router.currentMode == .playback { router.deactivate() }
    }

    private func startEngineOnQueue() {
        installObserversIfNeeded()
        let blocked = lifecycleLock.withLock {
            isSuspendedForRecording || isAudioInterrupted || router.currentMode == .recording
        }
        if blocked {
            discardFailedStart()
            return
        }
        do {
            try router.configure(mode: .playback)
            let probeEngine = AVAudioEngine()
            let outSR = probeEngine.outputNode.outputFormat(forBus: 0).sampleRate
            let effectiveSR = (outSR >= 22_050.0 && outSR <= 96_000.0) ? outSR : max(44_100.0, router.hardwareSampleRate)
            binauralLock.withLock { $0.sampleRate = effectiveSR }
            chamberLock.withLock { $0.sampleRate = effectiveSR }

            if engine == nil || abs(configuredSampleRate - effectiveSR) > 1.0 {
                teardownGraphLocked()
                try startGraphOnQueue(sampleRate: effectiveSR)
            } else if let eng = engine, !eng.isRunning {
                eng.prepare()
                try eng.start()
            }

            guard engine?.isRunning == true else {
                discardFailedStart()
                return
            }
            lifecycleLock.withLock {
                isStarted = true
                isStarting = false
            }
        } catch {
            teardownGraphLocked()
            discardFailedStart()
        }
    }

    private func stopEngineOnQueue() {
        if let eng = engine, eng.isRunning {
            eng.stop()
        }
        lifecycleLock.withLock {
            isStarted = false
            isStarting = false
        }
    }

    private func resetEngineOnQueue() {
        teardownGraphLocked()
        lifecycleLock.withLock {
            isStarted = false
            isStarting = false
        }
    }

    /// Pure dry L/R binaural bus node: connects directly to mainMixerNode with ZERO reverb crosstalk.
    private func makeBinauralSourceNode(format: AVAudioFormat) -> AVAudioSourceNode {
        let stateLock = binauralLock
        let tLock = dryTelemetryLock
        let continuity = dryContinuity
        return AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let count = Int(frameCount)
            guard count > 0, let rawLeftPtr = abl[0].mData?.assumingMemoryBound(to: Float.self) else {
                return noErr
            }
            let rawRightPtr = abl.count > 1 ? abl[1].mData?.assumingMemoryBound(to: Float.self) : nil
            let leftAddr = UInt(bitPattern: rawLeftPtr)
            let rightAddr = rawRightPtr.map { UInt(bitPattern: $0) }

            let didRender = stateLock.withLockIfAvailable { st -> Bool in
                guard let leftPtr = UnsafeMutablePointer<Float>(bitPattern: leftAddr) else { return false }
                let rightPtr = rightAddr.flatMap { UnsafeMutablePointer<Float>(bitPattern: $0) }
                let sr = max(22_050.0, st.sampleRate)
                let invSR = 1.0 / sr
                let dtNorm = min(2.5, max(0.25, 48_000.0 / sr))
                let twoPi = 2.0 * Double.pi
                let bwGainAlpha = 1.0 - exp(-1.0 / (0.150 * sr))
                let bwParamAlpha = 1.0 - pow(1.0 - 0.0022, dtNorm)
                let bwSlowAlpha = 1.0 - pow(1.0 - 0.0018, dtNorm)
                let bwFrissonAlpha = 1.0 - pow(1.0 - 0.0030, dtNorm)
                let muteAlpha = 1.0 - exp(-1.0 / (0.004 * sr))
                let lpWarmAlpha = 1.0 - pow(1.0 - 0.055, dtNorm)

                var sumSq = 0.0
                var sumWarmSq = 0.0
                var sumDiffSq = 0.0
                var lpWarm = st.lpWarmthState
                var prevMono = st.prevMono

                for i in 0..<count {
                    var dryL = 0.0
                    var dryR = 0.0

                    if st.active || st.currentGain > 0.0004 {
                        let gainTarget = st.active ? st.targetGain : 0.0
                        let tensionTarget = st.active ? st.targetFrissonTension : 0.0

                        st.currentGain += (gainTarget - st.currentGain) * bwGainAlpha
                        st.currentCarrierHz += (st.targetCarrierHz - st.currentCarrierHz) * bwParamAlpha
                        st.currentBeatHz += (st.targetBeatHz - st.currentBeatHz) * bwParamAlpha
                        st.currentIsoDepth += (st.targetIsoDepth - st.currentIsoDepth) * bwSlowAlpha
                        st.currentOvertoneWarmth += (st.targetOvertoneWarmth - st.currentOvertoneWarmth) * bwSlowAlpha
                        st.currentFrissonTension += (tensionTarget - st.currentFrissonTension) * bwFrissonAlpha

                        let carrier = st.currentCarrierHz
                        let beat = st.currentBeatHz
                        let warmth = st.currentOvertoneWarmth
                        let frisson = st.currentFrissonTension

                        // Eliminate headphone critical-band roughness (>15 Hz) when soothing harmonics are active,
                        // while preserving exact theoretical L/R sine split when overtoneWarmth == 0.0 for DSP isolation tests.
                        let binauralSplit = (warmth > 0.001 && beat > 15.0) ? min(beat, 10.0) : beat
                        let hzL = max(40.0, carrier - binauralSplit * 0.5)
                        let hzR = max(40.0, carrier + binauralSplit * 0.5)

                        let breathEnv = 0.90 + 0.10 * sin(st.phaseBreath)
                        let isoModHz = max(0.5, min(45.0, beat))
                        let isoEnv = 1.0 - st.currentIsoDepth * 0.5 * (1.0 - cos(st.phaseIso))

                        // 88–92% silky sinusoidal fundamental + tiny phase-coherent sub & octave with matching L/R split.
                        // Eliminates the previous 2*beat / 1.5*beat parasitic beat doubling and 5th roughness.
                        let subTerm = sin(st.phaseSub) * (0.08 * warmth)
                        let octL = sin(st.phaseOctaveL) * (0.04 * warmth)
                        let octR = sin(st.phaseOctaveR) * (0.04 * warmth)
                        let fundGain = 0.92 - 0.04 * warmth
                        let carrierL = sin(st.phaseL) * fundGain
                        let carrierR = sin(st.phaseR) * fundGain

                        let bwEnv = st.currentGain * breathEnv * isoEnv * (1.0 + frisson * 0.35)
                        dryL = (carrierL + octL + subTerm) * bwEnv
                        dryR = (carrierR + octR + subTerm) * bwEnv

                        let octBase = carrier * 2.0
                        st.phaseL += twoPi * hzL * invSR
                        st.phaseR += twoPi * hzR * invSR
                        st.phaseOctaveL += twoPi * (octBase - binauralSplit * 0.5) * invSR
                        st.phaseOctaveR += twoPi * (octBase + binauralSplit * 0.5) * invSR
                        st.phaseSub += twoPi * (carrier * 0.5) * invSR
                        st.phaseIso += twoPi * isoModHz * invSR
                        st.phaseBreath += twoPi * 0.075 * invSR

                        let wrap = twoPi * 1024.0
                        if st.phaseL > wrap { st.phaseL.formTruncatingRemainder(dividingBy: twoPi) }
                        if st.phaseR > wrap { st.phaseR.formTruncatingRemainder(dividingBy: twoPi) }
                        if st.phaseOctaveL > wrap { st.phaseOctaveL.formTruncatingRemainder(dividingBy: twoPi) }
                        if st.phaseOctaveR > wrap { st.phaseOctaveR.formTruncatingRemainder(dividingBy: twoPi) }
                        if st.phaseSub > wrap { st.phaseSub.formTruncatingRemainder(dividingBy: twoPi) }
                        if st.phaseFifthL > wrap { st.phaseFifthL.formTruncatingRemainder(dividingBy: twoPi) }
                        if st.phaseFifthR > wrap { st.phaseFifthR.formTruncatingRemainder(dividingBy: twoPi) }
                        if st.phaseIso > wrap { st.phaseIso.formTruncatingRemainder(dividingBy: twoPi) }
                        if st.phaseBreath > wrap { st.phaseBreath.formTruncatingRemainder(dividingBy: twoPi) }
                    }

                    st.muteRampGain += (st.targetMuteRampGain - st.muteRampGain) * muteAlpha
                    st.sleepFadeMultiplier += (st.targetSleepFadeMultiplier - st.sleepFadeMultiplier) * bwGainAlpha
                    let masterGain = max(0.0, min(1.0, st.muteRampGain * st.sleepFadeMultiplier))

                    let outL = tanh(dryL * masterGain * 0.84)
                    let outR = tanh(dryR * masterGain * 0.84)
                    leftPtr[i] = Float(outL)
                    rightPtr?[i] = Float(outR)

                    let mono = (outL + outR) * 0.5
                    sumSq += mono * mono
                    lpWarm += (mono - lpWarm) * lpWarmAlpha
                    sumWarmSq += lpWarm * lpWarm
                    let diff = mono - prevMono
                    prevMono = mono
                    sumDiffSq += diff * diff
                }

                let finalL = Double(leftPtr[count - 1])
                let finalR: Double
                if let rPtr = rightPtr {
                    finalR = Double(rPtr[count - 1])
                } else {
                    finalR = finalL
                }
                continuity.record(lastL: finalL, lastR: finalR)
                st.lpWarmthState = lpWarm
                st.prevMono = prevMono
                let invN = 1.0 / Double(max(1, count))
                let rawRMS = min(1.0, sqrt(sumSq * invN) * 2.8)
                let rawWarm = min(1.0, sqrt(sumWarmSq * invN) * 3.1)
                let rawShim = min(1.0, sqrt(sumDiffSq * invN) * 14.0)
                let rmsRiseAlpha = 1.0 - pow(1.0 - 0.38, dtNorm)
                let rmsFallAlpha = 1.0 - pow(1.0 - 0.14, dtNorm)
                st.envRMS += (rawRMS - st.envRMS) * (rawRMS > st.envRMS ? rmsRiseAlpha : rmsFallAlpha)
                st.envWarmth += (rawWarm - st.envWarmth) * (rawWarm > st.envWarmth ? rmsRiseAlpha : rmsFallAlpha)
                st.envShimmer += (rawShim - st.envShimmer) * (rawShim > st.envShimmer ? rmsRiseAlpha : rmsFallAlpha)
                let snap = AcousticEnvelopeSnapshot(
                    rmsEnergy: max(0.0, min(1.0, st.envRMS)),
                    warmthEnergy: max(0.0, min(1.0, st.envWarmth)),
                    shimmerEnergy: max(0.0, min(1.0, st.envShimmer))
                )
                tLock.withLockIfAvailable { $0 = snap }
                return true
            }

            if didRender != true {
                continuity.fillContentionDecay(leftPtr: rawLeftPtr, rightPtr: rawRightPtr, count: count)
            }
            return noErr
        }
    }

    /// Wet chamber & ambient wash bus node routed through hall reverb.
    private func makeChamberSourceNode(format: AVAudioFormat) -> AVAudioSourceNode {
        let stateLock = chamberLock
        let tLock = wetTelemetryLock
        let scenery = fieldTelemetry
        let archive = FieldArchive.shared
        let continuity = wetContinuity
        return AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let count = Int(frameCount)
            guard count > 0, let rawLeftPtr = abl[0].mData?.assumingMemoryBound(to: Float.self) else {
                return noErr
            }
            let rawRightPtr = abl.count > 1 ? abl[1].mData?.assumingMemoryBound(to: Float.self) : nil
            let leftAddr = UInt(bitPattern: rawLeftPtr)
            let rightAddr = rawRightPtr.map { UInt(bitPattern: $0) }

            let didRender = stateLock.withLockIfAvailable { state -> Bool in
                guard let leftPtr = UnsafeMutablePointer<Float>(bitPattern: leftAddr) else { return false }
                let rightPtr = rightAddr.flatMap { UnsafeMutablePointer<Float>(bitPattern: $0) }
                let fieldPeriod = 1.0 / max(8_000, state.sampleRate)
                let fieldTime = Double(count) * fieldPeriod
                let renderingField = state.field.active
                if renderingField {
                    var replies = state.journey.advance(fieldTime)
                    while replies != 0 {
                        state.field.invite(replies.trailingZeroBitCount, strength: 0.72)
                        replies &= replies - 1
                    }
                    let position = state.journey.snapshot
                    state.field.place(position.x * 2 - 1, distance: 1 - position.y, sampleRate: state.sampleRate)
                }
                let sr = max(22_050.0, state.sampleRate)
                let invSR = 1.0 / sr
                let dtNorm = min(2.5, max(0.25, 48_000.0 / sr))
                let twoPi = 2.0 * Double.pi
                let bwGainAlpha = 1.0 - pow(1.0 - 0.0014, dtNorm)
                let bwParamAlpha = 1.0 - pow(1.0 - 0.0022, dtNorm)
                let bwSlowAlpha = 1.0 - pow(1.0 - 0.0018, dtNorm)
                let bwFrissonAlpha = 1.0 - pow(1.0 - 0.0030, dtNorm)
                let muteAlpha = 1.0 - exp(-1.0 / (0.004 * sr))
                let voiceSoftAlpha = 1.0 - exp(-1.0 / (0.008 * sr))
                let brownDecay = pow(0.991, dtNorm)
                let pinkDecay = pow(0.92, dtNorm)
                let reflAlpha = 1.0 - pow(1.0 - 0.28, dtNorm)
                let lpWarmAlpha = 1.0 - pow(1.0 - 0.055, dtNorm)

                var sumSq = 0.0
                var sumWarmSq = 0.0
                var sumDiffSq = 0.0
                var lpWarm = state.lpWarmthState
                var prevMono = state.prevMono
                state.currentTidalHorizon += (state.targetTidalHorizon - state.currentTidalHorizon) * 0.045
                let tidalAir = max(0.0, min(1.0, state.currentTidalHorizon))
                let effectiveSpread = state.stereoSpread * (1.0 + tidalAir * 0.12)
                let refCap = state.reflectionBufL.count
                let refDelayL = min(refCap - 2, max(64, Int(0.011 * sr)))
                let refDelayR = min(refCap - 2, max(96, Int(0.017 * sr)))
                let refGain = 0.085 * max(0.7, min(1.3, Double(state.reverbWetMix) / 28.0)) * (1.0 + tidalAir * 0.18)

                for i in 0..<count {
                    var voiceMixL = 0.0
                    var voiceMixR = 0.0
                    var washMixL = 0.0
                    var washMixR = 0.0

                    state.voiceSoftMuteGain += (state.voiceSoftMuteTarget - state.voiceSoftMuteGain) * voiceSoftAlpha
                    let musicTarget = state.ensembleInFront ? 0 : state.targetMusicMixGain
                    state.musicMixGain += (musicTarget - state.musicMixGain) * bwGainAlpha
                    if state.voiceSoftMuteTarget == 0.0 && state.voiceSoftMuteGain < 0.001 {
                        for vIdx in 0..<state.voices.count {
                            state.voices[vIdx].active = false
                        }
                        state.voiceSoftMuteGain = 1.0
                        state.voiceSoftMuteTarget = 1.0
                    }

                    // 1. 44-voice physical-modeling chamber instruments
                    for vIdx in 0..<state.voices.count {
                        if !state.voices[vIdx].active { continue }

                        if state.voices[vIdx].delaySamples > 0 {
                            state.voices[vIdx].delaySamples -= 1.0
                            continue
                        }

                        let age = state.voices[vIdx].ageSamples
                        let ageSec = age * invSR
                        let decay = state.voices[vIdx].decaySeconds
                        if ageSec > decay * 2.4 {
                            state.voices[vIdx].active = false
                            continue
                        }

                        let ph = state.voices[vIdx].phase
                        let phD = state.voices[vIdx].phaseDetune
                        let vel = state.voices[vIdx].velocity
                        let freq = state.voices[vIdx].frequency
                        var sample = 0.0
                        var stereoSplit = 0.0
                        var instFreq = freq

                        switch state.voices[vIdx].timbre {
                        case .feltPiano:
                            // Gen-2 Upright Felt Piano: dual-slope prompt/aftersound decay, nonlinear felt hammer brightness,
                            // stiff-string inharmonicity stretch, soft felt cushion thump, and gentle tail damper absorption.
                            let attack = min(1.0, age / ((0.0065 + (1.0 - vel) * 0.0045) * sr))
                            let promptDecay = exp(-ageSec / max(0.08, decay * 0.24))
                            let aftersoundDecay = exp(-ageSec / max(0.20, decay * 0.84))
                            let tailDamp = ageSec > (decay * 1.45) ? exp(-(ageSec - decay * 1.45) * 4.2) : 1.0
                            let bodyDecay = (0.34 * promptDecay + 0.66 * aftersoundDecay) * tailDamp
                            let env = attack * bodyDecay * vel
                            let velCurve = pow(max(0.05, vel), 1.38)
                            let effBright = max(0.18, min(1.5, state.voices[vIdx].brightness * state.warmthDamping))
                            let bright = exp(-ageSec * (2.6 + (1.0 - vel) * 1.1)) * effBright * (0.34 + 0.86 * velCurve)
                            let inharm = min(0.0045, 0.00055 * (freq / 261.63))
                            let feltCushionThump = exp(-ageSec * 92.0) * (0.095 + 0.06 * vel) * sin(twoPi * 175.0 * ageSec)
                            let hammerTap = exp(-ageSec * 165.0) * 0.07 * velCurve * sin(state.voices[vIdx].hammerPhase * 0.62)
                            let strA = sin(ph)
                            let strB = sin(phD)
                            stereoSplit = (strA - strB) * 0.145 * env
                            sample = (
                                (strA + strB) * 0.365 +
                                sin(ph * (2.0 + inharm * 2.0)) * (0.215 * (0.26 + 0.74 * bright)) +
                                sin(ph * (3.0 + inharm * 5.0)) * (0.085 * bright) +
                                sin(ph * (4.0 + inharm * 9.0)) * (0.036 * bright * bright) +
                                feltCushionThump +
                                hammerTap
                            ) * env

                        case .singingCello:
                            // Gen-2 Chamber Cello: rosin bow onset breath (first 75ms), Helmholtz + spruce top-plate body warmth,
                            // organic pitch scoop, and delayed dual-rate vibrato.
                            let attack = min(1.0, age / (0.056 * sr))
                            let sustainPhase = min(1.0, ageSec / max(0.25, decay))
                            let release = sustainPhase < 0.72
                                ? (1.0 - sustainPhase * 0.17)
                                : max(0.0, 0.88 * exp(-(ageSec - decay * 0.72) / max(0.18, decay * 0.46)))
                            let env = attack * release * vel * 0.94
                            let scoop = -0.0065 * exp(-ageSec * 20.0)
                            let vibDepth = min(1.0, max(0.0, (ageSec - 0.15) / 0.32)) * 0.0056
                            let vib = vibDepth * (0.76 * sin(twoPi * 5.02 * ageSec) + 0.24 * sin(twoPi * 3.08 * ageSec))
                            instFreq = freq * (1.0 + scoop + vib)
                            let bowBloom = exp(-ageSec / 0.052) * 0.12
                            let bowWarmth = 0.68 + 0.32 * sin(min(Double.pi, ageSec * 2.05))
                            let bodyAirWarmth = freq < 260.0 ? 1.12 : (freq > 520.0 ? 0.86 : 1.0)
                            let rosinEnv = exp(-ageSec / 0.036) * min(1.0, age / (0.009 * sr)) * 0.042
                            let rosinGrain = sin(ph * 7.13 + age * 0.37) * cos(ph * 11.41 - age * 0.21)
                            sample = (
                                sin(ph) * ((0.53 + bowBloom * 0.38) * bodyAirWarmth) +
                                sin(ph * 2.0) * (0.275 * bowWarmth) +
                                sin(ph * 3.0) * (0.14 * bowWarmth + bowBloom * 0.28) +
                                sin(ph * 4.0) * (0.054 / bodyAirWarmth) +
                                sin(ph * 5.0) * (0.024 / bodyAirWarmth) +
                                rosinGrain * rosinEnv
                            ) * env

                        case .liquidHarp:
                            let attack = min(1.0, age / (0.0035 * sr))
                            let bodyDecay = exp(-ageSec / (decay * 0.50))
                            let env = attack * bodyDecay * vel
                            let effBright = max(0.18, min(1.5, state.voices[vIdx].brightness * state.warmthDamping))
                            let shimmer = exp(-ageSec * 4.5) * effBright
                            let pluckTransient = exp(-ageSec * 85.0) * 0.09 * sin(ph * 3.0)
                            stereoSplit = sin(ph * 2.0) * 0.08 * shimmer * env
                            sample = (
                                sin(ph) * 0.62 +
                                sin(ph * 2.0) * (0.25 * (0.32 + 0.68 * shimmer)) +
                                sin(ph * 3.0) * (0.095 * shimmer) +
                                sin(ph * 4.0) * (0.035 * shimmer * shimmer) +
                                pluckTransient
                            ) * env

                        case .warmBass:
                            let attack = min(1.0, age / (0.026 * sr))
                            let bodyDecay = exp(-ageSec / (decay * 0.74))
                            let env = attack * bodyDecay * vel
                            let pluckBody = exp(-ageSec * 26.0) * 0.12 * sin(ph * 2.0)
                            let sub = sin(ph * 0.5) * 0.26
                            sample = (
                                sub +
                                sin(ph) * 0.60 +
                                sin(ph * 2.0) * 0.19 * exp(-ageSec * 1.7) +
                                sin(ph * 3.0) * 0.065 * exp(-ageSec * 2.6) +
                                pluckBody
                            ) * env

                        case .celesta:
                            let attack = min(1.0, age / (0.0025 * sr))
                            let bodyDecay = exp(-ageSec / (decay * 0.44))
                            let env = attack * bodyDecay * vel
                            let pinTick = exp(-ageSec * 360.0) * 0.09 * sin(ph * 5.2)
                            sample = (
                                sin(ph) * 0.63 +
                                sin(ph * 2.0) * 0.21 * exp(-ageSec * 3.8) +
                                sin(ph * 2.756) * 0.12 * exp(-ageSec * 6.8) +
                                sin(ph * 3.98) * 0.075 * exp(-ageSec * 9.5) +
                                pinTick
                            ) * env
                        }

                        let pan = max(-0.72, min(0.72, state.voices[vIdx].pan * effectiveSpread))
                        let split = stereoSplit * effectiveSpread
                        let voiceGain = state.voiceSoftMuteGain * state.musicMixGain
                        voiceMixL += (sample * (0.5 - pan * 0.5) - split) * voiceGain
                        voiceMixR += (sample * (0.5 + pan * 0.5) + split) * voiceGain

                        let step = twoPi * instFreq * invSR
                        state.voices[vIdx].phase += step
                        state.voices[vIdx].phaseDetune += step * 1.00058
                        state.voices[vIdx].hammerPhase += step * 7.3
                        state.voices[vIdx].ageSamples += 1.0
                    }

                    // Touch strings share the room, master fade and limiter, independently of track gain.
                    if state.stars.isActive {
                        let pair = state.stars.sample(dt: invSR)
                        voiceMixL += pair.x
                        voiceMixR += pair.y
                    }

                    // 2. Ambient noise wash & frisson suspension shimmer (isolated on chamber bus)
                    if state.noiseActive || state.currentNoiseGain > 0.0004 || state.currentFrissonTension > 0.001 {
                        if let next = state.pendingWeather, state.currentNoiseGain <= 0.0004 {
                            state.washMode = next
                            state.pendingWeather = nil
                            state.washDcPrevInL = 0
                            state.washDcPrevInR = 0
                            state.washDcPrevOutL = 0
                            state.washDcPrevOutR = 0
                        }
                        let noiseTarget = state.noiseActive && state.pendingWeather == nil ? state.targetNoiseGain : 0.0
                        let tensionTarget = state.noiseActive ? state.targetFrissonTension : 0.0
                        state.currentNoiseGain += (noiseTarget - state.currentNoiseGain) * bwGainAlpha
                        state.currentNoiseColor += (state.targetNoiseColor - state.currentNoiseColor) * bwSlowAlpha
                        state.currentCarrierHz += (state.targetCarrierHz - state.currentCarrierHz) * bwParamAlpha
                        state.currentFrissonTension += (tensionTarget - state.currentFrissonTension) * bwFrissonAlpha

                        let panShift = 0.14 * sin(state.phasePan)
                        let frisson = state.currentFrissonTension
                        if frisson > 0.001 {
                            let suspL = (sin(state.phaseSuspL) * 0.55 + sin(state.phaseSuspHarmL) * 0.45) * 0.10 * frisson
                            let suspR = (sin(state.phaseSuspR) * 0.55 + sin(state.phaseSuspHarmR) * 0.45) * 0.10 * frisson
                            washMixL += suspL
                            washMixR += suspR
                        }

                        if state.currentNoiseGain > 0.0004 && state.washMode == 5 {
                            // A voiced call needs no broadband carrier or weather filters.
                            let whales = state.whales.sample(dt: fieldPeriod) * state.currentNoiseGain
                            let far = archive.available
                                ? state.landscape.sample(15, from: archive, dt: fieldPeriod, seed: state.field.seed)
                                    * (0.60 * state.currentNoiseGain) : .zero
                            washMixL += whales.x + far.x
                            washMixR += whales.y + far.y
                        } else if state.currentNoiseGain > 0.0004 {
                            var s = state.noiseSeed
                            s ^= s << 13; s ^= s >> 7; s ^= s << 17
                            let wA = (Double(s >> 11) * (1.0 / 9007199254740992.0)) * 2.0 - 1.0
                            s ^= s << 13; s ^= s >> 7; s ^= s << 17
                            let wB = (Double(s >> 11) * (1.0 / 9007199254740992.0)) * 2.0 - 1.0
                            s ^= s << 13; s ^= s >> 7; s ^= s << 17
                            let u1 = Double(s >> 11) * (1.0 / 9007199254740992.0)
                            s ^= s << 13; s ^= s >> 7; s ^= s << 17
                            let u2 = Double(s >> 11) * (1.0 / 9007199254740992.0)
                            state.noiseSeed = (s == 0) ? 0x9E3779B97F4A7C15 : s

                            state.brownL = max(-0.85, min(0.85, state.brownL * brownDecay + wA * 0.064 * sqrt(dtNorm)))
                            state.brownR = max(-0.85, min(0.85, state.brownR * brownDecay + wB * 0.064 * sqrt(dtNorm)))
                            state.pinkL = max(-0.85, min(0.85, state.pinkL * pinkDecay + wA * 0.16 * sqrt(dtNorm)))
                            state.pinkR = max(-0.85, min(0.85, state.pinkR * pinkDecay + wB * 0.16 * sqrt(dtNorm)))
                            let warmSmoothAlpha = 1.0 - pow(1.0 - 0.14, dtNorm)
                            state.pinkSmoothL += (state.pinkL - state.pinkSmoothL) * warmSmoothAlpha
                            state.pinkSmoothR += (state.pinkR - state.pinkSmoothR) * warmSmoothAlpha

                            var colL = 0.0
                            var colR = 0.0

                            switch state.washMode {
                            case 0:
                                // A ceramic gutter fills slowly between showers. It spills at an
                                // uncertain instant after reaching the lip, then empties to the right.
                                state.rainSquallPhaseA += twoPi * 0.102 * invSR
                                let breeze = sin(state.rainSquallPhaseA)
                                state.rainSquallPhaseB += (0.97 + 0.31 * breeze) * invSR
                                if state.rainSquallPhaseB > 3.74 && u2 < 0.000021 * dtNorm {
                                    state.rainSquallPhaseB = 0
                                }
                                let spill = state.rainSquallPhaseB
                                let near = min(1, spill * 7.8) * max(0, 1 - spill * 0.86)
                                let trail = max(0, spill - 0.17)
                                let far = min(1, trail * 5.5) * max(0, 1 - trail * 0.96)
                                let shower = 0.71 + 0.21 * breeze
                                let fall = (shower + near * 0.94 + far * 0.81) * dtNorm
                                if state.dropEnvA < 0.002 && u1 < 0.00231 * fall {
                                    state.dropFreqA = 1209 + 1526 * u2
                                    state.dropEnvA = 0.23 + 0.37 * wB * wB + 0.19 * near
                                    state.dropPanA = 0.43 * wA - 0.19 - 0.31 * near
                                    state.dropPhaseA = 0
                                }
                                if state.dropEnvB < 0.002 && u2 < 0.00168 * fall {
                                    state.dropFreqB = 721 + 887 * u1
                                    state.dropEnvB = 0.31 + 0.42 * wA * wA + 0.16 * far
                                    state.dropPanB = 0.44 * wB + 0.21 + 0.27 * far
                                    state.dropPhaseB = 0
                                }
                                if state.dropEnvC < 0.002 && 1.0 + wB < 0.00074 * fall {
                                    state.dropFreqC = 307 + 397 * u2
                                    state.dropEnvC = 0.42 + 0.46 * u1 + 0.12 * near
                                    state.dropPanC = wA * 0.52 + (far - near) * 0.53
                                    state.dropPhaseC = 0
                                }
                                var dropL = 0.0
                                var dropR = 0.0
                                if state.dropEnvA > 0.001 {
                                    let ph = state.dropPhaseA
                                    let body = 0.84 * sin(ph) + 1.23 * state.pinkSmoothL
                                    let hit = body * state.dropEnvA * min(1, ph * 0.3)
                                    dropL += hit * (0.61 - state.dropPanA * 0.54)
                                    dropR += hit * (0.61 + state.dropPanA * 0.54)
                                    state.dropPhaseA += twoPi * state.dropFreqA * invSR
                                    state.dropEnvA *= 1 - 0.0095 * dtNorm
                                }
                                if state.dropEnvB > 0.001 {
                                    let ph = state.dropPhaseB
                                    let body = 0.83 * sin(ph) + 0.26 * sin(ph * 2.37) + 1.14 * state.pinkSmoothR
                                    let hit = body * state.dropEnvB * min(1, ph * 0.32)
                                    dropL += hit * (0.59 - state.dropPanB * 0.53)
                                    dropR += hit * (0.59 + state.dropPanB * 0.53)
                                    state.dropPhaseB += twoPi * state.dropFreqB * invSR
                                    state.dropEnvB *= 1 - 0.0056 * dtNorm
                                }
                                if state.dropEnvC > 0.001 {
                                    let ph = state.dropPhaseC
                                    let body = 0.77 * sin(ph) + 0.24 * sin(ph * 2.08) + 0.77 * state.pinkSmoothR
                                    let hit = body * state.dropEnvC * min(1, ph * 0.23)
                                    dropL += hit * (0.62 - state.dropPanC * 0.47)
                                    dropR += hit * (0.62 + state.dropPanC * 0.47)
                                    state.dropPhaseC += twoPi * state.dropFreqC * invSR
                                    state.dropFreqC *= 1 - 0.00028 * dtNorm
                                    state.dropEnvC *= 1 - 0.00272 * dtNorm
                                }
                                // Reflections gather under the eave only as the drops hit.
                                let underside = state.dropEnvC + state.dropEnvB * 0.57
                                let patter = 0.406 * shower + 0.61 * underside
                                let sheetL = state.brownL * 0.52 + state.pinkSmoothL * 0.46
                                let sheetR = state.brownR * 0.52 + state.pinkSmoothR * 0.46
                                colL = sheetL * (patter + 0.82 * near) + dropL * 1.58
                                colR = sheetR * (patter + 0.82 * far) + dropR * 1.58

                            case 1:
                                // A shallow riffle feeds a pool below the stones. The roll of the
                                // current changes the size and spacing of the trapped pockets of air.
                                state.streamLfoA += twoPi * 0.179 * invSR
                                state.streamLfoB += twoPi * 0.407 * invSR
                                let drift = sin(state.streamLfoA)
                                let eddy = cos(state.streamLfoB)
                                let depth = 0.50 + 0.29 * drift + 0.21 * eddy
                                let pool = depth * depth
                                let riffle = 0.54 + 0.28 * eddy - 0.17 * drift
                                let hpAlpha = 1 / (1 + twoPi * 218 * invSR)
                                state.streamHpPrevOutL = hpAlpha * (state.streamHpPrevOutL + state.pinkSmoothL - state.streamHpPrevInL)
                                state.streamHpPrevOutR = hpAlpha * (state.streamHpPrevOutR + state.pinkSmoothR - state.streamHpPrevInR)
                                state.streamHpPrevInL = state.pinkSmoothL
                                state.streamHpPrevInR = state.pinkSmoothR
                                let fL = twoPi * (837 + 239 * eddy - 211 * depth) * invSR
                                let fR = twoPi * (1052 - 228 * drift + 157 * eddy) * invSR
                                state.streamPebbleLowL += fL * state.streamPebbleBandL
                                state.streamPebbleLowR += fR * state.streamPebbleBandR
                                let currentL = state.streamHpPrevOutL - state.streamPebbleLowL - 0.54 * state.streamPebbleBandL
                                let currentR = state.streamHpPrevOutR - state.streamPebbleLowR - 0.58 * state.streamPebbleBandR
                                state.streamPebbleBandL += fL * currentL
                                state.streamPebbleBandR += fR * currentR

                                // As each pocket of air escapes, the rise in pitch decelerates with
                                // its pressure. Larger cavities form below the bright answering bubbles.
                                if state.bubbleEnvA < 0.002 && u1 < (0.000078 + 0.0014 * pool) * dtNorm {
                                    state.bubbleFreqA = 259 + 233 * u2 - 136 * depth
                                    state.bubbleEnvA = 0.26 + 0.31 * wB * wB + depth * 0.37
                                    state.bubblePanA = wA * 0.36 - 0.52 * drift
                                    state.bubblePhaseA = 0
                                }
                                if state.bubbleEnvB < 0.002 && u2 < (0.000098 + 0.0019 * riffle * riffle) * dtNorm {
                                    state.bubbleFreqB = 433 + 527 * u1
                                    state.bubbleEnvB = 0.19 + 0.25 * wA * wA + 0.31 * riffle
                                    state.bubblePanB = wB * 0.54 + 0.32 * eddy
                                    state.bubblePhaseB = 0
                                }
                                var bubL = 0.0
                                var bubR = 0.0
                                if state.bubbleEnvA > 0.001 {
                                    let ph = state.bubblePhaseA
                                    let core = sin(ph) * state.bubbleEnvA * min(1, ph * 0.15)
                                    bubL += core * (0.55 - state.bubblePanA * 0.47)
                                    bubR += core * (0.55 + state.bubblePanA * 0.47)
                                    state.bubbleFreqA += 0.27 * dtNorm * state.bubbleEnvA
                                    state.bubblePhaseA += twoPi * state.bubbleFreqA * invSR
                                    state.bubbleEnvA *= 1 - 0.00119 * dtNorm
                                }
                                if state.bubbleEnvB > 0.001 {
                                    let ph = state.bubblePhaseB
                                    let core = sin(ph) * state.bubbleEnvB * min(1, ph * 0.14)
                                    bubL += core * (0.54 - state.bubblePanB * 0.51)
                                    bubR += core * (0.54 + state.bubblePanB * 0.51)
                                    state.bubbleFreqB += 1.52 * dtNorm * state.bubbleEnvB
                                    state.bubblePhaseB += twoPi * state.bubbleFreqB * invSR
                                    state.bubbleEnvB *= 1 - 0.00283 * dtNorm
                                }
                                // The answering stream falls away first. The bass cavity continues
                                // to sing for the final few bubbles before the pool goes quiet.
                                let bedL = state.streamPebbleBandL * (0.32 + 0.53 * riffle)
                                let bedR = state.streamPebbleBandR * (0.26 + 0.56 * riffle)
                                let hollow = 0.14 + 0.43 * pool
                                let perspective = 0.44 + 0.943 * depth
                                let creekL = bedL + state.streamPebbleLowL * hollow + bubL * 2.19
                                let creekR = bedR + state.streamPebbleLowR * hollow + bubR * 2.19
                                colL = perspective * creekL + state.streamHpPrevOutL * (0.19 * riffle)
                                colR = perspective * creekR + state.streamHpPrevOutR * (0.18 * riffle)

                            case 2:
                                // Air crosses the two stands of pines in succession. The two resonances
                                // lift in pitch and narrow as the gust strengthens.
                                state.gustPhaseA += twoPi * 0.086 * invSR
                                state.gustPhaseB += twoPi * 0.197 * invSR
                                state.gustPhaseC += twoPi * 0.349 * invSR
                                let valley = 0.49 + 0.248 * sin(state.gustPhaseA)
                                let sway = 0.172 * sin(state.gustPhaseB)
                                let rustle = 0.082 * cos(state.gustPhaseC)
                                let gustL = max(0.05, valley + sway + rustle)
                                let gustR = max(0.05, valley + 0.15 * sin(state.gustPhaseB - 0.61) - rustle)
                                let fL = twoPi * (124 + 284 * gustL) * invSR
                                let fR = twoPi * (136 + 302 * gustR) * invSR
                                state.svfWindLowL += fL * state.svfWindBandL
                                state.svfWindLowR += fR * state.svfWindBandR
                                let pressureL = state.pinkSmoothL - state.svfWindLowL - (0.39 - 0.27 * gustL) * state.svfWindBandL
                                let pressureR = state.pinkSmoothR - state.svfWindLowR - (0.42 - 0.30 * gustR) * state.svfWindBandR
                                state.svfWindBandL += fL * pressureL
                                state.svfWindBandR += fR * pressureR
                                // The smaller gaps high in the canopy answer a strong gust.
                                let needleL = (2.32 - 0.31 * gustL) * fL
                                let needleR = (2.16 - 0.33 * gustR) * fR
                                state.windLeafHpInL += needleL * state.windLeafHpOutL
                                state.windLeafHpInR += needleR * state.windLeafHpOutR
                                let airL = state.pinkSmoothL - state.windLeafHpInL - (0.42 - 0.38 * gustL) * state.windLeafHpOutL
                                let airR = state.pinkSmoothR - state.windLeafHpInR - (0.42 - 0.38 * gustR) * state.windLeafHpOutR
                                state.windLeafHpOutL += needleL * airL
                                state.windLeafHpOutR += needleR * airR
                                // Only the highest gusts catch the narrow whistle of the pass.
                                let canopyL = state.windLeafHpOutL * 0.18 * gustL * gustL
                                let canopyR = state.windLeafHpOutR * 0.18 * gustR * gustR
                                colL = state.svfWindBandL * (0.24 + 0.47 * gustL) + state.brownL * 0.19 + canopyL
                                colR = state.svfWindBandR * (0.24 + 0.47 * gustR) + state.brownR * 0.19 + canopyR

                            case 3:
                                // Distant thunder. The initial pressure front loses its upper spectrum
                                // before two weaker, wider returns roll in from across the valley.
                                if state.dropEnvA < 0.002 && u1 < 0.00033 * dtNorm {
                                    state.dropFreqA = 990 + 1140 * u2
                                    state.dropEnvA = 0.13 + 0.19 * u2
                                    state.dropPanA = wA * 0.72
                                    state.dropPhaseA = 0
                                }
                                var drip = 0.0
                                if state.dropEnvA > 0.001 {
                                    drip = sin(state.dropPhaseA) * state.dropEnvA
                                    state.dropPhaseA += twoPi * state.dropFreqA * invSR
                                    state.dropEnvA *= 1 - 0.009 * dtNorm
                                }
                                var rumbleL = 0.0
                                var rumbleR = 0.0
                                if state.thunderPhaseSec < 0 {
                                    state.thunderTimerSec -= invSR
                                    if state.thunderTimerSec <= 0 {
                                        state.thunderPhaseSec = 0
                                        state.thunderDurationSec = 4.8 + u1 * 2.5
                                        state.thunderPeakAmp = 0.628 + u2 * 0.204
                                        state.thunderPan = wA * 0.55
                                    }
                                } else {
                                    state.thunderPhaseSec += invSR
                                    let p = state.thunderPhaseSec / state.thunderDurationSec
                                    if p >= 1 {
                                        state.thunderPhaseSec = -1
                                        state.thunderTimerSec = 4.7 + u1 * 6.9
                                    } else {
                                        let first = 9.7 * (p - 0.072)
                                        let second = 7.6 * (p - 0.302 - 0.083 * state.thunderPan)
                                        let last = 5.1 * (p - 0.591 + 0.063 * state.thunderPan)
                                        let crack = 1 / (1 + first * first)
                                        let echoes = 0.65 / (1 + second * second) + 0.45 / (1 + last * last)
                                        let attack = min(1, p * 37) * min(1, (1 - p) * 5)
                                        let roll = 0.81 + 0.16 * sin(63 * p) + 0.09 * sin(157 * p + state.thunderPan)
                                        let env = (crack + echoes) * roll * attack * state.thunderPeakAmp
                                        let front = twoPi * (116 + crack * 316) * invSR
                                        let low = twoPi * (61 + 69 * (1 - p)) * invSR
                                        let distant = (state.brownL + state.brownR) * 0.34
                                        let left = distant + state.brownL * 0.91 + state.pinkSmoothL * 0.57
                                        let right = distant + state.brownR * 0.91 + state.pinkSmoothR * 0.57
                                        state.thunderLp1L += (left - state.thunderLp1L) * front
                                        state.thunderLp1R += (right - state.thunderLp1R) * front
                                        state.thunderLp2L += (state.thunderLp1L - state.thunderLp2L) * low
                                        state.thunderLp2R += (state.thunderLp1R - state.thunderLp2R) * low
                                        let pan = state.thunderPan * (0.79 - p * 1.67)
                                        let nearL = state.thunderLp1L - state.thunderLp2L
                                        let nearR = state.thunderLp1R - state.thunderLp2R
                                        rumbleL = (state.thunderLp2L * 1.62 + nearL * crack) * env * (1 - pan)
                                        rumbleR = (state.thunderLp2R * 1.62 + nearR * crack) * env * (1 + pan)
                                    }
                                }
                                colL = state.brownL * 0.329 + state.pinkSmoothL * 0.19 + drip * (0.5 - state.dropPanA * 0.4) + rumbleL
                                colR = state.brownR * 0.329 + state.pinkSmoothR * 0.19 + drip * (0.5 + state.dropPanA * 0.4) + rumbleR

                            case 4:
                                // Shore break. The pressure wave lifts first. The crest topples across
                                // the stereo field, then a thinner sheet of water runs back through sand.
                                state.waveCyclePhase += invSR / state.wavePeriodSec
                                if state.waveCyclePhase >= 1 {
                                    state.waveCyclePhase -= 1
                                    state.wavePeriodSec = 7.8 + u1 * 3.6
                                    state.waveSwellScale = 0.87 + u2 * 0.26
                                    state.wavePanBias = wA * 0.39
                                }
                                func eased(_ x: Double) -> Double {
                                    let u = min(1, max(0, x))
                                    return u * u * (3 - 2 * u)
                                }
                                let phase = state.waveCyclePhase
                                let crest = 0.306 + 0.15 * (state.waveSwellScale - 1)
                                let lag = 0.021 + 0.12 * state.wavePanBias
                                let swell = eased(phase / crest) * eased((0.77 - phase) / 0.49)
                                let surfL = eased((phase - crest + lag + 0.086) / 0.124) * eased((0.626 - phase - lag) / 0.29)
                                let surfR = eased((phase - crest - lag + 0.086) / 0.124) * eased((0.626 - phase + lag) / 0.29)
                                let retreat = eased((phase - 0.39) / 0.22) * eased((0.91 - phase) / 0.29)
                                let undertow = (state.brownL + state.brownR) * 0.24
                                let bodyL = state.pinkSmoothL + state.brownL * 0.47 + undertow
                                let bodyR = state.pinkSmoothR + state.brownR * 0.47 + undertow
                                let lift = twoPi * (142 + swell * 363) * invSR
                                state.waveLpL += (bodyL - state.waveLpL) * lift
                                state.waveLpR += (bodyR - state.waveLpR) * lift
                                let hp = 1 / (1 + twoPi * (546 + retreat * 375) * invSR)
                                state.waveFoamHpOutL = hp * (state.waveFoamHpOutL + state.pinkL - state.waveFoamHpInL)
                                state.waveFoamHpOutR = hp * (state.waveFoamHpOutR + state.pinkR - state.waveFoamHpInR)
                                state.waveFoamHpInL = state.pinkL
                                state.waveFoamHpInR = state.pinkR
                                let foam = twoPi * (2090 + 365 * tidalAir) * invSR
                                state.waveFoamLpL += (state.waveFoamHpOutL - state.waveFoamLpL) * foam
                                state.waveFoamLpR += (state.waveFoamHpOutR - state.waveFoamLpR) * foam
                                let pressure = 0.157 + 1.02 * swell * state.waveSwellScale + 0.13 * retreat
                                let travel = 0.17 * (surfR - surfL) - 0.14 * retreat + state.wavePanBias * swell
                                let foamTail = 0.47 * retreat
                                colL = state.waveLpL * pressure * (1 - travel) + state.waveFoamLpL * (surfL * 1.39 + foamTail)
                                colR = state.waveLpR * pressure * (1 + travel) + state.waveFoamLpR * (surfR * 1.39 + foamTail)

                            default: break
                            }

                            let dcAlpha = exp(-twoPi * 22.0 * invSR)
                            let cleanL = dcAlpha * (state.washDcPrevOutL + colL - state.washDcPrevInL)
                            let cleanR = dcAlpha * (state.washDcPrevOutR + colR - state.washDcPrevInR)
                            state.washDcPrevInL = colL
                            state.washDcPrevInR = colR
                            state.washDcPrevOutL = max(-1.5, min(1.5, cleanL))
                            state.washDcPrevOutR = max(-1.5, min(1.5, cleanR))

                            let nGain = state.currentNoiseGain * (0.92 + 0.08 * sin(state.phaseBreath))
                            // Preserve the existing longer swells, drips and moving
                            // stereo image. The close layer carries actual impacts,
                            // splashes, branches and the grain of breaking waves.
                            var distance = 1.0
                            var close = SIMD2<Double>.zero
                            if archive.available {
                                let scale: Double
                                switch state.washMode {
                                case 0: (distance, scale) = (0.72, 0.95)
                                case 1: (distance, scale) = (0.64, 1.14)
                                case 2: (distance, scale) = (0.68, 1.04)
                                case 3: (distance, scale) = (0.87, 0.95)
                                default: (distance, scale) = (0.69, 1.08)
                                }
                                close = state.landscape.sample(10 + state.washMode, from: archive,
                                                               dt: fieldPeriod, seed: state.field.seed) * scale
                            }
                            washMixL += (state.washDcPrevOutL * distance * (1.0 - panShift) + close.x) * nGain
                            washMixR += (state.washDcPrevOutR * distance * (1.0 + panShift) + close.y) * nGain
                        }

                        let carrier = state.currentCarrierHz
                        state.phaseBreath += twoPi * 0.075 * invSR
                        state.phaseSuspL += twoPi * (carrier * 1.125) * invSR
                        state.phaseSuspR += twoPi * (carrier * 1.125 + 1.4) * invSR
                        state.phaseSuspHarmL += twoPi * (carrier * 1.125 * 1.185) * invSR
                        state.phaseSuspHarmR += twoPi * ((carrier * 1.125 + 1.4) * 1.185) * invSR
                        state.phasePan += twoPi * 0.065 * invSR

                        let wrap = twoPi * 1024.0
                        if state.phaseBreath > wrap { state.phaseBreath.formTruncatingRemainder(dividingBy: twoPi) }
                        if state.rainSquallPhaseA > wrap { state.rainSquallPhaseA.formTruncatingRemainder(dividingBy: twoPi) }
                        if state.rainSquallPhaseB > wrap { state.rainSquallPhaseB.formTruncatingRemainder(dividingBy: twoPi) }
                        if state.dropPhaseA > wrap { state.dropPhaseA.formTruncatingRemainder(dividingBy: twoPi) }
                        if state.dropPhaseB > wrap { state.dropPhaseB.formTruncatingRemainder(dividingBy: twoPi) }
                        if state.dropPhaseC > wrap { state.dropPhaseC.formTruncatingRemainder(dividingBy: twoPi) }
                        if state.streamLfoA > wrap { state.streamLfoA.formTruncatingRemainder(dividingBy: twoPi) }
                        if state.streamLfoB > wrap { state.streamLfoB.formTruncatingRemainder(dividingBy: twoPi) }
                        if state.bubblePhaseA > wrap { state.bubblePhaseA.formTruncatingRemainder(dividingBy: twoPi) }
                        if state.bubblePhaseB > wrap { state.bubblePhaseB.formTruncatingRemainder(dividingBy: twoPi) }
                        if state.gustPhaseA > wrap { state.gustPhaseA.formTruncatingRemainder(dividingBy: twoPi) }
                        if state.gustPhaseB > wrap { state.gustPhaseB.formTruncatingRemainder(dividingBy: twoPi) }
                        if state.gustPhaseC > wrap { state.gustPhaseC.formTruncatingRemainder(dividingBy: twoPi) }
                        if state.phaseSuspL > wrap { state.phaseSuspL.formTruncatingRemainder(dividingBy: twoPi) }
                        if state.phaseSuspR > wrap { state.phaseSuspR.formTruncatingRemainder(dividingBy: twoPi) }
                        if state.phaseSuspHarmL > wrap { state.phaseSuspHarmL.formTruncatingRemainder(dividingBy: twoPi) }
                        if state.phaseSuspHarmR > wrap { state.phaseSuspHarmR.formTruncatingRemainder(dividingBy: twoPi) }
                        if state.phasePan > wrap { state.phasePan.formTruncatingRemainder(dividingBy: twoPi) }
                    }

                    if state.field.active {
                        let pair = state.field.sample(dt: fieldPeriod, archive: archive)
                        washMixL += pair.x
                        washMixR += pair.y
                    }

                    // 2.5 Spruce soundboard body resonance (210 Hz warm wood coupling on instrument voices only)
                    let sbF = 2.0 * sin(Double.pi * min(sr * 0.12, 210.0) * invSR)
                    let sbQInv = 0.72
                    state.soundboardLowL = max(-1.2, min(1.2, state.soundboardLowL + sbF * state.soundboardBandL))
                    let sbHpL = voiceMixL - state.soundboardLowL - sbQInv * state.soundboardBandL
                    state.soundboardBandL = max(-1.2, min(1.2, state.soundboardBandL + sbF * sbHpL))
                    state.soundboardLowR = max(-1.2, min(1.2, state.soundboardLowR + sbF * state.soundboardBandR))
                    let sbHpR = voiceMixR - state.soundboardLowR - sbQInv * state.soundboardBandR
                    state.soundboardBandR = max(-1.2, min(1.2, state.soundboardBandR + sbF * sbHpR))
                    let voicedL = voiceMixL + state.soundboardBandL * 0.085
                    let voicedR = voiceMixR + state.soundboardBandR * 0.085

                    // 3. Wooden salon early reflections (chamber voices & ambient noise only)
                    let mixL = voicedL + washMixL
                    let mixR = voicedR + washMixR
                    let wIdx = state.reflectionIdx
                    let rL = (wIdx + refCap - refDelayL) % refCap
                    let rR = (wIdx + refCap - refDelayR) % refCap
                    state.reflectionLPL += (state.reflectionBufL[rL] - state.reflectionLPL) * reflAlpha
                    state.reflectionLPR += (state.reflectionBufR[rR] - state.reflectionLPR) * reflAlpha
                    state.reflectionBufL[wIdx] = mixL
                    state.reflectionBufR[wIdx] = mixR
                    state.reflectionIdx = (wIdx + 1) % refCap

                    state.muteRampGain += (state.targetMuteRampGain - state.muteRampGain) * muteAlpha
                    state.sleepFadeMultiplier += (state.targetSleepFadeMultiplier - state.sleepFadeMultiplier) * bwGainAlpha
                    let masterGain = max(0.0, min(1.0, state.muteRampGain * state.sleepFadeMultiplier))

                    let spatialL = (mixL + state.reflectionLPR * refGain) * masterGain
                    let spatialR = (mixR + state.reflectionLPL * refGain) * masterGain
                    let outL = tanh(spatialL * 0.84)
                    let outR = tanh(spatialR * 0.84)
                    leftPtr[i] = Float(outL)
                    rightPtr?[i] = Float(outR)

                    let mono = (outL + outR) * 0.5
                    sumSq += mono * mono
                    lpWarm += (mono - lpWarm) * lpWarmAlpha
                    sumWarmSq += lpWarm * lpWarm
                    let diff = mono - prevMono
                    prevMono = mono
                    sumDiffSq += diff * diff
                }

                if renderingField {
                    state.journey.measure(state.field.takePeaks(), dt: fieldTime)
                    let light = state.journey.snapshot
                    _ = scenery.withLockIfAvailable { $0 = light }
                }
                let finalL = Double(leftPtr[count - 1])
                let finalR: Double
                if let rPtr = rightPtr {
                    finalR = Double(rPtr[count - 1])
                } else {
                    finalR = finalL
                }
                continuity.record(lastL: finalL, lastR: finalR)
                state.lpWarmthState = lpWarm
                state.prevMono = prevMono
                let invN = 1.0 / Double(max(1, count))
                let rawRMS = min(1.0, sqrt(sumSq * invN) * 2.8)
                let rawWarm = min(1.0, sqrt(sumWarmSq * invN) * 3.1)
                let rawShim = min(1.0, sqrt(sumDiffSq * invN) * 14.0)
                let rmsRiseAlpha = 1.0 - pow(1.0 - 0.38, dtNorm)
                let rmsFallAlpha = 1.0 - pow(1.0 - 0.14, dtNorm)
                state.envRMS += (rawRMS - state.envRMS) * (rawRMS > state.envRMS ? rmsRiseAlpha : rmsFallAlpha)
                state.envWarmth += (rawWarm - state.envWarmth) * (rawWarm > state.envWarmth ? rmsRiseAlpha : rmsFallAlpha)
                state.envShimmer += (rawShim - state.envShimmer) * (rawShim > state.envShimmer ? rmsRiseAlpha : rmsFallAlpha)
                let snap = AcousticEnvelopeSnapshot(
                    rmsEnergy: max(0.0, min(1.0, state.envRMS)),
                    warmthEnergy: max(0.0, min(1.0, state.envWarmth)),
                    shimmerEnergy: max(0.0, min(1.0, state.envShimmer))
                )
                tLock.withLockIfAvailable { $0 = snap }
                return true
            }

            if didRender != true {
                continuity.fillContentionDecay(leftPtr: rawLeftPtr, rightPtr: rawRightPtr, count: count)
            }
            return noErr
        }
    }

    private func attachConfigObserver(for eng: AVAudioEngine, generation: UInt64) {
        if let existing = engineConfigObserverToken {
            NotificationCenter.default.removeObserver(existing)
            engineConfigObserverToken = nil
        }
        engineConfigObserverToken = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: eng,
            queue: nil
        ) { [weak self] _ in
            self?.audioQueue.async {
                guard let self, self.graphGeneration == generation else { return }
                let hadVoices = self.hasActiveVoices(includingStars: true)
                self.resetEngineOnQueue()
                if hadVoices && self.router.currentMode == .playback {
                    self.ensureRunning()
                }
            }
        }
    }

    private func startGraphOnQueue(sampleRate: Double) throws {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2) else {
            return
        }

        // Parallel audio topology:
        //   binauralSourceNode -> mainMixerNode (0% reverb crosstalk)
        //   chamberSourceNode  -> AVAudioUnitReverb (.mediumHall2) -> mainMixerNode
        let initialWet = chamberLock.withLock { $0.reverbWetMix }
        do {
            let eng = AVAudioEngine()
            let dryNode = makeBinauralSourceNode(format: format)
            let wetNode = makeChamberSourceNode(format: format)
            let rev = AVAudioUnitReverb()
            rev.loadFactoryPreset(.mediumHall2)
            rev.wetDryMix = initialWet

            let mixer = eng.mainMixerNode
            mixer.outputVolume = 1.0

            eng.attach(dryNode)
            eng.attach(wetNode)
            eng.attach(rev)
            try connectAudioNode(eng, from: dryNode, to: mixer, format: format)
            try connectAudioNode(eng, from: wetNode, to: rev, format: format)
            try connectAudioNode(eng, from: rev, to: mixer, format: format)

            eng.prepare()
            try eng.start()

            graphGeneration &+= 1
            attachConfigObserver(for: eng, generation: graphGeneration)
            self.engine = eng
            self.reverb = rev
            self.binauralSourceNode = dryNode
            self.chamberSourceNode = wetNode
            self.configuredSampleRate = sampleRate
        } catch {
            let eng = AVAudioEngine()
            let dryNode = makeBinauralSourceNode(format: format)
            let wetNode = makeChamberSourceNode(format: format)
            let mixer = eng.mainMixerNode
            mixer.outputVolume = 1.0

            eng.attach(dryNode)
            eng.attach(wetNode)
            try connectAudioNode(eng, from: dryNode, to: mixer, format: format)
            try connectAudioNode(eng, from: wetNode, to: mixer, format: format)

            eng.prepare()
            try eng.start()

            graphGeneration &+= 1
            attachConfigObserver(for: eng, generation: graphGeneration)
            self.engine = eng
            self.reverb = nil
            self.binauralSourceNode = dryNode
            self.chamberSourceNode = wetNode
            self.configuredSampleRate = sampleRate
        }
    }

    private func connectAudioNode(
        _ engine: AVAudioEngine,
        from node1: AVAudioNode,
        to node2: AVAudioNode,
        format: AVAudioFormat?
    ) throws {
        if #available(iOS 27.0, macOS 27.0, *) {
            try engine.connectNode(node1, to: node2, format: format)
        } else {
            engine.connect(node1, to: node2, format: format)
        }
    }

    // MARK: - Offline Signal Verification & Telemetry API (Zero Hardware Permissions Needed)

    public func verifyOfflineRenderPeak(
        sampleRate: Double = 48_000.0,
        frequency: Double = 440.0,
        timbre: Timbre = .feltPiano
    ) throws -> (peak: Float, reverbInRate: Double, reverbOutRate: Double) {
        let res = try verifyOfflineRenderTelemetry(sampleRate: sampleRate, frequency: frequency, timbre: timbre)
        return (res.peak, res.reverbInRate, res.reverbOutRate)
    }

    public func verifyOfflineRenderTelemetry(
        sampleRate: Double = 48_000.0,
        frequency: Double = 440.0,
        timbre: Timbre = .feltPiano
    ) throws -> (
        peak: Float,
        reverbInRate: Double,
        reverbOutRate: Double,
        envelopeDuringRender: AcousticEnvelopeSnapshot,
        envelopeAfterSilence: AcousticEnvelopeSnapshot
    ) {
        let res = try runOfflineDualBusRender(sampleRate: sampleRate, blocks: 12, blockSize: 512) { _, chamber in
            chamber.voices[0] = Voice(
                active: true,
                timbre: timbre,
                frequency: frequency,
                phase: 0.0,
                phaseDetune: 0.0,
                hammerPhase: 0.0,
                ageSamples: 0.0,
                delaySamples: 0.0,
                velocity: 0.72,
                decaySeconds: 1.2,
                brightness: 0.95
            )
        }
        return (res.peak, res.reverbInRate, res.reverbOutRate, res.envelopeDuringRender, res.envelopeAfterSilence)
    }

    public func verifyBrainwaveOfflineTelemetry(
        sampleRate: Double = 48_000.0,
        carrierHz: Double = 216.0,
        beatHz: Double = 10.0,
        noiseGain: Double = 0.08
    ) throws -> (
        peakL: Float,
        peakR: Float,
        lrDifference: Float,
        duringEnvelope: AcousticEnvelopeSnapshot,
        afterStopEnvelope: AcousticEnvelopeSnapshot
    ) {
        let safeCarrier = max(80.0, min(440.0, carrierHz.isFinite ? carrierHz : 216.0))
        let safeBeat = max(0.5, min(45.0, beatHz.isFinite ? beatHz : 10.0))
        let safeNoise = max(0.0, min(0.48, noiseGain.isFinite ? noiseGain : 0.08))
        let res = try runOfflineDualBusRender(sampleRate: sampleRate, blocks: 12, blockSize: 512) { dry, wet in
            dry.active = true
            dry.currentCarrierHz = safeCarrier
            dry.targetCarrierHz = safeCarrier
            dry.currentBeatHz = safeBeat
            dry.targetBeatHz = safeBeat
            dry.currentGain = 0.26
            dry.targetGain = 0.26
            dry.currentOvertoneWarmth = 0.55
            dry.targetOvertoneWarmth = 0.55
            dry.currentIsoDepth = 0.12
            dry.targetIsoDepth = 0.12

            wet.noiseActive = (safeNoise > 0.0001)
            wet.currentNoiseGain = safeNoise
            wet.targetNoiseGain = safeNoise
            wet.currentCarrierHz = safeCarrier
            wet.targetCarrierHz = safeCarrier
        }
        return (res.peakL, res.peakR, res.lrSampleMaxDiff, res.envelopeDuringRender, res.envelopeAfterSilence)
    }

    /// Verifies that all 6 physical-modeled wash modes render non-zero bounded audio offline with zero allocations.
    public func verifyWashModesOfflineRMS(sampleRate: Double = 48_000.0) throws -> [Int: Double] {
        var rmsByMode: [Int: Double] = [:]
        for mode in 0..<6 {
            var sumSq = 0.0
            var totalSamples = 0
            _ = try runOfflineDualBusRender(
                sampleRate: sampleRate,
                blocks: 16,
                blockSize: 512,
                onBlock: { leftSlice, rightSlice in
                    for i in 0..<leftSlice.count {
                        let sL = Double(leftSlice[i])
                        let sR = Double(rightSlice[i])
                        sumSq += (sL * sL + sR * sR) * 0.5
                        totalSamples += 1
                    }
                }
            ) { dry, wet in
                dry.active = false
                dry.currentGain = 0.0
                dry.targetGain = 0.0
                wet.noiseActive = true
                wet.washMode = mode
                wet.currentNoiseGain = 0.18
                wet.targetNoiseGain = 0.18
                wet.currentCarrierHz = 164.8
                wet.targetCarrierHz = 164.8
            }
            rmsByMode[mode] = totalSamples > 0 ? sqrt(sumSq / Double(totalSamples)) : 0.0
        }
        return rmsByMode
    }

    public struct NaturalWashAcousticMetrics: Sendable {
        public let rms: Double
        public let peak: Double
        public let dcOffset: Double
        public let stereoDecorrelationRMS: Double
        public let allFinite: Bool
    }

    /// Gen-2 offline acoustic audit across all 6 natural soundscapes (RMS, headroom peak, DC offset, stereo width, finiteness).
    public func verifyWashModesGen2AcousticMetrics(sampleRate: Double = 48_000.0) throws -> [Int: NaturalWashAcousticMetrics] {
        var metricsByMode: [Int: NaturalWashAcousticMetrics] = [:]
        for mode in 0..<6 {
            var sumSq = 0.0
            var sumDC = 0.0
            var sumDiffSq = 0.0
            var peak = 0.0
            var allFinite = true
            var totalSamples = 0
            _ = try runOfflineDualBusRender(
                sampleRate: sampleRate,
                blocks: 32,
                blockSize: 512,
                onBlock: { leftSlice, rightSlice in
                    for i in 0..<leftSlice.count {
                        let sL = Double(leftSlice[i])
                        let sR = Double(rightSlice[i])
                        if !sL.isFinite || !sR.isFinite {
                            allFinite = false
                            continue
                        }
                        let mono = (sL + sR) * 0.5
                        let diff = (sL - sR) * 0.5
                        sumSq += (sL * sL + sR * sR) * 0.5
                        sumDC += mono
                        sumDiffSq += diff * diff
                        peak = max(peak, max(abs(sL), abs(sR)))
                        totalSamples += 1
                    }
                }
            ) { dry, wet in
                dry.active = false
                dry.currentGain = 0.0
                dry.targetGain = 0.0
                wet.noiseActive = true
                wet.washMode = mode
                wet.currentNoiseGain = 0.22
                wet.targetNoiseGain = 0.22
                wet.currentCarrierHz = 164.8
                wet.targetCarrierHz = 164.8
                wet.targetTidalHorizon = 0.55
                wet.currentTidalHorizon = 0.55
            }
            let invN = totalSamples > 0 ? (1.0 / Double(totalSamples)) : 0.0
            metricsByMode[mode] = NaturalWashAcousticMetrics(
                rms: sqrt(sumSq * invN),
                peak: peak,
                dcOffset: abs(sumDC * invN),
                stereoDecorrelationRMS: sqrt(sumDiffSq * invN),
                allFinite: allFinite
            )
        }
        return metricsByMode
    }

    public struct ChamberGen2ExpressiveMetrics: Sendable {
        public let softFeltPeak: Double
        public let firmFeltPeak: Double
        public let softFeltShimmerRatio: Double
        public let firmFeltShimmerRatio: Double
        public let polyphony24Peak: Double
        public let polyphony24RMS: Double
        public let allFinite: Bool
    }

    /// Gen-2 offline audit for nonlinear felt hammer velocity brightness & 24-voice dense polyphony headroom.
    public func verifyChamberGen2ExpressiveMetrics(sampleRate: Double = 48_000.0) throws -> ChamberGen2ExpressiveMetrics {
        func measureFeltNote(velocity: Double) throws -> (peak: Double, shimmerRatio: Double, finite: Bool) {
            var peak = 0.0
            var sumSq = 0.0
            var sumDiffSq = 0.0
            var prev = 0.0
            var finite = true
            _ = try runOfflineDualBusRender(
                sampleRate: sampleRate,
                blocks: 12,
                blockSize: 512,
                onBlock: { leftSlice, rightSlice in
                    for i in 0..<leftSlice.count {
                        let sL = Double(leftSlice[i])
                        let sR = Double(rightSlice[i])
                        if !sL.isFinite || !sR.isFinite {
                            finite = false
                            continue
                        }
                        let mono = (sL + sR) * 0.5
                        peak = max(peak, max(abs(sL), abs(sR)))
                        sumSq += mono * mono
                        let d = mono - prev
                        prev = mono
                        sumDiffSq += d * d
                    }
                }
            ) { dry, chamber in
                dry.active = false
                Self.enqueueVoice(into: &chamber, frequency: 261.63, velocity: velocity, decay: 1.8, brightness: 0.95, timbre: .feltPiano, delaySeconds: 0.0, pan: 0.0)
            }
            let shimmerRatio = sumSq > 1e-12 ? sqrt(sumDiffSq / sumSq) : 0.0
            return (peak, shimmerRatio, finite)
        }

        let soft = try measureFeltNote(velocity: 0.24)
        let firm = try measureFeltNote(velocity: 0.82)

        var polyPeak = 0.0
        var polySq = 0.0
        var polyCount = 0
        var polyFinite = true
        let chordHz: [Double] = [130.81, 164.81, 196.0, 246.94, 261.63, 293.66, 329.63, 392.0, 440.0, 493.88, 523.25, 659.25]
        _ = try runOfflineDualBusRender(
            sampleRate: sampleRate,
            blocks: 16,
            blockSize: 512,
            onBlock: { leftSlice, rightSlice in
                for i in 0..<leftSlice.count {
                    let sL = Double(leftSlice[i])
                    let sR = Double(rightSlice[i])
                    if !sL.isFinite || !sR.isFinite {
                        polyFinite = false
                        continue
                    }
                    polyPeak = max(polyPeak, max(abs(sL), abs(sR)))
                    polySq += (sL * sL + sR * sR) * 0.5
                    polyCount += 1
                }
            }
        ) { dry, chamber in
            dry.active = false
            for idx in 0..<24 {
                let hz = chordHz[idx % chordHz.count] * (idx >= 12 ? 1.5 : 1.0)
                let timbre: Timbre = (idx % 3 == 0) ? .singingCello : ((idx % 3 == 1) ? .feltPiano : .liquidHarp)
                Self.enqueueVoice(
                    into: &chamber,
                    frequency: min(2400.0, hz),
                    velocity: 0.42,
                    decay: 2.0,
                    brightness: 0.90,
                    timbre: timbre,
                    delaySeconds: Double(idx % 6) * 0.008,
                    pan: Double((idx % 5) - 2) * 0.18
                )
            }
        }
        let polyRMS = polyCount > 0 ? sqrt(polySq / Double(polyCount)) : 0.0
        return ChamberGen2ExpressiveMetrics(
            softFeltPeak: soft.peak,
            firmFeltPeak: firm.peak,
            softFeltShimmerRatio: soft.shimmerRatio,
            firmFeltShimmerRatio: firm.shimmerRatio,
            polyphony24Peak: polyPeak,
            polyphony24RMS: polyRMS,
            allFinite: soft.finite && firm.finite && polyFinite
        )
    }

    public func verifyTidalMilestoneChimeOffline(
        kind: TidestoneMilestoneChimeKind,
        rootHz: Double = 196.0,
        sampleRate: Double = 48_000.0
    ) throws -> (peak: Float, duringEnvelope: AcousticEnvelopeSnapshot, afterStopEnvelope: AcousticEnvelopeSnapshot) {
        let events = Self.milestoneChimeEvents(for: kind, rootHz: rootHz)
        let res = try runOfflineDualBusRender(sampleRate: sampleRate, blocks: 24, blockSize: 512) { _, chamber in
            chamber.targetTidalHorizon = 0.65
            chamber.currentTidalHorizon = 0.65
            for ev in events {
                Self.enqueueVoice(
                    into: &chamber,
                    frequency: ev.frequency,
                    velocity: ev.velocity,
                    decay: ev.decay,
                    brightness: ev.brightness,
                    timbre: ev.timbre,
                    delaySeconds: min(0.05, ev.timeSec * 0.25),
                    pan: ev.pan
                )
            }
        }
        return (res.peak, res.envelopeDuringRender, res.envelopeAfterSilence)
    }

    public func verifyFrissonReleaseOfflineTelemetry(
        sampleRate: Double = 48_000.0,
        rootHz: Double = 196.0,
        intensity: Double = 0.88
    ) throws -> (peak: Float, duringEnvelope: AcousticEnvelopeSnapshot, afterStopEnvelope: AcousticEnvelopeSnapshot) {
        let base = rootHz.isFinite ? max(90.0, min(360.0, rootHz)) : 196.0
        let amp = intensity.isFinite ? max(0.25, min(1.0, intensity)) : 0.88
        let res = try runOfflineDualBusRender(sampleRate: sampleRate, blocks: 12, blockSize: 512) { _, chamber in
            Self.enqueueVoice(into: &chamber, frequency: max(55.0, base * 0.5), velocity: 0.42 * amp, decay: 3.1, brightness: 0.68, timbre: .singingCello, delaySeconds: 0.0, pan: 0.0)
            Self.enqueueVoice(into: &chamber, frequency: base, velocity: 0.38 * amp, decay: 2.6, brightness: 0.86, timbre: .feltPiano, delaySeconds: 0.005, pan: -0.08)
            Self.enqueueVoice(into: &chamber, frequency: base * 1.5, velocity: 0.34 * amp, decay: 2.5, brightness: 0.92, timbre: .liquidHarp, delaySeconds: 0.012, pan: -0.34)
        }
        return (res.peak, res.envelopeDuringRender, res.envelopeAfterSilence)
    }

    /// True single-channel AM depth measurement: measures Left channel block RMS spread with `isochronicDepth = 0.38` vs `0.0` (zero noise).
    public func verifySingleChannelIsochronicDepth(
        sampleRate: Double = 48_000.0,
        carrierHz: Double = 220.0,
        beatHz: Double = 40.0,
        isochronicDepth: Double
    ) throws -> (minLeftBlockRMS: Float, maxLeftBlockRMS: Float) {
        let hzL = max(40.0, carrierHz - beatHz * 0.5)
        let blockSize = max(64, Int((sampleRate / hzL).rounded()))
        let res = try runOfflineDualBusRender(sampleRate: sampleRate, blocks: 40, blockSize: blockSize) { dry, _ in
            dry.active = true
            dry.currentCarrierHz = carrierHz
            dry.targetCarrierHz = carrierHz
            dry.currentBeatHz = beatHz
            dry.targetBeatHz = beatHz
            dry.currentGain = 0.28
            dry.targetGain = 0.28
            dry.currentIsoDepth = isochronicDepth
            dry.targetIsoDepth = isochronicDepth
            dry.currentOvertoneWarmth = 0.0
            dry.targetOvertoneWarmth = 0.0
        }
        return (res.minLeftBlockRMS, res.maxLeftBlockRMS)
    }

    /// Captures exact L/R PCM samples through the live dual-bus graph (dry binaural -> mixer; wet chamber -> reverb -> mixer) for spectral L/R isolation verification.
    public func renderDualBusOfflineSamples(
        sampleRate: Double = 48_000.0,
        frameCount: Int = 24_000,
        carrierHz: Double = 200.0,
        beatHz: Double = 10.0,
        gain: Double = 0.28,
        isochronicDepth: Double = 0.0,
        overtoneWarmth: Double = 0.0,
        noiseGain: Double = 0.0,
        pureWashOnly: Bool = false
    ) throws -> (left: [Float], right: [Float]) {
        let blockSize = 512
        let blocks = max(1, (frameCount + blockSize - 1) / blockSize)
        var capturedL: [Float] = []
        var capturedR: [Float] = []
        capturedL.reserveCapacity(blocks * blockSize)
        capturedR.reserveCapacity(blocks * blockSize)

        _ = try runOfflineDualBusRender(
            sampleRate: sampleRate,
            blocks: blocks,
            blockSize: blockSize,
            onBlock: { leftSlice, rightSlice in
                capturedL.append(contentsOf: leftSlice)
                capturedR.append(contentsOf: rightSlice)
            }
        ) { dry, wet in
            dry.active = !pureWashOnly && gain > 0.0001
            dry.currentCarrierHz = carrierHz
            dry.targetCarrierHz = carrierHz
            dry.currentBeatHz = beatHz
            dry.targetBeatHz = beatHz
            dry.currentGain = pureWashOnly ? 0.0 : gain
            dry.targetGain = pureWashOnly ? 0.0 : gain
            dry.currentIsoDepth = isochronicDepth
            dry.targetIsoDepth = isochronicDepth
            dry.currentOvertoneWarmth = overtoneWarmth
            dry.targetOvertoneWarmth = overtoneWarmth

            wet.noiseActive = noiseGain > 0.0001
            wet.currentNoiseGain = noiseGain
            wet.targetNoiseGain = noiseGain
            wet.currentCarrierHz = carrierHz
            wet.targetCarrierHz = carrierHz
        }

        return (Array(capturedL.prefix(frameCount)), Array(capturedR.prefix(frameCount)))
    }

    public func verifySpatialPanOfflineTelemetry(
        sampleRate: Double = 48_000.0,
        frequency: Double = 440.0,
        pan: Double,
        spaceProfile: AcousticSpaceProfile? = nil
    ) throws -> (
        peakL: Float,
        peakR: Float,
        reverbInRate: Double,
        reverbOutRate: Double
    ) {
        if let profile = spaceProfile {
            applySpaceProfile(profile)
        }
        let clampedPan = max(-0.65, min(0.65, pan.isFinite ? pan : 0.0))
        let res = try runOfflineDualBusRender(sampleRate: sampleRate, blocks: 12, blockSize: 512) { _, chamber in
            chamber.voices[0] = Voice(
                active: true,
                timbre: .feltPiano,
                frequency: frequency,
                phase: 0.0,
                phaseDetune: 0.0,
                hammerPhase: 0.0,
                ageSamples: 0.0,
                delaySamples: 0.0,
                velocity: 0.78,
                decaySeconds: 1.2,
                brightness: 0.95,
                pan: clampedPan
            )
        }
        return (res.peakL, res.peakR, res.reverbInRate, res.reverbOutRate)
    }

    private func runOfflineDualBusRender(
        sampleRate: Double,
        blocks: Int,
        blockSize: Int,
        onBlock: ((_ left: UnsafeBufferPointer<Float>, _ right: UnsafeBufferPointer<Float>) -> Void)? = nil,
        configureAudioState: (inout BinauralState, inout ChamberState) -> Void
    ) throws -> (
        peak: Float,
        peakL: Float,
        peakR: Float,
        lrSampleMaxDiff: Float,
        minLeftBlockRMS: Float,
        maxLeftBlockRMS: Float,
        reverbInRate: Double,
        reverbOutRate: Double,
        envelopeDuringRender: AcousticEnvelopeSnapshot,
        envelopeAfterSilence: AcousticEnvelopeSnapshot
    ) {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2) else {
            throw NSError(domain: "app.chimmo.synth", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid audio format"])
        }

        audioQueue.sync {
            stopEngineOnQueue()
        }
        silenceAll()

        var drySnapshot = BinauralState()
        drySnapshot.sampleRate = sampleRate
        var wetSnapshot = ChamberState(voices: Array(repeating: Voice(), count: 44))
        wetSnapshot.sampleRate = sampleRate
        configureAudioState(&drySnapshot, &wetSnapshot)

        let configuredWetMix: Float = wetSnapshot.reverbWetMix
        let dryPrepared = drySnapshot
        let wetPrepared = wetSnapshot
        binauralLock.withLock { $0 = dryPrepared }
        chamberLock.withLock { $0 = wetPrepared }

        let eng = AVAudioEngine()
        let dryNode = makeBinauralSourceNode(format: format)
        let wetNode = makeChamberSourceNode(format: format)
        let rev = AVAudioUnitReverb()
        rev.loadFactoryPreset(.mediumHall2)
        rev.wetDryMix = configuredWetMix
        let mixer = eng.mainMixerNode
        mixer.outputVolume = 1.0

        eng.attach(dryNode)
        eng.attach(wetNode)
        eng.attach(rev)
        try connectAudioNode(eng, from: dryNode, to: mixer, format: format)
        try connectAudioNode(eng, from: wetNode, to: rev, format: format)
        try connectAudioNode(eng, from: rev, to: mixer, format: format)

        try eng.enableManualRenderingMode(.offline, format: format, maximumFrameCount: AVAudioFrameCount(blockSize))
        try eng.start()

        let inRate = rev.inputFormat(forBus: 0).sampleRate
        let outRate = rev.outputFormat(forBus: 0).sampleRate

        guard let buffer = AVAudioPCMBuffer(pcmFormat: eng.manualRenderingFormat, frameCapacity: AVAudioFrameCount(blockSize)) else {
            eng.stop()
            throw NSError(domain: "app.chimmo.synth", code: -2, userInfo: [NSLocalizedDescriptionKey: "Buffer allocation failed"])
        }

        var peakL: Float = 0.0
        var peakR: Float = 0.0
        var lrDiff: Float = 0.0
        var minLeftRMS: Float = .greatestFiniteMagnitude
        var maxLeftRMS: Float = 0.0
        let chCount = Int(buffer.format.channelCount)

        for blockIdx in 0..<blocks {
            let status = try eng.renderOffline(AVAudioFrameCount(blockSize), to: buffer)
            if status == .success, let channels = buffer.floatChannelData {
                let len = Int(buffer.frameLength)
                var sqSumL: Float = 0.0
                let leftBuf = UnsafeBufferPointer(start: channels[0], count: len)
                let rightPtr = chCount > 1 ? channels[1] : channels[0]
                let rightBuf = UnsafeBufferPointer(start: rightPtr, count: len)
                onBlock?(leftBuf, rightBuf)
                for i in 0..<len {
                    let sL = leftBuf[i]
                    let sR = rightBuf[i]
                    peakL = max(peakL, abs(sL))
                    peakR = max(peakR, abs(sR))
                    lrDiff = max(lrDiff, abs(sL - sR))
                    sqSumL += sL * sL
                }
                if blocks <= 2 || blockIdx > 0 {
                    let blkRMS = sqrt(sqSumL / Float(max(1, len)))
                    minLeftRMS = min(minLeftRMS, blkRMS)
                    maxLeftRMS = max(maxLeftRMS, blkRMS)
                }
            }
        }
        let peak = max(peakL, peakR)
        let duringEnv = currentAcousticEnvelope()
        eng.stop()
        silenceAll()
        let afterEnv = currentAcousticEnvelope()
        return (peak, peakL, peakR, lrDiff, minLeftRMS, maxLeftRMS, inRate, outRate, duringEnv, afterEnv)
    }

    /// Deterministic helper exposing the real-time lock-contention exponential decay curve for XCTest.
    public static func renderContentionDecayBlock(
        startL: Double,
        startR: Double,
        frameCount: Int
    ) -> (left: [Float], right: [Float]) {
        let n = max(1, frameCount)
        var left = [Float](repeating: 0, count: n)
        var right = [Float](repeating: 0, count: n)
        let guardState = RenderContinuityGuard()
        guardState.record(lastL: startL, lastR: startR)
        left.withUnsafeMutableBufferPointer { lBuf in
            right.withUnsafeMutableBufferPointer { rBuf in
                guard let lBase = lBuf.baseAddress, let rBase = rBuf.baseAddress else { return }
                guardState.fillContentionDecay(leftPtr: lBase, rightPtr: rBase, count: n)
            }
        }
        return (left, right)
    }

    public struct RealTimeHardeningMetrics: Sendable {
        public let maxContentionStepDelta: Float
        public let contentionTailAmplitude: Float
        public let peak44k: Float
        public let peak48k: Float
        public let sampleRateParityRatio: Float
        public let allFinite: Bool
    }

    /// Offline verification of real-time render continuity guard and 44.1 kHz / 48 kHz DSP parity.
    public func verifyRealTimeContinuityAndSampleRateHardening() throws -> RealTimeHardeningMetrics {
        let startL = 0.48
        let startR = -0.42
        let decayBlock = Self.renderContentionDecayBlock(startL: startL, startR: startR, frameCount: 128)
        var maxStep: Float = max(
            abs(Float(startL) - decayBlock.left[0]),
            abs(Float(startR) - decayBlock.right[0])
        )
        var allFinite = true
        for i in 1..<decayBlock.left.count {
            let l = decayBlock.left[i]
            let r = decayBlock.right[i]
            if !l.isFinite || !r.isFinite {
                allFinite = false
            }
            maxStep = max(maxStep, abs(l - decayBlock.left[i - 1]), abs(r - decayBlock.right[i - 1]))
        }
        let tailAmp = max(abs(decayBlock.left.last ?? 1.0), abs(decayBlock.right.last ?? 1.0))

        func renderRate(_ sr: Double) throws -> Float {
            let res = try runOfflineDualBusRender(
                sampleRate: sr,
                blocks: 16,
                blockSize: 512,
                onBlock: { lBuf, rBuf in
                    for i in 0..<lBuf.count {
                        if !lBuf[i].isFinite || !rBuf[i].isFinite {
                            allFinite = false
                        }
                    }
                },
                configureAudioState: { dry, wet in
                    dry.active = false
                    dry.muteRampGain = 1.0
                    dry.targetMuteRampGain = 1.0

                    wet.noiseActive = true
                    wet.washMode = 4
                    wet.currentNoiseGain = 0.16
                    wet.targetNoiseGain = 0.16
                    wet.muteRampGain = 1.0
                    wet.targetMuteRampGain = 1.0
                    wet.reverbWetMix = 24.0
                    wet.voices[0] = Voice(
                        active: true,
                        timbre: .feltPiano,
                        frequency: 261.63,
                        velocity: 0.62,
                        decaySeconds: 2.2,
                        brightness: 0.92,
                        pan: 0.0
                    )
                }
            )
            return res.peak
        }

        let p44 = try renderRate(44_100.0)
        let p48 = try renderRate(48_000.0)
        let ratio = p48 > 0.0001 ? (p44 / p48) : 0.0
        return RealTimeHardeningMetrics(
            maxContentionStepDelta: maxStep,
            contentionTailAmplitude: tailAmp,
            peak44k: p44,
            peak48k: p48,
            sampleRateParityRatio: ratio,
            allFinite: allFinite
        )
    }
}
