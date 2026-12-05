//
//  LeaderboardSettings.swift
//  PMF
//
//  Who can see which leaderboard (claude/pmf-leaderboards-decisions.md, 2026-12-05): the two
//  opt-ins from the profile, and whether the user has an accepted Swim Buddy. RootView owns
//  one and puts it in the environment; read it as an optional,
//  `@Environment(LeaderboardSettings.self) private var leaderboards: LeaderboardSettings?`.
//  Preferences (the switches), Home (its card and the buddies alert), the Leaderboards page,
//  Connect Apple Health (the public alert) and the Feature Tester all use it.
//

import Foundation
import Observation

/// Reads the opt-ins and buddies, and saves an opt-in.
protocol LeaderboardSettingsRepository: Sendable {
    func fetch() async throws -> (onBuddies: Bool, onPublic: Bool, hasBuddy: Bool)
    func setBuddiesBoard(_ isOn: Bool) async throws
    func setPublicBoard(_ isOn: Bool) async throws
}

struct APILeaderboardSettingsRepository: LeaderboardSettingsRepository {
    var client: APIClient = .appData

    func fetch() async throws -> (onBuddies: Bool, onPublic: Bool, hasBuddy: Bool) {
        async let profile = client.send(.myProfile)
        async let buddies = client.send(.myBuddies)
        let me = try await profile
        let hasBuddy = try await buddies.contains { $0.status == "accepted" }
        return (me.onLeaderboards ?? false, me.onPublicLeaderboard ?? false, hasBuddy)
    }

    /// Only the switch that changed is sent, so the other one is never overwritten.
    func setBuddiesBoard(_ isOn: Bool) async throws {
        _ = try await client.send(try .updateMyProfile(ProfilePatchDTO(onLeaderboards: isOn)))
    }

    func setPublicBoard(_ isOn: Bool) async throws {
        _ = try await client.send(try .updateMyProfile(ProfilePatchDTO(onPublicLeaderboard: isOn)))
    }
}

/// Fetches a week's board.
protocol LeaderboardRepository: Sendable {
    func fetch(_ board: LeaderboardBoard) async throws -> Leaderboard
}

struct APILeaderboardRepository: LeaderboardRepository {
    var client: APIClient = .appData

    func fetch(_ board: LeaderboardBoard) async throws -> Leaderboard {
        let dto = try await client.send(.leaderboard(board))
        guard let leaderboard = Leaderboard(dto) else { throw APIError.decoding("Unknown board \(dto.board)") }
        return leaderboard
    }
}

@MainActor
@Observable
final class LeaderboardSettings {
    /// The Swim Buddies board opt-in (`on_leaderboards`). Kept when the last buddy goes.
    private(set) var onBuddiesBoard = false
    /// The public board opt-in (`on_public_leaderboard`).
    private(set) var onPublicBoard = false
    /// At least one accepted Swim Buddy. Without one, the buddies board and its switch are hidden.
    private(set) var hasBuddy = false
    private(set) var hasLoaded = false
    /// Goes up whenever a switch changes, so Home's card reloads.
    private(set) var revision = 0

    private let repository: LeaderboardSettingsRepository
    private let defaults: UserDefaults

    init(repository: LeaderboardSettingsRepository = APILeaderboardSettingsRepository(), defaults: UserDefaults = .standard) {
        self.repository = repository
        self.defaults = defaults
    }

    /// The buddies board shows: opted in and has a buddy.
    var canSeeBuddiesBoard: Bool { onBuddiesBoard && hasBuddy }
    /// The public board shows once opted in (which needs Apple Health connected).
    var canSeePublicBoard: Bool { onPublicBoard }
    /// The boards the user can open, buddies first.
    var visibleBoards: [LeaderboardBoard] {
        (canSeeBuddiesBoard ? [.buddies] : []) + (canSeePublicBoard ? [.public] : [])
    }

    /// The Preferences switch for the buddies board: only while the user has a buddy.
    var showsBuddiesSwitch: Bool { hasBuddy }

    /// The Preferences switch for the public board: once Apple Health is connected, or while
    /// it's on (so it can always be turned off).
    func showsPublicSwitch(appleHealthConnected: Bool) -> Bool {
        appleHealthConnected || onPublicBoard
    }

    func load() async {
        guard let fetched = try? await repository.fetch() else { return }
        let changed = fetched.onBuddies != onBuddiesBoard || fetched.onPublic != onPublicBoard || fetched.hasBuddy != hasBuddy
        onBuddiesBoard = fetched.onBuddies
        onPublicBoard = fetched.onPublic
        hasBuddy = fetched.hasBuddy
        hasLoaded = true
        if changed { revision += 1 }
    }

    /// Saves the buddies opt-in. False (and nothing changed) when it couldn't be saved.
    @discardableResult
    func setBuddiesBoard(_ isOn: Bool) async -> Bool {
        do {
            try await repository.setBuddiesBoard(isOn)
            onBuddiesBoard = isOn
            revision += 1
            return true
        } catch {
            return false
        }
    }

    @discardableResult
    func setPublicBoard(_ isOn: Bool) async -> Bool {
        do {
            try await repository.setPublicBoard(isOn)
            onPublicBoard = isOn
            revision += 1
            return true
        } catch {
            return false
        }
    }

    // MARK: The one-time buddies alert

    /// Home offers the buddies board once per account, the first time the user has an accepted
    /// buddy and isn't on the board yet (decided 2026-12-05).
    func shouldOfferBuddiesBoard(userID: UUID?) -> Bool {
        guard let userID, hasLoaded, hasBuddy, !onBuddiesBoard else { return false }
        return !defaults.bool(forKey: Self.offeredKey(userID))
    }

    func markBuddiesBoardOffered(userID: UUID?) {
        guard let userID else { return }
        defaults.set(true, forKey: Self.offeredKey(userID))
    }

    static func offeredKey(_ userID: UUID) -> String {
        "leaderboards.\(userID.uuidString.lowercased()).offeredBuddies"
    }

    /// Signed out: nothing is known.
    func reset() {
        onBuddiesBoard = false
        onPublicBoard = false
        hasBuddy = false
        hasLoaded = false
        revision += 1
    }
}
