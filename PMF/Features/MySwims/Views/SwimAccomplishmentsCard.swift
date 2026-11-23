//
//  SwimAccomplishmentsCard.swift
//  PMF
//

import SwiftUI

/// The card at the top of My Swims: all-time swims, distance and time, then personal bests
/// (farthest swim, longest swim, best week). A best that doesn't exist yet is left out.
struct SwimAccomplishmentsCard: View {
    let accomplishments: SwimAccomplishments

    var body: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.l) {
            Text("Accomplishments")
                .pmfEyebrow()

            HStack(alignment: .top, spacing: PMFSpacing.m) {
                stat(value: accomplishments.swims.formatted(), caption: accomplishments.swims == 1 ? "Swim" : "Swims")
                stat(value: SwimTimeText.distance(accomplishments.metres), caption: "Distance")
                stat(value: SwimTimeText.hours(minutes: accomplishments.minutes), caption: "Time")
            }

            if accomplishments.hasPersonalBests {
                Divider().overlay(PMFColor.separator)
                VStack(spacing: PMFSpacing.s) {
                    if accomplishments.farthestSwimMetres > 0 {
                        best("Farthest swim", SwimTimeText.distance(accomplishments.farthestSwimMetres))
                    }
                    if accomplishments.longestSwimMinutes > 0 {
                        best("Longest swim", SwimTimeText.summary(accomplishments.longestSwimMinutes * 60))
                    }
                    if accomplishments.bestWeekMetres > 0 {
                        best("Best week", SwimTimeText.distance(accomplishments.bestWeekMetres))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard(padding: PMFSpacing.l)
    }

    private func stat(value: String, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(PMFFont.headline)
                .foregroundStyle(PMFColor.text)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(caption)
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func best(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(PMFColor.textSecondary)
            Spacer()
            Text(value)
                .font(PMFFont.body.weight(.semibold))
                .foregroundStyle(PMFColor.text)
        }
        .font(PMFFont.body)
        .accessibilityElement(children: .combine)
    }
}

#Preview("With swims") {
    SwimAccomplishmentsCard(accomplishments: SwimAccomplishments(
        swims: 48, metres: 81_400, minutes: 2_140,
        farthestSwimMetres: 3_200, longestSwimMinutes: 95, bestWeekMetres: 6_800,
        firstSwim: .now
    ))
    .padding()
    .pmfScreenBackground()
}

#Preview("No swims") {
    SwimAccomplishmentsCard(accomplishments: SwimAccomplishments())
        .padding()
        .pmfScreenBackground()
}
