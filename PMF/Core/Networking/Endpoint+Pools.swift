//
//  Endpoint+Pools.swift
//  PMF
//
//  The public pool catalog (backend docs/contract/api-contract.md, section 3, "Catalog";
//  docs/contract/openapi.json is the exact reference). Public, so guests can browse.
//  - GET /pools?days=7: every pool with its next 7 dated days (`PoolDTO`).
//  - GET /pools/{id}: one pool with its 7 days, plus opening hours, periods, notes and the
//    announced changes after the week (`PoolDetailDTO`).
//  The schedule comes as dated days worked out by the backend: the app displays them and
//  never works out weekdays, periods, cancellations or closures itself. Fields that are a
//  fixed set of values ("access", "audience", "state" ...) stay strings here, so a new value
//  from the backend doesn't fail the whole decode; `CatalogMapping` decides what to do with
//  values it doesn't know.
//

import Foundation

nonisolated struct PoolDTO: Decodable, Sendable, Equatable {
    let id: Int
    /// montreal.ca slug, stable.
    let sourceId: String
    let name: String
    /// The City page (the app links to it).
    let sourceUrl: String
    let region: RegionDTO
    let poolType: PoolTypeDTO
    let streetAddress: String
    let postalCode: String?
    let latitude: Double
    let longitude: Double
    let phone: String?
    /// "free", "paid" or "unknown".
    let access: String
    let feesNote: String?
    let externalScheduleUrl: String?
    let closure: ClosureDTO?
    /// Last successful check (drives the 5-day stale rule).
    let lastVerifiedAt: Date
    /// One entry per date from today (Montréal time), as many as `?days` asked for.
    let days: [PoolDayDTO]
}

/// GET /pools/{id}: the pool (with its next 7 days) plus what pool detail and Plan a swim need.
nonisolated struct PoolDetailDTO: Decodable, Sendable, Equatable {
    let pool: PoolDTO
    let openingHours: [OpeningHoursDTO]
    /// The periods covering the next 7 days (the weekly rule and when it ends).
    let periods: [SwimPeriodDTO]
    let notes: [PoolNoteDTO]
    /// Closures and changes the City announced for dates after the 7 days, soonest first.
    let upcoming: [UpcomingDTO]

    private enum CodingKeys: String, CodingKey {
        case openingHours, periods, notes, upcoming
    }

    init(from decoder: Decoder) throws {
        pool = try PoolDTO(from: decoder)
        let container = try decoder.container(keyedBy: CodingKeys.self)
        openingHours = try container.decode([OpeningHoursDTO].self, forKey: .openingHours)
        periods = try container.decode([SwimPeriodDTO].self, forKey: .periods)
        notes = try container.decode([PoolNoteDTO].self, forKey: .notes)
        upcoming = try container.decode([UpcomingDTO].self, forKey: .upcoming)
    }
}

nonisolated struct RegionDTO: Decodable, Sendable, Equatable {
    let id: Int
    let code: String
    /// The City's official borough name, never shortened by the backend.
    let name: String
}

nonisolated struct PoolTypeDTO: Decodable, Sendable, Equatable {
    /// "PISI" (indoor) or "PIEX" (outdoor).
    let code: String
    let name: String
}

nonisolated struct ClosureDTO: Decodable, Sendable, Equatable {
    let notice: String
    /// "page_alert" or "description".
    let source: String
}

/// One date's free swim at a pool.
nonisolated struct PoolDayDTO: Decodable, Sendable, Equatable {
    /// "2026-12-01".
    let date: String
    /// "monday" ... "sunday".
    let weekday: String
    /// The pool is closed all day (no sessions then); the reason is in `notice`.
    let closed: Bool
    let notice: String?
    /// Every free-swim session that date, cancelled ones included.
    let sessions: [SessionDTO]
}

/// One free-swim session on a date.
nonisolated struct SessionDTO: Decodable, Sendable, Equatable {
    /// The weekly slot it comes from (stable; planned swims point at it).
    let slotId: Int
    /// "17:00:00", Montréal wall clock on that date (the new times when `changed`).
    let startTime: String
    let endTime: String
    /// "everyone", "adults", "families", "children", "seniors" or "other".
    let audience: String
    /// "yes", "no" or "unknown".
    let lanes: String
    let audienceLabel: String
    let minAge: Int?
    let maxAge: Int?
    let laneCount: Int?
    /// "on", "cancelled", "pool_closed", "partial_closure" or "changed".
    let state: String
    /// The City's sentence about it.
    let notice: String?
    let originalStartTime: String?
    let originalEndTime: String?
    /// "page" or "llm".
    let source: String
}

nonisolated struct OpeningHoursDTO: Decodable, Sendable, Equatable {
    /// "monday" ... "sunday", or nil for every day.
    let weekday: String?
    /// "06:00:00".
    let opens: String
    let closes: String
    let validFrom: String?
    let validUntil: String?
    let isClosed: Bool
}

nonisolated struct SwimPeriodDTO: Decodable, Sendable, Equatable {
    let id: Int
    let activity: String
    let label: String
    let validFrom: String
    let validUntil: String?
    let slots: [SwimSlotDTO]
}

/// The weekly rule only: its dates and cancellations are in `days`.
nonisolated struct SwimSlotDTO: Decodable, Sendable, Equatable {
    let id: Int
    let weekday: String
    let startTime: String
    let endTime: String
    let audience: String
    let lanes: String
    let audienceLabel: String
    let minAge: Int?
    let maxAge: Int?
    let laneCount: Int?
}

nonisolated struct PoolNoteDTO: Decodable, Sendable, Equatable {
    let id: Int
    /// "closure", "partial_closure", "lanes", "access", "hours" or "general".
    let kind: String
    let text: String
    let language: String
    let possiblyStale: Bool
    let needsReview: Bool
}

/// A closure or change announced for a date after the 7 days.
nonisolated struct UpcomingDTO: Decodable, Sendable, Equatable {
    let date: String
    /// The same words as a session's `state`.
    let state: String
    let notice: String
}

nonisolated extension Endpoint where Response == [PoolDTO] {
    /// The whole catalog in one response, ordered by name, with `days` dated days per pool.
    /// The Swim Times list always asks for 7 (contract, 2026-11-27).
    static func pools(days: Int = 7) -> Endpoint {
        Endpoint(.get, "pools", query: [URLQueryItem(name: "days", value: String(days))], requiresAuth: false)
    }
}

nonisolated extension Endpoint where Response == PoolDetailDTO {
    /// One pool. 404 when the id is unknown.
    static func pool(id: Int) -> Endpoint { Endpoint(.get, "pools/\(id)", requiresAuth: false) }
}
