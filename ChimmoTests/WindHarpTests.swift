import XCTest
@testable import Chimmo

final class WindHarpTests: XCTestCase {
    func testCrossedStringsSurviveWideAndSlowGestures() {
        var sweep = HarpSweep()
        var hits = [Int]()
        for x in [Double.nan, -1, 0, 0.145, 0.14, 0.147, 0.21, 0.14, 0.97, 1.0, 1.4, 0.35] {
            sweep.cross(x) { hits.append($0) }
        }
        XCTAssertEqual(hits, [1, 2, 3, 4, 5, 6, 7, 6, 5, 4, 3])
    }

    func testBothSpinesAndFeetCanPlay() {
        for a in [0.46, 0.67, 1.0, 2.16] {
            let t = min(1, max(0, (a - 0.56) / 1.07))
            let center = 0.561 - 0.043 * t * t * (3 - 2 * t)
            let d = min(0.274 * a, 0.181) * 0.548 / a
            for y in [0.56, 0.615] {
                XCTAssertEqual(MeadowTouch.start(.init(center - d, y), aspect: a, score: StarScore()), .mie)
                XCTAssertEqual(MeadowTouch.start(.init(center + d, y), aspect: a, score: StarScore()), .mou)
            }
        }
    }
}
