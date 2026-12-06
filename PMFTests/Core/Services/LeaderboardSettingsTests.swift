//
//  LeaderboardSettingsTests.swift
//  PMFTests
//
//  Who sees which leaderboard (decided 2026-12-05), the one-time buddies alert, and the
//  fixture boards. Fictional names only.
//

import Foundation
import Testing
@testable import PMF

/// A fixed answer for the opt-ins and buddies, recording what was saved.
private final class StubSettings: LeaderboardSettingsRepository, @unchecked Sendable {
    var onBuddies: Bool
    var onPublic: Bool
    var hasBuddy: Bool
    var fails = false
    private(set) var saved: [String] = []

    init(onBuddies: Bool = false, onPublic: Bool = false, hasBuddy: Bool = false) {
        self.onBuddies = onBuddies
        self.onPublic = onPublic
        self.hasBuddy = hasBuddy
    }

    func fetch() async throws -> (onBuddies: Bool, onPublic: Bool, hasBuddy: Bool) { (onBuddies, onPublic, hasBuddy) }
    func setBuddiesBoard(_ isOn: Bool) async throws {
        if fails { throw APIError.offline }
        saved.append("buddies=\(isOn)")
    }
    func setPublicBoard(_ isOn: Bool) async throws {
        if fails { throw APIError.offline }
        saved.append("public=\(isOn)")
    }
}

@MainActor
struct LeaderboardSettingsTests {
    private func settings(_ stub: StubSettings) -> LeaderboardSettings {
        LeaderboardSettings(repository: stub, defaults: UserDefaults(suiteName: "LeaderboardSettingsTests.\(UUID().uuidString)")!)
    }

    @Test func theBuddiesBoardNeedsAnOptInAndABuddy() async {
        let model = settings(StubSettings(onBuddies: true, hasBuddy: false))
        await model.load()
        #expect(!model.canSeeBuddiesBoard)
        #expect(!model.showsBuddiesSwitch)
        #expect(model.onBuddiesBoard) // the choice is kept for when a buddy comes back

        let withBuddy = settings(StubSettings(onBuddies: true, hasBuddy: true))
        await withBuddy.load()
        #expect(withBuddy.visibleBoards == [.buddies])
    }

    @Test func thePublicSwitchNeedsAppleHealthUnlessItIsOn() async {
        let off = settings(StubSettings())
        await off.load()
        #expect(!off.showsPublicSwitch(appleHealthConnected: false))
        #expect(off.showsPublicSwitch(appleHealthConnected: true))

        let on = settings(StubSettings(onPublic: true))
        await on.load()
        #expect(on.showsPublicSwitch(appleHealthConnected: false))
        #expect(on.visibleBoards == [.public])
    }

    @Test func bothBoardsListBuddiesFirst() async {
        let model = settings(StubSettings(onBuddies: true, onPublic: true, hasBuddy: true))
        await model.load()
        #expect(model.visibleBoards == [.buddies, .public])
    }

    @Test func savingSendsOnlyTheSwitchThatChanged() async {
        let stub = StubSettings(hasBuddy: true)
        let model = settings(stub)
        await model.load()
        let worked = await model.setPublicBoard(true)
        #expect(worked)
        #expect(stub.saved == ["public=true"])
        #expect(model.onPublicBoard)
    }

    @Test func aFailedSaveChangesNothing() async {
        let stub = StubSettings(hasBuddy: true)
        stub.fails = true
        let model = settings(stub)
        await model.load()
        let worked = await model.setBuddiesBoard(true)
        #expect(!worked)
        #expect(!model.onBuddiesBoard)
    }

    @Test func theBuddiesAlertIsOfferedOnce() async {
        let user = UUID()
        let model = settings(StubSettings(hasBuddy: true))
        #expect(!model.shouldOfferBuddiesBoard(userID: user)) // not loaded yet
        await model.load()
        #expect(model.shouldOfferBuddiesBoard(userID: user))
        model.markBuddiesBoardOffered(userID: user)
        #expect(!model.shouldOfferBuddiesBoard(userID: user))
    }

    @Test func noAlertWithoutABuddyOrWhenAlreadyOn() async {
        let user = UUID()
        let noBuddy = settings(StubSettings())
        await noBuddy.load()
        #expect(!noBuddy.shouldOfferBuddiesBoard(userID: user))
        let alreadyOn = settings(StubSettings(onBuddies: true, hasBuddy: true))
        await alreadyOn.load()
        #expect(!alreadyOn.shouldOfferBuddiesBoard(userID: user))
    }

    // MARK: Boards

    @Test func aMixedWeekIsNotVerified() {
        #expect(LeaderboardEntry(rank: 1, name: "Test Ana", distanceMeters: 8_200, healthKitMeters: 8_200, isMe: false).isVerified)
        #expect(!LeaderboardEntry(rank: 2, name: "Test Ben", distanceMeters: 6_500, healthKitMeters: 1_500, isMe: false).isVerified)
    }

    @Test func theFixtureBoardsNeedTheOptIn() async throws {
        let client = APIClient.fixtures(.regular)
        let boards = APILeaderboardRepository(client: client)
        await #expect(throws: APIError.self) { try await boards.fetch(.buddies) }

        _ = try await client.send(try .updateMyProfile(ProfilePatchDTO(onLeaderboards: true, onPublicLeaderboard: true)))
        let buddies = try await boards.fetch(.buddies)
        let publicBoard = try await boards.fetch(.public)
        #expect(buddies.mine?.rank == 2)
        #expect(buddies.mine?.isVerified == false)
        #expect(publicBoard.entries.count == 20)
        #expect(publicBoard.pinnedMe?.rank == 24)
    }
}
