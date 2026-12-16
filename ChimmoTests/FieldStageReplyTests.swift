import Foundation
import XCTest
@testable import Chimmo

final class FieldStageReplyTests: XCTestCase {
    private static let archive: FieldArchive = {
        #if SWIFT_PACKAGE
        FieldArchive(url: Bundle.module.url(forResource: "FieldAtlas", withExtension: "wav"))
        #else
        FieldArchive.shared
        #endif
    }()

    func testAnInvitationOnTheOpeningFrameDoesNotReorderTheLandscape() {
        let archive = Self.archive
        XCTAssertTrue(archive.available)
        let rate = 12_000
        let dt = 1.0 / Double(rate)
        for source in 4...9 {
            var regular = FieldReel(), quiet = FieldReel(), loud = FieldReel()
            quiet.invite(0.12)
            loud.invite(1.0)
            var low = 0.0, high = 0.0
            var first = Int.max
            for i in 0..<(rate * 12) {
                let resident = regular.sample(source, from: archive, dt: dt, seed: 0xbeef)
                let b = loud.sample(source, from: archive, dt: dt, seed: 0xbeef) - resident
                if i == 0 { XCTAssertEqual(b, .zero) }
                if i < rate / 4 {
                    let a = quiet.sample(source, from: archive, dt: dt, seed: 0xbeef) - resident
                    low += a.x * a.x + a.y * a.y
                    high += b.x * b.x + b.y * b.y
                    if first == Int.max, max(abs(b.x), abs(b.y)) > 0.001 { first = i }
                }
                // Even the longest wolf call has ended. Check subsequent
                // phrases and joins, not only the first patch of silence.
                if i >= rate * 4, b != .zero {
                    return XCTFail("Invitation displaced recording \(source) at frame \(i)")
                }
            }
            XCTAssertGreaterThan(first, 0)
            XCTAssertLessThan(first, rate / 10)
            XCTAssertGreaterThan(low, 0.005)
            XCTAssertGreaterThan(high, 2.0 * low)
        }
    }

    func testAWaitingCallAtAHandoffSurvivesAnOutgoingReply() {
        let tape = Self.archive
        let dt = 1.0 / 16_000
        var stage = FieldStage()
        stage.assign(SIMD8(6, 1, 2, 3, 4, 5, 0, 0))
        stage.set(SIMD8(1, 0, 0, 0, 0, 0, 0, 0), sampleRate: 16_000)
        stage.invite(0, strength: 0.8)
        for _ in 0..<2_400 { _ = stage.sample(dt: dt, archive: tape) }
        stage.assign(SIMD8(8, 1, 2, 3, 4, 5, 0, 0))
        var asked = stage
        asked.invite(0, strength: 0.9)
        var answer = 0.0
        for i in 0..<5_000 {
            let delta = asked.sample(dt: dt, archive: tape) - stage.sample(dt: dt, archive: tape)
            if i < 900 && delta != .zero { return XCTFail("Outgoing owl was retriggered") }
            answer += delta.x * delta.x + delta.y * delta.y
        }
        XCTAssertGreaterThan(answer, 0.05)
    }

    func testAChimeBetweenOwlCallsDoesNotResumeTheOldAnswer() {
        let tape = Self.archive
        let dt = 1.0 / 16_000
        let owl = SIMD8<Int32>(0, 1, 2, 3, 6, 5, 0, 0)
        let chime = SIMD8<Int32>(0, 1, 2, 3, 4, 5, 0, 0)
        var stage = FieldStage()
        stage.assign(owl)
        stage.set(SIMD8(0, 0, 0, 0, 1, 0, 0, 0), sampleRate: 16_000)
        stage.invite(4, strength: 0.8)
        for _ in 0..<1_600 { _ = stage.sample(dt: dt, archive: tape) }
        stage.assign(chime)
        for _ in 0..<2_400 { _ = stage.sample(dt: dt, archive: tape) }
        stage.assign(owl)
        var asked = stage
        asked.invite(4, strength: 1)
        var energy = 0.0
        for _ in 0..<4_800 {
            let difference = asked.sample(dt: dt, archive: tape) - stage.sample(dt: dt, archive: tape)
            energy += difference.x * difference.x + difference.y * difference.y
        }
        XCTAssertGreaterThan(energy, 0.05)
    }

    func testCancellingTheOnlySoundingHandoffDeliversOtherWaitingCallsImmediately() {
        let tape = Self.archive
        let dt = 1.0 / 16_000
        var stage = FieldStage()
        stage.assign(SIMD8(6, 1, 2, 3, 4, 5, 0, 0))
        stage.set(SIMD8(0.5, 0, 0, 0, 0, 0, 0, 0), sampleRate: 16_000)
        stage.invite(0, strength: 0.8)
        for _ in 0..<1_600 { _ = stage.sample(dt: dt, archive: tape) }
        var reference = stage
        stage.assign(SIMD8(9, 8, 2, 3, 4, 5, 0, 0))
        stage.invite(1, strength: 0.9)
        let final = SIMD8<Int32>(6, 8, 2, 3, 4, 5, 0, 0)
        stage.assign(final)
        reference.assign(final)
        reference.invite(1, strength: 0.9)
        let levels = SIMD8<Double>(0.5, 0.8, 0, 0, 0, 0, 0, 0)
        stage.set(levels, sampleRate: 16_000)
        reference.set(levels, sampleRate: 16_000)
        for i in 0..<4_800 {
            if stage.sample(dt: dt, archive: tape) != reference.sample(dt: dt, archive: tape) {
                return XCTFail("Cancelled release lost the other lane's call at frame \(i)")
            }
        }
    }

    func testStrongestRecordedCallSurvivesOverlappingInvitationsDuringHandoff() {
        let tape = Self.archive
        let dt = 1.0 / 16_000
        var stage = FieldStage()
        stage.set(SIMD8(0.7, 0, 0, 0, 0, 0, 0, 0), sampleRate: 16_000)
        for _ in 0..<1_600 { _ = stage.sample(dt: dt, archive: tape) }
        stage.assign(SIMD8(6, 1, 2, 3, 4, 5, 0, 0))
        stage.invite(0, strength: 0.91)
        var reference = stage
        stage.invite(0, strength: 0.15)
        for i in 0..<4_800 {
            if stage.sample(dt: dt, archive: tape) != reference.sample(dt: dt, archive: tape) {
                return XCTFail("A weaker overlapping call took over at frame \(i)")
            }
        }
    }

    func testUnchangedAndCancelledReadersKeepTheirRunningCalls() {
        let tape = Self.archive
        let dt = 1.0 / 16_000
        let cast = SIMD8<Int32>(6, 8, 2, 3, 4, 5, 0, 0)
        var stage = FieldStage()
        stage.assign(cast)
        stage.set(SIMD8(0.5, 0.6, 0, 0, 0, 0, 0, 0), sampleRate: 16_000)
        stage.invite(0, strength: 0.8)
        stage.invite(1, strength: 0.6)
        for _ in 0..<1_600 { _ = stage.sample(dt: dt, archive: tape) }
        var reference = stage
        stage.assign(SIMD8(9, 8, 2, 3, 4, 5, 0, 0))
        stage.assign(cast)
        stage.assign(SIMD8(6, 8, 7, 3, 4, 5, 0, 0))
        for i in 0..<4_800 {
            if stage.sample(dt: dt, archive: tape) != reference.sample(dt: dt, archive: tape) {
                return XCTFail("A reader restarted at frame \(i)")
            }
        }
    }

    func testCancellingALaneChangeKeepsItsGainAndNoReturnLeaksIntoSilence() {
        let dt = 1.0 / 16_000
        var stage = FieldStage()
        let cast = SIMD8<Int32>(0, 1, 2, 3, 4, 5, 0, 0)
        let replacement = SIMD8<Int32>(0, 1, 2, 6, 4, 5, 0, 0)
        stage.set(SIMD8(0, 0, 0, 1, 0, 0, 0, 0), sampleRate: 16_000)
        stage.place(SIMD8(0, 0, 0, 0.7, 0, 0, 0, 0), distance: .init(repeating: 0.72), sampleRate: 16_000)
        for _ in 0..<4_800 { _ = stage.sample(dt: dt) }
        stage.assign(replacement)
        for _ in 0..<720 { _ = stage.sample(dt: dt) }
        var cancelled = stage
        cancelled.assign(cast)
        let jump = stage.sample(dt: dt) - cancelled.sample(dt: dt)
        XCTAssertLessThan(abs(jump.x) + abs(jump.y), 0.0007)

        // A recording-only source without a supplied archive is silent.
        // It must not inherit the previous lane's head shadow or room.
        for _ in 0..<224 { _ = stage.sample(dt: dt) }
        for _ in 0..<400 { XCTAssertEqual(stage.sample(dt: dt), .zero) }
    }

    func testBowedRimBrightensAfterContactAsTheMalletPartialsFade() {
        for tone in [StarTone.glass, .chime, .wood] {
            var instrument = StarResonator()
            instrument.strike(midi: 69, pan: 0, strength: 0.81, tone: tone)
            var previous = 0.0
            func colour(_ count: Int) -> Double {
                var energy = 0.0, distance = 0.0
                for _ in 0..<count {
                    let pair = instrument.sample(dt: 1.0 / 48_000)
                    let mid = (pair.x + pair.y) * 0.5
                    let step = mid - previous
                    energy += mid * mid
                    distance += step * step
                    previous = mid
                }
                return distance / energy
            }
            _ = colour(480)
            let attack = colour(2400)
            let body = colour(4320)
            if tone == .glass {
                XCTAssertGreaterThan(body, attack * 1.10)
            } else {
                XCTAssertLessThan(body, attack * 0.85)
            }
        }
    }
}
