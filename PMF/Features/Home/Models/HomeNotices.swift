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

    /// Asks the user something (with buttons) until it is resolved.
    var asksQuestion: Bool {
        switch kind {
        case .calendarEventDeleted, .calendarEventMoved: swimID != nil && !isResolved
        case .swimInvite, .buddyRequest: !isResolved
        case .calendarNeedsReconnect, .info: false
        }
    }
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
