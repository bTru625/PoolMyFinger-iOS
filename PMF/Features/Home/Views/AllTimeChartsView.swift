//
//  AllTimeChartsView.swift
//  PMF
//

import Charts
import SwiftUI

/// The All Time tab of the consistency tracker: one chart at a time, picked with the
/// segmented picker under it (the page itself scrolls, so the charts don't swipe vertically).
/// Each chart scrolls sideways when there are more months than fit.
/// - Swims: a smooth line of swims per month (the last segment fades into the current month).
/// - Time: bars of hours per month.
/// - Distance: bars of kilometres per month.
/// The chart that shows first follows the user's goal (frequency without one).
struct AllTimeChartsView: View {
    @Bindable var viewModel: HomeViewModel
    let now: Date

    /// Months visible at once before a chart scrolls sideways.
    static let visibleMonths = 6

    @State private var selectedMonthID: String?
    /// The chart on screen. It follows `viewModel.allTimeChart` a moment later, with a slide.
    @State private var shownChart: AllTimeChart
    /// Which way the next slide goes: true when the new chart is to the right of the old one
    /// in the selector.
    @State private var slidesForward = true

    init(viewModel: HomeViewModel, now: Date) {
        self.viewModel = viewModel
        self.now = now
        _shownChart = State(initialValue: viewModel.allTimeChart)
    }

    var body: some View {
        let counts = viewModel.monthlyCounts(through: now)
        if counts.isEmpty {
            Text("Your swims per month will show here once you log a swim.")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
                .frame(maxWidth: .infinity, minHeight: 120)
        } else {
            VStack(alignment: .leading, spacing: PMFSpacing.m) {
                // The old chart slides out and the new one slides in, in the direction of the
                // selector: picking an option to the right moves the charts left, and back.
                ZStack {
                    page(shownChart, counts: counts, totals: viewModel.monthlyTotals(through: now))
                        .id(shownChart)
                        .transition(.asymmetric(
                            insertion: .move(edge: slidesForward ? .trailing : .leading),
                            removal: .move(edge: slidesForward ? .leading : .trailing)
                        ))
                }
                .clipped()
                // Under the graph.
                Picker("Chart", selection: $viewModel.allTimeChart) {
                    ForEach(AllTimeChart.allCases) { chart in
                        Text(chart.title).tag(chart)
                    }
                }
                .pickerStyle(.segmented)
            }
            .onChange(of: viewModel.allTimeChart) { _, new in
                let all = AllTimeChart.allCases
                guard let old = all.firstIndex(of: shownChart), let target = all.firstIndex(of: new) else { return }
                slidesForward = target > old
                // Set after the direction above has been drawn, so the outgoing chart leaves
                // the right way too.
                Task { @MainActor in
                    withAnimation(.snappy(duration: 0.35)) { shownChart = new }
                }
            }
        }
    }

    @ViewBuilder
    private func page(_ chart: AllTimeChart, counts: [MonthlySwimCount], totals: [MonthlyTotal]) -> some View {
        VStack(alignment: .leading, spacing: PMFSpacing.s) {
            Text(chart.title)
                .pmfEyebrow()
            switch chart {
            case .frequency:
                summary(counts.map { ($0.id, $0.monthStart, $0.isCurrent, swimsText($0.count)) })
                frequencyChart(counts)
            case .time:
                summary(totals.map { ($0.id, $0.monthStart, $0.isCurrent, hoursText($0.minutes)) })
                barChart(totals, unit: "hrs", value: \.hours)
            case .distance:
                summary(totals.map { ($0.id, $0.monthStart, $0.isCurrent, kilometersText($0.kilometers)) })
                barChart(totals, unit: "km", value: \.kilometers)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(chart.title)
    }

    // MARK: Text

    /// Doubles as the chart's tooltip: shows the tapped month, or this month by default.
    private func summary(_ months: [(id: String, start: Date, isCurrent: Bool, value: String)]) -> some View {
        let month = months.first { $0.id == selectedMonthID } ?? months[months.count - 1]
        let text = month.isCurrent
            ? "This month: \(month.value) so far"
            : "\(month.start.formatted(.dateTime.month(.wide).year())): \(month.value)"
        return Text(text)
            .font(PMFFont.body.weight(.semibold))
            .foregroundStyle(PMFColor.text)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, alignment: .center)
    }

    private func swimsText(_ count: Int) -> String {
        count == 1 ? "1 swim" : "\(count) swims"
    }

    /// "7:25 hrs".
    private func hoursText(_ minutes: Int) -> String {
        "\(minutes / 60):\(String(format: "%02d", minutes % 60)) hrs"
    }

    /// "12.4 km".
    private func kilometersText(_ km: Double) -> String {
        "\(km.formatted(.number.precision(.fractionLength(1)))) km"
    }

    // MARK: Charts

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
        .modifier(MonthlyAxes(
            ids: counts.map(\.id),
            starts: counts.map(\.monthStart),
            currentID: currentID,
            yStride: Double(yStep),
            selection: $selectedMonthID
        ))
        .frame(height: 190)
    }

    /// Bars of `value` per month (hours or kilometres); the current month's bar is lighter.
    private func barChart(
        _ totals: [MonthlyTotal],
        unit: String,
        value: KeyPath<MonthlyTotal, Double>
    ) -> some View {
        let yMax = HomeViewModel.amountYMax(for: totals.map { $0[keyPath: value] })
        let yStep = max(1, (yMax / 4).rounded(.up))
        let currentID = totals.last(where: \.isCurrent)?.id

        return Chart(totals) { month in
            BarMark(
                x: .value("Month", month.id),
                y: .value(unit, month[keyPath: value]),
                width: .ratio(0.6)
            )
            .foregroundStyle(month.isCurrent ? PMFColor.primary.opacity(0.35) : PMFColor.primary)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4))
            .accessibilityLabel(month.monthStart.formatted(.dateTime.month(.wide).year()))
            .accessibilityValue(
                "\(month[keyPath: value].formatted(.number.precision(.fractionLength(0...1)))) \(unit)"
                    + (month.isCurrent ? ", in progress" : "")
            )
        }
        .chartYScale(domain: 0...yMax)
        .chartYAxisLabel(unit, position: .top, alignment: .leading)
        .modifier(MonthlyAxes(
            ids: totals.map(\.id),
            starts: totals.map(\.monthStart),
            currentID: currentID,
            yStride: yStep,
            selection: $selectedMonthID
        ))
        .frame(height: 190)
    }
}

/// What the three charts share: month labels on the x axis (this month's in the accent
/// colour), horizontal scrolling past six months, tap selection, and a quiet y axis grid.
private struct MonthlyAxes: ViewModifier {
    let ids: [String]
    let starts: [Date]
    let currentID: String?
    let yStride: Double
    @Binding var selection: String?

    func body(content: Content) -> some View {
        let visible = min(ids.count, AllTimeChartsView.visibleMonths)
        let labels = Dictionary(uniqueKeysWithValues: zip(ids, starts.map(Self.axisLabel)))

        content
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
                AxisMarks(position: .leading, values: .stride(by: yStride)) { _ in
                    AxisGridLine().foregroundStyle(PMFColor.separator)
                    AxisValueLabel()
                }
            }
            .chartScrollableAxes(ids.count > AllTimeChartsView.visibleMonths ? .horizontal : [])
            .chartXVisibleDomain(length: visible)
            .chartScrollPosition(initialX: ids[ids.count - visible])
            .chartXSelection(value: $selection)
    }

    /// "Nov", or "Jan 26" for January so the year change is visible.
    private static func axisLabel(for month: Date) -> String {
        if Calendar.current.component(.month, from: month) == 1 {
            return month.formatted(.dateTime.month(.abbreviated).year(.twoDigits))
        }
        return month.formatted(.dateTime.month(.abbreviated))
    }
}

#Preview("Swims goal") {
    AllTimeChartsView(viewModel: HomeViewModel(), now: Date())
        .padding()
        .task {}
}
