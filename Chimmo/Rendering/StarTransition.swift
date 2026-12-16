import Metal

/// One per live canvas. Offline exports render directly at output resolution.
/// The private color attachment doubles as the outgoing frame on a scene turn.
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
    private var color: MTLTexture?
    private var front: MTLTexture?
    private var back: MTLTexture?
    private var phase: Float = 0
    private var lastExposure: Double?
    private var blocked = false
    private var basalt = (negative: MTLTexture?.none, other: MTLTexture?.none)
    private var centeredRock = false
    private var basaltUnavailable = false
    var isActive: Bool { ripple != nil }
    var supportsPair: Bool { !blocked }

    func reset() {
        previous = nil
        ripple = nil
        color = nil
        releasePair()
    }

    private func releasePair() {
        front = nil
        back = nil
        phase = 0
        lastExposure = nil
        basalt = (nil, nil)
    }

    private func canvas(_ engine: StarRenderer, format: MTLPixelFormat = .bgra8Unorm) throws -> MTLTexture {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: format, width: size.x, height: size.y, mipmapped: false
        )
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .private
        guard let texture = engine.device.makeTexture(descriptor: descriptor) else {
            throw StarRenderer.Failure.buffer
        }
        return texture
    }

    private func single(_ plate: StarPlate, engine: StarRenderer, target: MTLTexture,
                        resolve: Bool) throws -> MTLCommandBuffer {
        guard resolve, let pipeline = engine.edgeResolve else {
            color = nil
            return try engine.draw(plate, to: target)
        }
        do {
            let surface = try color ?? canvas(engine)
            let buffer = try engine.draw(plate, to: surface)
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = target
            pass.colorAttachments[0].loadAction = .dontCare
            pass.colorAttachments[0].storeAction = .store
            guard let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else {
                throw StarRenderer.Failure.buffer
            }
            encoder.setRenderPipelineState(pipeline)
            encoder.setFragmentTexture(surface, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
            color = surface
            return buffer
        } catch {
            color = nil
            return try engine.draw(plate, to: target)
        }
    }

    // The score is entirely above 0.081 + 0.151 + 0.092 = 0.324. Crop
    // the top third: only stationary rock and its transmission are cached.
    // At 585 x 1266 the two phases together occupy 7.53 MiB before alignment.
    private func rockLayer(_ plate: StarPlate, offset: Float, engine: StarRenderer,
                           commands: MTLCommandBuffer) -> MTLTexture? {
        switch plate.piece {
        case .reef, .suite(_, .reef): break
        default:
            basalt = (nil, nil)
            return nil
        }
        guard !plate.still, size.y >= 128, !basaltUnavailable,
              engine.canCacheBasalt, let pipeline = engine.reefBasalt else { return nil }
        // A drag uses centred samples without history. Repaint one attachment
        // in place on drag start/end instead of keeping a third copy or
        // recalculating the terrain on every touch update.
        let existing = offset < 0 ? basalt.negative : basalt.other
        if let existing, offset < 0 || centeredRock == (offset == 0) { return existing }
        let top = size.y / 3
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: size.x,
                                                            height: size.y - top, mipmapped: false)
        desc.storageMode = .private
        desc.usage = [.renderTarget, .shaderRead]
        guard let rock = existing ?? engine.device.makeTexture(descriptor: desc) else {
            basalt = (nil, nil)
            basaltUnavailable = true
            return nil
        }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = rock
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return nil }
        var extent = SIMD2(Float(size.x), Float(size.y))
        var shift = SIMD2(repeating: offset) / extent
        encoder.setViewport(MTLViewport(originX: 0, originY: -Double(top), width: Double(size.x),
                                        height: Double(size.y), znear: 0, zfar: 1))
        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexBytes(&shift, length: MemoryLayout<SIMD2<Float>>.stride, index: 0)
        encoder.setFragmentBytes(&extent, length: MemoryLayout<SIMD2<Float>>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        return rock
    }

    // Keep a maximum of two 32-bit exposure textures. Both are private to this view
    // and read/written on the same serial command queue. A new scene never
    // borrows the old scene's exposure, even after an interrupted turn.
    private func reconstruct(_ plate: StarPlate, engine: StarRenderer, target: MTLTexture,
                             now: Double) throws -> MTLCommandBuffer {
        let texture = try back ?? canvas(engine, format: .rgb10a2Unorm)
        let interval = now - (lastExposure ?? -.infinity)
        let stable = previous.map {
            $0.atmosphere.style == plate.atmosphere.style &&
            $0.atmosphere.weather == plate.atmosphere.weather &&
            abs($0.atmosphere.sun - plate.atmosphere.sun) < 0.002 &&
            abs($0.atmosphere.intensity - plate.atmosphere.intensity) < 0.05
        } ?? false
        let stationary = !plate.still && !plate.movingGeometry
        let continuous = stationary && interval > 0 && interval < 0.075 && stable
        let offset: Float = stationary ? (continuous && phase > 0 ? -0.25 : 0.25) : 0
        let history = continuous && phase == -offset ? front : nil
        let buffer = try engine.makeCommands()
        let rock = rockLayer(plate, offset: offset, engine: engine, commands: buffer)
        let exposure = StarRenderer.Exposure(target: target, previous: history, offset: offset, basalt: rock)
        try engine.encode(plate, to: texture, using: buffer, exposure: exposure)
        if offset < 0 {
            basalt.negative = rock
        } else {
            basalt.other = rock
            centeredRock = offset == 0
        }
        back = front
        front = texture
        phase = offset
        lastExposure = now
        return buffer
    }

    func draw(_ plate: StarPlate, with engine: StarRenderer, to texture: MTLTexture,
              origin: SIMD2<Double>?, now: Double, resolve: Bool = true,
              sourceSize: SIMD2<Int>? = nil) throws -> MTLCommandBuffer {
        let output = SIMD2(texture.width, texture.height)
        let nextSize = sourceSize ?? output
        if size != nextSize {
            reset()
            size = nextSize
        }
        defer { previous = plate }
        let animate = !plate.still && engine.transition != nil
        let turning = animate && (previous.map { Scene($0.piece) != Scene(plate.piece) } ?? false)
        if !animate { ripple = nil }
        if !turning, let wave = ripple, now - wave.start >= Self.duration {
            color = wave.live
            ripple = nil
        }
        guard turning || isActive, let pipeline = engine.transition else {
            if resolve, sourceSize != nil, engine.canReconstruct, !blocked {
                color = nil
                do {
                    return try reconstruct(plate, engine: engine, target: texture, now: now)
                } catch {
                    // Do not retry a failed allocation every frame.
                    blocked = true
                }
            }
            releasePair()
            return try single(plate, engine: engine, target: texture, resolve: resolve || output != size)
        }

        releasePair()
        do {
            let buffer = try engine.makeCommands()
            if turning, let previous {
                let old = try color ?? canvas(engine)
                if let ripple {
                    // A second gesture may land mid-wave. Preserve the exact last
                    // composite before writing the next world into the live texture.
                    try ripple.compose(on: buffer, to: old, pipeline: pipeline)
                } else if color == nil {
                    try engine.encode(previous, to: old, using: buffer)
                }
                color = nil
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
