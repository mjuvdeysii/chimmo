import Foundation
import XCTest
@testable import Chimmo

final class StarFreehandTests: XCTestCase {
    private let tuning = StarMovement.jade.tuning

    func testSingleTapKeepsTouchAndMakesAnIndependentKite() throws {
        var pen = StarFreehand()
        XCTAssertNil(pen.finish())
        let point = SIMD2(0.17, 0.245)
        let tap = try XCTUnwrap(pen.trace(point, now: 1024, aspect: 0.46, tuning: tuning))
        XCTAssertEqual(tap.time, 0)
        XCTAssertTrue(tap.beginsStroke)
        XCTAssertEqual(SIMD2(tap.x, tap.y), point)
        XCTAssertEqual(tap.midi, tuning.midi(7))
        let cut = try XCTUnwrap(pen.finish())
        XCTAssertTrue(cut.isValid)
        XCTAssertNil(cut.track)
        XCTAssertNil(cut.sketch)
        XCTAssertEqual(cut.offset, 0)
        XCTAssertEqual(cut.score.notes, [tap])
        let kite = try XCTUnwrap(cut.kiteScore.notes.first)
        XCTAssertEqual(kite.x, 0.5, accuracy: 1e-9)
        XCTAssertEqual(kite.y, 0.305, accuracy: 1e-9)
        XCTAssertEqual(kite.midi, tap.midi)
        XCTAssertEqual(kite.strength, tap.strength)
        XCTAssertEqual(pen.score, StarScore())
        XCTAssertNil(pen.finish())
        let second = try XCTUnwrap(pen.trace(point, now: 1024.01, aspect: 2, tuning: StarMovement.iris.tuning))
        XCTAssertEqual(second.time, 0)
        XCTAssertNotEqual(second.midi, tap.midi)
        XCTAssertEqual(cut.score.notes, [tap])
    }

    func testSkyCoversTwoPentatonicOctavesAndHoldsItsKeyAcrossTrackChanges() throws {
        for world in StarMovement.allCases {
            for aspect in [0.46, 1, 2.16] {
                var pen = StarFreehand()
                for step in 0...10 {
                    let point = SIMD2(0.82 - Double(step) * 0.06, 0.49 - Double(step) * 0.035)
                    let now = 27 + Double(step) * 0.2
                    let live = step == 0 ? world.tuning : StarMovement.apricot.tuning
                    let note = try XCTUnwrap(pen.trace(point, now: now, aspect: aspect, tuning: live))
                    XCTAssertEqual(note.midi, world.tuning.midi(step))
                    XCTAssertEqual(note.beginsStroke, step == 0)
                    XCTAssertEqual(note.time, now - 27)
                    XCTAssertEqual(SIMD2(note.x, note.y), point)
                }
                let cut = try XCTUnwrap(pen.finish())
                let sky = cut.kiteScore.notes
                XCTAssertEqual(sky.map(\.time), cut.score.notes.map(\.time))
                XCTAssertEqual(sky.map(\.strength), cut.score.notes.map(\.strength))
                XCTAssertEqual(sky.map(\.midi), cut.score.notes.map(\.midi))
                XCTAssertTrue(zip(sky, sky.dropFirst()).allSatisfy { $0.x < $1.x && $0.y > $1.y })
            }
        }
    }

    func testJitterAndFastRetriggersDoNotStealTimeFromADeliberateRepeat() throws {
        var pen = StarFreehand()
        let first = try XCTUnwrap(pen.trace(SIMD2(0.2, 0.333), now: 1, aspect: 0.46, tuning: tuning))
        XCTAssertEqual(first.midi, tuning.midi(4))
        XCTAssertNil(pen.trace(SIMD2(0.9, 0.14), now: 1.07, aspect: 0.46, tuning: tuning))
        // Slight movement across the rounding boundary at step 4.5 must not trill.
        XCTAssertNil(pen.trace(SIMD2(0.23, 0.332), now: 1.22, aspect: 0.46, tuning: tuning))
        XCTAssertNil(pen.trace(SIMD2(0.201, 0.331), now: 1.62, aspect: 0.46, tuning: tuning))
        let repeated = try XCTUnwrap(pen.trace(SIMD2(0.26, 0.334), now: 1.8, aspect: 0.46, tuning: tuning))
        XCTAssertEqual(repeated.midi, first.midi)
        XCTAssertEqual(repeated.time, 0.8, accuracy: 1e-9)
        let raised = try XCTUnwrap(pen.trace(SIMD2(0.28, 0.315), now: 2, aspect: 0.46, tuning: tuning))
        XCTAssertEqual(raised.midi, tuning.midi(5))
        XCTAssertEqual(raised.time, 1)
        XCTAssertNil(pen.trace(SIMD2(raised.x, raised.y), now: 4, aspect: 0.46, tuning: tuning))
        let afterRest = try XCTUnwrap(pen.trace(SIMD2(0.78, 0.24), now: 5, aspect: 0.46, tuning: tuning))
        XCTAssertEqual(afterRest.time, 4)
        XCTAssertEqual(pen.score.notes.count, 4)
    }

    func testVelocityUsesTravelInShortSideUnits() throws {
        func second(_ aspect: Double, _ gap: Double) throws -> StarNote {
            var pen = StarFreehand()
            pen.trace(SIMD2(0.2, 0.315), now: 0, aspect: aspect, tuning: tuning)
            let destination = SIMD2(0.2 + 0.24 / max(1, aspect), 0.315)
            return try XCTUnwrap(pen.trace(destination, now: gap, aspect: aspect, tuning: tuning))
        }
        let slow = try second(0.5, 0.85)
        let quick = try second(0.5, 0.2)
        XCTAssertGreaterThan(quick.strength, slow.strength)
        XCTAssertLessThanOrEqual(quick.strength, 0.84)
        XCTAssertEqual(quick.strength, try second(2, 0.2).strength, accuracy: 1e-9)
        XCTAssertEqual(slow.midi, quick.midi)
    }

    func testLongStrokeRespectsBothLimitsWithoutMovingTheLastNote() throws {
        for gap in [0.25, 0.5] {
            var pen = StarFreehand()
            for i in 0..<100 {
                let point = SIMD2(i.isMultiple(of: 2) ? 0.2 : 0.8, 0.315)
                pen.trace(point, now: 10 + Double(i) * gap, aspect: 1, tuning: tuning)
            }
            let clip = try XCTUnwrap(pen.finish())
            let count = min(StarScore.limit, Int(StarScore.end / gap) + 1)
            XCTAssertTrue(clip.isValid)
            XCTAssertEqual(clip.score.notes.count, count)
            XCTAssertEqual(clip.score.notes.last?.time, Double(count - 1) * gap)
            XCTAssertEqual(clip.kiteScore.notes.map(\.time), clip.score.notes.map(\.time))
            XCTAssertTrue(pen.score.notes.isEmpty)
        }
    }

    func testInvalidSamplesAndReversedClockDoNotStartOrChangeTheLine() throws {
        var pen = StarFreehand()
        let p = SIMD2(0.6, 0.315)
        for bad in [Double.nan, .infinity, -.infinity] {
            XCTAssertNil(pen.trace(SIMD2(bad, p.y), now: 2, aspect: 1, tuning: tuning))
            XCTAssertNil(pen.trace(SIMD2(p.x, bad), now: 2, aspect: 1, tuning: tuning))
            XCTAssertNil(pen.trace(p, now: bad, aspect: 1, tuning: tuning))
            XCTAssertNil(pen.trace(p, now: 2, aspect: bad, tuning: tuning))
        }
        XCTAssertNil(pen.trace(p, now: 2, aspect: 0, tuning: tuning))
        XCTAssertNil(pen.trace(SIMD2(0.5, 0.62), now: 2, aspect: 1, tuning: tuning))
        XCTAssertNil(pen.trace(p, now: 2, aspect: 1, tuning: StarTuning(root: 60, intervals: [])))
        XCTAssertNil(pen.finish())
        let note = try XCTUnwrap(pen.trace(p, now: 9, aspect: 1, tuning: tuning))
        XCTAssertNil(pen.trace(SIMD2(0.1, 0.2), now: 8, aspect: 1, tuning: tuning))
        XCTAssertNil(pen.trace(SIMD2(0.1, 0.2), now: 26, aspect: 1, tuning: tuning))
        XCTAssertEqual(pen.finish()?.score.notes, [note])
    }

    func testLandingAnchorsAndTouchRadiusAvoidTheFiguresAndControls() {
        for aspect in [0.46, 0.75, 1, 1.34, 2.16] {
            let wide = aspect > 1
            let xs = wide ? [0.12, 0.5, 0.88] : [0.2, 0.5, 0.8]
            for (index, world) in StarMovement.allCases.enumerated() {
                let p = StarLanding.point(for: world, aspect: aspect)
                XCTAssertEqual(p, SIMD2(xs[index], wide ? 0.734 : 0.748))
                XCTAssertEqual(StarLanding.hit(p, aspect: aspect), world)
                let shift = SIMD2((index == 2 ? -1.0 : 1.0) / max(1, aspect), 0)
                XCTAssertEqual(StarLanding.hit(p + 0.124 * shift, aspect: aspect), world)
                XCTAssertNil(StarLanding.hit(p + 0.145 * shift, aspect: aspect))
                XCTAssertEqual(StarLanding.hit(p + SIMD2(0, 0.034), aspect: aspect), world)
            }
            for x in 0...100 {
                for y in [0.62, 0.65, 0.80, 0.815] {
                    XCTAssertNil(StarLanding.hit(SIMD2(Double(x) / 100, y), aspect: aspect))
                }
            }
        }
        XCTAssertNil(StarLanding.hit(SIMD2(.nan, 0.748), aspect: 1))
        XCTAssertNil(StarLanding.hit(SIMD2(0.5, 0.748), aspect: .infinity))
        XCTAssertNil(StarLanding.hit(SIMD2(0.5, 0.748), aspect: 0))
    }

    func testFirstTouchDistinguishesKitesFreeSpaceCharactersAndLandingSites() {
        let score = StarScore(notes: [StarNote(x: 0.35, y: 0.26, time: 0, midi: 64,
                                               strength: 0.6, beginsStroke: true)])
        for aspect in [0.46, 2.16] {
            let wide = aspect > 1
            func mode(_ x: Double, _ y: Double) -> MeadowTouch {
                MeadowTouch.start(SIMD2(x, y), aspect: aspect, score: score)
            }
            XCTAssertEqual(mode(0.35, 0.26), .play)
            XCTAssertEqual(mode(0.83, 0.16), .draw)
            XCTAssertEqual(mode(0.86, 0.484), .draw)
            XCTAssertEqual(mode(0.86, 0.485), .lake)
            XCTAssertEqual(mode(0.86, 0.55), .lake)
            XCTAssertEqual(mode(0.86, 0.551), .blank)
            XCTAssertEqual(mode(wide ? 0.47 : 0.41, 0.59), .mie)
            XCTAssertEqual(mode(wide ? 0.56 : 0.71, 0.59), .mou)
            XCTAssertEqual(mode(wide ? 0.24 : 0.13, wide ? 0.50 : 0.53), .mill)
            XCTAssertEqual(mode(0.5, 0.815), .blank)
            XCTAssertEqual(mode(.nan, 0.3), .blank)
            for world in StarMovement.allCases {
                let p = StarLanding.point(for: world, aspect: aspect)
                XCTAssertEqual(mode(p.x, p.y), .visit(world))
            }
        }
    }

    func testEveryProjectedKiteIsPlayableWhereTheWindmillMeetsTheSky() throws {
        for song in SpecimenLibrary.all {
            for time in [0.0, song.totalDuration / 2, song.totalDuration] {
                let score = try XCTUnwrap(StarPhrase(document: song, at: time)).score
                for aspect in [0.46, 0.75, 1, 4.0 / 3, 2.16] {
                    for kite in score.notes {
                        let point = SIMD2(kite.x, kite.y)
                        XCTAssertEqual(MeadowTouch.start(point, aspect: aspect, score: score), .play,
                                       "\(song.title) \(time) \(aspect) \(point)")
                    }
                }
            }
        }
    }

    func testReversingAnExcerptMirrorsPitchesAndIntervalsWithoutMutatingItsSource() throws {
        var pen = StarFreehand()
        for (index, time) in [0.0, 0.3, 0.55, 1.4, 1.6].enumerated() {
            let point = SIMD2(0.17 + Double(index) * 0.15, 0.46 - Double(index) * 0.064)
            XCTAssertNotNil(pen.trace(point, now: time, aspect: 0.46, tuning: tuning))
        }
        let original = pen.score
        let cut = try XCTUnwrap(pen.finish())
        let excerpt = cut.excerpt(1...4)
        let reverse = excerpt.reflection
        XCTAssertTrue(reverse.isValid)
        XCTAssertEqual(reverse.offset, excerpt.offset)
        XCTAssertEqual(reverse.score.notes.first?.time, 0)
        XCTAssertEqual(reverse.score.notes.count, 4)
        let end = try XCTUnwrap(excerpt.score.notes.last).time
        for (forward, backward) in zip(excerpt.score.notes.reversed(), reverse.score.notes) {
            XCTAssertEqual(forward.time + backward.time, end, accuracy: 1e-9)
            XCTAssertEqual(forward.x + backward.x, 1, accuracy: 1e-9)
            XCTAssertEqual(forward.midi, backward.midi)
            XCTAssertEqual(forward.strength, backward.strength)
        }
        for (a, b) in zip(excerpt.score.notes, reverse.reflection.score.notes) {
            XCTAssertEqual(a.time, b.time, accuracy: 1e-9)
            XCTAssertEqual(a.midi, b.midi)
        }
        XCTAssertEqual(cut.score, original)
    }

    func testSavedHandSurvivesSeparateSketchAndRouteEdits() throws {
        let suite = "app.chimmo.synthetic.freehand." + UUID().uuidString
        let store = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { store.removePersistentDomain(forName: suite) }
        let journal = StarJournal(store: store)
        let book = StarBook(store: store)
        book[.jade] = StarMovement.jade.prelude
        XCTAssertNil(journal.hand)
        var pen = StarFreehand()
        pen.trace(SIMD2(0.24, 0.18), now: 1, aspect: 0.46, tuning: tuning)
        pen.trace(SIMD2(0.6, 0.32), now: 1.37, aspect: 0.46, tuning: tuning)
        pen.trace(SIMD2(0.83, 0.16), now: 2, aspect: 0.46, tuning: tuning)
        let source = try XCTUnwrap(pen.finish())
        journal.hand = source
        let edited = source.excerpt(1...2).reflection
        journal.setCut(edited, in: .jade, page: 1)
        journal.save(.atlas(StarAtlas().demonstration))
        let reopened = StarJournal(store: store)
        XCTAssertEqual(reopened.hand, source)
        XCTAssertEqual(reopened.cut(.jade, page: 1, complete: true), edited)
        XCTAssertEqual(StarBook(store: store)[.jade], StarMovement.jade.prelude)
        journal.hand = nil
        XCTAssertNil(reopened.hand)
        XCTAssertEqual(reopened.cut(.jade, page: 1), edited)
        XCTAssertEqual(book[.jade], StarMovement.jade.prelude)
    }
}
