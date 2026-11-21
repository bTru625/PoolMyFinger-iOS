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
    /// The paired Swim Buddy ("swimming with"), if any. One buddy per swim.
    var swimmingWith: SwimBuddy?

    init(
        id: UUID = UUID(),
        poolID: UUID,
        poolName: String,
        startsAt: Date,
        endsAt: Date,
        status: Status = .planned,
        swimmingWith: SwimBuddy? = nil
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

extension SwimBuddy {
    /// Display name when set, otherwise the username.
    var shownName: String { displayName ?? username }
}
