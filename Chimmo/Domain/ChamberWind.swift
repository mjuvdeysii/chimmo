import Foundation

/// Cache the visible phrase across Metal frames. A seek or a change of score replaces it.
/// A drag always finishes on the notes that were on screen when the finger landed.
struct ChamberWind {
    private var identity: UUID?
    private(set) var start = 0.0
    private(set) var score = StarScore()
    private var refreshAt = 0.0
    private(set) var track: String?
    private(set) var held = false
    private var previous: Int?
    private var take = [StarNote]()
    private var lastStrike = -1.0

    init(score: StarScore = StarScore()) {
        self.score = score
    }

    mutating func update(document: MelodyDocument, time: Double) {
        guard !held, time.isFinite else { return }
        guard document.id != identity || time < start - 0.05 || time >= refreshAt else { return }
        identity = document.id
        track = document.specimenKey
        if let phrase = StarPhrase(document: document, at: time) {
            start = phrase.start
            score = phrase.score
            let end = start + (phrase.notes.last?.time ?? 0)
            let next = document.notes.lazy.map { $0.displayOnset(grooveStrength: document.grooveStrength) }
                .filter { $0 > end + 0.01 }.min()
            refreshAt = max(next ?? Double.infinity, time + 0.1)
        } else {
            score = StarScore()
            start = 0
            refreshAt = .infinity
        }
    }

    var clipping: StarCut? {
        guard !score.notes.isEmpty else { return nil }
        return StarCut(score: score, track: track, sketch: nil, offset: start)
    }

    mutating func play(at point: SIMD2<Double>, aspect: Double, now: Double) -> StarNote? {
        guard now.isFinite, point.x.isFinite, point.y.isFinite, aspect > 0 else { return nil }
        held = true
        let dpi = SIMD2(max(1, aspect), max(1, 1 / aspect))
        var distance = 0.10
        var nearest: Int?
        for (i, note) in score.notes.enumerated() {
            let delta = (point - SIMD2(note.x, note.y)) * dpi
            let radius = hypot(delta.x, delta.y)
            if radius < distance { nearest = i; distance = radius }
        }
        guard let nearest else { previous = nil; return nil }
        guard previous != nearest, now - lastStrike >= 0.058 else { return nil }
        previous = nearest
        let note = score.notes[nearest]
        let gap = min(1.4, max(0.11, now - lastStrike))
        let time = take.last.map { $0.time + gap } ?? 0
        if take.count < StarScore.limit && time <= StarScore.end {
            take.append(StarNote(x: note.x, y: note.y, time: time, midi: note.midi,
                                 strength: note.strength, beginsStroke: take.isEmpty))
        }
        lastStrike = now
        return note
    }

    mutating func release() -> StarCut? {
        defer {
            take.removeAll(keepingCapacity: true)
            held = false
            previous = nil
            lastStrike = -1
        }
        guard take.count > 1 else { return nil }
        let score = StarScore(notes: take)
        return score.notes.isEmpty ? nil : StarCut(score: score, track: nil, sketch: nil, offset: 0)
    }
}
