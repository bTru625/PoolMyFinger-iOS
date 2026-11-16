//
//  ScheduleRepository.swift
//  PMF
//

import Foundation

protocol ScheduleRepository: Sendable {
    func fetchPools() async throws -> [Pool]
}

/// Serves `PMFSeedData` (test data) for UI development.
/// Replace with the Supabase-backed repository.
struct SampleScheduleRepository: ScheduleRepository {
    func fetchPools() async throws -> [Pool] {
        PMFSeedData.pools()
    }
}
