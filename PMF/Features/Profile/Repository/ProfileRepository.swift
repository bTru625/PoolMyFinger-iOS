//
//  ProfileRepository.swift
//  PMF
//

import Foundation

protocol ProfileRepository: Sendable {
    /// The signed-in user's profile.
    func fetchProfile() async throws -> Profile
}

// TODO: Replace with the FastAPI-backed repository once the backend has a profile endpoint.
// It sends `Authorization: Bearer <access token>` from the Supabase session (CLAUDE.md section 8).
/// Serves a fictional test profile for UI development.
struct SampleProfileRepository: ProfileRepository {
    func fetchProfile() async throws -> Profile {
        Profile(
            username: "test_swimmer",
            email: "test.swimmer@example.com",
            displayName: "Test Swimmer",
            timezone: "America/Toronto"
        )
    }
}
