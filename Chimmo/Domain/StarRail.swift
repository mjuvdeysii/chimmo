import Foundation
import simd

/// Four by five junctions. The timetable is expressed in tiles and seconds, so that
/// changing the camera never changes either the route or the tempo.
struct StarRail: Codable, Equatable, Sendable {
    private static let columns = 4
    private static let size = 20
    private static let compass = [SIMD2(1.0, 0.0), SIMD2(0.0, 1.0), SIMD2(-1.0, 0.0), SIMD2(0.0, -1.0)]
    private static let beat = 0.56
    private static let stop = 0.36
    private static let historyLimit = 128
    private static let modes = [
        [0, 2, 4, 7, 9], [0, 2, 5, 7, 9], [0, 3, 5, 7, 10], [0, 2, 4, 7, 11]
    ]

    private struct Tile: Sendable {
        var bend = false
        var orientation = 0
        var station = 0  // 1 departure, 2 stop, 3 terminus
        var exists = false

        func mate(_ input: Int, turns: Int) -> Int? {
            let a = (orientation + turns) % 4
            let b = (a + (bend ? 1 : 2)) % 4
            if station == 3 && input != a { return nil }
            return input == a ? b : input == b ? a : nil
        }
    }

    private struct Line: Sendable {
        let path: [Int]
        let stations: Int
        let tiles: [Tile]
        let initial: [UInt8]

        /// Derive every bend from its two neighbours, then displace the turntables.
        /// Additional sidings are optional. No tile carries a hidden direction of travel.
        init(_ path: [Int], stops: [Int], turns: [Int: Int], sidings: [Int: Int] = [:]) {
            self.path = path
            stations = stops.count + 2
            var rail = Array(repeating: Tile(), count: size)
            var rotation = Array(repeating: UInt8(0), count: size)
            for (index, cell) in path.enumerated() {
                let first = index == 0
                let last = index == path.count - 1
                let station = first ? 1 : last ? 3 : stops.contains(cell) ? 2 : 0
                let a = direction(from: cell, to: path[first ? 1 : index - 1])
                let b = first || last ? (a + 2) % 4 : direction(from: cell, to: path[index + 1])
                let bend = (a + 2) % 4 != b
                let orientation = !bend || (a + 1) % 4 == b ? a : b
                rail[cell] = Tile(bend: bend, orientation: orientation, station: station, exists: true)
                if station == 0 { rotation[cell] = UInt8(turns[cell, default: 0]) }
            }
            // 0...3 elbows, 4...5 straight sidings.
            for (cell, angle) in sidings {
                rail[cell] = Tile(bend: angle < 4, orientation: angle % 4, exists: true)
            }
            tiles = rail
            initial = rotation
        }
    }

    private static let lines: [Line] = [
        Line([16,17,13,9,10,11,7,3], stops: [9], turns: [13:1, 11:3]),
        Line([19,18,14,13,12,8,4,5,6,2], stops: [12,6], turns: [18:3,13:1,4:2], sidings: [10:2]),
        Line([16,12,13,14,10,9,5,6,7,3], stops: [14,5], turns: [12:3,10:1,9:3,7:2],
             sidings: [2:1,17:0,18:3]),
        Line([17,18,19,15,11,10,14,13,9,8,4,0,1,2], stops: [11,13,0],
             turns: [19:2,15:1,10:3,9:2,8:3,1:1], sidings: [5:1,6:4,7:2]),
        Line([0,1,5,4,8,12,13,9,10,6,2,3,7,11,15,19], stops: [4,9,3],
             turns: [1:3,5:2,12:2,13:1,10:1,6:1,2:3,11:1], sidings: [14:0,18:3]),
        Line([16,17,13,12,8,9,5,4,0,1,2,6,10,14,15,11,7,3], stops: [12,4,2,14],
             turns: [17:3,13:1,8:1,9:2,5:3,1:1,6:1,15:3,7:1], sidings: [18:1,19:2]),
        Line([19,18,17,16,12,13,14,10,11,7,3,2,6,5,9,8,4,0,1], stops: [16,14,3,9],
             turns: [18:1,12:2,10:1,11:2,7:1,2:3,6:1,5:3,8:3,0:2], sidings: [15:2]),
        Line([16,12,8,4,0,1,5,9,13,17,18,19,15,14,10,11,7,6,2,3], stops: [0,17,15,7],
             turns: [8:1,4:1,1:2,9:1,13:1,18:1,19:3,14:3,10:1,11:2,6:2,2:3])
    ]

    static let stageCount = lines.count
    private(set) var stage = 1
    private(set) var moves = 0
    private var turns = lines[0].initial
    // Retain legacy 0..<20 turntable edits. A chime edit is one board higher.
    // Leaving the optional bank absent preserves the original save format.
    private var history = [UInt8]()
    private var bells: [UInt8]?
    var bellCount: Int { bells?.reduce(0) { $0 + ($1 == 0 ? 0 : 1) } ?? 0 }
    private var line: Line { Self.lines[stage - 1] }
    var isEmpty: Bool { moves == 0 }
    var canUndo: Bool { !history.isEmpty }
    var stationCount: Int { line.stations }

    init() {}

    var isValid: Bool {
        guard (1...Self.stageCount).contains(stage), turns.count == Self.size,
              (0...Int(Int32.max)).contains(moves), history.count <= moves,
              history.count <= Self.historyLimit else { return false }
        for (i, value) in turns.enumerated() {
            guard value <= 3, value == 0 || (line.tiles[i].exists && line.tiles[i].station == 0) else { return false }
        }
        if let bells {
            guard bells.count == Self.size, bells.contains(where: { $0 != 0 }),
                  bells.allSatisfy({ $0 < 4 }) else { return false }
            let path = isSolved ? itinerary.map(\.id) : []
            for i in bells.indices where bells[i] != 0 {
                guard line.tiles[i].station > 0 || path.contains(i) else { return false }
            }
        }
        var restored = self
        while let edit = restored.history.last {
            let i = Int(edit) % Self.size
            guard Int(edit) < 2 * Self.size, line.tiles[i].exists else { return false }
            if Int(edit) < Self.size {
                guard line.tiles[i].station == 0 else { return false }
            } else if line.tiles[i].station == 0 {
                guard restored.isSolved, restored.itinerary.contains(where: { $0.id == i }) else { return false }
            }
            restored.undo()
        }
        return restored.moves != 0 || (restored.turns == line.initial && restored.bells == nil)
    }

    private static func center(_ cell: Int) -> SIMD2<Double> {
        SIMD2(Double(cell % columns), Double(cell / columns))
    }

    private static func direction(from cell: Int, to next: Int) -> Int {
        switch next - cell {
        case 1: return 0
        case columns: return 1
        case -1: return 2
        default: return 3
        }
    }

    private struct Camera {
        let aspect: Double
        let scale: Double
        let axes: simd_double2x2

        init(_ ratio: Double) {
            let a = ratio.isFinite ? min(4, max(0.25, ratio)) : 0.46
            aspect = a
            // Rotate the miniature, rather than stretching the pieces in landscape.
            let wide = a > 1.02
            let x = wide ? SIMD2(0.25,0.76) : SIMD2(0.96,-0.19)
            let y = wide ? SIMD2(-1.02,0.166) : SIMD2(0.25,0.79)
            let extent = abs(x) * 4.0 + abs(y) * 5.0
            scale = min(0.97 * a / extent.x, 0.56 / extent.y)
            axes = simd_double2x2(columns: (x,y))
        }

        func project(_ point: SIMD2<Double>) -> SIMD2<Double> {
            let q = axes * (point - SIMD2(1.5, 2.0))
            return SIMD2(0.5, 0.448) + q * scale / SIMD2(aspect,1)
        }

        func hit(_ x: Double, _ y: Double) -> Int? {
            guard x.isFinite, y.isFinite, (0...1).contains(x), (0...1).contains(y) else { return nil }
            let p = axes.inverse * (SIMD2((x-0.5)*aspect, y-0.448) / scale) + SIMD2(1.5,2)
            let q = SIMD2(p.x.rounded(), p.y.rounded())
            guard q.x >= 0, q.x < 4, q.y >= 0, q.y < 5, simd_distance(p,q) <= 0.55 else { return nil }
            return Int(q.y) * 4 + Int(q.x)
        }
    }

    /// A traveller enters with a compass heading, never by looking up the authored solution.
    private struct Visit {
        var id: Int
        var entry: Int
        var exit: Int
        var arrival: Double
        var departure: Double
        var incoming: Double
        var outgoing: Double
    }

    private var itinerary: [Visit] {
        let tiles = line.tiles
        var cell = line.path[0]
        var entry = (tiles[cell].orientation + 2) % 4
        var route = [Visit]()
        route.reserveCapacity(Self.size)
        var seen: UInt32 = 0
        var clock = 0.0
        var pace = Self.beat
        var station = 0
        var leg = 0
        while (seen & (1 << cell)) == 0 {
            let tile = tiles[cell]
            guard tile.exists, let exit = tile.mate(entry, turns: Int(turns[cell])) else { break }
            let pause = tile.station == 2 ? Self.stop : tile.station == 1 ? 0.24 : 0
            // Each station conducts the following section. The rocking metre
            // borrows time on alternate sleepers and gives it back on the next.
            let incoming = pace
            if tile.station != 0 {
                station = cell
                leg = 0
            }
            switch bells?[station] ?? 0 {
            case 1: pace = 0.45
            case 2: pace = leg.isMultiple(of: 2) ? 0.65 : 0.47
            case 3: pace = 0.69
            default: pace = Self.beat
            }
            leg += 1
            route.append(Visit(id: cell, entry: entry, exit: exit, arrival: clock, departure: clock + pause,
                               incoming: incoming, outgoing: pace))
            if tile.station == 3 { break }
            seen |= 1 << cell
            let next = Self.center(cell) + Self.compass[exit]
            guard next.x >= 0, next.x < 4, next.y >= 0, next.y < 5 else { break }
            cell = Int(next.x) + 4 * Int(next.y)
            entry = (exit + 2) % 4
            clock += pause + pace
        }
        return route
    }

    var connectedCount: Int { itinerary.filter { line.tiles[$0.id].station != 0 }.count }
    var isSolved: Bool { itinerary.last?.id == line.path.last && connectedCount == stationCount }

    func hint(aspect: Double) -> SIMD2<Double>? {
        guard !isSolved else { return nil }
        for id in line.path where Int(turns[id]) % (line.tiles[id].bend ? 4 : 2) != 0 {
            return Camera(aspect).project(Self.center(id))
        }
        return nil
    }

    private func note(for id: Int, at time: Double, camera: Camera) -> StarNote {
        let coord = camera.project(Self.center(id))
        let register = 4 - id / 4
        let pitch = register + ((id % 4 + stage) % 3) + 1
        let mode = Self.modes[(stage - 1) % Self.modes.count]
        let degree = line.tiles[id].station == 3 ? 5 : pitch
        let midi = [57,60,55,58,60,62,55,57][stage-1] + mode[degree % 5] + 12 * (degree / 5)
        let strength = line.tiles[id].station == 0 ? 0.50 : 0.75
        return StarNote(x: coord.x, y: coord.y, time: time, midi: midi, strength: strength, beginsStroke: true)
    }

    func soundingTile(x: Double, y: Double, aspect: Double) -> Int? {
        guard aspect.isFinite, aspect > 0, x.isFinite, y.isFinite, isSolved,
              let cell = Camera(aspect).hit(x,y),
              itinerary.contains(where: { $0.id == cell }) else { return nil }
        return cell
    }

    func phraseIndex(x: Double, y: Double, aspect: Double) -> Int {
        guard let cell = Camera(aspect).hit(x, y) else { return 0 }
        return itinerary.firstIndex { $0.id == cell } ?? line.path.firstIndex(of: cell) ?? cell
    }

    func controls(aspect: Double) -> [SIMD2<Double>] {
        let camera = Camera(aspect)
        return line.tiles.enumerated().compactMap { id, tile in
            tile.exists && tile.station == 0 ? camera.project(Self.center(id)) : nil
        }
    }

    /// Before departure only the stations can be tuned. Once the whole line
    /// connects, play it as a sequencer without disturbing the solved track.
    func playableControls(aspect: Double) -> [SIMD2<Double>] {
        let camera = Camera(aspect)
        if isSolved { return itinerary.map { camera.project(Self.center($0.id)) } }
        return line.tiles.indices.compactMap { line.tiles[$0].exists ? camera.project(Self.center($0)) : nil }
    }

    func bell(x: Double, y: Double, aspect: Double) -> Int? {
        guard let id = Camera(aspect).hit(x,y), line.tiles[id].station != 0
                || (isSolved && itinerary.contains(where: { $0.id == id })) else { return nil }
        return Int(bells?[id] ?? 0)
    }

    private func chime(_ voice: StarNote, interval: Int, delay: Double, strength: Double) -> StarNote {
        // Keep echoes below the phrase cursor threshold so an imported melody
        // advances exactly once per tile, even in the three-note figure.
        StarNote(x: voice.x, y: voice.y, time: voice.time + delay, midi: voice.midi + interval,
                 strength: strength, beginsStroke: true)
    }

    var notes: [StarNote] { notes(aspect: 9.0 / 19.5) }

    func notes(aspect: Double) -> [StarNote] {
        let camera = Camera(aspect)
        var events = [StarNote]()
        for visit in itinerary {
            let voice = note(for: visit.id, at: visit.arrival, camera: camera)
            events.append(voice)
            // A softer answer during the dwell. The last station resolves to
            // the tonic across two registers, while a short test run stays open.
            let station = line.tiles[visit.id].station
            let mode = bells?[visit.id] ?? 0
            let beat = visit.outgoing
            switch mode {
            case 1:
                events.append(chime(voice, interval: 12, delay: beat / 4, strength: 0.31))
            case 2:
                events.append(chime(voice, interval: -12, delay: beat * 0.6, strength: 0.38))
            case 3:
                events.append(chime(voice, interval: -12, delay: beat / 3, strength: 0.34))
                events.append(chime(voice, interval: 12, delay: 2 * beat / 3, strength: 0.23))
            default:
                if station > 0 {
                    events.append(chime(voice, interval: station == 3 ? -12 : 7, delay: 0.18, strength: 0.32))
                }
            }
        }
        return events
    }

    var duration: Double { (notes.last?.time ?? 0) + 2.1 }

    @discardableResult
    mutating func tap(x: Double, y: Double, aspect: Double) -> StarNote? {
        let camera = Camera(aspect)
        guard let cell = camera.hit(x,y), line.tiles[cell].exists else { return nil }
        let voice = note(for: cell, at: 0, camera: camera)
        let edit: Int
        let preview: StarNote
        if line.tiles[cell].station != 0 || isSolved {
            guard line.tiles[cell].station != 0 || itinerary.contains(where: { $0.id == cell }) else { return nil }
            edit = cell + Self.size
            switch tune(cell, by: 1) {
            case 1: preview = chime(voice, interval: 12, delay: 0, strength: 0.39)
            case 2: preview = chime(voice, interval: -12, delay: 0, strength: 0.39)
            case 3: preview = chime(voice, interval: 12, delay: 0, strength: 0.25)
            default: preview = voice
            }
        } else {
            edit = cell
            turns[cell] = (turns[cell] + 1) % 4
            preview = voice
        }
        if history.count == Self.historyLimit { history.removeFirst() }
        history.append(UInt8(edit))
        moves = min(moves + 1, Int(Int32.max))
        return preview
    }

    @discardableResult
    private mutating func tune(_ cell: Int, by step: UInt8) -> UInt8 {
        var bank = bells ?? Array(repeating: 0, count: Self.size)
        bank[cell] = (bank[cell] + step) % 4
        bells = bank.contains(where: { $0 != 0 }) ? bank : nil
        return bank[cell]
    }

    mutating func undo() {
        guard let id = history.popLast() else { return }
        if Int(id) < Self.size {
            turns[Int(id)] = (turns[Int(id)] + 3) % 4
        } else {
            tune(Int(id) - Self.size, by: 3)
        }
        moves -= 1
    }

    mutating func reset() {
        turns = line.initial
        bells = nil
        moves = 0
        history = []
    }

    mutating func advance() {
        stage = stage % Self.stageCount + 1
        reset()
    }

    /// Analytic quarter-circles meet each tangent without a heading discontinuity.
    private func locomotive(_ path: [Visit], at seconds: Double?) -> (SIMD2<Double>, SIMD2<Double>) {
        let time = max(0, seconds ?? 0)
        let index = path.lastIndex(where: { $0.arrival - $0.incoming * 0.5 <= time }) ?? 0
        let visit = path[index]
        let from = Self.compass[visit.entry], to = Self.compass[visit.exit]
        var t = time < visit.arrival ? (time - visit.arrival) / visit.incoming
                                     : max(0, time - visit.departure) / visit.outgoing
        let station = line.tiles[visit.id].station
        // Hermite tangents keep the carriage at cruising speed at the edge of
        // each turntable and bring it gently to rest in front of the platform.
        if t < 0 && station > 0 {
            let u = min(1, -2 * t)
            t = -0.5 * u * u * (2 - u)
        } else if t >= 0 && index == path.count - 1 {
            if station == 3 {
                t = 0
            } else if station > 0 {
                let u = min(1, t * 1.28)
                t = 0.115 * u * u * (3 - 2 * u)
            } else {
                let u = min(1, t / 0.23)
                t = 0.115 * u * (2 - u)
            }
        } else if t >= 0 && station > 0 {
            let u = min(1, 2 * t)
            t = 0.5 * u * u * (2 - u)
        }
        let s = max(0, min(1, t + 0.5))
        let origin = Self.center(visit.id)
        if !line.tiles[visit.id].bend {
            return (origin + to * (s - 0.5), to)
        }
        let angle = s * .pi * 0.5
        let x = sin(angle), y = cos(angle)
        let p = origin + 0.5 * (from * (1-x) + to * (1-y))
        return (p, to * x - from * y)
    }

    /// Four camera / train / signal vectors followed by one vector per junction,
    /// then the station count and the camera-space location of each station.
    /// Matched to PaperRail.h. The train and signal use track coordinates.
    func uniforms(time: Double, playhead: Double?, aspect: Double) -> [SIMD4<Float>] {
        let camera = Camera(aspect)
        let x = camera.axes.columns.0, y = camera.axes.columns.1
        let path = itinerary
        let train = locomotive(path, at: playhead)
        let last = path[path.count - 1]
        let signal = Self.center(last.id) + Self.compass[last.exit] * 0.456
        let solved = line.tiles[last.id].station == 3
            && path.filter { line.tiles[$0.id].station != 0 }.count == stationCount
        var board = [SIMD4<Float>]()
        board.reserveCapacity(Self.size + 11 + stationCount)
        board.append(SIMD4(Float(x.x),Float(x.y),Float(y.x),Float(y.y)))
        board.append(SIMD4(0.5,0.448,Float(camera.scale),Float(stage)))
        board.append(SIMD4(Float(train.0.x),Float(train.0.y),Float(train.1.x),Float(train.1.y)))
        board.append(SIMD4(Float(signal.x),Float(signal.y),solved ? 1 : 0,Float(playhead ?? -1)))
        for id in 0..<Self.size {
            let tile = line.tiles[id]
            let part = tile.exists ? (tile.bend ? 2 : 1) : 0
            let orientation = (tile.orientation + Int(turns[id])) % 4
            let connected = path.first(where: { $0.id == id })
            let stamp = connected.map { Float($0.arrival + 1) } ?? 0
            board.append(SIMD4(Float(part), Float(orientation), Float(tile.station), stamp))
        }
        // Give a struck bell a brief flare, but let the score as a whole set
        // the pigments of the sky. Playback never jumps between colour grades.
        var glaze = SIMD4<Float>.zero
        if let bells {
            for mode in bells where mode > 0 { glaze[Int(mode) - 1] += 1 }
            glaze /= Float(max(2, bellCount))
            if let playhead, let ring = path.last(where: { $0.arrival <= playhead && bells[$0.id] > 0 }) {
                glaze.w = Float(max(0, 1 - (playhead - ring.arrival) * 1.9))
            }
        }
        board.append(SIMD4(Float(stationCount),Float(last.arrival),0,Float(bellCount)))
        // Six stations fit exactly into twelve bits of the spare header lane.
        var stationBells = 0
        for id in line.path where line.tiles[id].station > 0 {
            stationBells |= Int(bells?[id] ?? 0) << (2 * (board.count - 25))
            let tile = line.tiles[id]
            let normal = simd_normalize(camera.axes * Self.compass[tile.orientation])
            let here = camera.axes * (Self.center(id) - SIMD2(1.5,2.0))
            var base: SIMD2<Double>
            if tile.bend {
                let other = camera.axes * Self.compass[(tile.orientation + 1) % 4]
                base = -simd_normalize(normal + other) * 0.32
                if base.y > 0.04 { base.y -= 0.08 }
            } else if abs(normal.x) > 0.55 {
                base = tile.station == 1 ? SIMD2(-0.254, -0.249) : SIMD2(-0.09, -0.239)
            } else {
                base = SIMD2(here.x > 0 ? -0.31 : 0.31, -0.01)
            }
            let location = here + base
            let arrived = path.first(where: { $0.id == id }).map { Float($0.arrival + 1) } ?? 0
            board.append(SIMD4(Float(location.x), Float(location.y), Float(tile.station), arrived))
        }
        board[24].z = Float(stationBells)
        for row in 0..<5 {
            let offset = row * Self.columns
            board.append(SIMD4(Float(bells?[offset] ?? 0), Float(bells?[offset+1] ?? 0),
                               Float(bells?[offset+2] ?? 0), Float(bells?[offset+3] ?? 0)))
        }
        board.append(glaze)
        return board
    }
}

extension StarRail {
    /// Invite the player to conduct a train immediately. The original page
    /// stays intact, including every unconnected junction and its undo stack.
    var connected: Self {
        var copy = self
        for _ in 0..<60 {
            guard let hint = copy.hint(aspect: 1) else { break }
            copy.tap(x: hint.x, y: hint.y, aspect: 1)
        }
        return copy
    }
}
