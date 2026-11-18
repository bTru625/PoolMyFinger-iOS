//
//  AccountActions.swift
//  PMF
//
//  The account actions the Profile tab needs from auth: sign out and delete account (P7).
//  It lives in Core so Profile doesn't import the Auth feature.
//

import Foundation

protocol AccountActions: Sendable {
    /// Signs the user out and clears the saved session.
    func signOut() async throws
    /// Checks the password, then deletes the account and all of the user's data, immediately
    /// and permanently.
    func deleteAccount(password: String) async throws
}

nonisolated enum AccountActionError: Error, Equatable, LocalizedError {
    case wrongPassword
    case network

    var errorDescription: String? {
        switch self {
        case .wrongPassword:
            "That password isn't right. Try again."
        case .network:
            "Couldn't reach the server. Check your connection and try again."
        }
    }
}

// TODO: (Auth) Replace this placeholder with the real implementation and inject it into
// ProfileViewModel (see CLAUDE.md section 6):
// - signOut(): sign out of Supabase Auth so the saved session is cleared.
// - deleteAccount(password:): re-check the password with Supabase Auth, then call the FastAPI
//   delete-account endpoint with the access token. The backend deletes the auth user and their rows.
// - Map wrong-password and network failures to AccountActionError.
// - Once AuthViewModel exists, it should own AppSession.mode; ProfileView and DeleteAccountView
//   set it to .guest themselves for now (search for "TODO: (Auth)").
/// Placeholder that always succeeds after a short pause, so the screens can be built and tested.
struct PlaceholderAccountActions: AccountActions {
    func signOut() async throws {
        try await Task.sleep(for: .milliseconds(400))
    }

    func deleteAccount(password: String) async throws {
        try await Task.sleep(for: .milliseconds(800))
    }
}
