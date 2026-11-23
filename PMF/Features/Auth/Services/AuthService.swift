//
//  AuthService.swift
//  PMF
//
//  Accounts live in Supabase Auth (CLAUDE.md section 6). Everything the app needs from
//  them goes through this protocol, so previews and tests can use a fake and nothing
//  outside `SupabaseAuthService` imports the Supabase SDK.
//

import Foundation

/// The signed-in account, as Supabase Auth knows it. The username and other profile
/// fields come from the backend's Profile, not from here.
nonisolated struct AuthUser: Equatable, Hashable, Sendable {
    /// Supabase user ID: the same value the backend reads from the access token (`sub`).
    let id: UUID
    let email: String?
}

/// Whether someone is signed in on this phone.
nonisolated enum AuthState: Equatable, Sendable {
    case signedOut
    case signedIn(AuthUser)
}

/// What happened after A2 Sign up.
nonisolated enum SignUpOutcome: Equatable, Sendable {
    /// The account needs the code from the email first (A3). The normal case.
    case needsEmailCode
    /// Signed in straight away (only when email confirmation is turned off in Supabase).
    case signedIn
}

/// Why an auth call failed, in terms the screens can turn into a message.
nonisolated enum AuthFailure: Error, Equatable, Sendable {
    case invalidCredentials
    case emailNotConfirmed
    case invalidOrExpiredCode
    case weakPassword
    case emailAlreadyRegistered
    case samePassword
    case tooManyAttempts
    case offline
    case unknown(code: String?)

    /// Supabase Auth's error codes (`error_code` in its responses).
    init(supabaseCode code: String?) {
        switch code {
        case "invalid_credentials":
            self = .invalidCredentials
        case "email_not_confirmed":
            self = .emailNotConfirmed
        case "otp_expired", "otp_disabled":
            self = .invalidOrExpiredCode
        case "weak_password":
            self = .weakPassword
        case "user_already_exists", "email_exists":
            self = .emailAlreadyRegistered
        case "same_password":
            self = .samePassword
        case "over_request_rate_limit", "over_email_send_rate_limit":
            self = .tooManyAttempts
        default:
            self = .unknown(code: code)
        }
    }
}

nonisolated protocol AuthService: Sendable {
    /// The current state, starting with the session restored from the Keychain at launch,
    /// then every change (sign in, sign out, session expired). Never finishes on its own.
    func states() -> AsyncStream<AuthState>

    /// A2. The username travels with the sign-up as account metadata, so the backend can
    /// create the user's Profile from it; the backend enforces that it's unique.
    func signUp(email: String, password: String, username: String) async throws -> SignUpOutcome
    /// A3. Checks the code from the sign-up email; signs in on success.
    func verifySignUpCode(email: String, code: String) async throws
    /// A3 "Resend".
    func resendSignUpCode(email: String) async throws

    /// A4.
    func signIn(email: String, password: String) async throws
    /// P1 Sign out.
    func signOut() async throws

    /// A5, step 1: emails a recovery code.
    func sendPasswordResetCode(email: String) async throws
    /// A5, step 2a: checks the recovery code. On success the user is signed in, but still
    /// has to set a new password (`setNewPassword`). The code can't be used twice.
    func verifyRecoveryCode(email: String, code: String) async throws
    /// A5, step 2b: sets the signed-in user's password. A separate call from the code
    /// check, so a rejected password (too weak, same as before) can be retried without
    /// a new code.
    func setNewPassword(_ newPassword: String) async throws
    /// After a reset: ends the account's sessions on every other device, keeping this one.
    func signOutOtherDevices() async throws

    /// A valid access token for `Authorization: Bearer` on backend requests, refreshed
    /// first when it has expired. Throws when nobody is signed in.
    func accessToken() async throws -> String
}
