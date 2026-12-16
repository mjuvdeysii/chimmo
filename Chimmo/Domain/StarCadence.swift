import Foundation

/// Keep the faster cadence until the gesture, its visual decay and any
/// immediately following gestures end. Long, passive listening stays at idle.
struct StarCadence {
    private var activeUntil = -Double.infinity
    private var stamp: Double?
    private var debt = 0.0
    private var previousRate = 0

    mutating func rate(at now: Double, moving: Bool, budget: StarRenderBudget) -> Int {
        if moving { activeUntil = now + 0.85 }
        return now < activeUntil ? budget.active : budget.idle
    }

    /// Smooth callback jitter only on the ambient shader clock. The playhead,
    /// taps and the onset of every note use the unfiltered audio/host clocks.
    /// Repay phase error gradually instead of turning a late frame into a jump
    /// followed by a nearly stationary one.
    mutating func step(at now: Double, rate: Int) -> Double {
        guard now.isFinite, rate > 0 else { return 0 }
        defer { previousRate = rate; stamp = now }
        guard let stamp else { return 0 }
        let elapsed = now - stamp
        let tick = 1 / Double(rate)
        guard rate == previousRate, elapsed > 0, elapsed <= 3 * tick else {
            debt = 0
            return max(0, min(elapsed, 1.5 * tick))
        }
        debt += elapsed - tick
        let correction = max(-0.38 * tick, min(0.5 * tick, debt * 0.28))
        debt = min(tick * 2, max(-tick, debt - correction))
        return tick + correction
    }
}

/// Separate the expensive paint pass from display composition. At nominal
/// power, a 390 x 844 canvas still shades only 585 x 1266 landscape samples.
/// The inexpensive reconstruction and vector strokes can use a finer grid.
struct StarCanvasRaster: Equatable {
    let paint: SIMD2<Int>
    let display: SIMD2<Int>
    var usesPair: Bool { paint != display }

    init?(points: CGSize, screen: CGFloat, ceiling: CGFloat, enhanced: Bool) {
        guard points.width.isFinite, points.height.isFinite, screen.isFinite, ceiling.isFinite,
              (1...16384).contains(points.width), (1...16384).contains(points.height),
              screen > 0, ceiling > 0 else { return nil }
        let area = points.width * points.height
        func pixels(_ scale: CGFloat) -> SIMD2<Int> {
            SIMD2(max(1, Int((points.width * scale).rounded())),
                  max(1, Int((points.height * scale).rounded())))
        }
        // Limit private memory on large displays and in resizable windows.
        let field = min(screen, 1.5, ceiling, sqrt(1_120_000 / area))
        paint = pixels(field)
        let output = min(screen, 2.25, field * 1.5, sqrt(2_000_000 / area))
        // A GPU timing adjustment is not a thermal warning. Keep the paired
        // reconstruction as the paint grid shrinks so a small load change
        // cannot collapse fine lettering and lines from 2.25x to 1.45x.
        display = enhanced && ceiling >= 1.15 && output > field * 1.08 ? pixels(output) : paint
    }
}

extension StarRenderBudget {
    var allowsPairedSamples: Bool { ceiling >= 1.5 && active == 60 }
}
