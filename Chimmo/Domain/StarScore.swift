import Foundation

enum StarMovement: Int, CaseIterable, Codable, Sendable {
    case jade, apricot, iris

    var weights: SIMD3<Float> {
        switch self {
        case .jade: return SIMD3(1, 0, 0)
        case .apricot: return SIMD3(0, 1, 0)
        case .iris: return SIMD3(0, 0, 1)
        }
    }

    // Each sky has its own tuning and contour. A playing track can supply its tonic instead.
    var tuning: StarTuning {
        switch self {
        case .jade: return StarTuning(root: 57, intervals: [0, 2, 4, 7, 9])
        case .apricot: return StarTuning(root: 60, intervals: [0, 2, 5, 7, 9])
        case .iris: return StarTuning(root: 55, intervals: [0, 3, 5, 7, 10])
        }
    }

    var prelude: StarScore {
        let pattern: [Int]
        switch self {
        case .jade: pattern = [2, 4, 5, 7, 6, 4, 2, 3, 5, 8, 7, 5]
        case .apricot: pattern = [7, 6, 4, 5, 3, 2, 4, 6, 7, 5, 4, 2]
        case .iris: pattern = [5, 3, 2, 4, 6, 7, 9, 8, 5, 6, 3, 5]
        }
        var score = StarScore()
        let beats = [0, 2, 3, 6, 9, 10, 12, 14, 15, 18, 21, 24]
        for (i, step) in pattern.enumerated() {
            score.notes.append(StarNote(
                x: 0.084 + Double(i) * 0.075, y: 0.573 - Double(step) * 0.045,
                time: Double(beats[i]) * 0.158, midi: tuning.midi(step),
                strength: i.isMultiple(of: 3) ? 0.73 : 0.48, beginsStroke: i == 0
            ))
        }
        return score
    }
}

struct StarTuning: Sendable {
    let root: Int
    let intervals: [Int]

    func midi(_ step: Int) -> Int {
        let n = max(0, min(10, step))
        return root + intervals[n % 5] + 12 * (n / 5)
    }
}

struct StarNote: Codable, Equatable, Sendable {
    let x: Double
    let y: Double
    let time: Double
    let midi: Int
    let strength: Double
    let beginsStroke: Bool

    var pan: Double { x * 2 - 1 }
    var point: SIMD2<Float> { SIMD2(Float(x), Float(y)) }
}

struct StarScore: Codable, Equatable, Sendable {
    static let limit = 48
    static let end = 16.0
    fileprivate(set) var notes = [StarNote]()

    init() {}

    init(notes: [StarNote]) {
        self.notes = notes
        if !isValid { self.notes = [] }
    }

    var isFull: Bool {
        notes.count >= Self.limit || (notes.last?.time ?? 0) > Self.end - 0.12
    }

    var isValid: Bool {
        guard notes.count <= Self.limit, notes.first?.beginsStroke != false else { return false }
        var prior = -1.0
        for n in notes {
            guard (0...1).contains(n.x), (0...1).contains(n.y), (0...Self.end).contains(n.time),
                  n.time >= prior + 0.10, (36...96).contains(n.midi), (0...1).contains(n.strength) else { return false }
            prior = n.time
        }
        return notes.isEmpty || notes.first?.time == 0
    }

    // Quantize pitch, keep the rhythm of the hand. A pause between strokes is at most one breath.
    mutating func add(x: Double, y: Double, gap: Double, newStroke: Bool, tuning: StarTuning) -> StarNote? {
        guard !isFull, x.isFinite, y.isFinite, gap.isFinite else { return nil }
        let x = min(1, max(0, x)), y = min(1, max(0, y))
        let index = Int(((0.735 - y) * 17).rounded())
        let midi = tuning.midi(index)
        let last = notes.last
        let distance = last.map { hypot($0.x - x, $0.y - y) } ?? 0
        if let last, !newStroke {
            guard gap >= 0.115, distance > 0.032,
                  last.midi != midi || distance > 0.115 || gap > 0.48 else { return nil }
        }
        let interval = max(0.12, min(0.82, gap))
        let time = last.map { min(Self.end, $0.time + interval) } ?? 0
        let note = StarNote(x: x, y: y, time: time, midi: midi,
                            strength: newStroke ? 0.65 : min(0.84, 0.39 + 0.37 * distance / interval),
                            beginsStroke: newStroke || last == nil)
        notes.append(note)
        return note
    }

    mutating func undoStroke() {
        guard let first = notes.lastIndex(where: { $0.beginsStroke }) else { return }
        notes.removeSubrange(first...)
    }

    // The last few stars answer one another in reverse order, an octave below high notes.
    var answer: [StarNote] {
        guard let end = notes.last?.time else { return [] }
        return notes.suffix(3).reversed().enumerated().map { i, n in
            StarNote(x: n.x, y: n.y, time: end + 0.43 + Double(i) * 0.29,
                     midi: n.midi >= 69 ? n.midi - 12 : n.midi,
                     strength: 0.34 - 0.095 * Double(i), beginsStroke: false)
        }
    }

    var events: [StarNote] { notes + answer }
    var duration: Double { (events.last?.time ?? 0) + 2.10 }
}

struct StarBook {
    private let store: UserDefaults
    init(store: UserDefaults) { self.store = store }

    var selection: StarMovement {
        get { StarMovement(rawValue: store.integer(forKey: "app.chimmo.star.selection.v1")) ?? .jade }
        nonmutating set { store.set(newValue.rawValue, forKey: "app.chimmo.star.selection.v1") }
    }

    subscript(_ sky: StarMovement) -> StarScore {
        get {
            guard let data = store.data(forKey: "app.chimmo.star.score.v1.\(sky.rawValue)"),
                  data.count <= 32768,
                  let score = try? JSONDecoder().decode(StarScore.self, from: data),
                  score.isValid else { return StarScore() }
            return score
        }
        nonmutating set {
            guard newValue.isValid else { return }
            store.set(try? JSONEncoder().encode(newValue), forKey: "app.chimmo.star.score.v1.\(sky.rawValue)")
        }
    }
}
