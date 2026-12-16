import Foundation
import XCTest
@testable import Chimmo

final class StarCorrespondenceTests: XCTestCase {
    private var page: StarSuite {
        let cut = StarCut(score: StarMovement.jade.prelude, track: nil, sketch: .jade, offset: 0)
        return StarSuite(source: cut, atlas: StarAtlas(), rail: StarRail(), reef: .prelude)
    }

    func testTwentyDirectionsAreAudibleReversibleAndDoNotSelfTrigger() {
        for start in SuiteScene.allCases {
            for end in SuiteScene.allCases where start != end {
                var score = page
                let original = score.arrangement(aspect: 0.46)
                score.mix.cross(start, to: end)
                let answers = score.arrangement(aspect: 0.46).filter { $0.call != nil }
                XCTAssertFalse(answers.isEmpty, "\(start) to \(end)")
                XCTAssertLessThanOrEqual(answers.count, 8)
                for answer in answers {
                    XCTAssertGreaterThan(answer.note.time, answer.call!.note.time)
                    XCTAssertLessThan(answer.note.time, score.duration)
                    XCTAssertTrue(original.contains { $0.note == answer.call?.note && $0.part == answer.call?.part })
                    XCTAssertNotNil(answer.voiced(score.mix))
                    if end != .lake { XCTAssertEqual(answer.part, end.rawValue) }
                    else { XCTAssertNotEqual(answer.part, answer.call?.part) }
                }
                score.mix.cross(start, to: end)
                XCTAssertEqual(score.mix.threads.first?.contrary, true)
                XCTAssertNotEqual(score.arrangement(aspect: 0.46).filter { $0.call != nil }, answers)
                score.mix.cross(start, to: end)
                XCTAssertEqual(score, page)
                XCTAssertEqual(score.arrangement(aspect: 0.46), original)
            }
        }
    }

    func testCircleIsBoundedPortableAndKeepsItsBeat() throws {
        var score = page
        for i in 0..<5 { score.mix.cross(SuiteScene.allCases[i], to: SuiteScene.allCases[(i + 1) % 5]) }
        let base = score.arrangement(aspect: 0.46)
        XCTAssertLessThanOrEqual(base.compactMap(\.call).count, 40)
        for tempo in [56, 120] {
            var edited = score
            edited.mix.tempo = tempo
            let live = edited.arrangement(aspect: 2.165)
            XCTAssertEqual(live.count, base.count)
            for (a, b) in zip(base, live) {
                XCTAssertEqual(a.note.midi, b.note.midi)
                XCTAssertEqual(a.note.time / score.duration, b.note.time / edited.duration, accuracy: 1e-8)
                XCTAssertTrue((0...1).contains(b.note.strength))
                XCTAssertTrue((36...96).contains(b.note.midi))
            }
            var song = edited.song()
            while song.sectionCount < 8 { song = song.appending(edited) }
            let print = StarImprint(piece: .suite(song, .lake), cut: nil, sun: 0.4, intensity: 0.75, pitch: 0.6)
            guard case .suite(let read, .lake) = StarImprint.read(print.data)?.piece else {
                return XCTFail("Eight linked pages did not round trip")
            }
            XCTAssertEqual(read, song)
            XCTAssertEqual(StarPiece.suite(read,.lake).events(aspect: 2.165), live.compactMap { $0.voiced(edited.mix) })
        }
    }

    func testAThreadCannotOverrideAMutedPart() throws {
        var score = page
        score.mix.cross(.rail, to: .reef)
        let event = try XCTUnwrap(score.arrangement(aspect: 1).first { $0.call != nil })
        score.mix.muted[1] = true
        XCTAssertNil(event.voiced(score.mix))
        XCTAssertTrue(score.arrangement(aspect: 1).allSatisfy { $0.call == nil })
        score.mix.muted[1] = false
        score.mix.muted[2] = true
        XCTAssertNil(event.voiced(score.mix))
        score.mix.cross(.house, to: .reef)
        XCTAssertEqual(score.mix.threads, [SuiteThread(from: .house, to: .reef)])
    }

    func testLakeChoosesAnAudibleSourceAfterFaderAutomation() {
        var score = page
        score.mix.cross(.lake, to: .reef)
        score.mix.levels = [0, 0, 0, 0.78]
        var calls = score.arrangement(aspect: 0.46).compactMap(\.call)
        XCTAssertEqual(calls.count, 8)
        XCTAssertTrue(calls.allSatisfy { $0.part == 3 })
        score.mix.curves[3] = Array(repeating: 0, count: 32)
        score.mix.levels[0] = 0.41
        calls = score.arrangement(aspect: 0.46).compactMap(\.call)
        XCTAssertFalse(calls.isEmpty)
        XCTAssertTrue(calls.allSatisfy { $0.part == 0 })
    }

    func testLegacyMixAndInvalidLinks() throws {
        let data = try PropertyListEncoder().encode(page)
        let dict = try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String:Any])
        let mix = try XCTUnwrap(dict["mix"] as? [String:Any])
        XCTAssertNil(mix["correspondence"])
        let decoded = try PropertyListDecoder().decode(StarSuite.self, from: data)
        XCTAssertTrue(decoded.mix.threads.isEmpty)
        XCTAssertEqual(decoded, page)
        var malformed = decoded
        malformed.mix.correspondence = [SuiteThread(from: .rail, to: .rail)]
        XCTAssertFalse(malformed.isValid)
        malformed.mix.correspondence = [SuiteThread(from: .house, to: .lake), SuiteThread(from: .rail, to: .lake)]
        XCTAssertFalse(malformed.isValid)
    }

    func testLampHandoffIsContinuousAtTheSeamAndLocalToTwoParts() {
        var mix = SuiteMix()
        mix.levels = [0.87, 0.4, 0.87, 0.6]
        mix.passLight(from: 0, to: 2, phase: 0.875)
        for i in 0...32 {
            let t = Double(i) / 32
            let a = mix.volume(0, phase: t)
            let b = mix.volume(2, phase: t)
            XCTAssertEqual(a*a + b*b, 0.87 * 0.87 * 1.0289, accuracy: 1e-9)
            XCTAssertEqual(mix.volume(1, phase: t), 0.4)
            XCTAssertEqual(mix.volume(3, phase: t), 0.6)
        }
        XCTAssertEqual(mix.volume(0, phase: 0.875), 0.87)
        XCTAssertEqual(mix.volume(2, phase: 1.375), 0.87)
        let before = mix
        mix.passLight(from: -1, to: 3, phase: 1)
        mix.passLight(from: 1, to: 1, phase: 1)
        mix.passLight(from: 0, to: 1, phase: .nan)
        XCTAssertEqual(before, mix)
    }
}
