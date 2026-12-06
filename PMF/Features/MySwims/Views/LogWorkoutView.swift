//
//  LogWorkoutView.swift
//  PMF
//

import SwiftUI

/// Log Workout (Manually Log), pushed from Log a swim. Add Exercise and Add Set at the top, then
/// the workout's exercises and sets as cards (drag to reorder, ⋯ to edit or delete). Save Log
/// sends the workout back to Log a swim; going back without saving keeps what was there before.
struct LogWorkoutView: View {
    let onSave: ([WorkoutItem]) -> Void

    @State private var viewModel: LogWorkoutViewModel
    @State private var sheet: WorkoutSheet?
    @State private var pendingDelete: PendingDelete?
    @Environment(\.dismiss) private var dismiss

    private enum WorkoutSheet: Identifiable {
        case exercise(SwimExercise, isNew: Bool)
        case set(SwimSet, isNew: Bool)

        var id: UUID {
            switch self {
            case .exercise(let exercise, _): exercise.id
            case .set(let set, _): set.id
            }
        }
    }

    init(items: [WorkoutItem], onSave: @escaping ([WorkoutItem]) -> Void) {
        self.onSave = onSave
        _viewModel = State(initialValue: LogWorkoutViewModel(items: items))
    }

    var body: some View {
        List {
            addButtons
                .workoutListRow()

            ForEach(viewModel.items) { item in
                row(for: item)
                    .workoutListRow()
            }
            .onMove { viewModel.move(fromOffsets: $0, toOffset: $1) }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .pmfScreenBackground()
        .navigationTitle("Log Workout")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save Log") {
                    onSave(viewModel.items)
                    dismiss()
                }
                .disabled(!viewModel.canSave)
            }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .exercise(let exercise, let isNew):
                ExerciseSheet(exercise: exercise, isNew: isNew, allowsRest: true) { saved in
                    viewModel.saveExercise(saved)
                }
            case .set(let set, let isNew):
                SetSheet(set: set, isNew: isNew) { saved in
                    viewModel.saveSet(saved)
                }
            }
        }
        .deleteConfirmation($pendingDelete) { id in
            viewModel.delete(id: id)
        }
    }

    private var addButtons: some View {
        HStack(spacing: PMFSpacing.m) {
            Button("Add Exercise") {
                sheet = .exercise(SwimExercise(), isNew: true)
            }
            .buttonStyle(.pmfSecondary)
            Button("Add Set") {
                sheet = .set(SwimSet(rounds: 2), isNew: true)
            }
            .buttonStyle(.pmfSecondary)
        }
        .padding(.vertical, PMFSpacing.s)
    }

    @ViewBuilder
    private func row(for item: WorkoutItem) -> some View {
        switch item {
        case .exercise(let exercise):
            DraggableItemRow(
                editTitle: "Edit exercise",
                deleteTitle: "Delete exercise",
                onEdit: { sheet = .exercise(exercise, isNew: false) },
                onDelete: { pendingDelete = PendingDelete(id: exercise.id, noun: "exercise") },
                onMove: { viewModel.move(id: exercise.id, by: $0) }
            ) {
                ExerciseSummary(exercise: exercise)
            }
        case .set(let set):
            DraggableItemRow(
                editTitle: "Edit set",
                deleteTitle: "Delete set",
                onEdit: { sheet = .set(set, isNew: false) },
                onDelete: { pendingDelete = PendingDelete(id: set.id, noun: "set") },
                onMove: { viewModel.move(id: set.id, by: $0) }
            ) {
                SetSummary(set: set)
            }
        }
    }
}

#Preview("Empty") {
    NavigationStack {
        LogWorkoutView(items: []) { _ in }
    }
}

#Preview("With a set") {
    NavigationStack {
        LogWorkoutView(items: [
            .exercise(SwimExercise(stroke: .frontCrawl, metres: 400, durationSeconds: 480, restSeconds: 60)),
            .set(SwimSet(rounds: 4, items: [
                .exercise(SwimExercise(stroke: .kick, metres: 50, durationSeconds: 70)),
                .rest(SwimRest(seconds: 20)),
            ])),
        ]) { _ in }
    }
}
