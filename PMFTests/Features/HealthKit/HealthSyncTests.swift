//
//  HealthSyncTests.swift
//  PMFTests
//
//  The Apple Health sync rules (claude/pmf-healthkit-decisions.md, decisions 3 to 6) and one
//  whole sync against a recording repository. Fictional swims only.
//

import Foundation
import Testing
@testable import PMF

@MainActor
struct HealthSyncTests {
    private let now = Date(timeIntervalSince1970: 1_790_000_000)

    private func workout(startingAgo seconds: TimeInterval, minutes: Double = 30, byHand: Bool = false) -> AppleHealthSwim {
        let start = now - seconds
        return AppleHealthSwim(
            id: UUID(), start: start, end: start + minutes * 60,
            location: .pool, metres: 1_500, wasUserEntered: byHand
        )
    }

    private func handLog(startingAgo seconds: TimeInterval, minutes: Int = 30) -> SwimSession {
        SwimSession(
            startedAt: now - seconds,
            location: .other(name: "Test pool"),
            notes: "typed",
            items: [.exercise(SwimExercise(metres: 1_000, durationSeconds: minutes * 60))]
        )
    }

    // MARK: Rules

    @Test func aWatchWorkoutWithNothingAroundItIsImported() {
        let action = HealthSyncRules.action(for: workout(startingAgo: 3_600), sessions: [], planned: [],
                                            acceptsHandEntered: false)
        #expect(action == .importWorkout(replacing: nil, plannedSwim: nil))
    }

    @Test func aWatchWorkoutReplacesTheHandLogItOverlaps() {
        let log = handLog(startingAgo: 3_500)
        let action = HealthSyncRules.action(for: workout(startingAgo: 3_600), sessions: [log], planned: [],
                                            acceptsHandEntered: false)
        #expect(action == .importWorkout(replacing: log, plannedSwim: nil))
    }

    @Test func aWatchWorkoutOverlappingAnAppleHealthSwimIsSkipped() {
        let imported = SwimSession(startedAt: now - 3_600, source: .appleHealth,
                                   recorded: RecordedTotals(metres: 1_500, seconds: 1_800))
        let action = HealthSyncRules.action(for: workout(startingAgo: 3_600), sessions: [imported], planned: [],
                                            acceptsHandEntered: false)
        #expect(action == .skip)
    }

    @Test func aHandEnteredWorkoutBecomesALogUnlessItOverlaps() {
        let typed = workout(startingAgo: 3_600, byHand: true)
        #expect(HealthSyncRules.action(for: typed, sessions: [], planned: [], acceptsHandEntered: false)
            == .saveAsLog(plannedSwim: nil))
        #expect(HealthSyncRules.action(for: typed, sessions: [handLog(startingAgo: 3_500)], planned: [],
                                       acceptsHandEntered: false) == .skip)
        // With the debug switch on, it's treated as recorded by a device.
        #expect(HealthSyncRules.action(for: typed, sessions: [], planned: [], acceptsHandEntered: true)
            == .importWorkout(replacing: nil, plannedSwim: nil))
    }

    @Test func theUnloggedPlannedSwimWithTheMostOverlapIsLinked() {
        let swim = workout(startingAgo: 3_600, minutes: 60)
        let small = ScheduledSwim(poolID: UUID(), poolName: "Piscine Test A", startsAt: now - 7_000, endsAt: now - 3_300)
        let big = ScheduledSwim(poolID: UUID(), poolName: "Piscine Test B", startsAt: now - 3_600, endsAt: now - 600)
        let logged = ScheduledSwim(poolID: UUID(), poolName: "Piscine Test C", startsAt: now - 3_600, endsAt: now)
        let other = SwimSession(startedAt: now - 86_400, items: [.exercise(SwimExercise(metres: 100))],
                                scheduledSwimID: logged.id)

        let best = HealthSyncRules.bestPlannedSwim(for: swim, sessions: [other], planned: [small, big, logged])

        #expect(best == big)
    }

    @Test func aHandEnteredLogIsOneMixedQuickLog() {
        let typed = workout(startingAgo: 3_600, minutes: 40, byHand: true)
        let log = HealthSyncRules.log(for: typed, plannedSwim: nil)
        #expect(log.source == .manual)
        #expect(log.startedAt == typed.start)
        #expect(log.totalMetres == 1_500)
        #expect(log.totalSeconds == 2_400)
        #expect(log.allExercises.map(\.stroke) == [.mixed])
    }

    // MARK: A whole sync

    private final class RecordingRepository: HealthSyncRepository {
        var sessions: [SwimSession] = []
        var planned: [ScheduledSwim] = []
        var imported: [UUID: UUID] = [:]
        var deleted: [UUID] = []

        func fetchSessions() async throws -> [SwimSession] { sessions }
        func fetchPlannedSwims() async throws -> [ScheduledSwim] { planned }
        func importWorkout(_ swim: AppleHealthSwim, swimID: UUID) async throws -> UUID {
            if let existing = imported[swim.id] { return existing }
            imported[swim.id] = swimID
            sessions.append(SwimSession(id: swimID, startedAt: swim.start, source: .appleHealth,
                                        recorded: RecordedTotals(metres: 1_500, seconds: 1_800)))
            return swimID
        }
        func saveSession(_ session: SwimSession) async throws {
            sessions.removeAll { $0.id == session.id }
            sessions.append(session)
        }
        func deleteSession(id: UUID) async throws {
            deleted.append(id)
            sessions.removeAll { $0.id == id }
        }
        func setLeaderboards(buddies: Bool, publicBoard: Bool) async throws {}
    }

    private func store() -> HealthSyncStore {
        let defaults = UserDefaults(suiteName: "HealthSyncTests-\(UUID().uuidString)")!
        let store = HealthSyncStore(userID: UUID(), defaults: defaults)
        store.readsFrom = now - 90 * 86_400
        return store
    }

    @Test func aSyncImportsReplacesAndSavesTheAnchor() async throws {
        let log = handLog(startingAgo: 7_100)
        let repository = RecordingRepository()
        repository.sessions = [log]
        let watch = workout(startingAgo: 7_200)
        let fresh = workout(startingAgo: 86_400)
        let typed = workout(startingAgo: 172_800, byHand: true)
        let service = PreviewHealthKitService(delay: .zero, sampleSwims: [watch, fresh, typed])
        let store = store()

        let sync = HealthSync(service: service, repository: repository, store: store)
        let first = try await sync.run()
        let second = try await sync.run()

        #expect(first.replaced == 1)
        #expect(repository.deleted == [log.id])
        // The hand log's details moved onto the imported swim.
        let replacement = repository.sessions.first { $0.notes == "typed" }
        #expect(replacement?.source == .appleHealth)
        #expect(replacement?.startedAt == watch.start)
        // The new watch swim is imported; the hand-entered one becomes a log (debug switch off
        // in tests unless someone turned it on: then it's imported instead).
        #expect(first.added == 2)
        #expect(store.anchor != nil)
        #expect(second == HealthSync.Result())
    }
}
