//
//  ProfileViewModelTests.swift
//  PMFTests
//
//  Uses the placeholder account actions, where "test_taken" is a taken username and
//  "wrong" is a wrong current password.
//

import Testing
@testable import PMF

@MainActor
struct ProfileViewModelTests {
    private func loadedViewModel() async -> ProfileViewModel {
        let viewModel = ProfileViewModel()
        await viewModel.load()
        return viewModel
    }

    @Test func changingUsernameShowsTheNewLowercaseName() async throws {
        let viewModel = await loadedViewModel()
        try await viewModel.changeUsername(to: "  New_Name ")
        #expect(viewModel.profile?.username == "new_name")
    }

    @Test func takenUsernameKeepsTheOldOne() async {
        let viewModel = await loadedViewModel()
        let before = viewModel.profile?.username
        await #expect(throws: AccountActionError.usernameTaken) {
            try await viewModel.changeUsername(to: "test_taken")
        }
        #expect(viewModel.profile?.username == before)
    }

    @Test func wrongCurrentPasswordIsRejected() async {
        let viewModel = await loadedViewModel()
        await #expect(throws: AccountActionError.wrongPassword) {
            try await viewModel.changePassword(current: "wrong", new: "a-new-password")
        }
    }
}
