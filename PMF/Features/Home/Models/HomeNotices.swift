//
//  HomeNotices.swift
//  PMF
//
//  What Home's notices card shows: swim invites waiting for an answer, and notices from the
//  backend (calendar events the user deleted or moved, a buddy who left a swim, a shortened
//  swim). CLAUDE.md section 7.4, "Swim status and notices".
//

import Foundation

/// An invite to someone else's planned swim.
struct SwimInvite: Identifiable, Hashable, Sendable {
    let id: UUID
    var fromName: String
    var poolName: String
    var startsAt: Date
    var endsAt: Date
}

/// One notice from the backend.
struct AppNotice: Identifiable, Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        /// "Cancel the swim too?": cancel it, keep it off the calendar, or put the event back.
        case calendarEventDeleted
        /// Put the event back, or plan another swim (cancels this one).
        case calendarEventMoved
        case calendarNeedsReconnect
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

    /// Asks the user something (with buttons) until it is resolved.
    var asksQuestion: Bool {
        switch kind {
        case .calendarEventDeleted, .calendarEventMoved: swimID != nil && !isResolved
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
