import Foundation

/// Audio placement is independent of the camera. This one transform is shared
/// by the finger, renderer, compact landscape layout and souvenir prints.
struct FieldCanvas {
    typealias Point = SIMD2<Double>
    private let origin: Point
    private let span: Point
    private let metric: Point

    init(aspect: Double) {
        let ratio = max(0.1, aspect)
        metric = Point(max(1, ratio), max(1, 1 / ratio))
        if ratio > 1 {
            origin = Point(0.125, 0.213)
            span = Point(0.75, 0.236)
        } else {
            origin = Point(0.106, 0.19)
            span = Point(0.788, 0.285)
        }
    }

    func project(_ p: Point) -> Point { origin + p * span }

    func locate(_ p: Point) -> Point {
        let q = (p - origin) / span
        return Point(min(1, max(0, q.x)), min(1, max(0, q.y)))
    }

    func radius(_ p: Point) -> Double {
        (0.089 + 0.023 * p.y) * (metric.x > 1 ? 0.85 : 1)
    }

    func bead(at p: Point, mix: FieldMix, map: FieldMap, selected: FieldVoice?) -> (FieldVoice, Int)? {
        var best = 0.052
        var result: (FieldVoice, Int)?
        for voice in FieldVoice.allCases where mix[voice] > 0 && map[voice].travels {
            let points = map[voice].points
            for j in 0..<7 {
                let v = (project(points[4 * (j + 1)]) - p) * metric
                let distance = hypot(v.x, v.y) * (selected == voice ? 0.86 : 1)
                if distance < best {
                    best = distance
                    result = (voice, j)
                }
            }
        }
        return result
    }

    func hit(_ p: Point, items: [SIMD4<Float>], mix: FieldMix) -> FieldVoice? {
        var winner: FieldVoice?
        var best = Double.infinity
        for i in stride(from: 0, to: items.count, by: 2) {
            let item = items[i]
            let diff = (Point(Double(item.x), Double(item.y)) - p) * metric
            let d = hypot(diff.x, diff.y)
            // Near the same centre, prefer the one painted in front.
            if d <= max(0.084, Double(item.z) * 0.93), d < best + 0.013 {
                best = d
                winner = FieldSound(rawValue: Int(item.w)).flatMap(mix.lane)
            }
        }
        return winner
    }
}

extension StarPlate {
    mutating func paintField(_ mix: FieldMix, map: FieldMap, canvas: FieldCanvas,
                             snapshot: FieldSnapshot?, selected: FieldVoice?, editing: Bool,
                             drag: (voice: FieldVoice, point: SIMD2<Double>)? = nil) {
        // Draw quiet silhouettes first. The selected voice remains reachable
        // even if several paths converge or two emitters share a point.
        for layer in 0..<3 {
            for voice in FieldVoice.allCases {
                let focus = selected == voice
                let level = Float(mix[voice])
                let on = level > 0
                guard layer == (focus ? 2 : on ? 1 : 0), editing || on else { continue }
                let i = voice.rawValue
                let path = map[voice]
                let point: SIMD2<Double>
                if let drag, drag.voice == voice { point = drag.point }
                else if let snapshot, on, path.travels { point = .init(snapshot.x[i], snapshot.y[i]) }
                else { point = path.position(0) }
                let xy = SIMD2<Float>(canvas.project(point))
                let size = Float(canvas.radius(point)) * (editing ? (on || focus ? 1 : 0.84) : 0.74)
                relics.append(SIMD4(xy.x, xy.y, size, Float(mix.sound(voice).rawValue)))
                relics.append(SIMD4(level, on ? snapshot?.light[i] ?? 0 : 0,
                                     focus ? 1 : 0, on ? 1 : 0.62))
                if editing && on && path.travels {
                    ribbonLights[ribbons.count / 31] = UInt32(path.lights)
                    if focus { chosenRibbon = Float(ribbons.count / 31) }
                    let knots = path.points
                    var a = SIMD2<Float>(canvas.project(knots[0]))
                    for knot in knots.dropFirst() {
                        let b = SIMD2<Float>(canvas.project(knot))
                        ribbons.append(SIMD4(a.x, a.y, b.x, b.y))
                        a = b
                    }
                }
            }
        }
    }
}
