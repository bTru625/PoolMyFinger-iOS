
import SwiftUI

struct RootView: View {
    enum AppTab: Hashable {
        case home, swimTimes, fitness, profile
    }

    @Environment(AppSession.self) private var session
    @Environment(\.authService) private var auth
    /// A1 is shown once, the first time the app opens without an account.
    @AppStorage("hasSeenWelcome") private var hasSeenWelcome = false
    @State private var selection: AppTab = .home
    /// Shared between the Swim Times tab and its search accessory under the tab bar.
    @State private var scheduleViewModel = ScheduleViewModel()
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
                Tab("Fitness", systemImage: "chart.bar.fill", value: AppTab.fitness) {
                    SwimLogListView()
                }
            }

            Tab("Profile", systemImage: "person.crop.circle", value: AppTab.profile) {
                ProfileView()
            }
        }
        .tint(PMFColor.primary)
        // The search accessory owns the bottom edge on Swim Times, so the tab bar
        // stays in place there; other tabs keep the minimize-on-scroll behaviour.
        .tabBarMinimizeBehavior(selection == .swimTimes ? .never : .onScrollDown)
        // The search accessory exists only on Swim Times; other tabs have no accessory at all.
        .bottomAccessory(isEnabled: selection == .swimTimes) {
            ScheduleSearchAccessory(viewModel: scheduleViewModel)
        }
        .preferredColorScheme(appearance.colorScheme)
        .onAppear {
            normalizeSelection()
            showWelcomeOnFirstLaunch()
        }
        .onChange(of: session.mode) { _, _ in normalizeSelection() }
        .fullScreenCover(item: authPrompt) { prompt in
            AuthFlowView(start: prompt.flowStart, auth: auth) {
                session.authPrompt = nil
            }
        }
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
        } else if selection == .home || selection == .fitness {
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
