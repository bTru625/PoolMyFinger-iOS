//
//  OnboardingRepositoryTests.swift
//  PMFTests
//
//  The onboarding repository against the fixture server, which answers like the backend's
//  proposed PUT /me/profile.
//

import Foundation
import Testing
@testable import PMF

@MainActor
struct OnboardingRepositoryTests {
    private func repository() -> APIOnboardingRepository {
        APIOnboardingRepository(client: .fixtures(.empty))
    }

    @Test func savedProfileIsReadBack() async throws {
        let repository = repository()

        let saved = try await repository.saveProfile(
            username: "lane_ana", displayName: "Ana", timezone: "America/Montreal"
        )
        let fetched = try await repository.fetchProfile()

        #expect(saved.username == "lane_ana")
        #expect(saved.displayName == "Ana")
        #expect(saved.timezone == "America/Montreal")
        #expect(fetched == saved)
    }

    @Test func savingWithoutANameClearsIt() async throws {
        let repository = repository()

        let saved = try await repository.saveProfile(
            username: "lane_ana", displayName: nil, timezone: "America/Toronto"
        )

        #expect(saved.displayName == nil)
        #expect(saved.nameForDisplay == "lane_ana")
    }

    @Test func usernameAnotherSwimmerHasIsRefusedIgnoringCase() async {
        let repository = repository()

        await #expect(throws: APIError.http(status: 409, code: "username_taken", detail: "username_taken")) {
            try await repository.saveProfile(username: "Test_Ana", displayName: nil, timezone: "America/Toronto")
        }
    }

    @Test func keepingYourOwnUsernameIsFine() async throws {
        let repository = repository()
        let current = try #require(try await repository.fetchProfile())

        let saved = try await repository.saveProfile(
            username: current.username, displayName: "New Name", timezone: current.timezone
        )

        #expect(saved.username == current.username)
        #expect(saved.displayName == "New Name")
    }
}
