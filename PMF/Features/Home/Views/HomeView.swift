//
//  HomeView.swift
//  PMF
//

import SwiftUI

/// Tab 1 (signed-in users), H1. Built so far: the welcome line; one top card (C.Flo with the
/// Next swim or the weekly goal ring, a "Set a goal" button when there's no goal, and the
/// expandable upcoming swims); and the consistency tracker. Still to come: the log prompt.
struct HomeView: View {
    @State private var viewModel: HomeViewModel
    // TODO: Remove with the placeholder alert once goal setup exists.
    @State private var isShowingGoalPlaceholder = false

    init(viewModel: HomeViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    /// Uses the sample data. Not a default argument: in Swift 5 mode default values are
    /// evaluated off the main actor, and `HomeViewModel` is main-actor isolated.
    init() {
        self.init(viewModel: HomeViewModel())
    }

    /// One container card, in one of two versions.
    /// - With a weekly goal: the C.Flo score beside the goal ring, then the Next swim row.
    /// - Without one: the C.Flo score beside the Next swim square, then a "Set a goal" button.
    /// Either way the expandable Upcoming swims list closes the card (only when there are
    /// planned swims after the next one).
    // The C.Flo phrase is not shown for now (`HomeViewModel.phrase` / `cfloNote` still exist).
    // TODO: Bring the phrase back once the phrase collection is written (Phase 2 backlog).
    private func topCard(now: Date) -> some View {
        let upcoming = viewModel.upcomingSwims(at: now)
        let nextSwim = viewModel.nextSwim(at: now)
        return VStack(spacing: PMFSpacing.m) {
            if let goal = viewModel.weeklyGoal {
                HStack(spacing: PMFSpacing.m) {
                    CFloCard(score: viewModel.cflo)
                    WeeklyGoalCard(progress: goal)
                }
                NextSwimCard(swim: nextSwim, now: now, layout: .row)
            } else {
                HStack(spacing: PMFSpacing.m) {
                    CFloCard(score: viewModel.cflo)
                    NextSwimCard(swim: nextSwim, now: now)
                }
                // On the card's own surface, no background of its own.
                Button("Set a goal for this week") {
                    // TODO: Open goal setup (A6 / F4) once it is built.
                    isShowingGoalPlaceholder = true
                }
                .buttonStyle(.pmfSecondary)
            }
            if !upcoming.isEmpty {
                Divider().overlay(PMFColor.separator)
                UpcomingSwimsCard(swims: upcoming, now: now)
            }
        }
        .pmfCard(padding: PMFSpacing.m)
    }

    #if DEBUG
    /// Debug builds only: flips the top card between its goal and no-goal versions.
    private var goalSwitch: some View {
        Toggle(isOn: Binding(
            get: { viewModel.weeklyGoal != nil },
            set: { viewModel.debugHasGoal = $0 }
        )) {
            Text("DEBUG: weekly goal")
                .font(.caption.monospaced())
                .foregroundStyle(PMFColor.textSecondary)
        }
        .tint(PMFColor.primary)
        .padding(.horizontal, PMFSpacing.xs)
    }
    #endif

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

                        #if DEBUG
                        goalSwitch
                        #endif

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
        .alert("Goals are coming soon", isPresented: $isShowingGoalPlaceholder) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Setting a weekly goal isn't available yet.")
        }
    }
}

#Preview("Goal: swims") {
    HomeView()
}

#Preview("Goal: distance") {
    HomeView(viewModel: HomeViewModel(repository: SampleHomeRepository(scenario: .distanceGoal)))
}

#Preview("Goal: duration") {
    HomeView(viewModel: HomeViewModel(repository: SampleHomeRepository(scenario: .durationGoal)))
}

#Preview("New user (no C.Flo history)") {
    HomeView(viewModel: HomeViewModel(repository: SampleHomeRepository(scenario: .newUser)))
}

#Preview("No goal") {
    HomeView(viewModel: HomeViewModel(repository: SampleHomeRepository(scenario: .noGoal)))
}
