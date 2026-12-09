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

    /// Smooth analytical ridge heights (`v` from top `0.0` to bottom `1.0`) for the rolling atmospheric prairie layers.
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

    /// Continuous atmospheric color temperature interpolation across Morning Glow (`0.0`) -> Drifting Cloud (`0.5`) -> Amber Dusk (`1.0`).
    public static func atmosphere(forProgress progress: Double, style: TidestonePaletteStyle) -> Atmosphere {
        let p = progress.isFinite ? max(0.0, min(1.0, progress)) : 0.0
        // Smoothstep easing so transitions feel organic like real daylight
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
            let earlyZenith = RGB(hex: 0x0C1622)
            let lateZenith = RGB(hex: 0x08101A)
            let earlyMid = RGB(hex: 0x152738)
            let lateMid = RGB(hex: 0x162436)
            let earlyHoriz = RGB(hex: 0x213C48)
            let lateHoriz = RGB(hex: 0x2A384A)

            return Atmosphere(
                skyZenith: .lerp(earlyZenith, lateZenith, t: s),
                skyMid: .lerp(earlyMid, lateMid, t: s),
                skyHorizon: .lerp(earlyHoriz, lateHoriz, t: s),
                celestialCore: .lerp(RGB(hex: 0xF7F3E6), RGB(hex: 0xF6DBA6), t: s),
                celestialHalo: .lerp(RGB(hex: 0x7ECBC5), RGB(hex: 0xD9AE6E), t: s),
                cloudBody: .lerp(RGB(hex: 0x1B2F3D), RGB(hex: 0x1C2938), t: s),
                cloudRim: .lerp(RGB(hex: 0x628E98), RGB(hex: 0x828B9E), t: s),
                farMountain: .lerp(RGB(hex: 0x192E3A), RGB(hex: 0x182534), t: s),
                valleyMist: .lerp(RGB(hex: 0x274550), RGB(hex: 0x2A3B4C), t: s),
                distantBay: .lerp(RGB(hex: 0x1E3B46), RGB(hex: 0x1E3142), t: s),
                midHill: .lerp(RGB(hex: 0x142731), RGB(hex: 0x13202C), t: s),
                midHillRim: .lerp(RGB(hex: 0x67A8A4), RGB(hex: 0x8E9BB0), t: s),
                foreMeadow: .lerp(RGB(hex: 0x0E1D25), RGB(hex: 0x0D1721), t: s),
                foreGrass: .lerp(RGB(hex: 0x274A52), RGB(hex: 0x283E4A), t: s),
                starOpacity: 0.52 + 0.36 * s,
                isCrescentMoon: true
            )

        case .dayPaper:
            let morning = Atmosphere(
                skyZenith: RGB(hex: 0xBEDDD8),
                skyMid: RGB(hex: 0xDCEBE4),
                skyHorizon: RGB(hex: 0xF7F0DF),
                celestialCore: RGB(hex: 0xFFFDF7),
                celestialHalo: RGB(hex: 0xF7DC9C),
                cloudBody: RGB(hex: 0xFAF8F1),
                cloudRim: RGB(hex: 0xFFFFFF),
                farMountain: RGB(hex: 0x90B4AE),
                valleyMist: RGB(hex: 0xEEF4EE),
                distantBay: RGB(hex: 0x7BA8A4),
                midHill: RGB(hex: 0x699B8C),
                midHillRim: RGB(hex: 0xD9EDE2),
                foreMeadow: RGB(hex: 0x437466),
                foreGrass: RGB(hex: 0x2B5449),
                starOpacity: 0.0,
                isCrescentMoon: false
            )
            let midday = Atmosphere(
                skyZenith: RGB(hex: 0xAFD3D6),
                skyMid: RGB(hex: 0xD7E6DF),
                skyHorizon: RGB(hex: 0xF7E6C8),
                celestialCore: RGB(hex: 0xFFFBE8),
                celestialHalo: RGB(hex: 0xF5C87E),
                cloudBody: RGB(hex: 0xFBF7EE),
                cloudRim: RGB(hex: 0xFFFDF6),
                farMountain: RGB(hex: 0x82A5A7),
                valleyMist: RGB(hex: 0xF3EAD8),
                distantBay: RGB(hex: 0x6F9D9D),
                midHill: RGB(hex: 0x5E8F82),
                midHillRim: RGB(hex: 0xECE0C1),
                foreMeadow: RGB(hex: 0x3B6A5D),
                foreGrass: RGB(hex: 0x254B41),
                starOpacity: 0.0,
                isCrescentMoon: false
            )
            let dusk = Atmosphere(
                skyZenith: RGB(hex: 0x677A96),
                skyMid: RGB(hex: 0xC49488),
                skyHorizon: RGB(hex: 0xF3BD86),
                celestialCore: RGB(hex: 0xFFEAC2),
                celestialHalo: RGB(hex: 0xEE9B66),
                cloudBody: RGB(hex: 0xECC6AE),
                cloudRim: RGB(hex: 0xFBE0BF),
                farMountain: RGB(hex: 0x5F6C82),
                valleyMist: RGB(hex: 0xE7BC99),
                distantBay: RGB(hex: 0x6C7B8E),
                midHill: RGB(hex: 0x4A6361),
                midHillRim: RGB(hex: 0xEAB582),
                foreMeadow: RGB(hex: 0x2C4845),
                foreGrass: RGB(hex: 0x1D3331),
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

    /// Gentle deterministic meadow fireflies hovering above the foreground grass at amber dusk & starry night.
    public static let deterministicFireflies: [(u: CGFloat, liftV: CGFloat, phase: Double, speed: Double)] = [
        (0.12, 0.055, 0.4, 0.85), (0.21, 0.090, 1.7, 0.72), (0.31, 0.048, 2.9, 0.95),
        (0.43, 0.082, 0.9, 0.68), (0.52, 0.062, 3.8, 0.80), (0.61, 0.110, 2.1, 0.75),
        (0.84, 0.095, 4.4, 0.88), (0.90, 0.058, 1.2, 0.70), (0.37, 0.120, 5.1, 0.62)
    ]

    /// Natural asynchronous blinking openness (`1.0` open -> `0.0` softly closed during a 0.22s blink window).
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

    /// Warm meadow firefly glow intensity (`0.0` in morning/midday, rising smoothly into dusk & starry night).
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

    /// Travelling prairie gust wave (`0.0...1.0`) modelling "风吹草低见牛羊":
    /// sweeps smoothly left-to-right so tall foreground reeds bow low and reveal Mie & Mou on the knoll.
    public static func windDepression(
        u: Double,
        phaseTime: Double,
        isPlaying: Bool,
        wash: TidestoneWashDescriptor = .breezePink
    ) -> Double {
        let cu = u.isFinite ? max(0.0, min(1.0, u)) : 0.5
        guard isPlaying, phaseTime.isFinite else {
            return 0.34 + 0.14 * sin(cu * 3.8 + 0.6)
        }
        let gustSpeed: Double = (wash == .breezePink) ? 1.55 : 0.95
        let ampBoost: Double = (wash == .breezePink) ? 1.0 : 0.76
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

    /// 76 deterministic layered tall prairie grass & feathery reed-plume stalks spanning the entire foreground knoll.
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

    /// 12 sunlit dandelion / reed seed-down wisps drifting gently across the meadow sky and pasture.
    public static let deterministicDriftSeeds: [(u: Double, v: Double, size: CGFloat, speed: Double, phase: Double)] = [
        (0.14, 0.56, 1.8, 0.042, 0.3), (0.26, 0.63, 1.5, 0.035, 1.4), (0.35, 0.52, 2.0, 0.048, 2.6),
        (0.47, 0.67, 1.6, 0.038, 0.9), (0.55, 0.58, 1.9, 0.045, 3.5), (0.63, 0.49, 1.5, 0.032, 2.1),
        (0.72, 0.61, 2.1, 0.050, 4.2), (0.81, 0.54, 1.7, 0.040, 1.8), (0.89, 0.66, 1.5, 0.036, 5.0),
        (0.20, 0.72, 1.6, 0.044, 3.1), (0.42, 0.74, 1.8, 0.039, 4.7), (0.77, 0.71, 1.7, 0.046, 0.7)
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

// MARK: - Storybook Meadow & Skylight Palettes (Day Paper / Starry Night / Pure OLED Amber)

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
            self.mountPaperHex = 0xFCFBF7
            self.plateSkyHex = 0xC4E0DB
            self.skyBokashiHex = 0xF6EFE0
            self.seaHorizonHex = 0x8EB3AD
            self.seaDeepHex = 0x417264
            self.seaSubmergedGhostHex = 0x67988A
            self.seaShallowHex = 0x7AA69E
            self.foamLineHex = 0xFCF9F0
            self.wetRockRimHex = 0x558476
            self.rockInkHex = 0x1F302B
            self.rockMidHex = 0x629082
            self.rockLightHex = 0xEDF4EE
            self.chopRustHex = 0xB85A3A
            self.borderLineHex = 0xE2DDD0
        case .nightBasalt:
            self.mountPaperHex = 0x131E29
            self.plateSkyHex = 0x0B1520
            self.skyBokashiHex = 0x1D3340
            self.seaHorizonHex = 0x182D39
            self.seaDeepHex = 0x0E1D25
            self.seaSubmergedGhostHex = 0x1E3744
            self.seaShallowHex = 0x2F5562
            self.foamLineHex = 0x9EE2D5
            self.wetRockRimHex = 0x223E4A
            self.rockInkHex = 0x081018
            self.rockMidHex = 0x355462
            self.rockLightHex = 0xC9DDD9
            self.chopRustHex = 0xF09A7E
            self.borderLineHex = 0x243545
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

/// Smooth continuous rounded frame shape (replaces rough jagged deckled clipping).
public struct TidestoneDeckledShape: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        RoundedRectangle(cornerRadius: min(22, min(rect.width, rect.height) * 0.085), style: .continuous)
            .path(in: rect)
    }
}

// MARK: - Shared Vector Path Builders (Smooth Hills, Clouds & Crescent Moon)

private enum MeadowVectorPaths {
    static func hillFillPath(in rect: CGRect, steps: Int = 56, vAt: (Double) -> Double) -> Path {
        var p = Path()
        let n = max(12, steps)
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

    static func hillCrestPath(in rect: CGRect, steps: Int = 56, vAt: (Double) -> Double) -> Path {
        var p = Path()
        let n = max(12, steps)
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

    /// Picture-book gouache cloud silhouette: flat softly rounded base with three smooth overlapping cumulus domes.
    static func cloudPath(center: CGPoint, width: CGFloat) -> Path {
        let w = width
        let h = width * 0.36
        let baseRect = CGRect(x: center.x - w * 0.48, y: center.y - h * 0.18, width: w * 0.96, height: h * 0.56)
        var p = Path()
        p.addRoundedRect(in: baseRect, cornerSize: CGSize(width: h * 0.28, height: h * 0.28))
        p.addEllipse(in: CGRect(x: center.x - w * 0.34, y: center.y - h * 0.48, width: w * 0.34, height: h * 0.66))
        p.addEllipse(in: CGRect(x: center.x - w * 0.12, y: center.y - h * 0.68, width: w * 0.40, height: h * 0.84))
        p.addEllipse(in: CGRect(x: center.x + w * 0.14, y: center.y - h * 0.40, width: w * 0.28, height: h * 0.58))
        return p
    }
}

// MARK: - CoreGraphics Offline Vector Meadow Renderer (1200x1540 Meadow Keepsake & Lock-Screen Artwork)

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
        audioEnergy: Double = 0.0
    ) {
        let style: TidestonePaletteStyle = isNight ? .nightBasalt : .dayPaper
        let atm = MeadowSkylightScene.atmosphere(forProgress: ebbProgress, style: style)
        let clampedAudio = audioEnergy.isFinite ? max(0.0, min(1.0, audioEnergy)) : 0.0
        let breath = isPlaying ? sin(phaseTime * 0.72) * (0.008 + clampedAudio * 0.006) : 0.0

        cg.saveGState()
        defer { cg.restoreGState() }

        let clipRadius = compactDetail ? 12.0 : min(24.0, min(rect.width, rect.height) * 0.04)
        let clipPath = CGPath(roundedRect: rect, cornerWidth: clipRadius, cornerHeight: clipRadius, transform: nil)
        cg.addPath(clipPath)
        cg.clip()

        // 1. Smooth 3-stop atmospheric sky gradient + subtle mulberry washi paper fibers
        drawThreeStopSky(in: cg, rect: rect, top: atm.skyZenith, mid: atm.skyMid, bottom: atm.skyHorizon)
        if !compactDetail {
            drawWashiPaperTextureCG(in: cg, rect: rect, atm: atm, isNight: isNight)
        }

        // 2. Evening / nocturnal stars
        if atm.starOpacity > 0.01 {
            for (idx, star) in MeadowSkylightScene.deterministicStars.enumerated() {
                if compactDetail && idx.isMultiple(of: 2) { continue }
                let twinkle = isPlaying ? (0.72 + 0.28 * sin(phaseTime * 1.1 + star.phase)) : 0.88
                setFillRGB(cg, atm.celestialCore, alpha: atm.starOpacity * twinkle)
                let r = max(1.0, star.size * (rect.width / 360.0))
                let sx = rect.minX + star.u * rect.width
                let sy = rect.minY + star.v * rect.height
                cg.fillEllipse(in: CGRect(x: sx - r, y: sy - r, width: r * 2, height: r * 2))
            }
        }

        // 3. Sun or Crescent Moon + soft concentric atmospheric halos
        let celNorm = MeadowSkylightScene.celestialCenter(forProgress: ebbProgress, breathOffset: breath)
        let celPt = CGPoint(x: rect.minX + celNorm.x * rect.width, y: rect.minY + celNorm.y * rect.height)
        let celR = max(10.0, min(rect.width, rect.height) * (compactDetail ? 0.085 : 0.072))

        for (scale, alpha) in [(3.4, 0.10), (2.2, 0.16), (1.45, 0.24)] {
            let hr = celR * CGFloat(scale) * CGFloat(1.0 + clampedAudio * 0.08)
            setFillRGB(cg, atm.celestialHalo, alpha: alpha)
            cg.fillEllipse(in: CGRect(x: celPt.x - hr, y: celPt.y - hr, width: hr * 2, height: hr * 2))
        }

        if atm.isCrescentMoon {
            cg.saveGState()
            let outer = CGRect(x: celPt.x - celR, y: celPt.y - celR, width: celR * 2, height: celR * 2)
            let cut = CGRect(x: celPt.x - celR * 0.42, y: celPt.y - celR * 1.18, width: celR * 1.92, height: celR * 1.92)
            cg.addEllipse(in: outer)
            cg.addEllipse(in: cut)
            setFillRGB(cg, atm.celestialCore, alpha: 0.96)
            cg.drawPath(using: .eoFill)
            cg.restoreGState()
        } else {
            setFillRGB(cg, atm.celestialCore, alpha: 0.97)
            cg.fillEllipse(in: CGRect(x: celPt.x - celR, y: celPt.y - celR, width: celR * 2, height: celR * 2))
        }

        // 3b. Soft crepuscular sunbeam / moonlight veil draping gently onto the meadow ridge
        if !compactDetail {
            let beamTopW = celR * 1.1
            let beamBotW = rect.width * 0.38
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

        // 4. Soft drifting picture-book gouache clouds (sunlit rim top -> soft body belly)
        let p = ebbProgress.isFinite ? max(0.0, min(1.0, ebbProgress)) : 0.0
        let drift = isPlaying ? (phaseTime * 0.008).truncatingRemainder(dividingBy: 1.0) : 0.0
        let cloudSpecs: [(u: Double, v: Double, w: CGFloat, alpha: Double)] = compactDetail
            ? [((0.28 + p * 0.24 + drift).truncatingRemainder(dividingBy: 1.15) - 0.07, 0.26, rect.width * 0.24, 0.72)]
            : [
                ((0.24 + p * 0.26 + drift).truncatingRemainder(dividingBy: 1.20) - 0.10, 0.24, rect.width * 0.23, 0.82),
                ((0.68 + p * 0.18 + drift * 0.7).truncatingRemainder(dividingBy: 1.24) - 0.12, 0.33, rect.width * 0.18, 0.66)
            ]
        for cs in cloudSpecs {
            let cpt = CGPoint(x: rect.minX + CGFloat(cs.u) * rect.width, y: rect.minY + CGFloat(cs.v) * rect.height)
            let cPath = MeadowVectorPaths.cloudPath(center: cpt, width: cs.w)
            let ch = cs.w * 0.36
            drawPathVerticalGradient(
                in: cg,
                path: cPath.cgPath,
                topRGB: atm.cloudRim,
                bottomRGB: atm.cloudBody,
                topAlpha: cs.alpha,
                bottomAlpha: cs.alpha * 0.88,
                startY: cpt.y - ch * 0.72,
                endY: cpt.y + ch * 0.40
            )
        }

        // 5. Far mountain ridge + secondary foothills (5-plane atmospheric depth) + soft valley mist
        let steps = compactDetail ? 28 : 64
        let farPath = MeadowVectorPaths.hillFillPath(in: rect, steps: steps, vAt: MeadowSkylightScene.farMountainV)
        drawPathVerticalGradient(
            in: cg,
            path: farPath.cgPath,
            topRGB: atm.farMountain,
            bottomRGB: .lerp(atm.farMountain, atm.valleyMist, t: isNight ? 0.28 : 0.46),
            topAlpha: 1.0,
            bottomAlpha: 1.0,
            startY: rect.minY + rect.height * 0.42,
            endY: rect.minY + rect.height * 0.66
        )

        let footPath = MeadowVectorPaths.hillFillPath(in: rect, steps: steps, vAt: MeadowSkylightScene.foothillV)
        drawPathVerticalGradient(
            in: cg,
            path: footPath.cgPath,
            topRGB: .lerp(atm.farMountain, atm.midHill, t: 0.45),
            bottomRGB: .lerp(atm.midHill, atm.valleyMist, t: isNight ? 0.22 : 0.36),
            topAlpha: 0.94,
            bottomAlpha: 0.94,
            startY: rect.minY + rect.height * 0.50,
            endY: rect.minY + rect.height * 0.72
        )

        if wash == .kilnOvertone {
            let bayRect = CGRect(x: rect.minX, y: rect.minY + rect.height * 0.54, width: rect.width, height: rect.height * 0.12)
            setFillRGB(cg, atm.distantBay, alpha: 0.78)
            cg.fill(bayRect)
            setStrokeRGB(cg, atm.celestialCore, alpha: 0.28)
            cg.setLineWidth(max(1.0, rect.height * 0.0022))
            for row in 0..<(compactDetail ? 2 : 4) {
                let wy = bayRect.minY + bayRect.height * CGFloat(0.24 + Double(row) * 0.18)
                let span = rect.width * CGFloat(0.22 - Double(row) * 0.03)
                let wx = celPt.x - span * 0.5 + CGFloat(sin(phaseTime * 0.9 + Double(row))) * 6.0
                cg.move(to: CGPoint(x: wx, y: wy))
                cg.addLine(to: CGPoint(x: wx + span, y: wy))
            }
            cg.strokePath()
        } else {
            let mistTop = rect.minY + rect.height * 0.48
            let mistRect = CGRect(x: rect.minX, y: mistTop, width: rect.width, height: rect.height * 0.20)
            drawVerticalFade(in: cg, rect: mistRect, rgb: atm.valleyMist, topAlpha: 0.0, bottomAlpha: isNight ? 0.28 : 0.48)
        }

        // 6. Midground sunlit pasture slope + delicate woodblock contour lines + optional stream
        let midFill = MeadowVectorPaths.hillFillPath(in: rect, steps: steps, vAt: MeadowSkylightScene.midHillV)
        drawPathVerticalGradient(
            in: cg,
            path: midFill.cgPath,
            topRGB: .lerp(atm.midHill, atm.midHillRim, t: isNight ? 0.10 : 0.16),
            bottomRGB: .lerp(atm.midHill, atm.foreMeadow, t: 0.55),
            topAlpha: 1.0,
            bottomAlpha: 1.0,
            startY: rect.minY + rect.height * 0.56,
            endY: rect.minY + rect.height * 0.84
        )

        let midCrest = MeadowVectorPaths.hillCrestPath(in: rect, steps: steps, vAt: MeadowSkylightScene.midHillV)
        cg.addPath(midCrest.cgPath)
        setStrokeRGB(cg, atm.midHillRim, alpha: isNight ? 0.38 : 0.62)
        cg.setLineWidth(max(1.2, rect.height * 0.0030))
        cg.strokePath()

        if !compactDetail {
            for band in 1...2 {
                let shift = Double(band) * 0.034
                let contour = MeadowVectorPaths.hillCrestPath(in: rect, steps: 36) { u in
                    MeadowSkylightScene.midHillV(u: u) + shift + 0.008 * sin(u * 9.0 + Double(band))
                }
                cg.addPath(contour.cgPath)
                setStrokeRGB(cg, atm.midHillRim, alpha: (isNight ? 0.10 : 0.16) / Double(band))
                cg.setLineWidth(max(0.8, rect.height * 0.0016))
                cg.strokePath()
            }
        }

        if wash == .streamWater {
            drawWindingStreamCG(in: cg, rect: rect, atm: atm, phaseTime: phaseTime, isPlaying: isPlaying)
        }

        // 7. Foreground prairie knoll + 2-Layer "风吹草低见牛羊" tall grass cradling Mie & Mou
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
        setStrokeRGB(cg, atm.midHillRim, alpha: isNight ? 0.24 : 0.36)
        cg.setLineWidth(max(1.0, rect.height * 0.0024))
        cg.strokePath()

        if !compactDetail {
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
            drawDriftSeedsCG(in: cg, rect: rect, atm: atm, phaseTime: phaseTime, isPlaying: isPlaying)
            let fireflyPower = MeadowSkylightScene.fireflyIntensity(forProgress: ebbProgress, style: style)
            if fireflyPower > 0.02 {
                drawFirefliesCG(in: cg, rect: rect, atm: atm, phaseTime: phaseTime, isPlaying: isPlaying, intensity: fireflyPower)
            }
        }

        drawWeatherLightCG(in: cg, rect: rect, atm: atm, wash: wash, phaseTime: phaseTime, isPlaying: isPlaying, compact: compactDetail)
    }

    private static func drawWindingStreamCG(
        in cg: CGContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        phaseTime: Double,
        isPlaying: Bool
    ) {
        let p = CGMutablePath()
        let startY = rect.minY + CGFloat(MeadowSkylightScene.midHillV(u: 0.36)) * rect.height + 2
        let endY = rect.maxY + 4
        p.move(to: CGPoint(x: rect.minX + rect.width * 0.35, y: startY))
        p.addCurve(
            to: CGPoint(x: rect.minX + rect.width * 0.44, y: endY),
            control1: CGPoint(x: rect.minX + rect.width * 0.26, y: startY + (endY - startY) * 0.38),
            control2: CGPoint(x: rect.minX + rect.width * 0.52, y: startY + (endY - startY) * 0.68)
        )
        p.addLine(to: CGPoint(x: rect.minX + rect.width * 0.32, y: endY))
        p.addCurve(
            to: CGPoint(x: rect.minX + rect.width * 0.33, y: startY),
            control1: CGPoint(x: rect.minX + rect.width * 0.44, y: startY + (endY - startY) * 0.68),
            control2: CGPoint(x: rect.minX + rect.width * 0.22, y: startY + (endY - startY) * 0.38)
        )
        p.closeSubpath()
        cg.addPath(p)
        setFillRGB(cg, atm.skyMid, alpha: 0.72)
        cg.fillPath()

        if isPlaying {
            setStrokeRGB(cg, atm.celestialCore, alpha: 0.42)
            cg.setLineWidth(max(1.0, rect.width * 0.0018))
            let glintY = startY + CGFloat((phaseTime * 0.25).truncatingRemainder(dividingBy: 0.85)) * (endY - startY)
            cg.move(to: CGPoint(x: rect.minX + rect.width * 0.34, y: glintY))
            cg.addLine(to: CGPoint(x: rect.minX + rect.width * 0.39, y: glintY))
            cg.strokePath()
        }
    }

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
        let unit = min(rect.width, rect.height) * (compact ? 0.165 : 0.135)
        let sheepU = 0.645
        let cowU = 0.765
        let sheepBaseY = rect.minY + CGFloat(MeadowSkylightScene.foreMeadowV(u: sheepU)) * rect.height + unit * 0.16
        let cowBaseY = rect.minY + CGFloat(MeadowSkylightScene.foreMeadowV(u: cowU)) * rect.height + unit * 0.20
        let sheepX = rect.minX + CGFloat(sheepU) * rect.width
        let cowX = rect.minX + CGFloat(cowU) * rect.width

        let bobSheep = isPlaying ? CGFloat(sin(phaseTime * 2.1)) * unit * 0.035 : 0
        let bobCow = isPlaying ? CGFloat(sin(phaseTime * 1.6 + 1.1)) * unit * 0.025 : 0

        // Gentle concentric acoustic resonance rings around Mie & Mou when sound is active
        if isPlaying {
            let midDuo = CGPoint(x: (sheepX + cowX) * 0.5, y: min(sheepBaseY, cowBaseY) - unit * 0.48)
            for idx in 0..<2 {
                let prog = ((phaseTime * 0.36 + Double(idx) * 0.5).truncatingRemainder(dividingBy: 1.0))
                let rad = unit * CGFloat(0.65 + prog * (1.15 + audioEnergy * 0.4))
                let alpha = (1.0 - prog) * 0.28
                setStrokeRGB(cg, atm.celestialCore, alpha: alpha)
                cg.setLineWidth(max(1.0, unit * 0.03))
                cg.strokeEllipse(in: CGRect(x: midDuo.x - rad, y: midDuo.y - rad * 0.68, width: rad * 2, height: rad * 1.36))
            }
        }

        // Ground contact shadows
        setFillRGB(cg, MeadowSkylightScene.RGB(hex: 0x091412), alpha: isNight ? 0.42 : 0.20)
        cg.fillEllipse(in: CGRect(x: sheepX - unit * 0.34, y: sheepBaseY - unit * 0.07, width: unit * 0.68, height: unit * 0.14))
        cg.fillEllipse(in: CGRect(x: cowX - unit * 0.40, y: cowBaseY - unit * 0.07, width: unit * 0.80, height: unit * 0.15))

        // Mou (深靛釉陶小牛「哞」)
        let cy = cowBaseY - unit * 0.40 + bobCow
        let cowBodyCol = isNight ? MeadowSkylightScene.RGB(hex: 0x394E63) : MeadowSkylightScene.RGB(hex: 0x46586B)
        let cowRect = CGRect(x: cowX - unit * 0.36, y: cy - unit * 0.28, width: unit * 0.72, height: unit * 0.60)
        let cowPath = CGPath(roundedRect: cowRect, cornerWidth: unit * 0.28, cornerHeight: unit * 0.28, transform: nil)
        cg.addPath(cowPath)
        setFillRGB(cg, cowBodyCol)
        cg.fillPath()

        // Mou crescent horns
        let hornCol = MeadowSkylightScene.RGB(hex: 0xDCE4EC)
        setFillRGB(cg, hornCol)
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            let hp = CGMutablePath()
            hp.move(to: CGPoint(x: cowX + sx * unit * 0.13, y: cy - unit * 0.25))
            hp.addQuadCurve(to: CGPoint(x: cowX + sx * unit * 0.31, y: cy - unit * 0.43), control: CGPoint(x: cowX + sx * unit * 0.28, y: cy - unit * 0.28))
            hp.addQuadCurve(to: CGPoint(x: cowX + sx * unit * 0.19, y: cy - unit * 0.23), control: CGPoint(x: cowX + sx * unit * 0.22, y: cy - unit * 0.35))
            hp.closeSubpath()
            cg.addPath(hp)
            cg.fillPath()
        }

        // Mou porcelain snout
        setFillRGB(cg, MeadowSkylightScene.RGB(hex: 0xE9EEF4))
        cg.fillEllipse(in: CGRect(x: cowX - unit * 0.22, y: cy + unit * 0.01, width: unit * 0.44, height: unit * 0.23))

        // Mie (白瓷云朵小羊「咩」)
        let sy = sheepBaseY - unit * 0.38 + bobSheep
        let woolCol = isNight ? MeadowSkylightScene.RGB(hex: 0xE6ECF2) : MeadowSkylightScene.RGB(hex: 0xFCFBF7)
        setFillRGB(cg, woolCol)
        let puffs = [
            CGRect(x: sheepX - unit * 0.33, y: sy - unit * 0.16, width: unit * 0.40, height: unit * 0.40),
            CGRect(x: sheepX - unit * 0.07, y: sy - unit * 0.16, width: unit * 0.40, height: unit * 0.40),
            CGRect(x: sheepX - unit * 0.26, y: sy - unit * 0.33, width: unit * 0.52, height: unit * 0.44),
            CGRect(x: sheepX - unit * 0.30, y: sy - unit * 0.08, width: unit * 0.60, height: unit * 0.44)
        ]
        for puff in puffs {
            cg.fillEllipse(in: puff)
        }
        setFillRGB(cg, MeadowSkylightScene.RGB(hex: 0xE6EBF2))
        cg.fillEllipse(in: CGRect(x: sheepX - unit * 0.19, y: sy - unit * 0.14, width: unit * 0.38, height: unit * 0.30))

        // Mie golden spiral horns
        setStrokeRGB(cg, MeadowSkylightScene.RGB(hex: 0xE6A12E))
        cg.setLineWidth(max(1.3, unit * 0.075))
        cg.setLineCap(.round)
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            cg.move(to: CGPoint(x: sheepX + sx * unit * 0.10, y: sy - unit * 0.26))
            cg.addQuadCurve(
                to: CGPoint(x: sheepX + sx * unit * 0.29, y: sy - unit * 0.22),
                control: CGPoint(x: sheepX + sx * unit * 0.26, y: sy - unit * 0.44)
            )
        }
        cg.strokePath()

        // Subtle ceramic glaze specular highlights + gentle glazed eyes on Mie & Mou
        if !compact {
            setStrokeRGB(cg, atm.celestialCore, alpha: isNight ? 0.24 : 0.42)
            cg.setLineWidth(max(1.0, unit * 0.042))
            cg.setLineCap(.round)
            cg.move(to: CGPoint(x: cowX - unit * 0.18, y: cy - unit * 0.21))
            cg.addQuadCurve(to: CGPoint(x: cowX + unit * 0.08, y: cy - unit * 0.23), control: CGPoint(x: cowX - unit * 0.05, y: cy - unit * 0.27))
            cg.strokePath()

            let eyeInk = MeadowSkylightScene.RGB(hex: 0x1C2526)
            setFillRGB(cg, eyeInk)
            let er = max(1.1, unit * 0.042)
            for side in [-1.0, 1.0] {
                let ex = sheepX + CGFloat(side) * unit * 0.095
                cg.fillEllipse(in: CGRect(x: ex - er, y: sy - unit * 0.02 - er, width: er * 2, height: er * 2))
                let cex = cowX + CGFloat(side) * unit * 0.11
                cg.fillEllipse(in: CGRect(x: cex - er, y: cy - unit * 0.08 - er, width: er * 2, height: er * 2))
            }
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
            let haloR = max(3.0, rect.width * 0.010)
            let coreR = max(1.2, rect.width * 0.0032)
            setFillRGB(cg, atm.celestialHalo, alpha: alpha * 0.28)
            cg.fillEllipse(in: CGRect(x: pt.x - haloR, y: pt.y - haloR, width: haloR * 2, height: haloR * 2))
            setFillRGB(cg, atm.celestialCore, alpha: alpha * 0.92)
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
        setStrokeRGB(cg, atm.celestialCore, alpha: isNight ? 0.045 : 0.075)
        cg.setLineWidth(max(0.65, rect.width * 0.0010))
        cg.setLineCap(.round)
        for f in lut.washiFibers {
            let x = rect.minX + f.u * rect.width
            let y = rect.minY + f.v * rect.height
            cg.move(to: CGPoint(x: x, y: y))
            cg.addLine(to: CGPoint(x: x + f.dx * rect.width, y: y + f.dy * rect.height))
        }
        cg.strokePath()

        setStrokeRGB(cg, atm.cloudRim, alpha: isNight ? 0.032 : 0.052)
        cg.setLineWidth(max(0.7, rect.width * 0.0012))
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
        let strokeRGB = foreground
            ? MeadowSkylightScene.RGB.lerp(atm.foreGrass, atm.midHillRim, t: 0.22)
            : MeadowSkylightScene.RGB.lerp(atm.foreMeadow, atm.midHillRim, t: 0.30)
        let plumeRGB = MeadowSkylightScene.RGB.lerp(atm.midHillRim, atm.celestialCore, t: 0.45)
        cg.setLineCap(.round)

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

            setStrokeRGB(cg, strokeRGB, alpha: foreground ? 0.78 : 0.52)
            cg.setLineWidth(max(0.95, rect.width * (foreground ? 0.0020 : 0.0016)))
            cg.move(to: CGPoint(x: bx, y: by))
            cg.addQuadCurve(to: CGPoint(x: tipX, y: tipY), control: CGPoint(x: ctrlX, y: ctrlY))
            cg.strokePath()

            if blade.hasReedPlume {
                setStrokeRGB(cg, plumeRGB, alpha: foreground ? 0.68 : 0.44)
                cg.setLineWidth(max(1.3, rect.width * 0.0028))
                let px = tipX + h * CGFloat(bend * 0.16)
                let py = tipY - h * 0.06
                cg.move(to: CGPoint(x: tipX - h * CGFloat(bend * 0.08), y: tipY + h * 0.05))
                cg.addLine(to: CGPoint(x: px, y: py))
                cg.strokePath()
            }
        }
    }

    private static func drawDriftSeedsCG(
        in cg: CGContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        phaseTime: Double,
        isPlaying: Bool
    ) {
        for seed in MeadowSkylightScene.deterministicDriftSeeds {
            let travel = isPlaying ? (phaseTime * seed.speed) : 0.0
            let u = (seed.u + travel).truncatingRemainder(dividingBy: 1.08) - 0.04
            let v = seed.v + (isPlaying ? sin(phaseTime * 0.85 + seed.phase) * 0.022 : 0.0)
            let pt = CGPoint(x: rect.minX + CGFloat(u) * rect.width, y: rect.minY + CGFloat(v) * rect.height)
            let r = max(1.1, seed.size * (rect.width / 420.0))
            setFillRGB(cg, atm.celestialCore, alpha: 0.46)
            cg.fillEllipse(in: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2))
            setStrokeRGB(cg, atm.celestialCore, alpha: 0.28)
            cg.setLineWidth(max(0.7, r * 0.55))
            cg.move(to: CGPoint(x: pt.x - r * 1.9, y: pt.y + r * 0.9))
            cg.addLine(to: pt)
            cg.strokePath()
        }
    }

    private static func drawWeatherLightCG(
        in cg: CGContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        wash: TidestoneWashDescriptor,
        phaseTime: Double,
        isPlaying: Bool,
        compact: Bool
    ) {
        switch wash {
        case .rainBrown, .distantThunder:
            if wash == .distantThunder && isPlaying {
                let flash = pow(max(0.0, sin(phaseTime * 0.55)), 6.0) * 0.20
                setFillRGB(cg, atm.celestialHalo, alpha: flash)
                cg.fill(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height * 0.45))
            }
            let count = compact ? 12 : 26
            setStrokeRGB(cg, atm.celestialCore, alpha: 0.36)
            cg.setLineWidth(max(0.9, rect.width * 0.0014))
            cg.setLineCap(.round)
            for i in 0..<count {
                let seed = Double(i) * 1.6180339
                let ux = (seed * 0.73).truncatingRemainder(dividingBy: 0.92) + 0.04
                let speed = isPlaying ? (phaseTime * (0.28 + Double(i % 4) * 0.05)) : 0.0
                let vy = (seed * 1.9 + speed).truncatingRemainder(dividingBy: 0.86)
                let x = rect.minX + CGFloat(ux) * rect.width
                let y = rect.minY + CGFloat(vy) * rect.height
                let len = rect.height * 0.042
                cg.move(to: CGPoint(x: x, y: y))
                cg.addLine(to: CGPoint(x: x - len * 0.22, y: y + len))
            }
            cg.strokePath()

        case .breezePink:
            setStrokeRGB(cg, atm.celestialCore, alpha: 0.28)
            cg.setLineWidth(max(1.0, rect.width * 0.0016))
            cg.setLineCap(.round)
            for band in 0..<(compact ? 2 : 3) {
                let baseY = rect.minY + rect.height * CGFloat(0.28 + Double(band) * 0.15)
                let shift = isPlaying ? (phaseTime * 0.11 + Double(band) * 0.31).truncatingRemainder(dividingBy: 1.0) : Double(band) * 0.22
                let startU = shift * 0.46 + 0.04
                for s in 0...20 {
                    let u = startU + Double(s) / 20.0 * 0.42
                    let x = rect.minX + CGFloat(u) * rect.width
                    let y = baseY + CGFloat(sin(u * 9.5 + phaseTime * 1.2)) * rect.height * 0.014
                    if s == 0 { cg.move(to: CGPoint(x: x, y: y)) } else { cg.addLine(to: CGPoint(x: x, y: y)) }
                }
                cg.strokePath()
            }

        case .streamWater, .kilnOvertone, .mistWhite:
            let count = compact ? 7 : 15
            for i in 0..<count {
                let seed = Double(i) * 2.39996
                let driftX = isPlaying ? sin(phaseTime * 0.35 + seed) * 0.025 : 0.0
                let ux = abs((seed * 0.61 + driftX).truncatingRemainder(dividingBy: 0.88)) + 0.06
                let vy = 0.36 + abs((seed * 0.37).truncatingRemainder(dividingBy: 0.44))
                let r = max(1.2, rect.width * 0.0034)
                setFillRGB(cg, atm.celestialCore, alpha: 0.26)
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
        let colors = [
            CGColor(colorSpace: cs, components: [top.r, top.g, top.b, 1.0]),
            CGColor(colorSpace: cs, components: [mid.r, mid.g, mid.b, 1.0]),
            CGColor(colorSpace: cs, components: [bottom.r, bottom.g, bottom.b, 1.0])
        ].compactMap { $0 }
        if colors.count == 3, let grad = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: [0.0, 0.46, 0.86]) {
            cg.drawLinearGradient(
                grad,
                start: CGPoint(x: rect.midX, y: rect.minY),
                end: CGPoint(x: rect.midX, y: rect.maxY),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }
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

// MARK: - Pure SwiftUI Vector Meadow Skylight & Mie & Mou Storybook Canvas (Zero Pixel Grid!)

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
            let atm = MeadowSkylightScene.atmosphere(forProgress: ebbProgress, style: resolvedStyle)
            let clampedAudio = audioEnergy.isFinite ? max(0.0, min(1.0, audioEnergy)) : 0.0
            let breath = isPlaying ? sin(phaseTime * 0.72) * (0.008 + clampedAudio * 0.006) : 0.0

            // 1. Multi-stop silky sky gradient
            ctx.fill(
                Path(rect),
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: atm.skyZenith.color(), location: 0.0),
                        .init(color: atm.skyMid.color(), location: 0.46),
                        .init(color: atm.skyHorizon.color(), location: 0.86)
                    ]),
                    startPoint: CGPoint(x: rect.midX, y: 0),
                    endPoint: CGPoint(x: rect.midX, y: rect.height)
                )
            )

            if !compactDetail {
                drawWashiPaperTextureSwiftUI(in: &ctx, rect: rect, atm: atm, style: resolvedStyle)
            }

            // 2. Evening / nocturnal twinkling stars
            if atm.starOpacity > 0.01 {
                for (idx, star) in MeadowSkylightScene.deterministicStars.enumerated() {
                    if compactDetail && idx.isMultiple(of: 2) { continue }
                    let twinkle = isPlaying ? (0.72 + 0.28 * sin(phaseTime * 1.1 + star.phase)) : 0.88
                    let r = max(0.9, star.size * (rect.width / 360.0))
                    let pt = CGPoint(x: star.u * rect.width, y: star.v * rect.height)
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)),
                        with: .color(atm.celestialCore.color(opacity: atm.starOpacity * twinkle))
                    )
                }
            }

            // 3. Celestial Sun / Crescent Moon & concentric radial light veils
            let celNorm = MeadowSkylightScene.celestialCenter(forProgress: ebbProgress, breathOffset: breath)
            let celPt = CGPoint(x: celNorm.x * rect.width, y: celNorm.y * rect.height)
            let celR = max(9.0, min(rect.width, rect.height) * (compactDetail ? 0.085 : 0.072))

            for (scale, alpha) in [(3.4, 0.10), (2.2, 0.16), (1.45, 0.24)] {
                let hr = celR * CGFloat(scale) * CGFloat(1.0 + clampedAudio * 0.08)
                ctx.fill(
                    Path(ellipseIn: CGRect(x: celPt.x - hr, y: celPt.y - hr, width: hr * 2, height: hr * 2)),
                    with: .color(atm.celestialHalo.color(opacity: alpha))
                )
            }

            if atm.isCrescentMoon {
                var moon = Path()
                moon.addEllipse(in: CGRect(x: celPt.x - celR, y: celPt.y - celR, width: celR * 2, height: celR * 2))
                moon.addEllipse(in: CGRect(x: celPt.x - celR * 0.42, y: celPt.y - celR * 1.18, width: celR * 1.92, height: celR * 1.92))
                ctx.fill(moon, with: .color(atm.celestialCore.color(opacity: 0.96)), style: FillStyle(eoFill: true))
            } else {
                ctx.fill(
                    Path(ellipseIn: CGRect(x: celPt.x - celR, y: celPt.y - celR, width: celR * 2, height: celR * 2)),
                    with: .color(atm.celestialCore.color(opacity: 0.97))
                )
            }

            // 3b. Soft crepuscular sunbeam / moonlight veil draping gently onto the meadow ridge
            if !compactDetail {
                let beamTopW = celR * 1.1
                let beamBotW = rect.width * 0.38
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

            // 4. Drifting picture-book gouache clouds (sunlit rim top -> soft body belly)
            let p = ebbProgress.isFinite ? max(0.0, min(1.0, ebbProgress)) : 0.0
            let drift = isPlaying ? (phaseTime * 0.008).truncatingRemainder(dividingBy: 1.0) : 0.0
            let cloudSpecs: [(u: Double, v: Double, w: CGFloat, alpha: Double)] = compactDetail
                ? [((0.28 + p * 0.24 + drift).truncatingRemainder(dividingBy: 1.15) - 0.07, 0.26, rect.width * 0.24, 0.72)]
                : [
                    ((0.24 + p * 0.26 + drift).truncatingRemainder(dividingBy: 1.20) - 0.10, 0.24, rect.width * 0.23, 0.82),
                    ((0.68 + p * 0.18 + drift * 0.7).truncatingRemainder(dividingBy: 1.24) - 0.12, 0.33, rect.width * 0.18, 0.66)
                ]
            for cs in cloudSpecs {
                let cpt = CGPoint(x: CGFloat(cs.u) * rect.width, y: CGFloat(cs.v) * rect.height)
                let cloud = MeadowVectorPaths.cloudPath(center: cpt, width: cs.w)
                let ch = cs.w * 0.36
                ctx.fill(
                    cloud,
                    with: .linearGradient(
                        Gradient(colors: [atm.cloudRim.color(opacity: cs.alpha), atm.cloudBody.color(opacity: cs.alpha * 0.88)]),
                        startPoint: CGPoint(x: cpt.x, y: cpt.y - ch * 0.72),
                        endPoint: CGPoint(x: cpt.x, y: cpt.y + ch * 0.40)
                    )
                )
            }

            // 5. Distant Mountain Ridge + Secondary Foothills (5-plane atmospheric depth) + Valley Mist
            let steps = compactDetail ? 28 : 64
            let farFill = MeadowVectorPaths.hillFillPath(in: rect, steps: steps, vAt: MeadowSkylightScene.farMountainV)
            ctx.fill(
                farFill,
                with: .linearGradient(
                    Gradient(colors: [
                        atm.farMountain.color(),
                        MeadowSkylightScene.RGB.lerp(atm.farMountain, atm.valleyMist, t: resolvedStyle == .dayPaper ? 0.46 : 0.28).color()
                    ]),
                    startPoint: CGPoint(x: rect.midX, y: rect.height * 0.42),
                    endPoint: CGPoint(x: rect.midX, y: rect.height * 0.66)
                )
            )

            let footFill = MeadowVectorPaths.hillFillPath(in: rect, steps: steps, vAt: MeadowSkylightScene.foothillV)
            ctx.fill(
                footFill,
                with: .linearGradient(
                    Gradient(colors: [
                        MeadowSkylightScene.RGB.lerp(atm.farMountain, atm.midHill, t: 0.45).color(opacity: 0.94),
                        MeadowSkylightScene.RGB.lerp(atm.midHill, atm.valleyMist, t: resolvedStyle == .dayPaper ? 0.36 : 0.22).color(opacity: 0.94)
                    ]),
                    startPoint: CGPoint(x: rect.midX, y: rect.height * 0.50),
                    endPoint: CGPoint(x: rect.midX, y: rect.height * 0.72)
                )
            )

            if wash == .kilnOvertone {
                let bayRect = CGRect(x: 0, y: rect.height * 0.54, width: rect.width, height: rect.height * 0.12)
                ctx.fill(Path(bayRect), with: .color(atm.distantBay.color(opacity: 0.78)))
                var glints = Path()
                for row in 0..<(compactDetail ? 2 : 4) {
                    let wy = bayRect.minY + bayRect.height * CGFloat(0.24 + Double(row) * 0.18)
                    let span = rect.width * CGFloat(0.22 - Double(row) * 0.03)
                    let wx = celPt.x - span * 0.5 + CGFloat(sin(phaseTime * 0.9 + Double(row))) * 6.0
                    glints.move(to: CGPoint(x: wx, y: wy))
                    glints.addLine(to: CGPoint(x: wx + span, y: wy))
                }
                ctx.stroke(
                    glints,
                    with: .color(atm.celestialCore.color(opacity: 0.28)),
                    style: StrokeStyle(lineWidth: max(1.0, rect.height * 0.0022), lineCap: .round)
                )
            } else {
                let mistRect = CGRect(x: 0, y: rect.height * 0.48, width: rect.width, height: rect.height * 0.20)
                ctx.fill(
                    Path(mistRect),
                    with: .linearGradient(
                        Gradient(colors: [
                            atm.valleyMist.color(opacity: 0.0),
                            atm.valleyMist.color(opacity: resolvedStyle == .dayPaper ? 0.48 : 0.28),
                            atm.valleyMist.color(opacity: 0.0)
                        ]),
                        startPoint: CGPoint(x: rect.midX, y: mistRect.minY),
                        endPoint: CGPoint(x: rect.midX, y: mistRect.maxY)
                    )
                )
            }

            // 6. Midground Sunlit Pasture Slope + Delicate Woodblock Wind Contours + Winding Brook
            let midFill = MeadowVectorPaths.hillFillPath(in: rect, steps: steps, vAt: MeadowSkylightScene.midHillV)
            ctx.fill(
                midFill,
                with: .linearGradient(
                    Gradient(colors: [
                        MeadowSkylightScene.RGB.lerp(atm.midHill, atm.midHillRim, t: resolvedStyle == .dayPaper ? 0.16 : 0.10).color(),
                        MeadowSkylightScene.RGB.lerp(atm.midHill, atm.foreMeadow, t: 0.55).color()
                    ]),
                    startPoint: CGPoint(x: rect.midX, y: rect.height * 0.56),
                    endPoint: CGPoint(x: rect.midX, y: rect.height * 0.84)
                )
            )

            let midCrest = MeadowVectorPaths.hillCrestPath(in: rect, steps: steps, vAt: MeadowSkylightScene.midHillV)
            ctx.stroke(
                midCrest,
                with: .color(atm.midHillRim.color(opacity: resolvedStyle == .dayPaper ? 0.62 : 0.38)),
                style: StrokeStyle(lineWidth: max(1.2, rect.height * 0.0030), lineCap: .round)
            )

            if !compactDetail {
                for band in 1...2 {
                    let shift = Double(band) * 0.034
                    let contour = MeadowVectorPaths.hillCrestPath(in: rect, steps: 36) { u in
                        MeadowSkylightScene.midHillV(u: u) + shift + 0.008 * sin(u * 9.0 + Double(band))
                    }
                    ctx.stroke(
                        contour,
                        with: .color(atm.midHillRim.color(opacity: (resolvedStyle == .dayPaper ? 0.16 : 0.10) / Double(band))),
                        style: StrokeStyle(lineWidth: max(0.8, rect.height * 0.0016), lineCap: .round)
                    )
                }
            }

            if wash == .streamWater {
                drawWindingStreamSwiftUI(in: &ctx, rect: rect, atm: atm)
            }

            // 7. Foreground Prairie Knoll + 2-Layer "风吹草低见牛羊" Tall Grass & Reed Plumes Cradling Mie & Mou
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
                with: .color(atm.midHillRim.color(opacity: resolvedStyle == .dayPaper ? 0.36 : 0.24)),
                style: StrokeStyle(lineWidth: max(1.0, rect.height * 0.0024), lineCap: .round)
            )

            if !compactDetail {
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
                drawDriftSeedsSwiftUI(in: &ctx, rect: rect, atm: atm)
                let fireflyPower = MeadowSkylightScene.fireflyIntensity(forProgress: ebbProgress, style: resolvedStyle)
                if fireflyPower > 0.02 {
                    drawFirefliesSwiftUI(in: &ctx, rect: rect, atm: atm, intensity: fireflyPower)
                }
            }

            drawWeatherLightSwiftUI(in: &ctx, rect: rect, atm: atm)
        }
        .clipShape(
            deckledClip
                ? AnyShape(RoundedRectangle(cornerRadius: compactDetail ? 14 : 22, style: .continuous))
                : AnyShape(Rectangle())
        )
    }

    private func drawWindingStreamSwiftUI(in ctx: inout GraphicsContext, rect: CGRect, atm: MeadowSkylightScene.Atmosphere) {
        var stream = Path()
        let startY = CGFloat(MeadowSkylightScene.midHillV(u: 0.36)) * rect.height + 2
        let endY = rect.height + 4
        stream.move(to: CGPoint(x: rect.width * 0.35, y: startY))
        stream.addCurve(
            to: CGPoint(x: rect.width * 0.44, y: endY),
            control1: CGPoint(x: rect.width * 0.26, y: startY + (endY - startY) * 0.38),
            control2: CGPoint(x: rect.width * 0.52, y: startY + (endY - startY) * 0.68)
        )
        stream.addLine(to: CGPoint(x: rect.width * 0.32, y: endY))
        stream.addCurve(
            to: CGPoint(x: rect.width * 0.33, y: startY),
            control1: CGPoint(x: rect.width * 0.44, y: startY + (endY - startY) * 0.68),
            control2: CGPoint(x: rect.width * 0.22, y: startY + (endY - startY) * 0.38)
        )
        stream.closeSubpath()
        ctx.fill(stream, with: .color(atm.skyMid.color(opacity: 0.72)))

        if isPlaying {
            let glintY = startY + CGFloat((phaseTime * 0.25).truncatingRemainder(dividingBy: 0.85)) * (endY - startY)
            var glint = Path()
            glint.move(to: CGPoint(x: rect.width * 0.34, y: glintY))
            glint.addLine(to: CGPoint(x: rect.width * 0.39, y: glintY))
            ctx.stroke(
                glint,
                with: .color(atm.celestialCore.color(opacity: 0.45)),
                style: StrokeStyle(lineWidth: max(1.0, rect.width * 0.0018), lineCap: .round)
            )
        }
    }

    private func drawMeadowDuoSwiftUI(
        in ctx: inout GraphicsContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        style: TidestonePaletteStyle,
        clampedAudio: Double
    ) {
        let unit = min(rect.width, rect.height) * (compactDetail ? 0.165 : 0.135)
        let sheepU = 0.645
        let cowU = 0.765
        let sheepBaseY = CGFloat(MeadowSkylightScene.foreMeadowV(u: sheepU)) * rect.height + unit * 0.16
        let cowBaseY = CGFloat(MeadowSkylightScene.foreMeadowV(u: cowU)) * rect.height + unit * 0.20
        let sheepX = CGFloat(sheepU) * rect.width
        let cowX = CGFloat(cowU) * rect.width

        let bobSheep = isPlaying ? CGFloat(sin(phaseTime * 2.1)) * unit * 0.035 : 0
        let bobCow = isPlaying ? CGFloat(sin(phaseTime * 1.6 + 1.1)) * unit * 0.025 : 0

        // Gentle concentric acoustic sound rings blooming into the meadow sky when playing
        if isPlaying {
            let midDuo = CGPoint(x: (sheepX + cowX) * 0.5, y: min(sheepBaseY, cowBaseY) - unit * 0.48)
            for idx in 0..<2 {
                let prog = (phaseTime * 0.36 + Double(idx) * 0.5).truncatingRemainder(dividingBy: 1.0)
                let rad = unit * CGFloat(0.65 + prog * (1.15 + clampedAudio * 0.4))
                let alpha = (1.0 - prog) * 0.28
                let ringRect = CGRect(x: midDuo.x - rad, y: midDuo.y - rad * 0.68, width: rad * 2, height: rad * 1.36)
                ctx.stroke(
                    Path(ellipseIn: ringRect),
                    with: .color(atm.celestialCore.color(opacity: alpha)),
                    lineWidth: max(1.0, unit * 0.03)
                )
            }
        }

        // Ground contact shadows
        let shadowColor = Color(.sRGB, red: 0.03, green: 0.08, blue: 0.07, opacity: style == .dayPaper ? 0.20 : 0.42)
        ctx.fill(Path(ellipseIn: CGRect(x: sheepX - unit * 0.34, y: sheepBaseY - unit * 0.07, width: unit * 0.68, height: unit * 0.14)), with: .color(shadowColor))
        ctx.fill(Path(ellipseIn: CGRect(x: cowX - unit * 0.40, y: cowBaseY - unit * 0.07, width: unit * 0.80, height: unit * 0.15)), with: .color(shadowColor))

        // Mou (深靛釉陶小牛「哞」)
        let cy = cowBaseY - unit * 0.40 + bobCow
        let cowBody: Color = {
            switch style {
            case .dayPaper: return MeadowSkylightScene.RGB(hex: 0x46586B).color()
            case .nightBasalt: return MeadowSkylightScene.RGB(hex: 0x394E63).color()
            case .oledAmber: return MeadowSkylightScene.RGB(hex: 0x3B2A16).color()
            }
        }()
        let cowRect = CGRect(x: cowX - unit * 0.36, y: cy - unit * 0.28, width: unit * 0.72, height: unit * 0.60)
        ctx.fill(RoundedRectangle(cornerRadius: unit * 0.28, style: .continuous).path(in: cowRect), with: .color(cowBody))

        let cowHornCol = style == .oledAmber
            ? MeadowSkylightScene.RGB(hex: 0xD8AE6A).color()
            : MeadowSkylightScene.RGB(hex: 0xDCE4EC).color()
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            var hp = Path()
            hp.move(to: CGPoint(x: cowX + sx * unit * 0.13, y: cy - unit * 0.25))
            hp.addQuadCurve(to: CGPoint(x: cowX + sx * unit * 0.31, y: cy - unit * 0.43), control: CGPoint(x: cowX + sx * unit * 0.28, y: cy - unit * 0.28))
            hp.addQuadCurve(to: CGPoint(x: cowX + sx * unit * 0.19, y: cy - unit * 0.23), control: CGPoint(x: cowX + sx * unit * 0.22, y: cy - unit * 0.35))
            hp.closeSubpath()
            ctx.fill(hp, with: .color(cowHornCol))
        }
        let snoutCol = style == .oledAmber
            ? MeadowSkylightScene.RGB(hex: 0xC69A58).color()
            : MeadowSkylightScene.RGB(hex: 0xE9EEF4).color()
        ctx.fill(Path(ellipseIn: CGRect(x: cowX - unit * 0.22, y: cy + unit * 0.01, width: unit * 0.44, height: unit * 0.23)), with: .color(snoutCol))

        // Mie (白瓷云朵小羊「咩」)
        let sy = sheepBaseY - unit * 0.38 + bobSheep
        let woolCol: Color = {
            switch style {
            case .dayPaper: return MeadowSkylightScene.RGB(hex: 0xFCFBF7).color()
            case .nightBasalt: return MeadowSkylightScene.RGB(hex: 0xE6ECF2).color()
            case .oledAmber: return MeadowSkylightScene.RGB(hex: 0xE2B874).color()
            }
        }()
        let puffs = [
            CGRect(x: sheepX - unit * 0.33, y: sy - unit * 0.16, width: unit * 0.40, height: unit * 0.40),
            CGRect(x: sheepX - unit * 0.07, y: sy - unit * 0.16, width: unit * 0.40, height: unit * 0.40),
            CGRect(x: sheepX - unit * 0.26, y: sy - unit * 0.33, width: unit * 0.52, height: unit * 0.44),
            CGRect(x: sheepX - unit * 0.30, y: sy - unit * 0.08, width: unit * 0.60, height: unit * 0.44)
        ]
        for puff in puffs {
            ctx.fill(Path(ellipseIn: puff), with: .color(woolCol))
        }
        let faceCol = style == .oledAmber
            ? MeadowSkylightScene.RGB(hex: 0xC99E5C).color()
            : MeadowSkylightScene.RGB(hex: 0xE5EAF1).color()
        ctx.fill(Path(ellipseIn: CGRect(x: sheepX - unit * 0.19, y: sy - unit * 0.14, width: unit * 0.38, height: unit * 0.30)), with: .color(faceCol))

        var horns = Path()
        for side in [-1.0, 1.0] {
            let sx = CGFloat(side)
            horns.move(to: CGPoint(x: sheepX + sx * unit * 0.10, y: sy - unit * 0.26))
            horns.addQuadCurve(
                to: CGPoint(x: sheepX + sx * unit * 0.29, y: sy - unit * 0.22),
                control: CGPoint(x: sheepX + sx * unit * 0.26, y: sy - unit * 0.44)
            )
        }
        ctx.stroke(
            horns,
            with: .color(MeadowSkylightScene.RGB(hex: 0xE6A12E).color()),
            style: StrokeStyle(lineWidth: max(1.2, unit * 0.075), lineCap: .round)
        )

        if !compactDetail {
            // Subtle ceramic glaze specular highlight on Mou's rounded slate-indigo crown
            var glazeArc = Path()
            glazeArc.move(to: CGPoint(x: cowX - unit * 0.18, y: cy - unit * 0.21))
            glazeArc.addQuadCurve(to: CGPoint(x: cowX + unit * 0.08, y: cy - unit * 0.23), control: CGPoint(x: cowX - unit * 0.05, y: cy - unit * 0.27))
            ctx.stroke(
                glazeArc,
                with: .color(atm.celestialCore.color(opacity: style == .dayPaper ? 0.42 : 0.24)),
                style: StrokeStyle(lineWidth: max(1.0, unit * 0.042), lineCap: .round)
            )

            let eyeInk = MeadowSkylightScene.RGB(hex: 0x1A2224).color()
            let er = max(1.1, unit * 0.042)
            let mieBlink = isPlaying ? MeadowSkylightScene.blinkFactor(at: phaseTime, period: 4.8, phaseOffset: 0.0) : 1.0
            let mouBlink = isPlaying ? MeadowSkylightScene.blinkFactor(at: phaseTime, period: 5.7, phaseOffset: 2.3) : 1.0
            for side in [-1.0, 1.0] {
                let ex = sheepX + CGFloat(side) * unit * 0.095
                if isPlaying || mieBlink < 0.35 {
                    var smile = Path()
                    smile.move(to: CGPoint(x: ex - er * 1.1, y: sy - unit * 0.01))
                    smile.addQuadCurve(to: CGPoint(x: ex + er * 1.1, y: sy - unit * 0.01), control: CGPoint(x: ex, y: sy - unit * 0.07))
                    ctx.stroke(smile, with: .color(eyeInk), style: StrokeStyle(lineWidth: max(1.0, unit * 0.04), lineCap: .round))
                } else {
                    ctx.fill(Path(ellipseIn: CGRect(x: ex - er, y: sy - unit * 0.02 - er, width: er * 2, height: er * 2)), with: .color(eyeInk))
                }

                let cex = cowX + CGFloat(side) * unit * 0.11
                if isPlaying && mouBlink >= 0.35 {
                    let mouEyeCol = style == .dayPaper ? eyeInk : MeadowSkylightScene.RGB(hex: 0xF5CE84).color()
                    ctx.fill(Path(ellipseIn: CGRect(x: cex - er, y: cy - unit * 0.08 - er, width: er * 2, height: er * 2)), with: .color(mouEyeCol))
                } else {
                    var restArc = Path()
                    restArc.move(to: CGPoint(x: cex - er * 1.1, y: cy - unit * 0.09))
                    restArc.addQuadCurve(to: CGPoint(x: cex + er * 1.1, y: cy - unit * 0.09), control: CGPoint(x: cex, y: cy - unit * 0.04))
                    ctx.stroke(restArc, with: .color(MeadowSkylightScene.RGB(hex: 0xEEF2F6).color()), style: StrokeStyle(lineWidth: max(1.0, unit * 0.038), lineCap: .round))
                }
            }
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
            let haloR = max(3.0, rect.width * 0.010)
            let coreR = max(1.2, rect.width * 0.0032)
            ctx.fill(Path(ellipseIn: CGRect(x: pt.x - haloR, y: pt.y - haloR, width: haloR * 2, height: haloR * 2)), with: .color(atm.celestialHalo.color(opacity: alpha * 0.28)))
            ctx.fill(Path(ellipseIn: CGRect(x: pt.x - coreR, y: pt.y - coreR, width: coreR * 2, height: coreR * 2)), with: .color(atm.celestialCore.color(opacity: alpha * 0.92)))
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
            with: .color(atm.celestialCore.color(opacity: style == .dayPaper ? 0.08 : 0.045)),
            style: StrokeStyle(lineWidth: max(0.65, rect.width * 0.0010), lineCap: .round)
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
            with: .color(atm.cloudRim.color(opacity: style == .dayPaper ? 0.052 : 0.032)),
            style: StrokeStyle(lineWidth: max(0.7, rect.width * 0.0012), lineCap: .round)
        )
    }

    private func drawPrairieGrassLayerSwiftUI(
        in ctx: inout GraphicsContext,
        rect: CGRect,
        atm: MeadowSkylightScene.Atmosphere,
        foreground: Bool
    ) {
        let strokeRGB = foreground
            ? MeadowSkylightScene.RGB.lerp(atm.foreGrass, atm.midHillRim, t: 0.22)
            : MeadowSkylightScene.RGB.lerp(atm.foreMeadow, atm.midHillRim, t: 0.30)
        let plumeRGB = MeadowSkylightScene.RGB.lerp(atm.midHillRim, atm.celestialCore, t: 0.45)

        var stalks = Path()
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

            stalks.move(to: CGPoint(x: bx, y: by))
            stalks.addQuadCurve(to: CGPoint(x: tipX, y: tipY), control: CGPoint(x: ctrlX, y: ctrlY))

            if blade.hasReedPlume {
                plumes.move(to: CGPoint(x: tipX - h * CGFloat(bend * 0.08), y: tipY + h * 0.05))
                plumes.addLine(to: CGPoint(x: tipX + h * CGFloat(bend * 0.16), y: tipY - h * 0.06))
            }
        }

        ctx.stroke(
            stalks,
            with: .color(strokeRGB.color(opacity: foreground ? 0.80 : 0.54)),
            style: StrokeStyle(lineWidth: max(0.95, rect.width * (foreground ? 0.0020 : 0.0016)), lineCap: .round)
        )
        ctx.stroke(
            plumes,
            with: .color(plumeRGB.color(opacity: foreground ? 0.70 : 0.44)),
            style: StrokeStyle(lineWidth: max(1.3, rect.width * 0.0028), lineCap: .round)
        )
    }

    private func drawDriftSeedsSwiftUI(in ctx: inout GraphicsContext, rect: CGRect, atm: MeadowSkylightScene.Atmosphere) {
        var tails = Path()
        for seed in MeadowSkylightScene.deterministicDriftSeeds {
            let travel = isPlaying ? (phaseTime * seed.speed) : 0.0
            let u = (seed.u + travel).truncatingRemainder(dividingBy: 1.08) - 0.04
            let v = seed.v + (isPlaying ? sin(phaseTime * 0.85 + seed.phase) * 0.022 : 0.0)
            let pt = CGPoint(x: CGFloat(u) * rect.width, y: CGFloat(v) * rect.height)
            let r = max(1.1, seed.size * (rect.width / 420.0))
            ctx.fill(Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)), with: .color(atm.celestialCore.color(opacity: 0.46)))
            tails.move(to: CGPoint(x: pt.x - r * 1.9, y: pt.y + r * 0.9))
            tails.addLine(to: pt)
        }
        ctx.stroke(tails, with: .color(atm.celestialCore.color(opacity: 0.28)), style: StrokeStyle(lineWidth: max(0.7, rect.width * 0.0014), lineCap: .round))
    }

    private func drawWeatherLightSwiftUI(in ctx: inout GraphicsContext, rect: CGRect, atm: MeadowSkylightScene.Atmosphere) {
        switch wash {
        case .rainBrown, .distantThunder:
            if wash == .distantThunder && isPlaying {
                let flash = pow(max(0.0, sin(phaseTime * 0.55)), 6.0) * 0.20
                ctx.fill(
                    Path(CGRect(x: 0, y: 0, width: rect.width, height: rect.height * 0.45)),
                    with: .color(atm.celestialHalo.color(opacity: flash))
                )
            }
            var rain = Path()
            let count = compactDetail ? 12 : 26
            for i in 0..<count {
                let seed = Double(i) * 1.6180339
                let ux = (seed * 0.73).truncatingRemainder(dividingBy: 0.92) + 0.04
                let speed = isPlaying ? (phaseTime * (0.28 + Double(i % 4) * 0.05)) : 0.0
                let vy = (seed * 1.9 + speed).truncatingRemainder(dividingBy: 0.86)
                let x = CGFloat(ux) * rect.width
                let y = CGFloat(vy) * rect.height
                let l = rect.height * 0.042
                rain.move(to: CGPoint(x: x, y: y))
                rain.addLine(to: CGPoint(x: x - l * 0.22, y: y + l))
            }
            ctx.stroke(
                rain,
                with: .color(atm.celestialCore.color(opacity: 0.36)),
                style: StrokeStyle(lineWidth: max(0.9, rect.width * 0.0014), lineCap: .round)
            )

        case .breezePink:
            var wind = Path()
            for band in 0..<(compactDetail ? 2 : 3) {
                let baseY = rect.height * CGFloat(0.28 + Double(band) * 0.15)
                let shift = isPlaying ? (phaseTime * 0.11 + Double(band) * 0.31).truncatingRemainder(dividingBy: 1.0) : Double(band) * 0.22
                let startU = shift * 0.46 + 0.04
                for s in 0...20 {
                    let u = startU + Double(s) / 20.0 * 0.42
                    let x = CGFloat(u) * rect.width
                    let y = baseY + CGFloat(sin(u * 9.5 + phaseTime * 1.2)) * rect.height * 0.014
                    if s == 0 { wind.move(to: CGPoint(x: x, y: y)) } else { wind.addLine(to: CGPoint(x: x, y: y)) }
                }
            }
            ctx.stroke(
                wind,
                with: .color(atm.celestialCore.color(opacity: 0.28)),
                style: StrokeStyle(lineWidth: max(1.0, rect.width * 0.0016), lineCap: .round)
            )

        case .streamWater, .kilnOvertone, .mistWhite:
            var motes = Path()
            let count = compactDetail ? 7 : 15
            for i in 0..<count {
                let seed = Double(i) * 2.39996
                let driftX = isPlaying ? sin(phaseTime * 0.35 + seed) * 0.025 : 0.0
                let ux = abs((seed * 0.61 + driftX).truncatingRemainder(dividingBy: 0.88)) + 0.06
                let vy = 0.36 + abs((seed * 0.37).truncatingRemainder(dividingBy: 0.44))
                let r = max(1.1, rect.width * 0.0034)
                motes.addEllipse(in: CGRect(x: CGFloat(ux) * rect.width - r, y: CGFloat(vy) * rect.height - r, width: r * 2, height: r * 2))
            }
            ctx.fill(motes, with: .color(atm.celestialCore.color(opacity: 0.26)))
        }
    }
}

/// Minimalist Sun-Over-Hill Skylight Emblem (zero `石候` red chop characters).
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
            ctx.fill(Path(ellipseIn: circle), with: .color(accent.opacity(isNight ? 0.14 : 0.10)))
            ctx.stroke(Path(ellipseIn: circle), with: .color(accent.opacity(0.75)), lineWidth: max(1.0, s * 0.065))

            let sunR = s * 0.12
            ctx.fill(Path(ellipseIn: CGRect(x: s * 0.5 - sunR, y: s * 0.35 - sunR, width: sunR * 2, height: sunR * 2)), with: .color(accent))

            var hill = Path()
            hill.move(to: CGPoint(x: s * 0.22, y: s * 0.66))
            hill.addQuadCurve(to: CGPoint(x: s * 0.78, y: s * 0.66), control: CGPoint(x: s * 0.50, y: s * 0.48))
            ctx.stroke(hill, with: .color(accent), style: StrokeStyle(lineWidth: max(1.1, s * 0.075), lineCap: .round))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Original `咩哞 · Mie & Mou` Storybook Brand Crest: sunlit meadow slope, ceramic sheep/cow duo motif, and gentle acoustic arcs.
public struct TidestoneBrandCrestView: View {
    public let isNight: Bool
    public var size: CGFloat = 28

    public init(isNight: Bool, size: CGFloat = 28) {
        self.isNight = isNight
        self.size = size
    }

    public var body: some View {
        let skyTop = MeadowSkylightScene.RGB(hex: isNight ? 0x0E1A28 : 0xD7EAE4).color()
        let skyBot = MeadowSkylightScene.RGB(hex: isNight ? 0x1E3442 : 0xF7EFE0).color()
        let sunCol = MeadowSkylightScene.RGB(hex: isNight ? 0xF5D79C : 0xE59A54).color()
        let midHillCol = MeadowSkylightScene.RGB(hex: isNight ? 0x1D3740 : 0x5B8E80).color()
        let foreHillCol = MeadowSkylightScene.RGB(hex: isNight ? 0x11222B : 0x356457).color()
        let mieCol = MeadowSkylightScene.RGB(hex: isNight ? 0xEAEFF5 : 0xFCFBF7).color()
        let mouCol = MeadowSkylightScene.RGB(hex: isNight ? 0x415870 : 0x46586B).color()
        let reedCol = MeadowSkylightScene.RGB(hex: isNight ? 0x9FD9CB : 0xDCECE2).color()
        let border = MeadowSkylightScene.RGB(hex: isNight ? 0x2A3E50 : 0xDFD9CA).color()

        Canvas { ctx, canvasSize in
            let s = min(canvasSize.width, canvasSize.height)
            let rect = CGRect(x: 0.5, y: 0.5, width: s - 1.0, height: s - 1.0)
            let tile = RoundedRectangle(cornerRadius: s * 0.24, style: .continuous).path(in: rect)
            ctx.clip(to: tile)
            ctx.fill(
                Path(rect),
                with: .linearGradient(
                    Gradient(colors: [skyTop, skyBot]),
                    startPoint: CGPoint(x: s * 0.5, y: 0),
                    endPoint: CGPoint(x: s * 0.5, y: s * 0.72)
                )
            )

            // Sun / Moon pearl
            let sunR = s * 0.11
            ctx.fill(Path(ellipseIn: CGRect(x: s * 0.30 - sunR, y: s * 0.28 - sunR, width: sunR * 2, height: sunR * 2)), with: .color(sunCol))

            // Mid pasture hill
            var mid = Path()
            mid.move(to: CGPoint(x: 0, y: s * 0.64))
            mid.addQuadCurve(to: CGPoint(x: s, y: s * 0.58), control: CGPoint(x: s * 0.45, y: s * 0.48))
            mid.addLine(to: CGPoint(x: s, y: s))
            mid.addLine(to: CGPoint(x: 0, y: s))
            mid.closeSubpath()
            ctx.fill(mid, with: .color(midHillCol))

            // Mie (white sheep) & Mou (slate-indigo cow) nestled on the ridge
            ctx.fill(Path(ellipseIn: CGRect(x: s * 0.58, y: s * 0.49, width: s * 0.22, height: s * 0.17)), with: .color(mouCol))
            ctx.fill(Path(ellipseIn: CGRect(x: s * 0.40, y: s * 0.52, width: s * 0.19, height: s * 0.16)), with: .color(mieCol))

            // Foreground knoll + wind-bent reed strokes ("风吹草低见牛羊")
            var fore = Path()
            fore.move(to: CGPoint(x: 0, y: s * 0.74))
            fore.addQuadCurve(to: CGPoint(x: s, y: s * 0.72), control: CGPoint(x: s * 0.54, y: s * 0.61))
            fore.addLine(to: CGPoint(x: s, y: s))
            fore.addLine(to: CGPoint(x: 0, y: s))
            fore.closeSubpath()
            ctx.fill(fore, with: .color(foreHillCol))

            var reeds = Path()
            for rx in [CGFloat(0.22), 0.38, 0.55, 0.72] {
                reeds.move(to: CGPoint(x: s * rx, y: s * 0.84))
                reeds.addQuadCurve(to: CGPoint(x: s * (rx + 0.11), y: s * 0.63), control: CGPoint(x: s * (rx + 0.03), y: s * 0.70))
            }
            ctx.stroke(reeds, with: .color(reedCol.opacity(0.75)), style: StrokeStyle(lineWidth: max(0.9, s * 0.038), lineCap: .round))
            ctx.stroke(tile, with: .color(border), lineWidth: 1.0)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Soft borderless-feel Storybook Meadow Window (replaces clunky sharp-cornered print mat & `孤礁与石径` signature).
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
            case .dayPaper: return pal.color(0x4E5E57)
            case .nightBasalt: return pal.color(0xC6D5DF)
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
                    .strokeBorder(Color.white.opacity(isNight ? 0.09 : 0.35), lineWidth: 1)
            )
            .shadow(
                color: Color.black.opacity(isNight ? 0.38 : 0.09),
                radius: isNight ? 18 : 14,
                x: 0,
                y: 6
            )

            if showSignature {
                HStack(alignment: .center, spacing: 8) {
                    Text(String(localized: "ts_plate_title", defaultValue: "山坡与天光"))
                        .font(.system(size: 12, weight: .medium, design: .serif))
                        .foregroundStyle(inkCol)

                    Spacer(minLength: 8)

                    HStack(spacing: 6) {
                        Text("Mie & Mou")
                            .font(.system(size: 11.5, weight: .regular, design: .serif).italic())
                            .foregroundStyle(inkCol.opacity(0.82))
                        TidestoneArtistChopView(size: 16, isNight: isNight)
                    }
                }
                .padding(.horizontal, 6)
                .padding(.top, 9)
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

            // Smooth rolling hillside baseline
            var hill = Path()
            hill.move(to: CGPoint(x: w * 0.06, y: h * 0.80))
            hill.addQuadCurve(
                to: CGPoint(x: w * 0.94, y: h * 0.78),
                control: CGPoint(x: w * 0.52, y: h * 0.56)
            )
            ctx.stroke(hill, with: .color(accent.opacity(0.85)), style: StrokeStyle(lineWidth: max(1.4, h * 0.085), lineCap: .round))

            // 3 celestial skylight pearls arching gently over the hillside (初晴 -> 云漫 -> 暮合)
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
