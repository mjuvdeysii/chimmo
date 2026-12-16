import Foundation

/// Immutable, predecoded sample storage shared by all six voices and weather.
/// The graph builder resolves the bundle and faults the pages in on its queue.
/// No file I/O, codec, seek or mutable array in the render callback.
struct FieldArchive: Sendable {
    static let shared = FieldArchive(url: Bundle.main.url(forResource: "FieldAtlas", withExtension: "wav"))
    fileprivate let pcm: [Int16]
    let available: Bool

    init(url: URL?) {
        if let url, url.isFileURL,
           let bytes = try? Data(contentsOf: url, options: .mappedIfSafe),
           bytes.count == 44 + FieldIndex.frames * 2,
           bytes.starts(with: "RIFF".utf8), bytes[8..<16].elementsEqual("WAVEfmt ".utf8),
           bytes[20..<28].elementsEqual([1, 0, 1, 0, 0, 125, 0, 0]),
           bytes[34..<40].elementsEqual([16, 0, 100, 97, 116, 97]),
           FieldIndex.starts.count == 19, FieldIndex.starts.first == 0,
           zip(FieldIndex.starts, FieldIndex.starts.dropFirst()).allSatisfy({ (1...16).contains($1 - $0) }), FieldIndex.starts.last == FieldIndex.cuts.count,
           FieldIndex.cuts.allSatisfy({ $0.x >= 0 && $0.y > 32 && $0.x + $0.y <= FieldIndex.frames }) {
            pcm = bytes.withUnsafeBytes { Array($0.bindMemory(to: Int16.self).dropFirst(22)) }
            available = true
        } else {
            pcm = []
            available = false
        }
    }
}

/// All paths address the immutable mono master. A call reaches one ear first,
/// then the other in shadow, then the two banks. The lags are fixed for a
/// phrase. Slow changes of bearing never bend a sung note.
private struct FieldReadHead: Sendable {
    private var cursor = 0.0, speed = 0.0, attack = 1.0, release = 1.0
    private var offset = 0, limit = 0
    private var gain = SIMD2<Double>.zero, motion = SIMD2<Double>.zero
    private var shadow = SIMD2<Double>.zero
    private var ear = 0, west = 0, east = 0
    private var scatter = 0.0, absorption = 0.0
    private var warm = SIMD2<Double>.zero
    var running: Bool { cursor < Double(limit) }

    mutating func open(_ cut: SIMD2<Int>, rate: Double, level: Double, side: Double,
                       drift: Double, fadeIn: Double, fadeOut: Double,
                       distance: Double, reach: Double = 0) -> Double {
        cursor = 0
        offset = cut.x
        limit = cut.y - 2
        speed = 32_000 * rate
        let trim = (level / 32768) / sqrt(1 + side * side)
        gain = SIMD2(1 - side, 1 + side) * trim
        motion = SIMD2(-drift, drift) * (trim / Double(limit))
        attack = 1 / max(1, fadeIn * speed)
        release = 1 / max(1, fadeOut * speed)
        warm = .zero
        absorption = distance * 0.55
        ear = 0
        if reach > 0 {
            ear = max(1, Int((speed * abs(side) * 0.00110).rounded()))
            let shade = 0.18 + 0.54 * abs(side)
            shadow = side > 0 ? SIMD2(shade, 0) : SIMD2(0, shade)
            west = Int(speed * reach * (0.55 + side * 0.26))
            east = Int(speed * reach * (1.0 - side * 0.18))
            scatter = 0.15 + distance * 0.21
        }
        return Double(limit) / speed
    }

    @inline(__always)
    private func tap(_ tape: FieldArchive, _ index: Int, _ fraction: Double) -> Double {
        guard index >= offset else { return 0 }
        let x = Double(tape.pcm[index])
        let value = x + (Double(tape.pcm[index + 1]) - x) * fraction
        // A reply can begin in the middle of a long take. The dry envelope
        // may be open when a later path arrives. Give each arrival its own
        // six-millisecond leading edge to avoid a delayed click.
        if index >= offset + 192 { return value }
        let u = (Double(index - offset) + fraction) / 192
        return value * u * u * (3 - 2 * u)
    }

    @inline(__always)
    mutating func read(_ tape: FieldArchive, dt: Double) -> SIMD2<Double> {
        guard running else { return .zero }
        let k = Int(cursor)
        let i = offset + k
        let t = cursor - Double(k)
        let a = Double(tape.pcm[max(offset, i - 1)])
        let b = Double(tape.pcm[i])
        let c = Double(tape.pcm[i + 1])
        let d = Double(tape.pcm[i + 2])
        let m = c - a
        let n = 2 * a - 5 * b + 4 * c - d
        let h = 3 * (b - c) + d - a
        let direct = b + 0.5 * t * (m + t * (n + t * h))
        var pair = SIMD2(repeating: direct)
        if ear != 0 {
            pair += shadow * (tap(tape, i - ear, t) - direct)
            pair += SIMD2(tap(tape, i - west, t), tap(tape, i - east, t)) * scatter
        }
        // Roll off some top end on distant takes, including their reflections.
        warm += (pair - warm) * min(1, dt * 15_600)
        pair += (warm - pair) * absorption
        let u = min(1, cursor * attack, (Double(limit) - cursor) * release)
        // Cubic Hermite approximation to sin(pi*u/2), within 0.2 dB of
        // constant power for the two complementary halves of a splice.
        let envelope = u * (1.57079633 + u * (-0.14159266 - 0.42920367 * u))
        let result = pair * ((gain + motion * cursor) * envelope)
        cursor += dt * speed
        return result
    }
}

private struct FieldTakes: Sendable {
    private var remaining: UInt16 = 0
    private var last = -1

    mutating func next(_ family: Int, _ draw: Double, allowed: UInt16 = .max, avoiding resident: Int = -1) -> Int {
        if remaining == 0 {
            let count = FieldIndex.starts[family + 1] - FieldIndex.starts[family]
            remaining = (UInt16.max >> (16 - count)) & allowed
        }
        // A guest should sing a different take even at the end of a bag.
        // Begin the next bag if the only remaining take is already sounding.
        if resident >= 0 && remaining == UInt16(1) << resident {
            let count = FieldIndex.starts[family + 1] - FieldIndex.starts[family]
            remaining = (UInt16.max >> (16 - count)) & allowed
        }
        var choices = remaining
        if resident >= 0 && choices.nonzeroBitCount > 1 { choices &= ~(1 << resident) }
        if last >= 0 && choices.nonzeroBitCount > 1 { choices &= ~(1 << last) }
        var skip = Int(draw * Double(choices.nonzeroBitCount))
        while skip > 0 {
            choices &= choices - 1
            skip -= 1
        }
        last = choices.trailingZeroBitCount
        remaining &= ~(1 << last)
        return last
    }
}

/// A wide bed is two independent, overlapping streams of different sounds,
/// never a delayed copy of one channel. The pair of heads in each stream can
/// trade places without moving that stream across the listener's head.
private struct FieldBank: Sendable {
    private var first = FieldReadHead(), second = FieldReadHead()
    private var takes = FieldTakes()
    private var wait = 0.0, overlap = 0.0
    private var alternate = false
    private var depth = 0.35
    private var azimuth = 0.0

    private mutating func splice(_ source: Int, _ side: Double, _ dice: inout FieldDice) {
        let pick = takes.next(source, dice.roll(), allowed: side < 0 ? 0x5555 : 0xaaaa)
        var cut = FieldIndex.cuts[FieldIndex.starts[source] + pick]
        // These adjacent clips share part of the original recording. Divide
        // it once, in source time, before choosing independent playback rates.
        let shared: Int
        switch source {
        case 10: shared = 25_600  // rain, 2.11 ... 2.91 s
        case 11 where pick < 2: shared = 22_080  // brook, 2.70 ... 3.39 s
        case 14: shared = 52_480  // breakers, 2.16 ... 3.80 s
        default: shared = 0
        }
        if pick == 1 { cut.x += shared / 2 }
        cut.y -= shared / 2
        // Vary the join, especially on the very short rain recording.
        let trim = min(0.14 * Double(cut.y), 15_000)
        let skip = Int(trim * dice.roll())
        cut.x += skip
        cut.y -= skip + Int(trim * dice.roll())
        let rate = 0.90 + 0.20 * dice.roll()
        let duration = Double(cut.y - 2) / (32_000 * rate)
        // The next head inherits this exact release time as its attack.
        // Even the shortest brook excerpt can finish both of its splices.
        let cap = source == 11 || source == 10 || source == 14 ? 0.60 : 1.06
        let next = min(cap, 0.39 * duration) * (0.67 + 0.33 * dice.roll())
        let fade = overlap > 0 ? overlap : 0.14 + 0.16 * dice.roll()
        // Let distance persist across cuts. The incoming spray starts at
        // the bearing reached by the previous swell, then drifts on.
        depth += (0.03 + 0.64 * dice.roll() - depth) * 0.61
        // On the shore, the first half contains the quieter retreat.
        let trimLevel: Double
        switch source {
        case 3, 9, 12: trimLevel = 0.94
        case 14: trimLevel = pick == 0 ? 1.24 : 0.98
        default: trimLevel = 1
        }
        let level = (0.73 - depth * 0.23) * trimLevel
        let width = source == 3 || source == 9 ? 0.33 : 0.47
        let pan = azimuth == 0 ? side * width : azimuth
        azimuth = side * (width + 0.25 * (dice.roll() - 0.5))
        let drift = azimuth - pan
        if alternate {
            wait = second.open(cut, rate: rate, level: level, side: pan, drift: drift,
                               fadeIn: fade, fadeOut: next, distance: depth)
        } else {
            wait = first.open(cut, rate: rate, level: level, side: pan, drift: drift,
                              fadeIn: fade, fadeOut: next, distance: depth)
        }
        alternate.toggle()
        wait -= next
        overlap = next
    }

    @inline(__always)
    mutating func sample(_ source: Int, _ side: Double, _ tape: FieldArchive,
                         _ dt: Double, _ dice: inout FieldDice) -> SIMD2<Double> {
        if wait <= 0 { splice(source, side, &dice) }
        wait -= dt
        return first.read(tape, dt: dt) + second.read(tape, dt: dt)
    }
}

private struct FieldDice: Sendable {
    var seed: UInt64 = 1

    @inline(__always)
    mutating func roll() -> Double {
        seed ^= seed << 13
        seed ^= seed >> 7
        seed ^= seed << 17
        return Double(seed >> 11) * 0x1p-53
    }
}

/// Cue points for a playable phrase inside each longer recording. Times
/// are in hundredths of a second on the 32 kHz master. Leave the natural
/// intake before the first strong syllable and the air after its last one.
/// The regular soundscape always uses the complete, untrimmed takes.
private struct FieldReply: Sendable {
    private var takes = FieldTakes()
    var dice = FieldDice()
    private var opposite = false

    private func cue(_ cut: Int) -> (start: Int, length: Int) {
        switch cut {
        // Spotted owl. Keep both hoots together.
        case 24: return (15, 100)
        case 25: return (15, 114)
        case 26: return (26, 105)
        // Cranes. Let the nearer bird finish its trill.
        case 27: return (2, 96)
        case 28: return (17, 126)
        case 29: return (4, 122)
        case 30: return (20, 99)
        case 31: return (6, 147)
        case 32: return (6, 140)
        case 33: return (13, 95)
        case 34: return (2, 130)
        // Loon. Single calls and pairs on the water.
        case 35: return (9, 150)
        case 36: return (7, 116)
        case 37: return (25, 118)
        case 38: return (28, 106)
        case 39: return (22, 123)
        case 40: return (18, 126)
        case 41: return (34, 130)
        case 42: return (93, 77)
        case 43: return (21, 122)
        // Wolves. A shorter answer rises above the continuing pack.
        case 44: return (14, 273)
        case 45: return (12, 321)
        case 46: return (46, 224)
        case 47: return (32, 247)
        case 48: return (100, 319)
        case 49: return (221, 270)
        case 50: return (28, 339)
        // Ice. Let the fracture ring out.
        case 51: return (24, 187)
        case 52: return (29, 164)
        case 53: return (8, 181)
        case 54: return (24, 91)
        case 55: return (25, 160)
        case 56: return (6, 147)
        case 57: return (3, 181)
        // Springs. A single pocket of bubbles reaches the surface.
        case 58: return (14, 72)
        case 59: return (31, 84)
        case 60: return (7, 76)
        case 61: return (20, 75)
        case 62: return (3, 62)
        case 63: return (3, 79)
        case 64: return (2, 68)
        case 65: return (2, 84)
        default: return (0, 100)
        }
    }

    mutating func call(_ source: Int, strength: Double, avoiding index: Int, bearing: Double,
                       into head: inout FieldReadHead) {
        let pick = FieldIndex.starts[source] + takes.next(source, dice.roll(), avoiding: index)
        let clip = FieldIndex.cuts[pick]
        let phrase = cue(pick)
        let trim = min(clip.y - 32, phrase.start * 320)
        let region = SIMD2(clip.x + trim, min(clip.y - trim, phrase.length * 320))
        let pan: Double, drift: Double, release: Double, reach: Double, level: Double
        switch source {
        case 4: (pan, drift, release, reach, level) = (0.33, 0.018, 0.12, 0.042, 0.66)
        case 5: (pan, drift, release, reach, level) = (0.43, 0.56, 0.18, 0.033, 0.83)
        case 6: (pan, drift, release, reach, level) = (0.31, 0.085, 0.16, 0.057, 0.86)
        case 7: (pan, drift, release, reach, level) = (0.26, 0.052, 0.71, 0.080, 0.62)
        case 8: (pan, drift, release, reach, level) = (0.42, 0.37, 0.25, 0.053, 0.59)
        default: (pan, drift, release, reach, level) = (0.38, 0.12, 0.16, 0.018, 0.75)
        }
        opposite = bearing == 0 ? !opposite : bearing > 0
        let sign = opposite ? -1.0 : 1.0
        let distance = 0.13 + (1 - strength) * 0.62
        let gain = level * (0.32 + 0.68 * strength)
        _ = head.open(region, rate: 0.947 + 0.106 * dice.roll(), level: gain,
                      side: sign * (pan + 0.045 * dice.roll()), drift: -sign * drift,
                      fadeIn: 0.037 + distance * 0.049, fadeOut: release,
                      distance: distance, reach: reach)
    }
}

/// A pressure front crosses the banks already present in a recording.
/// A breaker gathers quickly and recedes slowly, branches bend together,
/// boiling water heaves in shorter groups. The playback heads never slow
/// down or change tuning. An independent clock spans the edit boundaries.
private struct FieldSwell: Sendable {
    var dice = FieldDice()
    private var elapsed = 0.0, next = 0.0
    private var rise = 0.0, fall = 0.0, crest = 0.0
    private var lag = SIMD2<Double>.zero
    private var light = SIMD2<Double>.zero, slope = SIMD2<Double>.zero
    private var air = SIMD2<Double>.zero
    private var control = 0.0, depth = 0.0

    private mutating func start(_ source: Int) {
        let build: Double, ebb: Double, width: Double, lift: Double
        switch source {
        case 3:  (build, ebb, width, lift) = (0.91, 2.36, 0.37, 0.29) // logs
        case 9:  (build, ebb, width, lift) = (0.42, 1.28, 0.19, 0.34) // springs
        case 10: (build, ebb, width, lift) = (3.21, 5.67, 1.84, 0.33) // rain
        case 11: (build, ebb, width, lift) = (1.94, 2.83, 1.23, 0.24) // brook
        case 12: (build, ebb, width, lift) = (3.74, 5.11, 2.16, 0.47) // canopy
        default: (build, ebb, width, lift) = (1.62, 4.79, 0.88, 0.41) // waves
        }
        let impulse = 0.64 + 0.49 * dice.roll()
        crest = build * (0.64 + 0.79 * dice.roll())
        rise = 1 / crest
        let length = ebb * (0.69 + 0.71 * dice.roll())
        fall = 1 / length
        let travel = width * (0.55 + 0.79 * dice.roll())
        // The stream runs one way. A gust can come from either shore.
        lag = source == 11 || dice.roll() < 0.5 ? SIMD2(0, travel) : SIMD2(travel, 0)
        elapsed = 0
        next = crest + length + travel + dice.roll() * ebb * 0.76
        depth = lift * impulse
    }

    @inline(__always)
    mutating func mix(_ source: Int, _ west: SIMD2<Double>, _ east: SIMD2<Double>, _ dt: Double) -> SIMD2<Double> {
        // The contour never needs audio-rate evaluation. Interpolate its
        // gain between successive 10 ms control points, even on route changes.
        if control <= 0 {
            if elapsed >= next { start(source) }
            let time = SIMD2(repeating: elapsed) - lag
            var u = SIMD2<Double>.zero
            for i in 0..<2 {
                u[i] = max(0, time[i] < crest ? time[i] * rise : 1 - (time[i] - crest) * fall)
            }
            let shape = u * u * (3 - 2 * u)
            let target = (shape - SIMD2(repeating: 0.41)) * depth
            slope = (target - light) * 100
            control += 0.01
        }
        elapsed += dt
        control -= dt
        light += slope * dt
        let mix = west * (1 + light.x) + east * (1 + light.y)
        // As the front passes, the near spray gets brighter and the far
        // bank loses upper air. Both factors stay positive in mono.
        air += (mix - air) * min(0.78, dt * 7600)
        return mix + (mix - air) * ((light.x + light.y) * 0.35)
    }
}

struct FieldReel: Sendable {
    private var lead = FieldReadHead(), answer = FieldReadHead()
    private var west = FieldBank(), east = FieldBank()
    private var dice = FieldDice()
    private var takes = FieldTakes()
    private var source = -1
    private var wide = false
    private var wait = 0.0
    private var reply = FieldReply()
    private var swell = FieldSwell()
    private var singing = -1
    private var owlPhrase = 0
    private var bearing = 0.0, depth = 0.0, tuning = 0.0
    private var balance = 0.0
    private var touch = 0.0, distantGull = 0.0

    mutating func resume() {
        if !lead.running && !answer.running { wait = 0 }
    }

    mutating func invite(_ strength: Double) {
        // Resolve overlap in sample(), after a possible source replacement.
        if strength.isFinite && strength > 0 { touch = max(touch, min(1, strength)) }
    }

    private mutating func choose() -> SIMD2<Int> {
        singing = takes.next(source, dice.roll())
        return FieldIndex.cuts[FieldIndex.starts[source] + singing]
    }

    private mutating func begin(_ kind: Int, seed initial: UInt64) {
        let request = touch
        self = FieldReel()
        touch = request
        source = kind
        dice.seed = initial ^ (UInt64(kind + 1) &* 0xd6e8_feb8_6659_fd93) | 1
        reply.dice.seed = dice.seed ^ 0x22df_f3ac_9167_54a2
        swell.dice.seed = dice.seed ^ 0xce3f_74b8_2806_ff28
        switch kind {
        case 3, 9, 10, 11, 12: wide = true
        case 13: wait = 3 + 8 * dice.roll()
        case 14: wide = true; distantGull = 12 + 23 * dice.roll()
        case 15: wait = 5 + 6 * dice.roll()
        case 16: wait = 0.6 + dice.roll()
        default: break
        }
    }

    private mutating func enter() {
        let cut = choose()
        // Keep a sequence of hoots on the same branch at the same pitch.
        // Animated species can travel; a water drop stays at its origin.
        let continuing = owlPhrase > 0
        let range: Double, blend: Double, rest: Double, reach: Double, travel: Double
        switch source {
        case 0:  (range, blend, rest, reach, travel) = (0.061, 0.03, 0.75 + 3.6 * dice.roll(), 0.022, 0.13)
        case 1:  (range, blend, rest, reach, travel) = (0.052, 0.74, 0.25 + 1.9 * dice.roll(), 0.014, 0.06)
        case 2:  (range, blend, rest, reach, travel) = (0.060, 0.17, 1.4 + 3.1 * dice.roll(), 0.027, 0.04)
        case 4:
            if !continuing { owlPhrase = 1 + Int(dice.roll() * 3) }
            owlPhrase -= 1
            (range, blend, rest, reach, travel) = (0.067, 0.02, owlPhrase > 0 ? 0.21 + 0.55 * dice.roll() : 1.8 + 3.5 * dice.roll(), 0.037, 0.01)
        case 5:  (range, blend, rest, reach, travel) = (0.052, 0.06, 0.91 + 2.57 * dice.roll(), 0.039, 0.32)
        case 6:  (range, blend, rest, reach, travel) = (0.042, 0.08, 1.15 + 2.73 * dice.roll(), 0.050, 0.04)
        case 7:  (range, blend, rest, reach, travel) = (0.045, 0.22, 1.67 + 3.05 * dice.roll(), 0.075, 0.05)
        case 8:  (range, blend, rest, reach, travel) = (0.094, 0.25, 0.65 + 3.4 * dice.roll(), 0.045, 0.19)
        case 13: (range, blend, rest, reach, travel) = (0.064, 0.34, 13.0 + 28.0 * dice.roll(), 0.088, 0.24)
        case 15: (range, blend, rest, reach, travel) = (0.062, 0.12, 8.0 + 10.0 * dice.roll(), 0.058, 0.17)
        default: (range, blend, rest, reach, travel) = (0.092, 0.06, 0.30 + 1.31 * dice.roll(), 0.021, 0.01)
        }
        if !continuing {
            // Favour the quieter side after a cluster without forcing
            // the next singer to answer from exactly the opposite bank.
            let chance = 0.5 + min(0.34, max(-0.34, balance))
            bearing = (dice.roll() < chance ? -1 : 1) * (0.06 + 0.17 * dice.roll())
            depth = 0.12 + 0.76 * dice.roll()
            tuning = 1 + range * (2 * dice.roll() - 1)
        }
        let drift = (dice.roll() - 0.5) * travel
        let gain = 1.075 - depth * 0.34
        balance = 0.80 * balance + (bearing + 0.5 * drift) * gain
        let path = reach * (0.77 + 0.46 * dice.roll())
        let length = lead.open(cut, rate: tuning, level: gain, side: bearing, drift: drift,
                               fadeIn: blend * 0.85, fadeOut: blend, distance: depth, reach: path)
        wait = length + rest
    }

    mutating func sample(_ kind: Int, from tape: FieldArchive, dt: Double, seed initial: UInt64) -> SIMD2<Double> {
        guard tape.available, (0...16).contains(kind), dt >= 1 / 384_000, dt <= 1 / 8_000 else { return .zero }
        if kind != source {
            begin(kind, seed: initial)
        }
        if !wide && wait <= 0 { enter() }
        if source == 14 {
            distantGull -= dt
            if distantGull <= 0 {
                let cut = FieldIndex.cuts[FieldIndex.starts[17] + (dice.roll() < 0.5 ? 0 : 1)]
                _ = answer.open(cut, rate: 0.93 + 0.11 * dice.roll(), level: 0.38 + 0.22 * dice.roll(),
                                side: 0.60 * dice.roll() - 0.30, drift: 0.16, fadeIn: 0.30,
                                fadeOut: 0.39, distance: 0.71, reach: 0.037)
                distantGull = 21 + 48 * dice.roll()
            }
        }
        if touch > 0 {
            // Only the six recorded lanes receive invitations. Keep all take
            // choices, spacing and positions of the resident voices intact.
            if (4...9).contains(source), !answer.running {
                reply.call(source, strength: touch, avoiding: lead.running ? singing : -1,
                           bearing: bearing, into: &answer)
            }
            touch = 0
        }
        wait -= dt
        let value: SIMD2<Double>
        if wide {
            let a = west.sample(source, -1, tape, dt, &dice)
            let b = east.sample(source, 1, tape, dt, &dice)
            value = swell.mix(source, a, b, dt)
        } else {
            value = lead.read(tape, dt: dt)
        }
        return answer.running ? value + answer.read(tape, dt: dt) : value
    }
}
