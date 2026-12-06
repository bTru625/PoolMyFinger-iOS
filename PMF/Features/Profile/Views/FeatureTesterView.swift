//
//  FeatureTesterView.swift
//  PMF
//
//  Development builds only (#if DEBUG): Profile > Feature Tester, a page of buttons that run
//  features on demand, so they can be checked without a new account or a second phone.
//  Home and the data layer read its switches through `DebugSettings` (Core/Debug); Apple Health
//  and the leaderboards are reached through `DebugActions`, which RootView sets.
//

#if DEBUG
import SwiftUI

struct FeatureTesterView: View {
    @Environment(AppSession.self) private var session
    @Environment(\.debugActions) private var actions
    @State private var settings = DebugSettings.shared
    @State private var toast: PMFToastMessage?
    @Environment(LeaderboardSettings.self) private var leaderboards: LeaderboardSettings?
    @State private var isShowingPublicAlert = false
    @State private var isShowingBuddiesAlert = false
    @State private var isSyncing = false
    @State private var nameToCheck = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PMFSpacing.xl) {
                accountSection
                homeSection
                dataSection
                appleHealthSection
                nameSection
                feedbackSection
                APICheckCard()
            }
            .padding(PMFSpacing.l)
        }
        .navigationTitle("Feature Tester")
        .navigationBarTitleDisplayMode(.inline)
        .pmfScreenBackground()
        .pmfToast($toast)
        // The two leaderboard opt-in alerts, as the app shows them (they save for real).
        .publicLeaderboardAlert(isPresented: $isShowingPublicAlert) {
            toast = await leaderboards?.setPublicBoard(true) == true ? .success("Joined the public leaderboard") : .error("Couldn't save")
        }
        .buddiesLeaderboardAlert(isPresented: $isShowingBuddiesAlert) {
            toast = await leaderboards?.setBuddiesBoard(true) == true ? .success("Joined the Swim Buddies leaderboard") : .error("Couldn't save")
        }
    }

    // MARK: Account and first run

    private var accountSection: some View {
        ProfileSection(title: "Account") {
            // Onboarding over the tabs for the signed-in account, as after a new account's email
            // is confirmed. The profile pre-fills; finishing lands on Home.
            Button {
                settings.beginDevTest()
                session.beginOnboarding()
            } label: {
                ProfileRow(title: "Run Onboarding", systemImage: "figure.pool.swim", trailing: .hidden)
            }
            // The first-launch welcome (A1) now, and again at the next launch while signed out.
            Button {
                UserDefaults.standard.set(false, forKey: AppSession.hasSeenWelcomeKey)
                settings.beginDevTest()
                session.showAuth(.welcome)
            } label: {
                ProfileRow(title: "Show First Launch", systemImage: "sparkles", trailing: .hidden)
            }
            Button {
                resetLocalSettings()
            } label: {
                ProfileRow(title: "Reset Local Settings", systemImage: "arrow.counterclockwise", trailing: .hidden)
            }
        }
        .buttonStyle(.plain)
    }

    /// What the phone stores: appearance, the saved postal code, the first-launch and
    /// unfinished-onboarding flags, and every Feature Tester switch.
    private func resetLocalSettings() {
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: AppAppearance.storageKey)
        defaults.removeObject(forKey: PostalCode.storageKey)
        defaults.set(false, forKey: AppSession.hasSeenWelcomeKey)
        if session.needsOnboarding { session.finishOnboarding() }
        defaults.removeObject(forKey: AppSession.pendingOnboardingKey)
        settings.reset()
        toast = .success("Local settings reset")
    }

    // MARK: Home

    private var homeSection: some View {
        ProfileSection(title: "Home") {
            TesterControlRow(title: "Weekly goal", systemImage: "target") {
                Picker("Weekly goal", selection: Binding(get: { settings.goalOverride }, set: { settings.setGoalOverride($0) })) {
                    ForEach(DebugSettings.GoalOverride.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.menu)
                .labelsHidden()
            }
            TesterControlRow(title: "Sample notifications", systemImage: "bell.badge") {
                Toggle("Sample notifications", isOn: Binding(
                    get: { settings.showsSampleNotices }, set: { settings.setShowsSampleNotices($0) }
                ))
                .labelsHidden()
                .tint(PMFColor.primary)
            }
            TesterControlRow(title: "C.Flo", systemImage: "chart.line.uptrend.xyaxis") {
                HStack(spacing: PMFSpacing.s) {
                    Text(settings.cfloBoost == 0 ? "Real" : "+\(settings.cfloBoost)")
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                        .monospacedDigit()
                    Button("+10") { settings.raiseCFlo(by: 10) }
                    Button("+50") { settings.raiseCFlo(by: 50) }
                    Button("Reset") { settings.setCFloBoost(0) }
                        .disabled(settings.cfloBoost == 0)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            // The animation plays for a rise from the base to the current score: set the base
            // to 1000 (or raise C.Flo above it), then play it.
            TesterControlRow(title: "C.Flo base", systemImage: "number") {
                HStack(spacing: PMFSpacing.s) {
                    Text(settings.cfloBase.map(String.init) ?? "Real")
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                        .monospacedDigit()
                    Button("Set 1000") { settings.setCFloBase(1000) }
                        .disabled(settings.cfloBase == 1000)
                    Button("Reset") { settings.setCFloBase(nil) }
                        .disabled(settings.cfloBase == nil)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            Button {
                // Home needs a weekly goal and a score above the base to play it.
                settings.requestCFloReplay()
                settings.exitDevTest()
            } label: {
                ProfileRow(title: "Play C.Flo Change", systemImage: "play.circle", trailing: .hidden)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Data

    private var dataSection: some View {
        ProfileSection(title: "Data") {
            TesterControlRow(title: "Use sample data", systemImage: "tray.full") {
                Toggle("Use sample data", isOn: Binding(
                    get: { settings.usesSampleData }, set: { settings.setUsesSampleData($0) }
                ))
                .labelsHidden()
                .tint(PMFColor.primary)
            }
            TesterControlRow(title: "Sample set", systemImage: "square.stack.3d.up") {
                Picker("Sample set", selection: Binding(get: { settings.sampleScenario }, set: { settings.setSampleScenario($0) })) {
                    ForEach(FixtureScenario.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                .pickerStyle(.menu)
                .labelsHidden()
            }
            if settings.needsRelaunch {
                ProfileRow(title: "Relaunch to apply", systemImage: "arrow.clockwise", trailing: .hidden)
            }
        }
    }

    // MARK: Apple Health and leaderboards

    private var appleHealthSection: some View {
        ProfileSection(title: "Apple Health") {
            Button {
                Task {
                    isSyncing = true
                    defer { isSyncing = false }
                    toast = .success(await actions.syncAppleHealth())
                }
            } label: {
                ProfileRow(title: isSyncing ? "Syncing…" : "Sync Now", systemImage: "heart", trailing: .hidden)
            }
            .disabled(isSyncing)
            Button {
                toast = .success(actions.resetAppleHealthSync())
            } label: {
                ProfileRow(title: "Reset Sync", systemImage: "arrow.counterclockwise.heart", trailing: .hidden)
            }
            Button {
                isShowingPublicAlert = true
            } label: {
                ProfileRow(title: "Show Public Leaderboard Alert", systemImage: "trophy", trailing: .hidden)
            }
            Button {
                isShowingBuddiesAlert = true
            } label: {
                ProfileRow(title: "Show Buddies Leaderboard Alert", systemImage: "person.2", trailing: .hidden)
            }
            Button {
                if let userID = session.user?.id {
                    UserDefaults.standard.removeObject(forKey: LeaderboardSettings.offeredKey(userID))
                }
                toast = .success("Home will offer the buddies board again")
            } label: {
                ProfileRow(title: "Reset Buddies Alert", systemImage: "arrow.counterclockwise", trailing: .hidden)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: Username filter

    private var nameSection: some View {
        ProfileSection(title: "Name check") {
            TextField("Username or name", text: $nameToCheck)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(PMFFont.body)
                .padding(.horizontal, PMFSpacing.l)
                .padding(.vertical, PMFSpacing.m)
            if !nameToCheck.isEmpty {
                ProfileRow(title: "Username", systemImage: "at",
                           value: AuthValidation.usernameProblem(nameToCheck) ?? "Allowed", trailing: .hidden)
                ProfileRow(title: "Display name", systemImage: "person",
                           value: AuthValidation.displayNameProblem(nameToCheck) ?? "Allowed", trailing: .hidden)
            }
        }
    }

    // MARK: Toasts

    private var feedbackSection: some View {
        ProfileSection(title: "Toasts") {
            Button {
                toast = .success("Swim planned")
            } label: {
                ProfileRow(title: "Show Success Toast", systemImage: "checkmark.circle", trailing: .hidden)
            }
            Button {
                toast = .error("Something went wrong. Try again in a moment.")
            } label: {
                ProfileRow(title: "Show Error Toast", systemImage: "exclamationmark.triangle", trailing: .hidden)
            }
        }
        .buttonStyle(.plain)
    }
}

/// A Feature Tester row with a control on the right, laid out like `ProfileRow`.
private struct TesterControlRow<Control: View>: View {
    let title: String
    let systemImage: String
    @ViewBuilder var control: Control

    var body: some View {
        HStack(spacing: PMFSpacing.m) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(PMFColor.primary)
                .frame(width: 32, height: 32)
                .background(PMFColor.tint, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityHidden(true)
            Text(title)
                .font(PMFFont.body)
                .foregroundStyle(PMFColor.text)
            Spacer(minLength: PMFSpacing.s)
            control
        }
        .padding(.horizontal, PMFSpacing.l)
        .padding(.vertical, PMFSpacing.s)
    }
}

private extension FixtureScenario {
    var label: String {
        switch self {
        case .regular: "Regular"
        case .distanceGoal: "Distance goal"
        case .durationGoal: "Time goal"
        case .newUser: "New user"
        case .noGoal: "No goal"
        case .empty: "Empty"
        }
    }
}

/// Debug builds only: calls GET /me to check that sign-in, the access token and the
/// backend all line up. Run the backend first (`uv run fastapi dev app/main.py`).
private struct APICheckCard: View {
    @Environment(\.apiClient) private var api
    @State private var result: String?
    @State private var isChecking = false

    var body: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Developer").pmfEyebrow()
            Text(api.baseURL.absoluteString)
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
            Button(isChecking ? "Checking…" : "Check API (GET /me)") {
                isChecking = true
                Task {
                    defer { isChecking = false }
                    do {
                        let me = try await api.send(.me)
                        result = "OK: \(me.email ?? "no email") (\(me.id.uuidString.prefix(8))…)"
                    } catch let error as APIError {
                        result = "Failed: \(error)"
                    } catch {
                        result = "Failed: \(error.localizedDescription)"
                    }
                }
            }
            .buttonStyle(.pmfSecondary)
            .disabled(isChecking)
            if let result {
                Text(result)
                    .font(.caption.monospaced())
                    .foregroundStyle(PMFColor.text)
                    .textSelection(.enabled)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard(padding: PMFSpacing.l)
    }
}

#Preview {
    NavigationStack {
        FeatureTesterView()
    }
    .environment(AppSession(mode: .signedIn))
}
#endif
