//
//  NextSwimCard.swift
//  PMF
//

import SwiftUI

/// The next planned swim on Home, a square card beside the C.Flo score: date and time, pool,
/// and the Swim Buddy if paired. The pool name links to that pool's page.
/// Coral fill: `accent2` is the coral made to sit behind text in light and dark mode
/// (`accent` is too light behind dark mode's light text).
struct NextSwimCard: View {
    let swim: ScheduledSwim?
    let now: Date

    @Environment(\.poolDetailDestination) private var poolDetailDestination

    var body: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.s) {
            Text("Next swim")
                .font(PMFFont.eyebrow)
                .textCase(.uppercase)
                .tracking(1.2)
                .foregroundStyle(PMFColor.text.opacity(0.8))

            if let swim {
                VStack(spacing: 2) {
                    Text(swim.dayLabel(at: now))
                        .font(PMFFont.headline)
                        .minimumScaleFactor(0.7)
                        .lineLimit(1)
                    Text(swim.timeRange)
                        .font(.headline)
                        .minimumScaleFactor(0.7)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .foregroundStyle(PMFColor.text)

                // Opens the pool's page (S4). Underlined so it reads as a link.
                NavigationLink {
                    poolDetailDestination(swim.poolID)
                } label: {
                    Label {
                        Text(swim.poolName).underline()
                    } icon: {
                        Image(systemName: "mappin.and.ellipse")
                    }
                    .font(PMFFont.secondary)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(PMFColor.text)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the pool's page")

                if let buddy = swim.swimmingWith {
                    Label("With \(buddy.shownName)", systemImage: "person.2.fill")
                        .font(PMFFont.secondary)
                        .lineLimit(2)
                        .foregroundStyle(PMFColor.text)
                }
            } else {
                // H6 empty state. TODO: add the "Find a swim" button (opens Swim Times).
                Text("Nothing planned yet")
                    .font(.headline)
                    .foregroundStyle(PMFColor.text)
                Text("Plan a swim from any pool in Swim Times.")
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.text.opacity(0.8))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(PMFSpacing.l)
        .background(PMFColor.accent2, in: RoundedRectangle(cornerRadius: PMFRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PMFRadius.card, style: .continuous)
                .strokeBorder(PMFColor.accent.opacity(0.6), lineWidth: 1)
        )
        .aspectRatio(1, contentMode: .fit)
    }
}

#Preview("Next swim") {
    let start = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
    NavigationStack {
    NextSwimCard(
        swim: ScheduledSwim(
            poolID: UUID(),
            poolName: "Piscine Test Ville-Marie",
            startsAt: start,
            endsAt: start.addingTimeInterval(5400),
            swimmingWith: SwimBuddy(username: "test_ana", displayName: "Ana (test)", status: .accepted, since: Date())
        ),
        now: Date()
    )
    .frame(width: 180)
    .padding()
    .pmfScreenBackground()
    }
}

#Preview("Nothing planned") {
    NextSwimCard(swim: nil, now: Date())
        .frame(width: 180)
        .padding()
        .pmfScreenBackground()
}
