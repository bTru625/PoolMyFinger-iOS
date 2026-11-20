//
//  CFloCard.swift
//  PMF
//

import SwiftUI

/// The C.Flo score at the top of Home, with a hint button that explains it.
/// Shows a number only; the score itself comes from the dashboard data.
struct CFloCard: View {
    /// nil when there's no score to show.
    let score: Int?
    let hasGoal: Bool

    @State private var showInfo = false

    var body: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.xs) {
            Text("C.Flo")
                .pmfEyebrow()

            if let score {
                Text(String(score))
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .foregroundStyle(PMFColor.text)
                    .monospacedDigit()
                    .accessibilityLabel("C.Flo score \(score)")
            } else {
                Text("—")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .foregroundStyle(PMFColor.textSecondary)
                    .accessibilityHidden(true)
                Text(hasGoal
                     ? "Your C.Flo appears after your first week with a goal."
                     : "Set a weekly swim goal to start your C.Flo.")
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard()
        .overlay(alignment: .topTrailing) {
            Button {
                showInfo = true
            } label: {
                Image(systemName: "questionmark.circle")
                    .font(.title3)
                    .foregroundStyle(PMFColor.primary)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .padding(PMFSpacing.s)
            .accessibilityLabel("What is C.Flo?")
        }
        .sheet(isPresented: $showInfo) {
            CFloInfoSheet()
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }
}

/// Bottom sheet with a short explanation of the score.
struct CFloInfoSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PMFSpacing.m) {
                    Text("C.Flo is your consistency score. It rewards swimming steadily, week after week, more than the occasional big week.")
                    Text("It goes up when you meet your weekly swim goal and dips a little when you miss a week. Doing part of your goal still counts.")
                    Text("Everyone starts at 1000. Your score appears once you've set a weekly goal.")
                }
                .font(PMFFont.body)
                .foregroundStyle(PMFColor.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(PMFSpacing.l)
            }
            .navigationTitle("What is C.Flo?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

#Preview("Score") {
    CFloCard(score: 1184, hasGoal: true)
        .padding()
        .pmfScreenBackground()
}

#Preview("No goal") {
    CFloCard(score: nil, hasGoal: false)
        .padding()
        .pmfScreenBackground()
}

#Preview("Sheet") {
    CFloInfoSheet()
}
