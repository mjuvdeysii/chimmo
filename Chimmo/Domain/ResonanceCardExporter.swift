import Foundation
import SwiftUI
#if os(iOS)
import Photos
import UIKit
#endif

/// Offline PNG Resonance Postcard exporter (1080x1350 sRGB) + Meadow Skylight Keepsake exporter (1200x1540 sRGB).
/// Infused with Mosto Works signature BG5 "沁透薄荷青瓷" (Mint-Celadon #F1F7F4 / #FAFDFB / #216E61) & Nocturnal Kiln Teal (#0A1315 / #101E20 / #7AD4C2).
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
        public let scoreData: Data?

        public init(
            mode: TidestoneMode,
            ebbProgress: Double,
            durationMinutes: Int,
            completedCycles: Int = 1,
            washKind: AcousticWashKind,
            activeSoundTitle: String,
            inscription: String = "",
            isNight: Bool = false,
            generatedDate: Date = Date(),
            scoreData: Data? = nil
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
            self.scoreData = scoreData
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

    /// Deterministic offline 1200x1540 opaque PNG `草甸留影` Mint-Celadon Storybook Meadow Keepsake renderer.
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

            // Mosto Works BG5 "沁透薄荷青瓷" & Nocturnal Kiln Teal Surfaces
            let outerPaper = night
                ? UIColor(red: 10 / 255.0, green: 19 / 255.0, blue: 21 / 255.0, alpha: 1.0)
                : UIColor(red: 241 / 255.0, green: 247 / 255.0, blue: 244 / 255.0, alpha: 1.0)
            let mountSheet = night
                ? UIColor(red: 16 / 255.0, green: 30 / 255.0, blue: 32 / 255.0, alpha: 1.0)
                : UIColor(red: 250 / 255.0, green: 253 / 255.0, blue: 251 / 255.0, alpha: 1.0)
            let inkPrimary = night
                ? UIColor(red: 234 / 255.0, green: 243 / 255.0, blue: 240 / 255.0, alpha: 1.0)
                : UIColor(red: 20 / 255.0, green: 40 / 255.0, blue: 36 / 255.0, alpha: 1.0)
            let inkSecondary = night
                ? UIColor(red: 143 / 255.0, green: 174 / 255.0, blue: 167 / 255.0, alpha: 1.0)
                : UIColor(red: 69 / 255.0, green: 96 / 255.0, blue: 90 / 255.0, alpha: 1.0)
            let celadonJade = night
                ? UIColor(red: 122 / 255.0, green: 212 / 255.0, blue: 194 / 255.0, alpha: 1.0)
                : UIColor(red: 33 / 255.0, green: 110 / 255.0, blue: 97 / 255.0, alpha: 1.0)
            let kilnBisque = night
                ? UIColor(red: 227 / 255.0, green: 173 / 255.0, blue: 123 / 255.0, alpha: 1.0)
                : UIColor(red: 143 / 255.0, green: 83 / 255.0, blue: 56 / 255.0, alpha: 1.0)
            let borderGlaze = celadonJade.withAlphaComponent(night ? 0.20 : 0.16)
            let hairline = inkPrimary.withAlphaComponent(night ? 0.12 : 0.09)

            outerPaper.setFill()
            cg.fill(CGRect(origin: .zero, size: size))

            // Subtle top-left Mint-Celadon porcelain sheen on outer margin
            drawPorcelainSheen(in: cg, size: size, isNight: night)

            let sheetRect = CGRect(x: 54, y: 54, width: size.width - 108, height: size.height - 108)
            let sheetPath = UIBezierPath(roundedRect: sheetRect, cornerRadius: 30)
            mountSheet.setFill()
            sheetPath.fill()
            borderGlaze.setStroke()
            sheetPath.lineWidth = 2.0
            sheetPath.stroke()

            drawMosshiCeladonEmblem(in: cg, center: CGPoint(x: 132, y: 125), side: 38, isNight: night)

            let headerLeft = spec.scoreData == nil
                ? String(localized: "ts_postcard_header", defaultValue: "咩哞 · 草甸留影")
                : String(localized: "sky_print", defaultValue: "咩哞 · 星弦留影")
            drawText(
                headerLeft,
                font: serifFont(size: 27, weight: .semibold),
                color: inkPrimary,
                in: CGRect(x: 164, y: 108, width: 500, height: 38),
                alignment: .left,
                kern: 0.9
            )

            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy.MM.dd  HH:mm"
            let dateStr = formatter.string(from: spec.generatedDate)
            drawText(
                dateStr,
                font: serifFont(size: 21, weight: .regular, tabularNumbers: true),
                color: inkSecondary,
                in: CGRect(x: 700, y: 112, width: 388, height: 34),
                alignment: .right,
                kern: 0.6
            )

            // Main 3D Volumetric Metal Meadow Skylight Window (976 x 678) with clean CoreGraphics fallback
            let plateRect = CGRect(x: 112, y: 174, width: 976, height: 678)
            let washDesc = TidestoneWashDescriptor(rawValue: spec.washKind.rawValue) ?? .kilnOvertone
            let plateOutline = UIBezierPath(roundedRect: plateRect, cornerRadius: 24)
            let imprint = StarImprint.read(spec.scoreData)
            let stagePrint = imprint?.image(width: 976, height: 678, night: night, wash: washDesc)
            if let metalPlate = stagePrint.map({ UIImage(cgImage: $0) }) ?? MeadowMetalOffscreenRenderer.renderPlateUIImage(
                pixelWidth: Int(plateRect.width.rounded()),
                pixelHeight: Int(plateRect.height.rounded()),
                ebbProgress: spec.ebbProgress,
                isNight: night,
                phaseTime: 1.8,
                wash: washDesc,
                isPlaying: true,
                compactDetail: false,
                audioEnergy: 0.25,
                fullBleedSquare: false
            ) {
                cg.saveGState()
                plateOutline.addClip()
                metalPlate.draw(in: plateRect)
                cg.restoreGState()
            } else {
                TidestoneCoreGraphicsRenderer.drawPlate(
                    in: cg,
                    rect: plateRect,
                    ebbProgress: spec.ebbProgress,
                    isNight: night,
                    phaseTime: 1.2,
                    wash: washDesc,
                    isPlaying: true,
                    compactDetail: false
                )
            }
            borderGlaze.setStroke()
            plateOutline.lineWidth = 1.6
            plateOutline.stroke()

            drawText(
                imprint?.title ?? String(localized: "ts_plate_title", defaultValue: "山坡与天光"),
                font: serifFont(size: 22, weight: .medium),
                color: inkSecondary,
                in: CGRect(x: 116, y: 868, width: 380, height: 32),
                alignment: .left,
                kern: 0.8
            )
            drawText(
                imprint == nil ? "Mie & Mou · Meadow & Skylight" : "Mie & Mou · Star Loom",
                font: UIFont.italicSystemFont(ofSize: 19.5),
                color: celadonJade.withAlphaComponent(0.90),
                in: CGRect(x: 620, y: 868, width: 422, height: 32),
                alignment: .right,
                kern: 0.5
            )
            drawSkylightEmblem(in: cg, center: CGPoint(x: 1068, y: 883), side: 30, color: celadonJade)

            // Smooth Mint-Celadon Skylight Horizon Progress Track
            let trackY: CGFloat = 946
            let trackRect = CGRect(x: 116, y: trackY - 3.5, width: 968, height: 7)
            hairline.setFill()
            UIBezierPath(roundedRect: trackRect, cornerRadius: 3.5).fill()

            let activeW = max(14, CGFloat(spec.ebbProgress) * 968)
            celadonJade.setFill()
            UIBezierPath(roundedRect: CGRect(x: 116, y: trackY - 3.5, width: activeW, height: 7), cornerRadius: 3.5).fill()

            for th in [TidestoneStage.halfEbbThreshold, TidestoneStage.lowStrandThreshold] {
                let mx = 116 + CGFloat(th) * 968
                let dotCol = spec.ebbProgress >= th ? mountSheet : inkSecondary.withAlphaComponent(0.32)
                dotCol.setFill()
                UIBezierPath(ovalIn: CGRect(x: mx - 3.2, y: trackY - 3.2, width: 6.4, height: 6.4)).fill()
            }

            let pearlX = 116 + activeW
            celadonJade.withAlphaComponent(night ? 0.28 : 0.18).setFill()
            UIBezierPath(ovalIn: CGRect(x: pearlX - 15, y: trackY - 15, width: 30, height: 30)).fill()
            mountSheet.setFill()
            let pearl = UIBezierPath(ovalIn: CGRect(x: pearlX - 9, y: trackY - 9, width: 18, height: 18))
            pearl.fill()
            celadonJade.setStroke()
            pearl.lineWidth = 3.8
            pearl.stroke()

            let stageHeadline = "\(stage.title) · \(stage.compactReading)"
            drawText(
                stageHeadline,
                font: serifFont(size: 52, weight: .bold),
                color: inkPrimary,
                in: CGRect(x: 112, y: 998, width: 976, height: 72),
                alignment: .left,
                kern: 1.4
            )

            let bodyNote = spec.inscription.isEmpty
                ? stage.readingCaption
                : spec.inscription
            drawMultilineText(
                bodyNote,
                font: serifFont(size: 31, weight: .regular),
                color: inkPrimary.withAlphaComponent(0.92),
                in: CGRect(x: 112, y: 1094, width: 976, height: 164),
                kern: 0.65,
                lineSpacing: 14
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
                font: serifFont(size: 24, weight: .semibold, tabularNumbers: true),
                color: celadonJade,
                in: CGRect(x: 112, y: 1354, width: 600, height: 36),
                alignment: .left,
                kern: 0.45
            )

            drawText(
                spec.activeSoundTitle,
                font: serifFont(size: 24, weight: .medium),
                color: kilnBisque,
                in: CGRect(x: 720, y: 1354, width: 368, height: 36),
                alignment: .right,
                kern: 0.45
            )

            drawText(
                String(localized: "ts_postcard_footer_brand", defaultValue: "咩哞 · Mie & Mou · 磨石工坊 100% 本地离线山坡天光与室内乐"),
                font: serifFont(size: 20, weight: .regular),
                color: inkSecondary.withAlphaComponent(0.84),
                in: CGRect(x: 112, y: 1408, width: 976, height: 32),
                alignment: .left,
                kern: 0.5
            )
        }
    }

    /// Deterministic offline 1080x1350 Mint-Celadon opaque PNG renderer safe on any execution queue.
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
                ? UIColor(red: 10 / 255.0, green: 19 / 255.0, blue: 21 / 255.0, alpha: 1.0)
                : UIColor(red: 241 / 255.0, green: 247 / 255.0, blue: 244 / 255.0, alpha: 1.0)
            let surfaceColor = night
                ? UIColor(red: 16 / 255.0, green: 30 / 255.0, blue: 32 / 255.0, alpha: 1.0)
                : UIColor(red: 250 / 255.0, green: 253 / 255.0, blue: 251 / 255.0, alpha: 1.0)
            let primaryInk = night
                ? UIColor(red: 234 / 255.0, green: 243 / 255.0, blue: 240 / 255.0, alpha: 1.0)
                : UIColor(red: 20 / 255.0, green: 40 / 255.0, blue: 36 / 255.0, alpha: 1.0)
            let secondaryInk = night
                ? UIColor(red: 143 / 255.0, green: 174 / 255.0, blue: 167 / 255.0, alpha: 1.0)
                : UIColor(red: 69 / 255.0, green: 96 / 255.0, blue: 90 / 255.0, alpha: 1.0)
            let celadonJade = night
                ? UIColor(red: 122 / 255.0, green: 212 / 255.0, blue: 194 / 255.0, alpha: 1.0)
                : UIColor(red: 33 / 255.0, green: 110 / 255.0, blue: 97 / 255.0, alpha: 1.0)

            let accent = spec.pureAmbientWashOnly ? celadonJade : bandUIColor(for: spec.band, isNight: night)

            paperColor.setFill()
            cg.fill(CGRect(origin: .zero, size: size))
            drawPorcelainSheen(in: cg, size: size, isNight: night)

            let cardRect = CGRect(x: 60, y: 60, width: size.width - 120, height: size.height - 120)
            let cardPath = UIBezierPath(roundedRect: cardRect, cornerRadius: 34)
            surfaceColor.setFill()
            cardPath.fill()

            celadonJade.withAlphaComponent(night ? 0.20 : 0.16).setStroke()
            cardPath.lineWidth = 2.0
            cardPath.stroke()

            let plateRect = CGRect(x: 114, y: 192, width: 852, height: 592)
            let washDesc = TidestoneWashDescriptor(rawValue: spec.washKind.rawValue) ?? .kilnOvertone
            let cardPlateClip = UIBezierPath(roundedRect: plateRect, cornerRadius: 22)
            if let metalPlate = MeadowMetalOffscreenRenderer.renderPlateUIImage(
                pixelWidth: Int(plateRect.width.rounded()),
                pixelHeight: Int(plateRect.height.rounded()),
                ebbProgress: spec.pureAmbientWashOnly ? 0.52 : 0.86,
                isNight: night,
                phaseTime: 1.8,
                wash: washDesc,
                isPlaying: true,
                compactDetail: false,
                audioEnergy: 0.25,
                fullBleedSquare: false
            ) {
                cg.saveGState()
                cardPlateClip.addClip()
                metalPlate.draw(in: plateRect)
                cg.restoreGState()
            } else {
                TidestoneCoreGraphicsRenderer.drawPlate(
                    in: cg,
                    rect: plateRect,
                    ebbProgress: spec.pureAmbientWashOnly ? 0.52 : 0.86,
                    isNight: night,
                    phaseTime: 1.2,
                    wash: washDesc,
                    isPlaying: true,
                    compactDetail: false
                )
            }

            drawMosshiCeladonEmblem(in: cg, center: CGPoint(x: 138, y: 136), side: 44, isNight: night)

            let brandText = String(localized: "card_brand_header", defaultValue: "咩哞 · MIE & MOU")
            drawText(
                brandText,
                font: serifFont(size: 24, weight: .bold),
                color: primaryInk,
                in: CGRect(x: 174, y: 120, width: 448, height: 34),
                alignment: .left,
                kern: 1.0
            )

            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            formatter.timeStyle = .none
            let dateStr = formatter.string(from: spec.generatedDate)
            drawText(
                dateStr,
                font: serifFont(size: 21, weight: .medium, tabularNumbers: true),
                color: secondaryInk,
                in: CGRect(x: 636, y: 122, width: 328, height: 34),
                alignment: .right,
                kern: 0.5
            )

            let heroText = spec.pureAmbientWashOnly
                ? spec.washKind.title
                : spec.band.shortActionLabel
            drawText(
                heroText,
                font: serifFont(size: 88, weight: .bold),
                color: primaryInk,
                in: CGRect(x: 110, y: 822, width: 860, height: 118),
                alignment: .center,
                kern: 2.2
            )

            let bandLine = spec.pureAmbientWashOnly
                ? String(localized: "wash_pure_sub", defaultValue: "纯自然声")
                : spec.band.chineseSubtitle
            drawText(
                bandLine,
                font: serifFont(size: 36, weight: .semibold),
                color: accent,
                in: CGRect(x: 110, y: 948, width: 860, height: 50),
                alignment: .center,
                kern: 0.9
            )

            drawText(
                spec.presetTitle,
                font: serifFont(size: 29, weight: .semibold),
                color: primaryInk,
                in: CGRect(x: 110, y: 1016, width: 860, height: 42),
                alignment: .center,
                kern: 0.6
            )

            let specLine = spec.pureAmbientWashOnly
                ? String(localized: "card_pure_wash_carrier_free", defaultValue: "纯自然雨风声")
                : "\(spec.band.shortActionLabel) · \(spec.washKind.title)"
            drawText(
                specLine,
                font: serifFont(size: 24, weight: .regular),
                color: secondaryInk,
                in: CGRect(x: 110, y: 1070, width: 860, height: 36),
                alignment: .center,
                kern: 0.5
            )

            primaryInk.withAlphaComponent(0.09).setFill()
            cg.fill(CGRect(x: 180, y: 1144, width: 720, height: 1.5))

            let summaryText = spec.totalMinutes > 0
                ? String(format: String(localized: "card_minutes_footer", defaultValue: "已安静共振停留 %lld 分钟"), spec.totalMinutes)
                : String(localized: "card_quiet_footer", defaultValue: "磨石工坊 · 离线纯声学静心时刻")
            drawText(
                summaryText,
                font: serifFont(size: 23, weight: .regular),
                color: secondaryInk,
                in: CGRect(x: 110, y: 1172, width: 860, height: 40),
                alignment: .center,
                kern: 0.6
            )
        }
    }

    nonisolated private static func serifFont(size: CGFloat, weight: UIFont.Weight, tabularNumbers: Bool = false) -> UIFont {
        let base = tabularNumbers
            ? UIFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
            : UIFont.systemFont(ofSize: size, weight: weight)
        if let desc = base.fontDescriptor.withDesign(.serif) {
            return UIFont(descriptor: desc, size: size)
        }
        return base
    }

    nonisolated private static func drawText(
        _ string: String,
        font: UIFont,
        color: UIColor,
        in rect: CGRect,
        alignment: NSTextAlignment,
        kern: CGFloat = 0.0
    ) {
        let style = NSMutableParagraphStyle()
        style.alignment = alignment
        style.lineBreakMode = .byTruncatingTail
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: style,
            .kern: kern
        ]
        (string as NSString).draw(in: rect, withAttributes: attrs)
    }

    nonisolated private static func drawMultilineText(
        _ string: String,
        font: UIFont,
        color: UIColor,
        in rect: CGRect,
        kern: CGFloat = 0.4,
        lineSpacing: CGFloat = 12
    ) {
        let style = NSMutableParagraphStyle()
        style.alignment = .left
        style.lineBreakMode = .byWordWrapping
        style.lineSpacing = lineSpacing
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: style,
            .kern: kern
        ]
        (string as NSString).draw(with: rect, options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attrs, context: nil)
    }

    nonisolated private static func drawPorcelainSheen(in cg: CGContext, size: CGSize, isNight: Bool) {
        let cs = CGColorSpaceCreateDeviceRGB()
        let c0 = isNight
            ? CGColor(colorSpace: cs, components: [0.11, 0.24, 0.23, 0.28])
            : CGColor(colorSpace: cs, components: [0.80, 0.92, 0.88, 0.42])
        let c1 = CGColor(colorSpace: cs, components: [0.0, 0.0, 0.0, 0.0])
        let arr = [c0, c1].compactMap { $0 }
        guard arr.count == 2, let grad = CGGradient(colorsSpace: cs, colors: arr as CFArray, locations: [0.0, 1.0]) else { return }
        cg.drawRadialGradient(
            grad,
            startCenter: CGPoint(x: size.width * 0.16, y: size.height * 0.08),
            startRadius: 8,
            endCenter: CGPoint(x: size.width * 0.16, y: size.height * 0.08),
            endRadius: max(size.width, size.height) * 0.56,
            options: []
        )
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
        color.withAlphaComponent(0.12).setFill()
        circle.fill()
        color.withAlphaComponent(0.75).setStroke()
        circle.lineWidth = 1.8
        circle.stroke()

        let sunR = side * 0.115
        color.setFill()
        UIBezierPath(ovalIn: CGRect(x: center.x - sunR, y: center.y - side * 0.14 - sunR, width: sunR * 2, height: sunR * 2)).fill()

        let hill = UIBezierPath()
        hill.move(to: CGPoint(x: center.x - side * 0.26, y: center.y + side * 0.16))
        hill.addQuadCurve(to: CGPoint(x: center.x + side * 0.26, y: center.y + side * 0.16), controlPoint: CGPoint(x: center.x, y: center.y - side * 0.02))
        color.setStroke()
        hill.lineWidth = 2.2
        hill.lineCapStyle = .round
        hill.stroke()
    }

    nonisolated private static func drawMosshiCeladonEmblem(
        in cg: CGContext,
        center: CGPoint,
        side: CGFloat,
        isNight: Bool
    ) {
        cg.saveGState()
        defer { cg.restoreGState() }
        let r = side * 0.5
        let tileRect = CGRect(x: center.x - r, y: center.y - r, width: side, height: side)
        let tilePath = UIBezierPath(roundedRect: tileRect, cornerRadius: side * 0.24)
        let bg = isNight
            ? UIColor(red: 18 / 255.0, green: 38 / 255.0, blue: 40 / 255.0, alpha: 1.0)
            : UIColor(red: 214 / 255.0, green: 240 / 255.0, blue: 231 / 255.0, alpha: 1.0)
        bg.setFill()
        tilePath.fill()
        tilePath.addClip()

        let collarR = side * 0.36
        let sky = isNight
            ? UIColor(red: 14 / 255.0, green: 30 / 255.0, blue: 34 / 255.0, alpha: 1.0)
            : UIColor(red: 235 / 255.0, green: 248 / 255.0, blue: 243 / 255.0, alpha: 1.0)
        sky.setFill()
        UIBezierPath(ovalIn: CGRect(x: center.x - collarR, y: center.y - collarR, width: collarR * 2, height: collarR * 2)).fill()

        let sunCol = UIColor(red: 234 / 255.0, green: 168 / 255.0, blue: 96 / 255.0, alpha: 1.0)
        sunCol.setFill()
        let sr = side * 0.085
        UIBezierPath(ovalIn: CGRect(x: center.x - sr, y: center.y - side * 0.14 - sr, width: sr * 2, height: sr * 2)).fill()

        let hill = isNight
            ? UIColor(red: 29 / 255.0, green: 75 / 255.0, blue: 70 / 255.0, alpha: 1.0)
            : UIColor(red: 39 / 255.0, green: 112 / 255.0, blue: 98 / 255.0, alpha: 1.0)
        hill.setFill()
        UIBezierPath(ovalIn: CGRect(x: center.x - side * 0.36, y: center.y + side * 0.04, width: side * 0.72, height: side * 0.42)).fill()

        let rim = isNight
            ? UIColor(red: 122 / 255.0, green: 212 / 255.0, blue: 194 / 255.0, alpha: 0.65)
            : UIColor(red: 255 / 255.0, green: 255 / 255.0, blue: 255 / 255.0, alpha: 0.85)
        rim.setStroke()
        let ring = UIBezierPath(ovalIn: CGRect(x: center.x - collarR, y: center.y - collarR, width: collarR * 2, height: collarR * 2))
        ring.lineWidth = 1.6
        ring.stroke()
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
