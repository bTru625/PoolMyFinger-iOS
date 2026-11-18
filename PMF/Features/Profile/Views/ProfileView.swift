//
//  ProfileView.swift
//  PMF
//

import SwiftUI

/// Tab 4. Signed-in users see account, Swim Buddies and settings; guests see a reduced version.
struct ProfileView: View {
    @Environment(AppSession.self) private var session
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system
    @State private var isSigningOut = false
    @State private var signOutFailed = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PMFSpacing.l) {
                    accountCard

                    appearanceCard

                    if session.isSignedIn {
                        Text("More settings to come.")
                            .font(PMFFont.secondary)
                            .foregroundStyle(PMFColor.textSecondary)

                        signOutButton
                    }
                }
                .padding(PMFSpacing.l)
            }
            .navigationTitle("Profile")
            .pmfScreenBackground()
            .alert("Couldn't sign out", isPresented: $signOutFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Check your connection and try again.")
            }
        }
    }

    /// P1 shows the account; P2 (guests) shows Log in / Sign up above the preferences.
    @ViewBuilder private var accountCard: some View {
        if session.isSignedIn {
            VStack(alignment: .leading, spacing: PMFSpacing.xs) {
                Text("Account").pmfEyebrow()
                Text(session.user?.email ?? "Signed in")
                    .font(PMFFont.body)
                    .foregroundStyle(PMFColor.text)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .pmfCard(padding: PMFSpacing.l)
        } else {
            VStack(alignment: .leading, spacing: PMFSpacing.m) {
                Text("Plan swims, log them and track your weekly goal with a free account.")
                    .font(PMFFont.body)
                    .foregroundStyle(PMFColor.text)
                Button("Sign up") { session.showAuth(.signUp) }
                    .buttonStyle(.pmfPrimary)
                Button("Log in") { session.showAuth(.logIn) }
                    .buttonStyle(.pmfSecondary)
            }
            .pmfCard(padding: PMFSpacing.l)
        }
    }

    private var signOutButton: some View {
        Button("Sign out") {
            isSigningOut = true
            Task {
                defer { isSigningOut = false }
                do {
                    try await session.signOut()
                } catch {
                    signOutFailed = true
                }
            }
        }
        .buttonStyle(.pmfSecondary)
        .disabled(isSigningOut)
    }

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Appearance")
                .font(.headline)
                .foregroundStyle(PMFColor.text)
            Picker("Appearance", selection: $appearance) {
                ForEach(AppAppearance.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            .pickerStyle(.segmented)
            Text("System follows your phone's light or dark setting.")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
        }
        .pmfCard(padding: PMFSpacing.l)
    }
}

#Preview("Signed in") {
    ProfileView()
        .environment(AppSession(mode: .signedIn))
}

#Preview("Guest") {
    ProfileView()
        .environment(AppSession(mode: .guest))
}
