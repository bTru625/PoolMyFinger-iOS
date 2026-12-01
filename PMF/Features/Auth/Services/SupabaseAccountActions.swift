//
//  SupabaseAccountActions.swift
//  PMF
//
//  The real `AccountActions` (CLAUDE.md section 6): passwords go through Supabase Auth; the
//  username and account deletion go through the backend (PATCH /me/profile, DELETE /me).
//

import Foundation
import Supabase

struct SupabaseAccountActions: AccountActions {
    let auth: SupabaseAuthService
    var client: APIClient = .appData
    var supabase: SupabaseClient = .shared

    func signOut() async throws {
        try await mapped { try await auth.signOut() }
    }

    /// Re-checks the password, deletes the account on the backend (which removes the auth user
    /// and every row), then clears the session on the phone.
    func deleteAccount(password: String) async throws {
        try await checkPassword(password)
        try await mapped { _ = try await client.send(.deleteMyAccount) }
        // The account is gone, so the server may refuse the sign-out: the local session is
        // cleared either way.
        try? await auth.signOut()
    }

    func changeUsername(to username: String) async throws {
        do {
            _ = try await client.send(try .updateMyProfile(ProfilePatchDTO(username: username)))
        } catch let error as APIError where error.code == "username_taken" || error.status == 409 {
            throw AccountActionError.usernameTaken
        } catch let error as APIError where error == .offline {
            throw AccountActionError.network
        }
    }

    func changePassword(current: String, new: String) async throws {
        try await checkPassword(current)
        try await mapped { try await auth.setNewPassword(new) }
    }

    /// Signs in again with the account's email and `password`.
    private func checkPassword(_ password: String) async throws {
        guard let email = try? await supabase.auth.session.user.email else {
            throw AccountActionError.network
        }
        try await mapped { try await auth.signIn(email: email, password: password) }
    }

    private func mapped<T>(_ work: () async throws -> T) async throws -> T {
        do {
            return try await work()
        } catch AuthFailure.invalidCredentials {
            throw AccountActionError.wrongPassword
        } catch AuthFailure.offline, APIError.offline {
            throw AccountActionError.network
        }
    }
}
