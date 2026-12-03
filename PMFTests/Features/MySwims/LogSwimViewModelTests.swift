//
//  LogSwimViewModelTests.swift
//  PMFTests
//

import Foundation
import Testing
@testable import PMF

@MainActor
struct LogSwimViewModelTests {
    private final class RecordingRepository: MySwimsRepository {
        var planned: [ScheduledSwim] = []
        var saved: [SwimSession] = []
        func fetchSessions() async throws -> [SwimSession] { saved }
        func saveSession(_ session: SwimSession) async throws {
            saved.removeAll { $0.id == session.id }
            saved.append(session)
        }
        func deleteSession(id: UUID) async throws { saved.removeAll { $0.id == id } }
        func fetchPlannedSwims() async throws -> [ScheduledSwim] { planned }
        func fetchPools() async throws -> [Pool] { [] }
    }

    private let now = Date(timeIntervalSince1970: 1_790_000_000)

    private func makeViewModel(_ repository: RecordingRepository = RecordingRepository()) -> LogSwimViewModel {
        let fixedNow = now
        return LogSwimViewModel(
            repository: repository,
            locator: FixedPostalCodeLocator(fixedLocation: nil),
            now: { fixedNow }
        )
    }

    @Test func pickingAPlannedSwimFillsTimeAndPool() async {
        let repository = RecordingRepository()
        let poolID = UUID()
        let swim = ScheduledSwim(poolID: poolID, poolName: "Piscine Test", startsAt: now - 86_400,
                                 endsAt: now - 82_800)
        repository.planned = [swim]
        let viewModel = makeViewModel(repository)
        await viewModel.load(postalCode: "")

        #expect(viewModel.plannedSwimID == nil)
        #expect(viewModel.startedAt == now)
        viewModel.plannedSwimID = swim.id
        #expect(viewModel.startedAt == swim.startsAt)
        #expect(viewModel.location == .pool(id: poolID, name: "Piscine Test"))
        #expect(viewModel.draft.scheduledSwimID == swim.id)
    }

    @Test func quickLogOnlyBeforeAnythingIsLogged() {
        let viewModel = makeViewModel()
        #expect(viewModel.canQuickLog)
        viewModel.quickLog(SwimExercise(metres: 1500, durationSeconds: 2700))
        #expect(!viewModel.canQuickLog)
        #expect(viewModel.draft.totalMinutes == 45)

        viewModel.setWorkout([])
        #expect(viewModel.canQuickLog)
    }

    @Test func savesTrimmedSwim() async {
        let repository = RecordingRepository()
        let viewModel = makeViewModel(repository)
        #expect(!viewModel.canSave)

        viewModel.setWorkout([.exercise(SwimExercise(metres: 1000, durationSeconds: 1500))])
        viewModel.pickOtherPool()
        viewModel.otherPoolName = "  "
        viewModel.notes = "  felt good \n"
        #expect(viewModel.canSave)

        let saved = await viewModel.save()
        #expect(saved)
        #expect(repository.saved.count == 1)
        #expect(repository.saved[0].location == .other(name: nil))
        #expect(repository.saved[0].notes == "felt good")
    }

    // MARK: Editing a saved swim

    @Test func editingStartsFromTheSavedValues() {
        let poolID = UUID()
        let saved = SwimSession(
            startedAt: now - 3_600,
            location: .pool(id: poolID, name: "Piscine Test"),
            notes: "Felt strong",
            items: [.exercise(SwimExercise(stroke: .frontCrawl, metres: 800, durationSeconds: 1_200))]
        )
        let viewModel = LogSwimViewModel(
            repository: RecordingRepository(),
            locator: FixedPostalCodeLocator(fixedLocation: nil),
            editing: saved,
            now: { self.now }
        )
        #expect(viewModel.isEditing)
        #expect(!viewModel.locksRecordedValues)
        #expect(viewModel.startedAt == saved.startedAt)
        #expect(viewModel.location == saved.location)
        #expect(viewModel.notes == "Felt strong")
        #expect(viewModel.draft == saved)
    }

    @Test func savingAnEditReplacesTheSwimInsteadOfAddingOne() async {
        let repository = RecordingRepository()
        let saved = SwimSession(
            startedAt: now - 3_600,
            items: [.exercise(SwimExercise(metres: 1000, durationSeconds: 1_500))]
        )
        repository.saved = [saved]
        let viewModel = LogSwimViewModel(
            repository: repository,
            locator: FixedPostalCodeLocator(fixedLocation: nil),
            editing: saved,
            now: { self.now }
        )
        viewModel.notes = "Added a note"
        #expect(await viewModel.save())
        #expect(repository.saved.count == 1)
        #expect(repository.saved[0].id == saved.id)
        #expect(repository.saved[0].notes == "Added a note")
        #expect(viewModel.savedSession == repository.saved[0])
    }

    @Test func aSwimKeepsItsPlannedSwimWhileEditing() async {
        let repository = RecordingRepository()
        let planned = ScheduledSwim(
            poolID: UUID(), poolName: "Piscine Test",
            startsAt: now - 40 * 86_400, endsAt: now - 40 * 86_400 + 3_600
        )
        repository.planned = [planned]
        let saved = SwimSession(
            startedAt: planned.startsAt,
            items: [.exercise(SwimExercise(metres: 1000))],
            scheduledSwimID: planned.id
        )
        repository.saved = [saved]
        let viewModel = LogSwimViewModel(
            repository: repository,
            locator: FixedPostalCodeLocator(fixedLocation: nil),
            editing: saved,
            now: { self.now }
        )
        await viewModel.load(postalCode: "")
        // Older than three weeks and already logged, but its own link stays in the pull-down.
        #expect(viewModel.loggablePlannedSwims.map(\.id) == [planned.id])
        #expect(viewModel.plannedSwim?.id == planned.id)
        #expect(viewModel.draft.scheduledSwimID == planned.id)
    }

    @Test func appleHealthSwimsKeepHealthsStartDistanceAndTime() async {
        let health = SwimSession(
            startedAt: now - 7_200,
            source: .appleHealth,
            recorded: RecordedTotals(metres: 1_500, seconds: 1_800)
        )
        let repository = RecordingRepository()
        let poolID = UUID()
        let planned = ScheduledSwim(poolID: poolID, poolName: "Piscine Test", startsAt: now - 7_500,
                                    endsAt: now - 3_600)
        repository.planned = [planned]
        let viewModel = LogSwimViewModel(
            repository: repository,
            locator: FixedPostalCodeLocator(fixedLocation: nil),
            editing: health,
            now: { self.now }
        )
        await viewModel.load(postalCode: "")
        #expect(viewModel.locksRecordedValues)
        // A fresh import has no workout and can still be saved.
        #expect(viewModel.canSave)

        // The start is tried and ignored; the planned swim, workout and notes go through.
        viewModel.startedAt = now - 60
        viewModel.plannedSwimID = planned.id
        viewModel.notes = "Changed"
        viewModel.setWorkout([.exercise(SwimExercise(stroke: .butterfly, metres: 400, durationSeconds: 600))])

        let draft = viewModel.draft
        #expect(draft.id == health.id)
        #expect(draft.source == .appleHealth)
        #expect(draft.startedAt == health.startedAt)
        #expect(draft.location == .pool(id: poolID, name: "Piscine Test"))
        #expect(draft.scheduledSwimID == planned.id)
        #expect(draft.notes == "Changed")
        #expect(draft.totalMetres == 1_500)
        #expect(draft.totalSeconds == 1_800)
        #expect(draft.allExercises.map(\.stroke) == [.butterfly])
    }

    @Test func aSwimOverlappingAnotherLogCantBeSaved() async {
        let repository = RecordingRepository()
        repository.saved = [SwimSession(
            startedAt: now - 3_600,
            items: [.exercise(SwimExercise(metres: 1_000, durationSeconds: 1_800))]
        )]
        let viewModel = makeViewModel(repository)
        await viewModel.load(postalCode: "")
        viewModel.startedAt = now - 3_000
        viewModel.quickLog(SwimExercise(metres: 500, durationSeconds: 600))

        #expect(viewModel.overlappingSwim != nil)
        #expect(!viewModel.canSave)
        #expect(await viewModel.save() == false)

        viewModel.startedAt = now - 1_200
        #expect(viewModel.overlappingSwim == nil)
        #expect(viewModel.canSave)
    }

    @Test func twoLogsAtTheSameMinuteOverlapEvenWithoutTimes() {
        let first = SwimSession(startedAt: now, items: [.exercise(SwimExercise(metres: 500))])
        let second = SwimSession(startedAt: now + 30, items: [.exercise(SwimExercise(metres: 800))])
        let later = SwimSession(startedAt: now + 60, items: [.exercise(SwimExercise(metres: 800))])
        #expect(first.overlaps(second))
        #expect(!first.overlaps(later))
    }
}
