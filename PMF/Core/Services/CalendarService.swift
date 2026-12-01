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
    /// Asks the backend to check the calendar for events the user deleted or moved (when
    /// the app opens). Does nothing without a connection.
    func sync() async throws
    /// Writes a swim's event again ("Put it back").
    func restoreEvent(swimID: UUID) async throws
    /// Keeps a swim without an event ("Keep it off my calendar").
    func dismissEvent(swimID: UUID) async throws
}

extension CalendarService {
    func sync() async throws {}
    func restoreEvent(swimID: UUID) async throws {}
    func dismissEvent(swimID: UUID) async throws {}
}

struct APICalendarService: CalendarService {
    var client: APIClient = .appData

    func connection() async throws -> CalendarConnection? {
        do {
            return Self.connection(from: try await client.send(.calendarConnection))
        } catch APIError.http(404, _, _) {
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

    func sync() async throws {
        do {
            _ = try await client.send(.syncCalendar)
        } catch let error as APIError where error.code == "calendar_not_connected" {
            // Nothing to check.
        }
    }

    func restoreEvent(swimID: UUID) async throws {
        _ = try await client.send(.restoreCalendarEvent(swimID: swimID))
    }

    func dismissEvent(swimID: UUID) async throws {
        _ = try await client.send(.dismissCalendarEvent(swimID: swimID))
    }

    static func connection(from dto: CalendarConnectionDTO) -> CalendarConnection {
        CalendarConnection(
            accountEmail: dto.googleAccountEmail,
            status: dto.status == "needs_reconnect" ? .needsReconnect : .active
        )
    }
}
