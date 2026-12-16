import Foundation

enum StarTone: Sendable { case porcelain, chime, wood, glass }

/// One strike drives eight modes of a string, bar or bowl. The direct sound
/// and its quadrature share a phase clock, so summing to mono keeps the pitch.
struct StarResonator: Sendable {
    private struct Exciter: Sendable {
        var bits: UInt64

        @inline(__always)
        mutating func next() -> Double {
            bits ^= bits << 13
            bits ^= bits >> 7
            bits ^= bits << 17
            return Double(bits >> 11) * 0x1p-52 - 1
        }
    }

    private struct Voice: Sendable {
        // Fundamental, sympathetic string, lower body, octave, rim, bridge,
        // upper bending mode, and the short resonance of the wooden support.
        let frequencies: SIMD8<Double>
        let losses: SIMD8<Double>
        let stereo: SIMD2<Double>
        let contact: Double
        let width: Double
        let tension: Double
        let rise: Double
        // A strike propagates from the contact point into the rest of the
        // instrument. Each column controls a different group of existing modes:
        // coupled string, underside, octave and the upper wall respectively.
        let transferRate: Double
        let initial: SIMD4<Double>
        let bloom: SIMD4<Double>
        let radiation: SIMD2<Double>
        var position = SIMD8<Double>.zero
        var velocity: SIMD8<Double>
        var cosine = SIMD8<Double>.zero
        var sine = SIMD8<Double>.zero
        var grain: Exciter
        var fibre = 0.0, felt = 0.0
        var age = 0.0, period = 0.0
        var release = 1.0
        var damping = false
        var last = SIMD2<Double>.zero

        init(midi: Int, pan: Double, strength: Double, tone: StarTone, seed: UInt64) {
            let key = Double(min(96, max(36, midi)))
            let force = strength.isFinite ? min(1, max(0, strength)) : 0
            let bearing = pan.isFinite ? min(1, max(-1, pan)) * 0.68 : 0
            let register = (key - 36) / 60
            let hz = 440 * exp2((key - 69) / 12)
            var hand = Exciter(bits: seed)
            let angle = hand.next()
            let place = hand.next()
            let pressure = hand.next()
            // A changed contact point excites a different set of overtones,
            // keeping the principal string at concert pitch.
            let brilliance = (0.34 + 0.72 * force) * (1.22 - 0.48 * register)
            let edge = brilliance * (0.92 + 0.15 * place)
            tension = tone == .glass ? 0 : min(0.21, hz * 0.00039) * force * (1 + place * 0.17)
            let touch = (1.18 - 0.36 * force) * (1 + 0.105 * pressure)
            let split = 1 + 0.19 * angle
            let body = 164 + 102 * register + 14 * place
            let low = min(1, hz / 141) * (0.92 + 0.13 * angle)
            let sustain: Double
            let modes: SIMD8<Double>
            let colour: SIMD8<Double>
            let fall: SIMD8<Double>
            switch tone {
            case .porcelain:
                // Felt, two coupled strings and a glazed rim above the bridge.
                sustain = 3.64 + 1.81 * register
                modes = SIMD8(1, 1 + 0.0021 * split, 0.5, 2.0018, 2.754, 3.007, 4.029, body / hz)
                colour = SIMD8(0.503, 0.193 + 0.022 * angle, 0.164 * low, 0.264 * brilliance,
                               0.132 * edge, 0.145 * edge, 0.089 * brilliance * edge, 0.135)
                fall = SIMD8(1, 1.19, 1.27, 1.57, 3.43, 2.56, 4.19, 10.7)
                contact = 0.107 * brilliance
                rise = 1 / (0.0046 * touch)
                // First the felt lights the struck string. The soundboard
                // and the neighbouring string open up behind it.
                transferRate = 1 / (0.094 * touch)
                initial = SIMD4(-0.64, -0.52, 0.07, 0.04)
                bloom = SIMD4(0.17, 0.49, 0.12, -0.12)
                radiation = SIMD2(-0.27, 0.26)
            case .chime:
                // Two bending axes separate slowly. The upper wall modes
                // radiate only briefly, leaving the warmer octave to ring.
                sustain = 3.05 + 1.54 * register
                modes = SIMD8(1, 1 - 0.0028 * split, 0.5, 2.013, 2.738, 3.986, 5.357, body * 1.16 / hz)
                colour = SIMD8(0.49, 0.215 + 0.031 * angle, 0.17 * low, 0.252 * brilliance,
                               0.151 * edge, 0.144 * edge, 0.078 * edge * brilliance, 0.089)
                fall = SIMD8(1, 1.22, 1.19, 1.69, 2.55, 3.23, 5.49, 13.2)
                contact = 0.068 * brilliance
                rise = 1 / (0.0042 * touch)
                // The struck edge speaks first. As the energy reaches
                // the opposite rim the lower octave radiates into the room.
                transferRate = 1 / (0.147 * touch)
                initial = SIMD4(-0.58, -0.71, 0.22, 0.42 * force)
                bloom = SIMD4(0.53, 0.55, -0.22, 0.02)
                radiation = SIMD2(-0.32, 0.43)
            case .wood:
                // A soft mallet on a tuned bar. The low cavity speaks past
                // the short fourth and sixth partials of the bar itself.
                sustain = 6.48 + 3.63 * register
                modes = SIMD8(1, 1 + 0.0042 * split, 0.5, 2.006, 4.016, 6.184, 8.971, body * 1.32 / hz)
                colour = SIMD8(0.737, 0.126 + 0.028 * angle, 0.207 * low, 0.179 * brilliance,
                               0.334 * edge, 0.148 * edge, 0.066 * edge * brilliance, 0.258)
                fall = SIMD8(1, 1.82, 1.15, 1.72, 2.58, 4.04, 5.8, 6.75)
                contact = 0.207 * brilliance
                rise = 1 / (0.0026 * touch)
                // Brief rebound of a hard mallet, then a short hollow
                // vowel from the resonator below the bar.
                transferRate = 1 / (0.038 * touch)
                initial = SIMD4(-0.38, -0.76, 0.39, 0.19 * force)
                bloom = SIMD4(0.07, 0.83, -0.22, 0.31 * force)
                radiation = SIMD2(0.12, 0.34)
            case .glass:
                // A gentler bowing pressure brings out the lower half of the
                // bowl before the split rim begins to beat across the image.
                sustain = 2.76 + 0.84 * register
                modes = SIMD8(1, 1 + 0.0033 * split, 0.5, 2.002, 2.674, 3.011, 4.72, 1.494)
                colour = SIMD8(0.467, 0.252 + 0.019 * angle, 0.257 * low, 0.172 * brilliance,
                               0.076 * edge, 0.079 * edge, 0.044 * brilliance * edge, 0.041)
                fall = SIMD8(1, 1.08, 1.04, 1.69, 2.41, 2.13, 3.16, 2.86)
                contact = 0
                rise = 1 / (0.068 * touch)
                // Bow pressure first wakes the bowl. Bright partials swell
                // after the lower tone has formed, even under a single touch.
                transferRate = 1 / ((0.29 - 0.062 * force) * touch)
                initial = SIMD4(-0.59, 0.41, -0.68, -0.85)
                bloom = SIMD4(0.32, 0.20, 0.59, 1.07 * force)
                radiation = SIMD2(-0.58, 0.34)
            }

            frequencies = modes * hz
            losses = fall * sustain
            var weighted = colour
            // Small strings carry proportionately less energy above the
            // bridge's passband. Keep the highest notes soft under a slide.
            for i in 3..<8 {
                let ratio = frequencies[i] / 3900
                weighted[i] /= 1 + ratio * ratio
            }
            velocity = weighted
            position = weighted * SIMD8(0, 0.26 * place, -0.13, 0.14 * pressure, -0.22 * angle,
                                        0.32 * place, -0.41 * pressure, 0.26 * angle)
            grain = hand
            width = (1 - abs(bearing) * 0.62) * (0.93 + 0.14 * angle)
            let treble = max(0, (key - 77) / 19)
            let gain = (0.055 + 0.27 * force) * min(1, force / 0.16) * (1.15 - 0.25 * register)
                * (1 - 0.22 * treble) * (1 + 0.025 * pressure)
            stereo = SIMD2(sqrt((1 - bearing) * 0.5), sqrt((1 + bearing) * 0.5)) * gain
        }

        // Only on entry or a route change. Each subsequent frame advances
        // every damped mode by one vector rotation with no trig or heap work.
        private mutating func tune(_ dt: Double) {
            period = dt
            for i in 0..<8 {
                let cycles = frequencies[i] * dt
                let angle = 2 * Double.pi * cycles
                let radius = exp(-losses[i] * dt)
                cosine[i] = cos(angle) * radius
                sine[i] = sin(angle) * radius
                let pass = min(1, max(0, (0.47 - cycles) * 11))
                position[i] *= pass
                velocity[i] *= pass
            }
        }

        @inline(__always)
        mutating func sample(dt: Double) -> SIMD2<Double> {
            if period != dt { tune(dt) }
            let x = position
            let y = velocity
            position = cosine * x + sine * y
            velocity = cosine * y - sine * x

            let t = min(1, age * rise)
            let attack = t * t * (3 - 2 * t)
            let body = (x[0] + x[1]) + (x[2] + x[3])
            let upper = (x[4] + x[5]) + x[6]
            var centre = body + (upper + x[7])
            var opening = width
            let stage = age * transferRate
            if stage < 1 {
                // Zero slope at the two ends. Widen the radiating image
                // independently of the player's pan as the body starts to sing.
                let motion = stage * stage * (3 - 2 * stage)
                let start = 1 - motion
                let peak = 4 * motion * start
                let shape = initial * start + bloom * peak
                centre += (SIMD4(x[1], x[2], x[3], upper) * shape).sum()
                opening *= 1 + radiation.x * start + radiation.y * peak
            }
            if age < 0.071 && tension > 0 {
                // Immediately after a harder stroke the string relaxes
                // towards its stable pitch. Shape a small phase displacement
                // rather than changing a resonator's tuning mid-rotation.
                let settling = 1 - age / 0.071
                centre -= (y[0] + y[1] + 1.87 * y[3]) * (tension * settling * settling)
            }
            if contact > 0 && age < 0.023 {
                // A small band of friction during contact only. No noise
                // floor survives once the hammer has left the bridge.
                fibre += (grain.next() - fibre) * min(0.65, 12_000 * dt)
                felt += (fibre - felt) * min(0.32, 2500 * dt)
                let lift = 1 - age / 0.023
                centre += (fibre - felt) * (contact * lift * lift)
            }
            let side = opening * (0.63 * y[1] - 0.36 * y[3] + 0.42 * x[5] - 0.29 * x[7])
            age += dt
            if damping || age > 2.065 { release = max(0, release - 32 * dt) }
            last = stereo * SIMD2(centre - side, centre + side) * (attack * release)
            return last
        }
    }

    // Keep touch voices separate from the 44 music voices. Replaying the
    // same page uses the same sequence of contact points, even when exported.
    private var voices: [Voice]
    private var sequence: UInt64 = 0
    private var residual = SIMD2<Double>.zero

    init() { self.init(capacity: 16) }

    fileprivate init(capacity: Int) {
        voices = Array(repeating: Voice(midi: 69, pan: 0, strength: 0, tone: .porcelain, seed: 1),
                       count: max(1, capacity))
    }

    private var count = 0
    var isActive: Bool { count > 0 }

    mutating func strike(midi: Int, pan: Double, strength: Double, tone: StarTone = .porcelain) {
        guard strength.isFinite, strength > 0 else { return }
        // Give each stroke its own deterministic grain stream, independent
        // of how many samples have elapsed since the previous attack.
        sequence &+= 0x9e37_79b9_7f4a_7c15
        let seed = (sequence ^ (sequence >> 30)) &* 0xbf58_476d_1ce4_e5b9
        let note = Voice(midi: midi, pan: pan, strength: strength, tone: tone, seed: seed)
        if count < voices.count {
            voices[count] = note
            count += 1
        } else {
            var oldest = 0
            for i in 1..<count where voices[i].age > voices[oldest].age { oldest = i }
            residual += voices[oldest].last
            voices[oldest] = note
        }
    }

    mutating func damp() {
        for i in 0..<count { voices[i].damping = true }
    }

    mutating func clear() {
        count = 0
        residual = .zero
        sequence = 0
    }

    @inline(__always)
    mutating func sample(dt: Double) -> SIMD2<Double> {
        guard count > 0, dt.isFinite, dt > 0, dt <= 1.0 / 8000 else { return .zero }
        // Bridge the last value of a stolen voice over a few milliseconds.
        var pair = residual
        residual *= 1 - min(1, 1250 * dt)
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
        if count == 0 { residual = .zero }
        let peak = max(abs(pair.x), abs(pair.y))
        guard peak > 0.54 else { return pair }
        let over = peak - 0.54
        return pair * ((0.54 + over / (1 + 2.6 * over)) / peak)
    }
}

/// The offline stage has eight fixed paths. Early reflections preserve
/// direction. Quieter returns cross the room, with treble absorbed on every
/// pass. All paths are linear so the preceding page can ring into the next.
private struct StarRoom {
    private var delay = [SIMD8<Float>](repeating: .zero, count: 4096)
    private var index = 0
    private var air = SIMD8<Float>.zero

    mutating func mix(_ dry: SIMD2<Double>) -> SIMD2<Double> {
        let returns = SIMD8<Float>(
            delay[(index - 541) & 4095][0], delay[(index - 719) & 4095][1],
            delay[(index - 1013) & 4095][2], delay[(index - 1259) & 4095][3],
            delay[(index - 1597) & 4095][4], delay[(index - 1873) & 4095][5],
            delay[(index - 2143) & 4095][6], delay[(index - 2549) & 4095][7]
        )
        air += (returns - air) * 0.39
        // A Householder reflection conserves energy before each path's loss.
        let scatter = air - SIMD8(repeating: air.sum() * 0.25)
        let losses = SIMD8<Float>(0.82, 0.79, 0.74, 0.71, 0.66, 0.61, 0.57, 0.51)
        let l = Float(dry.x), r = Float(dry.y)
        delay[index] = SIMD8(l, r, -r, -l, r, l, -l, -r) + scatter * losses
        index = (index + 1) & 4095
        let near = SIMD2(air[0], air[1]) * 0.081 - SIMD2(air[2], air[3]) * 0.065
        let far = SIMD2(air[4] + air[6], air[5] + air[7]) * 0.053
        return dry * 0.85 + SIMD2<Double>(near + far)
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

    /// A single four-bar theme plays twice. A longer piece plays once, in the
    /// order of the pages, irrespective of which page is open in the studio.
    nonisolated static func wave(
        _ work: StarSuite,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws -> URL {
        try Task.checkCancellation()
        guard work.isValid else { throw WaveFailure.invalid }
        let directory = URL.temporaryDirectory.appending(path: "app.chimmo.wave." + UUID().uuidString, directoryHint: .isDirectory)
        let url = directory.appending(path: "Fieldscore.wav")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        do {
            // Reserve the RIFF header. The temporary file remains private until
            // the last sample has been packed and the header has been filled in.
            try Data(count: 44).write(to: url, options: .withoutOverwriting)
            let file = try FileHandle(forUpdating: url)
            do {
                try file.seek(toOffset: 44)
                try printScore(work, to: file, progress: progress)
                try file.close()
            } catch {
                try? file.close()
                throw error
            }
            progress(1)
            try Task.checkCancellation()
            return url
        } catch {
            removeWave(url)
            throw error
        }
    }

    nonisolated private static func printScore(
        _ work: StarSuite, to file: FileHandle, progress: (Double) -> Void
    ) throws {
        let sections = work.sections
        let rate = 48_000.0
        let tail = 112_800 // 2.35 seconds for the last voice and its room reflections.
        let total = work.fullDuration
        var elapsed = 0.0
        var release = [SIMD2<Float>]()
        var frames = 0
        var peak: Float = 0
        func append(_ samples: ArraySlice<SIMD2<Float>>) throws {
            try Task.checkCancellation()
            for pair in samples { peak = max(peak, abs(pair.x), abs(pair.y)) }
            try samples.withUnsafeBytes { try file.write(contentsOf: $0) }
            frames += samples.count
        }

        for (page, section) in sections.enumerated() {
            try Task.checkCancellation()
            // Round absolute instants only once. A change of tempo can leave a
            // fractional frame at each bar line, even when tempo is integral.
            let first = Int((elapsed * rate).rounded())
            let end = elapsed + section.duration
            let turn = Int((end * rate).rounded()) - first
            let events = section.arrangement(aspect: 390.0 / 844).compactMap { hit -> (Int, StarNote, StarTone)? in
                guard let note = hit.voiced(section.mix), note.strength > 0 else { return nil }
                let frame = Int(((elapsed + note.time) * rate).rounded()) - first
                return (frame, note, hit.tone)
            }

            let length = turn + tail
            var samples = [SIMD2<Float>](repeating: .zero, count: length)
            if !events.isEmpty {
                var chamber = StarRoom()
                var voices = StarResonator(capacity: events.count)
                var index = 0
                for frame in 0..<length {
                    if frame.isMultiple(of: 2_048) {
                        try Task.checkCancellation()
                        if frame.isMultiple(of: 16_384) {
                            let position = elapsed + section.duration * Double(frame) / Double(length)
                            progress(0.88 * position / total)
                        }
                    }
                    while index < events.count, events[index].0 <= frame {
                        let (_, note, tone) = events[index]
                        voices.strike(midi: note.midi, pan: note.pan, strength: note.strength, tone: tone)
                        index += 1
                    }
                    let pair = chamber.mix(voices.sample(dt: 1 / rate))
                    let fade = min(1, Double(length - 1 - frame) / 24_000)
                    samples[frame] = SIMD2<Float>(pair * (fade * fade * (3 - 2 * fade)))
                }
            }
            // The room is linear. Carry the previous decay across the next
            // downbeat, even if the next page consists entirely of rests.
            if sections.count == 1 {
                try append(samples.prefix(turn))
                release = Array(samples.suffix(tail))
            }
            for i in release.indices { samples[i] += release[i] }
            let last = page == sections.count - 1
            try append(samples.prefix(last ? length : turn))
            if !last { release = Array(samples.suffix(tail)) }
            elapsed = end
        }

        guard peak > 0, peak.isFinite else { throw WaveFailure.silent }
        // The same gain applies to both channels and every page, including
        // overlaps. A quiet passage stays quiet next to a louder one.
        let gain = min(1.8, 0.87 / peak) * 8_388_607
        try packStereo(file, frames: frames, gain: gain, progress: progress)
    }

    /// Compact stereo Float frames to signed 24-bit PCM in place. Each completed
    /// block ends before the next unread block, keeping storage to one file and
    /// working memory independent of the number of pages in the score.
    nonisolated private static func packStereo(
        _ file: FileHandle, frames: Int, gain: Float, progress: (Double) -> Void
    ) throws {
        let block = 32_768
        var packed = Data(count: block * 6)
        for first in stride(from: 0, to: frames, by: block) {
            try Task.checkCancellation()
            progress(0.88 + 0.11 * Double(first) / Double(frames))
            let count = min(block, frames - first)
            try file.seek(toOffset: UInt64(44 + first * 8))
            guard let raw = try file.read(upToCount: count * 8), raw.count == count * 8 else {
                throw WaveFailure.invalid
            }
            raw.withUnsafeBytes { input in
                packed.withUnsafeMutableBytes { (output: UnsafeMutableRawBufferPointer) in
                    for i in 0..<(count * 2) {
                        let sample = input.loadUnaligned(fromByteOffset: i * 4, as: Float.self)
                        let word = Int32((sample * gain).rounded())
                        output[i * 3] = UInt8(truncatingIfNeeded: word)
                        output[i * 3 + 1] = UInt8(truncatingIfNeeded: word >> 8)
                        output[i * 3 + 2] = UInt8(truncatingIfNeeded: word >> 16)
                    }
                }
            }
            try file.seek(toOffset: UInt64(44 + first * 6))
            try file.write(contentsOf: packed.prefix(count * 6))
        }
        try Task.checkCancellation()
        let byteCount = frames * 6
        try file.truncate(atOffset: UInt64(44 + byteCount))
        var header = Data(capacity: 44)
        func append<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { header.append(contentsOf: $0) }
        }
        header.append(contentsOf: "RIFF".utf8)
        append(UInt32(36 + byteCount))
        header.append(contentsOf: "WAVEfmt ".utf8)
        append(UInt32(16))
        append(UInt16(1)) // PCM
        append(UInt16(2))
        append(UInt32(48_000))
        append(UInt32(48_000 * 6))
        append(UInt16(6))
        append(UInt16(24))
        header.append(contentsOf: "data".utf8)
        append(UInt32(byteCount))
        try file.seek(toOffset: 0)
        try file.write(contentsOf: header)
    }

    nonisolated static func removeWave(_ url: URL) {
        let directory = url.deletingLastPathComponent()
        let name = directory.lastPathComponent
        let prefix = "app.chimmo.wave."
        guard url.isFileURL, url.lastPathComponent == "Fieldscore.wav",
              name.hasPrefix(prefix), UUID(uuidString: String(name.dropFirst(prefix.count))) != nil,
              directory.deletingLastPathComponent().standardizedFileURL == URL.temporaryDirectory.standardizedFileURL else { return }
        try? FileManager.default.removeItem(at: directory)
    }
}
