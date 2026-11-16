//
//  AppSession.swift
//  PMF
//

import SwiftUI

/// Who is using the app right now. Drives which tabs RootView shows.
/// Placeholder until AuthService / AuthViewModel exist: real sign-in will set `mode`.
@Observable
final class AppSession {
    enum Mode {
        /// Browsing without an account: Swim Times and Profile only.
        case guest
        /// Signed in: Home, Swim Times, Fitness and Profile.
        case signedIn
    }

    var mode: Mode

    init(mode: Mode = .signedIn) {
        self.mode = mode
    }

    var isSignedIn: Bool { mode == .signedIn }
}
