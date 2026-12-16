import Foundation
import XCTest
@testable import Chimmo

final class WhaleSongTests: XCTestCase {
    private typealias Pair = SIMD2<Double>

    /// Goertzel bins for a 200 ms window at 16 kHz. Check that two separate
    /// fundamentals coexist with opposite bearings during the handover.
    private func energy(_ buffer: [Pair], in band: ClosedRange<Int>) -> Pair {
        var sum = Pair.zero
        for hz in stride(from: band.lowerBound, through: band.upperBound, by: 5) {
            let coefficient = 2 * cos(Double.pi * Double(hz) / 8_000)
            var a = Pair.zero, b = Pair.zero
            for sample in buffer {
                let next = sample + a * coefficient - b
                b = a
                a = next
            }
            sum += a * a + b * b - a * b * coefficient
        }
        return sum * (2 / Double(buffer.count * buffer.count))
    }

    func testFirstAnswerOverlapsTheDivingCallThenLeavesAQuietWake() {
        var song = WhaleSong()
        func window() -> [Pair] { (0..<3_200).map { _ in song.sample(dt: 1.0 / 16_000) } }
        var power = [Pair]()
        for i in 0..<40 {
            let samples = window()
            power.append(samples.reduce(Pair.zero) { $0 + $1 * $1 } / Double(samples.count))
            if i == 14 {
                let bass = energy(samples, in: 100...180)
                let answer = energy(samples, in: 210...270)
                XCTAssertGreaterThan(bass.x, 0.005)
                XCTAssertGreaterThan(answer.y, 0.005)
                XCTAssertGreaterThan(bass.x, 1.3 * bass.y)
                XCTAssertGreaterThan(answer.y, 1.5 * answer.x)
            }
        }
        XCTAssertGreaterThan(power[2].x, 2 * power[2].y)
        XCTAssertGreaterThan(power[20].y, 2 * power[20].x)
        XCTAssertGreaterThan(power[26].min(), 1e-6)
        XCTAssertLessThan(power[29].max(), power[26].min() / 10)
        XCTAssertLessThan(power[39].max(), 1e-10)
    }

    func testOutputRatesPreserveTimingAndComfortableLevels() throws {
        var reference: [Double]?
        for rate in [16_000, 44_100, 48_000, 96_000] {
            var song = WhaleSong()
            let dt = 1.0 / Double(rate)
            var rms = [Double]()
            var last = Pair.zero
            var peak = 0.0, jump = 0.0
            for _ in 0..<28 {
                var power = 0.0
                for _ in 0..<(rate / 5) {
                    let s = song.sample(dt: dt)
                    power += s.x * s.x + s.y * s.y
                    peak = max(peak, abs(s.x), abs(s.y))
                    jump = max(jump, abs(s.x - last.x), abs(s.y - last.y))
                    last = s
                }
                rms.append(sqrt(power * 2.5 / Double(rate)))
            }
            XCTAssertGreaterThan(try XCTUnwrap(rms.first), 0.03)
            XCTAssertLessThan(peak, 0.64)
            XCTAssertLessThan(jump * Double(rate), 2_400)
            if let reference {
                for (a, b) in zip(reference, rms) { XCTAssertEqual(a, b, accuracy: 0.013) }
            } else { reference = rms }
        }
    }

    func testLongPerformanceHasDifferentBreathLengthsAndStableMonoFoldDown() {
        var song = WhaleSong()
        let rate = 16_000
        var sum = Pair.zero, power = Pair.zero
        var cross = 0.0, peak = 0.0
        var quiet = 0, pauses = [Int]()
        for _ in 0..<600 {
            var energy = 0.0
            for _ in 0..<(rate / 10) {
                let s = song.sample(dt: 1.0 / Double(rate))
                sum += s
                power += s * s
                cross += s.x * s.y
                energy += s.x * s.x + s.y * s.y
                peak = max(peak, abs(s.x), abs(s.y))
            }
            if energy < Double(rate / 5) * 0.003 * 0.003 { quiet += 1 }
            else {
                if quiet >= 5 { pauses.append(quiet) }
                quiet = 0
            }
        }
        let rms = sqrt((power.x + power.y) / Double(120 * rate))
        let correlation = cross / sqrt(power.x * power.y)
        XCTAssertTrue((0.075...0.12).contains(rms))
        XCTAssertTrue((0.40...0.90).contains(correlation))
        XCTAssertLessThan(max(abs(sum.x), abs(sum.y)) / Double(60 * rate), 0.0001)
        XCTAssertLessThan(peak, 0.64)
        XCTAssertGreaterThanOrEqual(Set(pauses).count, 3)
    }
}
