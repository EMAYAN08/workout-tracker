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

    private static let selectionGenerator = UISelectionFeedbackGenerator()
    private static let lightGenerator = UIImpactFeedbackGenerator(style: .light)
    private static let mediumGenerator = UIImpactFeedbackGenerator(style: .medium)
    private static let heavyGenerator = UIImpactFeedbackGenerator(style: .heavy)
    private static let rigidGenerator = UIImpactFeedbackGenerator(style: .rigid)
    private static let notificationGenerator = UINotificationFeedbackGenerator()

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

    // MARK: - Precision Tactile Patterns (CoreHaptics + Pre-Warmed Fallback)

    static func vernierTick(major: Bool) {
        guard isEnabled else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastSelectionTime >= minSelectionGap else { return }
        lastSelectionTime = now

        if playCorePattern([
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: major ? 0.72 : 0.34),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: major ? 0.68 : 0.88),
                ],
                relativeTime: 0
            ),
        ]) {
            return
        }

        if major {
            rigidGenerator.impactOccurred(intensity: 0.75)
        } else {
            selectionGenerator.selectionChanged()
        }
    }

    static func plateClink(heavy: Bool) {
        guard isEnabled else { return }
        let events: [CHHapticEvent] = heavy
            ? [
                CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.92),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.65),
                    ],
                    relativeTime: 0
                ),
                CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.45),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.80),
                    ],
                    relativeTime: 0.035
                ),
            ]
            : [
                CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.64),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.78),
                    ],
                    relativeTime: 0
                ),
            ]

        if playCorePattern(events) { return }
        if heavy {
            heavyGenerator.impactOccurred(intensity: 0.88)
        } else {
            mediumGenerator.impactOccurred(intensity: 0.7)
        }
    }

    static func setLogged() {
        guard isEnabled else { return }
        let events: [CHHapticEvent] = [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.82),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.55),
                ],
                relativeTime: 0
            ),
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.55),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.82),
                ],
                relativeTime: 0.055
            ),
        ]
        if playCorePattern(events) { return }
        mediumGenerator.impactOccurred(intensity: 0.9)
    }

    static func prCelebration() {
        guard isEnabled else { return }
        let events: [CHHapticEvent] = [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.65),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.6),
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
        ]
        if playCorePattern(events) { return }
        notificationGenerator.notificationOccurred(.success)
    }

    // MARK: - CoreHaptics Engine Management

    private static func playCorePattern(_ events: [CHHapticEvent]) -> Bool {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
            return false
        }
        if !coreEnginePrepared {
            coreEnginePrepared = true
            do {
                let engine = try CHHapticEngine()
                engine.playsHapticsOnly = true
                engine.isAutoShutdownEnabled = true
                engine.resetHandler = {
                    Task { @MainActor in
                        try? coreEngine?.start()
                    }
                }
                try engine.start()
                coreEngine = engine
            } catch {
                coreEngine = nil
                return false
            }
        }
        guard let engine = coreEngine else { return false }
        do {
            try engine.start()
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
            return true
        } catch {
            return false
        }
    }
}
