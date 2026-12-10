import Foundation
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if canImport(ActivityKit)
import ActivityKit
#endif
import XCTest
@testable import Chimmo

@MainActor
final class TidestoneUpgradeTests: XCTestCase {

    func testThreeStoneTopographyLUTPrecisionAndMonotonicWaterRecession() {
        let wFlood = IntertidalTerrainField.waterElevation(forEbbProgress: 0.0)
        let wHalf = IntertidalTerrainField.waterElevation(forEbbProgress: 0.50)
        let wStrand = IntertidalTerrainField.waterElevation(forEbbProgress: 1.0)

        XCTAssertGreaterThan(wFlood, wHalf)
        XCTAssertGreaterThan(wHalf, wStrand)

        // Stone 1 (Lone Reef) stays above water even at Full Tide (0.0)
        let stone1Peak = IntertidalTerrainField.elevation(u: 0.27, v: 0.35)
        // Stone 2 (Middle Spine) is submerged at Full Tide, exposed at Half Tide (0.50)
        let stone2Peak = IntertidalTerrainField.elevation(u: 0.50, v: 0.55)
        // Stone 3 (Nearshore Stepping Stone) is submerged at Half Tide, exposed at Low Strand (1.0)
        let stone3Peak = IntertidalTerrainField.elevation(u: 0.69, v: 0.73)

        XCTAssertGreaterThan(stone1Peak, wFlood)
        XCTAssertLessThan(stone2Peak, wFlood)
        XCTAssertGreaterThan(stone2Peak, wHalf)
        XCTAssertLessThan(stone3Peak, wHalf)
        XCTAssertGreaterThan(stone3Peak, wStrand)

        // Verify 320x224 bilinear IntertidalTopographyLUT matches analytical terrain within sub-pixel accuracy
        let lut = IntertidalTopographyLUT.shared
        XCTAssertEqual(lut.washiFibers.count, 84)
        for samplePoint in [(0.14, 0.22), (0.27, 0.35), (0.50, 0.55), (0.69, 0.73), (0.85, 0.88)] {
            let exact = IntertidalTerrainField.elevation(u: samplePoint.0, v: samplePoint.1)
            let bilinear = lut.sample(u: samplePoint.0, v: samplePoint.1)
            XCTAssertEqual(bilinear.elevation, exact, accuracy: 0.015)
            XCTAssertTrue(bilinear.slope.isFinite)
        }

        XCTAssertEqual(TidestoneStage.from(ebbProgress: 0.05), .flood)
        XCTAssertEqual(TidestoneStage.from(ebbProgress: 0.05).exposedStoneCount, 1)
        XCTAssertEqual(TidestoneStage.from(ebbProgress: 0.48), .halfEbb)
        XCTAssertEqual(TidestoneStage.from(ebbProgress: 0.48).exposedStoneCount, 2)
        XCTAssertEqual(TidestoneStage.from(ebbProgress: 0.90), .lowStrand)
        XCTAssertEqual(TidestoneStage.from(ebbProgress: 0.90).exposedStoneCount, 3)
    }

    func testTidestoneSharedStateWallClockEbbFloodAndWidgetTimeline() {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)

        let runningFocus = TidestoneSharedState(
            mode: .focus,
            phase: .runningEbb,
            focusMinutes: 25,
            phaseStartEpoch: t0.timeIntervalSince1970,
            phaseDurationSeconds: 1500.0,
            isPlayingAudio: true
        )

        XCTAssertEqual(runningFocus.ebbProgress(at: t0), 0.0, accuracy: 0.001)
        XCTAssertEqual(runningFocus.stage(at: t0), .flood)

        let tMid = t0.addingTimeInterval(750.0)
        XCTAssertEqual(runningFocus.ebbProgress(at: tMid), 0.50, accuracy: 0.001)
        XCTAssertEqual(runningFocus.stage(at: tMid), .halfEbb)
        XCTAssertEqual(runningFocus.remainingSeconds(at: tMid), 750)

        let tNearEnd = t0.addingTimeInterval(1350.0)
        XCTAssertEqual(runningFocus.ebbProgress(at: tNearEnd), 0.90, accuracy: 0.001)
        XCTAssertEqual(runningFocus.stage(at: tNearEnd), .lowStrand)

        // Pomodoro Flood Rest reverses water back from 1.0 (low strand) -> 0.0 (full tide)
        let restFlood = TidestoneSharedState(
            mode: .pomodoro,
            phase: .runningFloodRest,
            focusMinutes: 25,
            restMinutes: 5,
            phaseStartEpoch: t0.timeIntervalSince1970,
            phaseDurationSeconds: 300.0,
            isPlayingAudio: true
        )
        XCTAssertEqual(restFlood.ebbProgress(at: t0), 1.0, accuracy: 0.001)
        XCTAssertEqual(restFlood.ebbProgress(at: t0.addingTimeInterval(150.0)), 0.5, accuracy: 0.001)
        XCTAssertEqual(restFlood.ebbProgress(at: t0.addingTimeInterval(300.0)), 0.0, accuracy: 0.001)

        // Widget timeline generates stone milestone dates cleanly bounded by end date
        let dates = runningFocus.widgetTimelineDates(from: t0)
        XCTAssertGreaterThanOrEqual(dates.count, 8)
        XCTAssertEqual(dates.first?.timeIntervalSince1970 ?? 0, t0.timeIntervalSince1970, accuracy: 1.0)
        XCTAssertEqual(dates.last?.timeIntervalSince1970 ?? 0, t0.addingTimeInterval(1500.0).timeIntervalSince1970, accuracy: 1.0)
    }

    func testTidalMilestoneChimesHorizonCouplingUndoAndOpticalDimmer() async throws {
        let suiteName = "app.chimmo.tests.tidestone.v31.\(UUID().uuidString)"
        let defs = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defs.removePersistentDomain(forName: suiteName) }

        let vm = ResonanceViewModel(preferences: defs, enableSystemNowPlaying: false)

        // 1. Optical dimmer clamping & preset cycling (0.15...1.0)
        XCTAssertEqual(vm.fullScreenLuminance, 1.0, accuracy: 0.001)
        vm.setFullScreenLuminance(0.02)
        XCTAssertEqual(vm.fullScreenLuminance, 0.15, accuracy: 0.001)
        vm.setFullScreenLuminance(1.4)
        XCTAssertEqual(vm.fullScreenLuminance, 1.0, accuracy: 0.001)
        vm.cycleFullScreenLuminancePreset()
        XCTAssertEqual(vm.fullScreenLuminance, 0.68, accuracy: 0.001)

        // 2. Idle Tide Ruler scrubbing + 5-second non-modal Undo recovery + tidal horizon DSP sync
        vm.scrubTidestoneRuler(to: 0.62)
        XCTAssertEqual(vm.tidestoneEbbProgress, 0.62, accuracy: 0.001)
        XCTAssertEqual(vm.synth.currentTidalHorizonProgress(), 0.62, accuracy: 0.001)
        XCTAssertEqual(vm.currentTidestoneStage, .halfEbb)

        vm.resetTidestoneToFullTide()
        XCTAssertTrue(vm.canUndoTidestoneReset)
        XCTAssertEqual(vm.tidestoneEbbProgress, 0.0, accuracy: 0.001)

        vm.undoResetTidestone()
        XCTAssertFalse(vm.canUndoTidestoneReset)
        XCTAssertEqual(vm.tidestoneEbbProgress, 0.62, accuracy: 0.001)
        XCTAssertEqual(vm.synth.currentTidalHorizonProgress(), 0.62, accuracy: 0.001)

        // 3. Progressive disclosure (`看余时`) defaults to false and toggles cleanly
        XCTAssertFalse(vm.isShowingRemainingTime)
        vm.toggleRevealRemainingTime()
        XCTAssertTrue(vm.isShowingRemainingTime)
        vm.toggleRevealRemainingTime()
        XCTAssertFalse(vm.isShowingRemainingTime)

        // 4. Pomodoro selection & phase advance (Ebb Focus -> Flood Rest -> Next Cycle Ebb)
        vm.selectPomodoroPreset(TidestonePomodoroPreset.all[0])
        XCTAssertEqual(vm.tidestoneMode, .pomodoro)
        XCTAssertEqual(vm.tidestoneFocusMinutes, 25)
        XCTAssertEqual(vm.tidestoneRestMinutes, 5)

        vm.startTidestoneSession()
        XCTAssertEqual(vm.tidestonePhase, .runningEbb)
        XCTAssertTrue(vm.isTidestoneRulerLocked)

        vm.advanceTidestonePhase()
        XCTAssertEqual(vm.tidestonePhase, .runningFloodRest)
        XCTAssertEqual(vm.completedTidesToday, 1)

        vm.advanceTidestonePhase()
        XCTAssertEqual(vm.tidestonePhase, .runningEbb)
        XCTAssertEqual(vm.pomodoroCycleIndex, 2)
        vm.pauseTidestoneSession()
        XCTAssertEqual(vm.tidestonePhase, .pausedEbb)

        // 5. Offline DSP verification for all 4 intertidal milestone harmonic signatures
        for kind in TidestoneMilestoneChimeKind.allCases {
            let res = try vm.synth.verifyTidalMilestoneChimeOffline(kind: kind, rootHz: 196.0)
            XCTAssertGreaterThan(res.peak, 0.02, "Milestone chime \(kind.rawValue) must render audible bounded wave")
            XCTAssertLessThan(res.peak, 0.98, "Milestone chime \(kind.rawValue) must never clip")
            XCTAssertEqual(res.afterStopEnvelope, .silent)
        }

        // 6. Widget deep link routing (`chimmo://whitenoise`)
        vm.handleDeepLink(TidestoneLinks.whiteNoise)
        XCTAssertEqual(vm.tidestoneMode, .whiteNoise)
        XCTAssertTrue(vm.isTidestoneFullScreenPresented)
        vm.pauseTidestoneSession()

        // 7. Calm aesthetic pillars completeness
        XCTAssertEqual(CalmAestheticPillar.all.count, 4)

        #if canImport(UIKit)
        // 8. Lock Screen live woodcut artwork & 1200x1540 Tide Postcard export
        let lockArt = NowPlayingResonanceController.renderLockscreenArtwork(
            size: CGSize(width: 320, height: 320),
            accentHex: 0x244D49,
            isNight: false,
            ebbProgress: 0.56,
            wash: .kilnOvertone
        )
        XCTAssertEqual(lockArt.size.width * lockArt.scale, 320.0, accuracy: 0.5)
        XCTAssertEqual(lockArt.size.height * lockArt.scale, 320.0, accuracy: 0.5)

        for night in [false, true] {
            let spec = ResonanceCardExporter.TidestonePostcardSpec(
                mode: .pomodoro,
                ebbProgress: 0.88,
                durationMinutes: 25,
                completedCycles: 2,
                washKind: .kilnOvertone,
                activeSoundTitle: "海浪 · 萨蒂",
                inscription: String(repeating: "静", count: 120),
                isNight: night
            )
            XCTAssertEqual(spec.inscription.count, 80)
            let img = ResonanceCardExporter.buildTidestonePostcardImage(spec: spec)
            XCTAssertEqual(img.size.width * img.scale, 1200.0, accuracy: 0.5)
            XCTAssertEqual(img.size.height * img.scale, 1540.0, accuracy: 0.5)
        }
        #endif
    }

    func testGen2NaturalWashAcousticPurityAndStereoDecorrelation() throws {
        let synth = FeltPianoSynth()
        let metrics = try synth.verifyWashModesGen2AcousticMetrics(sampleRate: 48_000.0)
        XCTAssertEqual(metrics.count, 6)

        for mode in 0..<6 {
            let m = try XCTUnwrap(metrics[mode])
            XCTAssertTrue(m.allFinite, "Wash mode \(mode) emitted non-finite sample")
            XCTAssertGreaterThan(m.rms, 0.004, "Wash mode \(mode) RMS too quiet")
            XCTAssertLessThan(m.rms, 0.45, "Wash mode \(mode) RMS exceeded serene ceiling")
            XCTAssertLessThan(m.peak, 0.92, "Wash mode \(mode) clipped headroom")
            XCTAssertLessThan(m.dcOffset, 0.015, "Wash mode \(mode) DC offset exceeded 22 Hz blocker guard")
            XCTAssertGreaterThan(m.stereoDecorrelationRMS, 0.002, "Wash mode \(mode) collapsed toward mono")
        }
    }

    func testGen2ChamberExpressivePhysicsAndPolyphonyHeadroom() throws {
        let synth = FeltPianoSynth()
        let metrics = try synth.verifyChamberGen2ExpressiveMetrics(sampleRate: 48_000.0)
        XCTAssertTrue(metrics.allFinite, "Gen-2 chamber voices emitted non-finite sample")
        XCTAssertGreaterThan(metrics.firmFeltPeak, metrics.softFeltPeak * 2.0, "Firm touch must scale above soft felt touch")
        XCTAssertGreaterThan(metrics.firmFeltShimmerRatio, metrics.softFeltShimmerRatio, "Nonlinear felt hammer must open upper harmonics on firmer velocity")
        XCTAssertGreaterThan(metrics.polyphony24RMS, 0.04, "24-voice polyphony rendered too quiet")
        XCTAssertLessThan(metrics.polyphony24Peak, 0.98, "24-voice dense chord clipped hard ceiling")

        let d0 = FeltPianoSynth.expressiveNoteDynamics(noteIndex: 0, totalNotes: 16, isDownbeat: true, isTriadPillar: true, baseVelocity: 0.60, baseBrightness: 0.95)
        let d3 = FeltPianoSynth.expressiveNoteDynamics(noteIndex: 3, totalNotes: 16, isDownbeat: false, isTriadPillar: false, baseVelocity: 0.60, baseBrightness: 0.95)
        XCTAssertEqual(d0.microRubatoSeconds, 0.0, accuracy: 0.0001)
        XCTAssertGreaterThanOrEqual(d3.microRubatoSeconds, 0.0)
        XCTAssertLessThanOrEqual(d3.microRubatoSeconds, 0.015)
        XCTAssertGreaterThan(d3.velocity, 0.35)
    }

    func testMokuhangaGen2EightLayerClassificationPalettesAndBarenMarks() {
        let lut = IntertidalTopographyLUT.shared
        XCTAssertEqual(lut.barenMarks.count, 18)
        XCTAssertTrue(lut.barenMarks.allSatisfy { $0.radius > 0.04 && $0.endRad > $0.startRad })

        // Verify all 8 mokuhanga layers (0..7) including Layer 4 wet intertidal rock rim are deterministically reachable
        XCTAssertEqual(IntertidalTopographyLUT.classifyWoodcutLayer(delta: -0.14, slope: 0.0), 0)
        XCTAssertEqual(IntertidalTopographyLUT.classifyWoodcutLayer(delta: -0.05, slope: 0.0), 1)
        XCTAssertEqual(IntertidalTopographyLUT.classifyWoodcutLayer(delta: -0.01, slope: 0.0), 2)
        XCTAssertEqual(IntertidalTopographyLUT.classifyWoodcutLayer(delta: 0.008, slope: 0.0), 3)
        XCTAssertEqual(IntertidalTopographyLUT.classifyWoodcutLayer(delta: 0.028, slope: 0.0), 4)
        XCTAssertEqual(IntertidalTopographyLUT.classifyWoodcutLayer(delta: 0.060, slope: 0.0), 5)
        XCTAssertEqual(IntertidalTopographyLUT.classifyWoodcutLayer(delta: 0.120, slope: 0.0), 6)
        XCTAssertEqual(IntertidalTopographyLUT.classifyWoodcutLayer(delta: 0.240, slope: 0.12), 7)

        // Verify Day Paper, Basalt Night, and Pure OLED Amber mineral pigment palettes
        XCTAssertEqual(TidestonePaletteStyle.allCases.count, 3)
        let day = TidestonePrintColors(style: .dayPaper)
        let night = TidestonePrintColors(style: .nightBasalt)
        let amber = TidestonePrintColors(style: .oledAmber)
        XCTAssertFalse(day.isNight)
        XCTAssertTrue(night.isNight)
        XCTAssertTrue(amber.isNight)
        XCTAssertEqual(amber.plateSkyHex, 0x000000)
        XCTAssertNotEqual(day.wetRockRimHex, day.rockInkHex)
        XCTAssertNotEqual(night.wetRockRimHex, night.rockInkHex)
    }

    func testWidgetTimelineMilestonesAndBatteryRefreshBudget() {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)

        // 1. 25-minute Focus Ebb hits Stone 2 (38%) and Stone 3 (82%) exact milestones within <= 36 entries
        let focus25 = TidestoneSharedState(
            mode: .focus,
            phase: .runningEbb,
            focusMinutes: 25,
            phaseStartEpoch: t0.timeIntervalSince1970,
            phaseDurationSeconds: 1500.0,
            isPlayingAudio: true
        )
        let d25 = focus25.widgetTimelineDates(from: t0)
        XCTAssertLessThanOrEqual(d25.count, 36)
        let stone2Epoch = t0.timeIntervalSince1970 + 1500.0 * TidestoneStage.halfEbbThreshold
        let stone3Epoch = t0.timeIntervalSince1970 + 1500.0 * TidestoneStage.lowStrandThreshold
        XCTAssertTrue(d25.contains(where: { abs($0.timeIntervalSince1970 - stone2Epoch) < 1.0 }))
        XCTAssertTrue(d25.contains(where: { abs($0.timeIntervalSince1970 - stone3Epoch) < 1.0 }))

        // 2. 60-minute Long Ebb stays strictly capped under WidgetKit battery budget
        let focus60 = TidestoneSharedState(
            mode: .focus,
            phase: .runningEbb,
            focusMinutes: 60,
            phaseStartEpoch: t0.timeIntervalSince1970,
            phaseDurationSeconds: 3600.0,
            isPlayingAudio: true
        )
        let d60 = focus60.widgetTimelineDates(from: t0)
        XCTAssertLessThanOrEqual(d60.count, 36)
        XCTAssertGreaterThanOrEqual(d60.count, 10)

        // 3. Untimed White Noise uses minimal 2-entry reload budget
        let wn = TidestoneSharedState(mode: .whiteNoise, phase: .idle, isPlayingAudio: true)
        XCTAssertEqual(wn.widgetTimelineDates(from: t0).count, 2)
    }

    func testFullScreenDeskLayoutGoldenRatioAndOLEDAmberThreshold() {
        // 1. iPhone SE Portrait (375x667) — compact width guard + golden-ratio optical center (top < bottom)
        let sePortrait = TidestoneDeskLayoutMetrics.compute(
            viewportSize: CGSize(width: 375, height: 667),
            isNight: false,
            luminance: 1.0
        )
        XCTAssertFalse(sePortrait.isLandscape)
        XCTAssertFalse(sePortrait.isRegularPad)
        XCTAssertTrue(sePortrait.isCompactWidth)
        XCTAssertTrue(sePortrait.showSignature)
        XCTAssertLessThan(sePortrait.topSpacerMin, sePortrait.bottomSpacerMin)
        XCTAssertEqual(sePortrait.resolvedPaletteStyle, .dayPaper)
        XCTAssertFalse(sePortrait.isOLEDAmberActive)

        // 2. iPhone 16 Pro Max Landscape (932x430) — landscape fit + OLED Amber engages when Night && luminance <= 0.42
        let pmLandscapeAmber = TidestoneDeskLayoutMetrics.compute(
            viewportSize: CGSize(width: 932, height: 430),
            isNight: true,
            luminance: 0.38
        )
        XCTAssertTrue(pmLandscapeAmber.isLandscape)
        XCTAssertTrue(pmLandscapeAmber.isOLEDAmberActive)
        XCTAssertEqual(pmLandscapeAmber.resolvedPaletteStyle, .oledAmber)
        XCTAssertGreaterThan(pmLandscapeAmber.plateMaxWidth, 360)
        XCTAssertLessThanOrEqual(pmLandscapeAmber.plateMaxWidth, 820)

        // 3. Night at normal brightness (> 0.42) stays Basalt Night, not OLED Amber
        let nightNormal = TidestoneDeskLayoutMetrics.compute(
            viewportSize: CGSize(width: 430, height: 932),
            isNight: true,
            luminance: 0.68
        )
        XCTAssertFalse(nightNormal.isOLEDAmberActive)
        XCTAssertEqual(nightNormal.resolvedPaletteStyle, .nightBasalt)

        // 4. iPad Pro 13" Landscape (1366x1024) — regular Pad generous gallery margins & wider dock
        let ipadLand = TidestoneDeskLayoutMetrics.compute(
            viewportSize: CGSize(width: 1366, height: 1024),
            isNight: false,
            luminance: 1.0
        )
        XCTAssertTrue(ipadLand.isLandscape)
        XCTAssertTrue(ipadLand.isRegularPad)
        XCTAssertFalse(ipadLand.isCompactWidth)
        XCTAssertEqual(ipadLand.dockMaxWidth, 720)
        XCTAssertGreaterThan(ipadLand.plateMaxWidth, 800)

        // 5. Tactile dimmer detent quantization (15% -> 2, 100% -> 10, NaN safe -> 10)
        XCTAssertEqual(TidestoneDeskLayoutMetrics.dimmerDetentIndex(for: 0.15), 2)
        XCTAssertEqual(TidestoneDeskLayoutMetrics.dimmerDetentIndex(for: 0.40), 4)
        XCTAssertEqual(TidestoneDeskLayoutMetrics.dimmerDetentIndex(for: 1.00), 10)
        XCTAssertEqual(TidestoneDeskLayoutMetrics.dimmerDetentIndex(for: .nan), 10)
    }

    func testYINGen2QuietRoomFloorOctaveGuardAndRobustHumFundamental() throws {
        let det = YINvDSPPitchDetector()
        let sr = PitchContour.sampleRate
        let count = Int(sr * 1.0)

        // 1. Soft late-night closed-mouth hum at 174 Hz (~ -45 dBFS) must lock accurately
        var softHum = [Float](repeating: 0, count: count)
        for i in 0..<count {
            let t = Double(i) / sr
            let env = min(1.0, Double(i) / 800.0) * min(1.0, Double(count - 1 - i) / 800.0)
            let sig = sin(2.0 * .pi * 174.0 * t) + 0.25 * sin(2.0 * .pi * 348.0 * t)
            softHum[i] = Float(sig * 0.0065 * env)
        }
        let contour = det.detect(mono16kSamples: softHum, fmin: 70.0, fmax: 700.0)
        let rmsFrames = LivePitchContourFilter.frameRMS(
            mono16kSamples: softHum,
            frameCount: contour.pitchHz.count,
            hopSize: PitchContour.hopSize
        )
        let f0 = try XCTUnwrap(YINvDSPPitchDetector.extractRobustHumFundamental(from: contour, frameRMS: rmsFrames))
        XCTAssertEqual(f0, 174.0, accuracy: 3.0)

        // 2. Quiet-room background air floor (< silencePeakThreshold) must produce nil (zero false lock)
        let quietAir = (0..<count).map { i -> Float in
            Float(sin(Double(i) * 0.19) * 0.0007)
        }
        let airContour = det.detect(mono16kSamples: quietAir, fmin: 70.0, fmax: 700.0)
        let airRMS = LivePitchContourFilter.frameRMS(
            mono16kSamples: quietAir,
            frameCount: airContour.pitchHz.count,
            hopSize: PitchContour.hopSize
        )
        XCTAssertNil(YINvDSPPitchDetector.extractRobustHumFundamental(from: airContour, frameRMS: airRMS))

        // 3. Interquartile trimmed estimator rejects onset/release octave glitches cleanly
        let glitchContour = PitchContour(
            timestamps: (0..<12).map { Double($0) * PitchContour.framePeriod },
            pitchHz: [348.0, 174.2, 173.8, 174.0, 174.5, 173.9, 174.1, 174.0, 173.7, 174.3, 87.0, 349.0],
            confidence: Array(repeating: 0.92, count: 12),
            loudnessDB: Array(repeating: -30.0, count: 12)
        )
        let stableRMS = Array(repeating: 0.03, count: 12)
        let robust = try XCTUnwrap(YINvDSPPitchDetector.extractRobustHumFundamental(from: glitchContour, frameRMS: stableRMS))
        XCTAssertEqual(robust, 174.0, accuracy: 1.0)
    }

    func testOfflinePostcardHerbariumPersistenceDeduplicationAndResetPreservation() throws {
        let suiteName = "app.chimmo.tests.herbarium.s7.\(UUID().uuidString)"
        let defs = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defs.removePersistentDomain(forName: suiteName) }

        let store = ResonanceStatsStore(preferences: defs)
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)

        let rec1 = ResonanceStatsStore.TidestonePostcardRecord(
            createdAt: t0,
            modeRawValue: TidestoneMode.pomodoro.rawValue,
            ebbProgress: 0.86,
            durationMinutes: 25,
            washRawValue: AcousticWashKind.kilnOvertone.rawValue,
            soundTitle: "海浪 · 萨蒂",
            inscription: "暮光落在山坡，记下此刻安静。",
            isNight: false
        )
        store.recordPostcardImprint(rec1)
        XCTAssertEqual(store.snapshot.savedPostcards.count, 1)

        // Same-minute duplicate imprint must be deduplicated cleanly
        let dup = ResonanceStatsStore.TidestonePostcardRecord(
            createdAt: t0.addingTimeInterval(15),
            modeRawValue: TidestoneMode.pomodoro.rawValue,
            ebbProgress: 0.86,
            durationMinutes: 25,
            washRawValue: AcousticWashKind.kilnOvertone.rawValue,
            soundTitle: "海浪 · 萨蒂",
            inscription: "暮光落在山坡，记下此刻安静。",
            isNight: false
        )
        store.recordPostcardImprint(dup)
        XCTAssertEqual(store.snapshot.savedPostcards.count, 1)

        // Distinct imprint 2 minutes later is archived at index 0
        let rec2 = ResonanceStatsStore.TidestonePostcardRecord(
            createdAt: t0.addingTimeInterval(180),
            modeRawValue: TidestoneMode.focus.rawValue,
            ebbProgress: 0.52,
            durationMinutes: 45,
            washRawValue: AcousticWashKind.rainBrown.rawValue,
            soundTitle: "细雨",
            inscription: "山坡微雨",
            isNight: true
        )
        store.recordPostcardImprint(rec2)
        XCTAssertEqual(store.snapshot.savedPostcards.count, 2)
        XCTAssertEqual(store.snapshot.savedPostcards.first?.inscription, "山坡微雨")

        // Resetting listening stats preserves both favorites and saved Tide Postcards
        store.recordResonanceSeconds(120, band: .alpha)
        store.resetAllStats()
        XCTAssertEqual(store.snapshot.totalMinutes, 0)
        XCTAssertEqual(store.snapshot.savedPostcards.count, 2)

        // Persisted reload from UserDefaults retains all postcards
        let reloaded = ResonanceStatsStore(preferences: defs)
        XCTAssertEqual(reloaded.snapshot.savedPostcards.count, 2)
        reloaded.deletePostcardRecord(id: rec2.id)
        XCTAssertEqual(reloaded.snapshot.savedPostcards.count, 1)
    }

    func testAccessibilitySpatialTideDescriptorMilestonesAndAX5LayoutMetrics() {
        // 1. Spatial VoiceOver readout respects calm remaining-time disclosure & NaN clamping
        let hiddenRemaining = TidestoneAccessibilityDescriptor.spatialTideAnnouncement(
            ebbProgress: 0.52,
            exposedStoneCount: 2,
            stageHeadline: "云漫",
            readingDescription: "流云轻轻掠过半坡",
            soundTitle: "细雨",
            remainingLabel: "12 分钟",
            showRemaining: false,
            luminancePercent: nil
        )
        XCTAssertTrue(hiddenRemaining.contains("云漫 52%"))
        XCTAssertTrue(hiddenRemaining.contains("2/3"))
        XCTAssertTrue(hiddenRemaining.contains("细雨"))
        XCTAssertFalse(hiddenRemaining.contains("12 分钟"))

        let revealedFullScreen = TidestoneAccessibilityDescriptor.spatialTideAnnouncement(
            ebbProgress: .nan,
            exposedStoneCount: 9,
            stageHeadline: "初晴",
            readingDescription: "晨光刚漫过远山",
            soundTitle: "山风",
            remainingLabel: "25 分钟",
            showRemaining: true,
            luminancePercent: 8
        )
        XCTAssertTrue(revealedFullScreen.contains("初晴 0%"))
        XCTAssertTrue(revealedFullScreen.contains("3/3"))
        XCTAssertTrue(revealedFullScreen.contains("25 分钟"))
        XCTAssertTrue(revealedFullScreen.contains("15%"))

        // 2. Spatial stone milestone stepping (0.0 -> 0.50 -> 0.90 and reverse)
        XCTAssertEqual(TidestoneAccessibilityDescriptor.nextMilestoneProgress(from: 0.0, forward: true), 0.50, accuracy: 0.001)
        XCTAssertEqual(TidestoneAccessibilityDescriptor.nextMilestoneProgress(from: 0.50, forward: true), 0.90, accuracy: 0.001)
        XCTAssertEqual(TidestoneAccessibilityDescriptor.nextMilestoneProgress(from: 0.90, forward: true), 0.90, accuracy: 0.001)
        XCTAssertEqual(TidestoneAccessibilityDescriptor.nextMilestoneProgress(from: 0.90, forward: false), 0.50, accuracy: 0.001)
        XCTAssertEqual(TidestoneAccessibilityDescriptor.nextMilestoneProgress(from: 0.50, forward: false), 0.0, accuracy: 0.001)

        // 3. Dynamic Type AX1-AX5 zero-truncation breakpoints & natural pebble column adaptation
        XCTAssertFalse(TidestoneAccessibilityDescriptor.usesStackedAccessibilityLayout(for: .large))
        XCTAssertFalse(TidestoneAccessibilityDescriptor.usesStackedAccessibilityLayout(for: .xxxLarge))
        XCTAssertTrue(TidestoneAccessibilityDescriptor.usesStackedAccessibilityLayout(for: .accessibility1))
        XCTAssertTrue(TidestoneAccessibilityDescriptor.usesStackedAccessibilityLayout(for: .accessibility5))

        XCTAssertEqual(TidestoneAccessibilityDescriptor.naturalPebbleColumnCount(for: .large), 6)
        XCTAssertEqual(TidestoneAccessibilityDescriptor.naturalPebbleColumnCount(for: .xxLarge), 3)
        XCTAssertEqual(TidestoneAccessibilityDescriptor.naturalPebbleColumnCount(for: .accessibility1), 3)
        XCTAssertEqual(TidestoneAccessibilityDescriptor.naturalPebbleColumnCount(for: .accessibility3), 2)
        XCTAssertEqual(TidestoneAccessibilityDescriptor.naturalPebbleColumnCount(for: .accessibility5), 2)

        // 4. Increased Contrast & Reduce Transparency clarity policy
        XCTAssertGreaterThan(
            StorybookSurfaceClarityPolicy.borderLineWidth(isActive: false, reduceTransparency: false, increasedContrast: true),
            StorybookSurfaceClarityPolicy.borderLineWidth(isActive: false, reduceTransparency: false, increasedContrast: false)
        )
        XCTAssertFalse(StorybookSurfaceClarityPolicy.showsTranslucentTintWash(reduceTransparency: true))
    }

    func testAcousticRouteLifecycleStateMachineTransitions() {
        var sm = AcousticRouteLifecycleStateMachine()
        XCTAssertEqual(sm.state, .idle)
        XCTAssertFalse(sm.isAudioBlocked)

        // 1. Start playback -> system interruption (phone call) preserves bed -> ends with shouldResume
        XCTAssertEqual(sm.transition(on: .userStart), [.startEngine])
        XCTAssertEqual(sm.state, .playing)

        let beganActions = sm.transition(on: .systemInterruptionBegan)
        XCTAssertEqual(beganActions, [.suspendEnginePreserveBed, .notifyUIInterrupted])
        XCTAssertEqual(sm.state, .interrupted(resumeEligible: true))
        XCTAssertTrue(sm.isAudioBlocked)

        // Idempotent duplicate interruption began (e.g. AVAudioSession interruption + didBecomeInactive)
        XCTAssertTrue(sm.transition(on: .systemInterruptionBegan).isEmpty)

        let resumeActions = sm.transition(on: .systemInterruptionEnded(shouldResume: true))
        XCTAssertEqual(resumeActions, [.resumeWithFadeIn, .notifyUIResumed])
        XCTAssertEqual(sm.state, .playing)
        XCTAssertFalse(sm.isAudioBlocked)

        // 2. Interruption ending with shouldResume: false silences and stops cleanly
        _ = sm.transition(on: .systemInterruptionBegan)
        let stopActions = sm.transition(on: .systemInterruptionEnded(shouldResume: false))
        XCTAssertEqual(stopActions, [.silenceAndStop])
        XCTAssertEqual(sm.state, .idle)

        // 3. Headphone unplug immediately silences & stops without auto-resuming onto speaker
        _ = sm.transition(on: .userStart)
        let unplugActions = sm.transition(on: .routeOldDeviceUnavailable)
        XCTAssertEqual(unplugActions, [.silenceAndStop, .notifyUIInterrupted])
        XCTAssertEqual(sm.state, .pausedByRouteRemoval)

        // Plugging headphones back in while paused does NOT unexpectedly auto-start playback
        XCTAssertTrue(sm.transition(on: .routeNewDeviceAvailable).isEmpty)
        XCTAssertEqual(sm.state, .pausedByRouteRemoval)

        // Plugging headphones in while actively playing seamlessly rebuilds graph
        _ = sm.transition(on: .userStart)
        XCTAssertEqual(sm.transition(on: .routeNewDeviceAvailable), [.rebuildGraphIfRunning])
        XCTAssertEqual(sm.state, .playing)

        // 4. Half-duplex hum recording handoff suspends playback then fades back in
        XCTAssertEqual(sm.transition(on: .recordingBegan), [.silenceAndStop])
        XCTAssertTrue(sm.isSuspendedForRecording)
        XCTAssertEqual(sm.transition(on: .recordingEnded(resumePlayback: true)), [.resumeWithFadeIn])
        XCTAssertEqual(sm.state, .playing)
        XCTAssertFalse(sm.isSuspendedForRecording)

        // 5. Background low-power policy: playing stays alive in background; idle deactivates session
        XCTAssertTrue(sm.transition(on: .sceneDidEnterBackground).isEmpty)
        XCTAssertEqual(sm.state, .playing)

        _ = sm.transition(on: .userPause)
        XCTAssertEqual(sm.transition(on: .sceneDidEnterBackground), [.silenceAndStop, .deactivateSession])
        XCTAssertEqual(sm.state, .backgroundIdle)
        XCTAssertTrue(sm.transition(on: .sceneDidBecomeActive).isEmpty)
        XCTAssertEqual(sm.state, .idle)

        // 6. Media services reset while playing tears down cleanly and notifies UI
        _ = sm.transition(on: .userStart)
        XCTAssertEqual(sm.transition(on: .mediaServicesReset), [.silenceAndStop, .notifyUIInterrupted])
        XCTAssertEqual(sm.state, .idle)
    }

    func testRealTimeAudioContinuityGuardAndSampleRateHardening() throws {
        let synth = FeltPianoSynth()
        let metrics = try synth.verifyRealTimeContinuityAndSampleRateHardening()
        XCTAssertTrue(metrics.allFinite, "Contention decay and 44.1/48kHz renders must emit strictly finite samples")
        XCTAssertLessThan(metrics.maxContentionStepDelta, 0.06, "Exponential contention decay must avoid harsh zero-step click")
        XCTAssertLessThan(metrics.contentionTailAmplitude, 0.005, "128-frame contention decay must settle cleanly toward silence")
        XCTAssertGreaterThan(metrics.peak44k, 0.01, "44.1 kHz render must be audible")
        XCTAssertLessThan(metrics.peak44k, 0.98, "44.1 kHz render must never clip")
        XCTAssertGreaterThan(metrics.peak48k, 0.01, "48.0 kHz render must be audible")
        XCTAssertLessThan(metrics.peak48k, 0.98, "48.0 kHz render must never clip")
        XCTAssertGreaterThan(metrics.sampleRateParityRatio, 0.55)
        XCTAssertLessThan(metrics.sampleRateParityRatio, 1.80)
    }

    func testColdStartPrewarmAndFullReleaseInvariants() {
        // 1. Background LUT prewarm is idempotent and yields full 320x224 finite table
        IntertidalTopographyLUT.prewarmIfNeeded()
        let lut = IntertidalTopographyLUT.shared
        XCTAssertEqual(lut.width, 320)
        XCTAssertEqual(lut.height, 224)
        XCTAssertEqual(lut.elevations.count, 320 * 224)
        XCTAssertEqual(lut.reliefSlopes.count, 320 * 224)
        XCTAssertTrue(lut.elevations.allSatisfy { $0.isFinite && $0 >= 0.0 && $0 <= 1.0 })
        XCTAssertTrue(lut.reliefSlopes.allSatisfy { $0.isFinite })

        // 2. Boundary & NaN resilience for intertidal water elevation and stage classification
        for probe in [-0.5, 0.0, 0.38, 0.50, 0.82, 1.0, 1.5, Double.nan] {
            let w = IntertidalTerrainField.waterElevation(forEbbProgress: probe)
            XCTAssertTrue(w.isFinite && w >= 0.16 && w <= 0.80)
            let stage = TidestoneStage.from(ebbProgress: probe)
            XCTAssertTrue((1...3).contains(stage.exposedStoneCount))
        }
    }

    func testMeadowSkylightVectorSceneAndOriginalBrandIdentity() {
        // 1. Parabolic sun/moon arc travels left -> midday apex -> right cleanly
        let morningSun = MeadowSkylightScene.celestialCenter(forProgress: 0.0)
        let middaySun = MeadowSkylightScene.celestialCenter(forProgress: 0.5)
        let duskSun = MeadowSkylightScene.celestialCenter(forProgress: 1.0)
        XCTAssertLessThan(morningSun.x, middaySun.x)
        XCTAssertLessThan(middaySun.x, duskSun.x)
        XCTAssertLessThan(middaySun.y, morningSun.y)
        XCTAssertLessThan(middaySun.y, duskSun.y)

        // 2. Smooth 3-layer hillside depth ordering across full viewport width
        for step in 0...20 {
            let u = Double(step) / 20.0
            let farV = MeadowSkylightScene.farMountainV(u: u)
            let midV = MeadowSkylightScene.midHillV(u: u)
            let foreV = MeadowSkylightScene.foreMeadowV(u: u)
            XCTAssertLessThan(farV, midV)
            XCTAssertLessThan(midV, foreV)
        }

        // 3. Atmosphere color progression: morning clear -> amber dusk first stars -> starry crescent night & OLED black
        let atmMorning = MeadowSkylightScene.atmosphere(forProgress: 0.05, style: .dayPaper)
        let atmDusk = MeadowSkylightScene.atmosphere(forProgress: 0.95, style: .dayPaper)
        let atmNight = MeadowSkylightScene.atmosphere(forProgress: 0.50, style: .nightBasalt)
        let atmAmber = MeadowSkylightScene.atmosphere(forProgress: 0.50, style: .oledAmber)
        XCTAssertEqual(atmMorning.starOpacity, 0.0, accuracy: 0.001)
        XCTAssertGreaterThan(atmDusk.starOpacity, 0.40)
        XCTAssertFalse(atmMorning.isCrescentMoon)
        XCTAssertTrue(atmNight.isCrescentMoon)
        XCTAssertTrue(atmAmber.isCrescentMoon)
        XCTAssertEqual(atmAmber.skyZenith, MeadowSkylightScene.RGB(hex: 0x000000))

        // 4. Zero legacy Tidestone / 石候 brand leakage in user-facing Stage and Mode titles
        for stage in TidestoneStage.allCases {
            XCTAssertFalse(stage.title.contains("石候"))
            XCTAssertFalse(stage.title.contains("Tidestone"))
            XCTAssertFalse(stage.readingCaption.contains("孤礁"))
        }
        for mode in TidestoneMode.allCases {
            XCTAssertFalse(mode.title.contains("石候"))
            XCTAssertFalse(mode.title.contains("Tidestone"))
        }
    }

    func testMeadowGouacheMicroLifeAndFireflyDeterminism() {
        // 1. Asynchronous blinking openness stays bounded [0, 1], dips cleanly during blink window, and handles NaN
        XCTAssertEqual(MeadowSkylightScene.blinkFactor(at: 1.2, period: 4.6, phaseOffset: 0.0), 1.0, accuracy: 0.0001)
        let midBlink = MeadowSkylightScene.blinkFactor(at: 4.49, period: 4.6, phaseOffset: 0.0)
        XCTAssertLessThan(midBlink, 0.25)
        XCTAssertGreaterThanOrEqual(midBlink, 0.0)
        XCTAssertEqual(MeadowSkylightScene.blinkFactor(at: .nan, period: 4.6, phaseOffset: 0.0), 1.0, accuracy: 0.0001)

        // 2. Meadow fireflies stay off in morning/midday, bloom smoothly at amber dusk, and glow gently at night/OLED
        XCTAssertEqual(MeadowSkylightScene.fireflyIntensity(forProgress: 0.15, style: .dayPaper), 0.0, accuracy: 0.0001)
        XCTAssertGreaterThan(MeadowSkylightScene.fireflyIntensity(forProgress: 0.95, style: .dayPaper), 0.65)
        XCTAssertGreaterThan(MeadowSkylightScene.fireflyIntensity(forProgress: 0.50, style: .nightBasalt), 0.75)
        XCTAssertGreaterThan(MeadowSkylightScene.fireflyIntensity(forProgress: 0.50, style: .oledAmber), 0.40)
        XCTAssertEqual(MeadowSkylightScene.deterministicFireflies.count, 9)

        // 3. Gouache cloud sunlit rim is always brighter than cloud belly across all 3 optical palettes
        for style in TidestonePaletteStyle.allCases {
            let atm = MeadowSkylightScene.atmosphere(forProgress: 0.50, style: style)
            XCTAssertGreaterThanOrEqual(atm.cloudRim.luminance, atm.cloudBody.luminance)
        }
    }

    func testNightLampOLEDKinematicsAndScrubDetents() {
        // 1. 4-minute OLED burn-in Lissajous drift stays strictly within sub-pixel bounds and handles NaN
        for t in [0.0, 45.0, 120.0, 187.0, 240.0] {
            let drift = NightLampKinematics.oledBurnInOffset(at: t)
            XCTAssertLessThanOrEqual(abs(drift.width), 2.25)
            XCTAssertLessThanOrEqual(abs(drift.height), 1.65)
        }
        XCTAssertEqual(NightLampKinematics.oledBurnInOffset(at: .nan), .zero)

        // 2. Ember core breathing scale stays calm (0.88...1.12) when playing and neutral (1.0) when paused
        XCTAssertEqual(NightLampKinematics.emberBreathScale(at: 1.5, isPlaying: false), 1.0, accuracy: 0.0001)
        let playingScale = NightLampKinematics.emberBreathScale(at: 1.5, isPlaying: true)
        XCTAssertGreaterThanOrEqual(playingScale, 0.88)
        XCTAssertLessThanOrEqual(playingScale, 1.12)

        // 3. Discrete 0.5 Hz blind-sweep detent quantization
        XCTAssertEqual(NightLampKinematics.scrubDetentIndex(forBeatHz: 5.5), 11)
        XCTAssertEqual(NightLampKinematics.scrubDetentIndex(forBeatHz: 6.0), 12)
        XCTAssertEqual(NightLampKinematics.scrubDetentIndex(forBeatHz: .nan), 0)
    }

    func testKeepsakeGalleryNoteEditingPersistenceAndClamping() throws {
        let suiteName = "app.chimmo.tests.keepsake.s13.\(UUID().uuidString)"
        let defs = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defs.removePersistentDomain(forName: suiteName) }

        let store = ResonanceStatsStore(preferences: defs)
        let t0 = Date(timeIntervalSince1970: 1_800_050_000)
        let original = ResonanceStatsStore.TidestonePostcardRecord(
            createdAt: t0,
            modeRawValue: TidestoneMode.focus.rawValue,
            ebbProgress: 0.64,
            durationMinutes: 25,
            washRawValue: AcousticWashKind.breezePink.rawValue,
            soundTitle: "山风 · 萨蒂",
            inscription: "初稿手记",
            isNight: false
        )
        store.recordPostcardImprint(original)

        // 1. Editing note trims whitespace, clamps to 80 chars, and preserves immutable metadata
        let longNote = "  " + String(repeating: "风", count: 95) + "\n"
        let updated = try XCTUnwrap(store.updatePostcardInscription(id: original.id, inscription: longNote))
        XCTAssertEqual(updated.id, original.id)
        XCTAssertEqual(updated.inscription.count, 80)
        XCTAssertEqual(updated.ebbProgress, 0.64, accuracy: 0.0001)
        XCTAssertEqual(updated.washRawValue, AcousticWashKind.breezePink.rawValue)
        XCTAssertEqual(updated.createdAt.timeIntervalSince1970, t0.timeIntervalSince1970, accuracy: 0.1)

        // 2. Persists across fresh ResonanceStatsStore reload & returns nil on unknown ID
        let reloaded = ResonanceStatsStore(preferences: defs)
        XCTAssertEqual(reloaded.snapshot.savedPostcards.first?.inscription.count, 80)
        XCTAssertNil(reloaded.updatePostcardInscription(id: "nonexistent-id", inscription: "测试"))

        // 3. Re-exporting edited keepsake produces exact 1200x1540 image
        #if canImport(UIKit)
        let spec = ResonanceCardExporter.TidestonePostcardSpec(
            mode: updated.mode,
            ebbProgress: updated.ebbProgress,
            durationMinutes: updated.durationMinutes,
            completedCycles: 1,
            washKind: updated.washKind,
            activeSoundTitle: updated.soundTitle,
            inscription: updated.inscription,
            isNight: updated.isNight,
            generatedDate: updated.createdAt
        )
        let img = ResonanceCardExporter.buildTidestonePostcardImage(spec: spec)
        XCTAssertEqual(img.size.width * img.scale, 1200.0, accuracy: 0.5)
        XCTAssertEqual(img.size.height * img.scale, 1540.0, accuracy: 0.5)
        #endif
    }

    func testWidgetSkylightPaletteAndZeroLegacyWidgetLeaks() {
        // 1. All 3 Skylight stages expose clean calm readings without legacy reef/maritime terms
        for stage in TidestoneStage.allCases {
            XCTAssertFalse(stage.compactReading.isEmpty)
            XCTAssertFalse(stage.compactReading.contains("礁"))
            XCTAssertFalse(stage.compactReading.contains("潮"))
        }

        // 2. Day, Night, and OLED Amber palettes preserve distinct mount/sky luminance separation
        let day = TidestonePrintColors(style: .dayPaper)
        let night = TidestonePrintColors(style: .nightBasalt)
        let oled = TidestonePrintColors(style: .oledAmber)
        XCTAssertNotEqual(day.mountPaperHex, night.mountPaperHex)
        XCTAssertEqual(oled.plateSkyHex, 0x000000)

        // 3. Shared state status badges stay clean across all 3 modes
        let t0 = Date(timeIntervalSince1970: 1_800_100_000)
        for mode in TidestoneMode.allCases {
            let st = TidestoneSharedState(mode: mode, phase: .idle, isPlayingAudio: false)
            let badge = st.statusBadgeText(at: t0)
            XCTAssertFalse(badge.isEmpty)
            XCTAssertFalse(badge.contains("石候"))
            XCTAssertFalse(badge.contains("礁"))
        }
    }

    func testZenPrairieWindDepressionFoothillsAndBotanicalLayers() {
        // 1. 5-plane prairie topography preserves strict front-to-back vertical ordering across full viewport width
        for step in 0...25 {
            let u = Double(step) / 25.0
            let farV = MeadowSkylightScene.farMountainV(u: u)
            let footV = MeadowSkylightScene.foothillV(u: u)
            let midV = MeadowSkylightScene.midHillV(u: u)
            let foreV = MeadowSkylightScene.foreMeadowV(u: u)
            XCTAssertLessThan(farV, footV, "Far mountain must sit above secondary foothills at u=\(u)")
            XCTAssertLessThan(footV, midV, "Secondary foothills must sit above mid pasture hill at u=\(u)")
            XCTAssertLessThan(midV, foreV, "Mid pasture hill must sit above foreground meadow knoll at u=\(u)")
        }

        // 2. Travelling prairie wind depression ("风吹草低见牛羊") stays bounded [0.08, 1.0], propagates across u/time, and handles NaN
        let calmIdle = MeadowSkylightScene.windDepression(u: 0.68, phaseTime: 0.0, isPlaying: false, wash: .breezePink)
        XCTAssertGreaterThanOrEqual(calmIdle, 0.08)
        XCTAssertLessThanOrEqual(calmIdle, 1.0)

        let nanSafe = MeadowSkylightScene.windDepression(u: .nan, phaseTime: .nan, isPlaying: true, wash: .breezePink)
        XCTAssertTrue(nanSafe.isFinite && nanSafe >= 0.08 && nanSafe <= 1.0)

        var breezePeak = 0.0
        var mistPeak = 0.0
        var breezeMin = 1.0
        for tick in 0...24 {
            let t = Double(tick) * 0.25
            let b = MeadowSkylightScene.windDepression(u: 0.70, phaseTime: t, isPlaying: true, wash: .breezePink)
            let m = MeadowSkylightScene.windDepression(u: 0.70, phaseTime: t, isPlaying: true, wash: .mistWhite)
            XCTAssertGreaterThanOrEqual(b, 0.08)
            XCTAssertLessThanOrEqual(b, 1.0)
            breezePeak = max(breezePeak, b)
            breezeMin = min(breezeMin, b)
            mistPeak = max(mistPeak, m)
        }
        XCTAssertGreaterThan(breezePeak - breezeMin, 0.35, "Travelling prairie gust must visibly depress tall grass over time")
        XCTAssertGreaterThan(breezePeak, mistPeak, "Mountain breeze wash must bow prairie grass deeper than calm mist")

        // 3. 76 deterministic 2-layer prairie stalks & feathery reed plumes + 12 drifting seed-down wisps
        let blades = MeadowSkylightScene.deterministicPrairieBlades
        XCTAssertEqual(blades.count, 76)
        let foreCount = blades.filter(\.isForeground).count
        let backCount = blades.count - foreCount
        let plumeCount = blades.filter(\.hasReedPlume).count
        XCTAssertGreaterThan(foreCount, 40)
        XCTAssertGreaterThan(backCount, 20)
        XCTAssertGreaterThan(plumeCount, 15)
        XCTAssertTrue(blades.allSatisfy { $0.u >= 0.02 && $0.u <= 0.98 && $0.heightNorm > 0.05 })

        let seeds = MeadowSkylightScene.deterministicDriftSeeds
        XCTAssertEqual(seeds.count, 12)
        XCTAssertTrue(seeds.allSatisfy { $0.u > 0.0 && $0.u < 1.0 && $0.v > 0.40 && $0.v < 0.85 && $0.speed > 0.0 })
    }

    func testFullScreenZenAutoHideIntervalAndLibraryConsistency() {
        // 1. Full-screen Zen mode auto-dissolves HUD cleanly after 4.0 seconds of inactivity
        XCTAssertEqual(TidestoneDeskLayoutMetrics.autoHideIntervalSeconds, 4.0, accuracy: 0.001)

        // 2. Sound Library open-vellum catalog invariants (6 filters, 28 works, presets & capsules populated)
        XCTAssertEqual(AcousticLibraryView.LibraryFilter.allCases.count, 6)
        for filter in AcousticLibraryView.LibraryFilter.allCases {
            XCTAssertFalse(filter.label.isEmpty, "Library filter \(filter.rawValue) must expose localized label")
        }
        XCTAssertEqual(SpecimenLibrary.all.count, 40)
        XCTAssertFalse(ResonancePreset.all.isEmpty)
        XCTAssertFalse(FrissonCapsule.all.isEmpty)
    }

    func testFinalADABlindAuditZenPurityAndAccessibilityMetrics() {
        // 1. All 3 skylight stages round-trip deterministically from representative progress
        for stage in TidestoneStage.allCases {
            XCTAssertEqual(TidestoneStage.from(ebbProgress: stage.representativeProgress), stage)
            XCTAssertFalse(stage.readingCaption.isEmpty)
            XCTAssertFalse(stage.readingCaption.contains("石候"))
            XCTAssertFalse(stage.readingCaption.contains("Tidestone"))
        }

        // 2. Calm Technology four pillars remain complete and brand-pure
        XCTAssertEqual(CalmAestheticPillar.all.count, 4)
        for pillar in CalmAestheticPillar.all {
            XCTAssertFalse(pillar.chineseTitle.isEmpty)
            XCTAssertFalse(pillar.englishTitle.isEmpty)
            XCTAssertFalse(pillar.essence.contains("石候"))
            XCTAssertFalse(pillar.essence.contains("孤礁"))
        }

        // 3. All 6 natural washes and 3 core modes expose non-empty localized titles
        XCTAssertEqual(AcousticWashKind.allCases.count, 6)
        XCTAssertTrue(AcousticWashKind.allCases.allSatisfy { !$0.title.isEmpty && !$0.iconName.isEmpty })
        XCTAssertEqual(TidestoneMode.allCases.count, 3)
        XCTAssertTrue(TidestoneMode.allCases.allSatisfy { !$0.title.isEmpty && !$0.shortTitle.isEmpty })

        // 4. Minimum HIG hit target constant meets Apple 44pt accessibility floor
        XCTAssertGreaterThanOrEqual(ChimmoAffordance.minHitTarget, 44.0)
    }

    func testPhaseIIIMosshiCeladonFullRepertoireUnifiedPickerAndFullBleedLockArtwork() throws {
        let suiteName = "app.chimmo.tests.phase3.\(UUID().uuidString)"
        let defs = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defs.removePersistentDomain(forName: suiteName) }

        let vm = ResonanceViewModel(preferences: defs, enableSystemNowPlaying: false)

        // 1. All 40 works are complete multi-section chamber arrangements (>= 50s) with formatted duration & short titles
        XCTAssertEqual(SpecimenLibrary.all.count, 40)
        for doc in SpecimenLibrary.all {
            XCTAssertGreaterThanOrEqual(doc.totalDuration, 50.0)
            XCTAssertFalse(doc.formattedDurationLabel.isEmpty)
            XCTAssertFalse(doc.shortDisplayTitle.isEmpty)
            XCTAssertFalse(doc.composerBadgeLabel.isEmpty)
            XCTAssertTrue(doc.notes.allSatisfy { (-2...2).contains($0.octaveOffset) })
        }

        // 2. Unified Home / Full-Screen / Library music selection & track cycling across all 40 works
        vm.setMusicLevel(0.0, autoStart: false)
        let targetDoc = try XCTUnwrap(SpecimenLibrary.all.first(where: { $0.specimenKey == "chopin_raindrop" }))
        vm.selectAmbientMusicSpecimen(targetDoc, autoStart: false)
        XCTAssertEqual(vm.selectedSpecimenKey, "chopin_raindrop")
        XCTAssertEqual(vm.currentAmbientSpecimen.id, targetDoc.id)
        XCTAssertGreaterThan(vm.musicLevel, 0.02)

        let prevIndex = vm.selectedMusicIndex
        vm.cycleMusicTrack(step: 1)
        XCTAssertNotEqual(vm.selectedSpecimenKey, "chopin_raindrop")
        XCTAssertNotEqual(vm.selectedMusicIndex, prevIndex)
        vm.pauseResonancePlayback()

        // 3. Favorite specimen persistence across store reloads
        vm.stats.toggleFavoriteSpecimen("debussy_clair")
        XCTAssertTrue(vm.stats.isFavoriteSpecimen("debussy_clair"))
        let reloadedStore = ResonanceStatsStore(preferences: defs)
        XCTAssertTrue(reloadedStore.isFavoriteSpecimen("debussy_clair"))

        // 4. 1024x1024 full-bleed Lock Screen meadow artwork (zero mat border)
        #if canImport(UIKit)
        let hiResLock = NowPlayingResonanceController.renderLockscreenArtwork(
            size: CGSize(width: 1024, height: 1024),
            accentHex: 0x216E61,
            isNight: false,
            ebbProgress: 0.42,
            wash: .breezePink
        )
        XCTAssertEqual(hiResLock.size.width * hiResLock.scale, 1024.0, accuracy: 0.5)
        XCTAssertEqual(hiResLock.size.height * hiResLock.scale, 1024.0, accuracy: 0.5)
        #endif
    }

    func testPhaseIVAdaptivePolyphonySpecimenSeekingLiveActivitySyncAndCeladonKeepsakes() throws {
        // 1. Short phrases (<= 14s) preserve classic 4-span harmonization while full-length 40 works get continuous measure-aligned chord phrasing
        let shortPhrase = MelodyDocument(
            title: "Short Phrase",
            subtitle: "4-Bar Test",
            rootMIDI: 60,
            scaleMode: .brightMajor,
            estimatedBPM: 72.0,
            notes: [
                NoteBead(degree: 1, octaveOffset: 0, rawOnset: 0.0, rawDuration: 2.0),
                NoteBead(degree: 3, octaveOffset: 0, rawOnset: 3.0, rawDuration: 2.0),
                NoteBead(degree: 5, octaveOffset: 0, rawOnset: 6.0, rawDuration: 2.0),
                NoteBead(degree: 1, octaveOffset: 0, rawOnset: 9.0, rawDuration: 2.5)
            ]
        )
        XCTAssertEqual(TheoryLensEngine.buildChordSpans(document: shortPhrase, preset: .autoMatch).count, 4)

        for doc in SpecimenLibrary.all {
            let spans = TheoryLensEngine.buildChordSpans(document: doc, preset: .autoMatch)
            XCTAssertGreaterThanOrEqual(spans.count, 12, "Full-length piece \(doc.title) must have continuous measure-level chord phrasing")
            XCTAssertLessThanOrEqual(spans.count, 44)
            let firstSpan = try XCTUnwrap(spans.first)
            let lastSpan = try XCTUnwrap(spans.last)
            XCTAssertEqual(firstSpan.startTime, 0.0, accuracy: 0.001)
            XCTAssertEqual(lastSpan.endTime, doc.totalDuration, accuracy: 0.01)
            for idx in 0..<spans.count {
                let dur = spans[idx].endTime - spans[idx].startTime
                XCTAssertGreaterThan(dur, 1.2)
                XCTAssertLessThanOrEqual(dur, 6.0, "Chord span in \(doc.title) must never leave 15s dead harmonic gaps")
                if idx > 0 {
                    XCTAssertEqual(spans[idx].startTime, spans[idx - 1].endTime, accuracy: 0.001)
                }
            }
        }

        // 2. Interactive specimen audition seeking & clamping (supports Lock Screen scrubbing & picker slider)
        let suiteName = "app.chimmo.tests.phase4.\(UUID().uuidString)"
        let defs = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defs.removePersistentDomain(forName: suiteName) }

        let vm = ResonanceViewModel(preferences: defs, enableSystemNowPlaying: false)
        let claire = try XCTUnwrap(SpecimenLibrary.all.first(where: { $0.specimenKey == "debussy_clair" }))
        vm.startSpecimenAudition(claire, startOffsetSeconds: 24.5)
        XCTAssertTrue(vm.isSpecimenPlaying)
        XCTAssertEqual(vm.specimenElapsedSeconds, 24.5, accuracy: 0.5)

        vm.seekSpecimenAudition(to: 42.0)
        XCTAssertTrue(vm.isSpecimenPlaying)
        XCTAssertEqual(vm.specimenElapsedSeconds, 42.0, accuracy: 0.5)

        vm.seekSpecimenAudition(to: .nan)
        XCTAssertEqual(vm.specimenElapsedSeconds, 0.0, accuracy: 0.5)

        vm.seekSpecimenAudition(to: 9999.0)
        XCTAssertLessThanOrEqual(vm.specimenElapsedSeconds, claire.totalDuration)
        vm.stopSpecimenPlayback()
        XCTAssertFalse(vm.isSpecimenPlaying)

        // 3. Live Activity ContentState round-trips manualScrubProgress & isNightAppearance (zero Day/Night sun-vs-moon mismatch)
        let sourceShared = TidestoneSharedState(
            mode: .focus,
            phase: .idle,
            focusMinutes: 25,
            restMinutes: 5,
            pomodoroCycleIndex: 1,
            completedTidesToday: 2,
            phaseStartEpoch: nil,
            phaseDurationSeconds: 1500.0,
            pausedProgress: 0.46,
            manualScrubProgress: 0.54,
            washRawValue: TidestoneWashDescriptor.kilnOvertone.rawValue,
            isPlayingAudio: false,
            isNightAppearance: false
        )
        XCTAssertFalse(sourceShared.isNightAppearance)
        XCTAssertEqual(sourceShared.manualScrubProgress, 0.54, accuracy: 0.001)
        #if canImport(ActivityKit)
        let contentDay = TidestoneActivityAttributes.ContentState(from: sourceShared)
        let sharedDay = contentDay.asSharedState
        XCTAssertFalse(sharedDay.isNightAppearance)
        XCTAssertEqual(sharedDay.manualScrubProgress, 0.54, accuracy: 0.001)
        XCTAssertEqual(sharedDay.ebbProgress(at: Date(timeIntervalSince1970: 1_800_000_810)), 0.54, accuracy: 0.001)
        #endif

        // 4. Canvas v3.0 distant prairie sky birds & close-foreground parallax reeds invariants + Mint-Celadon exporters
        XCTAssertEqual(MeadowSkylightScene.deterministicSkyBirds.count, 3)
        XCTAssertEqual(MeadowSkylightScene.deterministicForeFramingReeds.count, 6)

        #if canImport(UIKit)
        for night in [false, true] {
            let card = ResonanceCardExporter.buildCardImage(
                spec: .init(
                    band: .alpha,
                    beatHz: 10.0,
                    carrierHz: 174.0,
                    washKind: .breezePink,
                    presetTitle: "山风 · 月光",
                    totalMinutes: 25,
                    isNight: night
                )
            )
            XCTAssertEqual(card.size.width * card.scale, 1080.0, accuracy: 0.5)
            XCTAssertEqual(card.size.height * card.scale, 1350.0, accuracy: 0.5)
        }
        #endif
    }

    func testPhaseVWidgetExplicitAppearanceResolutionAndBackwardCompatibleDecoding() throws {
        // 1. Explicit Day override wins even on dark wallpaper / dark host scheme; Explicit Night wins on light scheme; Auto follows host
        let explicitDay = TidestoneSharedState(isNightAppearance: false, appearanceModeRaw: "day")
        XCTAssertFalse(explicitDay.resolvedWidgetIsNight(systemIsDark: false))
        XCTAssertFalse(explicitDay.resolvedWidgetIsNight(systemIsDark: true))

        let explicitNight = TidestoneSharedState(isNightAppearance: true, appearanceModeRaw: "night")
        XCTAssertTrue(explicitNight.resolvedWidgetIsNight(systemIsDark: false))
        XCTAssertTrue(explicitNight.resolvedWidgetIsNight(systemIsDark: true))

        let autoTheme = TidestoneSharedState(isNightAppearance: false, appearanceModeRaw: "auto")
        XCTAssertFalse(autoTheme.resolvedWidgetIsNight(systemIsDark: false))
        XCTAssertTrue(autoTheme.resolvedWidgetIsNight(systemIsDark: true))

        let sanitizedInvalid = TidestoneSharedState(isNightAppearance: false, appearanceModeRaw: "unexpected_raw")
        XCTAssertEqual(sanitizedInvalid.appearanceModeRaw, "auto")

        // 2. Legacy v3.0 JSON payloads without `appearanceModeRaw` decode seamlessly without data loss
        let legacyDayJSON = Data("""
        {"mode":"focus","phase":"idle","focusMinutes":25,"restMinutes":5,"pomodoroCycleIndex":1,"totalPomodoroCycles":4,"completedTidesToday":1,"phaseDurationSeconds":1500,"pausedProgress":0,"manualScrubProgress":0.35,"washRawValue":"breezePink","bandRawValue":"alpha","isPlayingAudio":false,"isNightAppearance":false,"updatedAtEpoch":1800000000}
        """.utf8)
        let decodedLegacyDay = try JSONDecoder().decode(TidestoneSharedState.self, from: legacyDayJSON)
        XCTAssertEqual(decodedLegacyDay.appearanceModeRaw, "auto")
        XCTAssertEqual(decodedLegacyDay.manualScrubProgress, 0.35, accuracy: 0.001)

        let legacyNightJSON = Data("""
        {"mode":"whiteNoise","phase":"idle","focusMinutes":25,"restMinutes":5,"pomodoroCycleIndex":1,"totalPomodoroCycles":4,"completedTidesToday":0,"phaseDurationSeconds":1500,"pausedProgress":0,"manualScrubProgress":0.48,"washRawValue":"rainBrown","bandRawValue":"delta","isPlayingAudio":true,"isNightAppearance":true,"updatedAtEpoch":1800000100}
        """.utf8)
        let decodedLegacyNight = try JSONDecoder().decode(TidestoneSharedState.self, from: legacyNightJSON)
        XCTAssertEqual(decodedLegacyNight.appearanceModeRaw, "night")
        XCTAssertTrue(decodedLegacyNight.resolvedWidgetIsNight(systemIsDark: false))

        // 3. ActivityKit ContentState preserves `appearanceModeRaw` across round-trip conversion
        #if canImport(ActivityKit)
        let contentDay = TidestoneActivityAttributes.ContentState(from: explicitDay)
        XCTAssertEqual(contentDay.appearanceModeRaw, "day")
        XCTAssertEqual(contentDay.asSharedState.appearanceModeRaw, "day")
        XCTAssertFalse(contentDay.asSharedState.resolvedWidgetIsNight(systemIsDark: true))
        #endif

        // 4. All 12 circadian soundscape presets expose bounded finite 3-track acoustic balance signatures
        XCTAssertEqual(ResonancePreset.all.count, 12)
        for preset in ResonancePreset.all {
            let sig = preset.trioSignature
            XCTAssertTrue(sig.noise.isFinite && sig.noise >= 0.15 && sig.noise <= 0.98)
            XCTAssertTrue(sig.wave.isFinite && sig.wave >= 0.15 && sig.wave <= 0.98)
            XCTAssertTrue(sig.music.isFinite && sig.music >= 0.15 && sig.music <= 0.98)
        }
    }
}
