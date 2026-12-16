import Metal

/// One per live canvas. Films never take this path. Between turns the only
/// history is the last plate, whose score and puzzle arrays are copy-on-write.
@MainActor
final class StarTransition {
    private enum Scene: Equatable {
        case suite(SuiteScene), meadow, atlas(Int), railway(Int), reef, sketch(StarMovement)

        init(_ piece: StarPiece) {
            switch piece {
            case let .suite(_, scene): self = .suite(scene)
            case .meadow: self = .meadow
            case let .atlas(map): self = .atlas(map.index)
            case let .rail(train): self = .railway(train.stage)
            case .reef: self = .reef
            case let .sketch(_, movement): self = .sketch(movement)
            }
        }
    }

    private struct Ripple {
        let old: MTLTexture
        let live: MTLTexture
        let origin: SIMD2<Float>
        let start: Double
        var progress: Float = 0

        func compose(on buffer: MTLCommandBuffer, to target: MTLTexture,
                     pipeline: MTLRenderPipelineState) throws {
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = target
            pass.colorAttachments[0].loadAction = .dontCare
            pass.colorAttachments[0].storeAction = .store
            guard let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else {
                throw StarRenderer.Failure.buffer
            }
            var state = SIMD4<Float>(origin.x, origin.y, progress, 0)
            encoder.setRenderPipelineState(pipeline)
            encoder.setFragmentBytes(&state, length: MemoryLayout<SIMD4<Float>>.stride, index: 0)
            encoder.setFragmentTexture(old, index: 0)
            encoder.setFragmentTexture(progress == 0 ? old : live, index: 1)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
        }
    }

    private static let duration = 0.62
    private var previous: StarPlate?
    private var size = SIMD2<Int>.zero
    private var ripple: Ripple?
    var isActive: Bool { ripple != nil }

    func reset() {
        previous = nil
        ripple = nil
    }

    private func canvas(_ engine: StarRenderer) throws -> MTLTexture {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm, width: size.x, height: size.y, mipmapped: false
        )
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .private
        guard let texture = engine.device.makeTexture(descriptor: descriptor) else {
            throw StarRenderer.Failure.buffer
        }
        return texture
    }

    func draw(_ plate: StarPlate, with engine: StarRenderer, to texture: MTLTexture,
              origin: SIMD2<Double>?, now: Double) throws -> MTLCommandBuffer {
        let nextSize = SIMD2(texture.width, texture.height)
        if size != nextSize {
            reset()
            size = nextSize
        }
        guard !plate.still, let pipeline = engine.transition else {
            reset()
            return try engine.draw(plate, to: texture)
        }
        defer { previous = plate }
        let turning = previous.map { Scene($0.piece) != Scene(plate.piece) } ?? false
        if !turning, let wave = ripple, now - wave.start >= Self.duration { ripple = nil }
        guard turning || isActive else { return try engine.draw(plate, to: texture) }

        do {
            let buffer = try engine.makeCommands()
            if turning, let previous {
                let old = try canvas(engine)
                if let ripple {
                    // A second gesture may land mid-wave. Preserve the exact last
                    // composite before writing the next world into the live texture.
                    try ripple.compose(on: buffer, to: old, pipeline: pipeline)
                } else {
                    try engine.encode(previous, to: old, using: buffer)
                }
                var focus = SIMD2<Float>(repeating: 0.5)
                if let origin, origin.x.isFinite, origin.y.isFinite {
                    focus = SIMD2(Float(min(1, max(0, origin.x))), Float(min(1, max(0, origin.y))))
                }
                let live = try ripple?.live ?? canvas(engine)
                ripple = Ripple(old: old, live: live, origin: focus, start: now)
            }
            guard var wave = ripple else { throw StarRenderer.Failure.buffer }
            wave.progress = Float(min(1, max(0, (now - wave.start) / Self.duration)))
            // At zero the outgoing plate fills every pixel. Defer the first
            // expensive frame of the next scene until it is actually visible.
            if wave.progress > 0 { try engine.encode(plate, to: wave.live, using: buffer) }
            try wave.compose(on: buffer, to: texture, pipeline: pipeline)
            ripple = wave
            return buffer
        } catch {
            // A failed allocation must not replace a drawable with an empty frame.
            ripple = nil
            return try engine.draw(plate, to: texture)
        }
    }
}
