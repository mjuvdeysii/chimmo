import Foundation
import XCTest
@testable import Chimmo

final class ChamberWindTests: XCTestCase {
    func testVisiblePhraseStaysCachedUntilTheNextUnseenAttack() throws {
        var wind = ChamberWind()
        for song in SpecimenLibrary.all {
            let onsets = song.notes.map { $0.displayOnset(grooveStrength: song.grooveStrength) }
            wind.update(document: song, time: 0)
            let first = try XCTUnwrap(wind.clipping)
            XCTAssertEqual(first.track, song.specimenKey)
            XCTAssertEqual(first.offset, 0)
            XCTAssertEqual(first.kiteScore, first.score)
            XCTAssertEqual(first.score, StarPhrase(document: song, at: 0)?.score)

            var page = first
            for _ in onsets {
                let lastOnset = page.offset + (try XCTUnwrap(page.score.notes.last)).time
                guard let next = onsets.first(where: { $0 > lastOnset + 0.01 }) else { break }
                wind.update(document: song, time: next - 0.001)
                XCTAssertEqual(wind.clipping, page)
                wind.update(document: song, time: next)
                let turned = try XCTUnwrap(wind.clipping)
                XCTAssertGreaterThan(turned.offset, page.offset)
                XCTAssertEqual(turned.score, StarPhrase(document: song, at: next)?.score)
                page = turned
            }
            let tail = page.offset + (try XCTUnwrap(page.score.notes.last)).time
            XCTAssertEqual(tail, try XCTUnwrap(onsets.last), accuracy: 1e-9)
            wind.update(document: song, time: song.totalDuration)
            XCTAssertEqual(wind.clipping, page)
        }
    }

    func testSeekBothWaysAndMalformedClocks() throws {
        let song = SpecimenLibrary.bachMinuetInG
        var wind = ChamberWind()
        XCTAssertNil(wind.clipping)
        for t in [0, song.totalDuration / 2, song.totalDuration, 0] {
            wind.update(document: song, time: t)
            let phrase = try XCTUnwrap(StarPhrase(document: song, at: t))
            XCTAssertEqual(wind.start, phrase.start)
            XCTAssertEqual(wind.score, phrase.score)
        }
        let head = try XCTUnwrap(wind.clipping)
        for t in [Double.nan, .infinity, -.infinity] {
            wind.update(document: SpecimenLibrary.lisztLiebestraum, time: t)
            XCTAssertEqual(wind.clipping, head)
        }
        wind.update(document: MelodyDocument(title: "A"), time: 0)
        XCTAssertNil(wind.clipping)
        XCTAssertTrue(wind.score.notes.isEmpty)
        XCTAssertNil(wind.track)
    }

    func testTouchHoldsSourceThroughSeekAndTrackChangeUntilRelease() throws {
        let swan = SpecimenLibrary.saintSaensTheSwan
        let newSong = SpecimenLibrary.bachCelloSuite1Prelude
        var wind = ChamberWind()
        wind.update(document: swan, time: 0)
        let clip = try XCTUnwrap(wind.clipping)
        let first = try XCTUnwrap(clip.score.notes.first)
        let last = try XCTUnwrap(clip.score.notes.last)
        XCTAssertEqual(wind.play(at: SIMD2(first.x, first.y), aspect: 0.46, now: 1), first)
        XCTAssertTrue(wind.held)
        wind.update(document: swan, time: swan.totalDuration)
        wind.update(document: newSong, time: 0)
        XCTAssertEqual(wind.clipping, clip)
        XCTAssertEqual(wind.play(at: SIMD2(last.x, last.y), aspect: 0.46, now: 1.3), last)
        let take = try XCTUnwrap(wind.release())
        XCTAssertEqual(take.score.notes.map(\.midi), [first.midi, last.midi])
        XCTAssertFalse(wind.held)
        wind.update(document: newSong, time: 0)
        XCTAssertEqual(wind.track, newSong.specimenKey)
        XCTAssertEqual(wind.score, StarPhrase(document: newSong, at: 0)?.score)
        XCTAssertNil(wind.release())
    }

    func testSlidingImprovisationKeepsOrderAndGestureTime() throws {
        var wind = ChamberWind()
        wind.update(document: SpecimenLibrary.saintSaensTheSwan, time: 0)
        let source = wind.score.notes
        func point(_ index: Int) -> SIMD2<Double> { SIMD2(source[index].x, source[index].y) }
        for aspect in [0.46, 2.12] {
            XCTAssertNil(wind.play(at: SIMD2(.nan, 0.25), aspect: aspect, now: 0))
            XCTAssertNil(wind.play(at: point(0), aspect: aspect, now: .nan))
            XCTAssertFalse(wind.held)
            XCTAssertEqual(wind.play(at: point(3), aspect: aspect, now: 1), source[3])
            XCTAssertNil(wind.play(at: point(1), aspect: aspect, now: 1.01))
            XCTAssertEqual(wind.play(at: point(1), aspect: aspect, now: 1.08), source[1])
            XCTAssertNil(wind.play(at: point(1), aspect: aspect, now: 1.2))
            XCTAssertNil(wind.play(at: SIMD2(0, 0.85), aspect: aspect, now: 1.3))
            XCTAssertEqual(wind.play(at: point(1), aspect: aspect, now: 1.58), source[1])
            XCTAssertEqual(wind.play(at: point(0), aspect: aspect, now: 8), source[0])
            let take = try XCTUnwrap(wind.release())
            XCTAssertTrue(take.isValid)
            XCTAssertNil(take.track)
            XCTAssertEqual(take.offset, 0)
            XCTAssertEqual(take.score.notes.map(\.midi), [3, 1, 1, 0].map { source[$0].midi })
            XCTAssertEqual(take.score.notes.map(\.beginsStroke), [true, false, false, false])
            for (note, expected) in zip(take.score.notes, [0, 0.11, 0.61, 2.01]) {
                XCTAssertEqual(note.time, expected, accuracy: 1e-9)
            }
            XCTAssertEqual(wind.play(at: point(0), aspect: aspect, now: 8.01), source[0])
            XCTAssertNil(wind.release())
            XCTAssertEqual(wind.score.notes, source)
        }
    }

    func testLongGlissandoStillReturnsAnEditableBoundedTake() throws {
        let song = SpecimenLibrary.bachPreludeSeed
        for step in [0.15, 0.7] {
            var wind = ChamberWind()
            wind.update(document: song, time: 1)
            let source = wind.score.notes
            for i in 0..<100 {
                let note = source[i % source.count]
                XCTAssertEqual(wind.play(at: SIMD2(note.x, note.y), aspect: 1, now: Double(i) * step), note)
            }
            let take = try XCTUnwrap(wind.release())
            XCTAssertTrue(take.isValid)
            XCTAssertLessThanOrEqual(take.score.notes.count, StarScore.limit)
            XCTAssertLessThanOrEqual(try XCTUnwrap(take.score.notes.last).time, StarScore.end)
            XCTAssertGreaterThan(take.score.notes.count, 20)
            XCTAssertEqual(take.phrase?.notes.map(\.midi), take.score.notes.map(\.midi))
            XCTAssertEqual(take.kiteScore.notes.map(\.time), take.score.notes.map(\.time))
            XCTAssertEqual(take.kiteScore.notes.map(\.strength), take.score.notes.map(\.strength))
        }
    }

    func testFullDrawingKeepsEveryAttackAndTheFinalRestInTheSky() throws {
        var stars = [StarNote]()
        for i in 0..<StarScore.limit {
            let time = i < 32 ? Double(i) * 0.125 : 4 + Double(i - 32) * 0.8
            stars.append(StarNote(x: 0.83, y: 0.61, time: time, midi: 48 + i,
                                  strength: 0.4 + Double(i) / 100, beginsStroke: i.isMultiple(of: 8)))
        }
        let clip = StarCut(score: StarScore(notes: stars), track: nil, sketch: .jade, offset: 0)
        let phrase = try XCTUnwrap(clip.phrase)
        let kites = clip.kiteScore
        XCTAssertEqual(kites.notes.count, StarScore.limit)
        XCTAssertEqual(kites.notes.map(\.midi), stars.map(\.midi))
        XCTAssertEqual(kites.notes.map(\.strength), stars.map(\.strength))
        XCTAssertEqual(kites.notes.map(\.time), stars.map(\.time))
        XCTAssertEqual(kites.notes.map(\.beginsStroke), stars.map(\.beginsStroke))
        XCTAssertEqual(clip.score.notes, stars)
        XCTAssertEqual(phrase.duration, StarScore.end + 2.1)
        XCTAssertEqual(StarPiece.meadow(kites).duration, phrase.duration)
        XCTAssertEqual(StarPiece.meadow(kites).events(aspect: 1), kites.notes)
        let lead = try XCTUnwrap(stars.last)
        for (i, star) in stars.enumerated() {
            XCTAssertEqual(phrase.voice(lead, index: i).midi, star.midi)
        }
        XCTAssertEqual(phrase.voice(lead, index: stars.count).midi, stars.first?.midi)
        let gaps = zip(kites.notes, kites.notes.dropFirst()).map { $1.x - $0.x }
        XCTAssertGreaterThan(try XCTUnwrap(gaps.min()), 0.012)
        XCTAssertGreaterThan(try XCTUnwrap(gaps.last), try XCTUnwrap(gaps.first))
        XCTAssertTrue(zip(kites.notes, kites.notes.dropFirst()).allSatisfy { $0.y > $1.y })
        XCTAssertTrue(kites.notes.allSatisfy { (0.075...0.925).contains($0.x) && (0.205...0.405).contains($0.y) })
    }

    func testSavedArrangementsAreIndependentAcrossPagesAndCompletedTakes() throws {
        let suite = "app.chimmo.synthetic." + UUID().uuidString
        let store = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { store.removePersistentDomain(forName: suite) }
        let journal = StarJournal(store: store)
        var wind = ChamberWind()
        wind.update(document: SpecimenLibrary.saintSaensTheSwan, time: 0)
        let first = try XCTUnwrap(wind.clipping)
        wind.update(document: SpecimenLibrary.bachCelloSuite1Prelude, time: 17)
        let second = try XCTUnwrap(wind.clipping)

        let atlas = StarAtlas().demonstration
        journal.setCut(first, in: .jade, page: 1)
        journal.save(.atlas(atlas))
        journal.select(2, in: .jade)
        journal.setCut(second, in: .jade, page: 2)
        journal.setCut(second, in: .apricot, page: 1)
        journal.setCut(nil, in: .jade, page: 1)
        journal.save(.atlas(StarAtlas()))

        let reopened = StarJournal(store: store)
        XCTAssertEqual(reopened.page(.jade), 2)
        XCTAssertEqual(reopened.cut(.jade, page: 2), second)
        XCTAssertEqual(reopened.cut(.apricot, page: 1), second)
        XCTAssertNil(reopened.cut(.jade, page: 1))
        XCTAssertNil(reopened.cut(.jade, page: 2, complete: true))
        let published = try XCTUnwrap(reopened.cut(.jade, page: 1, complete: true))
        XCTAssertEqual(published, first)
        let piece = try XCTUnwrap(reopened.take(.jade, page: 1))
        let replay = piece.events(aspect: 1, phrase: published.phrase)
        XCTAssertEqual(replay, StarPiece.atlas(atlas).events(aspect: 1, phrase: first.phrase))
        XCTAssertNotEqual(replay, piece.events(aspect: 1))
    }

    func testExcerptKeepsOffsetRhythmAndOriginalDrawing() throws {
        let sketch = StarMovement.iris.prelude
        let source = StarCut(score: sketch, track: nil, sketch: .iris, offset: 4)
        let excerpt = source.excerpt(2...5)
        XCTAssertEqual(excerpt.offset, 4 + sketch.notes[2].time, accuracy: 1e-8)
        XCTAssertEqual(excerpt.score.notes.map(\.midi), sketch.notes[2...5].map(\.midi))
        XCTAssertEqual(excerpt.score.notes.first?.time, 0)
        XCTAssertTrue(try XCTUnwrap(excerpt.score.notes.first?.beginsStroke))
        XCTAssertEqual(excerpt.score.notes[3].time, sketch.notes[5].time - sketch.notes[2].time, accuracy: 1e-8)
        XCTAssertEqual(excerpt.excerpt(1...2).offset, 4 + sketch.notes[3].time, accuracy: 1e-8)
        XCTAssertEqual(source.excerpt(3...3).kiteScore.notes.count, 1)
        XCTAssertEqual(source.excerpt(-1...2), source)
        XCTAssertEqual(source.excerpt(0...200), source)
        XCTAssertEqual(source.score, sketch)
    }
}
