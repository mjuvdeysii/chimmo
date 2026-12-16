import Foundation
import XCTest
@testable import Chimmo

final class StarImprintTests: XCTestCase {
    private func printOf(_ piece: StarPiece) -> StarImprint {
        StarImprint(piece: piece, cut: nil, sun: 0.34, intensity: 0.5, pitch: 0.62)
    }

    func testAllChoirsFollowTheWorkAndNeverLoseTimeOrder() throws {
        for work in SpecimenLibrary.all {
            var choir = MeadowChoir.welcome(work)
            XCTAssertEqual(choir.notes.map(\.time), [0, 0.32, 0.64, 1.16, 1.50, 1.84, 2.18, 2.54])
            XCTAssertNil(choir.press(0, in: work, at: 0))
            XCTAssertNil(choir.press(8, in: work, at: 0))
            XCTAssertNil(choir.press(4, in: work, at: .nan))
            for i in 0..<60 { choir.press(i % 7 + 1, in: work, at: Double(i) / 20) }
            XCTAssertEqual(choir.score.notes.count, StarScore.limit)
            XCTAssertEqual(choir.score.notes, choir.notes)
            choir.undo()
            XCTAssertEqual(choir.notes.count, StarScore.limit - 1)
            let card = try XCTUnwrap(StarImprint.read(printOf(.meadow(choir.score)).data))
            XCTAssertEqual(card.melody?.score.notes.map(\.midi), choir.notes.map(\.midi))
        }
    }

    func testDenseChartsKeepTheCadenceAcrossEveryPage() throws {
        var book = StarAtlas()
        for _ in StarAtlas.charts.indices {
            var chart = book.demonstration
            for _ in 1...2 {
                for node in chart.chart.stars.indices { chart.turn(node) }
                let print = printOf(.atlas(chart))
                let restored = try XCTUnwrap(StarImprint.read(print.data))
                let events = chart.events(aspect: 0.6)
                XCTAssertEqual(restored.piece.events(aspect: 0.6), events)
                let carried = try XCTUnwrap(restored.melody)
                XCTAssertTrue(carried.isValid)
                let end = try XCTUnwrap(events.last)
                let final = try XCTUnwrap(carried.score.notes.last)
                XCTAssertEqual(final.time, min(15.95, end.time), accuracy: 0.101)
                XCTAssertEqual(final.midi, end.midi)
            }
            book.advance()
        }
    }

    func testLowBellsFollowTheLeadEvenAtHighStations() throws {
        let phrase = try XCTUnwrap(StarPhrase(notes: StarMovement.jade.prelude.notes))
        var rail = StarRail()
        for _ in 1...StarRail.stageCount {
            while let hint = rail.hint(aspect: 1), rail.moves < 80 {
                rail.tap(x: hint.x, y: hint.y, aspect: 1)
            }
            XCTAssertTrue(rail.isSolved)
            for p in rail.playableControls(aspect: 1) {
                for _ in 1...2 { rail.tap(x: p.x, y: p.y, aspect: 1) }
            }
            let restored = try XCTUnwrap(StarImprint.read(printOf(.rail(rail)).data))
            let notes = restored.piece.events(aspect: 1, phrase: phrase)
            var lead = 0
            for note in notes {
                if note.strength > 0.4 { lead = note.midi }
                else { XCTAssertEqual(note.midi, lead - 12) }
            }
            rail.advance()
        }
    }

    func testReefPrintOmitsUndoButPreservesTheDuet() throws {
        var garden = StarReef.prelude
        for i in 0..<garden.count {
            let a = garden.centers[i], b = garden.centers[(i + 1) % garden.count]
            garden.begin(x: a.x, y: a.y, aspect: 1)
            garden.move(x: b.x, y: b.y, aspect: 1)
            garden.end()
        }
        let bytes = try XCTUnwrap(printOf(.reef(garden)).data)
        XCTAssertLessThan(bytes.count, 4096)
        let restored = try XCTUnwrap(StarImprint.read(bytes))
        XCTAssertEqual(restored.piece.events(aspect: 1), garden.notes)
        XCTAssertNotNil(restored.melody)
        garden.reset()
        XCTAssertFalse(restored.piece.events(aspect: 1).isEmpty)
        XCTAssertNil(StarImprint.read(Data(bytes.prefix(12))))
        XCTAssertNil(StarImprint.read(Data(count: 65_537)))
        XCTAssertNil(StarImprint(piece: .reef(garden), cut: nil, sun: .nan, intensity: 0, pitch: 0).data)
    }

    @MainActor
    func testLegacyCardAndEditedInscriptionKeepIndependentMusic() throws {
        let suite = "app.chimmo.test.print." + UUID().uuidString
        let store = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { store.removePersistentDomain(forName: suite) }
        let album = ResonanceStatsStore(preferences: store)
        func card(_ data: Data?) -> ResonanceStatsStore.TidestonePostcardRecord {
            .init(modeRawValue: "focus", ebbProgress: 0.2, durationMinutes: 25,
                  washRawValue: "streamWater", soundTitle: "Test", inscription: "", isNight: false, scoreData: data)
        }
        let legacy = try JSONDecoder().decode(ResonanceStatsStore.TidestonePostcardRecord.self,
                                              from: JSONEncoder().encode(card(nil)))
        XCTAssertNil(legacy.scoreData)
        album.recordPostcardImprint(legacy)
        let take = printOf(.atlas(StarAtlas().demonstration))
        let record = card(take.data)
        album.recordPostcardImprint(record)
        album.recordPostcardImprint(record)
        XCTAssertEqual(album.snapshot.savedPostcards.count, 2)
        let updated = album.updatePostcardInscription(id: record.id, inscription: "Coda")
        XCTAssertEqual(StarImprint.read(updated?.scoreData)?.melody, take.melody)
        XCTAssertEqual(ResonanceStatsStore(preferences: store).snapshot.savedPostcards.first, updated)
    }
}
