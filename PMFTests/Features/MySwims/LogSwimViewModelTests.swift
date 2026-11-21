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
        func saveSession(_ session: SwimSession) async throws { saved.append(session) }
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
}
