import Foundation

extension StarPhrase {
    init?(document: MelodyDocument, at seconds: Double) {
        guard seconds.isFinite, (0...127).contains(document.rootMIDI) else { return nil }
        let groove = document.grooveStrength
        let bpm = document.estimatedBPM
        let beat = bpm.isFinite && bpm > 0 ? 60 / bpm : 1
        let attacks = document.notes.compactMap { bead -> Attack? in
            guard (1...7).contains(bead.degree), (-2...2).contains(bead.octaveOffset) else { return nil }
            // Use the same interpolated score time and diatonic lookup as chamber playback.
            let onset = bead.displayOnset(grooveStrength: groove)
            let length = bead.displayDuration(grooveStrength: groove)
            guard length.isFinite, length > 0 else { return nil }
            let midi = document.scaleMode.midiNote(rootMIDI: document.rootMIDI, degree: bead.degree,
                                                   octaveOffset: bead.octaveOffset)
            let cadence = min(1, max(0, length / beat - 1))
            let weight = (bead.member.isTriadPillar ? 0.61 : 0.54) + 0.12 * cadence
            return Attack(time: onset, midi: midi, strength: weight, cadence: cadence)
        }
        self.init(attacks: attacks, at: seconds)
    }
}
