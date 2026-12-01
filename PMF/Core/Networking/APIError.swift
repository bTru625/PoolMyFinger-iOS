//
//  APIError.swift
//  PMF
//

import Foundation

/// Why a backend call failed. Screens turn it into a message with `message`.
nonisolated enum APIError: Error, Equatable, Sendable {
    /// The route needs an account and nobody is signed in.
    case notSignedIn
    /// The backend refused the access token, even after refreshing it once.
    case unauthorized
    case offline
    /// Any other non-2xx answer, from the backend's error envelope
    /// (`{"code", "detail", "data", "fields"}`, contract section 1). `code` is what the app
    /// branches on; `detail` is the backend's English fallback.
    case http(status: Int, code: String?, detail: String?)
    /// The answer wasn't the JSON the endpoint expects (app and backend disagree).
    case decoding(String)
    case transport(String)

    var message: String {
        switch self {
        case .notSignedIn, .unauthorized:
            "Log in again to continue."
        case .offline:
            "You're offline. Connect to the internet and try again."
        case .http(let status, _, _) where status >= 500:
            "Pool My Finger is having trouble right now. Try again in a moment."
        case .http(_, _, let detail):
            detail ?? "Something went wrong. Try again in a moment."
        case .decoding, .transport:
            "Something went wrong. Try again in a moment."
        }
    }

    /// The contract's error code (`already_buddies`, `profile_missing` ...), when the backend sent one.
    var code: String? {
        if case .http(_, let code, _) = self { return code }
        return nil
    }

    /// The HTTP status of a backend refusal; nil for errors that never reached the backend.
    var status: Int? {
        if case .http(let status, _, _) = self { return status }
        return nil
    }
}

/// Gives `APIClient` the access token to send. `SupabaseAuthService` provides it, so the
/// networking code never imports the Auth feature or the Supabase SDK.
nonisolated protocol AccessTokenProvider: Sendable {
    /// The current token, refreshed first when it has expired.
    func accessToken() async throws -> String
    /// A new token, even if the current one hasn't expired (used once after a 401).
    func refreshedAccessToken() async throws -> String
}
