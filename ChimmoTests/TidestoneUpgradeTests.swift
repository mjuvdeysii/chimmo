import Foundation
#if canImport(UIKit)
import UIKit
#endif
import XCTest
@testable import Chimmo

@MainActor
final class TidestoneUpgradeTests: XCTestCase {

    func testThreeStoneTopographyAndMonotonicWaterRecession() {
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

    func testViewModelTidestoneModesDeepLinksAndPostcard1200x1540() async throws {
        let suiteName = "app.chimmo.tests.tidestone.\(UUID().uuidString)"
        let defs = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defs.removePersistentDomain(forName: suiteName) }

        let vm = ResonanceViewModel(preferences: defs, enableSystemNowPlaying: false)

        // Idle Tide Ruler scrubbing
        vm.scrubTidestoneRuler(to: 0.62)
        XCTAssertEqual(vm.tidestoneEbbProgress, 0.62, accuracy: 0.001)
        XCTAssertEqual(vm.currentTidestoneStage, .halfEbb)

        // Progressive disclosure (`看余时`) defaults to false and toggles cleanly
        XCTAssertFalse(vm.isShowingRemainingTime)
        vm.toggleRevealRemainingTime()
        XCTAssertTrue(vm.isShowingRemainingTime)
        vm.toggleRevealRemainingTime()
        XCTAssertFalse(vm.isShowingRemainingTime)

        // Pomodoro selection & phase advance (Ebb Focus -> Flood Rest -> Next Cycle Ebb)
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

        // Widget deep link routing (`chimmo://fullscreen` & `chimmo://whitenoise`)
        vm.handleDeepLink(TidestoneLinks.whiteNoise)
        XCTAssertEqual(vm.tidestoneMode, .whiteNoise)
        XCTAssertTrue(vm.isTidestoneFullScreenPresented)
        vm.pauseTidestoneSession()

        // Calm aesthetic pillars completeness
        XCTAssertEqual(CalmAestheticPillar.all.count, 4)

        #if canImport(UIKit)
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
}
