import SwiftUI

/// Mosto Works "沁透薄荷青瓷" (Translucent Mint-Celadon) & Weather-Coupled Ambient Backdrop:
/// Infuses a whisper-subtle porcelain kiln glaze sheen that shifts atmosphere smoothly across the 6 natural white noises.
public struct AmbientPaperBackdrop: View {
    public let palette: ChimmoPalette
    public var tint: Color?
    public var bandAccent: Color?
    public var weatherWash: AcousticWashKind?

    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public init(
        palette: ChimmoPalette,
        tint: Color? = nil,
        bandAccent: Color? = nil,
        weatherWash: AcousticWashKind? = nil
    ) {
        self.palette = palette
        self.tint = tint
        self.bandAccent = bandAccent
        self.weatherWash = weatherWash
    }

    public var body: some View {
        let highClarity = reduceTransparency || contrast == .increased
        let resolvedWeatherColor = weatherWash.map { palette.weatherAccent(for: $0) }
        let primaryAura = resolvedWeatherColor ?? bandAccent ?? tint ?? palette.celadonAccent

        ZStack {
            palette.paper.ignoresSafeArea()

            if StorybookSurfaceClarityPolicy.showsTranslucentTintWash(reduceTransparency: highClarity) {
                GeometryReader { geo in
                    let w = max(1, geo.size.width)
                    let h = max(1, geo.size.height)

                    ZStack {
                        // Top-left Mosto Works BG5 translucent Mint-Celadon porcelain sheen
                        RadialGradient(
                            colors: [
                                palette.mintMist.opacity(palette.isNight ? 0.22 : 0.42),
                                Color.clear
                            ],
                            center: .init(x: 0.16, y: 0.09),
                            startRadius: 8,
                            endRadius: max(w, h) * 0.56
                        )

                        // Weather-reactive upper-right micro-climate sky wash
                        RadialGradient(
                            colors: [
                                primaryAura.opacity(palette.isNight ? 0.20 : 0.13),
                                Color.clear
                            ],
                            center: .init(x: 0.84, y: 0.16),
                            startRadius: 10,
                            endRadius: max(w, h) * 0.58
                        )

                        // Central acoustic skylight stage aura
                        RadialGradient(
                            colors: [
                                primaryAura.opacity(palette.isNight ? 0.15 : 0.09),
                                Color.clear
                            ],
                            center: .init(x: 0.50, y: 0.36),
                            startRadius: 12,
                            endRadius: max(w, h) * 0.52
                        )
                    }
                    .ignoresSafeArea()
                    .animation(.easeInOut(duration: 0.42), value: weatherWash)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
