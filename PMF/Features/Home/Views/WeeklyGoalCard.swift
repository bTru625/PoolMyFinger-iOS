//
//  WeeklyGoalCard.swift
//  PMF
//

import SwiftUI

/// Progress toward the week's goal: a ring that fills up, with the goal's figures in the
/// middle and "Weekly Goal" top left. No background of its own; it sits beside the C.Flo
/// score inside Home's top container.
struct WeeklyGoalCard: View {
    let progress: WeeklyGoalProgress

    private let ringWidth: CGFloat = 8

    var body: some View {
        ring
            // Keeps the ring clear of the label in the top-left corner.
            .padding(.top, 20)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .topLeading) {
                Text("Weekly Goal")
                    .pmfEyebrow()
            }
            .padding(PMFSpacing.l)
            .aspectRatio(1, contentMode: .fit)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Weekly goal")
            .accessibilityValue("\(progress.text), \(progress.percent) percent")
    }

    private var ring: some View {
        ZStack {
            Circle()
                .stroke(PMFColor.tint, lineWidth: ringWidth)
            // Goal progress is one of the moments the coral accent is reserved for.
            if progress.fraction > 0 {
                Circle()
                    .trim(from: 0, to: progress.fraction)
                    .stroke(PMFColor.accent, style: StrokeStyle(lineWidth: ringWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            VStack(spacing: 0) {
                ForEach(Array(progress.lines.enumerated()), id: \.offset) { index, line in
                    // The middle line holds the figures, so it's the biggest.
                    let isFigure = index == 1
                    Text(line)
                        .font(isFigure ? .subheadline.weight(.bold) : .caption)
                        .foregroundStyle(isFigure ? PMFColor.text : PMFColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .multilineTextAlignment(.center)
            .padding(PMFSpacing.s + ringWidth)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

#Preview("Frequency") {
    WeeklyGoalCard(progress: WeeklyGoalProgress(
        goal: WeeklyGoal(kind: .swims, target: 5),
        progress: WeekProgress(swims: 3, metres: 7_400, minutes: 150)
    ))
    .frame(width: 180)
    .padding()
    .pmfScreenBackground()
}

#Preview("Distance") {
    WeeklyGoalCard(progress: WeeklyGoalProgress(
        goal: WeeklyGoal(kind: .distance, target: 11_000),
        progress: WeekProgress(swims: 3, metres: 7_400, minutes: 150)
    ))
    .frame(width: 180)
    .padding()
    .pmfScreenBackground()
}

#Preview("Duration, goal met") {
    WeeklyGoalCard(progress: WeeklyGoalProgress(
        goal: WeeklyGoal(kind: .duration, target: 120),
        progress: WeekProgress(swims: 3, metres: 7_400, minutes: 150)
    ))
    .frame(width: 180)
    .padding()
    .pmfScreenBackground()
}
