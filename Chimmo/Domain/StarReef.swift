import Foundation

/// A flower is a small repeating instrument. Its position is both score and control.
struct StarReef: Codable, Equatable, Sendable {
    private static let divisions = [3, 4, 5, 6, 7, 8, 9, 12]
    private static let scale = [50, 53, 55, 57, 60, 62, 65, 67, 69, 72, 74, 77, 79]
    private static let response = [0, 1, 0, 2, 1, -1]
    private static let horizontal = 0.066...0.934
    private static let vertical = 0.176...0.698
    private static let capacity = 8
    private static let historyLimit = 24

    private struct Graft: Codable, Equatable, Sendable {
        let transpose: Int
        let onset: Double
        let strength: Double
        var isValid: Bool {
            (-43...46).contains(transpose) && (0...0.94).contains(onset) && (0...1).contains(strength)
        }
    }

    // One outgoing voice per singer. These indices belong to the snapshot, so
    // reopening a page or undoing a removal restores both ends of every duet.
    private struct Duet: Codable, Equatable, Sendable {
        var target: Int
        let inverted: Bool
    }

    private struct Flower: Codable, Equatable, Sendable {
        var x: Double
        var y: Double
        var phase: Int
        var graft: Graft?
        var duet: Duet?
        var position: SIMD2<Double> { SIMD2(x, y) }
        var beats: Int { divisions[min(7, max(0, Int(x * 8)))] }
        var pitch: Int { Int(((0.698 - y) * 22).rounded()) }
        var start: Double {
            let period = 12 / Double(beats)
            let offset = Double(phase) * 0.25 * period + (graft?.onset ?? 0)
            return offset.truncatingRemainder(dividingBy: period)
        }

        // A linked singer opens up its ostinato into a six-note phrase. A
        // transplanted melody keeps its opening pitch, even in a duet.
        func contour(_ step: Int) -> Int {
            if step == 0 { return 0 }
            return response[(step + phase) % response.count]
        }

        func note(_ step: Int, at time: Double, replying interval: Int? = nil) -> StarNote {
            // A lower, slower voice marks the ground. The high voices turn around their
            // chosen pitch, so nudging the phase changes both the rhythm and the answer.
            let turn = (step + phase) % 6
            let turnStep = beats <= 4 ? 0 : (turn == 3 ? 2 : (turn == 5 ? -1 : 0))
            let distance = interval ?? (duet == nil ? turnStep : contour(step))
            let index = min(scale.count - 1, max(0, pitch + distance))
            let weight = turn.isMultiple(of: 3) ? 0.66 : 0.46
            var played = scale[index] + (graft?.transpose ?? 0)
            if interval != nil || duet != nil {
                // Continue the pentatonic scale across the top and bottom of
                // the garden instead of flattening a high or low answer.
                let degree = pitch + distance
                if degree < 0 { played += scale[degree + 5] - 12 - scale[index] }
                if degree >= scale.count { played += scale[degree - 5] + 12 - scale[index] }
                while played > 96 { played -= 12 }
                while played < 36 { played += 12 }
            }
            played = max(36, min(96, played))
            let gain = graft.map { 0.62 + 0.68 * $0.strength } ?? 1
            let volume = weight * gain * (1.08 - 0.024 * Double(beats))
            return StarNote(x: x, y: y, time: time, midi: played,
                            strength: interval == nil ? volume : volume * 0.61, beginsStroke: interval == nil)
        }
    }

    private struct Drag: Equatable, Sendable {
        let index: Int
        let origin: SIMD2<Double>
        let before: [Flower]
        var moved = false
        var partner: Int?
    }

    private var flowers = [Flower]()
    private var history = [[Flower]]()
    private var drag: Drag?
    private(set) var removing = false

    // Retain a bounded undo stack across pages so a transplant can never erase
    // the user's previous arrangement just because they visited another world.
    private enum CodingKeys: String, CodingKey { case flowers, history }
    init() {}

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        flowers = try fields.decode([Flower].self, forKey: .flowers)
        let past = try fields.decodeIfPresent([[Flower]].self, forKey: .history) ?? []
        history = past.suffix(Self.historyLimit).filter(Self.valid)
    }

    static func == (a: Self, b: Self) -> Bool { a.flowers == b.flowers }

    // Visual equality ignores the undo stack and transient drags. Only a
    // printed copy is fully described by equality when caching a suite.
    var isPrintCopy: Bool { history.isEmpty && drag == nil && !removing }

    static var seed: StarReef {
        var reef = StarReef()
        reef.flowers = [
            Flower(x: 0.382, y: 0.393, phase: 0),
            Flower(x: 0.768, y: 0.323, phase: 1),
            Flower(x: 0.678, y: 0.593, phase: 2)
        ]
        return reef
    }

    static var prelude: StarReef {
        var reef = StarReef()
        reef.flowers = [
            Flower(x: 0.166, y: 0.332, phase: 2), Flower(x: 0.679, y: 0.273, phase: 3),
            Flower(x: 0.864, y: 0.384, phase: 1), Flower(x: 0.439, y: 0.391, phase: 0),
            Flower(x: 0.132, y: 0.548, phase: 0), Flower(x: 0.709, y: 0.531, phase: 2),
            Flower(x: 0.298, y: 0.642, phase: 1), Flower(x: 0.870, y: 0.669, phase: 3)
        ]
        return reef
    }

    let duration = 12.0
    var printCopy: Self {
        var copy = Self()
        copy.flowers = flowers
        return copy
    }

    var isEmpty: Bool { flowers.isEmpty }
    var isFull: Bool { count >= Self.capacity }
    var count: Int { flowers.count }
    var canUndo: Bool { !history.isEmpty || !isEmpty }
    var centers: [SIMD2<Double>] { flowers.map(\.position) }
    var beats: Int? { drag.map { flowers[$0.index].beats } }
    var phaseIndex: Int? { drag.map { flowers[$0.index].phase } }
    var isValid: Bool { Self.valid(flowers) }

    /// The next action if released now. Zero unthreads an existing pair.
    var duetPreview: Int? {
        guard let drag, let target = drag.partner else { return nil }
        guard let duet = drag.before[drag.index].duet, duet.target == target else { return 1 }
        return duet.inverted ? 0 : 2
    }

    private static func valid(_ garden: [Flower]) -> Bool {
        guard garden.count <= capacity else { return false }
        for (i, flower) in garden.enumerated() {
            if let duet = flower.duet, !garden.indices.contains(duet.target) || duet.target == i { return false }
            guard horizontal.contains(flower.x), vertical.contains(flower.y),
                  (0...3).contains(flower.phase), flower.graft?.isValid != false,
                  !garden[..<i].contains(where: { $0.position == flower.position }) else { return false }
        }
        return true
    }

    // Use a fixed origin. Changing one phase must leave every other entrance in place.
    var notes: [StarNote] {
        guard isValid else { return [] }
        var events = [StarNote]()
        for flower in flowers {
            let interval = duration / Double(flower.beats)
            for k in 0..<flower.beats {
                let time = flower.start + Double(k) * interval
                events.append(flower.note(k, at: time))
                // Only originals send a reply. A cycle of eight linked singers
                // cannot recursively multiply notes or extend the twelve seconds.
                let answer = time + interval * 0.5
                if let duet = flower.duet, answer < duration - 1e-9 {
                    let degree = flower.contour(k) * (duet.inverted ? -1 : 1)
                    events.append(flowers[duet.target].note(k, at: answer, replying: degree))
                }
            }
        }
        return events.sorted { $0.time < $1.time }
    }

    private static func metric(_ aspect: Double) -> SIMD2<Double> {
        let ratio = aspect.isFinite ? max(0.25, min(4, aspect)) : 1
        return SIMD2(max(1, ratio), max(1, 1 / ratio))
    }

    private static func constrained(_ p: SIMD2<Double>) -> SIMD2<Double> {
        SIMD2(min(horizontal.upperBound, max(horizontal.lowerBound, p.x)),
              min(vertical.upperBound, max(vertical.lowerBound, p.y)))
    }

    private func closest(_ p: SIMD2<Double>, metric: SIMD2<Double>, ignoring index: Int? = nil) -> (Int, Double)? {
        var choice: (Int, Double)?
        for (i, flower) in flowers.enumerated() where i != index {
            let d = (flower.position - p) * metric
            let distance = hypot(d.x, d.y)
            if distance < (choice?.1 ?? .infinity) { choice = (i, distance) }
        }
        return choice
    }

    @discardableResult
    mutating func begin(x: Double, y: Double, aspect: Double) -> StarNote? {
        guard x.isFinite, y.isFinite, isValid else { return nil }
        end()
        let point = SIMD2(x, y)
        let position = Self.constrained(point)
        let before = flowers
        let index: Int
        if let (i, r) = closest(position, metric: Self.metric(aspect)), r < 0.113 {
            index = i
        } else {
            guard !isFull else { return nil }
            index = count
            flowers.append(Flower(x: position.x, y: position.y, phase: (index * 3) % 4))
        }
        drag = Drag(index: index, origin: point, before: before)
        return flowers[index].note(0, at: 0)
    }

    @discardableResult
    mutating func move(x: Double, y: Double, aspect: Double) -> StarNote? {
        guard var edit = drag, x.isFinite, y.isFinite else { return nil }
        let metric = Self.metric(aspect)
        let delta = (SIMD2(x, y) - edit.origin) * metric
        guard edit.moved || hypot(delta.x, delta.y) > 0.018 else { return nil }
        edit.moved = true
        removing = x < 0.025 || x > 0.975
        let i = edit.index
        let old = flowers[i]
        let position = Self.constrained(SIMD2(x, y))
        let prior = edit.partner
        edit.partner = nil
        if let (j, r) = closest(position, metric: metric, ignoring: i), r < 0.113 {
            let pointer = (flowers[j].position - SIMD2(x, y)) * metric
            let radius = prior == j ? 0.111 : 0.084
            if !removing, i < edit.before.count, hypot(pointer.x, pointer.y) < radius {
                // Returning the caller to its original position makes the two
                // endpoints audible and visible before the user lets go.
                edit.partner = j
                flowers[i] = edit.before[i]
                drag = edit
                guard prior != j else { return nil }
                return flowers[j].note(0, at: 0)
            }
            drag = edit
            return nil
        }
        drag = edit
        flowers[i].x = position.x
        flowers[i].y = position.y
        guard !removing, prior != nil || old.pitch != flowers[i].pitch || old.beats != flowers[i].beats else { return nil }
        return flowers[i].note(0, at: 0)
    }

    mutating func end() {
        guard let edit = drag else { return }
        if removing {
            remove(at: edit.index)
        } else if let target = edit.partner, let action = duetPreview {
            flowers[edit.index].duet = action == 0 ? nil : Duet(target: target, inverted: action == 2)
        } else if !edit.moved && flowers.count == edit.before.count {
            flowers[edit.index].phase = (flowers[edit.index].phase + 1) % 4
        }
        if flowers != edit.before { remember(edit.before) }
        drag = nil
        removing = false
    }

    private mutating func remove(at index: Int) {
        flowers.remove(at: index)
        for i in flowers.indices {
            guard var duet = flowers[i].duet, duet.target >= index else { continue }
            if duet.target == index {
                flowers[i].duet = nil
            } else {
                duet.target -= 1
                flowers[i].duet = duet
            }
        }
    }

    private mutating func remember(_ snapshot: [Flower]) {
        if history.count >= Self.historyLimit { history.removeFirst() }
        history.append(snapshot)
    }

    mutating func undo() {
        end()
        if let previous = history.popLast() { flowers = previous }
        else if !flowers.isEmpty { remove(at: flowers.count - 1) }
    }

    mutating func reset() {
        end()
        if !isEmpty { remember(flowers) }
        flowers.removeAll()
    }

    /// Keep the strongest voice at a shared onset. Repeatedly split at the most
    /// pronounced melodic bend so a long journey keeps its peaks and endpoints.
    private static func contour(_ events: [StarNote]) -> [StarNote] {
        var line = [StarNote]()
        let valid = events.filter {
            (0...120).contains($0.time) && (36...96).contains($0.midi) && (0...1).contains($0.strength)
        }
        for note in valid.sorted(by: { $0.time < $1.time }) {
            if let previous = line.last, previous.time == note.time {
                if note.strength > previous.strength { line[line.count - 1] = note }
            } else {
                line.append(note)
            }
        }
        guard line.count > capacity else { return line }
        var keys = [0, line.count - 1]
        while keys.count < capacity {
            var best = -1.0
            var split = 0
            for (lo, hi) in zip(keys, keys.dropFirst()) where hi > lo + 1 {
                for k in (lo + 1)..<hi {
                    let fraction = Double(k - lo) / Double(hi - lo)
                    let trend = Double(line[lo].midi) + Double(line[hi].midi - line[lo].midi) * fraction
                    let bend = abs(Double(line[k].midi) - trend)
                    let space = Double(min(k - lo, hi - k))
                    let rank = bend + 1.5 * space + line[k].strength
                    if rank > best { split = k; best = rank }
                }
            }
            keys.append(split)
            keys.sort()
        }
        return keys.map { line[$0] }
    }

    /// A condensed opening recalls the original phrase in order before the
    /// individual cycles part ways. The transplanted intervals remain editable.
    mutating func transplant(_ events: [StarNote]) {
        let line = Self.contour(events)
        guard let first = line.first, let last = line.last else { return }
        end()
        let before = flowers
        let span = max(0.01, last.time - first.time)
        let high = line.map(\.midi).max() ?? first.midi
        let low = line.map(\.midi).min() ?? first.midi
        // Staggered sites give the canopies room in portrait and landscape.
        var sites = (0..<20).map { i -> SIMD2<Double> in
            let row = i / 5, col = i % 5
            let x = 0.104 + 0.192 * Double(col) + 0.026 * Double(row % 2)
            let y = 0.242 + 0.129 * Double(row) + 0.024 * Double(col % 2)
            return SIMD2(x, y)
        }
        flowers.removeAll()
        for (i, note) in line.enumerated() {
            let position = (note.time - first.time) / span
            let interval = i + 1 < line.count ? line[i + 1].time - note.time : span / Double(line.count)
            let pace = 1 / (1 + interval * 1.4)
            let rise = high == low ? 0.5 : Double(note.midi - low) / Double(high - low)
            let target = SIMD2(0.092 + 0.816 * (0.46 * position + 0.54 * pace), 0.634 - 0.393 * rise)
            func cost(_ p: SIMD2<Double>) -> Double {
                let offset = target - p
                return offset.x * offset.x + 1.64 * offset.y * offset.y
            }
            let index = sites.indices.min { cost(sites[$0]) < cost(sites[$1]) } ?? 0
            let spot = 0.93 * sites.remove(at: index) + 0.07 * target
            var bloom = Flower(x: spot.x, y: spot.y, phase: 0)
            bloom.graft = Graft(transpose: note.midi - Self.scale[bloom.pitch],
                                onset: 0.94 * position, strength: note.strength)
            flowers.append(bloom)
        }
        if before != flowers { remember(before) }
    }

    /// Pack the clock for each plant once. The GPU need not search through note events.
    func uniforms(time: Double, playhead: Double?, aspect: Double) -> [SIMD4<Float>] {
        guard isValid else { return [.zero] }
        let metric = Self.metric(aspect)
        let clock = playhead.flatMap { $0.isFinite && $0 >= 0 ? $0.truncatingRemainder(dividingBy: duration) : nil }
        var buffer = [SIMD4<Float>]()
        buffer.reserveCapacity(1 + 3 * count)
        buffer.append(SIMD4(Float(count), Float(drag?.index ?? -1), removing ? 1 : 0, clock == nil ? 0 : 1))
        for (i, flower) in flowers.enumerated() {
            let near = closest(flower.position, metric: metric, ignoring: i)
            let margin = min(flower.x, 1 - flower.x) * metric.x
            let radius = min(0.17 - Double(flower.beats) * 0.0055, margin * 0.89,
                             max(0.054, (near?.1 ?? 1) * 0.47))
            let start = flower.start
            let step = duration / Double(flower.beats)
            let elapsed = (clock ?? 0) - start
            let tick = max(0, elapsed + 1e-9) / step
            let age = max(0, elapsed) - floor(tick) * step
            let pulse = clock != nil && elapsed >= 0 ? exp(-max(0, age) * 4.3) : 0
            let candidate = drag?.index == i ? drag?.partner : nil
            let target = candidate ?? flower.duet?.target ?? near?.0 ?? i
            let link = flowers[target].position
            var mode = clock != nil && elapsed >= 0 ? 1 : 0
            var progress = age
            if flower.duet != nil || candidate != nil {
                // One unit is the half beat it takes a pearl to cross the water.
                progress = clock != nil && elapsed >= 0 ? 2 * max(0, age) / step : -1
                if candidate != nil, let action = duetPreview {
                    mode = action == 0 ? 6 : 3 + action
                } else {
                    mode = flower.duet?.inverted == true ? 3 : 2
                }
            }
            buffer.append(SIMD4(Float(flower.x), Float(flower.y), Float(radius), Float(flower.beats)))
            let colour = Double(flower.pitch) + (flower.graft.map { ($0.strength - 0.56) * 6 } ?? 0)
            buffer.append(SIMD4(Float(flower.phase), Float(tick), Float(pulse), Float(colour)))
            buffer.append(SIMD4(Float(link.x), Float(link.y), Float(progress), Float(mode)))
        }
        // Receiving a pearl strikes the listener as well. Keep its own pulse
        // independent of the number of incoming duets, including reciprocal pairs.
        if let clock {
            for flower in flowers {
                guard let duet = flower.duet else { continue }
                let period = duration / Double(flower.beats)
                let elapsed = clock - flower.start - 0.5 * period
                guard elapsed >= -1e-9 else { continue }
                // Do not cut the receiver's afterglow when a new pearl leaves.
                let age = max(0, elapsed - floor((elapsed + 1e-9) / period) * period)
                let receiver = 2 + 3 * duet.target
                buffer[receiver].z = max(buffer[receiver].z, Float(exp(-age * 4.3)))
            }
        }
        return buffer
    }
}
