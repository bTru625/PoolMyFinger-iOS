//
//  CFloCard.swift
//  PMF
//

import SwiftUI

/// The C.Flo score: no background, not square; as wide as its column and only as tall as its
/// content, the word "C.Flo" on top (left-aligned) and the number centred below it. Tapping
/// anywhere on it opens the explanation sheet. It's the top-left block of Home's top card,
/// with `CFloPhraseCard` underneath.
/// Shows a number only; the score itself comes from the dashboard data.
struct CFloCard: View {
    /// nil when there's no score to show.
    let score: Int?

    @State private var showInfo = false
    @ScaledMetric(relativeTo: .largeTitle) private var scoreSize: CGFloat = 48

    var body: some View {
        Button {
            showInfo = true
        } label: {
            VStack(alignment: .leading, spacing: PMFSpacing.xs) {
                Text("C.Flo")
                    .pmfEyebrow()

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
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, PMFSpacing.l)
            .padding(.vertical, PMFSpacing.s)
            .frame(maxWidth: .infinity)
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

/// The encouraging phrase under the C.Flo score: small centred text with no background. It
/// fills the space left under `CFloCard` (about three lines), so phrases are kept short:
/// see `CFloPhrases.maxLength`.
struct CFloPhraseCard: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.footnote.italic())
            .foregroundStyle(PMFColor.textSecondary)
            .multilineTextAlignment(.center)
            .lineLimit(3)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, PMFSpacing.s)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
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

#Preview("Score and phrase") {
    VStack(spacing: PMFSpacing.xs) {
        CFloCard(score: 1184)
        CFloPhraseCard(text: "You're building a real habit. Keep it going!")
    }
    .frame(width: 180, height: 180)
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
