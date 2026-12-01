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
    /// The backend keeps a joined swim as one swim with parts (`slotIDs`), so swims from it
    /// never have one; kept for swims made by hand.
    var joinID: UUID?
    /// The backend ids of every session the swim covers, in order (one for an ordinary swim,
    /// more for back-to-back sessions). `slotID` is the first.
    var slotIDs: [Int]
    /// The weekly repeat it belongs to.
    var seriesID: UUID?
    /// What the City's page says about it now, worked out by the backend.
    var scheduleStatus: ScheduleStatus?
    /// Whether its Google Calendar event matches it.
    var calendarState: CalendarState

    init(
        id: UUID = UUID(),
        poolID: UUID,
        poolName: String,
        startsAt: Date,
        endsAt: Date,
        status: Status = .planned,
        swimmingWith: [SwimBuddy] = [],
        slotID: Int? = nil,
        joinID: UUID? = nil,
        slotIDs: [Int]? = nil,
        seriesID: UUID? = nil,
        scheduleStatus: ScheduleStatus? = nil,
        calendarState: CalendarState = .none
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
        self.slotIDs = slotIDs ?? slotID.map { [$0] } ?? []
        self.seriesID = seriesID
        self.scheduleStatus = scheduleStatus
        self.calendarState = calendarState
    }

    /// The backend's computed status (contract `ScheduleStatus`).
    struct ScheduleStatus: Hashable, Sendable {
        enum State: String, Hashable, Sendable {
            case on
            case cancelled
            case removed
            case poolClosed = "pool_closed"
            case partialClosure = "partial_closure"
            case changed
            case shortened
        }

        var state: State
        /// The City's sentence.
        var message: String?
        /// When the City's page was last checked.
        var checkedAt: Date
    }

    /// The contract's `calendar_state`.
    enum CalendarState: String, Hashable, Sendable {
        case none
        case pending
        case synced
        case removedByUser = "removed_by_user"
        case movedByUser = "moved_by_user"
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
