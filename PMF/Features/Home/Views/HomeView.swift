//
//  HomeView.swift
//  PMF
//

import SwiftUI

/// Tab 1 (signed-in users), H1. Built so far: the welcome line, the C.Flo score (tap for its
/// explanation) beside the next swim and the expandable upcoming swims in one card, then the consistency tracker. Still to come:
/// goal progress and the log prompt.
struct HomeView: View {
    @State private var viewModel: HomeViewModel

    init(viewModel: HomeViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    /// Uses the sample data. Not a default argument: in Swift 5 mode default values are
    /// evaluated off the main actor, and `HomeViewModel` is main-actor isolated.
    init() {
        self.init(viewModel: HomeViewModel())
    }

    /// One container card: the C.Flo score and the next swim side by side, with the expandable
    /// Upcoming swims below (only when there are planned swims after the next one).
    // The C.Flo phrase is not shown for now (`HomeViewModel.phrase` / `cfloNote` still exist).
    // TODO: Bring the phrase back once the phrase collection is written (Phase 2 backlog).
    private func topCard(now: Date) -> some View {
        let upcoming = viewModel.upcomingSwims(at: now)
        return VStack(spacing: PMFSpacing.m) {
            HStack(spacing: PMFSpacing.m) {
                CFloCard(score: viewModel.cflo)
                NextSwimCard(swim: viewModel.nextSwim(at: now), now: now)
            }
            if !upcoming.isEmpty {
                Divider().overlay(PMFColor.separator)
                UpcomingSwimsCard(swims: upcoming, now: now)
            }
        }
        .pmfCard(padding: PMFSpacing.m)
    }

    var body: some View {
        NavigationStack {
            // Re-evaluates each minute so "today" in the Month grid rolls over at midnight.
            TimelineView(.everyMinute) { context in
                ScrollView {
                    VStack(alignment: .leading, spacing: PMFSpacing.l) {
                        // Waits for the data, so "Welcome" doesn't flash before "Welcome back".
                        if viewModel.hasLoaded {
                            Text(viewModel.welcomeText)
                                .font(PMFFont.screenTitle)
                                .foregroundStyle(PMFColor.text)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, PMFSpacing.xs)
                                .padding(.top, PMFSpacing.xxl)
                                .accessibilityAddTraits(.isHeader)
                        }

                        topCard(now: context.date)

                        ConsistencyTrackerCard(viewModel: viewModel, now: context.date)
                    }
                    .padding(.horizontal, PMFSpacing.l)
                    .padding(.vertical, PMFSpacing.l)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .pmfScreenBackground()
        }
        .task { await viewModel.load() }
    }
}

#Preview("Regular") {
    HomeView()
}

#Preview("New user (no C.Flo history)") {
    HomeView(viewModel: HomeViewModel(repository: SampleHomeRepository(scenario: .newUser)))
}

#Preview("No goal") {
    HomeView(viewModel: HomeViewModel(repository: SampleHomeRepository(scenario: .noGoal)))
}
