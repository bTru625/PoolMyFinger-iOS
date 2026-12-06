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
            // TODO: (Brett) Replace the "Flowt" title with the logo once it exists.
            title: "Flowt",
            subtitle: "Up for another swim?"
        ) {
            VStack(alignment: .leading, spacing: PMFSpacing.l) {
                ForEach(AccountBenefit.welcome) { benefit in
                    PMFFeatureRow(symbol: benefit.symbol, title: benefit.title, detail: benefit.detail)
                }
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
}

#Preview {
    NavigationStack {
        WelcomeView(model: AuthViewModel(auth: PreviewAuthService()) {})
    }
}
