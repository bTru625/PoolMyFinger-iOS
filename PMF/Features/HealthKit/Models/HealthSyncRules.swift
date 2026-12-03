//
//  HealthSyncRules.swift
//  PMF
//
//  What the sync does with each Apple Health workout (decided 2026-12-03,
//  claude/pmf-healthkit-decisions.md, decisions 3 to 6). Pure: no Health, no network.
//

import Foundation

enum HealthSyncRules {
    /// What to do with one workout.
    enum Action: Equatable, Sendable {
        /// A device-recorded workout: import it through the backend (locked, on the
        /// leaderboards). `replacing` is a hand-logged swim it takes the place of: its pool,
        /// workout, notes and planned-swim link move onto the imported swim, then it's deleted.
        /// `plannedSwim` is a planned swim to link (with its pool) when nothing is replaced.
        case importWorkout(replacing: SwimSession?, plannedSwim: ScheduledSwim?)
        /// A workout typed into Health by hand: save it as an ordinary log, one Quick Log
        /// exercise (Mixed, with its distance and time), linked to `plannedSwim` if any.
        case saveAsLog(plannedSwim: ScheduledSwim?)
        /// Leave it out: it overlaps a swim already logged (two logs never overlap).
        case skip
    }

    static func action(
        for swim: AppleHealthSwim,
        sessions: [SwimSession],
        planned: [ScheduledSwim],
        acceptsHandEntered: Bool = HealthImportRules.acceptsHandEnteredAsRecorded
    ) -> Action {
        let overlapping = sessions.filter { $0.overlaps(start: swim.start, end: swim.end) }
        let plannedSwim = bestPlannedSwim(for: swim, sessions: sessions, planned: planned)

        guard HealthImportRules.isDeviceRecorded(swim, acceptsHandEntered: acceptsHandEntered) else {
            return overlapping.isEmpty ? .saveAsLog(plannedSwim: plannedSwim) : .skip
        }
        // Already imported (another phone, a reinstall) or another Health swim at that time.
        if overlapping.contains(where: { $0.source == .appleHealth }) { return .skip }
        let replaced = overlapping.max {
            $0.overlapSeconds(start: swim.start, end: swim.end) < $1.overlapSeconds(start: swim.start, end: swim.end)
        }
        return .importWorkout(replacing: replaced, plannedSwim: replaced == nil ? plannedSwim : nil)
    }

    /// The planned swim with the most overlap that has no log yet, if any.
    static func bestPlannedSwim(
        for swim: AppleHealthSwim,
        sessions: [SwimSession],
        planned: [ScheduledSwim]
    ) -> ScheduledSwim? {
        let logged = Set(sessions.compactMap(\.scheduledSwimID))
        return planned
            .filter { !logged.contains($0.id) }
            .map { ($0, overlapSeconds($0, swim)) }
            .filter { $0.1 > 0 }
            .max { $0.1 < $1.1 }?
            .0
    }

    /// The swim saved for the imported workout once it has the details to move onto it.
    /// Health's start stays; the backend keeps Health's distance and time.
    static func completed(
        importedID: UUID,
        swim: AppleHealthSwim,
        replacing: SwimSession?,
        plannedSwim: ScheduledSwim?
    ) -> SwimSession? {
        if let replacing {
            return SwimSession(
                id: importedID,
                startedAt: swim.start,
                location: replacing.location,
                poolLengthMetres: replacing.poolLengthMetres,
                notes: replacing.notes,
                items: replacing.items,
                scheduledSwimID: replacing.scheduledSwimID,
                source: .appleHealth
            )
        }
        if let plannedSwim {
            return SwimSession(
                id: importedID,
                startedAt: swim.start,
                location: .pool(id: plannedSwim.poolID, name: plannedSwim.poolName),
                scheduledSwimID: plannedSwim.id,
                source: .appleHealth
            )
        }
        return nil
    }

    /// The ordinary log for a workout typed into Health by hand.
    static func log(for swim: AppleHealthSwim, plannedSwim: ScheduledSwim?, id: UUID = UUID()) -> SwimSession {
        let metres = metres(of: swim)
        let seconds = Int(swim.durationSeconds.rounded())
        let exercise = SwimExercise(
            stroke: .mixed,
            metres: metres > 0 ? metres : nil,
            durationSeconds: seconds > 0 ? seconds : nil
        )
        return SwimSession(
            id: id,
            startedAt: swim.start,
            location: plannedSwim.map { .pool(id: $0.poolID, name: $0.poolName) },
            items: [.exercise(exercise)],
            scheduledSwimID: plannedSwim?.id
        )
    }

    /// Whole metres, 0 when Health has no distance.
    static func metres(of swim: AppleHealthSwim) -> Int {
        Int((swim.metres ?? 0).rounded())
    }

    private static func overlapSeconds(_ planned: ScheduledSwim, _ swim: AppleHealthSwim) -> TimeInterval {
        max(0, min(planned.endsAt, swim.end).timeIntervalSince(max(planned.startsAt, swim.start)))
    }
}
