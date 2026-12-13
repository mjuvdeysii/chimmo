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

        let stone1Peak = IntertidalTerrainField.elevation(u: 0.27, v: 0.35)
        let stone2Peak = IntertidalTerrainField.elevation(u: 0.50, v: 0.55)
        let stone3Peak = IntertidalTerrainField.elevation(u: 0.69, v: 0.73)

        XCTAssertGreaterThan(stone1Peak, wFlood)
        XCTAssertLessThan(stone2Peak, wFlood)
        XCTAssertGreaterThan(stone2Peak, wHalf)
        XCTAssertLessThan(stone3Peak, wHalf)
        XCTAssertGreaterThan(stone3Peak, wStrand)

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

        XCTAssertEqual(vm.fullScreenLuminance, 1.0, accuracy: 0.001)
        vm.setFullScreenLuminance(0.02)
        XCTAssertEqual(vm.fullScreenLuminance, 0.15, accuracy: 0.001)
        vm.setFullScreenLuminance(1.4)
        XCTAssertEqual(vm.fullScreenLuminance, 1.0, accuracy: 0.001)
        vm.cycleFullScreenLuminancePreset()
        XCTAssertEqual(vm.fullScreenLuminance, 0.68, accuracy: 0.001)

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

        XCTAssertFalse(vm.isShowingRemainingTime)
        vm.toggleRevealRemainingTime()
        XCTAssertTrue(vm.isShowingRemainingTime)
        vm.toggleRevealRemainingTime()
        XCTAssertFalse(vm.isShowingRemainingTime)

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

        for kind in TidestoneMilestoneChimeKind.allCases {
            let res = try vm.synth.verifyTidalMilestoneChimeOffline(kind: kind, rootHz: 196.0)
            XCTAssertGreaterThan(res.peak, 0.02, "Milestone chime \(kind.rawValue) must render audible bounded wave")
            XCTAssertLessThan(res.peak, 0.98, "Milestone chime \(kind.rawValue) must never clip")
            XCTAssertEqual(res.afterStopEnvelope, .silent)
        }

        vm.handleDeepLink(TidestoneLinks.whiteNoise)
        XCTAssertEqual(vm.tidestoneMode, .whiteNoise)
        XCTAssertTrue(vm.isTidestoneFullScreenPresented)
        vm.pauseTidestoneSession()

        XCTAssertEqual(CalmAestheticPillar.all.count, 4)

        #if canImport(UIKit)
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

        XCTAssertEqual(IntertidalTopographyLUT.classifyWoodcutLayer(delta: -0.14, slope: 0.0), 0)
        XCTAssertEqual(IntertidalTopographyLUT.classifyWoodcutLayer(delta: -0.05, slope: 0.0), 1)
        XCTAssertEqual(IntertidalTopographyLUT.classifyWoodcutLayer(delta: -0.01, slope: 0.0), 2)
        XCTAssertEqual(IntertidalTopographyLUT.classifyWoodcutLayer(delta: 0.008, slope: 0.0), 3)
        XCTAssertEqual(IntertidalTopographyLUT.classifyWoodcutLayer(delta: 0.028, slope: 0.0), 4)
        XCTAssertEqual(IntertidalTopographyLUT.classifyWoodcutLayer(delta: 0.060, slope: 0.0), 5)
        XCTAssertEqual(IntertidalTopographyLUT.classifyWoodcutLayer(delta: 0.120, slope: 0.0), 6)
        XCTAssertEqual(IntertidalTopographyLUT.classifyWoodcutLayer(delta: 0.240, slope: 0.12), 7)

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

        let wn = TidestoneSharedState(mode: .whiteNoise, phase: .idle, isPlayingAudio: true)
        XCTAssertEqual(wn.widgetTimelineDates(from: t0).count, 2)
    }

    func testFullScreenDeskLayoutGoldenRatioAndOLEDAmberThreshold() {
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

        let nightNormal = TidestoneDeskLayoutMetrics.compute(
            viewportSize: CGSize(width: 430, height: 932),
            isNight: true,
            luminance: 0.68
        )
        XCTAssertFalse(nightNormal.isOLEDAmberActive)
        XCTAssertEqual(nightNormal.resolvedPaletteStyle, .nightBasalt)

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

        XCTAssertEqual(TidestoneDeskLayoutMetrics.dimmerDetentIndex(for: 0.15), 2)
        XCTAssertEqual(TidestoneDeskLayoutMetrics.dimmerDetentIndex(for: 0.40), 4)
        XCTAssertEqual(TidestoneDeskLayoutMetrics.dimmerDetentIndex(for: 1.00), 10)
        XCTAssertEqual(TidestoneDeskLayoutMetrics.dimmerDetentIndex(for: .nan), 10)
    }

    func testYINGen2QuietRoomFloorOctaveGuardAndRobustHumFundamental() throws {
        let det = YINvDSPPitchDetector()
        let sr = PitchContour.sampleRate
        let count = Int(sr * 1.0)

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

        store.recordResonanceSeconds(120, band: .alpha)
        store.resetAllStats()
        XCTAssertEqual(store.snapshot.totalMinutes, 0)
        XCTAssertEqual(store.snapshot.savedPostcards.count, 2)

        let reloaded = ResonanceStatsStore(preferences: defs)
        XCTAssertEqual(reloaded.snapshot.savedPostcards.count, 2)
        reloaded.deletePostcardRecord(id: rec2.id)
        XCTAssertEqual(reloaded.snapshot.savedPostcards.count, 1)
    }

    func testAccessibilitySpatialTideDescriptorMilestonesAndAX5LayoutMetrics() {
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

        XCTAssertEqual(TidestoneAccessibilityDescriptor.nextMilestoneProgress(from: 0.0, forward: true), 0.50, accuracy: 0.001)
        XCTAssertEqual(TidestoneAccessibilityDescriptor.nextMilestoneProgress(from: 0.50, forward: true), 0.90, accuracy: 0.001)
        XCTAssertEqual(TidestoneAccessibilityDescriptor.nextMilestoneProgress(from: 0.90, forward: true), 0.90, accuracy: 0.001)
        XCTAssertEqual(TidestoneAccessibilityDescriptor.nextMilestoneProgress(from: 0.90, forward: false), 0.50, accuracy: 0.001)
        XCTAssertEqual(TidestoneAccessibilityDescriptor.nextMilestoneProgress(from: 0.50, forward: false), 0.0, accuracy: 0.001)

        XCTAssertFalse(TidestoneAccessibilityDescriptor.usesStackedAccessibilityLayout(for: .large))
        XCTAssertFalse(TidestoneAccessibilityDescriptor.usesStackedAccessibilityLayout(for: .xxxLarge))
        XCTAssertTrue(TidestoneAccessibilityDescriptor.usesStackedAccessibilityLayout(for: .accessibility1))
        XCTAssertTrue(TidestoneAccessibilityDescriptor.usesStackedAccessibilityLayout(for: .accessibility5))

        XCTAssertEqual(TidestoneAccessibilityDescriptor.naturalPebbleColumnCount(for: .large), 6)
        XCTAssertEqual(TidestoneAccessibilityDescriptor.naturalPebbleColumnCount(for: .xxLarge), 3)
        XCTAssertEqual(TidestoneAccessibilityDescriptor.naturalPebbleColumnCount(for: .accessibility1), 3)
        XCTAssertEqual(TidestoneAccessibilityDescriptor.naturalPebbleColumnCount(for: .accessibility3), 2)
        XCTAssertEqual(TidestoneAccessibilityDescriptor.naturalPebbleColumnCount(for: .accessibility5), 2)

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

        XCTAssertEqual(sm.transition(on: .userStart), [.startEngine])
        XCTAssertEqual(sm.state, .playing)

        let beganActions = sm.transition(on: .systemInterruptionBegan)
        XCTAssertEqual(beganActions, [.suspendEnginePreserveBed, .notifyUIInterrupted])
        XCTAssertEqual(sm.state, .interrupted(resumeEligible: true))
        XCTAssertTrue(sm.isAudioBlocked)

        XCTAssertTrue(sm.transition(on: .systemInterruptionBegan).isEmpty)

        let resumeActions = sm.transition(on: .systemInterruptionEnded(shouldResume: true))
        XCTAssertEqual(resumeActions, [.resumeWithFadeIn, .notifyUIResumed])
        XCTAssertEqual(sm.state, .playing)
        XCTAssertFalse(sm.isAudioBlocked)

        _ = sm.transition(on: .systemInterruptionBegan)
        let stopActions = sm.transition(on: .systemInterruptionEnded(shouldResume: false))
        XCTAssertEqual(stopActions, [.silenceAndStop])
        XCTAssertEqual(sm.state, .idle)

        _ = sm.transition(on: .userStart)
        let unplugActions = sm.transition(on: .routeOldDeviceUnavailable)
        XCTAssertEqual(unplugActions, [.silenceAndStop, .notifyUIInterrupted])
        XCTAssertEqual(sm.state, .pausedByRouteRemoval)

        XCTAssertTrue(sm.transition(on: .routeNewDeviceAvailable).isEmpty)
        XCTAssertEqual(sm.state, .pausedByRouteRemoval)

        _ = sm.transition(on: .userStart)
        XCTAssertEqual(sm.transition(on: .routeNewDeviceAvailable), [.rebuildGraphIfRunning])
        XCTAssertEqual(sm.state, .playing)

        XCTAssertEqual(sm.transition(on: .recordingBegan), [.silenceAndStop])
        XCTAssertTrue(sm.isSuspendedForRecording)
        XCTAssertEqual(sm.transition(on: .recordingEnded(resumePlayback: true)), [.resumeWithFadeIn])
        XCTAssertEqual(sm.state, .playing)
        XCTAssertFalse(sm.isSuspendedForRecording)

        XCTAssertTrue(sm.transition(on: .sceneDidEnterBackground).isEmpty)
        XCTAssertEqual(sm.state, .playing)

        _ = sm.transition(on: .userPause)
        XCTAssertEqual(sm.transition(on: .sceneDidEnterBackground), [.silenceAndStop, .deactivateSession])
        XCTAssertEqual(sm.state, .backgroundIdle)
        XCTAssertTrue(sm.transition(on: .sceneDidBecomeActive).isEmpty)
        XCTAssertEqual(sm.state, .idle)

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
        IntertidalTopographyLUT.prewarmIfNeeded()
        let lut = IntertidalTopographyLUT.shared
        XCTAssertEqual(lut.width, 320)
        XCTAssertEqual(lut.height, 224)
        XCTAssertEqual(lut.elevations.count, 320 * 224)
        XCTAssertEqual(lut.reliefSlopes.count, 320 * 224)
        XCTAssertTrue(lut.elevations.allSatisfy { $0.isFinite && $0 >= 0.0 && $0 <= 1.0 })
        XCTAssertTrue(lut.reliefSlopes.allSatisfy { $0.isFinite })

        for probe in [-0.5, 0.0, 0.38, 0.50, 0.82, 1.0, 1.5, Double.nan] {
            let w = IntertidalTerrainField.waterElevation(forEbbProgress: probe)
            XCTAssertTrue(w.isFinite && w >= 0.16 && w <= 0.80)
            let stage = TidestoneStage.from(ebbProgress: probe)
            XCTAssertTrue((1...3).contains(stage.exposedStoneCount))
        }
    }

    func testMeadowSkylightVectorSceneAndOriginalBrandIdentity() {
        let morningSun = MeadowSkylightScene.celestialCenter(forProgress: 0.0)
        let middaySun = MeadowSkylightScene.celestialCenter(forProgress: 0.5)
        let duskSun = MeadowSkylightScene.celestialCenter(forProgress: 1.0)
        XCTAssertLessThan(morningSun.x, middaySun.x)
        XCTAssertLessThan(middaySun.x, duskSun.x)
        XCTAssertLessThan(middaySun.y, morningSun.y)
        XCTAssertLessThan(middaySun.y, duskSun.y)

        for step in 0...20 {
            let u = Double(step) / 20.0
            let farV = MeadowSkylightScene.farMountainV(u: u)
            let midV = MeadowSkylightScene.midHillV(u: u)
            let foreV = MeadowSkylightScene.foreMeadowV(u: u)
            XCTAssertLessThan(farV, midV)
            XCTAssertLessThan(midV, foreV)
        }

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
        XCTAssertEqual(MeadowSkylightScene.blinkFactor(at: 1.2, period: 4.6, phaseOffset: 0.0), 1.0, accuracy: 0.0001)
        let midBlink = MeadowSkylightScene.blinkFactor(at: 4.49, period: 4.6, phaseOffset: 0.0)
        XCTAssertLessThan(midBlink, 0.25)
        XCTAssertGreaterThanOrEqual(midBlink, 0.0)
        XCTAssertEqual(MeadowSkylightScene.blinkFactor(at: .nan, period: 4.6, phaseOffset: 0.0), 1.0, accuracy: 0.0001)

        XCTAssertEqual(MeadowSkylightScene.fireflyIntensity(forProgress: 0.15, style: .dayPaper), 0.0, accuracy: 0.0001)
        XCTAssertGreaterThan(MeadowSkylightScene.fireflyIntensity(forProgress: 0.95, style: .dayPaper), 0.65)
        XCTAssertGreaterThan(MeadowSkylightScene.fireflyIntensity(forProgress: 0.50, style: .nightBasalt), 0.75)
        XCTAssertGreaterThan(MeadowSkylightScene.fireflyIntensity(forProgress: 0.50, style: .oledAmber), 0.40)
        XCTAssertEqual(MeadowSkylightScene.deterministicFireflies.count, 9)

        for style in TidestonePaletteStyle.allCases {
            let atm = MeadowSkylightScene.atmosphere(forProgress: 0.50, style: style)
            XCTAssertGreaterThanOrEqual(atm.cloudRim.luminance, atm.cloudBody.luminance)
        }
    }

    func testNightLampOLEDKinematicsAndScrubDetents() {
        for t in [0.0, 45.0, 120.0, 187.0, 240.0] {
            let drift = NightLampKinematics.oledBurnInOffset(at: t)
            XCTAssertLessThanOrEqual(abs(drift.width), 2.25)
            XCTAssertLessThanOrEqual(abs(drift.height), 1.65)
        }
        XCTAssertEqual(NightLampKinematics.oledBurnInOffset(at: .nan), .zero)

        XCTAssertEqual(NightLampKinematics.emberBreathScale(at: 1.5, isPlaying: false), 1.0, accuracy: 0.0001)
        let playingScale = NightLampKinematics.emberBreathScale(at: 1.5, isPlaying: true)
        XCTAssertGreaterThanOrEqual(playingScale, 0.88)
        XCTAssertLessThanOrEqual(playingScale, 1.12)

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

        let longNote = "  " + String(repeating: "风", count: 95) + "\n"
        let updated = try XCTUnwrap(store.updatePostcardInscription(id: original.id, inscription: longNote))
        XCTAssertEqual(updated.id, original.id)
        XCTAssertEqual(updated.inscription.count, 80)
        XCTAssertEqual(updated.ebbProgress, 0.64, accuracy: 0.0001)
        XCTAssertEqual(updated.washRawValue, AcousticWashKind.breezePink.rawValue)
        XCTAssertEqual(updated.createdAt.timeIntervalSince1970, t0.timeIntervalSince1970, accuracy: 0.1)

        let reloaded = ResonanceStatsStore(preferences: defs)
        XCTAssertEqual(reloaded.snapshot.savedPostcards.first?.inscription.count, 80)
        XCTAssertNil(reloaded.updatePostcardInscription(id: "nonexistent-id", inscription: "测试"))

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
        for stage in TidestoneStage.allCases {
            XCTAssertFalse(stage.compactReading.isEmpty)
            XCTAssertFalse(stage.compactReading.contains("礁"))
            XCTAssertFalse(stage.compactReading.contains("潮"))
        }

        let day = TidestonePrintColors(style: .dayPaper)
        let night = TidestonePrintColors(style: .nightBasalt)
        let oled = TidestonePrintColors(style: .oledAmber)
        XCTAssertNotEqual(day.mountPaperHex, night.mountPaperHex)
        XCTAssertEqual(oled.plateSkyHex, 0x000000)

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
        XCTAssertEqual(TidestoneDeskLayoutMetrics.autoHideIntervalSeconds, 4.0, accuracy: 0.001)

        XCTAssertEqual(AcousticLibraryView.LibraryFilter.allCases.count, 6)
        for filter in AcousticLibraryView.LibraryFilter.allCases {
            XCTAssertFalse(filter.label.isEmpty, "Library filter \(filter.rawValue) must expose localized label")
        }
        XCTAssertEqual(SpecimenLibrary.all.count, 40)
        XCTAssertFalse(ResonancePreset.all.isEmpty)
        XCTAssertFalse(FrissonCapsule.all.isEmpty)
    }

    func testFinalADABlindAuditZenPurityAndAccessibilityMetrics() {
        for stage in TidestoneStage.allCases {
            XCTAssertEqual(TidestoneStage.from(ebbProgress: stage.representativeProgress), stage)
            XCTAssertFalse(stage.readingCaption.isEmpty)
            XCTAssertFalse(stage.readingCaption.contains("石候"))
            XCTAssertFalse(stage.readingCaption.contains("Tidestone"))
        }

        XCTAssertEqual(CalmAestheticPillar.all.count, 4)
        for pillar in CalmAestheticPillar.all {
            XCTAssertFalse(pillar.chineseTitle.isEmpty)
            XCTAssertFalse(pillar.englishTitle.isEmpty)
            XCTAssertFalse(pillar.essence.contains("石候"))
            XCTAssertFalse(pillar.essence.contains("孤礁"))
        }

        XCTAssertEqual(AcousticWashKind.allCases.count, 6)
        XCTAssertTrue(AcousticWashKind.allCases.allSatisfy { !$0.title.isEmpty && !$0.iconName.isEmpty })
        XCTAssertEqual(TidestoneMode.allCases.count, 3)
        XCTAssertTrue(TidestoneMode.allCases.allSatisfy { !$0.title.isEmpty && !$0.shortTitle.isEmpty })

        XCTAssertGreaterThanOrEqual(ChimmoAffordance.minHitTarget, 44.0)
    }

    func testPhaseIIIMosshiCeladonFullRepertoireUnifiedPickerAndFullBleedLockArtwork() throws {
        let suiteName = "app.chimmo.tests.phase3.\(UUID().uuidString)"
        let defs = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defs.removePersistentDomain(forName: suiteName) }

        let vm = ResonanceViewModel(preferences: defs, enableSystemNowPlaying: false)

        XCTAssertEqual(SpecimenLibrary.all.count, 40)
        for doc in SpecimenLibrary.all {
            XCTAssertGreaterThanOrEqual(doc.totalDuration, 50.0)
            XCTAssertFalse(doc.formattedDurationLabel.isEmpty)
            XCTAssertFalse(doc.shortDisplayTitle.isEmpty)
            XCTAssertFalse(doc.composerBadgeLabel.isEmpty)
            XCTAssertTrue(doc.notes.allSatisfy { (-2...2).contains($0.octaveOffset) })
        }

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

        vm.stats.toggleFavoriteSpecimen("debussy_clair")
        XCTAssertTrue(vm.stats.isFavoriteSpecimen("debussy_clair"))
        let reloadedStore = ResonanceStatsStore(preferences: defs)
        XCTAssertTrue(reloadedStore.isFavoriteSpecimen("debussy_clair"))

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

        #if canImport(ActivityKit)
        let contentDay = TidestoneActivityAttributes.ContentState(from: explicitDay)
        XCTAssertEqual(contentDay.appearanceModeRaw, "day")
        XCTAssertEqual(contentDay.asSharedState.appearanceModeRaw, "day")
        XCTAssertFalse(contentDay.asSharedState.resolvedWidgetIsNight(systemIsDark: true))
        #endif

        XCTAssertEqual(ResonancePreset.all.count, 12)
        for preset in ResonancePreset.all {
            let sig = preset.trioSignature
            XCTAssertTrue(sig.noise.isFinite && sig.noise >= 0.15 && sig.noise <= 0.98)
            XCTAssertTrue(sig.wave.isFinite && sig.wave >= 0.15 && sig.wave <= 0.98)
            XCTAssertTrue(sig.music.isFinite && sig.music >= 0.15 && sig.music <= 0.98)
        }
    }

    func testPhaseVIWeatherAtmosphereDifferentiationAndSymmetricOnOffToggles() throws {
        // 1. All 6 natural soundscapes produce distinct micro-climate atmospheres in both Day and Night while preserving OLED black & cloud rim invariants
        let allWashes = TidestoneWashDescriptor.allCases
        XCTAssertEqual(allWashes.count, 6)
        let moodTags = Set(allWashes.map(\.poeticMoodTag))
        XCTAssertEqual(moodTags.count, 6, "Each of the 6 natural soundscapes must expose a distinct poetic mood tag")

        for style in [TidestonePaletteStyle.dayPaper, .nightBasalt] {
            var seenZeniths: [MeadowSkylightScene.RGB] = []
            for wash in allWashes {
                let atmEarly = MeadowSkylightScene.atmosphere(forProgress: 0.05, style: style, wash: wash)
                let atmMid = MeadowSkylightScene.atmosphere(forProgress: 0.35, style: style, wash: wash)
                let atmDusk = MeadowSkylightScene.atmosphere(forProgress: 0.95, style: style, wash: wash)
                XCTAssertGreaterThanOrEqual(atmMid.cloudRim.luminance, atmMid.cloudBody.luminance)
                if style == .dayPaper {
                    XCTAssertEqual(atmEarly.starOpacity, 0.0, accuracy: 0.001)
                    XCTAssertGreaterThan(atmDusk.starOpacity, 0.40)
                }
                for prior in seenZeniths {
                    let diff = abs(prior.r - atmMid.skyZenith.r) + abs(prior.g - atmMid.skyZenith.g) + abs(prior.b - atmMid.skyZenith.b)
                    XCTAssertGreaterThan(diff, 0.02, "Weather atmospheres must be visually distinct in \(style.rawValue)")
                }
                seenZeniths.append(atmMid.skyZenith)
            }
        }

        for wash in allWashes {
            let oledAtm = MeadowSkylightScene.atmosphere(forProgress: 0.50, style: .oledAmber, wash: wash)
            XCTAssertEqual(oledAtm.skyZenith, MeadowSkylightScene.RGB(hex: 0x000000))
        }

        XCTAssertEqual(MeadowSkylightScene.deterministicRainRipples.count, 10)

        // 2. Universal Symmetric On/Off Toggles across Weather, 3-Track Mixer, Chamber Repertoire, Night Lamp Bands, Vocal Pitch & Sleep Timer
        let suiteName = "app.chimmo.tests.phase6.\(UUID().uuidString)"
        let defs = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defs.removePersistentDomain(forName: suiteName) }

        let vm = ResonanceViewModel(preferences: defs, enableSystemNowPlaying: false)

        // 2a. Idle state must NEVER report any weather keycap as actively playing
        XCTAssertFalse(vm.isResonancePlaying)
        for kind in AcousticWashKind.allCases {
            XCTAssertFalse(vm.isWeatherWashActivelyPlaying(kind))
        }

        // 2b. Tapping a weather keycap from idle turns it ON; tapping the same active weather keycap again turns it OFF cleanly!
        vm.toggleWashKind(.rainBrown)
        XCTAssertTrue(vm.isResonancePlaying)
        XCTAssertTrue(vm.isWeatherWashActivelyPlaying(.rainBrown))

        vm.toggleWashKind(.streamWater)
        XCTAssertTrue(vm.isResonancePlaying)
        XCTAssertFalse(vm.isWeatherWashActivelyPlaying(.rainBrown))
        XCTAssertTrue(vm.isWeatherWashActivelyPlaying(.streamWater))

        vm.toggleWashKind(.streamWater)
        XCTAssertFalse(vm.isResonancePlaying)
        XCTAssertFalse(vm.isWeatherWashActivelyPlaying(.streamWater))

        // 2c. During an active timed Focus session, toggling the active weather mutes weather OFF while keeping the Focus timer running, and re-tapping restores weather ON
        vm.selectTidestoneMode(.focus, autoStart: false)
        vm.startTidestoneSession()
        XCTAssertTrue(vm.tidestonePhase.isRunning)
        let runningWash = vm.washKind
        XCTAssertTrue(vm.isWeatherWashActivelyPlaying(runningWash))

        vm.toggleWashKind(runningWash)
        XCTAssertTrue(vm.tidestonePhase.isRunning)
        XCTAssertEqual(vm.noiseLevel, 0.0, accuracy: 0.001)
        XCTAssertFalse(vm.isWeatherWashActivelyPlaying(runningWash))

        vm.toggleWashKind(runningWash)
        XCTAssertGreaterThan(vm.noiseLevel, 0.20)
        XCTAssertTrue(vm.isWeatherWashActivelyPlaying(runningWash))
        vm.pauseTidestoneSession()

        // 2d. Chamber piece symmetric layer / unlayer (`+ 伴景` <-> `已伴入`)
        let swan = try XCTUnwrap(SpecimenLibrary.all.first(where: { $0.specimenKey == "swan" }))
        vm.setMusicLevel(0.0, autoStart: false)
        vm.toggleAmbientMusicSpecimen(swan, autoStart: true)
        XCTAssertEqual(vm.selectedSpecimenKey, "swan")
        XCTAssertGreaterThan(vm.musicLevel, 0.20)
        XCTAssertTrue(vm.isResonancePlaying)

        vm.toggleAmbientMusicSpecimen(swan, autoStart: true)
        XCTAssertEqual(vm.musicLevel, 0.0, accuracy: 0.001)
        vm.pauseResonancePlayback()

        // 2e. Symmetric 3-track toggles + auto-pause when all 3 tracks are toggled OFF outside timed countdowns
        vm.selectTidestoneMode(.whiteNoise, autoStart: false)
        vm.setNoiseLevel(0.50, autoStart: true)
        vm.setWaveLevel(0.35, autoStart: false)
        vm.setMusicLevel(0.45, autoStart: false)
        XCTAssertTrue(vm.isResonancePlaying)

        vm.toggleNoiseTrack()
        XCTAssertEqual(vm.noiseLevel, 0.0, accuracy: 0.001)
        XCTAssertTrue(vm.isResonancePlaying)

        vm.toggleWaveTrack()
        XCTAssertEqual(vm.effectiveWaveLevel, 0.0, accuracy: 0.001)
        XCTAssertTrue(vm.isResonancePlaying)

        vm.toggleMusicTrack()
        XCTAssertEqual(vm.musicLevel, 0.0, accuracy: 0.001)
        XCTAssertFalse(vm.isResonancePlaying, "Playback must auto-pause cleanly when all 3 tracks are toggled OFF in untimed mode")

        // 2f. Night Lamp band preset symmetric On/Off
        vm.toggleBandPreset(.delta)
        XCTAssertTrue(vm.isResonancePlaying)
        XCTAssertEqual(vm.selectedBand, .delta)
        XCTAssertGreaterThan(vm.effectiveWaveLevel, 0.15)
        vm.toggleBandPreset(.delta)
        XCTAssertEqual(vm.effectiveWaveLevel, 0.0, accuracy: 0.001)
        vm.pauseResonancePlayback()

        // 2g. Quick vocal hum pitch preset symmetric On/Off
        XCTAssertFalse(vm.isQuickHumPresetActive(174.0))
        vm.toggleQuickHumPresetHz(174.0)
        XCTAssertTrue(vm.isQuickHumPresetActive(174.0))
        XCTAssertNotNil(vm.matchedHumHz)
        vm.toggleQuickHumPresetHz(174.0)
        XCTAssertFalse(vm.isQuickHumPresetActive(174.0))
        XCTAssertNil(vm.matchedHumHz)
        vm.pauseResonancePlayback()

        // 2h. Sleep timer symmetric On/Off
        XCTAssertNil(vm.sleepTimerMinutes)
        vm.toggleSleepTimer(minutes: 30)
        XCTAssertEqual(vm.sleepTimerMinutes, 30)
        vm.toggleSleepTimer(minutes: 30)
        XCTAssertNil(vm.sleepTimerMinutes)
        vm.pauseResonancePlayback()
    }

    func testPhaseVIIMusicPlayerTransportPlayModePositionPreservationAndRecentHistory() throws {
        let suiteName = "app.chimmo.tests.phase7.\(UUID().uuidString)"
        let defs = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defs.removePersistentDomain(forName: suiteName) }

        let vm = ResonanceViewModel(preferences: defs, enableSystemNowPlaying: false)
        let catalog = SpecimenLibrary.all
        XCTAssertEqual(catalog.count, 40)

        // 1. playTrack + seekCurrentTrack (playing, paused, NaN, overflow) + toggleTrackPlayPause position preservation
        let trackA = catalog[2]
        vm.playTrack(trackA, keepNatureLayer: true)
        XCTAssertTrue(vm.isResonancePlaying)
        XCTAssertTrue(vm.isAnyAudioPlaying)
        XCTAssertEqual(vm.activeTrackDocument.specimenKey, trackA.specimenKey)
        XCTAssertEqual(vm.playbackClock.elapsedSeconds, 0.0, accuracy: 0.5)
        XCTAssertEqual(vm.playbackClock.totalDuration, trackA.totalDuration, accuracy: 0.1)

        // Seek while playing
        vm.seekCurrentTrack(to: 18.5)
        XCTAssertTrue(vm.isResonancePlaying)
        XCTAssertEqual(vm.playbackClock.elapsedSeconds, 18.5, accuracy: 0.6)

        // Pause via toggleTrackPlayPause preserves elapsedSeconds
        vm.toggleTrackPlayPause(trackA)
        XCTAssertFalse(vm.isResonancePlaying)
        XCTAssertFalse(vm.isAnyAudioPlaying)
        XCTAssertEqual(vm.playbackClock.elapsedSeconds, 18.5, accuracy: 0.6)

        // Resume via toggleTrackPlayPause continues seamlessly from preserved offset
        vm.toggleTrackPlayPause(trackA)
        XCTAssertTrue(vm.isResonancePlaying)
        XCTAssertEqual(vm.playbackClock.elapsedSeconds, 18.5, accuracy: 0.6)

        // Seek while paused, NaN clamp, and overflow clamp
        vm.toggleTrackPlayPause(trackA)
        XCTAssertFalse(vm.isResonancePlaying)
        vm.seekCurrentTrack(to: 27.0)
        XCTAssertFalse(vm.isResonancePlaying)
        XCTAssertEqual(vm.playbackClock.elapsedSeconds, 27.0, accuracy: 0.2)

        vm.seekCurrentTrack(to: .nan)
        XCTAssertEqual(vm.playbackClock.elapsedSeconds, 0.0, accuracy: 0.2)

        vm.seekCurrentTrack(to: 99_999.0)
        XCTAssertLessThanOrEqual(vm.playbackClock.elapsedSeconds, trackA.totalDuration)
        XCTAssertGreaterThan(vm.playbackClock.elapsedSeconds, trackA.totalDuration - 1.5)

        // Resume after paused seek preserves seek position
        vm.seekCurrentTrack(to: 14.0)
        vm.toggleTrackPlayPause(trackA)
        XCTAssertTrue(vm.isResonancePlaying)
        XCTAssertEqual(vm.playbackClock.elapsedSeconds, 14.0, accuracy: 0.6)

        // 2. playPreviousTrack (> 4.0s restarts current piece to 0:00; <= 4.0s switches to previous piece)
        vm.seekCurrentTrack(to: 12.0)
        XCTAssertEqual(vm.activeTrackDocument.specimenKey, trackA.specimenKey)
        vm.playPreviousTrack()
        XCTAssertEqual(vm.activeTrackDocument.specimenKey, trackA.specimenKey)
        XCTAssertEqual(vm.playbackClock.elapsedSeconds, 0.0, accuracy: 0.5)

        vm.playPreviousTrack()
        XCTAssertEqual(vm.activeTrackDocument.specimenKey, catalog[1].specimenKey)

        // 3. cyclePlayMode cycling .repeatAll -> .repeatOne -> .shuffle -> .repeatAll + nextUpTrackDocument
        XCTAssertEqual(vm.playMode, .repeatAll)
        XCTAssertEqual(vm.nextUpTrackDocument?.specimenKey, catalog[2].specimenKey)

        vm.cyclePlayMode()
        XCTAssertEqual(vm.playMode, .repeatOne)
        XCTAssertEqual(vm.nextUpTrackDocument?.specimenKey, catalog[1].specimenKey)

        vm.cyclePlayMode()
        XCTAssertEqual(vm.playMode, .shuffle)

        vm.cyclePlayMode()
        XCTAssertEqual(vm.playMode, .repeatAll)

        // 4. playNextTrack advancing across the 40-piece catalog (including wrap-around)
        vm.playTrack(catalog[38], keepNatureLayer: true)
        vm.playNextTrack(autoPlay: true)
        XCTAssertEqual(vm.activeTrackDocument.specimenKey, catalog[39].specimenKey)
        vm.playNextTrack(autoPlay: true)
        XCTAssertEqual(vm.activeTrackDocument.specimenKey, catalog[0].specimenKey)
        vm.pauseResonancePlayback()

        // 5. recentSpecimenKeys deduplication, ordering, 8-item cap, persistence reload, resetAllStats() preservation, and legacy JSON decoding
        let histSuite = "app.chimmo.tests.phase7.history.\(UUID().uuidString)"
        let histDefs = try XCTUnwrap(UserDefaults(suiteName: histSuite))
        defer { histDefs.removePersistentDomain(forName: histSuite) }

        let histVM = ResonanceViewModel(preferences: histDefs, enableSystemNowPlaying: false)
        XCTAssertTrue(histVM.recentTrackDocuments.isEmpty)

        // Record across playTrack, selectAmbientMusicSpecimen, and startSpecimenAudition
        for idx in 0..<8 {
            histVM.playTrack(catalog[idx], keepNatureLayer: true)
        }
        histVM.selectAmbientMusicSpecimen(catalog[8], autoStart: false)
        histVM.startSpecimenAudition(catalog[9], startOffsetSeconds: 0.0)
        histVM.stopSpecimenPlayback()
        histVM.pauseResonancePlayback()

        let expectedCap = (2..<10).reversed().compactMap { catalog[$0].specimenKey }
        XCTAssertEqual(histVM.stats.snapshot.recentSpecimenKeys.count, 8)
        XCTAssertEqual(histVM.stats.snapshot.recentSpecimenKeys, expectedCap)
        XCTAssertEqual(histVM.recentTrackDocuments.compactMap(\.specimenKey), expectedCap)

        // Re-playing an existing entry moves it to front without duplicating
        let replayDoc = catalog[5]
        let replayKey = try XCTUnwrap(replayDoc.specimenKey)
        histVM.playTrack(replayDoc, keepNatureLayer: true)
        histVM.pauseResonancePlayback()
        XCTAssertEqual(histVM.stats.snapshot.recentSpecimenKeys.count, 8)
        XCTAssertEqual(histVM.stats.snapshot.recentSpecimenKeys.first, replayKey)
        XCTAssertEqual(Set(histVM.stats.snapshot.recentSpecimenKeys).count, 8)

        let expectedAfterReplay = histVM.stats.snapshot.recentSpecimenKeys

        // Persistence reload preserves recentSpecimenKeys
        let reloadedStore = ResonanceStatsStore(preferences: histDefs)
        XCTAssertEqual(reloadedStore.snapshot.recentSpecimenKeys, expectedAfterReplay)

        // resetAllStats() clears listening counters while preserving recentSpecimenKeys on disk
        reloadedStore.recordResonanceSeconds(180, band: .alpha)
        XCTAssertGreaterThan(reloadedStore.snapshot.totalMinutes, 0)
        reloadedStore.resetAllStats()
        XCTAssertEqual(reloadedStore.snapshot.totalMinutes, 0)
        XCTAssertEqual(reloadedStore.snapshot.recentSpecimenKeys, expectedAfterReplay)

        let postResetReload = ResonanceStatsStore(preferences: histDefs)
        XCTAssertEqual(postResetReload.snapshot.recentSpecimenKeys, expectedAfterReplay)

        // Legacy persisted JSON without `recentSpecimenKeys` decodes seamlessly with []
        let legacyJSON = Data("""
        {"totalMinutes":42,"sessionsCompleted":3,"frissonReleasesCount":2,"bandMinutes":{"alpha":42},"recentPresetIDs":["alpha_morning_dew"],"favoritePresetIDs":["alpha_morning_dew"],"favoriteSpecimenKeys":["debussy_clair"],"dailyMinutes":{},"dailyDominantBand":{},"savedPostcards":[]}
        """.utf8)
        let decodedLegacy = try JSONDecoder().decode(ResonanceStatsStore.Snapshot.self, from: legacyJSON)
        XCTAssertEqual(decodedLegacy.totalMinutes, 42)
        XCTAssertEqual(decodedLegacy.favoriteSpecimenKeys, ["debussy_clair"])
        XCTAssertEqual(decodedLegacy.recentSpecimenKeys, [])

        // 6. playFavoriteTracks (empty fallback + ordered + shuffled) & playVoiceCollection
        XCTAssertTrue(vm.favoriteTrackDocuments.isEmpty)
        vm.playFavoriteTracks(shuffled: false)
        XCTAssertEqual(vm.playMode, .repeatAll)
        XCTAssertEqual(vm.activeTrackDocument.specimenKey, catalog[0].specimenKey)

        vm.playFavoriteTracks(shuffled: true)
        XCTAssertEqual(vm.playMode, .shuffle)
        XCTAssertTrue(vm.isResonancePlaying)

        let fav1 = try XCTUnwrap(SpecimenLibrary.specimen(forKey: "debussy_clair"))
        let fav2 = try XCTUnwrap(SpecimenLibrary.specimen(forKey: "chopin_raindrop"))
        vm.stats.toggleFavoriteSpecimen(try XCTUnwrap(fav2.specimenKey))
        vm.stats.toggleFavoriteSpecimen(try XCTUnwrap(fav1.specimenKey))
        XCTAssertEqual(vm.favoriteTrackDocuments.count, 2)

        vm.playFavoriteTracks(shuffled: false)
        XCTAssertEqual(vm.playMode, .repeatAll)
        XCTAssertEqual(vm.activeTrackDocument.specimenKey, vm.favoriteTrackDocuments[0].specimenKey)

        vm.playFavoriteTracks(shuffled: true)
        XCTAssertEqual(vm.playMode, .shuffle)
        let favKeys = Set(vm.favoriteTrackDocuments.compactMap(\.specimenKey))
        XCTAssertTrue(favKeys.contains(try XCTUnwrap(vm.activeTrackDocument.specimenKey)))

        for voice in MelodyVoice.allCases {
            vm.playVoiceCollection(voice)
            XCTAssertTrue(vm.isResonancePlaying)
            XCTAssertEqual(vm.activeTrackDocument.preferredVoice, voice)
            let firstVoiceKey = vm.activeTrackDocument.specimenKey
            vm.playVoiceCollection(voice)
            XCTAssertEqual(vm.activeTrackDocument.preferredVoice, voice)
            XCTAssertNotEqual(vm.activeTrackDocument.specimenKey, firstVoiceKey)
        }

        // 7. Onboarding .unwind uses untimed whiteNoise listening mode instead of forcing a 25-min Focus countdown
        vm.applyOnboardingIntent(.unwind)
        XCTAssertEqual(vm.tidestoneMode, .whiteNoise)
        XCTAssertFalse(vm.isTimedFocusActive)
        XCTAssertTrue(vm.isResonancePlaying)
        vm.pauseResonancePlayback()
    }
}
