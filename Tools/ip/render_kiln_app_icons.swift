#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

/// Direction B — Architectural Cool-White Porcelain Acoustic Resonance Dial App Icon Renderer
/// Generates 1024x1024 8-bit opaque RGB PNGs (`AppIcon-Light.png`, `AppIcon-Dark.png`, `AppIcon-Tinted.png`)
/// adhering to Mosshi Design mathematical geometry & Teenage Engineering tactile optical lighting:
/// - Full-bleed cool architectural porcelain (#F5F7FA) / obsidian slate (#080B12) / achromatic tinted grayscale
/// - 12 radial calibration ticks + 48 micro-dots + 6 o'clock machined metal index pin
/// - Concave recessed sound chamber with 8 embossed concentric standing-wave grooves
/// - Sculpted kiln terracotta-rimmed deep cobalt-indigo glaze center resonance bead

enum IconAppearance: String, CaseIterable {
    case light = "AppIcon-Light.png"
    case dark = "AppIcon-Dark.png"
    case tinted = "AppIcon-Tinted.png"
}

func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
    CGColor(srgbRed: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: a)
}

func renderIcon(appearance: IconAppearance, outputDir: URL) throws {
    let side = 1024
    guard let cs = CGColorSpace(name: CGColorSpace.sRGB),
          let ctx = CGContext(
            data: nil,
            width: side,
            height: side,
            bitsPerComponent: 8,
            bytesPerRow: side * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
          ) else {
        fatalError("Failed to allocate sRGB CGContext")
    }

    let s = CGFloat(side)
    let cx = s * 0.5
    let cy = s * 0.5 // CoreGraphics Y-up: (512, 512) is center, top is 1024, bottom is 0

    // Palette tokens per appearance (zero warm-yellow, zero banding)
    let bgTL: CGColor
    let bgBR: CGColor
    let tickCol: CGColor
    let dotCol: CGColor
    let bowlTopLeftShadow: CGColor
    let bowlBotRightLight: CGColor
    let bowlRimDark: CGColor
    let bowlRimLight: CGColor
    let grooveDark: CGColor
    let grooveLight: CGColor
    let wellShadow: CGColor
    let beadRimTop: CGColor
    let beadRimBot: CGColor
    let beadCoreOuter: CGColor
    let beadCoreInner: CGColor
    let beadBloom: CGColor
    let pinOuter: CGColor
    let pinInnerTop: CGColor
    let pinInnerBot: CGColor

    switch appearance {
    case .light:
        bgTL = rgba(250, 251, 253)
        bgBR = rgba(230, 235, 243)
        tickCol = rgba(130, 142, 160, 0.55)
        dotCol = rgba(145, 156, 174, 0.52)
        bowlTopLeftShadow = rgba(204, 212, 224)
        bowlBotRightLight = rgba(252, 253, 255)
        bowlRimDark = rgba(152, 163, 180, 0.48)
        bowlRimLight = rgba(255, 255, 255, 0.92)
        grooveDark = rgba(168, 178, 194, 0.55)
        grooveLight = rgba(255, 255, 255, 0.88)
        wellShadow = rgba(15, 23, 42, 0.22)
        beadRimTop = rgba(208, 114, 82)
        beadRimBot = rgba(132, 62, 42)
        beadCoreOuter = rgba(14, 27, 74)
        beadCoreInner = rgba(34, 68, 176)
        beadBloom = rgba(68, 118, 240, 0.72)
        pinOuter = rgba(148, 158, 174, 0.65)
        pinInnerTop = rgba(218, 224, 234)
        pinInnerBot = rgba(148, 158, 172)
    case .dark:
        bgTL = rgba(26, 33, 50)
        bgBR = rgba(8, 11, 18)
        tickCol = rgba(148, 163, 184, 0.42)
        dotCol = rgba(148, 163, 184, 0.34)
        bowlTopLeftShadow = rgba(6, 9, 16)
        bowlBotRightLight = rgba(30, 39, 60)
        bowlRimDark = rgba(2, 4, 10, 0.78)
        bowlRimLight = rgba(148, 163, 184, 0.22)
        grooveDark = rgba(4, 6, 12, 0.65)
        grooveLight = rgba(148, 163, 184, 0.16)
        wellShadow = rgba(0, 0, 0, 0.55)
        beadRimTop = rgba(236, 138, 104)
        beadRimBot = rgba(142, 68, 48)
        beadCoreOuter = rgba(18, 38, 102)
        beadCoreInner = rgba(66, 134, 248)
        beadBloom = rgba(126, 203, 197, 0.68)
        pinOuter = rgba(100, 116, 139, 0.55)
        pinInnerTop = rgba(148, 163, 184)
        pinInnerBot = rgba(71, 85, 105)
    case .tinted:
        // Strictly achromatic grayscale for crisp iOS Home Screen tinting (still 8-bit RGB for CI parity)
        bgTL = rgba(34, 34, 34)
        bgBR = rgba(12, 12, 12)
        tickCol = rgba(190, 190, 190, 0.48)
        dotCol = rgba(175, 175, 175, 0.40)
        bowlTopLeftShadow = rgba(10, 10, 10)
        bowlBotRightLight = rgba(46, 46, 46)
        bowlRimDark = rgba(0, 0, 0, 0.72)
        bowlRimLight = rgba(220, 220, 220, 0.24)
        grooveDark = rgba(6, 6, 6, 0.60)
        grooveLight = rgba(215, 215, 215, 0.22)
        wellShadow = rgba(0, 0, 0, 0.55)
        beadRimTop = rgba(232, 232, 232)
        beadRimBot = rgba(142, 142, 142)
        beadCoreOuter = rgba(52, 52, 52)
        beadCoreInner = rgba(180, 180, 180)
        beadBloom = rgba(242, 242, 242, 0.65)
        pinOuter = rgba(160, 160, 160, 0.55)
        pinInnerTop = rgba(216, 216, 216)
        pinInnerBot = rgba(128, 128, 128)
    }

    // 1. Full-bleed directional porcelain surface (top-left light -> bottom-right shade)
    if let bgGrad = CGGradient(colorsSpace: cs, colors: [bgTL, bgBR] as CFArray, locations: [0, 1]) {
        ctx.drawLinearGradient(bgGrad, start: CGPoint(x: 0, y: s), end: CGPoint(x: s, y: 0), options: [])
    }

    // 2. Outer calibration dial: 12 radial ticks (skip 6 o'clock) + 48 micro-dots
    let tickInner: CGFloat = 406
    let tickOuter: CGFloat = 452
    ctx.setStrokeColor(tickCol)
    ctx.setLineWidth(5.5)
    ctx.setLineCap(.round)
    for i in 0..<12 {
        // i=0 is 12 o'clock (pi/2), i=6 is 6 o'clock (-pi/2) -> skip i=6 for metal pin
        if i == 6 { continue }
        let angle = CGFloat.pi * 0.5 - CGFloat(i) * (CGFloat.pi * 2.0 / 12.0)
        ctx.move(to: CGPoint(x: cx + cos(angle) * tickInner, y: cy + sin(angle) * tickInner))
        ctx.addLine(to: CGPoint(x: cx + cos(angle) * tickOuter, y: cy + sin(angle) * tickOuter))
    }
    ctx.strokePath()

    ctx.setFillColor(dotCol)
    let dotRingR: CGFloat = 434
    for i in 0..<60 {
        if i % 5 == 0 { continue }
        let angle = CGFloat.pi * 0.5 - CGFloat(i) * (CGFloat.pi * 2.0 / 60.0)
        let dx = cx + cos(angle) * dotRingR
        let dy = cy + sin(angle) * dotRingR
        ctx.fillEllipse(in: CGRect(x: dx - 3.4, y: dy - 3.4, width: 6.8, height: 6.8))
    }

    // 3. Recessed concave acoustic chamber (R = 356)
    let bowlR: CGFloat = 356
    let bowlRect = CGRect(x: cx - bowlR, y: cy - bowlR, width: bowlR * 2, height: bowlR * 2)
    ctx.saveGState()
    ctx.addEllipse(in: bowlRect)
    ctx.clip()
    // Concave shading: upper-left is darker (in shadow from rim), lower-right catches top-left light
    if let bowlGrad = CGGradient(colorsSpace: cs, colors: [bowlTopLeftShadow, bowlBotRightLight] as CFArray, locations: [0, 1]) {
        ctx.drawLinearGradient(
            bowlGrad,
            start: CGPoint(x: cx - bowlR * 0.85, y: cy + bowlR * 0.85),
            end: CGPoint(x: cx + bowlR * 0.85, y: cy - bowlR * 0.85),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }
    // Inner top-left rim cast shadow arc
    ctx.setStrokeColor(bowlRimDark)
    ctx.setLineWidth(20)
    ctx.strokeEllipse(in: bowlRect.offsetBy(dx: 7, dy: -7))
    // Inner bottom-right rim specular catch-light
    ctx.setStrokeColor(bowlRimLight)
    ctx.setLineWidth(14)
    ctx.strokeEllipse(in: bowlRect.offsetBy(dx: -6, dy: 6))
    ctx.restoreGState()

    // Crisp hairline bowl edge bevel
    ctx.setStrokeColor(bowlRimDark)
    ctx.setLineWidth(2.5)
    ctx.strokeEllipse(in: bowlRect)

    // 4. 8 Precision milled concentric standing-wave grooves inside chamber
    for idx in 0..<8 {
        let r = CGFloat(144 + idx * 24)
        let rect = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
        // Shadow edge (shifted down-right slightly)
        ctx.setStrokeColor(grooveDark)
        ctx.setLineWidth(5.0)
        ctx.strokeEllipse(in: rect.offsetBy(dx: -1.8, dy: 1.8))
        // Highlight edge (shifted up-left slightly)
        ctx.setStrokeColor(grooveLight)
        ctx.setLineWidth(4.0)
        ctx.strokeEllipse(in: rect.offsetBy(dx: 1.8, dy: -1.8))
    }

    // 5. Central recessed collar well (R = 118)
    let collarR: CGFloat = 118
    let collarRect = CGRect(x: cx - collarR, y: cy - collarR, width: collarR * 2, height: collarR * 2)
    ctx.saveGState()
    ctx.addEllipse(in: collarRect)
    ctx.clip()
    if let wellGrad = CGGradient(colorsSpace: cs, colors: [bowlTopLeftShadow, bowlBotRightLight] as CFArray, locations: [0, 1]) {
        ctx.drawLinearGradient(
            wellGrad,
            start: CGPoint(x: cx - collarR, y: cy + collarR),
            end: CGPoint(x: cx + collarR, y: cy - collarR),
            options: []
        )
    }
    ctx.restoreGState()
    ctx.setStrokeColor(grooveDark)
    ctx.setLineWidth(3.5)
    ctx.strokeEllipse(in: collarRect)

    // 6. Sculpted center kiln resonance bead (terracotta outer rim + deep cobalt glaze dome)
    let beadR: CGFloat = 96
    // Soft multi-layer ambient drop shadow (down-right)
    for (step, alphaScale) in [(CGFloat(1.18), CGFloat(0.18)), (CGFloat(1.09), CGFloat(0.28)), (CGFloat(1.02), CGFloat(0.38))] {
        let sr = beadR * step
        ctx.setFillColor(rgba(8, 12, 24, (appearance == .light ? 0.35 : 0.65) * alphaScale))
        ctx.fillEllipse(in: CGRect(x: cx + 10 - sr, y: cy - 16 - sr, width: sr * 2, height: sr * 2))
    }

    // Terracotta clay outer rim
    let beadRect = CGRect(x: cx - beadR, y: cy - beadR, width: beadR * 2, height: beadR * 2)
    ctx.saveGState()
    ctx.addEllipse(in: beadRect)
    ctx.clip()
    if let rimGrad = CGGradient(colorsSpace: cs, colors: [beadRimTop, beadRimBot] as CFArray, locations: [0, 1]) {
        ctx.drawLinearGradient(
            rimGrad,
            start: CGPoint(x: cx - beadR * 0.7, y: cy + beadR * 0.7),
            end: CGPoint(x: cx + beadR * 0.7, y: cy - beadR * 0.7),
            options: []
        )
    }
    ctx.restoreGState()

    // Inner kiln-fired cobalt glaze dome (R = 76)
    let domeR: CGFloat = 76
    let domeRect = CGRect(x: cx - domeR, y: cy - domeR, width: domeR * 2, height: domeR * 2)
    ctx.saveGState()
    ctx.addEllipse(in: domeRect)
    ctx.clip()
    if let domeGrad = CGGradient(colorsSpace: cs, colors: [beadCoreInner, beadCoreOuter] as CFArray, locations: [0, 1]) {
        ctx.drawRadialGradient(
            domeGrad,
            startCenter: CGPoint(x: cx - 16, y: cy + 20),
            startRadius: 4,
            endCenter: CGPoint(x: cx, y: cy),
            endRadius: domeR * 1.15,
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }
    if let bloomGrad = CGGradient(colorsSpace: cs, colors: [beadBloom, rgba(0, 0, 0, 0)] as CFArray, locations: [0, 1]) {
        ctx.drawRadialGradient(
            bloomGrad,
            startCenter: CGPoint(x: cx - 10, y: cy + 12),
            startRadius: 2,
            endCenter: CGPoint(x: cx - 10, y: cy + 12),
            endRadius: domeR * 0.82,
            options: []
        )
    }
    // Crisp top-left glass-glaze crescent specular highlight
    ctx.setFillColor(rgba(255, 255, 255, appearance == .light ? 0.42 : 0.36))
    ctx.fillEllipse(in: CGRect(x: cx - 44, y: cy + 20, width: 52, height: 28))
    ctx.restoreGState()

    // Subtle dark contact ring between terracotta rim and cobalt glaze
    ctx.setStrokeColor(wellShadow)
    ctx.setLineWidth(3.0)
    ctx.strokeEllipse(in: domeRect)

    // 7. 6 o'clock machined metal index pin (at y = 94 in Y-up coordinates)
    let pinCenter = CGPoint(x: cx, y: 94)
    let pinR: CGFloat = 17
    ctx.setFillColor(pinOuter)
    ctx.fillEllipse(in: CGRect(x: pinCenter.x - pinR - 3, y: pinCenter.y - pinR - 3, width: (pinR + 3) * 2, height: (pinR + 3) * 2))
    let pinRect = CGRect(x: pinCenter.x - pinR, y: pinCenter.y - pinR, width: pinR * 2, height: pinR * 2)
    ctx.saveGState()
    ctx.addEllipse(in: pinRect)
    ctx.clip()
    if let pinGrad = CGGradient(colorsSpace: cs, colors: [pinInnerTop, pinInnerBot] as CFArray, locations: [0, 1]) {
        ctx.drawLinearGradient(
            pinGrad,
            start: CGPoint(x: pinCenter.x - pinR, y: pinCenter.y + pinR),
            end: CGPoint(x: pinCenter.x + pinR, y: pinCenter.y - pinR),
            options: []
        )
    }
    ctx.restoreGState()

    guard let cgImage = ctx.makeImage() else {
        fatalError("Failed to make CGImage")
    }
    let rep = NSBitmapImageRep(cgImage: cgImage)
    rep.size = NSSize(width: side, height: side)
    guard let pngData = rep.representation(using: .png, properties: [:]) else {
        fatalError("Failed to encode PNG")
    }
    let outURL = outputDir.appendingPathComponent(appearance.rawValue)
    try pngData.write(to: outURL, options: .atomic)
    print("Wrote \(outURL.path) (\(pngData.count) bytes)")
}

let outDir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    .appendingPathComponent("Chimmo/Resources/Assets.xcassets/AppIcon.appiconset")
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
for app in IconAppearance.allCases {
    try renderIcon(appearance: app, outputDir: outDir)
}
