import AVFoundation
import MetalKit
import SwiftUI

@MainActor
final class StarPerformance: ObservableObject {
    private let vm: ResonanceViewModel
    private let instrument: StarInstrument
    private let book: StarBook
    private var score: StarScore
    private var erased: StarScore?
    private var timeline: Task<Void, Never>?
    private var lastHit: StarNote?
    private var lastStrike = -10.0
    private var lastWritten = -10.0
    private var started: Double?
    private var tip: SIMD2<Float>?
    private var drawing = false
    private var previousHaptic = -10.0
    private(set) var sky: StarMovement
    private(set) var preview = false
    private(set) var count: Int = 0
    private(set) var isFull = false
    @Published private(set) var playing = false
    @Published var repeating = false
    @Published private(set) var blocked = false
    @Published var register = 5
    weak var surface: MTKView?

    var canUndo: Bool { count > 0 || erased != nil }
    var isEmpty: Bool { count == 0 }
    var composition: StarScore { isEmpty ? sky.prelude : score }

    init(vm: ResonanceViewModel, preferences: UserDefaults) {
        self.vm = vm
        instrument = StarInstrument(vm: vm)
        let book = StarBook(store: preferences)
        self.book = book
        sky = book.selection
        score = book[book.selection]
        count = score.notes.count
        isFull = score.isFull
    }

    func plate(time: Double, movement: SIMD3<Float>, still: Bool) -> StarPlate {
        let now = CACurrentMediaTime()
        return StarPlate(score: preview ? sky.prelude : score, movement: movement,
                         time: time, playhead: started.map { now - $0 }, touch: lastHit,
                         age: now - lastStrike, tip: tip, energy: vm.currentAudioEnergySnapshot(), still: still)
    }

    var interactive: Bool { drawing || (!playing && CACurrentMediaTime() - lastStrike < 0.55) }

    private func changed() {
        objectWillChange.send()
        count = score.notes.count
        isFull = score.isFull
        if surface?.isPaused == true { surface?.setNeedsDisplay() }
    }

    private var tuning: StarTuning {
        guard vm.isAnyAudioPlaying, vm.isMusicLayerActive else { return sky.tuning }
        let document = vm.activeTrackDocument
        let indices = document.scaleMode.isMinorFlavored ? [0, 2, 3, 4, 6] : [0, 1, 2, 4, 5]
        let scale = document.scaleMode.semitoneOffsets
        return StarTuning(root: max(48, min(69, document.rootMIDI)), intervals: indices.map { scale[$0] })
    }

    @discardableResult
    private func ring(_ note: StarNote, direct: Bool) -> Bool {
        lastHit = note
        lastStrike = CACurrentMediaTime()
        if surface?.isPaused == true { surface?.setNeedsDisplay() }
        let success = instrument.strike(midi: note.midi, pan: note.pan, strength: note.strength, isDirectTouch: direct)
        if blocked == success { blocked = !success }
        return success
    }

    func trace(_ location: CGPoint, in size: CGSize) {
        guard !score.isFull, size.width > 0, size.height > 0 else { return }
        let now = CACurrentMediaTime()
        let x = min(0.982, max(0.018, location.x / size.width))
        let y = min(0.79, max(0.046, location.y / size.height))
        let first = !drawing
        if first {
            if playing { stop() } else { timeline?.cancel() }
            preview = false
            erased = nil
            drawing = true
        }
        tip = SIMD2(Float(x), Float(y))
        if let n = score.add(x: x, y: y, gap: now - lastWritten, newStroke: first, tuning: tuning) {
            lastWritten = now
            ring(n, direct: first)
            if vm.hapticsEnabled && now - previousHaptic > 0.21 {
                AcousticHapticsEngine.shared.playScrubTick()
                previousHaptic = now
            }
            if first || score.isFull { changed() }
        } else if surface?.isPaused == true {
            surface?.setNeedsDisplay()
        }
    }

    func finishStroke(answer: Bool = true) {
        guard drawing else { return }
        tip = nil
        drawing = false
        book[sky] = score
        changed()
        guard answer, !blocked, let last = score.notes.last else { return }
        let responses = score.answer
        timeline = Task { [weak self] in
            let epoch = CACurrentMediaTime()
            for note in responses {
                do { try await Self.wait(until: epoch + note.time - last.time) } catch { return }
                guard self?.ring(note, direct: false) == true else { return }
            }
        }
    }

    private static func wait(until deadline: Double) async throws {
        let delay = deadline - CACurrentMediaTime()
        if delay > 0 { try await Task.sleep(for: .seconds(delay)) }
        try Task.checkCancellation()
    }

    func stop() {
        finishStroke(answer: false)
        timeline?.cancel()
        timeline = nil
        instrument.finish()
        playing = false
        started = nil
        lastHit = nil
        changed()
    }

    func togglePlay() {
        let wasPlaying = playing
        stop()
        guard !wasPlaying else { return }
        preview = isEmpty
        let piece = composition
        playing = true
        timeline = Task { [weak self] in
            var first = true
            repeat {
                guard !Task.isCancelled else { return }
                let epoch = CACurrentMediaTime()
                self?.started = epoch
                for note in piece.events {
                    do { try await Self.wait(until: epoch + note.time) } catch { return }
                    guard let self else { return }
                    if !ring(note, direct: first) {
                        stop()
                        return
                    }
                    first = false
                }
                do { try await Self.wait(until: epoch + piece.duration - 1.05) } catch { return }
            } while self?.repeating == true
            self?.started = nil
            self?.playing = false
            self?.changed()
        }
    }

    func stepSky(_ step: Int) {
        stop()
        let total = StarMovement.allCases.count
        sky = StarMovement(rawValue: (sky.rawValue + step + total) % total) ?? .jade
        book.selection = sky
        preview = false
        blocked = false
        erased = nil
        score = book[sky]
        lastWritten = -10
        changed()
    }

    func undo() {
        stop()
        if let erased {
            score = erased
            self.erased = nil
        } else {
            score.undoStroke()
        }
        book[sky] = score
        changed()
    }

    func clear() {
        stop()
        if !score.notes.isEmpty { erased = score }
        score = StarScore()
        book[sky] = score
        preview = false
        changed()
    }

    func placeAccessibleStar() {
        let x = 0.14 + Double(score.notes.count % 9) * 0.09
        trace(CGPoint(x: x, y: 0.735 - Double(register) / 17), in: CGSize(width: 1, height: 1))
        finishStroke()
    }
}

struct StarSurface: UIViewRepresentable {
    let engine: StarRenderer
    let performance: StarPerformance
    let active: Bool
    let reduceMotion: Bool

    @MainActor
    final class Coordinator: NSObject, MTKViewDelegate {
        let engine: StarRenderer
        let performance: StarPerformance
        var active = false
        var motion = true
        var time = 0.0
        var stamp = 0.0
        var weights: SIMD3<Float>

        init(_ parent: StarSurface) {
            engine = parent.engine
            performance = parent.performance
            weights = parent.performance.sky.weights
        }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
            if view.isPaused { view.setNeedsDisplay() }
        }

        func draw(in view: MTKView) {
            guard active, let drawable = view.currentDrawable else { return }
            let now = CACurrentMediaTime()
            let dt = stamp > 0 ? min(0.08, now - stamp) : 0
            stamp = now
            let target = performance.sky.weights
            let transitioning = simd_distance(weights, target) > 0.001
            let fps = performance.interactive || transitioning ? 60 : 30
            if view.preferredFramesPerSecond != fps { view.preferredFramesPerSecond = fps }
            if motion { time += dt }
            weights = motion && transitioning ? weights + (target - weights) * Float(1 - exp(-dt * 5.4)) : target
            let frame = performance.plate(time: motion ? time : 0, movement: weights, still: !motion)
            if let commands = try? engine.draw(frame, to: drawable.texture) {
                commands.present(drawable)
                commands.commit()
            }
        }
    }

    final class Surface: MTKView {
        override func layoutSubviews() {
            super.layoutSubviews()
            let scale = min(1.5, max(traitCollection.displayScale, 1))
            let size = CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
            if size.width > 0, size.height > 0, drawableSize != size { drawableSize = size }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> MTKView {
        let view = Surface(frame: .zero, device: engine.device)
        view.backgroundColor = .black
        view.isOpaque = true
        view.autoResizeDrawable = false
        view.colorPixelFormat = .bgra8Unorm
        view.delegate = context.coordinator
        performance.surface = view
        return view
    }

    func updateUIView(_ view: MTKView, context: Context) {
        context.coordinator.active = active
        context.coordinator.motion = !reduceMotion
        let paused = !active || reduceMotion
        if paused != view.isPaused { context.coordinator.stamp = 0 }
        view.isPaused = paused
        view.enableSetNeedsDisplay = active && reduceMotion
        if active && paused { view.setNeedsDisplay() }
    }

    static func dismantleUIView(_ view: MTKView, coordinator: Coordinator) {
        view.isPaused = true
        view.delegate = nil
    }
}
