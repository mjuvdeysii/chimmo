import Foundation

/// Three independent habitats. Only the selected population advances its
/// clocks. There is no shared noise floor and a rest costs no oscillators.
/// All state is inline, including the short propagation paths to the far ear.
struct WildChoir: Sendable {
    private var thrush = Singer(.thrush, 0.042, 0xe7ba4ba91e2398c3)
    private var finch = Singer(.finch, 1.562, 0x56f880c0a5bf60ac)
    private var dove = Singer(.dove, 2.028, 0x34cc7e121d5e0e1d)
    private var cricket = Singer(.cricket, 0.073, 0xbd858ba06cc2ac0b)
    private var trill = Singer(.trill, 0.646, 0x4b6225ce184aa157)
    private var cicada = Singer(.cicada, 1.541, 0x1738548df360b3e3)
    private var reed = Singer(.reed, 0.063, 0x72785a7258248c51)
    private var marsh = Singer(.marsh, 0.889, 0x2c387d313aa98445)
    private var tree = Singer(.tree, 1.738, 0x751260c2d013a3cd)

    // A guest can join a song without restarting any of its three residents.
    private var visitor = Guest(.finch, 0x93052e4b7d2c19a5)
    private var passing = Guest(.trill, 0x83bb55d49789fcc3)
    private var duet = Guest(.marsh, 0x11c76523824a569f)

    mutating func invite(_ index: Int, strength: Double) {
        guard strength.isFinite, strength > 0 else { return }
        let level = min(1, strength)
        switch index {
        case 0: visitor.call(level)
        case 1: passing.call(level)
        case 2: duet.call(level)
        default: break
        }
    }

    mutating func sample(_ index: Int, dt: Double) -> SIMD2<Double> {
        guard dt >= 1 / 384_000, dt <= 1 / 8_000 else { return .zero }
        let pair: SIMD2<Double>
        switch index {
        case 0:
            let lead = thrush.step(dt)
            if thrush.finished { finch.answer(after: 0.17) }
            pair = lead + finch.step(dt) + dove.step(dt)
                + visitor.step(dt, cue: finch.finished)
        case 1:
            pair = cricket.step(dt) + trill.step(dt) + cicada.step(dt)
                + passing.step(dt, cue: cricket.finished)
        case 2:
            let lead = reed.step(dt)
            if reed.finished { marsh.answer(after: 0.26) }
            pair = lead + marsh.step(dt) + tree.step(dt)
                + duet.step(dt, cue: reed.finished)
        default: return .zero
        }
        // The populations may occasionally sing together. Preserve the centre
        // image by applying one smooth shoulder to both channels.
        let overshoot = max(abs(pair.x), abs(pair.y)) - 0.39
        if overshoot <= 0 { return pair }
        let target = 0.39 + overshoot / (1 + 4.35 * overshoot)
        return pair * (target / (overshoot + 0.39))
    }

    private enum Kind: Sendable { case thrush, finch, dove, cricket, trill, cicada, reed, marsh, tree }

    /// Once the habitat settles, the end of a resident's phrase occasionally
    /// draws a softer reply. Each habitat counts only its own audible time.
    private struct Guest: Sendable {
        private var voice: Singer
        private var returnAfter = 180.0
        private var cooldown = 0.0
        private var singing = false

        init(_ kind: Kind, _ seed: UInt64) {
            voice = Singer(kind, 0, seed)
        }

        mutating func call(_ strength: Double, spontaneous: Bool = false) {
            guard !singing, cooldown <= 0 else { return }
            singing = true
            voice.respond(strength, spontaneous: spontaneous)
            cooldown = voice.between(0.94, 1.53)
            returnAfter = max(returnAfter, voice.between(5.5, 23.0))
        }

        @inline(__always)
        mutating func step(_ dt: Double, cue: Bool) -> SIMD2<Double> {
            returnAfter -= dt
            if cooldown > 0 { cooldown -= dt }
            if cue && returnAfter <= 0 { call(0.40, spontaneous: true) }
            guard singing else { return .zero }
            let sound = voice.step(dt)
            if voice.finished { singing = false }
            return sound
        }
    }

    /// Damped, unit-impulse resonator for a vocal sac or a wing membrane.
    /// Coefficients are computed only when a new syllable begins.
    private struct Mode: Sendable {
        var a = 0.0, b = 0.0, c = 0.0
        var y1 = 0.0, y2 = 0.0

        mutating func tune(_ hz: Double, decay: Double, dt: Double) {
            let angle = 2 * Double.pi * min(0.43, hz * dt)
            let radius = exp(-dt / decay)
            a = 2 * radius * cos(angle)
            b = -(radius * radius)
            c = sin(angle)
            y1 = 0
            y2 = 0
        }

        @inline(__always)
        mutating func ring(_ impulse: Double) -> Double {
            let next = a * y1 + b * y2 + c * impulse
            y2 = y1
            y1 = next
            return next
        }
    }

    private struct Singer: Sendable {
        let kind: Kind
        private var seed: UInt64
        private var breathSeed: UInt64
        private var age: Double
        private var span = 0.0
        private var count = 0, slot = 0, motif = 0
        private(set) var finished = false
        private var reply = 0.0
        private var pitch = 1.0, pace = 1.0, power = 1.0
        private var level = 0.0, pan = 0.0, shade = 0.0
        private var attack = 0.0, release = 0.0
        private var start = 0.0, glide = 0.0, arch = 0.0
        private var vibrato = 0.0, flutter = 0.0, split = 0.0
        private var phase = 0.0, other = 0.0, air = 0.0, pressure = 0.0
        private var body = Mode(), edge = Mode()
        private var nextPulse = 0.0, snap = 0.0, stroke = 0.0
        private var direction = SIMD2<Double>.zero
        private var propagation = SIMD16<Float>.zero
        private var cursor = 0, lag = 1
        private var far = 0.0, earFilter = 0.0, scatter = 0.72

        init(_ kind: Kind, _ delay: Double, _ seed: UInt64) {
            self.kind = kind
            self.age = -delay
            self.seed = seed
            self.breathSeed = ~seed
        }

        @inline(__always)
        private mutating func draw() -> Double {
            seed ^= seed << 13
            seed ^= seed >> 7
            seed ^= seed << 17
            return Double(seed >> 11) * (1.0 / 9_007_199_254_740_992)
        }

        // Excitation and phrase decisions have independent streams so a change
        // of sample rate does not rearrange the birds' call-and-response.
        @inline(__always)
        private mutating func turbulence() -> Double {
            breathSeed ^= breathSeed << 13
            breathSeed ^= breathSeed >> 7
            breathSeed ^= breathSeed << 17
            return Double(breathSeed >> 11) * (1.0 / 4_503_599_627_370_496) - 1
        }

        @inline(__always)
        mutating func between(_ low: Double, _ high: Double) -> Double {
            low + (high - low) * draw()
        }

        mutating func respond(_ strength: Double, spontaneous: Bool) {
            reply = strength
            age = spontaneous ? -between(0.079, 0.31) : -between(0.009, 0.023)
        }

        // A distant neighbour answers some calls, but an ongoing phrase
        // always finishes at its own pace.
        mutating func answer(after delay: Double) {
            if slot == 0 && age < -delay && draw() < 0.68 {
                age = -delay - between(0.03, 0.43)
            }
        }

        private mutating func phrase() {
            pitch = between(0.936, 1.064)
            pace = between(0.854, 1.186)
            motif = Int(draw() * 3)
            power = between(0.72, 1.04)
            switch kind {
            case .thrush:
                count = 5 + Int(draw() * 5)
                pan = between(-0.56, -0.23)
            case .finch:
                count = 4 + Int(draw() * 7)
                pan = between(0.47, 0.79)
            case .dove:
                count = 2 + Int(draw() * 3)
                pan = between(-0.18, 0.32)
            case .cricket:
                count = 3 + Int(draw() * 5)
                pan = between(-0.53, -0.32)
            case .trill:
                count = 1 + Int(draw() * 3)
                pan = between(0.46, 0.78)
            case .cicada:
                count = 1
                pan = between(-0.22, 0.32)
            case .reed:
                count = 2 + Int(draw() * 3)
                pan = between(-0.64, -0.29)
            case .marsh:
                count = 2 + Int(draw() * 4)
                pan = between(0.37, 0.73)
            case .tree:
                count = 3 + Int(draw() * 5)
                pan = between(-0.28, 0.41)
            }
            if reply > 0 {
                power = (0.34 + 0.62 * reply) * between(0.93, 1.07)
                pan = between(0.38, 0.68) * (draw() < 0.5 ? 1 : -1)
                switch kind {
                case .finch:
                    count = 3 + Int(draw() * 2)
                    pitch *= between(0.74, 0.92)
                    pace *= 0.91
                case .trill:
                    count = 1
                    pitch *= between(0.85, 1.07)
                case .marsh:
                    count = 2
                    pitch *= between(0.89, 1.06)
                    power *= 0.78
                default: break
                }
            }
        }

        private mutating func rest() {
            let within: Double, pause: Double
            switch kind {
            case .thrush: within = between(0.018, 0.091); pause = between(1.7, 4.1)
            case .finch: within = between(0.011, 0.049); pause = between(2.7, 6.8)
            case .dove: within = between(0.063, 0.159); pause = between(3.5, 7.2)
            case .cricket: within = between(0.105, 0.247); pause = between(0.53, 2.25)
            case .trill: within = between(0.29, 0.54); pause = between(1.1, 3.6)
            case .cicada: within = 0; pause = between(1.83, 4.34)
            case .reed: within = between(0.111, 0.263); pause = between(1.56, 4.6)
            case .marsh: within = between(0.074, 0.193); pause = between(2.7, 5.2)
            case .tree: within = between(0.128, 0.212); pause = between(2.2, 5.9)
            }
            slot += 1
            finished = slot == count
            age = -(finished ? pause : within * pace)
            if finished { slot = 0 }
            span = 0
        }

        private mutating func begin(_ dt: Double) {
            if slot == 0 { phrase() }
            if reply > 0 && kind == .marsh && slot == 1 {
                // The far bank replies in a lower register.
                pan *= -0.87
                pitch *= between(0.71, 0.83)
                power *= 0.89
            }
            phase = 0
            other = 0
            air = 0
            pressure = 0
            snap = 0
            nextPulse = 0
            stroke = 0
            propagation = .zero
            far = 0
            direction = SIMD2(sqrt(0.5 - 0.5 * pan), sqrt(0.5 + 0.5 * pan))
            lag = min(15, max(1, Int((abs(pan) * 0.00032 / dt).rounded())))
            earFilter = 1 - exp(-22_000 * dt)
            switch kind {
            case .thrush, .finch, .dove: birdNote()
            case .cricket, .trill, .cicada:
                // Retain enough direct wing sound to survive a mono fold-down.
                scatter = 0.48
                insectNote(dt)
            case .reed, .marsh, .tree: pondNote(dt)
            }
            span *= pace
            level *= power * between(0.84, 1.06)
            if slot == count - 1 && (count > 1 || reply == 0) { level *= 0.79 }
        }

        /// Start, end, and arch in Hz. The shorter terminal notes repeat a
        /// figure already sung instead of hopping between unrelated pitches.
        private mutating func birdNote() {
            var hz: Double, end: Double
            switch kind {
            case .thrush:
                switch (slot + motif * 2) % 7 {
                case 0: hz = 1030; end = 1460; arch = 254; span = 0.184
                case 1: hz = 1560; end = 1270; arch = 132; span = 0.117
                case 2: hz = 1260; end = 1830; arch = -114; span = 0.143
                case 3: hz = 1910; end = 1140; arch = 316; span = 0.227
                case 4: hz = 1540; end = 1310; arch = 196; span = 0.091
                case 5: hz = 1630; end = 1310; arch = 198; span = 0.086
                default: hz = 1430; end = 958; arch = 254; span = 0.234
                }
                vibrato = between(31, 105)
                flutter = between(13, 26)
                split = slot == count - 1 ? 0.34 : 0.14
                level = 0.303
                attack = 0.012
                release = 0.026
                shade = 0.17
            case .finch:
                let falling = (slot + motif).isMultiple(of: 3)
                hz = falling ? 2950 : 1910
                end = falling ? 1840 : 2300
                arch = falling ? -222 : 416
                span = falling ? 0.119 : 0.067
                vibrato = between(90, 206)
                flutter = between(28, 42)
                split = between(0.13, 0.29)
                level = 0.212
                attack = 0.005
                release = 0.015
                shade = 0.11
                if reply > 0 {
                    // An upward pickup, one or two quick turns, a longer fall.
                    if slot == 0 {
                        hz = 1470
                        end = 2540
                        arch = 182
                        span = 0.105
                    } else if slot == count - 1 {
                        hz = 2370
                        end = 1390
                        arch = 247
                        span = 0.147
                    }
                }
            default:
                hz = slot == 0 ? 541 : 428
                end = hz * (slot == 0 ? 1.14 : 0.941)
                arch = slot == 0 ? 68 : 18
                span = slot == 0 ? 0.327 : 0.252
                vibrato = between(4, 13)
                flutter = between(7, 12)
                split = 0.059
                level = 0.237
                attack = 0.066
                release = 0.081
                shade = 0.34
            }
            span *= between(0.81, 1.16)
            start = hz * pitch * between(0.978, 1.022)
            glide = end * pitch - start
            arch *= between(0.77, 1.19)
        }

        @inline(__always)
        private mutating func bird(_ u: Double, _ dt: Double) -> Double {
            let wave = sin(2 * Double.pi * flutter * age * (0.81 + 0.21 * u))
            let trill = 4 * u * (1 - u)
            let breath = turbulence()
            air += (breath - air) * min(1, 6200 * dt)
            let rolled = kind != .dove && (slot == count - 1 || (slot + motif) % 4 == 1)
            let flick = rolled ? wave * (1.67 - 0.54 * wave * wave) : wave
            let hz = start + glide * u + trill * (arch + vibrato * flick) + 0.029 * start * air
            // Syrinx pressure changes unevenly. A second vibrating labium
            // peels away from the main whistle as the beak opens.
            let advance = 2 * Double.pi * hz * dt
            phase += advance
            other += advance * (1.22 + 0.38 * u + 0.039 * wave)
            let main = sin(phase)
            let lip = sin(other)
            let harmonic = sin(2 * phase)
            let brightness = shade * (0.37 + 0.63 * trill)
            // Short folded trills have audible gaps between the subdivisions.
            // The lower, long calls keep a single unbroken stream of air.
            let roll = rolled ? 0.71 + 0.29 * flick : 0.926 + 0.074 * wave
            let beak = brightness * harmonic + main * split * 0.21 * air
            return (main + split * trill * lip + beak) * roll * (1 + 0.192 * air)
        }

        private mutating func insectNote(_ dt: Double) {
            switch kind {
            case .cricket:
                start = 3040 * pitch
                glide = -217
                flutter = between(25, 32)
                span = Double(3 + Int(draw() * 3)) / flutter
                level = 0.452
                attack = 0.003
                release = 0.019
                shade = 0.28
            case .trill:
                start = 2460 * pitch
                glide = 113
                flutter = between(36, 54)
                span = between(0.29, 0.69)
                level = 0.378
                attack = 0.048
                release = 0.084
                shade = 0.46
                if reply > 0 {
                    span = between(0.37, 0.57)
                    attack = 0.024
                    release = 0.141
                    flutter = between(47, 69)
                }
            default:
                span = between(1.04, 2.49)
                flutter = between(139, 196)
                body.tune(1940 * pitch, decay: 0.0024, dt: dt)
                edge.tune(3370 * pitch, decay: 0.0018, dt: dt)
                level = 0.368
                attack = 0.317
                release = 0.386
            }
        }

        @inline(__always)
        private mutating func insect(_ u: Double, _ dt: Double) -> Double {
            if kind == .cicada {
                // Each click is followed by a softer, inverted click as the
                // membrane springs back. The abdomen rings at two frequencies.
                nextPulse -= dt
                var impulse = 0.0
                if nextPulse <= 0 {
                    let rate = flutter * (0.79 + 0.31 * u)
                    if snap == 0 {
                        impulse = between(0.67, 1.12)
                        snap = -impulse * between(0.32, 0.68)
                        nextPulse += between(0.22, 0.31) / rate
                    } else {
                        impulse = snap
                        snap = 0
                        nextPulse += between(0.61, 0.89) / rate
                    }
                }
                let shell = body.ring(impulse) + 0.54 * edge.ring(impulse)
                pressure += (shell - pressure) * (715 * dt)
                return (shell - pressure) * (0.76 + 0.24 * sin(41 * age + 3 * u * u))
            }
            // Successive wing closures have a fast start, a short pitched
            // rasp and a silent reopening. A second file of teeth beats above it.
            if stroke <= 0 {
                snap = between(0.79, 1.04)
                stroke += 1
                nextPulse = flutter * between(0.947, 1.051)
            }
            stroke -= dt * nextPulse
            let tooth = max(0, 1 - abs(2.4 * stroke - 1.47))
            if tooth == 0 { return 0 }
            let grit = turbulence()
            air += (grit - air) * min(1, 7300 * dt)
            let sweep = reply > 0 ? 168 * (1 - 2 * u) : 0
            let hz = start + glide * (1 - stroke) + start * (0.024 * air + 0.016 * u) + sweep
            phase += 2 * Double.pi * hz * dt
            other += 2 * Double.pi * hz * (1.26 + 0.042 * air) * dt
            return (sin(phase) + shade * sin(other)) * (tooth * tooth * (3 - 2 * tooth)) * snap * (0.91 + air * 0.48)
        }

        private mutating func pondNote(_ dt: Double) {
            switch kind {
            case .reed:
                span = between(0.218, 0.348)
                start = 171 * pitch
                glide = -27
                flutter = between(25, 32)
                body.tune(507 * pitch, decay: 0.0036, dt: dt)
                edge.tune(1012 * pitch, decay: 0.0019, dt: dt)
                level = 0.608
                attack = 0.019
                release = 0.061
            case .marsh:
                span = between(0.121, 0.232)
                start = 227 * pitch
                glide = 11
                flutter = between(37, 54)
                body.tune(676 * pitch, decay: 0.0037, dt: dt)
                edge.tune(1590 * pitch, decay: 0.0027, dt: dt)
                level = 0.487
                attack = 0.011
                release = 0.047
            default:
                span = between(0.119, 0.181)
                start = 376 * pitch
                glide = -14
                flutter = between(31, 49)
                body.tune(1124 * pitch, decay: 0.0048, dt: dt)
                edge.tune(1760 * pitch, decay: 0.0026, dt: dt)
                level = 0.238
                attack = 0.014
                release = 0.041
            }
            start *= between(0.959, 1.041)
        }

        @inline(__always)
        private mutating func pond(_ u: Double, _ dt: Double) -> Double {
            // A train of glottal pulses swells and breaks into packets
            // under the slower pressure cycle of the throat.
            phase += 2 * Double.pi * dt * flutter * (1.14 - 0.34 * u)
            let pulse = 0.55 + 0.45 * sin(phase)
            nextPulse -= dt
            var impulse = 0.0
            if nextPulse <= 0 {
                let rate = (start + glide * u) * (0.962 + 0.081 * pulse)
                nextPulse += between(0.951, 1.049) / rate
                impulse = (0.19 + 0.84 * pulse) * between(0.83, 1.12)
            }
            let sac = body.ring(impulse)
            let throat = edge.ring(impulse)
            let voiced = sac + (0.28 + 0.29 * pulse) * throat
            // Remove the static component of a positive pressure impulse
            // before the envelope closes, rather than clicking at the join.
            pressure += (voiced - pressure) * (465 * dt)
            return voiced - pressure
        }

        @inline(__always)
        mutating func step(_ dt: Double) -> SIMD2<Double> {
            finished = false
            age += dt
            if age < 0 { return .zero }
            if span == 0 { begin(dt) }
            if age >= span {
                rest()
                return .zero
            }
            let u = age / span
            let raw: Double
            switch kind {
            case .thrush, .finch, .dove: raw = bird(u, dt)
            case .cricket, .trill, .cicada: raw = insect(u, dt)
            case .reed, .marsh, .tree: raw = pond(u, dt)
            }
            let x = min(1, min(age / attack, (span - age) / release))
            let amplitude = level * x * x * (3 - 2 * x)
            // A far ear hears the same call a fraction later, with the top
            // of the spectrum gently shadowed by the intervening foliage.
            if reply > 0 && kind == .trill {
                // A near wing crosses the listener instead of staying behind a leaf.
                let sweep = u * u * (3 - 2 * u)
                let flight = direction + (SIMD2(direction.y, direction.x) - direction) * sweep
                return flight * (raw * amplitude)
            }
            let delayed = Double(propagation[(cursor - lag) & 15])
            propagation[cursor] = Float(raw)
            cursor = (cursor + 1) & 15
            far += (delayed - far) * earFilter
            let shaded = raw + scatter * (far - raw)
            let image = pan < 0 ? SIMD2(raw, shaded) : SIMD2(shaded, raw)
            return image * direction * amplitude
        }
    }
}
