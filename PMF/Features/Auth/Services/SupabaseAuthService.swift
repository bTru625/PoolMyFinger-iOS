//
//  SupabaseAuthService.swift
//  PMF
//
//  `AuthService` backed by Supabase Auth. The SDK keeps the session in the Keychain and
//  refreshes the access token on its own; this type only translates between the SDK and
//  the app's own types.
//

import Foundation
import OSLog
import Supabase

nonisolated struct SupabaseAuthService: AuthService {
    private let auth: AuthClient
    /// Failed calls are logged here (Xcode console, or Console.app filtered on "auth"),
    /// because the screens only show a short message.
    private static let log = Logger(subsystem: "PMF", category: "auth")

    init(client: SupabaseClient = .shared) {
        auth = client.auth
    }

    func states() -> AsyncStream<AuthState> {
        let auth = auth
        return AsyncStream { continuation in
            let task = Task {
                for await (_, session) in auth.authStateChanges {
                    continuation.yield(Self.state(for: session))
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func signUp(email: String, password: String, username: String) async throws -> SignUpOutcome {
        try await mapErrors {
            let response = try await auth.signUp(
                email: email,
                password: password,
                data: ["username": .string(username)]
            )
            return response.session == nil ? .needsEmailCode : .signedIn
        }
    }

    func verifySignUpCode(email: String, code: String) async throws {
        try await mapErrors {
            _ = try await auth.verifyOTP(email: email, token: code, type: .signup)
        }
    }

    func resendSignUpCode(email: String) async throws {
        try await mapErrors {
            try await auth.resend(email: email, type: .signup)
        }
    }

    func signIn(email: String, password: String) async throws {
        try await mapErrors {
            _ = try await auth.signIn(email: email, password: password)
        }
    }

    func signOut() async throws {
        try await mapErrors {
            try await auth.signOut()
        }
    }

    func sendPasswordResetCode(email: String) async throws {
        try await mapErrors {
            try await auth.resetPasswordForEmail(email)
        }
    }

    func verifyRecoveryCode(email: String, code: String) async throws {
        try await mapErrors {
            _ = try await auth.verifyOTP(email: email, token: code, type: .recovery)
        }
    }

    func setNewPassword(_ newPassword: String) async throws {
        try await mapErrors {
            _ = try await auth.update(user: UserAttributes(password: newPassword))
        }
    }

    func signOutOtherDevices() async throws {
        try await mapErrors {
            try await auth.signOut(scope: .others)
        }
    }

    func accessToken() async throws -> String {
        try await mapErrors {
            try await auth.session.accessToken
        }
    }

    /// A stored session counts as signed in even when its access token has expired: the
    /// SDK refreshes it, and signs out (a new `nil` session) only if the refresh token is
    /// no longer valid. Treating "expired" as signed out would drop people to guest mode
    /// every time they open the app offline.
    private static func state(for session: Session?) -> AuthState {
        guard let session else { return .signedOut }
        return .signedIn(AuthUser(id: session.user.id, email: session.user.email))
    }

    private func mapErrors<T>(_ operation: () async throws -> T) async throws -> T {
        do {
            return try await operation()
        } catch let error as AuthError {
            Self.log.error(
                "Supabase Auth error \(error.errorCode.rawValue, privacy: .public): \(String(describing: error), privacy: .private)"
            )
            throw AuthFailure(supabaseCode: error.errorCode.rawValue)
        } catch let error as URLError
            where [.notConnectedToInternet, .networkConnectionLost, .timedOut]
                .contains(error.code)
        {
            Self.log.notice("Auth call failed offline: \(error.code.rawValue, privacy: .public)")
            throw AuthFailure.offline
        } catch {
            Self.log.error("Auth call failed: \(String(describing: error), privacy: .private)")
            throw error
        }
    }
}

/// Supplies the access token that `APIClient` sends to the backend.
nonisolated extension SupabaseAuthService: AccessTokenProvider {
    func refreshedAccessToken() async throws -> String {
        try await mapErrors {
            try await auth.refreshSession().accessToken
        }
    }
}
