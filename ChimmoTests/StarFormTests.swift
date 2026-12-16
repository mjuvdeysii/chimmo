import Foundation
import XCTest
@testable import Chimmo

final class StarFormTests: XCTestCase {
    private let aspect = 390.0 / 844

    private func page(_ doc: MelodyDocument? = nil) -> StarSuite {
        let source = doc.flatMap { StarPhrase(document: $0, at: 0) }
        let cut = StarCut(score: source?.score ?? StarMovement.jade.prelude, track: doc?.specimenKey,
                          sketch: nil, offset: source?.start ?? 0)
        return StarSuite(source: cut, atlas: StarAtlas(), rail: StarRail(), reef: .prelude)
    }

    func testEveryThemeComesHomeInFiveIndependentMovements() throws {
        var continued = 0
        for doc in SpecimenLibrary.all {
            let first = page(doc)
            let song = first.song()
            let parts = song.sections
            XCTAssertTrue(song.isValid)
            XCTAssertEqual(parts.count, 5)
            XCTAssertEqual(song.sectionIndex, 0)
            XCTAssertEqual(parts[0], first)
            XCTAssertEqual(parts[4].source, first.source)
            XCTAssertEqual(parts.compactMap(\.voicing), SuiteVoicing.allCases)
            if parts[1].source.offset > first.source.offset { continued += 1 }
            let performance = StarRecital(song, aspect: aspect, resume: 0)
            for (i, part) in parts.enumerated() {
                XCTAssertNil(part.form)
                XCTAssertEqual(performance.camera(section: i, phase: 0.75).rawValue, i)
                let hits = part.arrangement(aspect: aspect)
                XCTAssertFalse(hits.isEmpty)
                XCTAssertEqual(hits.map(\.note.time), hits.map(\.note.time).sorted())
                XCTAssertTrue(hits.allSatisfy { (0..<part.duration).contains($0.note.time)
                    && (36...96).contains($0.note.midi) && (0...1).contains($0.note.strength) })
            }
            let coda = try XCTUnwrap(parts.last?.arrangement(aspect: aspect).last)
            XCTAssertGreaterThanOrEqual(parts[4].duration - coda.note.time, parts[4].duration / 8)
        }
        XCTAssertEqual(continued, SpecimenLibrary.all.count)
    }

    func testHandwrittenCallAnswerAndDovetailedCanonRespectFaders() {
        var theme = page()
        theme.mix.draw(2, level: 0.21, at: 7, after: nil)
        let pages = theme.song().sections
        XCTAssertEqual(pages[1].source, theme.source.reflection)
        XCTAssertTrue(pages.allSatisfy { $0.mix.curves == theme.mix.curves })
        let canon = pages[2]
        let notes = canon.arrangement(aspect: aspect)
        let echo = notes.filter { $0.part == 2 && abs($0.note.time - canon.duration / 8) < 0.00001 }
        XCTAssertFalse(echo.isEmpty)
        var silent = canon.mix
        silent.muted[2] = true
        XCTAssertTrue(echo.allSatisfy { $0.voiced(silent) == nil })
        XCTAssertTrue(notes.contains { $0.part == 0 && $0.voiced(silent) != nil })
    }

    func testEditsFollowThePageAndNeverOverwriteAnotherTrack() {
        let theme = page()
        let work = theme.song()
        var copy = work.selecting(2)
        copy.mix.tempo = 111
        XCTAssertEqual(copy.moving(by: -1).moving(by: 1), copy)
        XCTAssertEqual(copy.moving(by: 0), copy)
        XCTAssertEqual(copy.moving(by: .max), copy)
        XCTAssertEqual(copy.selecting(-1), copy)
        XCTAssertEqual(copy.selecting(1).sections[2].mix.tempo, 111)
        XCTAssertEqual(copy.sections[1], work.sections[1])
        XCTAssertEqual(copy.removingSection().sectionIndex, 2)
        XCTAssertEqual(copy.selecting(4).removingSection().sectionIndex, 3)
        XCTAssertEqual(theme.removingSection(), theme)
        XCTAssertEqual(copy.appending(page(SpecimenLibrary.saintSaensTheSwan)), copy)
        XCTAssertEqual(copy.song(), copy)
        var bad = copy
        bad.source = page(SpecimenLibrary.saintSaensTheSwan).source
        XCTAssertFalse(bad.isValid)
        bad = copy
        bad.mix.tempo = 0
        XCTAssertFalse(bad.selecting(0).isValid)
        bad.form = SuiteForm(before: Array(repeating: SuiteSection(theme), count: 8), after: [])
        XCTAssertFalse(bad.isValid)
    }

    func testOldFileAndLargestBookRoundTripWithTheOpenPage() throws {
        let serial = PropertyListEncoder()
        let single = page()
        let old = try serial.encode(single)
        let keys = try XCTUnwrap(try PropertyListSerialization.propertyList(from: old, format: nil) as? [String: Any])
        XCTAssertNil(keys["form"])
        XCTAssertNil(keys["voicing"])
        XCTAssertEqual(try PropertyListDecoder().decode(StarSuite.self, from: old), single)
        var suite = single
        for i in 0..<8 {
            if i > 0 { suite = suite.appending(single) }
            let notes = (0..<48).map { j in
                StarNote(x: Double(j)/48, y: Double(i)/8, time: 0.27 * Double(j), midi: 45+j,
                         strength: Double(i+j+1)/64, beginsStroke: j == 0)
            }
            suite.source = StarCut(score: StarScore(notes: notes), track: nil, sketch: nil, offset: 0)
            for p in 0..<4 {
                for t in 0..<32 {
                    suite.mix.draw(p, level: Double(i*128 + p*32 + t) / 1024, at: t, after: nil)
                }
            }
        }
        XCTAssertTrue(suite.isValid)
        XCTAssertEqual(suite.appending(single), suite)
        let id = "app.chimmo.synthetic.form." + UUID().uuidString
        let store = try XCTUnwrap(UserDefaults(suiteName: id))
        defer { store.removePersistentDomain(forName: id) }
        let journal = StarJournal(store: store)
        journal.keep(suite, scene: .house)
        XCTAssertEqual(journal.lastSuite?.0, suite)
        let card = StarImprint(piece: .suite(suite, .lake), cut: nil, sun: 0.4, intensity: 0, pitch: 0)
        guard case let .suite(saved, room) = StarImprint.read(card.data)?.piece else { return XCTFail() }
        XCTAssertEqual(room, .lake)
        XCTAssertEqual(saved, suite)
    }

    func testFlightFollowsTempoAndMuteAcrossPageBoundaries() {
        var a = page()
        a.mix.tempo = 56
        var b = a
        b.mix.muted = [true, true, true, true]
        b.mix.tempo = 120
        let work = a.appending(b)
        let program = StarRecital(work, aspect: aspect, resume: 0.22)
        XCTAssertEqual(program.origin, 1)
        XCTAssertEqual(program.resume, 0.22)
        XCTAssertEqual(work.fullDuration, 960.0/56 + 8, accuracy: 1e-8)
        XCTAssertEqual(program.flight(section: 0, time: a.duration), program.flight(section: 1, time: 0))
        XCTAssertTrue(program.flight(section: 1, time: 5).isEmpty)
        let notes = program.flight(section: 0, time: 1)
        XCTAssertTrue(notes.count <= 120)
        XCTAssertEqual(notes.last?.w, 0)
        XCTAssertTrue(notes.allSatisfy { (-2...4).contains($0.x) && (0...1).contains($0.y) && (0...1).contains($0.z) })
    }
}
