//
//  LogWorkoutViewModelTests.swift
//  PMFTests
//

import Foundation
import Testing
@testable import PMF

@MainActor
struct LogWorkoutViewModelTests {
    @Test func addEditMoveAndDelete() {
        let viewModel = LogWorkoutViewModel()
        #expect(!viewModel.canSave)

        var exercise = SwimExercise(stroke: .frontCrawl, metres: 400)
        let set = SwimSet(rounds: 3, items: [.exercise(SwimExercise(stroke: .kick, metres: 50))])
        viewModel.saveExercise(exercise)
        viewModel.saveSet(set)
        #expect(viewModel.items.map(\.id) == [exercise.id, set.id])
        #expect(viewModel.canSave)

        exercise.metres = 500
        viewModel.saveExercise(exercise)
        #expect(viewModel.items.count == 2)
        #expect(viewModel.items.first == .exercise(exercise))

        viewModel.move(fromOffsets: IndexSet(integer: 1), toOffset: 0)
        #expect(viewModel.items.map(\.id) == [set.id, exercise.id])
        viewModel.move(id: set.id, by: 1)
        #expect(viewModel.items.map(\.id) == [exercise.id, set.id])
        viewModel.move(id: set.id, by: 1)  // already last
        #expect(viewModel.items.map(\.id) == [exercise.id, set.id])

        viewModel.delete(id: exercise.id)
        #expect(viewModel.items.map(\.id) == [set.id])
    }

    @Test func cantSaveASetWithoutAnExercise() {
        let viewModel = LogWorkoutViewModel(items: [.set(SwimSet(items: [.rest(SwimRest(seconds: 30))]))])
        #expect(!viewModel.canSave)
    }

    @Test func restToggleOffDropsTheRest() {
        var draft = ExerciseDraft(SwimExercise(metres: 100))
        #expect(!draft.hasRest)
        draft.restSeconds = "30"
        #expect(draft.exercise.restSeconds == nil)
        draft.hasRest = true
        #expect(draft.exercise.restSeconds == 30)
    }
}
