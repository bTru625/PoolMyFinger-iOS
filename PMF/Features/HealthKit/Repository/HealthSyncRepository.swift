//
//  HealthSyncRepository.swift
//  PMF
//
//  What the Apple Health sync reads and writes on the backend. Uses the shared user-data
//  routes in Core (logged swims, planned swims, the profile), so this feature doesn't import
//  My Swims or Profile.
//

import Foundation

protocol HealthSyncRepository: Sendable {
    func fetchSessions() async throws -> [SwimSession]
    func fetchPlannedSwims() async throws -> [ScheduledSwim]
    /// Imports a device-recorded workout. Returns the swim's id: `swimID` when it was created,
    /// or the swim already imported for this workout.
    func importWorkout(_ swim: AppleHealthSwim, swimID: UUID) async throws -> UUID
    /// Adds a logged swim, or replaces the one with the same id.
    func saveSession(_ session: SwimSession) async throws
    func deleteSession(id: UUID) async throws
    /// Turns the two leaderboard opt-ins on or off (PATCH /me/profile).
    func setLeaderboards(buddies: Bool, publicBoard: Bool) async throws
}

struct APIHealthSyncRepository: HealthSyncRepository {
    var client: APIClient = .appData

    func fetchSessions() async throws -> [SwimSession] {
        try await client.sendAll { .mySwims(cursor: $0) }.map { UserDataMapping.session(from: $0) }
    }

    func fetchPlannedSwims() async throws -> [ScheduledSwim] {
        try await client.sendAll { .myPlannedSwims(cursor: $0) }.map { UserDataMapping.scheduledSwim(from: $0) }
    }

    func importWorkout(_ swim: AppleHealthSwim, swimID: UUID) async throws -> UUID {
        let body = HealthWorkoutSaveDTO(
            swimId: swimID,
            startedAt: swim.start,
            endedAt: swim.end,
            distanceMeters: HealthSyncRules.metres(of: swim)
        )
        return try await client.send(.importHealthWorkout(id: swim.id, body)).swimId
    }

    func saveSession(_ session: SwimSession) async throws {
        let endpoint = try Endpoint<SwimSessionDTO>.saveSwim(id: session.id, UserDataMapping.saveDTO(from: session))
        _ = try await client.send(endpoint)
    }

    func deleteSession(id: UUID) async throws {
        _ = try await client.send(Endpoint<EmptyResponse>.deleteSwim(id: id))
    }

    func setLeaderboards(buddies: Bool, publicBoard: Bool) async throws {
        let patch = ProfilePatchDTO(onLeaderboards: buddies, onPublicLeaderboard: publicBoard)
        _ = try await client.send(try .updateMyProfile(patch))
    }
}
