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
    private var lake = LakeStroke()
    private var ripple = SIMD2<Float>.zero
    private var rippleAt = -10.0
    private var downAt = 0.0
    private var ripplePower: Float = 0
    private(set) var answering = false
    private var replySource: StarCut?
    var canAnswer: Bool { answering || pinned?.acrossWater != nil }
    private var meadowDragged = false
    private var touchOrigin = SIMD2<Double>.zero
    private var thread: SIMD2<Float>?
    private var carried: StarCut?
    private var projected: StarScore?
    private var keyboard: StarScore?
    private(set) var original: StarCut?
    private(set) var pinned: StarCut?
    private(set) var reflected = false
    private(set) var selection: ClosedRange<Int>?
    private(set) var hovered: StarMovement?
    // A temporary undo snapshot follows the session across panel switches.
    // It never replaces the user's named soundscape.
    var silencedField: FieldBookmark?
    private(set) var interactionEpoch: UInt = 0
    private(set) var controlsPerformance = false
    private(set) var panel: FieldPanel? {
        didSet {
            if panel == nil { controlsPerformance = false }
            if oldValue == .sound && panel != .sound {
                cancelFieldTouch()
                paintingPath = false
                fieldItems.removeAll(keepingCapacity: true)
            }
        }
    }
    var weatherVisible: Bool { panel == .sound }
    private var visibleLesson: FieldLesson?
    var lesson: FieldLesson {
        if meadow { return pinned == nil ? .water : .phrase }
        if sketching { return .sketch }
        switch scene {
        case .atlas: return .atlas
        case .rail: return .rail
        case .reef: return .reef
        case .house: return .house
        case .lake: return .lake
        }
    }

    var guideTopic: FieldGuideTopic {
        if panel == .sound || panel == .wind || panel == .time { return .sound }
        if panel == .music || panel == .choir { return .score }
        switch lesson {
        case .water: return .meadow
        case .phrase, .sketch: return .score
        case .atlas: return .atlas
        case .rail: return .rail
        case .reef: return .reef
        case .house: return .house
        case .lake: return .lake
        }
    }

    var showDiscovery: Bool { lesson == visibleLesson && panel == nil }
    var discoveryText: String {
        switch lesson {
        case .lake where work?.mix.threads.isEmpty == true:
            return String(localized: "relay_invite", defaultValue: "试着把下方的「旋律」拖到「对唱」")
        case .phrase: return String(localized: "pass_choose", defaultValue: "划选乐句，带到星轨、行旅或潮汐中")
        case .sketch: return String(localized: "loom_invite", defaultValue: "划过星空，画一段旋律")
        case .atlas, .rail:
            if solved { return scene.tip }
            return lesson == .atlas
                ? String(localized: "stage_start", defaultValue: "从金环出发，每条银线只走一次")
                : String(localized: "stage_rotate", defaultValue: "转动浅轨，途经所有绿站。点绿站换节拍")
        default: return guideTopic.cue
        }
    }

    /// Owned by the view's cancellable task. Incomplete readings, including
    /// an interruption or a quick scene change, remain available next time.
    func revealLesson(_ next: FieldLesson?, replay: Bool) async {
        let show = next.flatMap { replay || $0.isPending(in: journal.store) ? $0 : nil }
        if show != visibleLesson { visibleLesson = show; changed() }
        guard let show else { return }
        do { try await Task.sleep(for: .seconds(6)) } catch { return }
        guard !Task.isCancelled, visibleLesson == show, lesson == show else { return }
        show.complete(in: journal.store)
        visibleLesson = nil
        changed()
    }

    var fieldStem = 1 { didSet { if oldValue != fieldStem { changed() } } }
    private(set) var paintingPath = false
    private var fieldItems = [SIMD4<Float>]()
    private var fieldDown = false
    private var fieldFinger: FieldVoice?
    private var fieldBead: (FieldVoice, Int)?
    private var fieldOrigin = SIMD2<Double>.zero
    private var fieldOffset = SIMD2<Double>.zero
    private var stroke = [SIMD2<Double>]()
    private var fieldSketch: FieldPath?
    private var priorField: (map: FieldMap, revision: UInt64)?
    var chosenVoice: FieldVoice? { FieldVoice(rawValue: fieldStem - 3) }
    var canUndoField: Bool { priorField?.revision == vm.fieldRevision }
    private(set) var unframed = false
    private(set) var transitionOrigin: SIMD2<Double>?

    private var visibleNotes: StarScore {
        if touchMode == .draw { return pen.score }
        if touchMode == .water && !lake.notes.isEmpty { return StarScore(notes: lake.notes) }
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
    private var brushed = Set<Int>()
    private(set) var exchangeTarget: Int?
    private var responses = [SuiteHit]()
    private var responseAspect = 0.0
    private var fieldAnswerAt = -Double.infinity
    private(set) var relayPreview: SuiteThread?
    private var threading = false
    private(set) var ornament: Int?
    private(set) var bell: Int?
    var amber = false
    var hideMiniatures = false
    private var curtain: Float = 0
    private var lastFrame = 0.0
    private var completed = false
    @Published private(set) var playing = false {
        didSet {
            if playing != oldValue { vm.performancePlaybackChanged(playing) }
        }
    }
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
    var inGarden: Bool { !scene.isInstrument && !meadow && !sketching && sky == .iris }
    var solved: Bool { !scene.isInstrument && !meadow && !sketching && (sky == .jade ? atlas.isSolved : sky == .apricot && rail.isSolved) }
    var canUndo: Bool {
        if conducting { return !revisions.isEmpty }
        if erased != nil { return true }
        if sketching { return !score.notes.isEmpty }
        switch sky {
        case .jade: return !atlas.isEmpty
        case .apricot: return rail.canUndo
        case .iris: return reef.canUndo
        }
    }

    var isEmpty: Bool {
        if scene.isInstrument { return false }
        if meadow { return false }
        if sketching { return score.notes.isEmpty }
        switch sky {
        case .jade: return atlas.isEmpty
        case .apricot: return rail.isEmpty
        case .iris: return reef.isEmpty
        }
    }

    private var current: StarPiece {
        if let work, room.isInstrument { return .suite(work, room) }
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
        if journal.conducting, let (suite, destination) = journal.lastSuite {
            meadow = false
            sketching = false
            room = destination
            sky = destination.movement ?? .jade
            repeating = true
            install(suite)
        }
    }

    private func reloadCut() {
        cut = (meadow || inGarden || sketching) ? nil : journal.cut(sky, page: page)
        variation = cut?.phrase
    }

    func showMeadow() {
        let origin = StarLanding.point(for: sky, aspect: aspect)
        stop()
        leaveSuite()
        panel = nil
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
        panel = nil
        original = clip
        selection = nil
        reflected = false
        arrange()
    }

    private func arrange() {
        guard let original else { return }
        let passage = selection.map { original.excerpt($0) } ?? original
        let clip = reflected ? passage.reflection : passage
        replySource = nil
        answering = false
        pinned = clip
        projected = clip.kiteScore
        register = 0
        changed()
    }

    func answerAcrossWater() {
        guard let current = pinned else { return }
        let next = answering ? replySource : current.acrossWater
        guard let next else { return }
        stopListening()
        replySource = answering ? nil : current
        answering.toggle()
        pinned = next
        projected = next.kiteScore
        register = 0
        changed()
        hear(next)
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
        answering = false
        replySource = nil
        selection = nil
        reflected = false
        pinned = nil
        projected = nil
        register = 0
        panel = nil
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
        panel = nil
        reflected.toggle()
        arrange()
        if let pinned { hear(pinned) }
    }

    func toggleFrame() {
        guard meadow else { return }
        panel = nil
        unframed.toggle()
        changed()
    }

    func toggleWeather() { togglePanel(.sound) }

    func togglePanel(_ next: FieldPanel) { setPanel(next.toggled(from: panel)) }

    func setPanel(_ next: FieldPanel?) {
        guard next != panel, !drawing, !performing else { return }
        if panel == .choir { projectKeys(nil); stopListening() }
        if panel == nil {
            controlsPerformance = playing || (!vm.isAnyAudioPlaying && (conducting || !meadow || pinned != nil))
        }
        // Browsing or timing must never steal the playhead. The explicit
        // selection of a work or a draft handles its own transport change.
        unframed = false
        panel = next
        changed()
    }

    func togglePanelPlayback() {
        guard panel != nil else { return }
        if controlsPerformance {
            if meadow, let pinned { hear(pinned) }
            else { togglePlay() }
        } else { vm.togglePrimaryPlayback() }
    }

    /// Only an intentional transport change hands control back to the library.
    func selectLibraryPlayback() {
        if playing { stop() }
        controlsPerformance = false
        changed()
    }

    func visit(_ world: StarMovement, carrying: StarCut? = nil) {
        let point = StarLanding.point(for: world, aspect: aspect)
        let theme = carrying ?? pinned
        if let theme, pinned != theme { hold(theme) }
        conduct(.part(world), play: false)
        if let theme, var next = work {
            let before = next
            if world == .iris {
                next.reef.transplant(theme.score.notes)
                next.reef = next.reef.printCopy
            }
            // The direction of the landing chooses the first answering part.
            // A deliberate hand-off may start a thread but never replace a
            // previous choice. A simple tap still opens the unaltered score.
            if carrying != nil, next.mix.threads.isEmpty {
                let target = SuiteScene.part(world)
                next.mix.cross(target == .atlas ? .house : .atlas, to: target)
            }
            if before != next {
                remember(before)
                install(next)
                saveSuite()
            }
        }
        playTogether()
        transitionOrigin = point
    }

    private func touchMeadow(_ p: SIMD2<Double>, aspect: Double, now: Double, first: Bool) {
        if first {
            updateWind(at: now)
            let visible = projected ?? wind.score
            touchMode = MeadowTouch.shoreline(p, aspect: aspect, score: visible, immersed: unframed)
            meadowDragged = false
            touchOrigin = p
            downAt = now
            skyAtTouch = atmosphere.sun
            hovered = nil
            if touchMode == .play {
                strand = ChamberWind(score: visible)
                carried = pinned ?? wind.clipping
            }
        }
        let moved = hypot((p.x - touchOrigin.x) * max(1, aspect),
                          (p.y - touchOrigin.y) * max(1, 1 / aspect))
        if moved > 0.028 { meadowDragged = true }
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
        case .water:
            if first {
                ripple = SIMD2<Float>(p)
                rippleAt = now
                ripplePower = 0.39
            }
            guard !lake.notes.isEmpty || moved > 0.028 else { return }
            if lake.notes.isEmpty, let note = lake.trace(touchOrigin, now: max(downAt, now - 0.42), tuning: tuning) {
                audition(note)
                thread = note.point
            }
            if let note = lake.trace(p, now: now, tuning: tuning) {
                audition(note)
                thread = note.point
            }
            tip = SIMD2<Float>(p)
        case .mill, .mie, .mou:
            return
        case .blank:
            return
        }
        let target = unframed || (touchMode == .water && p.y <= 0.69) ? nil : StarLanding.hit(p, aspect: aspect)
        if hovered != target {
            hovered = target
            if target != nil, vm.hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
            changed()
        }
        if surface?.isPaused == true { surface?.setNeedsDisplay() }
    }

    private func finishMeadow(accept: Bool) {
        let mode = touchMode
        let skimmed = !lake.notes.isEmpty
        let landing = hovered
        let take: StarCut?
        switch mode {
        case .draw: take = pen.finish()
        case .water: take = lake.finish()
        default: take = strand.release()
        }
        let gift = carried
        let light = sunlight
        sunlight = nil
        touchMode = .blank
        carried = nil
        thread = nil
        hovered = nil
        guard accept else { changed(); return }
        switch mode {
        case .mill, .mie, .mou: break
        case .water where !skimmed:
            toggleFrame()
        case .lake:
            if let light { vm.scrubTidestoneRuler(to: light) }
            else if !meadowDragged {
                if weatherVisible { toggleWeather() } else { toggleFrame() }
            }
        case .visit(let scene):
            if landing == scene { visit(scene) }
        case .play, .draw, .water:
            // Keep the whole selection intact on a drag across other notes.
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
                if landing == nil, !blocked, let projected {
                    if mode == .water, let response = take.acrossWater {
                        answerLake(take, response)
                    } else { echo(projected) }
                }
            }
            if let landing, let clip = take ?? gift { visit(landing, carrying: clip) }
        case .blank:
            guard !meadowDragged else { break }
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
        guard !conducting, cut != nil else { return }
        stop()
        journal.setCut(nil, in: sky, page: page)
        reloadCut()
        save()
    }

    var imprint: StarImprint {
        let sky = atmosphere
        return StarImprint(piece: conducting ? concertPiece : current, cut: conducting ? nil : cut, sun: sky.sun, intensity: sky.intensity, pitch: sky.pitch, habitat: vm.fieldPrint)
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
        let gain = audible ? min(1, 0.42 + 0.58 * vm.noiseLevel) : 0
        return StarAtmosphere(style: amber ? .oledAmber : night ? .nightBasalt : .dayPaper, sun: sunlight ?? day,
                              weather: vm.currentTidestoneWashDescriptor, intensity: gain)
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
        if var work {
            if drawing && !room.isInstrument {
                work.atlas = atlas
                work.rail = rail
                work.reef = reef
            }
            let shot = recital?.camera(section: work.sectionIndex, phase: (head ?? 0) / work.duration) ?? room
            let part = shot == .lake ? nil : shot.rawValue
            let localHit = part.flatMap { accents[$0] }
            let position = part.map { struckAt[$0] } ?? lastStrike
            var plate = StarPlate(piece: .suite(work, shot), time: time, playhead: head,
                                  touch: localHit ?? (part == nil ? lastHit : nil), age: now - position, tip: tip,
                                  energy: vm.currentAudioEnergySnapshot(), still: still, atmosphere: sky)
            plate.motif = staff
            plate.focus = focus
            plate.pausedPhase = resumePhase
            plate.movingGeometry = drawing
            if !still {
                if let recital, let head {
                    plate.flight = recital.flight(section: work.sectionIndex, time: head)
                    plate.inConcert = true
                }
                for i in 0..<4 { plate.pulses[i] = Float(exp(-5.8 * max(0, now - struckAt[i]))) }
                if let head, !responses.isEmpty, !weatherVisible {
                    // Reproject only the ink on rotation. Leave the sounding timeline alone.
                    let ratio = aspect
                    if !drawing, abs(responseAspect - ratio) > 0.0001 {
                        responses = work.arrangement(aspect: ratio).filter { $0.call != nil }
                        responseAspect = ratio
                    }
                    plate.relays = Self.relays(responses, room: shot, mix: work.mix, time: head, aspect: ratio)
                }
            }
            scenery(&plate, still: still)
            return plate
        }
        let clearSky = meadow && (weatherVisible || unframed || vm.isTidestoneFullScreenPresented)
        let base: StarPiece = clearSky ? .meadow(StarScore()) : (preview ? composition : current)
        var plate = StarPlate(piece: base, time: time, playhead: head,
                         touch: lastHit, age: now - lastStrike, tip: tip,
                         energy: vm.currentAudioEnergySnapshot(), still: still, atmosphere: sky,
                         destination: hovered, thread: thread, curtain: curtain, motif: variation?.score.staff ?? 0)
        plate.movingGeometry = !meadow && drawing
        if meadow, !still, !weatherVisible, now - rippleAt < 2 {
            plate.ripple = SIMD4(ripple.x, ripple.y, Float(max(0, now - rippleAt)), ripplePower)
        }
        scenery(&plate, still: still)
        return plate
    }

    private func scenery(_ plate: inout StarPlate, still: Bool) {
        let listening = meadow && (unframed || vm.isTidestoneFullScreenPresented) && vm.isResonancePlaying && vm.fieldMix.audible
        guard weatherVisible || listening else { return }
        var snapshot = vm.synth.fieldSnapshot
        if !vm.isResonancePlaying { snapshot.light = .zero }
        var map = vm.fieldMap
        if let fieldFinger, let fieldSketch { map[fieldFinger] = fieldSketch }
        let drag = fieldFinger.flatMap { voice in stroke.last.map { (voice: voice, point: $0) } }
        plate.paintField(vm.fieldMix, map: map, canvas: FieldCanvas(aspect: aspect),
                         snapshot: !still && snapshot.revision == vm.fieldRevision ? snapshot : nil,
                         selected: weatherVisible ? chosenVoice : nil, editing: weatherVisible, drag: drag)
        if weatherVisible { fieldItems = plate.relics }
    }

    func togglePathBrush() {
        cancelFieldTouch()
        paintingPath.toggle()
        changed()
    }

    func changeField(_ map: FieldMap) {
        cancelFieldTouch()
        let previous = vm.fieldMap
        vm.putField(map)
        priorField = (previous, vm.fieldRevision)
        paintingPath = false
        changed()
    }

    func undoField() {
        guard let priorField, canUndoField else { return }
        cancelFieldTouch()
        vm.putField(priorField.map)
        self.priorField = nil
        paintingPath = false
        changed()
    }

    func toggleBead(_ voice: FieldVoice, index: Int) {
        var map = vm.fieldMap
        guard map[voice].travels else { return }
        map[voice].toggleBead(index)
        fieldStem = voice.rawValue + 3
        changeField(map)
        if vm.hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
    }

    func settleField(_ voice: FieldVoice) {
        var map = vm.fieldMap
        let snapshot = vm.synth.fieldSnapshot
        let i = voice.rawValue
        let position = snapshot.revision == vm.fieldRevision && vm.isResonancePlaying && vm.fieldMix[voice] > 0
            ? SIMD2(snapshot.x[i], snapshot.y[i]) : map[voice].position(0)
        map[voice] = FieldPath(at: position)
        changeField(map)
    }

    // The touch follows the exact centre painted by Metal, including a moving
    // or paused voice. Only the first contact and lift invalidate SwiftUI.
    func traceField(_ point: CGPoint, in size: CGSize) {
        guard weatherVisible, size.width > 0, size.height > 0 else { return }
        let canvas = FieldCanvas(aspect: size.width / size.height)
        let p = SIMD2<Double>(point.x / size.width, point.y / size.height)
        if !fieldDown {
            fieldDown = true
            fieldOrigin = p
            let hit = canvas.hit(p, items: fieldItems, mix: vm.fieldMix)
            if !paintingPath && hit.map({ vm.fieldMix[$0] == 0 }) != false,
               let bead = canvas.bead(at: p, mix: vm.fieldMix, map: vm.fieldMap, selected: chosenVoice) {
                fieldBead = bead
                return
            }
            let target = hit ?? (paintingPath ? (chosenVoice ?? vm.fieldMix.active.first ?? .birds) : nil)
            guard let target else { return }
            fieldFinger = target
            fieldStem = target.rawValue + 3
            fieldOffset = .zero
            if hit != nil, let idx = stride(from: 0, to: fieldItems.count, by: 2).first(where: {
                Int(fieldItems[$0].w) == vm.fieldMix.sound(target).rawValue
            }) {
                let item = fieldItems[idx]
                fieldOffset = SIMD2(Double(item.x), Double(item.y)) - p
            }
            vm.callField(target)
        }
        guard let fieldFinger else { return }
        let moved = hypot((p.x - fieldOrigin.x) * size.width, (p.y - fieldOrigin.y) * size.height)
        guard moved > 5 || !stroke.isEmpty else { return }
        if stroke.isEmpty { stroke.append(canvas.locate(fieldOrigin + fieldOffset)) }
        let q = canvas.locate(p + fieldOffset)
        let delta = q - stroke[stroke.count - 1]
        guard hypot(delta.x, delta.y) > 0.004 else { return }
        if paintingPath {
            if stroke.count >= 256 { stroke = stride(from: 0, to: stroke.count, by: 2).map { stroke[$0] } }
            stroke.append(q)
            fieldSketch = FieldPath(drawing: stroke)
        } else {
            stroke[0] = q
            fieldSketch = FieldPath(at: q)
        }
        vm.synth.dragField(fieldFinger, to: q)
        if surface?.isPaused == true { surface?.setNeedsDisplay() }
    }

    /// A tap on the empty sky returns to the music. A cancelled touch never
    /// replaces a saved path, even when the app is interrupted mid-stroke.
    func endFieldTouch() -> Bool {
        let dismiss = fieldDown && fieldFinger == nil && !paintingPath
        if let (voice, index) = fieldBead {
            toggleBead(voice, index: index)
            return false
        }
        if let voice = fieldFinger, let fieldSketch {
            var map = vm.fieldMap
            map[voice] = fieldSketch
            changeField(map)
        } else {
            cancelFieldTouch()
        }
        return dismiss
    }

    func cancelFieldTouch() {
        if let fieldFinger, !stroke.isEmpty { vm.synth.dragField(fieldFinger, to: nil) }
        fieldDown = false
        fieldFinger = nil
        fieldBead = nil
        fieldSketch = nil
        stroke.removeAll(keepingCapacity: true)
        if surface?.isPaused == true { surface?.setNeedsDisplay() }
    }

    func animating(at now: Double) -> Bool {
        // A suite in motion, the departing echo and the last crest of a
        // finger stroke all need smooth motion after the finger lifts.
        playing || fieldFinger != nil || drawing || now - lastStrike < 0.52 ||
            (meadow && now - rippleAt < 1.1) || (curtain > 0 && curtain < 1)
    }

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
    private func ring(_ note: StarNote, direct: Bool, tone: StarTone? = nil) -> Bool {
        lastHit = note
        lastStrike = CACurrentMediaTime()
        if meadow {
            ripple = SIMD2(Float(note.x), Float(note.y >= 0.53 ? min(0.68, note.y) : 0.64 - 0.085 * note.y))
            rippleAt = lastStrike
            ripplePower = Float(note.strength)
        }
        if conducting && room != .lake && (tone == nil || (direct && room == .house && tone == .porcelain)) {
            accents[room.rawValue] = note
            struckAt[room.rawValue] = lastStrike
        }
        if surface?.isPaused == true { surface?.setNeedsDisplay() }
        let success = instrument.strike(midi: note.midi, pan: note.pan, strength: note.strength,
                                        tone: tone ?? (listeningToCut ? .porcelain : current.tone), isDirectTouch: direct)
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
        guard !performing, panel == nil, size.width.isFinite, size.height.isFinite,
              size.width > 0, size.height > 0, location.x.isFinite, location.y.isFinite,
              !(sketching && score.isFull) else { return }
        if drawing, gestureSize != size { finishStroke(answer: false); return }
        let now = CACurrentMediaTime()
        let x = min(1, max(0, location.x / size.width))
        let y = min(1, max(0, location.y / size.height))
        let ratio = size.width / size.height
        let first = !drawing
        if first {
            beforeGesture = work
            gestureSize = size
            soloGesture = !conducting && !meadow ? (current, erased) : nil
            brushed.removeAll(keepingCapacity: true)
            exchangeTarget = nil
            if !conducting && playing && (!inGarden || preview) { stop() }
            if !playing { timeline?.cancel() }
            drawing = true
            ornament = nil
            bell = nil
            rejected = false
        }
        if scene.isInstrument {
            touchInstrument(SIMD2(x,y), aspect: ratio, first: first)
            return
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
            // On a completed chart the finger becomes a plectrum. One
            // continuous sweep is one undo step, even across repeated stars.
            if conducting, beforeGesture?.atlas.isSolved == true, atlas.isSolved, let node {
                guard brushed.insert(node).inserted, atlas.turn(node) else { return }
                ornament = atlas.ornament(node)
                previewStar(node, aspect: ratio)
                changed()
                return
            }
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
            let connected = rail.isSolved
            if conducting && connected && beforeGesture?.rail.isSolved == true {
                guard let tile = rail.soundingTile(x: x, y: y, aspect: ratio),
                      brushed.insert(tile).inserted else { return }
            } else if !first { return }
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
            if !conducting, note != nil, let started { start(from: started, direct: false, resume: true) }
            if let note, first || now - lastWritten > 0.11 {
                lastWritten = now
                audition(note)
            }
            if first || beats != reef.beats || removing != reef.removing || duet != reef.duetPreview { changed() }
            else if surface?.isPaused == true { surface?.setNeedsDisplay() }
        }
    }

    private func previewStar(_ node: Int, aspect: Double) {
        if !conducting { timeline?.cancel() }
        let notes = atlas.preview(node, aspect: aspect, phrase: variation)
        guard let lead = notes.first else { return }
        audition(lead)
        guard !blocked, notes.count > 1, !conducting else { return }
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
        gestureSize = nil
        let snapshot = soloGesture
        soloGesture = nil
        if !answer, let snapshot {
            switch snapshot.piece {
            case let .atlas(map): atlas = map
            case let .rail(train): rail = train
            case let .reef(garden): reef = garden
            case let .sketch(hand, _): score = hand
            default: break
            }
            tuningStar = nil
            erased = snapshot.erased
            lastWritten = -10
            completed = false
            ornament = nil
            bell = nil
            rejected = false
            if inGarden, let started { start(from: started, direct: false, resume: true) }
            changed()
            return
        }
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
        if conducting { finishSuite(answer); return }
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

    private func answerLake(_ call: StarCut, _ response: StarCut) {
        guard let last = call.score.notes.last else { return }
        timeline = Task { [weak self] in
            let epoch = CACurrentMediaTime()
            for note in response.score.notes.dropFirst(call.score.notes.count) {
                do { try await Self.wait(until: epoch + note.time - last.time) } catch { return }
                guard self?.ring(note, direct: false, tone: .porcelain) == true else { return }
            }
        }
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
        responses = []
        fieldAnswerAt = -.infinity
        relayPreview = nil
        threading = false
        writing = false
        chordTask?.cancel()
        chordTask = nil
        expectsFirstAttack = false
        if let recital, let work {
            install(work.selecting(recital.origin))
            resumePhase = recital.resume
            self.recital = nil
        } else if let work, playing {
            resumePhase = suitePhase
            if work.sectionCount > 1 { journal.keep(work, scene: room) }
        }
        if conducting {
            vm.synth.setEnsembleInFront(false)
            struckAt = SIMD4(repeating: -10)
            accents = Array(repeating: nil, count: 4)
        }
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
        if conducting { playTogether(); return }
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
        leaveSuite()
        if meadow { returnToSong() }
        transitionOrigin = nil
        unframed = false
        panel = nil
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
        if conducting { undoSuite(); return }
        stop()
        ornament = nil
        bell = nil
        rejected = false
        if let erased {
            switch erased {
            case let .atlas(map): atlas = map
            case let .rail(train): rail = train
            case let .sketch(previous, _): score = previous
            case .reef, .meadow, .suite: break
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
        if let work, room.isInstrument {
            return (0..<4).map { work.mix.position(room, index: $0, aspect: aspect, phase: suitePhase) }
        }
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

    // MARK: - The shared four-bar performance

    private(set) var work: StarSuite?
    private(set) var room = SuiteScene.lake
    private(set) var writing = false
    private(set) var focus: Int?
    private var beforeGesture: StarSuite?
    private var soloGesture: (piece: StarPiece, erased: StarPiece?)?
    private var gestureSize: CGSize?
    private var revisions = [StarSuite]()
    private var shifted = false
    private var crossedInstrument = false
    private var writtenBeat: Int?
    private var struckAt = SIMD4<Double>(repeating: -10)
    private var accents = [StarNote?](repeating: nil, count: 4)
    private var expectsFirstAttack = false
    private var staff: Float = 0
    private var chordTask: Task<Void, Never>?
    private var resumePhase = 0.0
    private var recital: StarRecital?
    var performing: Bool { recital != nil }
    private(set) var repeatPage = false
    var conducting: Bool { work != nil }
    var scene: SuiteScene { conducting ? room : .part(sky) }
    var concertPiece: StarPiece {
        if let work { return .suite(work, room) }
        return composition
    }

    var suitePhase: Double {
        guard let work, let started else { return resumePhase }
        return max(0, (CACurrentMediaTime() - started) / work.duration).truncatingRemainder(dividingBy: 1)
    }

    private func install(_ suite: StarSuite) {
        work = suite
        atlas = suite.atlas
        rail = suite.rail
        reef = suite.reef
        variation = suite.phrase
        staff = variation?.score.staff ?? 0
        cut = suite.source
        erased = nil
        ornament = nil
        bell = nil
        rejected = false
        completed = false
    }

    private func leaveSuite() {
        guard conducting else { return }
        journal.conducting = false
        repeatPage = false
        revisions.removeAll()
        work = nil
        writing = false
        focus = nil
        resumePhase = 0
        atlas = journal.atlas(journal.page(.jade))
        rail = journal.rail(journal.page(.apricot))
        reef = journal.reef(journal.page(.iris))
    }

    func recallSuite(_ suite: StarSuite, at destination: SuiteScene, play: Bool) {
        guard suite.isValid else { return }
        stop()
        if meadow { returnToSong() }
        unframed = false
        meadow = false
        sketching = false
        panel = nil
        repeating = true
        blocked = false
        resumePhase = 0
        repeatPage = false
        revisions.removeAll()
        install(suite)
        journal.conducting = true
        go(destination)
        if play { playTogether() }
    }

    func conduct(_ destination: SuiteScene = .lake, play: Bool = true) {
        if conducting { go(destination); return }
        let explicit = pinned ?? cut ?? (sketching ? drawing(sky) : nil)
        let clip = explicit ?? currentClipping() ?? StarCut(score: sky.prelude, track: nil, sketch: sky, offset: 0)
        var suite = journal.draft(for: clip.track) ?? StarSuite(source: clip, atlas: atlas, rail: rail, reef: reef)
        if explicit != nil { suite.source = clip }
        if !meadow && !sketching {
            switch sky {
            case .jade: if !atlas.isEmpty { suite.atlas = atlas }
            case .apricot: if !rail.isEmpty { suite.rail = rail }
            case .iris: suite.reef = reef.printCopy
            }
        }
        recallSuite(suite, at: destination, play: play)
    }

    func go(_ destination: SuiteScene) {
        guard !drawing, !performing else { return }
        relayPreview = nil
        threading = false
        guard let work else { conduct(destination, play: playing); return }
        room = destination
        if let movement = room.movement { sky = movement }
        ornament = nil
        bell = nil
        rejected = false
        register = 0
        focus = nil
        writing = false
        transitionOrigin = SIMD2(0.14 + 0.18 * Double(destination.rawValue), 0.82)
        journal.keep(work, scene: room)
        changed()
    }

    /// Use one gesture for the three states. Preview is transient and never
    /// reaches the journal, including on cancellation or interruption.
    func previewThread(_ route: SuiteThread?, tracking: Bool = false) {
        threading = tracking || route != nil
        guard route != relayPreview else { return }
        relayPreview = route
        if route != nil && vm.hapticsEnabled {
            AcousticHapticsEngine.shared.playScrubTick()
        }
        changed()
    }

    func cross(_ from: SuiteScene, to: SuiteScene) {
        previewThread(nil)
        guard conducting, !drawing, !performing, from != to else { return }
        editMix { $0.cross(from, to: to) }
        let linked = work?.mix.threads.contains { $0.from == from && $0.to == to } == true
        if linked {
            go(to)
            if !playing { playTogether() }
        }
        if vm.hapticsEnabled { AcousticHapticsEngine.shared.playChordShiftBreath() }
    }

    func clearThreads() {
        guard !drawing, !performing else { return }
        editMix { $0.correspondence = nil }
    }

    /// Light travels over the same interval as the answer, landing at the
    /// note onset. No score rebuild or SwiftUI clock subscription per frame.
    private static func relays(_ answers: [SuiteHit], room: SuiteScene, mix: SuiteMix,
                               time: Double, aspect: Double) -> [SIMD4<Float>] {
        var lights = [SIMD4<Float>]()
        for hit in answers {
            guard let call = hit.call, time >= call.note.time, time < hit.note.time + 0.55,
                  room == .lake || room == call.route.to || room == call.route.from,
                  let note = hit.voiced(mix) else { continue }
            let span = max(0.001, note.time - call.note.time)
            let progress = (time - call.note.time) / span
            let age = max(0, time - note.time)
            func anchor(_ part: Int, _ event: StarNote, incoming: Bool) -> SIMD2<Double> {
                if room == .lake { return mix.position(.lake, index: part, aspect: aspect, phase: time / mix.duration) }
                if room.rawValue == part {
                    if room == .house {
                        let bar = min(3, Int(4 * event.time / mix.duration))
                        return mix.position(.house, index: bar, aspect: aspect, phase: 0)
                    }
                    // Undo the stereo narrowing used when scoring the rail.
                    if part == 1 { return SIMD2(min(1, max(0, (event.x - 0.25) / 0.48)), event.y) }
                    return SIMD2(event.x, event.y)
                }
                return SIMD2(0.16 + 0.22 * Double(part), incoming ? 0.19 : 0.20)
            }
            let a = anchor(call.part, call.note, incoming: false)
            let b = anchor(hit.part, hit.note, incoming: true)
            if lights.isEmpty { lights.reserveCapacity(32) }
            lights.append(SIMD4(Float(a.x), Float(a.y), Float(b.x), Float(b.y)))
            lights.append(SIMD4(Float(min(1, progress)), Float(age), Float(hit.part),
                               Float(note.strength) * (call.route.contrary ? -1 : 1)))
            if lights.count >= 32 { break }
        }
        return lights
    }

    private func saveSuite(rebuild: Bool = true) {
        guard let work else { return }
        journal.keep(work, scene: room)
        if rebuild && playing { schedule(work, phase: suitePhase, direct: false) }
        changed()
    }

    private func remember(_ previous: StarSuite) {
        if revisions.count >= 36 { revisions.removeFirst() }
        revisions.append(previous)
    }

    /// Changes of speed preserve the position in the phrase rather than the
    /// elapsed seconds. A live edit will not replay an already audible attack.
    func editMix(_ action: (inout SuiteMix) -> Void) {
        guard var next = work else { return }
        let phase = suitePhase
        let previous = next
        action(&next.mix)
        guard previous != next, next.mix.isValid else { return }
        remember(previous)
        work = next
        if previous.mix.shapes != next.mix.shapes {
            variation = next.phrase
            staff = variation?.score.staff ?? 0
        }
        if playing { schedule(next, phase: phase, direct: false) }
        saveSuite(rebuild: false)
    }

    func turn(to index: Int) {
        guard let work, (0..<work.sectionCount).contains(index) else { return }
        replace(work.selecting(index), undoable: false)
    }

    func loopPage() {
        repeatPage.toggle()
        changed()
    }

    func compose() {
        guard let work, work.sectionCount == 1 else { return }
        replace(work.song())
        if !playing { playTogether() }
    }

    func replace(_ next: StarSuite, undoable: Bool = true) {
        guard let work, !drawing, !performing, next.isValid, next.source.track == work.source.track else { return }
        if undoable {
            guard next != work else { return }
            remember(work)
            repeatPage = false
        }
        chordTask?.cancel()
        resumePhase = 0
        writing = false
        install(next)
        if playing { schedule(next, phase: 0, direct: true) }
        saveSuite(rebuild: false)
    }

    func perform() {
        guard let work, !drawing, !performing else { return }
        let phase = suitePhase
        let program = StarRecital(work, aspect: aspect, resume: phase)
        chordTask?.cancel()
        writing = false
        recital = program
        let first = work.selecting(0)
        install(first)
        blocked = false
        vm.synth.setEnsembleInFront(true)
        schedule(first, phase: 0, direct: true)
        changed()
    }

    func undoSuite() {
        guard let prior = revisions.popLast() else { return }
        let phase = prior.sectionIndex == work?.sectionIndex ? suitePhase : 0
        if prior.sectionCount == 1 { repeatPage = false }
        writing = false
        resumePhase = phase
        install(prior)
        if playing { schedule(prior, phase: phase, direct: false) }
        saveSuite(rebuild: false)
    }

    func changePage(_ page: Int) {
        guard var next = work, let movement = room.movement,
              (1...journal.limit(movement)).contains(page) else { return }
        remember(next)
        switch movement {
        case .jade:
            let map = journal.atlas(page)
            next.atlas = map.isEmpty ? map.demonstration : map
        case .apricot:
            let train = journal.rail(page)
            next.rail = train.isEmpty ? train.connected : train
        case .iris: next.reef = journal.reef(page).printCopy
        }
        install(next)
        saveSuite()
    }

    func changePattern() {
        guard let work else { return }
        let part = room.rawValue
        switch room {
        case .atlas, .rail, .reef:
            editMix { $0.shapes[part] = ($0.shapes[part] + 1) % 3 }
        case .house:
            editMix {
                $0.chords = Array($0.chords.dropFirst()) + [$0.chords[0]]
                $0.bloom = Array($0.bloom.dropFirst()) + [$0.bloom[0]]
            }
        case .lake:
            if !playing && !writing { playTogether() }
            writing = playing && !writing
            changed()
        }
        if !playing && room != .lake && work != self.work { playTogether() }
    }

    func playTogether() {
        guard let work else { return }
        if playing {
            resumePhase = suitePhase
            stop()
            return
        }
        // The chamber fades behind the new score. Ambience, the track clock
        // and the focus or sleep countdown all keep their place.
        vm.synth.setEnsembleInFront(true)
        blocked = false
        chordTask?.cancel()
        schedule(work, phase: resumePhase, direct: true)
    }

    private func schedule(_ suite: StarSuite, phase: Double, direct: Bool) {
        timeline?.cancel()
        responseAspect = aspect
        var events = suite.arrangement(aspect: responseAspect)
        responses = events.filter { $0.call != nil }
        var length = suite.duration
        let origin = CACurrentMediaTime() - phase * length
        started = origin
        if direct { expectsFirstAttack = true }
        if !playing { playing = true }
        timeline = Task { [weak self] in
            var cycle = origin
            repeat {
                guard !Task.isCancelled, self != nil else { return }
                self?.started = cycle
                for event in events {
                    let at = cycle + event.note.time
                    if cycle == origin && (direct ? event.note.time < phase * length : event.note.time <= phase * length) { continue }
                    do { try await Self.wait(until: at) } catch { return }
                    guard let self, let current = work else { return }
                    guard CACurrentMediaTime() - at < 0.12, let note = event.voiced(current.mix) else { continue }
                    accents[event.part] = note
                    struckAt[event.part] = CACurrentMediaTime()
                    if !ring(note, direct: expectsFirstAttack, tone: event.tone) { stop(); return }
                    // Only the conductor can invite an already sounding field.
                    // Leave its bed, solo choice, timer and transport untouched.
                    if let call = event.call, call.route.to == .lake,
                       at - fieldAnswerAt >= 0.49 * length, vm.isResonancePlaying {
                        let lanes = vm.fieldMix.active
                        if !lanes.isEmpty {
                            let lane = lanes[(event.part + note.midi) % lanes.count]
                            vm.synth.inviteField(lane, strength: min(0.54, 0.18 + note.strength))
                            fieldAnswerAt = at
                        }
                    }
                    expectsFirstAttack = false
                }
                cycle += length
                do { try await Self.wait(until: cycle) } catch { return }
                guard let current = self?.work else { return }
                let touring = self?.performing == true
                let last = current.sectionIndex == current.sectionCount - 1
                if last && (touring || self?.repeating != true) {
                    // Let the last chord decay before returning to the editor.
                    if touring {
                        do { try await Self.wait(until: cycle + 1.35) } catch { return }
                    }
                    self?.stop()
                    if !touring { self?.resumePhase = 0 }
                    return
                }
                if current.sectionCount > 1, self?.drawing == false, self?.writing == false, self?.threading == false,
                   touring || self?.repeatPage == false {
                    let next = current.selecting(last ? 0 : current.sectionIndex + 1)
                    self?.install(next)
                    self?.started = cycle
                    length = next.duration
                    let ratio = self?.aspect ?? 1
                    self?.responseAspect = ratio
                    events = next.arrangement(aspect: ratio)
                    self?.responses = events.filter { $0.call != nil }
                    self?.changed()
                }
            } while !Task.isCancelled
        }
    }

    private func touchInstrument(_ point: SIMD2<Double>, aspect: Double, first: Bool) {
        guard let work else { return }
        if first {
            meadowDragged = false
            touchOrigin = point
            focus = work.mix.hit(room, point: point, aspect: aspect, phase: suitePhase)
            shifted = false
            crossedInstrument = false
            writtenBeat = nil
            changed()
        }
        guard let index = focus, let initial = beforeGesture?.mix else { return }
        if !writing {
            let target = initial.hit(room, point: point, aspect: aspect, phase: suitePhase)
            let dx = abs(point.x - touchOrigin.x)
            let distance = room == .house ? hypot(dx * max(1,aspect), (point.y - touchOrigin.y) * max(1,1/aspect)) : dx
            let other = target == index || distance < 0.085 ? nil : target
            if other != exchangeTarget {
                exchangeTarget = other
                self.work?.mix = initial
                if other != nil, vm.hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
                changed()
            }
            if let other {
                crossedInstrument = true
                shifted = true
                var preview = initial
                if room == .house {
                    preview.chords.swapAt(index, other)
                    preview.bloom.swapAt(index, other)
                } else {
                    preview.passLight(from: index, to: other, phase: suitePhase)
                }
                self.work?.mix = preview
                if surface?.isPaused == true { surface?.setNeedsDisplay() }
                return
            }
            // Retracting a handoff must not erase a recorded volume curve.
            if crossedInstrument {
                self.work?.mix = initial
                if surface?.isPaused == true { surface?.setNeedsDisplay() }
                return
            }
        }
        let dy = (touchOrigin.y - point.y) * 3
        if !shifted && abs(dy) < 0.024 { return }
        shifted = true
        if room == .house {
            let bloom = min(1, max(0, initial.bloom[index] + dy))
            self.work?.mix.bloom[index] = bloom
        } else {
            let phase = suitePhase
            let level = min(1, max(0, (aspect >= 1.1 ? 0.65 - point.y : 0.655 - point.y) / (aspect >= 1.1 ? 0.33 : 0.335)))
            if writing && playing {
                let beat = Int(phase * 32) % 32
                self.work?.mix.draw(index, level: level, at: beat, after: writtenBeat)
                writtenBeat = beat
            } else {
                self.work?.mix.muted[index] = false
                self.work?.mix.curves[index] = []
                self.work?.mix.levels[index] = level
            }
        }
        if surface?.isPaused == true { surface?.setNeedsDisplay() }
    }

    private func soundChord(_ index: Int) {
        guard let notes = work?.previewChord(index) else { return }
        chordTask?.cancel()
        chordTask = Task { [weak self] in
            let now = CACurrentMediaTime()
            for n in notes {
                do { try await Self.wait(until: now + n.time) } catch { return }
                guard self?.ring(n, direct: n.time == 0, tone: .porcelain) == true else { return }
            }
        }
    }

    private func finishSuite(_ accept: Bool) {
        defer { focus = nil; exchangeTarget = nil; beforeGesture = nil; shifted = false; completed = false; changed() }
        guard let prior = beforeGesture else { return }
        if !accept { install(prior); return }
        if room.isInstrument {
            guard let index = focus, !shifted || work != prior else { return }
            if room == .house {
                if !shifted { work?.mix.chords[index] = (prior.mix.chords[index] + 1) % 4 }
                soundChord(exchangeTarget ?? index)
            } else if !shifted {
                work?.mix.muted[index].toggle()
                if prior.mix.levels[index] < 0.01 && prior.mix.curves[index].isEmpty {
                    work?.mix.levels[index] = 0.72
                    work?.mix.muted[index] = false
                }
            }
            if vm.hapticsEnabled { AcousticHapticsEngine.shared.playScrubTick() }
        } else {
            work?.atlas = atlas
            work?.rail = rail
            work?.reef = reef.printCopy
        }
        guard work != prior else { return }
        remember(prior)
        // Volume envelopes change which attack actually leads a response.
        saveSuite(rebuild: room != .lake || !prior.mix.threads.isEmpty)
    }

    func cancelInteraction() {
        interactionEpoch &+= 1
        finishStroke(answer: false)
        cancelFieldTouch()
        previewThread(nil)
        changed()
    }

    func placeAccessibleStar() {
        let options = targets
        guard !options.isEmpty else { return }
        let point = options[min(register, options.count - 1)]
        trace(CGPoint(x: point.x * aspect, y: point.y), in: CGSize(width: aspect, height: 1))
        finishStroke()
        if !sketching && !meadow && !scene.isInstrument { register = 0 }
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
        private var cadence = StarCadence()
        private var nextCheck = 0.0
        private var budget = StarRenderBudget()
        private var scale = StarFrameScale()
        private var nextSample = 0.0
        private var sample: MTLCommandBuffer?
        let transition = StarTransition()

        init(_ parent: StarSurface) {
            engine = parent.engine
            performance = parent.performance
        }

        func suspend() {
            transition.reset()
            cadence = StarCadence()
            scale.discardSamples()
            sample = nil
            nextCheck = 0
            nextSample = 0
        }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
            transition.reset()
            if view.isPaused { view.setNeedsDisplay() }
        }

        func draw(in view: MTKView) {
            guard active else { return }
            let now = CACurrentMediaTime()
            if now >= nextCheck {
                nextCheck = now + 1
                let process = ProcessInfo.processInfo
                let updated = StarRenderBudget(thermal: process.thermalState, conserving: process.isLowPowerModeEnabled)
                if budget != updated {
                    budget = updated
                    sample = nil
                    scale.discardSamples()
                }
            }
            if let completed = sample, completed.status == .completed || completed.status == .error {
                if completed.status == .completed {
                    scale.observe(seconds: completed.gpuEndTime - completed.gpuStartTime, ceiling: budget.ceiling)
                }
                sample = nil
            }
            let ceiling = min(budget.ceiling, scale.scale)
            let surface = view as? Surface
            if let surface, !transition.isActive || surface.ceiling > budget.ceiling {
                let paired = budget.allowsPairedSamples && engine.canReconstruct && transition.supportsPair
                surface.adjust(ceiling: ceiling, enhanced: paired)
            }
            if motion { time += cadence.step(at: now, rate: view.preferredFramesPerSecond) }
            let frame = performance.plate(time: motion ? time : 0, still: !motion)
            guard let drawable = view.currentDrawable else { return }
            if let commands = try? transition.draw(frame, with: engine, to: drawable.texture,
                                                   origin: performance.transitionOrigin, now: now,
                                                   resolve: budget.active == 60 && ceiling >= 1.15,
                                                   sourceSize: surface?.sourceSize) {
                let moving = transition.isActive || performance.animating(at: now)
                let fps = cadence.rate(at: now, moving: moving, budget: budget)
                if motion && view.preferredFramesPerSecond != fps { view.preferredFramesPerSecond = fps }
                // No wait, readback or completion callback on the live path.
                if motion && !transition.isActive && now >= nextSample && sample == nil {
                    nextSample = now + 0.12
                    sample = commands
                }
                commands.present(drawable)
                commands.commit()
            }
        }
    }

    final class Surface: MTKView {
        private(set) var ceiling: CGFloat = 1.5
        private var enhanced = false
        private(set) var sourceSize: SIMD2<Int>?

        func adjust(ceiling: CGFloat, enhanced: Bool) {
            guard self.ceiling != ceiling || self.enhanced != enhanced else { return }
            self.ceiling = ceiling
            self.enhanced = enhanced
            fit()
        }

        private func fit() {
            guard let raster = StarCanvasRaster(points: bounds.size, screen: traitCollection.displayScale,
                                                ceiling: ceiling, enhanced: enhanced) else { return }
            sourceSize = raster.usesPair ? raster.paint : nil
            let size = CGSize(width: raster.display.x, height: raster.display.y)
            if drawableSize != size { drawableSize = size }
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            fit()
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> MTKView {
        let view = Surface(frame: .zero, device: engine.device)
        view.backgroundColor = .black
        view.isOpaque = true
        view.autoResizeDrawable = false
        view.preferredFramesPerSecond = StarRenderBudget().idle
        view.colorPixelFormat = .bgra8Unorm
        view.delegate = context.coordinator
        performance.surface = view
        return view
    }

    func updateUIView(_ view: MTKView, context: Context) {
        context.coordinator.active = active
        context.coordinator.motion = !reduceMotion
        let paused = !active || reduceMotion
        let manual = active && reduceMotion
        if paused != view.isPaused {
            context.coordinator.suspend()
            view.isPaused = paused
        }
        if view.enableSetNeedsDisplay != manual { view.enableSetNeedsDisplay = manual }
        if active && paused { view.setNeedsDisplay() }
    }

    static func dismantleUIView(_ view: MTKView, coordinator: Coordinator) {
        view.isPaused = true
        coordinator.suspend()
        view.delegate = nil
    }
}
