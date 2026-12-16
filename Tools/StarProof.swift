// At the repository root, build with the macOS SDK. Only built-in scores and synthetic gestures are used.
// out=$(mktemp -d /tmp/chimmo-stars.XXXXXX)
// xcrun --sdk macosx swiftc -O -target arm64-apple-macos14.0 Shared/Tidestone{Models,PrintCanvas}.swift Chimmo/Domain/{Field*,Star*}.swift \
//   Chimmo/Domain/{ChamberExcerpt,ChamberWind,SpecimenLibrary,MusicModels,ChimmoMember,TheoryLensEngine,BrainwaveModels}.swift Chimmo/Theme/ChimmoTheme.swift \
//   Chimmo/Rendering/{FieldCanvas,MeadowMetalRenderer,StarMovie,StarRenderer,StarTransition}.swift Chimmo/Audio/StarInstrument.swift Tools/StarProof.swift -o "$out/stars"
// "$out/stars" --motion  (standard live canvas, no files written)
// "$out/stars" --detail  (10-bit live composition and phase stability, no files written)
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
        guard renderer.canDrawAnswers else { throw StarRenderer.Failure.render }
        if ["--motion", "--detail"].contains(CommandLine.arguments[1]) {
            try motion(renderer, enhanced: CommandLine.arguments[1] == "--detail")
            return
        }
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
        atlas = atlas.demonstration
        for node in atlas.chart.stars.indices {
            for _ in 0..<(node % 3) { atlas.turn(node) }
        }
        for (i, p) in rail.playableControls(aspect: aspect).enumerated() where i.isMultiple(of: 2) {
            for _ in 0...((i / 2) % 3) { rail.tap(x: p.x, y: p.y, aspect: aspect) }
        }
        for i in 0..<min(3, garden.count) {
            let a = garden.centers[i], b = garden.centers[(i + 1) % garden.count]
            for _ in 0...(i % 2) {
                garden.begin(x: a.x, y: a.y, aspect: aspect)
                garden.move(x: b.x, y: b.y, aspect: aspect)
                garden.end()
            }
        }
        let worlds: [(String, StarPiece)] = [
            ("Overture", .meadow(phrase.score)), ("Atlas", .atlas(atlas)),
            ("Rail", .rail(rail)), ("Reef", .reef(garden))
        ]
        let openings: [StarPiece] = [.meadow(second.score), .atlas(StarAtlas()), .rail(StarRail()), .reef(.seed)]
        for (i, (name, piece)) in worlds.enumerated() {
            let weather: [TidestoneWashDescriptor] = [.breezePink, .rainBrown, .mistWhite, .streamWater]
            let atmosphere = StarAtmosphere(style: i == 0 ? .dayPaper : .nightBasalt, sun: 0.48,
                                            weather: weather[i], intensity: 0.78, pitch: 0.63)
            let variation = i == 1 || i == 2 ? phrase : nil
            let take = variation.map { StarCut(score: $0.score, track: nil, sketch: nil, offset: 0) }
            let imprint = StarImprint(piece: piece, cut: take, sun: atmosphere.sun, intensity: atmosphere.intensity,
                                    pitch: atmosphere.pitch)
            let window = root.appendingPathComponent("\(name)-print.png")
            guard let saved = StarImprint.read(imprint.data), saved.melody?.isValid == true,
                  let image = saved.image(width: 976, height: 678, night: i != 0, wash: weather[i]),
                  let file = CGImageDestinationCreateWithURL(window as CFURL, UTType.png.identifier as CFString, 1, nil)
            else { throw StarRenderer.Failure.render }
            CGImageDestinationAddImage(file, image, nil)
            guard CGImageDestinationFinalize(file) else { throw StarRenderer.Failure.render }
            if i == 0 {
                let copper = StarPlate(piece: piece, time: 2.4, atmosphere: StarAtmosphere(style: .oledAmber))
                try prove(renderer, copper, root.appendingPathComponent("OLED.png"), 585, 1266)
            }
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

    // Compare both orientations with full water movement. The reference
    // redraws the rock and evaluates every animal at the same subpixel offsets.
    @MainActor
    static func reefParity(_ renderer: StarRenderer) throws {
        guard renderer.canCacheBasalt else { throw StarRenderer.Failure.render }
        let stage = StarTransition()
        var peak = 0
        for (w,h) in [(319, 509), (509, 319)] {
            let aspect = Double(w) / Double(h)
            let paint = SIMD2(w,h)
            let width = w*3/2, height = h*3/2
            let region = MTLRegionMake2D(0,0,width,height)
            func target(_ format: MTLPixelFormat, _ x: Int, _ y: Int) throws -> MTLTexture {
                let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: x, height: y,
                                                                mipmapped: false)
                d.usage = [.renderTarget, .shaderRead]
                d.storageMode = .shared
                guard let t = renderer.device.makeTexture(descriptor: d) else { throw StarRenderer.Failure.buffer }
                return t
            }
            let test = try target(.bgra8Unorm, width, height)
            let control = try target(.bgra8Unorm, width, height)
            let sources = try [target(.rgb10a2Unorm, w, h), target(.rgb10a2Unorm, w, h)]
            var ref = [UInt8](repeating: 0, count: width*height*4), live = ref
            var garden = StarReef.prelude
            let first = garden.centers[0], last = garden.centers[7]
            let hit = garden.begin(x: first.x, y: first.y, aspect: aspect)
            garden.move(x: last.x, y: last.y, aspect: aspect)
            garden.end()
            for (i, weather) in TidestoneWashDescriptor.allCases.enumerated() {
                try autoreleasepool {
                    // Evaluate a full pair, two single-sample drag frames, then
                    // a fresh pair. Check both reuse and in-place phase changes.
                    for j in 0..<6 {
                        let t = 2.7 + Double(i)*1.19 + Double(j)/60
                        var plate = StarPlate(piece: .reef(garden), time: t, playhead: t,
                                              touch: hit, age: 0.15, energy: 0.61)
                        plate.atmosphere.weather = weather
                        plate.atmosphere.intensity = 1
                        plate.movingGeometry = (2...3).contains(j)
                        let command = try stage.draw(plate, with: renderer, to: test, origin: nil,
                                                     now: t, sourceSize: paint)
                        let second = j == 1 || j == 5
                        let shift: Float = plate.movingGeometry ? 0 : second ? -0.25 : 0.25
                        let pass = StarRenderer.Exposure(target: control, previous: second ? sources[0] : nil,
                                                         offset: shift, basalt: nil)
                        let raw = try renderer.makeCommands()
                        try renderer.encode(plate, to: sources[j%2], using: raw, exposure: pass)
                        command.commit()
                        raw.commit()
                        raw.waitUntilCompleted()
                        guard command.status == .completed, raw.status == .completed,
                              stage.supportsPair else { throw StarRenderer.Failure.render }
                        if j == 0 || j == 4 { continue }
                        ref.withUnsafeMutableBytes { control.getBytes($0.baseAddress!, bytesPerRow: width*4, from: region, mipmapLevel: 0) }
                        live.withUnsafeMutableBytes { test.getBytes($0.baseAddress!, bytesPerRow: width*4, from: region, mipmapLevel: 0) }
                        for k in ref.indices where ref[k] != live[k] {
                            peak = max(peak, abs(Int(ref[k]) - Int(live[k])))
                        }
                    }
                }
            }
        }
        print("Tide peak channel error", peak, "of 255")
        guard peak <= 2 else { throw StarRenderer.Failure.render }
    }

    /// Compare identical portions of the water in successive frames. A
    /// three-frame second difference suppresses steady motion and highlights
    /// sudden changes. This measures image stability, not iPhone display FPS.
    @MainActor
    static func motion(_ renderer: StarRenderer, enhanced: Bool) throws {
        guard let raster = StarCanvasRaster(points: CGSize(width: 390, height: 844), screen: 3,
                                             ceiling: 1.5, enhanced: enhanced),
              !enhanced || (renderer.canReconstruct && raster.usesPair) else { throw StarRenderer.Failure.render }
        let w = raster.display.x, h = raster.display.y
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
        desc.usage = .renderTarget
        desc.storageMode = .shared
        guard let tex = renderer.device.makeTexture(descriptor: desc),
              let phrase = StarPhrase(document: SpecimenLibrary.satieGymnopedieSeed, at: 0)
        else { throw StarRenderer.Failure.render }
        let bank = MTLRegionMake2D(0, Int(0.483 * Double(h)), w, Int(0.137 * Double(h)))
        let samples = w * bank.size.height
        print(renderer.device.name, w, h, "paint", raster.paint, "paired", raster.usesPair)
        if enhanced {
            let cut = StarCut(score: phrase.score, track: nil, sketch: nil, offset: 0)
            let work = StarSuite(source: cut, atlas: StarAtlas(), rail: StarRail(), reef: .seed)
            let plates: [StarPiece] = [.meadow(phrase.score)] + SuiteScene.allCases.map { .suite(work, $0) }
            // Freeze the artwork but keep advancing the sample phases. Every
            // neighboring frame after warm-up must produce the same pixels.
            for piece in plates {
                let transition = StarTransition()
                let plate = StarPlate(piece: piece, time: 3.4)
                var previous = [UInt32]()
                for step in 0..<4 {
                    try autoreleasepool {
                        let cmd = try transition.draw(plate, with: renderer, to: tex, origin: nil,
                                                      now: Double(step) / 30, sourceSize: raster.paint)
                        cmd.commit()
                        cmd.waitUntilCompleted()
                        guard cmd.status == .completed, transition.supportsPair else { throw StarRenderer.Failure.render }
                        guard step >= 2 else { return }
                        var pixels = [UInt32](repeating: 0, count: w * h)
                        pixels.withUnsafeMutableBytes {
                            tex.getBytes($0.baseAddress!, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
                        }
                        guard previous.isEmpty || pixels == previous else { throw StarRenderer.Failure.render }
                        previous = pixels
                    }
                }
                if case .suite(_, .lake) = piece {
                    // A lamp answering itself still draws a folded stroke.
                    // Removing it must restore the exact unmarked frame.
                    for lit in [true, false] {
                        var frame = plate
                        if lit { frame.relays = [SIMD4(0.42, 0.46, 0.42, 0.46), SIMD4(0.81, 0, 2, 0.9)] }
                        let command = try transition.draw(frame, with: renderer, to: tex, origin: nil,
                                                          now: (lit ? 4.0 : 5.0) / 30, sourceSize: raster.paint)
                        command.commit()
                        command.waitUntilCompleted()
                        guard command.status == .completed else { throw StarRenderer.Failure.render }
                        var pixels = [UInt32](repeating: 0, count: w * h)
                        pixels.withUnsafeMutableBytes {
                            tex.getBytes($0.baseAddress!, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
                        }
                        let changed = previous.indices.filter { previous[$0] != pixels[$0] }
                        guard lit ? changed.count > 16 : changed.isEmpty,
                              changed.allSatisfy({ (w/5...w/2).contains($0 % w) && (h/3...h/2).contains($0 / w) })
                        else { throw StarRenderer.Failure.render }
                    }
                    print("Verified folded answer and clean removal")
                }
            }
            print("Verified both phases on", plates.count, "scenes")
            try reefParity(renderer)
        }
        for scene in ["day", "rain", "touch"] {
            let transition = StarTransition()
            var pixels = [UInt32](repeating: 0, count: samples)
            var prior = pixels, older = pixels
            var timings = [Double]()
            var sum = 0.0
            for i in -8..<40 {
                try autoreleasepool {
                    let t = Double(i)/30
                    var plate = StarPlate(piece: .meadow(phrase.score), time: 3 + t)
                    if scene == "rain" {
                        plate.atmosphere.weather = .rainBrown
                        plate.atmosphere.intensity = 1
                    }
                    if scene == "touch", i >= 0 { plate.ripple = SIMD4(0.44, 0.582, Float(t), 0.76) }
                    let cmd = try transition.draw(plate, with: renderer, to: tex, origin: nil, now: plate.time,
                                                  sourceSize: raster.usesPair ? raster.paint : nil)
                    cmd.commit()
                    cmd.waitUntilCompleted()
                    guard cmd.status == .completed else { throw StarRenderer.Failure.render }
                    if i < 0 { return }
                    timings.append((cmd.gpuEndTime - cmd.gpuStartTime) * 1000)
                    pixels.withUnsafeMutableBytes {
                        tex.getBytes($0.baseAddress!, bytesPerRow: w * 4, from: bank, mipmapLevel: 0)
                    }
                    if i >= 2 {
                        for j in pixels.indices {
                            let current = Int((pixels[j] >> 8) & 255)
                            let middle = Int((prior[j] >> 8) & 255)
                            let first = Int((older[j] >> 8) & 255)
                            let change = current - 2 * middle + first
                            sum += Double(change * change)
                        }
                    }
                    swap(&older, &prior)
                    swap(&prior, &pixels)
                }
            }
            let rms = sqrt(sum / Double(samples * (timings.count - 2)))
            print(scene, String(format: "water green RMS %.3f, median GPU %.3f ms", rms, timings.sorted()[20]))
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
        if plate.atmosphere.style == .oledAmber {
            guard data.prefix(4 * w * Int(Double(h) * 0.08)).enumerated().allSatisfy({ offset, byte in
                offset % 4 == 3 || byte == 0
            }) else { throw StarRenderer.Failure.render }
            print("OLED zenith RGB 0,0,0")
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
