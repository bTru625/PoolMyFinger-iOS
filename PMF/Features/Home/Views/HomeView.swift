//
//  HomeView.swift
//  PMF
//

import SwiftUI

/// Tab 1 (signed-in users), H1. Built so far: the C.Flo score with its hint sheet, the
/// C.Flo phrase, and the consistency tracker. Still to come: next swim, goal progress,
/// upcoming swims and the log prompt.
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

    var body: some View {
        NavigationStack {
            // Re-evaluates each minute so "today" in the Month grid rolls over at midnight.
            TimelineView(.everyMinute) { context in
                ScrollView {
                    VStack(alignment: .leading, spacing: PMFSpacing.l) {
                        CFloCard(score: viewModel.cflo, hasGoal: viewModel.hasGoal)

                        // Takes no space at all when there's no phrase (no C.Flo history).
                        if !viewModel.phrase.isEmpty {
                            Text(viewModel.phrase)
                                .font(PMFFont.body.italic())
                                .foregroundStyle(PMFColor.textSecondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, PMFSpacing.xs)
                        }

                        ConsistencyTrackerCard(viewModel: viewModel, now: context.date)
                    }
                    .padding(.horizontal, PMFSpacing.l)
                    .padding(.bottom, PMFSpacing.l)
                }
            }
            .navigationTitle("Home")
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
