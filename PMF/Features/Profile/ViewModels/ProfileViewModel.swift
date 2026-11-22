//
//  ProfileViewModel.swift
//  PMF
//

import SwiftUI

/// Drives the Profile tab (P1): the account header, update info, sign out and delete account (P7).
@MainActor
@Observable
final class ProfileViewModel {
    private(set) var profile: Profile?
    private(set) var isLoading = false
    private(set) var loadErrorMessage: String?

    private let repository: ProfileRepository
    private let accountActions: AccountActions

    // TODO: (Auth) Pass the real AccountActions here once auth is built (see AccountActions.swift).
    init(
        repository: ProfileRepository = SampleProfileRepository(),
        accountActions: AccountActions = PlaceholderAccountActions()
    ) {
        self.repository = repository
        self.accountActions = accountActions
    }

    func load() async {
        isLoading = true
        loadErrorMessage = nil
        defer { isLoading = false }
        do {
            profile = try await repository.fetchProfile()
        } catch {
            loadErrorMessage = "Couldn't load your profile. Pull to try again."
        }
    }

    /// Forgets the signed-in user's data, e.g. after signing out.
    func reset() {
        profile = nil
        loadErrorMessage = nil
    }

    func signOut() async throws {
        try await accountActions.signOut()
        reset()
    }

    /// Saves a new username, then shows it. Pass the username as typed; it is stored lowercase.
    func changeUsername(to username: String) async throws {
        let normalized = AuthValidation.normalizedUsername(username)
        try await accountActions.changeUsername(to: normalized)
        profile?.username = normalized
    }

    func changePassword(current: String, new: String) async throws {
        try await accountActions.changePassword(current: current, new: new)
    }

    func deleteAccount(password: String) async throws {
        try await accountActions.deleteAccount(password: password)
        reset()
    }
}
