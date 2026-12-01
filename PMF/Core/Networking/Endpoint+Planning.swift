//
//  Endpoint+Planning.swift
//  PMF
//
//  The routes Plan a swim (S5) and the Google Calendar settings (P6) use, from the backend's
//  contract (backend docs/contract/api-contract.md, sections 2 and 3):
//  - GET /pools/{id}/slots/{slot_id}/dates: the dates a slot can be planned on.
//  - PUT /me/planned-swims/{uuid} and PUT /me/planned-series/{uuid}: create (app-made ids);
//    a swim over back-to-back sessions is one swim with several `slot_ids`.
//  - PATCH and DELETE /me/planned-swims/{id}: change the times, or cancel (deletes).
//  - /me/calendar/connection and GET /me/calendar/busy: the backend owns Google Calendar.
//
//

import Foundation

// MARK: Plannable dates

nonisolated extension Endpoint where Response == [String] {
    /// "2026-12-01" dates the slot runs on, not cancelled, pool not closed, not past. Public.
    static func plannableDates(poolID: Int, slotID: Int, from: Date, to: Date, calendar: Calendar) -> Endpoint {
        Endpoint(
            .get, "pools/\(poolID)/slots/\(slotID)/dates",
            query: [
                URLQueryItem(name: "from", value: WireFormat.dayString(from, calendar: calendar)),
                URLQueryItem(name: "to", value: WireFormat.dayString(to, calendar: calendar)),
            ],
            requiresAuth: false
        )
    }
}

// MARK: Planned swims

/// The body of PUT /me/planned-swims/{uuid}: one swim over one session, or over back-to-back
/// sessions at one pool on one date (`slot_ids` in order; each next one starting 0 to 15
/// minutes after the previous one ends). The start sits in the first session, the end in the
/// last.
nonisolated struct PlanSwimBody: Encodable, Sendable {
    let slotIds: [Int]
    let startsAt: Date
    let endsAt: Date
}

/// The body of PUT /me/planned-series/{uuid}: a weekly repeat from `first_date` until the
/// period ends (or 12 weeks). Wall-clock times, Montréal.
nonisolated struct PlanSeriesBody: Encodable, Sendable {
    let slotIds: [Int]
    /// "2026-12-01".
    let firstDate: String
    /// "17:00:00".
    let startTime: String
    let endTime: String
}

/// The body of PATCH /me/planned-swims/{id}: the overall times only.
nonisolated struct PlannedSwimTimesBody: Encodable, Sendable {
    let startsAt: Date
    let endsAt: Date
}

nonisolated enum PlannedSwimPath {
    static func id(_ id: UUID) -> String { id.uuidString.lowercased() }
}

nonisolated extension Endpoint where Response == ScheduledSwimDTO {
    /// 201 with the swim (200 with the same swim when the same body is sent again).
    /// 422 `slot_not_on_date` / `session_cancelled` / `starts_in_past` / `slot_ended` /
    /// `slot_not_found` / `parts_not_joined`; 409 `already_planned`, `id_conflict`.
    static func planSwim(id: UUID, _ body: PlanSwimBody) throws -> Endpoint {
        try .json(.put, "me/planned-swims/\(PlannedSwimPath.id(id))", body: body)
    }

    static func updatePlannedSwim(id: UUID, _ body: PlannedSwimTimesBody) throws -> Endpoint {
        try .json(.patch, "me/planned-swims/\(PlannedSwimPath.id(id))", body: body)
    }
}

nonisolated extension Endpoint where Response == [ScheduledSwimDTO] {
    /// 201 with one swim per date.
    static func planSeries(id: UUID, _ body: PlanSeriesBody) throws -> Endpoint {
        try .json(.put, "me/planned-series/\(PlannedSwimPath.id(id))", body: body)
    }
}

/// Which dates a delete removes.
nonisolated enum PlannedSwimDeleteScope: String, Sendable {
    /// This date only.
    case this
    /// This date and every later one in its weekly repeat (ends the repeat).
    case future
}

nonisolated extension Endpoint where Response == EmptyResponse {
    /// 204. Cancelling deletes the swim (no cancelled state).
    static func deletePlannedSwim(id: UUID, scope: PlannedSwimDeleteScope = .this) -> Endpoint {
        Endpoint(.delete, "me/planned-swims/\(PlannedSwimPath.id(id))",
                 query: [URLQueryItem(name: "scope", value: scope.rawValue)])
    }
}

// MARK: Google Calendar

nonisolated struct CalendarConnectionDTO: Decodable, Sendable, Equatable {
    let googleAccountEmail: String
    /// "active" or "needs_reconnect".
    let status: String
    let connectedAt: Date
    let lastSyncedAt: Date?
}

nonisolated struct CalendarCodeBody: Encodable, Sendable {
    /// Google's one-time server auth code.
    let code: String
}

nonisolated struct BusyIntervalDTO: Decodable, Sendable, Equatable {
    let start: Date
    let end: Date
}

nonisolated extension Endpoint where Response == CalendarConnectionDTO {
    /// 404 `calendar_not_connected` when there is none.
    static var calendarConnection: Endpoint { Endpoint(.get, "me/calendar/connection") }

    /// 201. 422 `invalid_auth_code` or `missing_scopes`.
    static func connectCalendar(code: String) throws -> Endpoint {
        try .json(.post, "me/calendar/connection", body: CalendarCodeBody(code: code))
    }
}

nonisolated extension Endpoint where Response == EmptyResponse {
    /// 204. Stops adding swims; `remove_calendar` also deletes the Pool My Finger calendar.
    static func disconnectCalendar(removeCalendar: Bool) -> Endpoint {
        Endpoint(.delete, "me/calendar/connection",
                 query: [URLQueryItem(name: "remove_calendar", value: removeCalendar ? "true" : "false")])
    }
}

nonisolated extension Endpoint where Response == [BusyIntervalDTO] {
    /// The busy times of the user's primary calendar (at most 12 weeks). 409 when not
    /// connected or needing a reconnect; 503 `calendar_unavailable` when Google doesn't answer.
    static func calendarBusy(from: Date, to: Date) -> Endpoint {
        let format = ISO8601DateFormatter()
        return Endpoint(.get, "me/calendar/busy", query: [
            URLQueryItem(name: "from", value: format.string(from: from)),
            URLQueryItem(name: "to", value: format.string(from: to)),
        ])
    }
}

nonisolated extension Endpoint where Response == EmptyResponse {
    /// 204. Called when the app opens: the backend checks the user's Pool My Finger calendar
    /// for events they deleted or moved, and anything it finds arrives as notifications.
    /// 409 `calendar_not_connected` / `calendar_needs_reconnect`.
    static var syncCalendar: Endpoint { Endpoint(.post, "me/calendar/sync") }
}

nonisolated extension Endpoint where Response == ScheduledSwimDTO {
    /// Writes the swim's event again at the swim's time (calendar notices: "Put it back").
    static func restoreCalendarEvent(swimID: UUID) -> Endpoint {
        Endpoint(.post, "me/planned-swims/\(PlannedSwimPath.id(swimID))/calendar/restore")
    }

    /// Keeps the swim without an event (calendar notices: "Keep it off my calendar").
    static func dismissCalendarEvent(swimID: UUID) -> Endpoint {
        Endpoint(.post, "me/planned-swims/\(PlannedSwimPath.id(swimID))/calendar/dismiss")
    }
}
