//
//  Endpoint+UserData.swift
//  PMF
//
//  The signed-in swimmer's data that more than one feature reads: profile, logged swims,
//  planned swims and the weekly goal. The backend has no routes for these yet, so these
//  shapes are the FRONTEND'S PROPOSAL (docs/api-fixtures.md, "Proposed routes"). They follow
//  the catalog contract's conventions: snake_case keys, ISO 8601 timestamps with an offset,
//  plain "2026-11-22" dates, UUID ids for user rows, integer ids for catalog rows (pools,
//  slots). All of them need `Authorization: Bearer <token>`.
//

import Foundation

// MARK: Profile — GET /me/profile

nonisolated struct ProfileDTO: Decodable, Sendable, Equatable {
    let id: UUID
    let username: String
    let email: String
    let displayName: String?
    /// IANA time zone, e.g. "America/Toronto".
    let timezone: String
}

nonisolated extension Endpoint where Response == ProfileDTO {
    static var myProfile: Endpoint { Endpoint(.get, "me/profile") }
}

// MARK: Logged swims — GET /me/swims, PUT /me/swims/{id}, DELETE /me/swims/{id}

/// One logged swim (the app's `SwimSession`; CLAUDE.md section 8, item 4).
nonisolated struct SwimSessionDTO: Codable, Sendable, Equatable {
    var id: UUID
    var startedAt: Date
    /// nil when no pool was picked.
    var location: SwimLocationDTO?
    var poolLengthMetres: Int
    var notes: String?
    /// "manual" or "apple_health". The backend must refuse changes to anything but the
    /// strokes, pool and notes of an "apple_health" swim.
    var source: String
    /// The planned swim this log completes.
    var scheduledSwimId: UUID?
    /// The workout in the order it was swum.
    var items: [WorkoutItemDTO]
}

nonisolated struct SwimLocationDTO: Codable, Sendable, Equatable {
    /// "pool" (a catalog pool) or "other" (a pool not in the list).
    var kind: String
    /// The catalog pool id, for "pool".
    var poolId: Int?
    /// The pool's name, for "pool" (read convenience; the backend can fill it from pool_id).
    var poolName: String?
    /// The swimmer's free-text name, for "other" (optional).
    var name: String?
}

/// A workout step. "exercise" and "set" at the top level; "exercise" and "rest" inside a set.
nonisolated struct WorkoutItemDTO: Codable, Sendable, Equatable {
    /// "exercise", "set" or "rest".
    var type: String
    var id: UUID
    // exercise
    /// "front_crawl", "backstroke", "breaststroke", "butterfly", "kick", "pull", "drill", "mixed".
    var stroke: String?
    var metres: Int?
    var durationSeconds: Int?
    /// Rest after each repeat. Not used inside a set.
    var restSeconds: Int?
    var repeatCount: Int?
    // set
    var rounds: Int?
    // rest
    var seconds: Int?
    // set
    var items: [WorkoutItemDTO]?
}

nonisolated extension Endpoint where Response == [SwimSessionDTO] {
    static var mySwims: Endpoint { Endpoint(.get, "me/swims") }
}

nonisolated extension Endpoint where Response == SwimSessionDTO {
    /// Creates the swim, or replaces the one with the same id. Returns it as stored.
    static func saveSwim(_ swim: SwimSessionDTO) throws -> Endpoint {
        try .json(.put, "me/swims/\(swim.id.uuidString.lowercased())", body: swim)
    }
}

nonisolated extension Endpoint where Response == EmptyResponse {
    /// 204. A planned swim it completed counts as not logged again.
    static func deleteSwim(id: UUID) -> Endpoint {
        Endpoint(.delete, "me/swims/\(id.uuidString.lowercased())")
    }
}

// MARK: Planned swims — GET /me/planned-swims

/// One saved swim from the in-app calendar.
nonisolated struct ScheduledSwimDTO: Decodable, Sendable, Equatable {
    let id: UUID
    let poolId: Int
    let poolName: String
    /// The catalog slot it was planned from (stable id), when there is one.
    let slotId: Int?
    let startsAt: Date
    let endsAt: Date
    /// "planned" or "cancelled" (cancelled by the user).
    let status: String
    /// The paired Swim Buddy, if any.
    let swimmingWith: BuddySummaryDTO?
}

/// Who a planned swim is paired with: the buddy connection's id and the other user.
nonisolated struct BuddySummaryDTO: Decodable, Sendable, Equatable {
    let id: UUID
    let username: String
    let displayName: String?
}

nonisolated extension Endpoint where Response == [ScheduledSwimDTO] {
    static var myPlannedSwims: Endpoint { Endpoint(.get, "me/planned-swims") }
}

// MARK: Weekly goal — GET /me/goal, PUT /me/goal

nonisolated struct WeeklyGoalDTO: Codable, Sendable, Equatable {
    /// "swims", "metres" or "minutes" (per week).
    var kind: String
    var target: Int
}

/// {"goal": {...}} or {"goal": null} when the swimmer has none.
nonisolated struct GoalEnvelopeDTO: Decodable, Sendable, Equatable {
    let goal: WeeklyGoalDTO?
}

nonisolated extension Endpoint where Response == GoalEnvelopeDTO {
    static var myGoal: Endpoint { Endpoint(.get, "me/goal") }

    /// Replaces the current goal, whatever its kind.
    static func saveGoal(_ goal: WeeklyGoalDTO) throws -> Endpoint {
        try .json(.put, "me/goal", body: goal)
    }
}
