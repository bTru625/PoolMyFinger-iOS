//
//  ProfileView.swift
//  PMF
//

import SwiftUI
import UIKit

/// Tab 4. Signed in (P1): account, Swim Buddies and settings. Guests (P2): Log in / Sign up,
/// then Preferences and About. Guests never see locked or greyed-out rows.
struct ProfileView: View {
    @Environment(AppSession.self) private var session
    @Environment(\.openURL) private var openURL
    @State private var viewModel: ProfileViewModel
    @State private var buddiesViewModel: SwimBuddiesViewModel
    @State private var isConfirmingSignOut = false
    @State private var isSigningOut = false
    @State private var signOutErrorMessage: String?
    @State private var isShowingLogIn = false

    /// Pass view models to inject test data; nil uses the defaults. (They're created in the body
    /// because default argument values aren't main-actor isolated, but the view models are.)
    init(viewModel: ProfileViewModel? = nil, buddiesViewModel: SwimBuddiesViewModel? = nil) {
        _viewModel = State(initialValue: viewModel ?? ProfileViewModel())
        _buddiesViewModel = State(initialValue: buddiesViewModel ?? SwimBuddiesViewModel())
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PMFSpacing.xl) {
                    if session.isSignedIn {
                        signedInContent
                    } else {
                        guestContent
                    }
                }
                .padding(PMFSpacing.l)
            }
            .navigationTitle("Profile")
            .pmfScreenBackground()
            .refreshable { await loadIfSignedIn() }
            .task(id: session.mode) { await loadIfSignedIn() }
            .confirmationDialog("Sign out?", isPresented: $isConfirmingSignOut, titleVisibility: .visible) {
                Button("Sign Out", role: .destructive) {
                    Task { await signOut() }
                }
            } message: {
                Text("You can keep browsing Swim Times as a guest.")
            }
            .alert(
                "Couldn't sign out",
                isPresented: Binding(
                    get: { signOutErrorMessage != nil },
                    set: { if !$0 { signOutErrorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(signOutErrorMessage ?? "")
            }
            .sheet(isPresented: $isShowingLogIn) {
                // TODO: (Auth) Replace with the real Log in / Sign up flow (A1 to A4, CLAUDE.md section 6).
                NavigationStack {
                    PlaceholderPageView(title: "Log in / Sign up")
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { isShowingLogIn = false }
                            }
                        }
                }
            }
        }
    }

    // MARK: - Signed in (P1)

    @ViewBuilder
    private var signedInContent: some View {
        accountHeader

        ProfileSection {
            NavigationLink {
                SwimBuddiesView(viewModel: buddiesViewModel)
            } label: {
                ProfileRow(
                    title: "Swim Buddies",
                    systemImage: "person.2",
                    badgeCount: buddiesViewModel.incomingRequestCount
                )
            }
            NavigationLink {
                PreferencesView()
            } label: {
                ProfileRow(title: "Preferences", systemImage: "slider.horizontal.3")
            }
            // TODO: Add the Calendar row (P6, connect or disconnect Google Calendar) once the
            // GoogleSignIn package and client ID are set up.
            notificationsRow
            aboutRow
        }
        .buttonStyle(.plain)

        ProfileSection {
            Button {
                isConfirmingSignOut = true
            } label: {
                ProfileRow(
                    title: isSigningOut ? "Signing out…" : "Sign out",
                    systemImage: "rectangle.portrait.and.arrow.right",
                    trailing: .hidden
                )
            }
            .disabled(isSigningOut)

            NavigationLink {
                DeleteAccountView(viewModel: viewModel)
            } label: {
                ProfileRow(title: "Delete account", systemImage: "trash", isDestructive: true)
            }
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var accountHeader: some View {
        HStack(spacing: PMFSpacing.l) {
            if let profile = viewModel.profile {
                ProfileAvatar(name: profile.nameForDisplay, size: 60)
                VStack(alignment: .leading, spacing: PMFSpacing.xs) {
                    Text(profile.nameForDisplay)
                        .font(PMFFont.headline)
                        .foregroundStyle(PMFColor.text)
                    Text("@\(profile.username)")
                        .font(PMFFont.body)
                        .foregroundStyle(PMFColor.text)
                    Text(profile.email)
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                }
                .accessibilityElement(children: .combine)
            } else if let message = viewModel.loadErrorMessage {
                VStack(alignment: .leading, spacing: PMFSpacing.s) {
                    Text(message)
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                    Button("Try again") {
                        Task { await viewModel.load() }
                    }
                    .font(PMFFont.chip)
                    .foregroundStyle(PMFColor.primary)
                }
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 60)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard(padding: PMFSpacing.l)
    }

    // MARK: - Guest (P2)

    @ViewBuilder
    private var guestContent: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Swim with an account")
                .font(PMFFont.headline)
                .foregroundStyle(PMFColor.text)
            Text("Plan swims, log your progress and swim with Swim Buddies.")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
            Button("Log in / Sign up") { isShowingLogIn = true }
                .buttonStyle(.pmfPrimary)
                .padding(.top, PMFSpacing.xs)
        }
        .pmfCard(padding: PMFSpacing.l)

        ProfileSection {
            NavigationLink {
                PreferencesView()
            } label: {
                ProfileRow(title: "Preferences", systemImage: "slider.horizontal.3")
            }
            aboutRow
        }
        .buttonStyle(.plain)
    }

    // MARK: - Shared rows

    /// Opens this app's page in iOS Settings, where notifications can be turned on or off.
    private var notificationsRow: some View {
        Button {
            if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                openURL(url)
            }
        } label: {
            ProfileRow(title: "Notifications", systemImage: "bell", trailing: .external)
        }
        .accessibilityHint("Opens notification settings for Pool My Finger in the Settings app")
    }

    private var aboutRow: some View {
        NavigationLink {
            AboutLegalView()
        } label: {
            ProfileRow(title: "About and legal", systemImage: "info.circle")
        }
    }

    // MARK: - Actions

    private func loadIfSignedIn() async {
        guard session.isSignedIn else {
            viewModel.reset()
            buddiesViewModel.reset()
            return
        }
        await viewModel.load()
        await buddiesViewModel.load()
    }

    private func signOut() async {
        isSigningOut = true
        defer { isSigningOut = false }
        do {
            try await viewModel.signOut()
            buddiesViewModel.reset()
            // TODO: (Auth) AuthViewModel should set this once auth is built.
            session.mode = .guest
        } catch {
            signOutErrorMessage = (error as? LocalizedError)?.errorDescription
                ?? "Something went wrong. Try again."
        }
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
