import SwiftUI
#if os(iOS)
import UIKit
#endif

/// Mie & Mou architectural porcelain & midnight obsidian acoustic palette:
/// Crisp neutral architectural white (#F5F7FA / #FFFFFF) and deep night slate (#080B12)
/// with WCAG AA (>= 4.5:1) verified ceramic & optical accents.
public struct ChimmoPalette: Sendable {
    public let isNight: Bool

    // Porcelain & Surface Layering
    public let paper: Color
    public let cardSurface: Color
    public let primaryInk: Color
    public let secondaryInk: Color
    public let divider: Color

    // Acoustic Accents (WCAG AA checked against paper & cardSurface)
    public let homeAnchor: Color
    public let harmonyWash: Color
    public let nightLampGold: Color

    // Tactile Surface & Landscape Materials
    public let cartoonOutline: Color
    public let storybookHillBack: Color
    public let storybookHillFront: Color

    public var prominentFill: Color {
        isNight ? Color(hex: 0xF29476) : Color(hex: 0xA63C28)
    }

    public var celadonAccent: Color {
        isNight ? Color(hex: 0x7ECBC5) : Color(hex: 0x2B6865)
    }

    public var insetStageSurface: Color {
        isNight ? Color(hex: 0x0E1422) : Color(hex: 0xECEFF6)
    }

    public var stageBoardSurface: Color {
        isNight ? Color(hex: 0x141B2D) : Color(hex: 0xFFFFFF)
    }

    /// True OLED black backdrop for Night Lamp Sanctuary.
    public var nightLampBackdrop: Color { Color(hex: 0x000000) }

    public static func elevationShadowColor(
        isNight: Bool,
        dayOpacity: Double = 0.08,
        nightOpacity: Double = 0.28
    ) -> Color {
        isNight
            ? Color(hex: 0x02040A).opacity(nightOpacity)
            : Color(hex: 0x0F172A).opacity(dayOpacity)
    }

    public func elevationShadow(dayOpacity: Double = 0.08, nightOpacity: Double = 0.28) -> Color {
        Self.elevationShadowColor(isNight: isNight, dayOpacity: dayOpacity, nightOpacity: nightOpacity)
    }

    /// High-contrast label ink placed atop prominent filled accent buttons (dark ink on night pastel accents).
    public var contrastInkOnAccent: Color {
        isNight ? Color(hex: 0x080B12) : Color(hex: 0xFFFFFF)
    }

    public init(isNight: Bool) {
        self.isNight = isNight
        if isNight {
            self.paper = Color(hex: 0x080B12)
            self.cardSurface = Color(hex: 0x121826)
            self.primaryInk = Color(hex: 0xF1F5F9)
            self.secondaryInk = Color(hex: 0x94A3B8)
            self.divider = Color(hex: 0xF1F5F9).opacity(0.12)

            self.homeAnchor = Color(hex: 0xF29476)
            self.harmonyWash = Color(hex: 0xBAA3FF)
            self.nightLampGold = Color(hex: 0xFFB84D)

            self.cartoonOutline = Color(hex: 0xCBD5E1)
            self.storybookHillBack = Color(hex: 0x0F1626)
            self.storybookHillFront = Color(hex: 0x0C1220)
        } else {
            self.paper = Color(hex: 0xF5F7FA)
            self.cardSurface = Color(hex: 0xFFFFFF)
            self.primaryInk = Color(hex: 0x141821)
            self.secondaryInk = Color(hex: 0x4B5568)
            self.divider = Color(hex: 0x0F172A).opacity(0.10)

            self.homeAnchor = Color(hex: 0xA63C28)
            self.harmonyWash = Color(hex: 0x5B3FA6)
            // Darkened amber for >= 5.5:1 WCAG AA contrast on crisp white/slate surfaces
            self.nightLampGold = Color(hex: 0x7D4806)

            self.cartoonOutline = Color(hex: 0x1E293B)
            self.storybookHillBack = Color(hex: 0xE6EBF3)
            self.storybookHillFront = Color(hex: 0xDCE3EE)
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
