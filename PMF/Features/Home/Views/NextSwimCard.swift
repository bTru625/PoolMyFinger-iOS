//
//  NextSwimCard.swift
//  PMF
//

import SwiftUI

/// The next planned swim on Home: date and time, pool, and the Swim Buddy if paired. The pool
/// name links to that pool's page. Filled with the primary colour (teal), with `onPrimary` text.
///
/// Two layouts: `.square` sits beside the C.Flo score (no weekly goal); `.row` is a full-width
/// horizontal card, like a row of the Upcoming swims list (with a weekly goal).
struct NextSwimCard: View {
    enum Layout {
        case square
        case row
    }

    let swim: ScheduledSwim?
    let now: Date
    var layout: Layout = .square

    @Environment(\.poolDetailDestination) private var poolDetailDestination

    var body: some View {
        switch layout {
        case .square: square
        case .row: row
        }
    }

    // MARK: Square

    private var square: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.s) {
            eyebrow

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
                .foregroundStyle(PMFColor.onPrimary)

                poolLink(swim, font: PMFFont.secondary, lineLimit: 3)
                buddyLabel(swim, font: PMFFont.secondary)
            } else {
                emptyState
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(PMFSpacing.l)
        .background(fill)
        .aspectRatio(1, contentMode: .fit)
    }

    // MARK: Row

    private var row: some View {
        HStack(spacing: PMFSpacing.m) {
            if let swim {
                VStack(spacing: 0) {
                    Text(swim.startsAt.formatted(.dateTime.weekday(.abbreviated)))
                        .font(.caption2.weight(.bold))
                        .textCase(.uppercase)
                    Text(swim.startsAt.formatted(.dateTime.day()))
                        .font(.title3.weight(.bold))
                }
                .foregroundStyle(PMFColor.onPrimary)
                .frame(minWidth: 44)
                .padding(.vertical, PMFSpacing.xs)
                .background(
                    PMFColor.onPrimary.opacity(0.2),
                    in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous)
                )
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    eyebrow
                    Text("\(swim.dayLabel(at: now)) · \(swim.timeRange)")
                        .font(PMFFont.body.weight(.semibold))
                        .foregroundStyle(PMFColor.onPrimary)
                    poolLink(swim, font: PMFFont.secondary, lineLimit: 1)
                    buddyLabel(swim, font: .caption)
                }
            } else {
                VStack(alignment: .leading, spacing: PMFSpacing.xs) {
                    eyebrow
                    emptyState
                }
            }
            Spacer(minLength: 0)
        }
        .padding(PMFSpacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(fill)
    }

    // MARK: Pieces

    private var fill: some View {
        RoundedRectangle(cornerRadius: PMFRadius.card, style: .continuous)
            .fill(PMFColor.primary)
    }

    private var eyebrow: some View {
        Text("Next swim")
            .font(PMFFont.eyebrow)
            .textCase(.uppercase)
            .tracking(1.2)
            .foregroundStyle(PMFColor.onPrimary.opacity(0.8))
    }

    /// Opens the pool's page (S4). Underlined so it reads as a link.
    private func poolLink(_ swim: ScheduledSwim, font: Font, lineLimit: Int) -> some View {
        NavigationLink {
            poolDetailDestination(swim.poolID)
        } label: {
            Label {
                Text(swim.poolName).underline()
            } icon: {
                Image(systemName: "mappin.and.ellipse")
            }
            .font(font)
            .lineLimit(lineLimit)
            .multilineTextAlignment(.leading)
            .foregroundStyle(PMFColor.onPrimary)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the pool's page")
    }

    @ViewBuilder
    private func buddyLabel(_ swim: ScheduledSwim, font: Font) -> some View {
        if let buddy = swim.swimmingWith {
            Label("With \(buddy.shownName)", systemImage: "person.2.fill")
                .font(font)
                .lineLimit(2)
                .foregroundStyle(PMFColor.onPrimary)
        }
    }

    /// H6 empty state. TODO: add the "Find a swim" button (opens Swim Times).
    @ViewBuilder
    private var emptyState: some View {
        Text("Nothing planned yet")
            .font(.headline)
            .foregroundStyle(PMFColor.onPrimary)
        Text("Plan a swim from any pool in Swim Times.")
            .font(PMFFont.secondary)
            .foregroundStyle(PMFColor.onPrimary.opacity(0.85))
    }
}

private func previewSwim() -> ScheduledSwim {
    let start = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
    return ScheduledSwim(
        poolID: UUID(),
        poolName: "Piscine Test Ville-Marie",
        startsAt: start,
        endsAt: start.addingTimeInterval(5400),
        swimmingWith: SwimBuddy(username: "test_ana", displayName: "Ana (test)", status: .accepted, since: Date())
    )
}

#Preview("Square") {
    NavigationStack {
        NextSwimCard(swim: previewSwim(), now: Date())
            .frame(width: 180)
            .padding()
            .pmfScreenBackground()
    }
}

#Preview("Row") {
    NavigationStack {
        NextSwimCard(swim: previewSwim(), now: Date(), layout: .row)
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

#Preview("Nothing planned, row") {
    NextSwimCard(swim: nil, now: Date(), layout: .row)
        .padding()
        .pmfScreenBackground()
}
