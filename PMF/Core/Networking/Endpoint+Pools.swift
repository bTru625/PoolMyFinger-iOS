//
//  Endpoint+Pools.swift
//  PMF
//
//  GET /pools and GET /pools/{id}: the public pool catalog, exactly as the backend's draft
//  contract describes it (backend docs/contract/api-contract.md, section 3: Catalog). Public, so
//  guests can browse. The DTOs mirror the JSON field for field; `CatalogMapping` turns them
//  into the app's `Pool`. Fields that are a fixed set of values in the contract ("access",
//  "audience" ...) stay strings here, so a new value from the backend doesn't fail the whole
//  decode; the mapping decides what to do with values it doesn't know.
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
    let openingHours: [OpeningHoursDTO]
    let periods: [SwimPeriodDTO]
    let notes: [PoolNoteDTO]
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

nonisolated struct OpeningHoursDTO: Decodable, Sendable, Equatable {
    /// "sunday" ... "saturday", or nil for every day.
    let weekday: String?
    /// "06:00:00".
    let opens: String
    let closes: String
    /// "2026-11-23", or nil when open-ended.
    let validFrom: String?
    let validUntil: String?
    /// The 00:00/00:00 closed-range marker.
    let isClosed: Bool
}

nonisolated struct SwimPeriodDTO: Decodable, Sendable, Equatable {
    let id: Int
    /// e.g. "Open swim" (raw page text).
    let activity: String
    let label: String
    /// "2026-09-12".
    let validFrom: String
    let validUntil: String?
    let slots: [SwimSlotDTO]
}

nonisolated struct SwimSlotDTO: Decodable, Sendable, Equatable {
    /// Stable across imports; planned swims point at it.
    let id: Int
    let weekday: String
    /// "17:00:00", Montréal wall clock.
    let startTime: String
    let endTime: String
    /// "everyone", "adults", "families", "children", "lane_swimming", "seniors" or "other".
    let audience: String
    /// The page's own heading.
    let audienceLabel: String
    let minAge: Int?
    let maxAge: Int?
    let isCancelled: Bool
    /// The one date the cancellation applies to (computed by the backend).
    let cancelledOn: String?
    let laneCount: Int?
    /// "page" or "llm".
    let source: String
    /// The City's sentence about something that may affect this slot.
    let notice: String?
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

nonisolated extension Endpoint where Response == [PoolDTO] {
    /// The whole catalog in one response, ordered by name.
    static var pools: Endpoint { Endpoint(.get, "pools", requiresAuth: false) }
}

nonisolated extension Endpoint where Response == PoolDTO {
    /// One pool, same shape. 404 when the id is unknown.
    static func pool(id: Int) -> Endpoint { Endpoint(.get, "pools/\(id)", requiresAuth: false) }
}
