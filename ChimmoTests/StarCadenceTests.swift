import XCTest
@testable import Chimmo

final class StarCadenceTests: XCTestCase {
    func testFastMotionSettlesOnceAndThermalCapsTakePrecedence() {
        var clock = StarCadence()
        let normal = StarRenderBudget()
        XCTAssertEqual(clock.rate(at: 0, moving: false, budget: normal), 30)
        XCTAssertEqual(clock.rate(at: 1, moving: true, budget: normal), 60)
        XCTAssertEqual(clock.rate(at: 1.8, moving: false, budget: normal), 60)
        XCTAssertEqual(clock.rate(at: 1.81, moving: true, budget: normal), 60)
        XCTAssertEqual(clock.rate(at: 1.9, moving: false, budget: .init(thermal: .serious)), 30)
        XCTAssertEqual(clock.rate(at: 2, moving: true, budget: .init(conserving: true)), 30)
        XCTAssertEqual(clock.rate(at: 3, moving: false, budget: normal), 30)
        XCTAssertEqual(clock.rate(at: 4, moving: true, budget: .init(thermal: .critical)), 20)
    }

    func testJitterIsAbsorbedWithoutDrift() {
        for rate in [30, 60] {
            var clock = StarCadence()
            XCTAssertEqual(clock.step(at: 0, rate: rate), 0)
            let tick = 1 / Double(rate)
            var elapsed = 0.0
            for frame in 1...600 {
                let t = Double(frame) * tick + (frame < 540 && frame % 2 == 1 ? 0.006 : 0)
                let dt = clock.step(at: t, rate: rate)
                XCTAssertEqual(dt, tick, accuracy: 0.002)
                elapsed += dt
            }
            XCTAssertEqual(elapsed, 600 * tick, accuracy: 1e-7)
        }
    }

    func testWakeAndRateChangesDoNotAdvanceByTimeAsleep() {
        var clock = StarCadence()
        XCTAssertEqual(clock.step(at: 300, rate: 30), 0)
        XCTAssertEqual(clock.step(at: 301, rate: 60), 0.025, accuracy: 1e-8)
        XCTAssertEqual(clock.step(at: .infinity, rate: 60), 0)
        XCTAssertEqual(clock.step(at: 301.02, rate: 30), 0.02, accuracy: 1e-8)
        XCTAssertEqual(clock.step(at: 302, rate: 0), 0)
    }

    func testScaleDoesNotMixSamplesFromDifferentPowerStates() {
        var scale = StarFrameScale()
        for _ in 0..<11 { scale.observe(seconds: 0.009, ceiling: 1) }
        scale.discardSamples()
        for _ in 0..<12 { scale.observe(seconds: 0.002, ceiling: 1.5) }
        XCTAssertEqual(scale.scale, 1.5)
    }
}
