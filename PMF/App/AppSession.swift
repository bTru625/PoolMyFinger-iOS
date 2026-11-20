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
        /// Signed in: Home, Swim Times, My Swims and Profile.
        case signedIn
    }

    /// Where the sign-in flow opens, when a screen asks for it.
    enum AuthPrompt: String, Identifiable {
        /// A1, shown once on first launch.
        case welcome
        case logIn
        case signUp

        var id: String { rawValue }
    }

    var mode: Mode
    /// The signed-in account, `nil` for guests.
    private(set) var user: AuthUser?
    /// Set to show the sign-in flow over the tabs; RootView clears it when the flow ends.
    var authPrompt: AuthPrompt?
    /// The service `follow(_:)` listens to, kept so features can sign out through the
    /// session instead of reaching into the Auth feature.
    @ObservationIgnored private var auth: (any AuthService)?

    /// The app starts in `.restoring`; previews pick the mode they show.
    init(mode: Mode = .signedIn) {
        self.mode = mode
    }

    var isSignedIn: Bool { mode == .signedIn }

    /// Opens the sign-in flow. Any feature can call this without knowing the Auth screens.
    func showAuth(_ prompt: AuthPrompt) {
        authPrompt = prompt
    }

    /// P1 Sign out. The mode switches to `.guest` when Supabase reports the sign out.
    func signOut() async throws {
        try await auth?.signOut()
    }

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
        self.auth = auth
        for await state in auth.states() {
            apply(state)
        }
    }
}
