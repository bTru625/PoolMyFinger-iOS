//
//  OnboardingFlowView.swift
//  PMF
//
//  New-user onboarding, shown full screen after the account's email is confirmed: name and
//  username, a weekly goal, Apple Health. A bar at the top shows which of the three pages the
//  swimmer is on, and Back (from the second page on) returns to change an earlier answer.
//

import SwiftUI

struct OnboardingFlowView: View {
    @State private var model: OnboardingViewModel
    /// Shown once when the page opens, e.g. why a returning swimmer is asked to set up a profile.
    @State private var notice: PMFToastMessage?
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        repository: OnboardingRepository = APIOnboardingRepository(),
        notice: String? = nil,
        onFinish: @escaping () -> Void
    ) {
        _model = State(initialValue: OnboardingViewModel(repository: repository, onFinish: onFinish))
        _notice = State(initialValue: notice.map(PMFToastMessage.success))
    }

    var body: some View {
        VStack(spacing: 0) {
            OnboardingHeader(step: model.step, canGoBack: model.canGoBack) {
                model.goBack()
            }
            pages
        }
        .pmfScreenBackground()
        .tint(PMFColor.primary)
        .interactiveDismissDisabled()
        .pmfToast($notice)
        .task { await model.loadExistingProfile() }
    }

    /// The three pages side by side; changing the step slides the row, so the pages move the
    /// right way for Back and for Continue. Pages that aren't showing can't be tapped or read
    /// by VoiceOver.
    private var pages: some View {
        GeometryReader { proxy in
            HStack(spacing: 0) {
                ForEach(OnboardingStep.allCases, id: \.self) { step in
                    page(for: step)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .allowsHitTesting(step == model.step)
                        .accessibilityHidden(step != model.step)
                }
            }
            .offset(x: offset(width: proxy.size.width))
            .animation(reduceMotion ? nil : .snappy, value: model.step)
        }
        .clipped()
    }

    private func offset(width: CGFloat) -> CGFloat {
        let direction: CGFloat = layoutDirection == .rightToLeft ? 1 : -1
        return direction * CGFloat(model.step.rawValue) * width
    }

    @ViewBuilder
    private func page(for step: OnboardingStep) -> some View {
        switch step {
        case .profile: OnboardingProfileView(model: model)
        case .goal: OnboardingGoalView(model: model)
        case .health: OnboardingHealthView(model: model)
        }
    }
}

#Preview("Onboarding") {
    OnboardingFlowView(repository: PreviewOnboardingRepository()) {}
        .environment(GoalStore(repository: APIGoalRepository(client: .fixtures(.noGoal))))
}

#Preview("Missing profile") {
    OnboardingFlowView(
        repository: PreviewOnboardingRepository(),
        notice: "Set up your profile to keep using Flowt."
    ) {}
        .environment(GoalStore(repository: APIGoalRepository(client: .fixtures(.noGoal))))
}
