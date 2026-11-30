//
//  PlanSwimRequest.swift
//  PMF
//

import Foundation

/// What Plan a swim (S5) opens with when a slot was pressed: the pool, the slot and its date.
/// Shared so Swim Times and pool detail can open Plan a swim without importing Planner.
struct PlanSwimRequest: Hashable, Sendable {
    var pool: Pool
    var slot: FreeSwimSlot
    /// The day of the swim (start of day).
    var date: Date
}

/// One showing of the Plan a swim sheet: a new swim (with a pressed slot preset, or nothing
/// chosen yet), or an existing planned swim to edit.
struct PlanSwimPresentation: Identifiable {
    let id = UUID()
    /// The pressed slot, for a new swim. nil opens the sheet with nothing chosen.
    var request: PlanSwimRequest?
    /// The planned swim being edited. nil for a new swim.
    var editing: ScheduledSwim?

    static func new(_ request: PlanSwimRequest? = nil) -> PlanSwimPresentation {
        PlanSwimPresentation(request: request)
    }

    static func edit(_ swim: ScheduledSwim) -> PlanSwimPresentation {
        PlanSwimPresentation(editing: swim)
    }
}
