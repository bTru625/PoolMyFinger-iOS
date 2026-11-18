
import SwiftUI

struct RootView: View {
    enum AppTab: Hashable {
        case home, swimTimes, fitness, profile
    }

    @Environment(AppSession.self) private var session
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
        .tabViewBottomAccessory {
            if selection == .swimTimes {
                ScheduleSearchAccessory(viewModel: scheduleViewModel)
            }
        }
        .preferredColorScheme(appearance.colorScheme)
        .onAppear(perform: normalizeSelection)
        .onChange(of: session.mode) { _, _ in normalizeSelection() }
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

#Preview("Signed in") {
    RootView()
        .environment(AppSession(mode: .signedIn))
}

#Preview("Guest") {
    RootView()
        .environment(AppSession(mode: .guest))
}
