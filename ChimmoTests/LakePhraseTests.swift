import XCTest
@testable import Chimmo

final class LakePhraseTests: XCTestCase {
    private let key = StarTuning(root: 60, intervals: [0, 2, 4, 7, 9])

    func testSurfaceHasNoHiddenObjectActions() {
        for aspect in [0.46, 0.65, 1.8, 2.17] {
            for x in [0.08, 0.25, 0.41, 0.53, 0.71, 0.95] {
                XCTAssertEqual(MeadowTouch.shoreline(.init(x,0.59), aspect: aspect, score: StarScore(), immersed: false), .water)
                XCTAssertEqual(MeadowTouch.shoreline(.init(x,0.509), aspect: aspect, score: StarScore(), immersed: false), .lake)
                XCTAssertEqual(MeadowTouch.shoreline(.init(x,0.32), aspect: aspect, score: StarScore(), immersed: true), .blank)
            }
        }
    }

    func testStrokeLatchesPitchAndRespectsDepthAndRests() {
        var lake = LakeStroke()
        let p = SIMD2(0.5,0.58)
        XCTAssertNil(lake.trace(p, now: .nan, tuning: key))
        XCTAssertEqual(lake.trace(p, now: 9, tuning: key)?.midi, 72)
        XCTAssertNil(lake.trace(.init(0.501,0.581), now: 9.2, tuning: key))
        let other = StarTuning(root: 52, intervals: [0, 2, 3, 7, 10])
        XCTAssertEqual(lake.trace(.init(0.5,0.66), now: 9.5, tuning: other)?.midi, 60)
        XCTAssertNil(lake.trace(.init(0.9,0.65), now: 9.52, tuning: key))
        XCTAssertEqual(lake.finish()?.score.notes.map(\.time), [0, 0.5])
        XCTAssertTrue(lake.notes.isEmpty)
        _ = lake.trace(p, now: 15, tuning: key)
        XCTAssertNil(lake.finish())
    }

    func testResponsePreservesOriginalAndPrintsAsOnePiece() throws {
        var lake = LakeStroke()
        for i in 0...5 {
            _ = lake.trace(.init(0.10 + Double(i) * 0.14, 0.61), now: Double(i) * 0.38, tuning: key)
        }
        let call = try XCTUnwrap(lake.finish())
        let response = try XCTUnwrap(call.acrossWater)
        let score = response.score
        XCTAssertEqual(Array(score.notes.prefix(6)), call.score.notes)
        XCTAssertEqual(score.notes.count, 12)
        XCTAssertEqual(score.notes.last!.midi % 12, score.notes[0].midi % 12)
        XCTAssertLessThan(score.notes[6].strength, score.notes.first!.strength)
        XCTAssertEqual(score.notes[6].time - score.notes[5].time, 0.52, accuracy: 1e-7)
        XCTAssertTrue(score.notes[6].beginsStroke)
        XCTAssertTrue(response.kiteScore.isValid)
        let print = StarImprint(piece: .meadow(score), cut: response, sun: 0.61, intensity: 0.2, pitch: 0.5)
        XCTAssertEqual(StarImprint.read(print.data)?.cut, response)
    }

    func testFullPhraseAndEndingNearLimitRemainIntact() {
        var lake = LakeStroke()
        for i in 0..<48 {
            _ = lake.trace(.init(i.isMultiple(of: 2) ? 0.08 : 0.81, 0.62), now: Double(i) * 0.25, tuning: key)
        }
        let full = lake.finish()
        XCTAssertEqual(full?.score.notes.count, 48)
        XCTAssertNil(full?.acrossWater)
        _ = lake.trace(.init(0.3,0.57), now: 9, tuning: key)
        _ = lake.trace(.init(0.7,0.63), now: 24.9, tuning: key)
        XCTAssertNil(lake.finish()?.acrossWater)
    }
}
