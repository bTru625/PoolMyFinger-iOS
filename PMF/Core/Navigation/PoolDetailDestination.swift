//
//  PoolDetailDestination.swift
//  PMF
//

import SwiftUI

/// Builds the pool detail screen (S4) for a pool id.
/// RootView sets it to the Schedule feature's pool detail, so features that link to a pool
/// (Home's Next swim card) don't import the Schedule feature.
struct PoolDetailDestination: Sendable {
    let make: @MainActor @Sendable (UUID) -> AnyView

    @MainActor
    func callAsFunction(_ poolID: UUID) -> AnyView {
        make(poolID)
    }
}

extension EnvironmentValues {
    /// Default used by previews that don't set one.
    @Entry var poolDetailDestination = PoolDetailDestination { _ in
        AnyView(Text("Pool detail"))
    }
}
