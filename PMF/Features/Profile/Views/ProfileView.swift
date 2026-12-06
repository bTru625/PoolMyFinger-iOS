//
//  ProfileView.swift
//  PMF
//

import SwiftUI
import UIKit

/// Tab 4. Signed in (P1): account, Swim Buddies and settings. Guests (P2): a "Swim with an account" card (the "Log in or Sign up" bar sits above the tab bar),
/// then Preferences and About. Guests never see locked or greyed-out rows.
struct ProfileView: View {
    @Environment(AppSession.self) private var session
    @Environment(\.openURL) private var openURL
    @State private var viewModel: ProfileViewModel
    @State private var buddiesViewModel: SwimBuddiesViewModel
    @State private var isConfirmingSignOut = false
    @State private var isSigningOut = false
    @State private var signOutErrorMessage: String?
    /// The shared goal; nil in previews that don't set one (the goal row then shows no value).
    @Environment(GoalStore.self) private var goals: GoalStore?
    @Environment(\.goalSheetDestination) private var goalSheet
    @Environment(\.calendarSettingsDestination) private var calendarSettings
    @Environment(\.appleHealthDestination) private var appleHealth
    @State private var isShowingGoalSheet = false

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
            .toolbar(.hidden, for: .navigationBar)
            .pmfScreenBackground()
            .refreshable { await loadIfSignedIn() }
            .task(id: session.mode) { await loadIfSignedIn() }
            .sheet(isPresented: $isShowingGoalSheet) { goalSheet() }
            .alert("Sign out?", isPresented: $isConfirmingSignOut) {
                Button("Sign Out", role: .destructive) {
                    Task { await signOut() }
                }
                Button("Cancel", role: .cancel) {}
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
        }
    }

    // MARK: - Signed in (P1)

    @ViewBuilder
    private var signedInContent: some View {
        accountHeader

        ProfileSection {
            goalRow
        }
        .buttonStyle(.plain)

        ProfileSection {
            NavigationLink {
                SwimBuddiesView(viewModel: buddiesViewModel)
            } label: {
                ProfileRow(
                    title: "Swim Buddies",
                    systemImage: "person.2",
                    badgeText: newRequestsText
                )
            }
            notificationsRow
        }
        .buttonStyle(.plain)

        ProfileSection {
            NavigationLink {
                UpdateInfoView(viewModel: viewModel)
            } label: {
                ProfileRow(title: "Username and Password", systemImage: "person.crop.circle")
            }
            NavigationLink {
                PreferencesView()
            } label: {
                ProfileRow(title: "Preferences", systemImage: "slider.horizontal.3")
            }
            // P6: Google Calendar is built by the Calendar feature.
            NavigationLink {
                calendarSettings()
            } label: {
                ProfileRow(title: "Google Calendar", systemImage: "calendar")
            }
            // L1: Connect Apple Health is built by the HealthKit feature.
            NavigationLink {
                appleHealth()
            } label: {
                ProfileRow(title: "Apple Health", systemImage: "heart")
            }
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

        #if DEBUG
        // Development builds only: buttons that run features on demand.
        ProfileSection {
            NavigationLink {
                FeatureTesterView()
            } label: {
                ProfileRow(title: "Feature Tester", systemImage: "wrench.and.screwdriver")
            }
        }
        .buttonStyle(.plain)
        #endif
    }

    /// "My Goal", with the current goal when there is one. Opens the goal sheet.
    private var goalRow: some View {
        Button {
            isShowingGoalSheet = true
        } label: {
            ProfileRow(
                title: "My Goal",
                systemImage: "target",
                value: goals?.goal?.summary
            )
        }
        .accessibilityHint("Opens the weekly goal sheet")
    }

    /// "1 New Request" / "3 New Requests"; nil (no badge) when there are none.
    private var newRequestsText: String? {
        let count = buddiesViewModel.incomingRequestCount
        guard count > 0 else { return nil }
        return count == 1 ? "1 New Request" : "\(count) New Requests"
    }

    /// Full name and username as plain text on the background (no card, no avatar).
    @ViewBuilder
    private var accountHeader: some View {
        Group {
            if let profile = viewModel.profile {
                VStack(alignment: .leading, spacing: PMFSpacing.xs) {
                    Text(profile.nameForDisplay)
                        .font(PMFFont.screenTitle)
                        .foregroundStyle(PMFColor.text)
                    Text("@\(profile.username)")
                        .font(PMFFont.body)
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
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, PMFSpacing.xs)
    }

    // MARK: - Guest (P2)

    @ViewBuilder
    private var guestContent: some View {
        // What an account adds, worded like the first-launch welcome. "Log in or Sign up" is in
        // the bar above the tabs (LogInAccessory, installed by RootView), not in this card.
        VStack(alignment: .leading, spacing: PMFSpacing.l) {
            Text("Swim with an account")
                .font(PMFFont.headline)
                .foregroundStyle(PMFColor.text)
            ForEach(AccountBenefit.withAccount) { benefit in
                PMFFeatureRow(symbol: benefit.symbol, title: benefit.title, detail: benefit.detail)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
            ProfileRow(title: "Phone Notifications", systemImage: "bell", trailing: .external)
        }
        .accessibilityHint("Opens notification settings for Flowt in the Settings app")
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
        await goals?.loadIfNeeded()
    }

    private func signOut() async {
        isSigningOut = true
        defer { isSigningOut = false }
        do {
            // Signs out of Supabase Auth; AppSession switches to guest mode when Supabase
            // reports it, so the tabs update on their own.
            try await session.signOut()
            viewModel.reset()
            buddiesViewModel.reset()
        } catch {
            signOutErrorMessage = (error as? LocalizedError)?.errorDescription
                ?? "Something went wrong. Try again."
        }
    }
}


#Preview("Signed in") {
    ProfileView()
        .environment(AppSession(mode: .signedIn))
        .environment(GoalStore())
        .environment(\.goalSheetDestination, GoalSheetDestination { AnyView(GoalSheet()) })
}

#Preview("Signed in, no goal") {
    ProfileView()
        .environment(AppSession(mode: .signedIn))
        .environment(GoalStore(repository: APIGoalRepository(client: .fixtures(.noGoal))))
        .environment(\.goalSheetDestination, GoalSheetDestination { AnyView(GoalSheet()) })
}

#Preview("Guest") {
    ProfileView()
        .environment(AppSession(mode: .guest))
}
