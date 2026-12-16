import Foundation
import QuartzCore
import SwiftUI

/// Four foundational acoustic entrainment frequency bands.
public enum BrainwaveBand: String, CaseIterable, Identifiable, Codable, Sendable {
    case delta
    case theta
    case alpha
    case gamma

    public var id: String { rawValue }

    public var bandIndex: Int {
        switch self {
        case .delta: return 0
        case .theta: return 1
        case .alpha: return 2
        case .gamma: return 3
        }
    }

    public var title: String {
        switch self {
        case .delta: return "Delta"
        case .theta: return "Theta"
        case .alpha: return "Alpha"
        case .gamma: return "Gamma"
        }
    }

    public var chineseSubtitle: String {
        switch self {
        case .delta: return String(localized: "band_sub_delta", defaultValue: "深睡休整")
        case .theta: return String(localized: "band_sub_theta", defaultValue: "浅眠冥想")
        case .alpha: return String(localized: "band_sub_alpha", defaultValue: "松弛心流")
        case .gamma: return String(localized: "band_sub_gamma", defaultValue: "清澈聚焦")
        }
    }

    public var shortActionLabel: String {
        switch self {
        case .delta: return String(localized: "band_short_delta", defaultValue: "深睡")
        case .theta: return String(localized: "band_short_theta", defaultValue: "放空")
        case .alpha: return String(localized: "band_short_alpha", defaultValue: "心流")
        case .gamma: return String(localized: "band_short_gamma", defaultValue: "专注")
        }
    }

    public var hzRangeLabel: String {
        switch self {
        case .delta: return "1.5–4 Hz"
        case .theta: return "4–8 Hz"
        case .alpha: return "8–14 Hz"
        case .gamma: return "38–42 Hz"
        }
    }

    public var defaultBeatHz: Double {
        switch self {
        case .delta: return 2.2
        case .theta: return 5.0
        case .alpha: return 8.5
        case .gamma: return 40.0
        }
    }

    public var defaultCarrierHz: Double {
        switch self {
        case .delta: return 110.0
        case .theta: return 136.1
        case .alpha: return 164.8
        case .gamma: return 174.0
        }
    }

    public var minBeatHz: Double {
        switch self {
        case .delta: return 1.5
        case .theta: return 4.0
        case .alpha: return 8.0
        case .gamma: return 32.0
        }
    }

    public var maxBeatHz: Double {
        switch self {
        case .delta: return 4.0
        case .theta: return 8.0
        case .alpha: return 14.0
        case .gamma: return 42.0
        }
    }

    public var defaultWashKind: AcousticWashKind {
        switch self {
        case .delta: return .rainBrown
        case .theta: return .kilnOvertone
        case .alpha: return .breezePink
        case .gamma: return .mistWhite
        }
    }

    /// Ambient-first default 3-track mix (white noise, gentle wave, warm music) tailored for relaxed listening.
    public var defaultTrioBalance: (noise: Double, wave: Double, music: Double) {
        switch self {
        case .delta: return (noise: 0.72, wave: 0.32, music: 0.40)
        case .theta: return (noise: 0.64, wave: 0.34, music: 0.52)
        case .alpha: return (noise: 0.58, wave: 0.36, music: 0.48)
        case .gamma: return (noise: 0.50, wave: 0.42, music: 0.32)
        }
    }

    public var defaultMusicCapsuleID: String {
        switch self {
        case .delta: return "claire_de_lune"
        case .theta: return "the_swan"
        case .alpha: return "gymnopedie"
        case .gamma: return "stardust_counterpoint"
        }
    }

    public var sensoryDescription: String {
        switch self {
        case .delta:
            return String(localized: "band_desc_delta", defaultValue: "极缓轻柔的深空慢波，衬在绵密夜雨声里，适合深夜慢慢落定。")
        case .theta:
            return String(localized: "band_desc_theta", defaultValue: "温软漂浮的摇篮节律，叠入轻柔浪声与五度暖音，适合放空与睡前过渡。")
        case .alpha:
            return String(localized: "band_desc_alpha", defaultValue: "松弛平顺的白昼节律，在保持头脑清爽的同时慢慢卸下紧绷感。")
        case .gamma:
            return String(localized: "band_desc_gamma", defaultValue: "40 拍/秒轻晰微振，藏在柔润纯白噪底层里，温和陪伴专注思考。")
        }
    }

    public var scaleModeEquivalent: ScaleMode {
        switch self {
        case .delta: return .wistfulMinor
        case .theta: return .forestDorian
        case .alpha: return .goldenMixolydian
        case .gamma: return .cloudLydian
        }
    }

    public var iconName: String {
        switch self {
        case .delta: return "moon.stars"
        case .theta: return "wind"
        case .alpha: return "circle.dotted.and.circle"
        case .gamma: return "sparkles"
        }
    }

    /// WCAG AA verified band colors against light shelfSurface and dark backgrounds.
    public func accentColor(isNight: Bool) -> Color {
        switch (self, isNight) {
        case (.delta, false): return Color(hex: 0x6246A8)
        case (.delta, true): return Color(hex: 0xBAA3FF)
        case (.theta, false): return Color(hex: 0xA63C28)
        case (.theta, true): return Color(hex: 0xF29476)
        case (.alpha, false): return Color(hex: 0x2B6865)
        case (.alpha, true): return Color(hex: 0x7ECBC5)
        case (.gamma, false): return Color(hex: 0x256291)
        case (.gamma, true): return Color(hex: 0x78BAFA)
        }
    }

    public var accentHexLight: UInt32 {
        switch self {
        case .delta: return 0x6246A8
        case .theta: return 0xA63C28
        case .alpha: return 0x2B6865
        case .gamma: return 0x256291
        }
    }

    public var accentHexNight: UInt32 {
        switch self {
        case .delta: return 0xBAA3FF
        case .theta: return 0xF29476
        case .alpha: return 0x7ECBC5
        case .gamma: return 0x78BAFA
        }
    }
}

/// Offline physical-modeled ambient natural sound bed varieties.
public enum AcousticWashKind: String, CaseIterable, Identifiable, Codable, Sendable {
    case rainBrown
    case streamWater
    case breezePink
    case distantThunder
    case kilnOvertone
    case mistWhite

    public var id: String { rawValue }

    /// Integer index passed directly to FeltPianoSynth real-time render callback (zero allocations).
    public var synthModeIndex: Int {
        switch self {
        case .rainBrown: return 0
        case .streamWater: return 1
        case .breezePink: return 2
        case .distantThunder: return 3
        case .kilnOvertone: return 4
        case .mistWhite: return 5
        }
    }

    public var title: String {
        switch self {
        case .rainBrown: return String(localized: "wash_rain_brown", defaultValue: "细雨")
        case .streamWater: return String(localized: "wash_stream_water", defaultValue: "溪流")
        case .breezePink: return String(localized: "wash_breeze_pink", defaultValue: "山风")
        case .distantThunder: return String(localized: "wash_distant_thunder", defaultValue: "远雷")
        case .kilnOvertone: return String(localized: "wash_kiln_overtone", defaultValue: "海浪")
        case .mistWhite: return String(localized: "wash_mist_white", defaultValue: "白噪")
        }
    }

    public var iconName: String {
        switch self {
        case .rainBrown: return "cloud.rain.fill"
        case .streamWater: return "drop.fill"
        case .breezePink: return "wind"
        case .distantThunder: return "cloud.bolt.rain.fill"
        case .kilnOvertone: return "water.waves"
        case .mistWhite: return "cloud.fog.fill"
        }
    }

    public var noiseGain: Double {
        switch self {
        case .rainBrown: return 0.22
        case .streamWater: return 0.20
        case .breezePink: return 0.21
        case .distantThunder: return 0.25
        case .kilnOvertone: return 0.21
        case .mistWhite: return 0.16
        }
    }

    public var noiseColor: Double {
        switch self {
        case .rainBrown: return 0.14
        case .streamWater: return 0.36
        case .breezePink: return 0.28
        case .distantThunder: return 0.10
        case .kilnOvertone: return 0.22
        case .mistWhite: return 0.56
        }
    }

    public var overtoneWarmth: Double {
        switch self {
        case .rainBrown: return 0.72
        case .streamWater: return 0.78
        case .breezePink: return 0.76
        case .distantThunder: return 0.70
        case .kilnOvertone: return 0.88
        case .mistWhite: return 0.68
        }
    }

    public var companionNote: String {
        switch self {
        case .rainBrown: return String(localized: "wash_note_rain", defaultValue: "细密舒缓的屋檐雨声叠加微雨滴落，温和遮蔽窗外杂音。")
        case .streamWater: return String(localized: "wash_note_stream", defaultValue: "清澈山涧流水配合轻巧水泡叮咚，流动中慢慢平静下来。")
        case .breezePink: return String(localized: "wash_note_breeze", defaultValue: "缓缓起伏的林间风声，松软透气，像窗边吹来的微风。")
        case .distantThunder: return String(localized: "wash_note_thunder", defaultValue: "安静夜雨配天边缓缓滚过的远雷，沉稳安逸不惊扰。")
        case .kilnOvertone: return String(localized: "wash_note_kiln", defaultValue: "远海微风与柔和浪涌轻缓起伏，像在海岸远坡静听呼吸。")
        case .mistWhite: return String(localized: "wash_note_mist", defaultValue: "柔滑不刺耳的纯白噪音幕布，轻轻隔离周围对话与环境音。")
        }
    }
}

/// Curated circadian soundscapes covering all 4 bands (12 total presets).
public struct ResonancePreset: Identifiable, Equatable, Codable, Sendable {
    public enum HourWindow: String, Codable, Sendable {
        case morning
        case afternoon
        case evening
        case midnight
    }

    public let id: String
    public let titleKey: String
    public let defaultTitle: String
    public let subtitleKey: String
    public let defaultSubtitle: String
    public let band: BrainwaveBand
    public let beatHz: Double
    public let carrierHz: Double
    public let washKind: AcousticWashKind
    public let hourWindow: HourWindow
    public let durationHintMinutes: Int

    public var title: String {
        Bundle.main.localizedString(forKey: titleKey, value: defaultTitle, table: nil)
    }

    public var subtitle: String {
        Bundle.main.localizedString(forKey: subtitleKey, value: defaultSubtitle, table: nil)
    }

    /// Visual 3-track balance signature (noise, wave, music) derived cleanly from the preset's acoustics.
    public var trioSignature: (noise: Double, wave: Double, music: Double) {
        let n = max(0.18, min(0.95, washKind.noiseGain / 0.25 * 0.68))
        let w = max(0.28, min(0.92, band.defaultTrioBalance.wave))
        let m = max(0.22, min(0.85, band.defaultTrioBalance.music))
        return (noise: n, wave: w, music: m)
    }

    public static let all: [ResonancePreset] = [
        ResonancePreset(
            id: "alpha_morning_dew",
            titleKey: "preset_alpha_morning_dew_title", defaultTitle: "朝露晴空 · 10 Hz",
            subtitleKey: "preset_alpha_morning_dew_sub", defaultSubtitle: "清晨唤醒，明快不躁的溪水轻流心流声场",
            band: .alpha, beatHz: 10.0, carrierHz: 164.8, washKind: .streamWater, hourWindow: .morning, durationHintMinutes: 15
        ),
        ResonancePreset(
            id: "gamma_clear_desk",
            titleKey: "preset_gamma_clear_desk_title", defaultTitle: "木桌清澈 · 40 Hz",
            subtitleKey: "preset_gamma_clear_desk_sub", defaultSubtitle: "早晨阅读与创作前的明晰高频专注锚",
            band: .gamma, beatHz: 40.0, carrierHz: 174.0, washKind: .mistWhite, hourWindow: .morning, durationHintMinutes: 25
        ),
        ResonancePreset(
            id: "alpha_ceramic_porch",
            titleKey: "preset_alpha_ceramic_porch_title", defaultTitle: "瓷檐微风 · 9 Hz",
            subtitleKey: "preset_alpha_ceramic_porch_sub", defaultSubtitle: "温柔海浪与暖泛音托住轻松呼吸感",
            band: .alpha, beatHz: 9.0, carrierHz: 164.8, washKind: .kilnOvertone, hourWindow: .morning, durationHintMinutes: 20
        ),
        ResonancePreset(
            id: "alpha_afternoon_tea",
            titleKey: "preset_alpha_afternoon_tea_title", defaultTitle: "午后茶雾 · 10.5 Hz",
            subtitleKey: "preset_alpha_afternoon_tea_sub", defaultSubtitle: "林间微风与舒缓声波，柔和化开午间困意与杂念",
            band: .alpha, beatHz: 10.5, carrierHz: 164.8, washKind: .breezePink, hourWindow: .afternoon, durationHintMinutes: 20
        ),
        ResonancePreset(
            id: "theta_nap_hammock",
            titleKey: "preset_theta_nap_hammock_title", defaultTitle: "日光午睡 · 6 Hz",
            subtitleKey: "preset_theta_nap_hammock_sub", defaultSubtitle: "20 分钟浅眠小憩，轻盈落回温软怀抱",
            band: .theta, beatHz: 6.0, carrierHz: 136.1, washKind: .breezePink, hourWindow: .afternoon, durationHintMinutes: 20
        ),
        ResonancePreset(
            id: "gamma_laser_atelier",
            titleKey: "preset_gamma_laser_atelier_title", defaultTitle: "静默工坊 · 40 Hz",
            subtitleKey: "preset_gamma_laser_atelier_sub", defaultSubtitle: "山风衬托轻晰微振，隔绝纷扰进入专注心流",
            band: .gamma, beatHz: 40.0, carrierHz: 174.0, washKind: .breezePink, hourWindow: .afternoon, durationHintMinutes: 30
        ),
        ResonancePreset(
            id: "theta_twilight_kiln",
            titleKey: "preset_theta_twilight_kiln_title", defaultTitle: "暮色微光 · 5.5 Hz",
            subtitleKey: "preset_theta_twilight_kiln_sub", defaultSubtitle: "傍晚卸下疲惫，海潮轻摇缓慢降噪过渡",
            band: .theta, beatHz: 5.5, carrierHz: 136.1, washKind: .kilnOvertone, hourWindow: .evening, durationHintMinutes: 25
        ),
        ResonancePreset(
            id: "theta_rain_eaves",
            titleKey: "preset_theta_rain_eaves_title", defaultTitle: "棉檐晚雨 · 4.8 Hz",
            subtitleKey: "preset_theta_rain_eaves_sub", defaultSubtitle: "夜雨包覆天边轻柔远雷，安心窝进屋檐下",
            band: .theta, beatHz: 4.8, carrierHz: 136.1, washKind: .distantThunder, hourWindow: .evening, durationHintMinutes: 30
        ),
        ResonancePreset(
            id: "alpha_reading_lamp",
            titleKey: "preset_alpha_reading_lamp_title", defaultTitle: "纸灯夜读 · 8.5 Hz",
            subtitleKey: "preset_alpha_reading_lamp_sub", defaultSubtitle: "柔和慢速浪声陪你翻完睡前最后一章",
            band: .alpha, beatHz: 8.5, carrierHz: 164.8, washKind: .kilnOvertone, hourWindow: .evening, durationHintMinutes: 20
        ),
        ResonancePreset(
            id: "delta_deep_cotton",
            titleKey: "preset_delta_deep_cotton_title", defaultTitle: "深眠棉云 · 2.5 Hz",
            subtitleKey: "preset_delta_deep_cotton_sub", defaultSubtitle: "极缓深波配舒缓细雨，整夜安稳伴眠",
            band: .delta, beatHz: 2.5, carrierHz: 110.0, washKind: .rainBrown, hourWindow: .midnight, durationHintMinutes: 45
        ),
        ResonancePreset(
            id: "delta_velvet_night",
            titleKey: "preset_delta_velvet_night_title", defaultTitle: "暗夜零噪 · 1.8 Hz",
            subtitleKey: "preset_delta_velvet_night_sub", defaultSubtitle: "轻柔细雨与极轻慢波节律，暗屏低眩光伴睡",
            band: .delta, beatHz: 1.8, carrierHz: 110.0, washKind: .rainBrown, hourWindow: .midnight, durationHintMinutes: 60
        ),
        ResonancePreset(
            id: "theta_dream_drift",
            titleKey: "preset_theta_dream_drift_title", defaultTitle: "浮梦半醒 · 4.2 Hz",
            subtitleKey: "preset_theta_dream_drift_sub", defaultSubtitle: "停留在浅睡临界线上的温柔潮汐与远景呼吸",
            band: .theta, beatHz: 4.2, carrierHz: 136.1, washKind: .kilnOvertone, hourWindow: .midnight, durationHintMinutes: 35
        )
    ]
}

/// Curated acoustic frisson tension-and-release capsules built from public-domain classics & originals.
public struct FrissonCapsule: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let frissonNote: String
    public let specimen: MelodyDocument

    public var badgeTag: String {
        switch specimen.scaleMode {
        case .cloudLydian: return String(localized: "mode_tag_dreamy", defaultValue: "轻盈")
        case .brightMajor: return String(localized: "mode_tag_bright", defaultValue: "晴朗")
        case .goldenMixolydian: return String(localized: "mode_tag_sunset", defaultValue: "温暖")
        case .forestDorian: return String(localized: "mode_tag_mist", defaultValue: "静谧")
        case .wistfulMinor: return String(localized: "mode_tag_night", defaultValue: "夜色")
        }
    }

    /// Compact 10-point normalized pitch contour derived from the real musical score for visual sparkline rendering.
    public var sparklinePoints: [Double] {
        specimen.sparklinePoints
    }

    /// Short 2-4 character display name for compact music track control pills.
    public var shortName: String {
        if let dotRange = title.range(of: " · ") {
            return String(title[..<dotRange.lowerBound])
        }
        if let parenRange = title.range(of: "（") {
            return String(title[..<parenRange.lowerBound])
        }
        if let enParen = title.range(of: " (") {
            return String(title[..<enParen.lowerBound])
        }
        return title
    }

    public init(
        id: String,
        titleKey: String,
        defaultTitle: String,
        subtitleKey: String,
        defaultSubtitle: String,
        noteKey: String,
        defaultNote: String,
        specimen: MelodyDocument
    ) {
        self.id = id
        self.title = Bundle.main.localizedString(forKey: titleKey, value: defaultTitle, table: nil)
        self.subtitle = Bundle.main.localizedString(forKey: subtitleKey, value: defaultSubtitle, table: nil)
        self.frissonNote = Bundle.main.localizedString(forKey: noteKey, value: defaultNote, table: nil)
        self.specimen = specimen
    }

    public static var all: [FrissonCapsule] {
        [
            FrissonCapsule(
                id: "the_swan",
                titleKey: "cap_swan_title", defaultTitle: "天鹅 · 圣桑",
                subtitleKey: "cap_swan_sub", defaultSubtitle: "大提琴长弧线条与竖琴水波",
                noteKey: "cap_swan_note", defaultNote: "高音弧线停悬再滑回主音，制造温柔饱满的心跳释放感。",
                specimen: SpecimenLibrary.saintSaensTheSwan
            ),
            FrissonCapsule(
                id: "claire_de_lune",
                titleKey: "cap_claire_title", defaultTitle: "月光 · 德彪西",
                subtitleKey: "cap_claire_sub", defaultSubtitle: "夜色弥散与七度回望",
                noteKey: "cap_claire_note", defaultNote: "朦胧七和弦与长呼吸延留相接，带来月光铺满纸面的起皮战栗。",
                specimen: SpecimenLibrary.debussyClairDeLune
            ),
            FrissonCapsule(
                id: "gymnopedie",
                titleKey: "cap_gymno_title", defaultTitle: "吉诺佩蒂 · 萨蒂",
                subtitleKey: "cap_gymno_sub", defaultSubtitle: "大七和弦慢速摇摆与留白",
                noteKey: "cap_gymno_note", defaultNote: "大七度交替摇晃配合长片断停顿，是减压慢释然的代表质感。",
                specimen: SpecimenLibrary.satieGymnopedieSeed
            ),
            FrissonCapsule(
                id: "air_on_g",
                titleKey: "cap_airg_title", defaultTitle: "G弦咏叹 · 巴赫",
                subtitleKey: "cap_airg_sub", defaultSubtitle: "低音步进下的延留解放",
                noteKey: "cap_airg_note", defaultNote: "稳定低音阶梯下走遇上高音留音解决，构建古典建筑般的壮阔感。",
                specimen: SpecimenLibrary.bachAirOnGString
            ),
            FrissonCapsule(
                id: "consolation_3",
                titleKey: "cap_consolation_title", defaultTitle: "安慰曲 · 李斯特",
                subtitleKey: "cap_consolation_sub", defaultSubtitle: "温润和弦托举下的高八度释怀",
                noteKey: "cap_consolation_note", defaultNote: "反复堆积温柔张力后在尾音舒展平复，常用于触发长舒一口气的体验。",
                specimen: SpecimenLibrary.lisztConsolation3
            ),
            FrissonCapsule(
                id: "summer_suspension",
                titleKey: "cap_summer_title", defaultTitle: "夏风四度（原创）",
                subtitleKey: "cap_summer_sub", defaultSubtitle: "4-5-3-6 透明 add9 悬浮进行",
                noteKey: "cap_summer_note", defaultNote: "清亮九音和弦把旋律托在半空，再稳稳收拢回主调家门。",
                specimen: SpecimenLibrary.summerSuspension
            ),
            FrissonCapsule(
                id: "midnight_coast",
                titleKey: "cap_coast_title", defaultTitle: "夜海电车（原创）",
                subtitleKey: "cap_coast_sub", defaultSubtitle: "七和弦微斜与蓝调轻落",
                noteKey: "cap_coast_note", defaultNote: "轻快切分与暖融和声交织，像夜晚海岸列车驶过灯火时的愉悦微振。",
                specimen: SpecimenLibrary.midnightCoastCityPop
            ),
            FrissonCapsule(
                id: "stardust_counterpoint",
                titleKey: "cap_stardust_title", defaultTitle: "星尘卡农（原创）",
                subtitleKey: "cap_stardust_sub", defaultSubtitle: "复调织体交错绽放",
                noteKey: "cap_stardust_note", defaultNote: "双声部一呼一应攀升到泛音高点，像抬头看见星空一下子展开。",
                specimen: SpecimenLibrary.stardustCounterpoint
            )
        ]
    }
}

public extension MelodyDocument {
    /// Compact 10-point normalized pitch contour derived from real musical notes.
    var sparklinePoints: [Double] {
        let g = grooveStrength
        let sorted = notes.sorted {
            $0.displayOnset(grooveStrength: g) < $1.displayOnset(grooveStrength: g)
        }
        guard !sorted.isEmpty else { return Array(repeating: 0.5, count: 10) }
        let values = sorted.map { Double($0.degree) + Double($0.octaveOffset) * 7.0 }
        let minVal = values.min() ?? 1.0
        let maxVal = values.max() ?? 8.0
        let span = max(1.0, maxVal - minVal)
        return (0..<10).map { idx in
            let pos = Double(idx) / 9.0 * Double(max(0, values.count - 1))
            let low = Int(pos.rounded(.down))
            let high = min(values.count - 1, low + 1)
            let frac = pos - Double(low)
            let raw = values[low] * (1.0 - frac) + values[high] * frac
            return max(0.12, min(0.92, (raw - minVal) / span * 0.78 + 0.14))
        }
    }
}

/// Acoustic resonance math & safety kinematics.
public enum ResonanceKinematics {
    public static func clampedBeatHz(_ hz: Double) -> Double {
        guard hz.isFinite else { return 10.0 }
        return max(1.5, min(42.0, hz))
    }

    public static func normalizedDialPosition(forBeatHz hz: Double) -> Double {
        let c = clampedBeatHz(hz)
        if c <= 14.0 {
            return ((c - 1.5) / (14.0 - 1.5)) * 0.72
        }
        return 0.72 + ((c - 14.0) / (42.0 - 14.0)) * 0.28
    }

    public static func beatHz(forNormalizedDialPosition norm: Double) -> Double {
        let clamped = norm.isFinite ? max(0.0, min(1.0, norm)) : 0.0
        let raw: Double
        if clamped <= 0.72 {
            raw = 1.5 + (clamped / 0.72) * (14.0 - 1.5)
        } else {
            raw = 14.0 + ((clamped - 0.72) / 0.28) * (42.0 - 14.0)
        }
        return (raw * 2.0).rounded() / 2.0
    }

    public static func band(forBeatHz beatHz: Double) -> BrainwaveBand {
        guard beatHz.isFinite else { return .alpha }
        if beatHz < 4.0 { return .delta }
        if beatHz < 8.0 { return .theta }
        if beatHz < 20.0 { return .alpha }
        return .gamma
    }

    public static func binauralFrequencies(carrierHz: Double, beatHz: Double) -> (left: Double, right: Double) {
        let safeCarrier = carrierHz.isFinite ? max(80.0, min(440.0, carrierHz)) : 216.0
        let safeBeat = clampedBeatHz(beatHz)
        return (
            left: max(40.0, safeCarrier - safeBeat * 0.5),
            right: safeCarrier + safeBeat * 0.5
        )
    }

    public static func foldHumFrequencyToCarrier(_ rawHz: Double) -> Double {
        guard rawHz.isFinite, rawHz > 20.0 else { return 174.0 }
        var hz = rawHz
        while hz < 120.0 { hz *= 2.0 }
        while hz > 260.0 { hz *= 0.5 }
        return max(120.0, min(260.0, hz))
    }

    public static func timeOfDayWindow(forHour hour: Int) -> ResonancePreset.HourWindow {
        let h = ((hour % 24) + 24) % 24
        switch h {
        case 5..<11: return .morning
        case 11..<17: return .afternoon
        case 17..<22: return .evening
        default: return .midnight
        }
    }

    public static func timeOfDayBanner(forHour hour: Int) -> (title: String, subtitle: String) {
        switch timeOfDayWindow(forHour: hour) {
        case .morning:
            return (
                String(localized: "tod_morning_title", defaultValue: "晨光清澈 · 唤醒心流"),
                String(localized: "tod_morning_sub", defaultValue: "此刻推荐 Alpha 10 Hz 或 Gamma 40 Hz，轻盈进入白昼秩序")
            )
        case .afternoon:
            return (
                String(localized: "tod_afternoon_title", defaultValue: "午间留白 · 重启精力"),
                String(localized: "tod_afternoon_sub", defaultValue: "此刻推荐 6 Hz 午休漂浮或 40 Hz 静默专注")
            )
        case .evening:
            return (
                String(localized: "tod_evening_title", defaultValue: "暮色降温 · 卸下喧嚣"),
                String(localized: "tod_evening_sub", defaultValue: "此刻推荐放空 4.8–5.5 拍/秒与温润五度声床慢慢过渡")
            )
        case .midnight:
            return (
                String(localized: "tod_midnight_title", defaultValue: "夜色沉落 · 安稳伴眠"),
                String(localized: "tod_midnight_sub", defaultValue: "此刻推荐 Delta 1.8–2.5 Hz 与纯黑夜灯柔和低眩光")
            )
        }
    }

    public static func recommendedPresets(forHour hour: Int) -> [ResonancePreset] {
        let win = timeOfDayWindow(forHour: hour)
        let primary = ResonancePreset.all.filter { $0.hourWindow == win }
        if primary.isEmpty {
            return Array(ResonancePreset.all.prefix(3))
        }
        return primary
    }

    public static func orbPulseScale(
        phaseTime: Double,
        beatHz: Double,
        energy: Double,
        frissonCharge: Double,
        reduceMotion: Bool
    ) -> CGFloat {
        let e = energy.isFinite ? max(0.0, min(1.0, energy)) : 0.0
        let f = frissonCharge.isFinite ? max(0.0, min(1.0, frissonCharge)) : 0.0
        guard !reduceMotion else {
            return CGFloat(1.0 + e * 0.025 + f * 0.05)
        }
        let safeT = phaseTime.isFinite ? phaseTime : 0.0
        let visualHz = min(4.2, max(0.6, beatHz * 0.25))
        let slowBreath = sin(safeT * 2.0 * Double.pi * 0.11)
        let ripple = sin(safeT * 2.0 * Double.pi * visualHz)
        let scale = 1.0 + 0.036 * slowBreath + 0.018 * ripple * max(0.3, e) + f * 0.09
        return CGFloat(max(0.88, min(1.16, scale)))
    }

    public static func breathGuidePhase(at time: Double, reduceMotion: Bool) -> (label: String, progress: Double) {
        if reduceMotion {
            return (String(localized: "breath_steady", defaultValue: "跟着缓拍深呼吸"), 0.5)
        }
        let cycle = 9.0
        let t = time.isFinite ? time.truncatingRemainder(dividingBy: cycle) : 0.0
        let wrapped = t < 0 ? t + cycle : t
        if wrapped < 4.0 {
            return (String(localized: "breath_inhale", defaultValue: "缓缓吸气"), wrapped / 4.0)
        } else {
            return (String(localized: "breath_exhale", defaultValue: "慢慢呼气"), (wrapped - 4.0) / 5.0)
        }
    }

    public static func gentleCompanionMessage(
        totalMinutes: Int,
        frissonCount: Int,
        favoriteBand: BrainwaveBand
    ) -> String {
        if totalMinutes <= 0 {
            return String(localized: "companion_first_welcome", defaultValue: "戴上耳机或放在枕边，咩哞陪你开启第一段安静共鸣。")
        }
        if frissonCount > 0 {
            return String(
                format: String(localized: "companion_with_frisson", defaultValue: "已陪你安静停留 %lld 分钟 · 捕捉到 %lld 次温柔心流战栗。"),
                totalMinutes,
                frissonCount
            )
        }
        return String(
            format: String(localized: "companion_minutes_band", defaultValue: "已陪你安静停留 %lld 分钟，你最常听的是%@。"),
            totalMinutes,
            favoriteBand.shortActionLabel
        )
    }
}

/// Offline-only local resonance history store with throttled persistence, 7-day visual footprint & corruption clamping.
@MainActor
public final class ResonanceStatsStore: ObservableObject {
    public struct DailyFootprint: Identifiable, Equatable, Sendable {
        public let id: String
        public let dayLabel: String
        public let minutes: Int
        public let band: BrainwaveBand?
        public let isToday: Bool
    }

    /// Offline-only keepsake record stored locally whenever a user saves a Meadow Keepsake postcard.
    public struct TidestonePostcardRecord: Identifiable, Codable, Equatable, Sendable {
        public let id: String
        public let createdAt: Date
        public let modeRawValue: String
        public let ebbProgress: Double
        public let durationMinutes: Int
        public let washRawValue: String
        public let soundTitle: String
        public let inscription: String
        public let isNight: Bool
        public let scoreData: Data?

        public init(
            id: String = UUID().uuidString,
            createdAt: Date = Date(),
            modeRawValue: String,
            ebbProgress: Double,
            durationMinutes: Int,
            washRawValue: String,
            soundTitle: String,
            inscription: String,
            isNight: Bool,
            scoreData: Data? = nil
        ) {
            self.id = id
            self.createdAt = createdAt
            self.modeRawValue = modeRawValue
            self.ebbProgress = ebbProgress.isFinite ? max(0.0, min(1.0, ebbProgress)) : 0.0
            self.durationMinutes = max(1, min(180, durationMinutes))
            self.washRawValue = washRawValue
            self.soundTitle = String(soundTitle.prefix(48))
            self.inscription = String(inscription.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
            self.isNight = isNight
            self.scoreData = scoreData
        }

        public var washDescriptor: TidestoneWashDescriptor {
            TidestoneWashDescriptor(rawValue: washRawValue) ?? .kilnOvertone
        }

        public var washKind: AcousticWashKind {
            AcousticWashKind(rawValue: washRawValue) ?? .kilnOvertone
        }

        public var mode: TidestoneMode {
            TidestoneMode(rawValue: modeRawValue) ?? .focus
        }

        public var stage: TidestoneStage {
            TidestoneStage.from(ebbProgress: ebbProgress)
        }
    }

    public struct Snapshot: Codable, Equatable, Sendable {
        public var totalMinutes: Int
        public var sessionsCompleted: Int
        public var frissonReleasesCount: Int
        public var bandMinutes: [String: Int]
        public var recentPresetIDs: [String]
        public var favoritePresetIDs: [String]
        public var favoriteSpecimenKeys: [String]
        public var recentSpecimenKeys: [String]
        public var dailyMinutes: [String: Int]
        public var dailyDominantBand: [String: String]
        public var savedPostcards: [TidestonePostcardRecord]

        public init(
            totalMinutes: Int,
            sessionsCompleted: Int,
            frissonReleasesCount: Int,
            bandMinutes: [String: Int],
            recentPresetIDs: [String],
            favoritePresetIDs: [String],
            favoriteSpecimenKeys: [String] = [],
            recentSpecimenKeys: [String] = [],
            dailyMinutes: [String: Int] = [:],
            dailyDominantBand: [String: String] = [:],
            savedPostcards: [TidestonePostcardRecord] = []
        ) {
            self.totalMinutes = totalMinutes
            self.sessionsCompleted = sessionsCompleted
            self.frissonReleasesCount = frissonReleasesCount
            self.bandMinutes = bandMinutes
            self.recentPresetIDs = recentPresetIDs
            self.favoritePresetIDs = favoritePresetIDs
            self.favoriteSpecimenKeys = favoriteSpecimenKeys
            self.recentSpecimenKeys = recentSpecimenKeys
            self.dailyMinutes = dailyMinutes
            self.dailyDominantBand = dailyDominantBand
            self.savedPostcards = savedPostcards
        }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            self.totalMinutes = try c.decodeIfPresent(Int.self, forKey: .totalMinutes) ?? 0
            self.sessionsCompleted = try c.decodeIfPresent(Int.self, forKey: .sessionsCompleted) ?? 0
            self.frissonReleasesCount = try c.decodeIfPresent(Int.self, forKey: .frissonReleasesCount) ?? 0
            self.bandMinutes = try c.decodeIfPresent([String: Int].self, forKey: .bandMinutes) ?? [:]
            self.recentPresetIDs = try c.decodeIfPresent([String].self, forKey: .recentPresetIDs) ?? []
            self.favoritePresetIDs = try c.decodeIfPresent([String].self, forKey: .favoritePresetIDs) ?? []
            self.favoriteSpecimenKeys = try c.decodeIfPresent([String].self, forKey: .favoriteSpecimenKeys) ?? []
            self.recentSpecimenKeys = try c.decodeIfPresent([String].self, forKey: .recentSpecimenKeys) ?? []
            self.dailyMinutes = try c.decodeIfPresent([String: Int].self, forKey: .dailyMinutes) ?? [:]
            self.dailyDominantBand = try c.decodeIfPresent([String: String].self, forKey: .dailyDominantBand) ?? [:]
            self.savedPostcards = try c.decodeIfPresent([TidestonePostcardRecord].self, forKey: .savedPostcards) ?? []
        }

        public static let empty = Snapshot(
            totalMinutes: 0,
            sessionsCompleted: 0,
            frissonReleasesCount: 0,
            bandMinutes: [:],
            recentPresetIDs: [],
            favoritePresetIDs: [],
            favoriteSpecimenKeys: [],
            recentSpecimenKeys: [],
            dailyMinutes: [:],
            dailyDominantBand: [:],
            savedPostcards: []
        )

        public func sanitized() -> Snapshot {
            var cleanBand: [String: Int] = [:]
            for band in BrainwaveBand.allCases {
                let raw = bandMinutes[band.rawValue] ?? 0
                cleanBand[band.rawValue] = max(0, min(500_000, raw))
            }
            let sortedDayKeys = dailyMinutes.keys.sorted().suffix(30)
            var cleanDaily: [String: Int] = [:]
            var cleanDailyBand: [String: String] = [:]
            for key in sortedDayKeys {
                cleanDaily[key] = max(0, min(1440, dailyMinutes[key] ?? 0))
                if let b = dailyDominantBand[key] {
                    cleanDailyBand[key] = b
                }
            }
            return Snapshot(
                totalMinutes: max(0, min(500_000, totalMinutes)),
                sessionsCompleted: max(0, min(100_000, sessionsCompleted)),
                frissonReleasesCount: max(0, min(100_000, frissonReleasesCount)),
                bandMinutes: cleanBand,
                recentPresetIDs: Array(recentPresetIDs.prefix(12)),
                favoritePresetIDs: Array(favoritePresetIDs.prefix(24)),
                favoriteSpecimenKeys: Array(favoriteSpecimenKeys.prefix(40)),
                recentSpecimenKeys: Array(recentSpecimenKeys.prefix(8)),
                dailyMinutes: cleanDaily,
                dailyDominantBand: cleanDailyBand,
                savedPostcards: Array(savedPostcards.prefix(36))
            )
        }
    }

    @Published public private(set) var snapshot: Snapshot
    private let preferences: UserDefaults
    private let storageKey = "app.chimmo.resonance.stats.v2"
    private var accumulatedSecondsByBand: [BrainwaveBand: Double] = [:]
    private var lastPersistTimestamp: TimeInterval = 0
    private var isDirty: Bool = false

    public init(preferences: UserDefaults = .standard) {
        self.preferences = preferences
        if let data = preferences.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(Snapshot.self, from: data) {
            self.snapshot = decoded.sanitized()
        } else {
            self.snapshot = .empty
        }
    }

    public var favoriteBand: BrainwaveBand {
        var bestBand: BrainwaveBand = .alpha
        var bestMinutes = 0
        for band in BrainwaveBand.allCases {
            let mins = snapshot.bandMinutes[band.rawValue] ?? 0
            if mins > bestMinutes {
                bestMinutes = mins
                bestBand = band
            }
        }
        return bestBand
    }

    private static func dayKey(for date: Date) -> String {
        let comps = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", comps.year ?? 2026, comps.month ?? 1, comps.day ?? 1)
    }

    public func last7DaysFootprint(referenceDate: Date = Date()) -> [DailyFootprint] {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: referenceDate)
        let weekdayLabels = [
            String(localized: "footprint_wd_sun", defaultValue: "日"),
            String(localized: "footprint_wd_mon", defaultValue: "一"),
            String(localized: "footprint_wd_tue", defaultValue: "二"),
            String(localized: "footprint_wd_wed", defaultValue: "三"),
            String(localized: "footprint_wd_thu", defaultValue: "四"),
            String(localized: "footprint_wd_fri", defaultValue: "五"),
            String(localized: "footprint_wd_sat", defaultValue: "六")
        ]
        return (-6...0).map { offset in
            let d = cal.date(byAdding: .day, value: offset, to: todayStart) ?? todayStart
            let key = Self.dayKey(for: d)
            let mins = snapshot.dailyMinutes[key] ?? 0
            let band = snapshot.dailyDominantBand[key].flatMap(BrainwaveBand.init(rawValue:))
            let isToday = (offset == 0)
            let wd = max(1, min(7, cal.component(.weekday, from: d)))
            let label = isToday ? String(localized: "footprint_today", defaultValue: "今") : weekdayLabels[wd - 1]
            return DailyFootprint(id: key, dayLabel: label, minutes: mins, band: band, isToday: isToday)
        }
    }

    public var last7DaysTotalMinutes: Int {
        last7DaysFootprint().reduce(0) { $0 + $1.minutes }
    }

    public func recordResonanceSeconds(_ seconds: TimeInterval, band: BrainwaveBand) {
        guard seconds.isFinite, seconds > 0, seconds <= 3600 else { return }
        let updated = (accumulatedSecondsByBand[band] ?? 0) + seconds
        accumulatedSecondsByBand[band] = updated
        if updated >= 60.0 {
            let wholeMinutes = max(0, min(60, Int((updated / 60.0).rounded(.down))))
            accumulatedSecondsByBand[band] = updated - Double(wholeMinutes) * 60.0
            snapshot.totalMinutes = min(500_000, snapshot.totalMinutes + wholeMinutes)
            let prev = snapshot.bandMinutes[band.rawValue] ?? 0
            snapshot.bandMinutes[band.rawValue] = min(500_000, prev + wholeMinutes)
            let todayKey = Self.dayKey(for: Date())
            snapshot.dailyMinutes[todayKey] = min(1440, (snapshot.dailyMinutes[todayKey] ?? 0) + wholeMinutes)
            snapshot.dailyDominantBand[todayKey] = band.rawValue
            isDirty = true
            persistThrottled()
        }
    }

    public func recordSessionCompleted(band: BrainwaveBand) {
        snapshot.sessionsCompleted = min(100_000, snapshot.sessionsCompleted + 1)
        let prev = snapshot.bandMinutes[band.rawValue] ?? 0
        snapshot.bandMinutes[band.rawValue] = max(1, min(500_000, prev))
        isDirty = true
        flush()
    }

    public func recordFrissonPeak() {
        snapshot.frissonReleasesCount = min(100_000, snapshot.frissonReleasesCount + 1)
        isDirty = true
        flush()
    }

    public func recordRecentPreset(_ presetID: String) {
        var next = snapshot.recentPresetIDs.filter { $0 != presetID }
        next.insert(presetID, at: 0)
        if next.count > 6 {
            next = Array(next.prefix(6))
        }
        snapshot.recentPresetIDs = next
        isDirty = true
        flush()
    }

    public func toggleFavoritePreset(_ presetID: String) {
        if let idx = snapshot.favoritePresetIDs.firstIndex(of: presetID) {
            snapshot.favoritePresetIDs.remove(at: idx)
        } else {
            snapshot.favoritePresetIDs.append(presetID)
        }
        isDirty = true
        flush()
    }

    public func isFavorite(_ presetID: String) -> Bool {
        snapshot.favoritePresetIDs.contains(presetID)
    }

    public func toggleFavoriteSpecimen(_ key: String) {
        guard !key.isEmpty else { return }
        if let idx = snapshot.favoriteSpecimenKeys.firstIndex(of: key) {
            snapshot.favoriteSpecimenKeys.remove(at: idx)
        } else {
            snapshot.favoriteSpecimenKeys.append(key)
        }
        isDirty = true
        flush()
    }

    public func isFavoriteSpecimen(_ key: String?) -> Bool {
        guard let key, !key.isEmpty else { return false }
        return snapshot.favoriteSpecimenKeys.contains(key)
    }

    public func recordRecentSpecimen(_ key: String?) {
        guard let key, !key.isEmpty else { return }
        var next = snapshot.recentSpecimenKeys.filter { $0 != key }
        next.insert(key, at: 0)
        if next.count > 8 {
            next = Array(next.prefix(8))
        }
        guard next != snapshot.recentSpecimenKeys else { return }
        snapshot.recentSpecimenKeys = next
        isDirty = true
        flush()
    }

    /// Archives a Meadow Keepsake postcard offline inside the local gallery collection (deduplicates within 60s).
    public func recordPostcardImprint(_ record: TidestonePostcardRecord) {
        if let latest = snapshot.savedPostcards.first,
           abs(latest.createdAt.timeIntervalSince(record.createdAt)) < 60.0,
           abs(latest.ebbProgress - record.ebbProgress) < 0.02,
           latest.inscription == record.inscription,
           latest.scoreData == record.scoreData,
           latest.washRawValue == record.washRawValue {
            return
        }
        var next = snapshot.savedPostcards
        next.insert(record, at: 0)
        if next.count > 36 {
            next = Array(next.prefix(36))
        }
        snapshot.savedPostcards = next
        isDirty = true
        flush()
    }

    /// Updates the personal keepsake note on an archived Meadow Keepsake (trimmed, clamped to 80 chars, persisted immediately).
    @discardableResult
    public func updatePostcardInscription(id: String, inscription: String) -> TidestonePostcardRecord? {
        guard let idx = snapshot.savedPostcards.firstIndex(where: { $0.id == id }) else { return nil }
        let existing = snapshot.savedPostcards[idx]
        let updated = TidestonePostcardRecord(
            id: existing.id,
            createdAt: existing.createdAt,
            modeRawValue: existing.modeRawValue,
            ebbProgress: existing.ebbProgress,
            durationMinutes: existing.durationMinutes,
            washRawValue: existing.washRawValue,
            soundTitle: existing.soundTitle,
            inscription: inscription,
            isNight: existing.isNight,
            scoreData: existing.scoreData
        )
        var next = snapshot.savedPostcards
        next[idx] = updated
        snapshot.savedPostcards = next
        isDirty = true
        flush()
        return updated
    }

    public func deletePostcardRecord(id: String) {
        let before = snapshot.savedPostcards.count
        snapshot.savedPostcards.removeAll { $0.id == id }
        guard snapshot.savedPostcards.count != before else { return }
        isDirty = true
        flush()
    }

    public func flush() {
        guard isDirty else { return }
        persistNow()
    }

    public func resetAllStats() {
        let keptFavorites = snapshot.favoritePresetIDs
        let keptSpecimens = snapshot.favoriteSpecimenKeys
        let keptRecentSpecimens = snapshot.recentSpecimenKeys
        let keptPostcards = snapshot.savedPostcards
        accumulatedSecondsByBand.removeAll()
        snapshot = Snapshot(
            totalMinutes: 0,
            sessionsCompleted: 0,
            frissonReleasesCount: 0,
            bandMinutes: [:],
            recentPresetIDs: [],
            favoritePresetIDs: keptFavorites,
            favoriteSpecimenKeys: keptSpecimens,
            recentSpecimenKeys: keptRecentSpecimens,
            savedPostcards: keptPostcards
        )
        if keptFavorites.isEmpty && keptSpecimens.isEmpty && keptRecentSpecimens.isEmpty && keptPostcards.isEmpty {
            isDirty = false
            preferences.removeObject(forKey: storageKey)
        } else {
            persistNow()
        }
    }

    private func persistThrottled() {
        let now = CACurrentMediaTime()
        if lastPersistTimestamp == 0 || (now - lastPersistTimestamp) >= 15.0 {
            persistNow()
        }
    }

    private func persistNow() {
        let clean = snapshot.sanitized()
        snapshot = clean
        if let data = try? JSONEncoder().encode(clean) {
            preferences.set(data, forKey: storageKey)
        }
        lastPersistTimestamp = CACurrentMediaTime()
        isDirty = false
    }
}
