import Foundation
import XCTest
@testable import Chimmo

final class FieldMapTests: XCTestCase {
    private typealias Point = SIMD2<Double>

    private func assertPoint(_ actual: Point, _ expected: Point, accuracy: Double = 1.0 / 65535,
                             file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(actual.x, expected.x, accuracy: accuracy, file: file, line: line)
        XCTAssertEqual(actual.y, expected.y, accuracy: accuracy, file: file, line: line)
    }

    private func position(_ snapshot: FieldSnapshot, _ voice: FieldVoice) -> Point {
        Point(snapshot.x[voice.rawValue], snapshot.y[voice.rawValue])
    }

    func testEachHabitatHasItsOwnMotionAndSurvivesAReefPrint() throws {
        let scenes: [(FieldRecipe, AcousticWashKind, [FieldVoice], [FieldVoice])] = [
            (.spring, .streamWater, [.birds, .drops], [.birds]),
            (.pond, .breezePink, [.insects, .frogs], [.insects]),
            (.loggia, .rainBrown, [.bells, .drops], []),
            (.embers, .mistWhite, [.insects, .fire], [.insects])
        ]
        XCTAssertEqual(scenes.map { $0.0 }, FieldRecipe.allCases)
        var garden = StarReef.prelude
        let a = garden.centers[0], b = garden.centers[1]
        garden.begin(x: a.x, y: a.y, aspect: 1)
        garden.move(x: b.x, y: b.y, aspect: 1)
        garden.end()
        for (recipe, weather, active, moving) in scenes {
            let saved = recipe.scene
            let map = try XCTUnwrap(saved.map)
            XCTAssertTrue(map.valid)
            XCTAssertEqual(saved.weather, weather)
            XCTAssertEqual(saved.mix?.active, active)
            XCTAssertEqual(FieldVoice.allCases.filter { map[$0].travels }, moving)
            XCTAssertEqual(FieldVoice.allCases.filter { map[$0].closed }, recipe == .pond ? [.insects] : [])
            let card = StarImprint(piece: .reef(garden), cut: nil, sun: 0.24, intensity: 0.6, pitch: 0.4, habitat: saved)
            let read = try XCTUnwrap(StarImprint.read(card.data))
            XCTAssertEqual(read.habitat, saved)
            XCTAssertEqual(read.piece.events(aspect: 1), garden.notes)
        }
    }

    func testLegacyBookmarksAndCardsWithoutGeometryOrHabitatStillDecode() throws {
        struct OldBookmark: Encodable {
            let weather = "rainBrown"
            let level = 0.25
            let voices = [0.4, 0, 0, 0, 0.71, 0]
        }
        struct OldCard: Encodable {
            let piece = StarPiece.meadow(StarMovement.jade.prelude)
            let sun = 0.75, intensity = 0.52, pitch = 0.27
        }
        let encoder = PropertyListEncoder()
        let data = try encoder.encode(OldBookmark())
        let saved = try PropertyListDecoder().decode(FieldBookmark.self, from: data)
        XCTAssertNil(saved.map)
        XCTAssertEqual(saved.mix?.active, [.birds, .bells])
        XCTAssertEqual(saved.mix?[.bells], 0.71)
        XCTAssertEqual(saved.weather, .rainBrown)
        XCTAssertEqual(saved.level, 0.25)
        var card = try XCTUnwrap(StarImprint.read(try encoder.encode(OldCard())))
        XCTAssertNil(card.habitat)
        let original = card.piece.events(aspect: 1)
        XCTAssertEqual(original, StarMovement.jade.prelude.notes)
        card.habitat = saved
        let restored = try XCTUnwrap(StarImprint.read(card.data))
        XCTAssertEqual(restored.habitat, saved)
        XCTAssertEqual(restored.piece.events(aspect: 1), original)
    }

    func testInvalidGeometryAndLevelsAreRejectedBeforeInstallationAndPrinting() throws {
        typealias Record = [String: Any]
        let pin: Record = ["knots": [0], "seconds": 0, "closed": false]
        let line = Array(0..<32)
        let mix = [0.4, 0, 0, 0, 0, 0]
        func decode(_ routes: [Record], _ level: Double, _ voices: [Double]) throws -> FieldBookmark? {
            let source: Record = ["weather": "rainBrown", "level": level, "voices": voices, "map": ["routes": routes]]
            let bytes = try PropertyListSerialization.data(fromPropertyList: source, format: .binary, options: 0)
            return try? PropertyListDecoder().decode(FieldBookmark.self, from: bytes)
        }
        func reject(_ routes: [Record], level: Double = 0.4, voices: [Double] = mix,
                    file: StaticString = #filePath, line: UInt = #line) throws {
            guard let bookmark = try decode(routes, level, voices) else { return }
            XCTAssertNil(bookmark.mix, file: file, line: line)
            let card = StarImprint(piece: .meadow(StarMovement.iris.prelude), cut: nil,
                                   sun: 0.2, intensity: 0.5, pitch: 0.3, habitat: bookmark)
            XCTAssertNil(card.data, file: file, line: line)
            XCTAssertNil(StarImprint.read(try PropertyListEncoder().encode(card)), file: file, line: line)
        }

        let pins = Array(repeating: pin, count: 6)
        XCTAssertEqual(try decode(pins, 0, mix)?.mix?.active, [.birds])
        XCTAssertEqual(try decode(pins, 1, Array(repeating: 0, count: 6))?.mix?.active, [])
        for seconds in [5.0, 60.0] {
            var good = pins
            good[5] = ["knots": line, "seconds": seconds, "closed": false]
            XCTAssertNotNil(try decode(good, 0, mix)?.mix)
        }
        try reject([])
        try reject(pins + [pin])
        try reject(Array(pins.dropLast()))
        for (knots, seconds, closed) in [
            ([], 0.0, false), ([0], 0.0, true), ([0], 5.0, false), ([-1], 0.0, false),
            ([4_294_967_296], 0.0, false), (Array(line.dropLast()), 10.0, false),
            (line + [0], 10.0, true), (line, 8.0, true), (line, 4.999, false),
            (line, 60.001, false), (line, Double.nan, false), (line, Double.infinity, false)
        ] {
            var bad = pins
            bad[5] = ["knots": knots, "seconds": seconds, "closed": closed]
            try reject(bad)
        }
        try reject(pins, voices: Array(mix.dropLast()))
        try reject(pins, voices: mix + [0])
        for value in [-0.001, 1.001, Double.nan, Double.infinity] {
            try reject(pins, level: value)
            try reject(pins, voices: [0.4, 0, 0, value, 0, 0])
        }
        try reject(pins, level: 0.02, voices: Array(repeating: 0.02, count: 6))
    }

    func testShortestRoutesLeaveRoomForEachSpokenReply() {
        for var path in [FieldPath(drawing: [Point(0, 0), Point(0.1, 0)]),
                         FieldPath(drawing: [Point(0, 0), Point(0.2, 0.1), Point(0, 0)])] {
            for j in 0..<7 { path.toggleBead(j) }
            var prior = -10.0
            var count = 0
            for i in 1...Int(path.seconds * 200) {
                let t = Double(i) / 100
                if path.rings(from: t - 0.01, to: t) {
                    XCTAssertGreaterThan(t - prior, 1.55)
                    prior = t
                    count += 1
                }
            }
            XCTAssertEqual(count, path.closed ? 14 : 28)
        }
    }

    func testPearlsSoundOncePerPassAndSurviveAStoredCard() throws {
        var map = FieldMap()
        var path = FieldPath(drawing: [Point(0, 0), Point(1, 1)])
        for j in 0..<7 { path.toggleBead(j) }
        map[.birds] = path
        var journey = FieldJourney()
        journey.install(map, revision: 1, restart: true)
        journey.levels[0] = 0.7
        var calls = 0
        for _ in 0..<1200 {
            if journey.advance(path.seconds / 1200) == 1 { calls += 1 }
        }
        XCTAssertEqual(calls, 14)
        journey.levels = .zero
        XCTAssertEqual(journey.advance(path.seconds / 2), 0)
        let card = StarImprint(piece: .meadow(StarScore()), cut: nil, sun: 0.3, intensity: 0.6, pitch: 0.4,
                               habitat: FieldBookmark(FieldRecipe.spring.scene.mix!, weather: .rainBrown, level: 0, map: map))
        XCTAssertEqual(StarImprint.read(card.data)?.habitat?.map?[.birds].lights, 127)
        for j in 0..<7 { path.toggleBead(j) }
        XCTAssertEqual(path.lights, 0)
        XCTAssertFalse(path.rings(from: 0, to: path.seconds / 2))
    }

    func testEditingACircularChimeDoesNotRewindOrStrikeAtTheSeam() {
        var map = FieldMap()
        map[.bells] = FieldPath(drawing: [Point(0, 0), Point(1, 0), Point(1, 1), Point(0, 0)])
        var journey = FieldJourney()
        journey.install(map, revision: 1, restart: true)
        journey.levels[4] = 0.53
        let period = map[.bells].seconds
        journey.advance(period * 0.2)
        let was = position(journey.snapshot, .bells)
        map[.bells].toggleBead(3)
        journey.install(map, revision: 2, restart: false)
        journey.advance(0)
        assertPoint(position(journey.snapshot, .bells), was)
        XCTAssertEqual(journey.advance(period * 0.34), 16)
        XCTAssertEqual(journey.advance(period * 0.44), 0)
        XCTAssertEqual(journey.advance(period * 0.06), 0)
        XCTAssertEqual(journey.advance(period * 0.5), 16)
        XCTAssertEqual(journey.advance(0), 0)
    }

    func testStationaryOrInvalidInputProducesOneBoundedPoint() {
        for path in [FieldPath(drawing: []), FieldPath(drawing: [Point(.nan, 1), Point(0, .infinity)]),
                     FieldPath(at: Point(-.infinity, .nan))] {
            XCTAssertTrue(path.valid)
            XCTAssertFalse(path.travels)
            XCTAssertEqual(path.points.count, 1)
            assertPoint(path.position(0), Point(0.5, 0.5))
        }
        let pin = FieldPath(drawing: [Point(0.02, 0.98), Point(-1, 2)])
        XCTAssertEqual(pin, FieldPath(at: Point(0, 1)))
        assertPoint(pin.position(.infinity), Point(0, 1))
    }

    func testOpenStrokeReturnsToTheReleasePointWithoutFingerTimingOrJumps() {
        let a = Point(0, 0.4), b = Point(1, 0.4)
        let path = FieldPath(drawing: [a, a, Point(0.001, 0.4), Point(0.001, 0.4), Point(.nan, 0), b])
        XCTAssertTrue(path.valid && path.travels && !path.closed)
        XCTAssertEqual(path.points.count, 32)
        for (i, p) in path.points.enumerated() { assertPoint(p, Point(Double(i) / 31, 0.4)) }
        let t = path.seconds
        assertPoint(path.position(0), b)
        assertPoint(path.position(t / 4), Point(0.5, 0.4))
        assertPoint(path.position(t / 2), a)
        assertPoint(path.position(t), b)
        assertPoint(path.position(t * 0.15), path.position(t * 0.85))
        assertPoint(path.position(t - 0.001), path.position(0.001))
    }

    func testNearlyClosedStrokeJoinsTheSeamInOneDirection() {
        let ring = FieldPath(drawing: [Point(0, 0), Point(1, 0), Point(1, 1), Point(0, 1), Point(0, 0.07)])
        XCTAssertTrue(ring.valid && ring.closed && ring.travels)
        XCTAssertEqual(ring.points.first, ring.points.last)
        let t = ring.seconds
        assertPoint(ring.position(t / 8), Point(0.5, 0))
        assertPoint(ring.position(t * 3 / 8), Point(1, 0.5))
        assertPoint(ring.position(t * 5 / 8), Point(0.5, 1))
        assertPoint(ring.position(t * 7 / 8), Point(0, 0.5))
        assertPoint(ring.position(t), ring.position(0))
        assertPoint(ring.position(-0.01), ring.position(t - 0.01))
    }

    func testVeryLongGestureKeepsConstantArchiveSizeAndFinitePlayback() throws {
        let stroke = (0..<100_000).map { Point(Double($0 % 2), Double($0 % 17) / 16) }
        let path = FieldPath(drawing: stroke)
        XCTAssertTrue(path.valid)
        XCTAssertEqual(path.seconds, 60)
        XCTAssertEqual(path.points.count, 32)
        let data = try PropertyListEncoder().encode(path)
        XCTAssertLessThan(data.count, 1024)
        XCTAssertEqual(try PropertyListDecoder().decode(FieldPath.self, from: data), path)
        for t in [-Double.infinity, .nan, .greatestFiniteMagnitude] + (0...600).map({ Double($0) * 0.13 }) {
            let p = path.position(t)
            XCTAssertTrue((0...1).contains(p.x) && (0...1).contains(p.y))
        }
    }

    func testDragPauseEditsAndSwitchingScenesPreserveIndependentClocks() throws {
        var map = try XCTUnwrap(FieldRecipe.spring.scene.map)
        let pond = try XCTUnwrap(FieldRecipe.pond.scene.map)
        map[.insects] = pond[.insects]
        var journey = FieldJourney()
        journey.install(map, revision: 1, restart: true)
        journey.levels = SIMD8(repeating: 0.5)
        journey.advance(3)
        let initial = journey.snapshot
        journey.levels[FieldVoice.birds.rawValue] = 0.02
        journey.advance(2)
        assertPoint(position(journey.snapshot, .birds), map[.birds].position(3))
        assertPoint(position(journey.snapshot, .insects), map[.insects].position(5))
        journey.levels[FieldVoice.birds.rawValue] = 0.5
        let held = Point(0.81, 0.93)
        journey.drag = (.birds, held)
        journey.advance(1)
        assertPoint(position(journey.snapshot, .birds), held)
        assertPoint(position(journey.snapshot, .insects), map[.insects].position(6))
        journey.drag = nil
        journey.advance(1)
        assertPoint(position(journey.snapshot, .birds), map[.birds].position(4))

        map[.birds] = FieldPath(drawing: [Point(0.3, 0.1), held])
        journey.drag = (.birds, held)
        journey.install(map, revision: 2, restart: false)
        XCTAssertNil(journey.drag)
        journey.advance(1)
        XCTAssertEqual(journey.snapshot.revision, 2)
        assertPoint(position(journey.snapshot, .birds), map[.birds].position(1))
        assertPoint(position(journey.snapshot, .insects), map[.insects].position(8))
        journey.install(pond, revision: 3, restart: true)
        journey.advance(0)
        XCTAssertEqual(journey.snapshot.revision, 3)
        for voice in FieldVoice.allCases { assertPoint(position(journey.snapshot, voice), pond[voice].position(0)) }
        XCTAssertEqual(initial.revision, 1)
        assertPoint(position(initial, .insects), pond[.insects].position(3))
    }

    func testPeakDisplayHasIndependentImmediateAttacksAndTimeBasedDecay() {
        var journey = FieldJourney()
        journey.install(FieldMap(), revision: 42, restart: true)
        journey.advance(0)
        journey.measure(SIMD8(0.03125, 0, 0.25, 0, 0, 0, 1, 1), dt: 0.01)
        let frame = journey.snapshot
        XCTAssertEqual(frame.light, SIMD8(0.5, 0, 1, 0, 0, 0, 0, 0))
        var other = journey
        for _ in 0..<10 { journey.measure(.zero, dt: 0.01) }
        other.measure(.zero, dt: 0.1)
        XCTAssertEqual(journey.snapshot.light[2], other.snapshot.light[2], accuracy: 0.000001)
        XCTAssertLessThan(journey.snapshot.light[2], frame.light[2])
        XCTAssertGreaterThan(journey.snapshot.light[0], 0)
        journey.measure(SIMD8(0, 0, 0, 0, 0, 0.125, 0, 0), dt: 0.01)
        XCTAssertEqual(journey.snapshot.light[5], 1)
        XCTAssertEqual(journey.snapshot.x, frame.x)
        XCTAssertEqual(journey.snapshot.y, frame.y)
        XCTAssertEqual(journey.snapshot.revision, 42)
    }

    func testMaximumScoreWithSixMovingVoicesFitsBothArchiveBudgets() throws {
        var mix = FieldMix()
        var map = FieldMap()
        for voice in FieldVoice.allCases {
            let h = Double(voice.rawValue + 1) / 7
            mix.set(voice, to: h)
            map[voice] = FieldPath(drawing: [Point(0, h), Point(0.53, 1 - h), Point(1, h)])
        }
        let saved = FieldBookmark(mix, weather: .rainBrown, level: 0.6, map: map)
        XCTAssertLessThan(try PropertyListEncoder().encode(saved).count, 16_384)

        func page(_ i: Int) -> StarSuite {
            let notes = (0..<StarScore.limit).map { j in
                let phase = Double(i * StarScore.limit + j + 1) / 400
                return StarNote(x: phase, y: phase * 0.83, time: Double(j) * (0.22 + Double(i) / 100),
                                midi: 43 + j, strength: 0.3 + phase * 0.7, beginsStroke: j == 0)
            }
            let cut = StarCut(score: StarScore(notes: notes), track: nil, sketch: nil, offset: 0)
            var section = StarSuite(source: cut, atlas: StarAtlas(), rail: StarRail(), reef: .prelude)
            for p in 0..<4 {
                for t in 0..<32 { section.mix.draw(p, level: Double(128 * i + 32 * p + t) / 1024, at: t, after: nil) }
            }
            return section
        }
        var book = page(0)
        for i in 1..<StarSuite.sectionLimit { book = book.appending(page(i)) }
        XCTAssertEqual(book.sectionCount, StarSuite.sectionLimit)
        XCTAssertTrue(book.sections.allSatisfy { $0.source.score.notes.count == StarScore.limit })
        for work in [book.sections[0], book.selecting(3)] {
            let card = StarImprint(piece: .suite(work, .lake), cut: work.source,
                                   sun: 0.3, intensity: 0.4, pitch: 0.6, habitat: saved)
            let data = try XCTUnwrap(card.data)
            XCTAssertLessThanOrEqual(data.count, work.sectionCount == 1 ? 65_536 : StarSuite.byteLimit)
            let restored = try XCTUnwrap(StarImprint.read(data))
            XCTAssertEqual(restored.habitat, saved)
            guard case let .suite(copy, scene) = restored.piece else { return XCTFail() }
            XCTAssertEqual(scene, .lake)
            XCTAssertEqual(copy, work)
            XCTAssertNil(StarImprint.read(Data(data.dropLast())))
        }
    }
}
