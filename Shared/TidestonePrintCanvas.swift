import CoreGraphics
import Foundation
import SwiftUI

// MARK: - Continuous Meadow Skylight & Analytical Topography Math (Zero Pixel Grid)

/// Continuous normalized skylight & hillside geometry engine shared across SwiftUI Canvas, Widgets, Lock Screen, and 1200x1540 Meadow Keepsake PNG.
/// Benchmarked to Alto's Odyssey x Portal x Monument Valley 2 x Mosto Works BG5 "沁透薄荷青瓷" (Mint-Celadon) 2.5D craft.
public enum MeadowSkylightScene {
    public struct RGB: Sendable, Equatable {
        public var r: Double
        public var g: Double
        public var b: Double

        public init(hex: UInt32) {
            self.r = Double((hex >> 16) & 0xFF) / 255.0
            self.g = Double((hex >> 8) & 0xFF) / 255.0
            self.b = Double(hex & 0xFF) / 255.0
        }

        public init(r: Double, g: Double, b: Double) {
            self.r = max(0.0, min(1.0, r))
            self.g = max(0.0, min(1.0, g))
            self.b = max(0.0, min(1.0, b))
        }

        public static func lerp(_ a: RGB, _ b: RGB, t: Double) -> RGB {
            let k = max(0.0, min(1.0, t))
            return RGB(
                r: a.r + (b.r - a.r) * k,
                g: a.g + (b.g - a.g) * k,
                b: a.b + (b.b - a.b) * k
            )
        }

        public var luminance: Double {
            0.2126 * r + 0.7152 * g + 0.0722 * b
        }

        public func color(opacity: Double = 1.0) -> Color {
            Color(.sRGB, red: r, green: g, blue: b, opacity: opacity)
        }
    }

    public struct Atmosphere: Sendable, Equatable {
        public let skyZenith: RGB
        public let skyMid: RGB
        public let skyHorizon: RGB
        public let celestialCore: RGB
        public let celestialHalo: RGB
        public let cloudBody: RGB
        public let cloudRim: RGB
        public let farMountain: RGB
        public let valleyMist: RGB
        public let distantBay: RGB
        public let midHill: RGB
        public let midHillRim: RGB
        public let foreMeadow: RGB
        public let foreGrass: RGB
        public let starOpacity: Double
        public let isCrescentMoon: Bool
    }

    /// Computes normalized sun/moon trajectory `(u, v)` along a gentle parabolic arc across the meadow sky as `progress` advances `0.0 -> 1.0`.
    public static func celestialCenter(forProgress progress: Double, breathOffset: Double = 0.0) -> CGPoint {
        let p = progress.isFinite ? max(0.0, min(1.0, progress)) : 0.0
        let u = 0.17 + 0.66 * p
        let arcLift = sin(p * .pi) * 0.165
        let v = 0.355 - arcLift + breathOffset * 0.35
        return CGPoint(x: u, y: max(0.14, min(0.46, v)))
    }

    /// Smooth analytical ridge heights (`v` from top `0.0` to bottom `1.0`) for the 5-plane atmospheric prairie layers.
    public static func farMountainV(u: Double) -> Double {
        let x = max(0.0, min(1.0, u))
        return 0.505 - 0.068 * sin(x * .pi * 1.18 + 0.18) - 0.026 * cos(x * .pi * 2.6 - 0.5)
    }

    public static func foothillV(u: Double) -> Double {
        let x = u.isFinite ? max(0.0, min(1.0, u)) : 0.5
        return 0.48 * farMountainV(u: x) + 0.52 * midHillV(u: x) + 0.012 * sin(x * .pi * 2.6 + 0.7)
    }

    public static func midHillV(u: Double) -> Double {
        let x = max(0.0, min(1.0, u))
        return 0.648 - 0.070 * sin(x * .pi * 0.92 - 0.25) + 0.022 * sin(x * .pi * 2.1 + 0.4)
    }

    public static func foreMeadowV(u: Double) -> Double {
        let x = max(0.0, min(1.0, u))
        return 0.775 + 0.052 * cos(x * .pi * 1.08 + 0.35) - 0.036 * exp(-pow((x - 0.71) / 0.22, 2.0))
    }

    /// Continuous atmospheric color temperature + 6-weather micro-climate transformation infused with Mosto Works "沁透薄荷青瓷" (Mint-Celadon).
    public static func atmosphere(
        forProgress progress: Double,
        style: TidestonePaletteStyle,
        wash: TidestoneWashDescriptor? = nil
    ) -> Atmosphere {
        let base = baseAtmosphere(forProgress: progress, style: style)
        guard let wash, style != .oledAmber else {
            return base
        }
        return applyWeatherMicroClimate(to: base, wash: wash, isNight: style == .nightBasalt)
    }

    private static func baseAtmosphere(forProgress progress: Double, style: TidestonePaletteStyle) -> Atmosphere {
        let p = progress.isFinite ? max(0.0, min(1.0, progress)) : 0.0
        let s = p * p * (3.0 - 2.0 * p)

        switch style {
        case .oledAmber:
            return Atmosphere(
                skyZenith: RGB(hex: 0x000000),
                skyMid: RGB(hex: 0x050301),
                skyHorizon: RGB(hex: 0x160E05),
                celestialCore: RGB(hex: 0xF5CE84),
                celestialHalo: RGB(hex: 0xC88A3B),
                cloudBody: RGB(hex: 0x1A1208),
                cloudRim: RGB(hex: 0x7A5323),
                farMountain: RGB(hex: 0x130D06),
                valleyMist: RGB(hex: 0x261A0C),
                distantBay: RGB(hex: 0x1F1509),
                midHill: RGB(hex: 0x1D140A),
                midHillRim: RGB(hex: 0xA87638),
                foreMeadow: RGB(hex: 0x100B05),
                foreGrass: RGB(hex: 0x704E24),
                starOpacity: 0.68,
                isCrescentMoon: true
            )

        case .nightBasalt:
            let earlyZenith = RGB(hex: 0x081517)
            let lateZenith = RGB(hex: 0x060F13)
            let earlyMid = RGB(hex: 0x10272A)
            let lateMid = RGB(hex: 0x12222C)
            let earlyHoriz = RGB(hex: 0x1C3D3E)
            let lateHoriz = RGB(hex: 0x243844)

            return Atmosphere(
                skyZenith: .lerp(earlyZenith, lateZenith, t: s),
                skyMid: .lerp(earlyMid, lateMid, t: s),
                skyHorizon: .lerp(earlyHoriz, lateHoriz, t: s),
                celestialCore: .lerp(RGB(hex: 0xF5FAF7), RGB(hex: 0xF6DEA8), t: s),
                celestialHalo: .lerp(RGB(hex: 0x7AD4C2), RGB(hex: 0xD9AE6E), t: s),
                cloudBody: .lerp(RGB(hex: 0x152D31), RGB(hex: 0x192734), t: s),
                cloudRim: .lerp(RGB(hex: 0x6EB4AA), RGB(hex: 0x8694A6), t: s),
                farMountain: .lerp(RGB(hex: 0x163133), RGB(hex: 0x162532), t: s),
                valleyMist: .lerp(RGB(hex: 0x244B4B), RGB(hex: 0x283C4A), t: s),
                distantBay: .lerp(RGB(hex: 0x1A3D3F), RGB(hex: 0x1B313F), t: s),
                midHill: .lerp(RGB(hex: 0x11292B), RGB(hex: 0x11202A), t: s),
                midHillRim: .lerp(RGB(hex: 0x76C7B7), RGB(hex: 0x90A3B4), t: s),
                foreMeadow: .lerp(RGB(hex: 0x0B1E20), RGB(hex: 0x0B161E), t: s),
                foreGrass: .lerp(RGB(hex: 0x24524E), RGB(hex: 0x254048), t: s),
                starOpacity: 0.54 + 0.34 * s,
                isCrescentMoon: true
            )

        case .dayPaper:
            let morning = Atmosphere(
                skyZenith: RGB(hex: 0xA8D8CD),
                skyMid: RGB(hex: 0xD5EFE7),
                skyHorizon: RGB(hex: 0xF8F3E3),
                celestialCore: RGB(hex: 0xFFFDF8),
                celestialHalo: RGB(hex: 0xF6DA98),
                cloudBody: RGB(hex: 0xEFF8F4),
                cloudRim: RGB(hex: 0xFFFFFF),
                farMountain: RGB(hex: 0x7CB0A6),
                valleyMist: RGB(hex: 0xEBF7F2),
                distantBay: RGB(hex: 0x6BA49D),
                midHill: RGB(hex: 0x4E8E7F),
                midHillRim: RGB(hex: 0xDFF5EC),
                foreMeadow: RGB(hex: 0x2D6D60),
                foreGrass: RGB(hex: 0x19493F),
                starOpacity: 0.0,
                isCrescentMoon: false
            )
            let midday = Atmosphere(
                skyZenith: RGB(hex: 0x9ACDC5),
                skyMid: RGB(hex: 0xCEEAE1),
                skyHorizon: RGB(hex: 0xF7E7CA),
                celestialCore: RGB(hex: 0xFFFBE9),
                celestialHalo: RGB(hex: 0xF4C57A),
                cloudBody: RGB(hex: 0xF5F8F3),
                cloudRim: RGB(hex: 0xFFFDF8),
                farMountain: RGB(hex: 0x70A19E),
                valleyMist: RGB(hex: 0xF1ECDC),
                distantBay: RGB(hex: 0x629894),
                midHill: RGB(hex: 0x458476),
                midHillRim: RGB(hex: 0xEDE3C6),
                foreMeadow: RGB(hex: 0x266357),
                foreGrass: RGB(hex: 0x164239),
                starOpacity: 0.0,
                isCrescentMoon: false
            )
            let dusk = Atmosphere(
                skyZenith: RGB(hex: 0x597387),
                skyMid: RGB(hex: 0xBD9589),
                skyHorizon: RGB(hex: 0xF2BD86),
                celestialCore: RGB(hex: 0xFFEBC4),
                celestialHalo: RGB(hex: 0xEC9A64),
                cloudBody: RGB(hex: 0xE9C6AF),
                cloudRim: RGB(hex: 0xFCE2C2),
                farMountain: RGB(hex: 0x546B7A),
                valleyMist: RGB(hex: 0xE7BE9C),
                distantBay: RGB(hex: 0x5E7884),
                midHill: RGB(hex: 0x3D635E),
                midHillRim: RGB(hex: 0xEAB785),
                foreMeadow: RGB(hex: 0x224642),
                foreGrass: RGB(hex: 0x152F2D),
                starOpacity: 0.58,
                isCrescentMoon: false
            )

            if s <= 0.5 {
                let t = s * 2.0
                return blendAtmosphere(morning, midday, t: t, starOpacity: 0.0, crescent: false)
            } else {
                let t = (s - 0.5) * 2.0
                let stars = max(0.0, (p - 0.70) / 0.30) * dusk.starOpacity
                return blendAtmosphere(midday, dusk, t: t, starOpacity: stars, crescent: false)
            }
        }
    }

    /// Applies distinct, emotionally evocative micro-climate color grading for each of the 6 natural soundscapes while preserving time-of-day arc and cloud rim luminance invariants.
    private static func applyWeatherMicroClimate(
        to base: Atmosphere,
        wash: TidestoneWashDescriptor,
        isNight: Bool
    ) -> Atmosphere {
        let target: Atmosphere
        let weight: Double

        switch wash {
        case .rainBrown:
            // 细雨 · 雨幕润坡: Misty slate-blue rain sky & wet deep-emerald moss slopes
            weight = isNight ? 0.62 : 0.58
            target = isNight
                ? Atmosphere(
                    skyZenith: RGB(hex: 0x122634),
                    skyMid: RGB(hex: 0x1C3849),
                    skyHorizon: RGB(hex: 0x2B4E5E),
                    celestialCore: RGB(hex: 0xE4F0F4),
                    celestialHalo: RGB(hex: 0x7BA9BA),
                    cloudBody: RGB(hex: 0x1A313D),
                    cloudRim: RGB(hex: 0x8AB2C2),
                    farMountain: RGB(hex: 0x18303B),
                    valleyMist: RGB(hex: 0x2D505C),
                    distantBay: RGB(hex: 0x1E3D48),
                    midHill: RGB(hex: 0x122E32),
                    midHillRim: RGB(hex: 0x7FB6BA),
                    foreMeadow: RGB(hex: 0x0A2123),
                    foreGrass: RGB(hex: 0x1D4849),
                    starOpacity: base.starOpacity,
                    isCrescentMoon: base.isCrescentMoon
                )
                : Atmosphere(
                    skyZenith: RGB(hex: 0x729BA2),
                    skyMid: RGB(hex: 0xAECACD),
                    skyHorizon: RGB(hex: 0xD8E7E4),
                    celestialCore: RGB(hex: 0xF7FBFA),
                    celestialHalo: RGB(hex: 0xB8D4D8),
                    cloudBody: RGB(hex: 0xC9DDDD),
                    cloudRim: RGB(hex: 0xF3F9F8),
                    farMountain: RGB(hex: 0x5B858B),
                    valleyMist: RGB(hex: 0xD5E6E4),
                    distantBay: RGB(hex: 0x547F86),
                    midHill: RGB(hex: 0x36726A),
                    midHillRim: RGB(hex: 0xC4E3DD),
                    foreMeadow: RGB(hex: 0x1E564E),
                    foreGrass: RGB(hex: 0x113B35),
                    starOpacity: base.starOpacity,
                    isCrescentMoon: base.isCrescentMoon
                )

        case .streamWater:
            // 溪流 · 清涧绕坡: Dew-fresh spring emerald-aqua sky & sunlit jade valley
            weight = isNight ? 0.62 : 0.56
            target = isNight
                ? Atmosphere(
                    skyZenith: RGB(hex: 0x042A21),
                    skyMid: RGB(hex: 0x0C4238),
                    skyHorizon: RGB(hex: 0x1A5C51),
                    celestialCore: RGB(hex: 0xEEFCF9),
                    celestialHalo: RGB(hex: 0x67D8CA),
                    cloudBody: RGB(hex: 0x14383B),
                    cloudRim: RGB(hex: 0x78D2C6),
                    farMountain: RGB(hex: 0x143A3C),
                    valleyMist: RGB(hex: 0x265C5E),
                    distantBay: RGB(hex: 0x1C4D52),
                    midHill: RGB(hex: 0x113534),
                    midHillRim: RGB(hex: 0x80DFCE),
                    foreMeadow: RGB(hex: 0x0A2524),
                    foreGrass: RGB(hex: 0x1F5B54),
                    starOpacity: base.starOpacity,
                    isCrescentMoon: base.isCrescentMoon
                )
                : Atmosphere(
                    skyZenith: RGB(hex: 0x80D2C8),
                    skyMid: RGB(hex: 0xC2EFE7),
                    skyHorizon: RGB(hex: 0xECFAF2),
                    celestialCore: RGB(hex: 0xFFFEF7),
                    celestialHalo: RGB(hex: 0xBCECE2),
                    cloudBody: RGB(hex: 0xE7F9F5),
                    cloudRim: RGB(hex: 0xFFFFFF),
                    farMountain: RGB(hex: 0x63AC9F),
                    valleyMist: RGB(hex: 0xE2F7F1),
                    distantBay: RGB(hex: 0x52A8A4),
                    midHill: RGB(hex: 0x3D8F7B),
                    midHillRim: RGB(hex: 0xD6F8EC),
                    foreMeadow: RGB(hex: 0x226E5B),
                    foreGrass: RGB(hex: 0x134B3D),
                    starOpacity: base.starOpacity,
                    isCrescentMoon: base.isCrescentMoon
                )

        case .breezePink:
            // 山风 · 长风拂苇: High-clarity highland azure-cobalt sky & wind-swept reed hills
            weight = isNight ? 0.62 : 0.54
            target = isNight
                ? Atmosphere(
                    skyZenith: RGB(hex: 0x071C3C),
                    skyMid: RGB(hex: 0x113256),
                    skyHorizon: RGB(hex: 0x1F4D6C),
                    celestialCore: RGB(hex: 0xF6FBF9),
                    celestialHalo: RGB(hex: 0x87D5DE),
                    cloudBody: RGB(hex: 0x173342),
                    cloudRim: RGB(hex: 0x8CCBD6),
                    farMountain: RGB(hex: 0x183745),
                    valleyMist: RGB(hex: 0x295260),
                    distantBay: RGB(hex: 0x1D4350),
                    midHill: RGB(hex: 0x143236),
                    midHillRim: RGB(hex: 0x92DACB),
                    foreMeadow: RGB(hex: 0x0D2426),
                    foreGrass: RGB(hex: 0x285B56),
                    starOpacity: base.starOpacity,
                    isCrescentMoon: base.isCrescentMoon
                )
                : Atmosphere(
                    skyZenith: RGB(hex: 0x7BC3D1),
                    skyMid: RGB(hex: 0xC2EAEF),
                    skyHorizon: RGB(hex: 0xF7F5E2),
                    celestialCore: RGB(hex: 0xFFFDF5),
                    celestialHalo: RGB(hex: 0xF7DF9C),
                    cloudBody: RGB(hex: 0xEEF9FA),
                    cloudRim: RGB(hex: 0xFFFFFF),
                    farMountain: RGB(hex: 0x6BA6B0),
                    valleyMist: RGB(hex: 0xEAF6F2),
                    distantBay: RGB(hex: 0x62A0AA),
                    midHill: RGB(hex: 0x4E947D),
                    midHillRim: RGB(hex: 0xE8F7DC),
                    foreMeadow: RGB(hex: 0x2F745F),
                    foreGrass: RGB(hex: 0x1C5040),
                    starOpacity: base.starOpacity,
                    isCrescentMoon: base.isCrescentMoon
                )

        case .distantThunder:
            // 远雷 · 云低雷远: Deep twilight storm-plum sky with warm amber horizon glow beneath heavy clouds
            weight = isNight ? 0.68 : 0.64
            target = isNight
                ? Atmosphere(
                    skyZenith: RGB(hex: 0x20112D),
                    skyMid: RGB(hex: 0x2D1F40),
                    skyHorizon: RGB(hex: 0x463554),
                    celestialCore: RGB(hex: 0xF5D9A6),
                    celestialHalo: RGB(hex: 0xC89258),
                    cloudBody: RGB(hex: 0x1B2238),
                    cloudRim: RGB(hex: 0x9A8FA8),
                    farMountain: RGB(hex: 0x171E30),
                    valleyMist: RGB(hex: 0x35334A),
                    distantBay: RGB(hex: 0x21273C),
                    midHill: RGB(hex: 0x14212C),
                    midHillRim: RGB(hex: 0x9C8F96),
                    foreMeadow: RGB(hex: 0x0C161F),
                    foreGrass: RGB(hex: 0x243844),
                    starOpacity: base.starOpacity,
                    isCrescentMoon: base.isCrescentMoon
                )
                : Atmosphere(
                    skyZenith: RGB(hex: 0x52627E),
                    skyMid: RGB(hex: 0x8590A6),
                    skyHorizon: RGB(hex: 0xDFBE96),
                    celestialCore: RGB(hex: 0xFFF0D2),
                    celestialHalo: RGB(hex: 0xE5A86B),
                    cloudBody: RGB(hex: 0x969FB2),
                    cloudRim: RGB(hex: 0xF3DEC4),
                    farMountain: RGB(hex: 0x4D5E74),
                    valleyMist: RGB(hex: 0xD2C3B8),
                    distantBay: RGB(hex: 0x52647A),
                    midHill: RGB(hex: 0x35585C),
                    midHillRim: RGB(hex: 0xDFC7A7),
                    foreMeadow: RGB(hex: 0x1F4244),
                    foreGrass: RGB(hex: 0x132C2E),
                    starOpacity: base.starOpacity,
                    isCrescentMoon: base.isCrescentMoon
                )

        case .kilnOvertone:
            // 海浪 · 潮声漫湾: Coastal sea-breeze turquoise sky & warm sand-lit headland above a wide ocean bay
            weight = isNight ? 0.56 : 0.50
            target = isNight
                ? Atmosphere(
                    skyZenith: RGB(hex: 0x041218),
                    skyMid: RGB(hex: 0x0C2935),
                    skyHorizon: RGB(hex: 0x1A4450),
                    celestialCore: RGB(hex: 0xF7FAF4),
                    celestialHalo: RGB(hex: 0x78CFC8),
                    cloudBody: RGB(hex: 0x15313C),
                    cloudRim: RGB(hex: 0x7EC5C4),
                    farMountain: RGB(hex: 0x16353E),
                    valleyMist: RGB(hex: 0x26515A),
                    distantBay: RGB(hex: 0x184854),
                    midHill: RGB(hex: 0x112D31),
                    midHillRim: RGB(hex: 0x80CEBE),
                    foreMeadow: RGB(hex: 0x0B2023),
                    foreGrass: RGB(hex: 0x22514E),
                    starOpacity: base.starOpacity,
                    isCrescentMoon: base.isCrescentMoon
                )
                : Atmosphere(
                    skyZenith: RGB(hex: 0x82C2CA),
                    skyMid: RGB(hex: 0xC4E8E7),
                    skyHorizon: RGB(hex: 0xF8ECDA),
                    celestialCore: RGB(hex: 0xFFFDF6),
                    celestialHalo: RGB(hex: 0xF5D18E),
                    cloudBody: RGB(hex: 0xECF7F6),
                    cloudRim: RGB(hex: 0xFFFFFF),
                    farMountain: RGB(hex: 0x6AA4AB),
                    valleyMist: RGB(hex: 0xE6F4F1),
                    distantBay: RGB(hex: 0x4E96A0),
                    midHill: RGB(hex: 0x46887B),
                    midHillRim: RGB(hex: 0xE6F4E7),
                    foreMeadow: RGB(hex: 0x29695E),
                    foreGrass: RGB(hex: 0x17463E),
                    starOpacity: base.starOpacity,
                    isCrescentMoon: base.isCrescentMoon
                )

        case .mistWhite:
            // 白噪 · 云雾漫坡: Enveloping milk-porcelain fog sky & hushed soft-contrast celadon ridges
            weight = isNight ? 0.66 : 0.62
            target = isNight
                ? Atmosphere(
                    skyZenith: RGB(hex: 0x223638),
                    skyMid: RGB(hex: 0x304B4D),
                    skyHorizon: RGB(hex: 0x426264),
                    celestialCore: RGB(hex: 0xF3F8F6),
                    celestialHalo: RGB(hex: 0x9BC7BF),
                    cloudBody: RGB(hex: 0x223B3E),
                    cloudRim: RGB(hex: 0x9CC2BC),
                    farMountain: RGB(hex: 0x213A3C),
                    valleyMist: RGB(hex: 0x395B5D),
                    distantBay: RGB(hex: 0x284749),
                    midHill: RGB(hex: 0x193133),
                    midHillRim: RGB(hex: 0x9AC6BE),
                    foreMeadow: RGB(hex: 0x112426),
                    foreGrass: RGB(hex: 0x2B4F4D),
                    starOpacity: base.starOpacity,
                    isCrescentMoon: base.isCrescentMoon
                )
                : Atmosphere(
                    skyZenith: RGB(hex: 0xBFDCD6),
                    skyMid: RGB(hex: 0xE1F0EC),
                    skyHorizon: RGB(hex: 0xF7FAF7),
                    celestialCore: RGB(hex: 0xFFFFFF),
                    celestialHalo: RGB(hex: 0xE6EFEA),
                    cloudBody: RGB(hex: 0xEDF5F2),
                    cloudRim: RGB(hex: 0xFFFFFF),
                    farMountain: RGB(hex: 0x94B8B1),
                    valleyMist: RGB(hex: 0xF2F8F5),
                    distantBay: RGB(hex: 0x89B1AC),
                    midHill: RGB(hex: 0x699B90),
                    midHillRim: RGB(hex: 0xEFF8F4),
                    foreMeadow: RGB(hex: 0x41776C),
                    foreGrass: RGB(hex: 0x2A5950),
                    starOpacity: base.starOpacity,
                    isCrescentMoon: base.isCrescentMoon
                )
        }

        var blended = blendAtmosphere(base, target, t: weight, starOpacity: base.starOpacity, crescent: base.isCrescentMoon)
        if blended.cloudRim.luminance < blended.cloudBody.luminance {
            blended = Atmosphere(
                skyZenith: blended.skyZenith,
                skyMid: blended.skyMid,
                skyHorizon: blended.skyHorizon,
                celestialCore: blended.celestialCore,
                celestialHalo: blended.celestialHalo,
                cloudBody: blended.cloudBody,
                cloudRim: .lerp(blended.cloudBody, RGB(hex: 0xFFFFFF), t: 0.35),
                farMountain: blended.farMountain,
                valleyMist: blended.valleyMist,
                distantBay: blended.distantBay,
                midHill: blended.midHill,
                midHillRim: blended.midHillRim,
                foreMeadow: blended.foreMeadow,
                foreGrass: blended.foreGrass,
                starOpacity: blended.starOpacity,
                isCrescentMoon: blended.isCrescentMoon
            )
        }
        return blended
    }

    private static func blendAtmosphere(_ a: Atmosphere, _ b: Atmosphere, t: Double, starOpacity: Double, crescent: Bool) -> Atmosphere {
        Atmosphere(
            skyZenith: .lerp(a.skyZenith, b.skyZenith, t: t),
            skyMid: .lerp(a.skyMid, b.skyMid, t: t),
            skyHorizon: .lerp(a.skyHorizon, b.skyHorizon, t: t),
            celestialCore: .lerp(a.celestialCore, b.celestialCore, t: t),
            celestialHalo: .lerp(a.celestialHalo, b.celestialHalo, t: t),
            cloudBody: .lerp(a.cloudBody, b.cloudBody, t: t),
            cloudRim: .lerp(a.cloudRim, b.cloudRim, t: t),
            farMountain: .lerp(a.farMountain, b.farMountain, t: t),
            valleyMist: .lerp(a.valleyMist, b.valleyMist, t: t),
            distantBay: .lerp(a.distantBay, b.distantBay, t: t),
            midHill: .lerp(a.midHill, b.midHill, t: t),
            midHillRim: .lerp(a.midHillRim, b.midHillRim, t: t),
            foreMeadow: .lerp(a.foreMeadow, b.foreMeadow, t: t),
            foreGrass: .lerp(a.foreGrass, b.foreGrass, t: t),
            starOpacity: starOpacity,
            isCrescentMoon: crescent
        )
    }

    public static let deterministicStars: [(u: CGFloat, v: CGFloat, size: CGFloat, phase: Double)] = [
        (0.11, 0.11, 1.5, 0.2), (0.23, 0.08, 1.2, 1.4), (0.34, 0.15, 1.7, 2.3),
        (0.46, 0.09, 1.1, 0.8), (0.58, 0.13, 1.6, 3.1), (0.69, 0.07, 1.3, 1.9),
        (0.82, 0.11, 1.8, 2.7), (0.90, 0.17, 1.2, 0.5), (0.16, 0.22, 1.1, 2.9),
        (0.41, 0.21, 1.3, 1.1), (0.64, 0.20, 1.1, 3.6), (0.87, 0.25, 1.4, 2.1),
        (0.28, 0.27, 1.0, 0.6), (0.75, 0.16, 1.2, 1.7)
    ]

    public static let deterministicFireflies: [(u: CGFloat, liftV: CGFloat, phase: Double, speed: Double)] = [
        (0.12, 0.055, 0.4, 0.85), (0.21, 0.090, 1.7, 0.72), (0.31, 0.048, 2.9, 0.95),
        (0.43, 0.082, 0.9, 0.68), (0.52, 0.062, 3.8, 0.80), (0.61, 0.110, 2.1, 0.75),
        (0.84, 0.095, 4.4, 0.88), (0.90, 0.058, 1.2, 0.70), (0.37, 0.120, 5.1, 0.62)
    ]

    public static func blinkFactor(at phaseTime: Double, period: Double = 4.6, phaseOffset: Double = 0.0) -> Double {
        guard phaseTime.isFinite, period.isFinite, period > 0.4, phaseOffset.isFinite else { return 1.0 }
        let raw = (phaseTime + phaseOffset).truncatingRemainder(dividingBy: period)
        let cycle = raw < 0 ? (raw + period) : raw
        let blinkDuration = 0.22
        let blinkStart = period - blinkDuration
        guard cycle >= blinkStart else { return 1.0 }
        let norm = max(0.0, min(1.0, (cycle - blinkStart) / blinkDuration))
        return max(0.0, min(1.0, 0.5 + 0.5 * cos(norm * 2.0 * .pi)))
    }

    public static func fireflyIntensity(forProgress progress: Double, style: TidestonePaletteStyle) -> Double {
        let p = progress.isFinite ? max(0.0, min(1.0, progress)) : 0.0
        switch style {
        case .dayPaper:
            guard p > 0.62 else { return 0.0 }
            let t = max(0.0, min(1.0, (p - 0.62) / 0.38))
            return t * t * (3.0 - 2.0 * t) * 0.82
        case .nightBasalt:
            return 0.72 + 0.20 * p
        case .oledAmber:
            return 0.48
        }
    }

    /// Travelling prairie gust wave (`0.08...1.0`) modelling "风吹草低见牛羊".
    public static func windDepression(
        u: Double,
        phaseTime: Double,
        isPlaying: Bool,
        wash: TidestoneWashDescriptor = .breezePink
    ) -> Double {
        let cu = u.isFinite ? max(0.0, min(1.0, u)) : 0.5
        guard isPlaying, phaseTime.isFinite else {
            let staticLean = (wash == .breezePink) ? 0.54 : 0.34
            return staticLean + 0.14 * sin(cu * 3.8 + 0.6)
        }
        let gustSpeed: Double = (wash == .breezePink) ? 1.65 : ((wash == .distantThunder) ? 1.25 : 0.95)
        let ampBoost: Double = (wash == .breezePink) ? 1.0 : ((wash == .distantThunder) ? 0.88 : 0.74)
        let primaryWave = 0.5 + 0.5 * sin(cu * 4.4 - phaseTime * gustSpeed)
        let secondaryWave = 0.5 + 0.5 * sin(cu * 7.6 - phaseTime * (gustSpeed * 1.32) + 1.1)
        let raw = (primaryWave * 0.68 + secondaryWave * 0.32) * ampBoost + (1.0 - ampBoost) * 0.32
        return max(0.08, min(1.0, raw))
    }

    public struct PrairieBladeSpec: Sendable {
        public let u: Double
        public let depthOffsetV: Double
        public let heightNorm: Double
        public let naturalLean: Double
        public let isForeground: Bool
        public let hasReedPlume: Bool
        public let phaseOffset: Double
    }

    public static let deterministicPrairieBlades: [PrairieBladeSpec] = {
        var list: [PrairieBladeSpec] = []
        list.reserveCapacity(76)
        var seed: UInt64 = 0x9E3779B97F4A7C15
        for idx in 0..<76 {
            seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
            let jitter = (Double(seed & 0xFFFF) / 65535.0 - 0.5) * 0.014
            let u = max(0.02, min(0.98, 0.025 + Double(idx) / 75.0 * 0.95 + jitter))
            seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
            let isFore = (idx % 3 != 0)
            let inDuoWindow = (u > 0.585 && u < 0.825)
            let depthV = isFore
                ? (inDuoWindow ? (0.048 + Double(seed & 0xFF) / 255.0 * 0.058) : (0.014 + Double(seed & 0xFF) / 255.0 * 0.085))
                : (-0.010 + Double(seed & 0xFF) / 255.0 * 0.018)
            let baseH = inDuoWindow && isFore ? 0.068 : 0.082
            let hNorm = baseH + Double((seed >> 8) & 0xFF) / 255.0 * (inDuoWindow ? 0.036 : 0.056)
            let lean = 0.16 + Double((seed >> 16) & 0xFF) / 255.0 * 0.28
            let plume = (idx % 4 == 1)
            let phase = Double((seed >> 24) & 0xFF) / 255.0 * Double.pi * 2.0
            list.append(
                PrairieBladeSpec(
                    u: u,
                    depthOffsetV: depthV,
                    heightNorm: hNorm,
                    naturalLean: lean,
                    isForeground: isFore,
                    hasReedPlume: plume,
                    phaseOffset: phase
                )
            )
        }
        return list
    }()

    public static let deterministicDriftSeeds: [(u: Double, v: Double, size: CGFloat, speed: Double, phase: Double)] = [
        (0.14, 0.56, 1.8, 0.042, 0.3), (0.26, 0.63, 1.5, 0.035, 1.4), (0.35, 0.52, 2.0, 0.048, 2.6),
        (0.47, 0.67, 1.6, 0.038, 0.9), (0.55, 0.58, 1.9, 0.045, 3.5), (0.63, 0.49, 1.5, 0.032, 2.1),
        (0.72, 0.61, 2.1, 0.050, 4.2), (0.81, 0.54, 1.7, 0.040, 1.8), (0.89, 0.66, 1.5, 0.036, 5.0),
        (0.20, 0.72, 1.6, 0.044, 3.1), (0.42, 0.74, 1.8, 0.039, 4.7), (0.77, 0.71, 1.7, 0.046, 0.7)
    ]

    /// Distant wind-gliding calligraphic sky birds (Alto's Odyssey scale & serenity cue).
    public static let deterministicSkyBirds: [(u: Double, v: Double, span: CGFloat, phase: Double)] = [
        (0.285, 0.358, 0.018, 0.0),
        (0.324, 0.340, 0.014, 1.3),
        (0.354, 0.366, 0.011, 2.5)
    ]

    /// Close-foreground depth-of-field framing reeds anchored at lower corners (3D parallax framing).
    public static let deterministicForeFramingReeds: [(u: Double, heightNorm: Double, lean: Double, phase: Double)] = [
        (0.038, 0.165, 0.28, 0.4),
        (0.082, 0.138, 0.34, 1.7),
        (0.128, 0.112, 0.25, 2.9),
        (0.884, 0.118, 0.24, 0.9),
        (0.926, 0.148, 0.30, 2.1),
        (0.964, 0.172, 0.22, 3.4)
    ]

    /// Deterministic wet-meadow raindrop ripple spots for `.rainBrown` & `.distantThunder`.
    public static let deterministicRainRipples: [(u: Double, v: Double, scale: CGFloat, phase: Double)] = [
        (0.14, 0.83, 1.0, 0.1), (0.24, 0.89, 0.82, 1.4), (0.33, 0.81, 0.92, 2.2),
        (0.45, 0.87, 1.08, 0.8), (0.54, 0.92, 0.86, 3.1), (0.61, 0.84, 0.78, 1.9),
        (0.83, 0.86, 0.96, 2.7), (0.90, 0.91, 0.84, 0.5), (0.39, 0.94, 0.90, 3.8),
        (0.71, 0.93, 1.04, 1.2)
    ]
}

// MARK: - Analytical Skylight Compatibility Bridge (Fast O(1), Zero Pixel Grid)

public enum IntertidalTerrainField {
    public static func waterElevation(forEbbProgress progress: Double, breathWave: Double = 0.0) -> Double {
        let p = progress.isFinite ? max(0.0, min(1.0, progress)) : 0.0
        let base = 0.74 - p * 0.54
        let breath = breathWave.isFinite ? max(-0.014, min(0.014, breathWave)) : 0.0
        return max(0.16, min(0.80, base + breath))
    }

    @inline(__always)
    public static func sampleFast(u: Double, v: Double) -> (elevation: Double, slope: Double) {
        IntertidalTopographyLUT.shared.sample(u: u, v: v)
    }

    public static func elevation(u: Double, v: Double) -> Double {
        let cu = max(0.0, min(1.0, u))
        let cv = max(0.0, min(1.0, v))
        let s1 = exp(-pow((cu - 0.27) / 0.088, 2.0) - pow((cv - 0.35) / 0.056, 2.0)) * 0.92
        let s2 = exp(-pow((cu - 0.50) / 0.125, 2.0) - pow((cv - 0.55) / 0.064, 2.0)) * 0.62
        let s3 = exp(-pow((cu - 0.69) / 0.095, 2.0) - pow((cv - 0.73) / 0.054, 2.0)) * 0.39
        let hill = max(0.0, (cv - MeadowSkylightScene.foreMeadowV(u: cu)) * 1.45)
        return max(0.0, min(1.0, max(max(s1, s2), max(s3, hill))))
    }
}

public final class IntertidalTopographyLUT: @unchecked Sendable {
    public static let shared = IntertidalTopographyLUT()

    public static func prewarmIfNeeded() {
        DispatchQueue.global(qos: .userInitiated).async {
            _ = IntertidalTopographyLUT.shared
        }
    }

    public let width: Int = 320
    public let height: Int = 224
    public let elevations: [Float]
    public let reliefSlopes: [Float]
    public let washiFibers: [(u: CGFloat, v: CGFloat, dx: CGFloat, dy: CGFloat, weight: CGFloat)]
    public let barenMarks: [(cu: CGFloat, cv: CGFloat, radius: CGFloat, startRad: CGFloat, endRad: CGFloat, weight: CGFloat)]

    private init() {
        let w = 320
        let h = 224
        var elev = Array(repeating: Float(0), count: w * h)
        let invW = 1.0 / Double(w - 1)
        let invH = 1.0 / Double(h - 1)

        for y in 0..<h {
            let v = Double(y) * invH
            let rowOffset = y * w
            for x in 0..<w {
                let u = Double(x) * invW
                elev[rowOffset + x] = Float(IntertidalTerrainField.elevation(u: u, v: v))
            }
        }

        var slopes = Array(repeating: Float(0), count: w * h)
        for y in 0..<h {
            let yNW = max(0, y - 3)
            let rowOffset = y * w
            let nwRowOffset = yNW * w
            for x in 0..<w {
                let xNW = max(0, x - 4)
                slopes[rowOffset + x] = (elev[rowOffset + x] - elev[nwRowOffset + xNW]) * 12.0
            }
        }

        var fibers: [(u: CGFloat, v: CGFloat, dx: CGFloat, dy: CGFloat, weight: CGFloat)] = []
        fibers.reserveCapacity(84)
        var seed: UInt64 = 0x517CC1B727220A95
        for _ in 0..<84 {
            seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
            let u = CGFloat(Double(seed & 0xFFFF) / 65535.0) * 0.94 + 0.03
            seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
            let v = CGFloat(Double(seed & 0xFFFF) / 65535.0) * 0.92 + 0.04
            seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
            let ang = Double(seed & 0xFFFF) / 65535.0 * Double.pi * 2.0
            let len = CGFloat(0.008 + Double((seed >> 16) & 0xFF) / 255.0 * 0.010)
            let wt = CGFloat(0.45 + Double((seed >> 24) & 0xFF) / 255.0 * 0.55)
            fibers.append((u: u, v: v, dx: CGFloat(cos(ang)) * len, dy: CGFloat(sin(ang)) * len * 0.65, weight: wt))
        }

        var barens: [(cu: CGFloat, cv: CGFloat, radius: CGFloat, startRad: CGFloat, endRad: CGFloat, weight: CGFloat)] = []
        barens.reserveCapacity(18)
        for _ in 0..<18 {
            seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
            let cu = CGFloat(Double(seed & 0xFFFF) / 65535.0) * 0.88 + 0.06
            seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
            let cv = CGFloat(Double(seed & 0xFFFF) / 65535.0) * 0.78 + 0.16
            seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
            let rad = CGFloat(0.055 + Double(seed & 0xFF) / 255.0 * 0.085)
            let sRad = CGFloat(Double((seed >> 8) & 0xFF) / 255.0 * Double.pi * 2.0)
            let sweep = CGFloat(0.45 + Double((seed >> 16) & 0xFF) / 255.0 * 0.85)
            let wt = CGFloat(0.45 + Double((seed >> 24) & 0xFF) / 255.0 * 0.55)
            barens.append((cu: cu, cv: cv, radius: rad, startRad: sRad, endRad: sRad + sweep, weight: wt))
        }

        self.elevations = elev
        self.reliefSlopes = slopes
        self.washiFibers = fibers
        self.barenMarks = barens
    }

    @inline(__always)
    public func sample(u: Double, v: Double) -> (elevation: Double, slope: Double) {
        let cu = u < 0.0 ? 0.0 : (u > 1.0 ? 1.0 : u)
        let cv = v < 0.0 ? 0.0 : (v > 1.0 ? 1.0 : v)
        let fx = cu * Double(width - 1)
        let fy = cv * Double(height - 1)
        let x0 = min(width - 2, max(0, Int(fx)))
        let y0 = min(height - 2, max(0, Int(fy)))
        let tx = Float(fx - Double(x0))
        let ty = Float(fy - Double(y0))
        let omtX = 1.0 - tx
        let omtY = 1.0 - ty

        let r0 = y0 * width + x0
        let r1 = r0 + width
        let elev = (elevations[r0] * omtX + elevations[r0 + 1] * tx) * omtY
            + (elevations[r1] * omtX + elevations[r1 + 1] * tx) * ty
        let slp = (reliefSlopes[r0] * omtX + reliefSlopes[r0 + 1] * tx) * omtY
            + (reliefSlopes[r1] * omtX + reliefSlopes[r1 + 1] * tx) * ty
        return (Double(elev), Double(slp))
    }

    @inline(__always)
    public static func classifyWoodcutLayer(delta: Double, slope: Double) -> Int {
        if delta < -0.095 { return 0 }
        if delta < -0.022 { return 1 }
        if delta < -0.004 { return 2 }
        if delta < 0.016 { return 3 }
        if delta < 0.044 { return 4 }
        if delta < 0.068 || slope < -0.105 { return 5 }
        if delta < 0.160 || slope < 0.055 { return 6 }
        return 7
    }
}

// MARK: - Mint-Celadon & Nocturnal Kiln Print Palettes

public enum TidestonePaletteStyle: String, CaseIterable, Sendable {
    case dayPaper
    case nightBasalt
    case oledAmber
}

public struct TidestonePrintColors: Sendable {
    public let style: TidestonePaletteStyle
    public let isNight: Bool

    public let mountPaperHex: UInt32
    public let plateSkyHex: UInt32
    public let skyBokashiHex: UInt32
    public let seaHorizonHex: UInt32
    public let seaDeepHex: UInt32
    public let seaSubmergedGhostHex: UInt32
    public let seaShallowHex: UInt32
    public let foamLineHex: UInt32
    public let wetRockRimHex: UInt32
    public let rockInkHex: UInt32
    public let rockMidHex: UInt32
    public let rockLightHex: UInt32
    public let chopRustHex: UInt32
    public let borderLineHex: UInt32

    public init(isNight: Bool) {
        self.init(style: isNight ? .nightBasalt : .dayPaper)
    }

    public init(style: TidestonePaletteStyle) {
        self.style = style
        self.isNight = (style != .dayPaper)
        switch style {
        case .dayPaper:
            self.mountPaperHex = 0xFAFDFB
            self.plateSkyHex = 0xA8D8CD
            self.skyBokashiHex = 0xF5EFE0
            self.seaHorizonHex = 0x7CB0A6
            self.seaDeepHex = 0x2D6D60
            self.seaSubmergedGhostHex = 0x4E8E7F
            self.seaShallowHex = 0x6BA49D
            self.foamLineHex = 0xFAFDFB
            self.wetRockRimHex = 0x3D7D6F
            self.rockInkHex = 0x142824
            self.rockMidHex = 0x4E8E7F
            self.rockLightHex = 0xE6F5EF
            self.chopRustHex = 0x216E61
            self.borderLineHex = 0xCDE3DB
        case .nightBasalt:
            self.mountPaperHex = 0x101E20
            self.plateSkyHex = 0x081517
            self.skyBokashiHex = 0x183436
            self.seaHorizonHex = 0x163133
            self.seaDeepHex = 0x0B1E20
            self.seaSubmergedGhostHex = 0x193739
            self.seaShallowHex = 0x275252
            self.foamLineHex = 0x7AD4C2
            self.wetRockRimHex = 0x1F4344
            self.rockInkHex = 0x061012
            self.rockMidHex = 0x2F5858
            self.rockLightHex = 0xC6E6DE
            self.chopRustHex = 0x7AD4C2
            self.borderLineHex = 0x203B3D
        case .oledAmber:
            self.mountPaperHex = 0x070503
            self.plateSkyHex = 0x000000
            self.skyBokashiHex = 0x160E05
            self.seaHorizonHex = 0x140D06
            self.seaDeepHex = 0x100B05
            self.seaSubmergedGhostHex = 0x24190C
            self.seaShallowHex = 0x45311A
            self.foamLineHex = 0xF2C97D
            self.wetRockRimHex = 0x2E2010
            self.rockInkHex = 0x090603
            self.rockMidHex = 0x5C4224
            self.rockLightHex = 0xC89B5B
            self.chopRustHex = 0xD97B48
            self.borderLineHex = 0x2D2011
        }
    }

    public func color(_ hex: UInt32, opacity: Double = 1.0) -> Color {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        return Color(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

public struct TidestoneDeckledShape: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        RoundedRectangle(cornerRadius: min(22, min(rect.width, rect.height) * 0.085), style: .continuous)
            .path(in: rect)
    }
}

// MARK: - Shared High-Precision Vector Path Builders (Volumetric Clouds, Silky Slopes, Tapered Reeds, Brook, Surf & Sculpted Horns)

private enum MeadowVectorPaths {
    struct CloudLobeSpec {
        let dx: CGFloat
        let dy: CGFloat
        let rx: CGFloat
        let ry: CGFloat
        let alphaScale: Double
        let rimLift: Double
    }

    static func hillFillPath(in rect: CGRect, steps: Int = 72, vAt: (Double) -> Double) -> Path {
        var p = Path()
        let n = max(16, steps)
        for i in 0...n {
            let u = Double(i) / Double(n)
            let pt = CGPoint(x: rect.minX + CGFloat(u) * rect.width, y: rect.minY + CGFloat(vAt(u)) * rect.height)
            if i == 0 {
                p.move(to: pt)
            } else {
                p.addLine(to: pt)
            }
        }
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY + 2))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY + 2))
        p.closeSubpath()
        return p
    }

    /// Soft tapered backlit ridge-sheen ribbon tucked just inside a hill crest (replaces harsh wireframe hill strokes).
    static func hillRimBandPath(
        in rect: CGRect,
        steps: Int = 72,
        thicknessNorm: Double,
        vAt: (Double) -> Double
    ) -> Path {
        var p = Path()
        let n = max(16, steps)
        for i in 0...n {
            let u = Double(i) / Double(n)
            let pt = CGPoint(x: rect.minX + CGFloat(u) * rect.width, y: rect.minY + CGFloat(vAt(u)) * rect.height)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        for i in stride(from: n, through: 0, by: -1) {
            let u = Double(i) / Double(n)
            let depth = thicknessNorm * (0.82 + 0.36 * sin(u * .pi))
            let pt = CGPoint(x: rect.minX + CGFloat(u) * rect.width, y: rect.minY + CGFloat(vAt(u) + depth) * rect.height)
            p.addLine(to: pt)
        }
        p.closeSubpath()
        return p
    }

    /// Soft undulating sunlight / cloud-shadow swell tucked organically inside a hill slope (replaces hard contour strokes).
    static func hillLightSwellPath(
        in rect: CGRect,
        steps: Int = 48,
        offsetV: Double,
        thicknessNorm: Double,
        phase: Double,
        vAt: (Double) -> Double
    ) -> Path {
        var p = Path()
        let n = max(16, steps)
        for i in 0...n {
            let u = Double(i) / Double(n)
            let wave = 0.008 * sin(u * .pi * 2.8 + phase)
            let topV = vAt(u) + offsetV + wave
            let pt = CGPoint(x: rect.minX + CGFloat(u) * rect.width, y: rect.minY + CGFloat(topV) * rect.height)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        for i in stride(from: n, through: 0, by: -1) {
            let u = Double(i) / Double(n)
            let wave = 0.006 * cos(u * .pi * 2.2 - phase * 0.6)
            let botV = vAt(u) + offsetV + thicknessNorm + wave
            let pt = CGPoint(x: rect.minX + CGFloat(u) * rect.width, y: rect.minY + CGFloat(botV) * rect.height)
            p.addLine(to: pt)
        }
        p.closeSubpath()
        return p
    }

    /// Sculpted single crescent moon matching AppIcon-Dark.png (outer arc + smooth inner concave arc, zero even-odd double-moon artifact).
    static func sculptedCrescentMoonPath(center: CGPoint, radius: CGFloat) -> Path {
        // Outer circle radius = R centered at (cx, cy).
        // Inner cutout circle radius = 0.86*R shifted upper-right by (+0.44*R, -0.26*R) -> clean single crescent facing lower-left!
        let r1 = radius
        let r2 = radius * 0.86
        let dx = radius * 0.44
        let dy = -radius * 0.26
        let d = hypot(dx, dy)
        // Intersection geometry of two circles
        let a = (r1 * r1 - r2 * r2 + d * d) / (2.0 * d)
        let h = sqrt(max(0.0, r1 * r1 - a * a))
        let ux = dx / d
        let uy = dy / d
        let px = center.x + a * ux
        let py = center.y + a * uy
        // Two intersection tips (upper tip and lower tip)
        let tip1 = CGPoint(x: px + h * uy, y: py - h * ux)
        let tip2 = CGPoint(x: px - h * uy, y: py + h * ux)

        let c2 = CGPoint(x: center.x + dx, y: center.y + dy)
        let outerStart = atan2(tip1.y - center.y, tip1.x - center.x)
        let outerEnd = atan2(tip2.y - center.y, tip2.x - center.x)
        let innerStart = atan2(tip2.y - c2.y, tip2.x - c2.x)
        let innerEnd = atan2(tip1.y - c2.y, tip1.x - c2.x)

        var p = Path()
        // Outer long arc around the left/bottom side (clockwise: false in Y-down goes counter-clockwise from upper tip through left/bottom to lower tip)
        p.addArc(center: center, radius: r1, startAngle: .radians(Double(outerStart)), endAngle: .radians(Double(outerEnd)), clockwise: true)
        // Inner concave arc returning from lower tip back to upper tip
        p.addArc(center: c2, radius: r2, startAngle: .radians(Double(innerStart)), endAngle: .radians(Double(innerEnd)), clockwise: false)
        p.closeSubpath()
        return p
    }

    /// Layered multi-lobe volumetric alto-stratus cloud puff specifications (soft cohesive overlapping puffs, zero flat cutout).
    static func volumetricCloudLobes(width: CGFloat, variant: Int = 0) -> [CloudLobeSpec] {
        let flip: CGFloat = (variant % 2 == 1) ? -1.0 : 1.0
        let h = width * 0.26
        return [
            // Wide soft base veil uniting the whole cloud body seamlessly
            CloudLobeSpec(dx: flip * width * 0.01, dy: h * 0.16, rx: width * 0.56, ry: h * 0.44, alphaScale: 0.72, rimLift: 0.12),
            // Left overlapping shoulder puff
            CloudLobeSpec(dx: -flip * width * 0.24, dy: h * 0.08, rx: width * 0.34, ry: h * 0.38, alphaScale: 0.80, rimLift: 0.32),
            // Primary luminous billowing crown
            CloudLobeSpec(dx: -flip * width * 0.04, dy: -h * 0.12, rx: width * 0.36, ry: h * 0.50, alphaScale: 0.92, rimLift: 0.60),
            // Secondary companion billow closely overlapping primary
            CloudLobeSpec(dx: flip * width * 0.18, dy: 0.0, rx: width * 0.32, ry: h * 0.42, alphaScale: 0.84, rimLift: 0.46),
            // Right soft drifting wisp
            CloudLobeSpec(dx: flip * width * 0.34, dy: h * 0.12, rx: width * 0.25, ry: h * 0.30, alphaScale: 0.66, rimLift: 0.24)
        ]
    }

    /// Feathered tapered coastal surf foam ribbon (pinches softly at ends, zero hard stroked wire).
    static func featheredSurfBandPath(
        in rect: CGRect,
        baseV: Double,
        thicknessNorm: Double,
        tier: Int,
        phaseTime: Double
    ) -> Path {
        var p = Path()
        let steps = 44
        for i in 0...steps {
            let u = Double(i) / Double(steps)
            let wave = 0.007 * sin(u * .pi * 3.1 + Double(tier) * 1.45 + phaseTime * 0.5)
            let pinch = sin(u * .pi)
            let topV = baseV + wave - thicknessNorm * 0.5 * pinch
            let pt = CGPoint(x: rect.minX + CGFloat(u) * rect.width, y: rect.minY + CGFloat(topV) * rect.height)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        for i in stride(from: steps, through: 0, by: -1) {
            let u = Double(i) / Double(steps)
            let wave = 0.007 * sin(u * .pi * 3.1 + Double(tier) * 1.45 + phaseTime * 0.5)
            let pinch = sin(u * .pi)
            let botV = baseV + wave + thicknessNorm * 0.5 * pinch
            let pt = CGPoint(x: rect.minX + CGFloat(u) * rect.width, y: rect.minY + CGFloat(botV) * rect.height)
            p.addLine(to: pt)
        }
        p.closeSubpath()
        return p
    }

    /// Smooth undulating valley fog ribbon for `.mistWhite`.
    static func fogRibbonPath(in rect: CGRect, baseV: Double, thicknessNorm: Double, phase: Double) -> Path {
        var p = Path()
        let steps = 36
        for i in 0...steps {
            let u = Double(i) / Double(steps)
            let topV = baseV - thicknessNorm * 0.5 + 0.018 * sin(u * .pi * 2.2 + phase) + 0.008 * cos(u * .pi * 4.1 - phase * 0.7)
            let pt = CGPoint(x: rect.minX + CGFloat(u) * rect.width, y: rect.minY + CGFloat(topV) * rect.height)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        for i in stride(from: steps, through: 0, by: -1) {
            let u = Double(i) / Double(steps)
            let botV = baseV + thicknessNorm * 0.5 + 0.014 * sin(u * .pi * 1.9 + phase + 0.9)
            let pt = CGPoint(x: rect.minX + CGFloat(u) * rect.width, y: rect.minY + CGFloat(botV) * rect.height)
            p.addLine(to: pt)
        }
        p.closeSubpath()
        return p
    }

    /// Broad double-banked S-curved mountain brook across midground and foreground for `.streamWater`.
    static func streamRibbonPaths(in rect: CGRect) -> (water: Path, leftBank: Path, rightBank: Path, startY: CGFloat, endY: CGFloat) {
        let startY = rect.minY + CGFloat(MeadowSkylightScene.midHillV(u: 0.34)) * rect.height + 1
        let endY = rect.maxY + 4
        let spanY = endY - startY

        var water = Path()
        water.move(to: CGPoint(x: rect.minX + rect.width * 0.365, y: startY))
        water.addCurve(
            to: CGPoint(x: rect.minX + rect.width * 0.515, y: endY),
            control1: CGPoint(x: rect.minX + rect.width * 0.245, y: startY + spanY * 0.36),
            control2: CGPoint(x: rect.minX + rect.width * 0.575, y: startY + spanY * 0.68)
        )
        water.addLine(to: CGPoint(x: rect.minX + rect.width * 0.285, y: endY))
        water.addCurve(
            to: CGPoint(x: rect.minX + rect.width * 0.325, y: startY),
            control1: CGPoint(x: rect.minX + rect.width * 0.435, y: startY + spanY * 0.68),
            control2: CGPoint(x: rect.minX + rect.width * 0.185, y: startY + spanY * 0.36)
        )
        water.closeSubpath()

        var leftBank = Path()
        leftBank.move(to: CGPoint(x: rect.minX + rect.width * 0.325, y: startY))
        leftBank.addCurve(
            to: CGPoint(x: rect.minX + rect.width * 0.285, y: endY),
            control1: CGPoint(x: rect.minX + rect.width * 0.185, y: startY + spanY * 0.36),
            control2: CGPoint(x: rect.minX + rect.width * 0.435, y: startY + spanY * 0.68)
        )

        var rightBank = Path()
        rightBank.move(to: CGPoint(x: rect.minX + rect.width * 0.365, y: startY))
        rightBank.addCurve(
            to: CGPoint(x: rect.minX + rect.width * 0.515, y: endY),
            control1: CGPoint(x: rect.minX + rect.width * 0.245, y: startY + spanY * 0.36),
            control2: CGPoint(x: rect.minX + rect.width * 0.575, y: startY + spanY * 0.68)
        )

        return (water, leftBank, rightBank, startY, endY)
    }

    /// Silky tapered raindrop streak (razor-thin tail -> softly rounded falling bead tip).
    static func appendTaperedRainStreak(
        to path: inout Path,
        start: CGPoint,
        end: CGPoint,
        maxHalfWidth: CGFloat
    ) {
        let dx = end.x - start.x
        let dy = end.y - start.y
        let len = max(0.001, hypot(dx, dy))
        let nx = -dy / len
        let ny = dx / len
        let swellX = start.x + dx * 0.80
        let swellY = start.y + dy * 0.80
        path.move(to: start)
        path.addQuadCurve(
            to: end,
            control: CGPoint(x: swellX + nx * maxHalfWidth, y: swellY + ny * maxHalfWidth)
        )
        path.addQuadCurve(
            to: start,
            control: CGPoint(x: swellX - nx * maxHalfWidth, y: swellY - ny * maxHalfWidth)
        )
        path.closeSubpath()
    }

    /// Feathered sinuous wind-stream ribbon (tapers smoothly to razor-fine points at both start and end).
    static func featheredWindRibbonPath(
        in rect: CGRect,
        baseY: CGFloat,
        startU: Double,
        spanU: Double,
        phaseTime: Double,
        band: Int,
        maxHalfWidth: CGFloat
    ) -> Path {
        var p = Path()
        let steps = 28
        var topPts: [CGPoint] = []
        var botPts: [CGPoint] = []
        topPts.reserveCapacity(steps + 1)
        botPts.reserveCapacity(steps + 1)

        for s in 0...steps {
            let frac = Double(s) / Double(steps)
            let u = startU + frac * spanU
            let x = rect.minX + CGFloat(u) * rect.width
            let curl = sin(u * 8.2 + phaseTime * 1.35 + Double(band) * 1.15) * 0.017
                + cos(u * 4.1 - phaseTime * 0.65 + Double(band)) * 0.006
            let y = baseY + CGFloat(curl) * rect.height
            let taper = CGFloat(pow(sin(frac * .pi), 1.35))
            let hw = maxHalfWidth * taper
            topPts.append(CGPoint(x: x, y: y - hw))
            botPts.append(CGPoint(x: x, y: y + hw))
        }

        if let first = topPts.first {
            p.move(to: first)
            for pt in topPts.dropFirst() { p.addLine(to: pt) }
            for pt in botPts.reversed() { p.addLine(to: pt) }
            p.closeSubpath()
        }
        return p
    }

    /// Filled calligraphic tapered prairie leaf blade (wide rooted base -> razor-fine needle tip).
    static func appendTaperedBlade(
        to path: inout Path,
        bx: CGFloat,
        by: CGFloat,
        ctrlX: CGFloat,
        ctrlY: CGFloat,
        tipX: CGFloat,
        tipY: CGFloat,
        baseHalfW: CGFloat
    ) {
        path.move(to: CGPoint(x: bx - baseHalfW, y: by))
        path.addQuadCurve(
            to: CGPoint(x: tipX, y: tipY),
            control: CGPoint(x: ctrlX - baseHalfW * 0.46, y: ctrlY - baseHalfW * 0.18)
        )
        path.addQuadCurve(
            to: CGPoint(x: bx + baseHalfW, y: by),
            control: CGPoint(x: ctrlX + baseHalfW * 0.46, y: ctrlY + baseHalfW * 0.22)
        )
        path.closeSubpath()
    }

    /// 3-wisp feathery reed panicle fanning softly along the wind tangent at a reed tip.
    static func appendFeatheryPanicle(
        to path: inout Path,
        tipX: CGFloat,
        tipY: CGFloat,
        ctrlX: CGFloat,
        ctrlY: CGFloat,
        plumeLen: CGFloat
    ) {
        let dx = tipX - ctrlX
        let dy = tipY - ctrlY
        let mag = max(0.001, hypot(dx, dy))
        let tx = dx / mag
        let ty = dy / mag
        let nx = -ty
        let ny = tx

        for (spread, scale, startBack) in [(CGFloat(0.0), CGFloat(1.0), CGFloat(0.18)),
                                           (CGFloat(-0.26), CGFloat(0.82), CGFloat(0.32)),
                                           (CGFloat(0.24), CGFloat(0.76), CGFloat(0.38))] {
            let sx = tipX - tx * plumeLen * startBack
            let sy = tipY - ty * plumeLen * startBack
            let ex = tipX + (tx * scale + nx * spread) * plumeLen
            let ey = tipY + (ty * scale + ny * spread) * plumeLen
            let mx = (sx + ex) * 0.5 + nx * spread * plumeLen * 0.35
            let my = (sy + ey) * 0.5 + ny * spread * plumeLen * 0.35 - plumeLen * 0.05
            path.move(to: CGPoint(x: sx, y: sy))
            path.addQuadCurve(to: CGPoint(x: ex, y: ey), control: CGPoint(x: mx, y: my))
        }
    }

    /// Sculpted closed tapered crescent horn for Mie ("咩") matching AppIcon warm-amber porcelain horns.
    static func sculptedSheepHornPath(centerX: CGFloat, centerY: CGFloat, unit: CGFloat, side: CGFloat) -> Path {
        var p = Path()
        let baseTop = CGPoint(x: centerX + side * unit * 0.095, y: centerY - unit * 0.275)
        let tip = CGPoint(x: centerX + side * unit * 0.315, y: centerY - unit * 0.175)
        let baseBot = CGPoint(x: centerX + side * unit * 0.135, y: centerY - unit * 0.215)
        p.move(to: baseTop)
        p.addCurve(
            to: tip,
            control1: CGPoint(x: centerX + side * unit * 0.215, y: centerY - unit * 0.445),
            control2: CGPoint(x: centerX + side * unit * 0.345, y: centerY - unit * 0.345)
        )
        p.addCurve(
            to: baseBot,
            control1: CGPoint(x: centerX + side * unit * 0.275, y: centerY - unit * 0.275),
            control2: CGPoint(x: centerX + side * unit * 0.205, y: centerY - unit * 0.335)
        )
        p.closeSubpath()
        return p
    }

    /// Sculpted closed tapered porcelain-ivory crescent horn for Mou ("哞") matching AppIcon crescent horns.
    static func sculptedCowHornPath(centerX: CGFloat, centerY: CGFloat, unit: CGFloat, side: CGFloat) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: centerX + side * unit * 0.125, y: centerY - unit * 0.245))
        p.addCurve(
            to: CGPoint(x: centerX + side * unit * 0.330, y: centerY - unit * 0.445),
            control1: CGPoint(x: centerX + side * unit * 0.245, y: centerY - unit * 0.265),
            control2: CGPoint(x: centerX + side * unit * 0.320, y: centerY - unit * 0.360)
        )
        p.addCurve(
            to: CGPoint(x: centerX + side * unit * 0.195, y: centerY - unit * 0.215),
            control1: CGPoint(x: centerX + side * unit * 0.275, y: centerY - unit * 0.355),
            control2: CGPoint(x: centerX + side * unit * 0.235, y: centerY - unit * 0.265)
        )
        p.closeSubpath()
        return p
    }

    /// Calligraphic ink-wash distant gliding bird path.
    static func skyBirdPath(center: CGPoint, span: CGFloat, wingLift: CGFloat) -> Path {
        var p = Path()
        let half = span * 0.5
        let dip = span * 0.14
        p.move(to: CGPoint(x: center.x - half, y: center.y - wingLift))
        p.addQuadCurve(
            to: CGPoint(x: center.x, y: center.y + dip),
            control: CGPoint(x: center.x - half * 0.46, y: center.y - wingLift * 0.85 - dip * 0.8)
        )
        p.addQuadCurve(
            to: CGPoint(x: center.x + half, y: center.y - wingLift * 0.82),
            control: CGPoint(x: center.x + half * 0.46, y: center.y - wingLift * 0.75 - dip * 0.8)
        )
        return p
    }
}

// MARK: - CoreGraphics Offline Painterly & Sculpted Porcelain Renderer (1024px Lock Screen & 1200x1540 Meadow Keepsake)

public enum TidestoneCoreGraphicsRenderer {
    public static func drawPlate(
        in cg: CGContext,
        rect: CGRect,
        ebbProgress: Double,
        isNight: Bool,
        phaseTime: Double = 0.0,
        wash: TidestoneWashDescriptor = .kilnOvertone,
        isPlaying: Bool = false,
        compactDetail: Bool = false,
        audioEnergy: Double = 0.0,
        fullBleedSquare: Bool = false
    ) {
        let style: TidestonePaletteStyle = isNight ? .nightBasalt : .dayPaper
        let atm = MeadowSkylightScene.atmosphere(forProgress: ebbProgress, style: style, wash: wash)
        let clampedAudio = audioEnergy.isFinite ? max(0.0, min(1.0, audioEnergy)) : 0.0
        let breath = isPlaying ? sin(phaseTime * 0.72) * (0.008 + clampedAudio * 0.006) : 0.0

        cg.saveGState()
        defer { cg.restoreGState() }

        if fullBleedSquare {
            cg.clip(to: rect)
        } else {
            let clipRadius = compactDetail ? 12.0 : min(24.0, min(rect.width, rect.height) * 0.04)
            let clipPath = CGPath(roundedRect: rect, cornerWidth: clipRadius, cornerHeight: clipRadius, transform: nil)
            cg.addPath(clipPath)
            cg.clip()
        }

        // 1. Multi-stop weather-infused Rayleigh sky gradient + ultra-subtle smooth atmospheric porcelain luminescence sheen (zero scratchy lines)
        drawThreeStopSky(in: cg, rect: rect, top: atm.skyZenith, mid: atm.skyMid, bottom: atm.skyHorizon)
        if !compactDetail {
            drawPorcelainAtmosphericSheenCG(in: cg, rect: rect, atm: atm, isNight: isNight)
        }

        // 1b. Distant thunder layered under-cloud volumetric warm amber glow
        if wash == .distantThunder {
            let pulse = isPlaying ? (0.16 + pow(max(0.0, sin(phaseTime * 0.62)), 4.0) * 0.28) : 0.20
            drawEllipticalRadialGlowCG(
                in: cg,
                center: CGPoint(x: rect.minX + rect.width * 0.62, y: rect.minY + rect.height * 0.38),
                rx: rect.width * 0.44,
                ry: rect.height * 0.28,
                angle: -0.08,
                rgb: atm.celestialHalo,
                centerAlpha: pulse
            )
            drawEllipticalRadialGlowCG(
                in: cg,
                center: CGPoint(x: rect.minX + rect.width * 0.34, y: rect.minY + rect.height * 0.34),
                rx: rect.width * 0.30,
                ry: rect.height * 0.20,
                angle: 0.06,
                rgb: atm.celestialCore,
                centerAlpha: pulse * 0.48
            )
        }

        // 2. Evening / nocturnal twinkling starlight with velvety radial halos
        if atm.starOpacity > 0.01 {
            let starVeil: Double = (wash == .distantThunder || wash == .mistWhite) ? 0.58 : 1.0
            for (idx, star) in MeadowSkylightScene.deterministicStars.enumerated() {
                if compactDetail && idx.isMultiple(of: 2) { continue }
                let twinkle = isPlaying ? (0.72 + 0.28 * sin(phaseTime * 1.1 + star.phase)) : 0.88
                let alpha = atm.starOpacity * twinkle * starVeil
                let r = max(0.85, star.size * (rect.width / 380.0))
                let sx = rect.minX + star.u * rect.width
                let sy = rect.minY + star.v * rect.height
                drawRadialGlow(in: cg, center: CGPoint(x: sx, y: sy), radius: r * 3.8, rgb: atm.celestialCore, centerAlpha: alpha * 0.42)
                setFillRGB(cg, atm.celestialCore, alpha: min(1.0, alpha * 1.05))
                cg.fillEllipse(in: CGRect(x: sx - r, y: sy - r, width: r * 2, height: r * 2))
            }
        }

        // 3. Sculpted 3D Sun / Crescent Moon + radial horizon bloom + soft feathered crepuscular light shafts
        let celNorm = MeadowSkylightScene.celestialCenter(forProgress: ebbProgress, breathOffset: breath)
        let celPt = CGPoint(x: rect.minX + celNorm.x * rect.width, y: rect.minY + celNorm.y * rect.height)
        let celR = max(10.0, min(rect.width, rect.height) * (compactDetail ? 0.082 : 0.068))
        let celestialVeil: Double = (wash == .rainBrown || wash == .distantThunder) ? 0.78 : ((wash == .mistWhite) ? 0.86 : 1.0)

        drawEllipticalRadialGlowCG(
            in: cg,
            center: CGPoint(x: celPt.x, y: rect.minY + rect.height * 0.48),
            rx: rect.width * (wash == .mistWhite ? 0.58 : 0.48),
            ry: rect.height * 0.34,
            angle: 0,
            rgb: atm.celestialHalo,
            centerAlpha: isNight ? 0.20 : 0.32
        )

        drawRadialGlow(
            in: cg,
            center: celPt,
            radius: celR * CGFloat((wash == .mistWhite ? 5.0 : 4.1) + clampedAudio * 0.35),
            rgb: atm.celestialHalo,
            centerAlpha: isNight ? 0.34 : 0.46
        )
        drawRadialGlow(
            in: cg,
            center: celPt,
            radius: celR * 2.05,
            rgb: atm.celestialCore,
            centerAlpha: (isNight ? 0.26 : 0.40) * celestialVeil
        )

        if !compactDetail {
            for (ringScale, ringAlpha) in [(1.74, isNight ? 0.11 : 0.17), (2.52, isNight ? 0.06 : 0.10)] {
                let rr = celR * CGFloat(ringScale)
                setStrokeRGB(cg, atm.celestialCore, alpha: ringAlpha * celestialVeil)
                cg.setLineWidth(max(0.75, rect.width * 0.0012))
                cg.strokeEllipse(in: CGRect(x: celPt.x - rr, y: celPt.y - rr, width: rr * 2, height: rr * 2))
            }
        }

        if atm.isCrescentMoon {
            // Subtle earthshine glow inside shadow hemisphere
            drawRadialGlow(in: cg, center: celPt, radius: celR * 1.04, rgb: atm.celestialHalo, centerAlpha: 0.10 * celestialVeil)
            let moonPath = MeadowVectorPaths.sculptedCrescentMoonPath(center: celPt, radius: celR)
            cg.saveGState()
            cg.addPath(moonPath.cgPath)
            cg.clip()
            drawDirectionalGradientInCurrentClipCG(
                in: cg,
                stops: [
                    (0.0, MeadowSkylightScene.RGB(hex: 0xFFFDF5), 0.99 * celestialVeil),
                    (0.55, atm.celestialCore, 0.97 * celestialVeil),
                    (1.0, MeadowSkylightScene.RGB.lerp(atm.celestialCore, atm.celestialHalo, t: 0.52), 0.95 * celestialVeil)
                ],
                start: CGPoint(x: celPt.x - celR * 0.80, y: celPt.y - celR * 0.70),
                end: CGPoint(x: celPt.x + celR * 0.60, y: celPt.y + celR * 0.85)
            )
            cg.restoreGState()
        } else {
            let sunRect = CGRect(x: celPt.x - celR, y: celPt.y - celR, width: celR * 2, height: celR * 2)
            let sunPath = CGPath(ellipseIn: sunRect, transform: nil)
            let sunMid = MeadowSkylightScene.RGB.lerp(atm.celestialCore, atm.celestialHalo, t: 0.34)
            let sunEdge = MeadowSkylightScene.RGB.lerp(atm.celestialCore, atm.celestialHalo, t: 0.74)
            drawPathRadialSphereCG(
                in: cg,
                path: sunPath,
                focal: CGPoint(x: celPt.x - celR * 0.28, y: celPt.y - celR * 0.28),
                center: celPt,
                radius: celR * 1.05,
                stops: [
                    (0.0, MeadowSkylightScene.RGB(hex: 0xFFFDF8), 0.99 * celestialVeil),
                    (0.52, sunMid, 0.97 * celestialVeil),
                    (1.0, sunEdge, 0.95 * celestialVeil)
                ]
            )
        }

        // 3b. Multi-layered soft feathered radial/conical crepuscular light blooms (zero hard 4-vertex polygon edges!)
        if !compactDetail && wash != .rainBrown && wash != .distantThunder {
            let baseAlpha = (isNight ? 0.055 : 0.105) * (1.0 + clampedAudio * 0.22)
            let shafts: [(dxFrac: CGFloat, dyFrac: CGFloat, rxScale: CGFloat, ryScale: CGFloat, angle: CGFloat, mult: Double)] = [
                (0.03, 0.24, 0.16, 0.34, -0.14, 1.0),
                (-0.08, 0.22, 0.11, 0.30, 0.20, 0.62),
                (0.14, 0.23, 0.12, 0.31, -0.34, 0.56)
            ]
            for sh in shafts {
                let sc = CGPoint(x: celPt.x + rect.width * sh.dxFrac, y: celPt.y + rect.height * sh.dyFrac)
                drawEllipticalRadialGlowCG(
                    in: cg,
                    center: sc,
                    rx: rect.width * sh.rxScale,
                    ry: rect.height * sh.ryScale,
                    angle: sh.angle,
                    rgb: MeadowSkylightScene.RGB.lerp(atm.celestialCore, atm.celestialHalo, t: 0.45),
                    centerAlpha: baseAlpha * sh.mult
                )
            }
        }

        // 4. Layered Soft Volumetric Multi-Lobe Clouds (sun-rim glow + shaded underside depth)
        let p = ebbProgress.isFinite ? max(0.0, min(1.0, ebbProgress)) : 0.0
        let driftSpeed = (wash == .breezePink) ? 0.016 : 0.008
        let drift = isPlaying ? (phaseTime * driftSpeed).truncatingRemainder(dividingBy: 1.0) : 0.0
        let cloudScale: CGFloat = (wash == .distantThunder || wash == .rainBrown) ? 1.24 : 1.0
        let cloudAlphaBoost: Double = (wash == .distantThunder) ? 1.18 : ((wash == .rainBrown) ? 1.10 : 1.0)
        let cloudSpecs: [(u: Double, v: Double, w: CGFloat, alpha: Double, variant: Int)] = compactDetail
            ? [((0.28 + p * 0.24 + drift).truncatingRemainder(dividingBy: 1.15) - 0.07, 0.25, rect.width * 0.29 * cloudScale, min(0.92, 0.68 * cloudAlphaBoost), 0)]
            : [
                ((0.23 + p * 0.26 + drift).truncatingRemainder(dividingBy: 1.20) - 0.10, 0.23, rect.width * 0.30 * cloudScale, min(0.94, 0.78 * cloudAlphaBoost), 0),
                ((0.70 + p * 0.18 + drift * 0.7).truncatingRemainder(dividingBy: 1.24) - 0.12, 0.31, rect.width * 0.25 * cloudScale, min(0.90, 0.66 * cloudAlphaBoost), 1),
                ((0.46 + p * 0.14 + drift * 0.45).truncatingRemainder(dividingBy: 1.28) - 0.14, 0.17, rect.width * 0.21 * cloudScale, min(0.84, 0.46 * cloudAlphaBoost), 0)
            ]
        for (idx, cs) in cloudSpecs.enumerated() {
            let cpt = CGPoint(x: rect.minX + CGFloat(cs.u) * rect.width, y: rect.minY + CGFloat(cs.v) * rect.height)
            drawVolumetricCloudCG(
                in: cg,
                center: cpt,
                width: cs.w,
                variant: cs.variant,
                alpha: cs.alpha,
                celPt: celPt,
                atm: atm,
                isNight: isNight,
                stormPulse: (wash == .distantThunder && idx < 2)
                    ? (isPlaying ? (0.14 + pow(max(0.0, sin(phaseTime * 0.62 + Double(idx) * 1.1)), 5.0) * 0.28) : 0.16)
                    : 0.0
            )
        }

        // 4b. Distant calligraphic wind-gliding sky birds
        if !compactDetail && wash != .distantThunder {
            let birdRGB = MeadowSkylightScene.RGB.lerp(atm.farMountain, atm.skyZenith, t: 0.35)
            setStrokeRGB(cg, isNight ? atm.celestialCore : birdRGB, alpha: isNight ? 0.28 : 0.42)
            cg.setLineWidth(max(0.80, rect.width * 0.0013))
            cg.setLineCap(.round)
            cg.setLineJoin(.round)
            for bird in MeadowSkylightScene.deterministicSkyBirds {
                let travel = isPlaying ? (phaseTime * (wash == .breezePink ? 0.008 : 0.0045)) : 0.0
                let bu = (bird.u + travel).truncatingRemainder(dividingBy: 0.92) + 0.04
                let bv = bird.v + (isPlaying ? sin(phaseTime * 0.7 + bird.phase) * 0.005 : 0.0)
                let bSpan = rect.width * bird.span
                let flap = isPlaying ? CGFloat(sin(phaseTime * 2.3 + bird.phase)) * bSpan * 0.16 : bSpan * 0.08
                let bp = MeadowVectorPaths.skyBirdPath(
                    center: CGPoint(x: rect.minX + CGFloat(bu) * rect.width, y: rect.minY + CGFloat(bv) * rect.height),
                    span: bSpan,
                    wingLift: flap
                )
                cg.addPath(bp.cgPath)
            }
            cg.strokePath()
        }

        // 5. Five-Plane Silky Sculpted Mountain & Meadow Slopes + Atmospheric Valley-Mist Blooms (ZERO harsh crest/contour strokes!)
        let steps = compactDetail ? 40 : 88
        let sunBiasX = (celPt.x - rect.midX) * 0.42

        // 5a. Far Mountain Ridge
        let farPath = MeadowVectorPaths.hillFillPath(in: rect, steps: steps, vAt: MeadowSkylightScene.farMountainV)
        drawPathDirectionalThreeStopCG(
            in: cg,
            path: farPath.cgPath,
            stops: [
                (0.0, MeadowSkylightScene.RGB.lerp(atm.farMountain, atm.cloudRim, t: isNight ? 0.08 : 0.18), 1.0),
                (0.48, atm.farMountain, 1.0),
                (1.0, MeadowSkylightScene.RGB.lerp(atm.farMountain, atm.valleyMist, t: isNight ? 0.36 : 0.56), 1.0)
            ],
            start: CGPoint(x: rect.midX + sunBiasX, y: rect.minY + rect.height * 0.41),
            end: CGPoint(x: rect.midX - sunBiasX * 0.5, y: rect.minY + rect.height * 0.68)
        )
        let farRim = MeadowVectorPaths.hillRimBandPath(in: rect, steps: steps, thicknessNorm: 0.022, vAt: MeadowSkylightScene.farMountainV)
        drawPathVerticalGradient(
            in: cg,
            path: farRim.cgPath,
            topRGB: atm.cloudRim,
            bottomRGB: atm.farMountain,
            topAlpha: isNight ? 0.13 : 0.24,
            bottomAlpha: 0.0,
            startY: rect.minY + rect.height * 0.42,
            endY: rect.minY + rect.height * 0.56
        )

        if wash == .kilnOvertone {
            // Coastal Fresnel sea bay with silky celestial reflection bloom & feathered rolling surf foam ribbons
            let bayRect = CGRect(x: rect.minX, y: rect.minY + rect.height * 0.502, width: rect.width, height: rect.height * 0.192)
            let bayHorizon = MeadowSkylightScene.RGB.lerp(atm.distantBay, atm.valleyMist, t: isNight ? 0.22 : 0.42)
            let bayShore = MeadowSkylightScene.RGB.lerp(atm.distantBay, atm.midHillRim, t: isNight ? 0.24 : 0.36)
            drawPathDirectionalThreeStopCG(
                in: cg,
                path: CGPath(rect: bayRect, transform: nil),
                stops: [
                    (0.0, bayHorizon, 0.94),
                    (0.45, atm.distantBay, 0.96),
                    (1.0, bayShore, 0.98)
                ],
                start: CGPoint(x: bayRect.midX, y: bayRect.minY),
                end: CGPoint(x: bayRect.midX, y: bayRect.maxY)
            )

            // Soft radial celestial reflection path shimmering on the bay
            drawEllipticalRadialGlowCG(
                in: cg,
                center: CGPoint(x: celPt.x, y: bayRect.minY + bayRect.height * 0.36),
                rx: rect.width * 0.22,
                ry: bayRect.height * 0.52,
                angle: 0,
                rgb: atm.celestialCore,
                centerAlpha: isNight ? 0.26 : 0.38
            )
            for row in 0..<(compactDetail ? 4 : 7) {
                let frac = Double(row) / Double(compactDetail ? 4 : 7)
                let wy = bayRect.minY + bayRect.height * CGFloat(0.14 + frac * 0.70)
                let rx = rect.width * CGFloat(0.11 - frac * 0.045)
                let ry = max(1.1, rect.height * 0.0036)
                let wx = celPt.x + CGFloat(sin(phaseTime * 1.05 + Double(row) * 1.3)) * rect.width * 0.015
                drawEllipticalRadialGlowCG(
                    in: cg,
                    center: CGPoint(x: wx, y: wy),
                    rx: rx,
                    ry: ry,
                    angle: 0,
                    rgb: atm.celestialCore,
                    centerAlpha: (isNight ? 0.32 : 0.46) * (1.0 - frac * 0.35)
                )
            }

            // Layered feathered rolling surf foam ribbons (zero harsh single-line wire)
            let surfCount = compactDetail ? 2 : 3
            for tier in 0..<surfCount {
                let surfPhase = isPlaying ? ((phaseTime * 0.22 + Double(tier) * 0.33).truncatingRemainder(dividingBy: 1.0)) : (0.22 + Double(tier) * 0.28)
                let baseV = 0.535 + surfPhase * 0.082
                let alpha = max(0.16, sin(surfPhase * .pi) * (isNight ? 0.46 : 0.66))
                let surfBand = MeadowVectorPaths.featheredSurfBandPath(
                    in: rect,
                    baseV: baseV,
                    thicknessNorm: compactDetail ? 0.014 : 0.011,
                    tier: tier,
                    phaseTime: isPlaying ? phaseTime : 0.0
                )
                drawPathFourStopFadeCG(
                    in: cg,
                    path: surfBand.cgPath,
                    rgb: atm.celestialCore,
                    midAlpha: alpha,
                    startY: rect.minY + CGFloat(baseV - 0.014) * rect.height,
                    endY: rect.minY + CGFloat(baseV + 0.014) * rect.height
                )
            }
        } else {
            // Secondary foothill ridge with directional sunlit-to-shaded slope gradient
            let footPath = MeadowVectorPaths.hillFillPath(in: rect, steps: steps, vAt: MeadowSkylightScene.foothillV)
            drawPathDirectionalThreeStopCG(
                in: cg,
                path: footPath.cgPath,
                stops: [
                    (0.0, MeadowSkylightScene.RGB.lerp(atm.farMountain, atm.midHillRim, t: isNight ? 0.12 : 0.22), 0.96),
                    (0.50, MeadowSkylightScene.RGB.lerp(atm.farMountain, atm.midHill, t: 0.48), 0.97),
                    (1.0, MeadowSkylightScene.RGB.lerp(atm.midHill, atm.valleyMist, t: isNight ? 0.28 : 0.44), 0.98)
                ],
                start: CGPoint(x: rect.midX + sunBiasX, y: rect.minY + rect.height * 0.49),
                end: CGPoint(x: rect.midX - sunBiasX * 0.5, y: rect.minY + rect.height * 0.72)
            )
            let footRim = MeadowVectorPaths.hillRimBandPath(in: rect, steps: steps, thicknessNorm: 0.020, vAt: MeadowSkylightScene.foothillV)
            drawPathVerticalGradient(
                in: cg,
                path: footRim.cgPath,
                topRGB: atm.midHillRim,
                bottomRGB: atm.midHill,
                topAlpha: isNight ? 0.16 : 0.26,
                bottomAlpha: 0.0,
                startY: rect.minY + rect.height * 0.49,
                endY: rect.minY + rect.height * 0.62
            )

            // Soft atmospheric valley-mist bloom separating foothills from midground
            let mistRect = CGRect(x: rect.minX, y: rect.minY + rect.height * 0.46, width: rect.width, height: rect.height * 0.24)
            let mistAlpha = (wash == .mistWhite) ? (isNight ? 0.50 : 0.72) : (isNight ? 0.28 : 0.48)
            drawVerticalFade(in: cg, rect: mistRect, rgb: atm.valleyMist, topAlpha: 0.0, bottomAlpha: mistAlpha)
        }

        // 6. Midground Sunlit Celadon Pasture Slope (3-stop sunlit-to-shaded slope + silky rim sheen + soft light swells)
        let midFill = MeadowVectorPaths.hillFillPath(in: rect, steps: steps, vAt: MeadowSkylightScene.midHillV)
        drawPathDirectionalThreeStopCG(
            in: cg,
            path: midFill.cgPath,
            stops: [
                (0.0, MeadowSkylightScene.RGB.lerp(atm.midHill, atm.midHillRim, t: isNight ? 0.18 : 0.28), 1.0),
                (0.46, atm.midHill, 1.0),
                (1.0, MeadowSkylightScene.RGB.lerp(atm.midHill, atm.foreMeadow, t: 0.62), 1.0)
            ],
            start: CGPoint(x: rect.midX + sunBiasX, y: rect.minY + rect.height * 0.56),
            end: CGPoint(x: rect.midX - sunBiasX * 0.6, y: rect.minY + rect.height * 0.85)
        )

        let midRim = MeadowVectorPaths.hillRimBandPath(in: rect, steps: steps, thicknessNorm: 0.024, vAt: MeadowSkylightScene.midHillV)
        drawPathVerticalGradient(
            in: cg,
            path: midRim.cgPath,
            topRGB: atm.midHillRim,
            bottomRGB: atm.midHill,
            topAlpha: isNight ? 0.28 : 0.44,
            bottomAlpha: 0.0,
            startY: rect.minY + rect.height * 0.56,
            endY: rect.minY + rect.height * 0.70
        )

        if !compactDetail {
            cg.saveGState()
            cg.addPath(midFill.cgPath)
            cg.clip()
            for band in 1...2 {
                let swell = MeadowVectorPaths.hillLightSwellPath(
                    in: rect,
                    steps: 44,
                    offsetV: Double(band) * 0.036,
                    thicknessNorm: 0.038,
                    phase: Double(band) * 1.4,
                    vAt: MeadowSkylightScene.midHillV
                )
                let baseY = rect.minY + rect.height * CGFloat(0.60 + Double(band) * 0.04)
                drawPathFourStopFadeCG(
                    in: cg,
                    path: swell.cgPath,
                    rgb: atm.midHillRim,
                    midAlpha: (isNight ? 0.08 : 0.14) / Double(band),
                    startY: baseY - rect.height * 0.05,
                    endY: baseY + rect.height * 0.09
                )
            }
            cg.restoreGState()

            // Soft low-valley atmospheric mist cushion right behind foreground knoll
            let lowMist = CGRect(x: rect.minX, y: rect.minY + rect.height * 0.65, width: rect.width, height: rect.height * 0.18)
            let lowMistAlpha = (wash == .mistWhite) ? (isNight ? 0.36 : 0.56) : (isNight ? 0.18 : 0.30)
            drawVerticalFade(in: cg, rect: lowMist, rgb: atm.valleyMist, topAlpha: 0.0, bottomAlpha: lowMistAlpha)
        }

        // 7. Foreground Deep Celadon Glaze Prairie Knoll + Brook + Gradient Grass Cradling 3D Sculpted Porcelain Mie & Mou
        let foreFill = MeadowVectorPaths.hillFillPath(in: rect, steps: steps, vAt: MeadowSkylightScene.foreMeadowV)
        drawPathDirectionalThreeStopCG(
            in: cg,
            path: foreFill.cgPath,
            stops: [
                (0.0, MeadowSkylightScene.RGB.lerp(atm.foreMeadow, atm.midHillRim, t: isNight ? 0.12 : 0.16), 1.0),
                (0.44, atm.foreMeadow, 1.0),
                (1.0, atm.foreGrass, 1.0)
            ],
            start: CGPoint(x: rect.midX + sunBiasX * 0.8, y: rect.minY + rect.height * 0.72),
            end: CGPoint(x: rect.midX - sunBiasX * 0.6, y: rect.maxY)
        )

        let foreRim = MeadowVectorPaths.hillRimBandPath(in: rect, steps: steps, thicknessNorm: 0.022, vAt: MeadowSkylightScene.foreMeadowV)
        drawPathVerticalGradient(
            in: cg,
            path: foreRim.cgPath,
            topRGB: atm.midHillRim,
            bottomRGB: atm.foreMeadow,
            topAlpha: isNight ? 0.24 : 0.38,
            bottomAlpha: 0.0,
            startY: rect.minY + rect.height * 0.72,
            endY: rect.minY + rect.height * 0.85
        )

        if wash == .streamWater {
            drawWindingStreamCG(in: cg, rect: rect, atm: atm, isNight: isNight, phaseTime: phaseTime, isPlaying: isPlaying)
        }

        if !compactDetail {
            cg.saveGState()
            cg.addPath(foreFill.cgPath)
            cg.clip()
            let foreSwell = MeadowVectorPaths.hillLightSwellPath(
                in: rect,
                steps: 44,
                offsetV: 0.055,
                thicknessNorm: 0.052,
                phase: 0.8,
                vAt: MeadowSkylightScene.foreMeadowV
            )
            drawPathFourStopFadeCG(
                in: cg,
                path: foreSwell.cgPath,
                rgb: atm.midHillRim,
                midAlpha: isNight ? 0.07 : 0.11,
                startY: rect.minY + rect.height * 0.77,
                endY: rect.minY + rect.height * 0.92
            )
            cg.restoreGState()
            drawPrairieGrassLayerCG(in: cg, rect: rect, atm: atm, phaseTime: phaseTime, isPlaying: isPlaying, wash: wash, foreground: false)
        }

        drawMeadowDuoCG(
            in: cg,
            rect: rect,
            atm: atm,
            isNight: isNight,
            isPlaying: isPlaying,
            phaseTime: phaseTime,
            compact: compactDetail,
            audioEnergy: clampedAudio
        )

        if !compactDetail {
            drawPrairieGrassLayerCG(in: cg, rect: rect, atm: atm, phaseTime: phaseTime, isPlaying: isPlaying, wash: wash, foreground: true)
            drawForeFramingReedsCG(in: cg, rect: rect, atm: atm, phaseTime: phaseTime, isPlaying: isPlaying, wash: wash)
            drawDriftSeedsCG(in: cg, rect: rect, atm: atm, phaseTime: phaseTime, isPlaying: isPlaying, wash: wash)
            let fireflyPower = MeadowSkylightScene.fireflyIntensity(forProgress: ebbProgress, style: style)
            if fireflyPower > 0.02 {
                drawFirefliesCG(in: cg, rect: rect, atm: atm, phaseTime: phaseTime, isPlaying: isPlaying, intensity: fireflyPower)
            }
        }

        drawWeatherLightCG(in: cg, rect: rect, atm: atm, isNight: isNight, wash: wash, phaseTime: phaseTime, isPlaying: isPlaying, compact: compactDetail)
    }

    /// Ultra-subtle smooth atmospheric radial porcelain luminescence sheen (replaces scratchy washi lines & baren arcs).
    private static func drawPorcelainAtmosphericSheenCG(
        in cg: CGContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        isNight: Bool
    ) {
        drawEllipticalRadialGlowCG(
            in: cg,
            center: CGPoint(x: rect.minX + rect.width * 0.24, y: rect.minY + rect.height * 0.16),
            rx: rect.width * 0.62,
            ry: rect.height * 0.42,
            angle: -0.15,
            rgb: atm.celestialCore,
            centerAlpha: isNight ? 0.045 : 0.085
        )
        drawEllipticalRadialGlowCG(
            in: cg,
            center: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.48),
            rx: rect.width * 0.74,
            ry: rect.height * 0.24,
            angle: 0,
            rgb: atm.valleyMist,
            centerAlpha: isNight ? 0.065 : 0.12
        )
    }

    /// Soft cohesive multi-lobe volumetric cloud with unified billowing body, shaded underside depth, and gentle sun-directed upper rim sheen.
    private static func drawVolumetricCloudCG(
        in cg: CGContext,
        center: CGPoint,
        width: CGFloat,
        variant: Int,
        alpha: Double,
        celPt: CGPoint,
        atm: MeadowSkylightScene.Atmosphere,
        isNight: Bool,
        stormPulse: Double
    ) {
        let lobes = MeadowVectorPaths.volumetricCloudLobes(width: width, variant: variant)
        let shadeRGB = MeadowSkylightScene.RGB.lerp(atm.cloudBody, atm.farMountain, t: isNight ? 0.36 : 0.24)
        let bodyLightRGB = MeadowSkylightScene.RGB.lerp(atm.cloudBody, atm.cloudRim, t: isNight ? 0.22 : 0.58)
        let rimRGB = MeadowSkylightScene.RGB.lerp(atm.cloudRim, atm.celestialCore, t: isNight ? 0.26 : 0.40)
        let dirX = celPt.x - center.x
        let dirY = celPt.y - center.y
        let mag = max(1.0, hypot(dirX, dirY))
        let sunUX = (dirX / mag) * 0.20
        let sunUY = min(-0.18, (dirY / mag) * 0.20 - 0.16)
        let baseH = width * 0.26

        // 1. Wide atmospheric cloud canopy veil + shaded underside depth
        drawEllipticalRadialGlowCG(
            in: cg,
            center: CGPoint(x: center.x, y: center.y + baseH * 0.24),
            rx: width * 0.62,
            ry: baseH * 0.44,
            angle: 0,
            rgb: shadeRGB,
            centerAlpha: alpha * (isNight ? 0.58 : 0.40)
        )

        // Internal storm glow underneath thunderheads
        if stormPulse > 0.01 {
            drawEllipticalRadialGlowCG(
                in: cg,
                center: CGPoint(x: center.x + width * 0.04, y: center.y + baseH * 0.22),
                rx: width * 0.50,
                ry: baseH * 0.52,
                angle: 0,
                rgb: atm.celestialHalo,
                centerAlpha: stormPulse
            )
        }

        // 2. Cohesive overlapping volumetric body puffs (smooth continuous density, zero separated dark-night dots)
        for lobe in lobes {
            let lpt = CGPoint(x: center.x + lobe.dx, y: center.y + lobe.dy)
            let topCol = MeadowSkylightScene.RGB.lerp(atm.cloudBody, bodyLightRGB, t: lobe.rimLift)
            let midCol = MeadowSkylightScene.RGB.lerp(atm.cloudBody, shadeRGB, t: 0.20)
            let la = alpha * lobe.alphaScale * (isNight ? 0.84 : 0.94)
            drawOffCenterEllipticalPuffCG(
                in: cg,
                center: lpt,
                rx: lobe.rx,
                ry: lobe.ry,
                focalUnitX: sunUX,
                focalUnitY: sunUY,
                stops: [
                    (0.0, topCol, la),
                    (0.58, midCol, la * 0.72),
                    (1.0, shadeRGB, 0.0)
                ]
            )
        }

        // 3. Single unified soft silver-gold upper rim glow grazing the sunlit cloud crest
        let flip: CGFloat = (variant % 2 == 1) ? -1.0 : 1.0
        drawEllipticalRadialGlowCG(
            in: cg,
            center: CGPoint(x: center.x - flip * width * 0.04 + sunUX * width * 0.16, y: center.y - baseH * 0.26),
            rx: width * 0.36,
            ry: baseH * 0.26,
            angle: 0,
            rgb: rimRGB,
            centerAlpha: alpha * (isNight ? 0.24 : 0.44)
        )
    }

    private static func drawWindingStreamCG(
        in cg: CGContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        isNight: Bool,
        phaseTime: Double,
        isPlaying: Bool
    ) {
        let brook = MeadowVectorPaths.streamRibbonPaths(in: rect)
        let topCol = MeadowSkylightScene.RGB.lerp(atm.skyZenith, atm.celestialCore, t: isNight ? 0.24 : 0.34)
        let midCol = MeadowSkylightScene.RGB.lerp(atm.skyMid, atm.distantBay, t: isNight ? 0.32 : 0.22)
        let botCol = MeadowSkylightScene.RGB.lerp(atm.skyMid, atm.celestialCore, t: isNight ? 0.42 : 0.62)

        // Subtle feathered wet-moss bank halo behind the brook
        cg.saveGState()
        cg.addPath(brook.leftBank.cgPath)
        cg.addPath(brook.rightBank.cgPath)
        setStrokeRGB(cg, atm.midHillRim, alpha: isNight ? 0.08 : 0.18)
        cg.setLineWidth(max(1.8, rect.width * 0.0042))
        cg.setLineCap(.round)
        cg.strokePath()
        cg.restoreGState()

        drawPathDirectionalThreeStopCG(
            in: cg,
            path: brook.water.cgPath,
            stops: [
                (0.0, topCol, isNight ? 0.12 : 0.24),
                (0.28, midCol, isNight ? 0.68 : 0.84),
                (1.0, botCol, isNight ? 0.66 : 0.82)
            ],
            start: CGPoint(x: rect.minX + rect.width * 0.34, y: brook.startY),
            end: CGPoint(x: rect.minX + rect.width * 0.42, y: brook.endY)
        )

        // Clipped flowing sunlit caustics & delicate water shimmer ovals inside the brook
        cg.saveGState()
        cg.addPath(brook.water.cgPath)
        cg.clip()
        for idx in 0..<8 {
            let flow = isPlaying ? ((phaseTime * 0.22 + Double(idx) * 0.125).truncatingRemainder(dividingBy: 1.0)) : (0.08 + Double(idx) * 0.12)
            let ry = brook.startY + CGFloat(flow) * (brook.endY - brook.startY)
            let centerU = 0.345 + 0.056 * sin(flow * .pi * 1.35 - 0.5)
            let rx = rect.width * CGFloat(0.020 + flow * 0.036)
            let ryRad = max(1.4, rect.height * CGFloat(0.0055 + flow * 0.0045))
            let cx = rect.minX + CGFloat(centerU) * rect.width
            drawEllipticalRadialGlowCG(
                in: cg,
                center: CGPoint(x: cx, y: ry),
                rx: rx,
                ry: ryRad,
                angle: -0.06,
                rgb: atm.celestialCore,
                centerAlpha: (isNight ? 0.36 : 0.56) * sin(flow * .pi)
            )
        }
        cg.restoreGState()
    }

    /// Sculpted 3D Dehua White-Celadon Porcelain Mie ("咩") & Deep Slate-Indigo Kiln-Glaze Ceramic Mou ("哞").
    private static func drawMeadowDuoCG(
        in cg: CGContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        isNight: Bool,
        isPlaying: Bool,
        phaseTime: Double,
        compact: Bool,
        audioEnergy: Double
    ) {
        let unit = min(rect.width, rect.height) * (compact ? 0.160 : 0.130)
        let sheepU = 0.642
        let cowU = 0.764
        let sheepBaseY = rect.minY + CGFloat(MeadowSkylightScene.foreMeadowV(u: sheepU)) * rect.height + unit * 0.15
        let cowBaseY = rect.minY + CGFloat(MeadowSkylightScene.foreMeadowV(u: cowU)) * rect.height + unit * 0.19
        let sheepX = rect.minX + CGFloat(sheepU) * rect.width
        let cowX = rect.minX + CGFloat(cowU) * rect.width

        let bobSheep = isPlaying ? CGFloat(sin(phaseTime * 2.1)) * unit * 0.030 : 0
        let bobCow = isPlaying ? CGFloat(sin(phaseTime * 1.6 + 1.1)) * unit * 0.022 : 0

        if isPlaying {
            let midDuo = CGPoint(x: (sheepX + cowX) * 0.5, y: min(sheepBaseY, cowBaseY) - unit * 0.45)
            drawRadialGlow(
                in: cg,
                center: midDuo,
                radius: unit * CGFloat(1.42 + audioEnergy * 0.35),
                rgb: atm.celestialCore,
                centerAlpha: isNight ? 0.14 : 0.20
            )
            if !compact {
                for idx in 0..<2 {
                    let prog = ((phaseTime * 0.34 + Double(idx) * 0.5).truncatingRemainder(dividingBy: 1.0))
                    let rad = unit * CGFloat(0.76 + prog * (0.95 + audioEnergy * 0.30))
                    let alpha = (1.0 - prog) * (1.0 - prog) * (isNight ? 0.24 : 0.30)
                    setStrokeRGB(cg, atm.celestialCore, alpha: alpha)
                    cg.setLineWidth(max(0.85, unit * 0.020))
                    cg.setLineCap(.round)
                    cg.addArc(
                        center: CGPoint(x: midDuo.x, y: midDuo.y + unit * 0.10),
                        radius: rad,
                        startAngle: CGFloat(-Double.pi * 0.76),
                        endAngle: CGFloat(-Double.pi * 0.24),
                        clockwise: false
                    )
                    cg.strokePath()
                }
            }
        }

        // Silky radial ground contact shadows (zero hard flat shadow ovals)
        let shadowRGB = MeadowSkylightScene.RGB(hex: 0x051412)
        drawEllipticalRadialGlowCG(
            in: cg,
            center: CGPoint(x: sheepX + unit * 0.02, y: sheepBaseY + unit * 0.01),
            rx: unit * 0.42,
            ry: unit * 0.095,
            angle: 0,
            rgb: shadowRGB,
            centerAlpha: isNight ? 0.52 : 0.30
        )
        drawEllipticalRadialGlowCG(
            in: cg,
            center: CGPoint(x: cowX + unit * 0.02, y: cowBaseY + unit * 0.01),
            rx: unit * 0.48,
            ry: unit * 0.105,
            angle: 0,
            rgb: shadowRGB,
            centerAlpha: isNight ? 0.56 : 0.32
        )

        // 1. Mou (3D Deep Slate-Indigo Kiln-Glaze Ceramic "哞")
        let cy = cowBaseY - unit * 0.39 + bobCow
        let cowHighlight = isNight ? MeadowSkylightScene.RGB(hex: 0x6E8FB0) : MeadowSkylightScene.RGB(hex: 0x7A97B6)
        let cowMid = isNight ? MeadowSkylightScene.RGB(hex: 0x334D70) : MeadowSkylightScene.RGB(hex: 0x3E5A7E)
        let cowDeep = isNight ? MeadowSkylightScene.RGB(hex: 0x111E31) : MeadowSkylightScene.RGB(hex: 0x17273E)
        let cowRimBounce = isNight ? MeadowSkylightScene.RGB(hex: 0x7AD4C2) : MeadowSkylightScene.RGB(hex: 0xCBE7DF)
        let cowRect = CGRect(x: cowX - unit * 0.36, y: cy - unit * 0.28, width: unit * 0.72, height: unit * 0.59)
        let cowPath = CGPath(roundedRect: cowRect, cornerWidth: unit * 0.29, cornerHeight: unit * 0.29, transform: nil)

        // Sculpted 3D radial ears
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            cg.saveGState()
            cg.translateBy(x: cowX + sx * unit * 0.33, y: cy - unit * 0.13)
            cg.rotate(by: sx * 0.38)
            let earRect = CGRect(x: -unit * 0.095, y: -unit * 0.048, width: unit * 0.19, height: unit * 0.096)
            drawPathRadialSphereCG(
                in: cg,
                path: CGPath(ellipseIn: earRect, transform: nil),
                focal: CGPoint(x: -unit * 0.03, y: -unit * 0.02),
                center: .zero,
                radius: unit * 0.11,
                stops: [(0.0, cowMid, 1.0), (1.0, cowDeep, 1.0)]
            )
            cg.restoreGState()
        }

        // Sculpted luminous porcelain-ivory crescent horns
        let hornHi = MeadowSkylightScene.RGB(hex: 0xEAF3F0)
        let hornMid = MeadowSkylightScene.RGB(hex: 0xD2E4DE)
        let hornShade = MeadowSkylightScene.RGB(hex: 0x93ADA7)
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            let hp = MeadowVectorPaths.sculptedCowHornPath(centerX: cowX, centerY: cy, unit: unit, side: sx)
            drawPathDirectionalThreeStopCG(
                in: cg,
                path: hp.cgPath,
                stops: [(0.0, hornHi, 1.0), (0.55, hornMid, 1.0), (1.0, hornShade, 1.0)],
                start: CGPoint(x: cowX + sx * unit * 0.28, y: cy - unit * 0.44),
                end: CGPoint(x: cowX + sx * unit * 0.14, y: cy - unit * 0.21)
            )
        }

        // 3D off-center radial-shaded indigo ceramic dome + clearcoat specular crescent + cool rim bounce + muzzle AO
        drawPathRadialSphereCG(
            in: cg,
            path: cowPath,
            focal: CGPoint(x: cowX - unit * 0.14, y: cy - unit * 0.14),
            center: CGPoint(x: cowX, y: cy + unit * 0.02),
            radius: unit * 0.48,
            stops: [(0.0, cowHighlight, 1.0), (0.48, cowMid, 1.0), (1.0, cowDeep, 1.0)]
        )
        cg.saveGState()
        cg.addPath(cowPath)
        cg.clip()
        // Glossy top-left porcelain clearcoat specular crescent
        drawEllipticalRadialGlowCG(
            in: cg,
            center: CGPoint(x: cowX - unit * 0.13, y: cy - unit * 0.16),
            rx: unit * 0.17,
            ry: unit * 0.075,
            angle: -0.34,
            rgb: MeadowSkylightScene.RGB(hex: 0xE8F3F1),
            centerAlpha: isNight ? 0.18 : 0.24
        )
        // Cool lower-right rim reflection
        drawEllipticalRadialGlowCG(
            in: cg,
            center: CGPoint(x: cowX + unit * 0.26, y: cy + unit * 0.20),
            rx: unit * 0.22,
            ry: unit * 0.14,
            angle: -0.45,
            rgb: cowRimBounce,
            centerAlpha: isNight ? 0.16 : 0.22
        )
        // Soft ambient occlusion underneath sculpted muzzle
        drawEllipticalRadialGlowCG(
            in: cg,
            center: CGPoint(x: cowX + unit * 0.01, y: cy + unit * 0.17),
            rx: unit * 0.24,
            ry: unit * 0.11,
            angle: 0,
            rgb: MeadowSkylightScene.RGB(hex: 0x0B1522),
            centerAlpha: 0.42
        )
        cg.restoreGState()

        // Satin Dehua celadon-white sculpted muzzle
        let muzzleRect = CGRect(x: cowX - unit * 0.205, y: cy + unit * 0.018, width: unit * 0.41, height: unit * 0.215)
        let muzzlePath = CGPath(ellipseIn: muzzleRect, transform: nil)
        drawPathRadialSphereCG(
            in: cg,
            path: muzzlePath,
            focal: CGPoint(x: cowX - unit * 0.06, y: cy + unit * 0.06),
            center: CGPoint(x: cowX, y: cy + unit * 0.125),
            radius: unit * 0.24,
            stops: [
                (0.0, MeadowSkylightScene.RGB(hex: isNight ? 0xD6E7E2 : 0xEBF4F1), 0.99),
                (0.55, MeadowSkylightScene.RGB(hex: isNight ? 0xB8D2CB : 0xD5E7E1), 0.98),
                (1.0, MeadowSkylightScene.RGB(hex: isNight ? 0x89A59F : 0xABC5BE), 0.98)
            ]
        )

        // 2. Mie (3D Dehua White-Celadon Porcelain "咩")
        let sy = sheepBaseY - unit * 0.37 + bobSheep
        let woolHi = isNight ? MeadowSkylightScene.RGB(hex: 0xDDEEE8) : MeadowSkylightScene.RGB(hex: 0xEDF6F3)
        let woolMid = isNight ? MeadowSkylightScene.RGB(hex: 0xC0DAD2) : MeadowSkylightScene.RGB(hex: 0xDAEBE5)
        let woolShade = isNight ? MeadowSkylightScene.RGB(hex: 0x799D96) : MeadowSkylightScene.RGB(hex: 0xA8C6BE)

        // Sculpted warm-amber gold curved horns (no black border!)
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            let shp = MeadowVectorPaths.sculptedSheepHornPath(centerX: sheepX, centerY: sy, unit: unit, side: sx)
            drawPathDirectionalThreeStopCG(
                in: cg,
                path: shp.cgPath,
                stops: [
                    (0.0, MeadowSkylightScene.RGB(hex: 0xF4DC9F), 1.0),
                    (0.48, MeadowSkylightScene.RGB(hex: 0xDE9B3C), 1.0),
                    (1.0, MeadowSkylightScene.RGB(hex: 0xA86014), 1.0)
                ],
                start: CGPoint(x: sheepX + sx * unit * 0.16, y: sy - unit * 0.42),
                end: CGPoint(x: sheepX + sx * unit * 0.28, y: sy - unit * 0.18)
            )
            if !compact {
                setStrokeRGB(cg, MeadowSkylightScene.RGB(hex: 0xFBF2D6), alpha: 0.48)
                cg.setLineWidth(max(0.7, unit * 0.018))
                cg.setLineCap(.round)
                cg.move(to: CGPoint(x: sheepX + sx * unit * 0.125, y: sy - unit * 0.285))
                cg.addQuadCurve(
                    to: CGPoint(x: sheepX + sx * unit * 0.275, y: sy - unit * 0.235),
                    control: CGPoint(x: sheepX + sx * unit * 0.235, y: sy - unit * 0.395)
                )
                cg.strokePath()
            }
        }

        // Overlapping 3D volumetric Dehua porcelain cloud-wool puffs (individually radial-shaded for true depth)
        let woolLobes: [CGRect] = [
            CGRect(x: sheepX - unit * 0.32, y: sy - unit * 0.16, width: unit * 0.38, height: unit * 0.38),
            CGRect(x: sheepX - unit * 0.06, y: sy - unit * 0.16, width: unit * 0.38, height: unit * 0.38),
            CGRect(x: sheepX - unit * 0.29, y: sy - unit * 0.08, width: unit * 0.58, height: unit * 0.42),
            CGRect(x: sheepX - unit * 0.25, y: sy - unit * 0.32, width: unit * 0.50, height: unit * 0.42)
        ]
        for lobeRect in woolLobes {
            let lCenter = CGPoint(x: lobeRect.midX, y: lobeRect.midY)
            let lFocal = CGPoint(x: lCenter.x - lobeRect.width * 0.22, y: lCenter.y - lobeRect.height * 0.24)
            drawPathRadialSphereCG(
                in: cg,
                path: CGPath(ellipseIn: lobeRect, transform: nil),
                focal: lFocal,
                center: lCenter,
                radius: max(lobeRect.width, lobeRect.height) * 0.62,
                stops: [(0.0, woolHi, 1.0), (0.54, woolMid, 1.0), (1.0, woolShade, 1.0)]
            )
        }

        // Soft ambient occlusion crease beneath wool crown framing the recessed porcelain face
        drawEllipticalRadialGlowCG(
            in: cg,
            center: CGPoint(x: sheepX, y: sy + unit * 0.005),
            rx: unit * 0.215,
            ry: unit * 0.165,
            angle: 0,
            rgb: MeadowSkylightScene.RGB(hex: 0x7AA39B),
            centerAlpha: isNight ? 0.34 : 0.28
        )

        // Recessed Dehua porcelain face with subtle upper-brow AO
        let faceRect = CGRect(x: sheepX - unit * 0.175, y: sy - unit * 0.118, width: unit * 0.35, height: unit * 0.27)
        let facePath = CGPath(ellipseIn: faceRect, transform: nil)
        drawPathRadialSphereCG(
            in: cg,
            path: facePath,
            focal: CGPoint(x: sheepX - unit * 0.05, y: sy - unit * 0.03),
            center: CGPoint(x: sheepX, y: sy + unit * 0.015),
            radius: unit * 0.22,
            stops: [
                (0.0, MeadowSkylightScene.RGB(hex: isNight ? 0xD4E6E1 : 0xE8F3EF), 1.0),
                (0.58, MeadowSkylightScene.RGB(hex: isNight ? 0xB9D3CC : 0xD4E6E0), 1.0),
                (1.0, MeadowSkylightScene.RGB(hex: isNight ? 0x8FAEA6 : 0xB2CBC3), 1.0)
            ]
        )

        // Sculpted outer porcelain ears with translucent rose-porcelain inner ears
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            cg.saveGState()
            cg.translateBy(x: sheepX + sx * unit * 0.23, y: sy - unit * 0.078)
            cg.rotate(by: sx * 0.42)
            let outerEarRect = CGRect(x: -unit * 0.078, y: -unit * 0.038, width: unit * 0.156, height: unit * 0.076)
            drawPathRadialSphereCG(
                in: cg,
                path: CGPath(ellipseIn: outerEarRect, transform: nil),
                focal: CGPoint(x: -unit * 0.02, y: -unit * 0.015),
                center: .zero,
                radius: unit * 0.095,
                stops: [(0.0, woolMid, 0.98), (1.0, woolShade, 0.98)]
            )
            drawEllipticalRadialGlowCG(
                in: cg,
                center: .zero,
                rx: unit * 0.052,
                ry: unit * 0.024,
                angle: 0,
                rgb: MeadowSkylightScene.RGB(hex: isNight ? 0xB88B83 : 0xEEBEB2),
                centerAlpha: isNight ? 0.62 : 0.72
            )
            cg.restoreGState()
        }

        if !compact {
            // Silky top-left porcelain clearcoat bloom on Mie's wool crown
            drawEllipticalRadialGlowCG(
                in: cg,
                center: CGPoint(x: sheepX - unit * 0.09, y: sy - unit * 0.24),
                rx: unit * 0.13,
                ry: unit * 0.055,
                angle: -0.22,
                rgb: MeadowSkylightScene.RGB(hex: 0xF5FBF8),
                centerAlpha: isNight ? 0.22 : 0.34
            )

            // Ultra-soft translucent radial rose cheek glow (zero flat blush circles)
            let blushRGB = MeadowSkylightScene.RGB(hex: isNight ? 0xC98D82 : 0xECA89A)
            for side in [-1.0, 1.0] {
                let sx = CGFloat(side)
                drawEllipticalRadialGlowCG(
                    in: cg,
                    center: CGPoint(x: sheepX + sx * unit * 0.114, y: sy + unit * 0.034),
                    rx: unit * 0.056,
                    ry: unit * 0.034,
                    angle: 0,
                    rgb: blushRGB,
                    centerAlpha: isNight ? 0.18 : 0.26
                )
                drawEllipticalRadialGlowCG(
                    in: cg,
                    center: CGPoint(x: cowX + sx * unit * 0.152, y: cy - unit * 0.018),
                    rx: unit * 0.054,
                    ry: unit * 0.032,
                    angle: 0,
                    rgb: blushRGB,
                    centerAlpha: isNight ? 0.15 : 0.22
                )
            }

            // Expressive obsidian-glaze eyes with dual specular catchlights
            let eyeDeep = MeadowSkylightScene.RGB(hex: 0x0C1A18)
            let eyeMid = MeadowSkylightScene.RGB(hex: 0x203835)
            let er = max(1.15, unit * 0.039)
            let catchR = max(0.55, er * 0.36)
            let subCatchR = max(0.35, er * 0.18)
            let mieBlink = isPlaying ? MeadowSkylightScene.blinkFactor(at: phaseTime, period: 4.8, phaseOffset: 0.0) : 1.0
            let mouBlink = isPlaying ? MeadowSkylightScene.blinkFactor(at: phaseTime, period: 5.7, phaseOffset: 2.3) : 1.0

            for side in [-1.0, 1.0] {
                let sx = CGFloat(side)
                let ex = sheepX + sx * unit * 0.086
                let ey = sy - unit * 0.008
                if mieBlink < 0.35 {
                    setStrokeRGB(cg, eyeDeep, alpha: 0.86)
                    cg.setLineWidth(max(1.0, unit * 0.032))
                    cg.setLineCap(.round)
                    cg.move(to: CGPoint(x: ex - er * 1.1, y: ey + er * 0.15))
                    cg.addQuadCurve(to: CGPoint(x: ex + er * 1.1, y: ey + er * 0.15), control: CGPoint(x: ex, y: ey - er * 0.95))
                    cg.strokePath()
                } else {
                    drawPathRadialSphereCG(
                        in: cg,
                        path: CGPath(ellipseIn: CGRect(x: ex - er, y: ey - er, width: er * 2, height: er * 2), transform: nil),
                        focal: CGPoint(x: ex - er * 0.25, y: ey - er * 0.25),
                        center: CGPoint(x: ex, y: ey),
                        radius: er * 1.1,
                        stops: [(0.0, eyeMid, 0.96), (1.0, eyeDeep, 0.98)]
                    )
                    setFillRGB(cg, MeadowSkylightScene.RGB(hex: 0xFFFFFF), alpha: 0.95)
                    cg.fillEllipse(in: CGRect(x: ex - er * 0.34 - catchR, y: ey - er * 0.34 - catchR, width: catchR * 2, height: catchR * 2))
                    setFillRGB(cg, MeadowSkylightScene.RGB(hex: 0xD8F2EC), alpha: 0.65)
                    cg.fillEllipse(in: CGRect(x: ex + er * 0.30 - subCatchR, y: ey + er * 0.30 - subCatchR, width: subCatchR * 2, height: subCatchR * 2))
                }

                let cex = cowX + sx * unit * 0.106
                let cey = cy - unit * 0.080
                if mouBlink < 0.35 {
                    setStrokeRGB(cg, MeadowSkylightScene.RGB(hex: 0xEAF3F0), alpha: 0.88)
                    cg.setLineWidth(max(1.0, unit * 0.032))
                    cg.setLineCap(.round)
                    cg.move(to: CGPoint(x: cex - er * 1.1, y: cey))
                    cg.addQuadCurve(to: CGPoint(x: cex + er * 1.1, y: cey), control: CGPoint(x: cex, y: cey + er * 0.85))
                    cg.strokePath()
                } else {
                    drawRadialGlow(in: cg, center: CGPoint(x: cex, y: cey), radius: er * 1.55, rgb: MeadowSkylightScene.RGB(hex: 0xD8F0EA), centerAlpha: isNight ? 0.55 : 0.22)
                    drawPathRadialSphereCG(
                        in: cg,
                        path: CGPath(ellipseIn: CGRect(x: cex - er, y: cey - er, width: er * 2, height: er * 2), transform: nil),
                        focal: CGPoint(x: cex - er * 0.25, y: cey - er * 0.25),
                        center: CGPoint(x: cex, y: cey),
                        radius: er * 1.1,
                        stops: [(0.0, eyeMid, 0.96), (1.0, eyeDeep, 0.98)]
                    )
                    setFillRGB(cg, MeadowSkylightScene.RGB(hex: 0xFFFFFF), alpha: 0.96)
                    cg.fillEllipse(in: CGRect(x: cex - er * 0.34 - catchR, y: cey - er * 0.34 - catchR, width: catchR * 2, height: catchR * 2))
                    setFillRGB(cg, MeadowSkylightScene.RGB(hex: 0xD8F2EC), alpha: 0.65)
                    cg.fillEllipse(in: CGRect(x: cex + er * 0.30 - subCatchR, y: cey + er * 0.30 - subCatchR, width: subCatchR * 2, height: subCatchR * 2))
                }

                // Soft recessed nostrils on Mou's porcelain muzzle
                setFillRGB(cg, MeadowSkylightScene.RGB(hex: 0x627F7A), alpha: 0.52)
                let nr = max(0.75, er * 0.52)
                cg.fillEllipse(in: CGRect(x: cowX + sx * unit * 0.066 - nr, y: cy + unit * 0.110 - nr * 0.8, width: nr * 2, height: nr * 1.6))
            }

            setStrokeRGB(cg, MeadowSkylightScene.RGB(hex: 0x5C7771), alpha: 0.58)
            cg.setLineWidth(max(0.78, unit * 0.022))
            cg.setLineCap(.round)
            cg.move(to: CGPoint(x: sheepX - unit * 0.025, y: sy + unit * 0.046))
            cg.addQuadCurve(to: CGPoint(x: sheepX + unit * 0.025, y: sy + unit * 0.046), control: CGPoint(x: sheepX, y: sy + unit * 0.066))
            cg.strokePath()
        }
    }

    private static func drawFirefliesCG(
        in cg: CGContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        phaseTime: Double,
        isPlaying: Bool,
        intensity: Double
    ) {
        for ff in MeadowSkylightScene.deterministicFireflies {
            let driftX = isPlaying ? CGFloat(sin(phaseTime * ff.speed + ff.phase) * 0.018) : 0
            let driftY = isPlaying ? CGFloat(cos(phaseTime * ff.speed * 0.8 + ff.phase) * 0.014) : 0
            let baseV = CGFloat(MeadowSkylightScene.foreMeadowV(u: Double(ff.u))) - ff.liftV
            let pt = CGPoint(x: rect.minX + (ff.u + driftX) * rect.width, y: rect.minY + (baseV + driftY) * rect.height)
            let pulse = isPlaying ? (0.45 + 0.55 * (0.5 + 0.5 * sin(phaseTime * 1.45 + ff.phase * 1.7))) : 0.72
            let alpha = intensity * pulse
            let haloR = max(3.6, rect.width * 0.0125)
            let coreR = max(1.15, rect.width * 0.0028)
            drawRadialGlow(in: cg, center: pt, radius: haloR, rgb: atm.celestialHalo, centerAlpha: alpha * 0.46)
            setFillRGB(cg, atm.celestialCore, alpha: alpha * 0.95)
            cg.fillEllipse(in: CGRect(x: pt.x - coreR, y: pt.y - coreR, width: coreR * 2, height: coreR * 2))
        }
    }

    /// Dense smooth gradient-shaded prairie blades with backlit tips & feathered panicle puffs (ZERO aliased outline strokes!).
    private static func drawPrairieGrassLayerCG(
        in cg: CGContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        phaseTime: Double,
        isPlaying: Bool,
        wash: TidestoneWashDescriptor,
        foreground: Bool
    ) {
        let baseRGB = foreground ? atm.foreGrass : atm.foreMeadow
        let midRGB = foreground
            ? MeadowSkylightScene.RGB.lerp(atm.foreGrass, atm.foreMeadow, t: 0.55)
            : MeadowSkylightScene.RGB.lerp(atm.foreMeadow, atm.midHill, t: 0.45)
        let tipRGB = MeadowSkylightScene.RGB.lerp(atm.midHillRim, atm.celestialCore, t: foreground ? 0.36 : 0.24)
        let plumeRGB = MeadowSkylightScene.RGB.lerp(atm.midHillRim, atm.celestialCore, t: 0.62)
        let baseHalfW = max(0.95, rect.width * (foreground ? 0.0025 : 0.0018))

        var bladesPath = Path()
        var plumesPath = Path()
        var paniclePuffs: [(pt: CGPoint, rx: CGFloat, ry: CGFloat, angle: CGFloat)] = []

        for blade in MeadowSkylightScene.deterministicPrairieBlades where blade.isForeground == foreground {
            let gust = MeadowSkylightScene.windDepression(u: blade.u, phaseTime: phaseTime, isPlaying: isPlaying, wash: wash)
            let flutter = isPlaying ? sin(phaseTime * 2.1 + blade.phaseOffset) * 0.06 : 0.0
            let bend = blade.naturalLean + gust * 0.58 + flutter
            let baseV = MeadowSkylightScene.foreMeadowV(u: blade.u) + blade.depthOffsetV
            let bx = rect.minX + CGFloat(blade.u) * rect.width
            let by = rect.minY + CGFloat(baseV) * rect.height
            let h = rect.height * CGFloat(blade.heightNorm * (1.0 - gust * 0.26))
            let tipX = bx + h * CGFloat(bend)
            let tipY = by - h * CGFloat(max(0.42, 1.0 - gust * 0.34))
            let ctrlX = bx + h * CGFloat(bend * 0.36)
            let ctrlY = by - h * 0.62

            MeadowVectorPaths.appendTaperedBlade(
                to: &bladesPath,
                bx: bx,
                by: by,
                ctrlX: ctrlX,
                ctrlY: ctrlY,
                tipX: tipX,
                tipY: tipY,
                baseHalfW: baseHalfW
            )

            if blade.hasReedPlume {
                let pLen = max(4.2, h * 0.25)
                MeadowVectorPaths.appendFeatheryPanicle(
                    to: &plumesPath,
                    tipX: tipX,
                    tipY: tipY,
                    ctrlX: ctrlX,
                    ctrlY: ctrlY,
                    plumeLen: pLen
                )
                let ang = atan2(tipY - ctrlY, tipX - ctrlX)
                let puffCenter = CGPoint(x: tipX + cos(ang) * pLen * 0.36, y: tipY + sin(ang) * pLen * 0.36)
                paniclePuffs.append((pt: puffCenter, rx: pLen * 0.72, ry: pLen * 0.30, angle: ang))
            }
        }

        // Smooth 3-stop backlit gradient across all grass blades (ZERO hard outline strokes!)
        let bladeAlpha: Double = foreground ? 0.90 : 0.62
        drawPathDirectionalThreeStopCG(
            in: cg,
            path: bladesPath.cgPath,
            stops: [
                (0.0, tipRGB, bladeAlpha),
                (0.42, midRGB, bladeAlpha),
                (1.0, baseRGB, bladeAlpha)
            ],
            start: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.64),
            end: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.96)
        )

        // Delicate feathered sunlit panicle puffs + whisper-fine backlit wisps
        for puff in paniclePuffs {
            drawEllipticalRadialGlowCG(
                in: cg,
                center: puff.pt,
                rx: puff.rx,
                ry: puff.ry,
                angle: puff.angle,
                rgb: plumeRGB,
                centerAlpha: foreground ? 0.42 : 0.26
            )
        }
        cg.addPath(plumesPath.cgPath)
        setStrokeRGB(cg, plumeRGB, alpha: foreground ? 0.56 : 0.34)
        cg.setLineWidth(max(0.65, rect.width * 0.0011))
        cg.setLineCap(.round)
        cg.strokePath()
    }

    private static func drawForeFramingReedsCG(
        in cg: CGContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        phaseTime: Double,
        isPlaying: Bool,
        wash: TidestoneWashDescriptor
    ) {
        let deepRGB = MeadowSkylightScene.RGB.lerp(atm.foreGrass, MeadowSkylightScene.RGB(hex: 0x051412), t: 0.45)
        let tipRGB = MeadowSkylightScene.RGB.lerp(atm.foreMeadow, atm.midHillRim, t: 0.28)
        let baseHalfW = max(1.6, rect.width * 0.0044)
        var path = Path()
        for reed in MeadowSkylightScene.deterministicForeFramingReeds {
            let gust = MeadowSkylightScene.windDepression(u: reed.u, phaseTime: phaseTime, isPlaying: isPlaying, wash: wash)
            let sway = isPlaying ? sin(phaseTime * 1.7 + reed.phase) * 0.05 : 0.0
            let dir: Double = reed.u < 0.5 ? 1.0 : -0.65
            let bend = (reed.lean + gust * 0.36 + sway) * dir
            let bx = rect.minX + CGFloat(reed.u) * rect.width
            let by = rect.maxY + rect.height * 0.015
            let h = rect.height * CGFloat(reed.heightNorm)
            let tipX = bx + h * CGFloat(bend)
            let tipY = by - h
            let ctrlX = bx + h * CGFloat(bend * 0.38)
            let ctrlY = by - h * 0.58
            MeadowVectorPaths.appendTaperedBlade(
                to: &path,
                bx: bx,
                by: by,
                ctrlX: ctrlX,
                ctrlY: ctrlY,
                tipX: tipX,
                tipY: tipY,
                baseHalfW: baseHalfW
            )
        }
        drawPathVerticalGradient(
            in: cg,
            path: path.cgPath,
            topRGB: tipRGB,
            bottomRGB: deepRGB,
            topAlpha: 0.44,
            bottomAlpha: 0.62,
            startY: rect.minY + rect.height * 0.80,
            endY: rect.maxY
        )
    }

    private static func drawDriftSeedsCG(
        in cg: CGContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        phaseTime: Double,
        isPlaying: Bool,
        wash: TidestoneWashDescriptor
    ) {
        let speedBoost: Double = (wash == .breezePink) ? 1.85 : 1.0
        for seed in MeadowSkylightScene.deterministicDriftSeeds {
            let travel = isPlaying ? (phaseTime * seed.speed * speedBoost) : 0.0
            let u = (seed.u + travel).truncatingRemainder(dividingBy: 1.08) - 0.04
            let v = seed.v + (isPlaying ? sin(phaseTime * 0.85 + seed.phase) * 0.022 : 0.0)
            let pt = CGPoint(x: rect.minX + CGFloat(u) * rect.width, y: rect.minY + CGFloat(v) * rect.height)
            let r = max(0.95, seed.size * (rect.width / 460.0))
            drawRadialGlow(in: cg, center: pt, radius: r * 3.4, rgb: atm.celestialCore, centerAlpha: wash == .breezePink ? 0.38 : 0.24)
            setFillRGB(cg, atm.celestialCore, alpha: wash == .breezePink ? 0.78 : 0.56)
            cg.fillEllipse(in: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2))
            setStrokeRGB(cg, atm.celestialCore, alpha: wash == .breezePink ? 0.36 : 0.22)
            cg.setLineWidth(max(0.55, r * 0.42))
            cg.setLineCap(.round)
            cg.move(to: CGPoint(x: pt.x - r * (wash == .breezePink ? 3.4 : 2.2), y: pt.y + r * 0.9))
            cg.addLine(to: pt)
            cg.strokePath()
        }
    }

    private static func drawWeatherLightCG(
        in cg: CGContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        isNight: Bool,
        wash: TidestoneWashDescriptor,
        phaseTime: Double,
        isPlaying: Bool,
        compact: Bool
    ) {
        switch wash {
        case .rainBrown, .distantThunder:
            let isStorm = (wash == .distantThunder)
            if isStorm {
                // Soft under-cloud volumetric sheet-lightning bloom (zero rectangular flash!)
                let flash = isPlaying ? (0.09 + pow(max(0.0, sin(phaseTime * 0.62)), 5.0) * 0.24) : 0.11
                drawEllipticalRadialGlowCG(
                    in: cg,
                    center: CGPoint(x: rect.minX + rect.width * 0.56, y: rect.minY + rect.height * 0.28),
                    rx: rect.width * 0.52,
                    ry: rect.height * 0.26,
                    angle: -0.05,
                    rgb: atm.celestialHalo,
                    centerAlpha: flash
                )
            }
            // Dual-depth silky tapered raindrop streaks (zero blunt stick lines)
            let count = compact ? 20 : 48
            let slant: CGFloat = isStorm ? -0.34 : -0.20
            var backRain = Path()
            var foreRain = Path()
            for i in 0..<count {
                let isFore = (i % 3 == 0)
                let seed = Double(i) * 1.6180339
                let ux = (seed * 0.73).truncatingRemainder(dividingBy: 0.94) + 0.03
                let speed = isPlaying ? (phaseTime * (0.34 + Double(i % 5) * 0.06)) : 0.0
                let vy = (seed * 1.9 + speed).truncatingRemainder(dividingBy: 0.88)
                let start = CGPoint(x: rect.minX + CGFloat(ux) * rect.width, y: rect.minY + CGFloat(vy) * rect.height)
                let len = rect.height * (isFore ? 0.068 : 0.046)
                let end = CGPoint(x: start.x + len * slant, y: start.y + len)
                if isFore {
                    MeadowVectorPaths.appendTaperedRainStreak(to: &foreRain, start: start, end: end, maxHalfWidth: max(0.75, rect.width * 0.0014))
                } else {
                    MeadowVectorPaths.appendTaperedRainStreak(to: &backRain, start: start, end: end, maxHalfWidth: max(0.55, rect.width * 0.00095))
                }
            }
            cg.addPath(backRain.cgPath)
            setFillRGB(cg, atm.celestialCore, alpha: isNight ? 0.24 : 0.34)
            cg.fillPath()
            cg.addPath(foreRain.cgPath)
            setFillRGB(cg, atm.celestialCore, alpha: isNight ? 0.44 : 0.56)
            cg.fillPath()

            // Soft concentric feathered wet-meadow raindrop ripples
            if !compact {
                for rip in MeadowSkylightScene.deterministicRainRipples {
                    let cyc = isPlaying ? ((phaseTime * 0.45 + rip.phase).truncatingRemainder(dividingBy: 1.0)) : ((rip.phase * 0.27).truncatingRemainder(dividingBy: 0.75) + 0.2)
                    let rx = rect.width * 0.019 * rip.scale * CGFloat(0.45 + cyc * 0.90)
                    let ry = rx * 0.34
                    let cx = rect.minX + CGFloat(rip.u) * rect.width
                    let cy = rect.minY + CGFloat(rip.v) * rect.height
                    let alpha = (1.0 - cyc) * (1.0 - cyc * 0.4) * (isNight ? 0.26 : 0.36)
                    drawEllipticalRadialGlowCG(in: cg, center: CGPoint(x: cx, y: cy), rx: rx * 1.28, ry: ry * 1.28, angle: 0, rgb: atm.celestialCore, centerAlpha: alpha * 0.34)
                    setStrokeRGB(cg, atm.celestialCore, alpha: alpha * 0.68)
                    cg.setLineWidth(max(0.55, rect.width * 0.00085))
                    cg.strokeEllipse(in: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2))
                }
            }

        case .breezePink:
            // Feathered tapered wind-stream ribbons dissolving gracefully at both tips
            let bandCount = compact ? 3 : 5
            for band in 0..<bandCount {
                let baseY = rect.minY + rect.height * CGFloat(0.20 + Double(band) * 0.13)
                let shift = isPlaying ? (phaseTime * (0.14 + Double(band) * 0.02) + Double(band) * 0.27).truncatingRemainder(dividingBy: 1.0) : (Double(band) * 0.19)
                let startU = shift * 0.42 + 0.03
                let spanU = 0.48
                let hw = max(1.1, rect.height * (band % 2 == 0 ? 0.0044 : 0.0032))
                let ribbon = MeadowVectorPaths.featheredWindRibbonPath(
                    in: rect,
                    baseY: baseY,
                    startU: startU,
                    spanU: spanU,
                    phaseTime: isPlaying ? phaseTime : 0.0,
                    band: band,
                    maxHalfWidth: hw
                )
                drawPathHorizontalFadeCG(
                    in: cg,
                    path: ribbon.cgPath,
                    rgb: atm.celestialCore,
                    midAlpha: isNight ? 0.28 : 0.42,
                    startX: rect.minX + CGFloat(startU) * rect.width,
                    endX: rect.minX + CGFloat(startU + spanU) * rect.width
                )
            }

        case .mistWhite:
            // 4 multi-plane feathered volumetric mountain fog ribbons (0.0 -> alpha -> alpha*0.72 -> 0.0)
            let planes: [(v: Double, thick: Double, alphaDay: Double, alphaNight: Double, ph: Double)] = compact
                ? [(0.54, 0.085, 0.44, 0.30, 0.4), (0.76, 0.095, 0.38, 0.26, 2.1)]
                : [
                    (0.45, 0.075, 0.38, 0.24, 0.2),
                    (0.56, 0.098, 0.50, 0.34, 1.5),
                    (0.69, 0.092, 0.44, 0.30, 2.8),
                    (0.83, 0.085, 0.34, 0.22, 4.1)
                ]
            for pl in planes {
                let ph = pl.ph + (isPlaying ? phaseTime * 0.32 : 0.0)
                let fog = MeadowVectorPaths.fogRibbonPath(in: rect, baseV: pl.v, thicknessNorm: pl.thick, phase: ph)
                let alpha = isNight ? pl.alphaNight : pl.alphaDay
                drawPathFourStopFadeCG(
                    in: cg,
                    path: fog.cgPath,
                    rgb: MeadowSkylightScene.RGB.lerp(atm.valleyMist, atm.celestialCore, t: 0.48),
                    midAlpha: alpha,
                    startY: rect.minY + CGFloat(pl.v - pl.thick * 0.62) * rect.height,
                    endY: rect.minY + CGFloat(pl.v + pl.thick * 0.62) * rect.height
                )
            }

        case .streamWater, .kilnOvertone:
            let count = compact ? 6 : 14
            for i in 0..<count {
                let seed = Double(i) * 2.39996
                let driftX = isPlaying ? sin(phaseTime * 0.42 + seed) * 0.028 : 0.0
                let ux = abs((seed * 0.61 + driftX).truncatingRemainder(dividingBy: 0.88)) + 0.06
                let vy = 0.42 + abs((seed * 0.37).truncatingRemainder(dividingBy: 0.36))
                let pt = CGPoint(x: rect.minX + CGFloat(ux) * rect.width, y: rect.minY + CGFloat(vy) * rect.height)
                let r = max(1.0, rect.width * 0.0024)
                drawRadialGlow(in: cg, center: pt, radius: r * 3.8, rgb: atm.celestialCore, centerAlpha: isNight ? 0.26 : 0.34)
                setFillRGB(cg, atm.celestialCore, alpha: isNight ? 0.42 : 0.56)
                cg.fillEllipse(in: CGRect(x: pt.x - r * 0.65, y: pt.y - r * 0.65, width: r * 1.3, height: r * 1.3))
            }
        }
    }

    private static func drawThreeStopSky(
        in cg: CGContext,
        rect: CGRect,
        top: MeadowSkylightScene.RGB,
        mid: MeadowSkylightScene.RGB,
        bottom: MeadowSkylightScene.RGB
    ) {
        let cs = CGColorSpaceCreateDeviceRGB()
        let midLow = MeadowSkylightScene.RGB.lerp(mid, bottom, t: 0.52)
        let colors = [
            CGColor(colorSpace: cs, components: [top.r, top.g, top.b, 1.0]),
            CGColor(colorSpace: cs, components: [mid.r, mid.g, mid.b, 1.0]),
            CGColor(colorSpace: cs, components: [midLow.r, midLow.g, midLow.b, 1.0]),
            CGColor(colorSpace: cs, components: [bottom.r, bottom.g, bottom.b, 1.0])
        ].compactMap { $0 }
        if colors.count == 4, let grad = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: [0.0, 0.38, 0.66, 0.88]) {
            cg.drawLinearGradient(
                grad,
                start: CGPoint(x: rect.midX, y: rect.minY),
                end: CGPoint(x: rect.midX, y: rect.maxY),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }
    }

    private static func drawRadialGlow(
        in cg: CGContext,
        center: CGPoint,
        radius: CGFloat,
        rgb: MeadowSkylightScene.RGB,
        centerAlpha: Double
    ) {
        guard radius > 0.5, centerAlpha > 0.002 else { return }
        let cs = CGColorSpaceCreateDeviceRGB()
        let c0 = CGColor(colorSpace: cs, components: [rgb.r, rgb.g, rgb.b, centerAlpha])
        let c1 = CGColor(colorSpace: cs, components: [rgb.r, rgb.g, rgb.b, centerAlpha * 0.36])
        let c2 = CGColor(colorSpace: cs, components: [rgb.r, rgb.g, rgb.b, 0.0])
        let arr = [c0, c1, c2].compactMap { $0 }
        guard arr.count == 3, let grad = CGGradient(colorsSpace: cs, colors: arr as CFArray, locations: [0.0, 0.48, 1.0]) else { return }
        cg.drawRadialGradient(
            grad,
            startCenter: center,
            startRadius: 0,
            endCenter: center,
            endRadius: radius,
            options: []
        )
    }

    private static func drawEllipticalRadialGlowCG(
        in cg: CGContext,
        center: CGPoint,
        rx: CGFloat,
        ry: CGFloat,
        angle: CGFloat,
        rgb: MeadowSkylightScene.RGB,
        centerAlpha: Double
    ) {
        guard rx > 0.5, ry > 0.5, centerAlpha > 0.002 else { return }
        let cs = CGColorSpaceCreateDeviceRGB()
        let c0 = CGColor(colorSpace: cs, components: [rgb.r, rgb.g, rgb.b, centerAlpha])
        let c1 = CGColor(colorSpace: cs, components: [rgb.r, rgb.g, rgb.b, centerAlpha * 0.40])
        let c2 = CGColor(colorSpace: cs, components: [rgb.r, rgb.g, rgb.b, 0.0])
        let arr = [c0, c1, c2].compactMap { $0 }
        guard arr.count == 3, let grad = CGGradient(colorsSpace: cs, colors: arr as CFArray, locations: [0.0, 0.46, 1.0]) else { return }
        cg.saveGState()
        cg.translateBy(x: center.x, y: center.y)
        if abs(angle) > 0.0001 { cg.rotate(by: angle) }
        cg.scaleBy(x: rx, y: ry)
        cg.drawRadialGradient(grad, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1.0, options: [])
        cg.restoreGState()
    }

    private static func drawOffCenterEllipticalPuffCG(
        in cg: CGContext,
        center: CGPoint,
        rx: CGFloat,
        ry: CGFloat,
        focalUnitX: CGFloat,
        focalUnitY: CGFloat,
        stops: [(CGFloat, MeadowSkylightScene.RGB, Double)]
    ) {
        guard rx > 0.5, ry > 0.5, stops.count >= 2 else { return }
        let cs = CGColorSpaceCreateDeviceRGB()
        let colors = stops.compactMap { CGColor(colorSpace: cs, components: [$0.1.r, $0.1.g, $0.1.b, $0.2]) }
        let locs = stops.map(\.0)
        guard colors.count == stops.count, let grad = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: locs) else { return }
        cg.saveGState()
        cg.translateBy(x: center.x, y: center.y)
        cg.scaleBy(x: rx, y: ry)
        cg.drawRadialGradient(
            grad,
            startCenter: CGPoint(x: focalUnitX, y: focalUnitY),
            startRadius: 0,
            endCenter: .zero,
            endRadius: 1.0,
            options: [.drawsBeforeStartLocation]
        )
        cg.restoreGState()
    }

    private static func drawPathRadialSphereCG(
        in cg: CGContext,
        path: CGPath,
        focal: CGPoint,
        center: CGPoint,
        radius: CGFloat,
        stops: [(CGFloat, MeadowSkylightScene.RGB, Double)]
    ) {
        guard radius > 0.5, stops.count >= 2 else { return }
        let cs = CGColorSpaceCreateDeviceRGB()
        let colors = stops.compactMap { CGColor(colorSpace: cs, components: [$0.1.r, $0.1.g, $0.1.b, $0.2]) }
        let locs = stops.map(\.0)
        guard colors.count == stops.count, let grad = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: locs) else { return }
        cg.saveGState()
        cg.addPath(path)
        cg.clip()
        cg.drawRadialGradient(
            grad,
            startCenter: focal,
            startRadius: 0,
            endCenter: center,
            endRadius: radius,
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
        cg.restoreGState()
    }

    private static func drawDirectionalGradientInCurrentClipCG(
        in cg: CGContext,
        stops: [(CGFloat, MeadowSkylightScene.RGB, Double)],
        start: CGPoint,
        end: CGPoint
    ) {
        guard stops.count >= 2 else { return }
        let cs = CGColorSpaceCreateDeviceRGB()
        let colors = stops.compactMap { CGColor(colorSpace: cs, components: [$0.1.r, $0.1.g, $0.1.b, $0.2]) }
        let locs = stops.map(\.0)
        guard colors.count == stops.count, let grad = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: locs) else { return }
        cg.drawLinearGradient(grad, start: start, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    private static func drawPathDirectionalThreeStopCG(
        in cg: CGContext,
        path: CGPath,
        stops: [(CGFloat, MeadowSkylightScene.RGB, Double)],
        start: CGPoint,
        end: CGPoint
    ) {
        cg.saveGState()
        cg.addPath(path)
        cg.clip()
        drawDirectionalGradientInCurrentClipCG(in: cg, stops: stops, start: start, end: end)
        cg.restoreGState()
    }

    private static func drawPathFourStopFadeCG(
        in cg: CGContext,
        path: CGPath,
        rgb: MeadowSkylightScene.RGB,
        midAlpha: Double,
        startY: CGFloat,
        endY: CGFloat
    ) {
        drawPathDirectionalThreeStopCG(
            in: cg,
            path: path,
            stops: [
                (0.0, rgb, 0.0),
                (0.35, rgb, midAlpha),
                (0.68, rgb, midAlpha * 0.72),
                (1.0, rgb, 0.0)
            ],
            start: CGPoint(x: 0, y: startY),
            end: CGPoint(x: 0, y: endY)
        )
    }

    private static func drawPathHorizontalFadeCG(
        in cg: CGContext,
        path: CGPath,
        rgb: MeadowSkylightScene.RGB,
        midAlpha: Double,
        startX: CGFloat,
        endX: CGFloat
    ) {
        drawPathDirectionalThreeStopCG(
            in: cg,
            path: path,
            stops: [
                (0.0, rgb, 0.0),
                (0.28, rgb, midAlpha),
                (0.72, rgb, midAlpha * 0.85),
                (1.0, rgb, 0.0)
            ],
            start: CGPoint(x: startX, y: 0),
            end: CGPoint(x: endX, y: 0)
        )
    }

    private static func drawPathVerticalGradient(
        in cg: CGContext,
        path: CGPath,
        topRGB: MeadowSkylightScene.RGB,
        bottomRGB: MeadowSkylightScene.RGB,
        topAlpha: Double,
        bottomAlpha: Double,
        startY: CGFloat,
        endY: CGFloat
    ) {
        let cs = CGColorSpaceCreateDeviceRGB()
        let c0 = CGColor(colorSpace: cs, components: [topRGB.r, topRGB.g, topRGB.b, topAlpha])
        let c1 = CGColor(colorSpace: cs, components: [bottomRGB.r, bottomRGB.g, bottomRGB.b, bottomAlpha])
        let arr = [c0, c1].compactMap { $0 }
        guard arr.count == 2, let grad = CGGradient(colorsSpace: cs, colors: arr as CFArray, locations: [0.0, 1.0]) else { return }
        cg.saveGState()
        cg.addPath(path)
        cg.clip()
        cg.drawLinearGradient(
            grad,
            start: CGPoint(x: 0, y: startY),
            end: CGPoint(x: 0, y: endY),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
        cg.restoreGState()
    }

    private static func drawVerticalFade(
        in cg: CGContext,
        rect: CGRect,
        rgb: MeadowSkylightScene.RGB,
        topAlpha: Double,
        bottomAlpha: Double
    ) {
        let cs = CGColorSpaceCreateDeviceRGB()
        let c0 = CGColor(colorSpace: cs, components: [rgb.r, rgb.g, rgb.b, topAlpha])
        let c1 = CGColor(colorSpace: cs, components: [rgb.r, rgb.g, rgb.b, bottomAlpha])
        let c2 = CGColor(colorSpace: cs, components: [rgb.r, rgb.g, rgb.b, 0.0])
        let arr = [c0, c1, c2].compactMap { $0 }
        if arr.count == 3, let grad = CGGradient(colorsSpace: cs, colors: arr as CFArray, locations: [0.0, 0.55, 1.0]) {
            cg.saveGState()
            cg.clip(to: rect)
            cg.drawLinearGradient(grad, start: CGPoint(x: rect.midX, y: rect.minY), end: CGPoint(x: rect.midX, y: rect.maxY), options: [])
            cg.restoreGState()
        }
    }

    private static func setFillRGB(_ cg: CGContext, _ rgb: MeadowSkylightScene.RGB, alpha: Double = 1.0) {
        cg.setFillColor(red: rgb.r, green: rgb.g, blue: rgb.b, alpha: alpha)
    }

    private static func setStrokeRGB(_ cg: CGContext, _ rgb: MeadowSkylightScene.RGB, alpha: Double = 1.0) {
        cg.setStrokeColor(red: rgb.r, green: rgb.g, blue: rgb.b, alpha: alpha)
    }

    public static func setFill(_ cg: CGContext, hex: UInt32, alpha: Double = 1.0) {
        cg.setFillColor(
            red: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: CGFloat(alpha)
        )
    }

    public static func setStroke(_ cg: CGContext, hex: UInt32, alpha: Double = 1.0) {
        cg.setStrokeColor(
            red: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: CGFloat(alpha)
        )
    }
}

// MARK: - Pure SwiftUI Painterly Atmospheric & Sculpted 3D Porcelain Canvas (WidgetKit & Fallback Engine)

public struct TidestonePlateCanvasView: View {
    public let ebbProgress: Double
    public let isNight: Bool
    public var paletteStyle: TidestonePaletteStyle? = nil
    public var phaseTime: Double = 0.0
    public var wash: TidestoneWashDescriptor = .kilnOvertone
    public var isPlaying: Bool = false
    public var compactDetail: Bool = false
    public var deckledClip: Bool = true
    public var audioEnergy: Double = 0.0

    public init(
        ebbProgress: Double,
        isNight: Bool,
        paletteStyle: TidestonePaletteStyle? = nil,
        phaseTime: Double = 0.0,
        wash: TidestoneWashDescriptor = .kilnOvertone,
        isPlaying: Bool = false,
        compactDetail: Bool = false,
        deckledClip: Bool = true,
        audioEnergy: Double = 0.0
    ) {
        self.ebbProgress = ebbProgress
        self.isNight = isNight
        self.paletteStyle = paletteStyle
        self.phaseTime = phaseTime
        self.wash = wash
        self.isPlaying = isPlaying
        self.compactDetail = compactDetail
        self.deckledClip = deckledClip
        self.audioEnergy = audioEnergy
    }

    public var body: some View {
        Canvas { ctx, size in
            let rect = CGRect(origin: .zero, size: size)
            let resolvedStyle = paletteStyle ?? (isNight ? .nightBasalt : .dayPaper)
            let isDay = (resolvedStyle == .dayPaper)
            let atm = MeadowSkylightScene.atmosphere(forProgress: ebbProgress, style: resolvedStyle, wash: wash)
            let clampedAudio = audioEnergy.isFinite ? max(0.0, min(1.0, audioEnergy)) : 0.0
            let breath = isPlaying ? sin(phaseTime * 0.72) * (0.008 + clampedAudio * 0.006) : 0.0
            let midLow = MeadowSkylightScene.RGB.lerp(atm.skyMid, atm.skyHorizon, t: 0.52)

            // 1. 4-stop weather-infused Rayleigh sky gradient + ultra-subtle smooth porcelain luminescence sheen (zero scratchy lines)
            ctx.fill(
                Path(rect),
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: atm.skyZenith.color(), location: 0.0),
                        .init(color: atm.skyMid.color(), location: 0.38),
                        .init(color: midLow.color(), location: 0.66),
                        .init(color: atm.skyHorizon.color(), location: 0.88)
                    ]),
                    startPoint: CGPoint(x: rect.midX, y: 0),
                    endPoint: CGPoint(x: rect.midX, y: rect.height)
                )
            )

            if !compactDetail {
                drawPorcelainAtmosphericSheenSwiftUI(in: &ctx, rect: rect, atm: atm, isDay: isDay)
            }

            // 1b. Distant thunder layered under-cloud volumetric warm amber glow
            if wash == .distantThunder {
                let pulse = isPlaying ? (0.18 + pow(max(0.0, sin(phaseTime * 0.62)), 4.0) * 0.28) : 0.22
                drawEllipticalGlowSwiftUI(
                    in: &ctx,
                    center: CGPoint(x: rect.width * 0.62, y: rect.height * 0.38),
                    rx: rect.width * 0.44,
                    ry: rect.height * 0.28,
                    angle: -0.08,
                    rgb: atm.celestialHalo,
                    centerAlpha: pulse
                )
                drawEllipticalGlowSwiftUI(
                    in: &ctx,
                    center: CGPoint(x: rect.width * 0.34, y: rect.height * 0.34),
                    rx: rect.width * 0.30,
                    ry: rect.height * 0.20,
                    angle: 0.06,
                    rgb: atm.celestialCore,
                    centerAlpha: pulse * 0.48
                )
            }

            // 2. Evening / nocturnal twinkling starlight with velvety radial glow halos
            if atm.starOpacity > 0.01 {
                let starVeil: Double = (wash == .distantThunder || wash == .mistWhite) ? 0.58 : 1.0
                for (idx, star) in MeadowSkylightScene.deterministicStars.enumerated() {
                    if compactDetail && idx.isMultiple(of: 2) { continue }
                    let twinkle = isPlaying ? (0.72 + 0.28 * sin(phaseTime * 1.1 + star.phase)) : 0.88
                    let alpha = atm.starOpacity * twinkle * starVeil
                    let r = max(0.85, star.size * (rect.width / 380.0))
                    let pt = CGPoint(x: star.u * rect.width, y: star.v * rect.height)
                    let haloR = r * 3.8
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: pt.x - haloR, y: pt.y - haloR, width: haloR * 2, height: haloR * 2)),
                        with: .radialGradient(
                            Gradient(stops: [
                                .init(color: atm.celestialCore.color(opacity: alpha * 0.42), location: 0.0),
                                .init(color: atm.celestialCore.color(opacity: alpha * 0.14), location: 0.48),
                                .init(color: atm.celestialCore.color(opacity: 0.0), location: 1.0)
                            ]),
                            center: pt,
                            startRadius: 0,
                            endRadius: haloR
                        )
                    )
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)),
                        with: .color(atm.celestialCore.color(opacity: min(1.0, alpha * 1.05)))
                    )
                }
            }

            // 3. Sculpted 3D Sun / Crescent Moon + Radial Horizon Bloom + Soft Feathered Crepuscular Light Shafts
            let celNorm = MeadowSkylightScene.celestialCenter(forProgress: ebbProgress, breathOffset: breath)
            let celPt = CGPoint(x: celNorm.x * rect.width, y: celNorm.y * rect.height)
            let celR = max(9.0, min(rect.width, rect.height) * (compactDetail ? 0.082 : 0.068))
            let celestialVeil: Double = (wash == .rainBrown || wash == .distantThunder) ? 0.78 : ((wash == .mistWhite) ? 0.86 : 1.0)

            drawEllipticalGlowSwiftUI(
                in: &ctx,
                center: CGPoint(x: celPt.x, y: rect.height * 0.48),
                rx: rect.width * (wash == .mistWhite ? 0.58 : 0.48),
                ry: rect.height * 0.34,
                angle: 0,
                rgb: atm.celestialHalo,
                centerAlpha: isDay ? 0.32 : 0.20
            )

            let auraR = celR * CGFloat((wash == .mistWhite ? 5.0 : 4.1) + clampedAudio * 0.35)
            ctx.fill(
                Path(ellipseIn: CGRect(x: celPt.x - auraR, y: celPt.y - auraR, width: auraR * 2, height: auraR * 2)),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: atm.celestialCore.color(opacity: (isDay ? 0.44 : 0.30) * celestialVeil), location: 0.0),
                        .init(color: atm.celestialHalo.color(opacity: isDay ? 0.24 : 0.17), location: 0.44),
                        .init(color: atm.celestialHalo.color(opacity: 0.0), location: 1.0)
                    ]),
                    center: celPt,
                    startRadius: celR * 0.55,
                    endRadius: auraR
                )
            )

            if !compactDetail {
                for (ringScale, ringAlpha) in [(1.74, isDay ? 0.17 : 0.11),
                                               (2.52, isDay ? 0.10 : 0.06)] {
                    let rr = celR * CGFloat(ringScale)
                    ctx.stroke(
                        Path(ellipseIn: CGRect(x: celPt.x - rr, y: celPt.y - rr, width: rr * 2, height: rr * 2)),
                        with: .color(atm.celestialCore.color(opacity: ringAlpha * celestialVeil)),
                        lineWidth: max(0.75, rect.width * 0.0012)
                    )
                }
            }

            if atm.isCrescentMoon {
                // Subtle earthshine glow inside shadow hemisphere
                let esR = celR * 1.04
                ctx.fill(
                    Path(ellipseIn: CGRect(x: celPt.x - esR, y: celPt.y - esR, width: esR * 2, height: esR * 2)),
                    with: .radialGradient(
                        Gradient(colors: [atm.celestialHalo.color(opacity: 0.10 * celestialVeil), atm.celestialHalo.color(opacity: 0.0)]),
                        center: celPt,
                        startRadius: 0,
                        endRadius: esR
                    )
                )
                let moon = MeadowVectorPaths.sculptedCrescentMoonPath(center: celPt, radius: celR)
                ctx.fill(
                    moon,
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: MeadowSkylightScene.RGB(hex: 0xFFFDF5).color(opacity: 0.99 * celestialVeil), location: 0.0),
                            .init(color: atm.celestialCore.color(opacity: 0.97 * celestialVeil), location: 0.55),
                            .init(color: MeadowSkylightScene.RGB.lerp(atm.celestialCore, atm.celestialHalo, t: 0.52).color(opacity: 0.95 * celestialVeil), location: 1.0)
                        ]),
                        startPoint: CGPoint(x: celPt.x - celR * 0.80, y: celPt.y - celR * 0.70),
                        endPoint: CGPoint(x: celPt.x + celR * 0.60, y: celPt.y + celR * 0.85)
                    )
                )
            } else {
                let sunRect = CGRect(x: celPt.x - celR, y: celPt.y - celR, width: celR * 2, height: celR * 2)
                let sunMid = MeadowSkylightScene.RGB.lerp(atm.celestialCore, atm.celestialHalo, t: 0.34)
                let sunEdge = MeadowSkylightScene.RGB.lerp(atm.celestialCore, atm.celestialHalo, t: 0.74)
                ctx.fill(
                    Path(ellipseIn: sunRect),
                    with: .radialGradient(
                        Gradient(stops: [
                            .init(color: MeadowSkylightScene.RGB(hex: 0xFFFDF8).color(opacity: 0.99 * celestialVeil), location: 0.0),
                            .init(color: sunMid.color(opacity: 0.97 * celestialVeil), location: 0.52),
                            .init(color: sunEdge.color(opacity: 0.95 * celestialVeil), location: 1.0)
                        ]),
                        center: CGPoint(x: celPt.x - celR * 0.28, y: celPt.y - celR * 0.28),
                        startRadius: 0,
                        endRadius: celR * 1.42
                    )
                )
            }

            // 3b. Multi-layered soft feathered radial crepuscular light blooms (zero hard 4-vertex polygon edges!)
            if !compactDetail && wash != .rainBrown && wash != .distantThunder {
                let baseAlpha = (isDay ? 0.105 : 0.055) * (1.0 + clampedAudio * 0.22)
                let beamRGB = MeadowSkylightScene.RGB.lerp(atm.celestialCore, atm.celestialHalo, t: 0.45)
                let shafts: [(dxFrac: CGFloat, dyFrac: CGFloat, rxScale: CGFloat, ryScale: CGFloat, angle: CGFloat, mult: Double)] = [
                    (0.03, 0.24, 0.16, 0.34, -0.14, 1.0),
                    (-0.08, 0.22, 0.11, 0.30, 0.20, 0.62),
                    (0.14, 0.23, 0.12, 0.31, -0.34, 0.56)
                ]
                for sh in shafts {
                    drawEllipticalGlowSwiftUI(
                        in: &ctx,
                        center: CGPoint(x: celPt.x + rect.width * sh.dxFrac, y: celPt.y + rect.height * sh.dyFrac),
                        rx: rect.width * sh.rxScale,
                        ry: rect.height * sh.ryScale,
                        angle: sh.angle,
                        rgb: beamRGB,
                        centerAlpha: baseAlpha * sh.mult
                    )
                }
            }

            // 4. Layered Soft Volumetric Multi-Lobe Clouds (sun-rim glow + shaded underside depth)
            let p = ebbProgress.isFinite ? max(0.0, min(1.0, ebbProgress)) : 0.0
            let driftSpeed = (wash == .breezePink) ? 0.016 : 0.008
            let drift = isPlaying ? (phaseTime * driftSpeed).truncatingRemainder(dividingBy: 1.0) : 0.0
            let cloudScale: CGFloat = (wash == .distantThunder || wash == .rainBrown) ? 1.24 : 1.0
            let cloudAlphaBoost: Double = (wash == .distantThunder) ? 1.18 : ((wash == .rainBrown) ? 1.10 : 1.0)
            let cloudSpecs: [(u: Double, v: Double, w: CGFloat, alpha: Double, variant: Int)] = compactDetail
                ? [((0.28 + p * 0.24 + drift).truncatingRemainder(dividingBy: 1.15) - 0.07, 0.25, rect.width * 0.29 * cloudScale, min(0.92, 0.68 * cloudAlphaBoost), 0)]
                : [
                    ((0.23 + p * 0.26 + drift).truncatingRemainder(dividingBy: 1.20) - 0.10, 0.23, rect.width * 0.30 * cloudScale, min(0.94, 0.78 * cloudAlphaBoost), 0),
                    ((0.70 + p * 0.18 + drift * 0.7).truncatingRemainder(dividingBy: 1.24) - 0.12, 0.31, rect.width * 0.25 * cloudScale, min(0.90, 0.66 * cloudAlphaBoost), 1),
                    ((0.46 + p * 0.14 + drift * 0.45).truncatingRemainder(dividingBy: 1.28) - 0.14, 0.17, rect.width * 0.21 * cloudScale, min(0.84, 0.46 * cloudAlphaBoost), 0)
                ]
            for (idx, cs) in cloudSpecs.enumerated() {
                let cpt = CGPoint(x: CGFloat(cs.u) * rect.width, y: CGFloat(cs.v) * rect.height)
                drawVolumetricCloudSwiftUI(
                    in: &ctx,
                    center: cpt,
                    width: cs.w,
                    variant: cs.variant,
                    alpha: cs.alpha,
                    celPt: celPt,
                    atm: atm,
                    isDay: isDay,
                    stormPulse: (wash == .distantThunder && idx < 2)
                        ? (isPlaying ? (0.14 + pow(max(0.0, sin(phaseTime * 0.62 + Double(idx) * 1.1)), 5.0) * 0.28) : 0.16)
                        : 0.0
                )
            }

            // 4b. Distant calligraphic wind-gliding sky birds
            if !compactDetail && wash != .distantThunder {
                let birdCol = isDay
                    ? MeadowSkylightScene.RGB.lerp(atm.farMountain, atm.skyZenith, t: 0.35).color(opacity: 0.42)
                    : atm.celestialCore.color(opacity: 0.28)
                var birdsPath = Path()
                for bird in MeadowSkylightScene.deterministicSkyBirds {
                    let travel = isPlaying ? (phaseTime * (wash == .breezePink ? 0.008 : 0.0045)) : 0.0
                    let bu = (bird.u + travel).truncatingRemainder(dividingBy: 0.92) + 0.04
                    let bv = bird.v + (isPlaying ? sin(phaseTime * 0.7 + bird.phase) * 0.005 : 0.0)
                    let bSpan = rect.width * bird.span
                    let flap = isPlaying ? CGFloat(sin(phaseTime * 2.3 + bird.phase)) * bSpan * 0.16 : bSpan * 0.08
                    birdsPath.addPath(
                        MeadowVectorPaths.skyBirdPath(
                            center: CGPoint(x: CGFloat(bu) * rect.width, y: CGFloat(bv) * rect.height),
                            span: bSpan,
                            wingLift: flap
                        )
                    )
                }
                ctx.stroke(
                    birdsPath,
                    with: .color(birdCol),
                    style: StrokeStyle(lineWidth: max(0.80, rect.width * 0.0013), lineCap: .round, lineJoin: .round)
                )
            }

            // 5. Five-Plane Silky Sculpted Mountain & Meadow Slopes + Atmospheric Valley-Mist Blooms (ZERO harsh crest/contour strokes!)
            let steps = compactDetail ? 40 : 88
            let sunBiasX = (celPt.x - rect.midX) * 0.42

            let farFill = MeadowVectorPaths.hillFillPath(in: rect, steps: steps, vAt: MeadowSkylightScene.farMountainV)
            ctx.fill(
                farFill,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: MeadowSkylightScene.RGB.lerp(atm.farMountain, atm.cloudRim, t: isDay ? 0.18 : 0.08).color(), location: 0.0),
                        .init(color: atm.farMountain.color(), location: 0.48),
                        .init(color: MeadowSkylightScene.RGB.lerp(atm.farMountain, atm.valleyMist, t: isDay ? 0.56 : 0.36).color(), location: 1.0)
                    ]),
                    startPoint: CGPoint(x: rect.midX + sunBiasX, y: rect.height * 0.41),
                    endPoint: CGPoint(x: rect.midX - sunBiasX * 0.5, y: rect.height * 0.68)
                )
            )
            let farRim = MeadowVectorPaths.hillRimBandPath(in: rect, steps: steps, thicknessNorm: 0.022, vAt: MeadowSkylightScene.farMountainV)
            ctx.fill(
                farRim,
                with: .linearGradient(
                    Gradient(colors: [atm.cloudRim.color(opacity: isDay ? 0.24 : 0.13), atm.farMountain.color(opacity: 0.0)]),
                    startPoint: CGPoint(x: rect.midX, y: rect.height * 0.42),
                    endPoint: CGPoint(x: rect.midX, y: rect.height * 0.56)
                )
            )

            if wash == .kilnOvertone {
                // Coastal Fresnel sea bay with silky celestial reflection bloom & feathered rolling surf foam ribbons
                let bayRect = CGRect(x: 0, y: rect.height * 0.502, width: rect.width, height: rect.height * 0.192)
                let bayHorizon = MeadowSkylightScene.RGB.lerp(atm.distantBay, atm.valleyMist, t: isDay ? 0.42 : 0.22)
                let bayShore = MeadowSkylightScene.RGB.lerp(atm.distantBay, atm.midHillRim, t: isDay ? 0.36 : 0.24)
                ctx.fill(
                    Path(bayRect),
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: bayHorizon.color(opacity: 0.94), location: 0.0),
                            .init(color: atm.distantBay.color(opacity: 0.96), location: 0.45),
                            .init(color: bayShore.color(opacity: 0.98), location: 1.0)
                        ]),
                        startPoint: CGPoint(x: rect.midX, y: bayRect.minY),
                        endPoint: CGPoint(x: rect.midX, y: bayRect.maxY)
                    )
                )

                drawEllipticalGlowSwiftUI(
                    in: &ctx,
                    center: CGPoint(x: celPt.x, y: bayRect.minY + bayRect.height * 0.36),
                    rx: rect.width * 0.22,
                    ry: bayRect.height * 0.52,
                    angle: 0,
                    rgb: atm.celestialCore,
                    centerAlpha: isDay ? 0.38 : 0.26
                )
                for row in 0..<(compactDetail ? 4 : 7) {
                    let frac = Double(row) / Double(compactDetail ? 4 : 7)
                    let wy = bayRect.minY + bayRect.height * CGFloat(0.14 + frac * 0.70)
                    let rx = rect.width * CGFloat(0.11 - frac * 0.045)
                    let ry = max(1.1, rect.height * 0.0036)
                    let wx = celPt.x + CGFloat(sin(phaseTime * 1.05 + Double(row) * 1.3)) * rect.width * 0.015
                    drawEllipticalGlowSwiftUI(
                        in: &ctx,
                        center: CGPoint(x: wx, y: wy),
                        rx: rx,
                        ry: ry,
                        angle: 0,
                        rgb: atm.celestialCore,
                        centerAlpha: (isDay ? 0.46 : 0.32) * (1.0 - frac * 0.35)
                    )
                }

                let surfCount = compactDetail ? 2 : 3
                for tier in 0..<surfCount {
                    let surfPhase = isPlaying ? ((phaseTime * 0.22 + Double(tier) * 0.33).truncatingRemainder(dividingBy: 1.0)) : (0.22 + Double(tier) * 0.28)
                    let baseV = 0.535 + surfPhase * 0.082
                    let alpha = max(0.16, sin(surfPhase * .pi) * (isDay ? 0.66 : 0.46))
                    let surfBand = MeadowVectorPaths.featheredSurfBandPath(
                        in: rect,
                        baseV: baseV,
                        thicknessNorm: compactDetail ? 0.014 : 0.011,
                        tier: tier,
                        phaseTime: isPlaying ? phaseTime : 0.0
                    )
                    ctx.fill(
                        surfBand,
                        with: .linearGradient(
                            Gradient(stops: [
                                .init(color: atm.celestialCore.color(opacity: 0.0), location: 0.0),
                                .init(color: atm.celestialCore.color(opacity: alpha), location: 0.38),
                                .init(color: atm.celestialCore.color(opacity: alpha * 0.70), location: 0.68),
                                .init(color: atm.celestialCore.color(opacity: 0.0), location: 1.0)
                            ]),
                            startPoint: CGPoint(x: rect.midX, y: CGFloat(baseV - 0.014) * rect.height),
                            endPoint: CGPoint(x: rect.midX, y: CGFloat(baseV + 0.014) * rect.height)
                        )
                    )
                }
            } else {
                let footFill = MeadowVectorPaths.hillFillPath(in: rect, steps: steps, vAt: MeadowSkylightScene.foothillV)
                ctx.fill(
                    footFill,
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: MeadowSkylightScene.RGB.lerp(atm.farMountain, atm.midHillRim, t: isDay ? 0.22 : 0.12).color(opacity: 0.96), location: 0.0),
                            .init(color: MeadowSkylightScene.RGB.lerp(atm.farMountain, atm.midHill, t: 0.48).color(opacity: 0.97), location: 0.50),
                            .init(color: MeadowSkylightScene.RGB.lerp(atm.midHill, atm.valleyMist, t: isDay ? 0.44 : 0.28).color(opacity: 0.98), location: 1.0)
                        ]),
                        startPoint: CGPoint(x: rect.midX + sunBiasX, y: rect.height * 0.49),
                        endPoint: CGPoint(x: rect.midX - sunBiasX * 0.5, y: rect.height * 0.72)
                    )
                )
                let footRim = MeadowVectorPaths.hillRimBandPath(in: rect, steps: steps, thicknessNorm: 0.020, vAt: MeadowSkylightScene.foothillV)
                ctx.fill(
                    footRim,
                    with: .linearGradient(
                        Gradient(colors: [atm.midHillRim.color(opacity: isDay ? 0.26 : 0.16), atm.midHill.color(opacity: 0.0)]),
                        startPoint: CGPoint(x: rect.midX, y: rect.height * 0.49),
                        endPoint: CGPoint(x: rect.midX, y: rect.height * 0.62)
                    )
                )

                let mistRect = CGRect(x: 0, y: rect.height * 0.46, width: rect.width, height: rect.height * 0.24)
                let mistAlpha = (wash == .mistWhite) ? (isDay ? 0.72 : 0.50) : (isDay ? 0.48 : 0.28)
                ctx.fill(
                    Path(mistRect),
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: atm.valleyMist.color(opacity: 0.0), location: 0.0),
                            .init(color: atm.valleyMist.color(opacity: mistAlpha), location: 0.55),
                            .init(color: atm.valleyMist.color(opacity: 0.0), location: 1.0)
                        ]),
                        startPoint: CGPoint(x: rect.midX, y: mistRect.minY),
                        endPoint: CGPoint(x: rect.midX, y: mistRect.maxY)
                    )
                )
            }

            // 6. Midground Sunlit Celadon Pasture Slope (3-stop sunlit-to-shaded slope + silky rim sheen + soft light swells)
            let midFill = MeadowVectorPaths.hillFillPath(in: rect, steps: steps, vAt: MeadowSkylightScene.midHillV)
            ctx.fill(
                midFill,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: MeadowSkylightScene.RGB.lerp(atm.midHill, atm.midHillRim, t: isDay ? 0.28 : 0.18).color(), location: 0.0),
                        .init(color: atm.midHill.color(), location: 0.46),
                        .init(color: MeadowSkylightScene.RGB.lerp(atm.midHill, atm.foreMeadow, t: 0.62).color(), location: 1.0)
                    ]),
                    startPoint: CGPoint(x: rect.midX + sunBiasX, y: rect.height * 0.56),
                    endPoint: CGPoint(x: rect.midX - sunBiasX * 0.6, y: rect.height * 0.85)
                )
            )

            let midRim = MeadowVectorPaths.hillRimBandPath(in: rect, steps: steps, thicknessNorm: 0.024, vAt: MeadowSkylightScene.midHillV)
            ctx.fill(
                midRim,
                with: .linearGradient(
                    Gradient(colors: [atm.midHillRim.color(opacity: isDay ? 0.44 : 0.28), atm.midHill.color(opacity: 0.0)]),
                    startPoint: CGPoint(x: rect.midX, y: rect.height * 0.56),
                    endPoint: CGPoint(x: rect.midX, y: rect.height * 0.70)
                )
            )

            if !compactDetail {
                var midClip = ctx
                midClip.clip(to: midFill)
                for band in 1...2 {
                    let swell = MeadowVectorPaths.hillLightSwellPath(
                        in: rect,
                        steps: 44,
                        offsetV: Double(band) * 0.036,
                        thicknessNorm: 0.038,
                        phase: Double(band) * 1.4,
                        vAt: MeadowSkylightScene.midHillV
                    )
                    let baseY = rect.height * CGFloat(0.60 + Double(band) * 0.04)
                    let alpha = (isDay ? 0.14 : 0.08) / Double(band)
                    midClip.fill(
                        swell,
                        with: .linearGradient(
                            Gradient(stops: [
                                .init(color: atm.midHillRim.color(opacity: 0.0), location: 0.0),
                                .init(color: atm.midHillRim.color(opacity: alpha), location: 0.45),
                                .init(color: atm.midHillRim.color(opacity: 0.0), location: 1.0)
                            ]),
                            startPoint: CGPoint(x: rect.midX, y: baseY - rect.height * 0.05),
                            endPoint: CGPoint(x: rect.midX, y: baseY + rect.height * 0.09)
                        )
                    )
                }

                let lowMist = CGRect(x: 0, y: rect.height * 0.65, width: rect.width, height: rect.height * 0.18)
                let lowMistAlpha = (wash == .mistWhite) ? (isDay ? 0.56 : 0.36) : (isDay ? 0.30 : 0.18)
                ctx.fill(
                    Path(lowMist),
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: atm.valleyMist.color(opacity: 0.0), location: 0.0),
                            .init(color: atm.valleyMist.color(opacity: lowMistAlpha), location: 0.55),
                            .init(color: atm.valleyMist.color(opacity: 0.0), location: 1.0)
                        ]),
                        startPoint: CGPoint(x: rect.midX, y: lowMist.minY),
                        endPoint: CGPoint(x: rect.midX, y: lowMist.maxY)
                    )
                )
            }

            // 7. Foreground Deep Celadon Prairie Knoll + Brook + Gradient Grass Cradling 3D Sculpted Porcelain Mie & Mou
            let foreFill = MeadowVectorPaths.hillFillPath(in: rect, steps: steps, vAt: MeadowSkylightScene.foreMeadowV)
            ctx.fill(
                foreFill,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: MeadowSkylightScene.RGB.lerp(atm.foreMeadow, atm.midHillRim, t: isDay ? 0.16 : 0.12).color(), location: 0.0),
                        .init(color: atm.foreMeadow.color(), location: 0.44),
                        .init(color: atm.foreGrass.color(), location: 1.0)
                    ]),
                    startPoint: CGPoint(x: rect.midX + sunBiasX * 0.8, y: rect.height * 0.72),
                    endPoint: CGPoint(x: rect.midX - sunBiasX * 0.6, y: rect.height)
                )
            )

            let foreRim = MeadowVectorPaths.hillRimBandPath(in: rect, steps: steps, thicknessNorm: 0.022, vAt: MeadowSkylightScene.foreMeadowV)
            ctx.fill(
                foreRim,
                with: .linearGradient(
                    Gradient(colors: [atm.midHillRim.color(opacity: isDay ? 0.38 : 0.24), atm.foreMeadow.color(opacity: 0.0)]),
                    startPoint: CGPoint(x: rect.midX, y: rect.height * 0.72),
                    endPoint: CGPoint(x: rect.midX, y: rect.height * 0.85)
                )
            )

            if wash == .streamWater {
                drawWindingStreamSwiftUI(in: &ctx, rect: rect, atm: atm, isDay: isDay)
            }

            if !compactDetail {
                var foreClip = ctx
                foreClip.clip(to: foreFill)
                let foreSwell = MeadowVectorPaths.hillLightSwellPath(
                    in: rect,
                    steps: 44,
                    offsetV: 0.055,
                    thicknessNorm: 0.052,
                    phase: 0.8,
                    vAt: MeadowSkylightScene.foreMeadowV
                )
                foreClip.fill(
                    foreSwell,
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: atm.midHillRim.color(opacity: 0.0), location: 0.0),
                            .init(color: atm.midHillRim.color(opacity: isDay ? 0.11 : 0.07), location: 0.48),
                            .init(color: atm.midHillRim.color(opacity: 0.0), location: 1.0)
                        ]),
                        startPoint: CGPoint(x: rect.midX, y: rect.height * 0.77),
                        endPoint: CGPoint(x: rect.midX, y: rect.height * 0.92)
                    )
                )
                drawPrairieGrassLayerSwiftUI(in: &ctx, rect: rect, atm: atm, foreground: false)
            }

            drawMeadowDuoSwiftUI(
                in: &ctx,
                rect: rect,
                atm: atm,
                style: resolvedStyle,
                clampedAudio: clampedAudio
            )

            if !compactDetail {
                drawPrairieGrassLayerSwiftUI(in: &ctx, rect: rect, atm: atm, foreground: true)
                drawForeFramingReedsSwiftUI(in: &ctx, rect: rect, atm: atm)
                drawDriftSeedsSwiftUI(in: &ctx, rect: rect, atm: atm)
                let fireflyPower = MeadowSkylightScene.fireflyIntensity(forProgress: ebbProgress, style: resolvedStyle)
                if fireflyPower > 0.02 {
                    drawFirefliesSwiftUI(in: &ctx, rect: rect, atm: atm, intensity: fireflyPower)
                }
            }

            drawWeatherLightSwiftUI(in: &ctx, rect: rect, atm: atm, style: resolvedStyle)
        }
        .clipShape(
            deckledClip
                ? AnyShape(RoundedRectangle(cornerRadius: compactDetail ? 14 : 22, style: .continuous))
                : AnyShape(Rectangle())
        )
    }

    /// Ultra-subtle smooth atmospheric radial porcelain luminescence sheen (replaces scratchy washi lines & baren arcs).
    private func drawPorcelainAtmosphericSheenSwiftUI(
        in ctx: inout GraphicsContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        isDay: Bool
    ) {
        drawEllipticalGlowSwiftUI(
            in: &ctx,
            center: CGPoint(x: rect.width * 0.24, y: rect.height * 0.16),
            rx: rect.width * 0.62,
            ry: rect.height * 0.42,
            angle: -0.15,
            rgb: atm.celestialCore,
            centerAlpha: isDay ? 0.085 : 0.045
        )
        drawEllipticalGlowSwiftUI(
            in: &ctx,
            center: CGPoint(x: rect.midX, y: rect.height * 0.48),
            rx: rect.width * 0.74,
            ry: rect.height * 0.24,
            angle: 0,
            rgb: atm.valleyMist,
            centerAlpha: isDay ? 0.12 : 0.065
        )
    }

    private func drawEllipticalGlowSwiftUI(
        in ctx: inout GraphicsContext,
        center: CGPoint,
        rx: CGFloat,
        ry: CGFloat,
        angle: CGFloat,
        rgb: MeadowSkylightScene.RGB,
        centerAlpha: Double
    ) {
        guard rx > 0.5, ry > 0.5, centerAlpha > 0.002 else { return }
        var tCtx = ctx
        tCtx.translateBy(x: center.x, y: center.y)
        if abs(angle) > 0.0001 {
            tCtx.rotate(by: .radians(Double(angle)))
        }
        tCtx.scaleBy(x: rx, y: ry)
        tCtx.fill(
            Path(ellipseIn: CGRect(x: -1.0, y: -1.0, width: 2.0, height: 2.0)),
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: rgb.color(opacity: centerAlpha), location: 0.0),
                    .init(color: rgb.color(opacity: centerAlpha * 0.40), location: 0.46),
                    .init(color: rgb.color(opacity: 0.0), location: 1.0)
                ]),
                center: .zero,
                startRadius: 0,
                endRadius: 1.0
            )
        )
    }

    private func drawVolumetricCloudSwiftUI(
        in ctx: inout GraphicsContext,
        center: CGPoint,
        width: CGFloat,
        variant: Int,
        alpha: Double,
        celPt: CGPoint,
        atm: MeadowSkylightScene.Atmosphere,
        isDay: Bool,
        stormPulse: Double
    ) {
        let lobes = MeadowVectorPaths.volumetricCloudLobes(width: width, variant: variant)
        let shadeRGB = MeadowSkylightScene.RGB.lerp(atm.cloudBody, atm.farMountain, t: isDay ? 0.24 : 0.36)
        let bodyLightRGB = MeadowSkylightScene.RGB.lerp(atm.cloudBody, atm.cloudRim, t: isDay ? 0.58 : 0.22)
        let rimRGB = MeadowSkylightScene.RGB.lerp(atm.cloudRim, atm.celestialCore, t: isDay ? 0.40 : 0.26)
        let dirX = celPt.x - center.x
        let dirY = celPt.y - center.y
        let mag = max(1.0, hypot(dirX, dirY))
        let sunUX = (dirX / mag) * 0.20
        let sunUY = min(-0.18, (dirY / mag) * 0.20 - 0.16)
        let baseH = width * 0.26

        // Soft shaded underside cushion
        drawEllipticalGlowSwiftUI(
            in: &ctx,
            center: CGPoint(x: center.x, y: center.y + baseH * 0.24),
            rx: width * 0.62,
            ry: baseH * 0.44,
            angle: 0,
            rgb: shadeRGB,
            centerAlpha: alpha * (isDay ? 0.40 : 0.58)
        )

        if stormPulse > 0.01 {
            drawEllipticalGlowSwiftUI(
                in: &ctx,
                center: CGPoint(x: center.x + width * 0.04, y: center.y + baseH * 0.22),
                rx: width * 0.50,
                ry: baseH * 0.52,
                angle: 0,
                rgb: atm.celestialHalo,
                centerAlpha: stormPulse
            )
        }

        // Cohesive overlapping volumetric puffs
        for lobe in lobes {
            let topCol = MeadowSkylightScene.RGB.lerp(atm.cloudBody, bodyLightRGB, t: lobe.rimLift)
            let midCol = MeadowSkylightScene.RGB.lerp(atm.cloudBody, shadeRGB, t: 0.20)
            let la = alpha * lobe.alphaScale * (isDay ? 0.94 : 0.84)
            var tCtx = ctx
            tCtx.translateBy(x: center.x + lobe.dx, y: center.y + lobe.dy)
            tCtx.scaleBy(x: lobe.rx, y: lobe.ry)
            tCtx.fill(
                Path(ellipseIn: CGRect(x: -1.0, y: -1.0, width: 2.0, height: 2.0)),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: topCol.color(opacity: la), location: 0.0),
                        .init(color: midCol.color(opacity: la * 0.72), location: 0.58),
                        .init(color: shadeRGB.color(opacity: 0.0), location: 1.0)
                    ]),
                    center: CGPoint(x: sunUX * 0.60, y: sunUY * 0.60),
                    startRadius: 0,
                    endRadius: 1.05
                )
            )
        }

        // Single unified sunlit upper rim glow
        let flip: CGFloat = (variant % 2 == 1) ? -1.0 : 1.0
        drawEllipticalGlowSwiftUI(
            in: &ctx,
            center: CGPoint(x: center.x - flip * width * 0.04 + sunUX * width * 0.16, y: center.y - baseH * 0.26),
            rx: width * 0.36,
            ry: baseH * 0.26,
            angle: 0,
            rgb: rimRGB,
            centerAlpha: alpha * (isDay ? 0.44 : 0.24)
        )
    }

    private func drawWindingStreamSwiftUI(
        in ctx: inout GraphicsContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        isDay: Bool
    ) {
        let brook = MeadowVectorPaths.streamRibbonPaths(in: rect)
        let topCol = MeadowSkylightScene.RGB.lerp(atm.skyZenith, atm.celestialCore, t: isDay ? 0.34 : 0.24)
        let midCol = MeadowSkylightScene.RGB.lerp(atm.skyMid, atm.distantBay, t: isDay ? 0.22 : 0.32)
        let botCol = MeadowSkylightScene.RGB.lerp(atm.skyMid, atm.celestialCore, t: isDay ? 0.62 : 0.42)

        var banks = Path()
        banks.addPath(brook.leftBank)
        banks.addPath(brook.rightBank)
        ctx.stroke(
            banks,
            with: .color(atm.midHillRim.color(opacity: isDay ? 0.18 : 0.08)),
            style: StrokeStyle(lineWidth: max(1.8, rect.width * 0.0042), lineCap: .round)
        )

        ctx.fill(
            brook.water,
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: topCol.color(opacity: isDay ? 0.24 : 0.12), location: 0.0),
                    .init(color: midCol.color(opacity: isDay ? 0.84 : 0.68), location: 0.28),
                    .init(color: botCol.color(opacity: isDay ? 0.82 : 0.66), location: 1.0)
                ]),
                startPoint: CGPoint(x: rect.width * 0.34, y: brook.startY),
                endPoint: CGPoint(x: rect.width * 0.42, y: brook.endY)
            )
        )

        var streamClip = ctx
        streamClip.clip(to: brook.water)
        for idx in 0..<8 {
            let flow = isPlaying ? ((phaseTime * 0.22 + Double(idx) * 0.125).truncatingRemainder(dividingBy: 1.0)) : (0.08 + Double(idx) * 0.12)
            let ry = brook.startY + CGFloat(flow) * (brook.endY - brook.startY)
            let centerU = 0.345 + 0.056 * sin(flow * .pi * 1.35 - 0.5)
            let rx = rect.width * CGFloat(0.020 + flow * 0.036)
            let ryRad = max(1.4, rect.height * CGFloat(0.0055 + flow * 0.0045))
            let cx = CGFloat(centerU) * rect.width
            drawEllipticalGlowSwiftUI(
                in: &streamClip,
                center: CGPoint(x: cx, y: ry),
                rx: rx,
                ry: ryRad,
                angle: -0.06,
                rgb: atm.celestialCore,
                centerAlpha: (isDay ? 0.56 : 0.36) * sin(flow * .pi)
            )
        }
    }

    /// Sculpted 3D Dehua White-Celadon Porcelain Mie ("咩") & Deep Slate-Indigo Kiln-Glaze Ceramic Mou ("哞").
    private func drawMeadowDuoSwiftUI(
        in ctx: inout GraphicsContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        style: TidestonePaletteStyle,
        clampedAudio: Double
    ) {
        let isDay = (style == .dayPaper)
        let isOled = (style == .oledAmber)
        let unit = min(rect.width, rect.height) * (compactDetail ? 0.160 : 0.130)
        let sheepU = 0.642
        let cowU = 0.764
        let sheepBaseY = CGFloat(MeadowSkylightScene.foreMeadowV(u: sheepU)) * rect.height + unit * 0.15
        let cowBaseY = CGFloat(MeadowSkylightScene.foreMeadowV(u: cowU)) * rect.height + unit * 0.19
        let sheepX = CGFloat(sheepU) * rect.width
        let cowX = CGFloat(cowU) * rect.width

        let bobSheep = isPlaying ? CGFloat(sin(phaseTime * 2.1)) * unit * 0.030 : 0
        let bobCow = isPlaying ? CGFloat(sin(phaseTime * 1.6 + 1.1)) * unit * 0.022 : 0

        if isPlaying {
            let midDuo = CGPoint(x: (sheepX + cowX) * 0.5, y: min(sheepBaseY, cowBaseY) - unit * 0.45)
            let glowR = unit * CGFloat(1.42 + clampedAudio * 0.35)
            ctx.fill(
                Path(ellipseIn: CGRect(x: midDuo.x - glowR, y: midDuo.y - glowR, width: glowR * 2, height: glowR * 2)),
                with: .radialGradient(
                    Gradient(colors: [
                        atm.celestialCore.color(opacity: isDay ? 0.20 : 0.14),
                        atm.celestialCore.color(opacity: 0.0)
                    ]),
                    center: midDuo,
                    startRadius: 0,
                    endRadius: glowR
                )
            )
            if !compactDetail {
                for idx in 0..<2 {
                    let prog = (phaseTime * 0.34 + Double(idx) * 0.5).truncatingRemainder(dividingBy: 1.0)
                    let rad = unit * CGFloat(0.76 + prog * (0.95 + clampedAudio * 0.30))
                    let alpha = (1.0 - prog) * (1.0 - prog) * (isDay ? 0.30 : 0.24)
                    var arc = Path()
                    arc.addArc(
                        center: CGPoint(x: midDuo.x, y: midDuo.y + unit * 0.10),
                        radius: rad,
                        startAngle: .radians(-Double.pi * 0.76),
                        endAngle: .radians(-Double.pi * 0.24),
                        clockwise: false
                    )
                    ctx.stroke(
                        arc,
                        with: .color(atm.celestialCore.color(opacity: alpha)),
                        style: StrokeStyle(lineWidth: max(0.85, unit * 0.020), lineCap: .round)
                    )
                }
            }
        }

        // Silky radial ground contact shadows (zero hard flat shadow ovals)
        let shadowRGB = MeadowSkylightScene.RGB(hex: 0x051412)
        drawEllipticalGlowSwiftUI(
            in: &ctx,
            center: CGPoint(x: sheepX + unit * 0.02, y: sheepBaseY + unit * 0.01),
            rx: unit * 0.42,
            ry: unit * 0.095,
            angle: 0,
            rgb: shadowRGB,
            centerAlpha: isDay ? 0.30 : 0.52
        )
        drawEllipticalGlowSwiftUI(
            in: &ctx,
            center: CGPoint(x: cowX + unit * 0.02, y: cowBaseY + unit * 0.01),
            rx: unit * 0.48,
            ry: unit * 0.105,
            angle: 0,
            rgb: shadowRGB,
            centerAlpha: isDay ? 0.32 : 0.56
        )

        // 1. Mou (3D Deep Slate-Indigo Kiln-Glaze Ceramic "哞")
        let cy = cowBaseY - unit * 0.39 + bobCow
        let cowHi: MeadowSkylightScene.RGB = isOled ? .init(hex: 0x9E7541) : (isDay ? .init(hex: 0x7A97B6) : .init(hex: 0x6E8FB0))
        let cowMid: MeadowSkylightScene.RGB = isOled ? .init(hex: 0x614422) : (isDay ? .init(hex: 0x3E5A7E) : .init(hex: 0x334D70))
        let cowDeep: MeadowSkylightScene.RGB = isOled ? .init(hex: 0x241709) : (isDay ? .init(hex: 0x17273E) : .init(hex: 0x111E31))
        let cowRim: MeadowSkylightScene.RGB = isOled ? .init(hex: 0xE2AE66) : (isDay ? .init(hex: 0xCBE7DF) : .init(hex: 0x7AD4C2))

        // Sculpted 3D radial ears
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            let xform = CGAffineTransform(rotationAngle: sx * 0.38).concatenating(CGAffineTransform(translationX: cowX + sx * unit * 0.33, y: cy - unit * 0.13))
            let earPath = Path(ellipseIn: CGRect(x: -unit * 0.095, y: -unit * 0.048, width: unit * 0.19, height: unit * 0.096)).applying(xform)
            ctx.fill(
                earPath,
                with: .radialGradient(
                    Gradient(colors: [cowMid.color(), cowDeep.color()]),
                    center: CGPoint(x: cowX + sx * unit * 0.31, y: cy - unit * 0.15),
                    startRadius: 0,
                    endRadius: unit * 0.13
                )
            )
        }

        // Sculpted luminous porcelain-ivory crescent horns
        let hornHi = isOled ? MeadowSkylightScene.RGB(hex: 0xF8D99B) : MeadowSkylightScene.RGB(hex: 0xEAF3F0)
        let hornMid = isOled ? MeadowSkylightScene.RGB(hex: 0xDFAF68) : MeadowSkylightScene.RGB(hex: 0xD2E4DE)
        let hornShade = isOled ? MeadowSkylightScene.RGB(hex: 0x9C7134) : MeadowSkylightScene.RGB(hex: 0x93ADA7)
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            let hp = MeadowVectorPaths.sculptedCowHornPath(centerX: cowX, centerY: cy, unit: unit, side: sx)
            ctx.fill(
                hp,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: hornHi.color(), location: 0.0),
                        .init(color: hornMid.color(), location: 0.55),
                        .init(color: hornShade.color(), location: 1.0)
                    ]),
                    startPoint: CGPoint(x: cowX + sx * unit * 0.28, y: cy - unit * 0.44),
                    endPoint: CGPoint(x: cowX + sx * unit * 0.14, y: cy - unit * 0.21)
                )
            )
        }

        // 3D off-center radial-shaded indigo ceramic dome + clearcoat specular + rim bounce + muzzle AO
        let cowRect = CGRect(x: cowX - unit * 0.36, y: cy - unit * 0.28, width: unit * 0.72, height: unit * 0.59)
        let cowPath = RoundedRectangle(cornerRadius: unit * 0.29, style: .continuous).path(in: cowRect)
        ctx.fill(
            cowPath,
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: cowHi.color(), location: 0.0),
                    .init(color: cowMid.color(), location: 0.48),
                    .init(color: cowDeep.color(), location: 1.0)
                ]),
                center: CGPoint(x: cowX - unit * 0.14, y: cy - unit * 0.14),
                startRadius: 0,
                endRadius: unit * 0.62
            )
        )
        var cowClip = ctx
        cowClip.clip(to: cowPath)
        drawEllipticalGlowSwiftUI(
            in: &cowClip,
            center: CGPoint(x: cowX - unit * 0.13, y: cy - unit * 0.16),
            rx: unit * 0.17,
            ry: unit * 0.075,
            angle: -0.34,
            rgb: isOled ? MeadowSkylightScene.RGB(hex: 0xF5D293) : MeadowSkylightScene.RGB(hex: 0xE8F3F1),
            centerAlpha: isDay ? 0.24 : 0.18
        )
        drawEllipticalGlowSwiftUI(
            in: &cowClip,
            center: CGPoint(x: cowX + unit * 0.26, y: cy + unit * 0.20),
            rx: unit * 0.22,
            ry: unit * 0.14,
            angle: -0.45,
            rgb: cowRim,
            centerAlpha: isDay ? 0.22 : 0.16
        )
        drawEllipticalGlowSwiftUI(
            in: &cowClip,
            center: CGPoint(x: cowX + unit * 0.01, y: cy + unit * 0.17),
            rx: unit * 0.24,
            ry: unit * 0.11,
            angle: 0,
            rgb: MeadowSkylightScene.RGB(hex: 0x0B1522),
            centerAlpha: 0.42
        )

        // Satin Dehua celadon-white sculpted muzzle
        let snoutHi = isOled ? MeadowSkylightScene.RGB(hex: 0xEBC27E) : MeadowSkylightScene.RGB(hex: isDay ? 0xEBF4F1 : 0xD6E7E2)
        let snoutMid = isOled ? MeadowSkylightScene.RGB(hex: 0xCC9E5A) : MeadowSkylightScene.RGB(hex: isDay ? 0xD5E7E1 : 0xB8D2CB)
        let snoutShade = isOled ? MeadowSkylightScene.RGB(hex: 0x9B7036) : MeadowSkylightScene.RGB(hex: isDay ? 0xABC5BE : 0x89A59F)
        let snoutRect = CGRect(x: cowX - unit * 0.205, y: cy + unit * 0.018, width: unit * 0.41, height: unit * 0.215)
        ctx.fill(
            Path(ellipseIn: snoutRect),
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: snoutHi.color(opacity: 0.99), location: 0.0),
                    .init(color: snoutMid.color(opacity: 0.98), location: 0.55),
                    .init(color: snoutShade.color(opacity: 0.98), location: 1.0)
                ]),
                center: CGPoint(x: cowX - unit * 0.06, y: cy + unit * 0.06),
                startRadius: 0,
                endRadius: unit * 0.30
            )
        )

        // 2. Mie (3D Dehua White-Celadon Porcelain "咩")
        let sy = sheepBaseY - unit * 0.37 + bobSheep
        let woolHi: MeadowSkylightScene.RGB = isOled ? .init(hex: 0xF7D797) : (isDay ? .init(hex: 0xEDF6F3) : .init(hex: 0xDDEEE8))
        let woolMid: MeadowSkylightScene.RGB = isOled ? .init(hex: 0xDDAE66) : (isDay ? .init(hex: 0xDAEBE5) : .init(hex: 0xC0DAD2))
        let woolShade: MeadowSkylightScene.RGB = isOled ? .init(hex: 0xA27437) : (isDay ? .init(hex: 0xA8C6BE) : .init(hex: 0x799D96))

        // Sculpted warm-amber gold curved horns (no black border!)
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            let shp = MeadowVectorPaths.sculptedSheepHornPath(centerX: sheepX, centerY: sy, unit: unit, side: sx)
            ctx.fill(
                shp,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: MeadowSkylightScene.RGB(hex: 0xF4DC9F).color(), location: 0.0),
                        .init(color: MeadowSkylightScene.RGB(hex: 0xDE9B3C).color(), location: 0.48),
                        .init(color: MeadowSkylightScene.RGB(hex: 0xA86014).color(), location: 1.0)
                    ]),
                    startPoint: CGPoint(x: sheepX + sx * unit * 0.16, y: sy - unit * 0.42),
                    endPoint: CGPoint(x: sheepX + sx * unit * 0.28, y: sy - unit * 0.18)
                )
            )
            if !compactDetail {
                var hornSheen = Path()
                hornSheen.move(to: CGPoint(x: sheepX + sx * unit * 0.125, y: sy - unit * 0.285))
                hornSheen.addQuadCurve(
                    to: CGPoint(x: sheepX + sx * unit * 0.275, y: sy - unit * 0.235),
                    control: CGPoint(x: sheepX + sx * unit * 0.235, y: sy - unit * 0.395)
                )
                ctx.stroke(
                    hornSheen,
                    with: .color(MeadowSkylightScene.RGB(hex: 0xFBF2D6).color(opacity: isOled ? 0.34 : 0.48)),
                    style: StrokeStyle(lineWidth: max(0.7, unit * 0.018), lineCap: .round)
                )
            }
        }

        // Overlapping 3D volumetric Dehua porcelain cloud-wool puffs (individually radial-shaded)
        let woolLobes: [CGRect] = [
            CGRect(x: sheepX - unit * 0.32, y: sy - unit * 0.16, width: unit * 0.38, height: unit * 0.38),
            CGRect(x: sheepX - unit * 0.06, y: sy - unit * 0.16, width: unit * 0.38, height: unit * 0.38),
            CGRect(x: sheepX - unit * 0.29, y: sy - unit * 0.08, width: unit * 0.58, height: unit * 0.42),
            CGRect(x: sheepX - unit * 0.25, y: sy - unit * 0.32, width: unit * 0.50, height: unit * 0.42)
        ]
        for lobeRect in woolLobes {
            let lFocal = CGPoint(x: lobeRect.midX - lobeRect.width * 0.22, y: lobeRect.midY - lobeRect.height * 0.24)
            ctx.fill(
                Path(ellipseIn: lobeRect),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: woolHi.color(), location: 0.0),
                        .init(color: woolMid.color(), location: 0.54),
                        .init(color: woolShade.color(), location: 1.0)
                    ]),
                    center: lFocal,
                    startRadius: 0,
                    endRadius: max(lobeRect.width, lobeRect.height) * 0.78
                )
            )
        }

        // Soft ambient occlusion crease beneath wool crown framing the recessed porcelain face
        drawEllipticalGlowSwiftUI(
            in: &ctx,
            center: CGPoint(x: sheepX, y: sy + unit * 0.005),
            rx: unit * 0.215,
            ry: unit * 0.165,
            angle: 0,
            rgb: isOled ? MeadowSkylightScene.RGB(hex: 0x6A481E) : MeadowSkylightScene.RGB(hex: 0x7AA39B),
            centerAlpha: isDay ? 0.28 : 0.34
        )

        // Recessed Dehua porcelain face
        let faceHi = isOled ? MeadowSkylightScene.RGB(hex: 0xE5BA75) : MeadowSkylightScene.RGB(hex: isDay ? 0xE8F3EF : 0xD4E6E1)
        let faceMid = isOled ? MeadowSkylightScene.RGB(hex: 0xCE9F58) : MeadowSkylightScene.RGB(hex: isDay ? 0xD4E6E0 : 0xB9D3CC)
        let faceShade = isOled ? MeadowSkylightScene.RGB(hex: 0xA67938) : MeadowSkylightScene.RGB(hex: isDay ? 0xB2CBC3 : 0x8FAEA6)
        let faceRect = CGRect(x: sheepX - unit * 0.175, y: sy - unit * 0.118, width: unit * 0.35, height: unit * 0.27)
        ctx.fill(
            Path(ellipseIn: faceRect),
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: faceHi.color(), location: 0.0),
                    .init(color: faceMid.color(), location: 0.58),
                    .init(color: faceShade.color(), location: 1.0)
                ]),
                center: CGPoint(x: sheepX - unit * 0.05, y: sy - unit * 0.03),
                startRadius: 0,
                endRadius: unit * 0.28
            )
        )

        // Sculpted outer porcelain ears with translucent rose-porcelain inner ears
        let innerEarRGB = isOled
            ? MeadowSkylightScene.RGB(hex: 0x9C6E3A)
            : MeadowSkylightScene.RGB(hex: isDay ? 0xEEBEB2 : 0xB88B83)
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            let ex = sheepX + sx * unit * 0.23
            let ey = sy - unit * 0.078
            let xform = CGAffineTransform(rotationAngle: sx * 0.42).concatenating(CGAffineTransform(translationX: ex, y: ey))
            let outerEar = Path(ellipseIn: CGRect(x: -unit * 0.078, y: -unit * 0.038, width: unit * 0.156, height: unit * 0.076)).applying(xform)
            ctx.fill(
                outerEar,
                with: .radialGradient(
                    Gradient(colors: [woolMid.color(opacity: 0.98), woolShade.color(opacity: 0.98)]),
                    center: CGPoint(x: ex - unit * 0.02, y: ey - unit * 0.015),
                    startRadius: 0,
                    endRadius: unit * 0.11
                )
            )
            drawEllipticalGlowSwiftUI(
                in: &ctx,
                center: CGPoint(x: ex, y: ey),
                rx: unit * 0.052,
                ry: unit * 0.024,
                angle: sx * 0.42,
                rgb: innerEarRGB,
                centerAlpha: isDay ? 0.72 : 0.62
            )
        }

        if !compactDetail {
            // Silky top-left porcelain clearcoat bloom on Mie's crown
            drawEllipticalGlowSwiftUI(
                in: &ctx,
                center: CGPoint(x: sheepX - unit * 0.09, y: sy - unit * 0.24),
                rx: unit * 0.13,
                ry: unit * 0.055,
                angle: -0.22,
                rgb: isOled ? MeadowSkylightScene.RGB(hex: 0xFBE0A8) : MeadowSkylightScene.RGB(hex: 0xF5FBF8),
                centerAlpha: isOled ? 0.26 : (isDay ? 0.34 : 0.22)
            )

            // Ultra-soft translucent radial rose cheek glow
            let blushRGB = isOled ? MeadowSkylightScene.RGB(hex: 0xC88A45) : MeadowSkylightScene.RGB(hex: isDay ? 0xECA89A : 0xC98D82)
            for side in [-1.0, 1.0] {
                let sx = CGFloat(side)
                drawEllipticalGlowSwiftUI(
                    in: &ctx,
                    center: CGPoint(x: sheepX + sx * unit * 0.114, y: sy + unit * 0.034),
                    rx: unit * 0.056,
                    ry: unit * 0.034,
                    angle: 0,
                    rgb: blushRGB,
                    centerAlpha: isDay ? 0.26 : 0.18
                )
                drawEllipticalGlowSwiftUI(
                    in: &ctx,
                    center: CGPoint(x: cowX + sx * unit * 0.152, y: cy - unit * 0.018),
                    rx: unit * 0.054,
                    ry: unit * 0.032,
                    angle: 0,
                    rgb: blushRGB,
                    centerAlpha: isDay ? 0.22 : 0.15
                )
            }

            // Expressive obsidian-glaze eyes with dual specular catchlights
            let eyeDeep = MeadowSkylightScene.RGB(hex: 0x0C1A18)
            let eyeMid = MeadowSkylightScene.RGB(hex: 0x203835)
            let er = max(1.15, unit * 0.039)
            let catchR = max(0.55, er * 0.36)
            let subCatchR = max(0.35, er * 0.18)
            let mieBlink = isPlaying ? MeadowSkylightScene.blinkFactor(at: phaseTime, period: 4.8, phaseOffset: 0.0) : 1.0
            let mouBlink = isPlaying ? MeadowSkylightScene.blinkFactor(at: phaseTime, period: 5.7, phaseOffset: 2.3) : 1.0

            for side in [-1.0, 1.0] {
                let sx = CGFloat(side)
                let ex = sheepX + sx * unit * 0.086
                let ey = sy - unit * 0.008
                if mieBlink < 0.35 {
                    var smile = Path()
                    smile.move(to: CGPoint(x: ex - er * 1.1, y: ey + er * 0.15))
                    smile.addQuadCurve(to: CGPoint(x: ex + er * 1.1, y: ey + er * 0.15), control: CGPoint(x: ex, y: ey - er * 0.95))
                    ctx.stroke(smile, with: .color(eyeDeep.color(opacity: 0.86)), style: StrokeStyle(lineWidth: max(1.0, unit * 0.032), lineCap: .round))
                } else {
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: ex - er, y: ey - er, width: er * 2, height: er * 2)),
                        with: .radialGradient(
                            Gradient(colors: [eyeMid.color(opacity: 0.96), eyeDeep.color(opacity: 0.98)]),
                            center: CGPoint(x: ex - er * 0.25, y: ey - er * 0.25),
                            startRadius: 0,
                            endRadius: er * 1.25
                        )
                    )
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: ex - er * 0.34 - catchR, y: ey - er * 0.34 - catchR, width: catchR * 2, height: catchR * 2)),
                        with: .color(Color.white.opacity(isOled ? 0.72 : 0.95))
                    )
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: ex + er * 0.30 - subCatchR, y: ey + er * 0.30 - subCatchR, width: subCatchR * 2, height: subCatchR * 2)),
                        with: .color(MeadowSkylightScene.RGB(hex: 0xD8F2EC).color(opacity: isOled ? 0.45 : 0.65))
                    )
                }

                let cex = cowX + sx * unit * 0.106
                let cey = cy - unit * 0.080
                if mouBlink < 0.35 {
                    var restArc = Path()
                    restArc.move(to: CGPoint(x: cex - er * 1.1, y: cey))
                    restArc.addQuadCurve(to: CGPoint(x: cex + er * 1.1, y: cey), control: CGPoint(x: cex, y: cey + er * 0.85))
                    ctx.stroke(restArc, with: .color(MeadowSkylightScene.RGB(hex: 0xEAF3F0).color(opacity: 0.88)), style: StrokeStyle(lineWidth: max(1.0, unit * 0.032), lineCap: .round))
                } else {
                    let haloRGB = isOled ? MeadowSkylightScene.RGB(hex: 0xF5CE84) : MeadowSkylightScene.RGB(hex: 0xD8F0EA)
                    drawEllipticalGlowSwiftUI(in: &ctx, center: CGPoint(x: cex, y: cey), rx: er * 1.55, ry: er * 1.55, angle: 0, rgb: haloRGB, centerAlpha: isDay ? 0.22 : 0.55)
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: cex - er, y: cey - er, width: er * 2, height: er * 2)),
                        with: .radialGradient(
                            Gradient(colors: [eyeMid.color(opacity: 0.96), eyeDeep.color(opacity: 0.98)]),
                            center: CGPoint(x: cex - er * 0.25, y: cey - er * 0.25),
                            startRadius: 0,
                            endRadius: er * 1.25
                        )
                    )
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: cex - er * 0.34 - catchR, y: cey - er * 0.34 - catchR, width: catchR * 2, height: catchR * 2)),
                        with: .color(Color.white.opacity(isOled ? 0.75 : 0.96))
                    )
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: cex + er * 0.30 - subCatchR, y: cey + er * 0.30 - subCatchR, width: subCatchR * 2, height: subCatchR * 2)),
                        with: .color(MeadowSkylightScene.RGB(hex: 0xD8F2EC).color(opacity: isOled ? 0.45 : 0.65))
                    )
                }

                let nr = max(0.75, er * 0.52)
                ctx.fill(
                    Path(ellipseIn: CGRect(x: cowX + sx * unit * 0.066 - nr, y: cy + unit * 0.110 - nr * 0.8, width: nr * 2, height: nr * 1.6)),
                    with: .color(MeadowSkylightScene.RGB(hex: 0x627F7A).color(opacity: 0.52))
                )
            }

            var mieNose = Path()
            mieNose.move(to: CGPoint(x: sheepX - unit * 0.025, y: sy + unit * 0.046))
            mieNose.addQuadCurve(to: CGPoint(x: sheepX + unit * 0.025, y: sy + unit * 0.046), control: CGPoint(x: sheepX, y: sy + unit * 0.066))
            ctx.stroke(
                mieNose,
                with: .color(MeadowSkylightScene.RGB(hex: 0x5C7771).color(opacity: 0.58)),
                style: StrokeStyle(lineWidth: max(0.78, unit * 0.022), lineCap: .round)
            )
        }
    }

    private func drawFirefliesSwiftUI(in ctx: inout GraphicsContext, rect: CGRect, atm: MeadowSkylightScene.Atmosphere, intensity: Double) {
        for ff in MeadowSkylightScene.deterministicFireflies {
            let driftX = isPlaying ? CGFloat(sin(phaseTime * ff.speed + ff.phase) * 0.018) : 0
            let driftY = isPlaying ? CGFloat(cos(phaseTime * ff.speed * 0.8 + ff.phase) * 0.014) : 0
            let baseV = CGFloat(MeadowSkylightScene.foreMeadowV(u: Double(ff.u))) - ff.liftV
            let pt = CGPoint(x: (ff.u + driftX) * rect.width, y: (baseV + driftY) * rect.height)
            let pulse = isPlaying ? (0.45 + 0.55 * (0.5 + 0.5 * sin(phaseTime * 1.45 + ff.phase * 1.7))) : 0.72
            let alpha = intensity * pulse
            let haloR = max(3.6, rect.width * 0.0125)
            let coreR = max(1.15, rect.width * 0.0028)
            ctx.fill(
                Path(ellipseIn: CGRect(x: pt.x - haloR, y: pt.y - haloR, width: haloR * 2, height: haloR * 2)),
                with: .radialGradient(
                    Gradient(colors: [atm.celestialHalo.color(opacity: alpha * 0.46), atm.celestialHalo.color(opacity: 0.0)]),
                    center: pt,
                    startRadius: 0,
                    endRadius: haloR
                )
            )
            ctx.fill(Path(ellipseIn: CGRect(x: pt.x - coreR, y: pt.y - coreR, width: coreR * 2, height: coreR * 2)), with: .color(atm.celestialCore.color(opacity: alpha * 0.95)))
        }
    }

    /// Dense smooth gradient-shaded prairie blades with backlit tips & feathered panicle puffs (ZERO aliased outline strokes!).
    private func drawPrairieGrassLayerSwiftUI(
        in ctx: inout GraphicsContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        foreground: Bool
    ) {
        let baseRGB = foreground ? atm.foreGrass : atm.foreMeadow
        let midRGB = foreground
            ? MeadowSkylightScene.RGB.lerp(atm.foreGrass, atm.foreMeadow, t: 0.55)
            : MeadowSkylightScene.RGB.lerp(atm.foreMeadow, atm.midHill, t: 0.45)
        let tipRGB = MeadowSkylightScene.RGB.lerp(atm.midHillRim, atm.celestialCore, t: foreground ? 0.36 : 0.24)
        let plumeRGB = MeadowSkylightScene.RGB.lerp(atm.midHillRim, atm.celestialCore, t: 0.62)
        let baseHalfW = max(0.95, rect.width * (foreground ? 0.0025 : 0.0018))

        var blades = Path()
        var plumes = Path()
        var paniclePuffs: [(pt: CGPoint, rx: CGFloat, ry: CGFloat, angle: CGFloat)] = []

        for blade in MeadowSkylightScene.deterministicPrairieBlades where blade.isForeground == foreground {
            let gust = MeadowSkylightScene.windDepression(u: blade.u, phaseTime: phaseTime, isPlaying: isPlaying, wash: wash)
            let flutter = isPlaying ? sin(phaseTime * 2.1 + blade.phaseOffset) * 0.06 : 0.0
            let bend = blade.naturalLean + gust * 0.58 + flutter
            let baseV = MeadowSkylightScene.foreMeadowV(u: blade.u) + blade.depthOffsetV
            let bx = CGFloat(blade.u) * rect.width
            let by = CGFloat(baseV) * rect.height
            let h = rect.height * CGFloat(blade.heightNorm * (1.0 - gust * 0.26))
            let tipX = bx + h * CGFloat(bend)
            let tipY = by - h * CGFloat(max(0.42, 1.0 - gust * 0.34))
            let ctrlX = bx + h * CGFloat(bend * 0.36)
            let ctrlY = by - h * 0.62

            MeadowVectorPaths.appendTaperedBlade(
                to: &blades,
                bx: bx,
                by: by,
                ctrlX: ctrlX,
                ctrlY: ctrlY,
                tipX: tipX,
                tipY: tipY,
                baseHalfW: baseHalfW
            )

            if blade.hasReedPlume {
                let pLen = max(4.2, h * 0.25)
                MeadowVectorPaths.appendFeatheryPanicle(
                    to: &plumes,
                    tipX: tipX,
                    tipY: tipY,
                    ctrlX: ctrlX,
                    ctrlY: ctrlY,
                    plumeLen: pLen
                )
                let ang = atan2(tipY - ctrlY, tipX - ctrlX)
                let puffCenter = CGPoint(x: tipX + cos(ang) * pLen * 0.36, y: tipY + sin(ang) * pLen * 0.36)
                paniclePuffs.append((pt: puffCenter, rx: pLen * 0.72, ry: pLen * 0.30, angle: ang))
            }
        }

        // Smooth 3-stop backlit gradient across all grass blades (ZERO hard outline strokes!)
        let bladeAlpha: Double = foreground ? 0.90 : 0.62
        ctx.fill(
            blades,
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: tipRGB.color(opacity: bladeAlpha), location: 0.0),
                    .init(color: midRGB.color(opacity: bladeAlpha), location: 0.42),
                    .init(color: baseRGB.color(opacity: bladeAlpha), location: 1.0)
                ]),
                startPoint: CGPoint(x: rect.midX, y: rect.height * 0.64),
                endPoint: CGPoint(x: rect.midX, y: rect.height * 0.96)
            )
        )

        for puff in paniclePuffs {
            drawEllipticalGlowSwiftUI(
                in: &ctx,
                center: puff.pt,
                rx: puff.rx,
                ry: puff.ry,
                angle: puff.angle,
                rgb: plumeRGB,
                centerAlpha: foreground ? 0.42 : 0.26
            )
        }
        ctx.stroke(
            plumes,
            with: .color(plumeRGB.color(opacity: foreground ? 0.56 : 0.34)),
            style: StrokeStyle(lineWidth: max(0.65, rect.width * 0.0011), lineCap: .round)
        )
    }

    private func drawForeFramingReedsSwiftUI(
        in ctx: inout GraphicsContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere
    ) {
        let deepRGB = MeadowSkylightScene.RGB.lerp(atm.foreGrass, MeadowSkylightScene.RGB(hex: 0x051412), t: 0.45)
        let tipRGB = MeadowSkylightScene.RGB.lerp(atm.foreMeadow, atm.midHillRim, t: 0.28)
        let baseHalfW = max(1.6, rect.width * 0.0044)
        var path = Path()
        for reed in MeadowSkylightScene.deterministicForeFramingReeds {
            let gust = MeadowSkylightScene.windDepression(u: reed.u, phaseTime: phaseTime, isPlaying: isPlaying, wash: wash)
            let sway = isPlaying ? sin(phaseTime * 1.7 + reed.phase) * 0.05 : 0.0
            let dir: Double = reed.u < 0.5 ? 1.0 : -0.65
            let bend = (reed.lean + gust * 0.36 + sway) * dir
            let bx = CGFloat(reed.u) * rect.width
            let by = rect.height * 1.015
            let h = rect.height * CGFloat(reed.heightNorm)
            let tipX = bx + h * CGFloat(bend)
            let tipY = by - h
            let ctrlX = bx + h * CGFloat(bend * 0.38)
            let ctrlY = by - h * 0.58
            MeadowVectorPaths.appendTaperedBlade(
                to: &path,
                bx: bx,
                by: by,
                ctrlX: ctrlX,
                ctrlY: ctrlY,
                tipX: tipX,
                tipY: tipY,
                baseHalfW: baseHalfW
            )
        }
        ctx.fill(
            path,
            with: .linearGradient(
                Gradient(colors: [tipRGB.color(opacity: 0.44), deepRGB.color(opacity: 0.62)]),
                startPoint: CGPoint(x: rect.midX, y: rect.height * 0.80),
                endPoint: CGPoint(x: rect.midX, y: rect.height)
            )
        )
    }

    private func drawDriftSeedsSwiftUI(in ctx: inout GraphicsContext, rect: CGRect, atm: MeadowSkylightScene.Atmosphere) {
        var tails = Path()
        let speedBoost: Double = (wash == .breezePink) ? 1.85 : 1.0
        for seed in MeadowSkylightScene.deterministicDriftSeeds {
            let travel = isPlaying ? (phaseTime * seed.speed * speedBoost) : 0.0
            let u = (seed.u + travel).truncatingRemainder(dividingBy: 1.08) - 0.04
            let v = seed.v + (isPlaying ? sin(phaseTime * 0.85 + seed.phase) * 0.022 : 0.0)
            let pt = CGPoint(x: CGFloat(u) * rect.width, y: CGFloat(v) * rect.height)
            let r = max(0.95, seed.size * (rect.width / 460.0))
            drawEllipticalGlowSwiftUI(in: &ctx, center: pt, rx: r * 3.4, ry: r * 3.4, angle: 0, rgb: atm.celestialCore, centerAlpha: wash == .breezePink ? 0.38 : 0.24)
            ctx.fill(Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)), with: .color(atm.celestialCore.color(opacity: wash == .breezePink ? 0.78 : 0.56)))
            tails.move(to: CGPoint(x: pt.x - r * (wash == .breezePink ? 3.4 : 2.2), y: pt.y + r * 0.9))
            tails.addLine(to: pt)
        }
        ctx.stroke(tails, with: .color(atm.celestialCore.color(opacity: wash == .breezePink ? 0.36 : 0.22)), style: StrokeStyle(lineWidth: max(0.55, rect.width * 0.0011), lineCap: .round))
    }

    private func drawWeatherLightSwiftUI(
        in ctx: inout GraphicsContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        style: TidestonePaletteStyle
    ) {
        let isDay = (style == .dayPaper)
        switch wash {
        case .rainBrown, .distantThunder:
            let isStorm = (wash == .distantThunder)
            if isStorm {
                // Soft under-cloud volumetric sheet-lightning bloom (zero rectangular flash!)
                let flash = isPlaying ? (0.09 + pow(max(0.0, sin(phaseTime * 0.62)), 5.0) * 0.24) : 0.11
                drawEllipticalGlowSwiftUI(
                    in: &ctx,
                    center: CGPoint(x: rect.width * 0.56, y: rect.height * 0.28),
                    rx: rect.width * 0.52,
                    ry: rect.height * 0.26,
                    angle: -0.05,
                    rgb: atm.celestialHalo,
                    centerAlpha: flash
                )
            }
            // Dual-depth silky tapered raindrop streaks (zero blunt stick lines)
            var backRain = Path()
            var foreRain = Path()
            let count = compactDetail ? 20 : 48
            let slant: CGFloat = isStorm ? -0.34 : -0.20
            for i in 0..<count {
                let isFore = (i % 3 == 0)
                let seed = Double(i) * 1.6180339
                let ux = (seed * 0.73).truncatingRemainder(dividingBy: 0.94) + 0.03
                let speed = isPlaying ? (phaseTime * (0.34 + Double(i % 5) * 0.06)) : 0.0
                let vy = (seed * 1.9 + speed).truncatingRemainder(dividingBy: 0.88)
                let start = CGPoint(x: CGFloat(ux) * rect.width, y: CGFloat(vy) * rect.height)
                let len = rect.height * (isFore ? 0.068 : 0.046)
                let end = CGPoint(x: start.x + len * slant, y: start.y + len)
                if isFore {
                    MeadowVectorPaths.appendTaperedRainStreak(to: &foreRain, start: start, end: end, maxHalfWidth: max(0.75, rect.width * 0.0014))
                } else {
                    MeadowVectorPaths.appendTaperedRainStreak(to: &backRain, start: start, end: end, maxHalfWidth: max(0.55, rect.width * 0.00095))
                }
            }
            ctx.fill(backRain, with: .color(atm.celestialCore.color(opacity: isDay ? 0.34 : 0.24)))
            ctx.fill(foreRain, with: .color(atm.celestialCore.color(opacity: isDay ? 0.56 : 0.44)))

            if !compactDetail {
                for rip in MeadowSkylightScene.deterministicRainRipples {
                    let cyc = isPlaying ? ((phaseTime * 0.45 + rip.phase).truncatingRemainder(dividingBy: 1.0)) : ((rip.phase * 0.27).truncatingRemainder(dividingBy: 0.75) + 0.2)
                    let rx = rect.width * 0.019 * rip.scale * CGFloat(0.45 + cyc * 0.90)
                    let ry = rx * 0.34
                    let cx = CGFloat(rip.u) * rect.width
                    let cy = CGFloat(rip.v) * rect.height
                    let alpha = (1.0 - cyc) * (1.0 - cyc * 0.4) * (isDay ? 0.36 : 0.26)
                    drawEllipticalGlowSwiftUI(in: &ctx, center: CGPoint(x: cx, y: cy), rx: rx * 1.28, ry: ry * 1.28, angle: 0, rgb: atm.celestialCore, centerAlpha: alpha * 0.34)
                    ctx.stroke(
                        Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2)),
                        with: .color(atm.celestialCore.color(opacity: alpha * 0.68)),
                        lineWidth: max(0.55, rect.width * 0.00085)
                    )
                }
            }

        case .breezePink:
            // Feathered tapered wind-stream ribbons dissolving gracefully at both tips
            let bandCount = compactDetail ? 3 : 5
            for band in 0..<bandCount {
                let baseY = rect.height * CGFloat(0.20 + Double(band) * 0.13)
                let shift = isPlaying ? (phaseTime * (0.14 + Double(band) * 0.02) + Double(band) * 0.27).truncatingRemainder(dividingBy: 1.0) : (Double(band) * 0.19)
                let startU = shift * 0.42 + 0.03
                let spanU = 0.48
                let hw = max(1.1, rect.height * (band % 2 == 0 ? 0.0044 : 0.0032))
                let ribbon = MeadowVectorPaths.featheredWindRibbonPath(
                    in: rect,
                    baseY: baseY,
                    startU: startU,
                    spanU: spanU,
                    phaseTime: isPlaying ? phaseTime : 0.0,
                    band: band,
                    maxHalfWidth: hw
                )
                let midAlpha = isDay ? 0.42 : 0.28
                ctx.fill(
                    ribbon,
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: atm.celestialCore.color(opacity: 0.0), location: 0.0),
                            .init(color: atm.celestialCore.color(opacity: midAlpha), location: 0.28),
                            .init(color: atm.celestialCore.color(opacity: midAlpha * 0.85), location: 0.72),
                            .init(color: atm.celestialCore.color(opacity: 0.0), location: 1.0)
                        ]),
                        startPoint: CGPoint(x: CGFloat(startU) * rect.width, y: baseY),
                        endPoint: CGPoint(x: CGFloat(startU + spanU) * rect.width, y: baseY)
                    )
                )
            }

        case .mistWhite:
            // 4 multi-plane feathered volumetric mountain fog ribbons (0.0 -> alpha -> alpha*0.72 -> 0.0)
            let planes: [(v: Double, thick: Double, alphaDay: Double, alphaNight: Double, ph: Double)] = compactDetail
                ? [(0.54, 0.085, 0.44, 0.30, 0.4), (0.76, 0.095, 0.38, 0.26, 2.1)]
                : [
                    (0.45, 0.075, 0.38, 0.24, 0.2),
                    (0.56, 0.098, 0.50, 0.34, 1.5),
                    (0.69, 0.092, 0.44, 0.30, 2.8),
                    (0.83, 0.085, 0.34, 0.22, 4.1)
                ]
            let fogRGB = MeadowSkylightScene.RGB.lerp(atm.valleyMist, atm.celestialCore, t: 0.48)
            for pl in planes {
                let ph = pl.ph + (isPlaying ? phaseTime * 0.32 : 0.0)
                let fog = MeadowVectorPaths.fogRibbonPath(in: rect, baseV: pl.v, thicknessNorm: pl.thick, phase: ph)
                let alpha = isDay ? pl.alphaDay : pl.alphaNight
                ctx.fill(
                    fog,
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: fogRGB.color(opacity: 0.0), location: 0.0),
                            .init(color: fogRGB.color(opacity: alpha), location: 0.35),
                            .init(color: fogRGB.color(opacity: alpha * 0.72), location: 0.68),
                            .init(color: fogRGB.color(opacity: 0.0), location: 1.0)
                        ]),
                        startPoint: CGPoint(x: rect.midX, y: CGFloat(pl.v - pl.thick * 0.62) * rect.height),
                        endPoint: CGPoint(x: rect.midX, y: CGFloat(pl.v + pl.thick * 0.62) * rect.height)
                    )
                )
            }

        case .streamWater, .kilnOvertone:
            let count = compactDetail ? 6 : 14
            for i in 0..<count {
                let seed = Double(i) * 2.39996
                let driftX = isPlaying ? sin(phaseTime * 0.42 + seed) * 0.028 : 0.0
                let ux = abs((seed * 0.61 + driftX).truncatingRemainder(dividingBy: 0.88)) + 0.06
                let vy = 0.42 + abs((seed * 0.37).truncatingRemainder(dividingBy: 0.36))
                let pt = CGPoint(x: CGFloat(ux) * rect.width, y: CGFloat(vy) * rect.height)
                let r = max(1.0, rect.width * 0.0024)
                drawEllipticalGlowSwiftUI(in: &ctx, center: pt, rx: r * 3.8, ry: r * 3.8, angle: 0, rgb: atm.celestialCore, centerAlpha: isDay ? 0.34 : 0.26)
                ctx.fill(Path(ellipseIn: CGRect(x: pt.x - r * 0.65, y: pt.y - r * 0.65, width: r * 1.3, height: r * 1.3)), with: .color(atm.celestialCore.color(opacity: isDay ? 0.56 : 0.42)))
            }
        }
    }
}

/// Sculpted 3D Recessed Porcelain Skylight Medallion Seal (harmonized with AppIcon-Light / AppIcon-Dark).
public struct TidestoneArtistChopView: View {
    public var size: CGFloat = 19
    public var isNight: Bool = false

    public init(size: CGFloat = 19, isNight: Bool = false) {
        self.size = size
        self.isNight = isNight
    }

    public var body: some View {
        let ringHi = MeadowSkylightScene.RGB(hex: isNight ? 0x3A6E6B : 0xFFFFFF).color()
        let ringMid = MeadowSkylightScene.RGB(hex: isNight ? 0x1E4543 : 0xDDF1EA).color()
        let ringLo = MeadowSkylightScene.RGB(hex: isNight ? 0x09191B : 0xA8CFC3).color()
        let wellTop = MeadowSkylightScene.RGB(hex: isNight ? 0x0A1A1D : 0xCEEBE2).color()
        let wellBot = MeadowSkylightScene.RGB(hex: isNight ? 0x1A3D3E : 0xF7F2E4).color()
        let sunHi = MeadowSkylightScene.RGB(hex: 0xFFFDF5).color()
        let sunLo = MeadowSkylightScene.RGB(hex: isNight ? 0xE6A75A : 0xEB9D54).color()
        let hillTop = MeadowSkylightScene.RGB(hex: isNight ? 0x2E6B64 : 0x438C7C).color()
        let hillBot = MeadowSkylightScene.RGB(hex: isNight ? 0x133835 : 0x1D5B4E).color()
        let rimGlow = MeadowSkylightScene.RGB(hex: isNight ? 0x8DE0CE : 0xF5FCF9).color()

        Canvas { ctx, canvasSize in
            let s = min(canvasSize.width, canvasSize.height)
            let center = CGPoint(x: s * 0.5, y: s * 0.5)
            let outerR = s * 0.47
            let innerR = s * 0.365

            // Sculpted beveled porcelain medallion ring
            let outerPath = Path(ellipseIn: CGRect(x: center.x - outerR, y: center.y - outerR, width: outerR * 2, height: outerR * 2))
            ctx.fill(
                outerPath,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: ringHi, location: 0.0),
                        .init(color: ringMid, location: 0.50),
                        .init(color: ringLo, location: 1.0)
                    ]),
                    startPoint: CGPoint(x: s * 0.12, y: s * 0.12),
                    endPoint: CGPoint(x: s * 0.88, y: s * 0.88)
                )
            )

            // Clipped recessed skylight well
            let wellPath = Path(ellipseIn: CGRect(x: center.x - innerR, y: center.y - innerR, width: innerR * 2, height: innerR * 2))
            var inner = ctx
            inner.clip(to: wellPath)
            inner.fill(
                wellPath,
                with: .linearGradient(
                    Gradient(colors: [wellTop, wellBot]),
                    startPoint: CGPoint(x: s * 0.5, y: center.y - innerR),
                    endPoint: CGPoint(x: s * 0.5, y: center.y + innerR * 0.45)
                )
            )

            // Volumetric 3D apricot sun / lunar pearl
            let sunC = CGPoint(x: s * 0.5, y: s * 0.365)
            let sunR = s * 0.125
            inner.fill(
                Path(ellipseIn: CGRect(x: sunC.x - sunR, y: sunC.y - sunR, width: sunR * 2, height: sunR * 2)),
                with: .radialGradient(
                    Gradient(colors: [sunHi, sunLo]),
                    center: CGPoint(x: sunC.x - sunR * 0.32, y: sunC.y - sunR * 0.32),
                    startRadius: 0,
                    endRadius: sunR * 1.45
                )
            )

            // Silky sculpted emerald hill crest
            var hill = Path()
            hill.move(to: CGPoint(x: 0, y: s * 0.66))
            hill.addQuadCurve(to: CGPoint(x: s, y: s * 0.62), control: CGPoint(x: s * 0.50, y: s * 0.50))
            hill.addLine(to: CGPoint(x: s, y: s))
            hill.addLine(to: CGPoint(x: 0, y: s))
            hill.closeSubpath()
            inner.fill(
                hill,
                with: .linearGradient(
                    Gradient(colors: [hillTop, hillBot]),
                    startPoint: CGPoint(x: s * 0.5, y: s * 0.55),
                    endPoint: CGPoint(x: s * 0.5, y: s * 0.90)
                )
            )

            // Subtle recessed top-left inner cavity shadow
            inner.stroke(
                Path(ellipseIn: CGRect(x: center.x - innerR + s * 0.025, y: center.y - innerR + s * 0.025, width: innerR * 2, height: innerR * 2)),
                with: .color(Color(.sRGB, red: 0.04, green: 0.12, blue: 0.11, opacity: isNight ? 0.52 : 0.22)),
                lineWidth: max(0.9, s * 0.065)
            )

            // Delicate lower-right inner porcelain bevel catchlight
            ctx.stroke(
                wellPath,
                with: .color(rimGlow.opacity(isNight ? 0.28 : 0.55)),
                lineWidth: max(0.5, s * 0.028)
            )
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Sculpted 3D Recessed-Aperture Porcelain Brand Crest (1:1 unified with AppIcon-Light.png & AppIcon-Dark.png).
public struct TidestoneBrandCrestView: View {
    public let isNight: Bool
    public var size: CGFloat = 28

    public init(isNight: Bool, size: CGFloat = 28) {
        self.isNight = isNight
        self.size = size
    }

    public var body: some View {
        let tileTL = MeadowSkylightScene.RGB(hex: isNight ? 0x142A2C : 0xF5FCF9).color()
        let tileBR = MeadowSkylightScene.RGB(hex: isNight ? 0x061012 : 0xBDE2D6).color()
        let ringHi = MeadowSkylightScene.RGB(hex: isNight ? 0x356A67 : 0xFFFFFF).color()
        let ringMid = MeadowSkylightScene.RGB(hex: isNight ? 0x1D4543 : 0xE7F6F1).color()
        let ringLo = MeadowSkylightScene.RGB(hex: isNight ? 0x071517 : 0xA9D2C5).color()
        let skyTop = MeadowSkylightScene.RGB(hex: isNight ? 0x0B1B1E : 0xC6E7DD).color()
        let skyMid = MeadowSkylightScene.RGB(hex: isNight ? 0x132C2F : 0xE2F5EE).color()
        let skyBot = MeadowSkylightScene.RGB(hex: isNight ? 0x1C3D3F : 0xF7F6EC).color()
        let sunHi = MeadowSkylightScene.RGB(hex: 0xFFFDF7).color()
        let sunMid = MeadowSkylightScene.RGB(hex: 0xFBD29E).color()
        let sunBot = MeadowSkylightScene.RGB(hex: 0xE6924A).color()
        let farHillTop = MeadowSkylightScene.RGB(hex: isNight ? 0x1B3E3E : 0x82BCB0).color()
        let farHillBot = MeadowSkylightScene.RGB(hex: isNight ? 0x132E30 : 0x62A095).color()
        let midHillTop = MeadowSkylightScene.RGB(hex: isNight ? 0x265955 : 0x529A8C).color()
        let midHillBot = MeadowSkylightScene.RGB(hex: isNight ? 0x163D3B : 0x357D70).color()
        let foreHillTop = MeadowSkylightScene.RGB(hex: isNight ? 0x1A4945 : 0x266E60).color()
        let foreHillBot = MeadowSkylightScene.RGB(hex: isNight ? 0x0B2624 : 0x12473D).color()
        let rimSheen = MeadowSkylightScene.RGB(hex: isNight ? 0x8CE0CE : 0xF6FDFB).color()
        let border = MeadowSkylightScene.RGB(hex: isNight ? 0x254546 : 0xC2E0D6).color()

        Canvas { ctx, canvasSize in
            let s = min(canvasSize.width, canvasSize.height)
            let rect = CGRect(x: 0.5, y: 0.5, width: s - 1.0, height: s - 1.0)
            let tile = RoundedRectangle(cornerRadius: s * 0.235, style: .continuous).path(in: rect)
            ctx.clip(to: tile)

            // 1. Soft mint-celadon / obsidian-kiln studio backdrop
            ctx.fill(
                Path(rect),
                with: .linearGradient(
                    Gradient(colors: [tileTL, tileBR]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: s, y: s)
                )
            )

            let center = CGPoint(x: s * 0.5, y: s * 0.5)
            let outerR = s * 0.42
            let innerR = s * 0.348

            // 2. Soft outer porcelain drop shadow under the medallion ring
            let shadowC = CGPoint(x: center.x + s * 0.025, y: center.y + s * 0.032)
            let shadowR = outerR * 1.14
            ctx.fill(
                Path(ellipseIn: CGRect(x: shadowC.x - shadowR, y: shadowC.y - shadowR, width: shadowR * 2, height: shadowR * 2)),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: Color(.sRGB, red: 0.03, green: 0.11, blue: 0.10, opacity: isNight ? 0.55 : 0.22), location: 0.55),
                        .init(color: Color(.sRGB, red: 0.03, green: 0.11, blue: 0.10, opacity: 0.0), location: 1.0)
                    ]),
                    center: shadowC,
                    startRadius: 0,
                    endRadius: shadowR
                )
            )

            // 3. Sculpted 3D circular medallion ring with diagonal porcelain bevel lighting
            let outerRing = Path(ellipseIn: CGRect(x: center.x - outerR, y: center.y - outerR, width: outerR * 2, height: outerR * 2))
            ctx.fill(
                outerRing,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: ringHi, location: 0.0),
                        .init(color: ringMid, location: 0.48),
                        .init(color: ringLo, location: 1.0)
                    ]),
                    startPoint: CGPoint(x: s * 0.14, y: s * 0.14),
                    endPoint: CGPoint(x: s * 0.86, y: s * 0.86)
                )
            )

            // 4. Recessed circular skylight aperture
            let aperture = Path(ellipseIn: CGRect(x: center.x - innerR, y: center.y - innerR, width: innerR * 2, height: innerR * 2))
            var innerCtx = ctx
            innerCtx.clip(to: aperture)

            innerCtx.fill(
                aperture,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: skyTop, location: 0.0),
                        .init(color: skyMid, location: 0.46),
                        .init(color: skyBot, location: 1.0)
                    ]),
                    startPoint: CGPoint(x: s * 0.5, y: center.y - innerR),
                    endPoint: CGPoint(x: s * 0.5, y: center.y + innerR * 0.40)
                )
            )

            let sunC = CGPoint(x: s * 0.492, y: s * 0.342)
            let sunR = s * 0.082

            // Gossamer concentric celestial rings + delicate orbital arc (matching AppIcon)
            for (scale, alpha) in [(1.58, isNight ? 0.24 : 0.34), (2.22, isNight ? 0.14 : 0.20)] {
                let rr = sunR * CGFloat(scale)
                innerCtx.stroke(
                    Path(ellipseIn: CGRect(x: sunC.x - rr, y: sunC.y - rr, width: rr * 2, height: rr * 2)),
                    with: .color(rimSheen.opacity(alpha)),
                    lineWidth: max(0.55, s * 0.014)
                )
            }
            var orbit = Path()
            orbit.move(to: CGPoint(x: s * 0.24, y: s * 0.46))
            orbit.addQuadCurve(to: CGPoint(x: s * 0.76, y: s * 0.44), control: CGPoint(x: s * 0.50, y: s * 0.27))
            innerCtx.stroke(orbit, with: .color(rimSheen.opacity(isNight ? 0.18 : 0.30)), lineWidth: max(0.5, s * 0.012))

            // Subtle nocturnal starlight halos
            if isNight {
                for (sx, sy) in [(0.31, 0.27), (0.39, 0.23), (0.60, 0.23), (0.68, 0.29)] {
                    let sp = CGPoint(x: s * CGFloat(sx), y: s * CGFloat(sy))
                    let sr = max(0.65, s * 0.012)
                    let hr = sr * 3.0
                    innerCtx.fill(
                        Path(ellipseIn: CGRect(x: sp.x - hr, y: sp.y - hr, width: hr * 2, height: hr * 2)),
                        with: .radialGradient(
                            Gradient(colors: [sunHi.opacity(0.45), sunHi.opacity(0.0)]),
                            center: sp,
                            startRadius: 0,
                            endRadius: hr
                        )
                    )
                    innerCtx.fill(Path(ellipseIn: CGRect(x: sp.x - sr, y: sp.y - sr, width: sr * 2, height: sr * 2)), with: .color(sunHi.opacity(0.95)))
                }
            }

            // Soft celestial corona glow
            let glowR = sunR * 2.2
            innerCtx.fill(
                Path(ellipseIn: CGRect(x: sunC.x - glowR, y: sunC.y - glowR, width: glowR * 2, height: glowR * 2)),
                with: .radialGradient(
                    Gradient(colors: [sunMid.opacity(isNight ? 0.26 : 0.36), sunMid.opacity(0.0)]),
                    center: sunC,
                    startRadius: sunR * 0.4,
                    endRadius: glowR
                )
            )

            // 3D Sculpted Crescent Moon (Night) or 3D Volumetric Sun Sphere (Day)
            if isNight {
                let moon = MeadowVectorPaths.sculptedCrescentMoonPath(center: sunC, radius: sunR)
                innerCtx.fill(
                    moon,
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: sunHi, location: 0.0),
                            .init(color: sunMid, location: 0.58),
                            .init(color: sunBot, location: 1.0)
                        ]),
                        startPoint: CGPoint(x: sunC.x - sunR, y: sunC.y - sunR),
                        endPoint: CGPoint(x: sunC.x + sunR, y: sunC.y + sunR)
                    )
                )
            } else {
                innerCtx.fill(
                    Path(ellipseIn: CGRect(x: sunC.x - sunR, y: sunC.y - sunR, width: sunR * 2, height: sunR * 2)),
                    with: .radialGradient(
                        Gradient(stops: [
                            .init(color: sunHi, location: 0.0),
                            .init(color: sunMid, location: 0.56),
                            .init(color: sunBot, location: 1.0)
                        ]),
                        center: CGPoint(x: sunC.x - sunR * 0.30, y: sunC.y - sunR * 0.30),
                        startRadius: 0,
                        endRadius: sunR * 1.42
                    )
                )
            }

            // Two volumetric 3D radial-shaded miniature porcelain pearls on the orbital arc
            let pr = max(1.1, s * 0.025)
            let pearlHi = MeadowSkylightScene.RGB(hex: isNight ? 0xD8FAF2 : 0xFFFFFF).color()
            let pearlLo = MeadowSkylightScene.RGB(hex: isNight ? 0x57B5AA : 0xB8D8CE).color()
            for (px, py) in [(s * 0.305, s * 0.412), (s * 0.678, s * 0.398)] {
                innerCtx.fill(
                    Path(ellipseIn: CGRect(x: px - pr, y: py - pr, width: pr * 2, height: pr * 2)),
                    with: .radialGradient(
                        Gradient(colors: [pearlHi, pearlLo]),
                        center: CGPoint(x: px - pr * 0.32, y: py - pr * 0.32),
                        startRadius: 0,
                        endRadius: pr * 1.4
                    )
                )
            }

            // 5. Three silky overlapping sculpted emerald-celadon hills (matching AppIcon-Light & AppIcon-Dark)
            var farH = Path()
            farH.move(to: CGPoint(x: 0, y: s * 0.45))
            farH.addQuadCurve(to: CGPoint(x: s, y: s * 0.49), control: CGPoint(x: s * 0.44, y: s * 0.45))
            farH.addLine(to: CGPoint(x: s, y: s))
            farH.addLine(to: CGPoint(x: 0, y: s))
            farH.closeSubpath()
            innerCtx.fill(
                farH,
                with: .linearGradient(
                    Gradient(colors: [farHillTop, farHillBot]),
                    startPoint: CGPoint(x: s * 0.5, y: s * 0.44),
                    endPoint: CGPoint(x: s * 0.5, y: s * 0.65)
                )
            )

            var midH = Path()
            midH.move(to: CGPoint(x: 0, y: s * 0.545))
            midH.addQuadCurve(to: CGPoint(x: s, y: s * 0.545), control: CGPoint(x: s * 0.46, y: s * 0.475))
            midH.addLine(to: CGPoint(x: s, y: s))
            midH.addLine(to: CGPoint(x: 0, y: s))
            midH.closeSubpath()
            innerCtx.fill(
                midH,
                with: .linearGradient(
                    Gradient(colors: [midHillTop, midHillBot]),
                    startPoint: CGPoint(x: s * 0.5, y: s * 0.49),
                    endPoint: CGPoint(x: s * 0.5, y: s * 0.72)
                )
            )
            var midRim = Path()
            midRim.move(to: CGPoint(x: 0, y: s * 0.545))
            midRim.addQuadCurve(to: CGPoint(x: s, y: s * 0.545), control: CGPoint(x: s * 0.46, y: s * 0.475))
            innerCtx.stroke(midRim, with: .color(rimSheen.opacity(isNight ? 0.28 : 0.48)), lineWidth: max(0.5, s * 0.014))

            // 6. Volumetric 3D radial-shaded miniature Mie & Mou nestled behind the foreground crest
            var mouHorns = Path()
            mouHorns.move(to: CGPoint(x: s * 0.535, y: s * 0.562))
            mouHorns.addQuadCurve(to: CGPoint(x: s * 0.512, y: s * 0.520), control: CGPoint(x: s * 0.516, y: s * 0.548))
            mouHorns.move(to: CGPoint(x: s * 0.610, y: s * 0.562))
            mouHorns.addQuadCurve(to: CGPoint(x: s * 0.638, y: s * 0.520), control: CGPoint(x: s * 0.630, y: s * 0.548))
            innerCtx.stroke(mouHorns, with: .color(pearlHi.opacity(0.95)), style: StrokeStyle(lineWidth: max(0.65, s * 0.020), lineCap: .round))

            var mieHorns = Path()
            mieHorns.move(to: CGPoint(x: s * 0.415, y: s * 0.585))
            mieHorns.addQuadCurve(to: CGPoint(x: s * 0.382, y: s * 0.592), control: CGPoint(x: s * 0.390, y: s * 0.556))
            mieHorns.move(to: CGPoint(x: s * 0.470, y: s * 0.585))
            mieHorns.addQuadCurve(to: CGPoint(x: s * 0.502, y: s * 0.592), control: CGPoint(x: s * 0.494, y: s * 0.556))
            innerCtx.stroke(mieHorns, with: .color(sunBot), style: StrokeStyle(lineWidth: max(0.65, s * 0.022), lineCap: .round))

            let mouRect = CGRect(x: s * 0.506, y: s * 0.546, width: s * 0.140, height: s * 0.114)
            innerCtx.fill(
                Path(ellipseIn: mouRect),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: MeadowSkylightScene.RGB(hex: 0x95B2CE).color(), location: 0.0),
                        .init(color: MeadowSkylightScene.RGB(hex: 0x466388).color(), location: 0.52),
                        .init(color: MeadowSkylightScene.RGB(hex: 0x1E3048).color(), location: 1.0)
                    ]),
                    center: CGPoint(x: mouRect.minX + mouRect.width * 0.34, y: mouRect.minY + mouRect.height * 0.30),
                    startRadius: 0,
                    endRadius: mouRect.width * 0.78
                )
            )

            let mieRect = CGRect(x: s * 0.388, y: s * 0.570, width: s * 0.116, height: s * 0.098)
            innerCtx.fill(
                Path(ellipseIn: mieRect),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: MeadowSkylightScene.RGB(hex: 0xFFFFFF).color(), location: 0.0),
                        .init(color: MeadowSkylightScene.RGB(hex: 0xEFF8F4).color(), location: 0.56),
                        .init(color: MeadowSkylightScene.RGB(hex: 0xBDD8D0).color(), location: 1.0)
                    ]),
                    center: CGPoint(x: mieRect.minX + mieRect.width * 0.34, y: mieRect.minY + mieRect.height * 0.30),
                    startRadius: 0,
                    endRadius: mieRect.width * 0.80
                )
            )

            // 7. Foreground deep celadon hill + delicate translucent backlit meadow grass blades
            var foreH = Path()
            foreH.move(to: CGPoint(x: 0, y: s * 0.695))
            foreH.addQuadCurve(to: CGPoint(x: s, y: s * 0.618), control: CGPoint(x: s * 0.52, y: s * 0.602))
            foreH.addLine(to: CGPoint(x: s, y: s))
            foreH.addLine(to: CGPoint(x: 0, y: s))
            foreH.closeSubpath()
            innerCtx.fill(
                foreH,
                with: .linearGradient(
                    Gradient(colors: [foreHillTop, foreHillBot]),
                    startPoint: CGPoint(x: s * 0.5, y: s * 0.61),
                    endPoint: CGPoint(x: s * 0.5, y: s * 0.92)
                )
            )

            var reeds = Path()
            reeds.move(to: CGPoint(x: s * 0.32, y: s * 0.85))
            reeds.addQuadCurve(to: CGPoint(x: s * 0.42, y: s * 0.635), control: CGPoint(x: s * 0.36, y: s * 0.725))
            reeds.move(to: CGPoint(x: s * 0.56, y: s * 0.86))
            reeds.addQuadCurve(to: CGPoint(x: s * 0.67, y: s * 0.625), control: CGPoint(x: s * 0.60, y: s * 0.725))
            reeds.move(to: CGPoint(x: s * 0.68, y: s * 0.85))
            reeds.addQuadCurve(to: CGPoint(x: s * 0.75, y: s * 0.665), control: CGPoint(x: s * 0.71, y: s * 0.75))
            innerCtx.stroke(reeds, with: .color(rimSheen.opacity(isNight ? 0.34 : 0.46)), style: StrokeStyle(lineWidth: max(0.5, s * 0.016), lineCap: .round))

            var foreRim = Path()
            foreRim.move(to: CGPoint(x: 0, y: s * 0.695))
            foreRim.addQuadCurve(to: CGPoint(x: s, y: s * 0.618), control: CGPoint(x: s * 0.52, y: s * 0.602))
            innerCtx.stroke(foreRim, with: .color(rimSheen.opacity(isNight ? 0.46 : 0.68)), lineWidth: max(0.55, s * 0.018))

            // 8. Soft velvety inner aperture cast shadow from the recessed porcelain bezel
            innerCtx.stroke(
                Path(ellipseIn: CGRect(x: center.x - innerR + s * 0.018, y: center.y - innerR + s * 0.022, width: innerR * 2, height: innerR * 2)),
                with: .color(Color(.sRGB, red: 0.03, green: 0.10, blue: 0.09, opacity: isNight ? 0.55 : 0.24)),
                lineWidth: max(1.0, s * 0.042)
            )

            ctx.stroke(aperture, with: .color(rimSheen.opacity(isNight ? 0.24 : 0.42)), lineWidth: max(0.55, s * 0.018))
            ctx.stroke(tile, with: .color(border.opacity(0.75)), lineWidth: 0.8)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Mint-Celadon Storybook Meadow Window for Full-Screen Quiet Viewing.
public struct TidestoneMountedPlateView: View {
    public let ebbProgress: Double
    public let isNight: Bool
    public var paletteStyle: TidestonePaletteStyle? = nil
    public var phaseTime: Double = 0.0
    public var wash: TidestoneWashDescriptor = .kilnOvertone
    public var isPlaying: Bool = false
    public var showSignature: Bool = true
    public var compactDetail: Bool = false
    public var audioEnergy: Double = 0.0

    public init(
        ebbProgress: Double,
        isNight: Bool,
        paletteStyle: TidestonePaletteStyle? = nil,
        phaseTime: Double = 0.0,
        wash: TidestoneWashDescriptor = .kilnOvertone,
        isPlaying: Bool = false,
        showSignature: Bool = true,
        compactDetail: Bool = false,
        audioEnergy: Double = 0.0
    ) {
        self.ebbProgress = ebbProgress
        self.isNight = isNight
        self.paletteStyle = paletteStyle
        self.phaseTime = phaseTime
        self.wash = wash
        self.isPlaying = isPlaying
        self.showSignature = showSignature
        self.compactDetail = compactDetail
        self.audioEnergy = audioEnergy
    }

    public var body: some View {
        let resolvedStyle = paletteStyle ?? (isNight ? .nightBasalt : .dayPaper)
        let pal = TidestonePrintColors(style: resolvedStyle)
        let borderCol = pal.color(pal.borderLineHex)
        let inkCol: Color = {
            switch resolvedStyle {
            case .dayPaper: return pal.color(0x3B5952)
            case .nightBasalt: return pal.color(0xBDD8D1)
            case .oledAmber: return pal.color(0xC89E64)
            }
        }()

        VStack(spacing: 0) {
            TidestonePlateCanvasView(
                ebbProgress: ebbProgress,
                isNight: isNight,
                paletteStyle: resolvedStyle,
                phaseTime: phaseTime,
                wash: wash,
                isPlaying: isPlaying,
                compactDetail: compactDetail,
                deckledClip: true,
                audioEnergy: audioEnergy
            )
            .aspectRatio(1440.0 / 1000.0, contentMode: .fit)
            .overlay(
                RoundedRectangle(cornerRadius: compactDetail ? 14 : 22, style: .continuous)
                    .strokeBorder(Color.white.opacity(isNight ? 0.10 : 0.46), lineWidth: 1)
            )
            .shadow(
                color: Color.black.opacity(isNight ? 0.40 : 0.09),
                radius: isNight ? 18 : 15,
                x: 0,
                y: 7
            )

            if showSignature {
                HStack(alignment: .center, spacing: 8) {
                    Text("\(String(localized: "ts_plate_title", defaultValue: "山坡与天光")) · \(wash.poeticMoodTag)")
                        .font(.system(size: 12, weight: .medium, design: .serif))
                        .tracking(0.4)
                        .foregroundStyle(inkCol)

                    Spacer(minLength: 8)

                    HStack(spacing: 6) {
                        Text("Mie & Mou")
                            .font(.system(size: 11.5, weight: .regular, design: .serif).italic())
                            .foregroundStyle(inkCol.opacity(0.84))
                        TidestoneArtistChopView(size: 16, isNight: isNight)
                    }
                }
                .padding(.horizontal, 6)
                .padding(.top, 10)
                .padding(.bottom, 2)
                .overlay(alignment: .top) {
                    Rectangle().fill(borderCol.opacity(0.0)).frame(height: 0)
                }
            }
        }
    }
}

/// Minimalist 3-stage Skylight Arc & Hillside Glyph (used in Dynamic Island, Lock Screen widgets, and reading headers).
public struct TidestoneThreeStonesGlyph: View {
    public let exposedCount: Int
    public let accent: Color
    public let submergedColor: Color

    public init(exposedCount: Int, accent: Color, submergedColor: Color) {
        self.exposedCount = max(1, min(3, exposedCount))
        self.accent = accent
        self.submergedColor = submergedColor
    }

    public var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height

            var hill = Path()
            hill.move(to: CGPoint(x: w * 0.06, y: h * 0.80))
            hill.addQuadCurve(
                to: CGPoint(x: w * 0.94, y: h * 0.78),
                control: CGPoint(x: w * 0.52, y: h * 0.56)
            )
            ctx.stroke(hill, with: .color(accent.opacity(0.88)), style: StrokeStyle(lineWidth: max(1.4, h * 0.085), lineCap: .round))

            let pearls: [(x: CGFloat, y: CGFloat, step: Int)] = [
                (w * 0.22, h * 0.44, 1),
                (w * 0.50, h * 0.24, 2),
                (w * 0.78, h * 0.42, 3)
            ]
            for pearl in pearls {
                let lit = exposedCount >= pearl.step
                let r = max(1.8, min(w, h) * (pearl.step == exposedCount ? 0.145 : 0.115))
                let rect = CGRect(x: pearl.x - r, y: pearl.y - r, width: r * 2, height: r * 2)
                ctx.fill(Path(ellipseIn: rect), with: .color(lit ? accent : submergedColor))
            }
        }
        .accessibilityHidden(true)
    }
}
