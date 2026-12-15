import CoreVideo
import Foundation
import Metal
import simd

struct StarPlate {
    var score: StarScore
    var movement: SIMD3<Float>
    var time: Double
    var playhead: Double?
    var touch: StarNote?
    var age: Double = 10
    var tip: SIMD2<Float>?
    var energy: Double = 0
    var still = false

    // Keep the recorded rhythm independent of the background clock.
    var sounding: StarNote? {
        guard let playhead else { return touch }
        return score.events.last { $0.time <= playhead }
    }

    var impulse: Float {
        guard let sounding, !still else { return 0 }
        let elapsed = playhead.map { $0 - sounding.time } ?? age
        return Float(exp(-max(0, elapsed) * 4.15))
    }

    fileprivate func marks() -> [StarMark] {
        var lines = [StarMark]()
        var lights = [StarMark]()
        let struck = sounding
        let pulse = impulse
        var prior: SIMD2<Float>?
        for note in score.notes {
            let delta = playhead.map { $0 - note.time } ?? 1
            let flash = note.point == struck?.point ? pulse : 0
            if let prior, !note.beginsStroke {
                let fraction = Float(min(1, max(0, 1 + delta / 0.12)))
                if fraction > 0 {
                    let end = prior + (note.point - prior) * fraction
                    lines.append(StarMark(from: prior, to: end, pulse: flash))
                }
            }
            if delta < 0 { break }
            lights.append(StarMark(at: note.point, pulse: flash, size: Float(note.strength)))
            prior = note.point
        }
        if let prior, let tip, !score.isFull {
            lines.append(StarMark(from: prior, to: tip, pulse: 0.95))
            lights.append(StarMark(at: tip, pulse: 0.85, size: 0.72))
        }
        // A silent rising phrase on an empty page invites the first touch and disappears.
        if !still && score.notes.isEmpty && time < 4.6 {
            for i in 0..<7 {
                let phase = time - 0.52 - Double(i) * 0.225
                guard phase > 0, phase < 2 else { continue }
                let x = Float(i)/6
                let p = SIMD2(0.115 + x*0.749, 0.42 - 0.213*x + 0.044*sin(6.28*x))
                let opacity = Float(sin(phase * .pi / 2))
                lights.append(StarMark(at: p, pulse: Float(exp(-phase*2)), size: 0.62, opacity: opacity))
                if let prior {
                    lines.append(StarMark(from: prior, to: p, pulse: 0.5, opacity: opacity))
                }
                prior = p
            }
        }
        return lines + lights
    }
}

private struct StarMark {
    let ends: SIMD4<Float>
    let state: SIMD4<Float>

    init(from a: SIMD2<Float>, to b: SIMD2<Float>, pulse: Float, opacity: Float = 1) {
        ends = SIMD4(a.x, a.y, b.x, b.y)
        state = SIMD4(0, opacity, pulse, 0)
    }

    init(at a: SIMD2<Float>, pulse: Float, size: Float, opacity: Float = 1) {
        ends = SIMD4(a.x, a.y, a.x, a.y)
        state = SIMD4(1, opacity, pulse, size)
    }
}

private struct LoomFrame {
    let resolution: SIMD2<Float>
    let time: Float
    let energy: Float
    let light: SIMD4<Float>
    let edition: SIMD4<Float>
    let blink: SIMD2<Float>
    let drift: SIMD2<Float>

    init(_ plate: StarPlate, width: Int, height: Int) {
        resolution = SIMD2(Float(width), Float(height))
        time = Float(plate.time)
        let point = plate.sounding?.point ?? SIMD2(0.47, 0.32)
        let pulse = plate.impulse
        energy = min(1, Float(plate.energy) + pulse)
        let reveal = plate.still ? 1 : 1 - exp(-time * 1.64)
        light = SIMD4(point.x, point.y, pulse, reveal)
        let train = (time * 0.032 + 0.652).truncatingRemainder(dividingBy: 1.55) - 0.60
        edition = SIMD4(plate.movement, train)
        blink = SIMD2(
            Float(MeadowSkylightScene.blinkFactor(at: plate.time, period: 5.2)),
            Float(MeadowSkylightScene.blinkFactor(at: plate.time, period: 6.1, phaseOffset: 1.9))
        )
        drift = (point - SIMD2(repeating: 0.5)) * (0.006 * pulse)
    }
}

// Only immutable pipeline objects and a thread-safe Metal queue are shared between live and export.
final class StarRenderer: @unchecked Sendable {
    enum Failure: Error { case unavailable, buffer, render }
    static let shared = try? StarRenderer()
    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let landscape: MTLRenderPipelineState
    private let ink: MTLRenderPipelineState

    init() throws {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
            throw Failure.unavailable
        }
        #if os(macOS)
        let root = "Chimmo/Rendering/"
        let source = try String(contentsOfFile: root + "MeadowSkylightShaders.metal", encoding: .utf8)
        let header = try String(contentsOfFile: root + "StarLoom.h", encoding: .utf8)
        let library = try device.makeLibrary(
            source: source.replacingOccurrences(of: #"#include "StarLoom.h""#, with: header), options: nil
        )
        #else
        let library = try device.makeDefaultLibrary(bundle: Bundle(for: StarRenderer.self))
        #endif
        func pipeline(_ vertex: String, _ fragment: String, blend: Bool) throws -> MTLRenderPipelineState {
            let desc = MTLRenderPipelineDescriptor()
            desc.label = fragment
            desc.vertexFunction = library.makeFunction(name: vertex)
            desc.fragmentFunction = library.makeFunction(name: fragment)
            let color = desc.colorAttachments[0]!
            color.pixelFormat = .bgra8Unorm
            if blend {
                color.isBlendingEnabled = true
                color.sourceRGBBlendFactor = .sourceAlpha
                color.destinationRGBBlendFactor = .oneMinusSourceAlpha
                color.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            }
            return try device.makeRenderPipelineState(descriptor: desc)
        }
        self.device = device
        self.queue = queue
        landscape = try pipeline("meadowSkylightVertex", "starLoomFragment", blend: false)
        ink = try pipeline("loomInkVertex", "loomInkFragment", blend: true)
    }

    func draw(_ plate: StarPlate, to texture: MTLTexture) throws -> MTLCommandBuffer {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let buffer = queue.makeCommandBuffer(), let encoder = buffer.makeRenderCommandEncoder(descriptor: pass)
        else { throw Failure.buffer }
        var frame = LoomFrame(plate, width: texture.width, height: texture.height)
        let stride = MemoryLayout<LoomFrame>.stride
        encoder.setRenderPipelineState(landscape)
        encoder.setFragmentBytes(&frame, length: stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        let marks = plate.marks()
        if !marks.isEmpty {
            encoder.setRenderPipelineState(ink)
            encoder.setVertexBytes(&frame, length: stride, index: 0)
            // At most 2 * 48 + 1 instances of 32 bytes, within Metal's inline byte limit.
            marks.withUnsafeBytes { bytes in
                encoder.setVertexBytes(bytes.baseAddress!, length: bytes.count, index: 1)
            }
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: marks.count)
        }
        encoder.endEncoding()
        return buffer
    }
}

private final class StarFilmSurface: @unchecked Sendable {
    let renderer: StarRenderer
    let cache: CVMetalTextureCache

    init(renderer: StarRenderer) throws {
        self.renderer = renderer
        var cache: CVMetalTextureCache?
        guard CVMetalTextureCacheCreate(nil, nil, renderer.device, nil, &cache) == kCVReturnSuccess,
              let cache else { throw StarRenderer.Failure.buffer }
        self.cache = cache
    }

    func paint(_ plate: StarPlate, to pixel: CVPixelBuffer) throws {
        var ref: CVMetalTexture?
        let usage = [kCVMetalTextureUsage: MTLTextureUsage.renderTarget.rawValue] as CFDictionary
        guard CVMetalTextureCacheCreateTextureFromImage(nil, cache, pixel, usage, .bgra8Unorm,
                CVPixelBufferGetWidth(pixel), CVPixelBufferGetHeight(pixel), 0, &ref) == kCVReturnSuccess,
              let ref, let texture = CVMetalTextureGetTexture(ref) else { throw StarRenderer.Failure.buffer }
        let commands = try renderer.draw(plate, to: texture)
        withExtendedLifetime(ref) {
            commands.commit()
            commands.waitUntilCompleted()
        }
        guard commands.status == .completed else { throw StarRenderer.Failure.render }
    }
}

extension StarRenderer {
    func film(score: StarScore, sky: StarMovement, progress: @escaping @Sendable (Double) -> Void) async throws -> URL {
        let surface = try StarFilmSurface(renderer: self)
        let lead = 0.375
        let length = lead + score.duration
        let pcm = StarInstrument.samples(
            events: score.events.map { ($0.time + lead, $0.midi, $0.pan, $0.strength) },
            duration: length
        )
        return try await StarMovie.write(duration: length, render: { seconds, pixel in
            let plate = StarPlate(score: score, movement: sky.weights, time: seconds, playhead: seconds - lead)
            try surface.paint(plate, to: pixel)
        }, audio: pcm, progress: progress)
    }
}
