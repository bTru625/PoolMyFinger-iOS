//
//  OnboardingGoalView.swift
//  PMF
//

import SwiftUI

/// Step 2: set a weekly goal, or set it up later. The goal is chosen in the same bottom sheet
/// Home and Profile use (opened through `goalSheetDestination`, so onboarding doesn't import My
/// Swims) and lives in the shared `GoalStore`.
struct OnboardingGoalView: View {
    let model: OnboardingViewModel
    @Environment(GoalStore.self) private var goals: GoalStore?
    @Environment(\.goalSheetDestination) private var goalSheet
    @State private var showsGoalSheet = false

    private var goal: WeeklyGoal? { goals?.goal }

    var body: some View {
        OnboardingPage(title: "Set a weekly goal") {
            VStack(alignment: .leading, spacing: PMFSpacing.s) {
                Text("Weekly goal").pmfEyebrow()
                if let goal {
                    Text(goal.summary)
                        .font(PMFFont.metric)
                        .foregroundStyle(PMFColor.text)
                } else {
                    Text("No goal yet")
                        .font(PMFFont.metric)
                        .foregroundStyle(PMFColor.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .pmfCard(padding: PMFSpacing.l)
            .accessibilityElement(children: .combine)
        } actions: {
            if goal != nil {
                Button("Continue") { model.nextStep() }
                    .buttonStyle(.pmfPrimary)
                Button("Change goal") { showsGoalSheet = true }
                    .buttonStyle(.pmfSecondary)
            } else {
                Button("Set a goal") { showsGoalSheet = true }
                    .buttonStyle(.pmfPrimary)
                Button("Set up later") { model.nextStep() }
                    .buttonStyle(.pmfSecondary)
            }
        }
        .sheet(isPresented: $showsGoalSheet) { goalSheet() }
        .task { await goals?.loadIfNeeded() }
    }
}

#Preview("No goal") {
    OnboardingGoalView(model: OnboardingViewModel(repository: PreviewOnboardingRepository()) {})
        .environment(GoalStore(repository: APIGoalRepository(client: .fixtures(.noGoal))))
        .pmfScreenBackground()
}

#Preview("Goal set") {
    OnboardingGoalView(model: OnboardingViewModel(repository: PreviewOnboardingRepository()) {})
        .environment(GoalStore(repository: APIGoalRepository(client: .fixtures(.regular))))
        .pmfScreenBackground()
}
