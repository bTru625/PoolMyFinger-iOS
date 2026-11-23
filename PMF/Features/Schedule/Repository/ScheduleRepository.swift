//
//  ScheduleRepository.swift
//  PMF
//

import Foundation

protocol ScheduleRepository: Sendable {
    func fetchPools() async throws -> [Pool]
}

/// The pool catalog from GET /pools (backend contract), mapped to the app's `Pool` by
/// `CatalogMapping`. Served from the JSON fixtures until the backend route exists
/// (`APIClient.appData`).
struct APIScheduleRepository: ScheduleRepository {
    var client: APIClient = .appData

    func fetchPools() async throws -> [Pool] {
        let dtos = try await client.send(.pools)
        return CatalogMapping.pools(from: dtos, now: .now, calendar: .current)
    }
}
