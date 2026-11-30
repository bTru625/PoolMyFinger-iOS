//
//  OnboardingHealthView.swift
//  PMF
//

import SwiftUI

/// Step 3: connect Apple Health, or skip. A placeholder until Phase 2: "Connect Apple Health"
/// only ends onboarding (`OnboardingViewModel.connectAppleHealth`).
struct OnboardingHealthView: View {
    let model: OnboardingViewModel

    var body: some View {
        OnboardingPage(title: "Connect Apple Health") {
            VStack(alignment: .leading, spacing: PMFSpacing.l) {
                Image(systemName: "heart.fill")
                    .font(.largeTitle)
                    .foregroundStyle(PMFColor.primary)
                    .frame(width: 72, height: 72)
                    .background(PMFColor.tint, in: Circle())
                    .accessibilityHidden(true)
                PMFChip(text: "Coming soon")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .pmfCard(padding: PMFSpacing.l)
        } actions: {
            Button("Connect Apple Health") { model.connectAppleHealth() }
                .buttonStyle(.pmfPrimary)
            Button("Skip for now") { model.finish() }
                .buttonStyle(.pmfSecondary)
        }
    }
}

#Preview {
    OnboardingHealthView(model: OnboardingViewModel(repository: PreviewOnboardingRepository()) {})
        .pmfScreenBackground()
}
