import Foundation

/// Five views of the same four-bar score. The first three keep the old sketchbook
/// identifiers, including the ones used by imprints made before the ensemble.
enum SuiteScene: Int, CaseIterable, Codable, Sendable {
    case atlas, rail, reef, house, lake

    var movement: StarMovement? { StarMovement(rawValue: rawValue) }
    var isInstrument: Bool { self == .house || self == .lake }
    static func part(_ world: StarMovement) -> Self { Self(rawValue: world.rawValue) ?? .atlas }
}

struct SuiteMix: Equatable, Codable, Sendable {
    var chords = [0, 2, 1, 3]
    var bloom = [0.64, 0.43, 0.86, 0.50]
    var levels = [0.91, 0.59, 0.72, 0.48]
    var muted = [false, false, false, false]
    var shapes = [0, 0, 0]
    // One circular fader lane per instrument. A knot at each eighth note is
    // enough to retain a swell, without storing a stream of touch locations.
    var curves = Array(repeating: [Double](), count: 4)
    var correspondence: [SuiteThread]?
    var tempo = 80
    var duration: Double { 960 / Double(tempo) }

    var isValid: Bool {
        func unit(_ a: [Double]) -> Bool { a.allSatisfy { (0...1).contains($0) } }
        return chords.count == 4 && chords.allSatisfy { (0...3).contains($0) }
            && bloom.count == 4 && unit(bloom) && levels.count == 4 && unit(levels)
            && muted.count == 4 && shapes.count == 3 && shapes.allSatisfy { (0...2).contains($0) }
            && curves.count == 4 && curves.allSatisfy { $0.isEmpty || ($0.count == 32 && unit($0)) }
            && (56...120).contains(tempo) && SuiteThread.valid(correspondence)
    }

    func volume(_ part: Int, phase: Double) -> Double {
        if muted[part] { return 0 }
        let curve = curves[part]
        guard !curve.isEmpty, phase.isFinite else { return levels[part] }
        let tick = (phase - floor(phase)) * 32
        let i = Int(tick) % 32
        return curve[i] + (tick - floor(tick)) * (curve[(i + 1) % 32] - curve[i])
    }

    mutating func draw(_ part: Int, level: Double, at beat: Int, after previous: Int?) {
        guard levels.indices.contains(part), level.isFinite, (0...31).contains(beat) else { return }
        muted[part] = false
        if curves[part].isEmpty { curves[part] = Array(repeating: levels[part], count: 32) }
        let target = min(1, max(0, level))
        if let previous, previous != beat, (0...31).contains(previous) {
            let span = (beat + 32 - previous) % 32
            let start = curves[part][previous]
            for i in 1..<span {
                curves[part][(previous + i) % 32] = start + (target - start) * Double(i) / Double(span)
            }
        }
        curves[part][beat] = target
    }

    func position(_ scene: SuiteScene, index: Int, aspect: Double, phase: Double) -> SIMD2<Double> {
        let wide = aspect >= 1.10
        if scene == .house {
            let positions: [SIMD2<Double>] = wide
                ? [SIMD2(0.18,0.47), SIMD2(0.39,0.35), SIMD2(0.61,0.59), SIMD2(0.82,0.45)]
                : [SIMD2(0.24,0.36), SIMD2(0.72,0.30), SIMD2(0.33,0.62), SIMD2(0.76,0.555)]
            return positions[index]
        }
        let level = volume(index, phase: phase)
        return wide ? SIMD2(0.22 + 0.56 * Double(index) / 3, 0.65 - 0.33 * level)
                    : SIMD2(0.15 + 0.70 * Double(index) / 3, 0.655 - 0.335 * level)
    }

    func hit(_ scene: SuiteScene, point: SIMD2<Double>, aspect: Double, phase: Double) -> Int? {
        guard scene.isInstrument, aspect > 0 else { return nil }
        var best: Int?
        var radius = scene == .lake ? 0.125 : 0.209
        for i in 0..<4 {
            let d = point - position(scene, index: i, aspect: aspect, phase: phase)
            let r = hypot(d.x * max(1,aspect), d.y * max(1,1/aspect))
            if r < radius { best = i; radius = r }
        }
        return best
    }

    func uniforms(_ scene: SuiteScene, aspect: Double, head: Double?, focus: Int?,
                  pulse: SIMD4<Float>, paused: Double = 0) -> [SIMD4<Float>] {
        let phase = max(0, head.map { $0 / duration } ?? paused).truncatingRemainder(dividingBy: 1)
        var result = [SIMD4<Float>(Float(phase), head == nil ? 0 : 1, Float(focus ?? -1), pulse.max())]
        for i in 0..<4 {
            let p = position(scene, index: i, aspect: aspect, phase: phase)
            let z = scene == .house ? Double(chords[i]) : volume(i, phase: phase)
            result.append(SIMD4(Float(p.x), Float(p.y), Float(z), scene == .house ? Float(bloom[i]) : pulse[i]))
        }
        return result
    }
}

struct SuiteHit: Sendable, Equatable {
    let part: Int
    let note: StarNote
    var call: SuiteCall?
    var tone: StarTone { [.chime, .wood, .glass, .porcelain][part] }

    func voiced(_ mix: SuiteMix) -> StarNote? {
        var vol = mix.volume(part, phase: note.time / mix.duration)
        if let call {
            let level = mix.volume(call.part, phase: call.note.time / mix.duration)
            guard level > 0.01 else { return nil }
            vol *= sqrt(level)
        }
        guard vol > 0.01 else { return nil }
        return StarNote(x: note.x, y: note.y, time: note.time, midi: note.midi,
                        strength: vol * note.strength, beginsStroke: note.beginsStroke)
    }
}

/// A working copy of the three scores, the source melody and the conductor's
/// gestures. It never mutates an original take or requires finishing a puzzle.
struct StarSuite: Codable, Equatable, Sendable {
    var source: StarCut
    var atlas: StarAtlas
    var rail: StarRail
    var reef: StarReef
    var mix = SuiteMix()
    var voicing: SuiteVoicing?
    var form: SuiteForm?

    init(section: SuiteSection) {
        source = section.source
        atlas = section.atlas
        rail = section.rail
        reef = section.reef
        mix = section.mix
        voicing = section.voicing
    }

    init(source: StarCut, atlas: StarAtlas, rail: StarRail, reef: StarReef) {
        self.source = source
        self.atlas = atlas.isEmpty ? atlas.demonstration : atlas
        self.rail = rail.isEmpty ? rail.connected : rail
        self.reef = reef.printCopy
    }

    var isValid: Bool {
        SuiteSection(self).isValid && (form?.isValid(for: source.track) ?? true)
    }
    var duration: Double { mix.duration }
    var phrase: StarPhrase? {
        let notes = source.score.notes
        guard let first = notes.first else { return nil }
        if mix.shapes[0] == 1 { return source.reflection.phrase }
        if mix.shapes[0] == 2 {
            return StarPhrase(notes: notes.map {
                var pitch = 2 * first.midi - $0.midi
                while pitch < 43 { pitch += 12 }
                while pitch > 88 { pitch -= 12 }
                return StarNote(x: $0.x, y: $0.y, time: $0.time, midi: pitch,
                                strength: $0.strength, beginsStroke: $0.beginsStroke)
            })
        }
        return source.phrase
    }

    var home: (root: Int, minor: Bool) {
        if let key = source.track, let work = SpecimenLibrary.specimen(forKey: key) {
            return (48 + ((work.rootMIDI % 12) + 12) % 12, work.scaleMode.isMinorFlavored)
        }
        let first = source.score.notes.first?.midi ?? 60
        return (48 + first % 12, source.score.notes.contains { ($0.midi - first + 72) % 12 == 3 })
    }

    private func harmony(_ bar: Int, key: (root: Int, minor: Bool)) -> [Int] {
        // I, IV, relative minor and a suspended dominant. Keep common tones
        // near each other by spreading the third above the bass and fifth.
        let offsets = key.minor
            ? [[0,7,15,22], [5,12,20,24], [3,10,19,24], [7,14,19,24]]
            : [[0,7,16,23], [5,12,21,24], [-3,4,12,19], [7,14,19,24]]
        return offsets[mix.chords[bar]].map { key.root + $0 }
    }

    func previewChord(_ bar: Int) -> [StarNote] {
        let keys = harmony(bar, key: home)
        return keys.enumerated().map { i, key in
            StarNote(x: 0.28 + 0.14 * Double(i), y: 0.4, time: Double(i) * 0.064,
                     midi: key, strength: 0.54 - Double(i) * 0.06, beginsStroke: true)
        }
    }

    /// Every instrument reads one common clock. Quantize only the accompaniment.
    /// The rising and falling turns of the lead keep their relative timing.
    func arrangement(aspect: Double) -> [SuiteHit] {
        guard let phrase else { return [] }
        let key = home
        let palette = (0..<4).map { harmony($0, key: key) }
        var hits = [SuiteHit]()
        let beat = duration / 16
        func add(_ part: Int, _ t: Double, _ pitch: Int, _ gain: Double, _ x: Double, _ y: Double) {
            guard (0..<16).contains(t) else { return }
            let n = StarNote(x: min(1,max(0,x)), y: min(1,max(0,y)), time: t * beat,
                             midi: min(96,max(36,pitch)), strength: min(1,max(0,gain)), beginsStroke: true)
            hits.append(SuiteHit(part: part, note: n))
        }
        func nearest(_ pitch: Int, _ bar: Int) -> Int {
            let target = max(50, min(82, pitch))
            return palette[bar].map { $0 + 12 * Int((Double(target - $0) / 12).rounded()) }
                .min { abs($0 - target) < abs($1 - target) } ?? target
        }
        for bar in 0..<4 {
            let openness = mix.bloom[bar]
            let order = openness > 0.70 ? [0,1,2,3,2,1] : openness > 0.34 ? [0,1,2,1] : [0,1]
            let offsets = [0.0, 0.51, 1.5, 2.0, 2.75, 3.5]
            for (i, voice) in order.enumerated() {
                let tick = Double(bar * 4) + (order.count == 2 ? Double(i * 2) : offsets[i])
                let pitch = palette[bar][voice] - (voice == 0 ? 12 : 0)
                add(3, tick, pitch, (i == 0 ? 0.74 : 0.45) + openness * 0.14, 0.34 + 0.10 * Double(voice), 0.58)
            }
        }
        // Let the drawing choose how the melody is phrased. Even a long
        // excerpt finishes before the turn of the loop on a short chart.
        let map = atlas.isEmpty ? atlas.demonstration : atlas
        let clock = map.times
        let length = max(0.48, (clock.last ?? 0) + 0.48)
        let count = max(map.path.count, phrase.notes.count)
        let sourceSpan = (phrase.notes.last?.time ?? 0) + 0.40
        for i in 0..<count {
            let a = i * map.path.count / count
            let j = i % phrase.notes.count
            let t = (Double(i) * Double(map.path.count) / Double(count)) - Double(a)
            let left = clock[a], right = a + 1 < clock.count ? clock[a+1] : length
            let hand = (Double(i / phrase.notes.count) + phrase.notes[j].time / sourceSpan)
                / ceil(Double(count) / Double(phrase.notes.count))
            let start = 16 * (0.78 * (left + (right - left) * t) / length + 0.22 * hand)
            let point = map.center(map.path[a], aspect: aspect)
            let note = phrase.notes[j]
            let pitch = note.midi
            add(0, start, pitch, 0.42 + 0.38 * note.strength, point.x, point.y)
            let room = min(0.72, 10 / Double(count))
            switch map.ornament(map.path[a]) {
            case 1:
                add(0, start + room * 0.45, pitch + 7, 0.35, point.x, point.y)
                add(0, start + room, pitch + (pitch > 84 ? -12 : 12), 0.21, point.x, point.y)
            case 2:
                add(0, start + room * 0.62, pitch - 12, 0.32, point.x, point.y)
            default: break
            }
        }
        // Articulate the carriage dwell and every hand-placed bell against
        // the changing bass. A short unfinished route leaves intentional rests.
        let train = rail.notes(aspect: aspect)
        let span = max(4, (train.last?.time ?? 0) + 0.54)
        for n in train {
            var t = (n.time / span * 64).rounded() * 0.25
            if mix.shapes[1] == 1 && Int(t * 2) % 2 == 1 { t += 0.155 }
            if mix.shapes[1] == 2 { t = (t + 0.5).truncatingRemainder(dividingBy: 16) }
            let bar = min(3, Int(t / 4))
            let bass = n.strength > 0.6
            let pitch = bass ? palette[bar][0] - 12 : nearest(n.midi - 9, bar)
            add(1, t, pitch, n.strength * 0.84, 0.25 + n.x * 0.48, n.y)
        }
        // A dense reef may contain 180 attacks. Admit at most one answer
        // per sixteenth, preferring a linked voice to a repeated ostinato.
        var slots = [StarNote?](repeating: nil, count: 64)
        for n in reef.notes {
            let slot = Int((n.time * 64 / reef.duration).rounded()) % 64
            if slots[slot] == nil || !n.beginsStroke { slots[slot] = n }
        }
        for (i, n) in slots.enumerated() {
            guard let n else { continue }
            let step = mix.shapes[2] == 1 ? (i + 4) % 64 : i
            let pitch = mix.shapes[2] == 2 ? 132 - n.midi : n.midi
            add(2, Double(step) / 4, nearest(pitch, step / 16), n.strength * 0.62, n.x, n.y)
        }
        if let voicing { hits = voice(hits, as: voicing, chords: palette) }
        hits += counterpoint(hits, chords: palette, aspect: aspect)
        return hits.sorted { $0.note.time < $1.note.time }
    }
}

extension StarJournal {
    /// A single disposable entry per open journal. Validate the stored bytes
    /// even on a cache hit because another window may edit the same piece.
    final class SavedSuite {
        fileprivate let score: StarSuite
        fileprivate let data: Data

        fileprivate init(_ score: StarSuite, _ data: Data) {
            self.score = score
            self.data = data
        }
    }

    private var suiteKey: String { "app.chimmo.suite.v1." }

    private func slot(_ track: String?) -> String {
        guard let track, SpecimenLibrary.specimen(forKey: track) != nil else { return "hand" }
        return "score." + track
    }

    func hasDraft(for track: String?) -> Bool {
        store.data(forKey: suiteKey + slot(track)) != nil
    }

    func draft(for track: String?) -> StarSuite? {
        let location = slot(track)
        guard let data = store.data(forKey: suiteKey + location), data.count <= StarSuite.byteLimit else { return nil }
        if let saved = suiteCache.object(forKey: "last"), saved.data == data,
           slot(saved.score.source.track) == location { return saved.score }
        guard let suite = try? PropertyListDecoder().decode(StarSuite.self, from: data),
              suite.isValid, slot(suite.source.track) == location else { return nil }
        return suite
    }

    func keep(_ suite: StarSuite, scene: SuiteScene) {
        guard suite.isValid else { return }
        let key = suiteKey + slot(suite.source.track)
        // A scene change or pause often carries exactly the previous score.
        // Save edits synchronously, but do not encode all eight pages again
        // on the first frame of a camera transition.
        let cacheable = suite.pages.allSatisfy { $0.reef.isPrintCopy }
        let saved = cacheable ? suiteCache.object(forKey: "last") : nil
        if saved?.score != suite || saved?.data != store.data(forKey: key) {
            let writer = PropertyListEncoder()
            writer.outputFormat = .binary
            guard let data = try? writer.encode(suite), data.count <= StarSuite.byteLimit else { return }
            store.set(data, forKey: key)
            if cacheable { suiteCache.setObject(SavedSuite(suite, data), forKey: "last") }
        }
        let source = suite.source.track ?? ""
        if store.string(forKey: suiteKey + "source") != source {
            store.set(source, forKey: suiteKey + "source")
        }
        if store.object(forKey: suiteKey + "scene") as? Int != scene.rawValue {
            store.set(scene.rawValue, forKey: suiteKey + "scene")
        }
    }

    var lastSuite: (StarSuite, SuiteScene)? {
        guard let key = store.string(forKey: suiteKey + "source"),
              let scene = SuiteScene(rawValue: store.integer(forKey: suiteKey + "scene")),
              let draft = draft(for: key.isEmpty ? nil : key) else { return nil }
        return (draft,scene)
    }

    var conducting: Bool {
        get { store.bool(forKey: suiteKey + "conducting") }
        nonmutating set { store.set(newValue, forKey: suiteKey + "conducting") }
    }
}

extension StarScore {
    /// Eight three-bit positions in the exact integer range of a Float.
    var staff: Float {
        let line = notes.prefix(8).map(\.midi)
        guard let low = line.min(), let high = line.max() else { return 0 }
        var bits = 0
        for i in 0..<8 {
            let degree: Int
            if i >= line.count { degree = 7 }
            else if high == low { degree = 3 }
            else { degree = Int((6 * Double(line[i] - low) / Double(high - low)).rounded()) }
            bits |= degree << (3 * i)
        }
        return Float(bits + 1)
    }
}

/// Keep capture resolution independent of battery and thermal changes. This
/// policy affects only the live drawable and never the sound clock.
struct StarRenderBudget: Equatable {
    let ceiling: CGFloat
    let idle: Int
    let active: Int

    init(thermal: ProcessInfo.ThermalState = .nominal, conserving: Bool = false) {
        switch thermal {
        case .critical: (ceiling, idle, active) = (1, 12, 20)
        case .serious: (ceiling, idle, active) = (1, 15, 30)
        case .fair where !conserving: (ceiling, idle, active) = (1.3, 30, 60)
        default:
            if conserving { (ceiling, idle, active) = (1.2, 20, 30) }
            else { (ceiling, idle, active) = (1.5, 30, 60) }
        }
    }
}

/// A short window of completed GPU work. One slow frame (such as a transition)
/// cannot soften the picture. Thermal and low power ceilings take precedence.
struct StarFrameScale {
    private var count = 0
    private var pressure = 0
    private var slowest = 0.0
    private var total = 0.0
    private(set) var scale: CGFloat = 1.5

    mutating func discardSamples() {
        pressure = 0
        resetWindow()
    }

    private mutating func resetWindow() {
        count = 0
        slowest = 0
        total = 0
    }

    mutating func observe(seconds: Double, ceiling: CGFloat) {
        guard seconds.isFinite, seconds > 0, ceiling > 0 else { return }
        let ms = min(50, seconds * 1000)
        slowest = max(slowest, ms)
        total += ms
        count += 1
        guard count >= 12 else { return }
        let mean = (total - slowest) / Double(count - 1)
        resetWindow()
        let effective = min(scale, ceiling)
        if mean > 4.12 {
            let requested = Double(effective) * sqrt(3.85 / mean)
            let next = min(scale, CGFloat(max(1.0, (requested * 20).rounded() / 20)))
            // Losing the second sample is a much larger step than easing
            // the paint grid. Confirm moderate pressure at the paired floor
            // before giving it up. Severe loads and power limits act at once.
            if ceiling >= 1.5, scale >= 1.15, next < 1.15, mean < 6.8 {
                pressure = scale > 1.15 ? 0 : pressure + 1
                if pressure < 2 { scale = 1.15; return }
            }
            pressure = 0
            scale = next
        } else {
            pressure = 0
            if mean < 2.65 && scale < ceiling { scale = min(ceiling, 1.5, scale + 0.1) }
        }
    }
}
