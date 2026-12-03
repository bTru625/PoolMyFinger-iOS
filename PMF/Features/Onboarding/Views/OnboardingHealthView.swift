//
//  OnboardingHealthView.swift
//  PMF
//

import SwiftUI

/// Step 3: connect Apple Health, or skip. "Connect Apple Health" opens the Connect page
/// (`appleHealthDestination`) in a sheet; its Done ends onboarding
/// (`OnboardingViewModel.connectAppleHealth`). Closing the sheet without connecting stays here.
struct OnboardingHealthView: View {
    let model: OnboardingViewModel

    @Environment(\.appleHealthDestination) private var appleHealth
    @State private var isConnecting = false

    var body: some View {
        OnboardingPage(title: "Connect Apple Health") {
            VStack(alignment: .leading, spacing: PMFSpacing.l) {
                Image(systemName: "heart.fill")
                    .font(.largeTitle)
                    .foregroundStyle(PMFColor.primary)
                    .frame(width: 72, height: 72)
                    .background(PMFColor.tint, in: Circle())
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .pmfCard(padding: PMFSpacing.l)
        } actions: {
            Button("Connect Apple Health") { isConnecting = true }
                .buttonStyle(.pmfPrimary)
            Button("Skip for now") { model.finish() }
                .buttonStyle(.pmfSecondary)
        }
        .sheet(isPresented: $isConnecting) {
            NavigationStack {
                appleHealth(onFinished: { model.connectAppleHealth() })
            }
        }
    }
}

#Preview {
    OnboardingHealthView(model: OnboardingViewModel(repository: PreviewOnboardingRepository()) {})
        .pmfScreenBackground()
}
