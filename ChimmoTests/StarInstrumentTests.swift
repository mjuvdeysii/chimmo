import XCTest
@testable import Chimmo

final class StarInstrumentTests: XCTestCase {
    func testOfflineTimingAndTouchResponse() {
        func note(_ strength: Double) -> [Float] {
            StarInstrument.samples(events: [(0.125, 69, -1, strength)], duration: 2.5)
        }
        let forte = note(0.94)
        XCTAssertEqual(forte.count, 240_000)
        XCTAssertTrue(forte.prefix(12_000).allSatisfy { $0 == 0 })
        XCTAssertTrue(forte.allSatisfy { $0.isFinite && abs($0) < 1 })
        XCTAssertEqual(forte.last, 0)
        func energy(_ samples: [Float], offset: Int) -> Float {
            stride(from: offset, to: offset + 3840, by: 2).reduce(0) { $0 + samples[$1] * samples[$1] }
        }
        let left = energy(forte, offset: 12_000)
        XCTAssertGreaterThan(left, 1)
        XCTAssertGreaterThan(left, 3 * energy(forte, offset: 12_001))
        XCTAssertGreaterThan(left, 3 * energy(note(0.16), offset: 12_000))
        XCTAssertLessThan(energy(forte, offset: 216_000), left * 1e-5)
    }

    func testRimPartialGivesWayToTheString() {
        var bank = StarResonator()
        bank.strike(midi: 69, pan: 0, strength: 0.9)
        let signal = (0..<28_800).map { _ in bank.sample(dt: 1.0 / 48_000).x }
        func magnitude(_ hz: Double, start: Int) -> Double {
            var real = 0.0, imaginary = 0.0
            for i in 0..<4800 {
                let window = 0.5 - 0.5 * cos(Double(i) * 2 * .pi / 4800)
                let phase = Double(i) * 2 * .pi * hz / 48_000
                let value = signal[start + i] * window
                real += value * cos(phase)
                imaginary += value * sin(phase)
            }
            return hypot(real, imaginary)
        }
        let early = magnitude(1212, start: 0) / magnitude(440, start: 0)
        let late = magnitude(1212, start: 24_000) / magnitude(440, start: 24_000)
        XCTAssertGreaterThan(early, 0.04)
        XCTAssertLessThan(early, 0.20)
        XCTAssertLessThan(late, early * 0.05)
    }

    func testRenderOrderSanitizationAndInvalidDuration() {
        let first = (0.0, Int.max, Double.nan, Double.infinity)
        let second = (0.022, Int.min, 0.75, 0.6)
        let sequence = StarInstrument.samples(events: [second, (.nan, 60, 0, 1), first], duration: 0.1)
        XCTAssertEqual(sequence, StarInstrument.samples(events: [first, second], duration: 0.1))
        XCTAssertTrue(sequence.allSatisfy(\.isFinite))
        XCTAssertTrue(StarInstrument.samples(events: [first], duration: .infinity).isEmpty)
    }

    func testVoiceReleaseAndReentryAtCommonRates() {
        for rate in [22_050.0, 44_100, 48_000, 96_000] {
            var bank = StarResonator()
            for key in 36...96 { bank.strike(midi: key, pan: 0, strength: 0.8) }
            XCTAssertTrue(bank.isActive)
            bank.damp()
            for _ in 0..<Int(rate * 0.035) { _ = bank.sample(dt: 1 / rate) }
            XCTAssertFalse(bank.isActive)
            bank.strike(midi: 60, pan: 0.5, strength: 0.84)
            XCTAssertEqual(bank.sample(dt: 1 / rate), .zero)
            XCTAssertNotEqual(bank.sample(dt: 1 / rate), .zero)
            bank.clear()
            XCTAssertEqual(bank.sample(dt: 1 / rate), .zero)
        }
    }

    func testScheduledReplyCannotStartAClosedInstrument() {
        let router = HalfDuplexAudioRouter()
        let synth = FeltPianoSynth(router: router)
        XCTAssertNil(synth.playStar(midi: 64, pan: 0, strength: 0.6, continuing: nil, direct: false))
        synth.silenceAll()
        XCTAssertNil(synth.playStar(midi: 64, pan: 0, strength: 0.6, continuing: 0, direct: false))
        XCTAssertEqual(router.currentMode, .idle)
    }
}
