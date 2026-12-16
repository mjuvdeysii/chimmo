import Foundation

/// Capture one immutable performance for playback and offscreen rendering.
enum StarPiece: Codable, Sendable {
    case suite(StarSuite, SuiteScene)
    case meadow(StarScore)
    case atlas(StarAtlas)
    case rail(StarRail)
    case reef(StarReef)
    case sketch(StarScore, StarMovement)

    var tone: StarTone {
        switch self {
        case .atlas: return .chime
        case .rail: return .wood
        case .reef: return .glass
        case .suite, .meadow, .sketch: return .porcelain
        }
    }

    var duration: Double {
        switch self {
        case let .suite(work, _): return work.duration
        case let .meadow(score): return (score.notes.last?.time ?? 0) + 2.1
        case let .atlas(map): return map.duration
        case let .rail(train): return train.duration
        case let .reef(garden): return garden.duration
        case let .sketch(score, _): return score.duration
        }
    }

    func events(aspect: Double, phrase: StarPhrase? = nil) -> [StarNote] {
        switch self {
        case let .suite(work, _): return work.arrangement(aspect: aspect).compactMap { $0.voiced(work.mix) }
        case let .meadow(score): return score.notes
        case let .atlas(map):
            return map.events(aspect: aspect, phrase: phrase)
        case let .rail(train):
            let events = train.notes(aspect: aspect)
            guard let phrase else { return events }
            var cursor = -1
            var lead = 0
            return events.map { note in
                if note.strength > 0.4 { cursor += 1; lead = note.midi }
                return phrase.voice(note, index: max(0, cursor), answering: lead)
            }
        case let .reef(garden): return garden.notes
        case let .sketch(score, _): return score.events
        }
    }
}

/// A copy of the actual notes, never a recording or a reference to a changing playhead.
struct StarCut: Codable, Equatable, Sendable {
    let score: StarScore
    let track: String?
    let sketch: StarMovement?
    let offset: Double

    var isValid: Bool {
        score.isValid && !score.notes.isEmpty && (0...720).contains(offset)
            && (track?.utf8.count ?? 0) < 128
    }
    var phrase: StarPhrase? { StarPhrase(notes: score.notes) }

    /// Rebase only the selection. Subtraction can put an exact 100 ms gap just below the limit.
    func excerpt(_ bounds: ClosedRange<Int>) -> StarCut {
        let source = score.notes
        guard source.indices.contains(bounds.lowerBound), source.indices.contains(bounds.upperBound),
              bounds.count < source.count else { return self }
        let origin = source[bounds.lowerBound].time
        var line = [StarNote]()
        for note in source[bounds] {
            let t = max(note.time - origin, (line.last?.time ?? -0.1) + 0.1)
            line.append(StarNote(x: note.x, y: note.y, time: t, midi: note.midi, strength: note.strength,
                                 beginsStroke: line.isEmpty || note.beginsStroke))
        }
        let result = StarCut(score: StarScore(notes: line), track: track, sketch: sketch, offset: offset + origin)
        return result.isValid ? result : self
    }

    /// Fit the chosen passage to the sky without changing saved drawing coordinates.
    var kiteScore: StarScore { phrase?.score ?? StarScore() }
}

/// A restart must not destroy the music a player has already earned.
/// Keep the current attempt and the last complete performance separately.
struct StarJournal {
    let store: UserDefaults
    let suiteCache = NSCache<NSString, SavedSuite>()
    private let prefix = "app.chimmo.star.journal.v1."

    var meadow: Bool {
        get { (store.object(forKey: prefix + "meadow.passage") as? Bool) ?? true }
        nonmutating set { store.set(newValue, forKey: prefix + "meadow.passage") }
    }

    // Save the last original drawing independently of a temporary trim or a library preview.
    var hand: StarCut? {
        get {
            guard let value: StarCut = read("hand"), value.isValid else { return nil }
            return value
        }
        nonmutating set {
            if let value = newValue, value.isValid { write("hand", value) }
            else { store.removeObject(forKey: prefix + "hand") }
        }
    }

    var sketching: Bool {
        get { store.bool(forKey: prefix + "sketching") }
        nonmutating set { store.set(newValue, forKey: prefix + "sketching") }
    }

    var world: StarMovement {
        get { StarMovement(rawValue: store.integer(forKey: prefix + "world")) ?? .jade }
        nonmutating set { store.set(newValue.rawValue, forKey: prefix + "world") }
    }

    private func read<T: Decodable>(_ key: String) -> T? {
        guard let bytes = store.data(forKey: prefix + key), bytes.count < 65_536 else { return nil }
        return try? JSONDecoder().decode(T.self, from: bytes)
    }

    private func write(_ key: String, _ value: some Encodable) {
        if let bytes = try? JSONEncoder().encode(value) { store.set(bytes, forKey: prefix + key) }
    }

    func cut(_ world: StarMovement, page: Int, complete: Bool = false) -> StarCut? {
        let key = "cut.\(world.rawValue).\(page)" + (complete ? ".take" : "")
        guard let cut: StarCut = read(key), cut.isValid else { return nil }
        return cut
    }

    func setCut(_ cut: StarCut?, in world: StarMovement, page: Int, complete: Bool = false) {
        let key = "cut.\(world.rawValue).\(page)" + (complete ? ".take" : "")
        if let cut, cut.isValid { write(key, cut) }
        else { store.removeObject(forKey: prefix + key) }
    }

    func limit(_ world: StarMovement) -> Int {
        switch world {
        case .jade: return StarAtlas.charts.count
        case .apricot: return StarRail.stageCount
        case .iris: return 3
        }
    }

    func unlocked(_ world: StarMovement) -> Int {
        if world == .iris { return limit(world) }
        let cleared = store.integer(forKey: prefix + "clear.\(world.rawValue)")
        return min(max(0, min(cleared, limit(world))) + 1, limit(world))
    }

    func page(_ world: StarMovement) -> Int {
        min(max(1, store.integer(forKey: prefix + "page.\(world.rawValue)")), unlocked(world))
    }

    func select(_ n: Int, in world: StarMovement) {
        guard (1...unlocked(world)).contains(n) else { return }
        store.set(n, forKey: prefix + "page.\(world.rawValue)")
    }

    func atlas(_ page: Int, complete: Bool = false) -> StarAtlas {
        if let map: StarAtlas = read((complete ? "atlas.take." : "atlas.") + String(page)),
           map.isValid, map.index == page - 1 { return map }
        var map = StarAtlas()
        if (1...limit(.jade)).contains(page) {
            for _ in 1..<page { map.advance() }
        }
        return map
    }

    func rail(_ page: Int, complete: Bool = false) -> StarRail {
        if let train: StarRail = read((complete ? "rail.take." : "rail.") + String(page)),
           train.isValid, train.stage == page { return train }
        var train = StarRail()
        if (1...limit(.apricot)).contains(page) {
            for _ in 1..<page { train.advance() }
        }
        return train
    }

    func reef(_ page: Int) -> StarReef {
        if let garden: StarReef = read("reef.\(page)"), garden.isValid { return garden }
        return page == 1 ? .seed : page == 2 ? .prelude : StarReef()
    }

    func take(_ world: StarMovement, page: Int) -> StarPiece? {
        switch world {
        case .jade:
            let map = atlas(page, complete: true)
            return map.isSolved ? .atlas(map) : nil
        case .apricot:
            let train = rail(page, complete: true)
            return train.isSolved ? .rail(train) : nil
        case .iris: return nil
        }
    }

    func save(_ piece: StarPiece) {
        func unlock(_ page: Int, _ world: StarMovement) {
            let key = prefix + "clear.\(world.rawValue)"
            if page > store.integer(forKey: key) { store.set(page, forKey: key) }
        }
        switch piece {
        case let .atlas(map) where map.isValid:
            let page = map.index + 1
            write("atlas.\(page)", map)
            if map.isSolved {
                write("atlas.take.\(page)", map)
                setCut(cut(.jade, page: page), in: .jade, page: page, complete: true)
                unlock(page, .jade)
            }
        case let .rail(train) where train.isValid:
            write("rail.\(train.stage)", train)
            if train.isSolved {
                write("rail.take.\(train.stage)", train)
                setCut(cut(.apricot, page: train.stage), in: .apricot, page: train.stage, complete: true)
                unlock(train.stage, .apricot)
            }
        case let .reef(garden) where garden.isValid:
            write("reef.\(page(.iris))", garden)
        default: break
        }
    }
}

/// A postcard keeps the actual score and the light, never pixels, samples or
/// playback permissions. A later edit of the live page cannot change the print.
struct StarImprint: Codable, Sendable {
    let piece: StarPiece
    let cut: StarCut?
    let sun: Double
    let intensity: Double
    let pitch: Double
    var habitat: FieldBookmark? = nil

    private var valid: Bool {
        guard (0...1).contains(sun), (0...1).contains(intensity), (0...1).contains(pitch),
              (habitat == nil || habitat?.mix != nil), cut?.isValid != false else { return false }
        switch piece {
        case let .suite(work, _): return work.isValid
        case let .atlas(map): return map.isValid
        case let .rail(train): return train.isValid
        case let .reef(garden): return garden.isValid
        case let .sketch(score, _), let .meadow(score): return score.isValid
        }
    }

    var data: Data? {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        var print = self
        // Keep undo snapshots in the journal only. In particular a reef can
        // contain 24 earlier arrangements which do not belong in a keepsake.
        if case let .reef(garden) = piece {
            print = Self(piece: .reef(garden.printCopy), cut: cut, sun: sun, intensity: intensity, pitch: pitch, habitat: habitat)
        }
        guard print.valid, let bytes = try? encoder.encode(print), bytes.count <= print.byteLimit else { return nil }
        return bytes
    }

    private var byteLimit: Int {
        if case let .suite(work, _) = piece, work.sectionCount > 1 { return StarSuite.byteLimit }
        return 65_536
    }

    static func read(_ data: Data?) -> Self? {
        guard let data, data.count <= StarSuite.byteLimit,
              let print = try? PropertyListDecoder().decode(Self.self, from: data), data.count <= print.byteLimit, print.valid else { return nil }
        return print
    }

    /// The sky is a single string. Keep the lead of each chord and its rests,
    /// proportionally fitting a long journey to the 16-second drawing limit.
    var melody: StarCut? {
        let notes: [StarNote]
        switch piece {
        case let .suite(work, _):
            notes = work.arrangement(aspect: 0.46).filter { $0.part == 0 }.map(\.note)
        case let .meadow(score), let .sketch(score, _): notes = score.notes
        default: notes = piece.events(aspect: 976.0 / 678, phrase: cut?.phrase)
        }
        guard let first = notes.first, let last = notes.last else { return nil }
        let tempo = min(1, 15.95 / max(0.1, last.time - first.time))
        var line = [StarNote]()
        for note in notes {
            let onset = max(0, (note.time - first.time) * tempo)
            if let previous = line.last, onset < previous.time + 0.10 {
                guard note.strength > previous.strength else { continue }
                line.removeLast()
                line.append(StarNote(x: note.x, y: note.y, time: previous.time, midi: note.midi,
                                     strength: note.strength, beginsStroke: previous.beginsStroke))
            } else {
                line.append(StarNote(x: note.x, y: note.y, time: onset, midi: note.midi,
                                     strength: note.strength, beginsStroke: line.isEmpty || note.beginsStroke))
            }
        }
        // A fully ornamented chart can have 85 events. Keep both ends and
        // favour accents, turns and isolated notes over dense subdivisions.
        while line.count > StarScore.limit {
            var weakest = 1
            var priority = Double.infinity
            for i in 1..<(line.count - 1) {
                let a = line[i - 1], n = line[i], b = line[i + 1]
                let turn = (n.midi - a.midi) * (b.midi - n.midi) < 0
                let room = min(n.time - a.time, b.time - n.time)
                let weight = n.strength + min(0.24, room * 0.35) + (turn ? 0.06 : 0)
                if weight < priority { priority = weight; weakest = i }
            }
            line.remove(at: weakest)
        }
        guard let phrase = StarPhrase(notes: line), !phrase.score.notes.isEmpty else { return nil }
        return StarCut(score: phrase.score, track: nil, sketch: nil, offset: 0)
    }
}

/// The seven glazed figures play the scale of the present work. Their old
/// welcome tune remains playable until the first key starts a new phrase.
struct MeadowChoir {
    private(set) var notes = [StarNote]()
    private var lastAttack: Double?
    var score: StarScore { StarScore(notes: notes) }

    @discardableResult
    mutating func press(_ degree: Int, in work: MelodyDocument, at now: Double) -> StarNote? {
        guard now.isFinite, (1...7).contains(degree), !score.isFull else { return nil }
        let gap = lastAttack.map { min(1.25, max(0.12, now - $0)) } ?? 0
        let time = (notes.last?.time ?? 0) + gap
        let onset = min(time, StarScore.end)
        let midi = work.scaleMode.midiNote(rootMIDI: max(48, min(72, work.rootMIDI)), degree: degree, octaveOffset: 0)
        let note = StarNote(x: Double(degree) / 8, y: 0.44 - 0.035 * Double(degree), time: onset,
                            midi: midi, strength: gap > 0.6 || notes.isEmpty ? 0.71 : 0.54, beginsStroke: true)
        lastAttack = now
        notes.append(note)
        return note
    }

    mutating func undo() {
        if !notes.isEmpty { notes.removeLast() }
    }

    static func welcome(_ work: MelodyDocument) -> Self {
        var chorus = Self()
        for (degree, onset) in zip([1, 3, 5, 6, 5, 3, 2, 1], [0.0, 0.32, 0.64, 1.16, 1.50, 1.84, 2.18, 2.54]) {
            chorus.press(degree, in: work, at: onset)
        }
        return chorus
    }
}
