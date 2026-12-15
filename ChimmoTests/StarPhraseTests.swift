import Foundation
import XCTest
@testable import Chimmo

final class StarPhraseTests: XCTestCase {
    func testAllFortyTracksKeepTheirNotesAndClockAtTheHeadMiddleAndTail() throws {
        let library = SpecimenLibrary.all
        XCTAssertEqual(library.count, 40)
        for document in library {
            let groove = document.grooveStrength
            let onsets = document.notes.map { $0.displayOnset(grooveStrength: groove) }
            for t in [0, document.totalDuration / 2, document.totalDuration] {
                let phrase = try XCTUnwrap(StarPhrase(document: document, at: t))
                let first = try XCTUnwrap(onsets.firstIndex(of: phrase.start))
                let playing = try XCTUnwrap(onsets.lastIndex(where: { $0 <= t }))
                XCTAssertTrue((first..<(first + phrase.notes.count)).contains(playing), document.title)
                XCTAssertTrue((4...20).contains(phrase.notes.count))
                XCTAssertTrue((4...10).contains(phrase.duration))
                XCTAssertEqual(phrase.notes.first?.time, 0)
                let end = try XCTUnwrap(phrase.notes.last).time
                XCTAssertEqual(phrase.duration, end + 2.1)
                for (i, note) in phrase.notes.enumerated() {
                    let bead = document.notes[first + i]
                    XCTAssertEqual(note.time + phrase.start, onsets[first + i], accuracy: 1e-9)
                    let hz = document.scaleMode.frequencyHz(rootMIDI: document.rootMIDI, degree: bead.degree,
                                                            octaveOffset: bead.octaveOffset)
                    XCTAssertEqual(440 * exp2(Double(note.midi - 69) / 12), hz, accuracy: 1e-9)
                    XCTAssertTrue((0.075...0.925).contains(note.x))
                    XCTAssertTrue((0.205...0.405).contains(note.y))
                    XCTAssertEqual(note.x, 0.075 + 0.85 * note.time / end, accuracy: 1e-9)
                    if i > 0 {
                        let previous = phrase.notes[i - 1]
                        XCTAssertEqual(note.y < previous.y, note.midi > previous.midi)
                        XCTAssertEqual(note.y > previous.y, note.midi < previous.midi)
                    }
                }
                XCTAssertEqual(phrase.score.notes, phrase.notes)
                XCTAssertFalse(phrase.score.isFull)
                XCTAssertEqual(StarPhrase(notes: phrase.score.notes)?.notes, phrase.notes)
            }
        }
    }

    func testInterpolatedOnsetsAndModeFollowPlaybackEvenForUnorderedBeads() throws {
        let song = MelodyDocument(title: "A", rootMIDI: 58, scaleMode: .cloudLydian, grooveStrength: 0.25, notes: [
            NoteBead(degree: 7, octaveOffset: -1, rawOnset: 7, rawDuration: 2, quantizedOnset: 7.8),
            NoteBead(degree: 4, rawOnset: 2, rawDuration: 1, quantizedOnset: 2.4),
            NoteBead(degree: 1, octaveOffset: 1, rawOnset: 3.8, rawDuration: 2, quantizedOnset: 3)
        ])
        let phrase = try XCTUnwrap(StarPhrase(document: song, at: 2.4))
        XCTAssertEqual(phrase.start, 2.1, accuracy: 1e-9)
        XCTAssertEqual(phrase.notes.map(\.midi), [64, 70, 57])
        XCTAssertEqual(phrase.notes[1].time, 1.5, accuracy: 1e-9)
        XCTAssertEqual(phrase.notes[2].time, 5.1, accuracy: 1e-9)
    }

    func testPlayheadClampsFiniteOffsetsAndRejectsCorruptInput() throws {
        let song = SpecimenLibrary.saintSaensTheSwan
        XCTAssertNil(StarPhrase(document: MelodyDocument(title: "A"), at: 0))
        for invalid in [Double.nan, .infinity, -.infinity] {
            XCTAssertNil(StarPhrase(document: song, at: invalid))
        }
        XCTAssertEqual(StarPhrase(document: song, at: -99), StarPhrase(document: song, at: 0))
        let tail = try XCTUnwrap(StarPhrase(document: song, at: .greatestFiniteMagnitude))
        XCTAssertEqual(tail, StarPhrase(document: song, at: song.totalDuration))
        XCTAssertGreaterThan(tail.start, song.totalDuration / 2)
        XCTAssertNil(StarPhrase(notes: []))
        XCTAssertNil(StarPhrase(notes: [StarNote(x: 0.1, y: 0.1, time: .nan, midi: 60, strength: 0.5, beginsStroke: true)]))
    }

    func testDrawingCanBeContinuedAndUndoneWithoutChangingOriginal() throws {
        let original = StarMovement.apricot.prelude
        let bytes = try JSONEncoder().encode(original)
        let old = try JSONDecoder().decode(StarScore.self, from: bytes)
        let phrase = try XCTUnwrap(StarPhrase(notes: old.notes))
        XCTAssertEqual(phrase.notes.map(\.midi), old.notes.map(\.midi))
        XCTAssertEqual(phrase.notes.map(\.strength), old.notes.map(\.strength))
        XCTAssertEqual(phrase.notes.map(\.time), old.notes.map(\.time))
        var drawing = phrase.score
        XCTAssertNotNil(drawing.add(x: 0.5, y: 0.6, gap: 0.43, newStroke: true, tuning: StarMovement.jade.tuning))
        XCTAssertTrue(drawing.isValid)
        drawing.undoStroke()
        XCTAssertEqual(drawing, phrase.score)
        drawing.undoStroke()
        XCTAssertTrue(drawing.notes.isEmpty)
        XCTAssertEqual(old, original)
    }

    func testOverlappingVoicesAndCloseSpacingsProduceOneValidStroke() throws {
        func event(_ time: Double, _ pitch: Int, _ weight: Double) -> StarNote {
            StarNote(x: 0.5, y: 0.5, time: time, midi: pitch, strength: weight, beginsStroke: false)
        }
        let events = [event(1.3, 72, 0.5), event(1, 48, 0.4), event(1.2, 65, 0.5),
                      event(1, 60, 0.7), event(1.1, 62, 0.5), event(1.34, 45, 0.2)]
        let phrase = try XCTUnwrap(StarPhrase(notes: events))
        XCTAssertEqual(phrase.score.notes.map(\.midi), [60, 62, 65, 72])
        XCTAssertEqual(phrase.notes.filter(\.beginsStroke).count, 1)
        XCTAssertEqual(phrase.start, 1)
        XCTAssertEqual(phrase.notes.last?.time ?? 0, 0.3, accuracy: 1e-9)
    }

    func testSolvedMapsAndRailwaysReuseTouchPitchesAndAnswerInOctaves() throws {
        let phrase = try XCTUnwrap(StarPhrase(document: SpecimenLibrary.saintSaensTheSwan, at: 0))
        let aspect = 0.46
        let map = StarAtlas().demonstration
        var rail = StarRail()
        for _ in 0..<60 where !rail.isSolved {
            let hint = try XCTUnwrap(rail.hint(aspect: aspect))
            rail.tap(x: hint.x, y: hint.y, aspect: aspect)
        }
        XCTAssertTrue(rail.isSolved)
        for piece in [StarPiece.atlas(map), .rail(rail)] {
            let source = piece.events(aspect: aspect)
            let voiced = piece.events(aspect: aspect, phrase: phrase)
            XCTAssertEqual(voiced.count, source.count)
            let lead = voiced.filter { $0.strength > 0.4 }
            for (i, note) in lead.enumerated() {
                let preview: StarNote
                switch piece {
                case .atlas:
                    preview = phrase.voice(map.note(map.path[i], at: 0, aspect: aspect), index: i)
                default:
                    let step = rail.phraseIndex(x: note.x, y: note.y, aspect: aspect)
                    preview = phrase.voice(note, index: step)
                }
                XCTAssertEqual(note.midi, preview.midi)
                XCTAssertEqual(note.midi, phrase.notes[i % phrase.notes.count].midi)
            }
            for (old, new) in zip(source, voiced) {
                XCTAssertEqual(old.x, new.x)
                XCTAssertEqual(old.y, new.y)
                XCTAssertEqual(old.time, new.time)
                XCTAssertEqual(old.strength, new.strength)
                XCTAssertEqual(old.beginsStroke, new.beginsStroke)
                if new.strength <= 0.4 {
                    let main = try XCTUnwrap(lead.last { $0.x == new.x && $0.y == new.y && $0.time <= new.time })
                    XCTAssertEqual(abs(main.midi - new.midi), 12)
                }
            }
            let borrowed = try XCTUnwrap(StarPhrase(notes: voiced))
            XCTAssertTrue(borrowed.score.isValid)
            XCTAssertEqual(borrowed.notes.first?.midi, lead.first?.midi)
        }
    }

    func testReefGraftKeepsChamberCadenceAndIsReversible() throws {
        let song = SpecimenLibrary.saintSaensTheSwan
        let phrase = try XCTUnwrap(StarPhrase(document: song, at: song.totalDuration))
        var garden = StarReef.seed
        garden.transplant(phrase.notes)
        XCTAssertTrue(garden.isValid)
        XCTAssertEqual(garden.notes.prefix(garden.count).map(\.midi), phrase.notes.map(\.midi))
        garden.undo()
        XCTAssertEqual(garden, .seed)
    }
}
