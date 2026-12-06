//
//  LogSwimDestination.swift
//  PMF
//

import SwiftUI

/// Opens Log a swim (F5) on the My Swims tab with a planned swim already picked, so its date,
/// start time and pool are filled in. RootView sets it, so Home's swim page doesn't import My Swims.
struct LogSwimDestination: Sendable {
    let open: @MainActor @Sendable (UUID) -> Void

    @MainActor
    func callAsFunction(plannedSwimID: UUID) {
        open(plannedSwimID)
    }
}

extension EnvironmentValues {
    /// Default used by previews that don't set one.
    @Entry var logSwimDestination = LogSwimDestination { _ in }
}
