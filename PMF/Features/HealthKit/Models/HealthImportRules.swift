//
//  HealthImportRules.swift
//  PMF
//
//  Which Apple Health workouts count as recorded by a device (decided 2026-12-03,
//  claude/pmf-healthkit-decisions.md). Device workouts go through the backend's import and
//  can reach the leaderboards; workouts typed into the Health app by hand become ordinary logs.
//

import Foundation

nonisolated enum HealthImportRules {
    #if DEBUG
    /// Debug builds only: the switch on Connect Apple Health that treats hand-entered
    /// workouts as recorded, so the import can be tested on the Simulator (whose Health app
    /// only takes hand-entered data). Release builds always keep the device-only rule.
    static let debugAcceptsHandEnteredKey = "debug.appleHealth.acceptsHandEntered"
    #endif

    /// Whether hand-entered workouts are treated as recorded. Always false in release builds.
    static var acceptsHandEnteredAsRecorded: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: debugAcceptsHandEnteredKey)
        #else
        false
        #endif
    }

    /// True when the workout goes through the backend's Apple Health import (locked, and
    /// counted on the leaderboards); false when it should be saved as an ordinary log.
    static func isDeviceRecorded(
        _ swim: AppleHealthSwim,
        acceptsHandEntered: Bool = HealthImportRules.acceptsHandEnteredAsRecorded
    ) -> Bool {
        !swim.wasUserEntered || acceptsHandEntered
    }
}
