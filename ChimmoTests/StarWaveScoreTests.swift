import Foundation
import XCTest
@testable import Chimmo

final class StarWaveScoreTests: XCTestCase {
    private func page(tempo: Int, level: Double) -> StarSuite {
        let source = StarCut(score: StarMovement.jade.prelude, track: nil, sketch: nil, offset: 0)
        var work = StarSuite(source: source, atlas: StarAtlas(), rail: StarRail(), reef: .prelude)
        work.mix.tempo = tempo
        work.mix.levels = [0, 0, 0, level]
        work.mix.bloom = [0, 0, 0, 1]
        return work
    }

    private func audio(_ work: StarSuite) async throws -> Data {
        let url = try await StarInstrument.wave(work) { _ in }
        defer { StarInstrument.removeWave(url) }
        return try Data(contentsOf: url)
    }

    private func offset(_ seconds: Double) -> Int {
        44 + 6 * Int((seconds * 48_000).rounded())
    }

    private func peak(_ bytes: Data, at offset: Int) -> Int {
        var largest = 0
        for i in stride(from: offset, to: offset + 24_000, by: 6) {
            let low = Int(bytes[i]) + (Int(bytes[i + 1]) << 8)
            let high = Int(Int8(bitPattern: bytes[i + 2])) << 16
            largest = max(largest, abs(high + low))
        }
        return largest
    }

    func testMixedTemposKeepTheRestAndPreviousDecayWhenOpenedInTheMiddle() async throws {
        let intro = page(tempo: 120, level: 1)
        let rest = page(tempo: 107, level: 0)
        let quiet = page(tempo: 97, level: 0.04)
        let score = intro.appending(rest).appending(quiet).selecting(1)
        let bytes = try await audio(score)
        let final = intro.duration + rest.duration
        let expected = offset(final + quiet.duration) + 112_800 * 6
        guard bytes.count == expected else { return XCTFail("Unexpected score length") }
        let attack = peak(bytes, at: 44)
        XCTAssertGreaterThan(peak(bytes, at: offset(intro.duration)), 0)
        XCTAssertEqual(peak(bytes, at: offset(intro.duration + 3)), 0)
        let closing = peak(bytes, at: offset(final))
        XCTAssertGreaterThan(closing, 0)
        XCTAssertLessThan(closing, attack / 8)
        XCTAssertTrue(bytes.suffix(6).allSatisfy { $0 == 0 })
    }

    func testFractionalFramesDoNotDriftAcrossEightSections() async throws {
        let theme = page(tempo: 113, level: 0.72)
        let rest = page(tempo: 113, level: 0)
        var score = theme
        for _ in 1..<7 { score = score.appending(rest) }
        score = score.appending(theme)
        let bytes = try await audio(score)
        let expected = offset(8 * theme.duration) + 112_800 * 6
        guard bytes.count == expected else { return XCTFail("Drift in eight-section duration") }
        let end = offset(7 * theme.duration)
        XCTAssertEqual(bytes[44..<(44 + 24_000)], bytes[end..<(end + 24_000)])
    }

    func testExplicitRepeatPreservesTheOriginalSinglePageMaster() async throws {
        let theme = page(tempo: 120, level: 0.64)
        let solo = try await audio(theme)
        let pair = try await audio(theme.appending(theme))
        XCTAssertEqual(solo, pair)
    }

    func testCancellationDuringPackingAndSilentScoresReturnNoFile() async throws {
        let rest = page(tempo: 120, level: 0)
        do {
            _ = try await audio(rest.appending(rest))
            XCTFail("All-rest score should be silent")
        } catch StarInstrument.WaveFailure.silent {}
        let music = rest.appending(page(tempo: 120, level: 1))
        let task = Task {
            try await StarInstrument.wave(music) { fraction in
                if fraction > 0.9 { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }
        do {
            let url = try await task.value
            StarInstrument.removeWave(url)
            XCTFail("Cancellation cannot publish a partial file")
        } catch is CancellationError {}
    }
}
