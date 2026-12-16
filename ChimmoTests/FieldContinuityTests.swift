import Foundation
import XCTest
@testable import Chimmo

final class FieldContinuityTests: XCTestCase {
    private static let archive: FieldArchive = {
        #if SWIFT_PACKAGE
        FieldArchive(url: Bundle.module.url(forResource: "FieldAtlas", withExtension: "wav"))
        #else
        FieldArchive.shared
        #endif
    }()

    /// A level difference alone cannot pass. Measure independence in short
    /// windows so alternating mono cuts cannot pretend to be a wide recording.
    func testEachContinuousBedHasTwoBanksAndSurvivesFoldDown() {
        let tape = Self.archive
        XCTAssertTrue(tape.available)
        for kind in [3, 9, 10, 11, 12, 14] {
            var reel = FieldReel()
            var left = 0.0, right = 0.0, sum = 0.0
            var windows = 0
            for block in 0..<80 {
                var energy = SIMD2<Double>.zero
                var product = 0.0
                for _ in 0..<2_400 {
                    let x = reel.sample(kind, from: tape, dt: 1 / 16_000, seed: 0x31d8_76a2_7d99_a48b)
                    energy += x * x
                    product += x.x * x.y
                }
                if block < 3 { continue }
                let correlation = product / sqrt(energy.x * energy.y)
                if correlation < 0.90 { windows += 1 }
                // Never lose the bed at a splice or cancel on a single speaker.
                XCTAssertGreaterThan(energy.min(), 0.10, "Bed \(kind), window \(block)")
                XCTAssertGreaterThan(product, 0, "Bed \(kind), window \(block)")
                left += energy.x
                right += energy.y
                sum += product
            }
            XCTAssertGreaterThan(windows, 50, "Bed \(kind)")
            XCTAssertGreaterThan(min(left, right), 0.48 * max(left, right))
            XCTAssertGreaterThan(0.5 + sum / (left + right), 0.68)
        }
    }

    func testMovingTheRecordedLanePreservesItsClockAndItsNeighbours() {
        let tape = Self.archive
        let dt = 1.0 / 44_100
        var original = FieldStage()
        original.assign(SIMD8(6, 7, 8, 9, 10, 11, 0, 0))
        original.set(SIMD8(0.75, 0, 0, 0, 0, 0.60, 0, 0), sampleRate: 44_100)
        var moved = original
        for x in [-0.94, 0.81, -0.55, 0.0] {
            moved.place(SIMD8(x, 0, 0, 0, 0, 0, 0, 0),
                        distance: SIMD8(abs(x), 0, 0, 0, 0, 0, 0, 0), sampleRate: 44_100)
            var delta = 0.0
            for i in 0..<7_000 {
                let a = original.sample(dt: dt, archive: tape)
                let b = moved.sample(dt: dt, archive: tape)
                if x == 0 && i > 2_000 && a != b { return XCTFail("Recording shifted in time") }
                delta += abs(a.x - b.x) + abs(a.y - b.y)
            }
            XCTAssertEqual(original.takePeaks()[5], moved.takePeaks()[5])
            if x != 0 { XCTAssertGreaterThan(delta, 0.01) }
        }
    }
}
