import Foundation
import XCTest
@testable import Chimmo

final class StarScoreTests: XCTestCase {
    private let tuning = StarMovement.jade.tuning

    func testEachSkyHasADistinctPlayablePrelude() {
        let skies = StarMovement.allCases
        XCTAssertEqual(skies.count, 3)
        XCTAssertEqual(Set(skies.map { $0.prelude.notes.map(\.midi) }).count, skies.count)
        for sky in skies {
            let tuning = sky.tuning
            let pitches = (0...10).map(tuning.midi)
            XCTAssertEqual(tuning.midi(.min), tuning.root)
            XCTAssertEqual(tuning.midi(.max), tuning.root + 24)
            XCTAssertTrue(zip(pitches, pitches.dropFirst()).allSatisfy(<))
            XCTAssertTrue(sky.prelude.isValid)
            XCTAssertTrue(sky.prelude.notes.allSatisfy { pitches.contains($0.midi) })
        }
    }

    func testTouchClampingAndInvalidSamples() throws {
        var score = StarScore()
        for invalid in [Double.nan, .infinity, -.infinity] {
            XCTAssertNil(score.add(x: invalid, y: 0, gap: 0, newStroke: true, tuning: tuning))
            XCTAssertNil(score.add(x: 0, y: invalid, gap: 0, newStroke: true, tuning: tuning))
            XCTAssertNil(score.add(x: 0, y: 0, gap: invalid, newStroke: true, tuning: tuning))
        }
        XCTAssertTrue(score.notes.isEmpty)
        let low = try XCTUnwrap(score.add(x: -1, y: 2, gap: 30, newStroke: false, tuning: tuning))
        XCTAssertTrue(low.beginsStroke)
        XCTAssertEqual(low.time, 0)
        XCTAssertEqual(low.point, SIMD2(0, 1))
        XCTAssertEqual(low.pan, -1)
        XCTAssertEqual(low.midi, 57)
        let high = try XCTUnwrap(score.add(x: 2, y: -1, gap: 30, newStroke: true, tuning: tuning))
        XCTAssertEqual(high.point, SIMD2(1, 0))
        XCTAssertEqual(high.pan, 1)
        XCTAssertEqual(high.midi, 81)
        XCTAssertEqual(high.time, 0.82, accuracy: 1e-9)
        XCTAssertTrue(score.isValid)
    }

    func testStrokeRejectsJitterButAllowsDeliberateRepeatsAndUndo() throws {
        var score = StarScore()
        let first = try XCTUnwrap(score.add(x: 0.1, y: 0.5, gap: 0, newStroke: true, tuning: tuning))
        XCTAssertNil(score.add(x: 0.9, y: 0.1, gap: 0.09, newStroke: false, tuning: tuning))
        XCTAssertNil(score.add(x: 0.11, y: 0.5, gap: 0.7, newStroke: false, tuning: tuning))
        XCTAssertNil(score.add(x: 0.18, y: 0.5, gap: 0.2, newStroke: false, tuning: tuning))
        let held = try XCTUnwrap(score.add(x: 0.18, y: 0.5, gap: 0.6, newStroke: false, tuning: tuning))
        XCTAssertEqual(held.midi, first.midi)
        XCTAssertEqual(held.time, 0.6, accuracy: 1e-9)
        let tap = try XCTUnwrap(score.add(x: held.x, y: held.y, gap: 0, newStroke: true, tuning: tuning))
        XCTAssertEqual(tap.time - held.time, 0.12, accuracy: 1e-9)
        let sweep = try XCTUnwrap(score.add(x: 0.9, y: 0.1, gap: 0.2, newStroke: false, tuning: tuning))
        XCTAssertGreaterThan(sweep.strength, held.strength)
        score.undoStroke()
        XCTAssertEqual(score.notes, [first, held])
        score.undoStroke()
        score.undoStroke()
        XCTAssertEqual(score, StarScore())
    }

    func testAnswerMirrorsThreeNotesAndLeavesTheOriginalUntouched() throws {
        var score = StarScore()
        XCTAssertTrue(score.events.isEmpty)
        for (i, y) in [0.3, 0.8, 0.44, 0.1].enumerated() {
            XCTAssertNotNil(score.add(x: Double(i) * 0.2, y: y, gap: 0.25, newStroke: i == 0, tuning: tuning))
            XCTAssertEqual(score.answer.count, min(i + 1, 3))
        }
        let original = score.notes
        XCTAssertEqual(original.suffix(3).map(\.midi), [57, 69, 81])
        XCTAssertEqual(score.answer.map(\.midi), [69, 57, 57])
        XCTAssertEqual(score.answer.map(\.point), original.suffix(3).reversed().map(\.point))
        for (i, echo) in score.answer.enumerated() {
            XCTAssertEqual(echo.time, [1.18, 1.47, 1.76][i], accuracy: 1e-9)
            XCTAssertEqual(echo.strength, [0.34, 0.245, 0.15][i], accuracy: 1e-9)
            XCTAssertFalse(echo.beginsStroke)
        }
        XCTAssertEqual(score.events, original + score.answer)
        XCTAssertEqual(score.duration, 3.86, accuracy: 1e-9)
        XCTAssertEqual(score.notes, original)
    }

    func testCapacityAndTimeLimitRejectNewNotesUntilUndo() throws {
        for gap in [0.12, 0.82] {
            var score = StarScore()
            for _ in 0..<48 where !score.isFull {
                XCTAssertNotNil(score.add(x: 0, y: 0, gap: gap, newStroke: true, tuning: tuning))
            }
            XCTAssertTrue(score.isFull)
            XCTAssertTrue(score.isValid)
            if gap == 0.12 {
                XCTAssertEqual(score.notes.count, 48)
            } else {
                XCTAssertLessThan(score.notes.count, 48)
                XCTAssertEqual(try XCTUnwrap(score.notes.last?.time), 16, accuracy: 1e-9)
            }
            let full = score
            XCTAssertNil(score.add(x: 1, y: 1, gap: gap, newStroke: true, tuning: tuning))
            XCTAssertEqual(score, full)
            score.undoStroke()
            XCTAssertFalse(score.isFull)
            XCTAssertNotNil(score.add(x: 1, y: 1, gap: gap, newStroke: true, tuning: tuning))
            XCTAssertTrue(score.isValid)
        }
    }

    func testBookRoundTripAndClearingOneSkyPreservesOthers() throws {
        let suite = "app.chimmo.tests.star.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let book = StarBook(store: defaults)
        XCTAssertEqual(book.selection, .jade)
        book.selection = .iris
        for sky in StarMovement.allCases {
            XCTAssertEqual(book[sky], StarScore())
            book[sky] = sky.prelude
        }
        let restored = StarBook(store: defaults)
        XCTAssertEqual(restored.selection, .iris)
        for sky in StarMovement.allCases {
            XCTAssertEqual(restored[sky], sky.prelude)
        }
        restored[.apricot] = StarScore()
        XCTAssertEqual(book[.apricot], StarScore())
        XCTAssertEqual(book[.jade], StarMovement.jade.prelude)
        XCTAssertEqual(book[.iris], StarMovement.iris.prelude)
    }

    func testBookRejectsCorruptOversizedAndInvalidArchives() throws {
        let suite = "app.chimmo.tests.star.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let book = StarBook(store: defaults)
        defaults.set(-1, forKey: "app.chimmo.star.selection.v1")
        XCTAssertEqual(book.selection, .jade)
        let key = "app.chimmo.star.score.v1.0"
        defaults.set(Data([0xff]), forKey: key)
        XCTAssertEqual(book[.jade], StarScore())
        var oversized = try JSONEncoder().encode(StarMovement.jade.prelude)
        oversized.append(Data(repeating: 0x20, count: 32_769))
        defaults.set(oversized, forKey: key)
        XCTAssertEqual(book[.jade], StarScore())

        func note(_ time: Double = 0, x: Double = 0.2, y: Double = 0.3, midi: Int = 60,
                  strength: Double = 0.5, first: Bool = true) -> StarNote {
            StarNote(x: x, y: y, time: time, midi: midi, strength: strength, beginsStroke: first)
        }
        let invalid = [
            [note(x: -0.1)], [note(y: 1.01)], [note(midi: 97)], [note(strength: -1)],
            [note(first: false)], [note(0.3)], [note(), note(0.01)], [note(), note(16.1)],
            (0..<49).map { note(Double($0) * 0.2) }
        ]
        for notes in invalid {
            let data = try JSONEncoder().encode(["notes": notes])
            let score = try JSONDecoder().decode(StarScore.self, from: data)
            XCTAssertFalse(score.isValid)
            defaults.set(data, forKey: key)
            XCTAssertEqual(book[.jade], StarScore())
            book[.jade] = StarMovement.jade.prelude
            book[.jade] = score
            XCTAssertEqual(book[.jade], StarMovement.jade.prelude)
        }
    }
}
