import AVFoundation
import Foundation

/// Zero-main-thread-stall procedural cast-iron & bench-press steel audio synthesizer.
/// All `AVAudioSession`, PCM synthesis, `AVAudioEngine.start()`, and buffer scheduling run on a
/// dedicated serial `.userInteractive` queue so `@MainActor` callers return in < 0.01ms.
/// Uses `.ambient` + `.mixWithOthers` so Spotify / Apple Music never pauses or ducks.
final class PlateAudioEngine: @unchecked Sendable {
    static let shared = PlateAudioEngine()

    private let stateLock = NSLock()
    private var _isEnabled: Bool = true

    var isEnabled: Bool {
        get {
            stateLock.lock()
            defer { stateLock.unlock() }
            return _isEnabled
        }
        set {
            stateLock.lock()
            _isEnabled = newValue
            stateLock.unlock()
        }
    }

    private let audioQueue = DispatchQueue(label: "com.trackhit.plateAudio", qos: .userInteractive)
    private let sampleRate: Double = 44_100
    private let voiceCount = 8

    // Accessed strictly on `audioQueue`
    private var engine: AVAudioEngine?
    private var players: [AVAudioPlayerNode] = []
    private var nextVoiceIndex = 0
    private var setupAttempted = false
    private var engineReady = false
    private var lastTickTime: TimeInterval = 0
    private let minTickGap: TimeInterval = 0.020

    // Weight family (deep cast-iron Olympic plates & knurled steel sleeve)
    private var weightTickMinorBuffer: AVAudioPCMBuffer?
    private var weightTickMajorBuffer: AVAudioPCMBuffer?
    private var weightMilestoneBuffer: AVAudioPCMBuffer?
    private var weightDeltaLightBuffer: AVAudioPCMBuffer?
    private var weightDeltaHeavyBuffer: AVAudioPCMBuffer?

    // Reps family (bright hollow Olympic bar sleeve + calibrated bench-press plate clank)
    private var repTickMinorBuffer: AVAudioPCMBuffer?
    private var repTickMajorBuffer: AVAudioPCMBuffer?
    private var repDeltaLightBuffer: AVAudioPCMBuffer?
    private var repDeltaHeavyBuffer: AVAudioPCMBuffer?

    // Workout events
    private var rackBuffer: AVAudioPCMBuffer?
    private var prChimeBuffer: AVAudioPCMBuffer?
    private var restCompleteBuffer: AVAudioPCMBuffer?

    // Launch choreography ("Plate Load & Vernier Lock")
    private var launchPlateSeat0Buffer: AVAudioPCMBuffer?
    private var launchPlateSeat1Buffer: AVAudioPCMBuffer?
    private var launchPlateSeat2Buffer: AVAudioPCMBuffer?
    private var launchVernierLockBuffer: AVAudioPCMBuffer?

    private enum SoundKind: Sendable {
        case weightTickMinor
        case weightTickMajor
        case weightMilestone
        case weightDeltaLight
        case weightDeltaHeavy
        case repTickMinor
        case repTickMajor
        case repDeltaLight
        case repDeltaHeavy
        case plateRack
        case prChime
        case restComplete
        case launchPlateSeat0
        case launchPlateSeat1
        case launchPlateSeat2
        case launchVernierLock
    }

    private init() {}

    // MARK: - Public Non-Blocking Playback API

    func warmUpIfNeeded() {
        guard isEnabled else { return }
        audioQueue.async { [weak self] in
            guard let self = self, !self.setupAttempted else { return }
            self.setupAudioGraphOnQueue()
        }
    }

    // Weight Slider Family
    func playWeightTick(major: Bool, isPlateMilestone: Bool = false) {
        guard isEnabled else { return }
        let kind: SoundKind = isPlateMilestone ? .weightMilestone : (major ? .weightTickMajor : .weightTickMinor)
        let vol: Float = isPlateMilestone ? 0.66 : (major ? 0.56 : 0.36)
        enqueue(kind, volume: vol, throttleTick: true)
    }

    func playWeightDelta(heavy: Bool) {
        guard isEnabled else { return }
        enqueue(heavy ? .weightDeltaHeavy : .weightDeltaLight, volume: heavy ? 0.80 : 0.64, throttleTick: false)
    }

    // Reps Slider Family — Distinct Bench-Press Metal Plate Clank
    func playRepTick(major: Bool) {
        guard isEnabled else { return }
        enqueue(major ? .repTickMajor : .repTickMinor, volume: major ? 0.64 : 0.42, throttleTick: true)
    }

    func playRepDelta(heavy: Bool) {
        guard isEnabled else { return }
        enqueue(heavy ? .repDeltaHeavy : .repDeltaLight, volume: heavy ? 0.78 : 0.60, throttleTick: false)
    }

    // Backwards-Compatible Forwarding Wrappers
    func playVernierTick(major: Bool) {
        playWeightTick(major: major, isPlateMilestone: false)
    }

    func playPlateClink(heavy: Bool) {
        playWeightDelta(heavy: heavy)
    }

    // Workout Events
    func playPlateRack() {
        guard isEnabled else { return }
        enqueue(.plateRack, volume: 0.78, throttleTick: false)
    }

    func playPRChime() {
        guard isEnabled else { return }
        enqueue(.prChime, volume: 0.82, throttleTick: false)
    }

    func playRestComplete() {
        guard isEnabled else { return }
        enqueue(.restComplete, volume: 0.68, throttleTick: false)
    }

    // Launch Choreography ("Plate Load & Vernier Lock")
    func playLaunchPlateSeat(step: Int) {
        guard isEnabled else { return }
        let clamped = max(0, min(2, step))
        switch clamped {
        case 0:
            enqueue(.launchPlateSeat0, volume: 0.58, throttleTick: false)
        case 1:
            enqueue(.launchPlateSeat1, volume: 0.68, throttleTick: false)
        default:
            enqueue(.launchPlateSeat2, volume: 0.78, throttleTick: false)
        }
    }

    func playLaunchVernierLock() {
        guard isEnabled else { return }
        enqueue(.launchVernierLock, volume: 0.56, throttleTick: false)
    }

    // MARK: - Serial Audio Queue Engine

    private func enqueue(_ kind: SoundKind, volume: Float, throttleTick: Bool) {
        audioQueue.async { [weak self] in
            guard let self = self, self.isEnabled else { return }
            if throttleTick {
                let now = ProcessInfo.processInfo.systemUptime
                guard now - self.lastTickTime >= self.minTickGap else { return }
                self.lastTickTime = now
            }
            if !self.setupAttempted {
                self.setupAudioGraphOnQueue()
            }
            guard self.engineReady, let engine = self.engine, !self.players.isEmpty else { return }
            guard let buffer = self.bufferOnQueue(for: kind) else { return }

            if !engine.isRunning {
                do {
                    try engine.start()
                } catch {
                    self.engineReady = false
                    return
                }
            }

            let player = self.players[self.nextVoiceIndex]
            self.nextVoiceIndex = (self.nextVoiceIndex + 1) % self.players.count
            player.volume = volume
            player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
            if !player.isPlaying {
                player.play()
            }
        }
    }

    private func bufferOnQueue(for kind: SoundKind) -> AVAudioPCMBuffer? {
        switch kind {
        case .weightTickMinor: return weightTickMinorBuffer
        case .weightTickMajor: return weightTickMajorBuffer
        case .weightMilestone: return weightMilestoneBuffer
        case .weightDeltaLight: return weightDeltaLightBuffer
        case .weightDeltaHeavy: return weightDeltaHeavyBuffer
        case .repTickMinor: return repTickMinorBuffer
        case .repTickMajor: return repTickMajorBuffer
        case .repDeltaLight: return repDeltaLightBuffer
        case .repDeltaHeavy: return repDeltaHeavyBuffer
        case .plateRack: return rackBuffer
        case .prChime: return prChimeBuffer
        case .restComplete: return restCompleteBuffer
        case .launchPlateSeat0: return launchPlateSeat0Buffer
        case .launchPlateSeat1: return launchPlateSeat1Buffer
        case .launchPlateSeat2: return launchPlateSeat2Buffer
        case .launchVernierLock: return launchVernierLockBuffer
        }
    }

    private func setupAudioGraphOnQueue() {
        setupAttempted = true

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true, options: [])
        } catch {
            engineReady = false
            return
        }

        guard let monoFormat = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else {
            engineReady = false
            return
        }

        // Synthesize Weight Family (deep cast-iron Olympic plates)
        weightTickMinorBuffer = synthesizeKnurledTick(duration: 0.020, baseFreq: 1620, thudFreq: 210, decay: 175, format: monoFormat)
        weightTickMajorBuffer = synthesizeKnurledTick(duration: 0.042, baseFreq: 680, thudFreq: 165, decay: 86, format: monoFormat)
        weightMilestoneBuffer = synthesizeCastIronPlate(duration: 0.110, fundamental: 490, thudFreq: 145, hasBounce: true, format: monoFormat)
        weightDeltaLightBuffer = synthesizeCastIronPlate(duration: 0.095, fundamental: 640, thudFreq: 185, hasBounce: false, format: monoFormat)
        weightDeltaHeavyBuffer = synthesizeCastIronPlate(duration: 0.140, fundamental: 390, thudFreq: 130, hasBounce: true, format: monoFormat)

        // Synthesize Reps Family (bright hollow Olympic bar sleeve + calibrated bench-press steel plate clank)
        repTickMinorBuffer = synthesizeBenchPressClank(duration: 0.028, fundamental: 1120, doubleHit: false, decayScale: 1.45, format: monoFormat)
        repTickMajorBuffer = synthesizeBenchPressClank(duration: 0.072, fundamental: 1020, doubleHit: true, decayScale: 0.92, format: monoFormat)
        repDeltaLightBuffer = synthesizeBenchPressClank(duration: 0.088, fundamental: 1080, doubleHit: true, decayScale: 0.85, format: monoFormat)
        repDeltaHeavyBuffer = synthesizeBenchPressClank(duration: 0.125, fundamental: 960, doubleHit: true, decayScale: 0.68, format: monoFormat)

        // Synthesize Workout Event Sounds
        rackBuffer = synthesizePlateRack(duration: 0.155, format: monoFormat)
        prChimeBuffer = synthesizePRChime(duration: 0.42, format: monoFormat)
        restCompleteBuffer = synthesizeRestComplete(duration: 0.28, format: monoFormat)

        // Synthesize Launch Choreography ("Plate Load & Vernier Lock")
        launchPlateSeat0Buffer = synthesizeLaunchPlateSeat0(duration: 0.130, format: monoFormat)
        launchPlateSeat1Buffer = synthesizeLaunchPlateSeat1(duration: 0.155, format: monoFormat)
        launchPlateSeat2Buffer = synthesizeLaunchPlateSeat2(duration: 0.210, format: monoFormat)
        launchVernierLockBuffer = synthesizeLaunchVernierLock(duration: 0.190, format: monoFormat)

        let audioEngine = AVAudioEngine()
        var voicePool: [AVAudioPlayerNode] = []
        for _ in 0..<voiceCount {
            let node = AVAudioPlayerNode()
            audioEngine.attach(node)
            audioEngine.connect(node, to: audioEngine.mainMixerNode, format: monoFormat)
            voicePool.append(node)
        }
        audioEngine.mainMixerNode.outputVolume = 0.85
        audioEngine.prepare()

        do {
            try audioEngine.start()
            self.engine = audioEngine
            self.players = voicePool
            self.engineReady = true
        } catch {
            self.engine = nil
            self.players = []
            self.engineReady = false
        }
    }

    // MARK: - Modal Physical Synthesis

    /// Deep knurled-steel vernier click for Weight ruler ticks.
    private func synthesizeKnurledTick(
        duration: Double,
        baseFreq: Double,
        thudFreq: Double,
        decay: Double,
        format: AVAudioFormat
    ) -> AVAudioPCMBuffer? {
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frameCount

        let partials: [(Double, Double, Double)] = [
            (1.0, 0.48, decay),
            (2.38, 0.30, decay * 1.35),
            (3.92, 0.18, decay * 1.85),
        ]

        var lcg: UInt64 = 0x5DEECE66D
        for i in 0..<Int(frameCount) {
            let t = Double(i) / sampleRate
            let attack = min(1.0, t / 0.0006)
            var sample = 0.28 * sin(2.0 * .pi * thudFreq * t) * exp(-120.0 * t)

            for (ratio, amp, rate) in partials {
                sample += amp * sin(2.0 * .pi * baseFreq * ratio * t) * exp(-rate * t)
            }

            lcg = lcg &* 6364136223846793005 &+ 1442695040888963407
            let noise = (Double(lcg >> 33) / Double(UInt32.max)) * 2.0 - 1.0
            sample += 0.50 * noise * exp(-1350.0 * t)

            channel[i] = Float(max(-0.95, min(0.95, sample * attack * 0.68)))
        }
        return buffer
    }

    /// Deep, weighty cast-iron Olympic weight-plate clink (`1.0, 2.76, 5.40, 8.93` iron modes).
    private func synthesizeCastIronPlate(
        duration: Double,
        fundamental: Double,
        thudFreq: Double,
        hasBounce: Bool,
        format: AVAudioFormat
    ) -> AVAudioPCMBuffer? {
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frameCount

        let partials: [(Double, Double, Double)] = [
            (1.00, 0.44, 32.0),
            (2.76, 0.34, 46.0),
            (5.40, 0.22, 72.0),
            (8.93, 0.12, 110.0),
        ]

        var lcg: UInt64 = 0x9E3779B97F4A7C15
        let bounceTime = 0.026

        for i in 0..<Int(frameCount) {
            let t = Double(i) / sampleRate
            let attack = min(1.0, t / 0.0008)
            var sample = 0.36 * sin(2.0 * .pi * thudFreq * t) * exp(-58.0 * t)

            for (ratio, amp, rate) in partials {
                sample += amp * sin(2.0 * .pi * fundamental * ratio * t) * exp(-rate * t)
            }

            if hasBounce && t >= bounceTime {
                let tb = t - bounceTime
                let bAttack = min(1.0, tb / 0.0008)
                for (ratio, amp, rate) in partials {
                    sample += 0.48 * amp * sin(2.0 * .pi * (fundamental * 1.05) * ratio * tb) * exp(-rate * 1.15 * tb) * bAttack
                }
            }

            lcg = lcg &* 2862933555777941757 &+ 3037000493
            let noise = (Double(lcg >> 33) / Double(UInt32.max)) * 2.0 - 1.0
            sample += 0.38 * noise * exp(-820.0 * t)

            let tailFade = i > Int(frameCount) - 180 ? Double(Int(frameCount) - i) / 180.0 : 1.0
            channel[i] = Float(tanh(sample * attack * 0.92) * tailFade * 0.74)
        }
        return buffer
    }

    /// Distinct Bench-Press Metal Plate Clank: bright hollow Olympic barbell sleeve ping +
    /// two calibrated iron plates striking sharply with a 14ms plate-on-bar double-clank impulse.
    private func synthesizeBenchPressClank(
        duration: Double,
        fundamental: Double,
        doubleHit: Bool,
        decayScale: Double,
        format: AVAudioFormat
    ) -> AVAudioPCMBuffer? {
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frameCount

        // Bright hollow sleeve + calibrated steel ring overtones (2.65x / 4.82x / 7.4x)
        let partials: [(Double, Double, Double)] = [
            (1.00, 0.40, 36.0 * decayScale),
            (2.65, 0.36, 48.0 * decayScale),
            (4.82, 0.26, 68.0 * decayScale),
            (7.40, 0.16, 105.0 * decayScale),
        ]

        var lcg: UInt64 = 0x71D67FFFEDA60000
        let clankOffset = 0.014

        for i in 0..<Int(frameCount) {
            let t = Double(i) / sampleRate
            let attack = min(1.0, t / 0.0004)
            var sample = 0.0

            // Primary bright steel ping
            for (ratio, amp, rate) in partials {
                sample += amp * sin(2.0 * .pi * fundamental * ratio * t) * exp(-rate * t)
            }

            // Sharp 14ms plate-on-bar second clank (signature bench-press double-clink)
            if doubleHit && t >= clankOffset {
                let td = t - clankOffset
                let dAttack = min(1.0, td / 0.0004)
                for (ratio, amp, rate) in partials {
                    sample += 0.62 * amp * sin(2.0 * .pi * (fundamental * 1.11) * ratio * td) * exp(-rate * 1.10 * td) * dAttack
                }
            }

            // Crisp metallic edge strike transient
            lcg = lcg &* 6364136223846793005 &+ 1442695040888963407
            let noise = (Double(lcg >> 33) / Double(UInt32.max)) * 2.0 - 1.0
            var transient = 0.46 * noise * exp(-1250.0 * t)
            if doubleHit && t >= clankOffset {
                transient += 0.30 * noise * exp(-1350.0 * (t - clankOffset))
            }
            sample += transient

            let tailFade = i > Int(frameCount) - 160 ? Double(Int(frameCount) - i) / 160.0 : 1.0
            channel[i] = Float(tanh(sample * attack * 0.94) * tailFade * 0.72)
        }
        return buffer
    }

    /// Deep, grounded barbell rack-lock sound on set completion.
    private func synthesizePlateRack(duration: Double, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frameCount

        var lcg: UInt64 = 0xCAFEBABE12345678
        for i in 0..<Int(frameCount) {
            let t = Double(i) / sampleRate
            let attack = min(1.0, t / 0.001)

            // Pitch glides 128 Hz → 96 Hz over the first ~70ms. `min` is pulled out so
            // the Swift type checker does not time out on the nested expression (CI).
            let sweep = min(t * 14.0, 1.0)
            let pitch = 128.0 - 32.0 * sweep
            let thud = decayingSine(frequency: pitch, time: t, amplitude: 0.55, decay: 36.0)
            let ringLow = decayingSine(frequency: 560.0, time: t, amplitude: 0.30, decay: 28.0)
            let ringMid = decayingSine(frequency: 1545.0, time: t, amplitude: 0.22, decay: 46.0)
            let ringHigh = decayingSine(frequency: 3024.0, time: t, amplitude: 0.14, decay: 78.0)
            let ring = ringLow + ringMid + ringHigh

            let settle: Double
            if t >= 0.038 {
                let ts = t - 0.038
                let settleLow = decayingSine(frequency: 880.0, time: ts, amplitude: 0.28, decay: 55.0)
                let settleHigh = decayingSine(frequency: 2410.0, time: ts, amplitude: 0.16, decay: 85.0)
                settle = settleLow + settleHigh
            } else {
                settle = 0
            }

            lcg = lcg &* 6364136223846793005 &+ 1
            let noise = (Double(lcg >> 33) / Double(UInt32.max)) * 2.0 - 1.0
            let impact = 0.38 * noise * exp(-650.0 * t)

            let tailFade = i > Int(frameCount) - 220 ? Double(Int(frameCount) - i) / 220.0 : 1.0
            let mixed = (thud + ring + settle + impact) * attack
            channel[i] = Float(tanh(mixed) * tailFade * 0.76)
        }
        return buffer
    }

    /// One decaying sine partial. Kept as its own function so synthesis loops stay
    /// type-checkable under Xcode 26 (nested `sin` / `min` / `exp` chains time out).
    @inline(__always)
    private func decayingSine(frequency: Double, time: Double, amplitude: Double, decay: Double) -> Double {
        amplitude * sin(2.0 * Double.pi * frequency * time) * exp(-decay * time)
    }

    /// Warm metallic harmonic bell shimmer for Personal Records.
    private func synthesizePRChime(duration: Double, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frameCount

        let tones: [(Double, Double, Double, Double)] = [
            (587.33, 0.00, 0.34, 7.5),
            (880.00, 0.045, 0.32, 8.2),
            (1174.66, 0.09, 0.30, 9.0),
            (1760.00, 0.09, 0.16, 13.0),
        ]

        for i in 0..<Int(frameCount) {
            let t = Double(i) / sampleRate
            var sample = 0.0
            for (freq, onset, amp, decay) in tones where t >= onset {
                let dt = t - onset
                let env = min(1.0, dt / 0.004) * exp(-decay * dt)
                sample += amp * (sin(2.0 * .pi * freq * dt) + 0.25 * sin(2.0 * .pi * freq * 2.01 * dt)) * env
            }
            let tailFade = i > Int(frameCount) - 400 ? Double(Int(frameCount) - i) / 400.0 : 1.0
            channel[i] = Float(tanh(sample) * tailFade * 0.72)
        }
        return buffer
    }

    /// Gentle two-tone chime signaling rest completion without disrupting workout music.
    private func synthesizeRestComplete(duration: Double, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frameCount

        let tones: [(Double, Double, Double, Double)] = [
            (783.99, 0.00, 0.34, 11.0),  // G5
            (1046.50, 0.09, 0.38, 10.0), // C6
        ]

        for i in 0..<Int(frameCount) {
            let t = Double(i) / sampleRate
            var sample = 0.0
            for (freq, onset, amp, decay) in tones where t >= onset {
                let dt = t - onset
                let env = min(1.0, dt / 0.004) * exp(-decay * dt)
                sample += amp * (sin(2.0 * .pi * freq * dt) + 0.18 * sin(2.0 * .pi * freq * 2.0 * dt)) * env
            }
            let tailFade = i > Int(frameCount) - 300 ? Double(Int(frameCount) - i) / 300.0 : 1.0
            channel[i] = Float(tanh(sample) * tailFade * 0.65)
        }
        return buffer
    }

    // MARK: - Launch Choreography Synthesis ("Plate Load & Vernier Lock")

    @inline(__always)
    private func nextNoiseSample(_ state: inout UInt64) -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        let normalized = Double(state >> 33) / Double(UInt32.max)
        return normalized * 2.0 - 1.0
    }

    @inline(__always)
    private func tailFadeGain(index: Int, totalFrames: Int, fadeSamples: Int) -> Double {
        let fadeStart = totalFrames - fadeSamples
        if index > fadeStart {
            return Double(totalFrames - index) / Double(fadeSamples)
        }
        return 1.0
    }

    /// Launch step 0: Inner plate sliding onto knurled chrome sleeve + crisp bright cast-iron seat clink.
    private func synthesizeLaunchPlateSeat0(duration: Double, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frameCount

        let totalFrames = Int(frameCount)
        let slideDuration: Double = 0.015
        let seatTime: Double = 0.010
        var lcg: UInt64 = 0x1A2B3C4D5E6F7788
        var prevNoise: Double = 0.0

        for i in 0..<totalFrames {
            let t = Double(i) / sampleRate
            let noise = nextNoiseSample(&lcg)
            let hpNoise = 0.5 * (noise - prevNoise)
            prevNoise = noise

            let slide: Double
            if t < slideDuration {
                let u = t / slideDuration
                let slideEnv = sin(Double.pi * u) * 0.16
                let ridgeA = sin(2.0 * Double.pi * 3400.0 * t)
                let ridgeB = 0.55 * sin(2.0 * Double.pi * 5150.0 * t)
                let knurlMod = 0.55 + 0.45 * (ridgeA + ridgeB)
                slide = slideEnv * hpNoise * knurlMod
            } else {
                slide = 0.0
            }

            let seat: Double
            if t >= seatTime {
                let ts = t - seatTime
                let seatAttack = min(1.0, ts / 0.00045)
                let thud = decayingSine(frequency: 215.0, time: ts, amplitude: 0.26, decay: 88.0)
                let p1 = decayingSine(frequency: 720.0, time: ts, amplitude: 0.36, decay: 42.0)
                let p2 = decayingSine(frequency: 1958.0, time: ts, amplitude: 0.28, decay: 58.0)
                let p3 = decayingSine(frequency: 3773.0, time: ts, amplitude: 0.18, decay: 88.0)
                let p4 = decayingSine(frequency: 5652.0, time: ts, amplitude: 0.09, decay: 135.0)
                let strike = 0.32 * hpNoise * exp(-1280.0 * ts)
                let ironRing = p1 + p2 + p3 + p4
                seat = (thud + ironRing + strike) * seatAttack
            } else {
                seat = 0.0
            }

            let mixed = slide + seat
            let fade = tailFadeGain(index: i, totalFrames: totalFrames, fadeSamples: 180)
            channel[i] = Float(tanh(mixed * 0.92) * fade * 0.72)
        }
        return buffer
    }

    /// Launch step 1: Mid plate seating against inner plate — richer dual-plate cast-iron ring + metallic contact impact.
    private func synthesizeLaunchPlateSeat1(duration: Double, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frameCount

        let totalFrames = Int(frameCount)
        let slideDuration: Double = 0.011
        let seatTime: Double = 0.008
        let coupleTime: Double = 0.020
        var lcg: UInt64 = 0x2B3C4D5E6F708192
        var prevNoise: Double = 0.0

        for i in 0..<totalFrames {
            let t = Double(i) / sampleRate
            let noise = nextNoiseSample(&lcg)
            let hpNoise = 0.5 * (noise - prevNoise)
            prevNoise = noise

            let slide: Double
            if t < slideDuration {
                let u = t / slideDuration
                let slideEnv = sin(Double.pi * u) * 0.10
                slide = slideEnv * hpNoise
            } else {
                slide = 0.0
            }

            let seat: Double
            if t >= seatTime {
                let ts = t - seatTime
                let seatAttack = min(1.0, ts / 0.00055)
                let sweep = min(ts * 22.0, 1.0)
                let thudFreq = 176.0 - 30.0 * sweep
                let thud = decayingSine(frequency: thudFreq, time: ts, amplitude: 0.38, decay: 60.0)
                let p1 = decayingSine(frequency: 530.0, time: ts, amplitude: 0.40, decay: 31.0)
                let p2 = decayingSine(frequency: 1463.0, time: ts, amplitude: 0.30, decay: 44.0)
                let p3 = decayingSine(frequency: 2862.0, time: ts, amplitude: 0.20, decay: 68.0)
                let p4 = decayingSine(frequency: 4585.0, time: ts, amplitude: 0.10, decay: 108.0)
                let strikeBody = 0.34 * noise * exp(-980.0 * ts)
                let strikeEdge = 0.16 * hpNoise * exp(-1350.0 * ts)
                let ironRing = p1 + p2 + p3 + p4
                seat = (thud + ironRing + strikeBody + strikeEdge) * seatAttack
            } else {
                seat = 0.0
            }

            let couple: Double
            if t >= coupleTime {
                let tc = t - coupleTime
                let coupleAttack = min(1.0, tc / 0.0012)
                let c1 = decayingSine(frequency: 567.0, time: tc, amplitude: 0.22, decay: 36.0)
                let c2 = decayingSine(frequency: 1590.0, time: tc, amplitude: 0.18, decay: 54.0)
                let c3 = decayingSine(frequency: 3180.0, time: tc, amplitude: 0.11, decay: 86.0)
                couple = (c1 + c2 + c3) * coupleAttack
            } else {
                couple = 0.0
            }

            let mixed = slide + seat + couple
            let fade = tailFadeGain(index: i, totalFrames: totalFrames, fadeSamples: 200)
            channel[i] = Float(tanh(mixed * 0.90) * fade * 0.74)
        }
        return buffer
    }

    /// Launch step 2: Outer plate + collar seating — deep Olympic steel/iron resonant clank with ~32ms settle micro-clink.
    private func synthesizeLaunchPlateSeat2(duration: Double, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frameCount

        let totalFrames = Int(frameCount)
        let settleTime: Double = 0.032
        var lcg: UInt64 = 0x3C4D5E6F708192A3
        var prevNoise: Double = 0.0

        for i in 0..<totalFrames {
            let t = Double(i) / sampleRate
            let noise = nextNoiseSample(&lcg)
            let hpNoise = 0.5 * (noise - prevNoise)
            prevNoise = noise

            let attack = min(1.0, t / 0.0007)
            let sweep = min(t * 18.0, 1.0)
            let thudFreq = 142.0 - 38.0 * sweep
            let thud = decayingSine(frequency: thudFreq, time: t, amplitude: 0.54, decay: 36.0)

            let p1 = decayingSine(frequency: 395.0, time: t, amplitude: 0.42, decay: 24.0)
            let p2 = decayingSine(frequency: 1090.0, time: t, amplitude: 0.32, decay: 36.0)
            let p3 = decayingSine(frequency: 2125.0, time: t, amplitude: 0.22, decay: 56.0)
            let p4 = decayingSine(frequency: 3444.0, time: t, amplitude: 0.12, decay: 88.0)
            let ironRing = p1 + p2 + p3 + p4

            let impactBody = 0.36 * noise * exp(-780.0 * t)
            let impactEdge = 0.20 * hpNoise * exp(-1320.0 * t)
            let primary = (thud + ironRing + impactBody + impactEdge) * attack

            let settle: Double
            if t >= settleTime {
                let ts = t - settleTime
                let settleAttack = min(1.0, ts / 0.0005)
                let s1 = decayingSine(frequency: 940.0, time: ts, amplitude: 0.22, decay: 58.0)
                let s2 = decayingSine(frequency: 2490.0, time: ts, amplitude: 0.16, decay: 82.0)
                let s3 = decayingSine(frequency: 4280.0, time: ts, amplitude: 0.09, decay: 125.0)
                let sEdge = 0.20 * hpNoise * exp(-1480.0 * ts)
                settle = (s1 + s2 + s3 + sEdge) * settleAttack
            } else {
                settle = 0.0
            }

            let mixed = primary + settle
            let fade = tailFadeGain(index: i, totalFrames: totalFrames, fadeSamples: 240)
            channel[i] = Float(tanh(mixed * 0.88) * fade * 0.76)
        }
        return buffer
    }

    /// Launch Vernier lock: Crisp precision Vernier detent snap + subtle metallic steel lock shimmer (~45ms settle).
    private func synthesizeLaunchVernierLock(duration: Double, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frameCount

        let totalFrames = Int(frameCount)
        let lockTime: Double = 0.045
        var lcg: UInt64 = 0x4D5E6F708192A3B4
        var prevNoise: Double = 0.0

        for i in 0..<totalFrames {
            let t = Double(i) / sampleRate
            let noise = nextNoiseSample(&lcg)
            let hpNoise = 0.5 * (noise - prevNoise)
            prevNoise = noise

            let snapAttack = min(1.0, t / 0.00035)
            let detentBody = decayingSine(frequency: 240.0, time: t, amplitude: 0.24, decay: 125.0)
            let snap1 = decayingSine(frequency: 1480.0, time: t, amplitude: 0.34, decay: 95.0)
            let snap2 = decayingSine(frequency: 3340.0, time: t, amplitude: 0.22, decay: 135.0)
            let snap3 = decayingSine(frequency: 5280.0, time: t, amplitude: 0.10, decay: 195.0)
            let snapEdge = 0.30 * hpNoise * exp(-1900.0 * t)
            let snap = (detentBody + snap1 + snap2 + snap3 + snapEdge) * snapAttack

            let lock: Double
            if t >= lockTime {
                let tl = t - lockTime
                let settleAttack = min(1.0, tl / 0.0012)
                let shimmerAttack = min(1.0, tl / 0.0035)
                let lockBody = decayingSine(frequency: 185.0, time: tl, amplitude: 0.16, decay: 82.0) * settleAttack
                let sh1 = decayingSine(frequency: 1175.0, time: tl, amplitude: 0.16, decay: 24.0)
                let sh2 = decayingSine(frequency: 1762.0, time: tl, amplitude: 0.14, decay: 28.0)
                let sh3 = decayingSine(frequency: 2350.0, time: tl, amplitude: 0.09, decay: 38.0)
                let sh4 = decayingSine(frequency: 3525.0, time: tl, amplitude: 0.05, decay: 58.0)
                let shimmer = (sh1 + sh2 + sh3 + sh4) * shimmerAttack
                lock = lockBody + shimmer
            } else {
                lock = 0.0
            }

            let mixed = snap + lock
            let fade = tailFadeGain(index: i, totalFrames: totalFrames, fadeSamples: 260)
            channel[i] = Float(tanh(mixed * 0.90) * fade * 0.66)
        }
        return buffer
    }
}
