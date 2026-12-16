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
    private(set) var meadow = true
    private(set) var sketching = false
    private(set) var cut: StarCut?
    private(set) var variation: StarPhrase?
    private(set) var improvisation: StarCut?
    private var improvisationSource: String?
    var prefersImprovisation: Bool {
        meadow && improvisation != nil && improvisationSource == vm.activeTrackDocument.specimenKey
    }
    private var wind = ChamberWind()
    private var strand = ChamberWind()
    private var pen = StarFreehand()
    private var touchMode = MeadowTouch.blank
    private var sunlight: Double?
    private var skyAtTouch = 0.0
    private(set) var turningWind: AcousticWashKind?
    private var touchOrigin = SIMD2<Double>.zero
    private var thread: SIMD2<Float>?
    private var carried: StarCut?
    private var projected: StarScore?
    private var keyboard: StarScore?
    private(set) var callChoir = 0
    private var greeting = false
    private(set) var original: StarCut?
    private(set) var pinned: StarCut?
    private(set) var reflected = false
    private(set) var selection: ClosedRange<Int>?
    private(set) var hovered: StarMovement?
    private(set) var weatherVisible = false
    private(set) var unframed = false
    private(set) var transitionOrigin: SIMD2<Double>?

    private var visibleNotes: StarScore {
        if touchMode == .draw { return pen.score }
        return keyboard ?? projected ?? wind.score
    }
    var night = false
    private(set) var preview = false
    private(set) var listeningToCut = false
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
    private var tuningStar: Int?
    private(set) var ornament: Int?
    private(set) var bell: Int?
    var amber = false
    var hideMiniatures = false
    private var curtain: Float = 0
    private var lastFrame = 0.0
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
    var inGarden: Bool { !meadow && !sketching && sky == .iris }
    var solved: Bool { !meadow && !sketching && (sky == .jade ? atlas.isSolved : sky == .apricot && rail.isSolved) }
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
        if meadow { return false }
        if sketching { return score.notes.isEmpty }
        switch sky {
        case .jade: return atlas.isEmpty
        case .apricot: return rail.isEmpty
        case .iris: return reef.isEmpty
        }
    }

    private var current: StarPiece {
        if meadow { return .meadow(visibleNotes) }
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
        improvisation = journal.hand
        meadow = journal.meadow
        sketching = !journal.meadow && journal.sketching
        sky = sketching ? book.selection : journal.world
        score = book[book.selection]
        atlas = journal.atlas(journal.page(.jade))
        rail = journal.rail(journal.page(.apricot))
        reef = journal.reef(journal.page(.iris))
        repeating = inGarden
        register = sketching ? 5 : 0
        reloadCut()
        updateWind(at: CACurrentMediaTime())
    }

    private func reloadCut() {
        cut = (meadow || inGarden || sketching) ? nil : journal.cut(sky, page: page)
        variation = cut?.phrase
    }

    func showMeadow() {
        let origin = StarLanding.point(for: sky, aspect: aspect)
        stop()
        weatherVisible = false
        transitionOrigin = origin
        journal.meadow = true
        meadow = true
        sketching = false
        blocked = false
        repeating = false
        rejected = false
        register = 0
        erased = nil
        reloadCut()
        updateWind(at: CACurrentMediaTime())
        changed()
    }

    // The score editor lives in the meadow itself. Its untrimmed source stays
    // immutable so moving the endpoints never progressively rounds the timing.
    func hold(_ clip: StarCut, play: Bool = false) {
        guard clip.isValid else { return }
        if !meadow { showMeadow() }
        stop()
        setSource(clip)
        if play, let pinned { hear(pinned) }
    }

    private func setSource(_ clip: StarCut) {
        weatherVisible = false
        original = clip
        selection = nil
        reflected = false
        arrange()
    }

    private func arrange() {
        guard let original else { return }
        let passage = selection.map { original.excerpt($0) } ?? original
        let clip = reflected ? passage.reflection : passage
        pinned = clip
        projected = clip.kiteScore
        register = 0
        changed()
    }

    func trim(_ bounds: ClosedRange<Int>?) {
        guard let original, bounds != selection else { return }
        if let bounds {
            guard original.score.notes.indices.contains(bounds.lowerBound),
                  original.score.notes.indices.contains(bounds.upperBound) else { return }
        }
        stopListening()
        selection = bounds
        arrange()
    }

    func returnToSong() {
        stopListening()
        original = nil
        selection = nil
        reflected = false
        pinned = nil
        projected = nil
        register = 0
        weatherVisible = false
        updateWind(at: CACurrentMediaTime())
        changed()
    }

    func recall() {
        let skies = StarMovement.allCases
        let saved = skies.compactMap(drawing)
        let choices = saved.isEmpty
            ? skies.map { StarCut(score: $0.prelude, track: nil, sketch: $0, offset: 0) } : saved
        if let prior = original?.sketch, let i = choices.firstIndex(where: { $0.sketch == prior }) {
            hold(choices[(i + 1) % choices.count], play: true)
        } else if let first = choices.first {
            hold(first, play: true)
        }
    }

    func turnAround() {
        if pinned == nil, let song = currentClipping() { hold(song) }
        guard pinned != nil else { return }
        stopListening()
        weatherVisible = false
        reflected.toggle()
        arrange()
        if let pinned { hear(pinned) }
    }

    func toggleFrame() {
        guard meadow else { return }
        weatherVisible = false
        unframed.toggle()
        changed()
    }

    func toggleWeather() {
        unframed = false
        weatherVisible.toggle()
        changed()
    }

    func visit(_ world: StarMovement, carrying: StarCut? = nil) {
        let point = StarLanding.point(for: world, aspect: aspect)
        if let clip = carrying ?? pinned { use(clip, in: world) }
        else { show(world) }
        transitionOrigin = point
    }

    private func touchMeadow(_ p: SIMD2<Double>, aspect: Double, now: Double, first: Bool) {
        if first {
            updateWind(at: now)
            let visible = projected ?? wind.score
            touchMode = MeadowTouch.start(p, aspect: aspect, score: visible)
            touchOrigin = p
            skyAtTouch = atmosphere.sun
            hovered = nil
            if touchMode == .play {
                strand = ChamberWind(score: visible)
                carried = pinned ?? wind.clipping
            }
        }
        let moved = hypot((p.x - touchOrigin.x) * max(1, aspect),
                          (p.y - touchOrigin.y) * max(1, 1 / aspect))
        switch touchMode {
        case .draw:
            if let note = pen.trace(p, now: now, aspect: aspect, tuning: tuning) {
                audition(note)
                thread = note.point
            }
            tip = SIMD2<Float>(p)
        case .play:
            if let note = strand.play(at: p, aspect: aspect, now: now) {
                audition(note)
                thread = note.point
            }
            if moved > 0.055 { tip = SIMD2<Float>(p) }
        case .visit: break
        case .lake:
            guard !vm.isTidestoneRulerLocked,
                  sunlight != nil || abs(p.x - touchOrigin.x) > 0.016 else { return }
            // Let Metal follow the hand. Publish to the shared player and widgets once at lift.
            sunlight = min(1, max(0.011, skyAtTouch + (p.x - touchOrigin.x) / 0.65))
            if surface?.isPaused == true { surface?.setNeedsDisplay() }
            return
        case .mill:
            guard turningWind != nil || abs(p.x - touchOrigin.x) > 0.046 else { return }
            let weathers = AcousticWashKind.allCases
            let i = min(weathers.count - 1, max(0, Int(p.x * Double(weathers.count))))
            if weathers[i] != turningWind {
                turningWind = weathers[i]
                if vm.hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
                changed()
            }
            return
        case .mie, .mou:
            // A stroke between the two figures invites all seven friends.
            // Keep the original tap actions and cancel an incomplete crossing.
            if moved > 0.118 || greeting {
                let hit = MeadowTouch.start(p, aspect: aspect, score: visibleNotes)
                let other = touchMode == .mie ? MeadowTouch.mou : .mie
                if hit == other && !greeting && vm.hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
                greeting = hit == other
                if !greeting && (p.y < 0.47 || p.y > 0.705) { touchMode = .blank }
                tip = SIMD2<Float>(p)
                thread = SIMD2<Float>(touchOrigin)
                if surface?.isPaused == true { surface?.setNeedsDisplay() }
            }
            return
        case .blank:
            return
        }
        let target = StarLanding.hit(p, aspect: aspect)
        if hovered != target {
            hovered = target
            if target != nil, vm.hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
            changed()
        }
        if surface?.isPaused == true { surface?.setNeedsDisplay() }
    }

    private func finishMeadow(accept: Bool) {
        let mode = touchMode
        let joined = greeting
        let travelled = thread != nil
        greeting = false
        let landing = hovered
        let take = mode == .draw ? pen.finish() : strand.release()
        let gift = carried
        let light = sunlight
        let breeze = turningWind
        sunlight = nil
        turningWind = nil
        touchMode = .blank
        carried = nil
        thread = nil
        hovered = nil
        guard accept else { changed(); return }
        switch mode {
        case .mill:
            if let breeze {
                if !vm.isWeatherWashActivelyPlaying(breeze) { vm.toggleWashKind(breeze) }
                weatherVisible = false
            } else { toggleWeather() }
        case .lake:
            if let light { vm.scrubTidestoneRuler(to: light) }
            else if weatherVisible { toggleWeather() }
            else { toggleFrame() }
        case .mie, .mou:
            if joined {
                if unframed { toggleFrame() }
                callChoir &+= 1
            } else if !travelled {
                if mode == .mie { recall() } else { turnAround() }
            }
        case .visit(let scene):
            if landing == scene { visit(scene) }
        case .play, .draw:
            // Carry an edited score intact even when the departing finger brushes a second kite.
            if let landing, let gift, pinned != nil {
                visit(landing, carrying: gift)
                return
            }
            if let take {
                improvisation = take
                improvisationSource = vm.activeTrackDocument.specimenKey
                journal.hand = take
                // The last strike must be allowed to decay when the finger lifts.
                setSource(take)
                if landing == nil, !blocked, let projected { echo(projected) }
            }
            if let landing, let clip = take ?? gift { visit(landing, carrying: clip) }
        case .blank:
            if unframed { toggleFrame() }
            else if weatherVisible { toggleWeather() }
        }
        changed()
    }

    func use(_ clip: StarCut, in world: StarMovement) {
        guard clip.isValid else { return }
        if world == .iris {
            plantNotes(clip.score.notes)
            return
        }
        show(world)
        journal.setCut(clip, in: world, page: page)
        reloadCut()
        save()
        // Keep the player's existing path. Only replay automatically when the route is complete.
        if solved { togglePlay() }
        else if let first = clip.score.notes.first { audition(first) }
    }

    func restoreOriginalScore() {
        guard cut != nil else { return }
        stop()
        journal.setCut(nil, in: sky, page: page)
        reloadCut()
        save()
    }

    var imprint: StarImprint {
        let sky = atmosphere
        return StarImprint(piece: current, cut: cut, sun: sky.sun, intensity: sky.intensity, pitch: sky.pitch)
    }

    func carryHome() {
        if let melody = imprint.melody { hold(melody, play: true) }
    }

    func projectKeys(_ score: StarScore?) {
        keyboard = score.flatMap { StarPhrase(notes: $0.notes)?.score }
        if surface?.isPaused == true { surface?.setNeedsDisplay() }
    }

    func playKey(_ note: StarNote) {
        if playing { stop() }
        audition(note)
    }

    func currentClipping() -> StarCut? {
        updateWind(at: CACurrentMediaTime())
        return wind.clipping
    }

    func drawing(_ sky: StarMovement) -> StarCut? {
        let copy = book[sky]
        guard !copy.notes.isEmpty else { return nil }
        return StarCut(score: copy, track: nil, sketch: sky, offset: 0)
    }

    private func updateWind(at now: Double) {
        let clock = vm.playbackClock.position(at: now, advancing: vm.isAnyAudioPlaying && vm.isMusicLayerActive)
        if !drawing || touchMode == .blank { wind.update(document: vm.activeTrackDocument, time: clock) }
    }

    // In reduced motion the Metal surface sleeps between inputs. Only redraw on a page turn.
    func refreshStillScore() {
        guard meadow, !drawing, pinned == nil, surface?.isPaused == true else { return }
        let previous = (wind.track, wind.start)
        updateWind(at: CACurrentMediaTime())
        if previous != (wind.track, wind.start) { changed() }
    }

    var atmosphere: StarAtmosphere {
        let audible = vm.isWeatherWashActivelyPlaying(vm.washKind)
        let day = vm.isTidestoneRulerLocked || vm.tidestoneEbbProgress > 0.01
            ? vm.tidestoneEbbProgress : 0.34
        let previewWeather = turningWind.flatMap { TidestoneWashDescriptor(rawValue: $0.rawValue) }
        let gain = audible ? min(1, 0.42 + 0.58 * vm.noiseLevel) : 0
        return StarAtmosphere(style: amber ? .oledAmber : night ? .nightBasalt : .dayPaper, sun: sunlight ?? day,
                              weather: previewWeather ?? vm.currentTidestoneWashDescriptor,
                              intensity: previewWeather == nil ? gain : 0.89)
    }

    private var aspect: Double {
        guard let size = surface?.bounds.size, size.height > 0 else { return 9 / 19.5 }
        return size.width / size.height
    }

    func plate(time: Double, still: Bool) -> StarPlate {
        let now = CACurrentMediaTime()
        let accompanying = vm.isAnyAudioPlaying && vm.isMusicLayerActive
        var sky = atmosphere
        var head = started.map { now - $0 }
        if meadow || accompanying {
            updateWind(at: now)
            let clock = vm.playbackClock.position(at: now, advancing: accompanying) - wind.start
            if meadow, !listeningToCut { head = accompanying && pinned == nil && keyboard == nil && !drawing ? clock : nil }
            if accompanying, let n = wind.score.notes.last(where: { $0.time <= clock }) {
                sky.pitch = max(0, min(1, Double(n.midi - 36) / 60))
            }
        }
        let step = Float(min(1, max(0, now - lastFrame) * 4.6))
        lastFrame = now
        if still { curtain = hideMiniatures ? 1 : 0 }
        else { curtain = min(1, max(0, curtain + (hideMiniatures ? step : -step))) }
        return StarPlate(piece: preview ? composition : current, time: time, playhead: head,
                         touch: lastHit, age: now - lastStrike, tip: tip,
                         energy: vm.currentAudioEnergySnapshot(), still: still, atmosphere: sky,
                         destination: hovered, thread: thread, curtain: curtain)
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
                                        tone: listeningToCut ? .porcelain : current.tone, isDirectTouch: direct)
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
        guard size.width > 0, size.height > 0, !(sketching && score.isFull) else { return }
        let now = CACurrentMediaTime()
        let x = min(1, max(0, location.x / size.width))
        let y = min(1, max(0, location.y / size.height))
        let ratio = size.width / size.height
        let first = !drawing
        if first {
            if playing && (!inGarden || preview) { stop() }
            if !playing { timeline?.cancel() }
            drawing = true
            ornament = nil
            bell = nil
            rejected = false
        }
        if meadow {
            touchMeadow(SIMD2(x, y), aspect: ratio, now: now, first: first)
            return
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
            if first, let node, node == atlas.path.last || atlas.isSolved {
                tuningStar = node
                touchedNode = node
                return
            }
            if node != tuningStar { tuningStar = nil }
            guard !atlas.isSolved else { return }
            tip = node == nil && !atlas.isEmpty ? SIMD2(Float(x), Float(y)) : nil
            defer { touchedNode = node }
            guard let node, node != touchedNode, node != atlas.path.last else {
                if surface?.isPaused == true { surface?.setNeedsDisplay() }
                return
            }
            rejected = !atlas.visit(node)
            if !rejected {
                erased = nil
                previewStar(node, aspect: ratio)
                completed = atlas.isSolved
            }
            changed()
        case .apricot:
            guard first else { return }
            let connected = rail.isSolved
            if let n = rail.tap(x: x, y: y, aspect: ratio) {
                erased = nil
                let index = rail.phraseIndex(x: x, y: y, aspect: ratio)
                bell = rail.bell(x: x, y: y, aspect: ratio)
                let lead = bell == 2 ? n.midi + 12 : n.midi - 12
                audition(variation?.voice(n, index: index, answering: lead) ?? n)
                completed = !connected && rail.isSolved
            } else { rejected = true }
            changed()
        case .iris:
            let beats = reef.beats
            let removing = reef.removing
            let duet = reef.duetPreview
            let note = first ? reef.begin(x: x, y: y, aspect: ratio) : reef.move(x: x, y: y, aspect: ratio)
            // Rebuild only when a voice crosses a musical division. Sub-pixel motion
            // still goes straight to Metal without waking the view hierarchy.
            if note != nil, let started { start(from: started, direct: false, resume: true) }
            if let note, first || now - lastWritten > 0.11 {
                lastWritten = now
                audition(note)
            }
            if first || beats != reef.beats || removing != reef.removing || duet != reef.duetPreview { changed() }
            else if surface?.isPaused == true { surface?.setNeedsDisplay() }
        }
    }

    private func previewStar(_ node: Int, aspect: Double) {
        timeline?.cancel()
        let notes = atlas.preview(node, aspect: aspect, phrase: variation)
        guard let lead = notes.first else { return }
        audition(lead)
        guard !blocked, notes.count > 1 else { return }
        let origin = CACurrentMediaTime()
        timeline = Task { [weak self] in
            for reply in notes.dropFirst() {
                do { try await Self.wait(until: origin + reply.time) } catch { return }
                guard self?.ring(reply, direct: false) == true else { return }
            }
        }
    }

    func finishStroke(answer: Bool = true) {
        guard drawing else { return }
        tip = nil
        touchedNode = nil
        drawing = false
        if meadow {
            finishMeadow(accept: answer)
            return
        }
        // Only a stationary tap retunes a star. Dragging from the last
        // vertex still resumes the path without changing the arrangement.
        if let node = tuningStar, answer, atlas.turn(node) {
            ornament = atlas.ornament(node)
            erased = nil
            previewStar(node, aspect: aspect)
        }
        tuningStar = nil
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
        if sketching { echo(score) }
    }

    private func echo(_ score: StarScore) {
        guard let last = score.notes.last else { return }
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
        listeningToCut = false
        started = nil
        lastHit = nil
        changed()
    }

    func hear(_ cut: StarCut) {
        let wasListening = listeningToCut
        stop()
        guard !wasListening, cut.isValid else { return }
        listeningToCut = true
        start(from: CACurrentMediaTime(), direct: true, selection: cut.kiteScore)
    }

    func stopListening() {
        if listeningToCut { stop() }
        else if meadow { timeline?.cancel() }
    }

    var selectionTime: Double? {
        guard listeningToCut, let started else { return nil }
        return CACurrentMediaTime() - started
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
    private func start(from epoch: Double, direct: Bool, resume: Bool = false, selection: StarScore? = nil) {
        timeline?.cancel()
        let piece = selection.map(StarPiece.meadow) ?? composition
        let events = piece.events(aspect: aspect, phrase: variation)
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
            } while selection == nil && self?.repeating == true
            self?.listeningToCut = false
            self?.started = nil
            self?.playing = false
            self?.preview = false
            self?.changed()
        }
    }

    func show(_ world: StarMovement, sketch: Bool = false, page: Int? = nil) {
        stop()
        if meadow { returnToSong() }
        transitionOrigin = nil
        unframed = false
        weatherVisible = false
        meadow = false
        journal.meadow = false
        sketching = sketch
        journal.sketching = sketch
        sky = world
        ornament = nil
        bell = nil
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
        reloadCut()
        changed()
    }

    func stepSky(_ step: Int) {
        if !sketching {
            if meadow { show(step > 0 ? .jade : .iris); return }
            if (sky == .jade && step < 0) || (sky == .iris && step > 0) {
                showMeadow()
                return
            }
        }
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
        var chosen = variation
        if inGarden {
            switch source {
            case let .atlas(map): chosen = journal.cut(.jade, page: map.index + 1, complete: true)?.phrase
            case let .rail(train): chosen = journal.cut(.apricot, page: train.stage, complete: true)?.phrase
            default: break
            }
        }
        plantNotes(source.events(aspect: aspect, phrase: chosen))
    }

    private func plantNotes(_ notes: [StarNote]) {
        if !inGarden { show(.iris) }
        stop()
        reef.transplant(notes)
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
        ornament = nil
        bell = nil
        rejected = false
        if let erased {
            switch erased {
            case let .atlas(map): atlas = map
            case let .rail(train): rail = train
            case let .sketch(previous, _): score = previous
            case .reef, .meadow: break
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
        ornament = nil
        bell = nil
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
        if meadow { return visibleNotes.notes.map { SIMD2($0.x, $0.y) } }
        if sketching {
            return (0...10).map { SIMD2(0.14 + Double(score.notes.count % 9) * 0.09, 0.735 - Double($0) / 17) }
        }
        let points: [SIMD2<Double>]
        switch sky {
        case .jade:
            let choices = solved ? Array(atlas.chart.stars.indices) : atlas.choices + Array(atlas.path.suffix(1))
            points = choices.map { atlas.center($0, aspect: aspect) }
        case .apricot: points = rail.playableControls(aspect: aspect)
        case .iris:
            return reef.centers + (reef.isFull ? [] : StarReef.prelude.centers.filter { p in
                reef.centers.allSatisfy { q in hypot(q.x - p.x, q.y - p.y) > 0.114 }
            })
        }
        guard let preferred = suggestedPoint else { return points }
        return [preferred] + points.filter { $0 != preferred }
    }

    func placeAccessibleStar() {
        let options = targets
        guard !options.isEmpty else { return }
        let point = options[min(register, options.count - 1)]
        trace(CGPoint(x: point.x * aspect, y: point.y), in: CGSize(width: aspect, height: 1))
        finishStroke()
        if !sketching && !meadow { register = 0 }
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
        let transition = StarTransition()

        init(_ parent: StarSurface) {
            engine = parent.engine
            performance = parent.performance
        }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
            transition.reset()
            if view.isPaused { view.setNeedsDisplay() }
        }

        func draw(in view: MTKView) {
            guard active, let drawable = view.currentDrawable else { return }
            let now = CACurrentMediaTime()
            let dt = stamp > 0 ? min(0.08, now - stamp) : 0
            stamp = now
            if motion { time += dt }
            let frame = performance.plate(time: motion ? time : 0, still: !motion)
            if let commands = try? transition.draw(frame, with: engine, to: drawable.texture,
                                                   origin: performance.transitionOrigin, now: now) {
                let fps = transition.isActive || performance.interactive ? 60 : 30
                if view.preferredFramesPerSecond != fps { view.preferredFramesPerSecond = fps }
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
        if paused { context.coordinator.transition.reset() }
        if paused != view.isPaused { context.coordinator.stamp = 0 }
        view.isPaused = paused
        view.enableSetNeedsDisplay = active && reduceMotion
        if active && paused { view.setNeedsDisplay() }
    }

    static func dismantleUIView(_ view: MTKView, coordinator: Coordinator) {
        view.isPaused = true
        coordinator.transition.reset()
        view.delegate = nil
    }
}
