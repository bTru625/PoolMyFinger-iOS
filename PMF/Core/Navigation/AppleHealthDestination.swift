//
//  AppleHealthDestination.swift
//  PMF
//

import SwiftUI

/// Builds the Connect Apple Health page (L1). RootView sets it to the HealthKit feature's
/// page, so Profile, My Swims and onboarding open it without importing that feature.
/// `onFinished` runs when the page is done (connected, or closed by the swimmer).
struct AppleHealthDestination: Sendable {
    let make: @MainActor @Sendable (_ onFinished: @escaping @MainActor () -> Void) -> AnyView

    @MainActor
    func callAsFunction(onFinished: @escaping @MainActor () -> Void = {}) -> AnyView {
        make(onFinished)
    }
}

extension EnvironmentValues {
    /// Default used by previews that don't set one.
    @Entry var appleHealthDestination = AppleHealthDestination { _ in
        AnyView(Text("Apple Health"))
    }
}
