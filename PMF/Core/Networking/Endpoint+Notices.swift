//
//  Endpoint+Notices.swift
//  PMF
//
//  Swim invites and in-app notifications (backend docs/contract/api-contract.md, sections 2
//  and 3, "Planned swims and invites" and "Calendar and notifications").
//  - POST /me/planned-swims/{id}/invites: invite Swim Buddies to a planned swim (H4).
//  - GET /me/planned-swims/invites, POST .../invites/{id}/accept and /decline.
//  - GET /me/notifications (a page, newest first), POST /me/notifications/read.
//

import Foundation

/// An invite to someone's planned swim.
nonisolated struct InviteDTO: Decodable, Sendable, Equatable {
    let id: UUID
    let swim: InviteSwimDTO
    let from: InviteFromDTO
    /// "invited", "accepted" or "declined".
    let status: String
    let createdAt: Date
}

nonisolated struct InviteSwimDTO: Decodable, Sendable, Equatable {
    let poolName: String
    let startsAt: Date
    let endsAt: Date
}

nonisolated struct InviteFromDTO: Decodable, Sendable, Equatable {
    let username: String
    let displayName: String?
}

nonisolated struct InviteSendBody: Encodable, Sendable {
    let swimBuddyIds: [UUID]
}

/// One in-app notice. `kind` says what it is (`calendar_event_deleted`, `swim_buddy_left`,
/// `swim_shortened`, `swim_invite`, `buddy_request` ...); the app ignores kinds it doesn't know.
nonisolated struct NotificationDTO: Decodable, Sendable, Equatable {
    let id: UUID
    let kind: String
    let swimId: UUID?
    let onDate: String?
    let message: String
    let cityText: String?
    let checkedAt: Date?
    /// What the notice is about, by kind. Only the keys the app uses are decoded.
    let data: NotificationDataDTO?
    let createdAt: Date
    let readAt: Date?
    /// Set by the backend once the user answered a notice that asks a question.
    let resolvedAt: Date?
}

/// The parts of a notice's `data` the app reads: the invite of a `swim_invite`, the request of a
/// `buddy_request`, and who sent it.
nonisolated struct NotificationDataDTO: Decodable, Sendable, Equatable {
    var inviteId: UUID?
    var buddyId: UUID?
    var username: String?
    var displayName: String?
    /// A `swim_invite`'s swim.
    var poolId: Int?
    var poolName: String?
    var startsAt: Date?
    var endsAt: Date?
}

nonisolated struct NotificationsReadBody: Encodable, Sendable {
    let ids: [UUID]
}

nonisolated extension Endpoint where Response == [InviteDTO] {
    /// 201 with one invite per buddy (someone already invited gets the existing one back).
    /// 404 `not_buddies`.
    static func sendInvites(swimID: UUID, buddyIDs: [UUID]) throws -> Endpoint {
        try .json(.post, "me/planned-swims/\(PlannedSwimPath.id(swimID))/invites",
                  body: InviteSendBody(swimBuddyIds: buddyIDs))
    }

    /// Invites sent to the user that are still waiting.
    static var myInvites: Endpoint { Endpoint(.get, "me/planned-swims/invites") }
}

nonisolated extension Endpoint where Response == ScheduledSwimDTO {
    /// The user's own copy of the swim. 404 `invite_no_longer_available`.
    static func acceptInvite(id: UUID) -> Endpoint {
        Endpoint(.post, "me/planned-swims/invites/\(id.uuidString.lowercased())/accept")
    }
}

nonisolated extension Endpoint where Response == EmptyResponse {
    /// 204. 404 `invite_no_longer_available`.
    static func declineInvite(id: UUID) -> Endpoint {
        Endpoint(.post, "me/planned-swims/invites/\(id.uuidString.lowercased())/decline")
    }

    /// 204. Only sets `read_at`.
    static func markNotificationsRead(_ ids: [UUID]) throws -> Endpoint {
        try .json(.post, "me/notifications/read", body: NotificationsReadBody(ids: ids))
    }
}

nonisolated extension Endpoint where Response == Page<NotificationDTO> {
    static func myNotifications(cursor: String? = nil) -> Endpoint {
        Endpoint(.get, "me/notifications").cursor(cursor)
    }
}
