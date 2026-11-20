//
//  MySwimsViewModel.swift
//  PMF
//

import SwiftUI

/// My Swims tab. Shared between the tab's view and its "Log a swim" accessory under the tab bar.
@MainActor
@Observable
final class MySwimsViewModel {
    /// My Swims navigation. RootView hides the "Log a swim" accessory when anything is pushed.
    var navigationPath = NavigationPath()

    /// Opens Log a swim (F5).
    func logSwim() {
        navigationPath.append(MySwimsRoute.logSwim)
    }
}
