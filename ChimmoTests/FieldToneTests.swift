import XCTest
@testable import Chimmo

final class FieldToneTests: XCTestCase {
    /// At a fixed rate the energy of the second difference weights high
    /// partials strongly. Normalize by signal energy to isolate timbre.
    private struct Window {
        var energy = 0.0
        var brightness = 0.0
        var width = 0.0
        var count = 0
        var rms: Double { sqrt(energy / Double(2 * count)) }
        var edge: Double { brightness / energy }
        var spread: Double { width / energy }

        mutating func add(_ pair: SIMD2<Double>, curve: SIMD2<Double>) {
            count += 1
            energy += pair.x * pair.x + pair.y * pair.y
            brightness += curve.x * curve.x + curve.y * curve.y
            width += (pair.x - pair.y) * (pair.x - pair.y)
        }
    }

    private func windows(_ source: Int, count: Int) -> [Window] {
        var field = FieldObjects()
        var previous = SIMD2<Double>.zero, slope = previous
        return (0..<count).map { _ in
            var window = Window()
            for _ in 0..<800 {
                let x = field.sample(source, dt: 1 / 16_000)
                let next = x - previous
                window.add(x, curve: next - slope)
                slope = next
                previous = x
            }
            return window
        }
    }

    func testWindChimeBodyOutlastsItsBrightStrikeAndMovesAcrossPipes() {
        let bell = windows(1, count: 12)
        XCTAssertGreaterThan(bell[3].rms, 0.45 * bell[1].rms)
        XCTAssertLessThan(bell[3].edge, bell[0].edge * 0.72)
        XCTAssertGreaterThan(bell[5].spread, bell[1].spread + 0.05)
        XCTAssertGreaterThan(bell[10].edge, bell[9].edge * 1.2)
    }

    func testPoolThrowsBackASofterWiderReflectionBetweenDrops() {
        let pool = windows(2, count: 14)
        XCTAssertEqual(pool[0].energy, 0)
        XCTAssertGreaterThan(pool[1].rms, 0.04)
        XCTAssertGreaterThan(pool[4].edge, pool[3].edge * 1.4)
        XCTAssertLessThan(pool[9].edge, pool[1].edge * 0.5)
        XCTAssertGreaterThan(pool[9].spread, pool[1].spread + 0.1)
        XCTAssertGreaterThan(pool[10].rms, pool[1].rms * 0.035)
        XCTAssertLessThan(pool[10].rms, pool[1].rms * 0.3)
        XCTAssertGreaterThan(pool[12].rms, pool[10].rms * 2)
    }

    func testIntervalsVaryAndLeaveQuietBetweenGroups() {
        for source in 1...2 {
            let scene = windows(source, count: 180)
            let attacks = scene.indices.dropFirst().filter { i in
                scene[i].rms > 0.031 && scene[i].rms > 1.42 * scene[i - 1].rms
            }
            let intervals = zip(attacks.dropFirst(), attacks).map { $0 - $1 }
            XCTAssertGreaterThanOrEqual(Set(intervals).count, 3)
            // A ringing tube can remain audible across the opening gusts.
            // Require a 12 dB lull after the first attack, even when the
            // opening silence of a drop is excluded.
            let levels = scene.dropFirst().map(\.rms)
            let strongest = levels.max() ?? 0
            XCTAssertGreaterThan(strongest, 0.060)
            XCTAssertLessThan(levels.min() ?? 1, strongest * 0.25)
        }
    }

    func testOpeningTimingAndHeadroomAcrossOutputRoutes() {
        for source in 1...2 {
            var reference = 0.0
            for rate in [16_000, 44_100, 48_000] {
                var field = FieldObjects()
                let dt = 1 / Double(rate)
                var energy = 0.0, peak = 0.0, first = 1.0
                for i in 0..<(rate * 2) {
                    let x = field.sample(source, dt: dt)
                    energy += x.x * x.x + x.y * x.y
                    peak = max(peak, abs(x.x), abs(x.y))
                    if peak > 0.002 && first == 1 { first = Double(i) * dt }
                }
                let rms = sqrt(energy / Double(rate * 4))
                XCTAssertTrue((0.025...0.125).contains(rms))
                XCTAssertLessThan(peak, 0.65)
                XCTAssertEqual(first, source == 1 ? 0.039 : 0.052, accuracy: 0.003)
                if rate == 16_000 { reference = rms }
                else { XCTAssertEqual(rms, reference, accuracy: 0.007) }
            }
        }
    }
}
