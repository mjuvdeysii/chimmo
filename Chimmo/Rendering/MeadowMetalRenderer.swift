import CoreGraphics
import Foundation
import simd
#if os(iOS)
import Metal
import MetalKit
import QuartzCore
import UIKit
#endif

// MARK: - Shared GPU Uniform Layout (Matched Byte-for-Byte with MeadowSkylightShaders.metal)

/// 16-byte aligned uniform payload matching `struct MeadowUniforms` in `MeadowSkylightShaders.metal` (stride: 320 bytes).
internal struct MeadowMetalUniforms: Sendable {
    var resolution: SIMD2<Float>
    var time: Float
    var ebbProgress: Float

    var isNight: Float
    var isOledAmber: Float
    var isPlaying: Float
    var audioEnergy: Float

    var compactDetail: Float
    var starOpacity: Float
    var isCrescentMoon: Float
    var fireflyIntensity: Float

    // weatherA: x=rainBrown, y=streamWater, z=breezePink, w=distantThunder
    // weatherB: x=kilnOvertone, y=mistWhite, z=mieBlink, w=mouBlink
    var weatherA: SIMD4<Float>
    var weatherB: SIMD4<Float>

    var skyZenith: SIMD4<Float>
    var skyMid: SIMD4<Float>
    var skyHorizon: SIMD4<Float>
    var celestialCore: SIMD4<Float>
    var celestialHalo: SIMD4<Float>
    var cloudBody: SIMD4<Float>
    var cloudRim: SIMD4<Float>
    var farMountain: SIMD4<Float>
    var valleyMist: SIMD4<Float>
    var distantBay: SIMD4<Float>
    var midHill: SIMD4<Float>
    var midHillRim: SIMD4<Float>
    var foreMeadow: SIMD4<Float>
    var foreGrass: SIMD4<Float>

    var celestialUV: SIMD2<Float>
    var fullBleedSquare: Float
    var pad0: Float

    nonisolated static func weatherWeights(for wash: TidestoneWashDescriptor) -> (SIMD4<Float>, SIMD2<Float>) {
        switch wash {
        case .rainBrown:      return (SIMD4<Float>(1, 0, 0, 0), SIMD2<Float>(0, 0))
        case .streamWater:    return (SIMD4<Float>(0, 1, 0, 0), SIMD2<Float>(0, 0))
        case .breezePink:     return (SIMD4<Float>(0, 0, 1, 0), SIMD2<Float>(0, 0))
        case .distantThunder: return (SIMD4<Float>(0, 0, 0, 1), SIMD2<Float>(0, 0))
        case .kilnOvertone:   return (SIMD4<Float>(0, 0, 0, 0), SIMD2<Float>(1, 0))
        case .mistWhite:      return (SIMD4<Float>(0, 0, 0, 0), SIMD2<Float>(0, 1))
        }
    }

    nonisolated static func simd4(_ rgb: MeadowSkylightScene.RGB) -> SIMD4<Float> {
        SIMD4<Float>(Float(rgb.r), Float(rgb.g), Float(rgb.b), 1.0)
    }

    nonisolated static func makeStatic(
        pixelWidth: Float,
        pixelHeight: Float,
        ebbProgress: Double,
        style: TidestonePaletteStyle,
        wash: TidestoneWashDescriptor,
        phaseTime: Double,
        isPlaying: Bool,
        compactDetail: Bool,
        audioEnergy: Double,
        fullBleedSquare: Bool
    ) -> MeadowMetalUniforms {
        let clampedP = ebbProgress.isFinite ? max(0.0, min(1.0, ebbProgress)) : 0.0
        let clampedTime = phaseTime.isFinite ? max(0.0, phaseTime) : 0.0
        let clampedAudio = audioEnergy.isFinite ? max(0.0, min(1.0, audioEnergy)) : 0.0
        let atm = MeadowSkylightScene.atmosphere(forProgress: clampedP, style: style, wash: wash)
        let breath = isPlaying ? sin(clampedTime * 0.72) * (0.008 + clampedAudio * 0.006) : 0.0
        let cel = MeadowSkylightScene.celestialCenter(forProgress: clampedP, breathOffset: breath)
        let firefly = MeadowSkylightScene.fireflyIntensity(forProgress: clampedP, style: style)
        let (wA, wB2) = weatherWeights(for: wash)
        let mieBlink = isPlaying ? MeadowSkylightScene.blinkFactor(at: clampedTime, period: 4.8, phaseOffset: 0.0) : 1.0
        let mouBlink = isPlaying ? MeadowSkylightScene.blinkFactor(at: clampedTime, period: 5.7, phaseOffset: 2.3) : 1.0

        return MeadowMetalUniforms(
            resolution: SIMD2<Float>(max(1.0, pixelWidth), max(1.0, pixelHeight)),
            time: Float(clampedTime),
            ebbProgress: Float(clampedP),
            isNight: style == .dayPaper ? 0.0 : 1.0,
            isOledAmber: style == .oledAmber ? 1.0 : 0.0,
            isPlaying: isPlaying ? 1.0 : 0.0,
            audioEnergy: Float(clampedAudio),
            compactDetail: compactDetail ? 1.0 : 0.0,
            starOpacity: Float(atm.starOpacity),
            isCrescentMoon: atm.isCrescentMoon ? 1.0 : 0.0,
            fireflyIntensity: Float(firefly),
            weatherA: wA,
            weatherB: SIMD4<Float>(wB2.x, wB2.y, Float(mieBlink), Float(mouBlink)),
            skyZenith: simd4(atm.skyZenith),
            skyMid: simd4(atm.skyMid),
            skyHorizon: simd4(atm.skyHorizon),
            celestialCore: simd4(atm.celestialCore),
            celestialHalo: simd4(atm.celestialHalo),
            cloudBody: simd4(atm.cloudBody),
            cloudRim: simd4(atm.cloudRim),
            farMountain: simd4(atm.farMountain),
            valleyMist: simd4(atm.valleyMist),
            distantBay: simd4(atm.distantBay),
            midHill: simd4(atm.midHill),
            midHillRim: simd4(atm.midHillRim),
            foreMeadow: simd4(atm.foreMeadow),
            foreGrass: simd4(atm.foreGrass),
            celestialUV: SIMD2<Float>(Float(cel.x), Float(cel.y)),
            fullBleedSquare: fullBleedSquare ? 1.0 : 0.0,
            pad0: 0.0
        )
    }
}

// MARK: - Shared Thread-Safe Metal Device & Pipelines

#if os(iOS)
internal final class MeadowMetalResources: @unchecked Sendable {
    static let shared: MeadowMetalResources? = MeadowMetalResources()

    let device: MTLDevice
    let commandQueue: MTLCommandQueue
    let bgraPipeline: MTLRenderPipelineState
    let rgbaPipeline: MTLRenderPipelineState

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue() else {
            return nil
        }

        let library: MTLLibrary?
        if let bundleLib = try? device.makeDefaultLibrary(bundle: Bundle(for: MeadowMetalResources.self)) {
            library = bundleLib
        } else {
            library = device.makeDefaultLibrary()
        }

        guard let lib = library,
              let vertexFn = lib.makeFunction(name: "meadowSkylightVertex"),
              let fragmentFn = lib.makeFunction(name: "meadowSkylightFragment") else {
            return nil
        }

        func buildPipeline(pixelFormat: MTLPixelFormat) -> MTLRenderPipelineState? {
            let desc = MTLRenderPipelineDescriptor()
            desc.label = "Chimmo.MeadowSkylight.\(pixelFormat.rawValue)"
            desc.vertexFunction = vertexFn
            desc.fragmentFunction = fragmentFn
            desc.colorAttachments[0].pixelFormat = pixelFormat
            return try? device.makeRenderPipelineState(descriptor: desc)
        }

        guard let bgra = buildPipeline(pixelFormat: .bgra8Unorm),
              let rgba = buildPipeline(pixelFormat: .rgba8Unorm) else {
            return nil
        }

        self.device = device
        self.commandQueue = queue
        self.bgraPipeline = bgra
        self.rgbaPipeline = rgba
    }
}

// MARK: - Thread-Safe Offscreen Metal Exporter (1200x1540 Keepsakes & 1024x1024 Lock Screen Artwork)

/// Thread-safe, pure-offline GPU renderer for high-resolution `Meadow Keepsake` plates and Lock Screen artwork.
/// Automatically falls back to `nil` if Metal is unavailable so callers can cleanly invoke `TidestoneCoreGraphicsRenderer.drawPlate`.
public enum MeadowMetalOffscreenRenderer {
    nonisolated public static var isAvailable: Bool {
        MeadowMetalResources.shared != nil
    }

    nonisolated public static func renderPlateCGImage(
        pixelWidth: Int,
        pixelHeight: Int,
        ebbProgress: Double,
        isNight: Bool,
        paletteStyle: TidestonePaletteStyle? = nil,
        phaseTime: Double = 1.2,
        wash: TidestoneWashDescriptor = .kilnOvertone,
        isPlaying: Bool = true,
        compactDetail: Bool = false,
        audioEnergy: Double = 0.0,
        fullBleedSquare: Bool = false
    ) -> CGImage? {
        guard let res = MeadowMetalResources.shared else { return nil }
        let width = max(32, min(4096, pixelWidth))
        let height = max(32, min(4096, pixelHeight))

        let texDesc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba8Unorm,
            width: width,
            height: height,
            mipmapped: false
        )
        texDesc.usage = [.renderTarget, .shaderRead]
        texDesc.storageMode = .shared

        guard let texture = res.device.makeTexture(descriptor: texDesc),
              let commandBuffer = res.commandQueue.makeCommandBuffer() else {
            return nil
        }

        let resolvedStyle = paletteStyle ?? (isNight ? .nightBasalt : .dayPaper)
        var uniforms = MeadowMetalUniforms.makeStatic(
            pixelWidth: Float(width),
            pixelHeight: Float(height),
            ebbProgress: ebbProgress,
            style: resolvedStyle,
            wash: wash,
            phaseTime: phaseTime,
            isPlaying: isPlaying,
            compactDetail: compactDetail,
            audioEnergy: audioEnergy,
            fullBleedSquare: fullBleedSquare
        )

        let rpd = MTLRenderPassDescriptor()
        rpd.colorAttachments[0].texture = texture
        rpd.colorAttachments[0].loadAction = .clear
        rpd.colorAttachments[0].storeAction = .store
        rpd.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)

        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: rpd) else {
            return nil
        }
        encoder.setRenderPipelineState(res.rgbaPipeline)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<MeadowMetalUniforms>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()

        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        guard commandBuffer.status == .completed else { return nil }

        let bytesPerRow = width * 4
        var rawData = Data(count: bytesPerRow * height)
        rawData.withUnsafeMutableBytes { buf in
            guard let base = buf.baseAddress else { return }
            texture.getBytes(
                base,
                bytesPerRow: bytesPerRow,
                from: MTLRegionMake2D(0, 0, width, height),
                mipmapLevel: 0
            )
        }

        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let provider = CGDataProvider(data: rawData as CFData) else {
            return nil
        }

        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue)
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo,
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: .defaultIntent
        )
    }

    nonisolated public static func renderPlateUIImage(
        pixelWidth: Int,
        pixelHeight: Int,
        ebbProgress: Double,
        isNight: Bool,
        paletteStyle: TidestonePaletteStyle? = nil,
        phaseTime: Double = 1.2,
        wash: TidestoneWashDescriptor = .kilnOvertone,
        isPlaying: Bool = true,
        compactDetail: Bool = false,
        audioEnergy: Double = 0.0,
        fullBleedSquare: Bool = false
    ) -> UIImage? {
        guard let cg = renderPlateCGImage(
            pixelWidth: pixelWidth,
            pixelHeight: pixelHeight,
            ebbProgress: ebbProgress,
            isNight: isNight,
            paletteStyle: paletteStyle,
            phaseTime: phaseTime,
            wash: wash,
            isPlaying: isPlaying,
            compactDetail: compactDetail,
            audioEnergy: audioEnergy,
            fullBleedSquare: fullBleedSquare
        ) else {
            return nil
        }
        return UIImage(cgImage: cg, scale: 1.0, orientation: .up)
    }
}

// MARK: - Live Adaptive 30/60fps MTKView Coordinator with Smooth Weather & Skylight Interpolation

@MainActor
internal final class MeadowMetalLiveCoordinator: NSObject, MTKViewDelegate {
    private let resources: MeadowMetalResources

    // Target state pushed from SwiftUI
    var targetEbbProgress: Double
    var targetStyle: TidestonePaletteStyle
    var targetWash: TidestoneWashDescriptor
    var targetPhaseTime: Double
    var targetIsPlaying: Bool
    var targetIsAnimating: Bool
    var targetCompactDetail: Bool
    var targetAudioEnergy: Double
    var audioEnergyProvider: (() -> Double)?
    var reduceMotion: Bool

    // Smoothly damped real-time GPU state
    private var currentEbbProgress: Double
    private var currentIsNight: Float
    private var currentIsOled: Float
    private var currentIsPlaying: Float
    private var currentAudioEnergy: Float
    private var currentWeatherA: SIMD4<Float>
    private var currentWeatherB2: SIMD2<Float>
    private var currentPalette: [SIMD4<Float>]
    private var currentStarOpacity: Float
    private var currentCrescent: Float
    private var currentFirefly: Float

    private var elapsedTime: Double
    private var lastFrameMonotonic: CFTimeInterval = 0
    private var highFPSUntilMonotonic: CFTimeInterval = 0

    init(
        resources: MeadowMetalResources,
        ebbProgress: Double,
        style: TidestonePaletteStyle,
        wash: TidestoneWashDescriptor,
        phaseTime: Double,
        isPlaying: Bool,
        isAnimating: Bool,
        compactDetail: Bool,
        audioEnergy: Double,
        audioEnergyProvider: (() -> Double)? = nil,
        reduceMotion: Bool
    ) {
        let clampedP = ebbProgress.isFinite ? max(0.0, min(1.0, ebbProgress)) : 0.0
        let clampedTime = phaseTime.isFinite ? max(0.0, phaseTime) : 0.0
        let rawInitialAudio = audioEnergyProvider?() ?? audioEnergy
        let clampedAudio = rawInitialAudio.isFinite ? max(0.0, min(1.0, rawInitialAudio)) : 0.0

        self.resources = resources
        self.targetEbbProgress = clampedP
        self.targetStyle = style
        self.targetWash = wash
        self.targetPhaseTime = clampedTime
        self.targetIsPlaying = isPlaying
        self.targetIsAnimating = isAnimating
        self.targetCompactDetail = compactDetail
        self.targetAudioEnergy = clampedAudio
        self.audioEnergyProvider = audioEnergyProvider
        self.reduceMotion = reduceMotion

        self.currentEbbProgress = clampedP
        self.currentIsNight = style == .dayPaper ? 0.0 : 1.0
        self.currentIsOled = style == .oledAmber ? 1.0 : 0.0
        self.currentIsPlaying = isPlaying ? 1.0 : 0.0
        self.currentAudioEnergy = Float(clampedAudio)

        let (wA, wB2) = MeadowMetalUniforms.weatherWeights(for: wash)
        self.currentWeatherA = wA
        self.currentWeatherB2 = wB2

        let atm = MeadowSkylightScene.atmosphere(forProgress: clampedP, style: style, wash: wash)
        self.currentPalette = Self.extractPalette(atm)
        self.currentStarOpacity = Float(atm.starOpacity)
        self.currentCrescent = atm.isCrescentMoon ? 1.0 : 0.0
        self.currentFirefly = Float(MeadowSkylightScene.fireflyIntensity(forProgress: clampedP, style: style))
        self.elapsedTime = clampedTime
        super.init()
    }

    func sync(
        to view: MTKView,
        ebbProgress: Double,
        style: TidestonePaletteStyle,
        wash: TidestoneWashDescriptor,
        phaseTime: Double,
        isPlaying: Bool,
        isAnimating: Bool,
        compactDetail: Bool,
        audioEnergy: Double,
        audioEnergyProvider: (() -> Double)? = nil,
        reduceMotion: Bool
    ) {
        let clampedP = ebbProgress.isFinite ? max(0.0, min(1.0, ebbProgress)) : 0.0
        let clampedTime = phaseTime.isFinite ? max(0.0, phaseTime) : 0.0
        let clampedAudio = audioEnergy.isFinite ? max(0.0, min(1.0, audioEnergy)) : 0.0

        let interactiveTransition =
            abs(clampedP - targetEbbProgress) > 0.0001 ||
            style != targetStyle ||
            wash != targetWash

        let changed =
            interactiveTransition ||
            isPlaying != targetIsPlaying ||
            isAnimating != targetIsAnimating ||
            compactDetail != targetCompactDetail ||
            (audioEnergyProvider == nil && abs(clampedAudio - targetAudioEnergy) > 0.002) ||
            reduceMotion != self.reduceMotion ||
            (!isAnimating && abs(clampedTime - targetPhaseTime) > 0.001)

        targetEbbProgress = clampedP
        targetStyle = style
        targetWash = wash
        targetPhaseTime = clampedTime
        targetIsPlaying = isPlaying
        targetIsAnimating = isAnimating
        targetCompactDetail = compactDetail
        self.audioEnergyProvider = audioEnergyProvider
        if audioEnergyProvider == nil {
            targetAudioEnergy = clampedAudio
        }
        self.reduceMotion = reduceMotion

        let rawScale: CGFloat
        if let windowScale = view.window?.screen.scale, windowScale > 0 {
            rawScale = windowScale
        } else if view.traitCollection.displayScale > 0 {
            rawScale = view.traitCollection.displayScale
        } else {
            rawScale = 2.0
        }
        let cappedScale = max(1.0, min(rawScale, 1.5))
        if abs(view.contentScaleFactor - cappedScale) > 0.01 {
            view.contentScaleFactor = cappedScale
        }

        let shouldRunLiveLoop = isAnimating && !reduceMotion
        if shouldRunLiveLoop {
            if interactiveTransition {
                highFPSUntilMonotonic = CACurrentMediaTime() + 0.65
                if view.preferredFramesPerSecond != 60 {
                    view.preferredFramesPerSecond = 60
                }
            }
            if view.isPaused {
                lastFrameMonotonic = CACurrentMediaTime()
                view.enableSetNeedsDisplay = false
                view.isPaused = false
            }
        } else {
            snapToTarget()
            if !view.isPaused {
                view.isPaused = true
                view.enableSetNeedsDisplay = true
            }
            if changed || view.enableSetNeedsDisplay {
                view.setNeedsDisplay()
            }
        }
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        if view.isPaused {
            view.setNeedsDisplay()
        }
    }

    func draw(in view: MTKView) {
        let size = view.drawableSize
        guard size.width >= 2, size.height >= 2,
              let renderPass = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable,
              let commandBuffer = resources.commandQueue.makeCommandBuffer() else {
            return
        }

        if let provider = audioEnergyProvider {
            let liveSample = provider()
            if liveSample.isFinite {
                targetAudioEnergy = max(0.0, min(1.0, liveSample))
            }
        }

        let shouldRunLiveLoop = targetIsAnimating && !reduceMotion
        if shouldRunLiveLoop {
            let now = CACurrentMediaTime()
            if now > highFPSUntilMonotonic && view.preferredFramesPerSecond != 30 {
                view.preferredFramesPerSecond = 30
            }
            let dt: Double
            if lastFrameMonotonic > 0 {
                dt = max(0.0, min(0.067, now - lastFrameMonotonic))
            } else {
                dt = 1.0 / Double(max(30, view.preferredFramesPerSecond))
            }
            lastFrameMonotonic = now
            stepSimulation(dt: dt)
        } else {
            snapToTarget()
        }

        var uniforms = buildCurrentUniforms(pixelWidth: Float(size.width), pixelHeight: Float(size.height))

        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: renderPass) else {
            return
        }
        encoder.setRenderPipelineState(resources.bgraPipeline)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<MeadowMetalUniforms>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()

        commandBuffer.present(drawable)
        commandBuffer.commit()
    }

    private func snapToTarget() {
        currentEbbProgress = targetEbbProgress
        currentIsNight = targetStyle == .dayPaper ? 0.0 : 1.0
        currentIsOled = targetStyle == .oledAmber ? 1.0 : 0.0
        currentIsPlaying = targetIsPlaying ? 1.0 : 0.0
        currentAudioEnergy = Float(targetAudioEnergy)
        let (wA, wB2) = MeadowMetalUniforms.weatherWeights(for: targetWash)
        currentWeatherA = wA
        currentWeatherB2 = wB2

        let atm = MeadowSkylightScene.atmosphere(forProgress: targetEbbProgress, style: targetStyle, wash: targetWash)
        currentPalette = Self.extractPalette(atm)
        currentStarOpacity = Float(atm.starOpacity)
        currentCrescent = atm.isCrescentMoon ? 1.0 : 0.0
        currentFirefly = Float(MeadowSkylightScene.fireflyIntensity(forProgress: targetEbbProgress, style: targetStyle))
        if !targetIsAnimating || reduceMotion {
            elapsedTime = targetPhaseTime
        }
    }

    private func stepSimulation(dt: Double) {
        elapsedTime += dt

        let fastAlpha = Float(1.0 - exp(-dt * 12.0))
        let smoothAlpha = Float(1.0 - exp(-dt * 5.8))
        let doubleFast = 1.0 - exp(-dt * 12.0)

        currentEbbProgress += (targetEbbProgress - currentEbbProgress) * doubleFast

        let goalNight: Float = targetStyle == .dayPaper ? 0.0 : 1.0
        let goalOled: Float = targetStyle == .oledAmber ? 1.0 : 0.0
        let goalPlay: Float = targetIsPlaying ? 1.0 : 0.0
        let goalAudio: Float = Float(targetAudioEnergy)

        currentIsNight += (goalNight - currentIsNight) * smoothAlpha
        currentIsOled += (goalOled - currentIsOled) * smoothAlpha
        currentIsPlaying += (goalPlay - currentIsPlaying) * fastAlpha
        currentAudioEnergy += (goalAudio - currentAudioEnergy) * fastAlpha

        let (goalWA, goalWB2) = MeadowMetalUniforms.weatherWeights(for: targetWash)
        currentWeatherA += (goalWA - currentWeatherA) * smoothAlpha
        currentWeatherB2 += (goalWB2 - currentWeatherB2) * smoothAlpha

        // Normalize weather weights safely so blended effects stay balanced
        let wSum = currentWeatherA.x + currentWeatherA.y + currentWeatherA.z + currentWeatherA.w + currentWeatherB2.x + currentWeatherB2.y
        if wSum > 0.0001 {
            let inv = 1.0 / wSum
            currentWeatherA *= inv
            currentWeatherB2 *= inv
        }

        let targetAtm = MeadowSkylightScene.atmosphere(forProgress: currentEbbProgress, style: targetStyle, wash: targetWash)
        let targetPal = Self.extractPalette(targetAtm)
        for i in 0..<currentPalette.count {
            currentPalette[i] += (targetPal[i] - currentPalette[i]) * smoothAlpha
        }

        currentStarOpacity += (Float(targetAtm.starOpacity) - currentStarOpacity) * smoothAlpha
        let goalCrescent: Float = targetAtm.isCrescentMoon ? 1.0 : 0.0
        currentCrescent += (goalCrescent - currentCrescent) * fastAlpha
        let goalFirefly = Float(MeadowSkylightScene.fireflyIntensity(forProgress: currentEbbProgress, style: targetStyle))
        currentFirefly += (goalFirefly - currentFirefly) * smoothAlpha
    }

    private func buildCurrentUniforms(pixelWidth: Float, pixelHeight: Float) -> MeadowMetalUniforms {
        let breath = Double(currentIsPlaying) * sin(elapsedTime * 0.72) * (0.008 + Double(currentAudioEnergy) * 0.006)
        let cel = MeadowSkylightScene.celestialCenter(forProgress: currentEbbProgress, breathOffset: breath)

        let mieBlink = (targetIsAnimating && !reduceMotion)
            ? MeadowSkylightScene.blinkFactor(at: elapsedTime, period: 4.8, phaseOffset: 0.0)
            : 1.0
        let mouBlink = (targetIsAnimating && !reduceMotion)
            ? MeadowSkylightScene.blinkFactor(at: elapsedTime, period: 5.7, phaseOffset: 2.3)
            : 1.0

        let isSquare = abs(pixelWidth - pixelHeight) < max(pixelWidth, pixelHeight) * 0.08

        return MeadowMetalUniforms(
            resolution: SIMD2<Float>(max(1.0, pixelWidth), max(1.0, pixelHeight)),
            time: Float(elapsedTime),
            ebbProgress: Float(currentEbbProgress),
            isNight: currentIsNight,
            isOledAmber: currentIsOled,
            isPlaying: currentIsPlaying,
            audioEnergy: currentAudioEnergy,
            compactDetail: targetCompactDetail ? 1.0 : 0.0,
            starOpacity: currentStarOpacity,
            isCrescentMoon: currentCrescent,
            fireflyIntensity: currentFirefly,
            weatherA: currentWeatherA,
            weatherB: SIMD4<Float>(currentWeatherB2.x, currentWeatherB2.y, Float(mieBlink), Float(mouBlink)),
            skyZenith: currentPalette[0],
            skyMid: currentPalette[1],
            skyHorizon: currentPalette[2],
            celestialCore: currentPalette[3],
            celestialHalo: currentPalette[4],
            cloudBody: currentPalette[5],
            cloudRim: currentPalette[6],
            farMountain: currentPalette[7],
            valleyMist: currentPalette[8],
            distantBay: currentPalette[9],
            midHill: currentPalette[10],
            midHillRim: currentPalette[11],
            foreMeadow: currentPalette[12],
            foreGrass: currentPalette[13],
            celestialUV: SIMD2<Float>(Float(cel.x), Float(cel.y)),
            fullBleedSquare: isSquare ? 1.0 : 0.0,
            pad0: 0.0
        )
    }

    private static func extractPalette(_ atm: MeadowSkylightScene.Atmosphere) -> [SIMD4<Float>] {
        [
            MeadowMetalUniforms.simd4(atm.skyZenith),
            MeadowMetalUniforms.simd4(atm.skyMid),
            MeadowMetalUniforms.simd4(atm.skyHorizon),
            MeadowMetalUniforms.simd4(atm.celestialCore),
            MeadowMetalUniforms.simd4(atm.celestialHalo),
            MeadowMetalUniforms.simd4(atm.cloudBody),
            MeadowMetalUniforms.simd4(atm.cloudRim),
            MeadowMetalUniforms.simd4(atm.farMountain),
            MeadowMetalUniforms.simd4(atm.valleyMist),
            MeadowMetalUniforms.simd4(atm.distantBay),
            MeadowMetalUniforms.simd4(atm.midHill),
            MeadowMetalUniforms.simd4(atm.midHillRim),
            MeadowMetalUniforms.simd4(atm.foreMeadow),
            MeadowMetalUniforms.simd4(atm.foreGrass)
        ]
    }
}
#endif
