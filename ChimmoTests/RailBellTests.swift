import Foundation
import simd
import XCTest
@testable import Chimmo

final class RailBellTests: XCTestCase {
    private let ratio = 390.0 / 844

    private func solve(_ rail: inout StarRail) throws {
        for _ in 0..<60 where !rail.isSolved {
            let p = try XCTUnwrap(rail.hint(aspect: ratio))
            XCTAssertNotNil(rail.tap(x: p.x, y: p.y, aspect: ratio))
        }
        XCTAssertTrue(rail.isSolved)
    }

    func testLegacyTimetableAndMixedUndo() throws {
        let data = Data("""
        {"stage":1,"moves":0,"turns":[0,0,0,0,0,0,0,0,0,0,0,3,0,1,0,0,0,0,0,0],"history":[]}
        """.utf8)
        var line = try JSONDecoder().decode(StarRail.self, from: data)
        XCTAssertTrue(line.isValid)
        XCTAssertEqual(line, StarRail())
        let source = try XCTUnwrap(line.notes(aspect: ratio).first)
        XCTAssertEqual(line.bell(x: source.x, y: source.y, aspect: ratio), 0)
        let initial = line.notes
        let hint = line.hint(aspect: ratio)
        line.tap(x: source.x, y: source.y, aspect: ratio)
        XCTAssertEqual(line.bellCount, 1)
        XCTAssertLessThan(line.duration, StarRail().duration)
        XCTAssertEqual(line.hint(aspect: ratio), hint)
        try solve(&line)
        let p = try XCTUnwrap(line.playableControls(aspect: ratio).dropFirst().first)
        line.tap(x: p.x, y: p.y, aspect: ratio)
        XCTAssertEqual(line.bellCount, 2)
        let restored = try JSONDecoder().decode(StarRail.self, from: JSONEncoder().encode(line))
        XCTAssertTrue(restored.isValid)
        XCTAssertEqual(restored, line)
        while line.canUndo { line.undo() }
        XCTAssertEqual(line.notes, initial)
        XCTAssertEqual(line, StarRail())
    }

    func testStationTempoStopsAtNextPlatform() throws {
        var line = StarRail()
        try solve(&line)
        let base = line
        let start = try XCTUnwrap(line.notes(aspect: ratio).first)
        let times = line.notes.filter { $0.strength > 0.4 }.map(\.time)
        for mode in [1, 2, 3, 0] {
            line.tap(x: start.x, y: start.y, aspect: ratio)
            XCTAssertEqual(line.bell(x: start.x, y: start.y, aspect: ratio), mode)
            let track = line.notes.filter { $0.strength > 0.4 }
            let pace = [0.56, 0.45, 0.65, 0.69][mode]
            XCTAssertEqual(track[1].time, 0.24 + pace, accuracy: 1e-8)
            XCTAssertEqual(track[2].time - track[1].time, mode == 2 ? 0.47 : pace, accuracy: 1e-8)
            XCTAssertEqual(track[4].time - track[3].time, times[4] - times[3], accuracy: 1e-8)
            XCTAssertTrue(line.isSolved && line.isValid)
        }
        XCTAssertEqual(line.notes, base.notes)
        XCTAssertEqual(line.bellCount, 0)
        for _ in 0..<4 { line.undo() }
        XCTAssertEqual(line, base)
    }

    func testDenseWindChimesRemainInSyncThroughEveryBend() throws {
        var line = StarRail()
        for _ in 1...StarRail.stageCount {
            try solve(&line)
            let lead = line.notes.filter { $0.strength > 0.4 }.map(\.midi)
            for mode in 1...3 {
                let aspect = mode == 2 ? 844.0 / 390 : ratio
                let controls = line.playableControls(aspect: aspect)
                for p in controls {
                    XCTAssertNotNil(line.tap(x: p.x, y: p.y, aspect: aspect))
                    XCTAssertEqual(line.bell(x: p.x, y: p.y, aspect: aspect), mode)
                }
                XCTAssertTrue(line.isSolved && line.isValid)
                XCTAssertEqual(line.bellCount, controls.count)
                let notes = line.notes(aspect: aspect)
                XCTAssertEqual(notes.filter { $0.strength > 0.4 }.map(\.midi), lead)
                XCTAssertEqual(notes.count, lead.count * (mode == 3 ? 3 : 2))
                XCTAssertLessThanOrEqual(notes.count, 64)
                XCTAssertTrue(notes.allSatisfy { (36...96).contains($0.midi) })
                XCTAssertLessThanOrEqual(line.duration, 18)
                for (a, b) in zip(notes, notes.dropFirst()) {
                    XCTAssertGreaterThanOrEqual(b.time - a.time, 0.10)
                }
                let end = Int(line.duration * 24)
                var last = SIMD2<Float>()
                for i in 0...end {
                    let time = Double(i) / 24
                    let frame = line.uniforms(time: time, playhead: time, aspect: aspect)
                    XCTAssertLessThanOrEqual(frame.count, 128)
                    let point = SIMD2(frame[2].x, frame[2].y)
                    if i > 0 { XCTAssertLessThan(simd_distance(last, point), 0.13) }
                    last = point
                }
            }
            line.advance()
            XCTAssertEqual(line.bellCount, 0)
        }
    }

    func testRejectDamagedBanksAndBoundedUndo() throws {
        var line = StarRail()
        let first = try XCTUnwrap(line.notes(aspect: ratio).first)
        for _ in 0..<173 { line.tap(x: first.x, y: first.y, aspect: ratio) }
        XCTAssertTrue(line.isValid)
        for _ in 0..<128 { line.undo() }
        XCTAssertFalse(line.canUndo)
        XCTAssertTrue(line.isValid)
        let data = try JSONEncoder().encode(line)
        var raw = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        for invalid in [[1], Array(repeating: 4, count: 20), Array(repeating: 1, count: 20)] {
            raw["bells"] = invalid
            let payload = try JSONSerialization.data(withJSONObject: raw)
            XCTAssertFalse(try JSONDecoder().decode(StarRail.self, from: payload).isValid)
        }
    }
}
