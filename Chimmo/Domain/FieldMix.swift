import Foundation

/// Six independent spatial lanes. Their original names are retained for
/// old maps and the four original arrangements.
enum FieldVoice: Int, CaseIterable, Sendable, Identifiable {
    case birds, insects, frogs, fire, bells, drops
    var id: Int { rawValue }
    var title: String {
        switch self {
        case .birds: String(localized: "field_birds", defaultValue: "晨鸟")
        case .insects: String(localized: "field_insects", defaultValue: "草虫")
        case .frogs: String(localized: "field_frogs", defaultValue: "蛙塘")
        case .fire: String(localized: "field_fire", defaultValue: "柴火")
        case .bells: String(localized: "field_bells", defaultValue: "风铃")
        case .drops: String(localized: "field_drops", defaultValue: "洞滴")
        }
    }
    var icon: String {
        switch self {
        case .birds: "bird.fill"
        case .insects: "leaf.fill"
        case .frogs: "moon.stars.fill"
        case .fire: "flame.fill"
        case .bells: "bell.fill"
        case .drops: "drop.circle"
        }
    }
}

enum FieldSound: Int, Codable, CaseIterable, Identifiable, Sendable {
    case birds, insects, frogs, fire, bells, drops
    case owl, cranes, loon, wolves, ice, springs
    var id: Int { rawValue }

    var title: String {
        switch self {
        case .owl: String(localized: "field_owl", defaultValue: "夜鸮")
        case .cranes: String(localized: "field_cranes", defaultValue: "鹤群")
        case .loon: String(localized: "field_loon", defaultValue: "潜鸟")
        case .wolves: String(localized: "field_wolves", defaultValue: "狼谷")
        case .ice: String(localized: "field_ice", defaultValue: "冰鸣")
        case .springs: String(localized: "field_springs", defaultValue: "沸泉")
        default: FieldVoice(rawValue: rawValue)!.title
        }
    }
    var icon: String {
        switch self {
        case .owl: "moon.stars.fill"
        case .cranes: "bird"
        case .loon: "water.waves"
        case .wolves: "mountain.2.fill"
        case .ice: "snowflake"
        case .springs: "bubbles.and.sparkles"
        default: FieldVoice(rawValue: rawValue)!.icon
        }
    }
}

struct FieldMix: Equatable, Sendable {
    private(set) var levels = SIMD8<Double>.zero
    private var remembered = SIMD16<Double>(repeating: 0.62)
    private(set) var sources = SIMD8<Int32>(0, 1, 2, 3, 4, 5, 0, 0)

    static var wilderness: Self {
        var mix = Self()
        mix.sources = SIMD8(6, 7, 8, 9, 10, 11, 0, 0)
        return mix
    }

    func sound(_ voice: FieldVoice) -> FieldSound {
        FieldSound(rawValue: Int(sources[voice.rawValue]))!
    }

    func lane(_ sound: FieldSound) -> FieldVoice? {
        FieldVoice.allCases.first { sources[$0.rawValue] == sound.rawValue }
    }

    /// Keep a sounding neighbour and its path intact. A new sound only takes
    /// an empty seat. A previously muted take keeps its own fader setting.
    mutating func place(_ sound: FieldSound) -> FieldVoice? {
        if let assigned = lane(sound) { return assigned }
        let home = FieldVoice(rawValue: sound.rawValue % 6)!
        guard let lane = self[home] == 0 ? home : FieldVoice.allCases.first(where: { self[$0] == 0 }) else { return nil }
        sources[lane.rawValue] = Int32(sound.rawValue)
        return lane
    }

    fileprivate mutating func restore(_ sounds: [FieldSound]) -> Bool {
        guard sounds.count == 6, Set(sounds).count == 6 else { return false }
        for i in 0..<6 { sources[i] = Int32(sounds[i].rawValue) }
        return true
    }

    var audible: Bool { levels.max() > 0.02 }
    subscript(_ voice: FieldVoice) -> Double { levels[voice.rawValue] }
    var active: [FieldVoice] { FieldVoice.allCases.filter { self[$0] > 0.02 } }

    mutating func set(_ voice: FieldVoice, to value: Double) {
        guard value.isFinite else { return }
        let level = value <= 0.02 ? 0 : min(1, value)
        levels[voice.rawValue] = level
        if level > 0.05 { remembered[sound(voice).rawValue] = level }
    }

    mutating func toggle(_ voice: FieldVoice) {
        set(voice, to: self[voice] > 0 ? 0 : remembered[sound(voice).rawValue])
    }

    mutating func clear() { levels = .zero }
}

/// A bookmark for the natural layers only. It never restores transport,
/// timers, the chamber score, microphone state or the wave generator.
struct FieldBookmark: Codable, Equatable, Sendable {
    let weather: AcousticWashKind
    let level: Double
    let voices: [Double]
    let map: FieldMap?
    let sounds: [FieldSound]?

    init(_ mix: FieldMix, weather: AcousticWashKind, level: Double, map: FieldMap? = nil) {
        sounds = mix.sources == FieldMix().sources ? nil : FieldVoice.allCases.map(mix.sound)
        self.map = map
        self.weather = weather
        self.level = level
        voices = FieldVoice.allCases.map { mix[$0] }
    }

    var mix: FieldMix? {
        guard map?.valid != false, (0...1).contains(level), voices.count == FieldVoice.allCases.count,
              voices.allSatisfy({ (0...1).contains($0) }) else { return nil }
        var mix = FieldMix()
        if let sounds, !mix.restore(sounds) { return nil }
        for voice in FieldVoice.allCases { mix.set(voice, to: voices[voice.rawValue]) }
        return level > 0.02 || mix.audible ? mix : nil
    }
}

enum FieldRecipe: Int, CaseIterable, Identifiable {
    case spring, pond, loggia, embers
    var id: Int { rawValue }

    var title: String {
        switch self {
        case .spring: String(localized: "field_spring", defaultValue: "溪谷破晓")
        case .pond: String(localized: "field_pond", defaultValue: "夏夜荷塘")
        case .loggia: String(localized: "field_loggia", defaultValue: "檐下听雨")
        case .embers: String(localized: "field_embers", defaultValue: "林间守火")
        }
    }

    var scene: FieldBookmark {
        var mix = FieldMix()
        var map = FieldMap()
        let weather: AcousticWashKind
        let level: Double
        switch self {
        case .spring:
            map[.birds] = FieldPath(drawing: [.init(0.09, 0.62), .init(0.34, 0.26), .init(0.69, 0.18), .init(0.92, 0.40)])
            map[.birds].toggleBead(2)
            map[.drops] = FieldPath(at: .init(0.28, 0.88))
            weather = .streamWater
            level = 0.16
            mix.set(.birds, to: 0.72)
            mix.set(.drops, to: 0.21)
        case .pond:
            map[.insects] = FieldPath(drawing: (0...40).map { i in
                let phase = Double(i) * Double.pi / 20
                return SIMD2(0.49 - 0.39 * cos(phase), 0.53 - 0.24 * sin(phase) + 0.12 * cos(2 * phase))
            })
            map[.insects].toggleBead(1)
            map[.insects].toggleBead(5)
            weather = .breezePink
            level = 0
            mix.set(.frogs, to: 0.68)
            mix.set(.insects, to: 0.28)
        case .loggia:
            map[.bells] = FieldPath(at: .init(0.73, 0.43))
            map[.drops] = FieldPath(at: .init(0.22, 0.82))
            weather = .rainBrown
            level = 0.23
            mix.set(.bells, to: 0.38)
            mix.set(.drops, to: 0.52)
        case .embers:
            map[.fire] = FieldPath(at: .init(0.33, 0.93))
            map[.insects] = FieldPath(drawing: [.init(0.11, 0.44), .init(0.53, 0.11), .init(0.89, 0.27)])
            weather = .mistWhite
            level = 0
            mix.set(.fire, to: 0.78)
            mix.set(.insects, to: 0.20)
        }
        return FieldBookmark(mix, weather: weather, level: level, map: map)
    }
}

/// Recorded locations recast as small, deliberately sparse listening scenes.
enum WildScene: Int, Identifiable, CaseIterable {
    case ice, reed, timber, steam

    var id: Int { rawValue }
    var title: String {
        switch self {
        case .ice: String(localized: "wild_ice", defaultValue: "冰湖月引")
        case .reed: String(localized: "wild_reed", defaultValue: "鹤过浅滩")
        case .timber: String(localized: "wild_timber", defaultValue: "林线以北")
        case .steam: String(localized: "wild_steam", defaultValue: "泉边夜宿")
        }
    }

    var scene: FieldBookmark {
        var mix = FieldMix.wilderness
        var map = FieldMap()
        var weather = AcousticWashKind.breezePink
        var level = 0.0
        func set(_ sound: FieldSound, _ volume: Double, _ x: Double, _ y: Double) {
            guard let lane = mix.place(sound) else { return }
            mix.set(lane, to: volume)
            map[lane] = FieldPath(at: .init(x, y))
        }
        switch self {
        case .ice:
            set(.ice, 0.66, 0.49, 0.82)
            set(.loon, 0.50, 0.76, 0.36)
        case .reed:
            set(.cranes, 0.72, 0.33, 0.22)
            set(.frogs, 0.31, 0.67, 0.78)
            if let lane = mix.lane(.cranes) {
                map[lane] = FieldPath(drawing: [.init(0.12, 0.44), .init(0.38, 0.12), .init(0.92, 0.38)])
            }
            weather = .streamWater
            level = 0.13
        case .timber:
            set(.owl, 0.60, 0.28, 0.56)
            set(.wolves, 0.51, 0.75, 0.16)
            level = 0.09
        case .steam:
            set(.springs, 0.59, 0.61, 0.87)
            set(.insects, 0.24, 0.24, 0.42)
        }
        return FieldBookmark(mix, weather: weather, level: level, map: map)
    }
}
