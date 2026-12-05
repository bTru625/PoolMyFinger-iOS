//
//  MySwimsRepository.swift
//  PMF
//

import Foundation

/// Where My Swims gets and saves the swimmer's logged swims, plus what Log a swim needs to pick
/// from (planned swims and the pool catalog). The backend has no manual swim entity yet
/// (CLAUDE.md section 8, item 4); the routes it uses are the frontend's proposal.
protocol MySwimsRepository: Sendable {
    func fetchSessions() async throws -> [SwimSession]
    /// Adds a logged swim, or replaces the one with the same id.
    func saveSession(_ session: SwimSession) async throws
    /// Deletes a logged swim. A planned swim it completed goes back to counting as not logged.
    func deleteSession(id: UUID) async throws
    /// The swimmer's planned swims (in-app calendar), past and future.
    func fetchPlannedSwims() async throws -> [ScheduledSwim]
    /// The pool catalog, for the pool picker.
    func fetchPools() async throws -> [Pool]
}

/// GET /me/swims, PUT /me/swims/{id}, DELETE /me/swims/{id} and GET /me/planned-swims
/// (proposed), plus GET /pools (backend contract). Served from the JSON fixtures until the
/// backend routes exist (`APIClient.appData`).
struct APIMySwimsRepository: MySwimsRepository {
    var client: APIClient = .appData

    func fetchSessions() async throws -> [SwimSession] {
        try await client.sendAll { .mySwims(cursor: $0) }.map { UserDataMapping.session(from: $0) }
    }

    func saveSession(_ session: SwimSession) async throws {
        let endpoint = try Endpoint<SwimSessionDTO>.saveSwim(id: session.id, UserDataMapping.saveDTO(from: session))
        _ = try await client.send(endpoint)
    }

    func deleteSession(id: UUID) async throws {
        _ = try await client.send(Endpoint<EmptyResponse>.deleteSwim(id: id))
    }

    func fetchPlannedSwims() async throws -> [ScheduledSwim] {
        // A swim across back-to-back sessions is already one swim with parts.
        try await client.sendAll { .myPlannedSwims(cursor: $0) }.map { UserDataMapping.scheduledSwim(from: $0) }
    }

    func fetchPools() async throws -> [Pool] {
        // The saved schedules when offline (ResponseCache), shared with Swim Times.
        let dtos = try await client.sendCached(.pools()).value
        return CatalogMapping.pools(from: dtos, now: .now, calendar: .current)
    }
}
