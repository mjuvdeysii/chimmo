import AVFoundation
import XCTest
@testable import Chimmo

final class StarMovieTests: XCTestCase {
    func testPortraitMoviePreservesFractionalFrameAndShortStereoTail() async throws {
        // A fractional last video frame and a deliberately short stereo master.
        let duration = 0.527
        let stereo = (0..<22_000).flatMap { sample -> [Float] in
            let x = Float(sin(Double(sample) * 2 * .pi * 440 / 48_000))
            return [x * 0.24, x * 0.12]
        }
        let url = try await StarMovie.write(duration: duration, render: { time, buffer in
            XCTAssertEqual(CVPixelBufferGetPixelFormatType(buffer), kCVPixelFormatType_32BGRA)
            XCTAssertNotNil(CVPixelBufferGetIOSurface(buffer))
            XCTAssertEqual(CVPixelBufferLockBaseAddress(buffer, []), kCVReturnSuccess)
            defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
            let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(buffer))
            memset(base, time < 0.25 ? 64 : 128, CVPixelBufferGetBytesPerRow(buffer) * CVPixelBufferGetHeight(buffer))
        }, audio: stereo, progress: { _ in })
        defer { StarMovie.remove(url) }

        let asset = AVURLAsset(url: url)
        let pictures = try await asset.loadTracks(withMediaType: .video)
        let sounds = try await asset.loadTracks(withMediaType: .audio)
        let video = try XCTUnwrap(pictures.first)
        let audio = try XCTUnwrap(sounds.first)
        let size = try await video.load(.naturalSize)
        let pictureRange = try await video.load(.timeRange)
        let audioRange = try await audio.load(.timeRange)
        XCTAssertEqual(size, CGSize(width: 720, height: 1280))
        for range in [pictureRange, audioRange] {
            XCTAssertEqual(range.start.seconds, 0, accuracy: 1 / 48_000)
            XCTAssertEqual(range.duration.seconds, duration, accuracy: 1 / 48_000)
        }
        StarMovie.remove(url)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path()))
    }

    func testCancellingDuringRenderDoesNotReturnAPartialMovie() async {
        let export = Task {
            try await StarMovie.write(duration: 1, render: { _, _ in
                withUnsafeCurrentTask { $0?.cancel() }
            }, audio: [], progress: { _ in })
        }
        do {
            let url = try await export.value
            StarMovie.remove(url)
            XCTFail("A cancelled export produced a file")
        } catch {
            XCTAssertTrue(error is CancellationError)
        }
    }
}
