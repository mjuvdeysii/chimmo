import Foundation
import XCTest
@testable import Chimmo

final class StarSuiteTests: XCTestCase {
    private let aspect = 390.0 / 844.0

    private func score(_ pitches: [Int]) -> StarScore {
        let notes = pitches.enumerated().map { i, midi in
            StarNote(x: 0.4, y: 0.38, time: Double(i) * 0.31, midi: midi,
                     strength: 0.62, beginsStroke: i == 0)
        }
        return StarScore(notes: notes)
    }

    private func work(_ score: StarScore = StarMovement.jade.prelude, track: String? = nil) -> StarSuite {
        let cut = StarCut(score: score, track: track, sketch: nil, offset: 0)
        return StarSuite(source: cut, atlas: StarAtlas(), rail: StarRail(), reef: .prelude)
    }

    private func part(_ index: Int, in suite: StarSuite) -> [StarNote] {
        suite.arrangement(aspect: aspect).filter { $0.part == index }.map(\.note)
    }

    private func card(_ suite: StarSuite, scene: SuiteScene = .lake) -> StarImprint {
        StarImprint(piece: .suite(suite, scene), cut: nil, sun: 0.56, intensity: 0.45, pitch: 0.36)
    }

    func testCataloguePlaysTheSameFourPartScoreFromEveryScene() throws {
        XCTAssertEqual(SpecimenLibrary.all.count, 40)
        XCTAssertEqual(SuiteScene.allCases.count, 5)
        for doc in SpecimenLibrary.all {
            let key = try XCTUnwrap(doc.specimenKey)
            let excerpt = try XCTUnwrap(StarPhrase(document: doc, at: 0))
            let suite = work(excerpt.score, track: key)
            XCTAssertTrue(suite.isValid, key)
            XCTAssertTrue(suite.atlas.isSolved && suite.rail.isSolved)
            let events = suite.arrangement(aspect: aspect)
            XCTAssertEqual(Set(events.map(\.part)), Set(0..<4), key)
            let lead = events.filter { $0.part == 0 }.map(\.note.midi)
            XCTAssertEqual(Array(lead.prefix(excerpt.notes.count)), excerpt.notes.map(\.midi), key)
            let audible = events.compactMap { $0.voiced(suite.mix) }
            for scene in SuiteScene.allCases {
                let piece = StarPiece.suite(suite, scene)
                XCTAssertEqual(piece.events(aspect: aspect), audible, key)
                XCTAssertEqual(piece.duration, suite.duration)
            }
        }
    }

    func testVoiceChangesOnlyAlterTheSelectedPart() throws {
        let original = work(score([60, 63, 68, 66, 69]))
        for index in 0..<3 {
            for shape in 1...2 {
                var copy = original
                copy.mix.shapes[index] = shape
                for i in 0..<4 where i != index {
                    XCTAssertEqual(part(i, in: copy), part(i, in: original))
                }
                let notes = part(index, in: copy)
                let plain = part(index, in: original)
                switch index {
                case 0:
                    let expected = shape == 1 ? [69,66,68,63,60] : [60,57,52,54,51]
                    XCTAssertEqual(notes.prefix(5).map(\.midi), expected)
                case 1:
                    let beat = original.duration / 16
                    let expected = plain.map { n -> Double in
                        let tick = n.time / beat
                        if shape == 2 { return (tick + 0.5).truncatingRemainder(dividingBy: 16) * beat }
                        return (tick + (Int(tick * 2) % 2 == 1 ? 0.155 : 0)) * beat
                    }.sorted()
                    XCTAssertEqual(notes.map(\.time), expected)
                default:
                    if shape == 1 {
                        let expected = plain.map { ($0.time + original.duration / 16).truncatingRemainder(dividingBy: original.duration) }
                        XCTAssertEqual(notes.map(\.time), expected.sorted())
                    } else {
                        XCTAssertEqual(notes.map(\.time), plain.map(\.time))
                        XCTAssertNotEqual(notes.map(\.midi), plain.map(\.midi))
                    }
                }
            }
        }
    }

    func testHarmonicChangesUseTheSameTonicAndOnlyChangeTheirBar() {
        var suite = work(score([60, 64, 67]))
        let minor = work(score([60, 63, 67]))
        XCTAssertEqual(suite.previewChord(0).map(\.midi), [48,55,64,71])
        XCTAssertEqual(minor.previewChord(0).map(\.midi), [48,55,63,70])
        let original = suite.arrangement(aspect: aspect)
        suite.mix.chords[0] = 3
        XCTAssertEqual(suite.previewChord(0).map(\.midi), [55,62,67,72])
        for (bloom, count) in [(0.0, 2), (0.5, 4), (1.0, 6)] {
            suite.mix.bloom[0] = bloom
            let edited = suite.arrangement(aspect: aspect)
            let boundary = suite.duration / 4
            XCTAssertEqual(edited.filter { $0.note.time >= boundary }, original.filter { $0.note.time >= boundary })
            XCTAssertEqual(edited.filter { $0.part == 3 && $0.note.time < boundary }.count, count)
            XCTAssertEqual(edited.filter { $0.part == 0 }, original.filter { $0.part == 0 })
        }
    }

    func testDenseScoreKeepsAllLeadAttacksAndBoundsAnswersAtBothTempoLimits() throws {
        let pitches = (0..<StarScore.limit).map { $0.isMultiple(of: 2) ? 36 : 96 }
        var suite = work(score(pitches))
        for node in suite.atlas.chart.stars.indices { suite.atlas.turn(node) }
        for point in suite.rail.playableControls(aspect: aspect) {
            suite.rail.tap(x: point.x, y: point.y, aspect: aspect)
        }
        for i in 0..<suite.reef.count {
            let first = suite.reef.centers[i], second = suite.reef.centers[(i + 1) % suite.reef.count]
            suite.reef.begin(x: first.x, y: first.y, aspect: aspect)
            suite.reef.move(x: second.x, y: second.y, aspect: aspect)
            suite.reef.end()
        }
        XCTAssertGreaterThan(suite.reef.notes.count, 64)
        suite.mix.bloom = [1,1,1,1]
        let reference = suite.arrangement(aspect: aspect)
        let normalDuration = suite.duration
        for bpm in [56,120] {
            suite.mix.tempo = bpm
            XCTAssertTrue(suite.isValid)
            XCTAssertEqual(suite.duration, 16 * 60 / Double(bpm), accuracy: 1e-12)
            let line = suite.arrangement(aspect: aspect)
            XCTAssertEqual(line.count, reference.count)
            XCTAssertEqual(part(0, in: suite).filter { $0.strength > 0.4 }.map(\.midi), pitches)
            XCTAssertEqual(part(3, in: suite).count, 24)
            let echoes = part(2, in: suite)
            XCTAssertLessThanOrEqual(echoes.count, 64)
            XCTAssertEqual(Set(echoes.map(\.time)).count, echoes.count)
            var prior = -1.0
            for (hit, base) in zip(line, reference) {
                let n = hit.note
                XCTAssertGreaterThanOrEqual(n.time, prior)
                prior = n.time
                XCTAssertTrue((0..<suite.duration).contains(n.time))
                XCTAssertTrue((36...96).contains(n.midi) && (0...1).contains(n.strength))
                XCTAssertEqual(n.time / suite.duration, base.note.time / normalDuration, accuracy: 1e-12)
                XCTAssertEqual(n.midi, base.note.midi)
            }
            let restored = try XCTUnwrap(StarImprint.read(card(suite).data))
            XCTAssertTrue(try XCTUnwrap(restored.melody).isValid)
            XCTAssertEqual(restored.piece.events(aspect: aspect), line.compactMap { $0.voiced(suite.mix) })
        }
    }

    func testCircularConductorStrokeBridgesSkippedBeatsAndTheSeam() {
        var mix = SuiteMix()
        let untouched = mix
        mix.draw(-1, level: 1, at: 3, after: nil)
        mix.draw(0, level: .nan, at: 3, after: nil)
        mix.draw(0, level: 0, at: 32, after: nil)
        XCTAssertEqual(mix, untouched)
        mix.muted[1] = true
        mix.draw(1, level: -1, at: 30, after: nil)
        mix.draw(1, level: 2, at: 2, after: 30)
        XCTAssertFalse(mix.muted[1])
        for i in 0...8 {
            let phase = (30.0 + Double(i) / 2) / 32
            for shift in [-1.0, 0.0, 1.0] {
                XCTAssertEqual(mix.volume(1, phase: phase + shift), Double(i) / 8, accuracy: 1e-12)
            }
        }
        XCTAssertTrue(mix.curves[0].isEmpty)
        XCTAssertEqual(mix.volume(1, phase: 0.5), untouched.levels[1])
        mix.muted[1] = true
        XCTAssertEqual(mix.volume(1, phase: 0.01), 0)
        mix.muted[1] = false
        XCTAssertEqual(mix.volume(1, phase: 0), 0.5)
    }

    func testPhaseAtEachAttackControlsVolumeAndRetainsItsTimbre() throws {
        var suite = work()
        let events = suite.arrangement(aspect: aspect)
        let timbre: [StarTone] = [.chime, .wood, .glass, .porcelain]
        for i in 0..<4 {
            var mix = SuiteMix()
            let hit = try XCTUnwrap(events.first { $0.part == i && $0.note.time > 0 })
            XCTAssertEqual(hit.tone, timbre[i])
            mix.muted[i] = true
            XCTAssertNil(hit.voiced(mix))
            mix.draw(i, level: 0.25, at: 0, after: nil)
            mix.draw(i, level: 0.75, at: 16, after: 0)
            let amp = mix.volume(i, phase: hit.note.time / suite.duration)
            let note = try XCTUnwrap(hit.voiced(mix))
            XCTAssertEqual(note.strength, amp * hit.note.strength, accuracy: 1e-12)
            XCTAssertEqual(note.midi, hit.note.midi)
            XCTAssertEqual(note.time, hit.note.time)
            suite.mix.muted[i] = true
        }
        XCTAssertTrue(StarPiece.suite(suite, .lake).events(aspect: aspect).isEmpty)
        XCTAssertEqual(suite.arrangement(aspect: aspect), events)
    }

    func testFlowersAndLanternsAreTappableAtTheirRenderedCentres() {
        var mix = SuiteMix()
        mix.draw(0, level: 0.1, at: 4, after: nil)
        mix.draw(0, level: 1, at: 22, after: 4)
        mix.muted[2] = true
        let pulse = SIMD4<Float>(0.31, 0.8, 0, 0.55)
        for aspect in [0.45, 0.75, 1, 1.099, 1.10, 2.16] {
            for scene in [SuiteScene.house, .lake] {
                for phase in [0.0, 0.125, 0.31, 0.69, 1.0] {
                    let frame = mix.uniforms(scene, aspect: aspect, head: phase * mix.duration, focus: 2, pulse: pulse)
                    XCTAssertEqual(frame.count, 5)
                    XCTAssertEqual(frame[0].x, Float(phase == 1 ? 0 : phase), accuracy: 1e-6)
                    XCTAssertEqual(frame[0].y, 1)
                    XCTAssertEqual(frame[0].z, 2)
                    XCTAssertEqual(frame[0].w, pulse.max())
                    for i in 0..<4 {
                        let u = frame[i + 1]
                        let point = SIMD2(Double(u.x),Double(u.y))
                        XCTAssertEqual(mix.hit(scene, point: point, aspect: aspect, phase: phase), i)
                        let visual = scene == .house ? Double(mix.chords[i]) : mix.volume(i, phase: phase)
                        XCTAssertEqual(u.z, Float(visual), accuracy: 1e-6)
                        XCTAssertEqual(u.w, scene == .house ? Float(mix.bloom[i]) : pulse[i])
                    }
                    XCTAssertNil(mix.hit(scene, point: .zero, aspect: aspect, phase: phase))
                }
            }
        }
        for world in StarMovement.allCases {
            XCTAssertEqual(SuiteScene.part(world).movement, world)
            XCTAssertNil(mix.hit(.part(world), point: SIMD2(0.15, 0.32), aspect: aspect, phase: 0))
        }
    }

    func testEightPitchStaffLeavesTrailingSlotsEmptyAndKeepsFirstPitchInLowBits() {
        XCTAssertEqual(StarScore().staff, 0)
        func read(_ pitches: [Int]) -> [Int] {
            let bits = Int(score(pitches).staff) - 1
            return (0..<8).map { (bits >> ($0 * 3)) & 7 }
        }
        XCTAssertEqual(read([80]), [3,7,7,7,7,7,7,7])
        XCTAssertEqual(read([48,60,54]), [0,6,3,7,7,7,7,7])
        XCTAssertEqual(read([60,61,62,63,64,65,66,67,96,36]), [0,1,2,3,3,4,5,6])
    }

    func testEachSongAndTheHandDrawingHaveIndependentDrafts() throws {
        let name = "app.chimmo.test.suite." + UUID().uuidString
        let storage = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { storage.removePersistentDomain(forName: name) }
        let journal = StarJournal(store: storage)
        XCTAssertNil(journal.lastSuite)
        var expected = [String: StarSuite]()
        for (i, doc) in SpecimenLibrary.all.enumerated() {
            let key = try XCTUnwrap(doc.specimenKey)
            let phrase = try XCTUnwrap(StarPhrase(document: doc, at: 0))
            var suite = work(phrase.score, track: key)
            suite.mix.tempo = 56 + i
            suite.mix.draw(i % 4, level: 0.6, at: i % 32, after: nil)
            let scene = SuiteScene.allCases[i % SuiteScene.allCases.count]
            journal.keep(suite, scene: scene)
            XCTAssertEqual(journal.lastSuite?.0, suite)
            XCTAssertEqual(journal.lastSuite?.1, scene)
            expected[key] = suite
        }
        let drawing = work(score([65,64,61]))
        journal.keep(drawing, scene: .house)
        journal.conducting = true
        let reopen = StarJournal(store: storage)
        XCTAssertTrue(reopen.conducting)
        XCTAssertEqual(reopen.draft(for: nil), drawing)
        XCTAssertEqual(reopen.lastSuite?.1, .house)
        for (key, suite) in expected { XCTAssertEqual(reopen.draft(for: key), suite) }
    }

    func testMovingBetweenRoomsHonoursOtherJournalWritesAndRestoresTheScene() throws {
        let name = "app.chimmo.test.cameracut." + UUID().uuidString
        let storage = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { storage.removePersistentDomain(forName: name) }
        let journal = StarJournal(store: storage)
        let second = StarJournal(store: storage)
        let piece = work().song().selecting(2)
        journal.keep(piece, scene: .atlas)
        journal.keep(piece, scene: .lake)
        XCTAssertEqual(second.lastSuite?.1, .lake)
        var revision = piece
        revision.mix.tempo = 102
        second.keep(revision, scene: .rail)
        XCTAssertEqual(journal.draft(for: nil), revision)
        journal.keep(piece, scene: .reef)
        XCTAssertEqual(second.lastSuite?.0, piece)
        XCTAssertEqual(second.lastSuite?.1, .reef)
    }

    func testVisuallyIdenticalReefWithNewUndoHistoryRewritesTheBook() throws {
        let name = "app.chimmo.test.reefundo." + UUID().uuidString
        let storage = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { storage.removePersistentDomain(forName: name) }
        let journal = StarJournal(store: storage)
        let original = work().song()
        journal.keep(original, scene: .reef)
        var edited = original.selecting(1)
        let p = try XCTUnwrap(edited.reef.centers.first)
        for _ in 0..<4 {
            edited.reef.begin(x: p.x, y: p.y, aspect: aspect)
            edited.reef.end()
        }
        edited = edited.selecting(0)
        XCTAssertEqual(edited, original)
        journal.keep(edited, scene: .house)
        let reopened = StarJournal(store: storage)
        var reef = try XCTUnwrap(reopened.draft(for: nil)?.selecting(1).reef)
        reef.undo()
        XCTAssertEqual(reef.count, original.reef.count)
        XCTAssertNotEqual(reef, original.reef)
    }

    func testCorruptMixCannotReplaceAValidDraftOrOpenAsAPrint() throws {
        let name = "app.chimmo.test.invalid." + UUID().uuidString
        let storage = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { storage.removePersistentDomain(forName: name) }
        let journal = StarJournal(store: storage)
        let clean = work()
        journal.keep(clean, scene: .rail)
        let damage: [(inout SuiteMix) -> Void] = [
            { $0.levels = [] }, { $0.muted = [true] }, { $0.shapes[1] = 3 },
            { $0.curves[1] = [0.5] }, { $0.curves = [] }, { $0.chords[1] = -1 },
            { $0.tempo = 55 }, { $0.tempo = 121 }, { $0.bloom[0] = .infinity },
            { $0.levels[1] = .nan }, { $0.curves[1] = Array(repeating: 1.01, count: 32) }
        ]
        for corrupt in damage {
            var broken = clean
            corrupt(&broken.mix)
            XCTAssertFalse(broken.isValid)
            journal.keep(broken, scene: .lake)
            XCTAssertEqual(journal.lastSuite?.0, clean)
            XCTAssertEqual(journal.lastSuite?.1, .rail)
            XCTAssertNil(card(broken).data)
            let untrusted = try PropertyListEncoder().encode(card(broken))
            XCTAssertNil(StarImprint.read(untrusted))
        }
    }

    func testPostcardFreezesAllFourLanesEvenWhenLeadIsMuted() throws {
        var suite = work()
        suite.mix.shapes = [2,1,2]
        for i in 0..<4 {
            suite.mix.draw(i, level: 0, at: 30, after: nil)
            suite.mix.draw(i, level: 1, at: 2, after: 30)
        }
        suite.mix.muted[0] = true
        let captured = suite
        let bytes = try XCTUnwrap(card(suite, scene: .house).data)
        suite.mix = SuiteMix()
        suite.reef.reset()
        let restored = try XCTUnwrap(StarImprint.read(bytes))
        guard case let .suite(stored, scene) = restored.piece else {
            return XCTFail("A saved ensemble must reopen as an ensemble.")
        }
        XCTAssertEqual(scene, .house)
        XCTAssertEqual(stored, captured)
        XCTAssertNotEqual(stored, suite)
        XCTAssertEqual(restored.melody?.score.notes.first?.midi, captured.phrase?.notes.first?.midi)
        let expected = captured.arrangement(aspect: aspect).compactMap { $0.voiced(captured.mix) }
        XCTAssertEqual(restored.piece.events(aspect: aspect), expected)
    }
}

extension StarSuiteTests {
    func testScaleIgnoresSpikesAndRecoversWithoutExceedingCeilings() {
        var scale = StarFrameScale()
        for invalid in [Double.nan, Double.infinity, 0, -1] { scale.observe(seconds: invalid, ceiling: 1.5) }
        scale.observe(seconds: 0.09, ceiling: 1.5)
        for _ in 0..<11 { scale.observe(seconds: 0.003, ceiling: 1.5) }
        XCTAssertEqual(scale.scale, 1.5)
        for _ in 0..<12 { scale.observe(seconds: 0.0067, ceiling: 1.5) }
        XCTAssertEqual(scale.scale, 1.15, accuracy: 0.001)
        for _ in 0..<24 { scale.observe(seconds: 0.001, ceiling: 1) }
        XCTAssertEqual(scale.scale, 1.15, accuracy: 0.001)
        for _ in 0..<60 { scale.observe(seconds: 0.0018, ceiling: 1.5) }
        XCTAssertEqual(scale.scale, 1.5)
    }

    func testHeatAndPowerCapsNeverAffectScoreTime() {
        let live = StarRenderBudget()
        XCTAssertEqual(live.ceiling, 1.5)
        XCTAssertEqual(live.idle, 30)
        XCTAssertEqual(live.active, 60)
        for state in [ProcessInfo.ThermalState.nominal, .fair, .serious, .critical] {
            let economy = StarRenderBudget(thermal: state, conserving: true)
            XCTAssertLessThanOrEqual(economy.ceiling, 1.2)
            XCTAssertLessThanOrEqual(economy.active, 30)
            XCTAssertLessThanOrEqual(economy.idle, 20)
            XCTAssertGreaterThan(economy.idle, 0)
        }
        let hot = StarRenderBudget(thermal: .serious)
        XCTAssertEqual(hot.ceiling, 1)
        XCTAssertEqual(hot.active, 30)
        XCTAssertEqual(hot.idle, 15)
    }

    func testPrintedWaveIsStereoPCMWithTwoTurnsAndRelease() async throws {
        var suite = work()
        suite.mix.tempo = 120
        let url = try await StarInstrument.wave(suite) { _ in }
        defer { StarInstrument.removeWave(url) }
        let bytes = try Data(contentsOf: url)
        let frames = 2 * Int((suite.duration * 48_000).rounded()) + 112_800
        XCTAssertEqual(bytes.count, 44 + 6 * frames)
        XCTAssertEqual(String(decoding: bytes.prefix(4), as: UTF8.self), "RIFF")
        XCTAssertEqual(String(decoding: bytes[8..<12], as: UTF8.self), "WAVE")
        XCTAssertEqual(Array(bytes[20..<28]), [1,0,2,0,128,187,0,0])
        XCTAssertEqual(Array(bytes[32..<36]), [6,0,24,0])
        XCTAssertTrue(bytes[44...].contains { $0 != 0 })
        XCTAssertTrue(bytes.suffix(6).allSatisfy { $0 == 0 })
        let offset = 44 + 112_800 * 6
        let repeatAt = offset + 6 * 48_000 * 8
        XCTAssertEqual(bytes[offset..<offset+24_000], bytes[repeatAt..<repeatAt+24_000])
        StarInstrument.removeWave(url)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    func testSilentOrCancelledExportCannotPublishAFile() async throws {
        var silent = work()
        silent.mix.muted = Array(repeating: true, count: 4)
        do {
            let url = try await StarInstrument.wave(silent) { _ in }
            StarInstrument.removeWave(url)
            XCTFail("Silent score produced a file")
        } catch StarInstrument.WaveFailure.silent {}
        let suite = work()
        let task = Task {
            try await StarInstrument.wave(suite) { _ in withUnsafeCurrentTask { $0?.cancel() } }
        }
        do {
            let url = try await task.value
            StarInstrument.removeWave(url)
            XCTFail("Cancelled export produced a file")
        } catch is CancellationError {}
    }
}
