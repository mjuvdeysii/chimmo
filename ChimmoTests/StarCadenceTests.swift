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

    func testDensePresentationKeepsFieldAndPowerBudgetsSeparate() throws {
        let size = CGSize(width: 390, height: 844)
        let live = try XCTUnwrap(StarCanvasRaster(points: size, screen: 3, ceiling: 1.5, enhanced: true))
        XCTAssertEqual(live.paint, SIMD2(585, 1266))
        XCTAssertEqual(live.display, SIMD2(878, 1899))
        XCTAssertTrue(live.usesPair)
        let two = try XCTUnwrap(StarCanvasRaster(points: size, screen: 2, ceiling: 1.5, enhanced: true))
        XCTAssertEqual(two.paint, live.paint)
        XCTAssertEqual(two.display, SIMD2(780, 1688))
        let simple = try XCTUnwrap(StarCanvasRaster(points: size, screen: 3, ceiling: 1.5, enhanced: false))
        XCTAssertEqual(simple.paint, simple.display)
        for budget in [StarRenderBudget(thermal: .fair), StarRenderBudget(thermal: .serious),
                       StarRenderBudget(thermal: .critical), StarRenderBudget(conserving: true)] {
            let hot = try XCTUnwrap(StarCanvasRaster(points: size, screen: 3, ceiling: budget.ceiling,
                                                    enhanced: budget.allowsPairedSamples))
            XCTAssertFalse(hot.usesPair)
            XCTAssertEqual(hot.display.x, Int((390 * budget.ceiling).rounded()))
        }
    }

    func testCostAdjustmentPreservesFineLinesUntilMinimumTier() throws {
        var scale = StarFrameScale()
        let budget = StarRenderBudget()
        func raster() throws -> StarCanvasRaster {
            try XCTUnwrap(StarCanvasRaster(points: CGSize(width: 390, height: 844), screen: 3,
                                           ceiling: scale.scale, enhanced: budget.allowsPairedSamples))
        }
        for ms in [4.45, 4.65, 4.50] {
            let previous = try raster()
            for _ in 0..<12 { scale.observe(seconds: ms / 1_000, ceiling: budget.ceiling) }
            let adjusted = try raster()
            XCTAssertTrue(adjusted.usesPair)
            XCTAssertLessThan(adjusted.paint.x, previous.paint.x)
            XCTAssertGreaterThan(Double(adjusted.display.x) / Double(previous.display.x), 0.86)
        }
        for _ in 0..<12 { scale.observe(seconds: 0.010, ceiling: budget.ceiling) }
        let minimum = try raster()
        XCTAssertFalse(minimum.usesPair)
    }

    func testShortBurstsDoNotToggleTheSecondSampleAndPressureCannotCrossSleep() {
        var scale = StarFrameScale()
        func window(_ ms: Double) {
            for _ in 0..<12 { scale.observe(seconds: ms / 1_000, ceiling: 1.5) }
        }
        window(6.7)
        XCTAssertEqual(scale.scale, 1.15, accuracy: 0.001)
        window(4.7)
        XCTAssertEqual(scale.scale, 1.15, accuracy: 0.001)
        scale.discardSamples()
        window(4.7)
        XCTAssertEqual(scale.scale, 1.15, accuracy: 0.001)
        window(3.8)
        window(4.7)
        XCTAssertEqual(scale.scale, 1.15, accuracy: 0.001)
        window(4.7)
        XCTAssertLessThan(scale.scale, 1.15)
        window(1.5)
        XCTAssertGreaterThanOrEqual(scale.scale, 1.15)
    }

    func testDisplayOrientationAndLargeCanvasesAreBounded() throws {
        for size in [CGSize(width: 375, height: 667), CGSize(width: 430, height: 932),
                     CGSize(width: 1024, height: 1366)] {
            let wide = CGSize(width: size.height, height: size.width)
            let a = try XCTUnwrap(StarCanvasRaster(points: size, screen: 3, ceiling: 1.5, enhanced: true))
            let b = try XCTUnwrap(StarCanvasRaster(points: wide, screen: 3, ceiling: 1.5, enhanced: true))
            XCTAssertEqual(a.paint, SIMD2(b.paint.y, b.paint.x))
            XCTAssertEqual(a.display, SIMD2(b.display.y, b.display.x))
            XCTAssertLessThanOrEqual(a.display.x * a.display.y, 2_002_000)
            XCTAssertLessThanOrEqual(a.paint.x * a.paint.y, 1_122_000)
        }
        XCTAssertNil(StarCanvasRaster(points: .zero, screen: 3, ceiling: 1.5, enhanced: true))
        XCTAssertNil(StarCanvasRaster(points: CGSize(width: 390, height: 844),
                                     screen: .nan, ceiling: 1.5, enhanced: true))
    }
}
