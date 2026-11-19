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
    /// Any other non-2xx answer. `detail` is FastAPI's error text when it sent one.
    case http(status: Int, detail: String?)
    /// The answer wasn't the JSON the endpoint expects (app and backend disagree).
    case decoding(String)
    case transport(String)

    var message: String {
        switch self {
        case .notSignedIn, .unauthorized:
            "Log in again to continue."
        case .offline:
            "You're offline. Connect to the internet and try again."
        case .http(let status, _) where status >= 500:
            "Pool My Finger is having trouble right now. Try again in a moment."
        case .http(_, let detail):
            detail ?? "Something went wrong. Try again in a moment."
        case .decoding, .transport:
            "Something went wrong. Try again in a moment."
        }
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
