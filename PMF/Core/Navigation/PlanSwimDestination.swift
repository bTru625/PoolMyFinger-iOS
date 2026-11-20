//
//  PlanSwimDestination.swift
//  PMF
//

import SwiftUI

/// Builds the Plan a swim screen for a `PlanSwimRequest`.
/// RootView sets it to the Planner feature's `PlanSwimView`, so features that open
/// Plan a swim (Swim Times today, Home later) don't import the Planner feature.
struct PlanSwimDestination: Sendable {
    let make: @MainActor @Sendable (PlanSwimRequest) -> AnyView

    @MainActor
    func callAsFunction(_ request: PlanSwimRequest) -> AnyView {
        make(request)
    }
}

extension EnvironmentValues {
    /// Default used by previews that don't set one.
    @Entry var planSwimDestination = PlanSwimDestination { request in
        AnyView(Text("Plan a swim at \(request.pool.name)"))
    }
}
