//
//  Endpoint+HealthWorkouts.swift
//  PMF
//
//  PUT /me/health-workouts/{healthkit_uuid}: imports one Apple Health workout recorded by a
//  device as a locked swim log (backend docs/contract/api-contract.md, "Apple Health and
//  leaderboards"). Only the workout's id, start, end and distance are sent.
//

import Foundation

/// The body. `swim_id` is the id the app makes for the swim log the import creates.
nonisolated struct HealthWorkoutSaveDTO: Encodable, Sendable, Equatable {
    var swimId: UUID
    var startedAt: Date
    var endedAt: Date
    var distanceMeters: Int
}

/// The Apple Health swim the workout became (`HealthWorkout`).
nonisolated struct HealthWorkoutDTO: Decodable, Sendable, Equatable {
    let healthkitUuid: UUID
    /// The new swim's id, or the swim already imported for this workout.
    let swimId: UUID
    let startedAt: Date
    let endedAt: Date
    let distanceMeters: Int
}

nonisolated extension Endpoint where Response == HealthWorkoutDTO {
    /// 201 when imported; 200 with its swim when this workout was imported before (nothing
    /// changes). 409 `id_conflict` when `swim_id` is already used; 422 for impossible times.
    static func importHealthWorkout(id: UUID, _ body: HealthWorkoutSaveDTO) throws -> Endpoint {
        try .json(.put, "me/health-workouts/\(id.uuidString.lowercased())", body: body)
    }
}
