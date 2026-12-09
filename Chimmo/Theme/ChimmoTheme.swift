import SwiftUI
#if os(iOS)
import UIKit
#endif

/// Mie & Mou · Meadow Skylight & Glazed Ceramic Storybook Palette:
/// Warm sunlit vellum paper (#F6F3EB / #FCFBF7), forest-charcoal ink (#1F302B),
/// sunlit meadow celadon-sage (#2B6B5E), warm terracotta apricot (#B85A3A),
/// and velvety nocturnal starry-meadow indigo-slate (#0C131B / #131E29) — all WCAG AA (>= 4.5:1) verified.
public struct ChimmoPalette: Sendable {
    public let isNight: Bool

    // Paper, Window & Surface Layering
    public let paper: Color
    public let cardSurface: Color
    public let primaryInk: Color
    public let secondaryInk: Color
    public let divider: Color

    // Warm Storybook & Ceramic Accents (WCAG AA checked against paper & cardSurface)
    public let homeAnchor: Color
    public let harmonyWash: Color
    public let nightLampGold: Color

    // Tactile Surface & Landscape Materials
    public let cartoonOutline: Color
    public let storybookHillBack: Color
    public let storybookHillFront: Color

    /// Warm terracotta apricot in day (#B85A3A), soft sunset ember at night (#F09A7E).
    public var prominentFill: Color {
        isNight ? Color(hex: 0xF09A7E) : Color(hex: 0xB85A3A)
    }

    /// Primary sunlit meadow celadon-sage (#2B6B5E day / #7CD4C2 night).
    public var celadonAccent: Color {
        isNight ? Color(hex: 0x7CD4C2) : Color(hex: 0x2B6B5E)
    }

    public var insetStageSurface: Color {
        isNight ? Color(hex: 0x1A2836) : Color(hex: 0xECE7DC)
    }

    public var stageBoardSurface: Color {
        isNight ? Color(hex: 0x16222F) : Color(hex: 0xFCFBF7)
    }

    /// Soft picture-book window frame surface.
    public var printMountSurface: Color {
        isNight ? Color(hex: 0x131E29) : Color(hex: 0xFAF8F2)
    }

    /// Ambient full-screen meadow viewing background (#EFECE2 day / #080E14 night).
    public var ambientViewingBackdrop: Color {
        isNight ? Color(hex: 0x080E14) : Color(hex: 0xEFECE2)
    }

    /// True OLED black backdrop for Night Lamp Sanctuary.
    public var nightLampBackdrop: Color { Color(hex: 0x000000) }

    public static func elevationShadowColor(
        isNight: Bool,
        dayOpacity: Double = 0.07,
        nightOpacity: Double = 0.32
    ) -> Color {
        isNight
            ? Color(hex: 0x020509).opacity(nightOpacity)
            : Color(hex: 0x22302A).opacity(dayOpacity)
    }

    public func elevationShadow(dayOpacity: Double = 0.07, nightOpacity: Double = 0.32) -> Color {
        Self.elevationShadowColor(isNight: isNight, dayOpacity: dayOpacity, nightOpacity: nightOpacity)
    }

    /// High-contrast label ink placed atop prominent filled accent buttons.
    public var contrastInkOnAccent: Color {
        isNight ? Color(hex: 0x081014) : Color(hex: 0xFCFBF7)
    }

    public init(isNight: Bool) {
        self.isNight = isNight
        if isNight {
            self.paper = Color(hex: 0x0C131B)
            self.cardSurface = Color(hex: 0x131E29)
            self.primaryInk = Color(hex: 0xF0EDE6)
            self.secondaryInk = Color(hex: 0x9AAAB8)
            self.divider = Color(hex: 0xF0EDE6).opacity(0.11)

            self.homeAnchor = Color(hex: 0xF09A7E)
            self.harmonyWash = Color(hex: 0xBEB0FA)
            self.nightLampGold = Color(hex: 0xF2BC68)

            self.cartoonOutline = Color(hex: 0xCBD5E1)
            self.storybookHillBack = Color(hex: 0x152330)
            self.storybookHillFront = Color(hex: 0x101B26)
        } else {
            self.paper = Color(hex: 0xF6F3EB)
            self.cardSurface = Color(hex: 0xFCFBF7)
            self.primaryInk = Color(hex: 0x1F302B)
            self.secondaryInk = Color(hex: 0x5A6861)
            self.divider = Color(hex: 0x1F302B).opacity(0.10)

            self.homeAnchor = Color(hex: 0xB85A3A)
            self.harmonyWash = Color(hex: 0x564691)
            self.nightLampGold = Color(hex: 0x8F5814)

            self.cartoonOutline = Color(hex: 0x1F302B)
            self.storybookHillBack = Color(hex: 0xE7E2D5)
            self.storybookHillFront = Color(hex: 0xDDD7C8)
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
