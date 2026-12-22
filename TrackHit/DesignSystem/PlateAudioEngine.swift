import AVFoundation
import Foundation

/// Low-latency procedural cast-iron & machined-steel audio synthesizer.
/// Uses `.ambient` with `.mixWithOthers` so workout music (Spotify / Apple Music)
/// is never paused or ducked, and the hardware silent switch is always respected.
@MainActor
final class PlateAudioEngine {
    static let shared = PlateAudioEngine()

    var isEnabled: Bool = true

    private let sampleRate: Double = 44_100
    private let voiceCount = 6

    private var engine: AVAudioEngine?
    private var players: [AVAudioPlayerNode] = []
    private var nextVoiceIndex = 0
    private var format: AVAudioFormat?

    private var tickMinorBuffer: AVAudioPCMBuffer?
    private var tickMajorBuffer: AVAudioPCMBuffer?
    private var clinkLightBuffer: AVAudioPCMBuffer?
    private var clinkHeavyBuffer: AVAudioPCMBuffer?
    private var rackBuffer: AVAudioPCMBuffer?
    private var prChimeBuffer: AVAudioPCMBuffer?

    private var setupAttempted = false
    private var engineReady = false
    private var lastTickTime: TimeInterval = 0
    private let minTickGap: TimeInterval = 0.022

    private init() {}

    // MARK: - Public Playback API

    func warmUpIfNeeded() {
        guard isEnabled, !setupAttempted else { return }
        setupAudioGraph()
    }

    func playVernierTick(major: Bool) {
        guard isEnabled else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastTickTime >= minTickGap else { return }
        lastTickTime = now
        play(buffer: major ? tickMajorBuffer : tickMinorBuffer, volume: major ? 0.55 : 0.34)
    }

    func playPlateClink(heavy: Bool) {
        guard isEnabled else { return }
        play(buffer: heavy ? clinkHeavyBuffer : clinkLightBuffer, volume: heavy ? 0.78 : 0.62)
    }

    func playPlateRack() {
        guard isEnabled else { return }
        play(buffer: rackBuffer, volume: 0.78)
    }

    func playPRChime() {
        guard isEnabled else { return }
        play(buffer: prChimeBuffer, volume: 0.82)
    }

    // MARK: - Audio Engine Lifecycle

    private func play(buffer: AVAudioPCMBuffer?, volume: Float) {
        if !setupAttempted {
            setupAudioGraph()
        }
        guard engineReady, let engine = engine, !players.isEmpty else { return }

        let targetBuffer: AVAudioPCMBuffer? = buffer
        guard let pcm = targetBuffer else { return }

        if !engine.isRunning {
            do {
                try engine.start()
            } catch {
                engineReady = false
                return
            }
        }

        let player = players[nextVoiceIndex]
        nextVoiceIndex = (nextVoiceIndex + 1) % players.count
        player.volume = volume
        player.scheduleBuffer(pcm, at: nil, options: .interrupts, completionHandler: nil)
        if !player.isPlaying {
            player.play()
        }
    }

    private func setupAudioGraph() {
        setupAttempted = true

        // Configure ambient audio session that mixes cleanly with user's workout music.
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true, options: [])
        } catch {
            // Headless simulator or restricted audio context — gracefully no-op.
            engineReady = false
            return
        }

        guard let monoFormat = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else {
            engineReady = false
            return
        }
        self.format = monoFormat

        // Pre-synthesize all 6 metallic PCM buffers in memory (total < 150 KB).
        tickMinorBuffer = synthesizeTick(duration: 0.018, baseFreq: 2450, decay: 185, clickGain: 0.55, format: monoFormat)
        tickMajorBuffer = synthesizeTick(duration: 0.034, baseFreq: 1240, decay: 105, clickGain: 0.72, format: monoFormat)
        clinkLightBuffer = synthesizePlateClink(duration: 0.095, fundamental: 710, thudFreq: 210, hasBounce: false, format: monoFormat)
        clinkHeavyBuffer = synthesizePlateClink(duration: 0.135, fundamental: 430, thudFreq: 142, hasBounce: true, format: monoFormat)
        rackBuffer = synthesizePlateRack(duration: 0.155, format: monoFormat)
        prChimeBuffer = synthesizePRChime(duration: 0.42, format: monoFormat)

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

    // MARK: - Modal Physical Synthesis (Cast Iron & Knurled Steel)

    /// Crisp machined-steel vernier ratchet click.
    private func synthesizeTick(
        duration: Double,
        baseFreq: Double,
        decay: Double,
        clickGain: Double,
        format: AVAudioFormat
    ) -> AVAudioPCMBuffer? {
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frameCount

        // Inharmonic steel modal ratios
        let partials: [(Double, Double, Double)] = [
            (1.0, 0.50, decay),
            (2.38, 0.34, decay * 1.35),
            (3.92, 0.22, decay * 1.85),
        ]

        var lcg: UInt64 = 0x5DEECE66D
        for i in 0..<Int(frameCount) {
            let t = Double(i) / sampleRate
            let attack = min(1.0, t / 0.0006)
            var sample = 0.0

            for (ratio, amp, rate) in partials {
                sample += amp * sin(2.0 * .pi * baseFreq * ratio * t) * exp(-rate * t)
            }

            // Ultra-short metallic impact impulse
            lcg = lcg &* 6364136223846793005 &+ 1442695040888963407
            let noise = (Double(lcg >> 33) / Double(UInt32.max)) * 2.0 - 1.0
            sample += clickGain * noise * exp(-1400.0 * t)

            channel[i] = Float(max(-0.95, min(0.95, sample * attack * 0.65)))
        }
        return buffer
    }

    /// Authentic cast-iron weight-plate clink with inharmonic modal partials (1.0, 2.76, 5.40, 8.93).
    private func synthesizePlateClink(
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
            (1.00, 0.42, 34.0),
            (2.76, 0.36, 48.0),
            (5.40, 0.24, 74.0),
            (8.93, 0.14, 115.0),
        ]

        var lcg: UInt64 = 0x9E3779B97F4A7C15
        let bounceTime = 0.024

        for i in 0..<Int(frameCount) {
            let t = Double(i) / sampleRate
            let attack = min(1.0, t / 0.0008)
            var sample = 0.0

            // Primary cast-iron strike
            for (ratio, amp, rate) in partials {
                sample += amp * sin(2.0 * .pi * fundamental * ratio * t) * exp(-rate * t)
            }
            // Low iron body mass thud
            sample += 0.30 * sin(2.0 * .pi * thudFreq * t) * exp(-65.0 * t)

            // Secondary plate settle bounce for heavy plates (±25 lb / ±10 kg)
            if hasBounce && t >= bounceTime {
                let tb = t - bounceTime
                let bAttack = min(1.0, tb / 0.0008)
                for (ratio, amp, rate) in partials {
                    sample += 0.46 * amp * sin(2.0 * .pi * (fundamental * 1.04) * ratio * tb) * exp(-rate * 1.15 * tb) * bAttack
                }
            }

            // Crisp metallic contact transient
            lcg = lcg &* 2862933555777941757 &+ 3037000493
            let noise = (Double(lcg >> 33) / Double(UInt32.max)) * 2.0 - 1.0
            sample += 0.42 * noise * exp(-820.0 * t)

            // Soft limiter + smooth tail fade
            let tailFade = i > Int(frameCount) - 180 ? Double(Int(frameCount) - i) / 180.0 : 1.0
            let shaped = tanh(sample * attack * 0.92) * tailFade
            channel[i] = Float(shaped * 0.72)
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
            // Deep solid barbell/J-cup impact
            let thud = 0.55 * sin(2.0 * .pi * (128.0 - 32.0 * min(t * 14.0, 1.0)) * t) * exp(-36.0 * t)
            // Metallic sleeve ring
            let ring = 0.30 * sin(2.0 * .pi * 560.0 * t) * exp(-28.0 * t)
                + 0.22 * sin(2.0 * .pi * 1545.0 * t) * exp(-46.0 * t)
                + 0.14 * sin(2.0 * .pi * 3024.0 * t) * exp(-78.0 * t)
            // Slight secondary settle click at 38ms
            let settle: Double
            if t >= 0.038 {
                let ts = t - 0.038
                settle = 0.28 * sin(2.0 * .pi * 880.0 * ts) * exp(-55.0 * ts)
                    + 0.16 * sin(2.0 * .pi * 2410.0 * ts) * exp(-85.0 * ts)
            } else {
                settle = 0
            }

            lcg = lcg &* 6364136223846793005 &+ 1
            let noise = (Double(lcg >> 33) / Double(UInt32.max)) * 2.0 - 1.0
            let impact = 0.38 * noise * exp(-650.0 * t)

            let tailFade = i > Int(frameCount) - 220 ? Double(Int(frameCount) - i) / 220.0 : 1.0
            channel[i] = Float(tanh((thud + ring + settle + impact) * attack) * tailFade * 0.76)
        }
        return buffer
    }

    /// Warm metallic harmonic bell shimmer for Personal Records.
    private func synthesizePRChime(duration: Double, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frameCount

        let tones: [(Double, Double, Double, Double)] = [
            (587.33, 0.00, 0.34, 7.5),   // D5
            (880.00, 0.045, 0.32, 8.2),  // A5
            (1174.66, 0.09, 0.30, 9.0),  // D6
            (1760.00, 0.09, 0.16, 13.0), // A6 shimmer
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
}
