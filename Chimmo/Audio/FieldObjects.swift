import Foundation

/// Three independent clocks and random streams. An unheard scene stays exactly
/// where it was. All resonators, including the cavern's delay lines, live inline.
struct FieldObjects: Sendable {
    private var hearth = Hearth()
    private var tubes = Tubes()
    private var pool = Pool()

    init() {}

    mutating func invite(_ index: Int, strength: Double) {
        guard strength.isFinite, strength > 0 else { return }
        let level = min(1, strength)
        switch index {
        case 0: hearth.touch.start(level)
        case 1: tubes.touch.start(level)
        case 2: pool.touch.start(level)
        default: break
        }
    }

    mutating func sample(_ index: Int, dt: Double) -> SIMD2<Double> {
        guard dt >= 1 / 384_000.0, dt <= 1 / 12_000.0 else { return .zero }
        let output: SIMD2<Double>
        switch index {
        case 0: output = hearth.sample(dt)
        case 1: output = tubes.sample(dt)
        case 2: output = pool.sample(dt)
        default: return .zero
        }
        // Leave soft tails linear. Compress only coincident strikes.
        let peak = max(abs(output.x), abs(output.y))
        guard peak > 0.40 else { return output }
        let over = peak - 0.40
        return output * ((0.40 + over / (1 + over / 0.24)) / peak)
    }

    private struct Dice: Sendable {
        var bits: UInt64
        init(_ seed: UInt64) { bits = seed }

        @inline(__always)
        mutating func unit() -> Double {
            bits ^= bits << 13
            bits ^= bits >> 7
            bits ^= bits << 17
            return Double(bits >> 11) * 0x1p-53
        }
        @inline(__always)
        mutating func bipolar() -> Double { unit() * 2 - 1 }
    }

    /// A single gesture and its recoil. Each object owns its timing and
    /// random stream, leaving the underlying event sequence untouched.
    private struct Contact: Sendable {
        var dice: Dice
        let spacing: Double
        var power = 0.0, side = 0.0
        private var cooldown = 0.0, gap = 0.0, wait = 180.0
        private var pending = 0

        init(_ seed: UInt64, spacing: Double) {
            dice = Dice(seed)
            self.spacing = spacing
        }

        mutating func start(_ strength: Double) {
            guard cooldown <= 0 else { return }
            power = strength
            side = dice.bipolar()
            pending = 2
            gap = 0.007 + 0.011 * dice.unit()
            cooldown = 0.61 + 2.9 * spacing + dice.unit() * 0.37
            wait = max(wait, 6.5 + 19 * dice.unit())
        }

        // After a few minutes a gust, a split log or a drop can prompt
        // a smaller independent answer from just outside the foreground.
        @inline(__always)
        mutating func step(_ dt: Double, cue: Bool) -> Int {
            if cooldown > 0 { cooldown -= dt }
            wait -= dt
            if cue && wait <= 0 {
                start(0.32)
                gap += spacing * (1.6 + dice.unit())
            }
            guard pending != 0 else { return 0 }
            gap -= dt
            guard gap <= 0 else { return 0 }
            pending -= 1
            gap = spacing * (0.63 + 0.83 * dice.unit())
            return pending == 1 ? 1 : 2
        }
    }

    // MARK: Fire

    /// A damped pressure mode driven by the changing flow through a vent.
    private struct Flue: Sendable {
        var low = SIMD2<Double>.zero
        var band = SIMD2<Double>.zero

        @inline(__always)
        mutating func filter(_ noise: SIMD2<Double>, _ step: Double, _ loss: Double) -> SIMD2<Double> {
            low += band * step
            band += (noise - low - loss * band) * step
            return band
        }
    }

    /// A split in the log vents a pocket of hot gas. The pressure impulse
    /// rings in the wood, followed by a much shorter spray of ash.
    private struct Splinter: Sendable {
        var body = SIMD2<Double>.zero
        var direction = SIMD2<Double>.zero
        var signal = 0.0, velocity = 0.0
        var step = 0.0, rate = 0.0, dust = 0.0, dark = 0.0
        var impulse = 0.0, last = 0.0

        mutating func strike(_ level: Double, _ pan: Double, _ size: Double, _ fine: Bool) {
            direction = SIMD2(1 - pan, 1 + pan) * level
            let hz = fine ? 1420 + size * 2460 : 368 + size * 745
            step = 2 * Double.pi * hz
            rate = fine ? 340 + 310 * size : 82 + 109 * size
            dust = fine ? 1.1 : 0.83
            impulse = 1
        }

        @inline(__always)
        mutating func tick(_ noise: Double, _ dt: Double) -> SIMD2<Double> {
            if dust < 0.000001 && abs(signal) + abs(velocity) < 0.000001 { return .zero }
            let grit = noise * dust
            dust *= 1 - 1.35 * rate * dt
            dark += (grit - dark) * min(0.50, 16_000 * dt)
            let drive = impulse + dark * 0.28
            impulse = 0
            // Bilinear rotation keeps even a small glowing cinder stable at 16 kHz.
            let a = 0.5 * step * dt
            let delta = 2 * a * (velocity - a * signal) / (1 + a * a)
            let loss = 1 - rate * dt
            velocity = (velocity - a * (2 * signal + delta)) * loss + drive
            signal = (signal + delta) * loss
            let crack = (grit - last) * 0.44 + dark
            last = grit
            body += (direction * (signal + crack) - body) * min(0.64, 26_000 * dt)
            return body
        }
    }

    private struct Hearth: Sendable {
        var dice = Dice(0xc164_f137_a6de_6599)
        var air = Dice(0x4ac2_83f0_4628_bce5)
        var vent = Flue(), coals = Flue()
        var branch = Splinter(), spark = Splinter(), ember = Splinter()
        var touch = Contact(0x419d_a725_7e2c_0d69, spacing: 0.067)
        var twig = Splinter(), ash = Splinter()
        var heat = 0.0
        var split = 0.074, fleck = 0.023, change = 0.0
        var draft = 0.0, target = 0.35, flare = 0.0, side = 0.0
        var alternate = false
        var pressure = SIMD2<Double>.zero

        mutating func sample(_ dt: Double) -> SIMD2<Double> {
            change -= dt
            if change <= 0 {
                let oxygen = dice.unit()
                target = 0.032 + 1.18 * oxygen * oxygen
                change = 0.13 + dice.unit() * 0.73
            }
            draft += (target + 0.64 * flare - draft) * (dt * 9)
            flare *= 1 - dt * 9
            split -= dt
            let action = touch.step(dt, cue: split <= 0)
            if action == 1 {
                twig.strike(0.066 + 0.105 * touch.power, 0.46 * touch.side, touch.dice.unit(), false)
                heat = 0.23 + 0.51 * touch.power
            } else if action == 2 {
                ash.strike(0.042 + 0.086 * touch.power, 0.63 * touch.side, touch.dice.unit(), true)
            }
            if split <= 0 {
                let energy = dice.unit()
                side = 0.45 * dice.bipolar()
                branch.strike(0.092 + 0.11 * energy, side, dice.unit(), false)
                flare = 0.6 + 0.65 * energy
                fleck = min(fleck, 0.009 + dice.unit() * 0.021)
                let gap = dice.unit()
                split = 0.108 + gap * gap * (1.04 - 0.26 * draft)
            }
            fleck -= dt
            if fleck <= 0 {
                let pan = flare > 0.5 ? side + 0.11 * dice.bipolar() : 0.67 * dice.bipolar()
                let strength = 0.024 + dice.unit() * (0.092 + 0.042 * flare)
                let size = dice.unit()
                if alternate { spark.strike(strength, pan, size, true) }
                else { ember.strike(strength, pan, size, true) }
                alternate.toggle()
                let gap = dice.unit()
                fleck = 0.007 + gap * gap * 0.22 / (0.34 + draft + 4.5 * flare)
            }
            let common = air.bipolar()
            let stereo = SIMD2(air.bipolar(), air.bipolar()) * 0.74 + SIMD2(repeating: common)
            let rush = vent.filter(stereo, (425 + 205 * draft) * dt, 0.83)
            let hiss = coals.filter(stereo, (1710 + 875 * flare) * dt, 1.38)
            let flow = (rush + 0.23 * hiss) * (draft * 1.1 / sqrt(dt * 48_000))
            let wood = branch.tick(air.bipolar(), dt)
            let sparks = spark.tick(air.bipolar(), dt) + ember.tick(air.bipolar(), dt)
            var sound = 1.08 * flow + 1.13 * wood + 1.45 * sparks
            if heat > 0.00001 {
                // The log opens an air pocket, which feeds its falling ember.
                let burst = twig.tick(touch.dice.bipolar(), dt) + ash.tick(touch.dice.bipolar(), dt)
                sound += burst + rush * (0.58 * heat / sqrt(dt * 48_000))
                heat *= 1 - 13 * dt
            }
            pressure += (sound - pressure) * min(0.54, dt * 21_500)
            return pressure
        }
    }

    // MARK: Wind chimes

    /// Each tube sustains two slightly split bending modes and two shorter
    /// non-harmonic partials. A new impact adds energy to the existing motion.
    private struct Tube: Sendable {
        let hz: Double
        let pan: Double
        var x = SIMD4<Double>.zero, y = SIMD4<Double>.zero
        var cosine = SIMD4<Double>.zero, sine = SIMD4<Double>.zero
        var life = 0.0
        var travel = 0.0, speed = 0.0

        init(_ frequency: Double, _ position: Double) {
            hz = frequency
            pan = position
        }

        mutating func tune(_ dt: Double) {
            let modes = SIMD4(hz, hz * 1.0027 + 0.23, hz * 2.756, hz * 5.386)
            let loss = SIMD4(0.83, 1.22, 3.5, 10.2) * (0.6 + hz * 0.0011)
            for i in 0..<4 {
                let step = 2 * Double.pi * modes[i] * dt
                let decay = exp(-loss[i] * dt)
                cosine[i] = cos(step) * decay
                sine[i] = sin(step) * decay
            }
        }

        mutating func strike(_ force: Double, _ edge: Double) {
            y += SIMD4(0.94, 0.44, edge * 0.31, edge * 0.127) * force
            speed += force * (pan < 0 ? -10 : 10)
            life = 13.0
        }

        @inline(__always)
        mutating func tick(_ dt: Double) -> SIMD2<Double> {
            guard life > 0 else { return .zero }
            life -= dt
            let next = cosine * x + sine * y
            y = cosine * y - sine * x
            x = next
            // A struck pipe moves on its cord. Its small change in distance
            // modulates the phase and stereo image together as it swings back.
            speed -= ((38 + hz * 0.025) * travel + 1.75 * speed) * dt
            travel += speed * dt
            let base = x.x + x.y + travel * (y.x + y.y)
            let shimmer = x.z + x.w + travel * 1.72 * y.z
            let spread = (base + shimmer) * (pan + travel * 0.47) + 0.26 * (x.y - x.z)
            return SIMD2(base + shimmer - spread, base + shimmer + spread)
        }
    }

    private struct Tubes: Sendable {
        var d = Tube(293.66, -0.39), a = Tube(440.14, -0.53), b = Tube(493.58, -0.05)
        var e = Tube(659.42, 0.47), f = Tube(369.87, 0.55), octave = Tube(587.61, 0.08)
        var dice = Dice(0xc31a_93fd_6c1a_d173)
        var next = 0.039, stride = 0.0, force = 0.0, dt = 0.0
        var left = 0, position = 0, direction = 1
        var tap = 0.0, angle = 0.0
        var touch = Contact(0xe18a_7254_4c50_a017, spacing: 0.191)
        var finger = 0
        var brush = 1.0, brushForce = 0.0, brushEdge = 0.0

        mutating func contact() {
            if left == 0 {
                position = Int(6 * dice.unit())
                direction = dice.unit() < 0.5 ? 1 : -1
                left = 2 + Int(dice.unit() * 5)
                stride = 0.111 + dice.unit() * 0.21
                force = 0.078 + dice.unit() * 0.063
            }
            let strength = force * (0.78 + dice.unit() * 0.39)
            let edge = 0.47 + 0.7 * dice.unit()
            tap = strength * (0.075 + edge * 0.11)
            angle = 0
            excite(position, strength, edge)
            left -= 1
            let rebounds = dice.unit() < 0.33
            if rebounds { direction = -direction }
            let skip = dice.unit() < 0.17 ? 2 : 1
            position = (position + direction * skip + 6) % 6
            next = left == 0 ? 1.15 + 3.25 * dice.unit() : stride * (0.53 + dice.unit() * 0.86)
            if rebounds { next *= 1.26 }
            stride *= 1.072
            force *= 0.78 + dice.unit() * 0.34
        }

        mutating func excite(_ pipe: Int, _ strength: Double, _ edge: Double) {
            switch pipe {
            case 0: d.strike(strength, edge)
            case 1: a.strike(strength, edge)
            case 2: b.strike(strength, edge)
            case 3: e.strike(0.78 * strength, edge)
            case 4: f.strike(strength, edge)
            default: octave.strike(0.87 * strength, edge)
            }
        }

        mutating func sample(_ period: Double) -> SIMD2<Double> {
            if period != dt {
                dt = period
                d.tune(dt)
                a.tune(dt)
                b.tune(dt)
                e.tune(dt)
                f.tune(dt)
                octave.tune(dt)
            }
            next -= dt
            let action = touch.step(dt, cue: next <= 0 && left == 1)
            if action == 1 {
                // Brush a different pipe from the moving wooden clapper.
                finger = (position + 1 + Int(5 * touch.dice.unit())) % 6
                brush = 0
                brushForce = 0.041 + 0.058 * touch.power
                brushEdge = 1.13
            } else if action == 2 {
                // A soft sympathetic octave or fifth, with the original tail intact.
                let partner: Int
                switch finger {
                case 0: partner = 5
                case 1: partner = 3
                case 2: partner = 4
                case 3: partner = 1
                case 4: partner = 2
                default: partner = 0
                }
                finger = partner
                brush = 0
                brushForce = 0.017 + 0.028 * touch.power
                brushEdge = 0.48
            }
            if brush < 1 {
                // Spread the impulse over the contact patch of a fingertip.
                // Integrating a smooth pulse avoids a step on a swinging tube.
                let end = min(1, brush + 2600 * dt)
                let impulse = end * end * (3 - 2 * end) - brush * brush * (3 - 2 * brush)
                excite(finger, brushForce * impulse, brushEdge)
                brush = end
            }
            if next <= 0 { contact() }
            let west = d.tick(dt) + a.tick(dt) + b.tick(dt)
            let east = e.tick(dt) + f.tick(dt) + octave.tick(dt)
            if tap > 0.000001 {
                // A short, muted wooden clapper behind the sustained metal.
                let knock = tap * (sin(angle) + 0.43 * sin(2.619 * angle))
                tap *= 1 - 168 * dt
                angle += (7800 + 480 * Double(position)) * dt
                return west + east + SIMD2(repeating: knock)
            }
            return west + east
        }
    }

    // MARK: Cavern

    /// A broad, downward surface impact. As the cavity closes, a trapped
    /// bubble rings at a rising pitch, with a short bright crown of spray.
    private struct Drop: Sendable {
        var age = 1.0, scale = 1.0, radius = 0.0
        var angle = 0.0, bubble = 0.0
        var position = SIMD2<Double>.zero

        mutating func fall(_ size: Double, _ level: Double, _ pan: Double) {
            age = 0
            angle = 0
            bubble = 0
            scale = 0.57 + size * 0.68
            radius = 2 * Double.pi * (368 + 685 * (1 - size))
            position = SIMD2(1 - pan, 1 + pan) * level
        }

        @inline(__always)
        mutating func tick(_ dt: Double) -> SIMD2<Double> {
            guard age < 0.57 else { return .zero }
            let t = age, step = dt / scale
            age += step
            let close = exp(-100 * t)
            let envelope = exp(-14.2 * t)
            let entry = min(1, 1580 * t)
            let cavity = sin(angle) * envelope * entry
            angle += radius * (0.91 + 0.34 * close) * dt
            var note = 0.77 * cavity
            if t < 0.08 {
                let bead = sin(4.31 * angle) + 0.35 * sin(5.3 * angle)
                note += 0.19 * bead * close * entry
            }
            if t > 0.006 && t < 0.37 {
                let rising = 1 - exp(-70 * (t - 0.006))
                let throat = min(1, 590 * (t - 0.006))
                note += sin(bubble) * throat * envelope * envelope
                bubble += radius * (1.68 + 1.04 * rising) * dt
            }
            return position * (note * min(1, (0.57 - t) * 17))
        }
    }

    /// Eight distinct paths through the rock. A Householder reflection
    /// scatters their energy without gain. Run the dark return at 8 kHz and
    /// interpolate it behind the full-rate impact. The delays occupy 16 KiB
    /// inline so a render never retains or detaches a Swift array.
    private struct Vault: Sendable {
        typealias Block = SIMD64<Float>
        typealias Bank = (Block, Block, Block, Block, Block, Block, Block, Block)
        static var empty: Bank { (.zero, .zero, .zero, .zero, .zero, .zero, .zero, .zero) }
        var cells = (empty, empty, empty, empty, empty, empty, empty, empty)
        var cursor = SIMD8<Int32>.zero
        var air = SIMD8<Float>.zero
        var pressure = 0.0, clock = 0.0
        var old = SIMD2<Double>.zero, wet = SIMD2<Double>.zero

        @inline(__always)
        mutating func echo(_ input: Double, _ dt: Double) -> SIMD2<Double> {
            pressure += (input - pressure) * min(1, dt * 14_000)
            clock += dt * 8000
            if clock >= 1 {
                clock -= 1
                old = wet
                reflect(Float(pressure))
            }
            return old + (wet - old) * clock
        }

        mutating func reflect(_ signal: Float) {
            let starts = SIMD8<Int32>(0, 173, 430, 819, 1250, 1753, 2360, 3103)
            let lengths = SIMD8<Int32>(173, 257, 389, 431, 503, 607, 743, 919)
            let slots = (starts &+ cursor) &* 4
            cursor &+= SIMD8(repeating: 1)
            cursor.replace(with: 0, where: cursor .>= lengths)
            // Each bank contains 512 contiguous floats. The last line ends
            // at element 4021, below the fixed 4096-element capacity.
            withUnsafeMutableBytes(of: &cells) { bytes in
                var read = SIMD8<Float>.zero
                for i in 0..<8 {
                    read[i] = bytes.load(fromByteOffset: Int(slots[i]), as: Float.self)
                }
                air += 0.83 * (read - air)
                let reflected = air - SIMD8(repeating: air.sum() * 0.25)
                let feed = SIMD8<Float>(1, -1, 1, -1, -1, 1, -1, 1) * signal
                let loss = SIMD8<Float>(0.929, 0.91, 0.887, 0.877, 0.854, 0.829, 0.793, 0.755)
                let next = feed + reflected * loss
                for i in 0..<8 {
                    bytes.storeBytes(of: next[i], toByteOffset: Int(slots[i]), as: Float.self)
                }
            }
            let early = SIMD2(air[0] + air[3], air[1] + air[2])
            let late = SIMD2(air[4] - air[6], air[7] - air[5])
            wet = SIMD2<Double>(early + late) * 0.27
        }
    }

    private struct Pool: Sendable {
        var dice = Dice(0x8953_6ad8_13b8_746e)
        var near = Drop(), far = Drop(), bead = Drop()
        var touch = Contact(0x94a1_93b3_2f8e_62b1, spacing: 0.147)
        var stone = Drop(), ripple = Drop()
        var closeTime = 0.052, farTime = 0.594, beadTime = 0.21
        var side = -0.31, arrival = 0.0
        var vault = Vault()

        mutating func sample(_ dt: Double) -> SIMD2<Double> {
            closeTime -= dt
            farTime -= dt
            beadTime -= dt
            if closeTime <= 0 {
                side = -0.28 + 0.27 * dice.bipolar()
                near.fall(0.5 + dice.unit() * 0.5, 0.293 + 0.088 * dice.unit(), side)
                let pause = dice.unit()
                closeTime = 0.84 + pause * pause * 2.58
                farTime = max(0.25, farTime)
                if dice.unit() < 0.37 { beadTime = 0.104 + 0.23 * dice.unit() }
            }
            if farTime <= 0 {
                far.fall(0.12 + 0.57 * dice.unit(), 0.195 + 0.123 * dice.unit(), 0.21 + 0.4 * dice.unit())
                farTime = 0.79 + 1.81 * dice.unit()
                closeTime = max(0.26, closeTime)
            }
            if beadTime <= 0 {
                bead.fall(0.33 * dice.unit(), 0.087 + 0.095 * dice.unit(), side + 0.07 * dice.bipolar())
                beadTime = .infinity
            }
            let action = touch.step(dt, cue: far.age == 0)
            if action == 1 {
                stone.fall(0.42 + 0.43 * touch.dice.unit(), 0.13 + 0.155 * touch.power, 0.42 * touch.side)
            } else if action == 2 {
                ripple.fall(0.08 + 0.28 * touch.dice.unit(), 0.058 + 0.074 * touch.power, -0.3 * touch.side)
            }
            let front = near.tick(dt) + bead.tick(dt) + stone.tick(dt) + ripple.tick(dt)
            let back = far.tick(dt)
            let wet = vault.echo(0.355 * (front.x + front.y) + 0.62 * (back.x + back.y), dt)
            arrival += (1 - arrival) * (4.1 * dt)
            return (front + 0.84 * back + 1.21 * wet) * (0.65 + 0.35 * arrival)
        }
    }
}
