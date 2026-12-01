//
//  ScheduleRepository.swift
//  PMF
//

import Foundation

protocol ScheduleRepository: Sendable {
    func fetchPools() async throws -> [Pool]
}

/// The pool catalog from GET /pools?days=7 (backend contract), mapped to the app's `Pool` by
/// `CatalogMapping`.
struct APIScheduleRepository: ScheduleRepository {
    var client: APIClient = .appData

    func fetchPools() async throws -> [Pool] {
        let dtos = try await client.send(.pools())
        return CatalogMapping.pools(from: dtos, now: .now, calendar: .current)
    }
}
