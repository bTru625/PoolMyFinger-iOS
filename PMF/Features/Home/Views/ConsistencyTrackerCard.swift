//
//  ConsistencyTrackerCard.swift
//  PMF
//

import Charts
import SwiftUI

/// Consistency tracker on Home. Month (default): this month's days, filled when the
/// swimmer swam. All Time: `AllTimeChartsView` (swims per month; time and distance graphs are
/// in My Swims).
struct ConsistencyTrackerCard: View {
    @Bindable var viewModel: HomeViewModel
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Picker("View", selection: $viewModel.trackerTab) {
                ForEach(ConsistencyTab.allCases) { tab in
                    Text(tab.title).tag(tab)
                }
            }
            .pickerStyle(.segmented)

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
        let columns = Array(repeating: GridItem(.flexible(), spacing: PMFSpacing.s), count: 7)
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

            LazyVGrid(columns: columns, spacing: PMFSpacing.s) {
                ForEach(Array(month.weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(PMFColor.textSecondary)
                        .accessibilityHidden(true)
                }
                ForEach(Array(month.cells.enumerated()), id: \.offset) { _, cell in
                    if let cell {
                        dayCircle(cell)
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

    private func dayCircle(_ cell: CalendarDayCell) -> some View {
        ZStack {
            if cell.swam {
                Circle().fill(PMFColor.primary)
            } else {
                Circle().strokeBorder(PMFColor.textSecondary.opacity(0.35), lineWidth: 1.5)
            }
            // Today gets a coral ring as well as a bold number.
            if cell.isToday {
                Circle().strokeBorder(PMFColor.accent, lineWidth: 2)
            }
            Text("\(cell.day)")
                .font(.caption.weight(cell.isToday ? .bold : .regular))
                .foregroundStyle(cell.swam ? PMFColor.onPrimary.opacity(0.75) : PMFColor.textSecondary.opacity(0.7))
                .minimumScaleFactor(0.6)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(cell.date.formatted(.dateTime.month(.wide).day()) + (cell.isToday ? ", today" : ""))
        .accessibilityValue(cell.swam ? "Swam" : "No swim")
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
