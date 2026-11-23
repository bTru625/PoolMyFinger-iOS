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

/// GET /me/buddies and the request routes (proposed; Endpoint+SwimBuddies.swift). Served from
/// the JSON fixtures until the backend routes exist (`APIClient.appData`). The backend applies
/// the rules (username lookup, duplicates, daily limit) and answers with an error code that
/// this repository turns into a `SwimBuddyError`.
struct APISwimBuddyRepository: SwimBuddyRepository {
    var client: APIClient = .appData

    func fetchBuddies() async throws -> [SwimBuddy] {
        try await client.send(.myBuddies).compactMap { Self.buddy(from: $0) }
    }

    func sendRequest(toUsername username: String) async throws -> SwimBuddy {
        let endpoint = try Endpoint<SwimBuddyDTO>.sendBuddyRequest(username: username)
        return try await mappingErrors {
            let dto = try await client.send(endpoint)
            return try Self.require(Self.buddy(from: dto))
        }
    }

    func accept(_ id: SwimBuddy.ID) async throws -> SwimBuddy {
        try await mappingErrors {
            let dto = try await client.send(.acceptBuddy(id: try Self.backendID(id)))
            return try Self.require(Self.buddy(from: dto))
        }
    }

    func decline(_ id: SwimBuddy.ID) async throws {
        try await mappingErrors {
            _ = try await client.send(.buddyAction(id: try Self.backendID(id), "decline"))
        }
    }

    func block(_ id: SwimBuddy.ID) async throws {
        try await mappingErrors {
            _ = try await client.send(.buddyAction(id: try Self.backendID(id), "block"))
        }
    }

    func remove(_ id: SwimBuddy.ID) async throws {
        try await mappingErrors { _ = try await client.send(.removeBuddy(id: try Self.backendID(id))) }
    }

    // MARK: Mapping

    /// nil for a status the app doesn't know.
    static func buddy(from dto: SwimBuddyDTO) -> SwimBuddy? {
        let status: SwimBuddy.Status
        switch dto.status {
        case "pending_incoming": status = .pendingIncoming
        case "pending_outgoing": status = .pendingOutgoing
        case "accepted": status = .accepted
        case "blocked": status = .blocked
        default: return nil
        }
        return SwimBuddy(id: WireID.uuid(dto.id, .swimBuddy), username: dto.username, displayName: dto.displayName, status: status, since: dto.since)
    }

    /// The backend's error codes (`{"detail": "user_not_found"}`) as the app's errors.
    static func buddyError(from error: APIError) -> SwimBuddyError? {
        guard case .http(_, let detail) = error else { return nil }
        switch detail {
        case "user_not_found": return .userNotFound
        case "cannot_add_yourself": return .cannotAddYourself
        case "already_buddies": return .alreadyBuddies
        case "request_already_sent": return .requestAlreadySent
        case "request_pending_from_them": return .requestPendingFromThem
        case "daily_limit_reached": return .dailyLimitReached
        case "request_no_longer_available": return .requestNoLongerAvailable
        default: return nil
        }
    }

    private func mappingErrors<T>(_ work: () async throws -> T) async throws -> T {
        do {
            return try await work()
        } catch let error as APIError {
            if let buddyError = Self.buddyError(from: error) { throw buddyError }
            throw error
        }
    }

    /// The connection's backend id. A connection the app didn't get from the backend can't
    /// be acted on.
    private static func backendID(_ id: SwimBuddy.ID) throws -> Int {
        guard let backendID = WireID.int(id, .swimBuddy) else { throw SwimBuddyError.requestNoLongerAvailable }
        return backendID
    }

    private static func require(_ buddy: SwimBuddy?) throws -> SwimBuddy {
        guard let buddy else { throw APIError.decoding("Unknown Swim Buddy status") }
        return buddy
    }
}
