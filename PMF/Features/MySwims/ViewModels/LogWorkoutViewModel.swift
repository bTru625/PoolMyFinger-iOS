//
//  LogWorkoutViewModel.swift
//  PMF
//

import SwiftUI

/// The Log Workout view (Manually Log): a draft of the workout's exercises and sets. Nothing
/// reaches Log a swim until Save Log.
@MainActor
@Observable
final class LogWorkoutViewModel {
    private(set) var items: [WorkoutItem]

    init(items: [WorkoutItem] = []) {
        self.items = items
    }

    /// Adds a new exercise or replaces the one with the same id.
    func saveExercise(_ exercise: SwimExercise) {
        items.upsert(.exercise(exercise))
    }

    /// Adds a new set or replaces the one with the same id.
    func saveSet(_ set: SwimSet) {
        items.upsert(.set(set))
    }

    func delete(id: UUID) {
        items.remove(id: id)
    }

    /// Drag to reorder.
    func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        items.move(fromOffsets: source, toOffset: destination)
    }

    /// Moves an item one place up (-1) or down (+1); for VoiceOver.
    func move(id: UUID, by offset: Int) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        let target = index + offset
        guard items.indices.contains(target) else { return }
        items.swapAt(index, target)
    }

    /// Save Log needs at least one item, and everything filled in.
    var canSave: Bool {
        !items.isEmpty && items.allSatisfy(\.isValid)
    }
}
