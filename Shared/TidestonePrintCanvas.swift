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

// MARK: - Shared High-Precision Vector Path Builders (Silky Alto-Stratus Clouds, Tapered Reeds, Brook, Surf & Fog Ribbons)

private enum MeadowVectorPaths {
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

    static func hillCrestPath(in rect: CGRect, steps: Int = 72, vAt: (Double) -> Double) -> Path {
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
        return p
    }

    /// Alto's Odyssey inspired silky wind-swept alto-stratus cloud silhouette (C1 smooth cubic Beziers, zero clipart circles).
    static func silkyCloudPath(center: CGPoint, width: CGFloat, variant: Int = 0) -> Path {
        let w = width
        let h = width * 0.25
        let cx = center.x
        let cy = center.y
        let flip: CGFloat = (variant % 2 == 1) ? -1.0 : 1.0

        var p = Path()
        let leftTip = CGPoint(x: cx - flip * w * 0.52, y: cy + h * 0.22)
        let rightTip = CGPoint(x: cx + flip * w * 0.52, y: cy + h * 0.24)
        let crestMain = CGPoint(x: cx - flip * w * 0.06, y: cy - h * 0.56)
        let crestSub = CGPoint(x: cx + flip * w * 0.22, y: cy - h * 0.26)
        let saddle = CGPoint(x: cx + flip * w * 0.10, y: cy - h * 0.22)

        p.move(to: leftTip)
        p.addCurve(
            to: crestMain,
            control1: CGPoint(x: cx - flip * w * 0.34, y: cy + h * 0.16),
            control2: CGPoint(x: cx - flip * w * 0.24, y: cy - h * 0.54)
        )
        p.addCurve(
            to: saddle,
            control1: CGPoint(x: cx + flip * w * 0.04, y: cy - h * 0.56),
            control2: CGPoint(x: cx + flip * w * 0.06, y: cy - h * 0.24)
        )
        p.addCurve(
            to: crestSub,
            control1: CGPoint(x: cx + flip * w * 0.14, y: cy - h * 0.20),
            control2: CGPoint(x: cx + flip * w * 0.17, y: cy - h * 0.28)
        )
        p.addCurve(
            to: rightTip,
            control1: CGPoint(x: cx + flip * w * 0.31, y: cy - h * 0.22),
            control2: CGPoint(x: cx + flip * w * 0.38, y: cy + h * 0.20)
        )
        p.addCurve(
            to: leftTip,
            control1: CGPoint(x: cx + flip * w * 0.20, y: cy + h * 0.30),
            control2: CGPoint(x: cx - flip * w * 0.22, y: cy + h * 0.29)
        )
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

// MARK: - CoreGraphics Offline Vector Meadow Renderer (1024px Full-Bleed Lock Screen & 1200x1540 Meadow Keepsake)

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

        // 1. Multi-stop weather-infused Rayleigh sky gradient + mulberry washi texture
        drawThreeStopSky(in: cg, rect: rect, top: atm.skyZenith, mid: atm.skyMid, bottom: atm.skyHorizon)
        if !compactDetail {
            drawWashiPaperTextureCG(in: cg, rect: rect, atm: atm, isNight: isNight)
        }

        // 1b. Distant thunder warm horizon sheet-lightning glow behind far clouds
        if wash == .distantThunder {
            let pulse = isPlaying ? (0.16 + pow(max(0.0, sin(phaseTime * 0.62)), 4.0) * 0.28) : 0.20
            drawRadialGlow(
                in: cg,
                center: CGPoint(x: rect.minX + rect.width * 0.62, y: rect.minY + rect.height * 0.40),
                radius: max(rect.width, rect.height) * 0.50,
                rgb: atm.celestialHalo,
                centerAlpha: pulse
            )
        }

        // 2. Evening / nocturnal stars
        if atm.starOpacity > 0.01 {
            let starVeil: Double = (wash == .distantThunder || wash == .mistWhite) ? 0.58 : 1.0
            for (idx, star) in MeadowSkylightScene.deterministicStars.enumerated() {
                if compactDetail && idx.isMultiple(of: 2) { continue }
                let twinkle = isPlaying ? (0.72 + 0.28 * sin(phaseTime * 1.1 + star.phase)) : 0.88
                setFillRGB(cg, atm.celestialCore, alpha: atm.starOpacity * twinkle * starVeil)
                let r = max(1.0, star.size * (rect.width / 360.0))
                let sx = rect.minX + star.u * rect.width
                let sy = rect.minY + star.v * rect.height
                cg.fillEllipse(in: CGRect(x: sx - r, y: sy - r, width: r * 2, height: r * 2))
            }
        }

        // 3. Sun / Crescent Moon + radial horizon bloom + smooth atmospheric aura
        let celNorm = MeadowSkylightScene.celestialCenter(forProgress: ebbProgress, breathOffset: breath)
        let celPt = CGPoint(x: rect.minX + celNorm.x * rect.width, y: rect.minY + celNorm.y * rect.height)
        let celR = max(10.0, min(rect.width, rect.height) * (compactDetail ? 0.082 : 0.068))
        let celestialVeil: Double = (wash == .rainBrown || wash == .distantThunder) ? 0.78 : ((wash == .mistWhite) ? 0.86 : 1.0)

        drawRadialGlow(
            in: cg,
            center: CGPoint(x: celPt.x, y: rect.minY + rect.height * 0.48),
            radius: max(rect.width, rect.height) * (wash == .mistWhite ? 0.56 : 0.46),
            rgb: atm.celestialHalo,
            centerAlpha: isNight ? 0.20 : 0.32
        )

        drawRadialGlow(
            in: cg,
            center: celPt,
            radius: celR * CGFloat((wash == .mistWhite ? 4.8 : 3.8) + clampedAudio * 0.35),
            rgb: atm.celestialHalo,
            centerAlpha: isNight ? 0.32 : 0.44
        )
        drawRadialGlow(
            in: cg,
            center: celPt,
            radius: celR * 1.85,
            rgb: atm.celestialCore,
            centerAlpha: (isNight ? 0.24 : 0.36) * celestialVeil
        )

        if !compactDetail {
            for (ringScale, ringAlpha) in [(1.72, isNight ? 0.14 : 0.22), (2.48, isNight ? 0.08 : 0.13)] {
                let rr = celR * CGFloat(ringScale)
                setStrokeRGB(cg, atm.celestialCore, alpha: ringAlpha * celestialVeil)
                cg.setLineWidth(max(0.8, rect.width * 0.0014))
                cg.strokeEllipse(in: CGRect(x: celPt.x - rr, y: celPt.y - rr, width: rr * 2, height: rr * 2))
            }
        }

        if atm.isCrescentMoon {
            cg.saveGState()
            let outer = CGRect(x: celPt.x - celR, y: celPt.y - celR, width: celR * 2, height: celR * 2)
            let cut = CGRect(x: celPt.x - celR * 0.42, y: celPt.y - celR * 1.18, width: celR * 1.92, height: celR * 1.92)
            cg.addEllipse(in: outer)
            cg.addEllipse(in: cut)
            setFillRGB(cg, atm.celestialCore, alpha: 0.96 * celestialVeil)
            cg.drawPath(using: .eoFill)
            cg.restoreGState()
        } else {
            let sunRect = CGRect(x: celPt.x - celR, y: celPt.y - celR, width: celR * 2, height: celR * 2)
            let sunPath = CGPath(ellipseIn: sunRect, transform: nil)
            drawPathVerticalGradient(
                in: cg,
                path: sunPath,
                topRGB: atm.celestialCore,
                bottomRGB: .lerp(atm.celestialCore, atm.celestialHalo, t: 0.38),
                topAlpha: 0.98 * celestialVeil,
                bottomAlpha: 0.95 * celestialVeil,
                startY: sunRect.minY,
                endY: sunRect.maxY
            )
        }

        // 3b. Soft crepuscular sunbeam / moonlight veil
        if !compactDetail && wash != .rainBrown && wash != .distantThunder {
            let beamTopW = celR * 1.15
            let beamBotW = rect.width * 0.40
            let beamPath = CGMutablePath()
            beamPath.move(to: CGPoint(x: celPt.x - beamTopW, y: celPt.y))
            beamPath.addLine(to: CGPoint(x: celPt.x + beamTopW, y: celPt.y))
            beamPath.addLine(to: CGPoint(x: celPt.x + beamBotW * 0.65, y: rect.minY + rect.height * 0.82))
            beamPath.addLine(to: CGPoint(x: celPt.x - beamBotW * 0.45, y: rect.minY + rect.height * 0.82))
            beamPath.closeSubpath()
            drawPathVerticalGradient(
                in: cg,
                path: beamPath,
                topRGB: atm.celestialHalo,
                bottomRGB: atm.celestialCore,
                topAlpha: (isNight ? 0.06 : 0.11) * (1.0 + clampedAudio * 0.20),
                bottomAlpha: 0.0,
                startY: celPt.y,
                endY: rect.minY + rect.height * 0.82
            )
        }

        // 4. Silky Alto-Stratus Cloud Veils (heavier storm canopy on `.distantThunder` / `.rainBrown`)
        let p = ebbProgress.isFinite ? max(0.0, min(1.0, ebbProgress)) : 0.0
        let driftSpeed = (wash == .breezePink) ? 0.016 : 0.008
        let drift = isPlaying ? (phaseTime * driftSpeed).truncatingRemainder(dividingBy: 1.0) : 0.0
        let cloudScale: CGFloat = (wash == .distantThunder || wash == .rainBrown) ? 1.24 : 1.0
        let cloudAlphaBoost: Double = (wash == .distantThunder) ? 1.18 : ((wash == .rainBrown) ? 1.10 : 1.0)
        let cloudSpecs: [(u: Double, v: Double, w: CGFloat, alpha: Double, variant: Int)] = compactDetail
            ? [((0.28 + p * 0.24 + drift).truncatingRemainder(dividingBy: 1.15) - 0.07, 0.25, rect.width * 0.28 * cloudScale, min(0.92, 0.68 * cloudAlphaBoost), 0)]
            : [
                ((0.23 + p * 0.26 + drift).truncatingRemainder(dividingBy: 1.20) - 0.10, 0.23, rect.width * 0.29 * cloudScale, min(0.94, 0.76 * cloudAlphaBoost), 0),
                ((0.70 + p * 0.18 + drift * 0.7).truncatingRemainder(dividingBy: 1.24) - 0.12, 0.31, rect.width * 0.24 * cloudScale, min(0.90, 0.64 * cloudAlphaBoost), 1),
                ((0.46 + p * 0.14 + drift * 0.45).truncatingRemainder(dividingBy: 1.28) - 0.14, 0.17, rect.width * 0.20 * cloudScale, min(0.82, 0.42 * cloudAlphaBoost), 0)
            ]
        for cs in cloudSpecs {
            let cpt = CGPoint(x: rect.minX + CGFloat(cs.u) * rect.width, y: rect.minY + CGFloat(cs.v) * rect.height)
            let cPath = MeadowVectorPaths.silkyCloudPath(center: cpt, width: cs.w, variant: cs.variant)
            let ch = cs.w * 0.25
            drawPathVerticalGradient(
                in: cg,
                path: cPath.cgPath,
                topRGB: atm.cloudRim,
                bottomRGB: atm.cloudBody,
                topAlpha: cs.alpha,
                bottomAlpha: cs.alpha * 0.74,
                startY: cpt.y - ch * 0.60,
                endY: cpt.y + ch * 0.32
            )
        }

        // 4b. Distant calligraphic wind-gliding sky birds
        if !compactDetail && wash != .distantThunder {
            let birdRGB = MeadowSkylightScene.RGB.lerp(atm.farMountain, atm.skyZenith, t: 0.35)
            setStrokeRGB(cg, isNight ? atm.celestialCore : birdRGB, alpha: isNight ? 0.32 : 0.48)
            cg.setLineWidth(max(0.85, rect.width * 0.0014))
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

        // 5. Five-Plane Atmospheric Prairie Ridges + Coastal Surf Bay / Valley Mist
        let steps = compactDetail ? 36 : 84
        let farPath = MeadowVectorPaths.hillFillPath(in: rect, steps: steps, vAt: MeadowSkylightScene.farMountainV)
        drawPathVerticalGradient(
            in: cg,
            path: farPath.cgPath,
            topRGB: atm.farMountain,
            bottomRGB: .lerp(atm.farMountain, atm.valleyMist, t: isNight ? 0.34 : 0.54),
            topAlpha: 1.0,
            bottomAlpha: 1.0,
            startY: rect.minY + rect.height * 0.42,
            endY: rect.minY + rect.height * 0.66
        )
        let farCrest = MeadowVectorPaths.hillCrestPath(in: rect, steps: steps, vAt: MeadowSkylightScene.farMountainV)
        cg.addPath(farCrest.cgPath)
        setStrokeRGB(cg, atm.cloudRim, alpha: isNight ? 0.14 : 0.28)
        cg.setLineWidth(max(0.8, rect.height * 0.0016))
        cg.strokePath()

        if wash == .kilnOvertone {
            // Wide coastal sea bay with sun/moon water-shimmer column and 3 tiers of curved foaming whitecap surf
            let bayRect = CGRect(x: rect.minX, y: rect.minY + rect.height * 0.505, width: rect.width, height: rect.height * 0.185)
            drawPathVerticalGradient(
                in: cg,
                path: CGPath(rect: bayRect, transform: nil),
                topRGB: atm.distantBay,
                bottomRGB: .lerp(atm.distantBay, atm.midHillRim, t: isNight ? 0.24 : 0.38),
                topAlpha: 0.94,
                bottomAlpha: 0.96,
                startY: bayRect.minY,
                endY: bayRect.maxY
            )

            // Celestial shimmer column on the sea
            setStrokeRGB(cg, atm.celestialCore, alpha: isNight ? 0.36 : 0.48)
            cg.setLineWidth(max(1.1, rect.height * 0.0022))
            cg.setLineCap(.round)
            for row in 0..<(compactDetail ? 3 : 5) {
                let wy = bayRect.minY + bayRect.height * CGFloat(0.14 + Double(row) * 0.15)
                let span = rect.width * CGFloat(0.24 - Double(row) * 0.032)
                let wx = celPt.x - span * 0.5 + CGFloat(sin(phaseTime * 1.1 + Double(row))) * 6.0
                cg.move(to: CGPoint(x: wx, y: wy))
                cg.addLine(to: CGPoint(x: wx + span, y: wy))
            }
            cg.strokePath()

            // Curved foaming whitecap surf lines rolling toward the headland
            let surfCount = compactDetail ? 2 : 3
            for tier in 0..<surfCount {
                let surfPhase = isPlaying ? ((phaseTime * 0.22 + Double(tier) * 0.33).truncatingRemainder(dividingBy: 1.0)) : (0.22 + Double(tier) * 0.28)
                let baseV = 0.535 + surfPhase * 0.082
                let alpha = sin(surfPhase * .pi) * (isNight ? 0.54 : 0.76)
                let surfPath = MeadowVectorPaths.hillCrestPath(in: rect, steps: 40) { u in
                    baseV + 0.008 * sin(u * .pi * 3.2 + Double(tier) * 1.4)
                }
                cg.addPath(surfPath.cgPath)
                setStrokeRGB(cg, atm.celestialCore, alpha: max(0.18, alpha))
                cg.setLineWidth(max(1.1, rect.height * 0.0026))
                cg.strokePath()
            }
        } else {
            let footPath = MeadowVectorPaths.hillFillPath(in: rect, steps: steps, vAt: MeadowSkylightScene.foothillV)
            drawPathVerticalGradient(
                in: cg,
                path: footPath.cgPath,
                topRGB: .lerp(atm.farMountain, atm.midHill, t: 0.46),
                bottomRGB: .lerp(atm.midHill, atm.valleyMist, t: isNight ? 0.26 : 0.42),
                topAlpha: 0.95,
                bottomAlpha: 0.95,
                startY: rect.minY + rect.height * 0.50,
                endY: rect.minY + rect.height * 0.72
            )
            let footCrest = MeadowVectorPaths.hillCrestPath(in: rect, steps: steps, vAt: MeadowSkylightScene.foothillV)
            cg.addPath(footCrest.cgPath)
            setStrokeRGB(cg, atm.midHillRim, alpha: isNight ? 0.20 : 0.34)
            cg.setLineWidth(max(0.9, rect.height * 0.0018))
            cg.strokePath()

            let mistTop = rect.minY + rect.height * 0.47
            let mistRect = CGRect(x: rect.minX, y: mistTop, width: rect.width, height: rect.height * 0.22)
            let mistAlpha = (wash == .mistWhite) ? (isNight ? 0.52 : 0.74) : (isNight ? 0.30 : 0.52)
            drawVerticalFade(in: cg, rect: mistRect, rgb: atm.valleyMist, topAlpha: 0.0, bottomAlpha: mistAlpha)
        }

        // 6. Midground sunlit pasture slope + calligraphic celadon contour ribbons
        let midFill = MeadowVectorPaths.hillFillPath(in: rect, steps: steps, vAt: MeadowSkylightScene.midHillV)
        drawPathVerticalGradient(
            in: cg,
            path: midFill.cgPath,
            topRGB: .lerp(atm.midHill, atm.midHillRim, t: isNight ? 0.12 : 0.18),
            bottomRGB: .lerp(atm.midHill, atm.foreMeadow, t: 0.56),
            topAlpha: 1.0,
            bottomAlpha: 1.0,
            startY: rect.minY + rect.height * 0.56,
            endY: rect.minY + rect.height * 0.84
        )

        let midCrest = MeadowVectorPaths.hillCrestPath(in: rect, steps: steps, vAt: MeadowSkylightScene.midHillV)
        cg.addPath(midCrest.cgPath)
        setStrokeRGB(cg, atm.midHillRim, alpha: isNight ? 0.44 : 0.68)
        cg.setLineWidth(max(1.1, rect.height * 0.0028))
        cg.strokePath()

        if !compactDetail {
            for band in 1...2 {
                let shift = Double(band) * 0.032
                let contour = MeadowVectorPaths.hillCrestPath(in: rect, steps: 48) { u in
                    MeadowSkylightScene.midHillV(u: u) + shift + 0.007 * sin(u * 9.0 + Double(band))
                }
                cg.addPath(contour.cgPath)
                setStrokeRGB(cg, atm.midHillRim, alpha: (isNight ? 0.12 : 0.20) / Double(band))
                cg.setLineWidth(max(0.8, rect.height * 0.0015))
                cg.strokePath()
            }
        }

        // Soft fore-valley mist cushion right behind foreground knoll
        if !compactDetail {
            let lowMist = CGRect(x: rect.minX, y: rect.minY + rect.height * 0.66, width: rect.width, height: rect.height * 0.16)
            let lowMistAlpha = (wash == .mistWhite) ? (isNight ? 0.38 : 0.58) : (isNight ? 0.18 : 0.30)
            drawVerticalFade(in: cg, rect: lowMist, rgb: atm.valleyMist, topAlpha: 0.0, bottomAlpha: lowMistAlpha)
        }

        // 7. Foreground Deep Celadon Glaze Prairie Knoll + Brook + Reeds Cradling 2.5D Ceramic Mie & Mou
        let foreFill = MeadowVectorPaths.hillFillPath(in: rect, steps: steps, vAt: MeadowSkylightScene.foreMeadowV)
        drawPathVerticalGradient(
            in: cg,
            path: foreFill.cgPath,
            topRGB: atm.foreMeadow,
            bottomRGB: atm.foreGrass,
            topAlpha: 1.0,
            bottomAlpha: 1.0,
            startY: rect.minY + rect.height * 0.72,
            endY: rect.maxY
        )

        let foreCrest = MeadowVectorPaths.hillCrestPath(in: rect, steps: steps, vAt: MeadowSkylightScene.foreMeadowV)
        cg.addPath(foreCrest.cgPath)
        setStrokeRGB(cg, atm.midHillRim, alpha: isNight ? 0.32 : 0.48)
        cg.setLineWidth(max(1.0, rect.height * 0.0024))
        cg.strokePath()

        if wash == .streamWater {
            drawWindingStreamCG(in: cg, rect: rect, atm: atm, isNight: isNight, phaseTime: phaseTime, isPlaying: isPlaying)
        }

        if !compactDetail {
            for band in 1...2 {
                let shift = Double(band) * 0.052
                let contour = MeadowVectorPaths.hillCrestPath(in: rect, steps: 44) { u in
                    MeadowSkylightScene.foreMeadowV(u: u) + shift + 0.006 * sin(u * 10.5 + Double(band))
                }
                cg.addPath(contour.cgPath)
                setStrokeRGB(cg, atm.midHillRim, alpha: (isNight ? 0.10 : 0.16) / Double(band))
                cg.setLineWidth(max(0.75, rect.height * 0.0014))
                cg.strokePath()
            }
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

    private static func drawWindingStreamCG(
        in cg: CGContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        isNight: Bool,
        phaseTime: Double,
        isPlaying: Bool
    ) {
        let brook = MeadowVectorPaths.streamRibbonPaths(in: rect)
        let topCol = MeadowSkylightScene.RGB.lerp(atm.skyZenith, atm.celestialCore, t: isNight ? 0.25 : 0.35)
        let botCol = MeadowSkylightScene.RGB.lerp(atm.skyMid, atm.celestialCore, t: isNight ? 0.38 : 0.55)
        drawPathVerticalGradient(
            in: cg,
            path: brook.water.cgPath,
            topRGB: topCol,
            bottomRGB: botCol,
            topAlpha: isNight ? 0.78 : 0.88,
            bottomAlpha: isNight ? 0.64 : 0.78,
            startY: brook.startY,
            endY: brook.endY
        )

        cg.addPath(brook.leftBank.cgPath)
        cg.addPath(brook.rightBank.cgPath)
        setStrokeRGB(cg, atm.celestialCore, alpha: isNight ? 0.38 : 0.62)
        cg.setLineWidth(max(1.0, rect.width * 0.0020))
        cg.setLineCap(.round)
        cg.strokePath()

        setStrokeRGB(cg, atm.celestialCore, alpha: isNight ? 0.50 : 0.72)
        cg.setLineWidth(max(0.95, rect.width * 0.0018))
        for idx in 0..<6 {
            let flow = isPlaying ? ((phaseTime * 0.22 + Double(idx) * 0.165).truncatingRemainder(dividingBy: 1.0)) : (0.12 + Double(idx) * 0.15)
            let ry = brook.startY + CGFloat(flow) * (brook.endY - brook.startY)
            let centerU = 0.345 + 0.055 * sin(flow * .pi * 1.35 - 0.5)
            let halfSpan = rect.width * CGFloat(0.018 + flow * 0.038)
            let cx = rect.minX + CGFloat(centerU) * rect.width
            cg.move(to: CGPoint(x: cx - halfSpan, y: ry))
            cg.addQuadCurve(to: CGPoint(x: cx + halfSpan, y: ry), control: CGPoint(x: cx, y: ry + rect.height * 0.008))
        }
        cg.strokePath()
    }

    /// Sculpted 2.5D Glazed Kiln-Porcelain Mie ("咩") & Slate-Indigo Ceramic Mou ("哞").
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
                radius: unit * CGFloat(1.35 + audioEnergy * 0.35),
                rgb: atm.celestialCore,
                centerAlpha: isNight ? 0.14 : 0.18
            )
            if !compact {
                for idx in 0..<2 {
                    let prog = ((phaseTime * 0.34 + Double(idx) * 0.5).truncatingRemainder(dividingBy: 1.0))
                    let rad = unit * CGFloat(0.75 + prog * (0.95 + audioEnergy * 0.30))
                    let alpha = (1.0 - prog) * (isNight ? 0.22 : 0.28)
                    setStrokeRGB(cg, atm.celestialCore, alpha: alpha)
                    cg.setLineWidth(max(0.9, unit * 0.022))
                    cg.setLineCap(.round)
                    cg.addArc(
                        center: CGPoint(x: midDuo.x, y: midDuo.y + unit * 0.10),
                        radius: rad,
                        startAngle: CGFloat(-Double.pi * 0.78),
                        endAngle: CGFloat(-Double.pi * 0.22),
                        clockwise: false
                    )
                    cg.strokePath()
                }
            }
        }

        setFillRGB(cg, MeadowSkylightScene.RGB(hex: 0x071714), alpha: isNight ? 0.46 : 0.24)
        cg.fillEllipse(in: CGRect(x: sheepX - unit * 0.34, y: sheepBaseY - unit * 0.065, width: unit * 0.68, height: unit * 0.13))
        cg.fillEllipse(in: CGRect(x: cowX - unit * 0.40, y: cowBaseY - unit * 0.068, width: unit * 0.80, height: unit * 0.14))

        // 1. Mou (2.5D Slate-Indigo Glazed Kiln Ceramic "哞")
        let cy = cowBaseY - unit * 0.39 + bobCow
        let cowTop = isNight ? MeadowSkylightScene.RGB(hex: 0x6286AB) : MeadowSkylightScene.RGB(hex: 0x6788AA)
        let cowBot = isNight ? MeadowSkylightScene.RGB(hex: 0x22354B) : MeadowSkylightScene.RGB(hex: 0x2A3F59)
        let cowRect = CGRect(x: cowX - unit * 0.36, y: cy - unit * 0.28, width: unit * 0.72, height: unit * 0.59)
        let cowPath = CGPath(roundedRect: cowRect, cornerWidth: unit * 0.29, cornerHeight: unit * 0.29, transform: nil)

        let earCol = MeadowSkylightScene.RGB.lerp(cowTop, cowBot, t: 0.55)
        setFillRGB(cg, earCol)
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            cg.saveGState()
            cg.translateBy(x: cowX + sx * unit * 0.33, y: cy - unit * 0.13)
            cg.rotate(by: sx * 0.38)
            cg.fillEllipse(in: CGRect(x: -unit * 0.09, y: -unit * 0.045, width: unit * 0.18, height: unit * 0.09))
            cg.restoreGState()
        }

        let hornTop = MeadowSkylightScene.RGB(hex: 0xF4F9F7)
        let hornBot = MeadowSkylightScene.RGB(hex: 0xBDCEC9)
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            let hp = CGMutablePath()
            hp.move(to: CGPoint(x: cowX + sx * unit * 0.14, y: cy - unit * 0.24))
            hp.addQuadCurve(to: CGPoint(x: cowX + sx * unit * 0.31, y: cy - unit * 0.42), control: CGPoint(x: cowX + sx * unit * 0.29, y: cy - unit * 0.27))
            hp.addQuadCurve(to: CGPoint(x: cowX + sx * unit * 0.19, y: cy - unit * 0.22), control: CGPoint(x: cowX + sx * unit * 0.22, y: cy - unit * 0.34))
            hp.closeSubpath()
            drawPathVerticalGradient(in: cg, path: hp, topRGB: hornTop, bottomRGB: hornBot, topAlpha: 1.0, bottomAlpha: 1.0, startY: cy - unit * 0.43, endY: cy - unit * 0.22)
        }

        drawPathVerticalGradient(
            in: cg,
            path: cowPath,
            topRGB: cowTop,
            bottomRGB: cowBot,
            topAlpha: 1.0,
            bottomAlpha: 1.0,
            startY: cowRect.minY,
            endY: cowRect.maxY
        )

        let muzzleRect = CGRect(x: cowX - unit * 0.20, y: cy + unit * 0.02, width: unit * 0.40, height: unit * 0.21)
        let muzzlePath = CGPath(ellipseIn: muzzleRect, transform: nil)
        drawPathVerticalGradient(
            in: cg,
            path: muzzlePath,
            topRGB: MeadowSkylightScene.RGB(hex: 0xF4FAF7),
            bottomRGB: MeadowSkylightScene.RGB(hex: 0xCBDCD7),
            topAlpha: 0.96,
            bottomAlpha: 0.96,
            startY: muzzleRect.minY,
            endY: muzzleRect.maxY
        )

        // 2. Mie (2.5D Dehua White-Celadon Porcelain "咩")
        let sy = sheepBaseY - unit * 0.37 + bobSheep
        let woolTop = isNight ? MeadowSkylightScene.RGB(hex: 0xF4FAF8) : MeadowSkylightScene.RGB(hex: 0xFFFFFF)
        let woolBot = isNight ? MeadowSkylightScene.RGB(hex: 0xB8D2CB) : MeadowSkylightScene.RGB(hex: 0xD2E6DF)

        setStrokeRGB(cg, MeadowSkylightScene.RGB(hex: 0xDE9C42))
        cg.setLineWidth(max(1.3, unit * 0.072))
        cg.setLineCap(.round)
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            cg.move(to: CGPoint(x: sheepX + sx * unit * 0.11, y: sy - unit * 0.25))
            cg.addQuadCurve(
                to: CGPoint(x: sheepX + sx * unit * 0.29, y: sy - unit * 0.20),
                control: CGPoint(x: sheepX + sx * unit * 0.26, y: sy - unit * 0.43)
            )
        }
        cg.strokePath()

        let woolPath = CGMutablePath()
        woolPath.addEllipse(in: CGRect(x: sheepX - unit * 0.32, y: sy - unit * 0.16, width: unit * 0.38, height: unit * 0.38))
        woolPath.addEllipse(in: CGRect(x: sheepX - unit * 0.06, y: sy - unit * 0.16, width: unit * 0.38, height: unit * 0.38))
        woolPath.addEllipse(in: CGRect(x: sheepX - unit * 0.25, y: sy - unit * 0.32, width: unit * 0.50, height: unit * 0.42))
        woolPath.addEllipse(in: CGRect(x: sheepX - unit * 0.29, y: sy - unit * 0.08, width: unit * 0.58, height: unit * 0.42))
        drawPathVerticalGradient(
            in: cg,
            path: woolPath,
            topRGB: woolTop,
            bottomRGB: woolBot,
            topAlpha: 1.0,
            bottomAlpha: 1.0,
            startY: sy - unit * 0.33,
            endY: sy + unit * 0.34
        )

        let faceRect = CGRect(x: sheepX - unit * 0.175, y: sy - unit * 0.12, width: unit * 0.35, height: unit * 0.27)
        drawPathVerticalGradient(
            in: cg,
            path: CGPath(ellipseIn: faceRect, transform: nil),
            topRGB: MeadowSkylightScene.RGB(hex: 0xEFF6F3),
            bottomRGB: MeadowSkylightScene.RGB(hex: 0xDAEAE4),
            topAlpha: 1.0,
            bottomAlpha: 1.0,
            startY: faceRect.minY,
            endY: faceRect.maxY
        )

        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            cg.saveGState()
            cg.translateBy(x: sheepX + sx * unit * 0.23, y: sy - unit * 0.08)
            cg.rotate(by: sx * 0.42)
            setFillRGB(cg, woolBot, alpha: 0.96)
            cg.fillEllipse(in: CGRect(x: -unit * 0.075, y: -unit * 0.036, width: unit * 0.15, height: unit * 0.072))
            setFillRGB(cg, MeadowSkylightScene.RGB(hex: isNight ? 0x9C7A73 : 0xE7C2B6), alpha: 0.62)
            cg.fillEllipse(in: CGRect(x: -unit * 0.048, y: -unit * 0.022, width: unit * 0.096, height: unit * 0.044))
            cg.restoreGState()
        }

        if !compact {
            setStrokeRGB(cg, MeadowSkylightScene.RGB(hex: 0xFFF3D1), alpha: 0.65)
            cg.setLineWidth(max(0.8, unit * 0.024))
            cg.setLineCap(.round)
            for side in [-1.0, 1.0] {
                let sx = CGFloat(side)
                cg.move(to: CGPoint(x: sheepX + sx * unit * 0.12, y: sy - unit * 0.27))
                cg.addQuadCurve(
                    to: CGPoint(x: sheepX + sx * unit * 0.27, y: sy - unit * 0.23),
                    control: CGPoint(x: sheepX + sx * unit * 0.24, y: sy - unit * 0.42)
                )
            }
            cg.strokePath()

            setStrokeRGB(cg, MeadowSkylightScene.RGB(hex: 0xFFFFFF), alpha: isNight ? 0.42 : 0.66)
            cg.setLineWidth(max(1.0, unit * 0.038))
            cg.move(to: CGPoint(x: cowX - unit * 0.22, y: cy - unit * 0.18))
            cg.addQuadCurve(to: CGPoint(x: cowX - unit * 0.02, y: cy - unit * 0.23), control: CGPoint(x: cowX - unit * 0.14, y: cy - unit * 0.25))
            cg.strokePath()

            setStrokeRGB(cg, MeadowSkylightScene.RGB(hex: 0xFFFFFF), alpha: 0.80)
            cg.move(to: CGPoint(x: sheepX - unit * 0.16, y: sy - unit * 0.23))
            cg.addQuadCurve(to: CGPoint(x: sheepX + unit * 0.01, y: sy - unit * 0.27), control: CGPoint(x: sheepX - unit * 0.08, y: sy - unit * 0.28))
            cg.strokePath()

            let blushRGB = MeadowSkylightScene.RGB(hex: isNight ? 0xC98D82 : 0xEAA99B)
            let br = max(1.4, unit * 0.044)
            for side in [-1.0, 1.0] {
                let sx = CGFloat(side)
                setFillRGB(cg, blushRGB, alpha: isNight ? 0.18 : 0.24)
                cg.fillEllipse(in: CGRect(x: sheepX + sx * unit * 0.118 - br, y: sy + unit * 0.032 - br * 0.65, width: br * 2, height: br * 1.3))
                cg.fillEllipse(in: CGRect(x: cowX + sx * unit * 0.155 - br, y: cy - unit * 0.02 - br * 0.65, width: br * 2, height: br * 1.3))
            }

            let eyeInk = MeadowSkylightScene.RGB(hex: 0x132522)
            let er = max(1.15, unit * 0.039)
            let catchR = max(0.55, er * 0.36)
            let mieBlink = isPlaying ? MeadowSkylightScene.blinkFactor(at: phaseTime, period: 4.8, phaseOffset: 0.0) : 1.0
            let mouBlink = isPlaying ? MeadowSkylightScene.blinkFactor(at: phaseTime, period: 5.7, phaseOffset: 2.3) : 1.0

            for side in [-1.0, 1.0] {
                let sx = CGFloat(side)
                let ex = sheepX + sx * unit * 0.086
                let ey = sy - unit * 0.010
                if mieBlink < 0.35 {
                    setStrokeRGB(cg, eyeInk, alpha: 0.88)
                    cg.setLineWidth(max(1.0, unit * 0.034))
                    cg.move(to: CGPoint(x: ex - er * 1.1, y: ey + er * 0.15))
                    cg.addQuadCurve(to: CGPoint(x: ex + er * 1.1, y: ey + er * 0.15), control: CGPoint(x: ex, y: ey - er * 0.95))
                    cg.strokePath()
                } else {
                    setFillRGB(cg, eyeInk, alpha: 0.92)
                    cg.fillEllipse(in: CGRect(x: ex - er, y: ey - er, width: er * 2, height: er * 2))
                    setFillRGB(cg, MeadowSkylightScene.RGB(hex: 0xFFFFFF), alpha: 0.94)
                    cg.fillEllipse(in: CGRect(x: ex - er * 0.32 - catchR, y: ey - er * 0.34 - catchR, width: catchR * 2, height: catchR * 2))
                }

                let cex = cowX + sx * unit * 0.106
                let cey = cy - unit * 0.082
                if mouBlink < 0.35 {
                    setStrokeRGB(cg, MeadowSkylightScene.RGB(hex: 0xEAF3F0), alpha: 0.86)
                    cg.setLineWidth(max(1.0, unit * 0.034))
                    cg.move(to: CGPoint(x: cex - er * 1.1, y: cey))
                    cg.addQuadCurve(to: CGPoint(x: cex + er * 1.1, y: cey), control: CGPoint(x: cex, y: cey + er * 0.85))
                    cg.strokePath()
                } else {
                    let mouEyeCol = isNight ? MeadowSkylightScene.RGB(hex: 0x162926) : eyeInk
                    setFillRGB(cg, MeadowSkylightScene.RGB(hex: 0xEAF3F0), alpha: isNight ? 0.92 : 0.25)
                    cg.fillEllipse(in: CGRect(x: cex - er * 1.12, y: cey - er * 1.12, width: er * 2.24, height: er * 2.24))
                    setFillRGB(cg, mouEyeCol, alpha: 0.94)
                    cg.fillEllipse(in: CGRect(x: cex - er, y: cey - er, width: er * 2, height: er * 2))
                    setFillRGB(cg, MeadowSkylightScene.RGB(hex: 0xFFFFFF), alpha: 0.95)
                    cg.fillEllipse(in: CGRect(x: cex - er * 0.32 - catchR, y: cey - er * 0.34 - catchR, width: catchR * 2, height: catchR * 2))
                }

                setFillRGB(cg, MeadowSkylightScene.RGB(hex: 0x6E8985), alpha: 0.58)
                let nr = max(0.75, er * 0.52)
                cg.fillEllipse(in: CGRect(x: cowX + sx * unit * 0.065 - nr, y: cy + unit * 0.108 - nr, width: nr * 2, height: nr * 2))
            }

            setStrokeRGB(cg, MeadowSkylightScene.RGB(hex: 0x5C7771), alpha: 0.62)
            cg.setLineWidth(max(0.8, unit * 0.024))
            cg.move(to: CGPoint(x: sheepX - unit * 0.026, y: sy + unit * 0.046))
            cg.addQuadCurve(to: CGPoint(x: sheepX + unit * 0.026, y: sy + unit * 0.046), control: CGPoint(x: sheepX, y: sy + unit * 0.068))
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
            let haloR = max(3.2, rect.width * 0.011)
            let coreR = max(1.2, rect.width * 0.0030)
            drawRadialGlow(in: cg, center: pt, radius: haloR, rgb: atm.celestialHalo, centerAlpha: alpha * 0.42)
            setFillRGB(cg, atm.celestialCore, alpha: alpha * 0.94)
            cg.fillEllipse(in: CGRect(x: pt.x - coreR, y: pt.y - coreR, width: coreR * 2, height: coreR * 2))
        }
    }

    private static func drawWashiPaperTextureCG(
        in cg: CGContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        isNight: Bool
    ) {
        let lut = IntertidalTopographyLUT.shared
        setStrokeRGB(cg, atm.celestialCore, alpha: isNight ? 0.042 : 0.068)
        cg.setLineWidth(max(0.60, rect.width * 0.0009))
        cg.setLineCap(.round)
        for f in lut.washiFibers {
            let x = rect.minX + f.u * rect.width
            let y = rect.minY + f.v * rect.height
            cg.move(to: CGPoint(x: x, y: y))
            cg.addLine(to: CGPoint(x: x + f.dx * rect.width, y: y + f.dy * rect.height))
        }
        cg.strokePath()

        setStrokeRGB(cg, atm.cloudRim, alpha: isNight ? 0.028 : 0.048)
        cg.setLineWidth(max(0.65, rect.width * 0.0011))
        for b in lut.barenMarks {
            let cx = rect.minX + b.cu * rect.width
            let cy = rect.minY + b.cv * rect.height
            let r = b.radius * min(rect.width, rect.height)
            cg.addArc(center: CGPoint(x: cx, y: cy), radius: r, startAngle: b.startRad, endAngle: b.endRad, clockwise: false)
            cg.strokePath()
        }
    }

    private static func drawPrairieGrassLayerCG(
        in cg: CGContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        phaseTime: Double,
        isPlaying: Bool,
        wash: TidestoneWashDescriptor,
        foreground: Bool
    ) {
        let bladeRGB = foreground
            ? MeadowSkylightScene.RGB.lerp(atm.foreGrass, atm.midHillRim, t: 0.26)
            : MeadowSkylightScene.RGB.lerp(atm.foreMeadow, atm.midHillRim, t: 0.34)
        let plumeRGB = MeadowSkylightScene.RGB.lerp(atm.midHillRim, atm.celestialCore, t: 0.54)
        let baseHalfW = max(0.85, rect.width * (foreground ? 0.0022 : 0.0016))

        var bladesPath = Path()
        var plumesPath = Path()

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
                MeadowVectorPaths.appendFeatheryPanicle(
                    to: &plumesPath,
                    tipX: tipX,
                    tipY: tipY,
                    ctrlX: ctrlX,
                    ctrlY: ctrlY,
                    plumeLen: max(4.0, h * 0.24)
                )
            }
        }

        cg.addPath(bladesPath.cgPath)
        setFillRGB(cg, bladeRGB, alpha: foreground ? 0.86 : 0.58)
        cg.fillPath()

        if foreground {
            cg.addPath(bladesPath.cgPath)
            setStrokeRGB(cg, atm.midHillRim, alpha: 0.24)
            cg.setLineWidth(max(0.55, rect.width * 0.0008))
            cg.strokePath()
        }

        cg.addPath(plumesPath.cgPath)
        setStrokeRGB(cg, plumeRGB, alpha: foreground ? 0.76 : 0.48)
        cg.setLineWidth(max(0.85, rect.width * 0.0015))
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
        let deepRGB = MeadowSkylightScene.RGB.lerp(atm.foreGrass, MeadowSkylightScene.RGB(hex: 0x071916), t: 0.42)
        let baseHalfW = max(1.6, rect.width * 0.0042)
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
        cg.addPath(path.cgPath)
        setFillRGB(cg, deepRGB, alpha: 0.52)
        cg.fillPath()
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
            let r = max(1.0, seed.size * (rect.width / 440.0))
            setFillRGB(cg, atm.celestialCore, alpha: wash == .breezePink ? 0.68 : 0.48)
            cg.fillEllipse(in: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2))
            setStrokeRGB(cg, atm.celestialCore, alpha: wash == .breezePink ? 0.44 : 0.28)
            cg.setLineWidth(max(0.65, r * 0.50))
            cg.move(to: CGPoint(x: pt.x - r * (wash == .breezePink ? 3.2 : 2.1), y: pt.y + r * 0.9))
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
                let flash = isPlaying ? (0.08 + pow(max(0.0, sin(phaseTime * 0.62)), 5.0) * 0.24) : 0.10
                setFillRGB(cg, atm.celestialHalo, alpha: flash)
                cg.fill(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height * 0.48))
            }
            // Dual-depth diagonal silver rain curtain
            let count = compact ? 18 : 44
            let slant: CGFloat = isStorm ? -0.34 : -0.20
            cg.setLineCap(.round)
            for i in 0..<count {
                let isFore = (i % 3 == 0)
                let seed = Double(i) * 1.6180339
                let ux = (seed * 0.73).truncatingRemainder(dividingBy: 0.94) + 0.03
                let speed = isPlaying ? (phaseTime * (0.34 + Double(i % 5) * 0.06)) : 0.0
                let vy = (seed * 1.9 + speed).truncatingRemainder(dividingBy: 0.88)
                let x = rect.minX + CGFloat(ux) * rect.width
                let y = rect.minY + CGFloat(vy) * rect.height
                let len = rect.height * (isFore ? 0.062 : 0.042)
                setStrokeRGB(cg, atm.celestialCore, alpha: isFore ? (isNight ? 0.46 : 0.56) : (isNight ? 0.26 : 0.34))
                cg.setLineWidth(max(0.8, rect.width * (isFore ? 0.0016 : 0.0011)))
                cg.move(to: CGPoint(x: x, y: y))
                cg.addLine(to: CGPoint(x: x + len * slant, y: y + len))
                cg.strokePath()
            }

            // Concentric wet-meadow raindrop ripples
            if !compact {
                for rip in MeadowSkylightScene.deterministicRainRipples {
                    let cyc = isPlaying ? ((phaseTime * 0.45 + rip.phase).truncatingRemainder(dividingBy: 1.0)) : ((rip.phase * 0.27).truncatingRemainder(dividingBy: 0.75) + 0.2)
                    let rx = rect.width * 0.018 * rip.scale * CGFloat(0.45 + cyc * 0.85)
                    let ry = rx * 0.34
                    let cx = rect.minX + CGFloat(rip.u) * rect.width
                    let cy = rect.minY + CGFloat(rip.v) * rect.height
                    let alpha = (1.0 - cyc * 0.82) * (isNight ? 0.36 : 0.48)
                    setStrokeRGB(cg, atm.celestialCore, alpha: alpha)
                    cg.setLineWidth(max(0.75, rect.width * 0.0012))
                    cg.strokeEllipse(in: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2))
                }
            }

        case .breezePink:
            // 5 sweeping multi-altitude calligraphic wind ribbons curling across sky and hills
            cg.setLineCap(.round)
            let bandCount = compact ? 3 : 5
            for band in 0..<bandCount {
                let baseY = rect.minY + rect.height * CGFloat(0.20 + Double(band) * 0.13)
                let shift = isPlaying ? (phaseTime * (0.14 + Double(band) * 0.02) + Double(band) * 0.27).truncatingRemainder(dividingBy: 1.0) : (Double(band) * 0.19)
                let startU = shift * 0.42 + 0.03
                setStrokeRGB(cg, atm.celestialCore, alpha: isNight ? 0.34 : 0.48)
                cg.setLineWidth(max(1.0, rect.width * (band % 2 == 0 ? 0.0018 : 0.0013)))
                for s in 0...24 {
                    let frac = Double(s) / 24.0
                    let u = startU + frac * 0.48
                    let x = rect.minX + CGFloat(u) * rect.width
                    let curl = sin(u * 8.5 + phaseTime * 1.4 + Double(band)) * 0.016
                    let y = baseY + CGFloat(curl) * rect.height
                    if s == 0 { cg.move(to: CGPoint(x: x, y: y)) } else { cg.addLine(to: CGPoint(x: x, y: y)) }
                }
                cg.strokePath()
            }

        case .mistWhite:
            // 4 multi-plane undulating silk valley fog ribbons draping across mountains, valley, and reeds
            let planes: [(v: Double, thick: Double, alphaDay: Double, alphaNight: Double, ph: Double)] = compact
                ? [(0.54, 0.075, 0.44, 0.30, 0.4), (0.76, 0.085, 0.38, 0.26, 2.1)]
                : [
                    (0.45, 0.065, 0.38, 0.24, 0.2),
                    (0.56, 0.085, 0.50, 0.34, 1.5),
                    (0.69, 0.080, 0.44, 0.30, 2.8),
                    (0.83, 0.075, 0.34, 0.22, 4.1)
                ]
            for pl in planes {
                let ph = pl.ph + (isPlaying ? phaseTime * 0.32 : 0.0)
                let fog = MeadowVectorPaths.fogRibbonPath(in: rect, baseV: pl.v, thicknessNorm: pl.thick, phase: ph)
                let alpha = isNight ? pl.alphaNight : pl.alphaDay
                drawPathVerticalGradient(
                    in: cg,
                    path: fog.cgPath,
                    topRGB: atm.celestialCore,
                    bottomRGB: atm.valleyMist,
                    topAlpha: alpha,
                    bottomAlpha: alpha * 0.35,
                    startY: rect.minY + CGFloat(pl.v - pl.thick) * rect.height,
                    endY: rect.minY + CGFloat(pl.v + pl.thick) * rect.height
                )
            }

        case .streamWater, .kilnOvertone:
            let count = compact ? 6 : 14
            for i in 0..<count {
                let seed = Double(i) * 2.39996
                let driftX = isPlaying ? sin(phaseTime * 0.42 + seed) * 0.028 : 0.0
                let ux = abs((seed * 0.61 + driftX).truncatingRemainder(dividingBy: 0.88)) + 0.06
                let vy = 0.42 + abs((seed * 0.37).truncatingRemainder(dividingBy: 0.36))
                let r = max(1.1, rect.width * 0.0028)
                setFillRGB(cg, atm.celestialCore, alpha: isNight ? 0.26 : 0.34)
                cg.fillEllipse(in: CGRect(x: rect.minX + CGFloat(ux) * rect.width - r, y: rect.minY + CGFloat(vy) * rect.height - r, width: r * 2, height: r * 2))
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
        guard radius > 1.0, centerAlpha > 0.002 else { return }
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

// MARK: - Pure SwiftUI Vector Mint-Celadon Prairie Skylight & 2.5D Ceramic Canvas (Zero Pixel Grid!)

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
            let atm = MeadowSkylightScene.atmosphere(forProgress: ebbProgress, style: resolvedStyle, wash: wash)
            let clampedAudio = audioEnergy.isFinite ? max(0.0, min(1.0, audioEnergy)) : 0.0
            let breath = isPlaying ? sin(phaseTime * 0.72) * (0.008 + clampedAudio * 0.006) : 0.0
            let midLow = MeadowSkylightScene.RGB.lerp(atm.skyMid, atm.skyHorizon, t: 0.52)

            // 1. 4-stop weather-infused Rayleigh sky gradient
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
                drawWashiPaperTextureSwiftUI(in: &ctx, rect: rect, atm: atm, style: resolvedStyle)
            }

            // 1b. Distant thunder warm under-cloud sheet-lightning glow
            if wash == .distantThunder {
                let pulse = isPlaying ? (0.18 + pow(max(0.0, sin(phaseTime * 0.62)), 4.0) * 0.28) : 0.22
                let glowC = CGPoint(x: rect.width * 0.62, y: rect.height * 0.40)
                let glowR = max(rect.width, rect.height) * 0.50
                ctx.fill(
                    Path(ellipseIn: CGRect(x: glowC.x - glowR, y: glowC.y - glowR, width: glowR * 2, height: glowR * 2)),
                    with: .radialGradient(
                        Gradient(colors: [atm.celestialHalo.color(opacity: pulse), atm.celestialHalo.color(opacity: 0.0)]),
                        center: glowC,
                        startRadius: 0,
                        endRadius: glowR
                    )
                )
            }

            // 2. Evening / nocturnal twinkling stars
            if atm.starOpacity > 0.01 {
                let starVeil: Double = (wash == .distantThunder || wash == .mistWhite) ? 0.58 : 1.0
                for (idx, star) in MeadowSkylightScene.deterministicStars.enumerated() {
                    if compactDetail && idx.isMultiple(of: 2) { continue }
                    let twinkle = isPlaying ? (0.72 + 0.28 * sin(phaseTime * 1.1 + star.phase)) : 0.88
                    let r = max(0.9, star.size * (rect.width / 360.0))
                    let pt = CGPoint(x: star.u * rect.width, y: star.v * rect.height)
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)),
                        with: .color(atm.celestialCore.color(opacity: atm.starOpacity * twinkle * starVeil))
                    )
                }
            }

            // 3. Celestial Sun / Crescent Moon + Radial Horizon Bloom + Acoustic Orbit Halos
            let celNorm = MeadowSkylightScene.celestialCenter(forProgress: ebbProgress, breathOffset: breath)
            let celPt = CGPoint(x: celNorm.x * rect.width, y: celNorm.y * rect.height)
            let celR = max(9.0, min(rect.width, rect.height) * (compactDetail ? 0.082 : 0.068))
            let celestialVeil: Double = (wash == .rainBrown || wash == .distantThunder) ? 0.78 : ((wash == .mistWhite) ? 0.86 : 1.0)

            let bloomCenter = CGPoint(x: celPt.x, y: rect.height * 0.48)
            let bloomR = max(rect.width, rect.height) * (wash == .mistWhite ? 0.56 : 0.46)
            ctx.fill(
                Path(ellipseIn: CGRect(x: bloomCenter.x - bloomR, y: bloomCenter.y - bloomR, width: bloomR * 2, height: bloomR * 2)),
                with: .radialGradient(
                    Gradient(colors: [
                        atm.celestialHalo.color(opacity: resolvedStyle == .dayPaper ? 0.32 : 0.20),
                        atm.celestialHalo.color(opacity: 0.0)
                    ]),
                    center: bloomCenter,
                    startRadius: 0,
                    endRadius: bloomR
                )
            )

            let auraR = celR * CGFloat((wash == .mistWhite ? 4.8 : 3.8) + clampedAudio * 0.35)
            ctx.fill(
                Path(ellipseIn: CGRect(x: celPt.x - auraR, y: celPt.y - auraR, width: auraR * 2, height: auraR * 2)),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: atm.celestialCore.color(opacity: (resolvedStyle == .dayPaper ? 0.42 : 0.28) * celestialVeil), location: 0.0),
                        .init(color: atm.celestialHalo.color(opacity: resolvedStyle == .dayPaper ? 0.22 : 0.16), location: 0.42),
                        .init(color: atm.celestialHalo.color(opacity: 0.0), location: 1.0)
                    ]),
                    center: celPt,
                    startRadius: celR * 0.6,
                    endRadius: auraR
                )
            )

            if !compactDetail {
                for (ringScale, ringAlpha) in [(1.72, resolvedStyle == .dayPaper ? 0.22 : 0.14),
                                               (2.48, resolvedStyle == .dayPaper ? 0.13 : 0.08)] {
                    let rr = celR * CGFloat(ringScale)
                    ctx.stroke(
                        Path(ellipseIn: CGRect(x: celPt.x - rr, y: celPt.y - rr, width: rr * 2, height: rr * 2)),
                        with: .color(atm.celestialCore.color(opacity: ringAlpha * celestialVeil)),
                        lineWidth: max(0.8, rect.width * 0.0014)
                    )
                }
            }

            if atm.isCrescentMoon {
                var moon = Path()
                moon.addEllipse(in: CGRect(x: celPt.x - celR, y: celPt.y - celR, width: celR * 2, height: celR * 2))
                moon.addEllipse(in: CGRect(x: celPt.x - celR * 0.42, y: celPt.y - celR * 1.18, width: celR * 1.92, height: celR * 1.92))
                ctx.fill(moon, with: .color(atm.celestialCore.color(opacity: 0.96 * celestialVeil)), style: FillStyle(eoFill: true))
            } else {
                let sunRect = CGRect(x: celPt.x - celR, y: celPt.y - celR, width: celR * 2, height: celR * 2)
                ctx.fill(
                    Path(ellipseIn: sunRect),
                    with: .linearGradient(
                        Gradient(colors: [
                            atm.celestialCore.color(opacity: 0.99 * celestialVeil),
                            MeadowSkylightScene.RGB.lerp(atm.celestialCore, atm.celestialHalo, t: 0.36).color(opacity: 0.95 * celestialVeil)
                        ]),
                        startPoint: CGPoint(x: celPt.x - celR * 0.4, y: celPt.y - celR),
                        endPoint: CGPoint(x: celPt.x + celR * 0.4, y: celPt.y + celR)
                    )
                )
            }

            // 3b. Soft crepuscular sunbeam / moonlight veil
            if !compactDetail && wash != .rainBrown && wash != .distantThunder {
                let beamTopW = celR * 1.15
                let beamBotW = rect.width * 0.40
                var beam = Path()
                beam.move(to: CGPoint(x: celPt.x - beamTopW, y: celPt.y))
                beam.addLine(to: CGPoint(x: celPt.x + beamTopW, y: celPt.y))
                beam.addLine(to: CGPoint(x: celPt.x + beamBotW * 0.65, y: rect.height * 0.82))
                beam.addLine(to: CGPoint(x: celPt.x - beamBotW * 0.45, y: rect.height * 0.82))
                beam.closeSubpath()
                let beamAlpha = (resolvedStyle == .dayPaper ? 0.11 : 0.06) * (1.0 + clampedAudio * 0.20)
                ctx.fill(
                    beam,
                    with: .linearGradient(
                        Gradient(colors: [atm.celestialHalo.color(opacity: beamAlpha), atm.celestialCore.color(opacity: 0.0)]),
                        startPoint: CGPoint(x: celPt.x, y: celPt.y),
                        endPoint: CGPoint(x: celPt.x, y: rect.height * 0.82)
                    )
                )
            }

            // 4. Silky Alto-Stratus Cloud Veils
            let p = ebbProgress.isFinite ? max(0.0, min(1.0, ebbProgress)) : 0.0
            let driftSpeed = (wash == .breezePink) ? 0.016 : 0.008
            let drift = isPlaying ? (phaseTime * driftSpeed).truncatingRemainder(dividingBy: 1.0) : 0.0
            let cloudScale: CGFloat = (wash == .distantThunder || wash == .rainBrown) ? 1.24 : 1.0
            let cloudAlphaBoost: Double = (wash == .distantThunder) ? 1.18 : ((wash == .rainBrown) ? 1.10 : 1.0)
            let cloudSpecs: [(u: Double, v: Double, w: CGFloat, alpha: Double, variant: Int)] = compactDetail
                ? [((0.28 + p * 0.24 + drift).truncatingRemainder(dividingBy: 1.15) - 0.07, 0.25, rect.width * 0.28 * cloudScale, min(0.92, 0.68 * cloudAlphaBoost), 0)]
                : [
                    ((0.23 + p * 0.26 + drift).truncatingRemainder(dividingBy: 1.20) - 0.10, 0.23, rect.width * 0.29 * cloudScale, min(0.94, 0.76 * cloudAlphaBoost), 0),
                    ((0.70 + p * 0.18 + drift * 0.7).truncatingRemainder(dividingBy: 1.24) - 0.12, 0.31, rect.width * 0.24 * cloudScale, min(0.90, 0.64 * cloudAlphaBoost), 1),
                    ((0.46 + p * 0.14 + drift * 0.45).truncatingRemainder(dividingBy: 1.28) - 0.14, 0.17, rect.width * 0.20 * cloudScale, min(0.82, 0.42 * cloudAlphaBoost), 0)
                ]
            for cs in cloudSpecs {
                let cpt = CGPoint(x: CGFloat(cs.u) * rect.width, y: CGFloat(cs.v) * rect.height)
                let cloud = MeadowVectorPaths.silkyCloudPath(center: cpt, width: cs.w, variant: cs.variant)
                let ch = cs.w * 0.25
                ctx.fill(
                    cloud,
                    with: .linearGradient(
                        Gradient(colors: [atm.cloudRim.color(opacity: cs.alpha), atm.cloudBody.color(opacity: cs.alpha * 0.74)]),
                        startPoint: CGPoint(x: cpt.x, y: cpt.y - ch * 0.60),
                        endPoint: CGPoint(x: cpt.x, y: cpt.y + ch * 0.32)
                    )
                )
            }

            // 4b. Distant calligraphic wind-gliding sky birds
            if !compactDetail && wash != .distantThunder {
                let birdCol = resolvedStyle == .dayPaper
                    ? MeadowSkylightScene.RGB.lerp(atm.farMountain, atm.skyZenith, t: 0.35).color(opacity: 0.48)
                    : atm.celestialCore.color(opacity: 0.30)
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
                    style: StrokeStyle(lineWidth: max(0.85, rect.width * 0.0014), lineCap: .round, lineJoin: .round)
                )
            }

            // 5. Distant Mountain Ridge + Coastal Surf Bay / Foothills & Valley Mist
            let steps = compactDetail ? 36 : 84
            let farFill = MeadowVectorPaths.hillFillPath(in: rect, steps: steps, vAt: MeadowSkylightScene.farMountainV)
            ctx.fill(
                farFill,
                with: .linearGradient(
                    Gradient(colors: [
                        atm.farMountain.color(),
                        MeadowSkylightScene.RGB.lerp(atm.farMountain, atm.valleyMist, t: resolvedStyle == .dayPaper ? 0.54 : 0.34).color()
                    ]),
                    startPoint: CGPoint(x: rect.midX, y: rect.height * 0.42),
                    endPoint: CGPoint(x: rect.midX, y: rect.height * 0.66)
                )
            )
            let farCrest = MeadowVectorPaths.hillCrestPath(in: rect, steps: steps, vAt: MeadowSkylightScene.farMountainV)
            ctx.stroke(
                farCrest,
                with: .color(atm.cloudRim.color(opacity: resolvedStyle == .dayPaper ? 0.28 : 0.14)),
                style: StrokeStyle(lineWidth: max(0.8, rect.height * 0.0016), lineCap: .round)
            )

            if wash == .kilnOvertone {
                let bayRect = CGRect(x: 0, y: rect.height * 0.505, width: rect.width, height: rect.height * 0.185)
                ctx.fill(
                    Path(bayRect),
                    with: .linearGradient(
                        Gradient(colors: [
                            atm.distantBay.color(opacity: 0.94),
                            MeadowSkylightScene.RGB.lerp(atm.distantBay, atm.midHillRim, t: resolvedStyle == .dayPaper ? 0.38 : 0.24).color(opacity: 0.96)
                        ]),
                        startPoint: CGPoint(x: rect.midX, y: bayRect.minY),
                        endPoint: CGPoint(x: rect.midX, y: bayRect.maxY)
                    )
                )

                var glints = Path()
                for row in 0..<(compactDetail ? 3 : 5) {
                    let wy = bayRect.minY + bayRect.height * CGFloat(0.14 + Double(row) * 0.15)
                    let span = rect.width * CGFloat(0.24 - Double(row) * 0.032)
                    let wx = celPt.x - span * 0.5 + CGFloat(sin(phaseTime * 1.1 + Double(row))) * 6.0
                    glints.move(to: CGPoint(x: wx, y: wy))
                    glints.addLine(to: CGPoint(x: wx + span, y: wy))
                }
                ctx.stroke(
                    glints,
                    with: .color(atm.celestialCore.color(opacity: resolvedStyle == .dayPaper ? 0.48 : 0.36)),
                    style: StrokeStyle(lineWidth: max(1.1, rect.height * 0.0022), lineCap: .round)
                )

                let surfCount = compactDetail ? 2 : 3
                for tier in 0..<surfCount {
                    let surfPhase = isPlaying ? ((phaseTime * 0.22 + Double(tier) * 0.33).truncatingRemainder(dividingBy: 1.0)) : (0.22 + Double(tier) * 0.28)
                    let baseV = 0.535 + surfPhase * 0.082
                    let alpha = max(0.18, sin(surfPhase * .pi) * (resolvedStyle == .dayPaper ? 0.76 : 0.54))
                    let surfPath = MeadowVectorPaths.hillCrestPath(in: rect, steps: 40) { u in
                        baseV + 0.008 * sin(u * .pi * 3.2 + Double(tier) * 1.4)
                    }
                    ctx.stroke(
                        surfPath,
                        with: .color(atm.celestialCore.color(opacity: alpha)),
                        style: StrokeStyle(lineWidth: max(1.1, rect.height * 0.0026), lineCap: .round)
                    )
                }
            } else {
                let footFill = MeadowVectorPaths.hillFillPath(in: rect, steps: steps, vAt: MeadowSkylightScene.foothillV)
                ctx.fill(
                    footFill,
                    with: .linearGradient(
                        Gradient(colors: [
                            MeadowSkylightScene.RGB.lerp(atm.farMountain, atm.midHill, t: 0.46).color(opacity: 0.95),
                            MeadowSkylightScene.RGB.lerp(atm.midHill, atm.valleyMist, t: resolvedStyle == .dayPaper ? 0.42 : 0.26).color(opacity: 0.95)
                        ]),
                        startPoint: CGPoint(x: rect.midX, y: rect.height * 0.50),
                        endPoint: CGPoint(x: rect.midX, y: rect.height * 0.72)
                    )
                )
                let footCrest = MeadowVectorPaths.hillCrestPath(in: rect, steps: steps, vAt: MeadowSkylightScene.foothillV)
                ctx.stroke(
                    footCrest,
                    with: .color(atm.midHillRim.color(opacity: resolvedStyle == .dayPaper ? 0.34 : 0.20)),
                    style: StrokeStyle(lineWidth: max(0.9, rect.height * 0.0018), lineCap: .round)
                )

                let mistRect = CGRect(x: 0, y: rect.height * 0.47, width: rect.width, height: rect.height * 0.22)
                let mistAlpha = (wash == .mistWhite) ? (resolvedStyle == .dayPaper ? 0.74 : 0.52) : (resolvedStyle == .dayPaper ? 0.52 : 0.30)
                ctx.fill(
                    Path(mistRect),
                    with: .linearGradient(
                        Gradient(colors: [
                            atm.valleyMist.color(opacity: 0.0),
                            atm.valleyMist.color(opacity: mistAlpha),
                            atm.valleyMist.color(opacity: 0.0)
                        ]),
                        startPoint: CGPoint(x: rect.midX, y: mistRect.minY),
                        endPoint: CGPoint(x: rect.midX, y: mistRect.maxY)
                    )
                )
            }

            // 6. Midground Sunlit Celadon Pasture Slope + Wind Contours
            let midFill = MeadowVectorPaths.hillFillPath(in: rect, steps: steps, vAt: MeadowSkylightScene.midHillV)
            ctx.fill(
                midFill,
                with: .linearGradient(
                    Gradient(colors: [
                        MeadowSkylightScene.RGB.lerp(atm.midHill, atm.midHillRim, t: resolvedStyle == .dayPaper ? 0.18 : 0.12).color(),
                        MeadowSkylightScene.RGB.lerp(atm.midHill, atm.foreMeadow, t: 0.56).color()
                    ]),
                    startPoint: CGPoint(x: rect.midX, y: rect.height * 0.56),
                    endPoint: CGPoint(x: rect.midX, y: rect.height * 0.84)
                )
            )

            let midCrest = MeadowVectorPaths.hillCrestPath(in: rect, steps: steps, vAt: MeadowSkylightScene.midHillV)
            ctx.stroke(
                midCrest,
                with: .color(atm.midHillRim.color(opacity: resolvedStyle == .dayPaper ? 0.68 : 0.44)),
                style: StrokeStyle(lineWidth: max(1.1, rect.height * 0.0028), lineCap: .round)
            )

            if !compactDetail {
                for band in 1...2 {
                    let shift = Double(band) * 0.032
                    let contour = MeadowVectorPaths.hillCrestPath(in: rect, steps: 48) { u in
                        MeadowSkylightScene.midHillV(u: u) + shift + 0.007 * sin(u * 9.0 + Double(band))
                    }
                    ctx.stroke(
                        contour,
                        with: .color(atm.midHillRim.color(opacity: (resolvedStyle == .dayPaper ? 0.20 : 0.12) / Double(band))),
                        style: StrokeStyle(lineWidth: max(0.8, rect.height * 0.0015), lineCap: .round)
                    )
                }
            }

            if !compactDetail {
                let lowMist = CGRect(x: 0, y: rect.height * 0.66, width: rect.width, height: rect.height * 0.16)
                let lowMistAlpha = (wash == .mistWhite) ? (resolvedStyle == .dayPaper ? 0.58 : 0.38) : (resolvedStyle == .dayPaper ? 0.30 : 0.18)
                ctx.fill(
                    Path(lowMist),
                    with: .linearGradient(
                        Gradient(colors: [
                            atm.valleyMist.color(opacity: 0.0),
                            atm.valleyMist.color(opacity: lowMistAlpha),
                            atm.valleyMist.color(opacity: 0.0)
                        ]),
                        startPoint: CGPoint(x: rect.midX, y: lowMist.minY),
                        endPoint: CGPoint(x: rect.midX, y: lowMist.maxY)
                    )
                )
            }

            // 7. Foreground Deep Celadon Prairie Knoll + Brook + Reeds Cradling 2.5D Ceramic Mie & Mou
            let foreFill = MeadowVectorPaths.hillFillPath(in: rect, steps: steps, vAt: MeadowSkylightScene.foreMeadowV)
            ctx.fill(
                foreFill,
                with: .linearGradient(
                    Gradient(colors: [atm.foreMeadow.color(), atm.foreGrass.color()]),
                    startPoint: CGPoint(x: rect.midX, y: rect.height * 0.72),
                    endPoint: CGPoint(x: rect.midX, y: rect.height)
                )
            )

            let foreCrest = MeadowVectorPaths.hillCrestPath(in: rect, steps: steps, vAt: MeadowSkylightScene.foreMeadowV)
            ctx.stroke(
                foreCrest,
                with: .color(atm.midHillRim.color(opacity: resolvedStyle == .dayPaper ? 0.48 : 0.32)),
                style: StrokeStyle(lineWidth: max(1.0, rect.height * 0.0024), lineCap: .round)
            )

            if wash == .streamWater {
                drawWindingStreamSwiftUI(in: &ctx, rect: rect, atm: atm, style: resolvedStyle)
            }

            if !compactDetail {
                for band in 1...2 {
                    let shift = Double(band) * 0.052
                    let contour = MeadowVectorPaths.hillCrestPath(in: rect, steps: 44) { u in
                        MeadowSkylightScene.foreMeadowV(u: u) + shift + 0.006 * sin(u * 10.5 + Double(band))
                    }
                    ctx.stroke(
                        contour,
                        with: .color(atm.midHillRim.color(opacity: (resolvedStyle == .dayPaper ? 0.16 : 0.10) / Double(band))),
                        style: StrokeStyle(lineWidth: max(0.75, rect.height * 0.0014), lineCap: .round)
                    )
                }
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

    private func drawWindingStreamSwiftUI(
        in ctx: inout GraphicsContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        style: TidestonePaletteStyle
    ) {
        let brook = MeadowVectorPaths.streamRibbonPaths(in: rect)
        let topCol = MeadowSkylightScene.RGB.lerp(atm.skyZenith, atm.celestialCore, t: style == .dayPaper ? 0.35 : 0.25)
        let botCol = MeadowSkylightScene.RGB.lerp(atm.skyMid, atm.celestialCore, t: style == .dayPaper ? 0.55 : 0.38)
        ctx.fill(
            brook.water,
            with: .linearGradient(
                Gradient(colors: [
                    topCol.color(opacity: style == .dayPaper ? 0.88 : 0.78),
                    botCol.color(opacity: style == .dayPaper ? 0.78 : 0.64)
                ]),
                startPoint: CGPoint(x: rect.width * 0.36, y: brook.startY),
                endPoint: CGPoint(x: rect.width * 0.40, y: brook.endY)
            )
        )

        var banks = Path()
        banks.addPath(brook.leftBank)
        banks.addPath(brook.rightBank)
        ctx.stroke(
            banks,
            with: .color(atm.celestialCore.color(opacity: style == .dayPaper ? 0.62 : 0.38)),
            style: StrokeStyle(lineWidth: max(1.0, rect.width * 0.0020), lineCap: .round)
        )

        var ripples = Path()
        for idx in 0..<6 {
            let flow = isPlaying ? ((phaseTime * 0.22 + Double(idx) * 0.165).truncatingRemainder(dividingBy: 1.0)) : (0.12 + Double(idx) * 0.15)
            let ry = brook.startY + CGFloat(flow) * (brook.endY - brook.startY)
            let centerU = 0.345 + 0.055 * sin(flow * .pi * 1.35 - 0.5)
            let halfSpan = rect.width * CGFloat(0.018 + flow * 0.038)
            let cx = CGFloat(centerU) * rect.width
            ripples.move(to: CGPoint(x: cx - halfSpan, y: ry))
            ripples.addQuadCurve(to: CGPoint(x: cx + halfSpan, y: ry), control: CGPoint(x: cx, y: ry + rect.height * 0.008))
        }
        ctx.stroke(
            ripples,
            with: .color(atm.celestialCore.color(opacity: style == .dayPaper ? 0.72 : 0.50)),
            style: StrokeStyle(lineWidth: max(0.95, rect.width * 0.0018), lineCap: .round)
        )
    }

    private func drawMeadowDuoSwiftUI(
        in ctx: inout GraphicsContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        style: TidestonePaletteStyle,
        clampedAudio: Double
    ) {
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
            let glowR = unit * CGFloat(1.35 + clampedAudio * 0.35)
            ctx.fill(
                Path(ellipseIn: CGRect(x: midDuo.x - glowR, y: midDuo.y - glowR, width: glowR * 2, height: glowR * 2)),
                with: .radialGradient(
                    Gradient(colors: [
                        atm.celestialCore.color(opacity: style == .dayPaper ? 0.18 : 0.14),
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
                    let rad = unit * CGFloat(0.75 + prog * (0.95 + clampedAudio * 0.30))
                    let alpha = (1.0 - prog) * (style == .dayPaper ? 0.28 : 0.22)
                    var arc = Path()
                    arc.addArc(
                        center: CGPoint(x: midDuo.x, y: midDuo.y + unit * 0.10),
                        radius: rad,
                        startAngle: .radians(-Double.pi * 0.78),
                        endAngle: .radians(-Double.pi * 0.22),
                        clockwise: false
                    )
                    ctx.stroke(
                        arc,
                        with: .color(atm.celestialCore.color(opacity: alpha)),
                        style: StrokeStyle(lineWidth: max(0.9, unit * 0.022), lineCap: .round)
                    )
                }
            }
        }

        let shadowColor = Color(.sRGB, red: 0.03, green: 0.09, blue: 0.08, opacity: style == .dayPaper ? 0.24 : 0.46)
        ctx.fill(Path(ellipseIn: CGRect(x: sheepX - unit * 0.34, y: sheepBaseY - unit * 0.065, width: unit * 0.68, height: unit * 0.13)), with: .color(shadowColor))
        ctx.fill(Path(ellipseIn: CGRect(x: cowX - unit * 0.40, y: cowBaseY - unit * 0.068, width: unit * 0.80, height: unit * 0.14)), with: .color(shadowColor))

        // 1. Mou
        let cy = cowBaseY - unit * 0.39 + bobCow
        let cowTop: Color = {
            switch style {
            case .dayPaper: return MeadowSkylightScene.RGB(hex: 0x6788AA).color()
            case .nightBasalt: return MeadowSkylightScene.RGB(hex: 0x6286AB).color()
            case .oledAmber: return MeadowSkylightScene.RGB(hex: 0x6A4C28).color()
            }
        }()
        let cowBot: Color = {
            switch style {
            case .dayPaper: return MeadowSkylightScene.RGB(hex: 0x2A3F59).color()
            case .nightBasalt: return MeadowSkylightScene.RGB(hex: 0x22354B).color()
            case .oledAmber: return MeadowSkylightScene.RGB(hex: 0x291C0D).color()
            }
        }()

        let earCol = style == .oledAmber
            ? MeadowSkylightScene.RGB(hex: 0x4A341B).color()
            : MeadowSkylightScene.RGB(hex: 0x466380).color()
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            var ear = Path(ellipseIn: CGRect(x: -unit * 0.09, y: -unit * 0.045, width: unit * 0.18, height: unit * 0.09))
            ear = ear.applying(CGAffineTransform(rotationAngle: sx * 0.38).concatenating(CGAffineTransform(translationX: cowX + sx * unit * 0.33, y: cy - unit * 0.13)))
            ctx.fill(ear, with: .color(earCol))
        }

        let cowHornTop = style == .oledAmber
            ? MeadowSkylightScene.RGB(hex: 0xECC682).color()
            : MeadowSkylightScene.RGB(hex: 0xF4F9F7).color()
        let cowHornBot = style == .oledAmber
            ? MeadowSkylightScene.RGB(hex: 0xB88B48).color()
            : MeadowSkylightScene.RGB(hex: 0xBDCEC9).color()
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            var hp = Path()
            hp.move(to: CGPoint(x: cowX + sx * unit * 0.14, y: cy - unit * 0.24))
            hp.addQuadCurve(to: CGPoint(x: cowX + sx * unit * 0.31, y: cy - unit * 0.42), control: CGPoint(x: cowX + sx * unit * 0.29, y: cy - unit * 0.27))
            hp.addQuadCurve(to: CGPoint(x: cowX + sx * unit * 0.19, y: cy - unit * 0.22), control: CGPoint(x: cowX + sx * unit * 0.22, y: cy - unit * 0.34))
            hp.closeSubpath()
            ctx.fill(
                hp,
                with: .linearGradient(
                    Gradient(colors: [cowHornTop, cowHornBot]),
                    startPoint: CGPoint(x: cowX, y: cy - unit * 0.43),
                    endPoint: CGPoint(x: cowX, y: cy - unit * 0.22)
                )
            )
        }

        let cowRect = CGRect(x: cowX - unit * 0.36, y: cy - unit * 0.28, width: unit * 0.72, height: unit * 0.59)
        ctx.fill(
            RoundedRectangle(cornerRadius: unit * 0.29, style: .continuous).path(in: cowRect),
            with: .linearGradient(
                Gradient(colors: [cowTop, cowBot]),
                startPoint: CGPoint(x: cowX - unit * 0.20, y: cowRect.minY),
                endPoint: CGPoint(x: cowX + unit * 0.20, y: cowRect.maxY)
            )
        )

        let snoutTop = style == .oledAmber
            ? MeadowSkylightScene.RGB(hex: 0xD8AD6A).color()
            : MeadowSkylightScene.RGB(hex: 0xF4FAF7).color()
        let snoutBot = style == .oledAmber
            ? MeadowSkylightScene.RGB(hex: 0xAF8242).color()
            : MeadowSkylightScene.RGB(hex: 0xCBDCD7).color()
        let snoutRect = CGRect(x: cowX - unit * 0.20, y: cy + unit * 0.02, width: unit * 0.40, height: unit * 0.21)
        ctx.fill(
            Path(ellipseIn: snoutRect),
            with: .linearGradient(
                Gradient(colors: [snoutTop, snoutBot]),
                startPoint: CGPoint(x: cowX, y: snoutRect.minY),
                endPoint: CGPoint(x: cowX, y: snoutRect.maxY)
            )
        )

        // 2. Mie
        let sy = sheepBaseY - unit * 0.37 + bobSheep
        let woolTop: Color = {
            switch style {
            case .dayPaper: return MeadowSkylightScene.RGB(hex: 0xFFFFFF).color()
            case .nightBasalt: return MeadowSkylightScene.RGB(hex: 0xF4FAF8).color()
            case .oledAmber: return MeadowSkylightScene.RGB(hex: 0xF0CA86).color()
            }
        }()
        let woolBot: Color = {
            switch style {
            case .dayPaper: return MeadowSkylightScene.RGB(hex: 0xD2E6DF).color()
            case .nightBasalt: return MeadowSkylightScene.RGB(hex: 0xB8D2CB).color()
            case .oledAmber: return MeadowSkylightScene.RGB(hex: 0xB68846).color()
            }
        }()

        var horns = Path()
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            horns.move(to: CGPoint(x: sheepX + sx * unit * 0.11, y: sy - unit * 0.25))
            horns.addQuadCurve(
                to: CGPoint(x: sheepX + sx * unit * 0.29, y: sy - unit * 0.20),
                control: CGPoint(x: sheepX + sx * unit * 0.26, y: sy - unit * 0.43)
            )
        }
        ctx.stroke(
            horns,
            with: .color(MeadowSkylightScene.RGB(hex: 0xDE9C42).color()),
            style: StrokeStyle(lineWidth: max(1.2, unit * 0.072), lineCap: .round)
        )

        var wool = Path()
        wool.addEllipse(in: CGRect(x: sheepX - unit * 0.32, y: sy - unit * 0.16, width: unit * 0.38, height: unit * 0.38))
        wool.addEllipse(in: CGRect(x: sheepX - unit * 0.06, y: sy - unit * 0.16, width: unit * 0.38, height: unit * 0.38))
        wool.addEllipse(in: CGRect(x: sheepX - unit * 0.25, y: sy - unit * 0.32, width: unit * 0.50, height: unit * 0.42))
        wool.addEllipse(in: CGRect(x: sheepX - unit * 0.29, y: sy - unit * 0.08, width: unit * 0.58, height: unit * 0.42))
        ctx.fill(
            wool,
            with: .linearGradient(
                Gradient(colors: [woolTop, woolBot]),
                startPoint: CGPoint(x: sheepX - unit * 0.18, y: sy - unit * 0.32),
                endPoint: CGPoint(x: sheepX + unit * 0.18, y: sy + unit * 0.34)
            )
        )

        let faceTop = style == .oledAmber
            ? MeadowSkylightScene.RGB(hex: 0xD9AE6B).color()
            : MeadowSkylightScene.RGB(hex: 0xEFF6F3).color()
        let faceBot = style == .oledAmber
            ? MeadowSkylightScene.RGB(hex: 0xB88C4A).color()
            : MeadowSkylightScene.RGB(hex: 0xDAEAE4).color()
        let faceRect = CGRect(x: sheepX - unit * 0.175, y: sy - unit * 0.12, width: unit * 0.35, height: unit * 0.27)
        ctx.fill(
            Path(ellipseIn: faceRect),
            with: .linearGradient(
                Gradient(colors: [faceTop, faceBot]),
                startPoint: CGPoint(x: sheepX, y: faceRect.minY),
                endPoint: CGPoint(x: sheepX, y: faceRect.maxY)
            )
        )

        let innerEarCol = style == .oledAmber
            ? MeadowSkylightScene.RGB(hex: 0x9C6E3A).color(opacity: 0.55)
            : MeadowSkylightScene.RGB(hex: style == .dayPaper ? 0xE7C2B6 : 0x9C7A73).color(opacity: 0.62)
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            let xform = CGAffineTransform(rotationAngle: sx * 0.42).concatenating(CGAffineTransform(translationX: sheepX + sx * unit * 0.23, y: sy - unit * 0.08))
            let outerEar = Path(ellipseIn: CGRect(x: -unit * 0.075, y: -unit * 0.036, width: unit * 0.15, height: unit * 0.072)).applying(xform)
            let innerEar = Path(ellipseIn: CGRect(x: -unit * 0.048, y: -unit * 0.022, width: unit * 0.096, height: unit * 0.044)).applying(xform)
            ctx.fill(outerEar, with: .color(woolBot))
            ctx.fill(innerEar, with: .color(innerEarCol))
        }

        if !compactDetail {
            var hornSheen = Path()
            for side in [-1.0, 1.0] {
                let sx = CGFloat(side)
                hornSheen.move(to: CGPoint(x: sheepX + sx * unit * 0.12, y: sy - unit * 0.27))
                hornSheen.addQuadCurve(
                    to: CGPoint(x: sheepX + sx * unit * 0.27, y: sy - unit * 0.23),
                    control: CGPoint(x: sheepX + sx * unit * 0.24, y: sy - unit * 0.42)
                )
            }
            ctx.stroke(
                hornSheen,
                with: .color(MeadowSkylightScene.RGB(hex: 0xFFF3D1).color(opacity: style == .oledAmber ? 0.38 : 0.65)),
                style: StrokeStyle(lineWidth: max(0.8, unit * 0.024), lineCap: .round)
            )

            var mouSpec = Path()
            mouSpec.move(to: CGPoint(x: cowX - unit * 0.22, y: cy - unit * 0.18))
            mouSpec.addQuadCurve(to: CGPoint(x: cowX - unit * 0.02, y: cy - unit * 0.23), control: CGPoint(x: cowX - unit * 0.14, y: cy - unit * 0.25))
            ctx.stroke(
                mouSpec,
                with: .color(Color.white.opacity(style == .dayPaper ? 0.64 : 0.38)),
                style: StrokeStyle(lineWidth: max(1.0, unit * 0.038), lineCap: .round)
            )

            var mieSpec = Path()
            mieSpec.move(to: CGPoint(x: sheepX - unit * 0.16, y: sy - unit * 0.23))
            mieSpec.addQuadCurve(to: CGPoint(x: sheepX + unit * 0.01, y: sy - unit * 0.27), control: CGPoint(x: sheepX - unit * 0.08, y: sy - unit * 0.28))
            ctx.stroke(
                mieSpec,
                with: .color(Color.white.opacity(style == .oledAmber ? 0.38 : 0.78)),
                style: StrokeStyle(lineWidth: max(1.0, unit * 0.038), lineCap: .round)
            )

            let blushCol = (style == .oledAmber
                ? MeadowSkylightScene.RGB(hex: 0xC88A45)
                : MeadowSkylightScene.RGB(hex: style == .dayPaper ? 0xEAA99B : 0xC98D82)
            ).color(opacity: style == .dayPaper ? 0.24 : 0.18)
            let br = max(1.4, unit * 0.044)
            for side in [-1.0, 1.0] {
                let sx = CGFloat(side)
                ctx.fill(Path(ellipseIn: CGRect(x: sheepX + sx * unit * 0.118 - br, y: sy + unit * 0.032 - br * 0.65, width: br * 2, height: br * 1.3)), with: .color(blushCol))
                ctx.fill(Path(ellipseIn: CGRect(x: cowX + sx * unit * 0.155 - br, y: cy - unit * 0.02 - br * 0.65, width: br * 2, height: br * 1.3)), with: .color(blushCol))
            }

            let eyeInk = MeadowSkylightScene.RGB(hex: 0x132522).color()
            let er = max(1.15, unit * 0.039)
            let catchR = max(0.55, er * 0.36)
            let mieBlink = isPlaying ? MeadowSkylightScene.blinkFactor(at: phaseTime, period: 4.8, phaseOffset: 0.0) : 1.0
            let mouBlink = isPlaying ? MeadowSkylightScene.blinkFactor(at: phaseTime, period: 5.7, phaseOffset: 2.3) : 1.0

            for side in [-1.0, 1.0] {
                let sx = CGFloat(side)
                let ex = sheepX + sx * unit * 0.086
                let ey = sy - unit * 0.010
                if mieBlink < 0.35 {
                    var smile = Path()
                    smile.move(to: CGPoint(x: ex - er * 1.1, y: ey + er * 0.15))
                    smile.addQuadCurve(to: CGPoint(x: ex + er * 1.1, y: ey + er * 0.15), control: CGPoint(x: ex, y: ey - er * 0.95))
                    ctx.stroke(smile, with: .color(eyeInk), style: StrokeStyle(lineWidth: max(1.0, unit * 0.034), lineCap: .round))
                } else {
                    ctx.fill(Path(ellipseIn: CGRect(x: ex - er, y: ey - er, width: er * 2, height: er * 2)), with: .color(eyeInk))
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: ex - er * 0.32 - catchR, y: ey - er * 0.34 - catchR, width: catchR * 2, height: catchR * 2)),
                        with: .color(Color.white.opacity(style == .oledAmber ? 0.72 : 0.94))
                    )
                }

                let cex = cowX + sx * unit * 0.106
                let cey = cy - unit * 0.082
                if mouBlink < 0.35 {
                    var restArc = Path()
                    restArc.move(to: CGPoint(x: cex - er * 1.1, y: cey))
                    restArc.addQuadCurve(to: CGPoint(x: cex + er * 1.1, y: cey), control: CGPoint(x: cex, y: cey + er * 0.85))
                    ctx.stroke(restArc, with: .color(MeadowSkylightScene.RGB(hex: 0xEAF3F0).color(opacity: 0.86)), style: StrokeStyle(lineWidth: max(1.0, unit * 0.034), lineCap: .round))
                } else {
                    let rimHalo = style == .oledAmber
                        ? MeadowSkylightScene.RGB(hex: 0xF5CE84).color(opacity: 0.78)
                        : MeadowSkylightScene.RGB(hex: 0xEAF3F0).color(opacity: style == .dayPaper ? 0.25 : 0.92)
                    ctx.fill(Path(ellipseIn: CGRect(x: cex - er * 1.12, y: cey - er * 1.12, width: er * 2.24, height: er * 2.24)), with: .color(rimHalo))
                    ctx.fill(Path(ellipseIn: CGRect(x: cex - er, y: cey - er, width: er * 2, height: er * 2)), with: .color(eyeInk))
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: cex - er * 0.32 - catchR, y: cey - er * 0.34 - catchR, width: catchR * 2, height: catchR * 2)),
                        with: .color(Color.white.opacity(style == .oledAmber ? 0.75 : 0.95))
                    )
                }

                let nr = max(0.75, er * 0.52)
                ctx.fill(
                    Path(ellipseIn: CGRect(x: cowX + sx * unit * 0.065 - nr, y: cy + unit * 0.108 - nr, width: nr * 2, height: nr * 2)),
                    with: .color(MeadowSkylightScene.RGB(hex: 0x6E8985).color(opacity: 0.56))
                )
            }

            var mieNose = Path()
            mieNose.move(to: CGPoint(x: sheepX - unit * 0.026, y: sy + unit * 0.046))
            mieNose.addQuadCurve(to: CGPoint(x: sheepX + unit * 0.026, y: sy + unit * 0.046), control: CGPoint(x: sheepX, y: sy + unit * 0.068))
            ctx.stroke(
                mieNose,
                with: .color(MeadowSkylightScene.RGB(hex: 0x5C7771).color(opacity: 0.62)),
                style: StrokeStyle(lineWidth: max(0.8, unit * 0.024), lineCap: .round)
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
            let haloR = max(3.2, rect.width * 0.011)
            let coreR = max(1.2, rect.width * 0.0030)
            ctx.fill(
                Path(ellipseIn: CGRect(x: pt.x - haloR, y: pt.y - haloR, width: haloR * 2, height: haloR * 2)),
                with: .radialGradient(
                    Gradient(colors: [atm.celestialHalo.color(opacity: alpha * 0.42), atm.celestialHalo.color(opacity: 0.0)]),
                    center: pt,
                    startRadius: 0,
                    endRadius: haloR
                )
            )
            ctx.fill(Path(ellipseIn: CGRect(x: pt.x - coreR, y: pt.y - coreR, width: coreR * 2, height: coreR * 2)), with: .color(atm.celestialCore.color(opacity: alpha * 0.94)))
        }
    }

    private func drawWashiPaperTextureSwiftUI(
        in ctx: inout GraphicsContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        style: TidestonePaletteStyle
    ) {
        let lut = IntertidalTopographyLUT.shared
        var fiberPath = Path()
        for f in lut.washiFibers {
            let x = f.u * rect.width
            let y = f.v * rect.height
            fiberPath.move(to: CGPoint(x: x, y: y))
            fiberPath.addLine(to: CGPoint(x: x + f.dx * rect.width, y: y + f.dy * rect.height))
        }
        ctx.stroke(
            fiberPath,
            with: .color(atm.celestialCore.color(opacity: style == .dayPaper ? 0.07 : 0.042)),
            style: StrokeStyle(lineWidth: max(0.60, rect.width * 0.0009), lineCap: .round)
        )

        var barenPath = Path()
        for b in lut.barenMarks {
            let cx = b.cu * rect.width
            let cy = b.cv * rect.height
            let r = b.radius * min(rect.width, rect.height)
            barenPath.addArc(center: CGPoint(x: cx, y: cy), radius: r, startAngle: .radians(Double(b.startRad)), endAngle: .radians(Double(b.endRad)), clockwise: false)
        }
        ctx.stroke(
            barenPath,
            with: .color(atm.cloudRim.color(opacity: style == .dayPaper ? 0.048 : 0.028)),
            style: StrokeStyle(lineWidth: max(0.65, rect.width * 0.0011), lineCap: .round)
        )
    }

    private func drawPrairieGrassLayerSwiftUI(
        in ctx: inout GraphicsContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        foreground: Bool
    ) {
        let bladeRGB = foreground
            ? MeadowSkylightScene.RGB.lerp(atm.foreGrass, atm.midHillRim, t: 0.26)
            : MeadowSkylightScene.RGB.lerp(atm.foreMeadow, atm.midHillRim, t: 0.34)
        let plumeRGB = MeadowSkylightScene.RGB.lerp(atm.midHillRim, atm.celestialCore, t: 0.54)
        let baseHalfW = max(0.85, rect.width * (foreground ? 0.0022 : 0.0016))

        var blades = Path()
        var plumes = Path()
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
                MeadowVectorPaths.appendFeatheryPanicle(
                    to: &plumes,
                    tipX: tipX,
                    tipY: tipY,
                    ctrlX: ctrlX,
                    ctrlY: ctrlY,
                    plumeLen: max(4.0, h * 0.24)
                )
            }
        }

        ctx.fill(blades, with: .color(bladeRGB.color(opacity: foreground ? 0.86 : 0.58)))
        if foreground {
            ctx.stroke(
                blades,
                with: .color(atm.midHillRim.color(opacity: 0.24)),
                lineWidth: max(0.55, rect.width * 0.0008)
            )
        }
        ctx.stroke(
            plumes,
            with: .color(plumeRGB.color(opacity: foreground ? 0.76 : 0.48)),
            style: StrokeStyle(lineWidth: max(0.85, rect.width * 0.0015), lineCap: .round)
        )
    }

    private func drawForeFramingReedsSwiftUI(
        in ctx: inout GraphicsContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere
    ) {
        let deepCol = MeadowSkylightScene.RGB.lerp(atm.foreGrass, MeadowSkylightScene.RGB(hex: 0x071916), t: 0.42).color(opacity: 0.52)
        let baseHalfW = max(1.6, rect.width * 0.0042)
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
        ctx.fill(path, with: .color(deepCol))
    }

    private func drawDriftSeedsSwiftUI(in ctx: inout GraphicsContext, rect: CGRect, atm: MeadowSkylightScene.Atmosphere) {
        var tails = Path()
        let speedBoost: Double = (wash == .breezePink) ? 1.85 : 1.0
        for seed in MeadowSkylightScene.deterministicDriftSeeds {
            let travel = isPlaying ? (phaseTime * seed.speed * speedBoost) : 0.0
            let u = (seed.u + travel).truncatingRemainder(dividingBy: 1.08) - 0.04
            let v = seed.v + (isPlaying ? sin(phaseTime * 0.85 + seed.phase) * 0.022 : 0.0)
            let pt = CGPoint(x: CGFloat(u) * rect.width, y: CGFloat(v) * rect.height)
            let r = max(1.0, seed.size * (rect.width / 440.0))
            ctx.fill(Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)), with: .color(atm.celestialCore.color(opacity: wash == .breezePink ? 0.68 : 0.48)))
            tails.move(to: CGPoint(x: pt.x - r * (wash == .breezePink ? 3.2 : 2.1), y: pt.y + r * 0.9))
            tails.addLine(to: pt)
        }
        ctx.stroke(tails, with: .color(atm.celestialCore.color(opacity: wash == .breezePink ? 0.44 : 0.28)), style: StrokeStyle(lineWidth: max(0.65, rect.width * 0.0013), lineCap: .round))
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
                let flash = isPlaying ? (0.08 + pow(max(0.0, sin(phaseTime * 0.62)), 5.0) * 0.24) : 0.10
                ctx.fill(
                    Path(CGRect(x: 0, y: 0, width: rect.width, height: rect.height * 0.48)),
                    with: .color(atm.celestialHalo.color(opacity: flash))
                )
            }
            var backRain = Path()
            var foreRain = Path()
            let count = compactDetail ? 18 : 44
            let slant: CGFloat = isStorm ? -0.34 : -0.20
            for i in 0..<count {
                let isFore = (i % 3 == 0)
                let seed = Double(i) * 1.6180339
                let ux = (seed * 0.73).truncatingRemainder(dividingBy: 0.94) + 0.03
                let speed = isPlaying ? (phaseTime * (0.34 + Double(i % 5) * 0.06)) : 0.0
                let vy = (seed * 1.9 + speed).truncatingRemainder(dividingBy: 0.88)
                let x = CGFloat(ux) * rect.width
                let y = CGFloat(vy) * rect.height
                let l = rect.height * (isFore ? 0.062 : 0.042)
                if isFore {
                    foreRain.move(to: CGPoint(x: x, y: y))
                    foreRain.addLine(to: CGPoint(x: x + l * slant, y: y + l))
                } else {
                    backRain.move(to: CGPoint(x: x, y: y))
                    backRain.addLine(to: CGPoint(x: x + l * slant, y: y + l))
                }
            }
            ctx.stroke(
                backRain,
                with: .color(atm.celestialCore.color(opacity: isDay ? 0.34 : 0.26)),
                style: StrokeStyle(lineWidth: max(0.8, rect.width * 0.0011), lineCap: .round)
            )
            ctx.stroke(
                foreRain,
                with: .color(atm.celestialCore.color(opacity: isDay ? 0.56 : 0.46)),
                style: StrokeStyle(lineWidth: max(1.0, rect.width * 0.0016), lineCap: .round)
            )

            if !compactDetail {
                for rip in MeadowSkylightScene.deterministicRainRipples {
                    let cyc = isPlaying ? ((phaseTime * 0.45 + rip.phase).truncatingRemainder(dividingBy: 1.0)) : ((rip.phase * 0.27).truncatingRemainder(dividingBy: 0.75) + 0.2)
                    let rx = rect.width * 0.018 * rip.scale * CGFloat(0.45 + cyc * 0.85)
                    let ry = rx * 0.34
                    let cx = CGFloat(rip.u) * rect.width
                    let cy = CGFloat(rip.v) * rect.height
                    let alpha = (1.0 - cyc * 0.82) * (isDay ? 0.48 : 0.36)
                    ctx.stroke(
                        Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2)),
                        with: .color(atm.celestialCore.color(opacity: alpha)),
                        lineWidth: max(0.75, rect.width * 0.0012)
                    )
                }
            }

        case .breezePink:
            let bandCount = compactDetail ? 3 : 5
            for band in 0..<bandCount {
                var wind = Path()
                let baseY = rect.height * CGFloat(0.20 + Double(band) * 0.13)
                let shift = isPlaying ? (phaseTime * (0.14 + Double(band) * 0.02) + Double(band) * 0.27).truncatingRemainder(dividingBy: 1.0) : (Double(band) * 0.19)
                let startU = shift * 0.42 + 0.03
                for s in 0...24 {
                    let frac = Double(s) / 24.0
                    let u = startU + frac * 0.48
                    let x = CGFloat(u) * rect.width
                    let curl = sin(u * 8.5 + phaseTime * 1.4 + Double(band)) * 0.016
                    let y = baseY + CGFloat(curl) * rect.height
                    if s == 0 { wind.move(to: CGPoint(x: x, y: y)) } else { wind.addLine(to: CGPoint(x: x, y: y)) }
                }
                ctx.stroke(
                    wind,
                    with: .color(atm.celestialCore.color(opacity: isDay ? 0.48 : 0.34)),
                    style: StrokeStyle(lineWidth: max(1.0, rect.width * (band % 2 == 0 ? 0.0018 : 0.0013)), lineCap: .round)
                )
            }

        case .mistWhite:
            let planes: [(v: Double, thick: Double, alphaDay: Double, alphaNight: Double, ph: Double)] = compactDetail
                ? [(0.54, 0.075, 0.44, 0.30, 0.4), (0.76, 0.085, 0.38, 0.26, 2.1)]
                : [
                    (0.45, 0.065, 0.38, 0.24, 0.2),
                    (0.56, 0.085, 0.50, 0.34, 1.5),
                    (0.69, 0.080, 0.44, 0.30, 2.8),
                    (0.83, 0.075, 0.34, 0.22, 4.1)
                ]
            for pl in planes {
                let ph = pl.ph + (isPlaying ? phaseTime * 0.32 : 0.0)
                let fog = MeadowVectorPaths.fogRibbonPath(in: rect, baseV: pl.v, thicknessNorm: pl.thick, phase: ph)
                let alpha = isDay ? pl.alphaDay : pl.alphaNight
                ctx.fill(
                    fog,
                    with: .linearGradient(
                        Gradient(colors: [
                            atm.celestialCore.color(opacity: alpha),
                            atm.valleyMist.color(opacity: alpha * 0.35)
                        ]),
                        startPoint: CGPoint(x: rect.midX, y: CGFloat(pl.v - pl.thick) * rect.height),
                        endPoint: CGPoint(x: rect.midX, y: CGFloat(pl.v + pl.thick) * rect.height)
                    )
                )
            }

        case .streamWater, .kilnOvertone:
            var motes = Path()
            let count = compactDetail ? 6 : 14
            for i in 0..<count {
                let seed = Double(i) * 2.39996
                let driftX = isPlaying ? sin(phaseTime * 0.42 + seed) * 0.028 : 0.0
                let ux = abs((seed * 0.61 + driftX).truncatingRemainder(dividingBy: 0.88)) + 0.06
                let vy = 0.42 + abs((seed * 0.37).truncatingRemainder(dividingBy: 0.36))
                let r = max(1.1, rect.width * 0.0028)
                motes.addEllipse(in: CGRect(x: CGFloat(ux) * rect.width - r, y: CGFloat(vy) * rect.height - r, width: r * 2, height: r * 2))
            }
            ctx.fill(motes, with: .color(atm.celestialCore.color(opacity: isDay ? 0.34 : 0.26)))
        }
    }
}

/// Minimalist Mint-Celadon Skylight Medallion Seal (zero red square chop).
public struct TidestoneArtistChopView: View {
    public var size: CGFloat = 19
    public var isNight: Bool = false

    public init(size: CGFloat = 19, isNight: Bool = false) {
        self.size = size
        self.isNight = isNight
    }

    public var body: some View {
        let pal = TidestonePrintColors(isNight: isNight)
        let accent = pal.color(pal.chopRustHex)

        Canvas { ctx, canvasSize in
            let s = min(canvasSize.width, canvasSize.height)
            let r = s * 0.44
            let circle = CGRect(x: (s - r * 2) * 0.5, y: (s - r * 2) * 0.5, width: r * 2, height: r * 2)
            ctx.fill(Path(ellipseIn: circle), with: .color(accent.opacity(isNight ? 0.16 : 0.12)))
            ctx.stroke(Path(ellipseIn: circle), with: .color(accent.opacity(0.72)), lineWidth: max(1.0, s * 0.062))

            let sunR = s * 0.115
            ctx.fill(Path(ellipseIn: CGRect(x: s * 0.5 - sunR, y: s * 0.35 - sunR, width: sunR * 2, height: sunR * 2)), with: .color(accent))

            var hill = Path()
            hill.move(to: CGPoint(x: s * 0.22, y: s * 0.66))
            hill.addQuadCurve(to: CGPoint(x: s * 0.78, y: s * 0.66), control: CGPoint(x: s * 0.50, y: s * 0.48))
            ctx.stroke(hill, with: .color(accent), style: StrokeStyle(lineWidth: max(1.1, s * 0.072), lineCap: .round))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Abstract Mosshi 2.5D Mint-Celadon Brand Crest (1:1 unified with the App Icon).
public struct TidestoneBrandCrestView: View {
    public let isNight: Bool
    public var size: CGFloat = 28

    public init(isNight: Bool, size: CGFloat = 28) {
        self.isNight = isNight
        self.size = size
    }

    public var body: some View {
        let tileTL = MeadowSkylightScene.RGB(hex: isNight ? 0x132527 : 0xF5FCF9).color()
        let tileBR = MeadowSkylightScene.RGB(hex: isNight ? 0x060D10 : 0xB6DDD1).color()
        let ringTop = MeadowSkylightScene.RGB(hex: isNight ? 0x060C0F : 0xB8DDD2).color()
        let ringBot = MeadowSkylightScene.RGB(hex: isNight ? 0x1B3436 : 0xFAFDFB).color()
        let skyTop = MeadowSkylightScene.RGB(hex: isNight ? 0x0E1E23 : 0xCEEFE6).color()
        let skyBot = MeadowSkylightScene.RGB(hex: isNight ? 0x1C3C3E : 0xF9F4E6).color()
        let sunTop = MeadowSkylightScene.RGB(hex: 0xFFF9E4).color()
        let sunBot = MeadowSkylightScene.RGB(hex: 0xEAA45E).color()
        let pearlCol = MeadowSkylightScene.RGB(hex: isNight ? 0xA8EADA : 0xFAFDFB).color()
        let backHill = MeadowSkylightScene.RGB(hex: isNight ? 0x265452 : 0x6BAE9F).color()
        let foreHill = MeadowSkylightScene.RGB(hex: isNight ? 0x184340 : 0x297264).color()
        let rimCol = MeadowSkylightScene.RGB(hex: isNight ? 0x8ADFCC : 0xF4FCF8).color()
        let mieCol = MeadowSkylightScene.RGB(hex: isNight ? 0xEEF6F3 : 0xFFFFFF).color()
        let mouCol = MeadowSkylightScene.RGB(hex: isNight ? 0x567B9E : 0x456384).color()
        let border = MeadowSkylightScene.RGB(hex: isNight ? 0x274748 : 0xC6E2D8).color()

        Canvas { ctx, canvasSize in
            let s = min(canvasSize.width, canvasSize.height)
            let rect = CGRect(x: 0.5, y: 0.5, width: s - 1.0, height: s - 1.0)
            let tile = RoundedRectangle(cornerRadius: s * 0.235, style: .continuous).path(in: rect)
            ctx.clip(to: tile)

            ctx.fill(
                Path(rect),
                with: .linearGradient(
                    Gradient(colors: [tileTL, tileBR]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: s, y: s)
                )
            )

            let outerR = s * 0.40
            let innerR = s * 0.355
            let center = CGPoint(x: s * 0.5, y: s * 0.5)
            ctx.fill(
                Path(ellipseIn: CGRect(x: center.x - outerR, y: center.y - outerR, width: outerR * 2, height: outerR * 2)),
                with: .linearGradient(
                    Gradient(colors: [ringBot, ringTop]),
                    startPoint: CGPoint(x: s * 0.15, y: s * 0.15),
                    endPoint: CGPoint(x: s * 0.85, y: s * 0.85)
                )
            )

            let aperture = Path(ellipseIn: CGRect(x: center.x - innerR, y: center.y - innerR, width: innerR * 2, height: innerR * 2))
            var innerCtx = ctx
            innerCtx.clip(to: aperture)

            innerCtx.fill(
                aperture,
                with: .linearGradient(
                    Gradient(colors: [skyTop, skyBot]),
                    startPoint: CGPoint(x: s * 0.5, y: center.y - innerR),
                    endPoint: CGPoint(x: s * 0.5, y: center.y + innerR * 0.6)
                )
            )

            let sunC = CGPoint(x: s * 0.488, y: s * 0.338)
            let sunR = s * 0.080
            let haloR = sunR * 1.72
            innerCtx.stroke(
                Path(ellipseIn: CGRect(x: sunC.x - haloR, y: sunC.y - haloR, width: haloR * 2, height: haloR * 2)),
                with: .color(rimCol.opacity(0.32)),
                lineWidth: max(0.6, s * 0.020)
            )
            if isNight {
                var moon = Path()
                moon.addEllipse(in: CGRect(x: sunC.x - sunR, y: sunC.y - sunR, width: sunR * 2, height: sunR * 2))
                moon.addEllipse(in: CGRect(x: sunC.x - sunR * 0.40, y: sunC.y - sunR * 1.14, width: sunR * 1.76, height: sunR * 1.76))
                innerCtx.fill(
                    moon,
                    with: .linearGradient(
                        Gradient(colors: [sunTop, sunBot]),
                        startPoint: CGPoint(x: sunC.x - sunR, y: sunC.y - sunR),
                        endPoint: CGPoint(x: sunC.x + sunR, y: sunC.y + sunR)
                    ),
                    style: FillStyle(eoFill: true)
                )
            } else {
                innerCtx.fill(
                    Path(ellipseIn: CGRect(x: sunC.x - sunR, y: sunC.y - sunR, width: sunR * 2, height: sunR * 2)),
                    with: .linearGradient(
                        Gradient(colors: [sunTop, sunBot]),
                        startPoint: CGPoint(x: sunC.x - sunR, y: sunC.y - sunR),
                        endPoint: CGPoint(x: sunC.x + sunR, y: sunC.y + sunR)
                    )
                )
            }
            let pr = max(1.0, s * 0.026)
            for (px, py) in [(s * 0.30, s * 0.415), (s * 0.68, s * 0.402)] {
                innerCtx.fill(Path(ellipseIn: CGRect(x: px - pr, y: py - pr, width: pr * 2, height: pr * 2)), with: .color(pearlCol.opacity(0.92)))
            }

            var back = Path()
            back.move(to: CGPoint(x: 0, y: s * 0.56))
            back.addQuadCurve(to: CGPoint(x: s, y: s * 0.54), control: CGPoint(x: s * 0.46, y: s * 0.46))
            back.addLine(to: CGPoint(x: s, y: s))
            back.addLine(to: CGPoint(x: 0, y: s))
            back.closeSubpath()
            innerCtx.fill(back, with: .color(backHill))

            var mouHorns = Path()
            mouHorns.move(to: CGPoint(x: s * 0.535, y: s * 0.555))
            mouHorns.addQuadCurve(to: CGPoint(x: s * 0.505, y: s * 0.515), control: CGPoint(x: s * 0.512, y: s * 0.545))
            mouHorns.move(to: CGPoint(x: s * 0.610, y: s * 0.555))
            mouHorns.addQuadCurve(to: CGPoint(x: s * 0.642, y: s * 0.515), control: CGPoint(x: s * 0.634, y: s * 0.545))
            innerCtx.stroke(mouHorns, with: .color(pearlCol.opacity(0.92)), style: StrokeStyle(lineWidth: max(0.7, s * 0.026), lineCap: .round))

            var mieHorns = Path()
            mieHorns.move(to: CGPoint(x: s * 0.415, y: s * 0.580))
            mieHorns.addQuadCurve(to: CGPoint(x: s * 0.378, y: s * 0.585), control: CGPoint(x: s * 0.388, y: s * 0.548))
            mieHorns.move(to: CGPoint(x: s * 0.472, y: s * 0.580))
            mieHorns.addQuadCurve(to: CGPoint(x: s * 0.506, y: s * 0.585), control: CGPoint(x: s * 0.498, y: s * 0.548))
            innerCtx.stroke(mieHorns, with: .color(sunBot.opacity(0.95)), style: StrokeStyle(lineWidth: max(0.7, s * 0.026), lineCap: .round))

            innerCtx.fill(Path(ellipseIn: CGRect(x: s * 0.505, y: s * 0.542, width: s * 0.142, height: s * 0.112)), with: .color(mouCol))
            innerCtx.fill(Path(ellipseIn: CGRect(x: s * 0.386, y: s * 0.566, width: s * 0.118, height: s * 0.098)), with: .color(mieCol))

            var fore = Path()
            fore.move(to: CGPoint(x: 0, y: s * 0.70))
            fore.addQuadCurve(to: CGPoint(x: s, y: s * 0.62), control: CGPoint(x: s * 0.52, y: s * 0.60))
            fore.addLine(to: CGPoint(x: s, y: s))
            fore.addLine(to: CGPoint(x: 0, y: s))
            fore.closeSubpath()
            innerCtx.fill(fore, with: .color(foreHill))

            var reeds = Path()
            reeds.move(to: CGPoint(x: s * 0.34, y: s * 0.84))
            reeds.addQuadCurve(to: CGPoint(x: s * 0.43, y: s * 0.63), control: CGPoint(x: s * 0.37, y: s * 0.72))
            reeds.move(to: CGPoint(x: s * 0.58, y: s * 0.85))
            reeds.addQuadCurve(to: CGPoint(x: s * 0.68, y: s * 0.62), control: CGPoint(x: s * 0.62, y: s * 0.72))
            innerCtx.stroke(reeds, with: .color(rimCol.opacity(0.55)), style: StrokeStyle(lineWidth: max(0.6, s * 0.022), lineCap: .round))

            var foreRim = Path()
            foreRim.move(to: CGPoint(x: 0, y: s * 0.70))
            foreRim.addQuadCurve(to: CGPoint(x: s, y: s * 0.62), control: CGPoint(x: s * 0.52, y: s * 0.60))
            innerCtx.stroke(foreRim, with: .color(rimCol.opacity(0.75)), lineWidth: max(0.7, s * 0.028))

            ctx.stroke(aperture, with: .color(rimCol.opacity(0.55)), lineWidth: max(0.7, s * 0.025))
            ctx.stroke(tile, with: .color(border), lineWidth: 1.0)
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
