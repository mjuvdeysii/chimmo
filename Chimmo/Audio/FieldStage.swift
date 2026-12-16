import Foundation

/// Fixed, inline DSP state. Only sounding voices (including release tails)
/// run. One ramp can be retargeted mid-flight without resetting a generator.
struct FieldStage: Sendable {
    private var life = WildChoir()
    private var objects = FieldObjects()
    private var current = SIMD8<Double>.zero
    private var target = SIMD8<Double>.zero
    private var delta = SIMD8<Double>.zero
    private var steps = 0
    private var mask = 0
    private var destination = 0
    var active: Bool { mask != 0 }

    mutating func set(_ input: SIMD8<Double>, sampleRate: Double) {
        var next = SIMD8<Double>.zero
        var bits = 0
        var power = 0.0
        for i in 0..<6 where input[i].isFinite && input[i] > 0.02 {
            next[i] = min(1, input[i])
            bits |= 1 << i
            power += next[i] * next[i]
        }
        // Preserve relative fader positions while reserving headroom for
        // an existing chamber piece and an independently chosen weather bed.
        next *= 0.50 / sqrt(max(1, power))
        guard next != target else { return }
        destination = bits
        mask |= bits
        target = next
        steps = max(1, Int(0.095 * (sampleRate.isFinite ? min(384_000, max(8_000, sampleRate)) : 48_000)))
        delta = (target - current) / Double(steps)
    }

    mutating func sample(dt: Double) -> SIMD2<Double> {
        if steps > 0 {
            current += delta
            steps -= 1
            if steps == 0 {
                current = target
                mask = destination
            }
        }
        var remaining = mask
        var mix = SIMD2<Double>.zero
        while remaining != 0 {
            let index = remaining.trailingZeroBitCount
            remaining &= remaining - 1
            let pair = index < 3 ? life.sample(index, dt: dt) : objects.sample(index - 3, dt: dt)
            mix += pair * current[index]
        }
        return mix
    }
}
