//
//  DebugActions.swift
//  PMF
//
//  Development builds only (#if DEBUG): actions Profile > Feature Tester runs in features it
//  can't import (Apple Health). RootView sets them.
//

#if DEBUG
import SwiftUI

struct DebugActions: Sendable {
    /// Runs the Apple Health sync now and says what happened.
    var syncAppleHealth: @MainActor @Sendable () async -> String = { "Not available here" }
    /// Forgets where the last Apple Health read stopped, so the next sync reads everything again.
    var resetAppleHealthSync: @MainActor @Sendable () -> String = { "Not available here" }
}

extension EnvironmentValues {
    @Entry var debugActions = DebugActions()
}
#endif
