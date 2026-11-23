//
//  ProfileRepository.swift
//  PMF
//

import Foundation

protocol ProfileRepository: Sendable {
    /// The signed-in user's profile.
    func fetchProfile() async throws -> Profile
}

/// GET /me/profile (proposed). Served from the JSON fixtures until the backend route exists
/// (`APIClient.appData`).
struct APIProfileRepository: ProfileRepository {
    var client: APIClient = .appData

    func fetchProfile() async throws -> Profile {
        let dto = try await client.send(.myProfile)
        return UserDataMapping.profile(from: dto)
    }
}
