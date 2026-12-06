//
//  NextSwimCard.swift
//  PMF
//

import SwiftUI

/// The next planned swim on Home, as a full-width horizontal card like a row of the Upcoming
/// swims list: date tile, day and time, pool, and the Swim Buddy if paired. The pool name links
/// to that pool's page. Filled with the primary colour (teal), with `onPrimary` text.
struct NextSwimCard: View {
    let swim: ScheduledSwim?
    let now: Date
    /// Opens the Plan a swim sheet to edit the swim (long press). nil hides it.
    var onEdit: ((ScheduledSwim) -> Void)? = nil
    /// Opens the invite sheet (H4). nil hides it.
    var onInvite: ((ScheduledSwim) -> Void)? = nil
    /// Cancels the swim, after asking (H3, H5). nil hides it.
    var onCancel: ((ScheduledSwim, PlannedSwimDeleteScope) -> Void)? = nil
    /// Opens the swim's page (tap anywhere on the card except the pool link). nil does nothing.
    var onOpen: ((ScheduledSwim) -> Void)? = nil

    @Environment(\.poolDetailDestination) private var poolDetailDestination
    /// The card's height, measured, so the date tile can be half of it.
    @State private var cardHeight: CGFloat = 0

    private var tileSize: CGFloat { cardHeight > 0 ? cardHeight / 2 : 52 }

    var body: some View {
        HStack(spacing: PMFSpacing.m) {
            if let swim {
                // The date tile is a square, half as tall as the card.
                VStack(spacing: 0) {
                    Text(swim.startsAt.formatted(.dateTime.weekday(.abbreviated)))
                        .font(.system(size: tileSize * 0.22, weight: .bold))
                        .textCase(.uppercase)
                    Text(swim.startsAt.formatted(.dateTime.day()))
                        .font(.system(size: tileSize * 0.48, weight: .bold))
                }
                .minimumScaleFactor(0.6)
                .foregroundStyle(PMFColor.onPrimary)
                .frame(width: tileSize, height: tileSize)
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
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { cardHeight = $0 }
        .contentShape(Rectangle())
        .onTapGesture {
            if let swim { onOpen?(swim) }
        }
        .accessibilityAddTraits(swim == nil || onOpen == nil ? [] : .isButton)
        .contextMenu {
            if let swim {
                PlannedSwimMenuItems(swim: swim, actions: PlannedSwimActions(edit: onEdit, invite: onInvite, cancel: onCancel))
            }
        }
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
        if let text = swim.swimmingWithText {
            Label(text, systemImage: "person.2.fill")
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
        swimmingWith: [SwimBuddy(username: "test_ana", displayName: "Ana (test)", status: .accepted, since: Date())]
    )
}

#Preview("Next swim") {
    NavigationStack {
        NextSwimCard(swim: previewSwim(), now: Date())
            .padding()
            .pmfScreenBackground()
    }
}

#Preview("Nothing planned") {
    NextSwimCard(swim: nil, now: Date())
        .padding()
        .pmfScreenBackground()
}
