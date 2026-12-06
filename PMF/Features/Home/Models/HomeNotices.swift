//
//  HomeNotices.swift
//  PMF
//
//  What Home's Notifications card shows: the backend's notices (swim invites, Swim Buddy
//  requests, calendar events the user deleted or moved, a buddy who left a swim, a shortened
//  swim) and the answers they offer. CLAUDE.md section 7.4, "Swim status and notices".
//

import Foundation

/// One notice from the backend.
struct AppNotice: Identifiable, Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        /// "Cancel the swim too?": cancel it, keep it off the calendar, or put the event back.
        case calendarEventDeleted
        /// Put the event back, or plan another swim (cancels this one).
        case calendarEventMoved
        case calendarNeedsReconnect
        /// Someone invited the user to their swim (`swim_invite`): Accept or Decline.
        case swimInvite(inviteID: UUID)
        /// Someone wants to be the user's Swim Buddy (`buddy_request`): Accept, Decline or Block.
        case buddyRequest(buddyID: UUID)
        /// Information only (a buddy left the swim, a shorter swim, a kind the app doesn't know).
        case info
    }

    let id: UUID
    var kind: Kind
    var swimID: UUID?
    var message: String
    var createdAt: Date
    var isRead: Bool
    /// The question was answered.
    var isResolved: Bool
    /// Who sent an invite or a Swim Buddy request.
    var fromUsername: String? = nil
    var fromDisplayName: String? = nil
    /// The swim a `swim_invite` is about (the organizer's, so it isn't one of the user's planned
    /// swims). Other notices point at the user's own swim through `swimID`.
    var invitedSwim: NoticeSwimSummary? = nil

    /// "Ana (@ana)", or "@ana" without a display name.
    var fromText: String? {
        guard let username = fromUsername else { return nil }
        guard let name = fromDisplayName, !name.isEmpty else { return "@\(username)" }
        return "\(name) (@\(username))"
    }

    /// Asks the user something (with buttons) until it is resolved.
    var asksQuestion: Bool {
        switch kind {
        case .calendarEventDeleted, .calendarEventMoved: swimID != nil && !isResolved
        case .swimInvite, .buddyRequest: !isResolved
        case .calendarNeedsReconnect, .info: false
        }
    }
}

/// The swim a notice is about, shown as a card in the notice and at the top of the swim's page.
struct NoticeSwimSummary: Hashable, Sendable {
    var poolName: String
    var startsAt: Date
    var endsAt: Date
    /// nil for an invite, which doesn't say which pool record it is.
    var poolID: UUID? = nil

    init(poolName: String, startsAt: Date, endsAt: Date, poolID: UUID? = nil) {
        self.poolName = poolName
        self.startsAt = startsAt
        self.endsAt = endsAt
        self.poolID = poolID
    }

    init(_ swim: ScheduledSwim) {
        self.init(poolName: swim.poolName, startsAt: swim.startsAt, endsAt: swim.endsAt, poolID: swim.poolID)
    }

    /// For the day and time wording the planned swims already have.
    private var asSwim: ScheduledSwim {
        ScheduledSwim(poolID: poolID ?? UUID(), poolName: poolName, startsAt: startsAt, endsAt: endsAt)
    }

    func dayLabel(at now: Date) -> String { asSwim.dayLabel(at: now) }
    var timeRange: String { asSwim.timeRange }
}

/// The screens Home pushes from a notice.
enum HomeRoute: Hashable {
    /// One of the user's planned swims (H3).
    case swim(UUID)
    /// A swim the user was invited to, by the notice that carries the invite.
    case invite(UUID)
    /// The Notifications page, opened from the bell.
    case notifications
}

/// The answers a calendar notice offers.
enum CalendarNoticeAnswer: Hashable, Sendable {
    case putBack
    case keepOff
    case cancelSwim
}

/// The answers a swim invite offers.
enum InviteAnswer: Hashable, Sendable {
    case accept
    case decline
}

/// The answers a Swim Buddy request offers.
enum BuddyRequestAnswer: Hashable, Sendable {
    case accept
    case decline
    case block
}
