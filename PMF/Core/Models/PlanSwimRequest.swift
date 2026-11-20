//
//  PlanSwimRequest.swift
//  PMF
//

import Foundation

/// What Plan a swim (S5) opens with: a pool, one of its slots and the date picked.
/// Shared so Swim Times (pool detail) and Home (swim detail, later) can open Plan a swim
/// without importing the Planner feature. Used as a navigation value.
struct PlanSwimRequest: Hashable, Sendable {
    var pool: Pool
    var slot: FreeSwimSlot
    /// The day of the swim (start of day).
    var date: Date
}
