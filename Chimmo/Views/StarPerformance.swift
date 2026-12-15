import AVFoundation
import MetalKit
import SwiftUI

@MainActor
final class StarPerformance: ObservableObject {
    private let vm: ResonanceViewModel
    private let instrument: StarInstrument
    private let book: StarBook
    let journal: StarJournal
    private(set) var score: StarScore
    private(set) var atlas: StarAtlas
    private(set) var rail: StarRail
    private(set) var reef: StarReef
    private(set) var sky: StarMovement
    private(set) var sketching = false
    private(set) var preview = false
    private(set) var rejected = false
    private var erased: StarPiece?
    private var timeline: Task<Void, Never>?
    private var lastHit: StarNote?
    private var lastStrike = -10.0
    private var lastWritten = -10.0
    private var started: Double?
    private var tip: SIMD2<Float>?
    private var drawing = false
    private var previousHaptic = -10.0
    private var touchedNode: Int?
    private var completed = false
    @Published private(set) var playing = false
    @Published var repeating = false
    @Published private(set) var blocked = false
    @Published var register = 0
    weak var surface: MTKView?

    var page: Int {
        switch sky {
        case .jade: return atlas.index + 1
        case .apricot: return rail.stage
        case .iris: return journal.page(.iris)
        }
    }
    var inGarden: Bool { !sketching && sky == .iris }
    var solved: Bool { !sketching && (sky == .jade ? atlas.isSolved : sky == .apricot && rail.isSolved) }
    var canUndo: Bool {
        if erased != nil { return true }
        if sketching { return !score.notes.isEmpty }
        switch sky {
        case .jade: return !atlas.isEmpty
        case .apricot: return rail.canUndo
        case .iris: return reef.canUndo
        }
    }

    var isEmpty: Bool {
        if sketching { return score.notes.isEmpty }
        switch sky {
        case .jade: return atlas.isEmpty
        case .apricot: return rail.isEmpty
        case .iris: return reef.isEmpty
        }
    }

    private var current: StarPiece {
        if sketching { return .sketch(score, sky) }
        switch sky {
        case .jade: return .atlas(atlas)
        case .apricot: return .rail(rail)
        case .iris: return .reef(reef)
        }
    }

    var composition: StarPiece {
        guard isEmpty else { return current }
        if sketching { return .sketch(sky.prelude, sky) }
        switch sky {
        case .jade: return .atlas(atlas.demonstration)
        case .apricot: return current
        case .iris: return .reef(.prelude)
        }
    }

    init(vm: ResonanceViewModel, preferences: UserDefaults) {
        self.vm = vm
        instrument = StarInstrument(vm: vm)
        let book = StarBook(store: preferences)
        self.book = book
        let journal = StarJournal(store: preferences)
        self.journal = journal
        sketching = journal.sketching
        sky = journal.sketching ? book.selection : journal.world
        score = book[book.selection]
        atlas = journal.atlas(journal.page(.jade))
        rail = journal.rail(journal.page(.apricot))
        reef = journal.reef(journal.page(.iris))
        repeating = !sketching && sky == .iris
        register = sketching ? 5 : 0
    }

    private var aspect: Double {
        guard let size = surface?.bounds.size, size.height > 0 else { return 9 / 19.5 }
        return size.width / size.height
    }

    func plate(time: Double, still: Bool) -> StarPlate {
        let now = CACurrentMediaTime()
        return StarPlate(piece: preview ? composition : current, time: time,
                         playhead: started.map { now - $0 }, touch: lastHit, age: now - lastStrike,
                         tip: tip, energy: vm.currentAudioEnergySnapshot(), still: still)
    }

    var interactive: Bool { drawing || (!playing && CACurrentMediaTime() - lastStrike < 0.55) }

    private func changed() {
        objectWillChange.send()
        if surface?.isPaused == true { surface?.setNeedsDisplay() }
    }

    private func save() {
        if sketching { book[sky] = score } else { journal.save(current) }
        changed()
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
        let success = instrument.strike(midi: note.midi, pan: note.pan, strength: note.strength,
                                        tone: current.tone, isDirectTouch: direct)
        if blocked == success { blocked = !success }
        return success
    }

    private func audition(_ note: StarNote, direct: Bool = true) {
        let now = CACurrentMediaTime()
        ring(note, direct: direct)
        if vm.hapticsEnabled && now - previousHaptic > 0.13 {
            AcousticHapticsEngine.shared.playScrubTick()
            previousHaptic = now
        }
    }

    func trace(_ location: CGPoint, in size: CGSize) {
        guard size.width > 0, size.height > 0, !solved, !(sketching && score.isFull) else { return }
        let now = CACurrentMediaTime()
        let x = min(1, max(0, location.x / size.width))
        let y = min(1, max(0, location.y / size.height))
        let ratio = size.width / size.height
        let first = !drawing
        if first {
            if playing && (!inGarden || preview) { stop() }
            if !playing { timeline?.cancel() }
            drawing = true
            rejected = false
        }
        if sketching {
            let point = SIMD2<Float>(Float(min(0.982, max(0.018, x))), Float(min(0.79, max(0.046, y))))
            tip = point
            if let n = score.add(x: Double(point.x), y: Double(point.y), gap: now - lastWritten,
                                 newStroke: first, tuning: tuning) {
                erased = nil
                lastWritten = now
                audition(n, direct: first)
                if first || score.isFull { changed() }
            } else if surface?.isPaused == true { surface?.setNeedsDisplay() }
            return
        }
        switch sky {
        case .jade:
            let node = atlas.hit(SIMD2(x, y), aspect: ratio)
            tip = node == nil && !atlas.isEmpty ? SIMD2(Float(x), Float(y)) : nil
            defer { touchedNode = node }
            guard let node, node != touchedNode, node != atlas.path.last else {
                if surface?.isPaused == true { surface?.setNeedsDisplay() }
                return
            }
            rejected = !atlas.visit(node)
            if !rejected {
                erased = nil
                audition(atlas.note(node, at: 0, aspect: ratio))
                completed = atlas.isSolved
            }
            changed()
        case .apricot:
            guard first else { return }
            if let n = rail.tap(x: x, y: y, aspect: ratio) {
                erased = nil
                audition(n)
                completed = rail.isSolved
            } else { rejected = true }
            changed()
        case .iris:
            let beats = reef.beats
            let removing = reef.removing
            let note = first ? reef.begin(x: x, y: y, aspect: ratio) : reef.move(x: x, y: y, aspect: ratio)
            // Rebuild only when a voice crosses a musical division. Sub-pixel motion
            // still goes straight to Metal without waking the view hierarchy.
            if note != nil, let started { start(from: started, direct: false, resume: true) }
            if let note, first || now - lastWritten > 0.11 {
                lastWritten = now
                audition(note)
            }
            if first || beats != reef.beats || removing != reef.removing { changed() }
            else if surface?.isPaused == true { surface?.setNeedsDisplay() }
        }
    }

    func finishStroke(answer: Bool = true) {
        guard drawing else { return }
        tip = nil
        touchedNode = nil
        drawing = false
        if inGarden { reef.end() }
        save()
        let celebrate = completed
        completed = false
        guard answer, !blocked else { return }
        if celebrate { start(from: CACurrentMediaTime() + 0.34, direct: false); return }
        if inGarden, let started {
            if reef.isEmpty { stop() }
            else { start(from: started, direct: false, resume: true) }
        }
        guard sketching, let last = score.notes.last else { return }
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
        preview = false
        started = nil
        lastHit = nil
        changed()
    }

    func togglePlay() {
        let wasPlaying = playing
        stop()
        guard !wasPlaying else { return }
        rejected = false
        preview = isEmpty && (sky != .apricot || sketching)
        start(from: CACurrentMediaTime(), direct: true)
    }

    // Rebuild an edited loop against the original downbeat. No polling timer and no
    // re-triggering notes already heard in this cycle.
    private func start(from epoch: Double, direct: Bool, resume: Bool = false) {
        timeline?.cancel()
        let piece = composition
        let events = piece.events(aspect: aspect)
        let skip = resume ? CACurrentMediaTime() - epoch : -.infinity
        started = epoch
        if !playing { playing = true }
        timeline = Task { [weak self] in
            var first = direct
            var origin = epoch
            repeat {
                guard !Task.isCancelled, self != nil else { return }
                self?.started = origin
                for note in events {
                    if origin == epoch && note.time <= skip { continue }
                    do { try await Self.wait(until: origin + note.time) } catch { return }
                    guard let self else { return }
                    if !ring(note, direct: first) { stop(); return }
                    first = false
                }
                origin += piece.duration
                do { try await Self.wait(until: origin) } catch { return }
            } while self?.repeating == true
            self?.started = nil
            self?.playing = false
            self?.preview = false
            self?.changed()
        }
    }

    func show(_ world: StarMovement, sketch: Bool = false, page: Int? = nil) {
        stop()
        sketching = sketch
        journal.sketching = sketch
        sky = world
        blocked = false
        rejected = false
        erased = nil
        lastWritten = -10
        register = sketch ? 5 : 0
        repeating = inGarden
        if sketch {
            book.selection = world
            score = book[world]
        } else {
            journal.world = world
            if let page {
                journal.select(page, in: world)
                switch world {
                case .jade: atlas = journal.atlas(journal.page(world))
                case .apricot: rail = journal.rail(journal.page(world))
                case .iris: reef = journal.reef(journal.page(world))
                }
            }
        }
        changed()
    }

    func stepSky(_ step: Int) {
        let total = StarMovement.allCases.count
        let next = StarMovement(rawValue: (sky.rawValue + step + total) % total) ?? .jade
        show(next, sketch: sketching)
    }

    func nextStage() {
        guard solved else { return }
        if page == journal.limit(sky) { stepSky(1) }
        else { show(sky, page: page + 1) }
    }

    func transplant(_ source: StarPiece) {
        if !inGarden { show(.iris) }
        stop()
        reef.transplant(source.events(aspect: aspect))
        save()
        togglePlay()
    }

    func hint() {
        guard !solved, !sketching else { return }
        stop()
        if sky == .jade, atlas.suggestion == nil {
            repeat { atlas.undo() } while !atlas.isEmpty && atlas.suggestion == nil
            rejected = false
            save()
            return
        }
        if let p = suggestedPoint {
            trace(CGPoint(x: p.x * aspect, y: p.y), in: CGSize(width: aspect, height: 1))
            finishStroke()
        }
    }

    func undo() {
        stop()
        rejected = false
        if let erased {
            switch erased {
            case let .atlas(map): atlas = map
            case let .rail(train): rail = train
            case let .sketch(previous, _): score = previous
            case .reef: break
            }
            self.erased = nil
        } else if sketching { score.undoStroke() }
        else {
            switch sky {
            case .jade: atlas.undo()
            case .apricot: rail.undo()
            case .iris: reef.undo()
            }
        }
        save()
    }

    func clear() {
        stop()
        rejected = false
        if !isEmpty && !inGarden { erased = current }
        if sketching { score = StarScore() }
        else {
            switch sky {
            case .jade: atlas.reset()
            case .apricot: rail.reset()
            case .iris: reef.reset()
            }
        }
        save()
    }

    private var suggestedPoint: SIMD2<Double>? {
        switch sky {
        case .jade: return atlas.suggestion.map { atlas.center($0, aspect: aspect) }
        case .apricot: return rail.hint(aspect: aspect)
        case .iris: return nil
        }
    }

    // VoiceOver offers a playable hint first whenever the route can still be completed.
    var targets: [SIMD2<Double>] {
        if sketching {
            return (0...10).map { SIMD2(0.14 + Double(score.notes.count % 9) * 0.09, 0.735 - Double($0) / 17) }
        }
        let points: [SIMD2<Double>]
        switch sky {
        case .jade: points = atlas.choices.map { atlas.center($0, aspect: aspect) }
        case .apricot: points = rail.controls(aspect: aspect)
        case .iris:
            return reef.centers + (reef.isFull ? [] : StarReef.prelude.centers.filter { p in
                reef.centers.allSatisfy { q in hypot(q.x - p.x, q.y - p.y) > 0.114 }
            })
        }
        guard let preferred = suggestedPoint else { return points }
        return [preferred] + points.filter { $0 != preferred }
    }

    func placeAccessibleStar() {
        guard !solved else { nextStage(); return }
        let options = targets
        guard !options.isEmpty else { return }
        let point = options[min(register, options.count - 1)]
        trace(CGPoint(x: point.x * aspect, y: point.y), in: CGSize(width: aspect, height: 1))
        finishStroke()
        if !sketching { register = 0 }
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

        init(_ parent: StarSurface) {
            engine = parent.engine
            performance = parent.performance
        }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
            if view.isPaused { view.setNeedsDisplay() }
        }

        func draw(in view: MTKView) {
            guard active, let drawable = view.currentDrawable else { return }
            let now = CACurrentMediaTime()
            let dt = stamp > 0 ? min(0.08, now - stamp) : 0
            stamp = now
            let fps = performance.interactive ? 60 : 30
            if view.preferredFramesPerSecond != fps { view.preferredFramesPerSecond = fps }
            if motion { time += dt }
            let frame = performance.plate(time: motion ? time : 0, still: !motion)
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
