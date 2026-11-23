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

// MARK: - Read-only and stroke-only workouts

/// The swim step by step with repeats expanded (a, b, c, b, c ...), read only. Used in a swim's
/// details.
struct ExpandedWorkout: View {
    let session: SwimSession

    var body: some View {
        VStack(spacing: PMFSpacing.s) {
            ForEach(Array(session.segments.enumerated()), id: \.offset) { _, segment in
                Group {
                    switch segment {
                    case .swim(let exercise):
                        row(title: exercise.stroke.title, detail: Self.swimDetail(exercise))
                    case .rest(let seconds):
                        row(title: "Rest", detail: SwimTimeText.clock(seconds))
                    }
                }
                .padding(PMFSpacing.m)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(PMFColor.tint, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
            }
        }
    }

    private func row(title: String, detail: String) -> some View {
        HStack {
            Text(title)
                .font(PMFFont.body.weight(.semibold))
                .foregroundStyle(PMFColor.text)
            Spacer(minLength: PMFSpacing.s)
            Text(detail)
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
        }
    }

    /// "400 m · 8:00", leaving out what wasn't given (rest is its own step).
    static func swimDetail(_ exercise: SwimExercise) -> String {
        var parts: [String] = []
        if let metres = exercise.metres { parts.append(SwimTimeText.metres(metres)) }
        if let seconds = exercise.durationSeconds { parts.append(SwimTimeText.clock(seconds)) }
        return parts.joined(separator: " · ")
    }
}

/// An Apple Health workout while editing: distances, times, rests and repeats are shown but
/// fixed, and each exercise gets a stroke pull-down. Nothing can be added, moved or deleted.
struct StrokeOnlyWorkout: View {
    let items: [WorkoutItem]
    let onStroke: (Stroke, UUID) -> Void

    var body: some View {
        VStack(spacing: PMFSpacing.s) {
            ForEach(items) { item in
                switch item {
                case .exercise(let exercise):
                    StrokeOnlyExerciseRow(exercise: exercise, onStroke: onStroke)
                case .set(let set):
                    VStack(alignment: .leading, spacing: PMFSpacing.s) {
                        HStack {
                            Text("Set")
                                .font(PMFFont.body.weight(.semibold))
                                .foregroundStyle(PMFColor.text)
                            Spacer(minLength: PMFSpacing.s)
                            PMFChip(text: "× \(set.rounds)")
                        }
                        ForEach(set.items) { setItem in
                            switch setItem {
                            case .exercise(let exercise):
                                StrokeOnlyExerciseRow(exercise: exercise, onStroke: onStroke)
                            case .rest(let rest):
                                RestSummary(rest: rest)
                                    .padding(PMFSpacing.m)
                                    .background(PMFColor.surface, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
                            }
                        }
                    }
                    .padding(PMFSpacing.m)
                    .background(PMFColor.tint, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
                }
            }
        }
    }
}

/// One exercise of an Apple Health workout: its distance, time and repeats as text, and the
/// stroke as a pull-down.
struct StrokeOnlyExerciseRow: View {
    let exercise: SwimExercise
    let onStroke: (Stroke, UUID) -> Void

    var body: some View {
        HStack(spacing: PMFSpacing.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(exercise.detailText)
                    .font(PMFFont.body)
                    .foregroundStyle(PMFColor.text)
                if exercise.repeatCount > 1 {
                    Text("× \(exercise.repeatCount)")
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                }
            }
            Spacer(minLength: PMFSpacing.s)
            Menu {
                Picker("Stroke", selection: Binding(
                    get: { exercise.stroke },
                    set: { onStroke($0, exercise.id) }
                )) {
                    ForEach(Stroke.allCases) { stroke in
                        Text(stroke.title).tag(stroke)
                    }
                }
            } label: {
                HStack(spacing: PMFSpacing.xs) {
                    Text(exercise.stroke.title)
                        .font(PMFFont.body.weight(.semibold))
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption.weight(.semibold))
                        .accessibilityHidden(true)
                }
                .foregroundStyle(PMFColor.primary)
            }
            .accessibilityLabel("Stroke, \(exercise.stroke.title)")
        }
        .padding(PMFSpacing.m)
        .background(PMFColor.tint, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
    }
}
