//
//  PreviewAuthService.swift
//  PMF
//
//  A stand-in `AuthService` for SwiftUI previews: every call succeeds after a short pause,
//  and nothing reaches Supabase. The app itself injects `SupabaseAuthService`.
//

import Foundation
import SwiftUI

nonisolated struct PreviewAuthService: AuthService {
    func states() -> AsyncStream<AuthState> {
        AsyncStream { $0.yield(.signedOut) }
    }

    func signUp(email: String, password: String, username: String) async throws -> SignUpOutcome {
        try await pause()
        return .needsEmailCode
    }

    func verifySignUpCode(email: String, code: String) async throws { try await pause() }
    func resendSignUpCode(email: String) async throws { try await pause() }
    func signIn(email: String, password: String) async throws { try await pause() }
    func signOut() async throws { try await pause() }
    func sendPasswordResetCode(email: String) async throws { try await pause() }
    func verifyRecoveryCode(email: String, code: String) async throws { try await pause() }
    func setNewPassword(_ newPassword: String) async throws { try await pause() }
    func signOutOtherDevices() async throws { try await pause() }
    func accessToken() async throws -> String { "preview-token" }

    private func pause() async throws {
        try await Task.sleep(for: .milliseconds(600))
    }
}

extension EnvironmentValues {
    /// The app's `AuthService`. `PMFApp` sets the Supabase one; previews get the stand-in.
    @Entry var authService: any AuthService = PreviewAuthService()
}
