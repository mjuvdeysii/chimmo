import Foundation

/// Two distant vocal sources and the return from the shelf below them.
/// The shape of a call evolves continuously. Air pressure shifts pitch,
/// harmonic balance and the speed of the throaty pulses together.
struct WhaleSong: Sendable {
    private var seed: UInt64 = 0xb48a19d6c572ee73
    private var age = 0.0
    private var length = 3.15
    private var contour = 0
    private var range = 183.0
    private var bearing = -0.53
    private var weight = 0.395
    private var phase = 0.0
    private var roughness = 0.0
    private var wobble = 0.0
    private var air = 0.0
    private var answer = false
    private var shelf = Shelf()

    private mutating func unit() -> Double {
        seed ^= seed << 13
        seed ^= seed >> 7
        seed ^= seed << 17
        return Double(seed >> 11) * (1.0 / 9007199254740992.0)
    }

    private mutating func next() {
        answer.toggle()
        age = answer ? -0.38 - unit() * 1.38 : -1.24 - unit() * 3.55
        length = (answer ? 1.44 : 2.35) + unit() * 2.07
        contour = (contour + 1 + Int(unit() * 2)) % 3
        range = (answer ? 232 : 138) + unit() * 79
        bearing = (answer ? 1 : -1) * (0.32 + unit() * 0.38)
        weight = (answer ? 0.24 : 0.34) + unit() * 0.072
        phase = 0
        air = 0
        wobble = unit() * 6
    }

    @inline(__always)
    private func ease(_ x: Double) -> Double {
        let u = max(0, min(1, x))
        return u * u * (3 - 2 * u)
    }

    mutating func sample(dt: Double) -> SIMD2<Double> {
        age += dt
        if age >= length { next() }
        if age <= 0 { return shelf.bounce(0, dt) }
        let t = age / length
        let pressure = ease(t * 11.5) * ease((1 - t) * 2.74)
        let arch = ease(t * 2.6) * ease((1 - t) * 1.74)
        let slide: Double
        switch contour {
        case 0: slide = 1.11 + 0.51 * arch - 0.59 * ease((t - 0.22) * 1.7)
        case 1: slide = 0.72 + 0.76 * ease(t * 1.43) - 0.29 * ease((t - 0.68) * 3.4)
        default: slide = 1.34 - 0.73 * ease(t * 2.16) + 0.62 * ease((t - 0.51) * 2.21)
        }
        air += (unit() - 0.5 - air) * min(1, dt * 1900)
        wobble += dt * (17.4 + arch * 13.6)
        roughness += dt * (48 + pressure * 105 + 8.7 * sin(wobble))
        if roughness > 6.28318530718 { roughness -= 6.28318530718 }
        let pulse = sin(roughness)
        let pitch = range * slide * (1 + 0.014 * sin(wobble) + 0.006 * pulse + 0.039 * air)
        phase += dt * 6.28318530718 * pitch
        if phase > 12.56637061436 { phase -= 12.56637061436 }
        let grain = (1 - arch) * pulse
        let throat = phase + 0.36 * grain + air * 0.66
        let fundamental = sin(throat)
        let body = 0.73 * fundamental + (0.14 + 0.24 * arch) * sin(2 * throat + 0.64 * fundamental)
        let chest = (0.08 + 0.16 * (1 - arch)) * sin(phase * 0.5 + 0.4 * pulse)
        let crest = sin(3 * throat - 0.71 * grain) * (answer ? 0.042 : 0.103)
        let signal = weight * pressure * (body + chest + crest + air * 0.31) * (0.93 + 0.11 * grain)
        let pan = bearing * (1 - 0.69 * t)
        return SIMD2(0.82 - pan * 0.58, 0.82 + pan * 0.58) * signal + shelf.bounce(signal, dt)
    }

    /// Store 256 ms of low-passed pressure at 4 kHz. The two ears receive
    /// different paths. Crossfeed stays below unity even for coincident taps.
    private struct Shelf: Sendable {
        typealias Block = SIMD64<Float>
        typealias Bank = (Block, Block, Block, Block, Block, Block, Block, Block)
        static var empty: Bank { (.zero, .zero, .zero, .zero, .zero, .zero, .zero, .zero) }
        var samples = (empty, empty)
        var cursor = 0
        var filter = 0.0, time = 0.0
        var prior = SIMD2<Double>.zero, tail = SIMD2<Double>.zero

        mutating func bounce(_ value: Double, _ dt: Double) -> SIMD2<Double> {
            filter += (value - filter) * min(1, dt * 5600)
            time += dt * 4000
            if time >= 1 {
                time -= 1
                prior = tail
                let pos = cursor
                let sample = Float(filter)
                tail = withUnsafeMutableBytes(of: &samples) { buffer in
                    let a = buffer.load(fromByteOffset: ((pos - 337) & 1023) * 4, as: Float.self)
                    let b = buffer.load(fromByteOffset: ((pos - 601) & 1023) * 4, as: Float.self)
                    let c = buffer.load(fromByteOffset: ((pos - 997) & 1023) * 4, as: Float.self)
                    let send = sample + 0.38 * c - 0.19 * a + 0.23 * b
                    buffer.storeBytes(of: abs(send) > 1e-12 ? send : 0, toByteOffset: pos * 4, as: Float.self)
                    return SIMD2(Double(a * 0.19 + c * 0.23), Double(b * 0.23 - c * 0.16))
                }
                cursor = (pos + 1) & 1023
            }
            return prior + (tail - prior) * time
        }
    }
}
