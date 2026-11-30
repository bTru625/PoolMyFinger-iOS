//
//  GoogleCalendarSettingsViewModel.swift
//  PMF
//

import Foundation

/// Profile > Google Calendar (P6). While Google Calendar is connected, every planned swim goes
/// into the user's "Pool My Finger" calendar; turning "Add my swims" off disconnects, which is
/// how a user stops it (the contract has no separate switch).
@MainActor
@Observable
final class GoogleCalendarSettingsViewModel {
    private let service: CalendarService
    private let authorizer: GoogleCalendarAuthorizer

    private(set) var connection: CalendarConnection?
    private(set) var hasLoaded = false
    private(set) var isWorking = false
    var errorMessage: String?
    /// Asks whether to keep or delete the Pool My Finger calendar when stopping.
    var isConfirmingStop = false

    init(
        service: CalendarService = APICalendarService(),
        // The data layer runs on fixtures (`APIClient.appData`), so the fixture authorizer
        // matches it. TODO: (Calendar) Use `GoogleSignInAuthorizer` with the real API.
        authorizer: GoogleCalendarAuthorizer = FixtureGoogleCalendarAuthorizer()
    ) {
        self.service = service
        self.authorizer = authorizer
    }

    var addsSwims: Bool { connection != nil }
    var needsReconnect: Bool { connection?.status == .needsReconnect }

    func load() async {
        do {
            connection = try await service.connection()
            errorMessage = nil
        } catch {
            errorMessage = (error as? APIError)?.message ?? "Couldn't check Google Calendar."
        }
        hasLoaded = true
    }

    /// Connects (or reconnects) with Google's consent screen.
    func connect() async {
        isWorking = true
        defer { isWorking = false }
        do {
            let code = try await authorizer.serverAuthCode()
            connection = try await service.connect(serverAuthCode: code)
            errorMessage = nil
        } catch let error as GoogleCalendarAuthorizerError {
            errorMessage = error == .cancelled ? nil : error.message
        } catch {
            errorMessage = Self.message(for: error)
        }
    }

    /// Stops adding swims. `removeCalendar` also deletes the Pool My Finger calendar in Google.
    func stop(removeCalendar: Bool) async {
        isWorking = true
        defer { isWorking = false }
        do {
            try await service.disconnect(removeCalendar: removeCalendar)
            connection = nil
            errorMessage = nil
        } catch {
            errorMessage = (error as? APIError)?.message ?? "Couldn't disconnect Google Calendar."
        }
    }

    static func message(for error: Error) -> String {
        if case .http(_, let detail) = error as? APIError {
            switch detail {
            case "missing_scopes": return "Allow Pool My Finger to manage its own calendar and see when you're busy, then try again."
            case "invalid_auth_code": return "Google didn't accept the sign-in. Try again."
            default: break
            }
        }
        return (error as? APIError)?.message ?? "Couldn't connect Google Calendar."
    }
}
