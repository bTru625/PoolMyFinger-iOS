//
//  CFloCard.swift
//  PMF
//

import SwiftUI

/// The C.Flo score: a square with no background, the word "C.Flo" top left and the number
/// large in the middle. Tapping anywhere on it opens the explanation sheet. Sits beside the
/// Next swim card inside Home's top container.
/// Shows a number only; the score itself comes from the dashboard data.
struct CFloCard: View {
    /// nil when there's no score to show.
    let score: Int?

    @State private var showInfo = false
    @ScaledMetric(relativeTo: .largeTitle) private var scoreSize: CGFloat = 52

    var body: some View {
        Button {
            showInfo = true
        } label: {
            ZStack {
                Group {
                    if let score {
                        Text(String(score))
                            .foregroundStyle(PMFColor.text)
                            .monospacedDigit()
                    } else {
                        Text("—")
                            .foregroundStyle(PMFColor.textSecondary)
                    }
                }
                .font(.system(size: scoreSize, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .topLeading) {
                Text("C.Flo")
                    .pmfEyebrow()
            }
            .padding(PMFSpacing.l)
            .aspectRatio(1, contentMode: .fit)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(score.map { "C.Flo score \($0)" } ?? "C.Flo, no score yet")
        .accessibilityHint("Explains what C.Flo is")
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
    CFloCard(score: 1184)
        .frame(width: 180)
        .padding()
        .pmfScreenBackground()
}

#Preview("No score") {
    CFloCard(score: nil)
        .frame(width: 180)
        .padding()
        .pmfScreenBackground()
}

#Preview("Sheet") {
    CFloInfoSheet()
}
