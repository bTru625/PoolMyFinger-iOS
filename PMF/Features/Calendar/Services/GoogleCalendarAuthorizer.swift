//
//  GoogleCalendarAuthorizer.swift
//  PMF
//
//  Gets Google's one-time server auth code, which the backend trades for a refresh token
//  (decided 2026-11-29). The app asks for the `calendar.app.created` and `calendar.freebusy`
//  scopes and never calls Google's calendar API itself.
//

import Foundation

protocol GoogleCalendarAuthorizer: Sendable {
    /// Shows Google's consent screen and returns the one-time server auth code.
    @MainActor func serverAuthCode() async throws -> String
}

enum GoogleCalendarAuthorizerError: Error, Equatable {
    /// The GoogleSignIn package or its client ids aren't set up yet.
    case notSetUp
    case cancelled

    var message: String {
        switch self {
        case .notSetUp: "Connecting Google Calendar isn't available yet."
        case .cancelled: "Google Calendar wasn't connected."
        }
    }
}

/// The real authorizer, with the GoogleSignIn SDK (CLAUDE.md section 2).
/// TODO: (Calendar) Add the GoogleSignIn-iOS package (9.x) and the GOOGLE_CLIENT_ID,
/// GOOGLE_REVERSED_CLIENT_ID and GOOGLE_SERVER_CLIENT_ID config, then call
/// `GIDSignIn.sharedInstance.signIn(withPresenting:hint:additionalScopes:)` with the two scopes
/// and return `result.serverAuthCode`. Until then it refuses.
struct GoogleSignInAuthorizer: GoogleCalendarAuthorizer {
    @MainActor func serverAuthCode() async throws -> String {
        throw GoogleCalendarAuthorizerError.notSetUp
    }
}

/// Hands the fixture server a fictional code, so the page works on the JSON fixtures.
struct FixtureGoogleCalendarAuthorizer: GoogleCalendarAuthorizer {
    @MainActor func serverAuthCode() async throws -> String { "fixture-server-auth-code" }
}
