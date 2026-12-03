//
//  AppleHealthSwim.swift
//  PMF
//
//  One swimming workout read from Apple Health (Phase 2, CLAUDE.md section 7.8).
//  This is the raw workout and stays on the phone; only its id, start, end and distance
//  are sent to the backend (claude/pmf-healthkit-decisions.md).
//

import Foundation

nonisolated struct AppleHealthSwim: Identifiable, Hashable, Sendable {
    /// Where the swim happened, from the workout's swimming location metadata.
    /// Open-water swims are not imported, so there is no case for them.
    enum Location: Hashable, Sendable {
        case pool
        case unknown
    }

    /// The HealthKit workout's UUID (`HKWorkout.uuid`): the key that stops the same swim
    /// being imported twice (the backend keeps it on the swim as `healthkit_uuid`).
    let id: UUID
    let start: Date
    let end: Date
    let location: Location
    /// Swimming distance in metres, when the workout has one.
    let metres: Double?
    /// Pool length in metres, from the workout's lap length metadata, when set.
    let poolLengthMetres: Double?
    /// True when someone typed the workout into the Health app by hand
    /// (`HKMetadataKeyWasUserEntered`). Those never reach the leaderboards: the sync saves
    /// them as ordinary logs (`HealthImportRules`).
    let wasUserEntered: Bool

    init(
        id: UUID,
        start: Date,
        end: Date,
        location: Location,
        metres: Double?,
        poolLengthMetres: Double? = nil,
        wasUserEntered: Bool = false
    ) {
        self.id = id
        self.start = start
        self.end = end
        self.location = location
        self.metres = metres
        self.poolLengthMetres = poolLengthMetres
        self.wasUserEntered = wasUserEntered
    }

    /// How long the workout lasted, in seconds.
    var durationSeconds: TimeInterval { end.timeIntervalSince(start) }
}

/// Where an anchored read of Apple Health stopped (`HKQueryAnchor`, archived), so the next
/// read only returns workouts added since. Saved on the phone only after the backend
/// accepted the workouts it covers, so a failed upload is read again next time.
nonisolated struct HealthSyncAnchor: Hashable, Sendable {
    let data: Data
}

/// The workouts one anchored read returned, and where the next read starts.
nonisolated struct HealthSwimBatch: Hashable, Sendable {
    let swims: [AppleHealthSwim]
    let anchor: HealthSyncAnchor
}
