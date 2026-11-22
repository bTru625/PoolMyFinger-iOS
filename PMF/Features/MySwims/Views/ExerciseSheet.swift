//
//  ExerciseSheet.swift
//  PMF
//

import SwiftUI

/// Add or edit one exercise (F6), from the Log Workout view or the Add Set sheet: stroke
/// (pull-down), distance and time, rest (toggle, off by default; not shown inside a set) and
/// repeats.
struct ExerciseSheet: View {
    let isNew: Bool
    /// False inside a set, where rests are their own items.
    let allowsRest: Bool
    let onSave: (SwimExercise) -> Void

    @State private var draft: ExerciseDraft
    @Environment(\.dismiss) private var dismiss

    init(exercise: SwimExercise, isNew: Bool, allowsRest: Bool, onSave: @escaping (SwimExercise) -> Void) {
        self.isNew = isNew
        self.allowsRest = allowsRest
        self.onSave = onSave
        _draft = State(initialValue: ExerciseDraft(exercise))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PMFSpacing.l) {
                    strokeCard
                    amountsCard
                    if allowsRest {
                        restCard
                    }
                    repeatCard
                }
                .padding(PMFSpacing.l)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(isNew ? "Add Exercise" : "Edit Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .pmfScreenBackground()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isNew ? "Add" : "Save") {
                        var exercise = draft.exercise
                        if !allowsRest { exercise.restSeconds = nil }
                        onSave(exercise)
                        dismiss()
                    }
                    .disabled(!draft.isValid)
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    private var strokeCard: some View {
        HStack {
            Text("Stroke")
                .font(PMFFont.body)
                .foregroundStyle(PMFColor.text)
            Spacer()
            Picker("Stroke", selection: $draft.stroke) {
                ForEach(Stroke.allCases) { stroke in
                    Text(stroke.title).tag(stroke)
                }
            }
            .pickerStyle(.menu)
            .tint(PMFColor.primary)
        }
        .pmfCard(padding: PMFSpacing.l)
    }

    private var amountsCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Distance and time").pmfEyebrow()
            HStack(spacing: PMFSpacing.s) {
                WorkoutNumberField(label: "Distance", text: $draft.metres, placeholder: "0")
                Text("m")
                    .font(PMFFont.body)
                    .foregroundStyle(PMFColor.textSecondary)
            }
            WorkoutTimeFields(label: "Time", minutes: $draft.durationMinutes, seconds: $draft.durationSeconds)
        }
        .pmfCard(padding: PMFSpacing.l)
    }

    private var restCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Toggle("Rest", isOn: $draft.hasRest.animation())
                .font(PMFFont.body)
                .foregroundStyle(PMFColor.text)
                .tint(PMFColor.primary)
            if draft.hasRest {
                WorkoutTimeFields(label: "Rest", minutes: $draft.restMinutes, seconds: $draft.restSeconds)
            }
        }
        .pmfCard(padding: PMFSpacing.l)
    }

    private var repeatCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Repeats").pmfEyebrow()
            Stepper(value: $draft.repeatCount, in: SwimExercise.repeatRange) {
                Text(draft.repeatCount == 1 ? "Once" : "× \(draft.repeatCount)")
                    .font(PMFFont.body)
                    .foregroundStyle(PMFColor.text)
            }
        }
        .pmfCard(padding: PMFSpacing.l)
    }
}

/// Add or edit a timed rest inside a set.
struct RestSheet: View {
    let isNew: Bool
    let onSave: (SwimRest) -> Void

    private let id: UUID
    @State private var minutes: String
    @State private var seconds: String
    @Environment(\.dismiss) private var dismiss

    init(rest: SwimRest, isNew: Bool, onSave: @escaping (SwimRest) -> Void) {
        self.isNew = isNew
        self.onSave = onSave
        id = rest.id
        _minutes = State(initialValue: rest.seconds > 0 ? String(rest.seconds / 60) : "")
        _seconds = State(initialValue: rest.seconds > 0 ? String(rest.seconds % 60) : "")
    }

    private var total: Int? {
        ExerciseDraft.seconds(minutes: minutes, seconds: seconds)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: PMFSpacing.l) {
                VStack(alignment: .leading, spacing: PMFSpacing.m) {
                    Text("Rest").pmfEyebrow()
                    WorkoutTimeFields(label: "Rest", minutes: $minutes, seconds: $seconds)
                }
                .pmfCard(padding: PMFSpacing.l)
                Spacer(minLength: 0)
            }
            .padding(PMFSpacing.l)
            .navigationTitle(isNew ? "Add Rest" : "Edit Rest")
            .navigationBarTitleDisplayMode(.inline)
            .pmfScreenBackground()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isNew ? "Add" : "Save") {
                        if let total { onSave(SwimRest(id: id, seconds: total)) }
                        dismiss()
                    }
                    .disabled(total == nil)
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}

/// A number box for the workout sheets.
struct WorkoutNumberField: View {
    let label: String
    @Binding var text: String
    let placeholder: String

    var body: some View {
        TextField(placeholder, text: $text)
            .keyboardType(.numberPad)
            .multilineTextAlignment(.center)
            .font(PMFFont.body)
            .padding(.vertical, PMFSpacing.m)
            .padding(.horizontal, PMFSpacing.m)
            .background(PMFColor.tint, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
            .accessibilityLabel(label)
    }
}

/// Minutes : seconds.
struct WorkoutTimeFields: View {
    let label: String
    @Binding var minutes: String
    @Binding var seconds: String

    var body: some View {
        HStack(spacing: PMFSpacing.s) {
            WorkoutNumberField(label: "\(label) minutes", text: $minutes, placeholder: "min")
            Text(":")
                .font(PMFFont.body)
                .foregroundStyle(PMFColor.textSecondary)
            WorkoutNumberField(label: "\(label) seconds", text: $seconds, placeholder: "sec")
        }
    }
}

#Preview("Add exercise") {
    Color.clear.sheet(isPresented: .constant(true)) {
        ExerciseSheet(exercise: SwimExercise(), isNew: true, allowsRest: true) { _ in }
    }
}

#Preview("Add rest") {
    Color.clear.sheet(isPresented: .constant(true)) {
        RestSheet(rest: SwimRest(seconds: 0), isNew: true) { _ in }
    }
}
