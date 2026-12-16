import Foundation
import XCTest
@testable import Chimmo

final class AtlasArrangementTests: XCTestCase {
    func testLegacyRouteRestoresWithItsOriginalTimingAndSound() throws {
        let data = Data(#"{"index":0,"path":[2,1,0,2,3,4,5,0]}"#.utf8)
        let map = try JSONDecoder().decode(StarAtlas.self, from: data)
        XCTAssertEqual(map, StarAtlas().demonstration)
        XCTAssertEqual(map.resonance, .zero)
        XCTAssertTrue(map.isSolved && map.isValid)
        let notes = map.events(aspect: 0.46)
        XCTAssertEqual(notes.count, 14)
        XCTAssertEqual(notes.first?.midi, map.chart.tonic - 12)
        XCTAssertEqual(notes.filter { $0.strength > 0.4 }.map(\.time), map.times)
        XCTAssertEqual(map.times[1], 0.38)
        XCTAssertEqual(map.duration, try XCTUnwrap(map.times.last) + 2.76)
    }

    func testUndoInterleavesTurnsWithRouteAndSurvivesSaving() throws {
        var map = StarAtlas()
        XCTAssertFalse(map.turn(2))
        XCTAssertTrue(map.visit(2))
        let plain = map
        XCTAssertTrue(map.turn(2))
        let first = map
        XCTAssertEqual(map.ornament(2), 1)
        XCTAssertTrue(map.visit(1))
        let extended = map
        XCTAssertFalse(map.turn(2))
        XCTAssertTrue(map.turn(1))
        XCTAssertTrue(map.turn(1))
        let bytes = try JSONEncoder().encode(map)
        var loaded = try JSONDecoder().decode(StarAtlas.self, from: bytes)
        XCTAssertTrue(loaded.isValid)
        XCTAssertEqual(loaded.ornament(1), 2)
        loaded.undo()
        XCTAssertEqual(loaded.ornament(1), 1)
        loaded.undo()
        XCTAssertEqual(loaded, extended)
        loaded.undo()
        XCTAssertEqual(loaded, first)
        loaded.undo()
        XCTAssertEqual(loaded, plain)
        loaded.undo()
        XCTAssertEqual(loaded, StarAtlas())
    }

    func testOrnamentsRepeatAtEveryVisitAndRespectBorrowedMelody() throws {
        var map = StarAtlas().demonstration
        let phrase = try XCTUnwrap(StarPhrase(notes: StarMovement.iris.prelude.notes))
        let original = map.events(aspect: 1, phrase: phrase)
        let originalClock = map.times
        for mode in 1...2 {
            XCTAssertTrue(map.turn(2))
            XCTAssertTrue(map.isValid && map.isSolved)
            let clock = map.times
            let music = map.events(aspect: 1, phrase: phrase)
            XCTAssertEqual(music.count, original.count + 4)
            XCTAssertEqual(music.filter { $0.strength > 0.4 }.map(\.midi), original.filter { $0.strength > 0.4 }.map(\.midi))
            let delay = mode == 1 ? 0.19 : 0.095
            XCTAssertEqual(clock[1] - originalClock[1], delay, accuracy: 1e-9)
            XCTAssertEqual(clock[4] - originalClock[4], 2 * delay, accuracy: 1e-9)
            let preview = map.preview(2, aspect: 1, phrase: phrase)
            let replies = music.filter { $0.time >= clock[3] && $0.time < clock[4] && $0.strength != 0.4 }
            XCTAssertEqual(preview.count, 3)
            XCTAssertEqual(preview.map(\.midi), replies.map(\.midi))
            for (a, b) in zip(preview, replies) { XCTAssertEqual(a.time, b.time - clock[3], accuracy: 1e-9) }
            if mode == 1 {
                XCTAssertGreaterThan(preview[1].midi, preview[0].midi)
                XCTAssertEqual(preview[2].midi, preview[0].midi + 12)
            } else {
                XCTAssertEqual(preview[1].midi, preview[0].midi - 12)
                XCTAssertEqual(preview[2].midi, phrase.notes[2].midi - 12)
            }
        }
        XCTAssertTrue(map.turn(2))
        XCTAssertEqual(map.events(aspect: 1, phrase: phrase), original)
    }

    func testDenseArrangementsFitTheClockInBothDirectionsAndOrientations() throws {
        var world = StarAtlas()
        for _ in StarAtlas.charts.indices {
            for route in [world.chart.route, Array(world.chart.route.reversed())] {
                var map = world
                for node in route { XCTAssertTrue(map.visit(node)) }
                for _ in 0..<2 {
                    for node in map.chart.stars.indices { XCTAssertTrue(map.turn(node)) }
                    let events = map.events(aspect: 0.46)
                    XCTAssertTrue(map.isSolved && map.isValid)
                    XCTAssertEqual(map.path, route)
                    XCTAssertEqual(events.map(\.time), events.map(\.time).sorted())
                    XCTAssertEqual(events.map(\.midi), map.events(aspect: 2.16).map(\.midi))
                    XCTAssertEqual(events.map(\.time), map.events(aspect: 2.16).map(\.time))
                    XCTAssertTrue(events.allSatisfy { (36...96).contains($0.midi) && (0...1).contains($0.strength) })
                    XCTAssertEqual(try XCTUnwrap(events.last).time + 2.1, map.duration, accuracy: 1e-8)
                    XCTAssertLessThanOrEqual(events.count, 96)
                    XCTAssertLessThanOrEqual(map.duration, 18)
                }
                map.reset()
                XCTAssertEqual(map, world)
            }
            world.advance()
        }
    }

    func testRapidTurnsStayBoundedAndDamagedOrnamentsAreRejected() throws {
        var map = StarAtlas().demonstration
        for i in 0..<240 { map.turn(i % map.chart.stars.count) }
        let bytes = try JSONEncoder().encode(map)
        XCTAssertTrue(map.isValid)
        XCTAssertLessThan(bytes.count, 8192)
        XCTAssertFalse(map.turn(-1))
        XCTAssertFalse(map.turn(99))
        XCTAssertTrue(map.preview(-1, aspect: 1).isEmpty)
        let bad = Data(#"{"index":0,"path":[2],"arrangement":{"modes":[0,0,99,0,0,0],"history":[]}}"#.utf8)
        XCTAssertFalse(try JSONDecoder().decode(StarAtlas.self, from: bad).isValid)
        for _ in 0..<244 {
            map.undo()
            XCTAssertTrue(map.isValid)
        }
        XCTAssertEqual(map, StarAtlas())
    }
}
