import Foundation
import XCTest
@testable import Chimmo

@MainActor
final class ChamberControlTests: XCTestCase {
    private func withMixer(_ exercise: (ResonanceViewModel, UserDefaults) throws -> Void) throws {
        let suite = "app.chimmo.synthetic.controls." + UUID().uuidString
        let store = try XCTUnwrap(UserDefaults(suiteName: suite))
        let haptics = AcousticHapticsEngine.shared.isEnabled
        let vm = ResonanceViewModel(preferences: store, enableSystemNowPlaying: false)
        // Suspend the output engine before exercising the transport. No capture is started.
        vm.synth.stopForRecording()
        vm.hapticsEnabled = false
        defer {
            vm.pauseResonancePlayback()
            vm.setSleepTimer(minutes: nil)
            AcousticHapticsEngine.shared.isEnabled = haptics
            store.removePersistentDomain(forName: suite)
        }
        try exercise(vm, store)
    }

    func testMusicFaderAfterWeatherStartKeepsItsPlayheadWhenRainIsRemoved() throws {
        try withMixer { vm, store in
            vm.setMusicLevel(0)
            vm.setWaveLevel(0)
            vm.toggleWashKind(.rainBrown)
            vm.setMusicLevel(0.48)
            vm.seekCurrentTrack(to: 3.25)
            let session = StarPerformance(vm: vm, preferences: store)
            XCTAssertGreaterThan(session.atmosphere.intensity, 0)
            vm.toggleWashKind(.rainBrown)
            XCTAssertTrue(vm.isResonancePlaying)
            XCTAssertEqual(vm.musicLevel, 0.48, accuracy: 0.001)
            XCTAssertEqual(vm.playbackClock.elapsedSeconds, 3.25, accuracy: 0.001)
            XCTAssertEqual(vm.noiseLevel, 0, accuracy: 0.001)
            XCTAssertEqual(session.atmosphere.intensity, 0)
            XCTAssertFalse(vm.tidestonePhase.isRunning)
            vm.toggleMusicTrack()
            XCTAssertFalse(vm.isAnyAudioPlaying)
        }
    }

    func testWaveFaderSurvivesChangingWeatherAndThenTurningItOff() throws {
        try withMixer { vm, _ in
            vm.setMusicLevel(0)
            vm.setWaveLevel(0)
            vm.toggleWashKind(.streamWater)
            vm.setWaveLevel(0.31)
            vm.toggleWashKind(.breezePink)
            XCTAssertFalse(vm.isWeatherWashActivelyPlaying(.streamWater))
            XCTAssertTrue(vm.isWeatherWashActivelyPlaying(.breezePink))
            vm.toggleWashKind(.breezePink)
            XCTAssertTrue(vm.isResonancePlaying)
            XCTAssertFalse(vm.isMusicLayerActive)
            XCTAssertEqual(vm.noiseLevel, 0, accuracy: 0.001)
            XCTAssertEqual(vm.effectiveWaveLevel, 0.31, accuracy: 0.001)
            vm.toggleWaveTrack()
            XCTAssertFalse(vm.isAnyAudioPlaying)
        }
    }

    func testPureNatureCanBecomeMusicAloneAndRestoreAnAudibleWash() throws {
        try withMixer { vm, _ in
            vm.applyOnboardingIntent(.pureRain)
            let kind = vm.washKind
            XCTAssertTrue(vm.pureAmbientWashOnly)
            XCTAssertTrue(vm.isWeatherWashActivelyPlaying(kind))
            XCTAssertFalse(vm.isMusicLayerActive)
            XCTAssertEqual(vm.effectiveWaveLevel, 0)
            vm.setMusicLevel(0.4)
            vm.toggleWashKind(kind)
            XCTAssertTrue(vm.isResonancePlaying)
            XCTAssertTrue(vm.isMusicLayerActive)
            XCTAssertTrue(vm.isAmbientWashMuted)
            XCTAssertEqual(vm.noiseLevel, 0)
            XCTAssertFalse(vm.isWeatherWashActivelyPlaying(kind))
            vm.toggleNoiseTrack()
            XCTAssertTrue(vm.isWeatherWashActivelyPlaying(kind))
            vm.setNoiseLevel(0)
            XCTAssertTrue(vm.isAmbientWashMuted)
            XCTAssertTrue(vm.isResonancePlaying)
            XCTAssertEqual(vm.musicLevel, 0.4, accuracy: 0.001)
            XCTAssertEqual(vm.effectiveWaveLevel, 0)
        }
    }

    func testLongTimerRetainsMinutesOnPauseAndCanBeDisarmedWithoutStoppingPlayback() throws {
        try withMixer { vm, _ in
            XCTAssertEqual(concertTime(.nan), "0:00")
            XCTAssertEqual(concertTime(-1), "0:00")
            vm.setSleepTimer(minutes: 90)
            XCTAssertEqual(vm.sleepRemainingSeconds, 5_400)
            XCTAssertEqual(concertTime(Double(vm.sleepRemainingSeconds)), "90:00")
            XCTAssertEqual(concertTime(5_399), "89:59")
            vm.pauseResonancePlayback()
            let remaining = vm.sleepRemainingSeconds
            XCTAssertGreaterThan(remaining, 3_600)
            XCTAssertLessThanOrEqual(remaining, 5_400)
            vm.startResonancePlayback()
            XCTAssertEqual(vm.sleepRemainingSeconds, remaining)
            vm.setSleepTimer(minutes: 180)
            XCTAssertEqual(concertTime(Double(vm.sleepRemainingSeconds)), "180:00")
            vm.setSleepTimer(minutes: nil)
            XCTAssertNil(vm.sleepTimerMinutes)
            XCTAssertEqual(vm.sleepRemainingSeconds, 0)
            XCTAssertTrue(vm.isResonancePlaying)
        }
    }

    func testAllWeatherDescriptorsFollowTheSameMixAcrossScenesAndGoDarkWhenPaused() throws {
        try withMixer { vm, store in
            let session = StarPerformance(vm: vm, preferences: store)
            XCTAssertEqual(session.atmosphere.intensity, 0)
            for kind in AcousticWashKind.allCases {
                vm.toggleWashKind(kind)
                let active = session.atmosphere
                XCTAssertEqual(active.weather.rawValue, kind.rawValue)
                XCTAssertEqual(TidestoneWashDescriptor.allCases.firstIndex(of: active.weather), kind.synthModeIndex)
                XCTAssertGreaterThan(active.intensity, 0)
                XCTAssertLessThanOrEqual(active.intensity, 1)
                for world in StarMovement.allCases {
                    session.show(world)
                    let plate = session.plate(time: 1, still: true)
                    XCTAssertEqual(plate.atmosphere.weather, active.weather)
                    XCTAssertEqual(plate.atmosphere.intensity, active.intensity)
                }
                session.showMeadow()
                vm.pauseResonancePlayback()
                XCTAssertEqual(session.atmosphere.intensity, 0)
            }
        }
    }

    func testSketchHarvestRetunesASolvedAtlasWithoutChangingItsPathOrSource() throws {
        try withMixer { vm, store in
            let map = StarAtlas().demonstration
            let sketch = StarMovement.apricot.prelude
            let book = StarBook(store: store)
            book[.apricot] = sketch
            StarJournal(store: store).save(.atlas(map))
            let session = StarPerformance(vm: vm, preferences: store)
            session.show(.apricot, sketch: true)
            let clip = try XCTUnwrap(StarHarvest(session)?.sources.first)
            XCTAssertEqual(clip.sketch, .apricot)
            XCTAssertEqual(clip.score, sketch)
            session.use(clip, in: .jade)
            // Cancel the automatic reprise on the same actor, before its first note.
            session.stop()
            XCTAssertTrue(session.solved)
            XCTAssertEqual(session.atlas, map)
            XCTAssertEqual(session.cut, clip)
            XCTAssertEqual(session.journal.cut(.jade, page: 1, complete: true), clip)
            session.restoreOriginalScore()
            let reopened = StarPerformance(vm: vm, preferences: store)
            XCTAssertEqual(reopened.atlas, map)
            XCTAssertTrue(reopened.solved)
            XCTAssertNil(reopened.variation)
            XCTAssertNil(reopened.journal.cut(.jade, page: 1, complete: true))
            XCTAssertEqual(book[.apricot], sketch)
        }
    }

    func testOriginalTuningRestorationKeepsTheEditedRailwayAndSketch() throws {
        try withMixer { vm, store in
            let book = StarBook(store: store)
            let sketch = StarMovement.iris.prelude
            book[.iris] = sketch
            let clip = StarCut(score: sketch, track: nil, sketch: .iris, offset: 0)
            let journal = StarJournal(store: store)
            var train = StarRail()
            let point = try XCTUnwrap(train.controls(aspect: 1).first)
            XCTAssertNotNil(train.tap(x: point.x, y: point.y, aspect: 1))
            journal.save(.rail(train))
            journal.setCut(clip, in: .apricot, page: 1)

            let session = StarPerformance(vm: vm, preferences: store)
            session.show(.apricot)
            XCTAssertEqual(session.rail, train)
            XCTAssertEqual(session.variation, clip.phrase)
            session.clear()
            XCTAssertTrue(session.rail.isEmpty)
            session.undo()
            XCTAssertEqual(session.rail, train)
            session.showMeadow()
            XCTAssertNil(session.cut)
            session.show(.apricot)
            XCTAssertEqual(session.cut, clip)
            session.restoreOriginalScore()
            XCTAssertNil(session.variation)
            XCTAssertFalse(vm.isAnyAudioPlaying)

            let reopened = StarPerformance(vm: vm, preferences: store)
            XCTAssertFalse(reopened.meadow)
            XCTAssertEqual(reopened.sky, .apricot)
            XCTAssertEqual(reopened.rail, train)
            XCTAssertNil(reopened.cut)
            XCTAssertEqual(reopened.drawing(.iris), clip)
        }
    }
}
