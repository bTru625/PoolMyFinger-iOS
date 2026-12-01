//
//  SwimBuddiesViewModelTests.swift
//  PMFTests
//
//  Uses the fixture server's fictional "test_" users (buddies.json, fixture_users.json).
//

import Foundation
import Testing
@testable import PMF

@MainActor
struct SwimBuddiesViewModelTests {
    private func loadedViewModel(dailyLimit: Int = 10) async -> SwimBuddiesViewModel {
        let server = FixtureServer(dailyRequestLimit: dailyLimit, latency: .zero)
        let viewModel = SwimBuddiesViewModel(repository: APISwimBuddyRepository(client: .fixtures(server)))
        await viewModel.load()
        return viewModel
    }

    @Test func loadSplitsBuddiesAndRequests() async {
        let viewModel = await loadedViewModel()

        #expect(viewModel.hasLoaded)
        #expect(viewModel.acceptedBuddies.map(\.username) == ["test_ana", "test_ben"])
        #expect(viewModel.incomingRequests.map(\.username) == ["test_chloe"])
        #expect(viewModel.outgoingRequests.map(\.username) == ["test_dev"])
        #expect(viewModel.incomingRequestCount == 1)
    }

    @Test func acceptMovesRequestToBuddies() async throws {
        let viewModel = await loadedViewModel()
        let request = try #require(viewModel.incomingRequests.first)

        await viewModel.accept(request)

        #expect(viewModel.incomingRequests.isEmpty)
        #expect(viewModel.acceptedBuddies.map(\.username).contains("test_chloe"))
        #expect(viewModel.actionErrorMessage == nil)
    }

    @Test func declineAndBlockRemoveTheRequest() async throws {
        for action in ["decline", "block"] {
            let viewModel = await loadedViewModel()
            let request = try #require(viewModel.incomingRequests.first)

            if action == "decline" {
                await viewModel.decline(request)
            } else {
                await viewModel.block(request)
            }

            #expect(viewModel.incomingRequests.isEmpty, "\(action)")
            #expect(!viewModel.acceptedBuddies.contains { $0.id == request.id }, "\(action)")
        }
    }

    @Test func removeDropsBuddyAndCancelsSentRequest() async throws {
        let viewModel = await loadedViewModel()
        let buddy = try #require(viewModel.acceptedBuddies.first)
        let sent = try #require(viewModel.outgoingRequests.first)

        await viewModel.remove(buddy)
        await viewModel.remove(sent)

        #expect(!viewModel.acceptedBuddies.contains { $0.id == buddy.id })
        #expect(viewModel.outgoingRequests.isEmpty)
    }

    @Test func sendRequestAddsSentRequest() async throws {
        let viewModel = await loadedViewModel()

        let request = try await viewModel.sendRequest(to: "  @Test_Emma ")

        #expect(request.username == "test_emma")
        #expect(request.status == .pendingOutgoing)
        #expect(viewModel.outgoingRequests.map(\.username).contains("test_emma"))
    }

    @Test(arguments: [
        ("test_nobody", SwimBuddyError.userNotFound),
        ("test_swimmer", .cannotAddYourself),
        ("test_ana", .alreadyBuddies),
        ("test_dev", .requestAlreadySent),
    ])
    func sendRequestReportsProblems(username: String, expected: SwimBuddyError) async {
        let viewModel = await loadedViewModel()

        await #expect(throws: expected) {
            try await viewModel.sendRequest(to: username)
        }
    }

    @Test func askingSomeoneWhoAlreadyAskedAccepts() async throws {
        let viewModel = await loadedViewModel()

        let buddy = try await viewModel.sendRequest(to: "test_chloe")

        #expect(buddy.status == .accepted)
    }

    @Test func sendRequestStopsAtDailyLimit() async throws {
        let viewModel = await loadedViewModel(dailyLimit: 1)
        try await viewModel.sendRequest(to: "test_emma")

        await #expect(throws: SwimBuddyError.dailyLimitReached) {
            try await viewModel.sendRequest(to: "test_felix")
        }
    }

    @Test(arguments: [("@Test_Ana", "test_ana"), ("  ben  ", "ben"), ("", ""), ("@", "")])
    func normalizesUsernames(raw: String, expected: String) {
        #expect(SwimBuddiesViewModel.normalizedUsername(raw) == expected)
    }

    @Test func resetForgetsBuddies() async {
        let viewModel = await loadedViewModel()

        viewModel.reset()

        #expect(viewModel.acceptedBuddies.isEmpty)
        #expect(!viewModel.hasLoaded)
    }
}
