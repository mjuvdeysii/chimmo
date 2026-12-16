import Foundation

/// Independent foreground voices. Weather remains a separate six-position
/// selector shared with the widget, older cards and Live Activities.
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

struct FieldMix: Equatable, Sendable {
    private(set) var levels = SIMD8<Double>.zero
    private var remembered = SIMD8<Double>(repeating: 0.62)

    var audible: Bool { levels.max() > 0.02 }
    subscript(_ voice: FieldVoice) -> Double { levels[voice.rawValue] }
    var active: [FieldVoice] { FieldVoice.allCases.filter { self[$0] > 0.02 } }

    mutating func set(_ voice: FieldVoice, to value: Double) {
        guard value.isFinite else { return }
        let level = value <= 0.02 ? 0 : min(1, value)
        levels[voice.rawValue] = level
        if level > 0.05 { remembered[voice.rawValue] = level }
    }

    mutating func toggle(_ voice: FieldVoice) {
        set(voice, to: self[voice] > 0 ? 0 : remembered[voice.rawValue])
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

    init(_ mix: FieldMix, weather: AcousticWashKind, level: Double, map: FieldMap? = nil) {
        self.map = map
        self.weather = weather
        self.level = level
        voices = FieldVoice.allCases.map { mix[$0] }
    }

    var mix: FieldMix? {
        guard map?.valid != false, (0...1).contains(level), voices.count == FieldVoice.allCases.count,
              voices.allSatisfy({ (0...1).contains($0) }) else { return nil }
        var mix = FieldMix()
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
