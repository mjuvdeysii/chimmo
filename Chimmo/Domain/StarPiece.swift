import Foundation

/// Capture one immutable performance for playback and offscreen rendering.
enum StarPiece: Sendable {
    case atlas(StarAtlas)
    case rail(StarRail)
    case reef(StarReef)
    case sketch(StarScore, StarMovement)

    var tone: StarTone {
        switch self {
        case .atlas: return .chime
        case .rail: return .wood
        case .reef: return .glass
        case .sketch: return .porcelain
        }
    }

    var duration: Double {
        switch self {
        case let .atlas(map): return map.duration
        case let .rail(train): return train.duration
        case let .reef(garden): return garden.duration
        case let .sketch(score, _): return score.duration
        }
    }

    func events(aspect: Double) -> [StarNote] {
        switch self {
        case let .atlas(map): return map.events(aspect: aspect)
        case let .rail(train): return train.notes(aspect: aspect)
        case let .reef(garden): return garden.notes
        case let .sketch(score, _): return score.events
        }
    }
}

/// A restart must not destroy the music a player has already earned.
/// Keep the current attempt and the last complete performance separately.
struct StarJournal {
    let store: UserDefaults
    private let prefix = "app.chimmo.star.journal.v1."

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
                unlock(page, .jade)
            }
        case let .rail(train) where train.isValid:
            write("rail.\(train.stage)", train)
            if train.isSolved {
                write("rail.take.\(train.stage)", train)
                unlock(train.stage, .apricot)
            }
        case let .reef(garden) where garden.isValid:
            write("reef.\(page(.iris))", garden)
        default: break
        }
    }
}
