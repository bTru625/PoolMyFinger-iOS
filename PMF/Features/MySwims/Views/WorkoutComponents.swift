//
//  WorkoutComponents.swift
//  PMF
//
//  Pieces shared by Log a swim, the Log Workout view and the Add Set sheet: summaries of an
//  exercise, a rest and a set, the draggable row with its ⋯ menu, and the delete confirmation.
//

import SwiftUI

/// Stroke, then distance, time and rest, with the repeat count on the right.
struct ExerciseSummary: View {
    let exercise: SwimExercise

    var body: some View {
        HStack(spacing: PMFSpacing.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(exercise.stroke.title)
                    .font(PMFFont.body.weight(.semibold))
                    .foregroundStyle(PMFColor.text)
                Text(exercise.detailText)
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.textSecondary)
            }
            Spacer(minLength: PMFSpacing.s)
            if exercise.repeatCount > 1 {
                PMFChip(text: "× \(exercise.repeatCount)")
            }
        }
    }
}

struct RestSummary: View {
    let rest: SwimRest

    var body: some View {
        HStack {
            Text("Rest")
                .font(PMFFont.body.weight(.semibold))
                .foregroundStyle(PMFColor.text)
            Spacer(minLength: PMFSpacing.s)
            Text(SwimTimeText.clock(rest.seconds))
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
        }
    }
}

/// A set as a container of its exercises and rests.
struct SetSummary: View {
    let set: SwimSet

    var body: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.s) {
            HStack {
                Text("Set")
                    .font(PMFFont.body.weight(.semibold))
                    .foregroundStyle(PMFColor.text)
                Spacer(minLength: PMFSpacing.s)
                PMFChip(text: "× \(set.rounds)")
            }
            ForEach(set.items) { item in
                Group {
                    switch item {
                    case .exercise(let exercise): ExerciseSummary(exercise: exercise)
                    case .rest(let rest): RestSummary(rest: rest)
                    }
                }
                .padding(PMFSpacing.m)
                .background(PMFColor.surface, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
            }
        }
    }
}

/// An exercise or a set from a workout, read only.
struct WorkoutItemSummary: View {
    let item: WorkoutItem

    var body: some View {
        switch item {
        case .exercise(let exercise): ExerciseSummary(exercise: exercise)
        case .set(let set): SetSummary(set: set)
        }
    }
}

/// A horizontal card with the 6-dot grip on the left (press and drag to reorder; the list does
/// the dragging) and a ⋯ menu on the right with Edit and Delete.
struct DraggableItemRow<Content: View>: View {
    let editTitle: String
    let deleteTitle: String
    let onEdit: () -> Void
    let onDelete: () -> Void
    var onMove: ((Int) -> Void)?
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: .top, spacing: PMFSpacing.m) {
            Image(systemName: "circle.grid.2x3.fill")
                .font(.footnote)
                .foregroundStyle(PMFColor.textSecondary)
                .padding(.top, PMFSpacing.xs)
                .accessibilityHidden(true)

            content
                .frame(maxWidth: .infinity, alignment: .leading)

            Menu {
                Button(editTitle, systemImage: "pencil", action: onEdit)
                Button(deleteTitle, systemImage: "trash", role: .destructive, action: onDelete)
            } label: {
                Image(systemName: "ellipsis")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(PMFColor.textSecondary)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("More options")
        }
        .padding(PMFSpacing.m)
        .background(PMFColor.tint, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Move up") { onMove?(-1) }
        .accessibilityAction(named: "Move down") { onMove?(1) }
    }
}

/// An item waiting for the delete confirmation.
struct PendingDelete: Identifiable {
    let id: UUID
    /// "exercise", "set" or "rest".
    let noun: String
}

extension View {
    /// "Delete this exercise?" with Delete and Cancel.
    func deleteConfirmation(_ pending: Binding<PendingDelete?>, onDelete: @escaping (UUID) -> Void) -> some View {
        alert(
            "Delete this \(pending.wrappedValue?.noun ?? "item")?",
            isPresented: Binding(
                get: { pending.wrappedValue != nil },
                set: { if !$0 { pending.wrappedValue = nil } }
            ),
            presenting: pending.wrappedValue
        ) { item in
            Button("Delete", role: .destructive) { onDelete(item.id) }
            Button("Cancel", role: .cancel) {}
        }
    }
}

extension View {
    /// Row styling for cards inside a plain List.
    func workoutListRow() -> some View {
        listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: PMFSpacing.xs, leading: PMFSpacing.l, bottom: PMFSpacing.xs, trailing: PMFSpacing.l))
    }
}
