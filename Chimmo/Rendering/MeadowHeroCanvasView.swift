import SwiftUI
#if os(iOS)
import MetalKit
#endif

/// Real-time adaptive 30/60fps Metal volumetric prairie skylight & 3D Dehua porcelain diorama hero canvas.
/// Drives its own smooth internal Metal GPU render loop when `isAnimating && !reduceMotion`,
/// pauses cleanly to zero idle GPU draw when paused, caps live drawable scale at 1.5x for cool thermals,
/// and falls back gracefully to `TidestonePlateCanvasView` if Metal is unavailable.
public struct MeadowHeroCanvasView: View {
    public let ebbProgress: Double
    public let isNight: Bool
    public var paletteStyle: TidestonePaletteStyle?
    public var phaseTime: Double
    public var wash: TidestoneWashDescriptor
    public var isPlaying: Bool
    public var isAnimating: Bool
    public var compactDetail: Bool
    public var deckledClip: Bool
    public var audioEnergy: Double
    public var audioEnergyProvider: (() -> Double)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        ebbProgress: Double,
        isNight: Bool,
        paletteStyle: TidestonePaletteStyle? = nil,
        phaseTime: Double = 0.0,
        wash: TidestoneWashDescriptor = .kilnOvertone,
        isPlaying: Bool = false,
        isAnimating: Bool = true,
        compactDetail: Bool = false,
        deckledClip: Bool = true,
        audioEnergy: Double = 0.0,
        audioEnergyProvider: (() -> Double)? = nil
    ) {
        self.ebbProgress = ebbProgress
        self.isNight = isNight
        self.paletteStyle = paletteStyle
        self.phaseTime = phaseTime
        self.wash = wash
        self.isPlaying = isPlaying
        self.isAnimating = isAnimating
        self.compactDetail = compactDetail
        self.deckledClip = deckledClip
        self.audioEnergy = audioEnergy
        self.audioEnergyProvider = audioEnergyProvider
    }

    private var resolvedStyle: TidestonePaletteStyle {
        paletteStyle ?? (isNight ? .nightBasalt : .dayPaper)
    }

    public var body: some View {
        Group {
            #if os(iOS)
            if let resources = MeadowMetalResources.shared {
                MeadowMetalSurfaceRepresentable(
                    resources: resources,
                    ebbProgress: ebbProgress,
                    style: resolvedStyle,
                    phaseTime: phaseTime,
                    wash: wash,
                    isPlaying: isPlaying,
                    isAnimating: isAnimating,
                    compactDetail: compactDetail,
                    audioEnergy: audioEnergy,
                    audioEnergyProvider: audioEnergyProvider,
                    reduceMotion: reduceMotion
                )
            } else {
                fallbackCanvas
            }
            #else
            fallbackCanvas
            #endif
        }
        .modifier(MeadowDeckledClipModifier(enabled: deckledClip, compactDetail: compactDetail))
    }

    private var fallbackCanvas: some View {
        TidestonePlateCanvasView(
            ebbProgress: ebbProgress,
            isNight: isNight,
            paletteStyle: paletteStyle,
            phaseTime: phaseTime,
            wash: wash,
            isPlaying: isPlaying,
            compactDetail: compactDetail,
            deckledClip: false,
            audioEnergy: audioEnergyProvider?() ?? audioEnergy
        )
    }
}

private struct MeadowDeckledClipModifier: ViewModifier {
    let enabled: Bool
    let compactDetail: Bool

    func body(content: Content) -> some View {
        if enabled {
            content.clipShape(
                RoundedRectangle(cornerRadius: compactDetail ? 14 : 22, style: .continuous)
            )
        } else {
            content
        }
    }
}

#if os(iOS)
private final class CappedScaleMTKView: MTKView {
    override func didMoveToWindow() {
        super.didMoveToWindow()
        applyCappedLiveScale()
    }

    func applyCappedLiveScale() {
        let rawScale: CGFloat
        if let windowScale = window?.screen.scale, windowScale > 0 {
            rawScale = windowScale
        } else if traitCollection.displayScale > 0 {
            rawScale = traitCollection.displayScale
        } else {
            rawScale = 2.0
        }
        let capped = max(1.0, min(rawScale, 1.5))
        if abs(contentScaleFactor - capped) > 0.01 {
            contentScaleFactor = capped
        }
    }
}

private struct MeadowMetalSurfaceRepresentable: UIViewRepresentable {
    let resources: MeadowMetalResources
    let ebbProgress: Double
    let style: TidestonePaletteStyle
    let phaseTime: Double
    let wash: TidestoneWashDescriptor
    let isPlaying: Bool
    let isAnimating: Bool
    let compactDetail: Bool
    let audioEnergy: Double
    let audioEnergyProvider: (() -> Double)?
    let reduceMotion: Bool

    func makeCoordinator() -> MeadowMetalLiveCoordinator {
        MeadowMetalLiveCoordinator(
            resources: resources,
            ebbProgress: ebbProgress,
            style: style,
            wash: wash,
            phaseTime: phaseTime,
            isPlaying: isPlaying,
            isAnimating: isAnimating,
            compactDetail: compactDetail,
            audioEnergy: audioEnergy,
            audioEnergyProvider: audioEnergyProvider,
            reduceMotion: reduceMotion
        )
    }

    func makeUIView(context: Context) -> MTKView {
        let view = CappedScaleMTKView(frame: .zero, device: resources.device)
        view.colorPixelFormat = .bgra8Unorm
        view.framebufferOnly = true
        view.preferredFramesPerSecond = 30
        view.isOpaque = true
        view.layer.isOpaque = true
        view.backgroundColor = .clear
        view.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        view.autoResizeDrawable = true
        view.contentMode = .redraw
        view.applyCappedLiveScale()

        let shouldRun = isAnimating && !reduceMotion
        view.isPaused = !shouldRun
        view.enableSetNeedsDisplay = !shouldRun
        view.delegate = context.coordinator

        if !shouldRun {
            view.setNeedsDisplay()
        }
        return view
    }

    func updateUIView(_ uiView: MTKView, context: Context) {
        if let cappedView = uiView as? CappedScaleMTKView {
            cappedView.applyCappedLiveScale()
        } else {
            let rawScale: CGFloat
            if let windowScale = uiView.window?.screen.scale, windowScale > 0 {
                rawScale = windowScale
            } else if uiView.traitCollection.displayScale > 0 {
                rawScale = uiView.traitCollection.displayScale
            } else {
                rawScale = 2.0
            }
            let capped = max(1.0, min(rawScale, 1.5))
            if abs(uiView.contentScaleFactor - capped) > 0.01 {
                uiView.contentScaleFactor = capped
            }
        }
        context.coordinator.sync(
            to: uiView,
            ebbProgress: ebbProgress,
            style: style,
            wash: wash,
            phaseTime: phaseTime,
            isPlaying: isPlaying,
            isAnimating: isAnimating,
            compactDetail: compactDetail,
            audioEnergy: audioEnergy,
            audioEnergyProvider: audioEnergyProvider,
            reduceMotion: reduceMotion
        )
    }
}
#endif
