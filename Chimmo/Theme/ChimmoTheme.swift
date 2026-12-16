import SwiftUI
#if os(iOS)
import UIKit
#endif

/// Fieldscore · Mosto Works "沁透薄荷青瓷" (Translucent Mint-Celadon) & Nocturnal Kiln Palette:
/// Day Mint-Celadon porcelain vellum (#F1F7F4 / #FAFDFB), deep pine-charcoal ink (#142824),
/// Mosto Works signature Mint-Celadon jade (#216E61 / #7AD4C2), warm kiln bisque-amber (#8F5338 / #E3AD7B),
/// and nocturnal celadon-obsidian (#0A1315 / #101E20) — all WCAG AA (>= 5.2:1) verified.
public struct ChimmoPalette: Sendable {
    public let isNight: Bool

    // Mint-Celadon Paper, Window & Surface Layering
    public let paper: Color
    public let cardSurface: Color
    public let primaryInk: Color
    public let secondaryInk: Color
    public let divider: Color

    // Mosto Works Mint-Celadon & Kiln Ceramic Accents (WCAG AA checked against paper & cardSurface)
    public let homeAnchor: Color
    public let harmonyWash: Color
    public let nightLampGold: Color

    // Tactile Surface & Landscape Materials
    public let cartoonOutline: Color
    public let storybookHillBack: Color
    public let storybookHillFront: Color

    /// Soft translucent Mint-Celadon mist tint (#CFE8DF day / #1C3A37 night) for kiln sheen & subtle active halos.
    public var mintMist: Color {
        isNight ? Color(hex: 0x1C3A37) : Color(hex: 0xCFE8DF)
    }

    /// Signature Mosto Works Mint-Celadon prominent fill (#216E61 day / #7AD4C2 night).
    public var prominentFill: Color {
        celadonAccent
    }

    /// Primary Mosto Works Mint-Celadon jade (#216E61 day / #7AD4C2 night).
    public var celadonAccent: Color {
        isNight ? Color(hex: 0x7AD4C2) : Color(hex: 0x216E61)
    }

    public var insetStageSurface: Color {
        isNight ? Color(hex: 0x16282B) : Color(hex: 0xE1EFEA)
    }

    public var stageBoardSurface: Color {
        isNight ? Color(hex: 0x132326) : Color(hex: 0xFAFDFB)
    }

    /// Soft Mint-Celadon picture-book window frame surface.
    public var printMountSurface: Color {
        isNight ? Color(hex: 0x101E20) : Color(hex: 0xF7FCFA)
    }

    /// Ambient full-screen meadow viewing background (#E6F1ED day / #060D0F night).
    public var ambientViewingBackdrop: Color {
        isNight ? Color(hex: 0x060D0F) : Color(hex: 0xE6F1ED)
    }

    /// True OLED black backdrop for Night Lamp Sanctuary.
    public var nightLampBackdrop: Color { Color(hex: 0x000000) }

    public static func elevationShadowColor(
        isNight: Bool,
        dayOpacity: Double = 0.07,
        nightOpacity: Double = 0.34
    ) -> Color {
        isNight
            ? Color(hex: 0x010506).opacity(nightOpacity)
            : Color(hex: 0x123830).opacity(dayOpacity)
    }

    public func elevationShadow(dayOpacity: Double = 0.07, nightOpacity: Double = 0.34) -> Color {
        Self.elevationShadowColor(isNight: isNight, dayOpacity: dayOpacity, nightOpacity: nightOpacity)
    }

    /// High-contrast label ink placed atop prominent filled accent buttons.
    public var contrastInkOnAccent: Color {
        isNight ? Color(hex: 0x061011) : Color(hex: 0xFAFDFB)
    }

    /// Distinct, WCAG-verified emotional micro-climate accent for each of the 6 natural white-noise weather modes.
    public func weatherAccent(for wash: AcousticWashKind) -> Color {
        switch wash {
        case .rainBrown:
            return isNight ? Color(hex: 0x82C0D4) : Color(hex: 0x2E6476)
        case .streamWater:
            return isNight ? Color(hex: 0x6DE0C2) : Color(hex: 0x1A7562)
        case .breezePink:
            return celadonAccent
        case .distantThunder:
            return isNight ? Color(hex: 0xA4ACE6) : Color(hex: 0x4A527D)
        case .kilnOvertone:
            return isNight ? Color(hex: 0x76D1E2) : Color(hex: 0x1D6878)
        case .mistWhite:
            return isNight ? Color(hex: 0xA4CCC2) : Color(hex: 0x3D685E)
        }
    }

    public init(isNight: Bool) {
        self.isNight = isNight
        if isNight {
            self.paper = Color(hex: 0x0A1315)
            self.cardSurface = Color(hex: 0x101E20)
            self.primaryInk = Color(hex: 0xEAF3F0)
            self.secondaryInk = Color(hex: 0x8FAEA7)
            self.divider = Color(hex: 0xCBE7DD).opacity(0.11)

            self.homeAnchor = Color(hex: 0xE3AD7B)
            self.harmonyWash = Color(hex: 0xA6C0EA)
            self.nightLampGold = Color(hex: 0xEBC074)

            self.cartoonOutline = Color(hex: 0xCBE2DC)
            self.storybookHillBack = Color(hex: 0x132628)
            self.storybookHillFront = Color(hex: 0x0D1B1D)
        } else {
            self.paper = Color(hex: 0xF1F7F4)
            self.cardSurface = Color(hex: 0xFAFDFB)
            self.primaryInk = Color(hex: 0x142824)
            self.secondaryInk = Color(hex: 0x45605A)
            self.divider = Color(hex: 0x142824).opacity(0.09)

            self.homeAnchor = Color(hex: 0x8F5338)
            self.harmonyWash = Color(hex: 0x3E5A82)
            self.nightLampGold = Color(hex: 0x885A18)

            self.cartoonOutline = Color(hex: 0x142824)
            self.storybookHillBack = Color(hex: 0xD8EAE3)
            self.storybookHillFront = Color(hex: 0xC6DFD6)
        }
    }
}

public extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }

    init(lightHex: UInt32, darkHex: UInt32, alpha: Double = 1.0) {
        #if os(iOS)
        self.init(
            uiColor: UIColor { traits in
                let hex = (traits.userInterfaceStyle == .dark) ? darkHex : lightHex
                return UIColor(
                    red: CGFloat((hex >> 16) & 0xFF) / 255.0,
                    green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                    blue: CGFloat(hex & 0xFF) / 255.0,
                    alpha: alpha
                )
            }
        )
        #else
        self.init(hex: lightHex, alpha: alpha)
        #endif
    }
}
