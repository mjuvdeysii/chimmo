import Foundation

/// Fixed, inline DSP state. Only sounding voices (including release tails)
/// run. One ramp can be retargeted mid-flight without resetting a generator.
struct FieldStage: Sendable {
    private var life = WildChoir()
    private var objects = FieldObjects()
    private var current = SIMD8<Double>.zero
    private var target = SIMD8<Double>.zero
    private var delta = SIMD8<Double>.zero
    private var steps = 0
    private var mask = 0
    private var destination = 0
    private var birds = FieldSpace()
    private var insects = FieldSpace()
    private var frogs = FieldSpace()
    private var fire = FieldSpace()
    private var bells = FieldSpace()
    private var drops = FieldSpace()
    private var peaks = SIMD8<Float>.zero
    private var sources = SIMD8<Int32>(0, 1, 2, 3, 4, 5, 0, 0)
    private var requested = SIMD8<Int32>(0, 1, 2, 3, 4, 5, 0, 0)
    private var fader = SIMD8<Double>(repeating: 1)
    private var waiting = SIMD8<Double>.zero
    private var changing: UInt8 = 0
    private var lane0 = FieldReel(), lane1 = FieldReel(), lane2 = FieldReel()
    private var lane3 = FieldReel(), lane4 = FieldReel(), lane5 = FieldReel()
    var seed: UInt64 = 0x31d8_76a2_7d99_a48b

    // A lane may change instruments even while the outgoing tail is sounding.
    // Dip just that lane to zero before putting the next take on its path.
    mutating func assign(_ ids: SIMD8<Int32>) {
        for i in 0..<6 {
            guard (0..<12).contains(ids[i]) else { return }
            for prior in 0..<i where ids[prior] == ids[i] { return }
        }
        guard requested != ids else { return }
        changing = 0
        var releasing = false
        for i in 0..<6 {
            if requested[i] != ids[i] { waiting[i] = 0 }
            if ids[i] != sources[i] {
                changing |= 1 << i
                if current[i] > 0.00001 { releasing = true } else { fader[i] = 0 }
            }
        }
        requested = ids
        if !releasing {
            changeSources()
            // A cancelled crossfade must climb back from its present level.
            // Restarting every fader at unity can click in a sounding lane.
            for i in 0..<6 where current[i] <= 0.00001 { fader[i] = 1 }
        }
    }

    private mutating func changeSources() {
        // Commit only the lanes that reached silence. A chime has no tape
        // reader, so a later return to the same recording would otherwise
        // resume its old reply. A cancelled handoff keeps its running heads.
        if changing & 1 != 0 {
            birds.clearReturn()
            lane0 = FieldReel()
        }
        if changing & 2 != 0 {
            insects.clearReturn()
            lane1 = FieldReel()
        }
        if changing & 4 != 0 {
            frogs.clearReturn()
            lane2 = FieldReel()
        }
        if changing & 8 != 0 {
            fire.clearReturn()
            lane3 = FieldReel()
        }
        if changing & 16 != 0 {
            bells.clearReturn()
            lane4 = FieldReel()
        }
        if changing & 32 != 0 {
            drops.clearReturn()
            lane5 = FieldReel()
        }
        sources = requested
        changing = 0
        // Revoking a neighbouring release can make this handoff immediate.
        // Both paths must deliver the invitation to the new reader once.
        for i in 0..<6 where waiting[i] > 0 {
            invite(i, strength: waiting[i])
            waiting[i] = 0
        }
    }

    private mutating func fieldRecording(_ index: Int, _ family: Int, _ tape: FieldArchive, _ dt: Double) -> SIMD2<Double> {
        switch index {
        case 0: return lane0.sample(family, from: tape, dt: dt, seed: seed)
        case 1: return lane1.sample(family, from: tape, dt: dt, seed: seed)
        case 2: return lane2.sample(family, from: tape, dt: dt, seed: seed)
        case 3: return lane3.sample(family, from: tape, dt: dt, seed: seed)
        case 4: return lane4.sample(family, from: tape, dt: dt, seed: seed)
        default: return lane5.sample(family, from: tape, dt: dt, seed: seed)
        }
    }

    private mutating func voice(_ i: Int, _ tape: FieldArchive?, _ dt: Double) -> SIMD2<Double> {
        if fader[i] < 1 && changing & (1 << i) == 0 { fader[i] = min(1, fader[i] + dt * 10) }
        let id = Int(sources[i])
        var pair = SIMD2<Double>.zero
        if id < 6 {
            pair = id < 3 ? life.sample(id, dt: dt) : objects.sample(id - 3, dt: dt)
        }
        if let tape, tape.available, id != 4 {
            let family = id == 5 ? 16 : (id < 4 ? id : id - 2)
            let recorded = fieldRecording(i, family, tape, dt)
            switch id {
            case 0: pair = pair * 0.47 + recorded * 0.89
            case 1: pair = pair * 0.32 + recorded * 0.95
            case 2: pair = pair * 0.54 + recorded * 0.72
            case 3: pair = pair * 0.35 + recorded * 0.67
            case 5: pair = pair * 0.68 + recorded * 0.70
            case 6: pair = recorded * 0.96
            case 7: pair = recorded * 0.93
            case 8: pair = recorded * 0.98
            case 9: pair = recorded * 0.89
            case 10: pair = recorded * 0.90
            default: pair = recorded * 0.65
            }
        }
        let crest = max(abs(pair.x), abs(pair.y))
        if crest > 0.37 {
            let above = crest - 0.37
            pair *= (0.37 + above / (1 + 5.4 * above)) / crest
        }
        return pair
    }

    mutating func invite(_ index: Int, strength: Double) {
        guard (0..<6).contains(index), strength.isFinite, strength > 0 else { return }
        if sources[index] != requested[index] {
            waiting[index] = requested[index] >= 6 ? max(waiting[index], min(1, strength)) : strength
            return
        }
        let id = Int(sources[index])
        if id < 3 { life.invite(id, strength: strength) }
        else if id < 6 { objects.invite(id - 3, strength: strength) }
        else {
            switch index {
            case 0: lane0.invite(strength)
            case 1: lane1.invite(strength)
            case 2: lane2.invite(strength)
            case 3: lane3.invite(strength)
            case 4: lane4.invite(strength)
            default: lane5.invite(strength)
            }
        }
    }

    /// Pan goes from -1 (left) to +1 (right), depth from 0 (near) to 1 (far).
    /// Retargeting a path never changes a generator's clock or its envelope.
    mutating func place(_ pan: SIMD8<Double>, distance: SIMD8<Double>, sampleRate: Double) {
        let rate = sampleRate.isFinite ? min(384_000, max(8_000, sampleRate)) : 48_000
        birds.move(pan[0], distance[0], rate, sources[0])
        insects.move(pan[1], distance[1], rate, sources[1])
        frogs.move(pan[2], distance[2], rate, sources[2])
        fire.move(pan[3], distance[3], rate, sources[3])
        bells.move(pan[4], distance[4], rate, sources[4])
        drops.move(pan[5], distance[5], rate, sources[5])
    }

    /// Maximum absolute channel sample since the previous read. Linear, 1 = 0 dBFS,
    /// measured after spatialization and level, before summing the six sources.
    mutating func takePeaks() -> SIMD8<Float> {
        let result = peaks
        peaks = .zero
        return result
    }

    private mutating func placeSample(_ pair: SIMD2<Double>, at index: Int) -> SIMD2<Double> {
        switch index {
        case 0: return birds.render(pair)
        case 1: return insects.render(pair)
        case 2: return frogs.render(pair)
        case 3: return fire.render(pair)
        case 4: return bells.render(pair)
        default: return drops.render(pair)
        }
    }

    var active: Bool { mask != 0 }

    mutating func set(_ input: SIMD8<Double>, sampleRate: Double) {
        var next = SIMD8<Double>.zero
        var bits = 0
        var power = 0.0
        for i in 0..<6 where input[i].isFinite && input[i] > 0.02 {
            next[i] = min(1, input[i])
            bits |= 1 << i
            power += next[i] * next[i]
        }
        // Preserve relative fader positions while reserving headroom for
        // an existing chamber piece and an independently chosen weather bed.
        next *= 0.50 / sqrt(max(1, power))
        guard next != target else { return }
        // An explicit restart should be heard even if the previous pass
        // was paused between calls.
        let fresh = bits & ~destination
        if fresh & 1 != 0 { lane0.resume() }
        if fresh & 2 != 0 { lane1.resume() }
        if fresh & 4 != 0 { lane2.resume() }
        if fresh & 8 != 0 { lane3.resume() }
        if fresh & 16 != 0 { lane4.resume() }
        if fresh & 32 != 0 { lane5.resume() }
        destination = bits
        mask |= bits
        target = next
        steps = max(1, Int(0.095 * (sampleRate.isFinite ? min(384_000, max(8_000, sampleRate)) : 48_000)))
        delta = (target - current) / Double(steps)
    }

    mutating func sample(dt: Double, archive: FieldArchive? = nil) -> SIMD2<Double> {
        if steps > 0 {
            current += delta
            steps -= 1
            if steps == 0 {
                current = target
                mask = destination
            }
        }
        if changing != 0 {
            // Switch all reassigned lanes together. Even when a saved scene
            // exchanges two sources, no generator advances twice in a frame.
            var ready = true
            for i in 0..<6 where changing & (1 << i) != 0 {
                fader[i] = current[i] < 0.00001 ? 0 : max(0, fader[i] - dt * 17)
                if fader[i] > 0 { ready = false }
            }
            if ready { changeSources() }
        }
        var remaining = mask
        var mix = SIMD2<Double>.zero
        while remaining != 0 {
            let index = remaining.trailingZeroBitCount
            remaining &= remaining - 1
            let pair = voice(index, archive, dt)
            let contribution = placeSample(pair, at: index) * (current[index] * fader[index])
            let peak = Float(max(abs(contribution.x), abs(contribution.y)))
            peaks[index] = max(peaks[index], peak)
            mix += contribution
        }
        return mix
    }
}

/// One emitter with its own air absorption, head shadow and early returns.
/// Both delay paths are fixed in time. Moving a source changes the balance of
/// the direct and delayed sound, never the playback rate of a chirp or chime.
private struct FieldSpace: Sendable {
    private var position = SIMD2<Double>.zero
    private var rate = 0.0
    private var family: Int32 = -1
    private var current = SIMD8<Double>(1, 1, 0, 0, 0, 0, 0, 0)
    private var target = SIMD8<Double>(1, 1, 0, 0, 0, 0, 0, 0)
    private var increment = SIMD8<Double>.zero
    private var steps = 0
    private var bypass = true

    private var filtered = SIMD2<Double>.zero
    private var low = 0.0, air = 0.0, bankFilter = 0.0
    private var shadowMix = 0.0, shadowStep = 0.0
    private var head = SIMD64<Float>.zero
    private var cursor = 0, inner = 0, outer = 0
    private var banks = SIMD64<Float>.zero
    private var writeIndex = 0
    private var clock = 0.0, interval = 0.0
    private var previous = SIMD2<Double>.zero, returnPath = SIMD2<Double>.zero

    mutating func clearReturn() {
        filtered = .zero
        low = 0
        head = .zero
        banks = .zero
        previous = .zero
        returnPath = .zero
    }

    mutating func move(_ pan: Double, _ distance: Double, _ sampleRate: Double, _ sound: Int32) {
        let x = pan.isFinite ? max(-1, min(1, pan)) : 0
        let depth = distance.isFinite ? max(0, min(1, distance)) : 0
        let next = SIMD2(x, depth)
        guard position != next || rate != sampleRate || family != sound else { return }
        if bypass || rate != sampleRate {
            if bypass && next == .zero { return }
            // Never play back reflections from a previous trip into the scene.
            self = FieldSpace()
            rate = sampleRate
            air = 1 - exp(-2 * Double.pi * 2_270 / rate)
            inner = min(31, max(1, Int((rate * 0.000173).rounded())))
            outer = min(63, max(1, Int((rate * 0.000527).rounded())))
            interval = 3_600 / rate
            bankFilter = 1 - exp(-2 * Double.pi * 1_090 / rate)
        }
        position = next
        family = sound
        let side = abs(x)
        let attenuation = 1 / (1 + depth * 1.32)
        // A hearth or spring still has breadth across the valley. The
        // point-like calls over water and the pack have stronger returns.
        let diffuse = sound == 3 || sound == 11
        let width = (1 - 0.83 * side) * (1 - (diffuse ? 0.28 : 0.51) * depth)
        let gain = 0.925 * x
        let send: Double
        switch sound {
        case 2, 5, 8, 9, 10: send = 0.34
        case 1, 3, 11: send = 0.19
        default: send = 0.27
        }
        let reflection = send * depth + 0.034 * side
        // Keep some direct sound at the far ear. A mono speaker retains a
        // stable centre even when the short shadow delay is out of phase.
        target = SIMD8(
            sqrt(1 - gain) * attenuation, sqrt(1 + gain) * attenuation,
            1 - width, 0.86 * depth,
            0.62 * max(0, x), 0.62 * max(0, -x),
            reflection * attenuation * (1 + 0.19 * x),
            reflection * attenuation * (1 - 0.19 * x)
        )
        steps = Int(rate * 0.039)
        increment = (target - current) / Double(steps)
        shadowStep = (side - shadowMix) / Double(steps)
        bypass = false
    }

    mutating func render(_ input: SIMD2<Double>) -> SIMD2<Double> {
        if bypass { return input }
        if steps > 0 {
            steps -= 1
            current += increment
            shadowMix += shadowStep
            if steps == 0 {
                current = target
                shadowMix = abs(position.x)
                if position == .zero {
                    bypass = true
                    return input
                }
            }
        }

        let mid = 0.5 * (input.x + input.y)
        filtered += (input - filtered) * air
        let shadow = 0.5 * (filtered.x + filtered.y)
        // Blend two fixed arrival times as the source passes the listener.
        // Reading in place avoids a complete SIMD64 spill on each frame.
        let through = withUnsafeMutableBytes(of: &head) { bytes -> Double in
            let near = Double(bytes.load(fromByteOffset: ((cursor - inner) & 63) * 4, as: Float.self))
            let far = Double(bytes.load(fromByteOffset: ((cursor - outer) & 63) * 4, as: Float.self))
            bytes.storeBytes(of: Float(shadow), toByteOffset: cursor * 4, as: Float.self)
            return near + (far - near) * shadowMix
        }
        cursor = (cursor + 1) & 63

        // Four noncoincident returns across 4.7 ... 16.9 ms, rolled off
        // before decimation. No feedback or tail after the lane is muted.
        low += (shadow - low) * bankFilter
        clock += interval
        if clock >= 1 {
            clock -= 1
            previous = returnPath
            returnPath = withUnsafeMutableBytes(of: &banks) { bytes in
                let a = Double(bytes.load(fromByteOffset: ((writeIndex - 17) & 63) * 4, as: Float.self))
                let b = Double(bytes.load(fromByteOffset: ((writeIndex - 29) & 63) * 4, as: Float.self))
                let c = Double(bytes.load(fromByteOffset: ((writeIndex - 43) & 63) * 4, as: Float.self))
                let d = Double(bytes.load(fromByteOffset: ((writeIndex - 61) & 63) * 4, as: Float.self))
                bytes.storeBytes(of: Float(low), toByteOffset: writeIndex * 4, as: Float.self)
                return SIMD2(0.76 * a + 0.48 * d, 0.72 * b + 0.52 * c)
            }
            writeIndex = (writeIndex + 1) & 63
        }

        let echo = previous + (returnPath - previous) * clock
        let dry = input + (filtered - input) * current[3]
        let centred = mid + (shadow - mid) * current[3]
        let image = dry + (SIMD2(repeating: centred) - dry) * current[2]
        let left = image.x + (through - image.x) * current[4]
        let right = image.y + (through - image.y) * current[5]
        return SIMD2(left * current[0] + echo.x * current[6],
                     right * current[1] + echo.y * current[7])
    }
}
