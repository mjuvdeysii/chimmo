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

    func testGestureUndoCancellationAndCounterpointRestoration() throws {
        try withMixer { vm, store in
            let session = StarPerformance(vm: vm, preferences: store)
            session.showMeadow()
            session.conduct(.house, play: false)
            defer { session.stop() }
            guard let original = session.work else { return XCTFail("Missing score") }
            for size in [CGSize(width: 390, height: 844), CGSize(width: 844, height: 390)] {
                @MainActor func stroke(_ a: Int, _ b: Int, returning: Bool = false, accept: Bool = true) {
                    guard let mix = session.work?.mix else { return XCTFail("Missing mix") }
                    @MainActor func point(_ i: Int) -> CGPoint {
                        let p = mix.position(session.room, index: i, aspect: size.width / size.height, phase: session.suitePhase)
                        return CGPoint(x: p.x * size.width, y: p.y * size.height)
                    }
                    let start = point(a), end = point(b)
                    session.trace(start, in: size)
                    session.trace(end, in: size)
                    if returning { session.trace(start, in: size) }
                    session.finishStroke(answer: accept)
                }
                session.go(.house)
                stroke(1, 3)
                XCTAssertEqual(session.work?.mix.chords[3], original.mix.chords[1])
                XCTAssertEqual(session.work?.mix.bloom[1], original.mix.bloom[3])
                session.undoSuite()
                XCTAssertEqual(session.work, original)
                stroke(1, 3, accept: false)
                XCTAssertEqual(session.work, original)
                session.go(.lake)
                stroke(0, 2)
                let written = session.work
                XCTAssertEqual(written?.mix.curves[0].count, 32)
                stroke(0, 1, returning: true)
                XCTAssertEqual(session.work, written)
                session.undoSuite()
                XCTAssertEqual(session.work, original)
            }
            session.previewThread(SuiteThread(from: .house, to: .reef))
            session.stop()
            XCTAssertNil(session.relayPreview)
            XCTAssertEqual(session.work, original)
            session.cross(.house, to: .reef)
            session.stop()
            XCTAssertEqual(session.room, .reef)
            XCTAssertEqual(session.work?.mix.threads.first?.contrary, false)
            session.cross(.house, to: .reef)
            session.stop()
            let restored = StarPerformance(vm: vm, preferences: store)
            XCTAssertEqual(restored.work?.mix.threads.first?.contrary, true)
            XCTAssertEqual(restored.work, session.work)
            XCTAssertEqual(restored.cut, original.source)
            session.cross(.house, to: .reef)
            XCTAssertEqual(session.work, original)
        }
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

    func testKiteCanCrossMouWithoutTurningAroundAndDeliverAnEditedScore() throws {
        try withMixer { vm, store in
            let session = StarPerformance(vm: vm, preferences: store)
            let size = CGSize(width: 390, height: 844)
            let sketch = StarMovement.iris.prelude
            let clip = StarCut(score: sketch, track: nil, sketch: .iris, offset: 0)
            session.hold(clip)
            session.trim(2...6)
            let held = try XCTUnwrap(session.pinned)
            let kite = try XCTUnwrap(held.kiteScore.notes.first)
            @MainActor func drag(_ x: Double, _ y: Double) {
                session.trace(CGPoint(x: x * size.width, y: y * size.height), in: size)
            }
            drag(kite.x, kite.y)
            drag(0.71, 0.59)
            drag(0.50, 0.748)
            XCTAssertEqual(session.hovered, .apricot)
            session.finishStroke(answer: false)
            XCTAssertTrue(session.meadow)
            XCTAssertEqual(session.pinned, held)
            XCTAssertNil(session.journal.cut(.apricot, page: 1))

            drag(kite.x, kite.y)
            drag(0.71, 0.59)
            drag(0.50, 0.748)
            session.finishStroke()
            XCTAssertEqual(session.sky, .apricot)
            XCTAssertFalse(session.meadow)
            XCTAssertEqual(session.cut, held)
            XCTAssertEqual(session.variation?.notes.map(\.midi), sketch.notes[2...6].map(\.midi))
            XCTAssertEqual(StarPerformance(vm: vm, preferences: store).cut, held)
        }
    }

    func testLakeTapsDoNotEditMusicOrPublishAClockPosition() throws {
        try withMixer { vm, store in
            let session = StarPerformance(vm: vm, preferences: store)
            let before = vm.tidestoneEbbProgress
            let size = CGSize(width: 390, height: 844)
            for hidden in [true, false] {
                session.trace(CGPoint(x: 195, y: 427), in: size)
                session.finishStroke()
                XCTAssertEqual(session.unframed, hidden)
                XCTAssertEqual(vm.tidestoneEbbProgress, before)
                XCTAssertNil(session.journal.hand)
            }
            session.trace(CGPoint(x: 195, y: 427), in: size)
            session.trace(CGPoint(x: 310, y: 427), in: size)
            XCTAssertEqual(vm.tidestoneEbbProgress, before)
            let preview = session.atmosphere.sun
            session.finishStroke()
            XCTAssertEqual(vm.tidestoneEbbProgress, preview, accuracy: 0.00001)
            XCTAssertFalse(session.unframed)
            XCTAssertFalse(vm.isAnyAudioPlaying)
        }
    }

    func testFieldSoloAndLayerChangesNeverRestartAPlayingTrack() throws {
        try withMixer { vm, _ in
            vm.toggleField(.birds)
            XCTAssertTrue(vm.isResonancePlaying)
            XCTAssertEqual(vm.musicLevel, 0)
            XCTAssertEqual(vm.effectiveWaveLevel, 0)
            XCTAssertEqual(vm.noiseLevel, 0)
            vm.toggleField(.bells)
            vm.setField(.birds, level: 0.36)
            vm.toggleWashKind(.streamWater)
            XCTAssertEqual(vm.fieldMix.active, [.birds, .bells])
            vm.rememberField()
            let saved = try XCTUnwrap(vm.fieldBookmark)
            vm.clearField()
            XCTAssertFalse(vm.isAnyAudioPlaying)
            vm.playField(saved)
            XCTAssertEqual(vm.fieldMix[.birds], 0.36)
            XCTAssertTrue(vm.isWeatherWashActivelyPlaying(.streamWater))
            vm.toggleWashKind(.streamWater)
            XCTAssertTrue(vm.isResonancePlaying)
            vm.setMusicLevel(0.43)
            vm.seekCurrentTrack(to: 2.15)
            vm.playField(FieldRecipe.pond.scene)
            XCTAssertEqual(vm.musicLevel, 0.43)
            XCTAssertEqual(vm.playbackClock.elapsedSeconds, 2.15, accuracy: 0.001)
            XCTAssertEqual(vm.noiseLevel, 0)
            vm.clearField()
            XCTAssertTrue(vm.isMusicLayerActive)
            XCTAssertEqual(vm.playbackClock.elapsedSeconds, 2.15, accuracy: 0.001)
            vm.toggleField(.fire, solo: true)
            XCTAssertFalse(vm.isMusicLayerActive)
            XCTAssertEqual(vm.fieldMix.active, [.fire])
            vm.toggleField(.fire)
            XCTAssertFalse(vm.isAnyAudioPlaying)
        }
    }

    func testWeatherFromIdleIsUnaccompaniedAndCanSoloOverAFieldMix() throws {
        try withMixer { vm, _ in
            vm.toggleWashKind(.mistWhite)
            XCTAssertEqual(vm.musicLevel, 0)
            XCTAssertEqual(vm.effectiveWaveLevel, 0)
            XCTAssertTrue(vm.isWeatherWashActivelyPlaying(.mistWhite))
            vm.toggleField(.birds)
            vm.soloWeather(.rainBrown)
            XCTAssertFalse(vm.fieldMix.audible)
            XCTAssertTrue(vm.isWeatherWashActivelyPlaying(.rainBrown))
            vm.clearField()
            XCTAssertFalse(vm.isAnyAudioPlaying)
            vm.togglePrimaryPlayback()
            XCTAssertTrue(vm.isMusicLayerActive)
            XCTAssertEqual(vm.noiseLevel, 0)
        }
    }

    func testPanelNavigationProtectsPlaybackAndCancelledStrokes() throws {
        try withMixer { vm, store in
            let session = StarPerformance(vm: vm, preferences: store)
            session.showMeadow()
            session.conduct(.house, play: false)
            defer { session.stop() }
            let saved = session.work
            session.playTogether()
            session.togglePanel(.music)
            XCTAssertTrue(session.playing)
            XCTAssertTrue(session.controlsPerformance)
            session.togglePanel(.sound)
            session.togglePathBrush()
            session.togglePanel(.time)
            XCTAssertFalse(session.paintingPath)
            XCTAssertTrue(session.playing)
            session.togglePanelPlayback()
            XCTAssertFalse(session.playing)
            session.togglePanelPlayback()
            XCTAssertTrue(session.playing)
            session.selectLibraryPlayback()
            XCTAssertFalse(session.playing)
            session.togglePanel(.time)
            XCTAssertNil(session.panel)
            XCTAssertEqual(session.work, saved)
            session.show(.iris)
            let initial = session.reef.printCopy
            let size = CGSize(width: 390, height: 844)
            session.trace(CGPoint(x: 154, y: 296), in: size)
            session.cancelInteraction()
            XCTAssertEqual(session.reef.printCopy, initial)
            session.show(.jade, sketch: true)
            let drawing = session.score
            session.trace(CGPoint(x: 101, y: 408), in: size)
            session.trace(CGPoint(x: 289, y: 234), in: size)
            session.cancelInteraction()
            XCTAssertEqual(session.score, drawing)
            session.togglePlay()
            session.togglePanel(.music)
            session.selectLibraryPlayback()
            XCTAssertFalse(session.playing)
            XCTAssertFalse(session.controlsPerformance)
        }
    }

    func testPausingAndResumingTheLastSoundControlsTheSleepClock() throws {
        try withMixer { vm, store in
            let session = StarPerformance(vm: vm, preferences: store)
            defer { session.stop() }
            session.conduct(.house, play: true)
            vm.setSleepTimer(minutes: 15)
            XCTAssertFalse(vm.isAnyAudioPlaying)
            XCTAssertTrue(vm.sleepTimerCountingDown)
            vm.toggleField(.birds)
            vm.toggleField(.birds)
            XCTAssertFalse(vm.isResonancePlaying)
            XCTAssertTrue(vm.sleepTimerCountingDown)
            session.stop()
            XCTAssertFalse(vm.sleepTimerCountingDown)
            let remaining = vm.sleepRemainingSeconds
            session.playTogether()
            XCTAssertTrue(vm.sleepTimerCountingDown)
            XCTAssertEqual(vm.sleepRemainingSeconds, remaining)
            vm.setSleepTimer(minutes: nil)
            XCTAssertFalse(vm.sleepTimerCountingDown)
            XCTAssertTrue(session.playing)
        }
    }

    func testEditingPausedNaturalSoundsKeepsOtherVoicesSilent() throws {
        try withMixer { vm, _ in
            vm.toggleField(.birds)
            vm.toggleField(.bells)
            vm.pauseResonancePlayback()
            vm.toggleField(.birds)
            XCTAssertFalse(vm.isAnyAudioPlaying)
            XCTAssertEqual(vm.fieldMix.active, [.bells])
            vm.setField(.bells, level: 0.41)
            XCTAssertEqual(vm.fieldMix[.bells], 0.41, accuracy: 0.001)
            XCTAssertFalse(vm.isAnyAudioPlaying)
        }
    }
}
