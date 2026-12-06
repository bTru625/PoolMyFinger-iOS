//
//  AppSession.swift
//  PMF
//

import OSLog
import SwiftUI

/// Who is using the app right now. Drives which tabs RootView shows.
/// `follow(_:)` keeps it in sync with Supabase Auth for the life of the app.
@MainActor
@Observable
final class AppSession {
    enum Mode {
        /// At launch, until the saved session has been read. Shows nothing but the
        /// background, so a signed-in user never sees the guest tabs flash by.
        case restoring
        /// Browsing without an account: Swim Times and Profile only.
        case guest
        /// Signed in: Home, Swim Times, My Swims and Profile.
        case signedIn
    }

    /// Where the sign-in flow opens, when a screen asks for it.
    enum AuthPrompt: String, Identifiable {
        /// A1, shown once on first launch.
        case welcome
        case logIn
        case signUp

        var id: String { rawValue }
    }

    /// Why onboarding is showing: a brand new account, or an account the backend has no
    /// profile for (signed in on another phone, a reinstall, onboarding left unfinished).
    enum OnboardingReason {
        case newAccount
        case missingProfile
    }

    var mode: Mode
    /// The signed-in account, `nil` for guests.
    private(set) var user: AuthUser?
    /// A new account that hasn't finished onboarding. True from the moment its email is
    /// confirmed until `finishOnboarding()`, also after the app is closed and reopened (the
    /// account's id is kept in `defaults`). RootView shows onboarding while it is true.
    private(set) var needsOnboarding = false
    private(set) var onboardingReason: OnboardingReason = .newAccount
    /// Set to show the sign-in flow over the tabs; RootView clears it when the flow ends.
    var authPrompt: AuthPrompt?
    /// The service `follow(_:)` listens to, kept so features can sign out through the
    /// session instead of reaching into the Auth feature.
    @ObservationIgnored private var auth: (any AuthService)?
    private let defaults: UserDefaults
    /// Onboarding was asked for before Supabase reported who signed in; `apply(_:)` then keeps
    /// the account's id once it arrives.
    @ObservationIgnored private var onboardingRequested = false

    /// Asks the backend whether the signed-in account has a profile. nil (previews, most
    /// tests) skips the check.
    @ObservationIgnored private let profileExists: (@Sendable () async throws -> Bool)?
    /// The account whose profile was already checked, so the backend is asked once per sign-in.
    @ObservationIgnored private var checkedProfileOf: UUID?

    private static let log = Logger(subsystem: "PMF", category: "session")

    /// Where the id of the account that still has to finish onboarding is kept.
    static let pendingOnboardingKey = "pendingOnboardingUserID"
    /// Set once the first-launch welcome (A1) has shown. RootView reads it with @AppStorage.
    static let hasSeenWelcomeKey = "hasSeenWelcome"

    /// GET /me/profile: false when the backend answers `profile_missing`.
    nonisolated static let backendProfileCheck: @Sendable () async throws -> Bool = {
        do {
            _ = try await APIClient.appData.send(.myProfile)
            return true
        } catch let error as APIError where error.code == "profile_missing" {
            return false
        }
    }

    /// The app starts in `.restoring`; previews pick the mode they show.
    init(
        mode: Mode = .signedIn,
        defaults: UserDefaults = .standard,
        profileExists: (@Sendable () async throws -> Bool)? = nil
    ) {
        self.mode = mode
        self.defaults = defaults
        self.profileExists = profileExists
    }

    var isSignedIn: Bool { mode == .signedIn }

    /// Opens the sign-in flow. Any feature can call this without knowing the Auth screens.
    func showAuth(_ prompt: AuthPrompt) {
        authPrompt = prompt
    }

    /// P1 Sign out. The mode switches to `.guest` when Supabase reports the sign out.
    func signOut() async throws {
        try await auth?.signOut()
    }

    /// A new account's email was just confirmed: onboarding starts now, and again at the next
    /// launch if it isn't finished. Accounts that already exist never see it.
    func beginOnboarding() {
        beginOnboarding(reason: .newAccount)
    }

    /// A missing profile isn't remembered on the phone: the backend is asked again at the
    /// next launch, so onboarding ends as soon as the profile exists anywhere.
    private func beginOnboarding(reason: OnboardingReason) {
        needsOnboarding = true
        onboardingReason = reason
        guard reason == .newAccount else { return }
        if let user {
            defaults.set(user.id.uuidString, forKey: Self.pendingOnboardingKey)
        } else {
            onboardingRequested = true
        }
    }

    /// The last onboarding page is done (connected or skipped).
    func finishOnboarding() {
        needsOnboarding = false
        onboardingRequested = false
        defaults.removeObject(forKey: Self.pendingOnboardingKey)
    }

    func apply(_ state: AuthState) {
        switch state {
        case .signedOut:
            user = nil
            mode = .guest
            needsOnboarding = false
            onboardingRequested = false
            checkedProfileOf = nil
        case .signedIn(let account):
            user = account
            mode = .signedIn
            if onboardingRequested {
                onboardingRequested = false
                defaults.set(account.id.uuidString, forKey: Self.pendingOnboardingKey)
            }
            needsOnboarding = defaults.string(forKey: Self.pendingOnboardingKey) == account.id.uuidString
            if needsOnboarding { onboardingReason = .newAccount }
        }
    }

    /// Applies every auth state change until the calling task is cancelled.
    func follow(_ auth: any AuthService) async {
        self.auth = auth
        for await state in auth.states() {
            apply(state)
            await checkProfile()
        }
    }

    /// A signed-in account the backend has no profile for (`profile_missing`) starts
    /// onboarding, even when this device didn't see the sign-up: another phone, a reinstall,
    /// or onboarding left unfinished. A check that fails (offline) is tried at the next state.
    func checkProfile() async {
        guard let user, !needsOnboarding, checkedProfileOf != user.id, let profileExists else {
            return
        }
        let exists: Bool
        do {
            exists = try await profileExists()
        } catch {
            Self.log.notice("Profile check failed: \(String(describing: error), privacy: .public)")
            return
        }
        Self.log.notice("Profile check: \(exists ? "profile exists" : "profile missing, starting onboarding", privacy: .public)")
        checkedProfileOf = user.id
        if !exists, self.user?.id == user.id {
            beginOnboarding(reason: .missingProfile)
        }
    }
}
