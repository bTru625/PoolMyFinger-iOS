//
//  PMFHaptics.swift
//  PMF
//

import CoreHaptics
import UIKit

/// Short haptic buzzes. Phones without a Taptic Engine (and the Simulator) feel nothing.
@MainActor
final class PMFHaptics {
    static let shared = PMFHaptics()

    private var engine: CHHapticEngine?
    private let fallback = UIImpactFeedbackGenerator(style: .medium)

    /// Two short buzzes, one after the other. Returns at once; the buzzes play in the background.
    func doubleBuzz() {
        Task {
            buzz()
            try? await Task.sleep(for: .milliseconds(180))
            buzz()
        }
    }

    private func buzz() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
            fallback.impactOccurred()
            return
        }
        do {
            if engine == nil { engine = try CHHapticEngine() }
            try engine?.start()
            let event = CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.8),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.5)
                ],
                relativeTime: 0,
                duration: 0.12
            )
            let pattern = try CHHapticPattern(events: [event], parameters: [])
            try engine?.makePlayer(with: pattern).start(atTime: CHHapticTimeImmediate)
        } catch {
            // The engine can stop (app in the background): start a new one next time.
            engine = nil
            fallback.impactOccurred()
        }
    }
}
