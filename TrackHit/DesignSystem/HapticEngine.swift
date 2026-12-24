import CoreHaptics
import Foundation
import UIKit

@MainActor
enum HapticEngine {
    static var isEnabled: Bool = true

    private static var lastSelectionTime: TimeInterval = 0
    private static let minSelectionGap: TimeInterval = 0.022

    private static var coreEngine: CHHapticEngine?
    private static var coreEnginePrepared = false
    private static var coreEngineRunning = false

    private static let selectionGenerator = UISelectionFeedbackGenerator()
    private static let lightGenerator = UIImpactFeedbackGenerator(style: .light)
    private static let mediumGenerator = UIImpactFeedbackGenerator(style: .medium)
    private static let heavyGenerator = UIImpactFeedbackGenerator(style: .heavy)
    private static let rigidGenerator = UIImpactFeedbackGenerator(style: .rigid)
    private static let notificationGenerator = UINotificationFeedbackGenerator()

    // MARK: - Pre-Built Cached CoreHaptics Patterns

    private static let patternVernierMinor: CHHapticPattern? = try? CHHapticPattern(
        events: [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.36),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.72),
                ],
                relativeTime: 0
            ),
        ],
        parameters: []
    )

    private static let patternVernierMajor: CHHapticPattern? = try? CHHapticPattern(
        events: [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.76),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.56),
                ],
                relativeTime: 0
            ),
        ],
        parameters: []
    )

    private static let patternRepMinor: CHHapticPattern? = try? CHHapticPattern(
        events: [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.44),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.96),
                ],
                relativeTime: 0
            ),
        ],
        parameters: []
    )

    private static let patternRepMajor: CHHapticPattern? = try? CHHapticPattern(
        events: [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.78),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.95),
                ],
                relativeTime: 0
            ),
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.42),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 1.0),
                ],
                relativeTime: 0.018
            ),
        ],
        parameters: []
    )

    private static let patternPlateClinkLight: CHHapticPattern? = try? CHHapticPattern(
        events: [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.68),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.62),
                ],
                relativeTime: 0
            ),
        ],
        parameters: []
    )

    private static let patternPlateClinkHeavy: CHHapticPattern? = try? CHHapticPattern(
        events: [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.94),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.52),
                ],
                relativeTime: 0
            ),
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.52),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.74),
                ],
                relativeTime: 0.036
            ),
        ],
        parameters: []
    )

    private static let patternRepClinkLight: CHHapticPattern? = try? CHHapticPattern(
        events: [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.62),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.98),
                ],
                relativeTime: 0
            ),
        ],
        parameters: []
    )

    private static let patternRepClinkHeavy: CHHapticPattern? = try? CHHapticPattern(
        events: [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.86),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.96),
                ],
                relativeTime: 0
            ),
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.54),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 1.0),
                ],
                relativeTime: 0.016
            ),
        ],
        parameters: []
    )

    private static let patternSetLogged: CHHapticPattern? = try? CHHapticPattern(
        events: [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.84),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.52),
                ],
                relativeTime: 0
            ),
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.56),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.84),
                ],
                relativeTime: 0.055
            ),
        ],
        parameters: []
    )

    private static let patternPRCelebration: CHHapticPattern? = try? CHHapticPattern(
        events: [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.65),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.60),
                ],
                relativeTime: 0.0
            ),
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.85),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.72),
                ],
                relativeTime: 0.07
            ),
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.85),
                ],
                relativeTime: 0.14
            ),
        ],
        parameters: []
    )

    private static let patternRestComplete: CHHapticPattern? = try? CHHapticPattern(
        events: [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.58),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.75),
                ],
                relativeTime: 0.0
            ),
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.72),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.82),
                ],
                relativeTime: 0.11
            ),
        ],
        parameters: []
    )

    // Launch Choreography ("Plate Load & Vernier Lock")
    private static let patternLaunchPlateSeat0: CHHapticPattern? = try? CHHapticPattern(
        events: [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.54),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.82),
                ],
                relativeTime: 0.0
            ),
        ],
        parameters: []
    )

    private static let patternLaunchPlateSeat1: CHHapticPattern? = try? CHHapticPattern(
        events: [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.74),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.64),
                ],
                relativeTime: 0.0
            ),
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.34),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.78),
                ],
                relativeTime: 0.016
            ),
        ],
        parameters: []
    )

    private static let patternLaunchPlateSeat2: CHHapticPattern? = try? CHHapticPattern(
        events: [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.96),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.46),
                ],
                relativeTime: 0.0
            ),
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.44),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.76),
                ],
                relativeTime: 0.032
            ),
        ],
        parameters: []
    )

    private static let patternLaunchVernierLock: CHHapticPattern? = try? CHHapticPattern(
        events: [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.52),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.94),
                ],
                relativeTime: 0.0
            ),
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.38),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.58),
                ],
                relativeTime: 0.045
            ),
        ],
        parameters: []
    )

    // MARK: - Basic Feedback

    static func selection() {
        guard isEnabled else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastSelectionTime >= minSelectionGap else { return }
        lastSelectionTime = now
        selectionGenerator.selectionChanged()
    }

    static func light() {
        guard isEnabled else { return }
        lightGenerator.impactOccurred()
    }

    static func medium() {
        guard isEnabled else { return }
        mediumGenerator.impactOccurred()
    }

    static func heavy() {
        guard isEnabled else { return }
        heavyGenerator.impactOccurred()
    }

    static func success() {
        guard isEnabled else { return }
        notificationGenerator.notificationOccurred(.success)
    }

    static func warning() {
        guard isEnabled else { return }
        notificationGenerator.notificationOccurred(.warning)
    }

    static func error() {
        guard isEnabled else { return }
        notificationGenerator.notificationOccurred(.error)
    }

    // MARK: - Precision Tactile Signatures (Weight vs. Bench-Press Reps)

    static func vernierTick(major: Bool) {
        guard isEnabled else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastSelectionTime >= minSelectionGap else { return }
        lastSelectionTime = now

        if playCachedPattern(major ? patternVernierMajor : patternVernierMinor) {
            return
        }
        if major {
            mediumGenerator.impactOccurred(intensity: 0.78)
        } else {
            selectionGenerator.selectionChanged()
        }
    }

    static func repTick(major: Bool) {
        guard isEnabled else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastSelectionTime >= minSelectionGap else { return }
        lastSelectionTime = now

        if playCachedPattern(major ? patternRepMajor : patternRepMinor) {
            return
        }
        if major {
            rigidGenerator.impactOccurred(intensity: 0.85)
        } else {
            rigidGenerator.impactOccurred(intensity: 0.45)
        }
    }

    static func plateClink(heavy: Bool) {
        guard isEnabled else { return }
        if playCachedPattern(heavy ? patternPlateClinkHeavy : patternPlateClinkLight) {
            return
        }
        if heavy {
            heavyGenerator.impactOccurred(intensity: 0.90)
        } else {
            mediumGenerator.impactOccurred(intensity: 0.72)
        }
    }

    static func repClink(heavy: Bool) {
        guard isEnabled else { return }
        if playCachedPattern(heavy ? patternRepClinkHeavy : patternRepClinkLight) {
            return
        }
        rigidGenerator.impactOccurred(intensity: heavy ? 0.92 : 0.62)
    }

    static func setLogged() {
        guard isEnabled else { return }
        if playCachedPattern(patternSetLogged) { return }
        mediumGenerator.impactOccurred(intensity: 0.9)
    }

    static func prCelebration() {
        guard isEnabled else { return }
        if playCachedPattern(patternPRCelebration) { return }
        notificationGenerator.notificationOccurred(.success)
    }

    static func restComplete() {
        guard isEnabled else { return }
        if playCachedPattern(patternRestComplete) { return }
        notificationGenerator.notificationOccurred(.success)
    }

    // MARK: - Launch Choreography ("Plate Load & Vernier Lock")

    static func launchPlateSeat(step: Int) {
        guard isEnabled else { return }
        let clamped = max(0, min(2, step))
        switch clamped {
        case 0:
            if playCachedPattern(patternLaunchPlateSeat0) { return }
            lightGenerator.impactOccurred(intensity: 0.80)
        case 1:
            if playCachedPattern(patternLaunchPlateSeat1) { return }
            mediumGenerator.impactOccurred(intensity: 0.82)
        default:
            if playCachedPattern(patternLaunchPlateSeat2) { return }
            heavyGenerator.impactOccurred(intensity: 0.94)
        }
    }

    static func launchVernierLock() {
        guard isEnabled else { return }
        if playCachedPattern(patternLaunchVernierLock) { return }
        rigidGenerator.impactOccurred(intensity: 0.60)
    }

    // MARK: - Persistent CoreHaptics Engine (Zero Per-Tick Restart Overhead)

    private static func ensureCoreEngine() -> CHHapticEngine? {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
            return nil
        }
        if !coreEnginePrepared {
            coreEnginePrepared = true
            do {
                let engine = try CHHapticEngine()
                engine.playsHapticsOnly = true
                engine.isAutoShutdownEnabled = true
                engine.stoppedHandler = { _ in
                    Task { @MainActor in
                        coreEngineRunning = false
                    }
                }
                engine.resetHandler = {
                    Task { @MainActor in
                        coreEngineRunning = false
                    }
                }
                coreEngine = engine
            } catch {
                coreEngine = nil
                coreEngineRunning = false
                return nil
            }
        }
        guard let engine = coreEngine else { return nil }
        if !coreEngineRunning {
            do {
                try engine.start()
                coreEngineRunning = true
            } catch {
                coreEngineRunning = false
                return nil
            }
        }
        return engine
    }

    private static func playCachedPattern(_ pattern: CHHapticPattern?) -> Bool {
        guard let pattern = pattern, let engine = ensureCoreEngine() else {
            return false
        }
        do {
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
            return true
        } catch {
            // Engine may have auto-shut down — attempt one fast recovery
            coreEngineRunning = false
            do {
                try engine.start()
                coreEngineRunning = true
                let player = try engine.makePlayer(with: pattern)
                try player.start(atTime: CHHapticTimeImmediate)
                return true
            } catch {
                coreEngineRunning = false
                return false
            }
        }
    }
}
