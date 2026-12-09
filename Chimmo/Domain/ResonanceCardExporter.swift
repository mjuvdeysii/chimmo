import Foundation
import SwiftUI
#if os(iOS)
import Photos
import UIKit
#endif

/// Offline PNG Resonance Postcard exporter (1080x1350 sRGB) + Meadow Skylight Keepsake exporter (1200x1540 sRGB).
public enum ResonanceCardExporter {
    public struct Spec: Equatable, Sendable {
        public let band: BrainwaveBand
        public let beatHz: Double
        public let carrierHz: Double
        public let washKind: AcousticWashKind
        public let presetTitle: String
        public let totalMinutes: Int
        public let isNight: Bool
        public let generatedDate: Date
        public let pureAmbientWashOnly: Bool

        public init(
            band: BrainwaveBand,
            beatHz: Double,
            carrierHz: Double,
            washKind: AcousticWashKind,
            presetTitle: String,
            totalMinutes: Int,
            isNight: Bool,
            generatedDate: Date = Date(),
            pureAmbientWashOnly: Bool = false
        ) {
            self.band = band
            self.beatHz = beatHz.isFinite ? max(1.5, min(42.0, beatHz)) : band.defaultBeatHz
            self.carrierHz = carrierHz.isFinite ? max(80.0, min(440.0, carrierHz)) : band.defaultCarrierHz
            self.washKind = washKind
            self.presetTitle = presetTitle
            self.totalMinutes = max(0, min(500_000, totalMinutes))
            self.isNight = isNight
            self.generatedDate = generatedDate
            self.pureAmbientWashOnly = pureAmbientWashOnly
        }
    }

    /// Meadow Keepsake (1200x1540) picture-book postcard specification capturing exact skylight stage and optional 80-char inscription.
    public struct TidestonePostcardSpec: Equatable, Sendable {
        public let mode: TidestoneMode
        public let ebbProgress: Double
        public let durationMinutes: Int
        public let completedCycles: Int
        public let washKind: AcousticWashKind
        public let activeSoundTitle: String
        public let inscription: String
        public let isNight: Bool
        public let generatedDate: Date

        public init(
            mode: TidestoneMode,
            ebbProgress: Double,
            durationMinutes: Int,
            completedCycles: Int = 1,
            washKind: AcousticWashKind,
            activeSoundTitle: String,
            inscription: String = "",
            isNight: Bool = false,
            generatedDate: Date = Date()
        ) {
            self.mode = mode
            self.ebbProgress = ebbProgress.isFinite ? max(0.0, min(1.0, ebbProgress)) : 0.0
            self.durationMinutes = max(1, min(180, durationMinutes))
            self.completedCycles = max(0, min(99, completedCycles))
            self.washKind = washKind
            self.activeSoundTitle = activeSoundTitle
            self.inscription = String(inscription.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
            self.isNight = isNight
            self.generatedDate = generatedDate
        }
    }

    public enum ExportError: LocalizedError {
        case encodingFailed
        case diskWriteFailed
        case photoPermissionDenied
        case photoSaveFailed

        public var errorDescription: String? {
            switch self {
            case .encodingFailed:
                return String(localized: "card_err_encode", defaultValue: "无法编码共鸣明信片 PNG 数据")
            case .diskWriteFailed:
                return String(localized: "card_err_write", defaultValue: "本地临时卡片写入失败，请检查可用空间")
            case .photoPermissionDenied:
                return String(localized: "card_err_photo_perm", defaultValue: "未开启相册添加权限，请通过下方分享按钮保存卡片")
            case .photoSaveFailed:
                return String(localized: "card_err_photo_save", defaultValue: "保存到相册失败，请稍后重试")
            }
        }
    }

    #if os(iOS)
    public static func renderCardImage(spec: Spec) async -> UIImage {
        await Task.detached(priority: .userInitiated) {
            buildCardImage(spec: spec)
        }.value
    }

    public static func renderTidestonePostcardImage(spec: TidestonePostcardSpec) async -> UIImage {
        await Task.detached(priority: .userInitiated) {
            buildTidestonePostcardImage(spec: spec)
        }.value
    }

    public static func exportPNGFile(spec: Spec) async throws -> URL {
        let image = await renderCardImage(spec: spec)
        return try await writePNGFile(from: image, band: spec.band, date: spec.generatedDate)
    }

    public static func writePNGFile(from image: UIImage, band: BrainwaveBand, date: Date) async throws -> URL {
        guard let data = image.pngData() else {
            throw ExportError.encodingFailed
        }
        let stamp = Int(date.timeIntervalSince1970)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("MieAndMou-Meadow-\(band.rawValue)-\(stamp).png")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            throw ExportError.diskWriteFailed
        }
    }

    public static func saveImageToPhotos(_ image: UIImage) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw ExportError.photoPermissionDenied
        }
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            } completionHandler: { success, error in
                if success && error == nil {
                    cont.resume()
                } else {
                    cont.resume(throwing: ExportError.photoSaveFailed)
                }
            }
        }
    }

    /// Deterministic offline 1200x1540 opaque PNG `草甸留影` Storybook Meadow Keepsake renderer.
    nonisolated public static func buildTidestonePostcardImage(spec: TidestonePostcardSpec) -> UIImage {
        let size = CGSize(width: 1200, height: 1540)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)

        return renderer.image { ctx in
            let cg = ctx.cgContext
            let night = spec.isNight
            let stage = TidestoneStage.from(ebbProgress: spec.ebbProgress)

            let outerPaper = night
                ? UIColor(red: 12 / 255.0, green: 19 / 255.0, blue: 27 / 255.0, alpha: 1.0)
                : UIColor(red: 246 / 255.0, green: 243 / 255.0, blue: 235 / 255.0, alpha: 1.0)
            let mountSheet = night
                ? UIColor(red: 19 / 255.0, green: 30 / 255.0, blue: 41 / 255.0, alpha: 1.0)
                : UIColor(red: 252 / 255.0, green: 251 / 255.0, blue: 247 / 255.0, alpha: 1.0)
            let inkPrimary = night
                ? UIColor(red: 240 / 255.0, green: 237 / 255.0, blue: 230 / 255.0, alpha: 1.0)
                : UIColor(red: 31 / 255.0, green: 48 / 255.0, blue: 43 / 255.0, alpha: 1.0)
            let inkSecondary = night
                ? UIColor(red: 154 / 255.0, green: 170 / 255.0, blue: 184 / 255.0, alpha: 1.0)
                : UIColor(red: 90 / 255.0, green: 104 / 255.0, blue: 97 / 255.0, alpha: 1.0)
            let warmAccent = night
                ? UIColor(red: 240 / 255.0, green: 154 / 255.0, blue: 126 / 255.0, alpha: 1.0)
                : UIColor(red: 184 / 255.0, green: 90 / 255.0, blue: 58 / 255.0, alpha: 1.0)
            let sageAccent = night
                ? UIColor(red: 124 / 255.0, green: 212 / 255.0, blue: 194 / 255.0, alpha: 1.0)
                : UIColor(red: 43 / 255.0, green: 107 / 255.0, blue: 94 / 255.0, alpha: 1.0)
            let hairline = inkPrimary.withAlphaComponent(night ? 0.14 : 0.11)

            outerPaper.setFill()
            cg.fill(CGRect(origin: .zero, size: size))

            let sheetRect = CGRect(x: 56, y: 56, width: size.width - 112, height: size.height - 112)
            let sheetPath = UIBezierPath(roundedRect: sheetRect, cornerRadius: 28)
            mountSheet.setFill()
            sheetPath.fill()
            hairline.setStroke()
            sheetPath.lineWidth = 2.0
            sheetPath.stroke()

            let headerLeft = String(localized: "ts_postcard_header", defaultValue: "咩哞 · 草甸留影")
            drawText(
                headerLeft,
                font: serifFont(size: 28, weight: .semibold),
                color: inkPrimary,
                in: CGRect(x: 112, y: 108, width: 520, height: 38),
                alignment: .left
            )

            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy.MM.dd  HH:mm"
            let dateStr = formatter.string(from: spec.generatedDate)
            drawText(
                dateStr,
                font: roundedFont(size: 22, weight: .medium, tabularNumbers: true),
                color: inkSecondary,
                in: CGRect(x: 700, y: 112, width: 388, height: 34),
                alignment: .right
            )

            // Main Smooth Vector Meadow Skylight Picture-Book Window (976 x 678)
            let plateRect = CGRect(x: 112, y: 174, width: 976, height: 678)
            let washDesc = TidestoneWashDescriptor(rawValue: spec.washKind.rawValue) ?? .kilnOvertone
            TidestoneCoreGraphicsRenderer.drawPlate(
                in: cg,
                rect: plateRect,
                ebbProgress: spec.ebbProgress,
                isNight: night,
                phaseTime: 0.0,
                wash: washDesc,
                isPlaying: true,
                compactDetail: false
            )
            let plateOutline = UIBezierPath(roundedRect: plateRect, cornerRadius: 24)
            hairline.setStroke()
            plateOutline.lineWidth = 1.6
            plateOutline.stroke()

            drawText(
                String(localized: "ts_plate_title", defaultValue: "山坡与天光"),
                font: serifFont(size: 22, weight: .medium),
                color: inkSecondary,
                in: CGRect(x: 116, y: 868, width: 380, height: 32),
                alignment: .left
            )
            drawText(
                "Mie & Mou · Meadow & Skylight",
                font: UIFont.italicSystemFont(ofSize: 20),
                color: inkSecondary,
                in: CGRect(x: 640, y: 868, width: 396, height: 32),
                alignment: .right
            )
            drawSkylightEmblem(in: cg, center: CGPoint(x: 1066, y: 883), side: 32, color: warmAccent)

            // Smooth Skylight Horizon Progress Track
            let trackY: CGFloat = 948
            let trackRect = CGRect(x: 116, y: trackY - 4, width: 968, height: 8)
            hairline.setFill()
            UIBezierPath(roundedRect: trackRect, cornerRadius: 4).fill()

            let activeW = max(12, CGFloat(spec.ebbProgress) * 968)
            sageAccent.setFill()
            UIBezierPath(roundedRect: CGRect(x: 116, y: trackY - 4, width: activeW, height: 8), cornerRadius: 4).fill()

            let pearlX = 116 + activeW
            mountSheet.setFill()
            let pearl = UIBezierPath(ovalIn: CGRect(x: pearlX - 10, y: trackY - 10, width: 20, height: 20))
            pearl.fill()
            warmAccent.setStroke()
            pearl.lineWidth = 4.0
            pearl.stroke()

            let stageHeadline = "\(stage.title) · \(stage.compactReading)"
            drawText(
                stageHeadline,
                font: serifFont(size: 54, weight: .bold),
                color: inkPrimary,
                in: CGRect(x: 112, y: 1000, width: 976, height: 74),
                alignment: .left
            )

            let bodyNote = spec.inscription.isEmpty
                ? stage.readingCaption
                : spec.inscription
            drawMultilineText(
                bodyNote,
                font: serifFont(size: 32, weight: .regular),
                color: inkPrimary.withAlphaComponent(0.92),
                in: CGRect(x: 112, y: 1098, width: 976, height: 150)
            )

            hairline.setFill()
            cg.fill(CGRect(x: 112, y: 1324, width: 976, height: 1.5))

            let metaLeft: String = {
                switch spec.mode {
                case .focus:
                    return String(
                        format: String(localized: "ts_postcard_meta_focus_fmt", defaultValue: "专注时光 %lld 分钟 · 天光 %lld%%"),
                        Int64(spec.durationMinutes),
                        Int64((spec.ebbProgress * 100.0).rounded())
                    )
                case .pomodoro:
                    return String(
                        format: String(localized: "ts_postcard_meta_pomo_fmt", defaultValue: "番茄节律 %lld 分钟 · 今日第 %lld 节"),
                        Int64(spec.durationMinutes),
                        Int64(max(1, spec.completedCycles))
                    )
                case .whiteNoise:
                    return String(localized: "ts_postcard_meta_wn", defaultValue: "山坡常伴 · 纯离线自然白噪音")
                }
            }()

            drawText(
                metaLeft,
                font: roundedFont(size: 24, weight: .semibold, tabularNumbers: true),
                color: warmAccent,
                in: CGRect(x: 112, y: 1354, width: 600, height: 36),
                alignment: .left
            )

            drawText(
                spec.activeSoundTitle,
                font: roundedFont(size: 24, weight: .medium),
                color: inkSecondary,
                in: CGRect(x: 720, y: 1354, width: 368, height: 36),
                alignment: .right
            )

            drawText(
                String(localized: "ts_postcard_footer_brand", defaultValue: "咩哞 · Mie & Mou · 100% 本地离线山坡天光与自然声景"),
                font: roundedFont(size: 21, weight: .regular),
                color: inkSecondary.withAlphaComponent(0.82),
                in: CGRect(x: 112, y: 1408, width: 976, height: 32),
                alignment: .left
            )
        }
    }

    /// Deterministic offline 1080x1350 opaque PNG renderer safe on any execution queue.
    nonisolated public static func buildCardImage(spec: Spec) -> UIImage {
        let size = CGSize(width: 1080, height: 1350)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)

        return renderer.image { ctx in
            let cg = ctx.cgContext
            let night = spec.isNight

            let paperColor = night
                ? UIColor(red: 12 / 255.0, green: 19 / 255.0, blue: 27 / 255.0, alpha: 1.0)
                : UIColor(red: 246 / 255.0, green: 243 / 255.0, blue: 235 / 255.0, alpha: 1.0)
            let surfaceColor = night
                ? UIColor(red: 19 / 255.0, green: 30 / 255.0, blue: 41 / 255.0, alpha: 1.0)
                : UIColor(red: 252 / 255.0, green: 251 / 255.0, blue: 247 / 255.0, alpha: 1.0)
            let primaryInk = night
                ? UIColor(red: 240 / 255.0, green: 237 / 255.0, blue: 230 / 255.0, alpha: 1.0)
                : UIColor(red: 31 / 255.0, green: 48 / 255.0, blue: 43 / 255.0, alpha: 1.0)
            let secondaryInk = night
                ? UIColor(red: 154 / 255.0, green: 170 / 255.0, blue: 184 / 255.0, alpha: 1.0)
                : UIColor(red: 90 / 255.0, green: 104 / 255.0, blue: 97 / 255.0, alpha: 1.0)

            let accent = bandUIColor(for: spec.band, isNight: night)

            paperColor.setFill()
            cg.fill(CGRect(origin: .zero, size: size))

            let cardRect = CGRect(x: 64, y: 64, width: size.width - 128, height: size.height - 128)
            let cardPath = UIBezierPath(roundedRect: cardRect, cornerRadius: 36)
            surfaceColor.setFill()
            cardPath.fill()

            primaryInk.withAlphaComponent(night ? 0.14 : 0.11).setStroke()
            cardPath.lineWidth = 2.5
            cardPath.stroke()

            let plateRect = CGRect(x: 116, y: 196, width: 848, height: 588)
            let washDesc = TidestoneWashDescriptor(rawValue: spec.washKind.rawValue) ?? .kilnOvertone
            TidestoneCoreGraphicsRenderer.drawPlate(
                in: cg,
                rect: plateRect,
                ebbProgress: spec.pureAmbientWashOnly ? 0.52 : 0.86,
                isNight: night,
                wash: washDesc,
                isPlaying: true,
                compactDetail: false
            )

            drawKilnDuoEmblem(in: cg, origin: CGPoint(x: 116, y: 112), accent: accent, ink: primaryInk, isNight: night)

            let brandText = String(localized: "card_brand_header", defaultValue: "咩哞 · MIE & MOU")
            drawText(
                brandText,
                font: roundedFont(size: 24, weight: .bold),
                color: secondaryInk,
                in: CGRect(x: 188, y: 122, width: 436, height: 34),
                alignment: .left
            )

            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            formatter.timeStyle = .none
            let dateStr = formatter.string(from: spec.generatedDate)
            drawText(
                dateStr,
                font: roundedFont(size: 22, weight: .medium),
                color: secondaryInk,
                in: CGRect(x: 636, y: 122, width: 328, height: 34),
                alignment: .right
            )

            let heroText = spec.pureAmbientWashOnly
                ? spec.washKind.title
                : spec.band.shortActionLabel
            drawText(
                heroText,
                font: serifFont(size: 92, weight: .bold),
                color: primaryInk,
                in: CGRect(x: 110, y: 824, width: 860, height: 122),
                alignment: .center
            )

            let bandLine = spec.pureAmbientWashOnly
                ? String(localized: "wash_pure_sub", defaultValue: "纯自然声")
                : spec.band.chineseSubtitle
            drawText(
                bandLine,
                font: roundedFont(size: 38, weight: .bold),
                color: accent,
                in: CGRect(x: 110, y: 948, width: 860, height: 50),
                alignment: .center
            )

            drawText(
                spec.presetTitle,
                font: roundedFont(size: 30, weight: .semibold),
                color: primaryInk,
                in: CGRect(x: 110, y: 1016, width: 860, height: 42),
                alignment: .center
            )

            let specLine = spec.pureAmbientWashOnly
                ? String(localized: "card_pure_wash_carrier_free", defaultValue: "纯自然雨风声")
                : "\(spec.band.shortActionLabel) · \(spec.washKind.title)"
            drawText(
                specLine,
                font: roundedFont(size: 25, weight: .medium),
                color: secondaryInk,
                in: CGRect(x: 110, y: 1070, width: 860, height: 36),
                alignment: .center
            )

            primaryInk.withAlphaComponent(0.10).setFill()
            cg.fill(CGRect(x: 180, y: 1144, width: 720, height: 2))

            let summaryText = spec.totalMinutes > 0
                ? String(format: String(localized: "card_minutes_footer", defaultValue: "已安静共振停留 %lld 分钟"), spec.totalMinutes)
                : String(localized: "card_quiet_footer", defaultValue: "离线纯声学静心时刻 · 安静聆听")
            drawText(
                summaryText,
                font: roundedFont(size: 25, weight: .medium),
                color: secondaryInk,
                in: CGRect(x: 110, y: 1172, width: 860, height: 40),
                alignment: .center
            )
        }
    }

    nonisolated private static func serifFont(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        if let desc = base.fontDescriptor.withDesign(.serif) {
            return UIFont(descriptor: desc, size: size)
        }
        return base
    }

    nonisolated private static func roundedFont(size: CGFloat, weight: UIFont.Weight, tabularNumbers: Bool = false) -> UIFont {
        let base = tabularNumbers
            ? UIFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
            : UIFont.systemFont(ofSize: size, weight: weight)
        if let desc = base.fontDescriptor.withDesign(.rounded) {
            return UIFont(descriptor: desc, size: size)
        }
        return base
    }

    nonisolated private static func drawText(
        _ string: String,
        font: UIFont,
        color: UIColor,
        in rect: CGRect,
        alignment: NSTextAlignment
    ) {
        let style = NSMutableParagraphStyle()
        style.alignment = alignment
        style.lineBreakMode = .byTruncatingTail
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: style
        ]
        (string as NSString).draw(in: rect, withAttributes: attrs)
    }

    nonisolated private static func drawMultilineText(
        _ string: String,
        font: UIFont,
        color: UIColor,
        in rect: CGRect
    ) {
        let style = NSMutableParagraphStyle()
        style.alignment = .left
        style.lineBreakMode = .byWordWrapping
        style.lineSpacing = 10
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: style
        ]
        (string as NSString).draw(with: rect, options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attrs, context: nil)
    }

    nonisolated private static func drawSkylightEmblem(
        in cg: CGContext,
        center: CGPoint,
        side: CGFloat,
        color: UIColor
    ) {
        cg.saveGState()
        defer { cg.restoreGState() }
        let r = side * 0.46
        let circle = UIBezierPath(ovalIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
        color.withAlphaComponent(0.10).setFill()
        circle.fill()
        color.withAlphaComponent(0.75).setStroke()
        circle.lineWidth = 2.0
        circle.stroke()

        let sunR = side * 0.12
        color.setFill()
        UIBezierPath(ovalIn: CGRect(x: center.x - sunR, y: center.y - side * 0.14 - sunR, width: sunR * 2, height: sunR * 2)).fill()

        let hill = UIBezierPath()
        hill.move(to: CGPoint(x: center.x - side * 0.26, y: center.y + side * 0.16))
        hill.addQuadCurve(to: CGPoint(x: center.x + side * 0.26, y: center.y + side * 0.16), controlPoint: CGPoint(x: center.x, y: center.y - side * 0.02))
        color.setStroke()
        hill.lineWidth = 2.4
        hill.lineCapStyle = .round
        hill.stroke()
    }

    nonisolated private static func drawKilnDuoEmblem(
        in cg: CGContext,
        origin: CGPoint,
        accent: UIColor,
        ink: UIColor,
        isNight: Bool
    ) {
        let center = CGPoint(x: origin.x + 26, y: origin.y + 24)
        let outerR: CGFloat = 22
        let dishFill = isNight
            ? UIColor(red: 22 / 255.0, green: 34 / 255.0, blue: 45 / 255.0, alpha: 1.0)
            : UIColor(red: 236 / 255.0, green: 231 / 255.0, blue: 220 / 255.0, alpha: 1.0)
        dishFill.setFill()
        UIBezierPath(ovalIn: CGRect(x: center.x - outerR, y: center.y - outerR, width: outerR * 2, height: outerR * 2)).fill()

        let groove = ink.withAlphaComponent(isNight ? 0.22 : 0.16)
        for rad in [CGFloat(22), CGFloat(15), CGFloat(9.5)] {
            let ring = UIBezierPath(ovalIn: CGRect(x: center.x - rad, y: center.y - rad, width: rad * 2, height: rad * 2))
            groove.setStroke()
            ring.lineWidth = rad == 22 ? 2.0 : 1.4
            ring.stroke()
        }

        let beadR: CGFloat = 5.5
        accent.setFill()
        UIBezierPath(ovalIn: CGRect(x: center.x - beadR, y: center.y - beadR, width: beadR * 2, height: beadR * 2)).fill()
    }

    nonisolated private static func bandUIColor(for band: BrainwaveBand, isNight: Bool) -> UIColor {
        let hex = isNight ? band.accentHexNight : band.accentHexLight
        let r = CGFloat((hex >> 16) & 0xFF) / 255.0
        let g = CGFloat((hex >> 8) & 0xFF) / 255.0
        let b = CGFloat(hex & 0xFF) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: 1.0)
    }
    #endif
}
