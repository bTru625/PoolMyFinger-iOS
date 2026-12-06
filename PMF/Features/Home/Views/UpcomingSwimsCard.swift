//
//  UpcomingSwimsCard.swift
//  PMF
//

import SwiftUI

/// Planned swims after the next one, as an expandable section of Home's top card. Expanded, it shows three rows
/// in a scrolling area that holds the rest. The list is a lazy stack, so rows are only built
/// as they scroll into view (SwiftUI's counterpart to a recycler view).
struct UpcomingSwimsCard: View {
    let swims: [ScheduledSwim]
    let now: Date
    /// Opens the Plan a swim sheet to edit a swim (long press on its row). nil hides it.
    var onEdit: ((ScheduledSwim) -> Void)? = nil
    /// Opens the invite sheet (H4). nil hides it.
    var onInvite: ((ScheduledSwim) -> Void)? = nil
    /// Cancels the swim, after asking (H3, H5). nil hides it.
    var onCancel: ((ScheduledSwim, PlannedSwimDeleteScope) -> Void)? = nil
    /// Opens the swim's page (tap a row). nil does nothing.
    var onOpen: ((ScheduledSwim) -> Void)? = nil

    /// Rows visible before the list scrolls.
    static let visibleRows = 3

    @State private var isExpanded = false
    /// Measured height of one row (with its divider), so three rows fit at any text size.
    @State private var rowHeight: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Button {
                withAnimation(.snappy) { isExpanded.toggle() }
            } label: {
                HStack(spacing: PMFSpacing.s) {
                    Text("Upcoming swims")
                        .font(.headline)
                        .foregroundStyle(PMFColor.text)
                    PMFChip(text: "\(swims.count)")
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(PMFColor.primary)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Upcoming swims, \(swims.count)")
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")

            if isExpanded {
                if swims.count <= Self.visibleRows {
                    rows
                } else {
                    ScrollView {
                        rows
                    }
                    .frame(height: max(rowHeight, 56) * CGFloat(Self.visibleRows))
                    .scrollIndicators(.visible)
                    .scrollBounceBehavior(.basedOnSize)

                    Text("Scroll to see all \(swims.count)")
                        .font(.caption)
                        .foregroundStyle(PMFColor.textSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // No card of its own: it sits inside Home's top container card.
        .padding(.horizontal, PMFSpacing.s)
        .padding(.bottom, PMFSpacing.xs)
    }

    private var rows: some View {
        LazyVStack(spacing: 0) {
            ForEach(Array(swims.enumerated()), id: \.element.id) { index, swim in
                VStack(spacing: 0) {
                    row(swim)
                    if index < swims.count - 1 {
                        Divider().overlay(PMFColor.separator)
                    }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                    if index == 0 { rowHeight = height }
                }
            }
        }
    }

    private func row(_ swim: ScheduledSwim) -> some View {
        HStack(spacing: PMFSpacing.m) {
            VStack(spacing: 0) {
                Text(swim.startsAt.formatted(.dateTime.weekday(.abbreviated)))
                    .font(.caption2.weight(.bold))
                    .textCase(.uppercase)
                    .foregroundStyle(PMFColor.primary)
                Text(swim.startsAt.formatted(.dateTime.day()))
                    .font(.title3.weight(.bold))
                    .foregroundStyle(PMFColor.text)
            }
            .frame(minWidth: 44)
            .padding(.vertical, PMFSpacing.xs)
            .background(PMFColor.tint, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text("\(swim.dayLabel(at: now)) · \(swim.timeRange)")
                    .font(PMFFont.body.weight(.semibold))
                    .foregroundStyle(PMFColor.text)
                Text(swim.poolName)
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.textSecondary)
                    .lineLimit(1)
                if let text = swim.swimmingWithText {
                    Label(text, systemImage: "person.2.fill")
                        .font(.caption)
                        .foregroundStyle(PMFColor.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, PMFSpacing.s)
        .contentShape(Rectangle())
        .onTapGesture { onOpen?(swim) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(onOpen == nil ? [] : .isButton)
        .contextMenu {
            PlannedSwimMenuItems(swim: swim, actions: PlannedSwimActions(edit: onEdit, invite: onInvite, cancel: onCancel))
        }
    }
}

#Preview {
    let calendar = Calendar.current
    let swims = (2...7).map { days in
        let start = calendar.date(byAdding: .day, value: days, to: Date())!
        return ScheduledSwim(
            poolID: UUID(),
            poolName: "Piscine Test \(days)",
            startsAt: start,
            endsAt: start.addingTimeInterval(3600)
        )
    }
    UpcomingSwimsCard(swims: swims, now: Date())
        .pmfCard(padding: PMFSpacing.m)
        .padding()
        .pmfScreenBackground()
}
