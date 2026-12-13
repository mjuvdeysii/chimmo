import SwiftUI

/// Mosto Works "沁透薄荷青瓷" (Translucent Mint-Celadon) & Weather-Coupled Ambient Backdrop:
/// Combines a smooth perceptual 3x3 porcelain-celadon MeshGradient (zero banding) with
/// whisper-soft radial atmospheric light pools that breathe subtly across all 6 natural soundscapes.
public struct AmbientPaperBackdrop: View {
    public let palette: ChimmoPalette
    public var tint: Color?
    public var bandAccent: Color?
    public var weatherWash: AcousticWashKind?

    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
                ZStack {
                    MeshGradient(
                        width: 3,
                        height: 3,
                        points: meshPoints(for: weatherWash),
                        colors: meshColors(for: weatherWash, isNight: palette.isNight),
                        background: palette.paper,
                        smoothsColors: true,
                        colorSpace: .perceptual
                    )
                    .ignoresSafeArea()

                    GeometryReader { geo in
                        let w = max(1, geo.size.width)
                        let h = max(1, geo.size.height)
                        let span = max(w, h)

                        ZStack {
                            // Upper-left Dehua porcelain specular glaze highlight
                            RadialGradient(
                                colors: [
                                    (palette.isNight ? palette.mintMist : Color.white)
                                        .opacity(palette.isNight ? 0.24 : 0.50),
                                    palette.mintMist.opacity(palette.isNight ? 0.08 : 0.16),
                                    Color.clear
                                ],
                                center: .init(x: 0.14, y: 0.08),
                                startRadius: 6,
                                endRadius: span * 0.56
                            )

                            // Upper-right weather-coupled micro-climate atmospheric light pool
                            RadialGradient(
                                colors: [
                                    primaryAura.opacity(palette.isNight ? 0.22 : 0.13),
                                    primaryAura.opacity(palette.isNight ? 0.06 : 0.04),
                                    Color.clear
                                ],
                                center: .init(x: 0.86, y: 0.15),
                                startRadius: 10,
                                endRadius: span * 0.58
                            )

                            // Central skylight aperture stage bloom
                            RadialGradient(
                                colors: [
                                    primaryAura.opacity(palette.isNight ? 0.15 : 0.085),
                                    Color.clear
                                ],
                                center: .init(x: 0.50, y: 0.36),
                                startRadius: 12,
                                endRadius: span * 0.50
                            )

                            // Soft lower-console kiln glaze reflection
                            RadialGradient(
                                colors: [
                                    palette.mintMist.opacity(palette.isNight ? 0.12 : 0.24),
                                    Color.clear
                                ],
                                center: .init(x: 0.50, y: 0.94),
                                startRadius: 14,
                                endRadius: span * 0.54
                            )
                        }
                        .ignoresSafeArea()
                    }
                }
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.55), value: weatherWash)
            }
        }
        .accessibilityHidden(true)
    }

    private func meshPoints(for wash: AcousticWashKind?) -> [SIMD2<Float>] {
        let center: SIMD2<Float> = {
            switch wash {
            case .rainBrown:      return SIMD2<Float>(0.46, 0.38)
            case .streamWater:    return SIMD2<Float>(0.53, 0.36)
            case .breezePink:     return SIMD2<Float>(0.54, 0.34)
            case .distantThunder: return SIMD2<Float>(0.47, 0.35)
            case .kilnOvertone:   return SIMD2<Float>(0.50, 0.37)
            case .mistWhite:      return SIMD2<Float>(0.49, 0.39)
            case .none:           return SIMD2<Float>(0.50, 0.36)
            }
        }()
        return [
            SIMD2<Float>(0.0, 0.0),  SIMD2<Float>(0.5, 0.0),  SIMD2<Float>(1.0, 0.0),
            SIMD2<Float>(0.0, 0.42), center,                  SIMD2<Float>(1.0, 0.44),
            SIMD2<Float>(0.0, 1.0),  SIMD2<Float>(0.5, 1.0),  SIMD2<Float>(1.0, 1.0)
        ]
    }

    private func meshColors(for wash: AcousticWashKind?, isNight: Bool) -> [Color] {
        if isNight {
            switch wash {
            case .rainBrown:
                return [
                    Color(hex: 0x0C1B22), Color(hex: 0x0E222B), Color(hex: 0x0B1921),
                    Color(hex: 0x091419), Color(hex: 0x132B34), Color(hex: 0x0B1920),
                    Color(hex: 0x070E11), Color(hex: 0x0A151A), Color(hex: 0x071014)
                ]
            case .streamWater:
                return [
                    Color(hex: 0x0A1D1B), Color(hex: 0x0D2522), Color(hex: 0x091A1C),
                    Color(hex: 0x091516), Color(hex: 0x12302B), Color(hex: 0x0B1C1E),
                    Color(hex: 0x070F10), Color(hex: 0x091617), Color(hex: 0x071112)
                ]
            case .breezePink:
                return [
                    Color(hex: 0x0C1C22), Color(hex: 0x0F2429), Color(hex: 0x0B1D26),
                    Color(hex: 0x0A1518), Color(hex: 0x142D30), Color(hex: 0x0C1B22),
                    Color(hex: 0x070F11), Color(hex: 0x0A1518), Color(hex: 0x081115)
                ]
            case .distantThunder:
                return [
                    Color(hex: 0x111524), Color(hex: 0x151A2C), Color(hex: 0x101322),
                    Color(hex: 0x0B1018), Color(hex: 0x1B1F34), Color(hex: 0x0F1320),
                    Color(hex: 0x070A10), Color(hex: 0x0B0F17), Color(hex: 0x080B12)
                ]
            case .kilnOvertone:
                return [
                    Color(hex: 0x0A1B20), Color(hex: 0x0D242B), Color(hex: 0x0A1C24),
                    Color(hex: 0x091418), Color(hex: 0x132E34), Color(hex: 0x0B1B21),
                    Color(hex: 0x070F12), Color(hex: 0x0A161A), Color(hex: 0x071014)
                ]
            case .mistWhite:
                return [
                    Color(hex: 0x102022), Color(hex: 0x14282A), Color(hex: 0x101F21),
                    Color(hex: 0x0C181A), Color(hex: 0x183032), Color(hex: 0x0F1D1F),
                    Color(hex: 0x081113), Color(hex: 0x0C181A), Color(hex: 0x091315)
                ]
            case .none:
                return [
                    Color(hex: 0x0C1C1E), Color(hex: 0x102426), Color(hex: 0x0B191C),
                    Color(hex: 0x0A1416), Color(hex: 0x142B2D), Color(hex: 0x0C191B),
                    Color(hex: 0x070E10), Color(hex: 0x0A1416), Color(hex: 0x081012)
                ]
            }
        } else {
            switch wash {
            case .rainBrown:
                return [
                    Color(hex: 0xF5FAF9), Color(hex: 0xECF4F5), Color(hex: 0xE2EEF1),
                    Color(hex: 0xEEF6F4), Color(hex: 0xF7FBFA), Color(hex: 0xE6F0F1),
                    Color(hex: 0xE8F2EF), Color(hex: 0xEDF5F3), Color(hex: 0xE4EEF0)
                ]
            case .streamWater:
                return [
                    Color(hex: 0xF6FCF9), Color(hex: 0xE8F7F2), Color(hex: 0xDFF3EC),
                    Color(hex: 0xEFF8F4), Color(hex: 0xF8FDFB), Color(hex: 0xE4F4EE),
                    Color(hex: 0xE6F4EE), Color(hex: 0xEEF8F4), Color(hex: 0xE3F2EC)
                ]
            case .breezePink:
                return [
                    Color(hex: 0xF8FCF9), Color(hex: 0xEDF7F3), Color(hex: 0xE6F3F2),
                    Color(hex: 0xF1F8F5), Color(hex: 0xFAFDFB), Color(hex: 0xEAF5F1),
                    Color(hex: 0xE8F3EE), Color(hex: 0xF0F7F4), Color(hex: 0xE6F2EE)
                ]
            case .distantThunder:
                return [
                    Color(hex: 0xF4F7F8), Color(hex: 0xECEFF5), Color(hex: 0xE4E8F2),
                    Color(hex: 0xEEF3F3), Color(hex: 0xF6F8FA), Color(hex: 0xE9ECF3),
                    Color(hex: 0xE9F0EE), Color(hex: 0xEEF3F2), Color(hex: 0xE7EBF1)
                ]
            case .kilnOvertone:
                return [
                    Color(hex: 0xF6FBF9), Color(hex: 0xEAF5F5), Color(hex: 0xE0F0F2),
                    Color(hex: 0xEFF7F5), Color(hex: 0xF8FCFB), Color(hex: 0xE5F2F2),
                    Color(hex: 0xE7F2EF), Color(hex: 0xEEF6F4), Color(hex: 0xE3EFF0)
                ]
            case .mistWhite:
                return [
                    Color(hex: 0xF9FCFA), Color(hex: 0xF1F8F5), Color(hex: 0xEBF4F1),
                    Color(hex: 0xF3F9F6), Color(hex: 0xFBFEFC), Color(hex: 0xEEF6F3),
                    Color(hex: 0xECF5F2), Color(hex: 0xF2F8F5), Color(hex: 0xEBF3F0)
                ]
            case .none:
                return [
                    Color(hex: 0xF7FCF9), Color(hex: 0xECF6F2), Color(hex: 0xE6F3EE),
                    Color(hex: 0xF0F7F4), Color(hex: 0xF9FDFB), Color(hex: 0xEAF4F0),
                    Color(hex: 0xE8F3EE), Color(hex: 0xEFF7F4), Color(hex: 0xE7F2EE)
                ]
            }
        }
    }
}
