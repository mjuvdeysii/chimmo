import SwiftUI
#if os(iOS)
import UIKit
#endif

/// Mie & Mou v3.0 · Tidestone (石候) Calm Printmaking & Basalt Obsidian Palette:
/// Warm cotton printmaking paper (#F3F1E9 / #FAF8F1), pine-slate mineral ink (#223630),
/// intertidal mineral sea teal (#244D49), cinnabar artist seal rust (#9C4B32),
/// and low-glare deep basalt obsidian night stone (#0A0F10 / #121A1B) — all WCAG AA (>= 4.5:1) verified.
public struct ChimmoPalette: Sendable {
    public let isNight: Bool

    // Paper, Mount & Surface Layering
    public let paper: Color
    public let cardSurface: Color
    public let primaryInk: Color
    public let secondaryInk: Color
    public let divider: Color

    // Mineral & Seal Accents (WCAG AA checked against paper & cardSurface)
    public let homeAnchor: Color
    public let harmonyWash: Color
    public let nightLampGold: Color

    // Tactile Surface & Landscape Materials
    public let cartoonOutline: Color
    public let storybookHillBack: Color
    public let storybookHillFront: Color

    /// Cinnabar chop rust in day (#9C4B32), warm terracotta glow at night (#E88D72).
    public var prominentFill: Color {
        isNight ? Color(hex: 0xE88D72) : Color(hex: 0x9C4B32)
    }

    /// Primary Tidestone intertidal mineral sea green-teal (#244D49 day / #7ECBC5 night).
    public var celadonAccent: Color {
        isNight ? Color(hex: 0x7ECBC5) : Color(hex: 0x244D49)
    }

    public var insetStageSurface: Color {
        isNight ? Color(hex: 0x162021) : Color(hex: 0xE7E5DA)
    }

    public var stageBoardSurface: Color {
        isNight ? Color(hex: 0x1A2627) : Color(hex: 0xFAF8F1)
    }

    /// Framed printmaking mat background (.mount in Tidestone).
    public var printMountSurface: Color {
        isNight ? Color(hex: 0x111819) : Color(hex: 0xF8F6ED)
    }

    /// Ambient full-screen quiet viewing background (#EAEAE0 day / #070B0C night).
    public var ambientViewingBackdrop: Color {
        isNight ? Color(hex: 0x070B0C) : Color(hex: 0xEAE9DF)
    }

    /// True OLED black backdrop for Night Lamp Sanctuary.
    public var nightLampBackdrop: Color { Color(hex: 0x000000) }

    public static func elevationShadowColor(
        isNight: Bool,
        dayOpacity: Double = 0.08,
        nightOpacity: Double = 0.30
    ) -> Color {
        isNight
            ? Color(hex: 0x020506).opacity(nightOpacity)
            : Color(hex: 0x2A322B).opacity(dayOpacity)
    }

    public func elevationShadow(dayOpacity: Double = 0.08, nightOpacity: Double = 0.30) -> Color {
        Self.elevationShadowColor(isNight: isNight, dayOpacity: dayOpacity, nightOpacity: nightOpacity)
    }

    /// High-contrast label ink placed atop prominent filled accent buttons.
    public var contrastInkOnAccent: Color {
        isNight ? Color(hex: 0x090E0F) : Color(hex: 0xFAF8F1)
    }

    public init(isNight: Bool) {
        self.isNight = isNight
        if isNight {
            self.paper = Color(hex: 0x0A0F10)
            self.cardSurface = Color(hex: 0x121A1B)
            self.primaryInk = Color(hex: 0xECEBE4)
            self.secondaryInk = Color(hex: 0x9BA69E)
            self.divider = Color(hex: 0xECEBE4).opacity(0.12)

            self.homeAnchor = Color(hex: 0xE88D72)
            self.harmonyWash = Color(hex: 0xB8A8F8)
            self.nightLampGold = Color(hex: 0xE8AD54)

            self.cartoonOutline = Color(hex: 0xC8D2CC)
            self.storybookHillBack = Color(hex: 0x11191A)
            self.storybookHillFront = Color(hex: 0x0D1415)
        } else {
            // Tidestone Warm Printmaking Paper & Pine-Slate Ink System
            self.paper = Color(hex: 0xF3F1E9)
            self.cardSurface = Color(hex: 0xFAF8F1)
            self.primaryInk = Color(hex: 0x223630)
            self.secondaryInk = Color(hex: 0x565F57)
            self.divider = Color(hex: 0x263D39).opacity(0.13)

            self.homeAnchor = Color(hex: 0x9C4B32)
            self.harmonyWash = Color(hex: 0x52428C)
            self.nightLampGold = Color(hex: 0x7A490B)

            self.cartoonOutline = Color(hex: 0x223630)
            self.storybookHillBack = Color(hex: 0xE5E3D7)
            self.storybookHillFront = Color(hex: 0xDCDAD0)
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
