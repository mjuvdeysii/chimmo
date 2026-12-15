import Foundation

/// Locked when a finger touches the painting. Moving across the characters
/// while carrying a kite must never switch the track or the weather.
enum MeadowTouch: Equatable {
    case blank, draw, play, mie, mou, mill, lake, visit(StarMovement)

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
        // Coordinates match concertView and the windmill hub in MeadowConcert.h.
        let wide = smooth(0.56, 1.63)
        let scale = min(1.04, 1.05 * max(a, 0.559))
        let unit = min(0.274 * a, 0.181)
        let seat = 0.622 + 0.024 * smooth(0.50, 0.84)
        let center = 0.561 - 0.043 * wide
        if score.notes.contains(where: { near($0.x, $0.y, 0.073) }) { return .play }
        if near(0.134 + 0.108 * wide - 0.003 * scale / a, 0.565 - 0.059 * scale, 0.10) { return .mill }
        let r = min(0.128, 0.54 * unit / min(1, a))
        if near(center - 0.548 * unit / a, seat - 0.246 * unit, r) { return .mie }
        if near(center + 0.548 * unit / a, seat - 0.278 * unit, r) { return .mou }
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
