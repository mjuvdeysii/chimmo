import AVFAudio
import Combine
import Foundation
import XCTest
@testable import Chimmo

@MainActor
final class BrainwaveResonanceTests: XCTestCase {

    func testBrainwaveCatalogAndKinematics() {
        XCTAssertEqual(BrainwaveBand.allCases, [.delta, .theta, .alpha, .gamma])
        XCTAssertEqual(AcousticWashKind.allCases.count, 6)
        XCTAssertEqual(AcousticWashKind.allCases.map(\.synthModeIndex), [0, 1, 2, 3, 4, 5])
        XCTAssertEqual(ResonancePreset.all.count, 12)
        XCTAssertEqual(Set(ResonancePreset.all.map(\.id)).count, 12)
        XCTAssertEqual(FrissonCapsule.all.count, 8)
        XCTAssertEqual(Set(FrissonCapsule.all.map(\.id)).count, 8)

        for cap in FrissonCapsule.all {
            XCTAssertFalse(cap.title.isEmpty)
            XCTAssertFalse(cap.specimen.notes.isEmpty)
        }

        XCTAssertEqual(ResonanceKinematics.band(forBeatHz: 2.0), .delta)
        XCTAssertEqual(ResonanceKinematics.band(forBeatHz: 6.0), .theta)
        XCTAssertEqual(ResonanceKinematics.band(forBeatHz: 10.0), .alpha)
        XCTAssertEqual(ResonanceKinematics.band(forBeatHz: 16.0), .alpha)
        XCTAssertEqual(ResonanceKinematics.band(forBeatHz: 38.0), .gamma)
        XCTAssertEqual(ResonanceKinematics.band(forBeatHz: .nan), .alpha)

        XCTAssertEqual(ResonanceKinematics.clampedBeatHz(-10.0), 1.5, accuracy: 0.001)
        XCTAssertEqual(ResonanceKinematics.clampedBeatHz(999.0), 42.0, accuracy: 0.001)

        let pair = ResonanceKinematics.binauralFrequencies(carrierHz: 216.0, beatHz: 10.0)
        XCTAssertEqual(pair.left, 211.0, accuracy: 0.001)
        XCTAssertEqual(pair.right, 221.0, accuracy: 0.001)

        XCTAssertTrue((120.0...260.0).contains(ResonanceKinematics.foldHumFrequencyToCarrier(85.0)))
        XCTAssertTrue((120.0...260.0).contains(ResonanceKinematics.foldHumFrequencyToCarrier(420.0)))
        XCTAssertEqual(ResonanceKinematics.foldHumFrequencyToCarrier(.nan), 174.0, accuracy: 0.001)

        for hour in 0..<24 {
            let banner = ResonanceKinematics.timeOfDayBanner(forHour: hour)
            XCTAssertFalse(banner.title.isEmpty)
            XCTAssertFalse(banner.subtitle.isEmpty)
            XCTAssertFalse(ResonanceKinematics.recommendedPresets(forHour: hour).isEmpty)
        }

        let s1 = ResonanceKinematics.orbPulseScale(phaseTime: 0.5, beatHz: 10.0, energy: 0.8, frissonCharge: 0.0, reduceMotion: true)
        let s2 = ResonanceKinematics.orbPulseScale(phaseTime: 3.7, beatHz: 10.0, energy: 0.8, frissonCharge: 0.0, reduceMotion: true)
        XCTAssertEqual(s1, s2, accuracy: 0.0001)

        let inhale = ResonanceKinematics.breathGuidePhase(at: 2.0, reduceMotion: false)
        let exhale = ResonanceKinematics.breathGuidePhase(at: 7.0, reduceMotion: false)
        XCTAssertNotEqual(inhale.label, exhale.label)
        let reduced = ResonanceKinematics.breathGuidePhase(at: 7.0, reduceMotion: true)
        XCTAssertEqual(reduced.progress, 0.5, accuracy: 0.001)
    }

    func testYINvDSPPitchDetectorPreAGCGateAndBounds() {
        let detector = YINvDSPPitchDetector()
        let sr = PitchContour.sampleRate
        let count = Int(sr * 0.25)

        let sine180 = (0..<count).map { i in
            Float(0.32 * sin(2.0 * Double.pi * 180.0 * Double(i) / sr))
        }
        let validContour = detector.detect(mono16kSamples: sine180, fmin: 75.0, fmax: 700.0)
        let voicedHz = validContour.pitchHz.filter { $0 > 0 }
        XCTAssertFalse(voicedHz.isEmpty)
        let medianHz = voicedHz.sorted()[voicedHz.count / 2]
        XCTAssertEqual(medianHz, 180.0, accuracy: 4.0)

        let quietNoise = (0..<count).map { i in
            Float(0.001 * sin(2.0 * Double.pi * 180.0 * Double(i) / sr))
        }
        let gatedContour = detector.detect(mono16kSamples: quietNoise, fmin: 75.0, fmax: 700.0)
        XCTAssertTrue(gatedContour.pitchHz.allSatisfy { $0 == 0.0 })

        XCTAssertTrue(detector.detect(mono16kSamples: sine180, fmin: .nan, fmax: 700.0).pitchHz.isEmpty)
        XCTAssertTrue(detector.detect(mono16kSamples: sine180, fmin: 900.0, fmax: 200.0).pitchHz.isEmpty)
    }

    func testDualBusDryBinauralIsolationIsochronicAMAndPureWashDSP() throws {
        let synth = FeltPianoSynth()
        let sr = 48_000.0

        // 1. Spectral L/R channel isolation test: L = 195 Hz, R = 205 Hz with 0% hall crosstalk.
        let samples = try synth.renderDualBusOfflineSamples(
            sampleRate: sr,
            frameCount: 24_000,
            carrierHz: 200.0,
            beatHz: 10.0,
            gain: 0.28,
            isochronicDepth: 0.0,
            overtoneWarmth: 0.0,
            noiseGain: 0.0,
            pureWashOnly: false
        )
        let sliceL = Array(samples.left.dropFirst(4_800))
        let sliceR = Array(samples.right.dropFirst(4_800))
        let magL195 = dftMagnitude(sliceL, freqHz: 195.0, sampleRate: sr)
        let magL205 = dftMagnitude(sliceL, freqHz: 205.0, sampleRate: sr)
        let magR205 = dftMagnitude(sliceR, freqHz: 205.0, sampleRate: sr)
        let magR195 = dftMagnitude(sliceR, freqHz: 195.0, sampleRate: sr)

        XCTAssertGreaterThan(magL195, 0.05)
        XCTAssertGreaterThan(magR205, 0.05)
        XCTAssertLessThan(magL205 / max(1e-6, magL195), 0.02, "Left channel leaked Right carrier!")
        XCTAssertLessThan(magR195 / max(1e-6, magR205), 0.02, "Right channel leaked Left carrier!")

        // 2. True single-channel AM depth test on Left channel (speaker pulse 40 Hz, noiseGain = 0).
        let modulated = try synth.verifySingleChannelIsochronicDepth(sampleRate: sr, carrierHz: 220.0, beatHz: 40.0, isochronicDepth: 0.38)
        let unmodulated = try synth.verifySingleChannelIsochronicDepth(sampleRate: sr, carrierHz: 220.0, beatHz: 40.0, isochronicDepth: 0.0)
        let modSpread = modulated.maxLeftBlockRMS - modulated.minLeftBlockRMS
        let flatSpread = unmodulated.maxLeftBlockRMS - unmodulated.minLeftBlockRMS
        XCTAssertGreaterThan(modSpread, 0.02)
        XCTAssertGreaterThan(modSpread, flatSpread * 2.5)

        // 3. Pure Ambient Wash Only produces audible noise wash with zero binaural carrier tone.
        let washOnly = try synth.renderDualBusOfflineSamples(
            sampleRate: sr,
            frameCount: 16_384,
            carrierHz: 200.0,
            beatHz: 10.0,
            gain: 0.0,
            noiseGain: 0.16,
            pureWashOnly: true
        )
        let washSlice = Array(washOnly.left.dropFirst(4_096))
        let washPeak = washSlice.map(abs).max() ?? 0.0
        let carrierLeak = dftMagnitude(washSlice, freqHz: 195.0, sampleRate: sr)
        XCTAssertGreaterThan(washPeak, 0.005)
        XCTAssertLessThan(carrierLeak, 0.005)

        // 4. General telemetry checks for binaural, multi-timbre, frisson, and pan.
        let bw = try synth.verifyBrainwaveOfflineTelemetry(sampleRate: sr, carrierHz: 216.0, beatHz: 10.0, noiseGain: 0.08)
        XCTAssertGreaterThan(bw.peakL, 0.01)
        XCTAssertGreaterThan(bw.peakR, 0.01)
        XCTAssertGreaterThan(bw.lrDifference, 0.005)
        XCTAssertGreaterThan(bw.duringEnvelope.rmsEnergy, 0.01)
        XCTAssertEqual(bw.afterStopEnvelope, .silent)

        for timbre in [FeltPianoSynth.Timbre.feltPiano, .liquidHarp, .celesta, .singingCello, .warmBass] {
            let res = try synth.verifyOfflineRenderTelemetry(sampleRate: sr, frequency: 261.63, timbre: timbre)
            XCTAssertGreaterThan(res.peak, 0.01)
            XCTAssertEqual(res.reverbInRate, sr, accuracy: 1.0)
            XCTAssertEqual(res.reverbOutRate, sr, accuracy: 1.0)
            XCTAssertEqual(res.envelopeAfterSilence, .silent)
        }

        let frisson = try synth.verifyFrissonReleaseOfflineTelemetry(sampleRate: sr, rootHz: 196.0, intensity: 0.85)
        XCTAssertGreaterThan(frisson.peak, 0.02)
        XCTAssertGreaterThan(frisson.duringEnvelope.rmsEnergy, 0.02)
        XCTAssertEqual(frisson.afterStopEnvelope, .silent)

        let leftPan = try synth.verifySpatialPanOfflineTelemetry(pan: -0.5)
        XCTAssertGreaterThan(leftPan.peakL, leftPan.peakR)
        let rightPan = try synth.verifySpatialPanOfflineTelemetry(pan: 0.5)
        XCTAssertGreaterThan(rightPan.peakR, rightPan.peakL)
    }

    func testResonanceViewModelStateSleepResumeStatsAndPureWash() throws {
        let suiteName = "app.chimmo.tests.\(UUID().uuidString)"
        let defs = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defs.removePersistentDomain(forName: suiteName) }

        let corrupt = ResonanceStatsStore.Snapshot(
            totalMinutes: 99_999_999,
            sessionsCompleted: -50,
            frissonReleasesCount: 5_000_000,
            bandMinutes: ["alpha": -12, "theta": 8_000_000],
            recentPresetIDs: Array(repeating: "p", count: 25),
            favoritePresetIDs: ["alpha_morning_dew"]
        )
        defs.set(try JSONEncoder().encode(corrupt), forKey: "app.chimmo.resonance.stats.v2")

        let stats = ResonanceStatsStore(preferences: defs)
        XCTAssertEqual(stats.snapshot.totalMinutes, 500_000)
        XCTAssertEqual(stats.snapshot.sessionsCompleted, 0)
        XCTAssertEqual(stats.snapshot.frissonReleasesCount, 100_000)
        XCTAssertEqual(stats.snapshot.bandMinutes["alpha"], 0)
        XCTAssertEqual(stats.snapshot.bandMinutes["theta"], 500_000)
        XCTAssertLessThanOrEqual(stats.snapshot.recentPresetIDs.count, 12)

        // Reset clears counters while preserving favorites.
        stats.resetAllStats()
        XCTAssertEqual(stats.snapshot.totalMinutes, 0)
        XCTAssertEqual(stats.snapshot.favoritePresetIDs, ["alpha_morning_dew"])
        XCTAssertEqual(stats.favoriteBand, .alpha)

        let vm = ResonanceViewModel(preferences: defs, statsStore: stats, enableSystemNowPlaying: false)
        var didForwardChange = false
        let cancellable = vm.objectWillChange.sink { _ in didForwardChange = true }
        defer { cancellable.cancel() }

        stats.toggleFavoritePreset(ResonancePreset.all[1].id)
        XCTAssertTrue(didForwardChange)
        XCTAssertTrue(stats.isFavorite(ResonancePreset.all[1].id))

        // Sleep timer survives pause/resume without vanishing deadline.
        vm.setSleepTimer(minutes: 15)
        XCTAssertEqual(vm.sleepTimerMinutes, 15)
        XCTAssertGreaterThan(vm.sleepRemainingSeconds, 800)
        vm.pauseResonancePlayback()
        XCTAssertEqual(vm.sleepTimerMinutes, 15)
        XCTAssertGreaterThan(vm.sleepRemainingSeconds, 800)
        vm.startResonancePlayback()
        XCTAssertTrue(vm.isResonancePlaying)
        XCTAssertEqual(vm.sleepTimerMinutes, 15)
        vm.setSleepTimer(minutes: nil)

        // Pure Ambient Wash persistence & zero-pulse modulation check.
        XCTAssertFalse(vm.pureAmbientWashOnly)
        vm.pureAmbientWashOnly = true
        XCTAssertTrue(defs.bool(forKey: "app.chimmo.pureAmbientWashOnly"))
        XCTAssertEqual(vm.isochronicDepthForCurrentRoute, 0.0, accuracy: 0.0001)
        vm.pureAmbientWashOnly = false

        vm.appearanceMode = .night
        XCTAssertTrue(vm.resolvedIsNight(systemScheme: .light))
        vm.appearanceMode = .day
        XCTAssertFalse(vm.resolvedIsNight(systemScheme: .dark))
        vm.appearanceMode = .auto
        XCTAssertTrue(vm.resolvedIsNight(systemScheme: .dark))

        vm.hapticsEnabled = false
        XCTAssertFalse(AcousticHapticsEngine.shared.isEnabled)
        vm.hapticsEnabled = true
        XCTAssertTrue(AcousticHapticsEngine.shared.isEnabled)

        vm.applyQuickHumPresetHz(174.0)
        XCTAssertEqual(vm.matchedHumHz ?? 0, 174.0, accuracy: 0.1)
        vm.clearMatchedHum()
        XCTAssertNil(vm.matchedHumHz)
        vm.pauseResonancePlayback()

        let np = NowPlayingResonanceController(enabled: false)
        np.clearNowPlayingInfo()
        XCTAssertEqual(defs.string(forKey: "app.chimmo.appearanceMode"), ChimmoAppearanceMode.auto.rawValue)
    }

    func testRound4BandWashCouplingPureWavePreservationAndFootprint() throws {
        let suiteName = "app.chimmo.tests.round4.\(UUID().uuidString)"
        let defs = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defs.removePersistentDomain(forName: suiteName) }

        // Legacy snapshot JSON without dailyMinutes/dailyDominantBand decodes cleanly.
        let legacyJSON = """
        {
          "totalMinutes": 42,
          "sessionsCompleted": 2,
          "frissonReleasesCount": 3,
          "bandMinutes": {"delta": 30, "alpha": 12},
          "recentPresetIDs": [],
          "favoritePresetIDs": ["delta_deep_cotton"]
        }
        """.data(using: .utf8)!
        defs.set(legacyJSON, forKey: "app.chimmo.resonance.stats.v2")

        let stats = ResonanceStatsStore(preferences: defs)
        XCTAssertEqual(stats.snapshot.totalMinutes, 42)
        XCTAssertEqual(stats.snapshot.dailyMinutes, [:])

        stats.recordResonanceSeconds(125.0, band: .delta)
        let footprint = stats.last7DaysFootprint()
        XCTAssertEqual(footprint.count, 7)
        XCTAssertTrue(footprint.last?.isToday == true)
        XCTAssertEqual(footprint.last?.minutes, 2)
        XCTAssertEqual(footprint.last?.band, .delta)
        XCTAssertTrue(footprint.allSatisfy { !$0.dayLabel.isEmpty })
        XCTAssertEqual(stats.last7DaysTotalMinutes, 2)

        let vm = ResonanceViewModel(preferences: defs, statsStore: stats, enableSystemNowPlaying: false)

        // Onboarding pureRain sets pureAmbientWashOnly; selecting a band exits pureAmbientWashOnly and applies band's wash.
        vm.applyOnboardingIntent(.pureRain)
        XCTAssertTrue(vm.pureAmbientWashOnly)
        XCTAssertNil(vm.activePreset)

        vm.selectBand(.gamma, startPlayingIfIdle: false)
        XCTAssertFalse(vm.pureAmbientWashOnly)
        XCTAssertEqual(vm.washKind, .mistWhite)
        XCTAssertGreaterThan(vm.noiseGain, 0.0)

        vm.selectBand(.delta, startPlayingIfIdle: false)
        XCTAssertEqual(vm.washKind, .rainBrown)
        vm.selectBand(.theta, startPlayingIfIdle: false)
        XCTAssertEqual(vm.washKind, .kilnOvertone)
        vm.selectBand(.alpha, startPlayingIfIdle: false)
        XCTAssertEqual(vm.washKind, .breezePink)

        // Muting ambient noise for pure wave is preserved across band switches.
        vm.muteAmbientWashForPureWave()
        XCTAssertTrue(vm.isAmbientWashMuted)
        vm.selectBand(.gamma, startPlayingIfIdle: false)
        XCTAssertTrue(vm.isAmbientWashMuted)
        XCTAssertEqual(vm.noiseGain, 0.0, accuracy: 0.0001)

        // Starting a preset exits pureAmbientWashOnly immediately.
        vm.pureAmbientWashOnly = true
        vm.startPreset(ResonancePreset.all[0])
        XCTAssertFalse(vm.pureAmbientWashOnly)
        XCTAssertEqual(vm.activePreset?.id, ResonancePreset.all[0].id)
        vm.pauseResonancePlayback()
    }

    func testThreeTrackMixerNoiseWaveMusicControlsAndSparklines() throws {
        let suiteName = "app.chimmo.tests.trio.\(UUID().uuidString)"
        let defs = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defs.removePersistentDomain(forName: suiteName) }

        let vm = ResonanceViewModel(preferences: defs, enableSystemNowPlaying: false)

        // Independent 3-track faders: White Noise, Sound Wave, Music.
        vm.setNoiseLevel(0.5, autoStart: false)
        XCTAssertEqual(vm.noiseLevel, 0.5, accuracy: 0.01)

        vm.setWaveLevel(0.0, autoStart: false)
        XCTAssertEqual(vm.effectiveWaveLevel, 0.0, accuracy: 0.001)
        vm.toggleWaveTrack()
        XCTAssertGreaterThan(vm.effectiveWaveLevel, 0.2)

        vm.setMusicLevel(0.0, autoStart: false)
        XCTAssertEqual(vm.musicLevel, 0.0, accuracy: 0.001)
        let prevIdx = vm.selectedMusicIndex
        vm.cycleMusicTrack()
        XCTAssertNotEqual(vm.selectedMusicIndex, prevIdx)
        XCTAssertGreaterThan(vm.musicLevel, 0.2)
        vm.pauseResonancePlayback()

        let prevWash = vm.washKind
        vm.cycleWashKind()
        XCTAssertNotEqual(vm.washKind, prevWash)
        vm.pauseResonancePlayback()

        // Visual sparkline & trio signature sanity checks across all items.
        for cap in FrissonCapsule.all {
            XCTAssertEqual(cap.sparklinePoints.count, 10)
            XCTAssertTrue(cap.sparklinePoints.allSatisfy { (0.0...1.0).contains($0) })
            XCTAssertFalse(cap.shortName.isEmpty)
        }
        for preset in ResonancePreset.all {
            let sig = preset.trioSignature
            XCTAssertTrue((0.0...1.0).contains(sig.noise))
            XCTAssertTrue((0.0...1.0).contains(sig.wave))
            XCTAssertTrue((0.0...1.0).contains(sig.music))
        }
    }

    func testSixNaturalWashModesAndGentleBinauralPurity() throws {
        let synth = FeltPianoSynth()
        let sr = 48_000.0

        // 1. All 6 physical-modeled natural sounds render distinct bounded audio with zero allocations.
        let rmsMap = try synth.verifyWashModesOfflineRMS(sampleRate: sr)
        XCTAssertEqual(rmsMap.count, 6)
        for mode in 0..<6 {
            let rms = try XCTUnwrap(rmsMap[mode])
            XCTAssertGreaterThan(rms, 0.003, "Wash mode \(mode) produced insufficient RMS")
            XCTAssertLessThan(rms, 0.45, "Wash mode \(mode) clipped or exceeded serene ceiling")
        }

        // 2. Calibrated gentle binaural waveform avoids >15 Hz roughness when warmth > 0 (clamps split to <= 10 Hz)
        //    and avoids parasitic 2*beat / 1.5*beat channel bleed (0.400s window -> exact DFT integer cycles).
        let gentle = try synth.renderDualBusOfflineSamples(
            sampleRate: sr,
            frameCount: 24_000,
            carrierHz: 175.0,
            beatHz: 40.0,
            gain: 0.16,
            isochronicDepth: 0.0,
            overtoneWarmth: 0.72,
            noiseGain: 0.0,
            pureWashOnly: false
        )
        let leftSlice = Array(gentle.left.dropFirst(4_800))
        let rightSlice = Array(gentle.right.dropFirst(4_800))
        let leftAt170 = dftMagnitude(leftSlice, freqHz: 170.0, sampleRate: sr)
        let leftAt180 = dftMagnitude(leftSlice, freqHz: 180.0, sampleRate: sr)
        let rightAt180 = dftMagnitude(rightSlice, freqHz: 180.0, sampleRate: sr)
        let rightAt170 = dftMagnitude(rightSlice, freqHz: 170.0, sampleRate: sr)
        XCTAssertGreaterThan(leftAt170, leftAt180 * 10.0)
        XCTAssertGreaterThan(rightAt180, rightAt170 * 10.0)

        // 3. Direct pebble selection & wave mood cycling keep user's chosen natural sound intact.
        let suiteName = "app.chimmo.tests.pebbles.\(UUID().uuidString)"
        let defs = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defs.removePersistentDomain(forName: suiteName) }

        let vm = ResonanceViewModel(preferences: defs, enableSystemNowPlaying: false)
        vm.selectWashKind(.streamWater)
        XCTAssertEqual(vm.washKind, .streamWater)
        XCTAssertGreaterThan(vm.noiseGain, 0.05)

        let prevBand = vm.selectedBand
        vm.cycleWaveMood()
        XCTAssertNotEqual(vm.selectedBand, prevBand)
        XCTAssertEqual(vm.washKind, .streamWater)

        vm.selectWashKind(.distantThunder)
        XCTAssertEqual(vm.washKind, .distantThunder)
        vm.pauseResonancePlayback()

        // 4. Onboarding cards map cleanly to Rain / Stream / Wind / Thunder.
        vm.applyOnboardingIntent(.sleep)
        XCTAssertEqual(vm.washKind, .rainBrown)
        vm.applyOnboardingIntent(.unwind)
        XCTAssertEqual(vm.washKind, .streamWater)
        vm.applyOnboardingIntent(.focus)
        XCTAssertEqual(vm.washKind, .breezePink)
        vm.applyOnboardingIntent(.pureRain)
        XCTAssertEqual(vm.washKind, .distantThunder)
        XCTAssertTrue(vm.pureAmbientWashOnly)
        vm.pauseResonancePlayback()
    }

    private func dftMagnitude(_ samples: [Float], freqHz: Double, sampleRate: Double) -> Double {
        let n = samples.count
        guard n > 0 else { return 0.0 }
        let omega = 2.0 * Double.pi * freqHz / sampleRate
        var real = 0.0
        var imag = 0.0
        for (i, s) in samples.enumerated() {
            let x = Double(s)
            real += x * cos(omega * Double(i))
            imag -= x * sin(omega * Double(i))
        }
        return (2.0 / Double(n)) * hypot(real, imag)
    }
}
