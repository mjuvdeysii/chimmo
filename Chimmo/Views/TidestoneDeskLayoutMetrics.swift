import QuartzCore
import SwiftUI

/// Deterministic museum gallery layout metrics for Full-Screen Quiet Viewing across iPhone & iPad Portrait/Landscape.
public struct TidestoneDeskLayoutMetrics: Sendable, Equatable {
    /// Quiet inactivity window (4.0s) after which top & bottom HUD chrome dissolves into the pure prairie canvas.
    public static let autoHideIntervalSeconds: Double = 4.0

    public let isLandscape: Bool
    public let isRegularPad: Bool
    public let isCompactWidth: Bool
    public let plateMaxWidth: CGFloat
    public let topSpacerMin: CGFloat
    public let bottomSpacerMin: CGFloat
    public let horizontalPadding: CGFloat
    public let dockMaxWidth: CGFloat
    public let showSignature: Bool
    public let isOLEDAmberActive: Bool
    public let resolvedPaletteStyle: TidestonePaletteStyle

    public static func compute(
        viewportSize: CGSize,
        isNight: Bool,
        luminance: Double
    ) -> TidestoneDeskLayoutMetrics {
        let w = max(320, viewportSize.width)
        let h = max(320, viewportSize.height)
        let isLandscape = w > h
        let isRegularPad = min(w, h) >= 700
        let isCompactWidth = w < 395
        let clampedLum = luminance.isFinite ? max(0.15, min(1.0, luminance)) : 1.0
        let oledAmber = isNight && clampedLum <= 0.42
        let style: TidestonePaletteStyle = oledAmber ? .oledAmber : (isNight ? .nightBasalt : .dayPaper)

        let hPad: CGFloat = isRegularPad ? (isLandscape ? 48 : 36) : (isLandscape ? 28 : 16)
        let showSig = !isLandscape || h > 360
        let signatureReserve: CGFloat = showSig ? 44 : 18

        let plateMaxW: CGFloat
        let topMin: CGFloat
        let bottomMin: CGFloat
        if isLandscape {
            let availH = max(140, h - (isRegularPad ? 132 : 84) - signatureReserve)
            plateMaxW = min(w - hPad * 2, availH * 1.44, isRegularPad ? 1040 : 820)
            topMin = isRegularPad ? 22 : 14
            bottomMin = isRegularPad ? 48 : 36
        } else {
            let maxW = min(w - hPad * 2, isRegularPad ? 860 : 540)
            let plateH = maxW / 1.44 + signatureReserve
            let freeV = max(64, h - plateH - 48)
            plateMaxW = maxW
            topMin = max(36, freeV * 0.382)
            bottomMin = max(58, freeV * 0.618)
        }

        let dockMaxW: CGFloat = isRegularPad ? 720 : (isLandscape ? 680 : 580)
        return TidestoneDeskLayoutMetrics(
            isLandscape: isLandscape,
            isRegularPad: isRegularPad,
            isCompactWidth: isCompactWidth,
            plateMaxWidth: plateMaxW,
            topSpacerMin: topMin,
            bottomSpacerMin: bottomMin,
            horizontalPadding: hPad,
            dockMaxWidth: dockMaxW,
            showSignature: showSig,
            isOLEDAmberActive: oledAmber,
            resolvedPaletteStyle: style
        )
    }

    public static func dimmerDetentIndex(for luminance: Double) -> Int {
        let clamped = luminance.isFinite ? max(0.15, min(1.0, luminance)) : 1.0
        return Int((clamped * 10.0).rounded())
    }
}
