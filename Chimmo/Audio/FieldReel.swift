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

/// A phrase has its own rate, level, bearing and a short lateral reflection.
/// Cubic interpolation keeps harmonics clean at 44.1 and 48 kHz.
private struct FieldReadHead: Sendable {
    private var cursor = 0.0
    private var offset = 0
    private var limit = 0
    private var speed = 0.0
    private var amplitude = SIMD2<Double>.zero
    private var reflection = SIMD2<Double>.zero
    private var lag = 0
    private var attack = 1.0
    private var release = 1.0
    var running: Bool { cursor < Double(limit) }

    mutating func open(_ cut: SIMD2<Int>, rate: Double, gain: Double, side: Double, blend: Double) -> Double {
        cursor = 0
        offset = cut.x
        limit = cut.y - 2
        speed = 32_000 * rate
        amplitude = SIMD2(1 - side, 1 + side) * gain
        reflection = SIMD2(0.115 + side * 0.26, 0.115 - side * 0.26) * gain
        lag = 102 + Int(abs(side) * 318)
        attack = 1 / max(1, blend * 0.85 * speed)
        release = 1 / max(1, blend * speed)
        return Double(limit) / speed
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
        let echo = Double(tape.pcm[max(offset, i - lag)])
        let echoNext = Double(tape.pcm[max(offset, i - lag + 1)])
        let u = min(1, cursor * attack, (Double(limit) - cursor) * release)
        let envelope = u * (1.5 - 0.5 * u * u)
        cursor += dt * speed
        return (amplitude * direct + reflection * (echo + (echoNext - echo) * t)) * (envelope / 32768)
    }
}

/// Two alternating cuts and a third, independently decaying, touch reply.
/// A shuffled bag plays every take before repeating. Calls have space to
/// breathe. Sustained textures use overlapping, differently pitched entries.
struct FieldReel: Sendable {
    private var left = FieldReadHead()
    private var right = FieldReadHead()
    private var answer = FieldReadHead()
    private var seed: UInt64 = 1
    private var source = -1
    private var remaining: UInt16 = 0
    private var last = -1
    private var age = 0.0
    private var wait = 0.0
    private var alternate = false
    private var owlPhrase = 0
    private var touch = 0.0
    private var distantGull = 0.0

    @inline(__always)
    private mutating func roll() -> Double {
        seed ^= seed << 13
        seed ^= seed >> 7
        seed ^= seed << 17
        return Double(seed >> 11) * 0x1p-53
    }

    mutating func resume() {
        if !left.running && !right.running && !answer.running { wait = 0 }
    }

    mutating func invite(_ strength: Double) {
        if strength.isFinite && strength > 0 { touch = min(1, strength) }
    }

    private mutating func choose() -> SIMD2<Int> {
        let start = FieldIndex.starts[source]
        let count = FieldIndex.starts[source + 1] - start
        if remaining == 0 { remaining = (1 << count) - 1 }
        var choices = remaining
        if last >= 0 && choices.nonzeroBitCount > 1 { choices &= ~(1 << last) }
        var skip = Int(roll() * Double(choices.nonzeroBitCount))
        while skip > 0 {
            choices &= choices - 1
            skip -= 1
        }
        last = choices.trailingZeroBitCount
        remaining &= ~(1 << last)
        return FieldIndex.cuts[start + last]
    }

    private mutating func begin(_ kind: Int, seed initial: UInt64) {
        let request = touch
        self = FieldReel()
        touch = request
        source = kind
        seed = initial ^ (UInt64(kind + 1) &* 0xd6e8_feb8_6659_fd93) | 1
        if kind == 13 { wait = 3 + 8 * roll() }
        if kind == 14 { distantGull = 12 + 23 * roll() }
        if kind == 15 { wait = 5 + 6 * roll() }
        if kind == 16 { wait = 0.6 + roll() }
    }

    private mutating func enter() {
        let cut = choose()
        let duration = Double(cut.y) / 32_000
        // Stereo breadth comes from the actual distance and independent takes.
        // Keep long calls near their recorded pitch, especially on the lake.
        let range: Double
        let blend: Double
        let rest: Double
        switch source {
        case 0:  (range, blend, rest) = (0.075, 0.03, 0.75 + 3.6 * roll())
        case 1:  (range, blend, rest) = (0.052, 0.74, 0.25 + 1.9 * roll())
        case 2:  (range, blend, rest) = (0.060, 0.17, 1.4 + 3.1 * roll())
        case 3:  (range, blend, rest) = (0.093, 1.10, 0)
        case 4:
            if owlPhrase == 0 { owlPhrase = 1 + Int(roll() * 3) }
            owlPhrase -= 1
            (range, blend, rest) = (0.085, 0.02, owlPhrase > 0 ? 0.21 + 0.55 * roll() : 1.45 + 2.4 * roll())
        case 5:  (range, blend, rest) = (0.052, 0.06, 0.91 + 2.57 * roll())
        case 6:  (range, blend, rest) = (0.042, 0.08, 1.15 + 2.73 * roll())
        case 7:  (range, blend, rest) = (0.045, 0.22, 1.67 + 3.05 * roll())
        case 8:  (range, blend, rest) = (0.094, 0.25, 0.65 + 3.4 * roll())
        case 9:  (range, blend, rest) = (0.114, 0.61, 0)
        case 13: (range, blend, rest) = (0.064, 0.34, 13.0 + 28.0 * roll())
        case 15: (range, blend, rest) = (0.062, 0.12, 8.0 + 10.0 * roll())
        case 16: (range, blend, rest) = (0.092, 0.06, 0.30 + 1.31 * roll())
        default: (range, blend, rest) = (0.093, min(1.6, duration * 0.29), 0)
        }
        let rate = 1 + range * (2 * roll() - 1)
        let gain = 0.70 + roll() * 0.29
        let spread = source >= 10 ? 0.29 : 0.17
        let side = (alternate ? 1 : -1) * spread * (0.38 + 0.62 * roll())
        let length = alternate
            ? left.open(cut, rate: rate, gain: gain, side: side, blend: blend)
            : right.open(cut, rate: rate, gain: gain, side: side, blend: blend)
        alternate.toggle()
        age = 0
        wait = length + rest - (rest == 0 ? blend : 0)
    }

    mutating func sample(_ kind: Int, from tape: FieldArchive, dt: Double, seed initial: UInt64) -> SIMD2<Double> {
        if kind != source {
            guard tape.available, (0...16).contains(kind) else { return .zero }
            begin(kind, seed: initial)
        }
        if wait <= 0 { enter() }
        if source == 14 {
            distantGull -= dt
            if distantGull <= 0 {
                let cut = FieldIndex.cuts[FieldIndex.starts[17] + (roll() < 0.5 ? 0 : 1)]
                _ = answer.open(cut, rate: 0.93 + 0.11 * roll(), gain: 0.38 + 0.22 * roll(),
                                side: 0.74 * roll() - 0.37, blend: 0.39)
                distantGull = 21 + 48 * roll()
            }
        }
        if touch > 0 {
            if age > 0.36 && !answer.running {
                let cut = choose()
                let strength = 0.38 + 0.34 * touch
                let length = answer.open(cut, rate: 0.94 + 0.12 * roll(), gain: strength,
                                         side: (alternate ? 0.23 : -0.23), blend: 0.05)
                if source != 9 { wait = max(wait, length + 0.3) }
            }
            touch = 0
        }
        wait -= dt
        age += dt
        var value = alternate ? right.read(tape, dt: dt) : left.read(tape, dt: dt)
        if alternate && left.running { value += left.read(tape, dt: dt) }
        if !alternate && right.running { value += right.read(tape, dt: dt) }
        if answer.running { value += answer.read(tape, dt: dt) }
        return value
    }
}
