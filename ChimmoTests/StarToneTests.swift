import XCTest
@testable import Chimmo

final class StarToneTests: XCTestCase {
    private let colours: [StarTone] = [.porcelain, .chime, .wood, .glass]
    private let dt = 1.0 / 48_000

    private struct Measurement {
        var power = 0.0, motion = 0.0, width = 0.0, folded = 0.0
        var previous = SIMD2<Double>.zero
        mutating func receive(_ pair: SIMD2<Double>) {
            let delta = pair - previous
            power += pair.x * pair.x + pair.y * pair.y
            motion += delta.x * delta.x + delta.y * delta.y
            width += (pair.x - pair.y) * (pair.x - pair.y)
            folded += 0.5 * (pair.x + pair.y) * (pair.x + pair.y)
            previous = pair
        }
    }

    private func strike(_ tone: StarTone, _ strength: Double, key: Int = 69) -> Measurement {
        var instrument = StarResonator()
        instrument.strike(midi: key, pan: 0, strength: strength, tone: tone)
        var result = Measurement()
        for _ in 0..<4800 { result.receive(instrument.sample(dt: dt)) }
        return result
    }

    func testStrongerContactChangesTheSpectrumAndTheHighestKeysStayGentle() {
        for tone in colours {
            let soft = strike(tone, 0.22)
            let firm = strike(tone, 0.91)
            let high = strike(tone, 0.91, key: 96)
            // First differences emphasize higher frequencies. Normalize by
            // energy so a simple increase in volume cannot pass the test.
            XCTAssertGreaterThan(firm.motion / firm.power, soft.motion / soft.power * 1.04, "\(tone)")
            XCTAssertGreaterThan(firm.power, soft.power * 3)
            XCTAssertLessThan(high.power, firm.power * 0.8)
            XCTAssertGreaterThan(high.power, firm.power * 0.12)
        }
    }

    func testTheTwoSidesCarryDifferentMotionButSumToAClearCentre() {
        for tone in colours {
            let centre = strike(tone, 0.86)
            XCTAssertGreaterThan(centre.width, centre.power * 0.006)
            XCTAssertGreaterThan(centre.folded, centre.power * 0.85)
        }
    }

    func testRepeatedNotesChangeTheirContactButAPrintIsReproducible() {
        for tone in colours {
            var instrument = StarResonator()
            func touch() -> [Double] {
                instrument.strike(midi: 63, pan: 0.1, strength: 0.74, tone: tone)
                let note = (0..<4608).map { _ in instrument.sample(dt: dt).x }
                instrument.damp()
                for _ in 0..<1600 { _ = instrument.sample(dt: dt) }
                XCTAssertFalse(instrument.isActive)
                return note
            }
            let first = touch()
            let second = touch()
            var power = 0.0, difference = 0.0
            for (a, b) in zip(first, second) {
                difference += (a - b) * (a - b)
                power += a * a
            }
            XCTAssertGreaterThan(difference, 0.0001 * power)
            instrument.clear()
            XCTAssertEqual(first, touch())
            let events = [(0.0, 63, 0.1, 0.74), (0.123, 63, -0.1, 0.52)]
            let a = StarInstrument.samples(events: events, duration: 0.27, tone: tone)
            let b = StarInstrument.samples(events: events, duration: 0.27, tone: tone)
            XCTAssertEqual(a, b)
        }
    }

    func testAnOverloadedGestureBridgesDisplacedVoicesBeforeReleasing() {
        var instrument = StarResonator()
        for _ in 0..<16 { instrument.strike(midi: 62, pan: 0, strength: 1) }
        var last = SIMD2<Double>.zero
        for _ in 0..<2048 {
            last = instrument.sample(dt: dt)
            if max(abs(last.x), abs(last.y)) > 0.93 { return XCTFail("A unison exceeded headroom") }
        }
        XCTAssertGreaterThan(abs(last.x), 0.05)
        for _ in 0..<16 { instrument.strike(midi: 72, pan: 0.3, strength: 0.86, tone: .wood) }
        // All sixteen old voices have been replaced. A discontinuous bank
        // would jump straight to the first frame of the new notes (zero).
        let first = instrument.sample(dt: dt)
        XCTAssertEqual(last.x, first.x, accuracy: 1e-9)
        XCTAssertEqual(last.y, first.y, accuracy: 1e-9)
        instrument.damp()
        for _ in 0..<1800 { _ = instrument.sample(dt: dt) }
        XCTAssertFalse(instrument.isActive)
        XCTAssertEqual(instrument.sample(dt: dt), .zero)
    }

    func testRateChangesAndInvalidPeriodsCannotPoisonAnActiveString() {
        var instrument = StarResonator()
        for key in 81...96 { instrument.strike(midi: key, pan: 0, strength: 1, tone: .wood) }
        for period in [Double.zero, -.infinity, .nan, -dt] {
            XCTAssertEqual(instrument.sample(dt: period), .zero)
        }
        for rate in [48_000, 16_000, 96_000, 44_100] {
            var peak = 0.0
            for _ in 0..<(rate / 40) {
                let x = instrument.sample(dt: 1 / Double(rate))
                if !x.x.isFinite || !x.y.isFinite { return XCTFail("Rate change produced invalid PCM") }
                peak = max(peak, abs(x.x), abs(x.y))
            }
            XCTAssertGreaterThan(peak, 0.01)
            XCTAssertLessThan(peak, 0.93)
        }
    }
}
