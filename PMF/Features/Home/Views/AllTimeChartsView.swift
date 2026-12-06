//
//  AllTimeChartsView.swift
//  PMF
//

import Charts
import SwiftUI

/// The All Time tab of the consistency tracker: a smooth line of swims per month (the last
/// segment fades into the current month, which is still in progress). It scrolls sideways when
/// there are more months than fit. Time and distance per month live in My Swims.
struct AllTimeChartsView: View {
    let viewModel: HomeViewModel
    let now: Date

    /// Months visible at once before the chart scrolls sideways.
    static let visibleMonths = 6

    @State private var selectedMonthID: String?

    var body: some View {
        let counts = viewModel.monthlyCounts(through: now)
        if counts.isEmpty {
            Text("Your swims per month will show here once you log a swim.")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
                .frame(maxWidth: .infinity, minHeight: 120)
        } else {
            VStack(alignment: .leading, spacing: PMFSpacing.s) {
                summary(counts)
                frequencyChart(counts)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Swims per month")
        }
    }

    // MARK: Text

    /// Doubles as the chart's tooltip: shows the tapped month, or this month by default.
    private func summary(_ months: [MonthlySwimCount]) -> some View {
        let month = months.first { $0.id == selectedMonthID } ?? months[months.count - 1]
        let value = swimsText(month.count)
        let text = month.isCurrent
            ? "This month: \(value) so far"
            : "\(month.monthStart.formatted(.dateTime.month(.wide).year())): \(value)"
        return Text(text)
            .font(PMFFont.body.weight(.semibold))
            .foregroundStyle(PMFColor.text)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, alignment: .center)
    }

    private func swimsText(_ count: Int) -> String {
        count == 1 ? "1 swim" : "\(count) swims"
    }

    /// "Nov", or "Jan 26" for January so the year change is visible.
    private static func axisLabel(for month: Date) -> String {
        if Calendar.current.component(.month, from: month) == 1 {
            return month.formatted(.dateTime.month(.abbreviated).year(.twoDigits))
        }
        return month.formatted(.dateTime.month(.abbreviated))
    }

    // MARK: Chart

    private func frequencyChart(_ counts: [MonthlySwimCount]) -> some View {
        let yMax = HomeViewModel.chartYMax(for: counts)
        let yStep = max(1, Int((Double(yMax) / 4).rounded(.up)))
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
        .modifier(PMFPeriodAxes(
            ids: counts.map(\.id),
            labels: counts.map { Self.axisLabel(for: $0.monthStart) },
            currentID: currentID,
            yStride: Double(yStep),
            visibleCount: Self.visibleMonths,
            highlightsSelection: true,
            selection: $selectedMonthID
        ))
        .frame(height: 190)
    }
}

#Preview("All Time") {
    AllTimeChartsView(viewModel: HomeViewModel(), now: Date())
        .padding()
}
