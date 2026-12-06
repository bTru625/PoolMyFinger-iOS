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
///
/// When the score rose (`change`), it plays a short animation (decided 2026-12-05): "+5" fades
/// in at the top right with two buzzes, the digits roll from the old score to the new one like
/// an odometer, then "+5" fades out with two more buzzes. The "+5" is `accent` with
/// `onHighlight` text (6.9:1 in light mode, 9.6:1 in dark; coral text straight on the card would
/// be only 1.9:1 in light mode).
struct CFloCard: View {
    /// nil when there's no score to show.
    let score: Int?
    /// A rise to play now; nil shows the score as it is. `onChangeFinished` is called when it's done.
    var change: CFloChange?
    var onChangeFinished: () -> Void = {}

    @State private var showInfo = false
    /// The digits while the animation plays; nil otherwise (then `score` shows).
    @State private var playingScore: Int?
    @State private var badgeText = ""
    @State private var isBadgeVisible = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var scoreSize: CGFloat = 48

    var body: some View {
        Button {
            showInfo = true
        } label: {
            VStack(alignment: .leading, spacing: PMFSpacing.xs) {
                Text("C.Flo")
                    .pmfEyebrow()

                Group {
                    if let shown = playingScore ?? score {
                        Text(String(shown))
                            .foregroundStyle(PMFColor.text)
                            .monospacedDigit()
                            .contentTransition(.numericText(value: Double(shown)))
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
            .overlay(alignment: .topTrailing) { changeBadge }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .task(id: change) { await play() }
        .accessibilityLabel((playingScore ?? score).map { "C.Flo score \($0)" } ?? "C.Flo, no score yet")
        .accessibilityHint("Explains what C.Flo is")
        .sheet(isPresented: $showInfo) {
            CFloInfoSheet()
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }
}

extension CFloCard {
    /// The "+5" in the top right corner.
    private var changeBadge: some View {
        Text(badgeText)
            .font(.caption.weight(.bold))
            .monospacedDigit()
            .foregroundStyle(PMFColor.onHighlight)
            .padding(.horizontal, PMFSpacing.s)
            .padding(.vertical, PMFSpacing.xs)
            .background(PMFColor.accent, in: Capsule())
            .padding(.top, PMFSpacing.xs)
            .padding(.trailing, PMFSpacing.s)
            .opacity(isBadgeVisible ? 1 : 0)
            .accessibilityHidden(true)
    }

    /// Fade in with two buzzes, roll the digits, fade out with two buzzes.
    private func play() async {
        guard let change else { return }
        badgeText = change.text
        playingScore = change.from
        AccessibilityNotification.Announcement("Your C.Flo score increased by \(change.points)").post()
        withAnimation(.easeOut(duration: 0.4)) { isBadgeVisible = true }
        PMFHaptics.shared.doubleBuzz()
        do {
            try await Task.sleep(for: .milliseconds(700))
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 1.4)) { playingScore = change.to }
            try await Task.sleep(for: .milliseconds(1_900))
            withAnimation(.easeIn(duration: 0.4)) { isBadgeVisible = false }
            PMFHaptics.shared.doubleBuzz()
            try await Task.sleep(for: .milliseconds(450))
        } catch {
            // Cancelled (the tab changed): start again from the top next time.
            isBadgeVisible = false
            playingScore = nil
            return
        }
        playingScore = nil
        onChangeFinished()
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

#Preview("Rise: +184") {
    CFloCard(score: 1184, change: CFloChange(from: 1000, to: 1184, weekStart: .now))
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
