import Foundation
import simd
import XCTest
@testable import Chimmo

final class StarRailTests: XCTestCase {
    func testTimetablesAreSolvableInBothOrientations() throws {
        for aspect in [320.0/568, 390.0/844, 16.0/9, 844.0/390] {
            var rail = StarRail()
            XCTAssertGreaterThanOrEqual(StarRail.stageCount, 6)
            for index in 1...StarRail.stageCount {
                XCTAssertEqual(rail.stage, index)
                XCTAssertTrue(rail.isEmpty && rail.isValid && !rail.canUndo)
                XCTAssertFalse(rail.isSolved)
                let original = rail
                let controls = rail.controls(aspect: aspect)
                for point in controls {
                    XCTAssertTrue((0.16...0.72).contains(point.y))
                    XCTAssertNotNil(rail.tap(x: point.x, y: point.y, aspect: aspect))
                    rail.undo()
                    XCTAssertEqual(rail, original)
                }
                for _ in 0..<60 where !rail.isSolved {
                    let hint = try XCTUnwrap(rail.hint(aspect: aspect))
                    XCTAssertTrue(controls.contains(hint))
                    let note = try XCTUnwrap(rail.tap(x: hint.x, y: hint.y, aspect: aspect))
                    XCTAssertEqual(note.x, hint.x, accuracy: 0.0001)
                    XCTAssertEqual(note.y, hint.y, accuracy: 0.0001)
                    XCTAssertTrue(rail.isValid)
                    XCTAssertEqual(rail.notes.first?.time, 0)
                    XCTAssertLessThan(rail.notes.count, 65)
                    XCTAssertLessThanOrEqual(rail.duration, 18)
                }
                XCTAssertTrue(rail.isSolved)
                XCTAssertEqual(rail.connectedCount, rail.stationCount)
                XCTAssertNil(rail.hint(aspect: aspect))
                let saved = try JSONEncoder().encode(rail)
                XCTAssertEqual(try JSONDecoder().decode(StarRail.self, from: saved), rail)
                XCTAssertEqual(rail.notes.map(\.midi), rail.notes(aspect: aspect).map(\.midi))
                XCTAssertEqual(rail.notes.map(\.time), rail.notes(aspect: aspect).map(\.time))

                var previous = SIMD2<Float>()
                for frame in 0...Int(rail.duration * 24) {
                    let time = Double(frame) / 24
                    let payload = rail.uniforms(time: time, playhead: time, aspect: aspect)
                    XCTAssertLessThanOrEqual(payload.count, 128)
                    let train = payload[2]
                    let point = SIMD2(train.x,train.y)
                    if frame > 0 { XCTAssertLessThan(simd_distance(previous, point), 0.13) }
                    previous = point
                    XCTAssertEqual(hypot(train.z, train.w), 1, accuracy: 0.0001)
                }
                rail.reset()
                XCTAssertEqual(rail, original)
                rail.advance()
            }
            XCTAssertEqual(rail, StarRail())
        }
    }

    func testInvalidInputsAndBoundedUndo() throws {
        var game = StarRail()
        XCTAssertNil(game.tap(x: .infinity, y: 0.4, aspect: 1))
        XCTAssertNil(game.tap(x: -0.01, y: 0.4, aspect: 1))
        XCTAssertNil(game.tap(x: 0.4, y: .nan, aspect: 1))
        XCTAssertEqual(game, StarRail())
        let point = try XCTUnwrap(game.controls(aspect: 1).first)
        for _ in 0..<177 { game.tap(x: point.x, y: point.y, aspect: 1) }
        XCTAssertTrue(game.isValid)
        for _ in 0..<177 { game.undo() }
        XCTAssertFalse(game.canUndo)
        XCTAssertTrue(game.isValid)
        let data = try JSONEncoder().encode(game)
        let raw = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        for (key, invalid) in ["stage": 0, "moves": -1, "turns": [1], "history": [255]] as [String: Any] {
            var altered = raw
            altered[key] = invalid
            let payload = try JSONSerialization.data(withJSONObject: altered)
            XCTAssertFalse(try JSONDecoder().decode(StarRail.self, from: payload).isValid)
        }
    }
}
