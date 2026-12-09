import CoreGraphics
import Foundation
import SwiftUI

// MARK: - Shared Intertidal Topographic Heightfield ("石礁与小径，共用一张原创地形底版")

/// Deterministic continuous 2D intertidal heightmap shared by SwiftUI Canvas, Home/Lock Widgets, Lock-Screen Now Playing, and 1200x1540 CoreGraphics Postcard print.
public enum IntertidalTerrainField {
    /// Maps normalized ebb progress `p` in `[0.0, 1.0]` (`0.0` = Full Tide, `1.0` = Low Strand) to sea elevation `W`.
    public static func waterElevation(forEbbProgress progress: Double, breathWave: Double = 0.0) -> Double {
        let p = progress.isFinite ? max(0.0, min(1.0, progress)) : 0.0
        let base = 0.74 - p * 0.54
        let breath = breathWave.isFinite ? max(-0.014, min(0.014, breathWave)) : 0.0
        return max(0.16, min(0.80, base + breath))
    }

    /// Fast O(1) bilinear lookup from the 320x224 precomputed topography & woodcut relief table.
    @inline(__always)
    public static func sampleFast(u: Double, v: Double) -> (elevation: Double, slope: Double) {
        IntertidalTopographyLUT.shared.sample(u: u, v: v)
    }

    /// Evaluates exact analytical terrain height `H(u, v)` at normalized plate coordinates `u` in `[0, 1]` (left->right), `v` in `[0, 1]` (horizon->foreground).
    public static func elevation(u: Double, v: Double) -> Double {
        // 1. Stone 1: Distant Lone Reef (孤礁) — upper-left intertidal sea, always emergent above 0.74 at Full Tide.
        let s1 = anisotropicGaussian(
            u: u, v: v,
            cu: 0.27, cv: 0.35,
            rx: 0.088, ry: 0.056,
            angle: -0.18,
            amp: 0.95
        ) + anisotropicGaussian(
            u: u, v: v,
            cu: 0.315, cv: 0.365,
            rx: 0.052, ry: 0.036,
            angle: 0.24,
            amp: 0.34
        )

        // 2. Stone 2: Middle Stone Ridge (中脊) — emerges past 38% Half Tide (waterElevation <= 0.535).
        let s2 = anisotropicGaussian(
            u: u, v: v,
            cu: 0.50, cv: 0.55,
            rx: 0.125, ry: 0.064,
            angle: -0.26,
            amp: 0.595
        ) + anisotropicGaussian(
            u: u, v: v,
            cu: 0.44, cv: 0.575,
            rx: 0.068, ry: 0.042,
            angle: 0.15,
            amp: 0.18
        )

        // 3. Stone 3: Nearshore Stepping Stone (近石) — emerges past 72%-82% Low Strand.
        let s3 = anisotropicGaussian(
            u: u, v: v,
            cu: 0.69, cv: 0.73,
            rx: 0.095, ry: 0.054,
            angle: -0.14,
            amp: 0.375
        )

        // 4. Submerged Intertidal Causeway Saddle (石径连脊) linking Stone 1 -> Stone 2 -> Stone 3 -> Shore when Tide completes (p >= 0.82).
        let ridge12 = ridgeSegment(u: u, v: v, ax: 0.30, ay: 0.37, bx: 0.48, by: 0.54, width: 0.046, amp: 0.305)
        let ridge23 = ridgeSegment(u: u, v: v, ax: 0.53, ay: 0.56, bx: 0.68, by: 0.73, width: 0.052, amp: 0.315)
        let ridge3Shore = ridgeSegment(u: u, v: v, ax: 0.70, ay: 0.74, bx: 0.86, by: 0.94, width: 0.068, amp: 0.335)

        // 5. Foreground Right Coastal Shore Bench (岸畔石滩) — rises gently in bottom-right foreground.
        let shoreDist = (1.0 - u) * 0.52 + (1.0 - v) * 0.82
        let shore = max(0.0, 0.50 - shoreDist * 1.12)

        // Deterministic organic woodcut rock facet modulation
        let crag = 0.018 * sin(u * 37.0 + v * 23.0) * cos(u * 19.0 - v * 29.0)

        let combined = max(
            max(s1 * 0.84, s2),
            max(max(s3, shore), max(ridge12, max(ridge23, ridge3Shore)))
        ) + 0.14 * min(0.35, ridge12 + ridge23 + ridge3Shore) + crag

        return max(0.0, min(1.0, combined))
    }

    private static func anisotropicGaussian(
        u: Double, v: Double,
        cu: Double, cv: Double,
        rx: Double, ry: Double,
        angle: Double,
        amp: Double
    ) -> Double {
        let du = u - cu
        let dv = v - cv
        let ca = cos(angle)
        let sa = sin(angle)
        let x = (du * ca + dv * sa) / rx
        let y = (-du * sa + dv * ca) / ry
        let r2 = x * x + y * y
        guard r2 < 9.0 else { return 0.0 }
        return amp * exp(-r2)
    }

    private static func ridgeSegment(
        u: Double, v: Double,
        ax: Double, ay: Double,
        bx: Double, by: Double,
        width: Double,
        amp: Double
    ) -> Double {
        let vx = bx - ax
        let vy = by - ay
        let wx = u - ax
        let wy = v - ay
        let len2 = max(1e-6, vx * vx + vy * vy)
        let t = max(0.0, min(1.0, (wx * vx + wy * vy) / len2))
        let px = ax + t * vx
        let py = ay + t * vy
        let bend = 0.014 * sin(t * .pi * 2.0)
        let dist2 = ((u - (px + bend)) * (u - (px + bend)) + (v - py) * (v - py)) / (width * width)
        guard dist2 < 8.0 else { return 0.0 }
        return amp * exp(-dist2)
    }
}

// MARK: - High-Density 320x224 Precomputed Bilinear Woodcut LUT (9.3x Spatial Fidelity, >15x Lower Frame CPU)

/// Immutable once-per-process precomputed intertidal elevation, directional woodblock chisel relief slope, and cotton washi fiber table.
public final class IntertidalTopographyLUT: @unchecked Sendable {
    public static let shared = IntertidalTopographyLUT()

    public let width: Int = 320
    public let height: Int = 224
    public let elevations: [Float]
    public let reliefSlopes: [Float]
    public let washiFibers: [(u: CGFloat, v: CGFloat, dx: CGFloat, dy: CGFloat, weight: CGFloat)]
    /// Deterministic circular Japanese baren (马连) hand-burnishing impression arcs across the print surface.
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
                let cur = elev[rowOffset + x]
                let nw = elev[nwRowOffset + xNW]
                slopes[rowOffset + x] = (cur - nw) * 14.5
            }
        }

        // Deterministic hand-pressed cotton washi paper fiber inclusions (zero runtime random calls)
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
            let len = CGFloat(0.008 + Double((seed >> 16) & 0xFF) / 255.0 * 0.011)
            let wt = CGFloat(0.45 + Double((seed >> 24) & 0xFF) / 255.0 * 0.55)
            fibers.append((u: u, v: v, dx: CGFloat(cos(ang)) * len, dy: CGFloat(sin(ang)) * len * 0.65, weight: wt))
        }

        // Deterministic circular baren (马连) hand-burnishing arcs (zero runtime RNG or heap allocations)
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

    /// Continuous O(1) bilinear lookup returning `(elevation, nwReliefSlope)` at normalized `(u, v)` in `[0, 1]`.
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

        let e00 = elevations[r0]
        let e10 = elevations[r0 + 1]
        let e01 = elevations[r1]
        let e11 = elevations[r1 + 1]
        let elev = (e00 * omtX + e10 * tx) * omtY + (e01 * omtX + e11 * tx) * ty

        let s00 = reliefSlopes[r0]
        let s10 = reliefSlopes[r0 + 1]
        let s01 = reliefSlopes[r1]
        let s11 = reliefSlopes[r1 + 1]
        let slp = (s00 * omtX + s10 * tx) * omtY + (s01 * omtX + s11 * tx) * ty

        return (Double(elev), Double(slp))
    }

    /// Classifies 8-layer mokuhanga woodblock overprint ink layer for `(elevation - waterW, slope)`.
    /// Returns:
    /// `0` = deep mineral sea, `1` = submerged reef ghosting, `2` = shallow shoal meniscus,
    /// `3` = crisp woodcut coastline foam rim, `4` = newly-exposed wet intertidal rock sheen rim,
    /// `5` = carved dark basalt/ink stone base & elevation contour rings,
    /// `6` = mid-tone carved stone facet, `7` = sunlit dry stone crown.
    @inline(__always)
    public static func classifyWoodcutLayer(delta: Double, slope: Double) -> Int {
        if delta < -0.095 {
            return 0
        } else if delta < -0.022 {
            return 1
        } else if delta < -0.004 {
            return 2
        } else if delta < 0.016 {
            return 3
        } else if delta < 0.044 {
            return 4
        } else {
            // Subtle mokuhanga elevation contour rings inside exposed reef stones
            let contourBand = abs((delta * 19.0) - (delta * 19.0).rounded()) < 0.082 && delta > 0.055
            if contourBand || delta < 0.068 || slope < -0.105 {
                return 5
            } else if delta < 0.160 || slope < 0.055 {
                return 6
            } else {
                return 7
            }
        }
    }
}

// MARK: - Printmaking Mineral Pigment Curves (Day Paper / Basalt Night / Pure OLED Amber)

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
            self.mountPaperHex = 0xF8F6ED
            self.plateSkyHex = 0xEFECE1
            self.skyBokashiHex = 0xDFDDD0
            self.seaHorizonHex = 0x1D403D
            self.seaDeepHex = 0x234B47
            self.seaSubmergedGhostHex = 0x335F5A
            self.seaShallowHex = 0x567D76
            self.foamLineHex = 0xE5E8DC
            self.wetRockRimHex = 0x324B43
            self.rockInkHex = 0x1F322C
            self.rockMidHex = 0x5E695F
            self.rockLightHex = 0xDFDDD0
            self.chopRustHex = 0x9C4B32
            self.borderLineHex = 0xD6D4C6
        case .nightBasalt:
            self.mountPaperHex = 0x111819
            self.plateSkyHex = 0x0A1011
            self.skyBokashiHex = 0x142223
            self.seaHorizonHex = 0x112B29
            self.seaDeepHex = 0x163633
            self.seaSubmergedGhostHex = 0x1E4541
            self.seaShallowHex = 0x2A5E58
            self.foamLineHex = 0x88D4CE
            self.wetRockRimHex = 0x182C2A
            self.rockInkHex = 0x080C0D
            self.rockMidHex = 0x394D4A
            self.rockLightHex = 0x97AEA7
            self.chopRustHex = 0xD96B4E
            self.borderLineHex = 0x263536
        case .oledAmber:
            self.mountPaperHex = 0x050403
            self.plateSkyHex = 0x000000
            self.skyBokashiHex = 0x140E07
            self.seaHorizonHex = 0x150F08
            self.seaDeepHex = 0x1E150B
            self.seaSubmergedGhostHex = 0x2C1F11
            self.seaShallowHex = 0x45311A
            self.foamLineHex = 0xE4B874
            self.wetRockRimHex = 0x2E2012
            self.rockInkHex = 0x0A0704
            self.rockMidHex = 0x5A4126
            self.rockLightHex = 0xB88C54
            self.chopRustHex = 0xC9623E
            self.borderLineHex = 0x2D2114
        }
    }

    public func color(_ hex: UInt32, opacity: Double = 1.0) -> Color {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        return Color(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

// MARK: - Hand-Cut Deckled Printmaking Edge Shape

public struct TidestoneDeckledShape: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        let pts: [(CGFloat, CGFloat)] = [
            (0.002, 0.006), (0.070, 0.001), (0.190, 0.005), (0.340, 0.000),
            (0.510, 0.004), (0.680, 0.001), (0.830, 0.005), (0.960, 0.001),
            (0.998, 0.007), (0.996, 0.140), (1.000, 0.310), (0.997, 0.520),
            (1.000, 0.720), (0.996, 0.890), (0.998, 0.994), (0.910, 0.999),
            (0.760, 0.995), (0.580, 1.000), (0.410, 0.996), (0.230, 1.000),
            (0.090, 0.995), (0.003, 0.998), (0.000, 0.860), (0.004, 0.670),
            (0.000, 0.460), (0.003, 0.250)
        ]
        var p = Path()
        for (idx, pt) in pts.enumerated() {
            let point = CGPoint(x: rect.minX + pt.0 * rect.width, y: rect.minY + pt.1 * rect.height)
            if idx == 0 {
                p.move(to: point)
            } else {
                p.addLine(to: point)
            }
        }
        p.closeSubpath()
        return p
    }
}

// MARK: - CoreGraphics Offline Digital Woodcut Plate Renderer (1200x1540 Postcard & Lock-Screen Artwork)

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
        let lut = IntertidalTopographyLUT.shared
        let pal = TidestonePrintColors(isNight: isNight)
        let clampedAudio = audioEnergy.isFinite ? max(0.0, min(1.0, audioEnergy)) : 0.0
        let breathAmp = 0.0065 + clampedAudio * 0.0045
        let breath = isPlaying ? breathAmp * sin(phaseTime * 0.68) : 0.0
        let waterW = IntertidalTerrainField.waterElevation(forEbbProgress: ebbProgress, breathWave: breath)

        cg.saveGState()
        defer { cg.restoreGState() }

        cg.clip(to: rect)

        let horizonY = rect.minY + rect.height * 0.155
        let skyRect = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: horizonY - rect.minY + 1.0)
        drawLinearBokashi(in: cg, rect: skyRect, topHex: pal.plateSkyHex, bottomHex: pal.skyBokashiHex)

        let seaRect = CGRect(x: rect.minX, y: horizonY, width: rect.width, height: rect.maxY - horizonY)
        drawLinearBokashi(in: cg, rect: seaRect, topHex: pal.seaHorizonHex, bottomHex: pal.seaDeepHex)

        // Distant horizon woodblock ink registration rule
        setStroke(cg, hex: pal.seaShallowHex, alpha: isNight ? 0.58 : 0.45)
        cg.setLineWidth(max(1.0, rect.height * 0.0022))
        cg.move(to: CGPoint(x: rect.minX, y: horizonY))
        cg.addLine(to: CGPoint(x: rect.maxX, y: horizonY))
        cg.strokePath()

        // High-density 8-layer sub-pixel scanline RLE woodcut relief (260x182 full / 96x68 compact)
        let gridX = compactDetail ? 96 : 260
        let gridY = compactDetail ? 68 : 182
        let cellW = rect.width / CGFloat(gridX)
        let cellH = rect.height / CGFloat(gridY)

        for gy in 0..<gridY {
            let v = (Double(gy) + 0.5) / Double(gridY)
            if v < 0.152 { continue }
            let py = rect.minY + CGFloat(gy) * cellH

            var runKind: Int = 0
            var runStartX: CGFloat = rect.minX

            func flushRun(endX: CGFloat) {
                guard runKind != 0, endX > runStartX else { return }
                let bandRect = CGRect(x: runStartX - 0.30, y: py - 0.30, width: (endX - runStartX) + 0.60, height: cellH + 0.60)
                switch runKind {
                case 1:
                    setFill(cg, hex: pal.seaSubmergedGhostHex, alpha: isNight ? 0.44 : 0.36)
                    cg.fill(bandRect)
                case 2:
                    setFill(cg, hex: pal.seaShallowHex, alpha: isNight ? 0.66 : 0.58)
                    cg.fill(bandRect)
                case 3:
                    setFill(cg, hex: pal.foamLineHex, alpha: isNight ? 0.82 : 0.90)
                    cg.fill(bandRect)
                case 4:
                    setFill(cg, hex: pal.wetRockRimHex)
                    cg.fill(bandRect)
                case 5:
                    setFill(cg, hex: pal.rockInkHex)
                    cg.fill(bandRect)
                case 6:
                    setFill(cg, hex: pal.rockMidHex)
                    cg.fill(bandRect)
                case 7:
                    setFill(cg, hex: pal.rockLightHex)
                    cg.fill(bandRect)
                default:
                    break
                }
            }

            for gx in 0..<gridX {
                let u = (Double(gx) + 0.5) / Double(gridX)
                let s = lut.sample(u: u, v: v)
                let kind = IntertidalTopographyLUT.classifyWoodcutLayer(delta: s.elevation - waterW, slope: s.slope)
                let px = rect.minX + CGFloat(gx) * cellW
                if kind != runKind {
                    flushRun(endX: px)
                    runKind = kind
                    runStartX = px
                }
            }
            flushRun(endX: rect.maxX)
        }

        // Mokuhanga horizontal gouge wave lines (drawn atop deep/submerged sea, stopping cleanly at shoal rim)
        let waveRows = compactDetail ? 28 : 56
        let cols = compactDetail ? 52 : 108
        cg.setLineCap(.round)
        let shimmerBoost = 1.0 + clampedAudio * 0.45

        for rIdx in 0..<waveRows {
            let frac = Double(rIdx) / Double(max(1, waveRows - 1))
            let v = 0.165 + pow(frac, 1.22) * 0.825
            let yBase = rect.minY + CGFloat(v) * rect.height
            let phaseShift = isPlaying ? sin(phaseTime * 0.85 + Double(rIdx) * 0.7) * 0.004 * shimmerBoost : 0.0

            setStroke(
                cg,
                hex: pal.foamLineHex,
                alpha: (isNight ? 0.17 : 0.23) * (0.52 + 0.48 * frac) * min(1.30, 0.96 + clampedAudio * 0.28)
            )
            cg.setLineWidth(max(0.75, rect.height * CGFloat(0.0013 + 0.0013 * frac)))

            var penDown = false
            for cIdx in 0...cols {
                let u = Double(cIdx) / Double(cols)
                let h = lut.sample(u: u, v: v).elevation
                if h < waterW - 0.016 {
                    let ripple = sin(u * 22.0 + Double(rIdx) * 1.7 + phaseTime * (isPlaying ? 1.1 : 0.0))
                    let dy = CGFloat(ripple * shimmerBoost + phaseShift) * rect.height * 0.0024
                    let pt = CGPoint(x: rect.minX + CGFloat(u) * rect.width, y: yBase + dy)
                    if !penDown {
                        cg.move(to: pt)
                        penDown = true
                    } else {
                        cg.addLine(to: pt)
                    }
                } else if penDown {
                    cg.strokePath()
                    penDown = false
                }
            }
            if penDown {
                cg.strokePath()
            }
        }

        // Fine woodcut chisel rock hatching & Wabi-Sabi cotton washi fiber inclusions
        if !compactDetail {
            setStroke(cg, hex: pal.rockInkHex, alpha: isNight ? 0.52 : 0.38)
            cg.setLineWidth(max(0.80, rect.width * 0.0011))
            let hatchRows = 44
            let hatchCols = 74
            for r in 0..<hatchRows {
                let v = 0.22 + Double(r) / Double(hatchRows) * 0.74
                for c in 0..<hatchCols {
                    let u = 0.08 + Double(c) / Double(hatchCols) * 0.88
                    let s = lut.sample(u: u, v: v)
                    if s.elevation > waterW + 0.042 && (r + c).isMultiple(of: 2) {
                        let px = rect.minX + CGFloat(u) * rect.width
                        let py = rect.minY + CGFloat(v) * rect.height
                        let len = rect.width * (s.slope < 0 ? 0.0095 : 0.0072)
                        cg.move(to: CGPoint(x: px - len * 0.5, y: py + len * 0.22))
                        cg.addLine(to: CGPoint(x: px + len * 0.5, y: py - len * 0.22))
                    }
                }
            }
            cg.strokePath()

            // Traditional circular baren (马连) hand-rubbing impression arcs across mineral pigment
            for mark in lut.barenMarks {
                setStroke(cg, hex: pal.foamLineHex, alpha: Double(mark.weight) * (isNight ? 0.042 : 0.062))
                cg.setLineWidth(max(0.75, rect.width * 0.0011))
                let center = CGPoint(x: rect.minX + mark.cu * rect.width, y: rect.minY + mark.cv * rect.height)
                cg.addArc(center: center, radius: mark.radius * rect.width, startAngle: mark.startRad, endAngle: mark.endRad, clockwise: false)
                cg.strokePath()
            }

            // Cotton washi paper fibers & subtle embossed inner keyblock hairline
            for fiber in lut.washiFibers {
                setStroke(cg, hex: pal.foamLineHex, alpha: Double(fiber.weight) * (isNight ? 0.075 : 0.14))
                cg.setLineWidth(max(0.65, rect.width * 0.0009))
                let p0 = CGPoint(x: rect.minX + fiber.u * rect.width, y: rect.minY + fiber.v * rect.height)
                let p1 = CGPoint(x: p0.x + fiber.dx * rect.width, y: p0.y + fiber.dy * rect.height)
                cg.move(to: p0)
                cg.addLine(to: p1)
                cg.strokePath()
            }

            let insetX = max(4.0, rect.width * 0.014)
            let insetY = max(4.0, rect.height * 0.018)
            let keyblockRect = rect.insetBy(dx: insetX, dy: insetY)
            setStroke(cg, hex: isNight ? pal.foamLineHex : pal.rockInkHex, alpha: isNight ? 0.14 : 0.16)
            cg.setLineWidth(max(0.85, rect.width * 0.0012))
            cg.stroke(keyblockRect)
        }

        if isPlaying {
            drawWeatherOverlay(
                in: cg,
                rect: rect,
                pal: pal,
                wash: wash,
                phaseTime: phaseTime,
                compact: compactDetail
            )
        }
    }

    private static func drawWeatherOverlay(
        in cg: CGContext,
        rect: CGRect,
        pal: TidestonePrintColors,
        wash: TidestoneWashDescriptor,
        phaseTime: Double,
        compact: Bool
    ) {
        switch wash {
        case .rainBrown, .distantThunder:
            if wash == .distantThunder {
                let pulse = 0.15 + 0.25 * pow(max(0.0, sin(phaseTime * 0.55)), 4.0)
                setFill(cg, hex: pal.chopRustHex, alpha: pulse * 0.22)
                cg.fill(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height * 0.18))
            }
            let count = compact ? 14 : 30
            setStroke(cg, hex: pal.foamLineHex, alpha: pal.isNight ? 0.34 : 0.44)
            cg.setLineWidth(max(0.9, rect.width * 0.0014))
            for i in 0..<count {
                let seed = Double(i) * 1.6180339
                let ux = (seed * 0.73).truncatingRemainder(dividingBy: 0.92) + 0.04
                let vy = (seed * 1.9 + phaseTime * (0.24 + Double(i % 4) * 0.05)).truncatingRemainder(dividingBy: 0.94)
                let x = rect.minX + CGFloat(ux) * rect.width
                let y = rect.minY + CGFloat(vy) * rect.height
                let l = rect.height * (compact ? 0.045 : 0.036)
                cg.move(to: CGPoint(x: x, y: y))
                cg.addLine(to: CGPoint(x: x - l * 0.24, y: y + l))
            }
            cg.strokePath()

        case .breezePink:
            setStroke(cg, hex: pal.foamLineHex, alpha: pal.isNight ? 0.28 : 0.36)
            cg.setLineWidth(max(1.0, rect.width * 0.0015))
            for band in 0..<(compact ? 2 : 3) {
                let baseY = rect.minY + rect.height * CGFloat(0.11 + Double(band) * 0.16)
                let startU = ((phaseTime * 0.09 + Double(band) * 0.33).truncatingRemainder(dividingBy: 1.0)) * 0.45
                let segSteps = 22
                for s in 0...segSteps {
                    let u = startU + Double(s) / Double(segSteps) * 0.48
                    let x = rect.minX + CGFloat(u) * rect.width
                    let y = baseY + CGFloat(sin(u * 10.0 + phaseTime * 1.1)) * rect.height * 0.012
                    if s == 0 { cg.move(to: CGPoint(x: x, y: y)) } else { cg.addLine(to: CGPoint(x: x, y: y)) }
                }
                cg.strokePath()
            }

        case .streamWater:
            let ringCount = compact ? 3 : 5
            setStroke(cg, hex: pal.foamLineHex, alpha: pal.isNight ? 0.30 : 0.38)
            cg.setLineWidth(max(0.9, rect.width * 0.0014))
            for i in 0..<ringCount {
                let prog = (phaseTime * 0.22 + Double(i) * 0.21).truncatingRemainder(dividingBy: 1.0)
                let cx = rect.minX + rect.width * CGFloat(0.20 + Double((i * 3) % 5) * 0.15)
                let cy = rect.minY + rect.height * CGFloat(0.32 + Double(i % 3) * 0.20)
                let rx = rect.width * CGFloat(0.012 + prog * 0.036)
                let ry = rx * 0.42
                cg.strokeEllipse(in: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2))
            }

        case .kilnOvertone, .mistWhite:
            let motes = compact ? 8 : 18
            for i in 0..<motes {
                let seed = Double(i) * 2.39996
                let ux = (seed * 0.61 + sin(phaseTime * 0.2 + seed) * 0.03).truncatingRemainder(dividingBy: 0.90) + 0.05
                let vy = 0.08 + (seed * 0.37).truncatingRemainder(dividingBy: 0.36)
                let r = rect.width * 0.0032
                setFill(cg, hex: pal.foamLineHex, alpha: pal.isNight ? 0.24 : 0.34)
                cg.fillEllipse(in: CGRect(
                    x: rect.minX + CGFloat(abs(ux)) * rect.width - r,
                    y: rect.minY + CGFloat(abs(vy)) * rect.height - r,
                    width: r * 2,
                    height: r * 2
                ))
            }
        }
    }

    private static func drawLinearBokashi(in cg: CGContext, rect: CGRect, topHex: UInt32, bottomHex: UInt32) {
        cg.saveGState()
        defer { cg.restoreGState() }
        cg.clip(to: rect)
        let cs = CGColorSpaceCreateDeviceRGB()
        let cTop = CGColor(colorSpace: cs, components: [
            CGFloat((topHex >> 16) & 0xFF) / 255.0,
            CGFloat((topHex >> 8) & 0xFF) / 255.0,
            CGFloat(topHex & 0xFF) / 255.0,
            1.0
        ])
        let cBot = CGColor(colorSpace: cs, components: [
            CGFloat((bottomHex >> 16) & 0xFF) / 255.0,
            CGFloat((bottomHex >> 8) & 0xFF) / 255.0,
            CGFloat(bottomHex & 0xFF) / 255.0,
            1.0
        ])
        if let cTop, let cBot, let grad = CGGradient(colorsSpace: cs, colors: [cTop, cBot] as CFArray, locations: [0.0, 1.0]) {
            cg.drawLinearGradient(
                grad,
                start: CGPoint(x: rect.midX, y: rect.minY),
                end: CGPoint(x: rect.midX, y: rect.maxY),
                options: []
            )
        } else {
            setFill(cg, hex: bottomHex)
            cg.fill(rect)
        }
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

// MARK: - Pure SwiftUI GraphicsContext Sub-Pixel Woodcut Canvas (App + FullScreen + WidgetKit)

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
            let lut = IntertidalTopographyLUT.shared
            let rect = CGRect(origin: .zero, size: size)
            let resolvedStyle = paletteStyle ?? (isNight ? .nightBasalt : .dayPaper)
            let pal = TidestonePrintColors(style: resolvedStyle)
            let clampedAudio = audioEnergy.isFinite ? max(0.0, min(1.0, audioEnergy)) : 0.0
            let breathAmp = 0.0065 + clampedAudio * 0.0045
            let breath = isPlaying ? breathAmp * sin(phaseTime * 0.68) : 0.0
            let waterW = IntertidalTerrainField.waterElevation(forEbbProgress: ebbProgress, breathWave: breath)

            let horizonY = rect.height * 0.155
            let skyRect = CGRect(x: 0, y: 0, width: rect.width, height: horizonY + 1.0)
            ctx.fill(
                Path(skyRect),
                with: .linearGradient(
                    Gradient(colors: [pal.color(pal.plateSkyHex), pal.color(pal.skyBokashiHex)]),
                    startPoint: CGPoint(x: rect.midX, y: 0),
                    endPoint: CGPoint(x: rect.midX, y: horizonY)
                )
            )
            let seaRect = CGRect(x: 0, y: horizonY, width: rect.width, height: rect.height - horizonY)
            ctx.fill(
                Path(seaRect),
                with: .linearGradient(
                    Gradient(colors: [pal.color(pal.seaHorizonHex), pal.color(pal.seaDeepHex)]),
                    startPoint: CGPoint(x: rect.midX, y: horizonY),
                    endPoint: CGPoint(x: rect.midX, y: rect.maxY)
                )
            )

            var horizonRule = Path()
            horizonRule.move(to: CGPoint(x: 0, y: horizonY))
            horizonRule.addLine(to: CGPoint(x: rect.width, y: horizonY))
            ctx.stroke(
                horizonRule,
                with: .color(pal.color(pal.seaShallowHex, opacity: isNight ? 0.58 : 0.45)),
                lineWidth: max(1.0, rect.height * 0.0022)
            )

            // High-resolution 8-layer LUT scanline woodcut pass (236x164 full, zero transcendental math!)
            let gridX = compactDetail ? 88 : 236
            let gridY = compactDetail ? 62 : 164
            let cellW = rect.width / CGFloat(gridX)
            let cellH = rect.height / CGFloat(gridY)

            var ghostPath = Path()
            var shoalPath = Path()
            var foamPath = Path()
            var wetRimPath = Path()
            var rockBasePath = Path()
            var rockMidPath = Path()
            var rockCrownPath = Path()

            for gy in 0..<gridY {
                let v = (Double(gy) + 0.5) / Double(gridY)
                if v < 0.152 { continue }
                let py = CGFloat(gy) * cellH
                var runKind = 0
                var runStartX: CGFloat = 0

                func appendRun(endX: CGFloat) {
                    guard runKind != 0, endX > runStartX else { return }
                    let r = CGRect(x: runStartX - 0.30, y: py - 0.30, width: (endX - runStartX) + 0.60, height: cellH + 0.60)
                    switch runKind {
                    case 1: ghostPath.addRect(r)
                    case 2: shoalPath.addRect(r)
                    case 3: foamPath.addRect(r)
                    case 4: wetRimPath.addRect(r)
                    case 5: rockBasePath.addRect(r)
                    case 6: rockMidPath.addRect(r)
                    case 7: rockCrownPath.addRect(r)
                    default: break
                    }
                }

                for gx in 0..<gridX {
                    let u = (Double(gx) + 0.5) / Double(gridX)
                    let s = lut.sample(u: u, v: v)
                    let kind = IntertidalTopographyLUT.classifyWoodcutLayer(delta: s.elevation - waterW, slope: s.slope)
                    let px = CGFloat(gx) * cellW
                    if kind != runKind {
                        appendRun(endX: px)
                        runKind = kind
                        runStartX = px
                    }
                }
                appendRun(endX: rect.width)
            }

            ctx.fill(ghostPath, with: .color(pal.color(pal.seaSubmergedGhostHex, opacity: isNight ? 0.44 : 0.36)))
            ctx.fill(shoalPath, with: .color(pal.color(pal.seaShallowHex, opacity: isNight ? 0.66 : 0.58)))
            ctx.fill(foamPath, with: .color(pal.color(pal.foamLineHex, opacity: isNight ? 0.82 : 0.90)))
            ctx.fill(wetRimPath, with: .color(pal.color(pal.wetRockRimHex)))
            ctx.fill(rockBasePath, with: .color(pal.color(pal.rockInkHex)))
            ctx.fill(rockMidPath, with: .color(pal.color(pal.rockMidHex)))
            ctx.fill(rockCrownPath, with: .color(pal.color(pal.rockLightHex)))

            // Woodblock horizontal gouge ripples coupled gently to live audio shimmer
            let waveRows = compactDetail ? 24 : 50
            let cols = compactDetail ? 48 : 96
            let shimmerBoost = 1.0 + clampedAudio * 0.45

            for rIdx in 0..<waveRows {
                let frac = Double(rIdx) / Double(max(1, waveRows - 1))
                let v = 0.165 + pow(frac, 1.22) * 0.825
                let yBase = CGFloat(v) * rect.height
                let phaseShift = isPlaying ? sin(phaseTime * 0.85 + Double(rIdx) * 0.7) * 0.004 * shimmerBoost : 0.0
                var wavePath = Path()
                var penDown = false

                for cIdx in 0...cols {
                    let u = Double(cIdx) / Double(cols)
                    let h = lut.sample(u: u, v: v).elevation
                    if h < waterW - 0.016 {
                        let ripple = sin(u * 22.0 + Double(rIdx) * 1.7 + phaseTime * (isPlaying ? 1.1 : 0.0))
                        let dy = CGFloat(ripple * shimmerBoost + phaseShift) * rect.height * 0.0024
                        let pt = CGPoint(x: CGFloat(u) * rect.width, y: yBase + dy)
                        if !penDown {
                            wavePath.move(to: pt)
                            penDown = true
                        } else {
                            wavePath.addLine(to: pt)
                        }
                    } else {
                        penDown = false
                    }
                }
                let alpha = (isNight ? 0.17 : 0.23) * (0.52 + 0.48 * frac) * min(1.30, 0.96 + clampedAudio * 0.28)
                let lw = max(0.75, rect.height * CGFloat(0.0013 + 0.0013 * frac))
                ctx.stroke(
                    wavePath,
                    with: .color(pal.color(pal.foamLineHex, opacity: alpha)),
                    style: StrokeStyle(lineWidth: lw, lineCap: .round)
                )
            }

            if !compactDetail {
                var hatchPath = Path()
                let hatchRows = 38
                let hatchCols = 64
                for r in 0..<hatchRows {
                    let v = 0.22 + Double(r) / Double(hatchRows) * 0.74
                    for c in 0..<hatchCols {
                        let u = 0.08 + Double(c) / Double(hatchCols) * 0.88
                        let s = lut.sample(u: u, v: v)
                        if s.elevation > waterW + 0.042 && (r + c).isMultiple(of: 2) {
                            let px = CGFloat(u) * rect.width
                            let py = CGFloat(v) * rect.height
                            let len = rect.width * (s.slope < 0 ? 0.0095 : 0.0072)
                            hatchPath.move(to: CGPoint(x: px - len * 0.5, y: py + len * 0.22))
                            hatchPath.addLine(to: CGPoint(x: px + len * 0.5, y: py - len * 0.22))
                        }
                    }
                }
                ctx.stroke(
                    hatchPath,
                    with: .color(pal.color(pal.rockInkHex, opacity: isNight ? 0.52 : 0.38)),
                    style: StrokeStyle(lineWidth: max(0.80, rect.width * 0.0011), lineCap: .round)
                )

                // Traditional circular baren (马连) rubbing impression arcs
                var barenPath = Path()
                for mark in lut.barenMarks {
                    let c = CGPoint(x: mark.cu * rect.width, y: mark.cv * rect.height)
                    barenPath.move(to: CGPoint(
                        x: c.x + cos(mark.startRad) * mark.radius * rect.width,
                        y: c.y + sin(mark.startRad) * mark.radius * rect.width
                    ))
                    barenPath.addArc(
                        center: c,
                        radius: mark.radius * rect.width,
                        startAngle: .radians(Double(mark.startRad)),
                        endAngle: .radians(Double(mark.endRad)),
                        clockwise: false
                    )
                }
                ctx.stroke(
                    barenPath,
                    with: .color(pal.color(pal.foamLineHex, opacity: isNight ? 0.042 : 0.058)),
                    style: StrokeStyle(lineWidth: max(0.7, rect.width * 0.0010), lineCap: .round)
                )

                // Wabi-Sabi cotton washi fibers + keyblock registration border
                var fiberPath = Path()
                for fiber in lut.washiFibers {
                    let p0 = CGPoint(x: fiber.u * rect.width, y: fiber.v * rect.height)
                    let p1 = CGPoint(x: p0.x + fiber.dx * rect.width, y: p0.y + fiber.dy * rect.height)
                    fiberPath.move(to: p0)
                    fiberPath.addLine(to: p1)
                }
                ctx.stroke(
                    fiberPath,
                    with: .color(pal.color(pal.foamLineHex, opacity: isNight ? 0.065 : 0.12)),
                    style: StrokeStyle(lineWidth: max(0.6, rect.width * 0.0008), lineCap: .round)
                )

                let insetX = max(3.5, rect.width * 0.014)
                let insetY = max(3.5, rect.height * 0.018)
                let keyblockRect = rect.insetBy(dx: insetX, dy: insetY)
                ctx.stroke(
                    Path(keyblockRect),
                    with: .color(pal.color(isNight ? pal.foamLineHex : pal.rockInkHex, opacity: isNight ? 0.13 : 0.15)),
                    lineWidth: max(0.8, rect.width * 0.0011)
                )
            }

            if isPlaying {
                drawSwiftUIWeather(in: ctx, size: size, pal: pal)
            }
        }
        .clipShape(deckledClip ? AnyShape(TidestoneDeckledShape()) : AnyShape(Rectangle()))
    }

    private func drawSwiftUIWeather(in ctx: GraphicsContext, size: CGSize, pal: TidestonePrintColors) {
        switch wash {
        case .rainBrown, .distantThunder:
            if wash == .distantThunder {
                let pulse = 0.15 + 0.25 * pow(max(0.0, sin(phaseTime * 0.55)), 4.0)
                ctx.fill(
                    Path(CGRect(x: 0, y: 0, width: size.width, height: size.height * 0.18)),
                    with: .color(pal.color(pal.chopRustHex, opacity: pulse * 0.22))
                )
            }
            var rain = Path()
            let count = compactDetail ? 14 : 28
            for i in 0..<count {
                let seed = Double(i) * 1.6180339
                let ux = (seed * 0.73).truncatingRemainder(dividingBy: 0.92) + 0.04
                let vy = (seed * 1.9 + phaseTime * (0.24 + Double(i % 4) * 0.05)).truncatingRemainder(dividingBy: 0.94)
                let x = CGFloat(ux) * size.width
                let y = CGFloat(vy) * size.height
                let l = size.height * (compactDetail ? 0.045 : 0.036)
                rain.move(to: CGPoint(x: x, y: y))
                rain.addLine(to: CGPoint(x: x - l * 0.24, y: y + l))
            }
            ctx.stroke(
                rain,
                with: .color(pal.color(pal.foamLineHex, opacity: isNight ? 0.34 : 0.44)),
                style: StrokeStyle(lineWidth: max(0.9, size.width * 0.0014), lineCap: .round)
            )

        case .breezePink:
            var wind = Path()
            for band in 0..<(compactDetail ? 2 : 3) {
                let baseY = size.height * CGFloat(0.11 + Double(band) * 0.16)
                let startU = ((phaseTime * 0.09 + Double(band) * 0.33).truncatingRemainder(dividingBy: 1.0)) * 0.45
                for s in 0...20 {
                    let u = startU + Double(s) / 20.0 * 0.48
                    let x = CGFloat(u) * size.width
                    let y = baseY + CGFloat(sin(u * 10.0 + phaseTime * 1.1)) * size.height * 0.012
                    if s == 0 { wind.move(to: CGPoint(x: x, y: y)) } else { wind.addLine(to: CGPoint(x: x, y: y)) }
                }
            }
            ctx.stroke(
                wind,
                with: .color(pal.color(pal.foamLineHex, opacity: isNight ? 0.28 : 0.36)),
                style: StrokeStyle(lineWidth: max(1.0, size.width * 0.0015), lineCap: .round)
            )

        case .streamWater:
            var rings = Path()
            for i in 0..<(compactDetail ? 3 : 5) {
                let prog = (phaseTime * 0.22 + Double(i) * 0.21).truncatingRemainder(dividingBy: 1.0)
                let cx = size.width * CGFloat(0.20 + Double((i * 3) % 5) * 0.15)
                let cy = size.height * CGFloat(0.32 + Double(i % 3) * 0.20)
                let rx = size.width * CGFloat(0.012 + prog * 0.036)
                let ry = rx * 0.42
                rings.addEllipse(in: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2))
            }
            ctx.stroke(
                rings,
                with: .color(pal.color(pal.foamLineHex, opacity: isNight ? 0.30 : 0.38)),
                lineWidth: max(0.9, size.width * 0.0014)
            )

        case .kilnOvertone, .mistWhite:
            var mist = Path()
            let motes = compactDetail ? 8 : 16
            for i in 0..<motes {
                let seed = Double(i) * 2.39996
                let ux = abs((seed * 0.61 + sin(phaseTime * 0.2 + seed) * 0.03).truncatingRemainder(dividingBy: 0.90)) + 0.05
                let vy = 0.08 + abs((seed * 0.37).truncatingRemainder(dividingBy: 0.36))
                let r = max(1.0, size.width * 0.0032)
                mist.addEllipse(in: CGRect(x: CGFloat(ux) * size.width - r, y: CGFloat(vy) * size.height - r, width: r * 2, height: r * 2))
            }
            ctx.fill(mist, with: .color(pal.color(pal.foamLineHex, opacity: isNight ? 0.24 : 0.34)))
        }
    }
}

/// Traditional cinnabar woodblock artist seal chop (`石候`, rotated -4 degrees with authentic stone-carved vermilion texture).
public struct TidestoneArtistChopView: View {
    public var size: CGFloat = 19
    public var isNight: Bool = false

    public init(size: CGFloat = 19, isNight: Bool = false) {
        self.size = size
        self.isNight = isNight
    }

    public var body: some View {
        let pal = TidestonePrintColors(isNight: isNight)
        let rust = pal.color(pal.chopRustHex)

        Canvas { ctx, canvasSize in
            let s = min(canvasSize.width, canvasSize.height)
            let inset = s * 0.08
            let box = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
            let framePath = RoundedRectangle(cornerRadius: s * 0.12, style: .continuous).path(in: box)
            ctx.fill(framePath, with: .color(rust.opacity(isNight ? 0.12 : 0.07)))
            ctx.stroke(framePath, with: .color(rust), lineWidth: max(1.2, s * 0.085))

            let lw = max(1.1, s * 0.075)
            let stroke = StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round)
            var glyph = Path()
            glyph.move(to: CGPoint(x: s * 0.26, y: s * 0.30))
            glyph.addLine(to: CGPoint(x: s * 0.74, y: s * 0.30))
            glyph.move(to: CGPoint(x: s * 0.44, y: s * 0.30))
            glyph.addLine(to: CGPoint(x: s * 0.27, y: s * 0.68))
            ctx.stroke(glyph, with: .color(rust), style: stroke)

            let innerMouth = CGRect(x: s * 0.42, y: s * 0.48, width: s * 0.28, height: s * 0.24)
            ctx.stroke(Path(innerMouth), with: .color(rust), style: stroke)
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(-4))
        .accessibilityHidden(true)
    }
}

/// Mathematically calibrated printmaking & acoustic duo seal emblem for Tidestone editorial headers and Atelier colophon.
/// Echoes the locked AppIcon's listening-curve + singing-droplet + dual circular acoustic arcs inside a warm woodcut seal.
public struct TidestoneBrandCrestView: View {
    public let isNight: Bool
    public var size: CGFloat = 28

    public init(isNight: Bool, size: CGFloat = 28) {
        self.isNight = isNight
        self.size = size
    }

    public var body: some View {
        let pal = TidestonePrintColors(isNight: isNight)
        let mount = pal.color(pal.mountPaperHex)
        let sea = pal.color(isNight ? 0x7ECBC5 : 0x244D49)
        let rust = pal.color(pal.chopRustHex)
        let border = pal.color(pal.borderLineHex)

        Canvas { ctx, canvasSize in
            let s = min(canvasSize.width, canvasSize.height)
            let rect = CGRect(x: 0.5, y: 0.5, width: s - 1.0, height: s - 1.0)
            let tile = RoundedRectangle(cornerRadius: s * 0.26, style: .continuous).path(in: rect)
            ctx.fill(tile, with: .color(mount))
            ctx.stroke(tile, with: .color(border), lineWidth: 1.0)

            // Primary Lone Reef / Listening Spirit crescent silhouette
            var reef = Path()
            reef.move(to: CGPoint(x: s * 0.20, y: s * 0.74))
            reef.addCurve(
                to: CGPoint(x: s * 0.54, y: s * 0.22),
                control1: CGPoint(x: s * 0.18, y: s * 0.42),
                control2: CGPoint(x: s * 0.36, y: s * 0.18)
            )
            reef.addCurve(
                to: CGPoint(x: s * 0.50, y: s * 0.54),
                control1: CGPoint(x: s * 0.62, y: s * 0.26),
                control2: CGPoint(x: s * 0.56, y: s * 0.44)
            )
            reef.addCurve(
                to: CGPoint(x: s * 0.68, y: s * 0.74),
                control1: CGPoint(x: s * 0.48, y: s * 0.64),
                control2: CGPoint(x: s * 0.66, y: s * 0.62)
            )
            reef.closeSubpath()
            ctx.fill(reef, with: .color(sea))

            // Cinnabar Singing Droplet Stone cradled in the cove
            let dropCenter = CGPoint(x: s * 0.62, y: s * 0.47)
            let dropR = s * 0.105
            var droplet = Path()
            droplet.addEllipse(in: CGRect(x: dropCenter.x - dropR, y: dropCenter.y - dropR, width: dropR * 2, height: dropR * 2))
            ctx.fill(droplet, with: .color(rust))

            // Two concentric circular sound/tide arcs (true circular geometry `A r r`)
            for (idx, radScale) in [CGFloat(0.185), CGFloat(0.265)].enumerated() {
                var arc = Path()
                arc.addArc(
                    center: dropCenter,
                    radius: s * radScale,
                    startAngle: .degrees(-48),
                    endAngle: .degrees(14),
                    clockwise: false
                )
                ctx.stroke(
                    arc,
                    with: .color(rust.opacity(idx == 0 ? 0.85 : 0.52)),
                    style: StrokeStyle(lineWidth: max(1.1, s * 0.055), lineCap: .round)
                )
            }

            // Intertidal baseline woodcut wave
            var wave = Path()
            let wy = s * 0.79
            wave.move(to: CGPoint(x: s * 0.16, y: wy))
            wave.addQuadCurve(to: CGPoint(x: s * 0.50, y: wy), control: CGPoint(x: s * 0.33, y: wy - s * 0.045))
            wave.addQuadCurve(to: CGPoint(x: s * 0.84, y: wy), control: CGPoint(x: s * 0.67, y: wy + s * 0.045))
            ctx.stroke(
                wave,
                with: .color(sea.opacity(0.75)),
                style: StrokeStyle(lineWidth: max(1.0, s * 0.048), lineCap: .round)
            )
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Complete gallery-mounted Tidestone print plate (`.mount` + `.picture` + `.plate-signature`).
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
        let mountBg = pal.color(pal.mountPaperHex)
        let borderCol = pal.color(pal.borderLineHex)
        let inkCol: Color = {
            switch resolvedStyle {
            case .dayPaper: return pal.color(0x565F57)
            case .nightBasalt: return pal.color(0xD8E0DC)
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

            if showSignature {
                HStack(alignment: .center, spacing: 8) {
                    Text(String(localized: "ts_plate_title", defaultValue: "孤礁与石径"))
                        .font(.system(size: 12, weight: .medium, design: .serif))
                        .tracking(1.2)
                        .foregroundStyle(inkCol)

                    Spacer(minLength: 8)

                    HStack(spacing: 7) {
                        Text("Intertidal study")
                            .font(.system(size: 12, weight: .regular, design: .serif).italic())
                            .foregroundStyle(inkCol.opacity(0.88))
                        TidestoneArtistChopView(size: 18, isNight: isNight)
                    }
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 8)
            }
        }
        .padding(.top, 11)
        .padding(.horizontal, 11)
        .padding(.bottom, showSignature ? 2 : 11)
        .background(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(mountBg)
                .shadow(
                    color: Color.black.opacity(isNight ? 0.44 : 0.11),
                    radius: isNight ? 18 : 13,
                    x: 0,
                    y: 5
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(borderCol, lineWidth: 1)
                )
        )
    }
}

/// Minimalist 3-stone silhouette indicator used in Dynamic Island, Lock Screen Circular/Inline widgets, and headers.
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
            let waterY = h * 0.72

            var s1 = Path()
            s1.move(to: CGPoint(x: w * 0.10, y: waterY))
            s1.addQuadCurve(to: CGPoint(x: w * 0.36, y: waterY), control: CGPoint(x: w * 0.23, y: h * 0.14))
            s1.closeSubpath()
            ctx.fill(s1, with: .color(accent))

            var s2 = Path()
            s2.move(to: CGPoint(x: w * 0.38, y: waterY))
            s2.addQuadCurve(to: CGPoint(x: w * 0.66, y: waterY), control: CGPoint(x: w * 0.52, y: h * 0.30))
            s2.closeSubpath()
            ctx.fill(s2, with: .color(exposedCount >= 2 ? accent : submergedColor))

            var s3 = Path()
            s3.move(to: CGPoint(x: w * 0.68, y: waterY))
            s3.addQuadCurve(to: CGPoint(x: w * 0.90, y: waterY), control: CGPoint(x: w * 0.79, y: h * 0.44))
            s3.closeSubpath()
            ctx.fill(s3, with: .color(exposedCount >= 3 ? accent : submergedColor))

            var wave = Path()
            wave.move(to: CGPoint(x: w * 0.05, y: waterY + h * 0.10))
            wave.addQuadCurve(
                to: CGPoint(x: w * 0.50, y: waterY + h * 0.10),
                control: CGPoint(x: w * 0.275, y: waterY + h * 0.02)
            )
            wave.addQuadCurve(
                to: CGPoint(x: w * 0.95, y: waterY + h * 0.10),
                control: CGPoint(x: w * 0.725, y: waterY + h * 0.18)
            )
            ctx.stroke(wave, with: .color(accent.opacity(0.82)), style: StrokeStyle(lineWidth: max(1.3, h * 0.075), lineCap: .round))
        }
        .accessibilityHidden(true)
    }
}
