//
//  AppAppearance.swift
//  PMF
//

import SwiftUI

/// Manual light or dark override, chosen on the Profile tab.
/// `.system` (the default) follows the phone's setting.
enum AppAppearance: String, CaseIterable, Identifiable {
    case system, light, dark

    /// AppStorage key, shared by RootView (applies it) and ProfileView (sets it).
    static let storageKey = "appAppearance"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "System"
        case .light:  "Light"
        case .dark:   "Dark"
        }
    }

    /// nil means follow the system.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light:  .light
        case .dark:   .dark
        }
    }
}
