//
//  SetSheet.swift
//  PMF
//

import SwiftUI

/// Add or edit a set: Add Exercise and Add Rest at the top, how many times the set repeats
/// under them, then the set's exercises and rests (drag to reorder, ⋯ to edit or delete).
/// Log Set returns it to the Log Workout view.
struct SetSheet: View {
    let isNew: Bool
    let onSave: (SwimSet) -> Void

    @State private var set: SwimSet
    @State private var itemSheet: ItemSheet?
    @State private var pendingDelete: PendingDelete?
    @Environment(\.dismiss) private var dismiss

    private enum ItemSheet: Identifiable {
        case exercise(SwimExercise, isNew: Bool)
        case rest(SwimRest, isNew: Bool)

        var id: UUID {
            switch self {
            case .exercise(let exercise, _): exercise.id
            case .rest(let rest, _): rest.id
            }
        }
    }

    init(set: SwimSet, isNew: Bool, onSave: @escaping (SwimSet) -> Void) {
        self.isNew = isNew
        self.onSave = onSave
        _set = State(initialValue: set)
    }

    var body: some View {
        NavigationStack {
            List {
                controlsCard
                    .workoutListRow()

                ForEach(set.items) { item in
                    row(for: item)
                        .workoutListRow()
                }
                .onMove { source, destination in
                    set.items.move(fromOffsets: source, toOffset: destination)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .pmfScreenBackground()
            .navigationTitle(isNew ? "Add Set" : "Edit Set")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Log Set") {
                        onSave(set)
                        dismiss()
                    }
                    .disabled(!set.isValid)
                }
            }
            .sheet(item: $itemSheet) { sheet in
                switch sheet {
                case .exercise(let exercise, let isNew):
                    ExerciseSheet(exercise: exercise, isNew: isNew, allowsRest: false) { saved in
                        set.items.upsert(.exercise(saved))
                    }
                case .rest(let rest, let isNew):
                    RestSheet(rest: rest, isNew: isNew) { saved in
                        set.items.upsert(.rest(saved))
                    }
                }
            }
            .deleteConfirmation($pendingDelete) { id in
                set.items.remove(id: id)
            }
        }
        .presentationDragIndicator(.visible)
    }

    /// Spacing between the buttons and the stepper matches the card's padding.
    private var controlsCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.l) {
            HStack(spacing: PMFSpacing.m) {
                Button("Add Exercise") {
                    itemSheet = .exercise(SwimExercise(), isNew: true)
                }
                .buttonStyle(.pmfSecondary)
                Button("Add Rest") {
                    itemSheet = .rest(SwimRest(seconds: 0), isNew: true)
                }
                .buttonStyle(.pmfSecondary)
            }
            Stepper(value: $set.rounds, in: SwimSet.roundsRange) {
                Text(set.rounds == 1 ? "Don't repeat set" : "Repeat set × \(set.rounds)")
                    .font(PMFFont.body)
                    .foregroundStyle(PMFColor.text)
            }
        }
        .pmfCard(padding: PMFSpacing.l)
    }

    @ViewBuilder
    private func row(for item: SwimSetItem) -> some View {
        switch item {
        case .exercise(let exercise):
            DraggableItemRow(
                editTitle: "Edit exercise",
                deleteTitle: "Delete exercise",
                onEdit: { itemSheet = .exercise(exercise, isNew: false) },
                onDelete: { pendingDelete = PendingDelete(id: exercise.id, noun: "exercise") },
                onMove: { moveItem(id: exercise.id, by: $0) }
            ) {
                ExerciseSummary(exercise: exercise)
            }
        case .rest(let rest):
            DraggableItemRow(
                editTitle: "Edit rest",
                deleteTitle: "Delete rest",
                onEdit: { itemSheet = .rest(rest, isNew: false) },
                onDelete: { pendingDelete = PendingDelete(id: rest.id, noun: "rest") },
                onMove: { moveItem(id: rest.id, by: $0) }
            ) {
                RestSummary(rest: rest)
            }
        }
    }

    private func moveItem(id: UUID, by offset: Int) {
        guard let index = set.items.firstIndex(where: { $0.id == id }) else { return }
        let target = index + offset
        guard set.items.indices.contains(target) else { return }
        set.items.swapAt(index, target)
    }
}

#Preview {
    Color.clear.sheet(isPresented: .constant(true)) {
        SetSheet(
            set: SwimSet(rounds: 3, items: [
                .exercise(SwimExercise(stroke: .kick, metres: 50)),
                .rest(SwimRest(seconds: 20)),
                .exercise(SwimExercise(stroke: .frontCrawl, metres: 100, durationSeconds: 110)),
            ]),
            isNew: false
        ) { _ in }
    }
}
