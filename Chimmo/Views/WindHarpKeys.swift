import SwiftUI

/// The seven strings share a single bridge, with one accessible action per note.
/// Only the plucked strings vibrate. Idle playback has no animation clock.
struct WindHarpKeys: View {
    @ObservedObject var session: StarPerformance
    let notes: [StarNote]
    let accent: Color
    let perform: (Int) -> Bool
    @Environment(\.accessibilityReduceMotion) private var still
    @GestureState private var touching = false
    @State private var sweep = HarpSweep()
    @State private var attacks = SIMD8<Double>(repeating: -.infinity)
    @State private var ringing = false
    @State private var revision = 0

    private func pluck(_ degree: Int) {
        guard perform(degree) else { return }
        attacks[degree] = CACurrentMediaTime()
        ringing = true
        revision &+= 1
    }

    var body: some View {
        GeometryReader { geo in
            let playing = session.listeningToCut && !still
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !playing && (!ringing || still))) { _ in
                let now = CACurrentMediaTime()
                let time = playing ? session.selectionTime : nil
                Canvas { context, size in
                    paint(in: &context, size: size, now: now, playback: time)
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .updating($touching) { _, touching, _ in touching = true }
                .onChanged { event in
                    let y = event.location.y
                    guard y > -10, y < geo.size.height + 10 else { return }
                    var travel = sweep
                    travel.cross(event.location.x / max(1, geo.size.width), pluck: pluck)
                    if travel.last != sweep.last { sweep = travel }
                }
                .onEnded { _ in sweep = HarpSweep() })
            .onChange(of: touching) { _, down in if !down { sweep = HarpSweep() } }
            .accessibilityRepresentation {
                HStack(spacing: 0) {
                    ForEach(ChimmoMember.allCases) { member in
                        Button(member.voiceOverSummary) { pluck(member.degree) }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
        .task(id: revision) {
            guard ringing else { return }
            do { try await Task.sleep(for: .milliseconds(still ? 250 : 630)) } catch { return }
            ringing = false
        }
    }

    private func paint(in ctx: inout GraphicsContext, size: CGSize, now: Double, playback: Double?) {
        let width = size.width
        let unit = width / 7
        let foot = size.height - 23
        func bridge(_ x: Double) -> CGPoint {
            let t = x / width
            return CGPoint(x: x, y: 6 + 20 * t - 5 * sin(t * 2 * .pi))
        }
        var rail = Path()
        rail.move(to: bridge(2))
        for i in 1...48 { rail.addLine(to: bridge(2 + (width - 4) * Double(i) / 48)) }
        let brass = Color(red: 1, green: 0.84, blue: 0.59)
        ctx.stroke(rail, with: .linearGradient(Gradient(colors: [accent.opacity(0.34), brass, accent]),
                                             startPoint: .zero, endPoint: CGPoint(x: width, y: 0)),
                   style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
        var bass = Path()
        bass.move(to: CGPoint(x: 3, y: foot))
        bass.addLine(to: CGPoint(x: width - 3, y: foot))
        ctx.stroke(bass, with: .color(accent.opacity(0.38)), lineWidth: 0.7)
        for member in ChimmoMember.allCases {
            let i = member.degree
            let x = (Double(i) - 0.5) * unit
            let peg = bridge(x)
            var age = ringing ? now - attacks[i] : Double.infinity
            if let playback, let note = notes.last(where: { $0.time <= playback && Int(($0.x * 8).rounded()) == i }) {
                age = playback - note.time
            }
            let energy = age > 0.62 ? 0 : exp(-max(0, age) * 5.6)
            let bend = energy > 0 && !still ? 9 * sin(age * 50) * energy : 0
            let mid = CGPoint(x: x + bend * 0.5, y: (foot + peg.y) / 2)
            let color = energy > 0.1 ? brass : accent
            if energy > 0 {
                let glow = CGRect(x: mid.x - unit, y: mid.y - unit, width: unit * 2, height: unit * 2)
                ctx.fill(Path(ellipseIn: glow), with: .radialGradient(
                    Gradient(colors: [brass.opacity(0.52 * energy), .clear]), center: mid, startRadius: 0, endRadius: unit))
            }
            var string = Path()
            string.move(to: peg)
            string.addQuadCurve(to: CGPoint(x: x, y: foot), control: CGPoint(x: x + bend, y: mid.y))
            ctx.stroke(string, with: .color(color.opacity(0.88)), lineWidth: (member.isTriadPillar ? 1.5 : 0.92) + energy)
            let r = 2.2 + 1.9 * energy
            ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: peg.y - r, width: r * 2, height: r * 2)), with: .color(brass))
            ctx.draw(Text(member.solfege).font(.system(size: 13, weight: .medium, design: .serif))
                .foregroundColor(energy > 0.1 ? brass : .white), at: CGPoint(x: x, y: foot + 14))
        }
    }
}
