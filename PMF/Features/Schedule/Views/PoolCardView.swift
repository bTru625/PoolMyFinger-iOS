//
//  PoolCardView.swift
//  PMF
//

import SwiftUI

struct PoolCardView: View {
    let pool: Pool
    let now: Date

    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            PMFChip(text: pool.region.name)

            HStack(alignment: .top, spacing: PMFSpacing.m) {
                PMFPoolIcon(isOutdoor: pool.types == [.outdoor])
                VStack(alignment: .leading, spacing: PMFSpacing.xs) {
                    Text(pool.name)
                        .font(.headline)
                        .foregroundStyle(PMFColor.text)
                    Text(pool.address)
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                }
                Spacer(minLength: 0)
            }

            statusView

            if pool.isStale(at: now) {
                Label(
                    "Schedule not checked recently. Confirm on the City's page before you go.",
                    systemImage: "exclamationmark.triangle"
                )
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
            }

            Button {
                withAnimation(.snappy) { isExpanded.toggle() }
            } label: {
                HStack {
                    Text("Today's free swim times")
                    Spacer()
                    Image(systemName: "chevron.down")
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
                .font(PMFFont.chip)
                .foregroundStyle(PMFColor.primary)
            }
            .buttonStyle(.plain)
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")

            if isExpanded {
                expandedContent
            }
        }
        .pmfCard(padding: PMFSpacing.l)
    }

    // Text plus icon plus colour, never colour alone.
    @ViewBuilder
    private var statusView: some View {
        switch pool.status(at: now) {
        case .freeSwimNow(let end):
            statusPill("Free swim now · until \(PMFTime.string(fromMinutes: end))",
                       icon: "water.waves", highlighted: true)
        case .next(let start):
            statusPill("Next: \(PMFTime.string(fromMinutes: start))",
                       icon: "clock", highlighted: false)
        case .doneForToday:
            statusPill("No more free swim today", icon: "moon", highlighted: false)
        case .noFreeSwimToday:
            statusPill("No free swim today", icon: "xmark.circle", highlighted: false)
        }
    }

    private func statusPill(_ text: String, icon: String, highlighted: Bool) -> some View {
        Label(text, systemImage: icon)
            .font(PMFFont.chip)
            .foregroundStyle(PMFColor.text)
            .padding(.horizontal, PMFSpacing.m)
            .padding(.vertical, PMFSpacing.s)
            .background(highlighted ? PMFColor.accent2 : PMFColor.tint, in: Capsule())
    }

    private var expandedContent: some View {
        let today = pool.todaySlots(at: now)
        return VStack(alignment: .leading, spacing: PMFSpacing.s) {
            if today.isEmpty {
                Text("No free swim today")
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.textSecondary)
            } else {
                ForEach(today, id: \.self) { slot in
                    HStack {
                        Text(PMFTime.range(start: slot.startMinutes, end: slot.endMinutes))
                            .font(PMFFont.body.weight(.semibold))
                            .foregroundStyle(PMFColor.text)
                        if let audience = slot.audience {
                            Text(audience.title)
                                .font(PMFFont.secondary)
                                .foregroundStyle(PMFColor.textSecondary)
                        }
                    }
                }
            }
            Text("Last verified \(pool.lastVerified.formatted(date: .abbreviated, time: .omitted))")
                .font(.caption)
                .foregroundStyle(PMFColor.textSecondary)
        }
    }
}
