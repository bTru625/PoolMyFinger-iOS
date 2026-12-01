//
//  OnboardingRepository.swift
//  PMF
//
//  What onboarding reads and writes: the swimmer's profile (name and username). The goal goes
//  through `GoalStore`, so it is the same goal Home and Profile show.
//

import Foundation

protocol OnboardingRepository: Sendable {
    /// The swimmer's profile, or nil when none exists yet (a brand new account).
    func fetchProfile() async throws -> Profile?
    /// Creates the profile, or updates it when it exists. The username is unique ignoring case:
    /// `APIError.http(status: 409, code: "username_taken", ...)` when someone else has it.
    func saveProfile(username: String, displayName: String?, timezone: String) async throws -> Profile
}

/// GET /me/profile and PUT /me/profile (proposed). Served from the JSON fixtures until the
/// backend routes exist (`APIClient.appData`).
struct APIOnboardingRepository: OnboardingRepository {
    var client: APIClient = .appData

    func fetchProfile() async throws -> Profile? {
        do {
            let dto = try await client.send(.myProfile)
            return UserDataMapping.profile(from: dto)
        } catch APIError.http(404, _, _) {
            // `profile_missing`: signed in, but onboarding hasn't created the profile yet.
            return nil
        }
    }

    func saveProfile(username: String, displayName: String?, timezone: String) async throws -> Profile {
        let body = ProfileSaveDTO(username: username, displayName: displayName, timezone: timezone)
        let dto = try await client.send(.saveMyProfile(body))
        return UserDataMapping.profile(from: dto)
    }
}

/// For previews: a new account with no profile, where every save works after a short pause.
struct PreviewOnboardingRepository: OnboardingRepository {
    func fetchProfile() async throws -> Profile? { nil }

    func saveProfile(username: String, displayName: String?, timezone: String) async throws -> Profile {
        try await Task.sleep(for: .milliseconds(600))
        return Profile(username: username, email: "preview@example.com", displayName: displayName, timezone: timezone)
    }
}
