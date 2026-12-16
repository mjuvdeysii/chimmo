import Foundation

enum StarTone: Sendable { case porcelain, chime, wood, glass }

/// The live instrument and exported score share the same voice model.
struct StarResonator: Sendable {
    private struct Voice {
        let timbre: StarTone
        let angularFrequency: Double
        let decay: Double
        let brightness: Double
        let stereo: SIMD2<Double>
        var age = 0.0
        var release = 1.0
        var damping = false

        init(midi: Int, pan: Double, strength: Double, tone: StarTone = .porcelain) {
            timbre = tone
            let key = Double(min(96, max(36, midi)))
            let velocity = strength.isFinite ? min(1, max(0, strength)) : 0
            let position = pan.isFinite ? min(1, max(-1, pan)) * 0.68 : 0
            let register = (key - 36) / 60
            angularFrequency = 2 * Double.pi * 440 * exp2((key - 69) / 12)
            switch tone {
            case .porcelain: decay = 3.9 + 1.6 * register
            case .chime: decay = 3.15 + 1.2 * register
            case .wood: decay = 7.3 + 3.2 * register
            case .glass: decay = 2.8 + 0.56 * register
            }
            brightness = (0.42 + 0.66 * velocity) * (1.16 - 0.42 * register)
            // Taper the quietest attacks to silence without lifting a fading part.
            let level = (0.055 + 0.27 * velocity) * min(1, velocity / 0.16) * (1.15 - 0.25 * register)
            stereo = SIMD2(sqrt((1 - position) * 0.5), sqrt((1 + position) * 0.5)) * level
        }

        @inline(__always)
        mutating func sample(dt: Double) -> SIMD2<Double> {
            let phase = age * angularFrequency
            let t = min(1, age * (timbre == .glass ? 12 : 240))
            let attack = t * t * (3 - 2 * t)
            let body = exp(-decay * age)
            let edge = body * body
            let tone: Double
            switch timbre {
            case .porcelain:
                let strings = 0.54 * sin(phase) + 0.18 * sin(phase * 1.0019)
                let bridge = 0.11 * sin(phase * 0.5) + 0.17 * sin(phase * 2.002)
                let rim = 0.11 * sin(phase * 2.754) + 0.065 * sin(phase * 4.032) * edge
                tone = strings + body * bridge + brightness * edge * rim
            case .chime:
                let core = 0.52 * sin(phase) + 0.20 * sin(phase * 0.9982)
                let brass = 0.21 * sin(phase * 2.013) + 0.11 * sin(phase * 3.987) * edge
                tone = core + brightness * body * brass + 0.09 * sin(phase * 0.5)
            case .wood:
                // A short elastic mallet and a resonant bar tuned close to the fourth partial.
                let tap = sin(phase * 4.018) + 0.26 * sin(phase * 6.21)
                let bar = sin(phase + 0.18 * edge * sin(phase * 2.011))
                tone = 0.92 * bar + 0.28 * brightness * edge * tap + 0.17 * sin(phase * 0.5)
            case .glass:
                let drift = phase + 0.11 * sin(age * 24.0)
                let bowl = 0.48 * sin(drift) + 0.27 * sin(phase * 1.0031)
                tone = bowl + 0.11 * sin(drift * 2.0) * body + 0.22 * sin(phase * 0.5)
            }
            age += dt
            if damping || age > 2.065 { release = max(0, release - 32 * dt) }
            return stereo * (tone * body * attack * release)
        }
    }

    // Keep touch voices separate from the 44 music voices, even at maximum polyphony.
    private var voices: [Voice]

    init() { self.init(capacity: 16) }

    fileprivate init(capacity: Int) {
        voices = Array(repeating: Voice(midi: 69, pan: 0, strength: 0), count: max(1, capacity))
    }

    private var count = 0
    var isActive: Bool { count > 0 }

    mutating func strike(midi: Int, pan: Double, strength: Double, tone: StarTone = .porcelain) {
        let note = Voice(midi: midi, pan: pan, strength: strength, tone: tone)
        if count < voices.count {
            voices[count] = note
            count += 1
        } else {
            var oldest = 0
            for i in 1..<count where voices[i].age > voices[oldest].age { oldest = i }
            voices[oldest] = note
        }
    }

    mutating func damp() {
        for i in 0..<count { voices[i].damping = true }
    }

    mutating func clear() { count = 0 }

    @inline(__always)
    mutating func sample(dt: Double) -> SIMD2<Double> {
        var pair = SIMD2<Double>.zero
        var i = 0
        while i < count {
            pair += voices[i].sample(dt: dt)
            if voices[i].age >= 2.1 || voices[i].release <= 0 {
                count -= 1
                if i < count { voices[i] = voices[count] }
            } else {
                i += 1
            }
        }
        return pair
    }
}

/// Small, deterministic chamber for the offline master. Four different return times
/// diffuse the strike, avoiding a second audible pluck when the melody is sparse.
private struct StarRoom {
    private var delay = [SIMD4<Double>](repeating: .zero, count: 4096)
    private var index = 0
    private var air = SIMD4<Double>.zero

    mutating func mix(_ dry: SIMD2<Double>) -> SIMD2<Double> {
        let reflections = SIMD4(
            delay[(index - 859) & 4095].x, delay[(index - 1153) & 4095].y,
            delay[(index - 1489) & 4095].z, delay[(index - 2081) & 4095].w
        )
        air += (reflections - air) * 0.44
        let a = air.x + air.y, b = air.x - air.y
        let c = air.z + air.w, d = air.z - air.w
        // Orthogonal scattering with 72% feedback per return.
        let feedback = SIMD4(a + c, b + d, a - c, b - d) * 0.36
        delay[index] = SIMD4(dry.x, dry.y, dry.y, dry.x) + feedback
        index = (index + 1) & 4095
        return dry * 0.84 + SIMD2(air.x + air.z, air.y + air.w) * 0.091
    }
}

@MainActor
final class StarInstrument {
    #if os(iOS)
    private weak var vm: ResonanceViewModel?
    private var ticket: UInt64?
    private var releaseTask: Task<Void, Never>?

    init(vm: ResonanceViewModel) {
        self.vm = vm
    }

    @discardableResult
    func strike(midi: Int, pan: Double, strength: Double, tone: StarTone, isDirectTouch: Bool) -> Bool {
        guard let vm, !vm.isHumSheetPresented, !vm.capturePipeline.isRecording,
              !vm.capturePipeline.isStartingCapture,
              let next = vm.synth.playStar(midi: midi, pan: pan, strength: strength,
                                           continuing: ticket, direct: isDirectTouch, tone: tone) else {
            finish()
            return false
        }
        ticket = next
        releaseTask?.cancel()
        releaseTask = Task { [weak vm] in
            do { try await Task.sleep(for: .milliseconds(tone == .glass || tone == .porcelain ? 4300 : 2650)) } catch { return }
            guard let vm else { return }
            vm.synth.endStars(ticket: next, allowStop: !vm.isAnyAudioPlaying)
        }
        return true
    }

    func finish() {
        releaseTask?.cancel()
        releaseTask = nil
        if let vm, let ticket {
            vm.synth.endStars(ticket: ticket, allowStop: !vm.isAnyAudioPlaying)
        }
        ticket = nil
    }
    #endif

    /// Offline 48 kHz stereo, interleaved L/R. No audio session, speaker, or live synth state.
    nonisolated static func samples(
        events: [(time: Double, midi: Int, pan: Double, strength: Double)],
        duration: Double, tone: StarTone = .porcelain
    ) -> [Float] {
        guard duration.isFinite, duration > 0, duration <= 120 else { return [] }
        let rate = 48_000.0
        let frames = Int((duration * rate).rounded())
        let notes = events.filter { $0.time >= 0 && $0.time < duration }.sorted { $0.time < $1.time }
        var output = [Float](repeating: 0, count: frames * 2)
        guard !notes.isEmpty else { return output }
        var resonator = StarResonator()
        var index = 0
        var room = StarRoom()
        for i in 0..<frames {
            if i.isMultiple(of: 2048), Task.isCancelled { return [] }
            while index < notes.count, Int((notes[index].time * rate).rounded()) <= i {
                let note = notes[index]
                resonator.strike(midi: note.midi, pan: note.pan, strength: note.strength, tone: tone)
                index += 1
            }
            let pair = room.mix(resonator.sample(dt: 1 / rate))
            let fade = min(1, Double(frames - 1 - i) / (0.040 * rate))
            output[i * 2] = Float(tanh(pair.x) * fade)
            output[i * 2 + 1] = Float(tanh(pair.y) * fade)
        }
        return output
    }
}

extension StarInstrument {
    enum WaveFailure: Error { case invalid, silent }

    /// Two turns of the score in one 24-bit stereo PCM file. Synthesize a single
    /// turn including its release, then overlap the decaying room with the reprise.
    /// Both the voices and the room are linear after each attack has been voiced.
    nonisolated static func wave(
        _ work: StarSuite,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws -> URL {
        try Task.checkCancellation()
        guard work.isValid else { throw WaveFailure.invalid }
        let rate = 48_000
        let turn = Int((work.duration * Double(rate)).rounded())
        let events = work.arrangement(aspect: 390.0 / 844).compactMap { hit -> (Int, StarNote, StarTone)? in
            guard let note = hit.voiced(work.mix), note.strength > 0 else { return nil }
            return (Int((note.time * Double(rate)).rounded()), note, hit.tone)
        }
        guard !events.isEmpty else { throw WaveFailure.silent }
        let tail = 112_800 // 2.35 seconds at 48 kHz, including the room after the last voice.
        let length = turn + tail
        var samples = [SIMD2<Float>](repeating: .zero, count: length)
        var chamber = StarRoom()
        // Dense scores can exceed the touch instrument's 16 slots. Let every
        // note decay fully when there is no real-time render deadline.
        var voices = StarResonator(capacity: events.count)
        var index = 0
        var peak: Float = 0
        for frame in 0..<length {
            if frame.isMultiple(of: 2_048) {
                try Task.checkCancellation()
                if frame.isMultiple(of: 16_384) { progress(0.88 * Double(frame) / Double(length)) }
            }
            while index < events.count, events[index].0 <= frame {
                let (_, note, tone) = events[index]
                voices.strike(midi: note.midi, pan: note.pan, strength: note.strength, tone: tone)
                index += 1
            }
            let pair = chamber.mix(voices.sample(dt: 1.0 / Double(rate)))
            let fade = min(1, Double(length - 1 - frame) / 24_000)
            let sample = SIMD2<Float>(pair * (fade * fade * (3 - 2 * fade)))
            samples[frame] = sample
            let joined = frame >= turn ? sample + samples[frame - turn] : sample
            peak = max(peak, abs(joined.x), abs(joined.y), abs(sample.x), abs(sample.y))
        }
        guard peak > 0, peak.isFinite else { throw WaveFailure.silent }
        // A single gain preserves stereo placement and intentional quiet parts.
        let gain = min(1.8, 0.87 / peak) * 8_388_607
        let frames = turn + length
        let byteCount = frames * 6
        var file = Data(capacity: 44 + byteCount)
        func append<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { file.append(contentsOf: $0) }
        }
        file.append(contentsOf: "RIFF".utf8)
        append(UInt32(36 + byteCount))
        file.append(contentsOf: "WAVEfmt ".utf8)
        append(UInt32(16))
        append(UInt16(1)) // PCM
        append(UInt16(2))
        append(UInt32(rate))
        append(UInt32(rate * 6))
        append(UInt16(6))
        append(UInt16(24))
        file.append(contentsOf: "data".utf8)
        append(UInt32(byteCount))
        file.count = 44 + byteCount
        try file.withUnsafeMutableBytes { (raw: UnsafeMutableRawBufferPointer) in
            let bytes = raw.bindMemory(to: UInt8.self)
            for frame in 0..<frames {
                if frame.isMultiple(of: 16_384) {
                    try Task.checkCancellation()
                    progress(0.88 + 0.11 * Double(frame) / Double(frames))
                }
                var pair = frame < length ? samples[frame] : .zero
                if frame >= turn { pair += samples[frame - turn] }
                for channel in 0..<2 {
                    let word = Int32((pair[channel] * gain).rounded())
                    let offset = 44 + frame * 6 + channel * 3
                    bytes[offset] = UInt8(truncatingIfNeeded: word)
                    bytes[offset + 1] = UInt8(truncatingIfNeeded: word >> 8)
                    bytes[offset + 2] = UInt8(truncatingIfNeeded: word >> 16)
                }
            }
        }
        try Task.checkCancellation()
        let directory = URL.temporaryDirectory.appending(path: "app.chimmo.wave." + UUID().uuidString, directoryHint: .isDirectory)
        let url = directory.appending(path: "Mie-Mou.wav")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        do {
            try file.write(to: url, options: .atomic)
            try Task.checkCancellation()
            progress(1)
            try Task.checkCancellation()
            return url
        } catch {
            removeWave(url)
            throw error
        }
    }

    nonisolated static func removeWave(_ url: URL) {
        let directory = url.deletingLastPathComponent()
        let name = directory.lastPathComponent
        let prefix = "app.chimmo.wave."
        guard url.isFileURL, url.lastPathComponent == "Mie-Mou.wav",
              name.hasPrefix(prefix), UUID(uuidString: String(name.dropFirst(prefix.count))) != nil,
              directory.deletingLastPathComponent().standardizedFileURL == URL.temporaryDirectory.standardizedFileURL else { return }
        try? FileManager.default.removeItem(at: directory)
    }
}
