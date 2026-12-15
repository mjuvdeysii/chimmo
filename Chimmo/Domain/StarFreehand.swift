import Foundation

/// One continuous gesture in the meadow. Keep the original touch geometry
/// here and let StarCut project it onto a string of kites after release.
struct StarFreehand: Sendable {
    private(set) var score = StarScore()
    private var origin: Double?
    private var scale: StarTuning?
    private var lastStep = 0

    init() {}

    @discardableResult
    mutating func trace(_ point: SIMD2<Double>, now: Double, aspect: Double, tuning: StarTuning) -> StarNote? {
        guard (0...1).contains(point.x), (0.10...0.54).contains(point.y),
              aspect.isFinite, aspect > 0, now.isFinite, !score.isFull else { return nil }
        let time = now - (origin ?? now)
        guard (0...StarScore.end).contains(time) else { return nil }

        // Latch the key on the first touch. Even an automatic track change
        // halfway through a stroke must leave its intervals intact.
        let key = scale ?? tuning
        guard (36...72).contains(key.root), key.intervals.count == 5,
              key.intervals.allSatisfy({ (0...11).contains($0) }) else { return nil }
        let height = min(10, max(0, (0.49 - point.y) / 0.035))
        var step = Int(height.rounded())
        var strength = 0.65
        if let last = score.notes.last {
            let gap = time - last.time
            guard gap >= 0.115 else { return nil }
            let dx = (point.x - last.x) * max(1, aspect)
            let dy = (point.y - last.y) * max(1, 1 / aspect)
            let distance = hypot(dx, dy)
            guard distance.isFinite, distance > 0.022 else { return nil }

            // Give the current pitch a slightly wider band on the way out.
            // Crossing back and forth over a rounding boundary should be silent.
            if abs(height - Double(lastStep)) < 0.64 { step = lastStep }
            if step == lastStep {
                let repeatAfterRest = gap >= 0.46 && distance >= 0.045
                guard repeatAfterRest || (distance >= 0.112 && gap >= 0.16) else { return nil }
            }
            let speed = distance / gap
            strength = 0.41 + 0.43 * (1 - exp(-1.32 * speed))
        }
        let note = StarNote(x: point.x, y: point.y, time: time, midi: key.midi(step),
                            strength: strength, beginsStroke: score.notes.isEmpty)
        score = StarScore(notes: score.notes + [note])
        if origin == nil {
            origin = now
            scale = key
        }
        lastStep = step
        return note
    }

    mutating func finish() -> StarCut? {
        defer { self = Self() }
        guard !score.notes.isEmpty else { return nil }
        return StarCut(score: score, track: nil, sketch: nil, offset: 0)
    }
}

/// The painting and touch targets use the same normalized anchors.
struct StarLanding: Equatable {
    static func point(for world: StarMovement, aspect: Double) -> SIMD2<Double> {
        let wide = aspect > 1
        let x: Double
        switch world {
        case .jade: x = wide ? 0.12 : 0.2
        case .apricot: x = 0.5
        case .iris: x = wide ? 0.88 : 0.8
        }
        return SIMD2(x, wide ? 0.734 : 0.748)
    }

    static func hit(_ point: SIMD2<Double>, aspect: Double) -> StarMovement? {
        // Crop the circular targets above the controls and below the two figures,
        // even on a square screen where a radius alone would reach both.
        guard aspect.isFinite, aspect > 0, (0...1).contains(point.x),
              (0.655...0.796).contains(point.y) else { return nil }
        let metric = SIMD2(max(1, aspect), max(1, 1 / aspect))
        return StarMovement.allCases.first { world in
            let delta = (point - Self.point(for: world, aspect: aspect)) * metric
            return hypot(delta.x, delta.y) <= 0.129
        }
    }
}
