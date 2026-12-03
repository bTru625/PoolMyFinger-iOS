//
//  Endpoint+UserData.swift
//  PMF
//
//  The signed-in swimmer's data that more than one feature reads: profile, logged swims,
//  planned swims and the weekly goal. Shapes follow the reviewed contract (backend
//  docs/contract/api-contract.md, section 3; docs/contract/openapi.json is the exact
//  reference): snake_case keys, RFC 3339 timestamps, "2026-11-22" dates, and UUID ids for
//  every user-owned row (the app makes the ids of rows it creates). Read-only fields are only
//  on the response types. All of them need `Authorization: Bearer <token>`.
//

import Foundation

// MARK: Profile — GET /me/profile

nonisolated struct ProfileDTO: Decodable, Sendable, Equatable {
    let id: UUID
    let username: String
    /// From the sign-in token; may be missing.
    let email: String?
    let displayName: String?
    /// IANA time zone, e.g. "America/Toronto".
    let timezone: String
    let createdAt: Date?
    /// Phase 2 leaderboard opt-ins (false by default; optional so older answers still decode).
    let onLeaderboards: Bool?
    let onPublicLeaderboard: Bool?
}

nonisolated extension Endpoint where Response == ProfileDTO {
    /// 404 `profile_missing` while onboarding hasn't created the profile yet.
    static var myProfile: Endpoint { Endpoint(.get, "me/profile") }
}

// MARK: Logged swims — GET /me/swims, PUT /me/swims/{id}, DELETE /me/swims/{id}

/// One logged swim as the backend returns it (`SwimOut`).
nonisolated struct SwimSessionDTO: Decodable, Sendable, Equatable {
    var id: UUID
    var startedAt: Date
    var poolId: Int?
    /// Read only: filled from `pool_id`.
    var poolName: String?
    var otherPoolName: String?
    var poolLengthMeters: Int
    var notes: String?
    /// Read only: only the Apple Health import (Phase 2) sets it.
    var isHealthKit: Bool
    /// The planned swim this log completes.
    var scheduledSwimId: UUID?
    var workout: WorkoutDTO
    /// Read only: worked out by the backend (rest counts toward time).
    var totalMeters: Int
    var totalSeconds: Int
    var updatedAt: Date?
}

/// The body of PUT /me/swims/{uuid} (`SwimIn`). The id is in the path.
nonisolated struct SwimSaveDTO: Encodable, Sendable, Equatable {
    var startedAt: Date
    var poolId: Int?
    var otherPoolName: String?
    var poolLengthMeters: Int
    var notes: String?
    var scheduledSwimId: UUID?
    var workout: WorkoutDTO
}

/// `{"version": 1, "items": [...]}`; no workout is an empty list, never null.
nonisolated struct WorkoutDTO: Codable, Sendable, Equatable {
    var version: Int = 1
    var items: [WorkoutItemDTO]
}

/// A workout step, told apart by `type`: "exercise", "rest" or "set" at the top level;
/// "exercise" and "rest" inside a set. Keys a step doesn't have are left out when saving
/// (the backend refuses unknown or misplaced keys, such as `rest_after_seconds` in a set).
nonisolated struct WorkoutItemDTO: Codable, Sendable, Equatable {
    var type: String
    /// Made by the app, unique within the swim.
    var id: UUID
    // exercise
    /// "front_crawl", "backstroke", "breaststroke", "butterfly", "kick", "pull", "drill", "mixed".
    var stroke: String?
    var distanceMeters: Int?
    var durationSeconds: Int?
    var repeatCount: Int?
    /// Rest after each repeat. Only on a top-level exercise.
    var restAfterSeconds: Int?
    // set
    var rounds: Int?
    var items: [WorkoutItemDTO]?
    // rest
    var seconds: Int?
}

nonisolated extension Endpoint where Response == Page<SwimSessionDTO> {
    /// Newest first, one page.
    static func mySwims(cursor: String? = nil) -> Endpoint { Endpoint(.get, "me/swims").cursor(cursor) }
}

nonisolated extension Endpoint where Response == SwimSessionDTO {
    /// 201 when created, 200 when replaced (the whole workout). 409 `health_swim_locked`,
    /// `planned_swim_already_logged`; 422 for a workout outside the limits.
    static func saveSwim(id: UUID, _ swim: SwimSaveDTO) throws -> Endpoint {
        try .json(.put, "me/swims/\(id.uuidString.lowercased())", body: swim)
    }
}

nonisolated extension Endpoint where Response == EmptyResponse {
    /// 204, also when it's already gone. A planned swim it completed counts as not logged again.
    static func deleteSwim(id: UUID) -> Endpoint {
        Endpoint(.delete, "me/swims/\(id.uuidString.lowercased())")
    }
}

// MARK: Planned swims — GET /me/planned-swims

/// One planned swim (`PlannedSwim`). A swim over back-to-back sessions is one swim with
/// one part per session.
nonisolated struct ScheduledSwimDTO: Decodable, Sendable, Equatable {
    let id: UUID
    let parts: [SwimPartDTO]
    let poolId: Int
    let poolName: String
    let startsAt: Date
    let endsAt: Date
    /// Set when the swim is one date of a weekly repeat.
    let seriesId: UUID?
    /// Everyone else in the swim's group.
    let swimmingWith: [SwimmingWithDTO]
    /// Computed by the backend from the current catalog.
    let scheduleStatus: ScheduleStatusDTO
    /// "none", "pending", "synced", "removed_by_user" or "moved_by_user".
    let calendarState: String
}

nonisolated struct SwimPartDTO: Decodable, Sendable, Equatable {
    let slotId: Int
    let position: Int
    let audience: String
    let scheduleStatus: ScheduleStatusDTO
}

nonisolated struct ScheduleStatusDTO: Decodable, Sendable, Equatable {
    /// "on", "cancelled", "removed", "pool_closed", "partial_closure", "changed" or "shortened".
    let state: String
    /// The City's sentence.
    let message: String?
    /// When the City's page was last checked.
    let checkedAt: Date
}

/// Someone in a planned swim's group.
nonisolated struct SwimmingWithDTO: Decodable, Sendable, Equatable {
    /// The signed-in user's connection to them; nil when they aren't the user's buddy.
    let swimBuddyId: UUID?
    let username: String
    let displayName: String?
}

nonisolated extension Endpoint where Response == Page<ScheduledSwimDTO> {
    static func myPlannedSwims(cursor: String? = nil) -> Endpoint {
        Endpoint(.get, "me/planned-swims").cursor(cursor)
    }
}

// MARK: Weekly goal — GET /me/goal, PUT /me/goal, GET /me/goals

/// One goal row (goals are a history of changes; a change applies from next Monday, a
/// first goal at once).
nonisolated struct GoalDTO: Codable, Sendable, Equatable {
    var id: UUID
    /// "frequency" (swims), "distance_meters", "time_mins" or "no_goal".
    var type: String
    /// nil only for "no_goal".
    var goalValue: Int?
    /// The Monday it applies from.
    var effectiveAt: String?
    var createdAt: Date?
}

/// GET /me/goal.
nonisolated struct CurrentGoalDTO: Decodable, Sendable, Equatable {
    /// The goal in effect this week; nil when there is none (or under "no_goal").
    let goal: GoalDTO?
    /// A change saved for next Monday, if any.
    let nextGoal: GoalDTO?
    /// This week's Monday.
    let weekStart: String
    /// This week's progress in the current goal's unit (0 when nothing yet).
    let valueAchieved: Int
}

/// PUT /me/goal body. A retry with the same `id` changes nothing.
nonisolated struct GoalSaveDTO: Encodable, Sendable, Equatable {
    var id: UUID
    var type: String
    var goalValue: Int?
}

/// One past week, from GET /me/goals.
nonisolated struct GoalWeekDTO: Decodable, Sendable, Equatable {
    let weekStart: String
    let goal: GoalDTO?
    let valueAchieved: Int?
}

nonisolated extension Endpoint where Response == CurrentGoalDTO {
    static var myGoal: Endpoint { Endpoint(.get, "me/goal") }
}

nonisolated extension Endpoint where Response == GoalDTO {
    static func saveGoal(_ goal: GoalSaveDTO) throws -> Endpoint {
        try .json(.put, "me/goal", body: goal)
    }
}

nonisolated extension Endpoint where Response == [GoalWeekDTO] {
    /// The completed weeks before this one, from C.Flo's weekly rows.
    static func myGoalWeeks(weeks: Int = 12) -> Endpoint {
        Endpoint(.get, "me/goals", query: [URLQueryItem(name: "weeks", value: String(weeks))])
    }
}

// MARK: Account — PATCH /me/profile, DELETE /me

/// PATCH /me/profile body: only what changes (nil keys are left out).
nonisolated struct ProfilePatchDTO: Encodable, Sendable, Equatable {
    var username: String?
    var displayName: String?
    var timezone: String?
    /// The Swim Buddies leaderboard opt-in (Phase 2).
    var onLeaderboards: Bool?
    /// The public leaderboard opt-in (Phase 2).
    var onPublicLeaderboard: Bool?
}

nonisolated extension Endpoint where Response == ProfileDTO {
    /// 409 `username_taken`.
    static func updateMyProfile(_ patch: ProfilePatchDTO) throws -> Endpoint {
        try .json(.patch, "me/profile", body: patch)
    }
}

nonisolated extension Endpoint where Response == EmptyResponse {
    /// 204. Deletes the account and every row of the user's data, immediately (the backend
    /// revokes the Google Calendar connection first).
    static var deleteMyAccount: Endpoint { Endpoint(.delete, "me") }
}
