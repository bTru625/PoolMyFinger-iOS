//
//  CalendarService.swift
//  PMF
//
//  All Google Calendar access goes through this protocol (CLAUDE.md section 4). It lives in
//  Core because Plan a swim (Planner) and the Google Calendar settings (Calendar) both use it.
//  The app never calls Google's calendar API: these are the backend's routes.
//

import Foundation

protocol CalendarService: Sendable {
    /// nil when Google Calendar isn't connected.
    func connection() async throws -> CalendarConnection?
    /// Hands Google's one-time server auth code to the backend.
    func connect(serverAuthCode: String) async throws -> CalendarConnection
    /// Stops adding swims. `removeCalendar` also deletes the Pool My Finger calendar.
    func disconnect(removeCalendar: Bool) async throws
    /// Busy times in the user's primary calendar. Nothing from it is stored.
    func busy(from: Date, to: Date) async throws -> [DateInterval]
}

struct APICalendarService: CalendarService {
    var client: APIClient = .appData

    func connection() async throws -> CalendarConnection? {
        do {
            return Self.connection(from: try await client.send(.calendarConnection))
        } catch APIError.http(404, _) {
            return nil
        }
    }

    func connect(serverAuthCode: String) async throws -> CalendarConnection {
        Self.connection(from: try await client.send(try .connectCalendar(code: serverAuthCode)))
    }

    func disconnect(removeCalendar: Bool) async throws {
        _ = try await client.send(.disconnectCalendar(removeCalendar: removeCalendar))
    }

    func busy(from: Date, to: Date) async throws -> [DateInterval] {
        try await client.send(.calendarBusy(from: from, to: to)).compactMap { dto in
            dto.end > dto.start ? DateInterval(start: dto.start, end: dto.end) : nil
        }
    }

    static func connection(from dto: CalendarConnectionDTO) -> CalendarConnection {
        CalendarConnection(
            accountEmail: dto.googleAccountEmail,
            status: dto.status == "needs_reconnect" ? .needsReconnect : .active
        )
    }
}
