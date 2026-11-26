//
//  Endpoint+SwimBuddies.swift
//  PMF
//
//  Swim Buddy connections (CLAUDE.md sections 7.7 and 8, item 2). The backend has no routes
//  for these yet: these shapes follow the draft contract (backend docs/contract/api-contract.md). Errors are
//  FastAPI's `{"detail": "<code>"}` with the codes listed in `APISwimBuddyRepository`.
//

import Foundation

/// One connection (table `swim_buddy`), seen from the signed-in user's side: the backend
/// turns requester / addressee into incoming / outgoing, and leaves out requests the user
/// declined.
nonisolated struct SwimBuddyDTO: Decodable, Sendable, Equatable {
    let id: Int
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
    /// POST /me/buddies {"username": "..."} → 201 with the new pending_outgoing request.
    static func sendBuddyRequest(username: String) throws -> Endpoint {
        try .json(.post, "me/buddies", body: BuddyRequestBody(username: username))
    }

    /// POST /me/buddies/{id}/accept → the accepted connection.
    static func acceptBuddy(id: Int) -> Endpoint {
        Endpoint(.post, "me/buddies/\(id)/accept")
    }
}

nonisolated extension Endpoint where Response == EmptyResponse {
    /// POST /me/buddies/{id}/decline or /block → 204. Only for an incoming request.
    static func buddyAction(id: Int, _ action: String) -> Endpoint {
        Endpoint(.post, "me/buddies/\(id)/\(action)")
    }

    /// DELETE /me/buddies/{id} → 204. Removes a buddy or cancels a sent request.
    static func removeBuddy(id: Int) -> Endpoint {
        Endpoint(.delete, "me/buddies/\(id)")
    }
}
