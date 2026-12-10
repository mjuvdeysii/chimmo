import SwiftUI

/// Mosto Works "沁透薄荷青瓷" (Translucent Mint-Celadon) & Nocturnal Kiln Canvas Backdrop:
/// Infuses a whisper-subtle top-left porcelain kiln glaze sheen + gentle circadian horizon halo.
public struct AmbientPaperBackdrop: View {
    public let palette: ChimmoPalette
    public var tint: Color?
    public var bandAccent: Color?

    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public init(palette: ChimmoPalette, tint: Color? = nil, bandAccent: Color? = nil) {
        self.palette = palette
        self.tint = tint
        self.bandAccent = bandAccent
    }

    public var body: some View {
        let highClarity = reduceTransparency || contrast == .increased
        ZStack {
            palette.paper.ignoresSafeArea()

            if StorybookSurfaceClarityPolicy.showsTranslucentTintWash(reduceTransparency: highClarity) {
                GeometryReader { geo in
                    let w = max(1, geo.size.width)
                    let h = max(1, geo.size.height)
                    let washColor = bandAccent ?? tint ?? palette.celadonAccent

                    ZStack {
                        // Top-left Mosto Works BG5 translucent Mint-Celadon porcelain sheen
                        RadialGradient(
                            colors: [
                                palette.mintMist.opacity(palette.isNight ? 0.22 : 0.42),
                                Color.clear
                            ],
                            center: .init(x: 0.18, y: 0.10),
                            startRadius: 8,
                            endRadius: max(w, h) * 0.56
                        )

                        // Central acoustic skylight aura
                        RadialGradient(
                            colors: [
                                washColor.opacity(palette.isNight ? 0.12 : 0.065),
                                Color.clear
                            ],
                            center: .init(x: 0.52, y: 0.32),
                            startRadius: 12,
                            endRadius: max(w, h) * 0.50
                        )
                    }
                    .ignoresSafeArea()
                }
            }
        }
        .accessibilityHidden(true)
    }
}
