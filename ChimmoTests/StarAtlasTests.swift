import XCTest
@testable import Chimmo

final class StarAtlasTests: XCTestCase {
    func testEveryChartSupportsHintsReverseAndReplay() throws {
        var atlas = StarAtlas()
        for index in StarAtlas.charts.indices {
            XCTAssertEqual(atlas.index, index)
            XCTAssertTrue(atlas.isValid)
            XCTAssertTrue(atlas.demonstration.isValid)
            for aspect in [0.46, 0.56, 1, 2.16] {
                for i in atlas.chart.stars.indices {
                    XCTAssertEqual(atlas.hit(atlas.center(i, aspect: aspect), aspect: aspect), i)
                }
            }
            for _ in atlas.chart.route {
                let node = try XCTUnwrap(atlas.suggestion)
                XCTAssertTrue(atlas.visit(node))
                XCTAssertTrue(atlas.isValid)
            }
            XCTAssertTrue(atlas.isSolved)
            XCTAssertNil(atlas.suggestion)
            XCTAssertTrue(atlas.remaining.isEmpty)
            let events = atlas.events(aspect: 0.5)
            XCTAssertEqual(events.first?.time, 0)
            XCTAssertEqual(events.map(\.time).sorted(), events.map(\.time))
            XCTAssertLessThan(events.last?.time ?? .infinity, atlas.duration)
            atlas.undo()
            XCTAssertNotNil(atlas.suggestion)
            XCTAssertFalse(atlas.isSolved)
            atlas.reset()
            for node in atlas.chart.route.reversed() { XCTAssertTrue(atlas.visit(node)) }
            XCTAssertTrue(atlas.isSolved)
            atlas.advance()
        }
        XCTAssertEqual(atlas, StarAtlas())
    }

    func testCannotReuseAnEdgeOrCompleteFromAnEvenVertexWithTwoOddVertices() {
        var atlas = StarAtlas()
        XCTAssertFalse(atlas.visit(-1))
        XCTAssertTrue(atlas.visit(1))
        XCTAssertNil(atlas.suggestion)
        atlas.undo()
        XCTAssertTrue(atlas.visit(2))
        XCTAssertTrue(atlas.visit(1))
        XCTAssertFalse(atlas.visit(2))
        XCTAssertFalse(atlas.visit(5))
        XCTAssertEqual(atlas.path, [2, 1])
        XCTAssertEqual(atlas.suggestion, 0)
    }

    func testIndependentAttemptsCompletedRoutesAndArrangements() throws {
        let suite = "app.chimmo.synthetic." + UUID().uuidString
        let store = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { store.removePersistentDomain(forName: suite) }
        let journal = StarJournal(store: store)
        journal.select(2, in: .jade)
        XCTAssertEqual(journal.page(.jade), 1)
        let atlas = StarAtlas().demonstration
        journal.save(.atlas(atlas))
        journal.save(.atlas(StarAtlas()))
        XCTAssertEqual(journal.unlocked(.jade), 2)
        XCTAssertEqual(journal.unlocked(.apricot), 1)
        XCTAssertTrue(journal.atlas(1).isEmpty)
        let composition = try XCTUnwrap(journal.take(.jade, page: 1))
        XCTAssertEqual(composition.events(aspect: 1), atlas.events(aspect: 1))
        var rail = StarRail()
        for _ in 0..<50 where !rail.isSolved {
            let p = try XCTUnwrap(rail.hint(aspect: 1))
            rail.tap(x: p.x, y: p.y, aspect: 1)
        }
        journal.save(.rail(rail))
        XCTAssertEqual(journal.unlocked(.apricot), 2)
        XCTAssertNotNil(journal.take(.apricot, page: 1))
        var reef = StarReef()
        reef.transplant(composition.events(aspect: 1))
        journal.select(3, in: .iris)
        journal.save(.reef(reef))
        let reopened = StarJournal(store: store)
        XCTAssertEqual(reopened.reef(1), .seed)
        XCTAssertEqual(reopened.reef(reopened.page(.iris)), reef)
        XCTAssertFalse(reef.isEmpty)
        XCTAssertTrue(reef.isValid)
    }

    func testEachActHasADistinctFiniteStereoVoice() {
        let voices = [StarTone.chime, .wood, .glass, .porcelain].map {
            StarInstrument.samples(events: [(0, 64, 0.2, 0.7)], duration: 0.15, tone: $0)
        }
        for (index, signal) in voices.enumerated() {
            XCTAssertTrue(signal.allSatisfy { $0.isFinite && abs($0) < 1 })
            XCTAssertTrue(signal.contains { abs($0) > 0.01 })
            XCTAssertFalse(voices.prefix(index).contains(signal))
        }
    }
}
