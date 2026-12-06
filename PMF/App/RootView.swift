
import SwiftUI

struct RootView: View {
    enum AppTab: Hashable {
        case home, swimTimes, mySwims, profile
    }

    @Environment(AppSession.self) private var session
    @Environment(\.authService) private var auth
    /// A1 is shown once, the first time the app opens without an account.
    @AppStorage(AppSession.hasSeenWelcomeKey) private var hasSeenWelcome = false
    @State private var selection: AppTab = .home
    /// Shared between the Swim Times tab and its search accessory under the tab bar.
    @State private var scheduleViewModel = ScheduleViewModel()
    /// Owns My Swims navigation (the tab pushes Log a swim through it).
    @State private var mySwimsViewModel = MySwimsViewModel()
    /// The tab Log a swim was opened from (Home's shortcuts), to go back to when it closes.
    @State private var logSwimReturnTab: AppTab?
    /// The swimmer's weekly goal, shared by Home, Profile and the goal sheet.
    @State private var goalStore = GoalStore()
    /// Who can see which leaderboard; Preferences, Home and the Leaderboards page read it.
    @State private var leaderboardSettings = LeaderboardSettings()
    /// A short confirmation shown at the top, e.g. after a password reset.
    @State private var toastMessage: PMFToastMessage?
    /// Whether this account connected Apple Health, and when a sync changed logged swims.
    @State private var appleHealth = AppleHealthLink()
    @State private var isSyncingAppleHealth = false
    @Environment(\.healthKitService) private var healthKitService
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system

    var body: some View {
        if session.mode == .restoring {
            // Reading the saved session takes a moment at launch.
            Color.clear.pmfScreenBackground()
        } else {
            tabs
        }
    }

    private var tabs: some View {
        TabView(selection: $selection) {
            // Signed-in users only. Guests never see a locked or greyed-out tab.
            if session.isSignedIn {
                Tab("Home", systemImage: "house", value: AppTab.home) {
                    HomeView()
                }
            }

            Tab("Swim Times", systemImage: "figure.pool.swim", value: AppTab.swimTimes) {
                ScheduleListView(viewModel: scheduleViewModel)
            }

            if session.isSignedIn {
                Tab("My Swims", systemImage: "chart.bar.fill", value: AppTab.mySwims) {
                    MySwimsView(viewModel: mySwimsViewModel)
                }
            }

            Tab("Profile", systemImage: "person.crop.circle", value: AppTab.profile) {
                ProfileView()
            }
        }
        .tint(PMFColor.primary)
        // The tab bar minimizes to the side on scroll on every tab, Swim Times included; the
        // search accessory then sits in line with it.
        .tabBarMinimizeBehavior(.onScrollDown)
        // Previously the tab bar stayed fixed on the Swim Times list, so the search accessory
        // owned the bottom edge. Kept here in case we go back to it.
        // .tabBarMinimizeBehavior(onSwimTimesList ? .never : .onScrollDown)
        // The accessory slot holds search on the Swim Times list and "Log a swim" on the My Swims
        // root. Either way the system slides it down beside the tab bar when that minimizes.
        .bottomAccessory(isEnabled: showsSearchAccessory || showsLogSwimAccessory || showsLogInAccessory) {
            if selection == .mySwims {
                LogSwimAccessory { mySwimsViewModel.logSwim() }
            } else if selection == .profile {
                // Opens the sign-in flow (A4, with a link to A2 Sign up) over the tabs.
                LogInAccessory { session.showAuth(.logIn) }
            } else {
                ScheduleSearchAccessory(viewModel: scheduleViewModel)
            }
        }
        // Features open the Plan a swim sheet through this, without importing the Planner feature.
        .environment(\.planSwimDestination, PlanSwimDestination { presentation, onSaved in
            AnyView(PlanSwimView(presentation: presentation, onSaved: onSaved))
        })
        // Profile and the Plan a swim sheet open the Google Calendar page through this.
        .environment(\.calendarSettingsDestination, CalendarSettingsDestination {
            AnyView(GoogleCalendarSettingsView())
        })
        // Home and Profile open the set / edit goal sheet through this, without importing
        // My Swims.
        .environment(\.goalSheetDestination, GoalSheetDestination {
            AnyView(GoalSheet())
        })
        .environment(goalStore)
        .environment(leaderboardSettings)
        // Home's leaderboard card opens the Leaderboards page through this.
        .environment(\.leaderboardsDestination, LeaderboardsDestination { board in
            AnyView(LeaderboardsView(initialBoard: board))
        })
        // Profile, My Swims and onboarding open Connect Apple Health through this, without
        // importing the HealthKit feature.
        .environment(\.appleHealthDestination, appleHealthDestination)
        .environment(appleHealth)
        // A past swim's page on Home opens Log a swim with that swim picked.
        // Log a swim stays a page in My Swims; back (or saving) returns to the tab it was opened from.
        .environment(\.logSwimDestination, LogSwimDestination { plannedSwimID in
            if selection != .mySwims { logSwimReturnTab = selection }
            mySwimsViewModel.logSwim(plannedSwimID: plannedSwimID)
            selection = .mySwims
        })
        .onChange(of: mySwimsViewModel.navigationPath.count) { _, count in
            guard count == 0, let origin = logSwimReturnTab else { return }
            logSwimReturnTab = nil
            selection = origin
        }
        // Leaving My Swims by hand forgets where Log a swim was opened from.
        .onChange(of: selection) { _, tab in
            if tab != .mySwims { logSwimReturnTab = nil }
        }
        // Home's Next swim card opens its pool through this, without importing Schedule.
        .environment(\.poolDetailDestination, PoolDetailDestination { poolID in
            AnyView(PoolDetailByIDView(poolID: poolID))
        })
        .preferredColorScheme(appearance.colorScheme)
        #if DEBUG
        // Profile > Feature Tester runs these (development builds).
        .environment(\.debugActions, debugActions)
        #endif
        .onAppear {
            normalizeSelection()
            showWelcomeOnFirstLaunch()
        }
        // When the app opens signed in, the backend checks Google Calendar for swims' events
        // the user deleted or moved (they come back as notices).
        .task(id: session.isSignedIn) {
            await syncAppleHealth()
            guard session.isSignedIn else { return }
            await leaderboardSettings.load()
            try? await APICalendarService().sync()
        }
        // Apple Health swims added since the last sync are saved whenever the app comes back.
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await syncAppleHealth() }
        }
        .onChange(of: session.mode) { _, mode in
            normalizeSelection()
            // A guest has no goal; the next sign-in loads it again.
            if mode != .signedIn {
                goalStore.reset()
                leaderboardSettings.reset()
            }
        }
        .pmfToast($toastMessage)
        // One cover for both flows, so when the sign-in flow ends on a new account the screen
        // goes straight from it to onboarding.
        .fullScreenCover(item: fullScreenFlow, onDismiss: fullScreenFlowDismissed) { flow in
            Group {
                switch flow {
                case .auth(let prompt):
                    AuthFlowView(
                        start: prompt.flowStart,
                        auth: auth,
                        onNotice: { toastMessage = .success($0) },
                        onAccountConfirmed: { session.beginOnboarding() }
                    ) {
                        session.authPrompt = nil
                    }
                case .onboarding:
                    OnboardingFlowView(notice: onboardingNotice) {
                        session.finishOnboarding()
                    }
                }
            }
            #if DEBUG
            .devTestExitButton()
            #endif
        }
        #if DEBUG
        // "Exit Dev Test" on a screen the Feature Tester opened: close it and show Home.
        .onChange(of: DebugSettings.shared.exitCount) {
            session.authPrompt = nil
            if session.needsOnboarding { session.finishOnboarding() }
            selection = .home
        }
        #endif
    }

    /// Onboarding for an account that already existed but has no profile (another phone, a
    /// reinstall): say why it's here, since it isn't the account's first sign-in.
    private var onboardingNotice: String? {
        session.onboardingReason == .missingProfile
            ? "Set up your profile to keep using Flowt."
            : nil
    }

    /// The sign-in or onboarding cover closed.
    private func fullScreenFlowDismissed() {
        #if DEBUG
        DebugSettings.shared.endDevTest()
        #endif
    }

    /// Guests on Profile: "Log in or Sign up" above the tabs. It also keeps the guest tab bar full
    /// width on both tabs, as the search bar does on Swim Times (decided 2026-12-05).
    private var showsLogInAccessory: Bool {
        !session.isSignedIn && selection == .profile
    }

    private var onSwimTimesList: Bool {
        selection == .swimTimes && scheduleViewModel.navigationPath.isEmpty
    }

    /// The search bar stays in the bottom accessory. When the tab bar minimizes on scroll, the
    /// system slides the accessory down beside it. While typing, the field moves above the keyboard
    /// (ScheduleListView) and the accessory is hidden.
    private var showsSearchAccessory: Bool {
        onSwimTimesList && !scheduleViewModel.isSearchActive
        // Search used to move into the nav bar once the large title collapsed:
        // onSwimTimesList && !scheduleViewModel.isNavBarCollapsed
    }

    /// "Log a swim" sits in the accessory on the My Swims root only; anything pushed there (Log a
    /// swim itself) covers it.
    private var showsLogSwimAccessory: Bool {
        session.isSignedIn && selection == .mySwims && mySwimsViewModel.navigationPath.isEmpty
    }

    /// What the full-screen cover shows: the sign-in flow when a screen asked for it, otherwise
    /// onboarding while a new account hasn't finished it, otherwise nothing.
    private var fullScreenFlow: Binding<FullScreenFlow?> {
        Binding(
            get: {
                if let prompt = session.authPrompt { return .auth(prompt) }
                if session.needsOnboarding { return .onboarding }
                return nil
            },
            set: { flow in
                // Onboarding can't be swiped away; only the sign-in flow clears on dismiss.
                if flow == nil { session.authPrompt = nil }
            }
        )
    }

    /// The Connect Apple Health page, for the signed-in account.
    private var appleHealthDestination: AppleHealthDestination {
        let service = healthKitService
        let session = self.session
        return AppleHealthDestination { onFinished in
            AnyView(ConnectAppleHealthView(service: service, userID: session.user?.id, onFinished: onFinished))
        }
    }

    #if DEBUG
    /// Profile > Feature Tester's actions in features Profile can't import (development builds).
    private var debugActions: DebugActions {
        let service = healthKitService
        let session = self.session
        let link = appleHealth
        return DebugActions(
            syncAppleHealth: {
                guard let userID = session.user?.id else { return "Not signed in" }
                let store = HealthSyncStore(userID: userID)
                guard store.isConnected else { return "Apple Health isn't connected" }
                guard service.isAvailable else { return "Apple Health isn't available on this device" }
                do {
                    let result = try await HealthSync(service: service, repository: APIHealthSyncRepository(), store: store).run()
                    if result.changedSwims { link.noteSwimsChanged() }
                    return HealthImportViewModel.toastText(for: result) ?? "No new swims"
                } catch {
                    return "Sync failed: \(error.localizedDescription)"
                }
            },
            resetAppleHealthSync: {
                guard let userID = session.user?.id else { return "Not signed in" }
                let store = HealthSyncStore(userID: userID)
                store.anchor = nil
                return "The next sync reads every swim again"
            }
        )
    }
    #endif

    /// Reads and saves the Apple Health swims added since the last sync, when this account
    /// connected Apple Health (claude/pmf-healthkit-decisions.md). Shows how many arrived.
    private func syncAppleHealth() async {
        guard session.isSignedIn, let userID = session.user?.id else {
            appleHealth.isConnected = false
            return
        }
        let store = HealthSyncStore(userID: userID)
        appleHealth.isConnected = store.isConnected
        guard store.isConnected, healthKitService.isAvailable, !isSyncingAppleHealth else { return }
        isSyncingAppleHealth = true
        defer { isSyncingAppleHealth = false }
        let sync = HealthSync(service: healthKitService, repository: APIHealthSyncRepository(), store: store)
        guard let result = try? await sync.run(), result.changedSwims else { return }
        appleHealth.noteSwimsChanged()
        if let text = HealthImportViewModel.toastText(for: result) {
            toastMessage = .success(text)
        }
    }

    private func showWelcomeOnFirstLaunch() {
        guard !session.isSignedIn, !hasSeenWelcome else { return }
        hasSeenWelcome = true
        session.showAuth(.welcome)
    }

    /// Signed-in users open on Home; guests open on Swim Times.
    /// Also moves a guest off a tab that no longer exists (e.g. after sign out).
    private func normalizeSelection() {
        if session.isSignedIn {
            selection = .home
        } else if selection == .home || selection == .mySwims {
            selection = .swimTimes
        }
    }
}

private extension View {
    /// Shows the tab bar's bottom accessory only when `isEnabled`, and removes its glass
    /// container otherwise. From iOS 26.1, a conditional inside `tabViewBottomAccessory` leaves an
    /// empty container behind, so 26.1+ uses the `isEnabled:` variant; on 26.0 the conditional
    /// still hides the whole accessory.
    @ViewBuilder
    func bottomAccessory<Content: View>(
        isEnabled: Bool,
        @ViewBuilder content: () -> Content
    ) -> some View {
        if #available(iOS 26.1, *) {
            tabViewBottomAccessory(isEnabled: isEnabled, content: content)
        } else {
            tabViewBottomAccessory {
                if isEnabled { content() }
            }
        }
    }
}

#Preview("Signed in") {
    RootView()
        .environment(AppSession(mode: .signedIn))
}

#Preview("Guest") {
    RootView()
        .environment(AppSession(mode: .guest))
}

/// What RootView's full-screen cover can show.
private enum FullScreenFlow: Identifiable {
    case auth(AppSession.AuthPrompt)
    case onboarding

    var id: String {
        switch self {
        case .auth(let prompt): "auth-\(prompt.rawValue)"
        case .onboarding: "onboarding"
        }
    }
}

private extension AppSession.AuthPrompt {
    var flowStart: AuthFlowView.Start {
        switch self {
        case .welcome: .welcome
        case .logIn: .logIn
        case .signUp: .signUp
        }
    }
}
