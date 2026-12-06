//
//  GoogleCalendarAuthorizer.swift
//  PMF
//
//  Gets Google's one-time server auth code, which the backend trades for a refresh token
//  (decided 2026-11-29). The app asks for the `calendar.app.created` and `calendar.freebusy`
//  scopes and never calls Google's calendar API itself.
//

import Foundation
#if canImport(GoogleSignIn)
import GoogleSignIn
import UIKit
#endif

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

/// The real authorizer, with the GoogleSignIn SDK (CLAUDE.md section 2). It needs the
/// GoogleSignIn-iOS package and the GOOGLE_CLIENT_ID, GOOGLE_REVERSED_CLIENT_ID and
/// GOOGLE_SERVER_CLIENT_ID config (Secrets.xcconfig); without either it refuses with
/// `.notSetUp`, so the app builds and runs before they're added.
struct GoogleSignInAuthorizer: GoogleCalendarAuthorizer {
    static let scopes = [
        "https://www.googleapis.com/auth/calendar.app.created",
        "https://www.googleapis.com/auth/calendar.freebusy",
    ]

    @MainActor func serverAuthCode() async throws -> String {
        #if canImport(GoogleSignIn)
        guard GoogleSignInConfig.isConfigured(Bundle.main.infoDictionary ?? [:]),
              let presenter = UIApplication.shared.topViewController
        else { throw GoogleCalendarAuthorizerError.notSetUp }
        let result: GIDSignInResult
        do {
            result = try await GIDSignIn.sharedInstance.signIn(
                withPresenting: presenter, hint: nil, additionalScopes: Self.scopes
            )
        } catch let error as GIDSignInError where error.code == .canceled {
            throw GoogleCalendarAuthorizerError.cancelled
        }
        // The backend keeps the connection; the app doesn't stay signed in to Google, so the
        // next connect shows the account picker again.
        GIDSignIn.sharedInstance.signOut()
        guard let code = result.serverAuthCode else { throw GoogleCalendarAuthorizerError.notSetUp }
        return code
        #else
        throw GoogleCalendarAuthorizerError.notSetUp
        #endif
    }

    /// Google's sign-in comes back to the app through this URL (PMFApp's `onOpenURL`).
    @MainActor static func handle(_ url: URL) {
        #if canImport(GoogleSignIn)
        GIDSignIn.sharedInstance.handle(url)
        #endif
    }
}

/// Whether Info.plist carries real Google client ids. Xcode leaves "" when a config value is
/// missing, and "$(...)" when the plist variable isn't a build setting at all.
enum GoogleSignInConfig {
    static func isConfigured(_ info: [String: Any]) -> Bool {
        ["GIDClientID", "GIDServerClientID"].allSatisfy { key in
            guard let value = info[key] as? String else { return false }
            return !value.isEmpty && !value.hasPrefix("$(")
        }
    }
}

/// The authorizer that matches `APIClient.appData`: a fictional code on the JSON fixtures,
/// Google's consent screen with the real backend.
enum GoogleCalendarAuthorization {
    static var appData: GoogleCalendarAuthorizer {
        AppDataSource.usesFixtures ? FixtureGoogleCalendarAuthorizer() : GoogleSignInAuthorizer()
    }
}

/// Hands the fixture server a fictional code, so the page works on the JSON fixtures.
struct FixtureGoogleCalendarAuthorizer: GoogleCalendarAuthorizer {
    @MainActor func serverAuthCode() async throws -> String { "fixture-server-auth-code" }
}

#if canImport(GoogleSignIn)
private extension UIApplication {
    /// The view controller on top, for Google's consent screen to present from.
    var topViewController: UIViewController? {
        let scene = connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        var top = scene?.keyWindow?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}
#endif
