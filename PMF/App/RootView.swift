
import SwiftUI

struct RootView: View {
    enum AppTab: Hashable {
        case home, swimTimes, mySwims, profile
    }

    @Environment(AppSession.self) private var session
    @Environment(\.authService) private var auth
    /// A1 is shown once, the first time the app opens without an account.
    @AppStorage("hasSeenWelcome") private var hasSeenWelcome = false
    @State private var selection: AppTab = .home
    /// Shared between the Swim Times tab and its search accessory under the tab bar.
    @State private var scheduleViewModel = ScheduleViewModel()
    /// Owns My Swims navigation (the tab pushes Log a swim through it).
    @State private var mySwimsViewModel = MySwimsViewModel()
    /// The swimmer's weekly goal, shared by Home, Profile and the goal sheet.
    @State private var goalStore = GoalStore()
    /// A short confirmation shown at the top, e.g. after a password reset.
    @State private var toastMessage: PMFToastMessage?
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
        .bottomAccessory(isEnabled: showsSearchAccessory || showsLogSwimAccessory) {
            if selection == .mySwims {
                LogSwimAccessory { mySwimsViewModel.logSwim() }
            } else {
                ScheduleSearchAccessory(viewModel: scheduleViewModel)
            }
        }
        // Features open Plan a swim through this, without importing the Planner feature.
        .environment(\.planSwimDestination, PlanSwimDestination { request in
            AnyView(PlanSwimView(request: request))
        })
        // Home and Profile open the set / edit goal sheet through this, without importing
        // My Swims.
        .environment(\.goalSheetDestination, GoalSheetDestination {
            AnyView(GoalSheet())
        })
        .environment(goalStore)
        // Home's Next swim card opens its pool through this, without importing Schedule.
        .environment(\.poolDetailDestination, PoolDetailDestination { poolID in
            AnyView(PoolDetailByIDView(poolID: poolID))
        })
        .preferredColorScheme(appearance.colorScheme)
        .onAppear {
            normalizeSelection()
            showWelcomeOnFirstLaunch()
        }
        .onChange(of: session.mode) { _, mode in
            normalizeSelection()
            // A guest has no goal; the next sign-in loads it again.
            if mode != .signedIn { goalStore.reset() }
        }
        .pmfToast($toastMessage)
        .fullScreenCover(item: authPrompt) { prompt in
            AuthFlowView(
                start: prompt.flowStart,
                auth: auth,
                onNotice: { toastMessage = .success($0) }
            ) {
                session.authPrompt = nil
            }
        }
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

    private var authPrompt: Binding<AppSession.AuthPrompt?> {
        Binding(get: { session.authPrompt }, set: { session.authPrompt = $0 })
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

private extension AppSession.AuthPrompt {
    var flowStart: AuthFlowView.Start {
        switch self {
        case .welcome: .welcome
        case .logIn: .logIn
        case .signUp: .signUp
        }
    }
}
