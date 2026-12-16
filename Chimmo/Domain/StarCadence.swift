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
