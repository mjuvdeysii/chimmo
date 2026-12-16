import XCTest
@testable import Chimmo

final class FieldSpaceTests: XCTestCase {
    private func lane(_ i: Int, _ value: Double) -> SIMD8<Double> {
        var vector = SIMD8<Double>.zero
        vector[i] = value
        return vector
    }

    func testCentreIsTransparentAndPeaksDescribeOnlyTheLastBuffer() {
        let rate = 48_000.0
        for voice in 0..<6 {
            var dry = FieldStage()
            dry.set(lane(voice, 0.85), sampleRate: rate)
            var placed = dry
            var pan = SIMD8<Double>(repeating: -1)
            var depth = SIMD8<Double>(repeating: 1)
            pan[voice] = 0
            depth[voice] = 0
            placed.place(pan, distance: depth, sampleRate: rate)
            var heard = false
            for _ in 0..<24 {
                var peak = 0.0
                for _ in 0..<512 {
                    let sample = placed.sample(dt: 1 / rate)
                    guard sample == dry.sample(dt: 1 / rate) else { return XCTFail("Dry voice changed") }
                    peak = max(peak, abs(sample.x), abs(sample.y))
                }
                heard = heard || peak > 0.001
                XCTAssertEqual(placed.takePeaks(), SIMD8<Float>(lane(voice, peak)))
                XCTAssertEqual(placed.takePeaks(), .zero)
            }
            XCTAssertTrue(heard)
        }
    }

    func testAzimuthAndDepthAreAudibleAndSurviveMono() {
        let rate = 16_000.0
        for voice in 0..<6 {
            func energy(_ pan: Double, _ depth: Double) -> (left: Double, right: Double, mono: Double) {
                var stage = FieldStage()
                stage.set(lane(voice, 1), sampleRate: rate)
                stage.place(lane(voice, pan), distance: lane(voice, depth), sampleRate: rate)
                var power = SIMD2<Double>.zero
                var mono = 0.0
                for _ in 0..<9_600 {
                    let pair = stage.sample(dt: 1 / rate)
                    power += pair * pair
                    mono += 0.25 * (pair.x + pair.y) * (pair.x + pair.y)
                }
                return (power.x, power.y, mono)
            }
            let west = energy(-1, 0), east = energy(1, 0)
            XCTAssertGreaterThan(west.left, 4 * west.right)
            XCTAssertGreaterThan(east.right, 4 * east.left)
            XCTAssertGreaterThan(west.mono, 0.14 * west.left)
            XCTAssertGreaterThan(east.mono, 0.14 * east.right)
            let near = energy(0, 0), far = energy(0, 1)
            XCTAssertGreaterThan(far.mono, 0.01 * near.mono)
            XCTAssertLessThan(far.mono, 0.48 * near.mono)
        }
    }

    func testEachInvitationReachesOnePositionWithoutRetriggeringItsNeighbour() {
        let rate = 16_000.0
        for voice in 0..<6 {
            let other = (voice + 1) % 6
            var plain = FieldStage()
            plain.set(lane(voice, 0.6) + lane(other, 0.6), sampleRate: rate)
            plain.place(lane(voice, -0.8) + lane(other, 0.7), distance: lane(other, 0.5), sampleRate: rate)
            var invited = plain
            plain.invite(-1, strength: 1)
            plain.invite(6, strength: 1)
            plain.invite(voice, strength: .nan)
            invited.invite(voice, strength: 1)
            var difference = 0.0
            for _ in 0..<12 {
                for _ in 0..<512 {
                    let delta = invited.sample(dt: 1 / rate) - plain.sample(dt: 1 / rate)
                    difference += abs(delta.x) + abs(delta.y)
                }
                let original = plain.takePeaks(), response = invited.takePeaks()
                XCTAssertEqual(original[other], response[other])
                XCTAssertEqual(response[6], 0)
                XCTAssertEqual(response[7], 0)
            }
            XCTAssertGreaterThan(difference, 0.1, "No response from voice " + String(voice))
        }
    }

    func testInstantMovesGlideAndSettleBackToTheOriginalTimeline() {
        for rate in [16_000.0, 44_100, 48_000, 96_000] {
            var still = FieldStage()
            still.set(lane(3, 1), sampleRate: rate)
            for _ in 0..<Int(rate * 0.12) { _ = still.sample(dt: 1 / rate) }
            var moving = still
            var difference = 0.0
            for x in [-1.0, 1.0, -0.8, 0.5] {
                let before = moving
                moving.place(lane(3, x), distance: lane(3, abs(x)), sampleRate: rate)
                var frozen = before
                let first = moving.sample(dt: 1 / rate)
                let next = frozen.sample(dt: 1 / rate)
                XCTAssertLessThan(abs(first.x - next.x) + abs(first.y - next.y), 0.003)
                _ = still.sample(dt: 1 / rate)
                for _ in 0..<Int(rate / 25) {
                    let delta = moving.sample(dt: 1 / rate) - still.sample(dt: 1 / rate)
                    difference += abs(delta.x) + abs(delta.y)
                }
            }
            XCTAssertGreaterThan(difference, 1)
            moving.place(lane(3, .nan), distance: lane(3, .infinity), sampleRate: rate)
            for _ in 0..<Int(rate * 0.05) {
                _ = still.sample(dt: 1 / rate)
                _ = moving.sample(dt: 1 / rate)
            }
            XCTAssertEqual(still.sample(dt: 1 / rate), moving.sample(dt: 1 / rate))
            moving.set(.zero, sampleRate: rate)
            for _ in 0..<Int(rate * 0.1) { _ = moving.sample(dt: 1 / rate) }
            _ = moving.takePeaks()
            XCTAssertEqual(moving.sample(dt: 1 / rate), .zero)
            XCTAssertEqual(moving.takePeaks(), .zero)
        }
    }
}
