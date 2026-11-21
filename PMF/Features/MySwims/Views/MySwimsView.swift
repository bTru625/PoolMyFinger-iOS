//
//  MySwimsView.swift
//  PMF
//

import SwiftUI

/// My Swims tab (F1, signed in only): no page title; this week and this month at the top, and a small
/// "Log a swim" button pinned bottom-right above the tab bar.
struct MySwimsView: View {
    @Bindable var viewModel: MySwimsViewModel

    var body: some View {
        NavigationStack(path: $viewModel.navigationPath) {
            ScrollView {
                VStack(alignment: .leading, spacing: PMFSpacing.xl) {
                    summaryCards
                    // TODO: Progress, History and Goals (F1 to F4). Layout (switcher vs tabs) is TBD.
                }
                .padding(PMFSpacing.l)
            }
            .toolbar(.hidden, for: .navigationBar)
            .pmfScreenBackground()
            .task { await viewModel.load() }
            // A bottom inset follows the tab bar, so the button drops down when the bar collapses.
            .safeAreaInset(edge: .bottom, alignment: .trailing) {
                LogSwimButton { viewModel.logSwim() }
                    .padding(.horizontal, PMFSpacing.l)
                    .padding(.bottom, PMFSpacing.s)
            }
            .navigationDestination(for: MySwimsRoute.self) { route in
                switch route {
                case .logSwim:
                    LogSwimView(repository: viewModel.repository) {
                        await viewModel.load()
                    }
                }
            }
        }
    }

    /// Two equal square cards side by side.
    private var summaryCards: some View {
        let now = Date()
        let week = viewModel.weekTotals(at: now)
        let month = viewModel.monthTotals(at: now)
        return HStack(spacing: PMFSpacing.m) {
            SwimSummaryCard(
                title: "This week",
                headline: week.sessionsText,
                lines: [week.minutesText, week.metresText]
            )
            SwimSummaryCard(
                title: "This month",
                headline: month.sessionsText,
                lines: [month.hoursText, month.kilometersText]
            )
        }
    }
}

#Preview("Regular") {
    MySwimsView(viewModel: MySwimsViewModel())
}

#Preview("No swims") {
    MySwimsView(viewModel: MySwimsViewModel(repository: SampleMySwimsRepository(scenario: .empty)))
}
