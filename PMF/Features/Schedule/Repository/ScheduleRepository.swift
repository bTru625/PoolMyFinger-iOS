//
//  ScheduleRepository.swift
//  PMF
//

import Foundation

/// The pools, and whether they are the copy saved for offline use.
struct PoolCatalog: Sendable {
    var pools: [Pool]
    /// nil when the backend answered; otherwise when the saved copy shown instead was last
    /// confirmed (the phone is offline, or the backend didn't answer).
    var savedAt: Date?
    var reason: APIError?
}

protocol ScheduleRepository: Sendable {
    func fetchPools() async throws -> [Pool]
    /// Like `fetchPools`, saying whether the saved copy was shown.
    func fetchCatalog() async throws -> PoolCatalog
}

extension ScheduleRepository {
    func fetchCatalog() async throws -> PoolCatalog {
        PoolCatalog(pools: try await fetchPools())
    }
}

/// The pool catalog from GET /pools?days=7 (backend contract), mapped to the app's `Pool` by
/// `CatalogMapping`. Saved for offline use with its ETag (`APIClient.sendCached`, decided
/// 2026-12-05): an unchanged list answers 304, and offline the saved copy is shown.
struct APIScheduleRepository: ScheduleRepository {
    var client: APIClient = .appData

    func fetchPools() async throws -> [Pool] {
        try await fetchCatalog().pools
    }

    func fetchCatalog() async throws -> PoolCatalog {
        let cached = try await client.sendCached(.pools())
        return PoolCatalog(
            pools: CatalogMapping.pools(from: cached.value, now: .now, calendar: .current),
            savedAt: cached.savedAt,
            reason: cached.reason
        )
    }
}
