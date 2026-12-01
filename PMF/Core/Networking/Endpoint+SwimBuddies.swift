//
//  Endpoint+SwimBuddies.swift
//  PMF
//
//  Swim Buddy connections (CLAUDE.md sections 7.7 and 8, item 2; backend
//  docs/contract/api-contract.md, "Swim Buddies"). Errors come in the backend's envelope, with
//  the codes listed in `APISwimBuddyRepository`.
//

import Foundation

/// One connection (table `swim_buddy`), seen from the signed-in user's side: the backend
/// turns requester / addressee into incoming / outgoing, and leaves out requests the user
/// declined.
nonisolated struct SwimBuddyDTO: Decodable, Sendable, Equatable {
    /// The connection (made by the backend).
    let id: UUID
    /// The other user's username.
    let username: String
    let displayName: String?
    /// "pending_incoming", "pending_outgoing", "accepted" or "blocked".
    let status: String
    /// When the request was sent, or when it was accepted.
    let since: Date
}

nonisolated struct BuddyRequestBody: Encodable, Sendable {
    let username: String
}

nonisolated extension Endpoint where Response == [SwimBuddyDTO] {
    /// Buddies and pending requests in both directions.
    static var myBuddies: Endpoint { Endpoint(.get, "me/buddies") }
}

nonisolated extension Endpoint where Response == SwimBuddyDTO {
    /// POST /me/buddies {"username": "..."} → the new pending_outgoing request, or the
    /// accepted connection when they had already asked the user.
    static func sendBuddyRequest(username: String) throws -> Endpoint {
        try .json(.post, "me/buddies", body: BuddyRequestBody(username: username))
    }

    /// POST /me/buddies/{id}/accept → the accepted connection.
    static func acceptBuddy(id: UUID) -> Endpoint {
        Endpoint(.post, "me/buddies/\(id.uuidString.lowercased())/accept")
    }
}

nonisolated extension Endpoint where Response == EmptyResponse {
    /// POST /me/buddies/{id}/decline or /block → 204. Only for an incoming request.
    static func buddyAction(id: UUID, _ action: String) -> Endpoint {
        Endpoint(.post, "me/buddies/\(id.uuidString.lowercased())/\(action)")
    }

    /// DELETE /me/buddies/{id} → 204. Removes a buddy or cancels a sent request.
    static func removeBuddy(id: UUID) -> Endpoint {
        Endpoint(.delete, "me/buddies/\(id.uuidString.lowercased())")
    }

    /// DELETE /me/buddies/{id}/block → 204. Unblocks: the row is gone and either person can ask again.
    static func unblockBuddy(id: UUID) -> Endpoint {
        Endpoint(.delete, "me/buddies/\(id.uuidString.lowercased())/block")
    }
}
