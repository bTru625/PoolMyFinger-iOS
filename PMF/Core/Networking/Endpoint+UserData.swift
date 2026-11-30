//
//  Endpoint+UserData.swift
//  PMF
//
//  The signed-in swimmer's data that more than one feature reads: profile, logged swims,
//  planned swims and the weekly goal. The backend has no routes for these yet, so these
//  shapes follow the draft contract (backend docs/contract/api-contract.md). They follow
//  the catalog contract's conventions: snake_case keys, ISO 8601 timestamps with an offset,
//  plain "2026-11-22" dates. Field names and ids follow the backend's tables (migrations of
//  2026-11-23): integer ids, except profiles and logged swims (UUIDs). `WireID` maps the
//  integer ids to the app's UUIDs. All of them need `Authorization: Bearer <token>`.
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

/// One logged swim (table `swim_session`; the app's `SwimSession`).
nonisolated struct SwimSessionDTO: Codable, Sendable, Equatable {
    /// Made by the app, so a swim logged offline keeps its id.
    var id: UUID
    var startedAt: Date
    /// A catalog pool, or the name of a pool not in the list, or neither.
    var poolId: Int?
    /// The catalog pool's name (read convenience; the backend fills it from pool_id).
    var poolName: String?
    var otherPoolName: String?
    var poolLengthMeters: Int
    var notes: String?
    /// Pre-filled from Apple Health. The backend must refuse changes to anything but the
    /// strokes, pool and notes of such a swim.
    var isHealthKit: Bool
    /// The planned swim this log completes.
    var scheduledSwimId: Int?
    /// The workout in the order it was swum (the backend stores the order as `position`).
    var items: [WorkoutItemDTO]
}

/// A workout step: "exercise" and "set" at the top level; "exercise" and "rest" inside a set
/// (tables `swim_exercise`, `swim_set`, `swim_set_rest`).
nonisolated struct WorkoutItemDTO: Codable, Sendable, Equatable {
    /// "exercise", "set" or "rest".
    var type: String
    /// The backend's id. nil for a step the app has just added; the backend assigns one.
    var id: Int?
    // exercise
    /// "front_crawl", "backstroke", "breaststroke", "butterfly", "kick", "pull", "drill", "mixed".
    var stroke: String?
    var distanceMeters: Int?
    var durationSeconds: Int?
    /// Rest after each repeat. Not used inside a set.
    var restAfterSeconds: Int?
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

/// One planned swim on one date (table `scheduled_swim`).
nonisolated struct ScheduledSwimDTO: Decodable, Sendable, Equatable {
    let id: Int
    let poolId: Int
    let poolName: String
    /// The catalog slot it was planned from.
    let slotId: Int
    let startsAt: Date
    let endsAt: Date
    /// "planned" or "cancelled" (cancelled by the user).
    let status: String
    /// 15, 60 or 120; nil for no reminder.
    let reminderMinutesBefore: Int?
    /// Set when the swim is one date of a weekly repeat.
    let seriesId: Int?
    /// Everyone else in the swim's group (computed by the backend from the group root).
    let swimmingWith: [SwimmingWithDTO]
    /// Shared by the parts of a swim across back-to-back sessions (contract draft,
    /// 2026-11-29); missing or null otherwise.
    let joinId: UUID?
}

/// Someone in a planned swim's group: the signed-in user's connection to them, if any.
nonisolated struct SwimmingWithDTO: Decodable, Sendable, Equatable {
    /// The `swim_buddy` connection to this person. nil when they joined through someone else
    /// and aren't the signed-in user's buddy.
    let swimBuddyId: Int?
    let username: String
    let displayName: String?
}

nonisolated extension Endpoint where Response == [ScheduledSwimDTO] {
    static var myPlannedSwims: Endpoint { Endpoint(.get, "me/planned-swims") }
}

// MARK: Weekly goal — GET /me/goal, PUT /me/goal

/// This week's goal row (table `goal`, one row per week).
nonisolated struct GoalDTO: Codable, Sendable, Equatable {
    /// The first day of the week, "2026-11-22".
    var weekStart: String
    /// "frequency" (swims), "distance_meters" or "time_mins".
    var type: String
    var goalValue: Int
    /// What the swimmer did that week, in the goal's unit; set when the week ends.
    var valueAchieved: Int?
}

/// {"goal": {...}} or {"goal": null} when the swimmer has none this week.
nonisolated struct GoalEnvelopeDTO: Decodable, Sendable, Equatable {
    let goal: GoalDTO?
}

/// PUT /me/goal body: replaces this week's goal; it carries over to later weeks.
nonisolated struct GoalSaveDTO: Encodable, Sendable, Equatable {
    var type: String
    var goalValue: Int
}

nonisolated extension Endpoint where Response == GoalEnvelopeDTO {
    static var myGoal: Endpoint { Endpoint(.get, "me/goal") }

    static func saveGoal(_ goal: GoalSaveDTO) throws -> Endpoint {
        try .json(.put, "me/goal", body: goal)
    }
}
