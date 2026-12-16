// Build once from the repository root. The shader is read from disk on each run.
// out=$(mktemp -d /tmp/chimmo-proof.XXXXXX)
// xcrun --sdk macosx swiftc Shared/TidestoneModels.swift Shared/TidestonePrintCanvas.swift \
//   Chimmo/Rendering/MeadowMetalRenderer.swift Tools/MeadowProof.swift -o "$out/proof"
// "$out/proof" "$out/hero.png" --size 540x429 --style day --progress 0.35 --samples 40
// "$out/proof" "$out/oled.png" --size 600x1200 --style oled --weather mistWhite --paused

import Foundation
import CoreGraphics
import Metal
import ImageIO
import UniformTypeIdentifiers

private struct Failure: Error, CustomStringConvertible {
    let description: String
    init(_ message: String) { description = message }
}

@main
private struct MeadowProof {
    static let usage = """
    proof OUTPUT.png [--size WIDTHxHEIGHT] [--style day|night|oled] [--progress 0...1]
      [--weather \(TidestoneWashDescriptor.allCases.map(\.rawValue).joined(separator: "|"))]
      [--time SECONDS] [--paused] [--energy 0...1] [--compact] [--samples 1...500]
    """
    var width = 540
    var height = 429
    var style = TidestonePaletteStyle.dayPaper
    var wash = TidestoneWashDescriptor.kilnOvertone
    var progress = 0.0
    var time = 1.2
    var energy = 0.0
    var playing = true
    var compact = false
    var samples = 1

    static func main() {
        do {
            var options = MeadowProof()
            var args = CommandLine.arguments.dropFirst().makeIterator()
            guard let output = args.next(), output.hasSuffix(".png") else {
                print(usage)
                exit(CommandLine.arguments.dropFirst().first == "--help" ? 0 : 1)
            }
            while let key = args.next() {
                func value() throws -> String {
                    guard let text = args.next() else { throw Failure("Missing value for \(key)") }
                    return text
                }
                func number(maximum: Double = 1) throws -> Double {
                    guard let n = Double(try value()), (0...maximum).contains(n) else {
                        throw Failure("Invalid number for \(key)")
                    }
                    return n
                }
                switch key {
                case "--size":
                    let parts = try value().components(separatedBy: "x")
                    guard parts.count == 2, let w = Int(parts[0]), let h = Int(parts[1]),
                          (32...4096).contains(w), (32...4096).contains(h) else {
                        throw Failure("Expected WIDTHxHEIGHT (32...4096)")
                    }
                    options.width = w
                    options.height = h
                case "--style":
                    switch try value() {
                    case "day": options.style = .dayPaper
                    case "night": options.style = .nightBasalt
                    case "oled": options.style = .oledAmber
                    default: throw Failure(usage)
                    }
                case "--weather":
                    guard let wash = TidestoneWashDescriptor(rawValue: try value()) else { throw Failure(usage) }
                    options.wash = wash
                case "--progress": options.progress = try number()
                case "--time": options.time = try number(maximum: 86400)
                case "--energy": options.energy = try number()
                case "--paused": options.playing = false
                case "--compact": options.compact = true
                case "--samples":
                    guard let n = Int(try value()), (1...500).contains(n) else { throw Failure(usage) }
                    options.samples = n
                default: throw Failure(usage)
                }
            }
            try options.render(to: URL(fileURLWithPath: output))
        } catch {
            FileHandle.standardError.write(Data("MeadowProof: \(error)\n".utf8))
            exit(1)
        }
    }

    func render(to url: URL) throws {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
            throw Failure("No Metal device")
        }
        var source = try String(contentsOfFile: "Chimmo/Rendering/MeadowSkylightShaders.metal", encoding: .utf8)
        // makeLibrary(source:) has no include search path for local shader headers.
        for name in ["MeadowConcert.h", "MeadowPassage.h", "StarLoom.h", "CelestialAtlas.h", "PaperRail.h", "GlassReef.h", "WindScore.h", "StarTransition.h", "HarmonicHouse.h", "LakePavilion.h", "ScoreFlight.h", "FieldRibbon.h", "FieldRelics.h"] {
            let token = "#include \"\(name)\""
            if source.contains(token) {
                let header = try String(contentsOfFile: "Chimmo/Rendering/" + name, encoding: .utf8)
                source = source.replacingOccurrences(of: token, with: header)
            }
        }
        let library = try device.makeLibrary(source: source, options: nil)
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "meadowSkylightVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "meadowSkylightFragment")
        descriptor.colorAttachments[0].pixelFormat = .rgba8Unorm
        let pipeline = try device.makeRenderPipelineState(descriptor: descriptor)
        let textureSpec = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba8Unorm, width: width, height: height, mipmapped: false
        )
        textureSpec.usage = .renderTarget
        textureSpec.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: textureSpec) else { throw Failure("Texture allocation failed") }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        var uniforms = MeadowMetalUniforms.makeStatic(
            pixelWidth: Float(width), pixelHeight: Float(height), ebbProgress: progress, style: style,
            wash: wash, phaseTime: time, isPlaying: playing, compactDetail: compact, audioEnergy: energy,
            fullBleedSquare: Double(abs(width - height)) < Double(max(width, height)) * 0.08
        )
        // Keep the final still identical regardless of sample count. Measure GPU time only.
        let warmup = samples > 1 ? 8 : 0
        var times = [Double]()
        for index in (-warmup)..<samples {
            try autoreleasepool {
                guard let buffer = queue.makeCommandBuffer(),
                      let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else {
                    throw Failure("Command encoding failed")
                }
                encoder.setRenderPipelineState(pipeline)
                encoder.setFragmentBytes(&uniforms, length: MemoryLayout<MeadowMetalUniforms>.stride, index: 0)
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
                encoder.endEncoding()
                buffer.commit()
                buffer.waitUntilCompleted()
                guard buffer.status == .completed else { throw buffer.error ?? Failure("GPU render failed") }
                if index >= 0 { times.append((buffer.gpuEndTime - buffer.gpuStartTime) * 1000) }
            }
        }
        times.sort()
        let mean = times.reduce(0, +) / Double(samples)
        let p95 = times[Int(ceil(Double(samples) * 0.95)) - 1]
        print("\(device.name) \(width)x\(height) \(style) \(wash) \(samples) frames",
              String(format: "GPU mean %.3f ms, p95 %.3f ms", mean, p95))

        let stride = width * 4
        var pixels = Data(count: stride * height)
        pixels.withUnsafeMutableBytes { bytes in
            texture.getBytes(bytes.baseAddress!, bytesPerRow: stride,
                             from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        }
        if style == .oledAmber && pixels.prefix(stride).enumerated().contains(where: { $0.offset % 4 != 3 && $0.element != 0 }) {
            throw Failure("OLED zenith is not black")
        }
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let provider = CGDataProvider(data: pixels as CFData),
              let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: stride, space: space,
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent),
              let file = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { throw Failure("Image creation failed") }
        CGImageDestinationAddImage(file, image, nil)
        guard CGImageDestinationFinalize(file) else { throw Failure("Could not write \(url.path)") }
        print(url.path)
    }
}
