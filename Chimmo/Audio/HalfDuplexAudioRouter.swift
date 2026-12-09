import AVFAudio
import Foundation

/// Strict half-duplex audio session router:
/// - Playback: sole `.playback` with `.longFormAudio` policy (preserves high-fidelity A2DP & Now Playing controls, never forces mixing).
/// - Recording: `.playAndRecord` with `.measurement`, selecting built-in microphone prior to session activation.
public final class HalfDuplexAudioRouter: @unchecked Sendable {
    public enum Mode: Sendable, Equatable {
        case idle
        case playback
        case recording
    }

    private let stateLock = NSLock()
    private var _currentMode: Mode = .idle

    public var currentMode: Mode {
        stateLock.withLock { _currentMode }
    }

    public var hardwareSampleRate: Double {
        #if os(iOS)
        let sr = AVAudioSession.sharedInstance().sampleRate
        if sr >= 22_050.0 && sr <= 96_000.0 {
            return sr
        }
        #endif
        return 48_000.0
    }

    /// True only for genuine stereo headphones/headsets suitable for binaural separation (excludes mono HFP & speakers).
    public var isHeadphonesConnected: Bool {
        #if os(iOS)
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        return outputs.contains { out in
            switch out.portType {
            case .headphones, .bluetoothA2DP, .bluetoothLE, .usbAudio:
                return true
            default:
                return false
            }
        }
        #else
        return false
        #endif
    }

    public init() {}

    public func configure(mode: Mode) throws {
        stateLock.lock()
        defer { stateLock.unlock() }
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        switch mode {
        case .idle:
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
        case .playback:
            do {
                try session.setCategory(.playback, mode: .default, policy: .longFormAudio, options: [])
            } catch {
                try session.setCategory(.playback, mode: .default, options: [])
            }
            try? session.setPreferredIOBufferDuration(0.010)
            try session.setActive(true)
        case .recording:
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker])
            try? session.setPreferredSampleRate(48_000)
            try? session.setPreferredIOBufferDuration(0.010)
            if let builtIn = session.availableInputs?.first(where: { $0.portType == .builtInMic }) {
                try? session.setPreferredInput(builtIn)
            }
            try session.setActive(true)
        }
        #endif
        _currentMode = mode
    }

    public func deactivate() {
        try? configure(mode: .idle)
    }
}

/// Deterministic, zero-dependency lifecycle state machine governing iOS audio session interruptions,
/// headphone unplug/replug route switches, half-duplex recording handoff, and background low-power teardown.
public struct AcousticRouteLifecycleStateMachine: Equatable, Sendable {
    public enum State: Equatable, Sendable {
        case idle
        case playing
        case interrupted(resumeEligible: Bool)
        case pausedByRouteRemoval
        case suspendedForRecording(wasPlaying: Bool)
        case backgroundIdle
    }

    public enum Event: Equatable, Sendable {
        case userStart
        case userPause
        case systemInterruptionBegan
        case systemInterruptionEnded(shouldResume: Bool)
        case routeOldDeviceUnavailable
        case routeNewDeviceAvailable
        case mediaServicesReset
        case recordingBegan
        case recordingEnded(resumePlayback: Bool)
        case sceneDidEnterBackground
        case sceneDidBecomeActive
    }

    public enum Action: Equatable, Sendable {
        case startEngine
        case resumeWithFadeIn
        case suspendEnginePreserveBed
        case silenceAndStop
        case rebuildGraphIfRunning
        case deactivateSession
        case notifyUIInterrupted
        case notifyUIResumed
    }

    public private(set) var state: State

    public init(initialState: State = .idle) {
        self.state = initialState
    }

    public var isAudioBlocked: Bool {
        switch state {
        case .interrupted, .suspendedForRecording:
            return true
        case .idle, .playing, .pausedByRouteRemoval, .backgroundIdle:
            return false
        }
    }

    public var isSuspendedForRecording: Bool {
        if case .suspendedForRecording = state { return true }
        return false
    }

    @discardableResult
    public mutating func transition(on event: Event) -> [Action] {
        switch event {
        case .userStart:
            if case .suspendedForRecording = state {
                return []
            }
            if state == .playing {
                return []
            }
            state = .playing
            return [.startEngine]

        case .userPause:
            if case .suspendedForRecording = state {
                state = .suspendedForRecording(wasPlaying: false)
                return []
            }
            state = .idle
            return [.silenceAndStop]

        case .systemInterruptionBegan:
            switch state {
            case .suspendedForRecording:
                return []
            case .interrupted:
                // Idempotent deduplication across AVAudioSession.interruptionNotification & didBecomeInactiveNotification
                return []
            case .playing:
                state = .interrupted(resumeEligible: true)
                return [.suspendEnginePreserveBed, .notifyUIInterrupted]
            case .idle, .pausedByRouteRemoval, .backgroundIdle:
                state = .interrupted(resumeEligible: false)
                return []
            }

        case .systemInterruptionEnded(let shouldResume):
            guard case .interrupted(let resumeEligible) = state else {
                return []
            }
            if shouldResume && resumeEligible {
                state = .playing
                return [.resumeWithFadeIn, .notifyUIResumed]
            } else {
                state = .idle
                return [.silenceAndStop]
            }

        case .routeOldDeviceUnavailable:
            // Apple HIG: unplugging headphones must pause playback and never auto-resume.
            switch state {
            case .suspendedForRecording:
                state = .suspendedForRecording(wasPlaying: false)
                return []
            case .playing, .interrupted(resumeEligible: true):
                state = .pausedByRouteRemoval
                return [.silenceAndStop, .notifyUIInterrupted]
            case .idle, .interrupted(resumeEligible: false), .pausedByRouteRemoval, .backgroundIdle:
                state = .pausedByRouteRemoval
                return []
            }

        case .routeNewDeviceAvailable:
            if state == .playing {
                return [.rebuildGraphIfRunning]
            }
            return []

        case .mediaServicesReset:
            let wasActive: Bool
            switch state {
            case .playing, .interrupted(resumeEligible: true), .suspendedForRecording(wasPlaying: true):
                wasActive = true
            default:
                wasActive = false
            }
            state = .idle
            return wasActive ? [.silenceAndStop, .notifyUIInterrupted] : [.silenceAndStop]

        case .recordingBegan:
            let wasPlaying = (state == .playing)
            state = .suspendedForRecording(wasPlaying: wasPlaying)
            return wasPlaying ? [.silenceAndStop] : []

        case .recordingEnded(let resumePlayback):
            guard case .suspendedForRecording(let wasPlaying) = state else {
                return []
            }
            if resumePlayback || wasPlaying {
                state = .playing
                return [.resumeWithFadeIn]
            } else {
                state = .idle
                return []
            }

        case .sceneDidEnterBackground:
            switch state {
            case .playing, .interrupted, .suspendedForRecording:
                return []
            case .idle, .pausedByRouteRemoval, .backgroundIdle:
                state = .backgroundIdle
                return [.silenceAndStop, .deactivateSession]
            }

        case .sceneDidBecomeActive:
            if state == .backgroundIdle {
                state = .idle
            }
            return []
        }
    }
}
