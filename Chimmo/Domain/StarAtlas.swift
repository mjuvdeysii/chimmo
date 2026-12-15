import Foundation

/// The engraver's route describes an undirected graph. Any Euler trail is a performance.
struct StarAtlas: Codable, Equatable, Sendable {
    struct Chart: Sendable {
        let stars: [SIMD2<Double>]
        let route: [Int]
        let tonic: Int

        init(_ positions: [(Double, Double)], _ path: [Int], _ key: Int) {
            stars = positions.map { SIMD2($0.0, $0.1) }
            route = path
            tonic = key
        }

        var edges: [Edge] { zip(route, route.dropFirst()).map(Edge.init) }
    }

    struct Edge: Hashable {
        let a: Int
        let b: Int
        init(_ a: Int, _ b: Int) { self.a = min(a, b); self.b = max(a, b) }
        func other(_ node: Int) -> Int? { a == node ? b : b == node ? a : nil }
    }

    static let charts = [
        // A lateen sail, an hourglass and a pair of crossed mountain passes.
        Chart([(-0.73,0.16), (0.05,-0.77), (0.05,0.16), (0.75,0.16), (0.40,0.59), (-0.39,0.59)],
              [2,1,0,2,3,4,5,0], 57),
        Chart([(-0.51,-0.6), (0.53,-0.6), (0,0), (0.53,0.6), (-0.51,0.6), (0,0.8), (0,-0.8)],
              [6,1,2,3,5,4,2,0,6,2,5], 62),
        Chart([(-0.81,0.2), (-0.48,-0.34), (-0.24,0.04), (0,-0.72), (0.25,0.04), (0.48,-0.34),
               (0.81,0.20), (0.03,0.61)], [0,1,2,3,4,5,6,7,2,4,7,0], 55),
        // From here on the obvious branch can cut off an entire remaining loop.
        Chart([(-0.68,-0.42), (-0.27,-0.2), (0,-0.79), (0.29,-0.2), (0.68,-0.42),
               (0.47,0.43), (-0.48,0.43), (0,0.07)],
              [1,0,6,7,1,2,3,4,5,7,3,1,6,5,3], 60),
        Chart([(0,-0.82), (0.33,-0.24), (0.8,0.04), (0.25,0.31), (0,0.83), (-0.33,0.24),
               (-0.82,-0.04), (-0.26,-0.32), (0,0)],
              [8,0,1,8,2,3,8,4,5,8,6,7,5,3,1,7,8], 58),
        Chart([(-0.72,-0.32), (-0.36,-0.64), (0.33,-0.6), (0.72,-0.22),
               (0.47,0.48), (0,0.79), (-0.47,0.48), (0,0), (0,-0.35)],
              [0,1,8,2,3,4,7,6,0,8,3,7,5,6,4,5], 53),
        Chart([(0,-0.76), (-0.55,-0.53), (-0.77,-0.04), (-0.53,0.48), (0,0.74),
               (0.53,0.48), (0.77,-0.04), (0.55,-0.53), (0,-0.14), (0,0.31)],
              [0,1,8,7,6,9,5,4,3,9,2,1,3,2,8,6,5,7,0,8,9,4], 59),
        Chart([(-0.28,-0.73), (0.28,-0.73), (0.73,-0.25), (0.73,0.25), (0.28,0.73),
               (-0.28,0.73), (-0.73,0.25), (-0.73,-0.25), (0,0), (-0.35,0), (0.35,0)],
              [0,1,2,10,8,9,7,6,5,4,3,10,4,8,5,9,6,3,2,7,0,8,1], 57)
    ]

    private(set) var index = 0
    private(set) var path: [Int] = []
    var chart: Chart { Self.charts[index] }
    var traversed: Set<Edge> { Set(zip(path, path.dropFirst()).map(Edge.init)) }
    var remaining: [Edge] {
        let used = traversed
        return chart.edges.filter { !used.contains($0) }
    }
    var isSolved: Bool { path.count == chart.route.count }
    var isEmpty: Bool { path.isEmpty }
    var isValid: Bool {
        guard Self.charts.indices.contains(index), path.count <= chart.route.count,
              path.allSatisfy(chart.stars.indices.contains) else { return false }
        return traversed.count == max(0, path.count - 1) && traversed.isSubset(of: chart.edges)
    }

    var choices: [Int] {
        guard let last = path.last else { return Array(chart.stars.indices) }
        return remaining.compactMap { $0.other(last) }
    }

    // Euler's criterion avoids searching every possible order when a player asks for a hint.
    private static func canFinish(from start: Int, through edges: [Edge]) -> Bool {
        if edges.isEmpty { return true }
        var degree = [Int: Int]()
        for e in edges {
            degree[e.a, default: 0] += 1
            degree[e.b, default: 0] += 1
        }
        let odd = degree.filter { !$0.value.isMultiple(of: 2) }
        guard odd.isEmpty || (odd.count == 2 && odd[start] != nil) else { return false }
        var reached: Set<Int> = [start]
        var queue = [start]
        while let v = queue.popLast() {
            for e in edges {
                if let n = e.other(v), reached.insert(n).inserted { queue.append(n) }
            }
        }
        return degree.keys.allSatisfy(reached.contains)
    }

    var suggestion: Int? {
        guard let current = path.last else { return chart.route.first }
        let left = remaining
        for edge in left {
            if let next = edge.other(current), Self.canFinish(from: next, through: left.filter { $0 != edge }) {
                return next
            }
        }
        return nil
    }

    static func radius(aspect: Double) -> SIMD2<Double> {
        let a = min(4, max(0.25, aspect))
        let r = min(0.436, 0.26 / a)
        return SIMD2(r, r * a)
    }

    func center(_ node: Int, aspect: Double) -> SIMD2<Double> {
        SIMD2(0.5, 0.424) + chart.stars[node] * Self.radius(aspect: aspect)
    }

    func hit(_ location: SIMD2<Double>, aspect: Double) -> Int? {
        let normalized = (location - SIMD2(0.5, 0.424)) / Self.radius(aspect: aspect)
        var closest = 0.216
        var result: Int?
        for (i, p) in chart.stars.enumerated() {
            let d = hypot(normalized.x - p.x, normalized.y - p.y)
            if d < closest { closest = d; result = i }
        }
        return result
    }

    @discardableResult
    mutating func visit(_ node: Int) -> Bool {
        guard !isSolved, choices.contains(node) else { return false }
        path.append(node)
        return true
    }

    mutating func undo() { _ = path.popLast() }
    mutating func reset() { path.removeAll() }
    mutating func advance() {
        index = (index + 1) % Self.charts.count
        reset()
    }

    var demonstration: StarAtlas {
        var copy = self
        copy.path = chart.route
        return copy
    }

    func note(_ node: Int, at time: Double, aspect: Double) -> StarNote {
        let point = center(node, aspect: aspect)
        let tuning = StarTuning(root: chart.tonic, intervals: index.isMultiple(of: 2) ? [0,2,4,7,9] : [0,3,5,7,10])
        let pitch = Int((5 - chart.stars[node].y * 5.1 + chart.stars[node].x * 1.4).rounded())
        return StarNote(x: point.x, y: point.y, time: time, midi: tuning.midi(pitch),
                        strength: 0.68, beginsStroke: false)
    }

    /// Long spans hold for three eighth notes, short ones for one. Returning to a
    /// previously sounded pole adds a low answering voice without moving the playhead.
    var times: [Double] {
        var result = [Double]()
        var beat = 0
        for (i, vertex) in path.enumerated() {
            if i > 0 {
                let d = chart.stars[vertex] - chart.stars[path[i - 1]]
                beat += min(3, max(1, Int((hypot(d.x, d.y) * 2.35).rounded())))
            }
            result.append(0.19 * Double(beat))
        }
        return result
    }

    func events(aspect: Double) -> [StarNote] {
        var notes = [StarNote]()
        var heard = Set<Int>()
        for (i, t) in times.enumerated() {
            let n = note(path[i], at: t, aspect: aspect)
            if !heard.insert(path[i]).inserted || i == 0 {
                notes.append(StarNote(x: n.x, y: n.y, time: t, midi: chart.tonic - 12,
                                      strength: 0.4, beginsStroke: false))
            }
            notes.append(n)
        }
        // The sky answers the last three vertices in reverse on a high, quiet register.
        if isSolved, let end = times.last {
            for (i, node) in path.suffix(3).reversed().enumerated() {
                let tone = note(node, at: end + 0.22 * Double(i + 1), aspect: aspect)
                notes.append(StarNote(x: tone.x, y: tone.y, time: tone.time, midi: min(91, tone.midi + 12),
                                      strength: 0.36 - 0.085 * Double(i), beginsStroke: false))
            }
        }
        return notes
    }

    var duration: Double { (times.last ?? 0) + (isSolved ? 2.76 : 2.1) }
}
