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
        #expect(!viewModel.isStrokeEditOnly)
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

    @Test func appleHealthSwimsChangeStrokesPoolAndNotesOnly() {
        let first = SwimExercise(stroke: .mixed, metres: 800, durationSeconds: 1_080)
        let second = SwimExercise(stroke: .mixed, metres: 400, durationSeconds: 600)
        let health = SwimSession(
            startedAt: now - 7_200,
            items: [.exercise(first), .exercise(second)],
            source: .appleHealth
        )
        let viewModel = LogSwimViewModel(
            repository: RecordingRepository(),
            locator: FixedPostalCodeLocator(fixedLocation: nil),
            editing: health,
            now: { self.now }
        )
        #expect(viewModel.isStrokeEditOnly)

        // Date, distances and times are tried and ignored; stroke, pool and notes go through.
        viewModel.startedAt = now - 60
        viewModel.notes = "Changed"
        viewModel.pickOtherPool()
        viewModel.setWorkout([
            .exercise(SwimExercise(id: first.id, stroke: .mixed, metres: 5_000, durationSeconds: 60)),
        ])
        viewModel.setStroke(.butterfly, forExerciseID: first.id)

        let draft = viewModel.draft
        #expect(draft.id == health.id)
        #expect(draft.source == .appleHealth)
        #expect(draft.startedAt == health.startedAt)
        #expect(draft.location == .other(name: nil))
        #expect(draft.notes == "Changed")
        #expect(draft.totalMetres == 1_200)
        #expect(draft.totalSeconds == 1_680)
        #expect(draft.allExercises.map(\.stroke) == [.butterfly, .mixed])
    }

    @Test func replacingStrokesReachesExercisesInsideSets() {
        let inner = SwimExercise(stroke: .mixed, metres: 50)
        let session = SwimSession(
            startedAt: now,
            items: [.set(SwimSet(rounds: 4, items: [.exercise(inner), .rest(SwimRest(seconds: 20))]))]
        )
        let changed = session.replacingStrokes([inner.id: .kick])
        #expect(changed.allExercises.map(\.stroke) == [.kick])
        #expect(changed.totalMetres == session.totalMetres)
    }
}
