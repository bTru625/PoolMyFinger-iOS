//
//  NoticesRepository.swift
//  PMF
//
//  Home's notices and the actions on planned swims that start from Home: answering invites
//  and calendar notices, inviting Swim Buddies (H4) and cancelling a swim (H3, H5).
//

import Foundation

protocol NoticesRepository: Sendable {
    /// Invites waiting for an answer, and the notices to show (unread, or a question not
    /// answered yet), newest first.
    func fetchNotices() async throws -> (invites: [SwimInvite], notices: [AppNotice])
    func acceptInvite(_ id: UUID) async throws
    func declineInvite(_ id: UUID) async throws
    func markRead(_ ids: [UUID]) async throws
    /// "Put it back": the backend writes the swim's event again.
    func restoreEvent(swimID: UUID) async throws
    /// "Keep it off my calendar".
    func dismissEvent(swimID: UUID) async throws
    /// Deletes a planned swim (this date, or this and every later date of its weekly repeat).
    func cancelSwim(_ id: UUID, scope: PlannedSwimDeleteScope) async throws
    /// The user's accepted Swim Buddies, for inviting.
    func fetchBuddies() async throws -> [SwimBuddy]
    func invite(_ buddyIDs: [UUID], to swimID: UUID) async throws
}

struct APINoticesRepository: NoticesRepository {
    var client: APIClient = .appData
    var calendarService: CalendarService = APICalendarService()

    func fetchNotices() async throws -> (invites: [SwimInvite], notices: [AppNotice]) {
        async let inviteDTOs = client.send(.myInvites)
        async let noticeDTOs = client.sendAll { .myNotifications(cursor: $0) }
        let invites = try await inviteDTOs
            .filter { $0.status == "invited" }
            .map { dto in
                SwimInvite(id: dto.id, fromName: dto.from.displayName ?? dto.from.username,
                           poolName: dto.swim.poolName, startsAt: dto.swim.startsAt, endsAt: dto.swim.endsAt)
            }
        let notices = try await noticeDTOs
            .map(Self.notice(from:))
            .filter { !$0.isRead || $0.asksQuestion }
        return (invites, notices)
    }

    func acceptInvite(_ id: UUID) async throws {
        _ = try await client.send(.acceptInvite(id: id))
    }

    func declineInvite(_ id: UUID) async throws {
        _ = try await client.send(.declineInvite(id: id))
    }

    func markRead(_ ids: [UUID]) async throws {
        guard !ids.isEmpty else { return }
        _ = try await client.send(try .markNotificationsRead(ids))
    }

    func restoreEvent(swimID: UUID) async throws {
        try await calendarService.restoreEvent(swimID: swimID)
    }

    func dismissEvent(swimID: UUID) async throws {
        try await calendarService.dismissEvent(swimID: swimID)
    }

    func cancelSwim(_ id: UUID, scope: PlannedSwimDeleteScope) async throws {
        _ = try await client.send(.deletePlannedSwim(id: id, scope: scope))
    }

    func fetchBuddies() async throws -> [SwimBuddy] {
        try await client.send(.myBuddies)
            .filter { $0.status == "accepted" }
            .map { SwimBuddy(id: $0.id, username: $0.username, displayName: $0.displayName, status: .accepted, since: $0.since) }
    }

    func invite(_ buddyIDs: [UUID], to swimID: UUID) async throws {
        guard !buddyIDs.isEmpty else { return }
        _ = try await client.send(try .sendInvites(swimID: swimID, buddyIDs: buddyIDs))
    }

    static func notice(from dto: NotificationDTO) -> AppNotice {
        let kind: AppNotice.Kind = switch dto.kind {
        case "calendar_event_deleted": .calendarEventDeleted
        case "calendar_event_moved": .calendarEventMoved
        case "calendar_needs_reconnect": .calendarNeedsReconnect
        default: .info
        }
        return AppNotice(id: dto.id, kind: kind, swimID: dto.swimId, message: dto.message,
                         createdAt: dto.createdAt, isRead: dto.readAt != nil, isResolved: dto.resolvedAt != nil)
    }
}
