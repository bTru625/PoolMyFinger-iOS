//
//  ConsistencyTrackerCard.swift
//  PMF
//

import Charts
import SwiftUI

/// Consistency tracker on Home. Month (default): this month's days, filled when the
/// swimmer swam. All Time: swims per month as a smooth line, scrolling sideways when there are
/// more months than fit.
struct ConsistencyTrackerCard: View {
    @Bindable var viewModel: HomeViewModel
    let now: Date

    /// Months visible at once in the All Time chart before it scrolls.
    static let visibleMonths = 6

    @State private var selectedMonthID: String?

    var body: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Consistency")
                .font(.headline)
                .foregroundStyle(PMFColor.text)
                .accessibilityAddTraits(.isHeader)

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
                allTime(viewModel.monthlyCounts(through: now))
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
        }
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

    // MARK: All Time

    @ViewBuilder
    private func allTime(_ counts: [MonthlySwimCount]) -> some View {
        if counts.isEmpty {
            Text("Your swims per month will show here once you log a swim.")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
                .frame(maxWidth: .infinity, minHeight: 120)
        } else {
            VStack(alignment: .leading, spacing: PMFSpacing.s) {
                selectionSummary(counts)
                allTimeChart(counts)
                Text("The fading line leads to this month, still in progress.")
                    .font(.caption)
                    .foregroundStyle(PMFColor.textSecondary)
            }
        }
    }

    /// Doubles as the chart's tooltip: shows the tapped month, or this month by default.
    private func selectionSummary(_ counts: [MonthlySwimCount]) -> some View {
        let month = counts.first { $0.id == selectedMonthID } ?? counts[counts.count - 1]
        let swims = month.count == 1 ? "1 swim" : "\(month.count) swims"
        let text = month.isCurrent
            ? "This month: \(swims) so far"
            : "\(month.monthStart.formatted(.dateTime.month(.wide).year())): \(swims)"
        return Text(text)
            .font(PMFFont.body.weight(.semibold))
            .foregroundStyle(PMFColor.text)
    }

    private func allTimeChart(_ counts: [MonthlySwimCount]) -> some View {
        let yMax = HomeViewModel.chartYMax(for: counts)
        let yStep = max(1, Int((Double(yMax) / 4).rounded(.up)))
        let visible = min(counts.count, Self.visibleMonths)
        let labels = Dictionary(uniqueKeysWithValues: counts.map { ($0.id, axisLabel(for: $0.monthStart)) })

        let currentID = counts.last(where: \.isCurrent)?.id
        // One smooth line through every month. The gradient runs along the whole line (one
        // step per month): solid up to last month, then fading toward this month, which is
        // still in progress.
        let lastStep = counts.count - 1
        let fadeStart = lastStep > 0 ? Double(lastStep - 1) / Double(lastStep) : 0
        let lineStyle = LinearGradient(
            stops: [
                .init(color: PMFColor.primary, location: 0),
                .init(color: PMFColor.primary, location: fadeStart),
                .init(color: PMFColor.primary.opacity(0.15), location: 1),
            ],
            startPoint: .leading,
            endPoint: .trailing
        )

        return Chart {
            ForEach(counts) { month in
                LineMark(
                    x: .value("Month", month.id),
                    y: .value("Swims", month.count)
                )
                // Curved, never overshooting below the data (no dips under zero).
                .interpolationMethod(.monotone)
                .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                .foregroundStyle(lineStyle)

                PointMark(
                    x: .value("Month", month.id),
                    y: .value("Swims", month.count)
                )
                .symbolSize(45)
                .foregroundStyle(month.isCurrent ? PMFColor.primary.opacity(0.35) : PMFColor.primary)
                .accessibilityLabel(month.monthStart.formatted(.dateTime.month(.wide).year()))
                .accessibilityValue("\(month.count) swims" + (month.isCurrent ? ", in progress" : ""))
            }
        }
        .chartYScale(domain: 0...yMax)
        .chartXAxis {
            AxisMarks { value in
                AxisValueLabel {
                    if let id = value.as(String.self), let label = labels[id] {
                        // This month's label is in the accent colour.
                        Text(label)
                            .foregroundStyle(id == currentID ? PMFColor.accent : PMFColor.textSecondary)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .stride(by: Double(yStep))) { _ in
                AxisGridLine().foregroundStyle(PMFColor.separator)
                AxisValueLabel()
            }
        }
        .chartScrollableAxes(counts.count > Self.visibleMonths ? .horizontal : [])
        .chartXVisibleDomain(length: visible)
        .chartScrollPosition(initialX: counts[counts.count - visible].id)
        .chartXSelection(value: $selectedMonthID)
        .frame(height: 200)
    }

    /// "Nov", or "Jan 26" for January so the year change is visible.
    private func axisLabel(for month: Date) -> String {
        if Calendar.current.component(.month, from: month) == 1 {
            return month.formatted(.dateTime.month(.abbreviated).year(.twoDigits))
        }
        return month.formatted(.dateTime.month(.abbreviated))
    }
}

#Preview("Month") {
    ScrollView {
        ConsistencyTrackerCard(viewModel: HomeViewModel(), now: Date())
            .padding()
    }
    .pmfScreenBackground()
}
