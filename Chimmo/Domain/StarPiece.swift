import Foundation

/// Capture one immutable performance for playback and offscreen rendering.
enum StarPiece: Sendable {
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
        case .meadow, .sketch: return .porcelain
        }
    }

    var duration: Double {
        switch self {
        case let .meadow(score): return (score.notes.last?.time ?? 0) + 2.1
        case let .atlas(map): return map.duration
        case let .rail(train): return train.duration
        case let .reef(garden): return garden.duration
        case let .sketch(score, _): return score.duration
        }
    }

    func events(aspect: Double, phrase: StarPhrase? = nil) -> [StarNote] {
        switch self {
        case let .meadow(score): return score.notes
        case let .atlas(map):
            let events = map.events(aspect: aspect)
            guard let phrase else { return events }
            // A bass shares the index of its pole. The closing echoes visit the
            // same three poles in reverse, even on a noncanonical path.
            var cursor = 0
            var echo = 0
            return events.map { event in
                if cursor >= map.path.count {
                    defer { echo += 1 }
                    return phrase.voice(event, index: max(0, cursor - 1 - echo))
                }
                let result = phrase.voice(event, index: cursor)
                if event.strength > 0.4 { cursor += 1 }
                return result
            }
        case let .rail(train):
            let events = train.notes(aspect: aspect)
            guard let phrase else { return events }
            var cursor = -1
            return events.map { note in
                if note.strength > 0.4 { cursor += 1 }
                return phrase.voice(note, index: max(0, cursor))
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
