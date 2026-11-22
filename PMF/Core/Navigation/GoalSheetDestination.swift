//
//  GoalSheetDestination.swift
//  PMF
//

import SwiftUI

/// Builds the set / edit goal bottom sheet. RootView sets it to the My Swims feature's
/// `GoalSheet`, so Home and Profile can open it without importing My Swims.
/// Present it in a `.sheet`; it sets its own detents and closes itself on save.
struct GoalSheetDestination: Sendable {
    let make: @MainActor @Sendable () -> AnyView

    @MainActor
    func callAsFunction() -> AnyView {
        make()
    }
}

extension EnvironmentValues {
    /// Default used by previews that don't set one.
    @Entry var goalSheetDestination = GoalSheetDestination {
        AnyView(Text("Goal sheet").padding().presentationDetents([.medium]))
    }
}
