//
//  AppleHealthSwim.swift
//  PMF
//
//  One swimming workout read from Apple Health (Phase 2, CLAUDE.md section 7.8).
//  This is the raw workout and stays on the phone; only a summary of it will sync.
//

import Foundation

nonisolated struct AppleHealthSwim: Identifiable, Hashable, Sendable {
    /// Where the swim happened, from the workout's swimming location metadata.
    /// Open-water swims are not imported, so there is no case for them.
    enum Location: Hashable, Sendable {
        case pool
        case unknown
    }

    /// The HealthKit workout's UUID: the key that stops the same swim being imported twice.
    let id: UUID
    let start: Date
    let end: Date
    let location: Location
    /// Swimming distance in metres, when the workout has one.
    let metres: Double?
    /// Pool length in metres, from the workout's lap length metadata, when set.
    let poolLengthMetres: Double?
    /// Total stroke count, when the workout has one.
    let strokeCount: Int?

    /// How long the workout lasted, in seconds.
    var durationSeconds: TimeInterval { end.timeIntervalSince(start) }
}
