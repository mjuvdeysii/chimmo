import Foundation

/// One incoming thread per destination. A reply is always made from the
/// original four parts, so a circle of threads can never feed itself.
struct SuiteThread: Equatable, Codable, Sendable {
    let from: SuiteScene
    let to: SuiteScene
    var contrary = false

    static func valid(_ threads: [Self]?) -> Bool {
        guard let threads else { return true }
        return threads.count <= SuiteScene.allCases.count &&
            threads.allSatisfy { $0.from != $0.to } &&
            Set(threads.map(\.to)).count == threads.count
    }
}

extension SuiteMix {
    var threads: [SuiteThread] { correspondence ?? [] }

    /// First crossing sings in parallel, second reflects the contour.
    /// A third crossing lifts just that thread, including after restoration.
    mutating func cross(_ from: SuiteScene, to: SuiteScene) {
        guard from != to else { return }
        var next = threads
        if let i = next.firstIndex(where: { $0.to == to && $0.from == from }) {
            if next[i].contrary { next.remove(at: i) }
            else { next[i].contrary = true }
        } else {
            next.removeAll { $0.to == to }
            next.append(SuiteThread(from: from, to: to))
        }
        correspondence = next.isEmpty ? nil : next.sorted { $0.to.rawValue < $1.to.rawValue }
    }

    /// A lantern offers the foreground to a second part, then takes it back.
    /// Equal-power curves preserve the energy of independent instruments.
    mutating func passLight(from a: Int, to b: Int, phase: Double) {
        guard a != b, levels.indices.contains(a), levels.indices.contains(b),
              phase.isFinite, isValid else { return }
        let start = Int((phase - floor(phase)) * 32) % 32
        for part in [a,b] {
            let peak = max(0.72, levels[part])
            muted[part] = false
            curves[part] = (0..<32).map { step in
                let angle = Double((step + 32 - start) % 32) * .pi / 32
                let gain = part == a ? cos(angle) : sin(angle)
                return peak * sqrt(0.0289 + 0.9711 * gain * gain)
            }
        }
    }
}

/// The caller and its time are retained for the live drawing and mixer.
/// There is no reference to the recording device or a separate metronome.
struct SuiteCall: Equatable, Sendable {
    let route: SuiteThread
    let part: Int
    let note: StarNote
}

extension StarSuite {
    /// Select an attack in each half-measure. Leave the gaps in an unfinished
    /// path audible. The lake hears the strongest unmuted instrument in the room.
    func counterpoint(_ voices: [SuiteHit], chords: [[Int]], aspect: Double) -> [SuiteHit] {
        guard let threads = mix.correspondence, !threads.isEmpty else { return [] }
        let beat = duration / 16
        var result = [SuiteHit]()
        var occupied = [Set<Int>](repeating: [], count: 4)
        for voice in voices {
            occupied[voice.part].insert(Int((voice.note.time / beat * 4).rounded()))
        }
        var offGrid = [Set<Int>](repeating: [], count: 4)
        let centers = reef.centers
        var previous = [Int](repeating: 0, count: 4)
        for thread in threads {
            var calls = [SuiteHit?](repeating: nil, count: 8)
            var levels = [Double](repeating: 0, count: 8)
            for hit in voices where thread.from == .lake || thread.from.rawValue == hit.part {
                let slot = min(7, max(0, Int(hit.note.time / (beat * 2) + 1e-9)))
                guard let sounding = hit.voiced(mix), sounding.strength > levels[slot] else { continue }
                levels[slot] = sounding.strength
                calls[slot] = hit
            }
            guard let opening = calls.compactMap({ $0 }).first else { continue }
            for (i, entry) in calls.enumerated() {
                guard let hit = entry else { continue }
                let donor = hit.note
                let part = thread.to == .lake ? (hit.part + 1 + i % 3) % 4 : thread.to.rawValue
                let at = donor.time / beat
                let delay: Double
                switch thread.to {
                case .atlas: delay = 1.5
                case .rail: delay = 0.75
                case .reef: delay = thread.contrary ? 1.75 : 1.25
                case .house: delay = 1
                case .lake: delay = 0.5 + 0.25 * Double(i % 3)
                }
                // Aim for empty subdivisions first. A dense ostinato can still
                // make room halfway between two existing sixteenths.
                let start = Int(((at + delay) * 4).rounded())
                guard start < 64 else { continue }
                let slot = (start..<min(64,start + 3)).first { !occupied[part].contains($0) }
                var tick = Double(slot ?? start) * 0.25
                if slot == nil {
                    guard offGrid[part].insert(start).inserted else { continue }
                    tick += 0.125
                }
                if thread.to != .rail { tick += min(0.05, max(-0.05, at - (at * 4).rounded() / 4)) }
                if thread.to == .rail && mix.shapes[1] == 1 { tick += 0.0625 }
                guard tick < 16, tick > at else { continue }
                occupied[part].insert(slot ?? start)
                let bar = Int(tick / 4)
                let motion = (donor.midi - opening.note.midi) * (thread.contrary ? -1 : 1)
                let register = [74, 49, 66, 60][part]
                let aim = register + min(10, max(-10, motion))
                let low = register - 11, high = register + 12
                var pitch = register
                var cost = Int.max
                for key in chords[bar] {
                    for octave in -2...3 {
                        let candidate = key + octave * 12
                        guard (low...high).contains(candidate) else { continue }
                        let repeatCost = previous[part] == candidate && motion != 0 ? 3 : 0
                        let distance = 2 * abs(candidate - aim) + repeatCost
                        if distance < cost { pitch = candidate; cost = distance }
                    }
                }
                previous[part] = pitch
                let destination: SIMD2<Double>
                switch part {
                case 0 where !atlas.path.isEmpty:
                    let point = min(atlas.path.count - 1, Int(tick * Double(atlas.path.count) / 16))
                    destination = atlas.center(atlas.path[point], aspect: aspect)
                case 2 where !centers.isEmpty:
                    destination = centers[(i + bar) % centers.count]
                case 3:
                    destination = mix.position(.house, index: bar, aspect: aspect, phase: tick / 16)
                default:
                    // Follow the carriage or the empty room's line of light.
                    let closest = voices.lazy.filter { $0.part == part }.min {
                        abs($0.note.time - tick * beat) < abs($1.note.time - tick * beat)
                    }
                    let reflected = part == 1 ? 0.25 + 0.48 * (1 - donor.x) : 1 - donor.x
                    destination = SIMD2(closest?.note.x ?? reflected, closest?.note.y ?? 0.44)
                }
                let strength = (0.28 + 0.37 * donor.strength) * (thread.to == .lake ? 0.81 : 1)
                let note = StarNote(x: destination.x, y: destination.y, time: tick * beat, midi: pitch,
                                    strength: strength, beginsStroke: true)
                result.append(SuiteHit(part: part, note: note,
                                       call: SuiteCall(route: thread, part: hit.part, note: donor)))
            }
        }
        return result
    }
}
