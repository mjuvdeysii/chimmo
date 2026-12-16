import Foundation
import XCTest
@testable import Chimmo

final class FieldStageTests: XCTestCase {
    func testTheTwoQuietScenesHaveNoWeatherBed() throws {
        XCTAssertEqual(FieldVoice.allCases.count, 6)
        for recipe in FieldRecipe.allCases {
            let saved = recipe.scene
            let data = try PropertyListEncoder().encode(saved)
            let copy = try PropertyListDecoder().decode(FieldBookmark.self, from: data)
            XCTAssertEqual(copy, saved)
            XCTAssertEqual(copy.mix?.active.count, 2)
        }
        XCTAssertEqual(FieldRecipe.pond.scene.level, 0)
        XCTAssertEqual(FieldRecipe.embers.scene.level, 0)
        XCTAssertEqual(FieldRecipe.pond.scene.mix?.active, [.insects, .frogs])
        XCTAssertEqual(FieldRecipe.embers.scene.mix?.active, [.insects, .fire])
        XCTAssertNil(FieldBookmark(FieldMix(), weather: .rainBrown, level: 0).mix)
    }

    func testVoiceControlsAreIndependentAndRememberTheLastAudibleLevel() {
        var mix = FieldMix()
        mix.set(.birds, to: 0.35)
        mix.set(.insects, to: .nan)
        mix.set(.drops, to: 2)
        XCTAssertEqual(mix.active, [.birds, .drops])
        mix.toggle(.birds)
        XCTAssertEqual(mix.active, [.drops])
        XCTAssertEqual(mix[.drops], 1)
        mix.toggle(.birds)
        XCTAssertEqual(mix[.birds], 0.35)
        mix.clear()
        XCTAssertFalse(mix.audible)
        mix.toggle(.birds)
        XCTAssertEqual(mix[.birds], 0.35)
    }

    func testEachVoiceSoundsOnItsOwnAndReleasesToDigitalSilence() {
        let rate = 48_000.0
        var signatures = Set<Int>()
        for voice in FieldVoice.allCases {
            var stage = FieldStage()
            var mix = FieldMix()
            mix.set(voice, to: 0.70)
            stage.set(mix.levels, sampleRate: rate)
            var sum = 0.0, side = 0.0, peak = 0.0, previous = 0.0
            var crossings = 0
            for _ in 0..<96_000 {
                let value = stage.sample(dt: 1 / rate)
                sum += value.x * value.x + value.y * value.y
                side += abs(value.x - value.y)
                peak = max(peak, abs(value.x), abs(value.y))
                if previous * value.x < 0 { crossings += 1 }
                previous = value.x
            }
            XCTAssertGreaterThan(sum, 0.25, voice.title)
            XCTAssertLessThan(peak, 0.30, voice.title)
            XCTAssertGreaterThan(side, 1, voice.title)
            signatures.insert(crossings)
            stage.set(.zero, sampleRate: rate)
            XCTAssertTrue(stage.active)
            for _ in 0..<4_801 { _ = stage.sample(dt: 1 / rate) }
            XCTAssertFalse(stage.active)
            XCTAssertEqual(stage.sample(dt: 1 / rate), .zero)
        }
        XCTAssertEqual(signatures.count, FieldVoice.allCases.count)
    }

    func testRapidRetargetingAndFullMixStayFinite() {
        var stage = FieldStage()
        let rate = 44_100.0
        for i in 0..<140 {
            var faders = SIMD8<Double>(repeating: 1)
            if i < 80 { faders[i % 6] = i.isMultiple(of: 3) ? .nan : 0 }
            stage.set(faders, sampleRate: rate)
            for _ in 0..<512 {
                let sample = stage.sample(dt: 1 / rate)
                if !sample.x.isFinite || !sample.y.isFinite || abs(sample.x) > 1 || abs(sample.y) > 1 {
                    return XCTFail("Unbounded field mix")
                }
            }
        }
    }

    func testWhaleCallsHaveDepthAndAQuietInterval() {
        var whales = WhaleSong()
        var low = Double.infinity, high = 0.0, side = 0.0
        for _ in 0..<180 {
            var energy = 0.0
            for _ in 0..<1_600 {
                let n = whales.sample(dt: 1.0 / 16_000)
                energy += n.x*n.x + n.y*n.y
                side += abs(n.x - n.y)
            }
            XCTAssertTrue(energy.isFinite)
            low = min(low, energy)
            high = max(high, energy)
        }
        XCTAssertGreaterThan(side, 100)
        XCTAssertGreaterThan(high, 12)
        XCTAssertLessThan(low, high * 0.0001)
    }
}
