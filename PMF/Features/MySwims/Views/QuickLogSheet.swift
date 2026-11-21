//
//  QuickLogSheet.swift
//  PMF
//

import SwiftUI

/// Quick Log (F5): one Mixed entry for the whole swim, with a distance, a time or both.
struct QuickLogSheet: View {
    let onSave: (SwimExercise) -> Void

    @State private var draft = ExerciseDraft(SwimExercise(stroke: .mixed))
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PMFSpacing.l) {
                    Text("One entry for the whole swim. Add a distance, a time or both.")
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                    VStack(alignment: .leading, spacing: PMFSpacing.m) {
                        Text("Distance and time").pmfEyebrow()
                        HStack(spacing: PMFSpacing.s) {
                            WorkoutNumberField(label: "Distance", text: $draft.metres, placeholder: "0")
                            Text("m")
                                .font(PMFFont.body)
                                .foregroundStyle(PMFColor.textSecondary)
                        }
                        WorkoutTimeFields(label: "Time", minutes: $draft.durationMinutes, seconds: $draft.durationSeconds)
                        Text(draft.isValid ? "Distance or time is enough." : "Add a distance or a time.")
                            .font(PMFFont.secondary)
                            .foregroundStyle(PMFColor.textSecondary)
                    }
                    .pmfCard(padding: PMFSpacing.l)
                }
                .padding(PMFSpacing.l)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Quick log")
            .navigationBarTitleDisplayMode(.inline)
            .pmfScreenBackground()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        onSave(draft.exercise)
                        dismiss()
                    }
                    .disabled(!draft.isValid)
                }
            }
        }
        .presentationDragIndicator(.visible)
    }
}

#Preview {
    Color.clear.sheet(isPresented: .constant(true)) {
        QuickLogSheet { _ in }
    }
}
