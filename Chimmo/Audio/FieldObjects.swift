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
            rate = fine ? 510 + 440 * size : 225 + 170 * size
            dust = fine ? 1.36 : 1.08
            impulse = 1
        }

        @inline(__always)
        mutating func tick(_ noise: Double, _ dt: Double) -> SIMD2<Double> {
            if dust < 0.000001 && abs(signal) + abs(velocity) < 0.000001 { return .zero }
            let grit = noise * dust
            dust *= 1 - 1.35 * rate * dt
            dark += (grit - dark) * min(0.50, 16_000 * dt)
            let drive = impulse + dark * 0.08
            impulse = 0
            // Bilinear rotation keeps even a small glowing cinder stable at 16 kHz.
            let a = 0.5 * step * dt
            let delta = 2 * a * (velocity - a * signal) / (1 + a * a)
            let loss = 1 - rate * dt
            velocity = (velocity - a * (2 * signal + delta)) * loss + drive
            signal = (signal + delta) * loss
            let crack = (grit - last) * 0.62 + dark * 1.34
            last = grit
            // Dry wood breaks with a broad, short attack. Keep the ringing
            // mode behind the fracture so it cannot resemble a water drop.
            body += (direction * (0.27 * signal + crack) - body) * min(0.64, 26_000 * dt)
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
                // A brief intake of air carries the strike through the recorded
                // hearth. Leave the continuous fire and its peaks untouched.
                sound += 1.46 * burst + rush * (1.68 * heat / sqrt(dt * 48_000))
                heat *= 1 - 8 * dt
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
        let split: Double
        let stiffness: Double
        var x = SIMD4<Double>.zero, y = SIMD4<Double>.zero
        var cosine = SIMD4<Double>.zero, sine = SIMD4<Double>.zero
        var life = 0.0
        var travel = 0.0, speed = 0.0

        init(_ frequency: Double, _ position: Double, split: Double, stiffness: Double) {
            hz = frequency
            pan = position
            self.split = split
            self.stiffness = stiffness
        }

        mutating func tune(_ dt: Double) {
            // Each pipe has a slightly different wall thickness and ellipse.
            // Its split pair beats slowly while the higher modes die away.
            let modes = SIMD4(hz, hz + split, hz * (2.73 + stiffness),
                              hz * (5.26 + 3.1 * stiffness))
            let loss = SIMD4(0.76, 1.33, 4.86, 16.5) * (0.57 + hz * 0.00118 + stiffness)
            for i in 0..<4 {
                let step = 2 * Double.pi * modes[i] * dt
                let decay = exp(-loss[i] * dt)
                cosine[i] = cos(step) * decay
                sine[i] = sin(step) * decay
            }
        }

        mutating func strike(_ force: Double, _ edge: Double) {
            // The same impact at a different angle feeds the two axes unequally.
            let cross = 0.18 + 0.31 * edge
            y += SIMD4(1.11 - 0.42 * cross, cross, edge * 0.32, edge * edge * 0.123) * force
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
        var d = Tube(293.66, -0.39, split: 0.73, stiffness: 0.013)
        var a = Tube(440.14, -0.53, split: 1.18, stiffness: 0.043)
        var b = Tube(493.58, -0.05, split: 0.92, stiffness: 0.067)
        var e = Tube(659.42, 0.47, split: 2.09, stiffness: 0.020)
        var f = Tube(369.87, 0.55, split: 1.43, stiffness: 0.032)
        var octave = Tube(587.61, 0.08, split: 1.64, stiffness: 0.057)
        var dice = Dice(0xc31a_93fd_6c1a_d173)
        var next = 0.039, stride = 0.0, force = 0.0, dt = 0.0
        var left = 0, position = 0, direction = 1
        var tap = 0.0, angle = 0.0
        var clapper = 0, lastPipe = -1, stroke = 1.0
        var hardness = 0.0, weight = 0.0
        var wood = Dice(0xf63c_7d1a_afb3_9051)
        var grain = 0.0, gust = 0.5
        var touch = Contact(0xe18a_7254_4c50_a017, spacing: 0.191)
        var finger = 0
        var brush = 1.0, brushForce = 0.0, brushEdge = 0.0

        mutating func contact() {
            if left == 0 {
                // Successive gusts share some momentum. A lull yields an
                // isolated note, a rising wind sweeps across adjacent pipes.
                gust = 0.51 * gust + 0.49 * dice.unit()
                position = Int(6 * dice.unit())
                if position == lastPipe { position = (position + 2) % 6 }
                direction = dice.unit() < 0.5 ? 1 : -1
                left = 1 + Int(2.5 * gust + 4.4 * dice.unit())
                stride = 0.131 + 0.253 * dice.unit() - 0.075 * gust
                // A short gust spends more of its momentum on the first
                // contact. Long sweeps distribute that energy over the row.
                force = 0.079 + 0.037 * gust + dice.unit() * 0.039
                if left <= 3 { force *= 1.13 }
            }
            clapper = position
            weight = force * (0.77 + dice.unit() * 0.41)
            hardness = 0.38 + 0.73 * dice.unit() + 0.59 * weight
            tap = weight * (0.104 + hardness * 0.092)
            angle = 0
            stroke = 0
            left -= 1
            let rebounds = dice.unit() < 0.33
            if rebounds { direction = -direction }
            let skip = dice.unit() < 0.22 ? 2 : 1
            position = (position + direction * skip + 6) % 6
            if position == lastPipe { position = (position + direction + 6) % 6 }
            lastPipe = clapper
            next = left == 0 ? 1.73 + 3.30 * dice.unit() - 0.68 * gust
                              : stride * (0.48 + dice.unit() * 0.96)
            if rebounds { next *= 1.18 }
            stride *= 1.084
            force *= 0.76 + dice.unit() * 0.34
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
            if stroke < 1 {
                // A round striker deforms briefly against the tube. The
                // contact time also sets the brightness of the attack.
                let end = min(1, stroke + dt * (2640 + 2840 * hardness))
                let push = end * end * (3 - 2 * end) - stroke * stroke * (3 - 2 * stroke)
                excite(clapper, weight * push, hardness)
                stroke = end
            }
            let west = d.tick(dt) + a.tick(dt) + b.tick(dt)
            let east = e.tick(dt) + f.tick(dt) + octave.tick(dt)
            if tap > 0.000001 {
                // A short, muted wooden clapper behind the sustained metal.
                grain += (wood.bipolar() - grain) * min(0.65, dt * 10_400)
                let knock = tap * (sin(angle) + 0.23 * sin(2.27 * angle) + 0.45 * grain)
                tap *= 1 - (146 + hardness * 73) * dt
                angle += (3440 + 210 * Double(clapper) + 690 * hardness) * dt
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
        var closure = 0.0, lift = 0.0, tension = 0.0
        var rim = 0.0, mist = 0.0
        var position = SIMD2<Double>.zero
        var spray = Dice(0xdd30_f11a_582d_6e83)

        mutating func fall(_ size: Double, _ level: Double, _ pan: Double, shape: Double) {
            age = 0
            angle = 0
            bubble = 0
            mist = 0
            spray.bits = 0xdd30_f11a_582d_6e83 ^ shape.bitPattern
            // A broad, shallow cup of water closes more slowly than a
            // narrow one and traps less air. Vary shape independently of mass.
            scale = (0.56 + size * 0.69) * (0.93 + shape * 0.14)
            radius = 2 * Double.pi * (349 + 636 * (1 - size))
            closure = 0.0038 + 0.0072 * shape
            lift = 0.54 + 0.60 * (1 - shape)
            tension = 1.02 - 0.41 * shape
            rim = 3.52 + 0.92 * shape
            position = SIMD2(1 - pan, 1 + pan) * level
        }

        @inline(__always)
        mutating func tick(_ dt: Double) -> SIMD2<Double> {
            guard age < 0.57 else { return .zero }
            let t = age
            age += dt / scale
            let envelope = exp(-14.8 * t)
            let entry = min(1, 1280 * t)
            var note = 0.86 * sin(angle) * envelope * (entry * entry * (3 - 2 * entry))
            let collapse = exp(-112 * t)
            if t < 0.074 {
                // Only the tiny crown produces spray. Its brief, aperiodic
                // rustle disappears before the pool's resonant return.
                mist += (spray.bipolar() - mist) * min(0.67, dt * 13_600)
                let bead = 0.168 * sin(rim * angle) + 0.33 * mist
                note += bead * collapse * entry
            }
            angle += radius * (0.91 + 0.41 * tension * collapse) * dt
            if t > closure && t < 0.37 {
                let elapsed = t - closure
                let rising = 1 - exp(-(53 + 41 * lift) * elapsed)
                let throat = min(1, 490 * elapsed)
                note += tension * sin(bubble) * throat * envelope * envelope
                bubble += radius * (1.51 + lift * rising) * dt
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
        var pressure = 0.0, surface = 0.0, clock = 0.0
        var old = SIMD2<Double>.zero, wet = SIMD2<Double>.zero

        @inline(__always)
        mutating func echo(_ input: Double, _ dt: Double) -> SIMD2<Double> {
            // Suppress aliases as the return enters the lower-rate stone
            // paths. The unreflected water retains its original bandwidth.
            let cutoff = min(0.78, dt * 14_800)
            surface += (input - surface) * cutoff
            pressure += (surface - pressure) * cutoff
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
                // Every reflection loses more treble than bass.
                air += 0.67 * (read - air)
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
            wet = SIMD2<Double>(early + late) * 0.325
        }
    }

    private struct Pool: Sendable {
        var dice = Dice(0x8953_6ad8_13b8_746e)
        var shape = Dice(0xb23c_1d60_48a4_02ff)
        var near = Drop(), far = Drop(), bead = Drop()
        var touch = Contact(0x94a1_93b3_2f8e_62b1, spacing: 0.147)
        var stone = Drop(), ripple = Drop()
        var closeTime = 0.052, farTime = 0.594, beadTime = 0.21
        var side = -0.31, arrival = 0.0
        var trailingSide = -0.31, ledge = Dice(0x1a89_f04d_f919_9ef9)
        var vault = Vault()

        mutating func sample(_ dt: Double) -> SIMD2<Double> {
            closeTime -= dt
            farTime -= dt
            beadTime -= dt
            if closeTime <= 0 {
                side = -0.28 + 0.27 * dice.bipolar()
                near.fall(0.5 + dice.unit() * 0.5, 0.293 + 0.088 * dice.unit(), side, shape: shape.unit())
                let pause = dice.unit()
                closeTime = 0.84 + pause * pause * 2.58
                farTime = max(0.25, farTime)
                if dice.unit() < 0.37 && bead.age >= 0.57 {
                    trailingSide = side
                    beadTime = 0.104 + 0.23 * dice.unit()
                }
            }
            if farTime <= 0 {
                let size = 0.12 + 0.57 * dice.unit()
                let level = 0.195 + 0.123 * dice.unit()
                let pan = 0.21 + 0.4 * dice.unit()
                far.fall(size, level, pan, shape: shape.unit())
                // A thin film on the opposite ledge can shear off a quick
                // second drop. Never steal a return that's still ringing.
                if size > 0.38 && ledge.unit() < 0.32 && beadTime.isInfinite && bead.age >= 0.57 {
                    trailingSide = pan
                    beadTime = 0.072 + 0.103 * ledge.unit()
                }
                farTime = 0.79 + 1.81 * dice.unit()
                closeTime = max(0.26, closeTime)
            }
            if beadTime <= 0 {
                bead.fall(0.33 * dice.unit(), 0.087 + 0.095 * dice.unit(),
                          trailingSide + 0.07 * dice.bipolar(), shape: shape.unit())
                beadTime = .infinity
            }
            let action = touch.step(dt, cue: far.age == 0)
            if action == 1 {
                stone.fall(0.42 + 0.43 * touch.dice.unit(), 0.13 + 0.155 * touch.power,
                           0.42 * touch.side, shape: touch.dice.unit())
            } else if action == 2 {
                ripple.fall(0.08 + 0.28 * touch.dice.unit(), 0.058 + 0.074 * touch.power,
                            -0.3 * touch.side, shape: touch.dice.unit())
            }
            let front = near.tick(dt) + bead.tick(dt) + stone.tick(dt) + ripple.tick(dt)
            let back = far.tick(dt)
            let wet = vault.echo(0.355 * (front.x + front.y) + 0.62 * (back.x + back.y), dt)
            arrival += (1 - arrival) * (4.1 * dt)
            return (front + 0.84 * back + 1.21 * wet) * (0.65 + 0.35 * arrival)
        }
    }
}
