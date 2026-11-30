import SwiftUI

/// Architectural porcelain & midnight obsidian canvas backdrop:
/// Pure neutral surface with a restrained circadian band halo — zero visual clutter.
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
                    let washColor = bandAccent ?? tint ?? (palette.isNight ? palette.nightLampGold : palette.celadonAccent)

                    RadialGradient(
                        colors: [
                            washColor.opacity(palette.isNight ? 0.13 : 0.06),
                            Color.clear
                        ],
                        center: .init(x: 0.5, y: 0.30),
                        startRadius: 10,
                        endRadius: max(w, h) * 0.52
                    )
                    .ignoresSafeArea()
                }
            }
        }
        .accessibilityHidden(true)
    }
}
