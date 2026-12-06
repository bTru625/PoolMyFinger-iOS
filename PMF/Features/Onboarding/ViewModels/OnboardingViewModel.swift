//
//  OnboardingViewModel.swift
//  PMF
//
//  Drives the three onboarding pages (CLAUDE.md section 6): name and username, a weekly goal,
//  Apple Health. The views only show its state and call its actions. The goal itself is set
//  through the shared goal sheet and `GoalStore`, so this model only moves between pages.
//

import Foundation
import Observation

@MainActor
@Observable
final class OnboardingViewModel {
    /// Longest name accepted.
    static let nameLimit = 40

    // MARK: State

    private(set) var step: OnboardingStep = .profile

    var name = ""
    var username = ""

    /// The profile is being saved: Continue shows a spinner and Back is off.
    private(set) var isWorking = false
    /// Shown under the fields after a failed save. The view clears it when the username changes.
    var errorMessage: String?

    private let repository: OnboardingRepository
    private let timeZoneIdentifier: () -> String
    /// Called when the last page is done (connected or skipped).
    private let onFinish: () -> Void

    /// What was last saved, so Continue after going back doesn't save the same thing twice.
    private var savedProfile: ProfileValues?
    private var hasLoadedProfile = false

    private struct ProfileValues: Equatable {
        var username: String
        var displayName: String?
    }

    init(
        repository: OnboardingRepository = APIOnboardingRepository(),
        timeZone: @escaping () -> String = { TimeZone.current.identifier },
        onFinish: @escaping () -> Void
    ) {
        self.repository = repository
        self.timeZoneIdentifier = timeZone
        self.onFinish = onFinish
    }

    // MARK: Field checks

    /// The trimmed name, or nil when left blank (the name is optional).
    var cleanName: String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    var nameProblem: String? {
        if name.trimmingCharacters(in: .whitespacesAndNewlines).count > Self.nameLimit {
            return "Use \(Self.nameLimit) characters or fewer."
        }
        // Only a new name is checked for blocked words; one already saved is left as it is.
        guard let cleanName, cleanName != savedProfile?.displayName else { return nil }
        return AuthValidation.displayNameProblem(cleanName)
    }

    /// Why the username can't be used, or nil when it's fine (the username is required).
    /// A username already saved isn't checked for blocked words again.
    var usernameProblem: String? {
        let isSaved = AuthValidation.normalizedUsername(username) == savedProfile?.username
        return AuthValidation.usernameProblem(username, checkWords: !isSaved)
    }

    /// `usernameProblem`, but only once something has been typed.
    var usernameHint: String? { username.isEmpty ? nil : usernameProblem }

    var canContinueFromProfile: Bool {
        !isWorking && usernameProblem == nil && nameProblem == nil
    }

    var canGoBack: Bool { step.previous != nil && !isWorking }

    // MARK: Page 1: name and username

    /// Loads the profile when one exists (the swimmer quit during onboarding and came back), so
    /// the fields start filled in. Never overwrites what has been typed.
    func loadExistingProfile() async {
        guard !hasLoadedProfile else { return }
        hasLoadedProfile = true
        guard let profile = try? await repository.fetchProfile(),
              username.isEmpty, name.isEmpty else { return }
        username = profile.username
        name = profile.displayName ?? ""
        savedProfile = ProfileValues(
            username: AuthValidation.normalizedUsername(profile.username),
            displayName: profile.displayName
        )
    }

    /// Saves the name and username, then moves to the goal page. A taken username stays here
    /// with a message.
    func continueFromProfile() async {
        guard canContinueFromProfile else { return }
        let wanted = ProfileValues(
            username: AuthValidation.normalizedUsername(username),
            displayName: cleanName
        )
        if wanted == savedProfile {
            nextStep()
            return
        }
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }
        do {
            _ = try await repository.saveProfile(
                username: wanted.username,
                displayName: wanted.displayName,
                timezone: timeZoneIdentifier()
            )
            savedProfile = wanted
            nextStep()
        } catch {
            errorMessage = Self.message(for: error)
        }
    }

    // MARK: Moving between pages

    func goBack() {
        guard canGoBack, let previous = step.previous else { return }
        errorMessage = nil
        step = previous
    }

    /// Next page. From the goal page this is both "Continue" (a goal is set) and "Set up later".
    func nextStep() {
        guard let next = step.next else {
            finish()
            return
        }
        step = next
    }

    // MARK: Page 3: Apple Health

    /// The Connect Apple Health page (opened through `appleHealthDestination`, since
    /// onboarding can't import Features/HealthKit) finished: onboarding ends.
    func connectAppleHealth() {
        finish()
    }

    /// Ends onboarding ("Skip for now" on the last page).
    func finish() {
        onFinish()
    }

    // MARK: Helpers

    static func message(for error: Error) -> String {
        if case APIError.http(let status, let code, _) = error {
            if status == 409 || code == "username_taken" {
                return "That username is taken. Try another."
            }
            if status == 422 {
                return "That username can't be used. Try another."
            }
        }
        return (error as? APIError)?.message ?? "Something went wrong. Try again in a moment."
    }
}
