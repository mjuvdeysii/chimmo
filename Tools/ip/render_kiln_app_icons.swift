#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

/// Run from the project root. The same curves define the coloured and
/// monochrome editions and are drawn directly into an opaque sRGB buffer.
enum IconAppearance: String, CaseIterable {
    case light = "AppIcon-Light.png"
    case dark = "AppIcon-Dark.png"
    case tinted = "AppIcon-Tinted.png"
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

    let day = appearance == .light
    let mono = appearance == .tinted
    func ink(_ rgb: UInt32, _ opacity: CGFloat = 1) -> CGColor {
        let r = CGFloat(rgb >> 16) / 255
        let g = CGFloat((rgb >> 8) & 255) / 255
        let b = CGFloat(rgb & 255) / 255
        let grey = 0.24 * r + 0.67 * g + 0.09 * b
        return CGColor(srgbRed: mono ? grey : r, green: mono ? grey : g, blue: mono ? grey : b, alpha: opacity)
    }
    func linear(_ path: CGPath, _ colors: [UInt32], _ p: CGPoint, _ q: CGPoint) {
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        let gradient = CGGradient(colorsSpace: cs, colors: colors.map { ink($0) } as CFArray, locations: nil)!
        ctx.drawLinearGradient(gradient, start: p, end: q, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        ctx.restoreGState()
    }
    func halo(_ color: UInt32, alpha: CGFloat, center: CGPoint, radius: CGFloat) {
        let grad = CGGradient(colorsSpace: cs, colors: [ink(color,alpha),ink(color,alpha * 0.36),ink(color,0)] as CFArray, locations: [0,0.49,1])!
        ctx.drawRadialGradient(grad, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
    }
    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x:x, y:y) }
    ctx.translateBy(x: 0, y: 1024)
    ctx.scaleBy(x: 1, y: -1)
    let canvas = CGPath(rect: CGRect(x:0,y:0,width:1024,height:1024), transform:nil)
    linear(canvas, day ? [0x224F53,0x10363D,0x0D2631] : [0x101E27,0x0A161D,0x05090E], p(180,0), p(800,1024))
    halo(0x73AB98, alpha: day ? 0.32 : 0.12, center:p(270,330), radius:608)
    let sun = CGPath(ellipseIn:CGRect(x:207,y:251,width:187,height:187), transform:nil)
    halo(0xFFB768, alpha: day ? 0.23 : 0.16, center:p(301,344), radius:280)
    linear(sun,[0xFFF1C2,0xFFCD7C,0xFA8651],p(274,251),p(331,442))

    // The top arch is the upper half of a suspended string instrument.
    // Its negative space should still read as a valley at 40 points.
    let neck = CGMutablePath()
    neck.move(to:p(103,677))
    neck.addCurve(to:p(641,191),control1:p(365,625),control2:p(446,191))
    neck.addCurve(to:p(857,526),control1:p(804,191),control2:p(755,445))
    neck.addCurve(to:p(627,313),control1:p(743,507),control2:p(724,313))
    neck.addCurve(to:p(103,677),control1:p(493,313),control2:p(394,703))
    neck.closeSubpath()
    let strings = CGMutablePath()
    for (i, top) in [526,442,369,309,284,316,402].enumerated() {
        let x = 352 + CGFloat(i) * 65
        let thickness = CGFloat(18 - i)
        let y = CGFloat(top)
        strings.addRect(CGRect(x:x - thickness/2,y:y,width:thickness,height: [755,759,758,738,716,688,651][i] - y))
    }
    linear(strings,[0xD4944D,0xFFE9B7,0xACCEB5],p(576,313),p(612,722))
    linear(neck,[0xB78351,0xFFE3A7,0xFFFAE1,0xE8A862,0xBC7952],p(171,610),p(824,328))

    let soundboard = CGMutablePath()
    soundboard.move(to:p(133,701))
    soundboard.addCurve(to:p(912,512),control1:p(412,772),control2:p(715,627))
    soundboard.addCurve(to:p(133,701),control1:p(771,827),control2:p(388,941))
    soundboard.closeSubpath()
    linear(soundboard,[0x54A699,0xABDECB,0xE6F9D8,0x76B9AF],p(202,816),p(907,530))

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
