import Foundation
import XCTest
@testable import Chimmo

final class StarReefTests: XCTestCase {
    func testPlantMovePhaseAndRemovalAreReversible() throws {
        var reef = StarReef()
        let low = try XCTUnwrap(reef.begin(x: 0.18, y: 0.65, aspect: 0.46))
        XCTAssertEqual(reef.beats, 4)
        let high = try XCTUnwrap(reef.move(x: 0.83, y: 0.3, aspect: 0.46))
        XCTAssertGreaterThan(high.midi, low.midi)
        XCTAssertEqual(reef.beats, 9)
        reef.end()
        let original = reef
        for quarter in 0..<4 {
            reef.begin(x: 0.83, y: 0.3, aspect: 0.46)
            XCTAssertEqual(reef.phaseIndex, quarter)
            reef.end()
        }
        XCTAssertEqual(original, reef)
        reef.begin(x: 0.83, y: 0.3, aspect: 0.46)
        reef.move(x: 0.993, y: 0.3, aspect: 0.46)
        XCTAssertTrue(reef.removing)
        reef.end()
        XCTAssertTrue(reef.isEmpty)
        reef.undo()
        XCTAssertEqual(original, reef)
        reef.reset()
        reef.undo()
        XCTAssertEqual(original, reef)
    }

    func testShiftingOneVoiceLeavesAllOtherEntrancesAlone() throws {
        var reef = StarReef.seed
        let original = reef.notes
        let p = try XCTUnwrap(reef.centers.first)
        reef.begin(x: p.x, y: p.y, aspect: 0.46)
        let beats = try XCTUnwrap(reef.beats)
        reef.end()
        XCTAssertEqual(reef.notes.filter { $0.x != p.x }, original.filter { $0.x != p.x })
        XCTAssertEqual(try XCTUnwrap(reef.notes.first { $0.x == p.x }).time, 3 / Double(beats), accuracy: 0.0001)
        var solo = StarReef()
        for _ in 0..<2 {
            solo.begin(x: 0.1, y: 0.6, aspect: 1)
            solo.end()
        }
        XCTAssertEqual(solo.notes.first?.time, 1)
        XCTAssertEqual(solo.uniforms(time: 0, playhead: 0, aspect: 1)[2].z, 0)
    }

    func testEveryVoiceAndItsPearlsShareTheSameClock() throws {
        for reef in [StarReef.seed, .prelude] {
            let notes = reef.notes
            XCTAssertEqual(notes.first?.time, 0)
            XCTAssertLessThanOrEqual(notes.count, 96)
            XCTAssertTrue(notes.allSatisfy { (0..<reef.duration).contains($0.time) })
            XCTAssertTrue(zip(notes, notes.dropFirst()).allSatisfy { $0.time <= $1.time })
            for note in notes {
                let board = reef.uniforms(time: 24, playhead: note.time, aspect: 2.12)
                let i = try XCTUnwrap(reef.centers.firstIndex(of: SIMD2(note.x, note.y)))
                XCTAssertEqual(board.count, 1 + reef.count * 3)
                XCTAssertEqual(board[2 + 3 * i].z, 1, accuracy: 0.001)
            }
        }
    }

    func testTransplantedIntervalsAndOrderSurviveEditingAndUndo() throws {
        let pitches = [57, 69, 60, 65, 62]
        let times = [0.0, 0.25, 0.9, 1.2, 2.4]
        var events = pitches.enumerated().map { i, midi in
            StarNote(x: 0.5, y: 0.4, time: times[i], midi: midi, strength: 0.66, beginsStroke: true)
        }
        events.append(StarNote(x: 0.5, y: 0.4, time: 0.25, midi: 45, strength: 0.25, beginsStroke: true))
        var reef = StarReef.seed
        reef.transplant(events)
        XCTAssertEqual(reef.count, pitches.count)
        XCTAssertEqual(reef.notes.prefix(pitches.count).map(\.midi), pitches)
        let bytes = try JSONEncoder().encode(reef)
        let saved = try JSONDecoder().decode(StarReef.self, from: bytes)
        XCTAssertTrue(saved.isValid)
        XCTAssertEqual(saved.notes, reef.notes)
        var reopened = saved
        reopened.undo()
        XCTAssertEqual(reopened, .seed)
        let p = try XCTUnwrap(reef.centers.first)
        reef.begin(x: p.x, y: p.y, aspect: 0.47)
        reef.end()
        XCTAssertNotEqual(reef, saved)
        reef.undo()
        XCTAssertEqual(reef, saved)
        reef.undo()
        XCTAssertEqual(reef, .seed)
    }

    func testLongPhraseKeepsItsEndpointsAndRejectsOverflow() {
        var reef = StarReef()
        let notes = StarMovement.apricot.prelude.notes
        reef.transplant(notes)
        XCTAssertTrue(reef.isFull)
        XCTAssertEqual(reef.notes.first?.midi, notes.first?.midi)
        XCTAssertEqual(reef.notes.prefix(8).last?.midi, notes.last?.midi)
        XCTAssertNil(reef.begin(x: 0.99, y: 0.09, aspect: 0.46))
        XCTAssertEqual(reef.count, 8)
        XCTAssertNil(reef.begin(x: .nan, y: 0.5, aspect: 0.46))
    }

    func testCorruptGardenNeverReachesTheShader() throws {
        let bytes = Data(#"{"flowers":[{"x":0.18,"y":0.33,"phase":54}]}"#.utf8)
        let reef = try JSONDecoder().decode(StarReef.self, from: bytes)
        XCTAssertFalse(reef.isValid)
        XCTAssertTrue(reef.notes.isEmpty)
        XCTAssertEqual(reef.uniforms(time: 1, playhead: nil, aspect: 0.45), [.zero])
    }
}
