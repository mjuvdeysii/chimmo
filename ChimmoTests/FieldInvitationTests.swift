import XCTest
@testable import Chimmo

private protocol Invitable {
    mutating func invite(_ index: Int, strength: Double)
    mutating func sample(_ index: Int, dt: Double) -> SIMD2<Double>
}

extension WildChoir: Invitable {}
extension FieldObjects: Invitable {}

final class FieldInvitationTests: XCTestCase {
    func testEachObjectAnswersAtDifferentStrengthsWhileTheSceneIsRunning() {
        for rate in [16_000, 44_100, 48_000] {
            for index in 0..<3 {
                compare(WildChoir(), index, rate)
                compare(FieldObjects(), index, rate)
            }
        }
    }

    private func compare<Source: Invitable>(_ initial: Source, _ index: Int, _ rate: Int) {
        let dt = 1 / Double(rate)
        var base = initial
        for _ in 0..<(rate / 8) { _ = base.sample(index, dt: dt) }
        var soft = base, bright = base
        soft.invite(index, strength: 0.15)
        bright.invite(index, strength: 1)
        var quiet = 0.0, loud = 0.0
        var first = Int.max
        for i in 0..<(rate / 5) {
            let original = base.sample(index, dt: dt)
            let a = soft.sample(index, dt: dt) - original
            let b = bright.sample(index, dt: dt) - original
            if first == Int.max && max(abs(b.x), abs(b.y)) > 0.001 { first = i }
            quiet += a.x * a.x + a.y * a.y
            loud += b.x * b.x + b.y * b.y
        }
        // No reset or click on the touch frame. A real response follows soon.
        XCTAssertGreaterThan(first, rate / 250, "\(Source.self) \(index)")
        XCTAssertLessThan(first, rate / 12, "\(Source.self) \(index)")
        XCTAssertGreaterThan(quiet, 0.01)
        XCTAssertGreaterThan(loud, 1.3 * quiet, "\(Source.self) \(index)")
    }

    func testRetriggerDoesNotStackOrResetTheAnswerAndEachScenePausesIndependently() {
        for index in 0..<3 {
            debounce(WildChoir(), index)
            debounce(FieldObjects(), index)
        }
    }

    private func debounce<Source: Invitable>(_ initial: Source, _ index: Int) {
        let dt = 1.0 / 16_000
        var held = initial, reference = initial
        reference.invite(index, strength: 1)
        held.invite(index, strength: 4)
        // Advancing the other habitats cannot age this reply or its cooldown.
        for offset in 1...2 {
            let other = (index + offset) % 3
            held.invite(other, strength: 0.8)
            for _ in 0..<4000 { _ = held.sample(other, dt: dt) }
        }
        var same = true
        var peak = 0.0
        for i in 0..<35_200 {
            if i < 9600 && i.isMultiple(of: 80) { held.invite(index, strength: 0.7) }
            let a = reference.sample(index, dt: dt)
            let b = held.sample(index, dt: dt)
            same = same && a == b
            peak = max(peak, abs(a.x), abs(a.y))
        }
        XCTAssertTrue(same)
        XCTAssertGreaterThan(peak, 0.02)
        XCTAssertLessThan(peak, 0.65)
        held.invite(index, strength: 0.84)
        var delta = 0.0
        for _ in 0..<2400 {
            let d = held.sample(index, dt: dt) - reference.sample(index, dt: dt)
            delta += d.x * d.x + d.y * d.y
        }
        XCTAssertGreaterThan(delta, 0.03, "\(Source.self) \(index) did not rearm")
    }

    func testInvalidRequestsLeaveEveryStreamUnchanged() {
        sanitize(WildChoir())
        sanitize(FieldObjects())
    }

    private func sanitize<Source: Invitable>(_ initial: Source) {
        var untouched = initial, invalid = initial
        invalid.invite(Int.max, strength: 1)
        invalid.invite(-1, strength: 1)
        for index in 0..<3 {
            for strength in [Double.nan, .infinity, -.infinity, -1, 0] {
                invalid.invite(index, strength: strength)
            }
            for _ in 0..<2304 {
                let a = untouched.sample(index, dt: 1 / 16_000)
                let b = invalid.sample(index, dt: 1 / 16_000)
                if a != b { return XCTFail("Invalid invitation changed \(Source.self) \(index)") }
            }
        }
    }

    func testTheResidentsKeepSingingWhenTheirGuestsHaveGone() {
        for index in 0..<3 {
            let dt = 1.0 / 16_000
            var base = WildChoir(), visitor = base
            for i in 0..<52_000 {
                if i == 3000 { visitor.invite(index, strength: 1) }
                let original = base.sample(index, dt: dt)
                let answer = visitor.sample(index, dt: dt)
                if i > 23_000 && original != answer {
                    return XCTFail("The invitation disturbed a resident phrase")
                }
            }
        }
    }

    func testTwoBanksOfThePondAndAPassingWing() {
        let dt = 1.0 / 16_000
        for index in [1, 2] {
            var base = WildChoir(), guest = base
            guest.invite(index, strength: 0.9)
            var first = 0.0, last = 0.0
            for i in 0..<14_400 {
                let difference = guest.sample(index, dt: dt) - base.sample(index, dt: dt)
                let side = difference.x * difference.x - difference.y * difference.y
                if i < 1920 { first += side }
                if i > 4000 { last += side }
            }
            XCTAssertLessThan(first * last, -0.001)
        }
    }
}
