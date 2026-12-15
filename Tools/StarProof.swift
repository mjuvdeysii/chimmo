// At the repository root, build with the macOS SDK. Only synthetic preludes are used.
// out=$(mktemp -d /tmp/chimmo-stars.XXXXXX)
// xcrun --sdk macosx swiftc -O -target arm64-apple-macos14.0 Shared/Tidestone{Models,PrintCanvas}.swift Chimmo/Domain/StarScore.swift \
//   Chimmo/Rendering/Star{Movie,Renderer}.swift Chimmo/Audio/StarInstrument.swift Tools/StarProof.swift -o "$out/stars"
// "$out/stars" "$out" [--movie]
import AVFoundation
import CoreGraphics
import ImageIO
import Metal
import UniformTypeIdentifiers

@main
struct StarProof {
    static func main() async throws {
        guard CommandLine.arguments.count >= 2 else { throw StarRenderer.Failure.unavailable }
        let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        let renderer = try StarRenderer()
        for sky in StarMovement.allCases {
            let score = sky.prelude
            let plate = StarPlate(score: score, movement: sky.weights, time: 4.48, playhead: 3.875)
            try prove(renderer, plate, root.appendingPathComponent("\(sky).png"), 585, 1266)
            if sky == .jade {
                try prove(renderer, StarPlate(score: StarScore(), movement: sky.weights, time: 0),
                          root.appendingPathComponent("opening.png"), 585, 1266)
                try prove(renderer, plate, root.appendingPathComponent("wide.png"), 1266, 585)
            }
            guard CommandLine.arguments.contains("--movie") else { continue }
            let url = try await renderer.film(score: score, sky: sky) { _ in }
            defer { StarMovie.remove(url) }
            let asset = AVURLAsset(url: url)
            let tracks = try await asset.load(.tracks)
            let timing = try await asset.load(.duration)
            guard tracks.count == 2, abs(timing.seconds - score.duration - 0.375) < 0.002 else {
                throw StarRenderer.Failure.render
            }
            print("movie", timing.seconds, "seconds", tracks.count, "tracks")
            try FileManager.default.copyItem(at: url, to: root.appendingPathComponent("\(sky).mp4"))
        }
    }

    static func prove(_ renderer: StarRenderer, _ plate: StarPlate, _ path: URL, _ w: Int, _ h: Int) throws {
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
        desc.storageMode = .shared
        desc.usage = .renderTarget
        guard let tex = renderer.device.makeTexture(descriptor: desc) else { throw StarRenderer.Failure.buffer }
        var samples = [Double]()
        for i in -8..<40 {
            try autoreleasepool {
                var next = plate
                next.time += Double(i - 39) / 30 + 1.57
                let commands = try renderer.draw(next, to: tex)
                commands.commit()
                commands.waitUntilCompleted()
                guard commands.status == .completed else { throw StarRenderer.Failure.render }
                if i >= 0 { samples.append((commands.gpuEndTime - commands.gpuStartTime) * 1000) }
            }
        }
        print(path.lastPathComponent, renderer.device.name, w, h,
              String(format: "mean %.3f ms, p95 %.3f ms", samples.reduce(0,+)/40, samples.sorted()[37]))
        var data = Data(count: w*h*4)
        data.withUnsafeMutableBytes {
            tex.getBytes($0.baseAddress!, bytesPerRow: w*4, from: MTLRegionMake2D(0,0,w,h), mipmapLevel: 0)
        }
        let format = CGBitmapInfo.byteOrder32Little.union(CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue))
        guard let provider = CGDataProvider(data: data as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB),
              let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w*4,
                                  space: space, bitmapInfo: format, provider: provider, decode: nil,
                                  shouldInterpolate: false, intent: .defaultIntent),
              let file = CGImageDestinationCreateWithURL(path as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { throw StarRenderer.Failure.buffer }
        CGImageDestinationAddImage(file, image, nil)
        guard CGImageDestinationFinalize(file) else { throw StarRenderer.Failure.render }
    }
}
