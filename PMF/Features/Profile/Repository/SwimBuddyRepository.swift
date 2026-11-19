//
//  SwimBuddyRepository.swift
//  PMF
//
//  Swim Buddies (P4, P5). The backend doesn't have this entity yet (CLAUDE.md section 8, item 2),
//  so this protocol is also the contract to share with the backend team.
//

import Foundation

protocol SwimBuddyRepository: Sendable {
    /// All of the signed-in user's buddies and pending requests, in both directions.
    func fetchBuddies() async throws -> [SwimBuddy]
    /// Sends a request to the user with this exact username (case-insensitive).
    func sendRequest(toUsername username: String) async throws -> SwimBuddy
    /// Accepts an incoming request.
    func accept(_ id: SwimBuddy.ID) async throws -> SwimBuddy
    /// Declines an incoming request. The other user isn't told.
    func decline(_ id: SwimBuddy.ID) async throws
    /// Blocks the user behind an incoming request, so they can't send requests again.
    func block(_ id: SwimBuddy.ID) async throws
    /// Removes an accepted buddy, or cancels a request the signed-in user sent.
    /// Shared swims stay; only the "swimming with" label goes.
    func remove(_ id: SwimBuddy.ID) async throws
}

nonisolated enum SwimBuddyError: Error, Equatable, LocalizedError {
    case userNotFound
    case cannotAddYourself
    case alreadyBuddies
    case requestAlreadySent
    case requestPendingFromThem
    case dailyLimitReached
    case requestNoLongerAvailable

    var errorDescription: String? {
        switch self {
        case .userNotFound:
            "No one has that username. Check the spelling and try again."
        case .cannotAddYourself:
            "That's your own username."
        case .alreadyBuddies:
            "You're already Swim Buddies."
        case .requestAlreadySent:
            "You've already sent them a request."
        case .requestPendingFromThem:
            "They've already sent you a request. Accept it in Requests."
        case .dailyLimitReached:
            "You've sent the most requests allowed today. Try again tomorrow."
        case .requestNoLongerAvailable:
            "This request is no longer available."
        }
    }
}

// TODO: Replace with the FastAPI-backed repository once the backend adds the Swim Buddy
// connection entity, its endpoints and the daily request limit (CLAUDE.md section 8, item 2).
/// In-memory fictional data for UI development. All usernames start with "test_".
final class SampleSwimBuddyRepository: SwimBuddyRepository {
    /// The signed-in user in the sample data (matches SampleProfileRepository).
    static let currentUsername = "test_swimmer"
    /// Fictional users that exist in the sample data.
    static let knownUsers: [String: String?] = [
        "test_ana": "Test Ana",
        "test_ben": "Test Ben",
        "test_chloe": "Test Chloé",
        "test_dev": nil,
        "test_emma": "Test Emma",
        "test_felix": nil,
    ]

    private var buddies: [SwimBuddy]
    private var requestsSentToday = 0
    private let dailyLimit: Int

    init(buddies: [SwimBuddy] = SampleSwimBuddyRepository.defaultBuddies(), dailyLimit: Int = 10) {
        self.buddies = buddies
        self.dailyLimit = dailyLimit
    }

    static func defaultBuddies(now: Date = .now) -> [SwimBuddy] {
        let day: TimeInterval = 24 * 60 * 60
        return [
            SwimBuddy(username: "test_ana", displayName: "Test Ana", status: .accepted, since: now - 30 * day),
            SwimBuddy(username: "test_ben", displayName: "Test Ben", status: .accepted, since: now - 12 * day),
            SwimBuddy(username: "test_chloe", displayName: "Test Chloé", status: .pendingIncoming, since: now - day),
            SwimBuddy(username: "test_dev", status: .pendingOutgoing, since: now - 2 * day),
        ]
    }

    func fetchBuddies() async throws -> [SwimBuddy] {
        buddies
    }

    func sendRequest(toUsername username: String) async throws -> SwimBuddy {
        let username = username.lowercased()
        guard username != Self.currentUsername else { throw SwimBuddyError.cannotAddYourself }
        guard let displayName = Self.knownUsers[username] else { throw SwimBuddyError.userNotFound }

        if let existing = buddies.first(where: { $0.username == username }) {
            switch existing.status {
            case .accepted:        throw SwimBuddyError.alreadyBuddies
            case .pendingOutgoing: throw SwimBuddyError.requestAlreadySent
            case .pendingIncoming: throw SwimBuddyError.requestPendingFromThem
            case .blocked:         buddies.removeAll { $0.id == existing.id } // re-adding unblocks
            }
        }
        guard requestsSentToday < dailyLimit else { throw SwimBuddyError.dailyLimitReached }

        requestsSentToday += 1
        let request = SwimBuddy(username: username, displayName: displayName, status: .pendingOutgoing, since: .now)
        buddies.append(request)
        return request
    }

    func accept(_ id: SwimBuddy.ID) async throws -> SwimBuddy {
        let index = try indexOfIncomingRequest(id)
        buddies[index].status = .accepted
        buddies[index].since = .now
        return buddies[index]
    }

    func decline(_ id: SwimBuddy.ID) async throws {
        let index = try indexOfIncomingRequest(id)
        buddies.remove(at: index)
    }

    func block(_ id: SwimBuddy.ID) async throws {
        let index = try indexOfIncomingRequest(id)
        buddies[index].status = .blocked
    }

    func remove(_ id: SwimBuddy.ID) async throws {
        guard let index = buddies.firstIndex(where: { $0.id == id }),
              buddies[index].status == .accepted || buddies[index].status == .pendingOutgoing
        else { throw SwimBuddyError.requestNoLongerAvailable }
        buddies.remove(at: index)
    }

    private func indexOfIncomingRequest(_ id: SwimBuddy.ID) throws -> Int {
        guard let index = buddies.firstIndex(where: { $0.id == id && $0.status == .pendingIncoming }) else {
            throw SwimBuddyError.requestNoLongerAvailable
        }
        return index
    }
}
