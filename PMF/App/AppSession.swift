//
//  AppSession.swift
//  PMF
//

import SwiftUI

/// Who is using the app right now. Drives which tabs RootView shows.
/// `follow(_:)` keeps it in sync with Supabase Auth for the life of the app.
@MainActor
@Observable
final class AppSession {
    enum Mode {
        /// At launch, until the saved session has been read. Shows nothing but the
        /// background, so a signed-in user never sees the guest tabs flash by.
        case restoring
        /// Browsing without an account: Swim Times and Profile only.
        case guest
        /// Signed in: Home, Swim Times, Fitness and Profile.
        case signedIn
    }

    var mode: Mode
    /// The signed-in account, `nil` for guests.
    private(set) var user: AuthUser?

    /// The app starts in `.restoring`; previews pick the mode they show.
    init(mode: Mode = .signedIn) {
        self.mode = mode
    }

    var isSignedIn: Bool { mode == .signedIn }

    func apply(_ state: AuthState) {
        switch state {
        case .signedOut:
            user = nil
            mode = .guest
        case .signedIn(let account):
            user = account
            mode = .signedIn
        }
    }

    /// Applies every auth state change until the calling task is cancelled.
    func follow(_ auth: any AuthService) async {
        for await state in auth.states() {
            apply(state)
        }
    }
}
