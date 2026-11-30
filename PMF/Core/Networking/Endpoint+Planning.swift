//
//  Endpoint+Planning.swift
//  PMF
//
//  The routes Plan a swim (S5) and the Google Calendar settings (P6) use, from the backend's
//  contract (backend docs/contract/api-contract.md, sections 2 and 3):
//  - GET /pools/{id}/slots/{slot_id}/dates: the dates a slot can be planned on.
//  - PUT /me/planned-swims/{uuid} and PUT /me/planned-series/{uuid}: create (app-made ids).
//  - PATCH and DELETE /me/planned-swims/{id}: change the times, or cancel (deletes).
//  - /me/calendar/connection and GET /me/calendar/busy: the backend owns Google Calendar.
//
//  Until the user-data ids move to UUIDs (contract, section 1), planned swims still come back
//  with the integer ids of `ScheduledSwimDTO`; `plannedSwimPathID` sends whichever the app has.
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

/// The body of PUT /me/planned-swims/{uuid}.
nonisolated struct PlanSwimBody: Encodable, Sendable {
    let slotId: Int
    let startsAt: Date
    let endsAt: Date
    /// Contract draft (2026-11-29): the planned swim (or joined swim) this one replaces when
    /// editing. The backend deletes it in the same transaction, so its sessions are free.
    var replacesSwimId: String? = nil
}

/// One session's part of a joined swim.
nonisolated struct PlanPartBody: Encodable, Sendable {
    let slotId: Int
    let startsAt: Date
    let endsAt: Date
}

/// The body of PUT /me/planned-joins/{uuid} (contract draft, 2026-11-29): a swim across
/// back-to-back sessions at one pool on one date, one part per session, gaps of 15 minutes
/// or less.
nonisolated struct PlanJoinedBody: Encodable, Sendable {
    let parts: [PlanPartBody]
    var replacesSwimId: String? = nil
}

/// A session's part of a joined weekly repeat (wall-clock times).
nonisolated struct PlanSeriesPartBody: Encodable, Sendable {
    let slotId: Int
    let startTime: String
    let endTime: String
}

/// The body of PUT /me/planned-series/{uuid}: a weekly repeat from `first_date` until the
/// period ends (or the backend's horizon, 12 weeks).
nonisolated struct PlanSeriesBody: Encodable, Sendable {
    let slotId: Int
    /// "2026-12-01".
    let firstDate: String
    /// "17:00:00", Montréal wall clock.
    let startTime: String
    let endTime: String
    /// Contract draft (2026-11-29): a joined repeat, one part per session; the fields above
    /// then repeat the first part. A date where a part's session doesn't run keeps the parts
    /// that do, and the user gets a `joined_swim_shortened` notice.
    var parts: [PlanSeriesPartBody]? = nil
}

/// The body of PATCH /me/planned-swims/{id}.
nonisolated struct PlannedSwimTimesBody: Encodable, Sendable {
    let startsAt: Date
    let endsAt: Date
}

nonisolated enum PlannedSwimPath {
    /// The id to put in a planned swim's path: the backend's integer when the swim came from it,
    /// otherwise the UUID the app made.
    static func id(_ id: UUID) -> String {
        WireID.int(id, .scheduledSwim).map(String.init) ?? id.uuidString.lowercased()
    }
}

nonisolated extension Endpoint where Response == ScheduledSwimDTO {
    /// 201 with the swim. 422 `slot_not_on_date` / `session_cancelled` / `starts_in_past` /
    /// `slot_ended` / `slot_not_found`; 409 `already_planned`.
    static func planSwim(id: UUID, _ body: PlanSwimBody) throws -> Endpoint {
        try .json(.put, "me/planned-swims/\(id.uuidString.lowercased())", body: body)
    }

    static func updatePlannedSwim(id: UUID, _ body: PlannedSwimTimesBody) throws -> Endpoint {
        try .json(.patch, "me/planned-swims/\(PlannedSwimPath.id(id))", body: body)
    }
}

nonisolated extension Endpoint where Response == [ScheduledSwimDTO] {
    /// 201 with one swim per part, all with `join_id` = this uuid (contract draft).
    static func planJoined(id: UUID, _ body: PlanJoinedBody) throws -> Endpoint {
        try .json(.put, "me/planned-joins/\(id.uuidString.lowercased())", body: body)
    }

    /// 201 with one swim per date.
    static func planSeries(id: UUID, _ body: PlanSeriesBody) throws -> Endpoint {
        try .json(.put, "me/planned-series/\(id.uuidString.lowercased())", body: body)
    }
}

nonisolated extension Endpoint where Response == EmptyResponse {
    /// 204. Cancelling deletes the swim (no cancelled state); `scope=this` removes this date
    /// only, `scope=join` every part of a joined swim (contract draft).
    static func deletePlannedSwim(id: UUID, wholeJoin: Bool = false) -> Endpoint {
        Endpoint(.delete, "me/planned-swims/\(PlannedSwimPath.id(id))",
                 query: [URLQueryItem(name: "scope", value: wholeJoin ? "join" : "this")])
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
