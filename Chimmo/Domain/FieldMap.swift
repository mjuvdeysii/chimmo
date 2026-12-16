import Foundation

/// Normalised stage coordinates. The listener is at the lower edge.
/// Store geometry, never touch timestamps or device-specific pixel positions.
struct FieldPath: Codable, Equatable, Sendable {
    typealias Point = SIMD2<Double>
    private let knots: [UInt32]
    let seconds: Double
    let closed: Bool
    private var beads: UInt8?
    var lights: UInt8 { beads ?? 0 }
    var travels: Bool { seconds > 0 }
    var valid: Bool {
        if knots.count == 1 { return seconds == 0 && !closed && lights == 0 }
        return lights < 128 && knots.count == 32 && (5...60).contains(seconds) && (!closed || knots.first == knots.last)
    }

    private static func pack(_ point: Point) -> UInt32 {
        func quantize(_ v: Double) -> UInt32 {
            UInt32(((v.isFinite ? min(1, max(0, v)) : 0.5) * 65535).rounded())
        }
        return (quantize(point.x) << 16) | quantize(point.y)
    }

    private func unpack(_ i: Int) -> Point {
        let pair = knots[i]
        return Point(Double(pair >> 16), Double(pair & 65535)) / 65535
    }

    init(at point: Point) {
        knots = [Self.pack(point)]
        seconds = 0
        closed = false
    }

    /// Resample by distance, so a hesitant finger does not make the sound stutter.
    /// A ring orbits continuously. An open brushstroke breathes at each turn.
    init(drawing input: [Point]) {
        let points = input.filter { $0.x.isFinite && $0.y.isFinite }.map {
            Point(min(1, max(0, $0.x)), min(1, max(0, $0.y)))
        }
        var path = [points.first ?? Point(0.5, 0.5)]
        var lengths = [0.0]
        for p in points.dropFirst() {
            let v = p - path.last!
            let d = hypot(v.x, v.y)
            if d > 0.0001 {
                path.append(p)
                lengths.append(lengths.last! + d)
            }
        }
        let length = lengths.last!
        guard length >= 0.06 else {
            knots = [Self.pack(path.last!)]
            seconds = 0
            closed = false
            return
        }
        let gap = path.last! - path[0]
        let join = hypot(gap.x, gap.y)
        closed = length > 0.38 && join < 0.10
        if closed && join > 0 {
            path.append(path[0])
            lengths.append(length + join)
        }
        let total = lengths.last!
        var index = 1
        var samples = [Point]()
        for i in 0..<32 {
            let arc = total * (Double(i) / 31)
            while index < path.count - 1 && lengths[index] < arc { index += 1 }
            let start = path[index - 1]
            let t = (arc - lengths[index - 1]) / (lengths[index] - lengths[index - 1])
            samples.append(start + (path[index] - start) * t)
        }
        // Soften bends on the stored route, preserving the exact landing point.
        // The thread and the spatial audio interpolate the same rounded stroke.
        for _ in 0..<2 {
            var prior = samples[0]
            for i in 1..<31 {
                let current = samples[i]
                samples[i] = current * 0.5 + (prior + samples[i + 1]) * 0.25
                prior = current
            }
        }
        knots = samples.map(Self.pack)
        // Even adjacent lights leave enough room for the longest reply.
        seconds = min(60, max(closed ? 13.0 : 28.5, (closed ? 1 : 2) * (4.5 + total * 8.5)))
    }

    var points: [Point] { knots.indices.map(unpack) }

    /// Seven evenly spaced beads. Indices are 0...6 and correspond to knots 4, 8, ... 28.
    mutating func toggleBead(_ index: Int) {
        guard travels && (0..<7).contains(index) else { return }
        let value = lights ^ (1 << index)
        beads = value == 0 ? nil : value
    }

    func follows(_ other: Self) -> Bool {
        seconds == other.seconds && closed == other.closed && knots == other.knots
    }

    private func progress(_ elapsed: Double) -> Double {
        let cycle = elapsed / seconds
        let t = cycle - floor(cycle)
        if closed { return t * 31 }
        let leg = abs(t * 2 - 1)
        // Constant speed through the middle, with a soft turn at either end.
        if leg < 0.1 { return 31 * leg * leg / 0.18 }
        if leg > 0.9 { return 31 * (1 - (1 - leg) * (1 - leg) / 0.18) }
        return 31 * (leg - 0.05) / 0.9
    }

    /// Half-open intervals prevent double strikes on a buffer boundary.
    /// The wrap in a circular path is forward travel through the seam.
    func rings(from prior: Double, to now: Double) -> Bool {
        guard lights != 0, travels, prior != now else { return false }
        let a = progress(prior)
        let b = progress(now)
        var remaining = lights
        while remaining != 0 {
            let x = Double(4 * (remaining.trailingZeroBitCount + 1))
            remaining &= remaining - 1
            if a <= b {
                if a < x && x <= b { return true }
            } else if closed {
                if a < x || x <= b { return true }
            } else if b <= x && x < a { return true }
        }
        return false
    }

    /// Start an open path at the release point to avoid jumping back across the stage.
    func position(_ elapsed: Double) -> Point {
        guard travels, elapsed.isFinite else { return unpack(0) }
        let x = progress(elapsed)
        let i = min(Int(x), knots.count - 2)
        let p = unpack(i)
        return p + (unpack(i + 1) - p) * (x - Double(i))
    }
}

struct FieldMap: Codable, Equatable, Sendable {
    private var routes = [
        FieldPath(at: .init(0.14, 0.16)), FieldPath(at: .init(0.05, 0.76)),
        FieldPath(at: .init(0.57, 0.93)), FieldPath(at: .init(0.94, 0.64)),
        FieldPath(at: .init(0.66, 0.08)), FieldPath(at: .init(0.36, 0.53))
    ]

    var valid: Bool { routes.count == FieldVoice.allCases.count && routes.allSatisfy(\.valid) }
    subscript(_ voice: FieldVoice) -> FieldPath {
        get { routes[voice.rawValue] }
        set { routes[voice.rawValue] = newValue }
    }
}

/// A snapshot carries no collections across the audio / display boundary.
struct FieldSnapshot: Sendable {
    var x = SIMD8<Double>.zero
    var y = SIMD8<Double>.zero
    var light = SIMD8<Float>.zero
    var revision: UInt64 = 0
}

/// Owned by the wet bus. Only control-thread edits replace the immutable routes.
/// Mutations in render() affect inline scalars, once per audio buffer.
struct FieldJourney: Sendable {
    private var map = FieldMap()
    private var elapsed = SIMD8<Double>.zero
    private(set) var snapshot = FieldSnapshot()
    var levels = SIMD8<Double>.zero
    var drag: (voice: FieldVoice, point: SIMD2<Double>)?

    mutating func install(_ newMap: FieldMap, revision: UInt64, restart: Bool) {
        for voice in FieldVoice.allCases where restart || !map[voice].follows(newMap[voice]) {
            elapsed[voice.rawValue] = 0
        }
        if restart { snapshot.light = .zero }
        map = newMap
        drag = nil
        snapshot.revision = revision
    }

    @discardableResult
    mutating func advance(_ dt: Double) -> UInt8 {
        var answers: UInt8 = 0
        for i in 0..<6 {
            guard let voice = FieldVoice(rawValue: i) else { continue }
            let path = map[voice]
            let held = drag?.voice == voice
            if path.travels && levels[i] > 0.02 && !held {
                let prior = elapsed[i]
                elapsed[i] += dt
                if elapsed[i] >= path.seconds { elapsed[i] -= path.seconds }
                if path.rings(from: prior, to: elapsed[i]) { answers |= 1 << i }
            }
            let p = held ? drag!.point : path.position(elapsed[i])
            snapshot.x[i] = p.x
            snapshot.y[i] = p.y
        }
        return answers
    }

    mutating func measure(_ peaks: SIMD8<Float>, dt: Double) {
        let decay = Float(exp(-dt * 5.6))
        for i in 0..<6 {
            let energy = min(1, peaks[i] * 8).squareRoot()
            snapshot.light[i] = max(energy, snapshot.light[i] * decay)
        }
    }
}
