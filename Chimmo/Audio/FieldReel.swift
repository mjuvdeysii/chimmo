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
        return x + (Double(tape.pcm[index + 1]) - x) * fraction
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

    mutating func next(_ family: Int, _ draw: Double, allowed: UInt16 = .max) -> Int {
        if remaining == 0 {
            let count = FieldIndex.starts[family + 1] - FieldIndex.starts[family]
            remaining = (UInt16.max >> (16 - count)) & allowed
        }
        var choices = remaining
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

struct FieldReel: Sendable {
    private var lead = FieldReadHead(), answer = FieldReadHead()
    private var west = FieldBank(), east = FieldBank()
    private var dice = FieldDice()
    private var takes = FieldTakes()
    private var source = -1
    private var wide = false
    private var age = 0.0, wait = 0.0
    private var owlPhrase = 0
    private var bearing = 0.0, depth = 0.0, tuning = 0.0
    private var balance = 0.0
    private var touch = 0.0, distantGull = 0.0

    mutating func resume() {
        if !lead.running && !answer.running { wait = 0 }
    }

    mutating func invite(_ strength: Double) {
        if strength.isFinite && strength > 0 { touch = min(1, strength) }
    }

    private mutating func choose() -> SIMD2<Int> {
        FieldIndex.cuts[FieldIndex.starts[source] + takes.next(source, dice.roll())]
    }

    private mutating func begin(_ kind: Int, seed initial: UInt64) {
        let request = touch
        self = FieldReel()
        touch = request
        source = kind
        dice.seed = initial ^ (UInt64(kind + 1) &* 0xd6e8_feb8_6659_fd93) | 1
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
        age = 0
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
            if age > 0.36 && !answer.running {
                let cut = choose()
                let strength = 0.38 + 0.34 * touch
                let length = answer.open(cut, rate: 0.94 + 0.12 * dice.roll(), level: strength,
                                         side: bearing < 0 ? 0.23 : -0.23, drift: -0.04,
                                         fadeIn: 0.05, fadeOut: 0.08, distance: 0.24, reach: 0.028)
                if !wide { wait = max(wait, length + 0.3) }
            }
            touch = 0
        }
        wait -= dt
        age += dt
        let value = wide
            ? west.sample(source, -1, tape, dt, &dice) + east.sample(source, 1, tape, dt, &dice)
            : lead.read(tape, dt: dt)
        return answer.running ? value + answer.read(tape, dt: dt) : value
    }
}
