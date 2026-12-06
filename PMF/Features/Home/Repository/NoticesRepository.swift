//
//  NoticesRepository.swift
//  PMF
//
//  Home's notifications and the actions that start from Home: answering swim invites, Swim
//  Buddy requests and calendar notices, inviting Swim Buddies (H4) and cancelling a swim (H3, H5).
//  Invites and requests arrive as notices (`swim_invite`, `buddy_request`, 2026-12-05).
//

import Foundation

protocol NoticesRepository: Sendable {
    /// The notices to show (unread, or a question not answered yet), newest first.
    func fetchNotices() async throws -> [AppNotice]
    func acceptInvite(_ id: UUID) async throws
    func declineInvite(_ id: UUID) async throws
    func answerBuddyRequest(_ id: UUID, with answer: BuddyRequestAnswer) async throws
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
    /// A pool, for the address and map on a swim's page. nil when it isn't shown.
    func fetchPool(_ id: UUID) async throws -> Pool?
}

extension NoticesRepository {
    func fetchPool(_ id: UUID) async throws -> Pool? { nil }
}

struct APINoticesRepository: NoticesRepository {
    var client: APIClient = .appData
    var calendarService: CalendarService = APICalendarService()

    func fetchNotices() async throws -> [AppNotice] {
        try await client.sendAll { .myNotifications(cursor: $0) }
            .map(Self.notice(from:))
            .filter { !$0.isRead || $0.asksQuestion }
    }

    func acceptInvite(_ id: UUID) async throws {
        _ = try await client.send(.acceptInvite(id: id))
    }

    func declineInvite(_ id: UUID) async throws {
        _ = try await client.send(.declineInvite(id: id))
    }

    func answerBuddyRequest(_ id: UUID, with answer: BuddyRequestAnswer) async throws {
        switch answer {
        case .accept: _ = try await client.send(.acceptBuddy(id: id))
        case .decline: _ = try await client.send(.buddyAction(id: id, "decline"))
        case .block: _ = try await client.send(.buddyAction(id: id, "block"))
        }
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

    func fetchPool(_ id: UUID) async throws -> Pool? {
        guard let wireID = WireID.int(id, .pool) else { return nil }
        let detail = try await client.send(.pool(id: wireID))
        return CatalogMapping.pool(from: detail, calendar: .current)
    }

    static func notice(from dto: NotificationDTO) -> AppNotice {
        let kind: AppNotice.Kind = switch dto.kind {
        case "calendar_event_deleted": .calendarEventDeleted
        case "calendar_event_moved": .calendarEventMoved
        case "calendar_needs_reconnect": .calendarNeedsReconnect
        case "swim_invite": dto.data?.inviteId.map { .swimInvite(inviteID: $0) } ?? .info
        case "buddy_request": dto.data?.buddyId.map { .buddyRequest(buddyID: $0) } ?? .info
        default: .info
        }
        return AppNotice(id: dto.id, kind: kind, swimID: dto.swimId, message: dto.message,
                         createdAt: dto.createdAt, isRead: dto.readAt != nil, isResolved: dto.resolvedAt != nil,
                         fromUsername: dto.data?.username, fromDisplayName: dto.data?.displayName,
                         invitedSwim: invitedSwim(from: dto))
    }

    /// The swim a `swim_invite` is about, when the notice says where and when.
    private static func invitedSwim(from dto: NotificationDTO) -> NoticeSwimSummary? {
        guard dto.kind == "swim_invite", let data = dto.data, let pool = data.poolName,
              let start = data.startsAt, let end = data.endsAt else { return nil }
        return NoticeSwimSummary(poolName: pool, startsAt: start, endsAt: end,
                                 poolID: data.poolId.map { WireID.uuid($0, .pool) })
    }
}
