import CoreGraphics
import Foundation
import SwiftUI

// MARK: - Continuous Meadow Skylight & Analytical Topography Math (Zero Pixel Grid)

/// Continuous normalized skylight & hillside geometry engine shared across SwiftUI Canvas, Widgets, Lock Screen, and 1200x1540 Meadow Keepsake PNG.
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

    /// Six local weather palettes, each following the same daylight cycle.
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
            // 鲸歌 · 鲸鸣雾海: Enveloping milk-porcelain fog sky & hushed soft-contrast celadon ridges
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

    /// Travelling prairie gust wave (`0.08...1.0`) on the windward ridge.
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
            let onRidge = (u > 0.585 && u < 0.825)
            let depthV = isFore
                ? (onRidge ? (0.048 + Double(seed & 0xFF) / 255.0 * 0.058) : (0.014 + Double(seed & 0xFF) / 255.0 * 0.085))
                : (-0.010 + Double(seed & 0xFF) / 255.0 * 0.018)
            let baseH = onRidge && isFore ? 0.068 : 0.082
            let hNorm = baseH + Double((seed >> 8) & 0xFF) / 255.0 * (onRidge ? 0.036 : 0.056)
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

// MARK: - Fieldscore · Wind Harp Valley

/// The bookmark, album cover and widget share the same plate. Paths are in
/// points, including when drawing at an offset inside a larger printed page.
public enum TidestoneCoreGraphicsRenderer {
    public static func drawPlate(
        in cg: CGContext, rect: CGRect, ebbProgress: Double, isNight: Bool,
        phaseTime: Double = 0, wash: TidestoneWashDescriptor = .kilnOvertone,
        isPlaying: Bool = false, compactDetail: Bool = false, audioEnergy: Double = 0,
        fullBleedSquare: Bool = false, paletteStyle: TidestonePaletteStyle? = nil
    ) {
        guard rect.width > 0, rect.height > 0 else { return }
        let style = paletteStyle ?? (isNight ? .nightBasalt : .dayPaper)
        let progress = ebbProgress.isFinite ? max(0, min(1, ebbProgress)) : 0
        let time = isPlaying && phaseTime.isFinite ? phaseTime : 0
        let energy = isPlaying && audioEnergy.isFinite ? max(0, min(1, audioEnergy)) : 0
        cg.saveGState()
        defer { cg.restoreGState() }
        cg.translateBy(x: rect.minX, y: rect.minY)
        let bounds = CGRect(origin: .zero, size: rect.size)
        if fullBleedSquare {
            cg.clip(to: bounds)
        } else {
            let r = compactDetail ? 12 : min(24, min(rect.width, rect.height) * 0.04)
            cg.addPath(CGPath(roundedRect: bounds, cornerWidth: r, cornerHeight: r, transform: nil))
            cg.clip()
        }
        let air = MeadowSkylightScene.atmosphere(forProgress: progress, style: style, wash: wash)
        let sheet = Valley(context: cg, w: bounds.width, h: bounds.height, air: air, style: style,
                           wash: wash, compact: compactDetail, progress: progress, time: time, energy: energy)
        sheet.paint()
    }

    public static func setFill(_ cg: CGContext, hex: UInt32, alpha: Double = 1) {
        let c = MeadowSkylightScene.RGB(hex: hex)
        cg.setFillColor(red: c.r, green: c.g, blue: c.b, alpha: alpha)
    }

    public static func setStroke(_ cg: CGContext, hex: UInt32, alpha: Double = 1) {
        let c = MeadowSkylightScene.RGB(hex: hex)
        cg.setStrokeColor(red: c.r, green: c.g, blue: c.b, alpha: alpha)
    }
}

private struct Valley {
    typealias Ink = MeadowSkylightScene.RGB
    let context: CGContext
    let w: CGFloat
    let h: CGFloat
    let air: MeadowSkylightScene.Atmosphere
    let style: TidestonePaletteStyle
    let wash: TidestoneWashDescriptor
    let compact: Bool
    let progress: Double
    let time: Double
    let energy: Double

    private var s: CGFloat { min(w, h) }
    private var amber: Bool { style == .oledAmber }
    private var night: Bool { style != .dayPaper }
    private var gold: Ink { Ink(hex: amber ? 0xDFAD63 : 0xF3CB83) }
    private var light: Ink { Ink(hex: amber ? 0xE5B972 : 0xFFF2C6) }
    private var deep: Ink { Ink(hex: amber ? 0x080502 : (night ? 0x051114 : 0x0D3031)) }
    private var sun: CGPoint {
        let orbit = MeadowSkylightScene.celestialCenter(forProgress: progress)
        return point(0.168 + 0.323 * orbit.x, orbit.y * 0.54 + 0.148)
    }

    private func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * w, y: y * h) }

    private func shade(_ ink: Ink, _ opacity: Double = 1) -> CGColor {
        CGColor(red: ink.r, green: ink.g, blue: ink.b, alpha: opacity)
    }

    private func gradient(_ a: Ink, _ b: Ink, from: CGPoint, to: CGPoint, alpha: Double = 1, end: Double = 1) {
        let colors = [shade(a, alpha), shade(b, end)] as CFArray
        guard let ramp = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: nil) else { return }
        context.drawLinearGradient(ramp, start: from, end: to,
                                   options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    private func fill(_ path: CGPath, _ a: Ink, _ b: Ink, _ from: CGPoint, _ to: CGPoint) {
        context.saveGState()
        context.addPath(path)
        context.clip()
        gradient(a, b, from: from, to: to)
        context.restoreGState()
    }

    private func halo(_ p: CGPoint, radius: CGFloat, ink: Ink, alpha: Double, aspect: CGFloat = 1) {
        let colors = [shade(ink, alpha), shade(ink, alpha * 0.27), shade(ink, 0)] as CFArray
        guard let ramp = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors,
                                    locations: [0, 0.46, 1]) else { return }
        context.saveGState()
        context.translateBy(x: p.x, y: p.y)
        context.scaleBy(x: 1, y: aspect)
        context.drawRadialGradient(ramp, startCenter: .zero, startRadius: 0, endCenter: .zero,
                                   endRadius: radius, options: [])
        context.restoreGState()
    }

    private func line(_ path: CGPath, _ ink: Ink, _ width: CGFloat, _ alpha: Double = 1) {
        context.setLineWidth(width)
        context.setStrokeColor(shade(ink, alpha))
        context.addPath(path)
        context.strokePath()
    }

    private func dot(_ p: CGPoint, _ r: CGFloat, _ ink: Ink, _ alpha: Double = 1) {
        context.setFillColor(shade(ink, alpha))
        context.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
    }

    func paint() {
        context.setLineCap(.round)
        context.setLineJoin(.round)
        sky()
        ridges()
        water()
        headland()
        let scale = min(h * (compact ? 0.63 : 0.60), w * (compact ? 0.55 : 0.51))
        let foot = point(0.63, 0.828)
        let distant = CGPoint(x: foot.x + 0.40 * scale, y: foot.y - 0.042 * scale)
        harp(at: distant, height: scale * 0.62, rear: true)
        harp(at: foot, height: scale, rear: false)
        grasses()
        if !compact {
            let fireflies = MeadowSkylightScene.fireflyIntensity(forProgress: progress, style: style)
            if fireflies > 0 {
                for light in MeadowSkylightScene.deterministicFireflies {
                    let u = light.u + sin(light.phase + time * 0.23) * 0.018
                    let rise = sin(time * light.speed + light.phase)
                    let p = point(u, 0.90 - light.liftV + rise * 0.016)
                    let strength = fireflies * (0.75 + 0.25 * rise)
                    halo(p, radius: 0.027 * s, ink: gold, alpha: 0.41 * strength)
                    dot(p, 0.0029 * s, self.light, strength)
                }
            }
        }
        if amber {
            // Reserve a genuinely unlit margin, even above the brightest halo.
            context.saveGState()
            context.clip(to: CGRect(x: 0, y: 0, width: w, height: h * 0.18))
            gradient(deepBlack, deepBlack, from: point(0, 0.065), to: point(0, 0.18), end: 0)
            context.restoreGState()
        }
    }

    private var deepBlack: Ink { Ink(hex: 0) }

    private func sky() {
        let dusk = max(0, progress * 2 - 1)
        let high = night ? air.skyZenith : Ink.lerp(air.skyZenith, Ink(hex: 0x7FABA9), t: 0.32)
        let low = night ? air.valleyMist : Ink.lerp(air.skyHorizon, Ink(hex: 0xF3C38C), t: 0.27 + 0.26 * dusk)
        gradient(high, low, from: .zero, to: point(0, 0.54))
        halo(sun, radius: s * 0.56, ink: night ? air.celestialHalo : light, alpha: night ? 0.20 : 0.63)
        if night || dusk > 0.5 {
            for star in MeadowSkylightScene.deterministicStars where star.v > 0.06 {
                let a = (night ? 0.66 : 0.35 * dusk) * (0.8 + 0.2 * sin(star.phase + time))
                dot(point(star.u, star.v), max(0.52, s * 0.0012 * star.size), light, a)
            }
        }
        let radius = s * (night ? 0.068 : 0.085)
        halo(sun, radius: radius * 2.6, ink: gold, alpha: night ? 0.23 : 0.37)
        let disc = CGPath(ellipseIn: CGRect(x: sun.x - radius, y: sun.y - radius, width: radius * 2, height: radius * 2), transform: nil)
        let edge = Ink(hex: amber ? 0x9D632B : (night ? 0xE2AC65 : 0xE58E51))
        fill(disc, night ? light : Ink(hex: 0xFFF6CB), edge,
             CGPoint(x: sun.x, y: sun.y - radius), CGPoint(x: sun.x, y: sun.y + radius))
        line(disc, light, max(0.35, s * 0.0014), 0.88)
        let fog = wash == .mistWhite
        let storm = wash == .distantThunder || wash == .rainBrown
        for i in 0..<(compact ? 3 : 7) {
            let f = Double(i)
            let u = 0.33 + 0.40 * sin(3.3 * f + time * 0.033)
            let v = 0.092 + 0.042 * f + 0.051 * cos(1.65 * f)
            let width = w * (0.19 + 0.21 * abs(cos(f)))
            let path = CGMutablePath()
            path.move(to: point(u, v))
            path.addCurve(to: CGPoint(x: u * w + width, y: h * v - 0.026 * s),
                          control1: point(u + 0.07, v + 0.005), control2: point(u + 0.15, v - 0.019))
            path.addQuadCurve(to: point(u, v), control: point(u + 0.14, v - (storm ? 0.068 : 0.020)))
            context.setFillColor(shade(storm ? air.farMountain : air.cloudRim, storm ? 0.13 : 0.24))
            context.addPath(path)
            context.fillPath()
        }
        if fog || storm {
            halo(point(0.71, 0.37), radius: w * 0.76, ink: fog ? air.cloudBody : air.midHill,
                 alpha: fog ? 0.54 : 0.35, aspect: 0.29)
        }
        if !storm && !compact {
            for i in 0..<3 {
                let x = sun.x - s * (0.139 + 0.047 * Double(i)) + s * 0.012 * sin(time * 0.34)
                let y = sun.y - s * (i == 0 ? 0.069 : i == 1 ? 0.049 : 0.086)
                let wing = s * (0.014 - Double(i) * 0.002)
                let span = CGMutablePath()
                span.move(to: CGPoint(x: x - wing, y: y - 0.34 * wing))
                span.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: x - 0.4 * wing, y: y - 0.52 * wing))
                span.addQuadCurve(to: CGPoint(x: x + wing, y: y - 0.56 * wing), control: CGPoint(x: x + 0.27 * wing, y: y - 0.52 * wing))
                line(span, night ? gold : deep, max(0.4, s * 0.0014), 0.60)
            }
        }
    }

    private func ridges() {
        let fog = wash == .mistWhite
        for i in 0..<5 {
            let f = Double(i)
            let path = CGMutablePath()
            let steps = compact ? 48 : 160
            let base = 0.397 + 0.055 * f
            for j in 0...steps {
                let u = Double(j) / Double(steps)
                let ridge = 0.073 * sin(u * 5.1 + f * 1.27) + 0.025 * sin(u * 13.5 + f)
                let fold = 0.008 * sin(u * 25 + 3.3 * f) + 0.003 * cos(50 * u - f * 4.3)
                let v = base - (ridge + fold) * (1 - 0.155 * f)
                let p = point(u, v)
                if j == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            let ridgeInk = Ink.lerp(air.farMountain, deep, t: 0.22 * f)
            let top = Ink.lerp(ridgeInk, air.valleyMist, t: (fog ? 0.55 : 0.28) * (1 - 0.2 * f))
            let bottom = Ink.lerp(top, air.valleyMist, t: fog ? 0.85 : 0.53)
            line(path, air.cloudRim, max(0.45, 0.0017 * s), 0.50)
            path.addLine(to: point(1, 1))
            path.addLine(to: point(0, 1))
            path.closeSubpath()
            fill(path, top, bottom, point(0, base - 0.06), point(0, base + 0.058))
            if i < 4 {
                halo(point(i.isMultiple(of: 2) ? 0.18 : 0.79, base + 0.04), radius: 0.59 * w,
                     ink: air.valleyMist, alpha: fog ? 0.73 : 0.34, aspect: h * 0.075 / w)
            }
        }
    }

    private func water() {
        let horizon = 0.655
        context.saveGState()
        defer { context.restoreGState() }
        context.clip(to: CGRect(x: 0, y: horizon * h, width: w, height: h * (1 - horizon)))
        gradient(Ink.lerp(air.distantBay, air.valleyMist, t: 0.48), deep,
                 from: point(0, horizon), to: point(0, 1))
        let ripples = wash == .kilnOvertone
        halo(CGPoint(x: sun.x, y: horizon * h), radius: s * 0.29, ink: gold, alpha: 0.38, aspect: 0.65)
        for i in 0..<(compact ? 18 : 56) {
            let f = Double(i)
            let depth = f / (compact ? 18 : 56)
            let y = (horizon + depth * 0.32) * h
            let x = sun.x + s * (0.038 + 0.021 * depth) * sin(f * 13.3 + time * 0.71)
            let spread = s * (0.003 + 0.018 * (1 + cos(f * 1.65 + time * 0.93)))
            let p = CGMutablePath()
            p.move(to: CGPoint(x: x - spread, y: y))
            p.addLine(to: CGPoint(x: x + spread, y: y))
            line(p, light, max(0.4, s * (0.001 + depth * 0.0014)), 0.76 - depth * 0.6)
            if i.isMultiple(of: 3) {
                let u = 0.5 + 0.51 * cos(3.65 * f)
                let ripple = CGMutablePath()
                ripple.move(to: CGPoint(x: w * (u - 0.12), y: y))
                ripple.addQuadCurve(to: CGPoint(x: w * (u + 0.13), y: y),
                                    control: CGPoint(x: w * u, y: y + s * (ripples ? 0.014 : 0.002)))
                line(ripple, air.cloudRim, max(0.38, s * 0.0015), 0.25)
            }
        }
    }

    private func headland() {
        let bank = CGMutablePath()
        bank.move(to: point(1, 0.66))
        bank.addCurve(to: point(0.44, 0.86), control1: point(0.91, 0.77), control2: point(0.59, 0.71))
        bank.addCurve(to: point(0, 0.93), control1: point(0.28, 0.97), control2: point(0.25, 0.82))
        line(bank, air.midHillRim, s * 0.006, 0.64)
        bank.addLine(to: point(0, 1))
        bank.addLine(to: point(1, 1))
        bank.closeSubpath()
        fill(bank, Ink.lerp(air.foreMeadow, deep, t: 0.53), deep, point(0.69, 0.76), point(0.73, 1.01))
        if wash == .streamWater {
            let stream = CGMutablePath()
            stream.move(to: point(0.41, 0.876))
            stream.addCurve(to: point(0.47, 0.928), control1: point(0.38, 0.90), control2: point(0.48, 0.896))
            stream.addCurve(to: point(0.27, 1.01), control1: point(0.44, 0.961), control2: point(0.32, 0.951))
            stream.addLine(to: point(0.42, 1.01))
            stream.addCurve(to: point(0.514, 0.93), control1: point(0.40, 0.983), control2: point(0.51, 0.964))
            stream.addCurve(to: point(0.426, 0.863), control1: point(0.522, 0.895), control2: point(0.388, 0.908))
            fill(stream, air.distantBay, air.midHillRim, point(0, 0.87), point(0, 1.025))
            line(stream, gold, max(0.45, 0.0017 * s), 0.52)
        }
        let cast = CGMutablePath()
        cast.move(to: point(0.52, 0.823))
        cast.addQuadCurve(to: point(1.18, 0.938), control: point(0.82, 0.874))
        cast.addQuadCurve(to: point(0.52, 0.823), control: point(0.86, 0.795))
        context.addPath(cast)
        context.setFillColor(shade(deep, 0.55))
        context.fillPath()
    }

    /// A folded brass spine over a hollow patinated sound box. The upper end
    /// of every string lands on the same cubic that describes the inner lip.
    private func harp(at foot: CGPoint, height: CGFloat, rear: Bool) {
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: foot.x, y: foot.y)
        context.scaleBy(x: height, y: height)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        let dark = Ink(hex: amber ? 0x281608 : 0x09262B)
        let bronze = Ink(hex: amber ? 0x6F431A : 0x82512F)
        let oxide = Ink(hex: amber ? 0x39220F : 0x31615D)
        let y = rear ? 0.006 : 0.0
        let lip = CGMutablePath()
        lip.move(to: p(-0.31, -0.997))
        lip.addCurve(to: p(0, 0), control1: p(0.23, -0.87), control2: p(0.378, -0.46))
        guard let shell = lip.mutableCopy() else { return }
        shell.addCurve(to: p(-0.31, -0.997), control1: p(0.25, -0.42), control2: p(0.15, -0.80))
        shell.closeSubpath()
        fill(shell, oxide, dark, p(0.06, -0.77), p(0.21, -0.54))
        context.saveGState()
        context.addPath(shell)
        context.clip()
        halo(p(0.165, -0.336), radius: 0.185, ink: gold, alpha: 0.34, aspect: 0.53)
        let fillet = CGMutablePath()
        fillet.move(to: p(-0.31, -0.997))
        fillet.addCurve(to: p(0, 0), control1: p(0.21, -0.853), control2: p(0.345, -0.45))
        line(fillet, gold, 0.0027, 0.69)
        context.restoreGState()
        line(lip, dark, compact ? 0.018 : 0.009)
        line(lip, gold, compact ? 0.010 : 0.005)
        let brim = CGMutablePath()
        brim.move(to: p(-0.31, -0.997))
        brim.addCurve(to: p(0, 0), control1: p(0.15, -0.80), control2: p(0.25, -0.42))
        line(brim, bronze, 0.022)
        line(brim, gold, 0.014)
        line(brim, light, 0.005)
        let count = compact ? (rear ? 4 : 6) : (rear ? 8 : 12)
        let unit = max(compact ? 0.006 : 0.0024, 0.42 / height)
        for i in 0..<count {
            let t = 0.045 + Double(i) / Double(count - 1) * 0.44
            let q = 1 - t
            let top = p(-0.31 * q * q * q + 3 * q * q * t * 0.15 + 3 * q * t * t * 0.25,
                        -0.997 * q * q * q - 3 * q * q * t * 0.8 - 3 * q * t * t * 0.42)
            let end = p(top.x - 0.068, -0.030 - 0.70 * (top.x - 0.009) * (top.x - 0.009))
            let shimmer = sin(Double(i) * 0.85 + time * 1.38)
            let string = CGMutablePath()
            string.move(to: top)
            string.addQuadCurve(to: end, control: p((end.x + top.x) * 0.5 + shimmer * energy * 0.017, (top.y + end.y) * 0.5))
            line(string, dark, unit * 1.7, night ? 0.24 : 0.50)
            line(string, light, unit, 0.82 + 0.14 * shimmer)
            if !compact {
                dot(top, 0.0057, bronze)
                dot(top, 0.0037, light)
                let glint = 0.5 + 0.28 * sin(0.48 * Double(i) + time * 0.43)
                let a = p(top.x + (end.x - top.x) * glint, top.y + (end.y - top.y) * glint)
                if shimmer > 0.55 {
                    halo(a, radius: 0.058 + 0.021 * energy, ink: gold, alpha: 0.48)
                    dot(a, 0.0044 + energy * 0.004, light)
                }
            }
        }
        let box = CGMutablePath()
        box.move(to: p(-0.36, -0.098))
        box.addQuadCurve(to: p(0.10, -0.044), control: p(-0.14, -0.032))
        box.addQuadCurve(to: p(-0.36, -0.098), control: p(-0.01, 0.095))
        fill(box, oxide, dark, p(-0.08, -0.074), p(-0.07, -0.009))
        line(box, gold, compact ? 0.009 : 0.004)
        let bridge = CGMutablePath()
        bridge.move(to: p(-0.36, -0.098))
        bridge.addQuadCurve(to: p(0.10, -0.044), control: p(-0.14, -0.032))
        line(bridge, light, 0.008)
        let plinth = CGPath(roundedRect: CGRect(x: -0.157, y: -0.014 + y, width: 0.263, height: 0.022),
                             cornerWidth: 0.009, cornerHeight: 0.009, transform: nil)
        fill(plinth, bronze, light, p(0, 0.008), p(0, -0.026))
    }

    private func grasses() {
        let breeze = wash == .breezePink
        let rain = wash == .rainBrown || wash == .distantThunder
        if rain {
            let streaks = CGMutablePath()
            for i in 0..<(compact ? 35 : 124) {
                let f = Double(i)
                let x = 0.5 + 0.51 * sin(f * 12.93)
                let y = (f * 0.618 + time * 0.32).truncatingRemainder(dividingBy: 1)
                streaks.move(to: point(x, y))
                streaks.addLine(to: point(x - 0.012, y + 0.045))
            }
            line(streaks, light, max(0.4, 0.001 * s), 0.30)
        }
        for i in 0..<(compact ? 20 : 125) {
            let f = Double(i)
            let edge = i.isMultiple(of: 2)
            let u = (0.5 + 0.5 * sin(f * 11.7)) * (edge ? 0.21 : 0.40)
            let x = edge ? 1 - u : u
            let length = s * (0.09 + (breeze ? 0.27 : 0.18) * abs(cos(f * 1.932))) * (1 - 1.71 * u)
            let sway = 0.3 + 0.15 * sin(time * 0.95 + f * 0.77) + (breeze ? 0.29 : 0)
            let base = point(x, 1.015)
            let crown = (edge ? 0.86 + 0.35 * u + 0.02 * cos(f) : 1.015) * h
            let tip = CGPoint(x: base.x + length * sway, y: crown - length)
            let blade = CGMutablePath()
            blade.move(to: base)
            blade.addQuadCurve(to: tip, control: CGPoint(x: base.x + length * 0.035, y: 0.42 * base.y + 0.58 * tip.y))
            let selected = i.isMultiple(of: 5)
            line(blade, selected ? gold : air.foreGrass, max(0.43, 0.00123 * s), selected ? 0.68 : 0.64)
            if selected && !compact {
                let awn = CGMutablePath()
                awn.move(to: tip)
                awn.addQuadCurve(to: CGPoint(x: tip.x + length * 0.22, y: tip.y - length * 0.18),
                                 control: CGPoint(x: tip.x + length * 0.08, y: tip.y - length * 0.15))
                line(awn, gold, 0.003 * s, 0.76)
            }
        }
        context.saveGState()
        context.clip(to: CGRect(x: 0, y: h * 0.84, width: w, height: h * 0.16))
        gradient(deep, deep, from: point(0, 0.84), to: point(0, 0.993), alpha: 0, end: wash == .streamWater ? 0.51 : 0.87)
        context.restoreGState()
    }
}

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
        Canvas { context, size in
            context.withCGContext { cg in
                TidestoneCoreGraphicsRenderer.drawPlate(
                    in: cg, rect: CGRect(origin: .zero, size: size), ebbProgress: ebbProgress,
                    isNight: isNight, phaseTime: phaseTime, wash: wash, isPlaying: isPlaying,
                    compactDetail: compactDetail, audioEnergy: audioEnergy, fullBleedSquare: true,
                    paletteStyle: paletteStyle
                )
            }
        }
        .clipShape(deckledClip
                   ? AnyShape(RoundedRectangle(cornerRadius: compactDetail ? 10 : 20, style: .continuous))
                   : AnyShape(Rectangle()))
    }
}

/// Keep the old view names for stored widgets and app callers. At accessory
/// sizes a single silhouette and three lit strings replace the full etching.
public struct TidestoneArtistChopView: View {
    public var size: CGFloat
    public var isNight: Bool

    public init(size: CGFloat = 19, isNight: Bool = false) {
        self.size = size
        self.isNight = isNight
    }

    public var body: some View {
        let gold = MeadowSkylightScene.RGB(hex: isNight ? 0xEBC987 : 0xA66F37).color()
        TidestoneThreeStonesGlyph(exposedCount: 3, accent: gold, submergedColor: gold)
            .frame(width: size, height: size)
    }
}

public struct TidestoneBrandCrestView: View {
    public let isNight: Bool
    public var size: CGFloat

    public init(isNight: Bool, size: CGFloat = 28) {
        self.isNight = isNight
        self.size = size
    }

    public var body: some View {
        let ink = MeadowSkylightScene.RGB(hex: isNight ? 0xEAC990 : 0x154343).color()
        TidestoneThreeStonesGlyph(exposedCount: 3, accent: ink, submergedColor: ink)
            .frame(width: size, height: size)
    }
}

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
                    Text("\(String(localized: "ts_plate_title", defaultValue: "山谷风弦")) · \(wash.poeticMoodTag)")
                        .font(.system(size: 12, weight: .medium, design: .serif))
                        .tracking(0.4)
                        .foregroundStyle(inkCol)

                    Spacer(minLength: 8)

                    HStack(spacing: 6) {
                        Text(verbatim: "Fieldscore")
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

/// Three-stage wind harp (used in Dynamic Island, Lock Screen widgets, and reading headers).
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
            let w = min(size.width, size.height * 1.40)
            let h = min(size.height, w * 1.02)
            ctx.translateBy(x: (size.width - w) / 2, y: (size.height - h) / 2)
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * w, y: y * h) }
            let weight = max(1.08, h * 0.075)
            let edge = StrokeStyle(lineWidth: weight, lineCap: .round, lineJoin: .round)
            var spine = Path()
            spine.move(to: p(0.31, 0.08))
            spine.addCurve(to: p(0.56, 0.91), control1: p(0.67, 0.12), control2: p(0.79, 0.60))
            spine.addQuadCurve(to: p(0.07, 0.76), control: p(0.30, 0.92))
            spine.move(to: p(0.76, 0.34))
            spine.addQuadCurve(to: p(0.72, 0.90), control: p(1.10, 0.57))
            ctx.stroke(spine, with: .color(accent), style: edge)
            let notes: [(CGFloat, CGFloat, CGFloat)] = [(0.33, 0.10, 0.86), (0.45, 0.13, 0.89), (0.56, 0.25, 0.88)]
            for (i, note) in notes.enumerated() {
                var string = Path()
                string.move(to: p(note.0, note.1))
                string.addLine(to: p(note.0 - 0.065, note.2))
                ctx.stroke(string, with: .color(i < exposedCount ? accent : submergedColor),
                           lineWidth: max(0.75, weight * 0.62))
            }
            let sun = p(0.135, 0.47)
            let r = 0.093 * h
            ctx.fill(Path(ellipseIn: CGRect(x: sun.x - r, y: sun.y - r, width: 2 * r, height: 2 * r)),
                     with: .color(accent))
        }
        .accessibilityHidden(true)
    }
}
