//
//  TodaySlots.swift
//  PMF
//

import Foundation

/// Splits today's free-swim slots on a pool card: the ones still worth going to, and the ones
/// that are over or about to be (decided 2026-12-05). The second group sits in a collapsed
/// "Today's Past Swim Times" section under the first.
nonisolated enum TodaySlots {
    /// A slot ending within this many minutes counts as past.
    static let endingSoonMinutes = 15

    static func split(
        _ slots: [PoolDetailSlot], at now: Date, calendar: Calendar = .current
    ) -> (current: [PoolDetailSlot], past: [PoolDetailSlot]) {
        let minutes = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
        var current: [PoolDetailSlot] = []
        var past: [PoolDetailSlot] = []
        for item in slots {
            if item.slot.endMinutes <= minutes + endingSoonMinutes {
                past.append(item)
            } else {
                current.append(item)
            }
        }
        return (current, past)
    }
}
