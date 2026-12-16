import CoreGraphics
import CoreVideo
import Foundation
import Metal
import simd

struct StarAtmosphere: Sendable {
    var style: TidestonePaletteStyle = .dayPaper
    var sun: Double = 0.28
    var weather: TidestoneWashDescriptor = .kilnOvertone
    var intensity: Double = 0
    var pitch: Double = 0
}

struct StarPlate {
    var piece: StarPiece
    var time: Double
    var playhead: Double?
    var touch: StarNote?
    var age: Double = 10
    var tip: SIMD2<Float>?
    var energy: Double = 0
    var still = false
    var atmosphere = StarAtmosphere()
    var destination: StarMovement?
    var thread: SIMD2<Float>?
    var curtain: Float = 0
    var ripple = SIMD4<Float>.zero

    var focus: Int?
    var pulses = SIMD4<Float>.zero
    var motif: Float = 0
    var inConcert = false
    var flight = [SIMD4<Float>]()
    var relays = [SIMD4<Float>]()
    var pausedPhase: Double = 0
    var movingGeometry = false
    var relics = [SIMD4<Float>]()
    var ribbons = [SIMD4<Float>]()
    var ribbonLights = SIMD8<UInt32>.zero
    var chosenRibbon: Float = -1

    var projection: Self {
        guard case let .suite(work, scene) = piece else { return self }
        var stage = self
        if motif == 0 { stage.motif = work.phrase?.score.staff ?? 0 }
        if scene.isInstrument { return stage }
        let fraction = playhead.map { max(0, $0 / work.duration) }
        switch scene {
        case .atlas:
            let chart = work.atlas.isEmpty && fraction != nil ? work.atlas.demonstration : work.atlas
            stage.piece = .atlas(chart)
            stage.playhead = fraction.map { $0 * ((chart.times.last ?? 0) + 0.48) }
        case .rail:
            stage.piece = .rail(work.rail)
            stage.playhead = fraction.map { $0 * max(4, work.rail.duration - 1.56) }
        case .reef:
            stage.piece = .reef(work.reef)
            stage.playhead = fraction.map { $0 * work.reef.duration }
        case .house, .lake: break
        }
        return stage
    }

    var movement: SIMD3<Float> {
        if case let .sketch(_, sky) = piece { return sky.weights }
        return SIMD3(inConcert ? 0 : motif, 0, 0)
    }

    fileprivate func marks(_ score: StarScore, pulse: Float) -> [StarMark] {
        var lines = [StarMark]()
        var lights = [StarMark]()
        let struck = touch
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

    fileprivate func kites(_ score: StarScore, aspect: Double, pulse: Float) -> [StarMark] {
        var lines = [StarMark]()
        var lights = [StarMark]()
        let clock = playhead ?? -1
        let scale = min(1.0, 10.0 / Double(max(1, score.notes.count)))
        var prior: StarNote?
        var previous: SIMD2<Float>?
        for note in score.notes {
            let position = note.point
            let age = clock - note.time
            let breeze = still ? 0 : 0.004 * sin(time * 1.54 + note.x * 7.2)
            let here = position + SIMD2<Float>(0, Float(breeze))
            let struck = touch?.point == position ? pulse : 0
            let flash = age < 0 || still ? 0 : Float(exp(-4.1 * age))
            if let previous, let prior {
                let fraction = Float((clock - prior.time) / max(0.01, note.time - prior.time))
                let active: Float = !still && (0...1).contains(fraction) ? 1 : 0
                lines.append(StarMark(ends: SIMD4(previous.x, previous.y, here.x, here.y),
                                      state: SIMD4(0, fraction, active, 0)))
            }
            let hue = Float(note.midi % 12)
            let radius = Float((0.014 + 0.016 * scale) * (aspect > 1 ? 1.12 : 1))
            lights.append(StarMark(ends: SIMD4(here.x, here.y, here.x, here.y),
                                   state: SIMD4(3, hue, max(flash, struck), radius)))
            previous = here
            prior = note
        }
        if thread != nil, let tip {
            lights.append(StarMark(ends: SIMD4(tip.x, tip.y, tip.x, tip.y),
                                   state: SIMD4(3, 1, destination == nil ? 0.4 : 0.94, 0.033)))
        }
        return lines + lights
    }

    fileprivate func constellation(_ atlas: StarAtlas, aspect: Double, pulse: Float) -> [StarMark] {
        var marks = [StarMark]()
        let times = atlas.times
        let clock = playhead ?? .infinity
        let path = atlas.path
        let visible = path.prefix(times.prefix(while: { $0 <= clock }).count)
        let beacon = visible.last ?? atlas.chart.route.first
        let stars = atlas.chart.stars.indices.map { SIMD2<Float>(atlas.center($0, aspect: aspect)) }
        func addLine(_ a: SIMD2<Float>, _ b: SIMD2<Float>, _ fraction: Float) {
            marks.append(StarMark(ends: SIMD4(a.x, a.y, b.x, b.y), state: SIMD4(0, fraction, 0, 0)))
        }
        for edge in atlas.remaining { addLine(stars[edge.a], stars[edge.b], 0) }
        for i in path.indices.dropFirst() {
            let fraction = (clock - times[i-1]) / (times[i] - times[i-1])
            addLine(stars[path[i-1]], stars[path[i]], Float(min(1, max(0, fraction))))
        }
        if let tip, let last = visible.last, !atlas.isSolved { addLine(stars[last], tip, 1) }
        for (i, a) in stars.enumerated() {
            let active = beacon == i
            let shimmer = still ? 0 : Float(0.42 + 0.24 * sin(time * 3.8))
            let intensity = active ? max(shimmer, pulse) : 0
            let state = SIMD4<Float>(2 + 0.2 * Float(atlas.ornament(i)), visible.contains(i) ? 1 : 0, intensity, active ? 1 : 0)
            marks.append(StarMark(ends: SIMD4(a.x, a.y, a.x, a.y), state: state))
        }
        return marks
    }
}

private struct StarMark {
    let ends: SIMD4<Float>
    let state: SIMD4<Float>

    init(ends: SIMD4<Float>, state: SIMD4<Float>) {
        self.ends = ends
        self.state = state
    }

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
    var resolution: SIMD2<Float>
    let time: Float
    let energy: Float
    let light: SIMD4<Float>
    var edition: SIMD4<Float>
    let paper: SIMD2<Float>
    let drift: SIMD2<Float>
    let climate: SIMD4<Float>

    init(_ plate: StarPlate, width: Int, height: Int) {
        resolution = SIMD2(Float(width), Float(height))
        time = Float(plate.time)
        let point = plate.touch?.point ?? SIMD2(0.47, 0.32)
        let pulse: Float = plate.still || plate.touch == nil ? 0 : Float(exp(-max(0, plate.age) * 4.15))
        energy = min(1, Float(plate.energy) + pulse)
        let weather = TidestoneWashDescriptor.allCases.firstIndex(of: plate.atmosphere.weather) ?? 0
        climate = SIMD4(Float(weather), Float(plate.atmosphere.intensity), Float(plate.energy),
                        Float(plate.atmosphere.pitch))
        let reveal = plate.still ? 1 : 1 - exp(-time * 1.64)
        light = SIMD4(point.x, point.y, pulse, reveal)
        let train = (time * 0.032 + 0.652).truncatingRemainder(dividingBy: 1.55) - 0.60
        edition = SIMD4(plate.movement, train)
        paper = SIMD2(plate.atmosphere.style == .dayPaper ? 0 : 1, plate.atmosphere.style == .oledAmber ? 1 : 0)
        drift = (point - SIMD2(repeating: 0.5)) * (0.006 * pulse)
    }
}

// Only immutable pipeline objects and a thread-safe Metal queue are shared between live and export.
final class StarRenderer: @unchecked Sendable {
    enum Failure: Error { case unavailable, buffer, render }
    static let shared = try? StarRenderer()
    let device: MTLDevice
    private let queue: MTLCommandQueue
    // Only opaque backgrounds need a second format. Keep all handwriting,
    // note contours and acoustic paths in the final presentation pass.
    private struct Paint {
        let landscape, meadow, atlas, rail, house, lake, reef: MTLRenderPipelineState
    }

    struct Exposure {
        let target: MTLTexture
        let previous: MTLTexture?
        let offset: Float
        let basalt: MTLTexture?
    }

    private let base: Paint
    private let deep: Paint?
    private let reconstruction: MTLRenderPipelineState?
    var canReconstruct: Bool { deep != nil && reconstruction != nil }
    private let ink, kites, atlasInk, relicInk, ribbonInk, flightInk: MTLRenderPipelineState
    private let replyInk: MTLRenderPipelineState?
    var canDrawAnswers: Bool { replyInk != nil }
    let transition: MTLRenderPipelineState?
    let edgeResolve: MTLRenderPipelineState?
    let reefBasalt: MTLRenderPipelineState?
    private let reefLive: MTLRenderPipelineState?
    var canCacheBasalt: Bool { reefBasalt != nil && reefLive != nil }

    init() throws {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
            throw Failure.unavailable
        }
        #if os(macOS)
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
        #else
        let library = try device.makeDefaultLibrary(bundle: Bundle(for: StarRenderer.self))
        #endif
        func pipeline(_ vertex: String, _ fragment: String, blend: Bool, format: MTLPixelFormat = .bgra8Unorm) throws -> MTLRenderPipelineState {
            let desc = MTLRenderPipelineDescriptor()
            desc.label = fragment
            // Metal accepts a pipeline without a fragment function. That
            // would leave our color attachment undefined. Make missing
            // optional passes fall back to direct rendering instead.
            guard let vertices = library.makeFunction(name: vertex),
                  let pixels = library.makeFunction(name: fragment) else { throw Failure.unavailable }
            desc.vertexFunction = vertices
            desc.fragmentFunction = pixels
            let color = desc.colorAttachments[0]!
            color.pixelFormat = format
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
        func paint(_ format: MTLPixelFormat) throws -> Paint {
            func make(_ fragment: String) throws -> MTLRenderPipelineState {
                try pipeline(format == .bgra8Unorm ? "meadowSkylightVertex" : "fieldSampleVertex",
                             fragment, blend: false, format: format)
            }
            return try Paint(landscape: make("starLoomFragment"), meadow: make("meadowConcertFragment"),
                             atlas: make("atlasFragment"), rail: make("paperRailFragment"),
                             house: make("harmonicHouseFragment"), lake: make("lakePavilionFragment"),
                             reef: make("glassReefFragment"))
        }
        base = try paint(.bgra8Unorm)
        deep = try? paint(.rgb10a2Unorm)
        reefBasalt = try? pipeline("fieldSampleVertex", "reefBasaltFragment", blend: false, format: .rgba16Float)
        reefLive = try? pipeline("fieldSampleVertex", "reefLiveFragment", blend: false, format: .rgb10a2Unorm)
        reconstruction = try? pipeline("meadowSkylightVertex", "fieldResolveFragment", blend: false)
        kites = try pipeline("loomInkVertex", "windScoreFragment", blend: true)
        atlasInk = try pipeline("loomInkVertex", "atlasInkFragment", blend: true)
        relicInk = try pipeline("fieldRelicVertex", "fieldRelicFragment", blend: true)
        ribbonInk = try pipeline("fieldThreadVertex", "fieldThreadFragment", blend: true)
        replyInk = try? pipeline("answerVertex", "answerFragment", blend: true)
        flightInk = try pipeline("scoreFlightVertex", "scoreFlightFragment", blend: true)
        ink = try pipeline("loomInkVertex", "loomInkFragment", blend: true)
        edgeResolve = try? pipeline("meadowSkylightVertex", "starEdgeFragment", blend: false)
        transition = try? pipeline("meadowSkylightVertex", "starTransitionFragment", blend: false)
    }

    // Two 32-entry lists describe 1024 tiles without allocating a screen-sized
    // buffer. The low byte covers bells, then currents, then duet strings.
    // Include the full pulse envelope, the wind bend and both subpixel phases.
    private func binReef(_ board: [SIMD4<Float>], frame: LoomFrame, encoder: MTLRenderCommandEncoder) {
        let scale = min(frame.resolution.x, frame.resolution.y) / frame.resolution
        let kind = Int(frame.climate.x + 0.5)
        let current: Float = (kind == 2 ? 0.36 : kind == 4 ? 0.122 : 0) * sqrt(min(1, max(0, frame.climate.y)))
        withUnsafeTemporaryAllocation(of: UInt32.self, capacity: 64) { bins in
            bins.initialize(repeating: 0)
            func mark(_ a: SIMD2<Float>, _ b: SIMD2<Float>, _ bit: Int) {
                let lo = simd_clamp(a * 32 - 0.001, .zero, SIMD2(repeating: 31))
                let hi = simd_clamp(b * 32 + 0.001, .zero, SIMD2(repeating: 31))
                let mask = UInt32(1) << bit
                for x in Int(lo.x)...Int(hi.x) { bins[x] |= mask }
                for y in Int(lo.y)...Int(hi.y) { bins[32 + y] |= mask }
            }
            for i in 0..<(board.count / 3) {
                let bud = board[3*i+1], link = board[3*i+3]
                let center = SIMD2(bud.x, bud.y)
                // Match the two outer tests in reefStage, widened for drift.
                let width = bud.z * (1.884 + 4.53 * (0.24 + current))
                mark(center - SIMD2(width, bud.z * 1.91) * scale,
                     center + SIMD2(width, bud.z * 4.53) * scale, i)
                let duet = link.w >= 2
                if duet || (link.w == 1 && (0...1).contains(link.z)) {
                    let end = SIMD2(link.x, link.y)
                    let margin = scale * (duet ? 0.219 : 0.349)
                    mark(simd_min(center, end) - margin, simd_max(center, end) + margin, i + (duet ? 16 : 8))
                }
            }
            encoder.setFragmentBytes(bins.baseAddress!, length: bins.count * MemoryLayout<UInt32>.stride, index: 2)
        }
    }

    func makeCommands() throws -> MTLCommandBuffer {
        guard let buffer = queue.makeCommandBuffer() else { throw Failure.buffer }
        return buffer
    }

    func draw(_ plate: StarPlate, to texture: MTLTexture) throws -> MTLCommandBuffer {
        let buffer = try makeCommands()
        try encode(plate, to: texture, using: buffer)
        return buffer
    }

    func encode(_ input: StarPlate, to texture: MTLTexture, using buffer: MTLCommandBuffer,
                exposure: Exposure? = nil) throws {
        let material: Paint
        if let exposure {
            guard let deep, canReconstruct, texture.pixelFormat == .rgb10a2Unorm,
                  exposure.target.pixelFormat == .bgra8Unorm else { throw Failure.unavailable }
            material = deep
        } else { material = base }
        let plate = input.projection
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard var encoder = buffer.makeRenderCommandEncoder(descriptor: pass)
        else { throw Failure.buffer }
        if let exposure {
            var offset = SIMD2(exposure.offset / Float(texture.width), exposure.offset / Float(texture.height))
            encoder.setVertexBytes(&offset, length: MemoryLayout<SIMD2<Float>>.stride, index: 0)
        }
        var frame = LoomFrame(plate, width: texture.width, height: texture.height)
        let stride = MemoryLayout<LoomFrame>.stride
        let aspect = Double(texture.width) / Double(texture.height)
        var board = [SIMD4<Float>]()
        var marks = [StarMark]()
        var overlay = ink
        encoder.setFragmentBytes(&frame, length: stride, index: 0)
        switch plate.piece {
        case let .suite(work, scene):
            encoder.setRenderPipelineState(scene == .house ? material.house : material.lake)
            board = work.mix.uniforms(scene, aspect: aspect, head: plate.playhead,
                                      focus: plate.focus, pulse: plate.pulses, paused: plate.pausedPhase)
        case let .meadow(score):
            encoder.setRenderPipelineState(material.meadow)
            let sky = plate.atmosphere
            var uniforms = MeadowMetalUniforms.makeStatic(
                pixelWidth: Float(texture.width), pixelHeight: Float(texture.height),
                ebbProgress: sky.sun, style: sky.style, wash: sky.weather, phaseTime: plate.time,
                isPlaying: !plate.still, compactDetail: false, audioEnergy: Double(frame.energy),
                fullBleedSquare: false
            )
            // Touch energy reaches the water directly. No SwiftUI clock or
            // per-frame position publication is needed to fade the rings.
            var tether = plate.ripple
            if tether.w == 0, let head = plate.playhead, !plate.still,
               let note = score.notes.last(where: { $0.time <= head }), head - note.time < 2 {
                tether = SIMD4(Float(note.x), Float(0.635 - 0.084 * note.y), Float(head - note.time), Float(note.strength * 0.66))
            }
            encoder.setFragmentBytes(&tether, length: MemoryLayout<SIMD4<Float>>.stride, index: 1)
            // A negative value fades the three destinations into the grass
            // when their touch area is occupied by music or clock controls.
            uniforms.pad0 = plate.curtain > 0 ? -plate.curtain : Float((plate.destination?.rawValue ?? -1) + 1)
            let gain = Float(min(1, max(0, sky.intensity)).squareRoot())
            uniforms.weatherA *= gain
            uniforms.weatherB.x *= gain
            uniforms.weatherB.y *= gain
            encoder.setFragmentBytes(&uniforms, length: MemoryLayout<MeadowMetalUniforms>.stride, index: 0)
            overlay = kites
            marks = plate.kites(score, aspect: aspect, pulse: frame.light.z)
        case let .atlas(map):
            encoder.setRenderPipelineState(material.atlas)
            overlay = atlasInk
            let elapsed = plate.playhead ?? .infinity
            let times = map.times
            let lit = max(0, times.prefix(while: { $0 <= elapsed }).count - 1)
            let total = map.chart.route.count - 1
            let partial = lit + 1 < times.count ? max(0, elapsed - times[lit]) / (times[lit + 1] - times[lit]) : 0
            let progress = (Double(lit) + partial) / Double(total)
            let finale = plate.still ? 3 : min(3, max(0, elapsed - (times.last ?? 0)))
            board = [SIMD4(Float(map.index), lit == total ? 1 : 0, Float(progress), Float(finale))]
            board.append(map.resonance)
            marks = plate.constellation(map, aspect: aspect, pulse: frame.light.z)
        case let .rail(train):
            encoder.setRenderPipelineState(material.rail)
            board = train.uniforms(time: plate.time, playhead: plate.playhead, aspect: aspect)
        case let .reef(garden):
            board = garden.uniforms(time: plate.time, playhead: plate.playhead, aspect: aspect)
            if let basalt = exposure?.basalt, let reefLive {
                binReef(board, frame: frame, encoder: encoder)
                encoder.setRenderPipelineState(reefLive)
                encoder.setFragmentTexture(basalt, index: 0)
            } else {
                encoder.setRenderPipelineState(material.reef)
            }
        case let .sketch(score, _):
            encoder.setRenderPipelineState(material.landscape)
            marks = plate.marks(score, pulse: frame.light.z)
        }
        guard marks.count <= 128, board.count <= 256 else {
            encoder.endEncoding()
            throw Failure.buffer
        }
        if !board.isEmpty {
            board.withUnsafeBytes { encoder.setFragmentBytes($0.baseAddress!, length: $0.count, index: 1) }
        }
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        if let exposure, let reconstruction {
            encoder.endEncoding()
            let target = exposure.target
            let composite = MTLRenderPassDescriptor()
            composite.colorAttachments[0].texture = target
            composite.colorAttachments[0].loadAction = .dontCare
            composite.colorAttachments[0].storeAction = .store
            guard let next = buffer.makeRenderCommandEncoder(descriptor: composite) else { throw Failure.buffer }
            encoder = next
            // Always present the negative phase first. Reversing the order
            // of half-precision arithmetic can toggle the last bit of color.
            let swapOrder = exposure.previous != nil && exposure.offset > 0
            let other = exposure.previous ?? texture
            var state = SIMD4<Float>(Float(texture.width), Float(texture.height),
                                     swapOrder ? -exposure.offset : exposure.offset,
                                     exposure.previous == nil ? 0 : 1)
            encoder.setRenderPipelineState(reconstruction)
            encoder.setFragmentBytes(&state, length: MemoryLayout<SIMD4<Float>>.stride, index: 0)
            encoder.setFragmentTexture(swapOrder ? other : texture, index: 0)
            encoder.setFragmentTexture(swapOrder ? texture : other, index: 1)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            // These vectors are drawn once at output resolution. They never
            // go through the temporal filter, including the fingertip.
            frame.resolution = SIMD2(Float(target.width), Float(target.height))
        }
        if !marks.isEmpty {
            encoder.setRenderPipelineState(overlay)
            encoder.setFragmentBytes(&frame, length: stride, index: 0)
            encoder.setVertexBytes(&frame, length: stride, index: 0)
            // At most 2 * 48 + 1 instances of 32 bytes, within Metal's inline byte limit.
            marks.withUnsafeBytes { bytes in
                encoder.setVertexBytes(bytes.baseAddress!, length: bytes.count, index: 1)
            }
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: marks.count)
        }
        // Thirty-two short segments follow the arc. Empty scores add no
        // render pass, texture or draw. Only the narrow stroke is shaded.
        if !plate.relays.isEmpty, plate.relays.count <= 32, let replyInk {
            encoder.setRenderPipelineState(replyInk)
            encoder.setVertexBytes(&frame, length: stride, index: 0)
            encoder.setFragmentBytes(&frame, length: stride, index: 0)
            plate.relays.withUnsafeBytes { bytes in
                encoder.setVertexBytes(bytes.baseAddress!, length: bytes.count, index: 1)
            }
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 66,
                                   instanceCount: plate.relays.count / 2)
        }
        if plate.inConcert, !plate.flight.isEmpty, plate.flight.count <= 120 {
            encoder.setRenderPipelineState(flightInk)
            encoder.setFragmentBytes(&frame, length: stride, index: 0)
            encoder.setVertexBytes(&frame, length: stride, index: 0)
            plate.flight.withUnsafeBytes { bytes in
                encoder.setVertexBytes(bytes.baseAddress!, length: bytes.count, index: 1)
            }
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: plate.flight.count)
        }
        if !plate.relics.isEmpty, plate.relics.count <= 12, plate.ribbons.count <= 186 {
            let style = plate.atmosphere.style
            frame.edition = SIMD4(style == .dayPaper ? 0 : 1, style == .oledAmber ? 1 : 0, plate.chosenRibbon, 0)
            encoder.setFragmentBytes(&frame, length: stride, index: 0)
            encoder.setVertexBytes(&frame, length: stride, index: 0)
            // Six complete paths use 2976 bytes, below Metal's inline limit.
            if !plate.ribbons.isEmpty {
                encoder.setRenderPipelineState(ribbonInk)
                var beads = plate.ribbonLights
                encoder.setVertexBytes(&beads, length: MemoryLayout<SIMD8<UInt32>>.stride, index: 2)
                plate.ribbons.withUnsafeBytes { encoder.setVertexBytes($0.baseAddress!, length: $0.count, index: 1) }
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: plate.ribbons.count)
            }
            encoder.setRenderPipelineState(relicInk)
            plate.relics.withUnsafeBytes { encoder.setVertexBytes($0.baseAddress!, length: $0.count, index: 1) }
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: plate.relics.count / 2)
        }
        encoder.endEncoding()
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
    func film(piece: StarPiece, phrase: StarPhrase? = nil, atmosphere: StarAtmosphere = StarAtmosphere(),
              progress: @escaping @Sendable (Double) -> Void) async throws -> URL {
        try Task.checkCancellation()
        let surface = try StarFilmSurface(renderer: self)
        let lead = 0.375
        let length = lead + piece.duration
        let notes = piece.events(aspect: Double(StarMovie.width) / Double(StarMovie.height), phrase: phrase)
        let pcm = StarInstrument.samples(
            events: notes.map { ($0.time + lead, $0.midi, $0.pan, $0.strength) },
            duration: length, tone: piece.tone
        )
        try Task.checkCancellation()
        return try await StarMovie.write(duration: length, render: { seconds, pixel in
            let clock = seconds - lead
            let hit = notes.last { $0.time <= clock }
            let plate = StarPlate(piece: piece, time: seconds, playhead: clock, touch: hit,
                                  age: hit.map { clock - $0.time } ?? 10, atmosphere: atmosphere)
            try surface.paint(plate, to: pixel)
        }, audio: pcm, progress: progress)
    }
}

extension StarImprint {
    /// Only called on an export or thumbnail worker. No readback on the live surface.
    func image(width: Int, height: Int, night: Bool, wash: TidestoneWashDescriptor) -> CGImage? {
        guard (1...4096).contains(width), (1...4096).contains(height), let renderer = StarRenderer.shared else { return nil }
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width,
                                                            height: height, mipmapped: false)
        desc.storageMode = .shared
        desc.usage = .renderTarget
        let sky = StarAtmosphere(style: night ? .nightBasalt : .dayPaper, sun: sun, weather: wash,
                                 intensity: intensity, pitch: pitch)
        var plate = StarPlate(piece: piece, time: 7.25, playhead: nil, touch: nil, energy: 0.16, atmosphere: sky)
        if let habitat, let mix = habitat.mix {
            plate.paintField(mix, map: habitat.map ?? FieldMap(), canvas: FieldCanvas(aspect: Double(width) / Double(height)),
                             snapshot: nil, selected: nil, editing: false)
        }
        guard let texture = renderer.device.makeTexture(descriptor: desc),
              let commands = try? renderer.draw(plate, to: texture) else { return nil }
        commands.commit()
        commands.waitUntilCompleted()
        guard commands.status == .completed else { return nil }
        var data = Data(count: width * height * 4)
        data.withUnsafeMutableBytes {
            texture.getBytes($0.baseAddress!, bytesPerRow: width * 4,
                             from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        }
        let format = CGBitmapInfo.byteOrder32Little.union(CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue))
        guard let provider = CGDataProvider(data: data as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB)
        else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                       space: space, bitmapInfo: format, provider: provider, decode: nil,
                       shouldInterpolate: true, intent: .defaultIntent)
    }
}
