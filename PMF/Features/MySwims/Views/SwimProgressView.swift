//
//  SwimProgressView.swift
//  PMF
//

import Charts
import SwiftUI

/// The graphs card on My Swims: time and distance by week (the last six weeks) or by month
/// (every month since the first swim). A Weeks / Months picker sits on top and a Time / Distance
/// picker under the graph; switching between time and distance slides the graph sideways, toward
/// the side of the picker the new option is on. The current week or month is dimmer (still in
/// progress) and its axis label is in the accent colour; tapping a bar turns its axis label
/// accent (the text stays) and the current period's label goes back to the quiet colour; the line
/// above the graph shows the tapped period's figure. The page hides this card until the swimmer has logged a swim.
struct SwimProgressView: View {
    @Bindable var viewModel: MySwimsViewModel
    let now: Date

    /// Bars visible at once before the months graph scrolls sideways.
    static let visibleCount = 6

    @State private var selectedID: String?
    /// The measure on screen. It follows `viewModel.progressMetric` a moment later, with a slide.
    @State private var shownMetric: ProgressMetric
    /// Which way the next slide goes: true when the new graph is to the right of the old one in
    /// the picker.
    @State private var slidesForward = true

    init(viewModel: MySwimsViewModel, now: Date) {
        self.viewModel = viewModel
        self.now = now
        _shownMetric = State(initialValue: viewModel.progressMetric)
    }

    private var isWeeks: Bool { viewModel.progressPeriod == .weeks }

    var body: some View {
        let periods = isWeeks ? viewModel.weeklyTotals(through: now) : viewModel.monthlyTotals(through: now)
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Picker("Period", selection: $viewModel.progressPeriod) {
                ForEach(ProgressPeriod.allCases) { period in
                    Text(period.title).tag(period)
                }
            }
            .pickerStyle(.segmented)

            if !periods.isEmpty {
                ZStack {
                    page(shownMetric, periods: periods)
                        .id(shownMetric)
                        .transition(.asymmetric(
                            insertion: .move(edge: slidesForward ? .trailing : .leading),
                            removal: .move(edge: slidesForward ? .leading : .trailing)
                        ))
                }
                .clipped()

                Picker("Measure", selection: $viewModel.progressMetric) {
                    ForEach(ProgressMetric.allCases) { metric in
                        Text(metric.title).tag(metric)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard(padding: PMFSpacing.l)
        .onChange(of: viewModel.progressMetric) { _, new in
            let all = ProgressMetric.allCases
            guard let old = all.firstIndex(of: shownMetric), let target = all.firstIndex(of: new) else { return }
            slidesForward = target > old
            // Set after the direction above has been drawn, so the outgoing graph leaves the
            // right way too.
            Task { @MainActor in
                withAnimation(.snappy(duration: 0.35)) { shownMetric = new }
            }
        }
        .onChange(of: viewModel.progressPeriod) { _, _ in
            selectedID = nil
        }
    }

    // MARK: Page

    private func page(_ metric: ProgressMetric, periods: [PeriodTotal]) -> some View {
        let unit = metric == .time ? "hrs" : "km"
        let value: (PeriodTotal) -> Double = metric == .time ? { $0.hours } : { $0.kilometers }
        return VStack(alignment: .leading, spacing: PMFSpacing.s) {
            summary(periods, metric: metric)
            chart(periods, unit: unit, value: value)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(metric.title) by \(isWeeks ? "week" : "month")")
    }

    // MARK: Text

    /// Doubles as the chart's tooltip: shows the tapped period, or the current one by default.
    private func summary(_ periods: [PeriodTotal], metric: ProgressMetric) -> some View {
        let period = periods.first { $0.id == selectedID } ?? periods[periods.count - 1]
        let value = metric == .time
            ? SwimTimeText.hours(minutes: period.minutes)
            : SwimTimeText.distance(period.metres)
        let text: String
        if period.isCurrent {
            text = "\(isWeeks ? "This week" : "This month"): \(value) so far"
        } else {
            text = "\(periodName(period)): \(value)"
        }
        return Text(text)
            .font(PMFFont.body.weight(.semibold))
            .foregroundStyle(PMFColor.text)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, alignment: .center)
    }

    /// "Nov 9 – Nov 15" for a week, "November 2026" for a month.
    private func periodName(_ period: PeriodTotal) -> String {
        guard isWeeks else {
            return period.start.formatted(.dateTime.month(.wide).year())
        }
        let end = Calendar.current.date(byAdding: .day, value: 6, to: period.start) ?? period.start
        let first = period.start.formatted(.dateTime.month(.abbreviated).day())
        let last = end.formatted(.dateTime.month(.abbreviated).day())
        return "\(first) – \(last)"
    }

    /// A week is labelled by the day it starts ("Nov 9"); a month by its name ("Nov", or
    /// "Jan 27" for January so the year change is visible).
    private func axisLabel(_ period: PeriodTotal) -> String {
        if isWeeks {
            return period.start.formatted(.dateTime.month(.abbreviated).day())
        }
        if Calendar.current.component(.month, from: period.start) == 1 {
            return period.start.formatted(.dateTime.month(.abbreviated).year(.twoDigits))
        }
        return period.start.formatted(.dateTime.month(.abbreviated))
    }

    // MARK: Chart

    private func chart(
        _ periods: [PeriodTotal],
        unit: String,
        value: @escaping (PeriodTotal) -> Double
    ) -> some View {
        let yMax = SwimStats.yMax(for: periods.map(value))
        let yStep = max(1, (yMax / 4).rounded(.up))
        let currentID = periods.last(where: \.isCurrent)?.id

        return Chart(periods) { period in
            BarMark(
                x: .value("Period", period.id),
                y: .value(unit, value(period)),
                width: .ratio(0.6)
            )
            .foregroundStyle(period.isCurrent ? PMFColor.primary.opacity(0.35) : PMFColor.primary)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4))
            .accessibilityLabel(periodName(period))
            .accessibilityValue(
                "\(value(period).formatted(.number.precision(.fractionLength(0...1)))) \(unit)"
                    + (period.isCurrent ? ", in progress" : "")
            )
        }
        .chartYScale(domain: 0...yMax)
        .chartYAxisLabel(unit, position: .top, alignment: .leading)
        .modifier(PMFPeriodAxes(
            ids: periods.map(\.id),
            labels: periods.map(axisLabel),
            currentID: currentID,
            yStride: yStep,
            visibleCount: Self.visibleCount,
            tapSelection: true,
            selection: $selectedID
        ))
        .frame(height: 190)
    }
}

#Preview("Graphs") {
    let viewModel = MySwimsViewModel()
    ScrollView {
        SwimProgressView(viewModel: viewModel, now: Date())
            .padding()
    }
    .pmfScreenBackground()
    .task { await viewModel.load() }
}
