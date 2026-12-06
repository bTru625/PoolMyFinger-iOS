//
//  PlannerRepository.swift
//  PMF
//
//  Everything Plan a swim reads and writes, through the backend's routes (contract sections 2
//  and 3).
//

import Foundation

protocol PlannerRepository: Sendable {
    func fetchPools() async throws -> [Pool]
    /// The pools and days of the user's logged swims, for "Recent Pools".
    func fetchPoolVisits() async throws -> [PoolVisit]
    func fetchPlannedSwims() async throws -> [ScheduledSwim]
    /// The days (start of day) the slot can be planned on, from `from` to `to`.
    func fetchPlannableDates(poolID: UUID, slotID: Int, from: Date, to: Date) async throws -> [Date]
    func fetchCalendarConnection() async throws -> CalendarConnection?
    func fetchBusy(from: Date, to: Date) async throws -> [DateInterval]

    /// `replacing`: the planned swim this one replaces when editing (deleted once the new one
    /// is saved).
    func planSwim(id: UUID, slotID: Int, startsAt: Date, endsAt: Date, replacing: UUID?) async throws -> ScheduledSwim
    /// A swim across back-to-back sessions on `date`: one planned swim with a part per session.
    func planJoined(id: UUID, date: Date, parts: [PlanPart], replacing: UUID?) async throws -> [ScheduledSwim]
    /// A weekly repeat; more than one part makes it a joined repeat.
    func planSeries(id: UUID, firstDate: Date, parts: [PlanPart]) async throws -> [ScheduledSwim]
    func updateSwim(id: UUID, startsAt: Date, endsAt: Date) async throws -> ScheduledSwim
    func deleteSwim(id: UUID) async throws
}

/// Why the backend refused a plan. The sheet shouldn't offer these plans in the first place
/// (contract: the codes are a safety net), so they mostly mean the data changed meanwhile.
enum PlanSwimError: Error, Equatable {
    case alreadyPlanned
    case notOnThatDate
    case sessionCancelled
    case startsInPast
    case slotGone
    case notJoined

    var message: String {
        switch self {
        case .alreadyPlanned: "You already have a swim planned in this session."
        case .notOnThatDate: "That free swim doesn't run on this date anymore."
        case .sessionCancelled: "The City cancelled this session."
        case .startsInPast: "That time has already passed."
        case .slotGone: "That free swim is no longer on the schedule."
        case .notJoined: "These sessions can't be joined into one swim anymore."
        }
    }

    /// The contract's error code (the backend's envelope).
    init?(_ error: Error) {
        guard let code = (error as? APIError)?.code else { return nil }
        switch code {
        case "already_planned": self = .alreadyPlanned
        case "slot_not_on_date": self = .notOnThatDate
        case "session_cancelled": self = .sessionCancelled
        case "starts_in_past": self = .startsInPast
        case "slot_not_found", "slot_ended": self = .slotGone
        case "parts_not_joined": self = .notJoined
        default: return nil
        }
    }
}

struct APIPlannerRepository: PlannerRepository {
    var client: APIClient = .appData
    var calendarService: CalendarService = APICalendarService()
    var calendar: Calendar = .current

    func fetchPools() async throws -> [Pool] {
        // The saved schedules when offline (ResponseCache), shared with Swim Times.
        CatalogMapping.pools(from: try await client.sendCached(.pools()).value, now: .now, calendar: calendar)
    }

    func fetchPoolVisits() async throws -> [PoolVisit] {
        try await client.sendAll { .mySwims(cursor: $0) }.compactMap { swim in
            swim.poolId.map { PoolVisit(poolID: CatalogMapping.appPoolID($0), date: swim.startedAt) }
        }
    }

    func fetchPlannedSwims() async throws -> [ScheduledSwim] {
        try await client.sendAll { .myPlannedSwims(cursor: $0) }.map { UserDataMapping.scheduledSwim(from: $0) }
    }

    func fetchPlannableDates(poolID: UUID, slotID: Int, from: Date, to: Date) async throws -> [Date] {
        guard let backendPoolID = CatalogMapping.backendPoolID(poolID) else { return [] }
        let texts = try await client.send(
            .plannableDates(poolID: backendPoolID, slotID: slotID, from: from, to: to, calendar: calendar)
        )
        return texts.compactMap { WireFormat.day($0, calendar: calendar) }
    }

    func fetchCalendarConnection() async throws -> CalendarConnection? {
        try await calendarService.connection()
    }

    func fetchBusy(from: Date, to: Date) async throws -> [DateInterval] {
        try await calendarService.busy(from: from, to: to)
    }

    func planSwim(id: UUID, slotID: Int, startsAt: Date, endsAt: Date, replacing: UUID?) async throws -> ScheduledSwim {
        let body = PlanSwimBody(slotIds: [slotID], startsAt: startsAt, endsAt: endsAt)
        return try await mapped {
            try await replacingSwim(replacing) {
                UserDataMapping.scheduledSwim(from: try await client.send(try .planSwim(id: id, body)))
            }
        }
    }

    /// One planned swim over every part's session (the contract's `slot_ids`), from the first
    /// part's start to the last part's end.
    func planJoined(id: UUID, date: Date, parts: [PlanPart], replacing: UUID?) async throws -> [ScheduledSwim] {
        guard let first = parts.first, let last = parts.last else { return [] }
        let body = PlanSwimBody(
            slotIds: parts.map(\.slotID),
            startsAt: PlanSwimRules.time(first.startMinutes, on: date, calendar: calendar),
            endsAt: PlanSwimRules.time(last.endMinutes, on: date, calendar: calendar)
        )
        return try await mapped {
            try await replacingSwim(replacing) {
                [UserDataMapping.scheduledSwim(from: try await client.send(try .planSwim(id: id, body)))]
            }
        }
    }

    func planSeries(id: UUID, firstDate: Date, parts: [PlanPart]) async throws -> [ScheduledSwim] {
        guard let first = parts.first, let last = parts.last else { return [] }
        let body = PlanSeriesBody(
            slotIds: parts.map(\.slotID),
            firstDate: WireFormat.dayString(firstDate, calendar: calendar),
            startTime: Self.timeText(first.startMinutes),
            endTime: Self.timeText(last.endMinutes)
        )
        return try await mapped {
            try await client.send(try .planSeries(id: id, body)).map { UserDataMapping.scheduledSwim(from: $0) }
        }
    }

    func updateSwim(id: UUID, startsAt: Date, endsAt: Date) async throws -> ScheduledSwim {
        try await mapped {
            UserDataMapping.scheduledSwim(from: try await client.send(
                try .updatePlannedSwim(id: id, PlannedSwimTimesBody(startsAt: startsAt, endsAt: endsAt))
            ))
        }
    }

    func deleteSwim(id: UUID) async throws {
        _ = try await client.send(.deletePlannedSwim(id: id))
    }

    /// Editing a swim onto other sessions: the backend has no single "replace" step, so the
    /// new swim is planned first and the old one deleted after, keeping the old one if the new
    /// plan is refused. When the new plan clashes with the old swim's own session
    /// (`already_planned`), the old swim is deleted first and the plan sent again.
    private func replacingSwim<T>(_ old: UUID?, plan: () async throws -> T) async throws -> T {
        guard let old else { return try await plan() }
        do {
            let result = try await plan()
            _ = try await client.send(.deletePlannedSwim(id: old))
            return result
        } catch let error as APIError where error.code == "already_planned" {
            _ = try await client.send(.deletePlannedSwim(id: old))
            return try await plan()
        }
    }

    /// 1025 → "17:05:00".
    static func timeText(_ minutes: Int) -> String {
        String(format: "%02ld:%02ld:00", minutes / 60, minutes % 60)
    }

    /// Turns the backend's refusal codes into `PlanSwimError`.
    private func mapped<T>(_ work: () async throws -> T) async throws -> T {
        do {
            return try await work()
        } catch {
            throw PlanSwimError(error) ?? error
        }
    }
}
