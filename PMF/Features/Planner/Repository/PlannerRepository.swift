//
//  PlannerRepository.swift
//  PMF
//
//  Everything Plan a swim reads and writes, through the backend's routes (contract sections 2
//  and 3). Served by the fixtures until the backend has them (`APIClient.appData`).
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

    /// `replacing`: the planned swim (or joined swim) this one replaces when editing; the
    /// backend deletes it in the same step, so its sessions are free.
    func planSwim(id: UUID, slotID: Int, startsAt: Date, endsAt: Date, replacing: UUID?) async throws -> ScheduledSwim
    /// A swim across back-to-back sessions on `date`, one planned swim per part.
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

    /// The contract's code, sent in `detail` by the fixtures and FastAPI for now.
    init?(_ error: Error) {
        guard case .http(_, let detail) = error as? APIError else { return nil }
        switch detail {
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
        CatalogMapping.pools(from: try await client.send(.pools), now: .now, calendar: calendar)
    }

    func fetchPoolVisits() async throws -> [PoolVisit] {
        try await client.send(.mySwims).compactMap { swim in
            swim.poolId.map { PoolVisit(poolID: CatalogMapping.appPoolID($0), date: swim.startedAt) }
        }
    }

    func fetchPlannedSwims() async throws -> [ScheduledSwim] {
        try await client.send(.myPlannedSwims).map { UserDataMapping.scheduledSwim(from: $0) }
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
        let body = PlanSwimBody(slotId: slotID, startsAt: startsAt, endsAt: endsAt,
                                replacesSwimId: replacing.map(PlannedSwimPath.id))
        return try await mapped {
            UserDataMapping.scheduledSwim(from: try await client.send(try .planSwim(id: id, body)))
        }
    }

    func planJoined(id: UUID, date: Date, parts: [PlanPart], replacing: UUID?) async throws -> [ScheduledSwim] {
        let body = PlanJoinedBody(
            parts: parts.map {
                PlanPartBody(
                    slotId: $0.slotID,
                    startsAt: PlanSwimRules.time($0.startMinutes, on: date, calendar: calendar),
                    endsAt: PlanSwimRules.time($0.endMinutes, on: date, calendar: calendar)
                )
            },
            replacesSwimId: replacing.map(PlannedSwimPath.id)
        )
        return try await mapped {
            try await client.send(try .planJoined(id: id, body)).map { UserDataMapping.scheduledSwim(from: $0) }
        }
    }

    func planSeries(id: UUID, firstDate: Date, parts: [PlanPart]) async throws -> [ScheduledSwim] {
        guard let first = parts.first else { return [] }
        let body = PlanSeriesBody(
            slotId: first.slotID,
            firstDate: WireFormat.dayString(firstDate, calendar: calendar),
            startTime: Self.timeText(first.startMinutes),
            endTime: Self.timeText(first.endMinutes),
            parts: parts.count > 1
                ? parts.map {
                    PlanSeriesPartBody(slotId: $0.slotID, startTime: Self.timeText($0.startMinutes),
                                       endTime: Self.timeText($0.endMinutes))
                }
                : nil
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
