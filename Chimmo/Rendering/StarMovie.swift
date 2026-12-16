import AVFoundation
import Foundation

/// The picture and the stereo master share a 48 kHz clock. Each video frame spans
/// exactly 2,000 samples, independent of how long the GPU takes to paint it.
enum StarMovie {
    static let width = 720
    static let height = 1280
    static let fps = 24
    static let sampleRate = 48_000

    private static let samplesPerFrame = sampleRate / fps
    private static let bytesPerSample = MemoryLayout<Float>.stride * 2
    private static let directoryPrefix = "app.chimmo.star."
    private static let filename = "Fieldscore-Star-Loom.mp4"

    private enum Failure: Error {
        case invalidInput, unsupportedTracks, writer, pixelBuffer, pcm(OSStatus)
    }

    /// The caller must finish all writes to the BGRA surface before returning from
    /// render. A successful file belongs to the caller until the share sheet closes.
    static func write(
        duration: Double,
        render: @escaping @Sendable (_ seconds: Double, _ buffer: CVPixelBuffer) throws -> Void,
        audio: [Float],
        progress: @escaping @Sendable (Double) -> Void
    ) async throws -> URL {
        try Task.checkCancellation()
        guard let length = Int(exactly: (duration * Double(sampleRate)).rounded()),
              length > 0, length <= Int.max / 2, audio.count.isMultiple(of: 2) else {
            throw Failure.invalidInput
        }

        let directory = URL.temporaryDirectory.appending(path: directoryPrefix + UUID().uuidString, directoryHint: .isDirectory)
        let url = directory.appending(path: filename)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        do {
            let writer = try AVAssetWriter(url: url, fileType: .mp4)
            writer.movieTimeScale = CMTimeScale(sampleRate)
            defer {
                if writer.status == .writing { writer.cancelWriting() }
            }

            let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
                AVVideoCodecKey: AVVideoCodecType.h264,
                AVVideoWidthKey: width,
                AVVideoHeightKey: height,
                AVVideoColorPropertiesKey: [
                    AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                    AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                    AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2
                ],
                AVVideoCompressionPropertiesKey: [
                    AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                    AVVideoAverageBitRateKey: 7_500_000,
                    AVVideoExpectedSourceFrameRateKey: fps,
                    AVVideoMaxKeyFrameIntervalKey: 2 * fps
                ]
            ])
            video.mediaTimeScale = CMTimeScale(sampleRate)
            let surfaces = AVAssetWriterInputPixelBufferAdaptor(
                assetWriterInput: video,
                sourcePixelBufferAttributes: [
                    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                    kCVPixelBufferWidthKey as String: width,
                    kCVPixelBufferHeightKey as String: height,
                    kCVPixelBufferIOSurfacePropertiesKey as String: [:],
                    kCVPixelBufferMetalCompatibilityKey as String: true
                ]
            )
            let format = try pcmFormat()
            let sound = AVAssetWriterInput(mediaType: .audio, outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: sampleRate,
                AVNumberOfChannelsKey: 2,
                AVEncoderBitRateKey: 192_000
            ], sourceFormatHint: format)
            guard writer.canAdd(video) else { throw Failure.unsupportedTracks }
            writer.add(video)
            guard writer.canAdd(sound) else { throw Failure.unsupportedTracks }
            writer.add(sound)
            guard writer.startWriting() else { throw writer.error ?? Failure.writer }
            writer.startSession(atSourceTime: .zero)
            guard let pool = surfaces.pixelBufferPool else { throw Failure.pixelBuffer }

            // Respect backpressure independently. Blocking on a single input can
            // deadlock a muxer waiting for the other track to advance.
            var pictureTime = 0
            var soundTime = 0
            while pictureTime < length || soundTime < length {
                try Task.checkCancellation()
                guard writer.status == .writing else { throw writer.error ?? Failure.writer }
                var advanced = false
                if pictureTime < length && video.isReadyForMoreMediaData {
                    try autoreleasepool {
                        var buffer: CVPixelBuffer?
                        guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer) == kCVReturnSuccess,
                              let buffer else { throw Failure.pixelBuffer }
                        try render(Double(pictureTime) / Double(sampleRate), buffer)
                        try Task.checkCancellation()
                        guard surfaces.append(buffer, withPresentationTime: time(pictureTime)) else {
                            throw writer.error ?? Failure.writer
                        }
                    }
                    pictureTime += samplesPerFrame
                    if pictureTime >= length { video.markAsFinished() }
                    progress(0.99 * Double(min(length, pictureTime)) / Double(length))
                    advanced = true
                }
                if soundTime < length && sound.isReadyForMoreMediaData {
                    let count = min(samplesPerFrame, length - soundTime)
                    try autoreleasepool {
                        let packet = try pcmSamples(audio, format: format, start: soundTime, count: count)
                        guard sound.append(packet) else { throw writer.error ?? Failure.writer }
                    }
                    soundTime += count
                    if soundTime == length { sound.markAsFinished() }
                    advanced = true
                }
                if !advanced { try await Task.sleep(for: .milliseconds(3)) }
            }
            try Task.checkCancellation()
            writer.endSession(atSourceTime: time(length))
            await writer.finishWriting()
            try Task.checkCancellation()
            guard writer.status == .completed else { throw writer.error ?? Failure.writer }
            progress(1)
            return url
        } catch {
            remove(url)
            throw error
        }
    }

    static func remove(_ url: URL) {
        let directory = url.deletingLastPathComponent()
        guard url.lastPathComponent == filename,
              directory.lastPathComponent.hasPrefix(directoryPrefix),
              directory.deletingLastPathComponent().standardizedFileURL == URL.temporaryDirectory.standardizedFileURL else { return }
        try? FileManager.default.removeItem(at: directory)
    }

    private static func time(_ sample: Int) -> CMTime {
        CMTime(value: CMTimeValue(sample), timescale: CMTimeScale(sampleRate))
    }

    private static func pcmFormat() throws -> CMAudioFormatDescription {
        var stream = AudioStreamBasicDescription(
            mSampleRate: Double(sampleRate),
            mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kAudioFormatFlagsNativeFloatPacked,
            mBytesPerPacket: UInt32(bytesPerSample),
            mFramesPerPacket: 1,
            mBytesPerFrame: UInt32(bytesPerSample),
            mChannelsPerFrame: 2,
            mBitsPerChannel: 32,
            mReserved: 0
        )
        var format: CMAudioFormatDescription?
        let status = CMAudioFormatDescriptionCreate(
            allocator: kCFAllocatorDefault, asbd: &stream, layoutSize: 0, layout: nil,
            magicCookieSize: 0, magicCookie: nil, extensions: nil, formatDescriptionOut: &format
        )
        guard status == noErr, let format else { throw Failure.pcm(status) }
        return format
    }

    /// Copy only one packet. The writer may retain it after the source array's
    /// unsafe pointer has expired. Pad a short master with silence at its tail.
    private static func pcmSamples(
        _ audio: [Float], format: CMAudioFormatDescription, start: Int, count: Int
    ) throws -> CMSampleBuffer {
        let length = count * bytesPerSample
        var block: CMBlockBuffer?
        var status = CMBlockBufferCreateWithMemoryBlock(
            allocator: kCFAllocatorDefault, memoryBlock: nil, blockLength: length,
            blockAllocator: kCFAllocatorDefault, customBlockSource: nil,
            offsetToData: 0, dataLength: length, flags: 0, blockBufferOut: &block
        )
        guard status == noErr, let block else { throw Failure.pcm(status) }

        let copySize = min(count, max(0, audio.count / 2 - start)) * bytesPerSample
        if copySize > 0 {
            status = try audio.withUnsafeBytes { bytes in
                guard let base = bytes.baseAddress else { throw Failure.invalidInput }
                return CMBlockBufferReplaceDataBytes(
                    with: base.advanced(by: start * bytesPerSample),
                    blockBuffer: block, offsetIntoDestination: 0, dataLength: copySize
                )
            }
            guard status == noErr else { throw Failure.pcm(status) }
        }
        if copySize < length {
            status = CMBlockBufferFillDataBytes(
                with: 0, blockBuffer: block, offsetIntoDestination: copySize, dataLength: length - copySize
            )
            guard status == noErr else { throw Failure.pcm(status) }
        }
        var samples: CMSampleBuffer?
        status = CMAudioSampleBufferCreateReadyWithPacketDescriptions(
            allocator: kCFAllocatorDefault, dataBuffer: block, formatDescription: format,
            sampleCount: count, presentationTimeStamp: time(start),
            packetDescriptions: nil, sampleBufferOut: &samples
        )
        guard status == noErr, let samples else { throw Failure.pcm(status) }
        return samples
    }
}
