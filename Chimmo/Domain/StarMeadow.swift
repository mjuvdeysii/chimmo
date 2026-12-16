import Foundation

/// Lock at contact so carrying a phrase across the shore cannot change the light.
enum MeadowTouch: Equatable {
    case blank, draw, play, mie, mou, mill, lake, water, visit(StarMovement)

    /// One continuous surface replaces the separate objects along the bank.
    /// Retain the original regional hit map for drawings made on the old canvas.
    static func shoreline(_ p: SIMD2<Double>, aspect: Double, score: StarScore, immersed: Bool) -> Self {
        guard aspect.isFinite, aspect > 0, (0...1).contains(p.x), (0...1).contains(p.y) else { return .blank }
        if immersed { return .blank }
        if (0.548...0.684).contains(p.y) { return .water }
        if (0.485..<0.548).contains(p.y) { return .lake }
        let zone = start(p, aspect: aspect, score: score)
        switch zone {
        case .mill, .mie, .mou: return p.y < 0.485 ? .draw : .blank
        default: return zone
        }
    }

    static func start(_ p: SIMD2<Double>, aspect a: Double, score: StarScore) -> Self {
        guard a.isFinite, a > 0, (0...1).contains(p.x), (0...1).contains(p.y) else { return .blank }
        if let scene = StarLanding.hit(p, aspect: a) { return .visit(scene) }
        func smooth(_ lo: Double, _ hi: Double) -> Double {
            let f = min(1, max(0, (a - lo) / (hi - lo)))
            return f * f * (3 - 2 * f)
        }
        func near(_ x: Double, _ y: Double, _ radius: Double) -> Bool {
            hypot((p.x - x) * max(1, a), (p.y - y) * max(1, 1 / a)) < radius
        }
        // Coordinate map retained for the first edition of the canvas.
        let wide = smooth(0.56, 1.63)
        let scale = min(1.04, 1.05 * max(a, 0.559))
        let unit = min(0.274 * a, 0.181)
        let seat = 0.622 + 0.024 * smooth(0.50, 0.84)
        let center = 0.561 - 0.043 * wide
        if score.notes.contains(where: { near($0.x, $0.y, 0.073) }) { return .play }
        if near(0.134 + 0.108 * wide - 0.003 * scale / a, 0.565 - 0.059 * scale, 0.10) { return .mill }
        let r = min(0.128, 0.54 * unit / min(1, a))
        // Keep the original low finger positions and follow the rising spines.
        // The capsule test keeps the gap and the lake available to other gestures.
        func harp(_ side: Double, crown: Double) -> Bool {
            let y = min(seat - 0.246 * unit, max(seat - crown * unit, p.y))
            return near(center + side * unit / a, y, r)
        }
        if harp(-0.548, crown: 0.55) { return .mie }
        if harp(0.548, crown: 0.41) { return .mou }
        if (0.485...0.55).contains(p.y) { return .lake }
        return (0.10..<0.485).contains(p.y) ? .draw : .blank
    }
}

/// A phrase can be turned around and played back in the opposite direction.
/// Reflect the intervals as well as the pitches so a second turn restores the rhythm.
extension StarCut {
    var reflection: StarCut {
        guard let end = score.notes.last?.time else { return self }
        var line = [StarNote]()
        for note in score.notes.reversed() {
            let t = max(end - note.time, (line.last?.time ?? -0.1) + 0.1)
            line.append(StarNote(x: 1 - note.x, y: note.y, time: t, midi: note.midi,
                                 strength: note.strength, beginsStroke: line.isEmpty))
        }
        let result = StarCut(score: StarScore(notes: line), track: track, sketch: sketch, offset: offset)
        return result.isValid ? result : self
    }
}

/// Discrete plucks between finger samples. A small dead band keeps a
/// stationary finger on the boundary from oscillating between strings.
struct HarpSweep {
    private(set) var last: Int?

    mutating func cross(_ x: Double, pluck: (Int) -> Void) {
        guard x.isFinite, (0...1).contains(x) else { return }
        let position = x * 7
        let degree = min(7, Int(position) + 1)
        if let last {
            guard degree != last, abs(position - (Double(last) - 0.5)) > 0.56 else { return }
            let direction = degree > last ? 1 : -1
            for step in stride(from: last + direction, through: degree, by: direction) { pluck(step) }
        } else {
            pluck(degree)
        }
        last = degree
    }
}

/// The water is a horizontal, two-octave instrument. Tuning and the
/// beginning of the stroke are latched until the finger leaves the lake.
struct LakeStroke {
    private(set) var notes: [StarNote] = []
    private var start: Double?
    private var scale: StarTuning?
    private var lastDegree = -1
    private var lastSample: SIMD2<Double>?
    private var lastAttack = 0.0

    mutating func trace(_ p: SIMD2<Double>, now: Double, tuning: StarTuning) -> StarNote? {
        guard now.isFinite, (0...1).contains(p.x), (0...1).contains(p.y),
              notes.count < StarScore.limit else { return nil }
        let key = scale ?? tuning
        guard (36...72).contains(key.root), key.intervals.count == 5,
              key.intervals.allSatisfy({ (0...11).contains($0) }) else { return nil }
        let position = min(10, max(0, (p.x - 0.045) * 11))
        let depth = min(1, max(0, (p.y - 0.53) / 0.155))
        let degree = Int(position.rounded())
        var strength = 0.42 + 0.27 * depth
        if let previous = lastSample {
            let gap = now - lastAttack
            guard gap >= 0.11 else { return nil }
            let travel = abs(previous.x - p.x)
            let change = abs(previous.y - p.y)
            if abs(position - Double(lastDegree)) < 0.63 {
                guard change > 0.049, gap >= 0.32 else { return nil }
            }
            let speed = hypot(travel, change) / gap
            strength = 0.25 + 0.28 * depth + 0.31 * (1 - exp(-1.64 * speed))
        }
        let t = now - (start ?? now)
        guard t <= StarScore.end else { return nil }
        // Let the lower shore speak an octave deeper. The transition has
        // no retrigger while a finger rests on the boundary.
        let pitch = key.midi(degree)
        let midi = depth > 0.72 && pitch >= 48 ? pitch - 12 : pitch
        let note = StarNote(x: p.x, y: p.y, time: t, midi: midi,
                            strength: strength, beginsStroke: notes.isEmpty)
        if start == nil { start = now; scale = key }
        notes.append(note)
        lastDegree = degree
        lastSample = p
        lastAttack = now
        return note
    }

    mutating func finish() -> StarCut? {
        defer { self = Self() }
        guard notes.count > 1 else { return nil }
        let cut = StarCut(score: StarScore(notes: notes), track: nil, sketch: nil, offset: 0)
        return cut.isValid ? cut : nil
    }
}

extension StarCut {
    /// An answering phrase at the other shore. Invert the contour using the
    /// actual pitch material, keep the rests, then resolve to the first note.
    /// Full phrases are never truncated to make room for an answer.
    var acrossWater: StarCut? {
        let source = score.notes
        guard let end = source.last, let first = source.first, source.count >= 2 else { return nil }
        let count = min(7, StarScore.limit - source.count, source.count)
        guard count > 1 else { return nil }
        let motif = source.suffix(count)
        let steps = Set(motif.map(\.midi)).sorted()
        let mid = steps[steps.count / 2]
        var result = source
        var time = end.time + 0.52
        var prior: StarNote?
        for (i, event) in motif.enumerated() {
            if let prior { time += min(1.12, max(0.16, (event.time - prior.time) * 1.16)) }
            guard time <= StarScore.end else { return nil }
            let reflected = steps[steps.count - 1 - (steps.firstIndex(of: event.midi) ?? 0)]
            let ending = i == count - 1
            var pitch = ending ? first.midi : reflected
            if mid >= 64 && pitch >= 54 { pitch -= 12 }
            if pitch < 45 { pitch += 12 }
            result.append(StarNote(x: 0.92 - 0.84 * event.x, y: 0.55 + 0.10 * Double(i) / Double(count),
                                   time: time, midi: pitch,
                                   strength: event.strength * (0.66 - 0.20 * Double(i) / Double(count)),
                                   beginsStroke: i == 0 || event.beginsStroke))
            prior = event
        }
        let answered = StarCut(score: StarScore(notes: result), track: track, sketch: sketch, offset: offset)
        return answered.isValid ? answered : nil
    }
}
