import SwiftUI

/// Bespoke minimalist printmaking & kiln symbol primitives rendered directly with 1.5px SwiftUI vector paths (zero emojis).
public enum ChimmoCraftSymbol: String, CaseIterable, Sendable {
    case soundLibrary
    case nightLampHalo
    case humWave
    case appearanceDial
    case cardSeal
    case sleepTimer
    case frissonSeed
    case washDroplet
    case speakerHeadphones
    case tidestoneReef
    case fullScreenFrame
    case tideRuler
    case readingGuide
    case pomodoroCycle
}

public struct ChimmoCraftMark: View {
    public let symbol: ChimmoCraftSymbol
    public var color: Color
    public var secondaryColor: Color?

    public init(_ symbol: ChimmoCraftSymbol, color: Color, secondaryColor: Color? = nil) {
        self.symbol = symbol
        self.color = color
        self.secondaryColor = secondaryColor
    }

    public var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let s = min(w, h)
            let cx = w * 0.5
            let cy = h * 0.5
            let lw = max(1.4, s * 0.085)
            let style = StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round)
            let accent = secondaryColor ?? color.opacity(0.45)

            switch symbol {
            case .soundLibrary:
                let box = s * 0.305
                let gap = s * 0.075
                let rects = [
                    CGRect(x: cx - box - gap * 0.5, y: cy - box - gap * 0.5, width: box, height: box),
                    CGRect(x: cx + gap * 0.5, y: cy - box - gap * 0.5, width: box, height: box),
                    CGRect(x: cx - box - gap * 0.5, y: cy + gap * 0.5, width: box, height: box),
                    CGRect(x: cx + gap * 0.5, y: cy + gap * 0.5, width: box, height: box)
                ]
                for (idx, r) in rects.enumerated() {
                    let p = RoundedRectangle(cornerRadius: s * 0.09, style: .continuous).path(in: r)
                    if idx == 0 {
                        ctx.fill(p, with: .color(color))
                        let glaze = RoundedRectangle(cornerRadius: s * 0.07, style: .continuous)
                            .path(in: CGRect(x: r.minX + r.width * 0.14, y: r.minY + r.height * 0.12, width: r.width * 0.72, height: r.height * 0.30))
                        ctx.fill(glaze, with: .color(Color.white.opacity(0.24)))
                    } else {
                        if idx == 3 {
                            ctx.fill(p, with: .color(accent.opacity(0.24)))
                        }
                        ctx.stroke(p, with: .color(idx == 3 ? accent : color), style: style)
                    }
                }

            case .nightLampHalo:
                let glowR = s * 0.44
                ctx.fill(
                    Path(ellipseIn: CGRect(x: cx - glowR, y: cy - glowR, width: glowR * 2, height: glowR * 2)),
                    with: .radialGradient(
                        Gradient(colors: [color.opacity(0.20), Color.clear]),
                        center: CGPoint(x: cx, y: cy),
                        startRadius: s * 0.04,
                        endRadius: glowR
                    )
                )
                let r = s * 0.30
                var moon = Path()
                let top = CGPoint(x: cx + r * 0.28, y: cy - r * 0.88)
                let bot = CGPoint(x: cx + r * 0.28, y: cy + r * 0.88)
                moon.move(to: top)
                moon.addCurve(to: bot, control1: CGPoint(x: cx - r * 1.05, y: cy - r * 0.45), control2: CGPoint(x: cx - r * 1.05, y: cy + r * 0.45))
                moon.addCurve(to: top, control1: CGPoint(x: cx - r * 0.18, y: cy + r * 0.35), control2: CGPoint(x: cx - r * 0.18, y: cy - r * 0.35))
                moon.closeSubpath()
                ctx.fill(
                    moon,
                    with: .linearGradient(
                        Gradient(colors: [color, color.opacity(0.84)]),
                        startPoint: CGPoint(x: cx - r, y: cy - r),
                        endPoint: CGPoint(x: cx + r, y: cy + r)
                    )
                )
                let haloR = s * 0.42
                ctx.stroke(
                    Path(ellipseIn: CGRect(x: cx - haloR, y: cy - haloR, width: haloR * 2, height: haloR * 2)),
                    with: .color(accent),
                    style: StrokeStyle(lineWidth: lw * 0.78, lineCap: .round, dash: [lw * 1.6, lw * 2.2])
                )

            case .humWave:
                var wave = Path()
                let steps = 24
                for idx in 0...steps {
                    let u = CGFloat(idx) / CGFloat(steps)
                    let x = cx - s * 0.38 + u * s * 0.76
                    let env = sin(u * .pi)
                    let y = cy - sin(u * .pi * 2.5) * s * 0.24 * env
                    if idx == 0 { wave.move(to: CGPoint(x: x, y: y)) } else { wave.addLine(to: CGPoint(x: x, y: y)) }
                }
                ctx.stroke(wave, with: .color(color.opacity(0.22)), style: StrokeStyle(lineWidth: lw * 2.1, lineCap: .round, lineJoin: .round))
                ctx.stroke(wave, with: .color(color), style: style)
                let dotR = s * 0.085
                ctx.fill(Path(ellipseIn: CGRect(x: cx - dotR, y: cy - dotR, width: dotR * 2, height: dotR * 2)), with: .color(accent))

            case .appearanceDial:
                let r = s * 0.34
                let rect = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
                ctx.fill(Path(ellipseIn: rect), with: .color(accent.opacity(0.18)))
                var half = Path()
                half.addArc(center: CGPoint(x: cx, y: cy), radius: r, startAngle: .degrees(90), endAngle: .degrees(270), clockwise: false)
                half.closeSubpath()
                ctx.fill(half, with: .color(color))
                ctx.stroke(Path(ellipseIn: rect), with: .color(color), style: style)

            case .cardSeal:
                let rect = CGRect(x: cx - s * 0.30, y: cy - s * 0.36, width: s * 0.60, height: s * 0.72)
                let cardPath = RoundedRectangle(cornerRadius: s * 0.10, style: .continuous).path(in: rect)
                ctx.fill(cardPath, with: .color(accent.opacity(0.14)))
                ctx.stroke(cardPath, with: .color(color), style: style)
                let orbR = s * 0.135
                let orbRect = CGRect(x: cx - orbR, y: cy - orbR - s * 0.045, width: orbR * 2, height: orbR * 2)
                ctx.fill(
                    Path(ellipseIn: orbRect),
                    with: .radialGradient(
                        Gradient(colors: [color.opacity(0.82), accent]),
                        center: CGPoint(x: cx - orbR * 0.32, y: cy - s * 0.045 - orbR * 0.32),
                        startRadius: 0.5,
                        endRadius: orbR * 1.25
                    )
                )
                var line = Path()
                line.move(to: CGPoint(x: cx - s * 0.16, y: cy + s * 0.19))
                line.addLine(to: CGPoint(x: cx + s * 0.16, y: cy + s * 0.19))
                ctx.stroke(line, with: .color(color), style: style)

            case .sleepTimer:
                let r = s * 0.34
                let dialRect = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
                ctx.fill(Path(ellipseIn: dialRect), with: .color(accent.opacity(0.16)))
                ctx.stroke(Path(ellipseIn: dialRect), with: .color(color), style: style)
                var hand = Path()
                hand.move(to: CGPoint(x: cx, y: cy - r * 0.54))
                hand.addLine(to: CGPoint(x: cx, y: cy))
                hand.addLine(to: CGPoint(x: cx + r * 0.42, y: cy + r * 0.22))
                ctx.stroke(hand, with: .color(color), style: style)
                let hubR = max(0.9, s * 0.055)
                ctx.fill(Path(ellipseIn: CGRect(x: cx - hubR, y: cy - hubR, width: hubR * 2, height: hubR * 2)), with: .color(color))

            case .frissonSeed:
                for idx in 0..<4 {
                    let angle = CGFloat(idx) * .pi * 0.5
                    let px = cx + cos(angle) * s * 0.18
                    let py = cy + sin(angle) * s * 0.18
                    let pr = s * 0.155
                    let petalCol = idx.isMultiple(of: 2) ? color : accent
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: px - pr, y: py - pr, width: pr * 2, height: pr * 2)),
                        with: .radialGradient(
                            Gradient(colors: [petalCol, petalCol.opacity(0.76)]),
                            center: CGPoint(x: px - pr * 0.28, y: py - pr * 0.28),
                            startRadius: 0.5,
                            endRadius: pr * 1.25
                        )
                    )
                }
                let cr = s * 0.105
                ctx.fill(
                    Path(ellipseIn: CGRect(x: cx - cr, y: cy - cr, width: cr * 2, height: cr * 2)),
                    with: .radialGradient(
                        Gradient(colors: [Color.white.opacity(0.55), color]),
                        center: CGPoint(x: cx - cr * 0.30, y: cy - cr * 0.30),
                        startRadius: 0.4,
                        endRadius: cr * 1.2
                    )
                )

            case .washDroplet:
                var drop = Path()
                drop.move(to: CGPoint(x: cx, y: cy - s * 0.36))
                drop.addCurve(
                    to: CGPoint(x: cx + s * 0.25, y: cy + s * 0.10),
                    control1: CGPoint(x: cx + s * 0.14, y: cy - s * 0.14),
                    control2: CGPoint(x: cx + s * 0.25, y: cy - s * 0.02)
                )
                drop.addArc(
                    center: CGPoint(x: cx, y: cy + s * 0.10),
                    radius: s * 0.25,
                    startAngle: .degrees(0),
                    endAngle: .degrees(180),
                    clockwise: false
                )
                drop.addCurve(
                    to: CGPoint(x: cx, y: cy - s * 0.36),
                    control1: CGPoint(x: cx - s * 0.25, y: cy - s * 0.02),
                    control2: CGPoint(x: cx - s * 0.14, y: cy - s * 0.14)
                )
                drop.closeSubpath()
                ctx.fill(
                    drop,
                    with: .linearGradient(
                        Gradient(colors: [accent.opacity(0.65), accent]),
                        startPoint: CGPoint(x: cx, y: cy - s * 0.36),
                        endPoint: CGPoint(x: cx, y: cy + s * 0.35)
                    )
                )
                ctx.stroke(drop, with: .color(color), style: style)
                let hlR = s * 0.045
                ctx.fill(
                    Path(ellipseIn: CGRect(x: cx - s * 0.08 - hlR, y: cy + s * 0.04 - hlR, width: hlR * 1.8, height: hlR * 2.4)),
                    with: .color(Color.white.opacity(0.50))
                )
                var ripple = Path()
                ripple.move(to: CGPoint(x: cx - s * 0.32, y: cy + s * 0.38))
                ripple.addQuadCurve(
                    to: CGPoint(x: cx + s * 0.32, y: cy + s * 0.38),
                    control: CGPoint(x: cx, y: cy + s * 0.30)
                )
                ctx.stroke(ripple, with: .color(color), style: style)

            case .speakerHeadphones:
                var arch = Path()
                arch.addArc(center: CGPoint(x: cx, y: cy + s * 0.04), radius: s * 0.30, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
                ctx.stroke(arch, with: .color(color), style: style)
                let cupW = s * 0.16
                let cupH = s * 0.28
                let leftRect = CGRect(x: cx - s * 0.36, y: cy - s * 0.02, width: cupW, height: cupH)
                let rightRect = CGRect(x: cx + s * 0.20, y: cy - s * 0.02, width: cupW, height: cupH)
                let leftCup = RoundedRectangle(cornerRadius: s * 0.06, style: .continuous).path(in: leftRect)
                let rightCup = RoundedRectangle(cornerRadius: s * 0.06, style: .continuous).path(in: rightRect)
                ctx.fill(leftCup, with: .color(color))
                ctx.fill(rightCup, with: .color(color))

            case .tidestoneReef:
                var reef = Path()
                reef.move(to: CGPoint(x: cx - s * 0.34, y: cy + s * 0.08))
                reef.addQuadCurve(
                    to: CGPoint(x: cx + s * 0.10, y: cy + s * 0.08),
                    control: CGPoint(x: cx - s * 0.13, y: cy - s * 0.42)
                )
                reef.closeSubpath()
                ctx.fill(
                    reef,
                    with: .linearGradient(
                        Gradient(colors: [color, color.opacity(0.78)]),
                        startPoint: CGPoint(x: cx - s * 0.13, y: cy - s * 0.28),
                        endPoint: CGPoint(x: cx - s * 0.13, y: cy + s * 0.08)
                    )
                )

                var smallStone = Path()
                smallStone.move(to: CGPoint(x: cx + s * 0.08, y: cy + s * 0.08))
                smallStone.addQuadCurve(
                    to: CGPoint(x: cx + s * 0.36, y: cy + s * 0.08),
                    control: CGPoint(x: cx + s * 0.22, y: cy - s * 0.18)
                )
                smallStone.closeSubpath()
                ctx.fill(smallStone, with: .color(accent))

                for row in 0..<2 {
                    let wy = cy + s * (0.20 + CGFloat(row) * 0.14)
                    var wave = Path()
                    wave.move(to: CGPoint(x: cx - s * 0.38, y: wy))
                    wave.addQuadCurve(to: CGPoint(x: cx, y: wy), control: CGPoint(x: cx - s * 0.19, y: wy - s * 0.06))
                    wave.addQuadCurve(to: CGPoint(x: cx + s * 0.38, y: wy), control: CGPoint(x: cx + s * 0.19, y: wy + s * 0.06))
                    ctx.stroke(wave, with: .color(row == 0 ? color : color.opacity(0.72)), style: style)
                }

            case .fullScreenFrame:
                let d = s * 0.34
                let arm = s * 0.165
                var corners = Path()
                for (sx, sy) in [(-1.0, -1.0), (1.0, -1.0), (-1.0, 1.0), (1.0, 1.0)] {
                    let px = cx + CGFloat(sx) * d
                    let py = cy + CGFloat(sy) * d
                    corners.move(to: CGPoint(x: px, y: py - CGFloat(sy) * arm))
                    corners.addLine(to: CGPoint(x: px, y: py))
                    corners.addLine(to: CGPoint(x: px - CGFloat(sx) * arm, y: py))
                }
                ctx.stroke(corners, with: .color(color), style: style)
                let beadR = max(0.85, s * 0.065)
                ctx.fill(
                    Path(ellipseIn: CGRect(x: cx - beadR, y: cy - beadR, width: beadR * 2, height: beadR * 2)),
                    with: .color(accent)
                )

            case .tideRuler:
                var base = Path()
                base.move(to: CGPoint(x: cx - s * 0.38, y: cy + s * 0.16))
                base.addLine(to: CGPoint(x: cx + s * 0.38, y: cy + s * 0.16))
                for idx in 0...4 {
                    let tx = cx - s * 0.32 + CGFloat(idx) * s * 0.16
                    let th = idx.isMultiple(of: 2) ? s * 0.24 : s * 0.13
                    base.move(to: CGPoint(x: tx, y: cy + s * 0.16))
                    base.addLine(to: CGPoint(x: tx, y: cy + s * 0.16 - th))
                }
                ctx.stroke(base, with: .color(color), style: style)
                var pointer = Path()
                pointer.move(to: CGPoint(x: cx - s * 0.085, y: cy - s * 0.28))
                pointer.addLine(to: CGPoint(x: cx + s * 0.085, y: cy - s * 0.28))
                pointer.addLine(to: CGPoint(x: cx, y: cy - s * 0.12))
                pointer.closeSubpath()
                ctx.fill(pointer, with: .color(accent))

            case .readingGuide:
                var pages = Path()
                pages.move(to: CGPoint(x: cx, y: cy - s * 0.24))
                pages.addQuadCurve(to: CGPoint(x: cx - s * 0.36, y: cy - s * 0.20), control: CGPoint(x: cx - s * 0.18, y: cy - s * 0.30))
                pages.addLine(to: CGPoint(x: cx - s * 0.36, y: cy + s * 0.24))
                pages.addQuadCurve(to: CGPoint(x: cx, y: cy + s * 0.28), control: CGPoint(x: cx - s * 0.18, y: cy + s * 0.20))
                pages.addQuadCurve(to: CGPoint(x: cx + s * 0.36, y: cy + s * 0.24), control: CGPoint(x: cx + s * 0.18, y: cy + s * 0.20))
                pages.addLine(to: CGPoint(x: cx + s * 0.36, y: cy - s * 0.20))
                pages.addQuadCurve(to: CGPoint(x: cx, y: cy - s * 0.24), control: CGPoint(x: cx + s * 0.18, y: cy - s * 0.30))
                pages.closeSubpath()
                ctx.fill(pages, with: .color(accent.opacity(0.16)))

                var book = Path()
                book.move(to: CGPoint(x: cx, y: cy - s * 0.26))
                book.addLine(to: CGPoint(x: cx, y: cy + s * 0.28))
                book.move(to: CGPoint(x: cx, y: cy - s * 0.24))
                book.addQuadCurve(to: CGPoint(x: cx - s * 0.36, y: cy - s * 0.20), control: CGPoint(x: cx - s * 0.18, y: cy - s * 0.30))
                book.addLine(to: CGPoint(x: cx - s * 0.36, y: cy + s * 0.24))
                book.addQuadCurve(to: CGPoint(x: cx, y: cy + s * 0.28), control: CGPoint(x: cx - s * 0.18, y: cy + s * 0.20))
                book.move(to: CGPoint(x: cx, y: cy - s * 0.24))
                book.addQuadCurve(to: CGPoint(x: cx + s * 0.36, y: cy - s * 0.20), control: CGPoint(x: cx + s * 0.18, y: cy - s * 0.30))
                book.addLine(to: CGPoint(x: cx + s * 0.36, y: cy + s * 0.24))
                book.addQuadCurve(to: CGPoint(x: cx, y: cy + s * 0.28), control: CGPoint(x: cx + s * 0.18, y: cy + s * 0.20))
                ctx.stroke(book, with: .color(color), style: style)

            case .pomodoroCycle:
                let r = s * 0.32
                var ebbArc = Path()
                ebbArc.addArc(center: CGPoint(x: cx, y: cy), radius: r, startAngle: .degrees(-150), endAngle: .degrees(-20), clockwise: false)
                ctx.stroke(ebbArc, with: .color(color), style: style)
                var floodArc = Path()
                floodArc.addArc(center: CGPoint(x: cx, y: cy), radius: r, startAngle: .degrees(30), endAngle: .degrees(160), clockwise: false)
                ctx.stroke(floodArc, with: .color(accent), style: style)
                let tipR = max(0.95, lw * 0.72)
                let tip1 = CGPoint(x: cx + cos(-20.0 * .pi / 180.0) * r, y: cy + sin(-20.0 * .pi / 180.0) * r)
                let tip2 = CGPoint(x: cx + cos(160.0 * .pi / 180.0) * r, y: cy + sin(160.0 * .pi / 180.0) * r)
                ctx.fill(Path(ellipseIn: CGRect(x: tip1.x - tipR, y: tip1.y - tipR, width: tipR * 2, height: tipR * 2)), with: .color(color))
                ctx.fill(Path(ellipseIn: CGRect(x: tip2.x - tipR, y: tip2.y - tipR, width: tipR * 2, height: tipR * 2)), with: .color(accent))
            }
        }
        .accessibilityHidden(true)
    }
}

/// System Increase Contrast & Reduce Transparency clarity helper.
public enum StorybookSurfaceClarityPolicy: Sendable {
    public static func showsTranslucentTintWash(reduceTransparency: Bool) -> Bool {
        !reduceTransparency
    }

    public static func borderLineWidth(isActive: Bool, reduceTransparency: Bool, increasedContrast: Bool) -> CGFloat {
        if increasedContrast {
            return isActive ? 2.2 : 1.75
        }
        if reduceTransparency {
            return isActive ? 1.8 : 1.25
        }
        return isActive ? 1.5 : 1.1
    }

    public static func subtleBorderOpacity(isNight: Bool, reduceTransparency: Bool, increasedContrast: Bool) -> Double {
        if increasedContrast {
            return isNight ? 0.42 : 0.34
        }
        if reduceTransparency {
            return isNight ? 0.24 : 0.20
        }
        return isNight ? 0.18 : 0.14
    }
}

/// Pure VoiceOver spatial tide descriptor, milestone stepper, and Dynamic Type AX1-AX5 layout policy.
public enum TidestoneAccessibilityDescriptor: Sendable {
    public static let spatialMilestones: [Double] = [0.0, 0.50, 0.90]

    public static func spatialTideAnnouncement(
        ebbProgress: Double,
        exposedStoneCount: Int,
        stageHeadline: String,
        readingDescription: String,
        soundTitle: String,
        remainingLabel: String? = nil,
        showRemaining: Bool = false,
        luminancePercent: Int? = nil
    ) -> String {
        let clamped = ebbProgress.isFinite ? max(0.0, min(1.0, ebbProgress)) : 0.0
        let pct = Int((clamped * 100.0).rounded())
        let stones = max(1, min(3, exposedStoneCount))

        var parts: [String] = [
            "\(stageHeadline) \(pct)%",
            "\(stones)/3",
            readingDescription
        ]
        if !soundTitle.isEmpty {
            parts.append(soundTitle)
        }
        if showRemaining, let remainingLabel, !remainingLabel.isEmpty {
            parts.append(remainingLabel)
        }
        if let luminancePercent {
            let clampedLum = max(15, min(100, luminancePercent))
            parts.append("\(clampedLum)%")
        }
        return parts.joined(separator: "，")
    }

    public static func nextMilestoneProgress(from current: Double, forward: Bool) -> Double {
        let clamped = current.isFinite ? max(0.0, min(1.0, current)) : 0.0
        if forward {
            for m in spatialMilestones where m > clamped + 0.04 {
                return m
            }
            return spatialMilestones.last ?? 0.90
        } else {
            for m in spatialMilestones.reversed() where m < clamped - 0.04 {
                return m
            }
            return spatialMilestones.first ?? 0.0
        }
    }

    public static func usesStackedAccessibilityLayout(for size: DynamicTypeSize) -> Bool {
        size.isAccessibilitySize
    }

    public static func naturalPebbleColumnCount(for size: DynamicTypeSize) -> Int {
        if size >= .accessibility3 {
            return 2
        }
        if size >= .xxLarge {
            return 3
        }
        return 6
    }
}

/// Nested radius scale descending cleanly from stage to tile.
public enum ChimmoRadius {
    public static let stage: CGFloat = 24
    public static let card: CGFloat = 18
    public static let inner: CGFloat = 14
    public static let tile: CGFloat = 12
    public static let chip: CGFloat = 10
}

public enum ChimmoAffordance {
    public static let minHitTarget: CGFloat = 44
}

/// Emotional Dual-Voice Typography & Spacing System benchmarked to (Not Boring) Weather, Loóna, Portal, Tide, and Things 3:
/// - Voice 1 (`poetic`, warm `.serif`, < 15% of UI): Reserved strictly for poetic skylight verses, brand wordmark, hero invitations, and artwork signatures.
/// - Voice 2 (`title` / `control` / `metric`, warm `.rounded`, ~65% of UI): Soft, pillowy, approachable human terminals for buttons, weather pebbles, mode switches, section titles, and monospaced timers.
/// - Voice 3 (`body` / `caption`, breathable `.default` sans, ~20% of UI): Comfortable long-form companion notes, composer insights, and disclosures.
public enum ChimmoTypography {
    public static let sectionTracking: CGFloat = 0.20
    public static let titleTracking: CGFloat = 0.15
    public static let poeticTracking: CGFloat = 0.75
    public static let controlTracking: CGFloat = 0.12
    public static let bodyLineSpacing: CGFloat = 4.6
    public static let rowVerticalPadding: CGFloat = 14.0
    public static let sectionVerticalSpacing: CGFloat = 28.0

    public static func poetic(_ style: Font.TextStyle = .subheadline, weight: Font.Weight = .medium) -> Font {
        .system(style, design: .serif).weight(weight)
    }

    public static func poeticFixed(size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    public static func title(_ style: Font.TextStyle = .headline, weight: Font.Weight = .semibold) -> Font {
        .system(style, design: .rounded).weight(weight)
    }

    public static func titleFixed(size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    public static func control(_ style: Font.TextStyle = .subheadline, weight: Font.Weight = .semibold) -> Font {
        .system(style, design: .rounded).weight(weight)
    }

    public static func controlFixed(size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    public static func metric(_ style: Font.TextStyle = .caption, weight: Font.Weight = .semibold) -> Font {
        .system(style, design: .rounded).weight(weight).monospacedDigit()
    }

    public static func metricFixed(size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .rounded).monospacedDigit()
    }

    public static func body(_ style: Font.TextStyle = .subheadline, weight: Font.Weight = .regular) -> Font {
        .system(style, design: .default).weight(weight)
    }

    public static func caption(_ style: Font.TextStyle = .caption, weight: Font.Weight = .regular) -> Font {
        .system(style, design: .default).weight(weight)
    }
}

/// Tactile micro-scale and vertical depression feedback honoring Reduce Motion.
public struct StorybookTactileButtonStyle: ButtonStyle {
    public var sinkY: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(sinkY: CGFloat = 1.6) {
        self.sinkY = sinkY
    }

    public func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed && !reduceMotion
        configuration.label
            .offset(y: pressed ? sinkY : 0)
            .scaleEffect(pressed ? 0.972 : 1.0)
            .opacity(configuration.isPressed && reduceMotion ? 0.78 : 1.0)
            .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.66), value: configuration.isPressed)
    }
}

/// Minimal Mint-Celadon 3D sculpted porcelain dome bead accent for editorial section anchors.
public struct ChimmoResonanceBead: View {
    public var size: CGFloat
    public var isNight: Bool
    public var tint: Color?

    public init(size: CGFloat = 9, isNight: Bool = false, tint: Color? = nil) {
        self.size = size
        self.isNight = isNight
        self.tint = tint
    }

    public var body: some View {
        let beadTheme = ChimmoPalette(isNight: isNight)
        let core = tint ?? beadTheme.celadonAccent
        let domeInset = size * 0.18

        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            core.opacity(isNight ? 0.34 : 0.22),
                            core.opacity(0.0)
                        ],
                        center: .center,
                        startRadius: size * 0.18,
                        endRadius: size * 0.56
                    )
                )

            Circle()
                .fill(
                    RadialGradient(
                        stops: [
                            .init(color: Color.white.opacity(isNight ? 0.72 : 0.85), location: 0.0),
                            .init(color: core, location: 0.42),
                            .init(color: core.opacity(isNight ? 0.72 : 0.88), location: 1.0)
                        ],
                        center: UnitPoint(x: 0.32, y: 0.28),
                        startRadius: 0.2,
                        endRadius: max(2.0, (size - domeInset * 2) * 0.72)
                    )
                )
                .overlay(
                    Circle()
                        .strokeBorder(
                            Color.white.opacity(isNight ? 0.24 : 0.42),
                            lineWidth: 0.5
                        )
                )
                .padding(domeInset)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Unified section heading using soft rounded humanist title typography with VoiceOver `.isHeader` semantics and AX1-AX5 flow.
public struct ChimmoSectionTitle: View {
    public let title: String
    public var detail: String?
    public var isNight: Bool
    public var tint: Color?
    @Environment(\.dynamicTypeSize) private var type

    public init(
        title: String,
        detail: String? = nil,
        isNight: Bool = false,
        tint: Color? = nil
    ) {
        self.title = title
        self.detail = detail
        self.isNight = isNight
        self.tint = tint
    }

    public var body: some View {
        let sectionTheme = ChimmoPalette(isNight: isNight)
        Group {
            if type.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .center, spacing: 9) {
                        ChimmoResonanceBead(size: 10, isNight: isNight, tint: tint)
                        Text(title)
                            .font(ChimmoTypography.title(.headline, weight: .bold))
                            .tracking(ChimmoTypography.sectionTracking)
                            .foregroundStyle(sectionTheme.primaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let detail, !detail.isEmpty {
                        Text(detail)
                            .font(ChimmoTypography.caption(.caption, weight: .medium))
                            .foregroundStyle(sectionTheme.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.leading, 19)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: 9) {
                        ChimmoResonanceBead(size: 10, isNight: isNight, tint: tint)
                        Text(title)
                            .font(ChimmoTypography.title(.headline, weight: .bold))
                            .tracking(ChimmoTypography.sectionTracking)
                            .foregroundStyle(sectionTheme.primaryInk)
                            .fixedSize(horizontal: true, vertical: false)
                        Spacer(minLength: 10)
                        if let detail, !detail.isEmpty {
                            Text(detail)
                                .font(ChimmoTypography.caption(.caption, weight: .medium))
                                .foregroundStyle(sectionTheme.secondaryInk)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .center, spacing: 9) {
                            ChimmoResonanceBead(size: 10, isNight: isNight, tint: tint)
                            Text(title)
                                .font(ChimmoTypography.title(.headline, weight: .bold))
                                .tracking(ChimmoTypography.sectionTracking)
                                .foregroundStyle(sectionTheme.primaryInk)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if let detail, !detail.isEmpty {
                            Text(detail)
                                .font(ChimmoTypography.caption(.caption, weight: .medium))
                                .foregroundStyle(sectionTheme.secondaryInk)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.leading, 19)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(.horizontal, 2)
        .padding(.bottom, 2)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Flow wrapping chip layout clamped cleanly inside available parent width.
public struct ChimmoFlowRow: Layout {
    public var spacing: CGFloat
    public var lineSpacing: CGFloat

    public init(spacing: CGFloat = 8, lineSpacing: CGFloat = 8) {
        self.spacing = spacing
        self.lineSpacing = lineSpacing
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rawWidth = proposal.width ?? .infinity
        let maxW = rawWidth.isFinite ? max(1, rawWidth) : 340
        var rowW: CGFloat = 0
        var rowH: CGFloat = 0
        var totalH: CGFloat = 0
        var maxUsedW: CGFloat = 0

        for subview in subviews {
            let ideal = subview.sizeThatFits(ProposedViewSize(width: maxW, height: nil))
            let cappedW = min(maxW, ideal.width)
            let s = CGSize(width: cappedW, height: ideal.height)
            if rowW > 0 && rowW + spacing + s.width > maxW {
                totalH += rowH + lineSpacing
                maxUsedW = max(maxUsedW, rowW)
                rowW = s.width
                rowH = s.height
            } else {
                rowW = (rowW == 0) ? s.width : (rowW + spacing + s.width)
                rowH = max(rowH, s.height)
            }
        }
        totalH += rowH
        maxUsedW = max(maxUsedW, rowW)
        return CGSize(width: proposal.width ?? maxUsedW, height: max(0, totalH))
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let maxW = max(1, bounds.width)
        var x = bounds.minX
        var y = bounds.minY
        var rowH: CGFloat = 0

        for subview in subviews {
            let ideal = subview.sizeThatFits(ProposedViewSize(width: maxW, height: nil))
            let cappedW = min(maxW, ideal.width)
            let s = CGSize(width: cappedW, height: ideal.height)
            if x > bounds.minX && (x - bounds.minX) + s.width > maxW {
                x = bounds.minX
                y += rowH + lineSpacing
                rowH = 0
            }
            subview.place(
                at: CGPoint(x: x, y: y),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: s.width, height: s.height)
            )
            x += s.width + spacing
            rowH = max(rowH, s.height)
        }
    }
}

/// Editorial Mint-Celadon porcelain & nocturnal kiln basalt card modifier with layered elevation and top-edge specular glaze.
public struct ChimmoAtelierCardModifier: ViewModifier {
    public let palette: ChimmoPalette
    public var radius: CGFloat
    public var tint: Color?

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    public init(palette: ChimmoPalette, radius: CGFloat = ChimmoRadius.card, tint: Color? = nil) {
        self.palette = palette
        self.radius = radius
        self.tint = tint
    }

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let dark = palette.isNight
        let increased = (contrast == .increased)
        let showsGlaze = StorybookSurfaceClarityPolicy.showsTranslucentTintWash(reduceTransparency: reduceTransparency)
        let borderOpacity = StorybookSurfaceClarityPolicy.subtleBorderOpacity(
            isNight: dark,
            reduceTransparency: reduceTransparency,
            increasedContrast: increased
        )
        let borderWidth = StorybookSurfaceClarityPolicy.borderLineWidth(
            isActive: false,
            reduceTransparency: reduceTransparency,
            increasedContrast: increased
        )
        let contactShadow = palette.elevationShadow(dayOpacity: 0.055, nightOpacity: 0.34)
        let ambientShadow = palette.elevationShadow(dayOpacity: 0.048, nightOpacity: 0.24)

        content
            .background {
                shape
                    .fill(palette.cardSurface)
                    .overlay {
                        if showsGlaze {
                            shape.fill(
                                LinearGradient(
                                    stops: [
                                        .init(color: Color.white.opacity(dark ? 0.055 : 0.72), location: 0.0),
                                        .init(color: Color.clear, location: 0.38),
                                        .init(color: (tint ?? palette.celadonAccent).opacity(dark ? 0.05 : 0.025), location: 1.0)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        }
                    }
                    .overlay {
                        if let tint, showsGlaze {
                            shape.fill(tint.opacity(dark ? 0.11 : 0.05))
                        }
                    }
                    .shadow(color: contactShadow, radius: dark ? 2.2 : 1.5, x: 0, y: 1.0)
                    .shadow(color: ambientShadow, radius: dark ? 14 : 11, x: 0, y: dark ? 5.5 : 4.2)
                    .overlay {
                        if showsGlaze && !increased {
                            shape
                                .inset(by: 0.65)
                                .strokeBorder(
                                    LinearGradient(
                                        stops: [
                                            .init(color: Color.white.opacity(dark ? 0.16 : 0.88), location: 0.0),
                                            .init(color: Color.white.opacity(dark ? 0.04 : 0.26), location: 0.28),
                                            .init(color: Color.clear, location: 0.58)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    lineWidth: 0.9
                                )
                        }
                    }
                    .overlay {
                        shape.strokeBorder(
                            (tint != nil && increased)
                                ? tint!.opacity(0.75)
                                : (dark ? palette.celadonAccent.opacity(borderOpacity * 1.15) : Color(hex: 0x216E61).opacity(borderOpacity)),
                            lineWidth: borderWidth
                        )
                    }
            }
            .contentShape(shape)
    }
}

/// 2.5D Optical Sculpted Porcelain Kiln-Glaze Tactile Keycap / Pebble Surface:
/// Gives every clickable button unmistakable physical kiln-fired stone affordance (multi-stop vertical glaze gradient,
/// ultra-fine top inner specular catchlight crescent, crisp celadon border, and dual-tier contact + ambient shadow)
/// so buttons never look like flat static labels.
public struct ChimmoTactileKeycapModifier: ViewModifier {
    public let palette: ChimmoPalette
    public var tint: Color?
    public var isSelected: Bool
    public var cornerRadius: CGFloat
    public var isCapsule: Bool

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    public init(
        palette: ChimmoPalette,
        tint: Color? = nil,
        isSelected: Bool = false,
        cornerRadius: CGFloat = ChimmoRadius.inner,
        isCapsule: Bool = false
    ) {
        self.palette = palette
        self.tint = tint
        self.isSelected = isSelected
        self.cornerRadius = cornerRadius
        self.isCapsule = isCapsule
    }

    public func body(content: Content) -> some View {
        let dark = palette.isNight
        let increased = (contrast == .increased)
        let resolvedTint = tint ?? palette.celadonAccent

        let baseFill: Color = isSelected ? resolvedTint : palette.cardSurface
        let strokeColor: Color = {
            if isSelected {
                return increased ? palette.primaryInk : Color.white.opacity(dark ? 0.32 : 0.30)
            }
            if increased {
                return resolvedTint.opacity(0.88)
            }
            return resolvedTint.opacity(dark ? 0.44 : 0.30)
        }()

        let lineWidth: CGFloat = isSelected
            ? (increased ? 2.0 : 1.25)
            : (increased ? 1.75 : 1.1)

        let contactShadow: Color = isSelected
            ? Color.black.opacity(dark ? 0.42 : 0.16)
            : palette.elevationShadow(dayOpacity: 0.085, nightOpacity: 0.40)

        let ambientShadow: Color = isSelected
            ? resolvedTint.opacity(dark ? 0.38 : 0.28)
            : palette.elevationShadow(dayOpacity: 0.065, nightOpacity: 0.24)

        content
            .background {
                if isCapsule {
                    keycapSurface(
                        Capsule(),
                        dark: dark,
                        increased: increased,
                        resolvedTint: resolvedTint,
                        baseFill: baseFill,
                        strokeColor: strokeColor,
                        lineWidth: lineWidth,
                        contactShadow: contactShadow,
                        ambientShadow: ambientShadow
                    )
                } else {
                    keycapSurface(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous),
                        dark: dark,
                        increased: increased,
                        resolvedTint: resolvedTint,
                        baseFill: baseFill,
                        strokeColor: strokeColor,
                        lineWidth: lineWidth,
                        contactShadow: contactShadow,
                        ambientShadow: ambientShadow
                    )
                }
            }
            .contentShape(
                isCapsule
                    ? AnyShape(Capsule())
                    : AnyShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            )
    }

    private func keycapSurface<S: InsettableShape>(
        _ shape: S,
        dark: Bool,
        increased: Bool,
        resolvedTint: Color,
        baseFill: Color,
        strokeColor: Color,
        lineWidth: CGFloat,
        contactShadow: Color,
        ambientShadow: Color
    ) -> some View {
        shape
            .fill(baseFill)
            .overlay {
                if !reduceTransparency {
                    if isSelected {
                        shape.fill(
                            LinearGradient(
                                stops: [
                                    .init(color: Color.white.opacity(dark ? 0.28 : 0.24), location: 0.0),
                                    .init(color: Color.white.opacity(dark ? 0.07 : 0.06), location: 0.26),
                                    .init(color: Color.clear, location: 0.56),
                                    .init(color: Color.black.opacity(dark ? 0.22 : 0.14), location: 1.0)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    } else {
                        shape.fill(
                            LinearGradient(
                                stops: [
                                    .init(color: Color.white.opacity(dark ? 0.11 : 0.94), location: 0.0),
                                    .init(color: resolvedTint.opacity(dark ? 0.03 : 0.015), location: 0.42),
                                    .init(color: resolvedTint.opacity(dark ? 0.13 : 0.075), location: 0.86),
                                    .init(color: Color.black.opacity(dark ? 0.16 : 0.032), location: 1.0)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    }
                }
            }
            .shadow(
                color: contactShadow,
                radius: isSelected ? 1.6 : 1.1,
                x: 0,
                y: isSelected ? 1.0 : 0.9
            )
            .shadow(
                color: ambientShadow,
                radius: isSelected ? 8.5 : 4.2,
                x: 0,
                y: isSelected ? 4.0 : 2.2
            )
            .overlay {
                if !reduceTransparency && !increased {
                    shape
                        .inset(by: 0.75)
                        .strokeBorder(
                            LinearGradient(
                                stops: [
                                    .init(
                                        color: Color.white.opacity(
                                            isSelected ? (dark ? 0.46 : 0.54) : (dark ? 0.24 : 0.94)
                                        ),
                                        location: 0.0
                                    ),
                                    .init(
                                        color: Color.white.opacity(
                                            isSelected ? (dark ? 0.14 : 0.18) : (dark ? 0.06 : 0.34)
                                        ),
                                        location: 0.32
                                    ),
                                    .init(color: Color.clear, location: 0.62),
                                    .init(
                                        color: (isSelected ? Color.black : resolvedTint).opacity(dark ? 0.18 : 0.08),
                                        location: 1.0
                                    )
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1.0
                        )
                }
            }
            .overlay {
                shape.strokeBorder(strokeColor, lineWidth: lineWidth)
            }
    }
}

/// Accessible 2.5D Mint-Celadon porcelain pill button with guaranteed foreground contrast and optical kiln-glaze specular rim.
public struct ChimmoVinylButtonStyle: ButtonStyle {
    public let palette: ChimmoPalette
    public var tint: Color?
    public var prominent: Bool
    public var large: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.isEnabled) private var enabled

    public init(
        palette: ChimmoPalette,
        tint: Color? = nil,
        prominent: Bool = false,
        large: Bool = false
    ) {
        self.palette = palette
        self.tint = tint
        self.prominent = prominent
        self.large = large
    }

    public func makeBody(configuration: Configuration) -> some View {
        let dark = palette.isNight
        let resolvedTint = tint ?? palette.celadonAccent
        let pressed = configuration.isPressed
        let increased = (contrast == .increased)
        let highClarity = reduceTransparency || increased
        let shape = RoundedRectangle(cornerRadius: large ? 16 : ChimmoRadius.inner, style: .continuous)

        let bodyFill: Color = prominent ? resolvedTint : palette.cardSurface
        let labelColor: Color = prominent ? palette.contrastInkOnAccent : palette.primaryInk

        let strokeColor: Color = {
            if prominent {
                return increased ? palette.primaryInk : Color.white.opacity(dark ? 0.30 : 0.28)
            }
            return increased ? resolvedTint.opacity(0.95) : resolvedTint.opacity(dark ? 0.48 : 0.34)
        }()

        let contactShadow = prominent
            ? Color.black.opacity(dark ? 0.42 : 0.16)
            : palette.elevationShadow(dayOpacity: 0.085, nightOpacity: 0.36)

        let ambientShadow = prominent
            ? resolvedTint.opacity(dark ? 0.38 : 0.28)
            : palette.elevationShadow(dayOpacity: 0.065, nightOpacity: 0.24)

        configuration.label
            .foregroundStyle(labelColor)
            .padding(.horizontal, large ? 20 : 14)
            .padding(.vertical, large ? 12 : 9)
            .frame(minHeight: large ? 48 : ChimmoAffordance.minHitTarget)
            .background {
                shape
                    .fill(bodyFill)
                    .overlay {
                        if !highClarity {
                            if prominent {
                                shape.fill(
                                    LinearGradient(
                                        stops: [
                                            .init(color: Color.white.opacity(dark ? 0.26 : 0.22), location: 0.0),
                                            .init(color: Color.white.opacity(dark ? 0.07 : 0.05), location: 0.28),
                                            .init(color: Color.clear, location: 0.56),
                                            .init(color: Color.black.opacity(dark ? 0.20 : 0.13), location: 1.0)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                            } else {
                                shape.fill(
                                    LinearGradient(
                                        stops: [
                                            .init(color: Color.white.opacity(dark ? 0.11 : 0.92), location: 0.0),
                                            .init(color: resolvedTint.opacity(dark ? 0.03 : 0.015), location: 0.42),
                                            .init(color: resolvedTint.opacity(dark ? 0.12 : 0.07), location: 0.88),
                                            .init(color: Color.black.opacity(dark ? 0.14 : 0.03), location: 1.0)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                            }
                        }
                    }
                    .shadow(color: contactShadow, radius: pressed ? 0.8 : 1.4, x: 0, y: pressed ? 0.5 : 1.0)
                    .shadow(color: ambientShadow, radius: pressed ? 1.8 : (prominent ? 8.5 : 4.2), x: 0, y: pressed ? 0.9 : (prominent ? 3.8 : 2.1))
                    .overlay {
                        if !highClarity {
                            shape
                                .inset(by: 0.75)
                                .strokeBorder(
                                    LinearGradient(
                                        stops: [
                                            .init(color: Color.white.opacity(prominent ? (dark ? 0.44 : 0.50) : (dark ? 0.22 : 0.92)), location: 0.0),
                                            .init(color: Color.white.opacity(prominent ? 0.14 : (dark ? 0.05 : 0.30)), location: 0.34),
                                            .init(color: Color.clear, location: 0.64)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    lineWidth: 1.0
                                )
                        }
                    }
                    .overlay {
                        shape.strokeBorder(
                            strokeColor,
                            lineWidth: StorybookSurfaceClarityPolicy.borderLineWidth(
                                isActive: prominent,
                                reduceTransparency: reduceTransparency,
                                increasedContrast: increased
                            )
                        )
                    }
            }
            .contentShape(shape)
            .opacity(enabled ? (pressed && reduceMotion ? 0.82 : 1.0) : 0.45)
            .offset(y: !reduceMotion && pressed ? 1.6 : 0)
            .scaleEffect(!reduceMotion && pressed ? 0.974 : 1.0)
            .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.64), value: pressed)
    }
}

public extension View {
    func chimmoAtelierCard(
        palette: ChimmoPalette,
        radius: CGFloat = ChimmoRadius.card,
        tint: Color? = nil
    ) -> some View {
        modifier(ChimmoAtelierCardModifier(palette: palette, radius: radius, tint: tint))
    }

    func chimmoTactileKeycap(
        palette: ChimmoPalette,
        tint: Color? = nil,
        isSelected: Bool = false,
        cornerRadius: CGFloat = ChimmoRadius.inner,
        isCapsule: Bool = false
    ) -> some View {
        modifier(
            ChimmoTactileKeycapModifier(
                palette: palette,
                tint: tint,
                isSelected: isSelected,
                cornerRadius: cornerRadius,
                isCapsule: isCapsule
            )
        )
    }
}

public extension ButtonStyle where Self == ChimmoVinylButtonStyle {
    static func chimmoVinyl(
        palette: ChimmoPalette,
        tint: Color? = nil,
        prominent: Bool = false,
        large: Bool = false
    ) -> ChimmoVinylButtonStyle {
        ChimmoVinylButtonStyle(palette: palette, tint: tint, prominent: prominent, large: large)
    }
}
