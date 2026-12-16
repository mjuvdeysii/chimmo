import Foundation

/// The open page lives in StarSuite, exactly as in the original single-page
/// file. Neighbours are flat snapshots. A decoded page cannot contain a book.
struct SuiteSection: Equatable, Codable, Sendable {
    let source: StarCut
    let atlas: StarAtlas
    let rail: StarRail
    let reef: StarReef
    let mix: SuiteMix
    let voicing: SuiteVoicing?

    init(_ s: StarSuite) {
        source = s.source
        atlas = s.atlas
        rail = s.rail
        reef = s.reef
        mix = s.mix
        voicing = s.voicing
    }

    var isValid: Bool { source.isValid && mix.isValid && atlas.isValid && rail.isValid && reef.isValid }
}

struct SuiteForm: Equatable, Codable, Sendable {
    let before: [SuiteSection]
    let after: [SuiteSection]

    func isValid(for track: String?) -> Bool {
        guard before.count + after.count < StarSuite.sectionLimit else { return false }
        return [before, after].allSatisfy { pages in
            pages.allSatisfy { $0.source.track == track && $0.isValid }
        }
    }
}

enum SuiteVoicing: Int, Codable, Sendable, CaseIterable {
    case answer, canon, nocturne, reprise
}

extension StarSuite {
    static let sectionLimit = 8
    static let byteLimit = 196_608
    var sectionIndex: Int { form?.before.count ?? 0 }
    var sectionCount: Int { sectionIndex + 1 + (form?.after.count ?? 0) }

    var pages: [SuiteSection] {
        (form?.before ?? []) + [SuiteSection(self)] + (form?.after ?? [])
    }

    var sections: [Self] { pages.map(Self.init(section:)) }
    var fullDuration: Double { pages.reduce(0) { $0 + $1.mix.duration } }

    private func opening(_ index: Int, in pages: [SuiteSection]) -> Self {
        guard pages.indices.contains(index), pages.count <= Self.sectionLimit else { return self }
        var suite = Self(section: pages[index])
        if pages.count > 1 {
            suite.form = SuiteForm(before: Array(pages.prefix(index)), after: Array(pages.dropFirst(index + 1)))
        }
        return suite
    }

    func selecting(_ index: Int) -> Self {
        index == sectionIndex ? self : opening(index, in: pages)
    }

    func appending(_ next: Self) -> Self {
        guard source.track == next.source.track, sectionCount < Self.sectionLimit,
              next.isValid else { return self }
        return opening(sectionCount, in: pages + [SuiteSection(next)])
    }

    func moving(by delta: Int) -> Self {
        var list = pages
        guard (-sectionIndex..<(sectionCount - sectionIndex)).contains(delta) else { return self }
        list.insert(list.remove(at: sectionIndex), at: sectionIndex + delta)
        return opening(sectionIndex + delta, in: list)
    }

    func removingSection() -> Self {
        var list = pages
        list.remove(at: sectionIndex)
        return opening(min(sectionIndex, list.count - 1), in: list)
    }

    /// Follow the written piece when possible. At its end, or for an original
    /// gesture, answer with the tail of the hand's own phrase.
    var followingCut: StarCut {
        if let key = source.track, let doc = SpecimenLibrary.specimen(forKey: key) {
            let cursor = source.offset + (source.score.notes.last?.time ?? 0) + 1.7
            if let line = StarPhrase(document: doc, at: cursor), line.start > source.offset + 0.1 {
                let cut = StarCut(score: line.score, track: key, sketch: nil, offset: line.start)
                if cut.isValid { return cut }
            }
        }
        return source.reflection
    }

    func arranging(_ style: SuiteVoicing?) -> Self {
        var copy = self
        copy.voicing = style
        return copy
    }

    /// Retain a literal first statement and every drawn automation curve.
    /// The other pages become independent the instant the piece is made.
    func song() -> Self {
        guard sectionCount == 1, isValid else { return self }
        var second = arranging(.answer)
        second.source = followingCut
        second.mix.chords = [2, 1, 0, 3]
        second.mix.shapes[1] = 1
        second.mix.bloom = [0.35, 0.52, 0.65, 0.27]
        var third = arranging(.canon)
        third.mix.chords = [0, 1, 2, 3]
        third.mix.bloom = [0.43, 0.63, 0.84, 0.91]
        third.mix.tempo = min(120, mix.tempo + 4)
        var fourth = arranging(.nocturne)
        fourth.source = second.followingCut
        fourth.mix.chords = [2, 0, 1, 3]
        fourth.mix.bloom = [0.24, 0.08, 0.24, 0.42]
        fourth.mix.tempo = max(56, mix.tempo - 8)
        var last = arranging(.reprise)
        last.mix.chords = [0, 1, 3, 0]
        last.mix.bloom = [0.78, 0.82, 0.50, 0.12]
        return opening(0, in: [self, second, third, fourth, last].map(SuiteSection.init))
    }

    /// Transform before the shared faders. A melodic echo belongs to the glass
    /// voice, so its mute button, light and export all describe the same sound.
    func voice(_ hits: [SuiteHit], as style: SuiteVoicing, chords: [[Int]]) -> [SuiteHit] {
        let beat = duration / 16
        var result = [SuiteHit]()
        func add(_ hit: SuiteHit, gain: Double, at time: Double? = nil, midi: Int? = nil, part: Int? = nil) {
            let n = hit.note
            let onset = time ?? n.time
            guard onset < duration, gain > 0 else { return }
            let note = StarNote(x: part == 2 ? 1 - n.x : n.x, y: n.y, time: onset,
                                midi: midi ?? n.midi, strength: min(1, gain * n.strength), beginsStroke: true)
            result.append(SuiteHit(part: part ?? hit.part, note: note))
        }
        var lastEcho = -1.0
        for h in hits {
            let t = h.note.time / beat
            let bar = min(3, Int(t / 4))
            let p = h.part
            switch style {
            case .answer:
                // Leave the downbeats to the train. The two high voices trade measures.
                let foreground = bar.isMultiple(of: 2) ? 0 : 2
                add(h, gain: p == foreground ? 1.06 : p == 1 ? 1.15 : p == 3 ? 0.75 : 0.28)
            case .canon:
                add(h, gain: (p == 2 ? 0.42 : 0.74) + 0.23 * t / 16)
                guard p == 0, t - lastEcho >= 0.48, t < 13.4 else { continue }
                lastEcho = t
                let target = h.note.midi + (h.note.midi > 73 ? -5 : 7)
                let notes = chords[Int((t + 2) / 4)].flatMap { [$0, $0 + 12, $0 + 24] }
                let answer = notes.filter { $0 <= 88 }.min { abs($0 - target) < abs($1 - target) }
                add(h, gain: 0.78, at: (t + 2) * beat, midi: answer, part: 2)
            case .nocturne:
                // Half-time fragments, suspended over low single notes.
                if p == 0 {
                    if t < 7.5 { add(h, gain: 0.55, at: (0.5 + t * 2) * beat) }
                } else if p == 1 {
                    if t >= 12 { add(h, gain: 0.45) }
                } else { add(h, gain: p == 3 ? 0.95 : 0.60) }
            case .reprise:
                if t < 12 {
                    add(h, gain: 1 - t * 0.024)
                } else if p == 3 {
                    add(h, gain: 0.57)
                }
            }
        }
        if style == .reprise, let lead = hits.first(where: { $0.part == 0 }) {
            let final = chords[3][0]
            add(lead, gain: 0.84, at: 12 * beat, midi: final + 12)
            add(lead, gain: 0.47, at: 12.5 * beat, midi: final + 19, part: 2)
            add(lead, gain: 0.42, at: 13 * beat, midi: final + 24)
        }
        return result
    }
}

/// A continuous roll crosses page boundaries. Prepare once when the audience
/// enters, then keep the render callback independent of harmony generation.
struct StarRecital: Sendable {
    private let starts: [Double]
    private let notes: [SIMD4<Float>]
    private let scenes: [SuiteScene]
    let origin: Int
    let resume: Double

    init(_ suite: StarSuite, aspect: Double, resume: Double) {
        origin = suite.sectionIndex
        self.resume = resume
        var offsets = [Double]()
        var roll = [SIMD4<Float>]()
        var cameras = [SuiteScene]()
        var start = 0.0
        for (index, page) in suite.sections.enumerated() {
            offsets.append(start)
            let screen: SuiteScene = switch page.voicing {
            case .answer: .rail
            case .canon: .reef
            case .nocturne: .house
            case .reprise: .lake
            case nil: SuiteScene.allCases[index % 5]
            }
            cameras.append(screen)
            for hit in page.arrangement(aspect: aspect) {
                guard let n = hit.voiced(page.mix) else { continue }
                let pitch = max(0, min(1, Float(n.midi - 42) / 44))
                roll.append(SIMD4(Float(start + n.time), pitch, Float(n.strength), Float(hit.part)))
            }
            start += page.duration
        }
        starts = offsets
        scenes = cameras
        notes = roll
    }

    func camera(section: Int, phase: Double) -> SuiteScene {
        if scenes.count == 1 { return phase < 0.5 ? .atlas : .lake }
        if scenes.count < 5 {
            let beat = section * 4 + min(3, max(0, Int(phase * 4)))
            return SuiteScene.allCases[beat * 5 / (scenes.count * 4)]
        }
        return scenes[section]
    }

    func flight(section: Int, time: Double) -> [SIMD4<Float>] {
        let now = Float(starts[section] + time)
        var lo = 0, hi = notes.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if notes[mid].x < now - 4 { lo = mid + 1 } else { hi = mid }
        }
        var result = [SIMD4<Float>]()
        result.reserveCapacity(48)
        for var n in notes.dropFirst(lo) {
            if n.x > now + 2 { break }
            n.x = now - n.x
            result.append(n)
        }
        if result.count > 120 {
            // In a very dense passage keep attacks closest to the playhead.
            let divide = result.firstIndex { $0.x < 0 } ?? result.count
            result = Array(result.dropFirst(min(result.count - 120, max(0, divide - 80))).prefix(120))
        }
        // Draw the lead over the softer voices.
        _ = result.partition { $0.w == 0 }
        return result
    }
}
