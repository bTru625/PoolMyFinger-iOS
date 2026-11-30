//
//  CalendarSettingsDestination.swift
//  PMF
//

import SwiftUI

/// Builds the Google Calendar settings page (P6). RootView sets it to the Calendar feature's
/// page, so Profile and the Plan a swim sheet open it without importing that feature.
struct CalendarSettingsDestination: Sendable {
    let make: @MainActor @Sendable () -> AnyView

    @MainActor
    func callAsFunction() -> AnyView { make() }
}

extension EnvironmentValues {
    /// Default used by previews that don't set one.
    @Entry var calendarSettingsDestination = CalendarSettingsDestination {
        AnyView(Text("Google Calendar"))
    }
}
