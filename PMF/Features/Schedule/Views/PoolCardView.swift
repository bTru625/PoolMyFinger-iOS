//
//  PoolCardView.swift
//  PMF
//

import SwiftUI

struct PoolCardView: View {
    let pool: Pool
    let now: Date
    /// Weekdays picked in the filter (1 = Sunday ... 7 = Saturday). Empty means no day is picked,
    /// so the expandable section shows today's times.
    var selectedDays: Set<Int> = []
    /// Opens Plan a swim for a slot. nil for guests, who see plain cards (nothing looks locked).
    var onPlanSlot: ((PoolDetailSlot) -> Void)? = nil

    @State private var isExpanded = false
    /// "Today's Past Swim Times", collapsed until opened.
    @State private var showsPastToday = false

    var body: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            // Pool type in the top right corner beside the name; address under it, then the
            // neighbourhood.
            VStack(alignment: .leading, spacing: PMFSpacing.s) {
                HStack(alignment: .top, spacing: PMFSpacing.s) {
                    Text(pool.name)
                        .font(.headline)
                        .foregroundStyle(PMFColor.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    PMFChip(text: pool.typeLabel, style: .primary)
                }
                Text(pool.address)
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.textSecondary)
                PMFChip(text: pool.region.name)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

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
                    Text(expandTitle)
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
            statusPill("No more free swim today", icon: "moon", highlighted: false, isClosed: true)
        case .noFreeSwimToday:
            statusPill("No more swims today", icon: "xmark.circle", highlighted: false, isClosed: true)
        }
    }

    /// `isClosed` pills use `accent2`, our warning colour.
    private func statusPill(_ text: String, icon: String, highlighted: Bool, isClosed: Bool = false) -> some View {
        Label(text, systemImage: icon)
            .font(PMFFont.chip)
            .foregroundStyle(highlighted ? PMFColor.onHighlight : PMFColor.text)
            .padding(.horizontal, PMFSpacing.m)
            .padding(.vertical, PMFSpacing.s)
            .background(
                isClosed ? PMFColor.accent2 : (highlighted ? PMFColor.highlight : PMFColor.tint),
                in: Capsule()
            )
    }

    private var calendar: Calendar { .current }

    private var today: Int { calendar.component(.weekday, from: now) }

    /// No day picked, or only today: the plain "today" view.
    private var showsToday: Bool { selectedDays.isEmpty || selectedDays == [today] }

    /// The picked days, Monday first.
    private var daysToShow: [Int] { ScheduleFilter.weekOrder.filter(selectedDays.contains) }

    private var expandTitle: String {
        if showsToday { return "Today's free swim times" }
        let names = daysToShow.map { calendar.shortWeekdaySymbols[$0 - 1] }
        return "Free swim times: " + names.joined(separator: ", ")
    }

    /// A slot as its own card. Signed in: pressing it opens Plan a swim, unless it has ended or
    /// been cancelled.
    @ViewBuilder
    private func slotCard(_ item: PoolDetailSlot) -> some View {
        if let onPlanSlot, item.isPlannable {
            Button { onPlanSlot(item) } label: {
                SlotCardView(item: item, showsChevron: true)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Plan a swim")
        } else {
            SlotCardView(item: item)
        }
    }

    /// One day's slot cards, or a note when the pool is closed or has no free swim that day.
    @ViewBuilder
    private func slotCards(_ day: PoolDetailDay, closedNote: String, emptyText: String) -> some View {
        if day.closure != nil {
            emptyNote(closedNote)
        } else if day.slots.isEmpty {
            emptyNote(emptyText)
        } else {
            VStack(spacing: PMFSpacing.m) {
                ForEach(day.slots) { slotCard($0) }
            }
        }
    }

    /// Today: the slots still ahead, then the past ones (over, or ending within 15 minutes) in a
    /// collapsed section.
    @ViewBuilder
    private func todayCards(_ day: PoolDetailDay) -> some View {
        let split = TodaySlots.split(day.slots, at: now)
        if day.closure != nil {
            emptyNote("Closed today")
        } else if day.slots.isEmpty {
            emptyNote("No free swim today")
        } else {
            if split.current.isEmpty {
                emptyNote("No more free swim today")
            } else {
                VStack(spacing: PMFSpacing.m) {
                    ForEach(split.current) { slotCard($0) }
                }
            }
            if !split.past.isEmpty {
                Button {
                    withAnimation(.snappy) { showsPastToday.toggle() }
                } label: {
                    HStack {
                        Text("Today's Past Swim Times")
                        Spacer()
                        Image(systemName: "chevron.down")
                            .rotationEffect(.degrees(showsPastToday ? 180 : 0))
                    }
                    .font(PMFFont.chip)
                    .foregroundStyle(PMFColor.textSecondary)
                }
                .buttonStyle(.plain)
                .accessibilityValue(showsPastToday ? "Expanded" : "Collapsed")
                if showsPastToday {
                    VStack(spacing: PMFSpacing.m) {
                        ForEach(split.past) { slotCard($0) }
                    }
                }
            }
        }
    }

    private func emptyNote(_ text: String) -> some View {
        Text(text)
            .font(PMFFont.secondary)
            .foregroundStyle(PMFColor.textSecondary)
    }

    private var expandedContent: some View {
        let detail = PoolDetailViewModel(pool: pool)
        return VStack(alignment: .leading, spacing: PMFSpacing.m) {
            if showsToday {
                if let todayDay = detail.today(from: now) {
                    todayCards(todayDay)
                } else {
                    emptyNote("No free swim today")
                }
            } else {
                // The days the filter is looking at, not today.
                ForEach(detail.days(onWeekdays: selectedDays, from: now)) { day in
                    Text(calendar.weekdaySymbols[calendar.component(.weekday, from: day.date) - 1])
                        .pmfEyebrow()
                    slotCards(day, closedNote: "Closed all day", emptyText: "No free swim")
                }
            }
            Text("Last verified \(pool.lastVerified.formatted(date: .abbreviated, time: .omitted))")
                .font(.caption)
                .foregroundStyle(PMFColor.textSecondary)
        }
    }
}
