// At the repository root, build with the macOS SDK. Only built-in scores and synthetic gestures are used.
// out=$(mktemp -d /tmp/chimmo-stars.XXXXXX)
// xcrun --sdk macosx swiftc -O -target arm64-apple-macos14.0 Shared/Tidestone{Models,PrintCanvas}.swift Chimmo/Domain/Star*.swift \
//   Chimmo/Domain/{ChamberExcerpt,SpecimenLibrary,MusicModels,ChimmoMember,TheoryLensEngine,BrainwaveModels}.swift Chimmo/Theme/ChimmoTheme.swift \
//   Chimmo/Rendering/{MeadowMetalRenderer,StarMovie,StarRenderer,StarTransition}.swift Chimmo/Audio/StarInstrument.swift Tools/StarProof.swift -o "$out/stars"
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
        var rail = StarRail()
        let aspect = 585.0 / 1266
        for _ in 0..<4 { rail.advance() }
        while let hint = rail.hint(aspect: aspect), rail.moves < 100 {
            _ = rail.tap(x: hint.x, y: hint.y, aspect: aspect)
        }
        guard rail.isSolved else { throw StarRenderer.Failure.render }
        var atlas = StarAtlas()
        for _ in 0..<4 { atlas.advance() }
        guard let phrase = StarPhrase(document: SpecimenLibrary.satieGymnopedieSeed, at: 0),
              let second = StarPhrase(document: SpecimenLibrary.saintSaensTheSwan, at: 13) else {
            throw StarRenderer.Failure.render
        }
        var garden = StarReef()
        garden.transplant(phrase.notes)
        let worlds: [(String, StarPiece)] = [
            ("Overture", .meadow(phrase.score)), ("Atlas", .atlas(atlas.demonstration)),
            ("Rail", .rail(rail)), ("Reef", .reef(garden))
        ]
        let openings: [StarPiece] = [.meadow(second.score), .atlas(StarAtlas()), .rail(StarRail()), .reef(.seed)]
        for (i, (name, piece)) in worlds.enumerated() {
            let weather: [TidestoneWashDescriptor] = [.breezePink, .rainBrown, .mistWhite, .streamWater]
            let atmosphere = StarAtmosphere(style: i == 0 ? .dayPaper : .nightBasalt, sun: 0.48,
                                            weather: weather[i], intensity: 0.78, pitch: 0.63)
            let variation = i == 1 || i == 2 ? phrase : nil
            let clock = (piece.duration - 1.55) * 0.64
            let hit = piece.events(aspect: aspect, phrase: variation).last { $0.time <= clock }
            let plate = StarPlate(piece: piece, time: 4.48, playhead: clock, touch: hit,
                                  age: hit.map { clock - $0.time } ?? 10, atmosphere: atmosphere)
            try prove(renderer, plate, root.appendingPathComponent("\(name).png"), 585, 1266)
            try prove(renderer, StarPlate(piece: openings[i], time: 1.8),
                      root.appendingPathComponent("\(name)-start.png"), 585, 1266)
            try prove(renderer, plate, root.appendingPathComponent("\(name)-wide.png"), 1266, 585)
            if let last = piece.events(aspect: aspect, phrase: variation).last {
                let coda = StarPlate(piece: piece, time: piece.duration, playhead: last.time + 0.19,
                                     touch: last, age: 0.19, atmosphere: atmosphere)
                try prove(renderer, coda, root.appendingPathComponent("\(name)-coda.png"), 585, 1266)
            }
            if i == 0 {
                for scene in StarMovement.allCases {
                    var linked = plate
                    linked.thread = phrase.notes.last?.point
                    linked.destination = scene
                    linked.tip = SIMD2<Float>(StarLanding.point(for: scene, aspect: aspect))
                    try prove(renderer, linked, root.appendingPathComponent("Landing-\(scene.rawValue).png"), 585, 1266)
                }
                var dusk = plate
                dusk.atmosphere = StarAtmosphere(style: .nightBasalt, sun: 0.82, weather: .streamWater, intensity: 0.9)
                try prove(renderer, dusk, root.appendingPathComponent("Night.png"), 585, 1266)
            }
            guard CommandLine.arguments.contains("--movie") else { continue }
            let url = try await renderer.film(piece: piece, phrase: variation, atmosphere: atmosphere) { _ in }
            defer { StarMovie.remove(url) }
            let asset = AVURLAsset(url: url)
            let tracks = try await asset.load(.tracks)
            let timing = try await asset.load(.duration)
            guard tracks.count == 2, abs(timing.seconds - piece.duration - 0.375) < 0.002 else {
                throw StarRenderer.Failure.render
            }
            print("movie", timing.seconds, "seconds", tracks.count, "tracks")
            try FileManager.default.copyItem(at: url, to: root.appendingPathComponent("\(name).mp4"))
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
