import Foundation

/// A single melodic line. Keep absolute time only at the point of capture, so
/// the canvas, the instrument and a transplanted garden share the same zero.
struct StarPhrase: Equatable, Sendable {
    let notes: [StarNote]
    let start: Double
    var duration: Double { (notes.last?.time ?? 0) + 2.1 }
    var score: StarScore { StarScore(notes: notes) }

    struct Attack {
        let time: Double
        let midi: Int
        let strength: Double
        let cadence: Double
    }

    init?(notes: [StarNote]) {
        let attacks = notes.map { Attack(time: $0.time, midi: $0.midi, strength: $0.strength, cadence: 0) }
        // A saved gesture is already a bounded performance. Only source material
        // without a valid drawing timeline needs the chamber excerpt window.
        if !StarScore(notes: notes).notes.isEmpty {
            self.init(line: attacks[...], strokes: notes)
        } else {
            self.init(attacks: attacks, at: 0)
        }
    }

    init?(attacks: [Attack], at seconds: Double) {
        guard seconds.isFinite else { return nil }
        let ordered = attacks.filter {
            $0.time.isFinite && $0.time >= 0 && (36...96).contains($0.midi) && (0...1).contains($0.strength)
        }.sorted { $0.time < $1.time }

        // Collapse simultaneous accompaniment into the lead. A drawn score
        // cannot store two attacks less than 100 ms apart.
        var melody = [Attack]()
        for attack in ordered {
            if let previous = melody.last, attack.time - previous.time < 0.10 - 1e-9 {
                if attack.strength > previous.strength { melody[melody.count - 1] = attack }
            } else {
                melody.append(attack)
            }
        }
        guard !melody.isEmpty else { return nil }
        let pivot = melody.lastIndex { $0.time <= seconds } ?? 0
        let window = Self.window(in: melody, including: pivot)
        self.init(line: melody[window])
    }

    private init?(line: ArraySlice<Attack>, strokes: [StarNote] = []) {
        guard let firstTime = line.first?.time, let lastTime = line.last?.time else { return nil }
        let span = lastTime - firstTime
        let pitches = line.map(\.midi)
        guard let low = pitches.min(), let high = pitches.max() else { return nil }
        let center = Double(low + high) * 0.5
        let range = Double(max(7, high - low))

        // Reserve a little horizontal room for each kite on dense strings.
        // Equal gaps stay equal, longer rests stay wider. Audio keeps exact time.
        let spacing = min(0.66, Double(max(0, line.count - 20)) / 36)
        var stroke = [StarNote]()
        for (i, attack) in line.enumerated() {
            // Subtracting the absolute origin can round an exact 100 ms gap down by one ulp.
            let time = max(attack.time - firstTime, (stroke.last?.time ?? -0.10) + 0.10)
            let phase = span > 0 ? time / span : 0.5
            let position = Double(i) / Double(max(1, line.count - 1))
            let x = min(0.925, 0.075 + 0.85 * (phase + spacing * (position - phase)))
            let y = 0.305 - 0.20 * (Double(attack.midi) - center) / range
            stroke.append(StarNote(x: x, y: min(0.405, max(0.205, y)), time: time, midi: attack.midi,
                                   strength: attack.strength,
                                   beginsStroke: strokes.isEmpty ? i == 0 : strokes[i].beginsStroke))
        }
        start = firstTime
        notes = stroke
    }

    /// Try only windows that contain the note under the playhead. In the last
    /// held note this naturally reaches back into the cadence, never to bar one.
    private static func window(in melody: [Attack], including pivot: Int) -> ClosedRange<Int> {
        var best = pivot...pivot
        var bestValue = -Double.infinity
        for first in max(0, pivot - 19)...pivot {
            let pickup = melody[pivot].time - melody[first].time
            let entrance = first == 0 ? 1.0 : melody[first - 1].cadence
            for last in pivot..<min(first + 20, melody.count) {
                let span = melody[last].time - melody[first].time
                guard span <= 7.9 else { break }
                // Reward up to eight real attacks. Leave slower passages at
                // their written pace and favour a sustained note as a landing.
                let ending = last + 1 == melody.count ? 1.0 : melody[last].cadence
                let value = span + 0.55 * Double(min(7, last - first))
                    + 0.75 * entrance + 1.25 * ending - 0.42 * pickup
                if value > bestValue {
                    best = first...last
                    bestValue = value
                }
            }
        }
        return best
    }

    /// The caller supplies a melodic step, shared by a lead and its quiet answer.
    /// A station or intersection can then sound an octave without consuming a step.
    func voice(_ original: StarNote, index: Int, answering lead: Int? = nil) -> StarNote {
        let step = (index % notes.count + notes.count) % notes.count
        var midi = notes[step].midi
        if original.strength <= 0.40 {
            let octave = original.midi <= (lead ?? 62) ? -12 : 12
            midi += (36...96).contains(midi + octave) ? octave : -octave
        }
        return StarNote(x: original.x, y: original.y, time: original.time, midi: midi,
                        strength: original.strength, beginsStroke: original.beginsStroke)
    }
}
