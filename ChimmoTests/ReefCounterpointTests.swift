import Foundation
import XCTest
@testable import Chimmo

final class ReefCounterpointTests: XCTestCase {
    private func link(_ reef: inout StarReef, _ from: Int, _ to: Int, preview: Int, aspect: Double = 0.46) {
        let a = reef.centers[from]
        let b = reef.centers[to]
        let centers = reef.centers
        reef.begin(x: a.x, y: a.y, aspect: aspect)
        reef.move(x: b.x, y: b.y, aspect: aspect)
        XCTAssertEqual(reef.duetPreview, preview)
        XCTAssertEqual(reef.centers, centers)
        let board = reef.uniforms(time: 0, playhead: nil, aspect: aspect)
        XCTAssertEqual(board[3 + 3 * from].w, preview == 0 ? 6 : Float(preview + 3))
        reef.end()
        XCTAssertNil(reef.duetPreview)
        XCTAssertEqual(reef.centers, centers)
    }

    func testLegacySoloThenHalfBeatImitationInversionAndUnthreading() throws {
        let bytes = Data(#"{"flowers":[{"x":0.14,"y":0.45,"phase":0},{"x":0.74,"y":0.41,"phase":0}]}"#.utf8)
        var reef = try JSONDecoder().decode(StarReef.self, from: bytes)
        let before = reef
        let original = reef.notes
        XCTAssertEqual(original.count, 12)
        link(&reef, 0, 1, preview: 1)
        let answer = reef.notes.filter { !$0.beginsStroke }
        XCTAssertEqual(answer.map(\.time), [1.5, 4.5, 7.5, 10.5])
        XCTAssertTrue(answer.allSatisfy { $0.x == 0.74 && $0.y == 0.41 })
        XCTAssertGreaterThan(answer[1].midi, answer[0].midi)
        XCTAssertEqual(reef.notes.filter { $0.beginsStroke && $0.x == 0.74 }, original.filter { $0.x == 0.74 })
        let first = reef
        link(&reef, 0, 1, preview: 2, aspect: 2.16)
        let mirror = reef.notes.filter { !$0.beginsStroke }
        XCTAssertEqual(mirror.map(\.time), answer.map(\.time))
        XCTAssertLessThan(mirror[1].midi, mirror[0].midi)
        link(&reef, 0, 1, preview: 0)
        XCTAssertEqual(reef, before)
        XCTAssertEqual(reef.notes, original)
        reef.undo()
        XCTAssertEqual(reef.notes.filter { !$0.beginsStroke }, mirror)
        reef.undo()
        XCTAssertEqual(reef, first)
    }

    func testEveryReplyHitsItsReceiverOnTheSameFrameWithoutRecursion() throws {
        var reef = StarReef.prelude
        for i in 0..<reef.count {
            link(&reef, i, (i + 1) % reef.count, preview: 1)
        }
        let notes = reef.notes
        XCTAssertGreaterThan(notes.count, StarReef.prelude.notes.count)
        XCTAssertLessThanOrEqual(notes.count, 2 * StarReef.prelude.notes.count)
        XCTAssertTrue(zip(notes, notes.dropFirst()).allSatisfy { $0.time <= $1.time })
        for n in notes {
            XCTAssertTrue((0..<reef.duration).contains(n.time))
            XCTAssertTrue((0...1).contains(n.strength) && (36...96).contains(n.midi))
            let board = reef.uniforms(time: 0, playhead: n.time, aspect: 2.16)
            let to = try XCTUnwrap(reef.centers.firstIndex(of: SIMD2(n.x, n.y)))
            XCTAssertEqual(board.count, 1 + 3 * reef.count)
            XCTAssertEqual(board[2 + 3 * to].z, 1, accuracy: 0.0001)
            if !n.beginsStroke {
                let from = (to + reef.count - 1) % reef.count
                XCTAssertEqual(board[3 + 3 * from].z, 1, accuracy: 0.0001)
            }
        }
    }

    func testReindexAfterRemovalAndPersistedUndoRestoreBothEnds() throws {
        var reef = StarReef.seed
        link(&reef, 0, 2, preview: 1)
        link(&reef, 2, 0, preview: 1)
        link(&reef, 1, 2, preview: 1)
        let connected = reef
        let p = reef.centers[1]
        reef.begin(x: p.x, y: p.y, aspect: 0.46)
        reef.move(x: 0.991, y: p.y, aspect: 0.46)
        reef.end()
        XCTAssertTrue(reef.isValid)
        let board = reef.uniforms(time: 0, playhead: nil, aspect: 0.7)
        XCTAssertEqual(board[3].x, board[4].x)
        XCTAssertEqual(board[6].x, board[1].x)
        let data = try JSONEncoder().encode(reef)
        var copy = try JSONDecoder().decode(StarReef.self, from: data)
        XCTAssertEqual(copy.notes, reef.notes)
        copy.undo()
        XCTAssertEqual(copy, connected)
        let last = copy.centers[2]
        copy.begin(x: last.x, y: last.y, aspect: 1)
        copy.move(x: 0.008, y: last.y, aspect: 1)
        copy.end()
        XCTAssertTrue(copy.isValid)
        XCTAssertTrue(copy.notes.allSatisfy(\.beginsStroke))
    }

    func testWithdrawFromTargetAndTransplantRetainExistingEditingSemantics() {
        var reef = StarReef.seed
        let a = reef.centers[0], b = reef.centers[1]
        reef.begin(x: a.x, y: a.y, aspect: 1)
        reef.move(x: 0.63, y: 0.4, aspect: 1)
        reef.move(x: b.x, y: b.y, aspect: 1)
        XCTAssertEqual(reef.duetPreview, 1)
        reef.move(x: 0.21, y: 0.23, aspect: 1)
        XCTAssertNil(reef.duetPreview)
        reef.end()
        XCTAssertEqual(reef.centers[0], SIMD2(0.21, 0.23))
        XCTAssertTrue(reef.notes.allSatisfy(\.beginsStroke))
        link(&reef, 0, 2, preview: 1)
        let old = reef
        reef.transplant(StarMovement.iris.prelude.notes)
        XCTAssertTrue(reef.notes.allSatisfy(\.beginsStroke))
        reef.undo()
        XCTAssertEqual(reef, old)
    }

    func testReceiverAfterglowSurvivesNextDepartureAndPhaseStaysIndependent() throws {
        let bytes = Data(#"{"flowers":[{"x":0.92,"y":0.19,"phase":0},{"x":0.11,"y":0.69,"phase":0}]}"#.utf8)
        var reef = try JSONDecoder().decode(StarReef.self, from: bytes)
        link(&reef, 0, 1, preview: 1)
        let pulse = reef.uniforms(time: 0, playhead: 1, aspect: 1)[5].z
        XCTAssertEqual(Double(pulse), exp(-0.5 * 4.3), accuracy: 0.0001)
        let before = reef.notes.filter { !$0.beginsStroke }
        reef.begin(x: 0.11, y: 0.69, aspect: 1)
        reef.end()
        XCTAssertEqual(reef.notes.filter { !$0.beginsStroke }.map(\.time), before.map(\.time))
        XCTAssertTrue(reef.notes.allSatisfy { (36...96).contains($0.midi) })
    }

    func testSelfReferencesAndDanglingLinksNeverReachTheBoard() throws {
        for index in [-1, 0, 1, 100] {
            let bytes = Data(#"{"flowers":[{"x":0.14,"y":0.45,"phase":0,"duet":{"target":\#(index),"inverted":true}}]}"#.utf8)
            let bad = try JSONDecoder().decode(StarReef.self, from: bytes)
            XCTAssertFalse(bad.isValid)
            XCTAssertTrue(bad.notes.isEmpty)
            XCTAssertEqual(bad.uniforms(time: 1, playhead: 0, aspect: 0.42), [.zero])
        }
    }
}
