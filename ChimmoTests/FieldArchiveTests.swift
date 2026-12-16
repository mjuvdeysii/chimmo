import Foundation
import XCTest
@testable import Chimmo

final class FieldArchiveTests: XCTestCase {
    private static let archive: FieldArchive = {
        #if SWIFT_PACKAGE
        FieldArchive(url: Bundle.module.url(forResource: "FieldAtlas", withExtension: "wav"))
        #else
        FieldArchive.shared
        #endif
    }()

    func testMasterAndAllEditPointsAreInBounds() {
        XCTAssertTrue(Self.archive.available)
        XCTAssertFalse(FieldArchive(url: nil).available)
        XCTAssertEqual(FieldIndex.starts.count, 19)
        XCTAssertEqual(FieldIndex.cuts.count, 92)
        var cursor = 0
        for cut in FieldIndex.cuts {
            XCTAssertEqual(cut.x, cursor)
            cursor += cut.y
        }
        XCTAssertEqual(cursor, FieldIndex.frames)
    }

    func testSixLanesAllowMixingAcrossFamiliesAndProtectSoundingNeighbours() throws {
        var mix = FieldMix.wilderness
        for sound in [FieldSound.owl, .birds, .drops, .springs, .ice, .bells] {
            let voice = try XCTUnwrap(mix.place(sound))
            mix.set(voice, to: sound == .ice ? 0.35 : 0.7)
        }
        let old = mix
        XCTAssertNil(mix.place(.wolves))
        XCTAssertEqual(mix, old)
        let lane = try XCTUnwrap(mix.lane(.ice))
        mix.toggle(lane)
        XCTAssertEqual(mix.place(.wolves), lane)
        mix.toggle(lane)
        XCTAssertEqual(mix[lane], 0.62)
        mix.toggle(lane)
        XCTAssertEqual(mix.place(.ice), lane)
        mix.toggle(lane)
        XCTAssertEqual(mix, old)
    }

    func testBookmarkedScenesIncludeTheSoundCastAndRejectDuplicates() throws {
        for scene in WildScene.allCases {
            let saved = scene.scene
            let original = try XCTUnwrap(saved.mix)
            XCTAssertEqual(original.active.count, 2)
            let print = StarImprint(piece: .meadow(StarScore()), cut: nil, sun: 0.5, intensity: 0.7,
                                    pitch: 0.1, habitat: saved)
            let read = try XCTUnwrap(StarImprint.read(print.data)?.habitat)
            XCTAssertEqual(read, saved)
            XCTAssertEqual(read.mix?.sources, original.sources)
        }
        let old = FieldRecipe.spring.scene
        XCTAssertNil(old.sounds)
        XCTAssertEqual(old.mix?.sources, FieldMix().sources)
        let source = try PropertyListEncoder().encode(WildScene.ice.scene)
        var record = try XCTUnwrap(PropertyListSerialization.propertyList(from: source, format: nil) as? [String: Any])
        for bad in [[1, 2], [2, 2, 4, 5, 6, 10], [0, 1, 2, 3, 4, 12]] {
            record["sounds"] = bad
            let data = try PropertyListSerialization.data(fromPropertyList: record, format: .binary, options: 0)
            let copy = try? PropertyListDecoder().decode(FieldBookmark.self, from: data)
            XCTAssertNil(copy?.mix)
        }
    }

    func testEverySourceReachesBothEarsAndReleasesWithoutAClick() {
        let tape = Self.archive
        XCTAssertTrue(tape.available)
        var signatures = Set<Int>()
        for sound in FieldSound.allCases {
            var mix = FieldMix.wilderness
            guard let voice = mix.place(sound) else { return XCTFail() }
            mix.set(voice, to: 0.68)
            var stage = FieldStage()
            stage.assign(mix.sources)
            stage.set(mix.levels, sampleRate: 44_100)
            var left = 0.0, right = 0.0, width = 0.0, peak = 0.0
            var sign = 0.0, crossings = 0
            for _ in 0..<88_200 {
                let value = stage.sample(dt: 1 / 44_100, archive: tape)
                peak = max(peak, abs(value.x), abs(value.y))
                left += value.x * value.x
                right += value.y * value.y
                width += abs(value.x - value.y)
                if sign * value.x < 0 { crossings += 1 }
                sign = value.x
            }
            XCTAssertGreaterThan(min(left, right), 0.2, sound.title)
            XCTAssertGreaterThan(width, 1, sound.title)
            XCTAssertLessThan(peak, 0.25, sound.title)
            signatures.insert(crossings)
            stage.set(.zero, sampleRate: 44_100)
            for _ in 0..<4_500 { _ = stage.sample(dt: 1 / 44_100, archive: tape) }
            XCTAssertEqual(stage.sample(dt: 1 / 44_100, archive: tape), .zero)
            XCTAssertFalse(stage.active)
        }
        XCTAssertEqual(signatures.count, 12)
    }

    func testChangingAllSixPartsMidPhraseStaysBoundedAndHonoursRateChanges() {
        let tape = Self.archive
        for rate in [16_000.0, 44_100, 48_000, 96_000] {
            var stage = FieldStage()
            stage.set(SIMD8(repeating: 1), sampleRate: rate)
            var peak = 0.0
            for step in 0..<20 {
                var ids = SIMD8<Int32>.zero
                for i in 0..<6 { ids[i] = Int32((i + step) % 12) }
                stage.assign(ids)
                stage.invite(step % 6, strength: 1)
                for _ in 0..<Int(rate * (step < 10 ? 0.045 : 0.21)) {
                    let pair = stage.sample(dt: 1 / rate, archive: tape)
                    guard pair.x.isFinite && pair.y.isFinite else { return XCTFail() }
                    peak = max(peak, abs(pair.x), abs(pair.y))
                }
            }
            XCTAssertGreaterThan(peak, 0.02)
            XCTAssertLessThan(peak, 0.75)
        }
    }
}
