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
    /// The backend id of the catalog slot it was planned from. Editing uses it to start on the
    /// same slot; nil for swims made by hand (previews).
    var slotID: Int?
    /// Set on every part of a swim that runs across back-to-back sessions (a joined swim):
    /// each session is its own planned swim, and they share this id. Home shows them as one.
    var joinID: UUID?

    init(
        id: UUID = UUID(),
        poolID: UUID,
        poolName: String,
        startsAt: Date,
        endsAt: Date,
        status: Status = .planned,
        swimmingWith: [SwimBuddy] = [],
        slotID: Int? = nil,
        joinID: UUID? = nil
    ) {
        self.id = id
        self.poolID = poolID
        self.poolName = poolName
        self.startsAt = startsAt
        self.endsAt = endsAt
        self.status = status
        self.swimmingWith = swimmingWith
        self.slotID = slotID
        self.joinID = joinID
    }
}

extension ScheduledSwim {
    /// The parts of each joined swim merged into one swim, from the first part's start to the
    /// last part's end (it keeps the first part's id, slot and join id). Other swims as they
    /// are. Order by start time.
    static func mergingJoins(_ swims: [ScheduledSwim]) -> [ScheduledSwim] {
        var parts: [UUID: [ScheduledSwim]] = [:]
        var result: [ScheduledSwim] = []
        for swim in swims {
            if let joinID = swim.joinID {
                parts[joinID, default: []].append(swim)
            } else {
                result.append(swim)
            }
        }
        for group in parts.values {
            let ordered = group.sorted { $0.startsAt < $1.startsAt }
            guard var merged = ordered.first, let last = ordered.last else { continue }
            merged.endsAt = last.endsAt
            // Planned while any part is still planned.
            merged.status = ordered.contains { $0.status == .planned } ? .planned : .cancelled
            result.append(merged)
        }
        return result.sorted { $0.startsAt < $1.startsAt }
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
