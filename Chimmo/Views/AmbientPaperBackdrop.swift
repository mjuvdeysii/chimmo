import SwiftUI

/// Museum-grade "棉宣青瓷" (Cotton-Vellum & Mint-Celadon) & Nocturnal Kiln Ambient Backdrop:
/// Blends a quiet perceptual 3x3 MeshGradient (warm creamy-ivory daylight top-left fading into
/// whisper-celadon edges by day; velvety indigo-obsidian kiln depth by night) with restrained
/// atmospheric light pools so the hero Metal prairie painting glows like an illuminated print.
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
                            // Upper-left warm cotton-ivory daylight glow (day) / quiet indigo-celadon kiln sheen (night)
                            RadialGradient(
                                colors: palette.isNight
                                    ? [
                                        Color(hex: 0x243F49).opacity(0.16),
                                        Color(hex: 0x162831).opacity(0.06),
                                        Color.clear
                                    ]
                                    : [
                                        Color(hex: 0xFFFDF6).opacity(0.44),
                                        Color(hex: 0xF8F6EC).opacity(0.14),
                                        Color.clear
                                    ],
                                center: .init(x: 0.14, y: 0.08),
                                startRadius: 8,
                                endRadius: span * 0.62
                            )

                            // Upper-right restrained weather-coupled atmosphere (soft, low saturation)
                            RadialGradient(
                                colors: [
                                    primaryAura.opacity(palette.isNight ? 0.11 : 0.06),
                                    primaryAura.opacity(palette.isNight ? 0.03 : 0.018),
                                    Color.clear
                                ],
                                center: .init(x: 0.86, y: 0.16),
                                startRadius: 12,
                                endRadius: span * 0.56
                            )

                            // Gallery wall halo behind the centerpiece Metal artwork
                            RadialGradient(
                                colors: palette.isNight
                                    ? [
                                        primaryAura.opacity(0.08),
                                        Color.clear
                                    ]
                                    : [
                                        Color(hex: 0xFFFDF8).opacity(0.28),
                                        primaryAura.opacity(0.03),
                                        Color.clear
                                    ],
                                center: .init(x: 0.50, y: 0.34),
                                startRadius: 16,
                                endRadius: span * 0.48
                            )

                            // Subtle lower celadon-paper grounding
                            RadialGradient(
                                colors: [
                                    palette.mintMist.opacity(palette.isNight ? 0.06 : 0.13),
                                    Color.clear
                                ],
                                center: .init(x: 0.50, y: 0.94),
                                startRadius: 16,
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
            case .rainBrown:      return SIMD2<Float>(0.46, 0.36)
            case .streamWater:    return SIMD2<Float>(0.53, 0.35)
            case .breezePink:     return SIMD2<Float>(0.54, 0.34)
            case .distantThunder: return SIMD2<Float>(0.47, 0.35)
            case .kilnOvertone:   return SIMD2<Float>(0.50, 0.36)
            case .mistWhite:      return SIMD2<Float>(0.49, 0.37)
            case .none:           return SIMD2<Float>(0.50, 0.35)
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
                    Color(hex: 0x0B151D), Color(hex: 0x0D1B25), Color(hex: 0x09131B),
                    Color(hex: 0x081016), Color(hex: 0x10222B), Color(hex: 0x09141C),
                    Color(hex: 0x050A0E), Color(hex: 0x081016), Color(hex: 0x060C11)
                ]
            case .streamWater:
                return [
                    Color(hex: 0x091619), Color(hex: 0x0C1E20), Color(hex: 0x081418),
                    Color(hex: 0x081114), Color(hex: 0x0F2626), Color(hex: 0x09171A),
                    Color(hex: 0x050B0D), Color(hex: 0x081114), Color(hex: 0x060D10)
                ]
            case .breezePink:
                return [
                    Color(hex: 0x0B161D), Color(hex: 0x0D1D23), Color(hex: 0x0A151E),
                    Color(hex: 0x081016), Color(hex: 0x112429), Color(hex: 0x0A161E),
                    Color(hex: 0x060B0F), Color(hex: 0x081116), Color(hex: 0x070D12)
                ]
            case .distantThunder:
                return [
                    Color(hex: 0x0E1220), Color(hex: 0x121628), Color(hex: 0x0C101C),
                    Color(hex: 0x090D16), Color(hex: 0x161B2E), Color(hex: 0x0C101B),
                    Color(hex: 0x06080E), Color(hex: 0x090C15), Color(hex: 0x060910)
                ]
            case .kilnOvertone:
                return [
                    Color(hex: 0x09151C), Color(hex: 0x0C1D25), Color(hex: 0x09151E),
                    Color(hex: 0x081016), Color(hex: 0x10252C), Color(hex: 0x09151D),
                    Color(hex: 0x050B0F), Color(hex: 0x081117), Color(hex: 0x060D12)
                ]
            case .mistWhite:
                return [
                    Color(hex: 0x0D191E), Color(hex: 0x112025), Color(hex: 0x0C171C),
                    Color(hex: 0x0A1318), Color(hex: 0x14262B), Color(hex: 0x0B161B),
                    Color(hex: 0x060C0F), Color(hex: 0x0A1317), Color(hex: 0x070E12)
                ]
            case .none:
                return [
                    Color(hex: 0x0A161C), Color(hex: 0x0E1D23), Color(hex: 0x09141A),
                    Color(hex: 0x081015), Color(hex: 0x112328), Color(hex: 0x0A151B),
                    Color(hex: 0x060B0E), Color(hex: 0x081015), Color(hex: 0x060C10)
                ]
            }
        } else {
            switch wash {
            case .rainBrown:
                return [
                    Color(hex: 0xF8F8F3), Color(hex: 0xEFF4F3), Color(hex: 0xE5EFF0),
                    Color(hex: 0xF2F6F3), Color(hex: 0xF7FAF8), Color(hex: 0xE7F0F0),
                    Color(hex: 0xE9F1EE), Color(hex: 0xEEF5F2), Color(hex: 0xE5EEF0)
                ]
            case .streamWater:
                return [
                    Color(hex: 0xFAF9F2), Color(hex: 0xEEF6F1), Color(hex: 0xE2F1EA),
                    Color(hex: 0xF3F8F3), Color(hex: 0xF8FCF9), Color(hex: 0xE6F2EC),
                    Color(hex: 0xE8F3EC), Color(hex: 0xEFF7F3), Color(hex: 0xE4F1EA)
                ]
            case .breezePink:
                return [
                    Color(hex: 0xFBF9F1), Color(hex: 0xF1F7F2), Color(hex: 0xE7F2EE),
                    Color(hex: 0xF5F9F4), Color(hex: 0xFAFDF9), Color(hex: 0xEBF4EF),
                    Color(hex: 0xEAF3ED), Color(hex: 0xF1F7F3), Color(hex: 0xE7F1EC)
                ]
            case .distantThunder:
                return [
                    Color(hex: 0xF6F6F4), Color(hex: 0xEEF0F4), Color(hex: 0xE6E9F0),
                    Color(hex: 0xF1F4F2), Color(hex: 0xF6F8F9), Color(hex: 0xEAEDF2),
                    Color(hex: 0xEAEFED), Color(hex: 0xEFF3F1), Color(hex: 0xE8ECF0)
                ]
            case .kilnOvertone:
                return [
                    Color(hex: 0xFAF9F3), Color(hex: 0xEEF5F3), Color(hex: 0xE3EFF0),
                    Color(hex: 0xF3F7F4), Color(hex: 0xF8FBF9), Color(hex: 0xE6F1F1),
                    Color(hex: 0xE8F2EE), Color(hex: 0xEFF6F3), Color(hex: 0xE4EEF0)
                ]
            case .mistWhite:
                return [
                    Color(hex: 0xFBFBF6), Color(hex: 0xF3F8F4), Color(hex: 0xECF4F0),
                    Color(hex: 0xF6FAF6), Color(hex: 0xFCFDFB), Color(hex: 0xEFF6F2),
                    Color(hex: 0xEEF5F1), Color(hex: 0xF3F8F5), Color(hex: 0xECF3EF)
                ]
            case .none:
                return [
                    Color(hex: 0xFBF9F2), Color(hex: 0xF1F7F2), Color(hex: 0xE7F2ED),
                    Color(hex: 0xF4F8F4), Color(hex: 0xFAFDF9), Color(hex: 0xEBF4EF),
                    Color(hex: 0xE9F3ED), Color(hex: 0xF0F7F3), Color(hex: 0xE7F1EC)
                ]
            }
        }
    }
}
