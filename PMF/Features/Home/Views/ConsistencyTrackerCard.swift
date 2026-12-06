//
//  ConsistencyTrackerCard.swift
//  PMF
//

import Charts
import SwiftUI

/// Consistency tracker on Home. Month (default): the in-app calendar, a rounded square per day
/// (logged swims `primary`, planned swims `primary` at half strength with their start time; a planned
/// day opens its swim). All Time: `AllTimeChartsView` (swims per month; time and distance graphs are
/// in My Swims).
struct ConsistencyTrackerCard: View {
    @Bindable var viewModel: HomeViewModel
    let now: Date
    /// A planned day was tapped: opens that swim's page.
    var onOpenSwim: (UUID) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            PMFAccentSegmented(
                title: "View", options: ConsistencyTab.allCases, label: \.title,
                selection: $viewModel.trackerTab
            )

            switch viewModel.trackerTab {
            case .month:
                monthGrid(viewModel.month(containing: now))
            case .allTime:
                AllTimeChartsView(viewModel: viewModel, now: now)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard(padding: PMFSpacing.l)
    }

    // MARK: Month

    private func monthGrid(_ month: CalendarMonth) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: PMFSpacing.xs), count: 7)
        return VStack(alignment: .leading, spacing: PMFSpacing.m) {
            HStack(alignment: .firstTextBaseline) {
                Text(month.monthStart.formatted(.dateTime.month(.wide).year()))
                    .font(PMFFont.body.weight(.semibold))
                    .foregroundStyle(PMFColor.text)
                Spacer()
                Text(swimDaysText(month.swimDayCount))
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.textSecondary)
            }

            LazyVGrid(columns: columns, spacing: PMFSpacing.xs) {
                ForEach(Array(month.weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(PMFColor.textSecondary)
                        .accessibilityHidden(true)
                }
                ForEach(Array(month.cells.enumerated()), id: \.offset) { _, cell in
                    if let cell {
                        dayCell(cell)
                    } else {
                        Color.clear
                            .aspectRatio(1, contentMode: .fit)
                            .accessibilityHidden(true)
                    }
                }
            }

            Divider().overlay(PMFColor.separator)

            VStack(spacing: PMFSpacing.xs) {
                totalRow("Total time", durationText(minutes: month.minutes))
                totalRow("Total distance", distanceText(metres: month.metres))
            }
        }
    }

    private func totalRow(_ title: String, _ value: String) -> some View {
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

    /// "45 mins", "1 hr", "7 hrs 25 mins".
    private func durationText(minutes: Int) -> String {
        let hours = minutes / 60
        let mins = minutes % 60
        guard hours > 0 else { return mins == 1 ? "1 min" : "\(mins) mins" }
        let hoursPart = hours == 1 ? "1 hr" : "\(hours) hrs"
        return mins == 0 ? hoursPart : "\(hoursPart) \(mins) \(mins == 1 ? "min" : "mins")"
    }

    /// "12.4 km" (one decimal; "850 m" under a kilometre).
    private func distanceText(metres: Int) -> String {
        guard metres >= 1000 else { return "\(metres) m" }
        return "\((Double(metres) / 1000).formatted(.number.precision(.fractionLength(1)))) km"
    }

    /// A rounded square per day, the date number at the top right. A day with a logged swim is
    /// filled `primary` and, by the weekly goal, says the distance or time swum (nothing for a
    /// swims-per-week goal). A day with a planned swim is `primary` at half strength with the swim's
    /// start time under the number, and opens that swim. Today is outlined in the accent colour.
    @ViewBuilder
    private func dayCell(_ cell: CalendarDayCell) -> some View {
        let content = ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous)
                .fill(fill(for: cell))
            if !cell.swam && !cell.hasPlannedSwim {
                RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous)
                    .strokeBorder(PMFColor.textSecondary.opacity(0.35), lineWidth: 1)
            }
            if cell.isToday {
                RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous)
                    .strokeBorder(PMFColor.accent, lineWidth: 2)
            }
            // The date number stays at the top right; anything under it (time, distance, start
            // time) is centred across the cell.
            VStack(spacing: 1) {
                Text("\(cell.day)")
                    .font(.caption2.weight(cell.isToday ? .bold : .regular))
                    .foregroundStyle(numberColor(for: cell))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, 4)
                if let detail = detailText(for: cell) {
                    Text(detail)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(PMFColor.onPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.horizontal, 2)
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 3)
        }
        .aspectRatio(1, contentMode: .fit)

        if !cell.swam, let id = cell.plannedSwimID {
            Button { onOpenSwim(id) } label: { content }
                .buttonStyle(.plain)
                .accessibilityLabel(accessibilityDate(cell))
                .accessibilityValue(plannedAccessibility(cell))
                .accessibilityHint("Opens the swim")
        } else {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilityDate(cell))
                .accessibilityValue(cell.swam ? loggedAccessibility(cell) : "No swim")
        }
    }

    private func fill(for cell: CalendarDayCell) -> Color {
        if cell.swam { return PMFColor.primary }
        if cell.hasPlannedSwim { return PMFColor.primary.opacity(0.5) }
        return .clear
    }

    private func numberColor(for cell: CalendarDayCell) -> Color {
        if cell.swam || cell.hasPlannedSwim { return PMFColor.onPrimary }
        return PMFColor.textSecondary.opacity(0.7)
    }

    /// Under the date: the logged distance or time (by the weekly goal; nothing for a swims goal or
    /// no goal), or the planned swim's start time.
    private func detailText(for cell: CalendarDayCell) -> String? {
        if cell.swam {
            switch viewModel.dashboard.weeklyGoal?.kind {
            case .distance: return cell.metres > 0 ? distanceShort(cell.metres) : nil
            case .duration: return cell.minutes > 0 ? durationShort(cell.minutes) : nil
            case .swims, nil: return nil
            }
        }
        if let start = cell.plannedStart {
            return start.formatted(date: .omitted, time: .shortened)
        }
        return nil
    }

    /// "850 m", "2.4 km".
    private func distanceShort(_ metres: Int) -> String {
        guard metres >= 1000 else { return "\(metres) m" }
        return "\((Double(metres) / 1000).formatted(.number.precision(.fractionLength(0...1)))) km"
    }

    /// "45m", "1h 5m".
    private func durationShort(_ minutes: Int) -> String {
        let hours = minutes / 60
        let mins = minutes % 60
        guard hours > 0 else { return "\(mins)m" }
        return mins == 0 ? "\(hours)h" : "\(hours)h \(mins)m"
    }

    private func accessibilityDate(_ cell: CalendarDayCell) -> String {
        cell.date.formatted(.dateTime.month(.wide).day()) + (cell.isToday ? ", today" : "")
    }

    private func loggedAccessibility(_ cell: CalendarDayCell) -> String {
        var parts = ["Swam"]
        if cell.minutes > 0 { parts.append(durationText(minutes: cell.minutes)) }
        if cell.metres > 0 { parts.append(distanceText(metres: cell.metres)) }
        return parts.joined(separator: ", ")
    }

    private func plannedAccessibility(_ cell: CalendarDayCell) -> String {
        guard let start = cell.plannedStart else { return "Swim planned" }
        return "Swim planned at " + start.formatted(date: .omitted, time: .shortened)
    }

    private func swimDaysText(_ count: Int) -> String {
        count == 1 ? "1 swim day" : "\(count) swim days"
    }
}

#Preview("Month") {
    ScrollView {
        ConsistencyTrackerCard(viewModel: HomeViewModel(), now: Date())
            .padding()
    }
    .pmfScreenBackground()
}
