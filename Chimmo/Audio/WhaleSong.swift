import Foundation

/// A pair of singers under the mist sky. They remember a phrase for several
/// breaths before one of them introduces a new turn. Phrase time is independent
/// of the turbulence in either throat and of the output sample rate.
struct WhaleSong: Sendable {
    private var seed: UInt64 = 0xb48a19d6c572ee73
    private var near = Voice()
    private var far = Voice()
    private var pickup = Voice()
    private var shelf = Shelf()
    private var rest = 0.0
    private var turns = 0
    private var motif = -1
    private var register = 176.0
    private var bearing = -0.53

    private mutating func unit() -> Double {
        seed ^= seed << 13
        seed ^= seed >> 7
        seed ^= seed << 17
        return Double(seed >> 11) * (1.0 / 9007199254740992.0)
    }

    private mutating func breathe() {
        let first = motif < 0
        if turns == 0 {
            if first {
                motif = 0
            } else {
                motif = (motif + 1 + Int(unit() * 4)) % 5
                register = 136 + unit() * 58
                bearing = (unit() < 0.5 ? -1 : 1) * (0.39 + 0.24 * unit())
            }
            turns = 1 + Int(unit() * 3)
        }
        let duration = first ? 3.96 : 2.64 + unit() * 2.57
        let reply = first ? 2.92 : 1.64 + unit() * 1.91
        let highFirst = !first && unit() < 0.23
        let lead = highFirst ? reply * (0.38 + 0.63 * unit()) : 0
        let echo = highFirst ? 0 : (first ? 2.28 : duration * (0.37 + 0.85 * unit()))
        let root = register * (0.937 + 0.127 * unit())
        let strength = 0.305 + 0.081 * unit()
        let turn = (motif + 1 + Int(unit() * 3)) % 5
        near = Voice(delay: lead, length: duration, pitch: root, pan: bearing, level: strength,
                     contour: motif, bend: unit(), split: unit(), seed: seed, distant: false)
        far = Voice(delay: echo, length: reply, pitch: root * (1.41 + 0.32 * unit()),
                    pan: -bearing * (0.98 + 0.23 * unit()), level: strength * (0.65 + 0.22 * unit()),
                    contour: first ? 1 : turn, bend: unit(), split: unit(), seed: seed, distant: true)
        var end = max(lead + duration, echo + reply)
        // Sometimes the first singer takes another short breath while its
        // partner sustains the note. Leave the second singer's clock alone.
        if !first && unit() < 0.43 {
            let start = (highFirst ? reply : duration) + 0.18 + 0.55 * unit()
            let extra = 1.12 + 1.24 * unit()
            pickup = Voice(delay: start, length: extra, pitch: root * (highFirst ? 1.56 : 0.85),
                           pan: highFirst ? -bearing : bearing, level: strength * (0.47 + 0.31 * unit()),
                           contour: highFirst ? 4 : 3, bend: unit(), split: 0.27, seed: seed, distant: highFirst)
            end = max(end, start + extra)
        }
        rest = end + (first ? 3.46 : 1.67 + unit() * 3.67)
        turns -= 1
    }

    @inline(__always)
    mutating func sample(dt: Double) -> SIMD2<Double> {
        guard dt >= 1 / 384_000, dt <= 1 / 8_000 else { return .zero }
        if rest <= 0 { breathe() }
        rest -= dt
        let direct = near.sample(dt) + far.sample(dt) + pickup.sample(dt)
        let pair = direct + shelf.bounce(direct, dt)
        // A shared soft shoulder keeps coincident crests centred.
        let excess = max(abs(pair.x), abs(pair.y)) - 0.45
        if excess <= 0 { return pair }
        let peak = 0.45 + excess / (1 + 5.6 * excess)
        return pair * (peak / (0.45 + excess))
    }

    private struct Voice: Sendable {
        private var age = 0.0, length = 0.0, pitch = 0.0, pan = 0.0, level = 0.0
        private var contour = 0
        private var bend = 0.0, split = 0.0
        private var distant = false
        private var seed: UInt64 = 1
        private var turbulence: UInt64 = 1

        private var phase = 0.0, flutter = 0.0, growl = 0.0
        private var wander = 0.0, tremor = 0.0, jitter = 0.0
        private var breath = 0.0, water = 0.0
        private var tract = Resonance(), sac = Resonance()
        private var control = 0.0
        // Interpolate the controls in seconds so a route change mid-phrase
        // preserves both the glide and the timing of the next breath.
        private var tone = SIMD4<Double>.zero, slope = SIMD4<Double>.zero  // pitch, gain, aperture, pan
        private var body = SIMD4<Double>.zero, change = SIMD4<Double>.zero // sac, mouth, rasp, breath

        init() {}

        init(delay: Double, length: Double, pitch: Double, pan: Double, level: Double,
             contour: Int, bend: Double, split: Double, seed: UInt64, distant: Bool) {
            self.age = -delay
            self.length = length
            self.pitch = pitch
            self.pan = pan
            self.level = level
            self.contour = contour
            self.bend = bend - 0.5
            self.split = split
            self.seed = seed
            turbulence = ~seed
            self.distant = distant
            flutter = 6 * bend
            growl = 6 * split
        }

        @inline(__always)
        private func ease(_ x: Double) -> Double {
            let t = max(0, min(1, x))
            return t * t * (3 - 2 * t)
        }

        /// Form the vowel and the pitch glide from the same pressure curve.
        /// A second push of air can interrupt the call and lift the pitch again.
        private mutating func articulate(_ dt: Double) {
            let step = 0.004
            let t = min(1, (age + step) / length)
            let u = t + bend * 0.74 * t * (1 - t)
            let arch = ease(u * 2.78) * ease((1 - u) * 1.91)
            let rise = ease((u - 0.37) * 2.29)
            let pitchRatio: Double
            switch contour {
            case 0: pitchRatio = 0.87 + 0.53 * arch - 0.26 * rise + 0.16 * ease((u - 0.81) * 6)
            case 1: pitchRatio = 0.71 + 0.22 * ease(u * 4.2) + 0.59 * rise - 0.42 * ease((u - 0.72) * 3.8)
            case 2: pitchRatio = 1.38 - 0.78 * ease(u * 1.87) + 0.42 * ease((u - 0.59) * 3.1)
            case 3: pitchRatio = 0.69 + 0.37 * ease(u * 3) - 0.18 * rise + 0.075 * arch
            default: pitchRatio = 1.12 - 0.36 * ease(u * 3.8) + 0.68 * rise - 0.57 * ease((u - 0.71) * 4)
            }
            seed ^= seed << 13
            seed ^= seed >> 7
            seed ^= seed << 17
            let noise = Double(seed >> 11) * (1.0 / 4503599627370496.0) - 1
            jitter += (noise - jitter) * 0.67
            tremor += (jitter - tremor) * 0.153
            wander += (tremor - wander) * 0.031
            let recess = ease(1 - abs(u - 0.46 - 0.16 * bend) * 7.8) * ease((split - 0.46) * 2.1)
            let support = ease((age + step) / (0.24 + 0.13 * bend)) * ease((1 - t) * (3.3 + bend))
            let pressure = support * (1 - 0.76 * recess) * (0.83 + 0.16 * arch + 0.24 * tremor)
            flutter += step * (14.1 + arch * 9.3 + 22 * wander)
            growl += step * (59 + 61 * pressure + 32 * tremor)
            let rasp = (1.0 - 0.77 * arch) * (distant ? 0.47 : 1.0)
            let pulse = sin(growl) * rasp
            let drift = 0.12 * wander + 0.028 * tremor + 0.006 * jitter
            let vibrato = (0.008 + 0.007 * pressure) * sin(flutter)
            let hz = pitch * pitchRatio * (1 + drift + vibrato + 0.011 * pulse - 0.075 * recess)
            let opening = max(0, min(1, arch + 0.36 * tremor - 0.4 * recess))
            let size = distant ? 1.27 : 1.0
            let chest = size * (193 + 80 * opening + 42 * bend)
            let mouth = size * (412 + 244 * opening + 52 * rise + 46 * bend)
            let gain = level * pressure * (1 + 0.135 * pulse)
            let bearing = pan * (1 - t * (0.45 + bend * 0.34))
            let target = SIMD4(hz, gain, opening, bearing)
            let shape = SIMD4(chest, mouth, rasp, (0.23 + 0.40 * rasp) / (44_100 * dt).squareRoot())
            if tone.x == 0 {
                tone = target
                tone.y = 0
                body = shape
            }
            slope = (target - tone) / step
            change = (shape - body) / step
            control += step
        }

        @inline(__always)
        mutating func sample(_ dt: Double) -> SIMD2<Double> {
            if age >= length { return .zero }
            age += dt
            if age <= 0 { return .zero }
            if control <= 0 { articulate(dt) }
            control -= dt
            tone += slope * dt
            body += change * dt

            // Alternating strong and weak folds give a subharmonic. The
            // narrowing glottal pulse excites two moving, damped cavities.
            phase += Double.pi * dt * tone.x
            if phase >= 2 * Double.pi { phase -= 2 * Double.pi }
            let sub = sin(phase), c = cos(phase)
            let f = 2 * sub * c
            let shape = 2 * c * c - 1
            let closure = 0.79 + 0.36 * tone.z
            let fold = 1 + closure * shape
            turbulence = turbulence &* 2862933555777941757 &+ 3037000493
            let air = Double(turbulence >> 11) * (1.0 / 4503599627370496.0) - 1
            breath += (air - breath) * min(1, dt * 7400)
            let pressure = f * fold * fold + breath * body.w * (1 + 0.54 * f)
            let chest = sac.filter(pressure, hz: body.x, dt: dt, damping: 0.67)
            let vowel = tract.filter(pressure, hz: body.y, dt: dt, damping: 0.46)
            let voice = f * 0.47 + sub * (0.10 + 0.155 * body.z) + 0.22 * chest + 0.45 * vowel
            water += (voice - water) * min(1, dt * (distant ? 4250 : 7450))
            let signal = tone.y * water
            return SIMD2(0.81 - 0.59 * tone.w, 0.81 + 0.59 * tone.w) * signal
        }
    }

    private struct Resonance: Sendable {
        var low = 0.0, band = 0.0

        @inline(__always)
        mutating func filter(_ x: Double, hz: Double, dt: Double, damping: Double) -> Double {
            let f = 2 * Double.pi * hz * dt
            low += f * band
            band += f * (x - low - damping * band)
            return damping * band
        }
    }

    /// Four paths through the water column, exchanging energy at 4 kHz.
    /// The sign change models a pressure release at the surface. An orthogonal
    /// reflection and lossy low passes let the lowest partials linger longest.
    private struct Shelf: Sendable {
        typealias Block = SIMD64<Float>
        typealias Bank = (Block, Block, Block, Block, Block, Block, Block, Block)
        static var empty: Bank { (.zero, .zero, .zero, .zero, .zero, .zero, .zero, .zero) }
        var samples = (empty, empty, empty, empty)
        var cursor = 0
        var filter = SIMD2<Double>.zero, send = SIMD2<Double>.zero
        var time = 0.0
        var damped = SIMD4<Float>.zero
        var prior = SIMD2<Double>.zero, tail = SIMD2<Double>.zero

        @inline(__always)
        mutating func bounce(_ value: SIMD2<Double>, _ dt: Double) -> SIMD2<Double> {
            let k = min(1, dt * 7400)
            filter += (value - filter) * k
            send += (filter - send) * k
            time += dt * 4000
            if time >= 1 {
                time -= 1
                prior = tail
                let pos = cursor
                let a = Float(send.x), b = Float(send.y)
                let writes = SIMD4(a, b, -b, a)
                tail = withUnsafeMutableBytes(of: &samples) { buffer in
                    let paths = SIMD4(
                        buffer.load(fromByteOffset: ((pos - 181) & 511) * 4, as: Float.self),
                        buffer.load(fromByteOffset: 2048 + ((pos - 313) & 511) * 4, as: Float.self),
                        buffer.load(fromByteOffset: 4096 + ((pos - 431) & 511) * 4, as: Float.self),
                        buffer.load(fromByteOffset: 6144 + ((pos - 509) & 511) * 4, as: Float.self))
                    damped += (paths - damped) * 0.71
                    let scatter = (damped.x + damped.y + damped.z + damped.w) * 0.5 - damped
                    let feed = writes + scatter * SIMD4(0.78, 0.73, 0.67, 0.59)
                    for i in 0..<4 {
                        let x = abs(feed[i]) < 1e-12 ? 0 : feed[i]
                        buffer.storeBytes(of: x, toByteOffset: 2048 * i + pos * 4, as: Float.self)
                    }
                    return SIMD2(Double(-paths.x * 0.14 + paths.z * 0.19 + paths.w * 0.21),
                                 Double(-paths.y * 0.14 - paths.z * 0.19 + paths.w * 0.21))
                }
                cursor = (pos + 1) & 511
            }
            return prior + (tail - prior) * time
        }
    }
}
