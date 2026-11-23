//
//  ScheduledSwim.swift
//  PMF
//

import Foundation

/// One planned swim in the swimmer's in-app calendar (UML: ScheduledSwim).
/// Plan a swim creates them; Home shows the next one and the ones after it.
struct ScheduledSwim: Identifiable, Hashable, Sendable {
    enum Status: Hashable, Sendable {
        case planned
        case cancelled
    }

    let id: UUID
    var poolID: UUID
    var poolName: String
    var startsAt: Date
    var endsAt: Date
    var status: Status
    /// Everyone else in this swim ("swimming with"): any number of Swim Buddies, empty when
    /// swimming alone.
    var swimmingWith: [SwimBuddy]

    init(
        id: UUID = UUID(),
        poolID: UUID,
        poolName: String,
        startsAt: Date,
        endsAt: Date,
        status: Status = .planned,
        swimmingWith: [SwimBuddy] = []
    ) {
        self.id = id
        self.poolID = poolID
        self.poolName = poolName
        self.startsAt = startsAt
        self.endsAt = endsAt
        self.status = status
        self.swimmingWith = swimmingWith
    }
}

extension ScheduledSwim {
    /// "With Ana", "With Ana and Ben", "With Ana and 2 others"; nil when swimming alone.
    var swimmingWithText: String? {
        guard let first = swimmingWith.first else { return nil }
        switch swimmingWith.count {
        case 1: return "With \(first.shownName)"
        case 2: return "With \(first.shownName) and \(swimmingWith[1].shownName)"
        default: return "With \(first.shownName) and \(swimmingWith.count - 1) others"
        }
    }
}

extension SwimBuddy {
    /// Display name when set, otherwise the username.
    var shownName: String { displayName ?? username }
}
