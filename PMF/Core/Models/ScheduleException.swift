//
//  ScheduleException.swift
//  PMF
//

import Foundation

/// A closure or a changed day at a pool (UML: ScheduleException, owned by Pool).
/// With no start and end time it covers the whole day.
struct ScheduleException: Identifiable, Hashable, Sendable {
    enum Kind: String, Hashable, Sendable {
        case closed
        case modified
        /// A City notice about the day or a session (a partial closure, say) that doesn't
        /// stop it: shown as text, never closes anything.
        case notice
    }

    let id: UUID
    /// The day it applies to (UML: onDate). Only the calendar day matters.
    var date: Date
    /// Minutes since midnight. nil means the whole day.
    var startMinutes: Int?
    var endMinutes: Int?
    var kind: Kind
    var reason: String?

    init(
        id: UUID = UUID(),
        date: Date,
        startMinutes: Int? = nil,
        endMinutes: Int? = nil,
        kind: Kind,
        reason: String? = nil
    ) {
        self.id = id
        self.date = date
        self.startMinutes = startMinutes
        self.endMinutes = endMinutes
        self.kind = kind
        self.reason = reason
    }

    var isAllDay: Bool { startMinutes == nil || endMinutes == nil }

    /// True when this exception's time range overlaps the slot. An all-day exception overlaps every slot.
    func overlaps(_ slot: FreeSwimSlot) -> Bool {
        guard let start = startMinutes, let end = endMinutes else { return true }
        return slot.startMinutes < end && start < slot.endMinutes
    }
}
