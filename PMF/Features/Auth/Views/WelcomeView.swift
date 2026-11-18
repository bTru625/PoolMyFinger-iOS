//
//  WelcomeView.swift
//  PMF
//

import SwiftUI

/// A1 First launch: what the app does, then Log in / Sign up, or carry on as a guest.
struct WelcomeView: View {
    let model: AuthViewModel

    var body: some View {
        AuthScreen(
            title: "Pool My Finger",
            subtitle: "Free swims at Montréal's public pools, in one place."
        ) {
            VStack(alignment: .leading, spacing: PMFSpacing.l) {
                feature("figure.pool.swim", "Find a free swim",
                        "Every pool's free-swim times, with filters for day, time and area.")
                feature("calendar.badge.plus", "Plan your swims",
                        "Save swims, get reminders and invite a Swim Buddy.")
                feature("chart.bar.fill", "Track your progress",
                        "Log your swims and keep an eye on your weekly goal.")
            }
            .pmfCard(padding: PMFSpacing.l)

            VStack(spacing: PMFSpacing.m) {
                Button("Sign up") { model.show(.signUp) }
                    .buttonStyle(.pmfPrimary)
                Button("Log in") { model.show(.logIn) }
                    .buttonStyle(.pmfSecondary)
                Button("Skip for now, continue as guest") { model.continueAsGuest() }
                    .font(PMFFont.secondary)
                    .padding(.top, PMFSpacing.s)
            }
        }
    }

    private func feature(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: PMFSpacing.m) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(PMFColor.primary)
                .frame(width: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: PMFSpacing.xs) {
                Text(title).font(.headline).foregroundStyle(PMFColor.text)
                Text(detail).font(PMFFont.secondary).foregroundStyle(PMFColor.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack {
        WelcomeView(model: AuthViewModel(auth: PreviewAuthService()) {})
    }
}
