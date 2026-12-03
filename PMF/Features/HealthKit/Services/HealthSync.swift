//
//  HealthSync.swift
//  PMF
//
//  Reads the Apple Health workouts added since the last sync and saves them (decided
//  2026-12-03, claude/pmf-healthkit-decisions.md). Device-recorded workouts go through the
//  backend's import; workouts typed into Health by hand become ordinary logs; nothing is
//  saved that overlaps a swim already logged, except that a device workout takes the place
//  of a hand-logged swim at the same time. The read position is saved only after every
//  workout in the read was handled, so a failure is read again next time.
//

import Foundation

struct HealthSync {
    let service: any HealthKitService
    let repository: any HealthSyncRepository
    let store: HealthSyncStore

    /// What one sync did.
    struct Result: Equatable {
        /// New logged swims (imported, or saved as ordinary logs).
        var added = 0
        /// Hand-logged swims replaced by their Apple Health version.
        var replaced = 0

        var changedSwims: Bool { added + replaced > 0 }
    }

    /// Does nothing when the account hasn't connected Apple Health.
    func run() async throws -> Result {
        guard let readsFrom = store.readsFrom else { return Result() }
        let batch = try await service.swimsAdded(since: store.anchor, startingFrom: readsFrom)
        guard !batch.swims.isEmpty else {
            store.anchor = batch.anchor
            return Result()
        }

        var sessions = try await repository.fetchSessions()
        let planned = try await repository.fetchPlannedSwims()
        var result = Result()

        for swim in batch.swims {
            switch HealthSyncRules.action(for: swim, sessions: sessions, planned: planned) {
            case .skip:
                continue

            case .saveAsLog(let plannedSwim):
                let log = HealthSyncRules.log(for: swim, plannedSwim: plannedSwim)
                try await repository.saveSession(log)
                sessions.append(log)
                result.added += 1

            case .importWorkout(let replacing, let plannedSwim):
                let newID = UUID()
                let importedID = try await repository.importWorkout(swim, swimID: newID)
                // Delete the hand log before its planned-swim link moves over: the backend
                // allows one log per planned swim.
                if let replacing {
                    try await repository.deleteSession(id: replacing.id)
                    sessions.removeAll { $0.id == replacing.id }
                }
                let completed = HealthSyncRules.completed(
                    importedID: importedID, swim: swim, replacing: replacing, plannedSwim: plannedSwim
                )
                if let completed {
                    try await repository.saveSession(completed)
                }
                var imported = completed ?? SwimSession(id: importedID, startedAt: swim.start, source: .appleHealth)
                imported.recorded = RecordedTotals(
                    metres: HealthSyncRules.metres(of: swim),
                    seconds: Int(swim.durationSeconds.rounded())
                )
                sessions.append(imported)
                if replacing != nil {
                    result.replaced += 1
                } else if importedID == newID {
                    result.added += 1
                }
            }
        }
        store.anchor = batch.anchor
        return result
    }
}
