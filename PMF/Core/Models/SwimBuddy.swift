//
//  SwimBuddy.swift
//  PMF
//

import Foundation

// TODO: (Brett) Remind the backend team: in the app, `SwimBuddy` is the lasting connection
// between two users, not the per-swim invite from the backend UML. The per-swim pairing will be
// a "swimming with" field on `ScheduledSwim`. Ask them to rename the UML's per-swim `SwimBuddy`
// so the names match (see CLAUDE.md sections 7.7 and 8).

/// A connection between the signed-in user and another user, made by exact username.
/// The other person must accept before it counts. Shown in Profile > Swim Buddies (P4, P5).
struct SwimBuddy: Identifiable, Hashable, Sendable {
    enum Status: Hashable, Sendable {
        /// The other user sent a request; the signed-in user can accept, decline or block.
        case pendingIncoming
        /// The signed-in user sent a request that hasn't been answered yet.
        case pendingOutgoing
        /// Both users agreed; they can pair on swims.
        case accepted
        /// The signed-in user blocked the other user. Never shown to the blocked user.
        case blocked
    }

    let id: UUID
    /// The other user's unique username.
    var username: String
    /// The other user's display name, when they have set one.
    var displayName: String?
    var status: Status
    /// When the request was sent, or when it was accepted for an accepted buddy.
    var since: Date

    init(
        id: UUID = UUID(),
        username: String,
        displayName: String? = nil,
        status: Status,
        since: Date
    ) {
        self.id = id
        self.username = username
        self.displayName = displayName
        self.status = status
        self.since = since
    }
}
