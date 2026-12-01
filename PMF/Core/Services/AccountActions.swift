//
//  AccountActions.swift
//  PMF
//
//  The account actions the Profile tab needs from auth: sign out, delete account (P7), and
//  update username or password (Profile's Username and Password screen).
//  It lives in Core so Profile doesn't import the Auth feature.
//

import Foundation

protocol AccountActions: Sendable {
    /// Signs the user out and clears the saved session.
    func signOut() async throws
    /// Checks the password, then deletes the account and all of the user's data, immediately
    /// and permanently.
    func deleteAccount(password: String) async throws
    /// Changes the username. `username` is already normalized (lowercase) and valid.
    /// Throws `AccountActionError.usernameTaken` when someone else has it.
    func changeUsername(to username: String) async throws
    /// Checks the current password, then sets the new one.
    func changePassword(current: String, new: String) async throws
}

nonisolated enum AccountActionError: Error, Equatable, LocalizedError {
    case wrongPassword
    case usernameTaken
    case network

    var errorDescription: String? {
        switch self {
        case .wrongPassword:
            "That password isn't right. Try again."
        case .usernameTaken:
            "That username is already taken. Try another."
        case .network:
            "Couldn't reach the server. Check your connection and try again."
        }
    }
}

/// The account actions the app uses. `PMFApp` sets the real ones (`SupabaseAccountActions`,
/// in the Auth feature) at launch; previews and tests keep the placeholder.
enum AppAccountActions {
    nonisolated(unsafe) static var current: AccountActions = PlaceholderAccountActions()
}

/// Placeholder that always succeeds after a short pause, so the screens can be built and tested.
struct PlaceholderAccountActions: AccountActions {
    func signOut() async throws {
        try await Task.sleep(for: .milliseconds(400))
    }

    func deleteAccount(password: String) async throws {
        try await Task.sleep(for: .milliseconds(800))
    }

    /// "test_taken" stands in for a name someone already has, and "wrong" for a wrong current
    /// password, so the error states can be tried out.
    func changeUsername(to username: String) async throws {
        try await Task.sleep(for: .milliseconds(500))
        if username == "test_taken" { throw AccountActionError.usernameTaken }
    }

    func changePassword(current: String, new: String) async throws {
        try await Task.sleep(for: .milliseconds(500))
        if current == "wrong" { throw AccountActionError.wrongPassword }
    }
}
