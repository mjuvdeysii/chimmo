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
    private var birds = FieldSpace()
    private var insects = FieldSpace()
    private var frogs = FieldSpace()
    private var fire = FieldSpace()
    private var bells = FieldSpace()
    private var drops = FieldSpace()
    private var peaks = SIMD8<Float>.zero

    mutating func invite(_ index: Int, strength: Double) {
        guard (0..<6).contains(index) else { return }
        if index < 3 { life.invite(index, strength: strength) }
        else { objects.invite(index - 3, strength: strength) }
    }

    /// Pan goes from -1 (left) to +1 (right), depth from 0 (near) to 1 (far).
    /// Retargeting a path never changes a generator's clock or its envelope.
    mutating func place(_ pan: SIMD8<Double>, distance: SIMD8<Double>, sampleRate: Double) {
        let rate = sampleRate.isFinite ? min(384_000, max(8_000, sampleRate)) : 48_000
        birds.move(pan[0], distance[0], rate)
        insects.move(pan[1], distance[1], rate)
        frogs.move(pan[2], distance[2], rate)
        fire.move(pan[3], distance[3], rate)
        bells.move(pan[4], distance[4], rate)
        drops.move(pan[5], distance[5], rate)
    }

    /// Maximum absolute channel sample since the previous read. Linear, 1 = 0 dBFS,
    /// measured after spatialization and level, before summing the six sources.
    mutating func takePeaks() -> SIMD8<Float> {
        let result = peaks
        peaks = .zero
        return result
    }

    private mutating func placeSample(_ pair: SIMD2<Double>, at index: Int) -> SIMD2<Double> {
        switch index {
        case 0: return birds.render(pair)
        case 1: return insects.render(pair)
        case 2: return frogs.render(pair)
        case 3: return fire.render(pair)
        case 4: return bells.render(pair)
        default: return drops.render(pair)
        }
    }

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
            let contribution = placeSample(pair, at: index) * current[index]
            let peak = Float(max(abs(contribution.x), abs(contribution.y)))
            peaks[index] = max(peaks[index], peak)
            mix += contribution
        }
        return mix
    }
}

/// One emitter with its own air absorption, head shadow and early returns.
/// Both delay paths are fixed in time. Moving a source changes the balance of
/// the direct and delayed sound, never the playback rate of a chirp or chime.
private struct FieldSpace: Sendable {
    private var position = SIMD2<Double>.zero
    private var rate = 0.0
    private var current = SIMD8<Double>(1, 1, 0, 0, 0, 0, 0, 0)
    private var target = SIMD8<Double>(1, 1, 0, 0, 0, 0, 0, 0)
    private var increment = SIMD8<Double>.zero
    private var steps = 0
    private var bypass = true

    private var filtered = SIMD2<Double>.zero
    private var low = 0.0, air = 0.0
    private var head = SIMD64<Float>.zero
    private var cursor = 0, lag = 0
    private var banks = SIMD64<Float>.zero
    private var writeIndex = 0
    private var clock = 0.0, interval = 0.0
    private var previous = SIMD2<Double>.zero, returnPath = SIMD2<Double>.zero

    mutating func move(_ pan: Double, _ distance: Double, _ sampleRate: Double) {
        let x = pan.isFinite ? max(-1, min(1, pan)) : 0
        let depth = distance.isFinite ? max(0, min(1, distance)) : 0
        let next = SIMD2(x, depth)
        guard position != next || rate != sampleRate else { return }
        if bypass || rate != sampleRate {
            if bypass && next == .zero { return }
            // Never play back reflections from a previous trip into the scene.
            self = FieldSpace()
            rate = sampleRate
            air = 1 - exp(-2 * Double.pi * 2_270 / rate)
            lag = min(63, max(1, Int((rate * 0.000407).rounded())))
            interval = 6_000 / rate
        }
        position = next
        let side = abs(x)
        let attenuation = 1 / (1 + depth * 1.32)
        let width = (1 - 0.83 * side) * (1 - 0.64 * depth)
        let gain = 0.925 * x
        let reflection = 0.225 * depth + 0.032 * side
        // Keep some direct sound at the far ear. A mono speaker retains a
        // stable centre even when the short shadow delay is out of phase.
        target = SIMD8(
            sqrt(1 - gain) * attenuation, sqrt(1 + gain) * attenuation,
            1 - width, 0.86 * depth,
            0.62 * max(0, x), 0.62 * max(0, -x),
            reflection * attenuation * (1 + 0.19 * x),
            reflection * attenuation * (1 - 0.19 * x)
        )
        steps = Int(rate * 0.039)
        increment = (target - current) / Double(steps)
        bypass = false
    }

    mutating func render(_ input: SIMD2<Double>) -> SIMD2<Double> {
        if bypass { return input }
        if steps > 0 {
            steps -= 1
            current += increment
            if steps == 0 {
                current = target
                if position == .zero {
                    bypass = true
                    return input
                }
            }
        }

        let mid = 0.5 * (input.x + input.y)
        filtered += (input - filtered) * air
        let shadow = 0.5 * (filtered.x + filtered.y)
        // Access a single slot in place. A dynamic SIMD64 subscript would
        // otherwise spill the complete delay line to the stack on every frame.
        let through = withUnsafeMutableBytes(of: &head) { bytes -> Double in
            let old = bytes.load(fromByteOffset: ((cursor - lag) & 63) * 4, as: Float.self)
            bytes.storeBytes(of: Float(shadow), toByteOffset: cursor * 4, as: Float.self)
            return Double(old)
        }
        cursor = (cursor + 1) & 63

        // Reflections bounce off the nearer and opposite banks. Run the two
        // dark taps at 6 kHz, with two low passes ahead of the decimator.
        low += (shadow - low) * air
        clock += interval
        if clock >= 1 {
            clock -= 1
            previous = returnPath
            returnPath = withUnsafeMutableBytes(of: &banks) { bytes in
                let a = Double(bytes.load(fromByteOffset: ((writeIndex - 29) & 63) * 4, as: Float.self))
                let b = Double(bytes.load(fromByteOffset: ((writeIndex - 53) & 63) * 4, as: Float.self))
                bytes.storeBytes(of: Float(low), toByteOffset: writeIndex * 4, as: Float.self)
                return SIMD2(a + b * 0.22, b + a * 0.25)
            }
            writeIndex = (writeIndex + 1) & 63
        }

        let echo = previous + (returnPath - previous) * clock
        let dry = input + (filtered - input) * current[3]
        let centred = mid + (shadow - mid) * current[3]
        let image = dry + (SIMD2(repeating: centred) - dry) * current[2]
        let left = image.x + (through - image.x) * current[4]
        let right = image.y + (through - image.y) * current[5]
        return SIMD2(left * current[0] + echo.x * current[6],
                     right * current[1] + echo.y * current[7])
    }
}
