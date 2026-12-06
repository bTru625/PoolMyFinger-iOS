//
//  AppSessionTests.swift
//  PMFTests
//

import Foundation
import Testing
@testable import PMF

/// Plays a fixed list of states, like the SDK does at launch and on sign in or out.
private struct ScriptedAuthService: AuthService {
    let script: [AuthState]

    func states() -> AsyncStream<AuthState> {
        AsyncStream { continuation in
            script.forEach { continuation.yield($0) }
            continuation.finish()
        }
    }

    func signUp(email: String, password: String) async throws -> SignUpOutcome {
        .needsEmailCode
    }
    func verifySignUpCode(email: String, code: String) async throws {}
    func resendSignUpCode(email: String) async throws {}
    func signIn(email: String, password: String) async throws {}
    func signOut() async throws {}
    func sendPasswordResetCode(email: String) async throws {}
    func verifyRecoveryCode(email: String, code: String) async throws {}
    func setNewPassword(_ newPassword: String) async throws {}
    func signOutOtherDevices() async throws {}
    func accessToken() async throws -> String { "test-token" }
}

@MainActor
struct AppSessionTests {
    private let swimmer = AuthUser(
        id: UUID(uuidString: "2B7C1F0E-6A4D-4C1E-9A53-5F0D7C2E8B41")!,
        email: "swimmer@example.com"
    )

    @Test func launchStartsRestoring() {
        let session = AppSession(mode: .restoring)

        #expect(session.mode == .restoring)
        #expect(session.isSignedIn == false)
        #expect(session.user == nil)
    }

    @Test func savedSessionSignsIn() {
        let session = AppSession(mode: .restoring)

        session.apply(.signedIn(swimmer))

        #expect(session.mode == .signedIn)
        #expect(session.user == swimmer)
    }

    @Test func noSavedSessionMeansGuest() {
        let session = AppSession(mode: .restoring)

        session.apply(.signedOut)

        #expect(session.mode == .guest)
        #expect(session.user == nil)
    }

    @Test func signOutForgetsTheUser() {
        let session = AppSession(mode: .restoring)
        session.apply(.signedIn(swimmer))

        session.apply(.signedOut)

        #expect(session.mode == .guest)
        #expect(session.user == nil)
    }

    @Test func followAppliesEveryChangeInOrder() async {
        let session = AppSession(mode: .restoring)
        let auth = ScriptedAuthService(script: [.signedOut, .signedIn(swimmer)])

        await session.follow(auth)

        #expect(session.mode == .signedIn)
        #expect(session.user == swimmer)
    }

    // MARK: Onboarding

    /// A session with its own saved settings, so tests don't see each other or the app's.
    private func makeSession(defaults: UserDefaults? = nil) -> AppSession {
        let suite = "AppSessionTests-\(UUID().uuidString)"
        return AppSession(
            mode: .restoring,
            defaults: defaults ?? UserDefaults(suiteName: suite) ?? .standard
        )
    }

    private func isolatedDefaults() -> UserDefaults {
        UserDefaults(suiteName: "AppSessionTests-\(UUID().uuidString)") ?? .standard
    }

    @Test func existingAccountsSkipOnboarding() {
        let session = makeSession()

        session.apply(.signedIn(swimmer))

        #expect(!session.needsOnboarding)
    }

    @Test func confirmedAccountStartsOnboardingBeforeTheSignInArrives() {
        let session = makeSession()
        session.apply(.signedOut)

        session.beginOnboarding()
        #expect(session.needsOnboarding)

        session.apply(.signedIn(swimmer))
        #expect(session.needsOnboarding)
    }

    @Test func confirmedAccountStartsOnboardingAfterTheSignInArrived() {
        let session = makeSession()
        session.apply(.signedIn(swimmer))

        session.beginOnboarding()

        #expect(session.needsOnboarding)
    }

    @Test func finishingOnboardingEndsIt() {
        let session = makeSession()
        session.apply(.signedIn(swimmer))
        session.beginOnboarding()

        session.finishOnboarding()
        #expect(!session.needsOnboarding)

        // A token refresh reports the same account again; onboarding stays finished.
        session.apply(.signedIn(swimmer))
        #expect(!session.needsOnboarding)
    }

    @Test func unfinishedOnboardingResumesAtTheNextLaunch() {
        let defaults = isolatedDefaults()
        let first = makeSession(defaults: defaults)
        first.apply(.signedIn(swimmer))
        first.beginOnboarding()

        let relaunched = makeSession(defaults: defaults)
        relaunched.apply(.signedIn(swimmer))

        #expect(relaunched.needsOnboarding)
    }

    @Test func onboardingBelongsToTheAccountThatStartedIt() {
        let defaults = isolatedDefaults()
        let first = makeSession(defaults: defaults)
        first.apply(.signedIn(swimmer))
        first.beginOnboarding()

        let other = AuthUser(id: UUID(), email: "other@example.com")
        let relaunched = makeSession(defaults: defaults)
        relaunched.apply(.signedIn(other))

        #expect(!relaunched.needsOnboarding)
    }

    @Test func signingOutHidesOnboardingButKeepsItForTheNextLogIn() {
        let session = makeSession()
        session.apply(.signedIn(swimmer))
        session.beginOnboarding()

        session.apply(.signedOut)
        #expect(!session.needsOnboarding)

        session.apply(.signedIn(swimmer))
        #expect(session.needsOnboarding)
    }

    // MARK: Profile missing on the backend

    private final class CallCount: @unchecked Sendable {
        var value = 0
    }

    private struct Offline: Error {}

    private func checkingSession(profileExists: @escaping @Sendable () async throws -> Bool) -> AppSession {
        AppSession(mode: .restoring, defaults: isolatedDefaults(), profileExists: profileExists)
    }

    @Test func aSignInWithoutAProfileStartsOnboarding() async {
        let session = checkingSession { false }

        await session.follow(ScriptedAuthService(script: [.signedIn(swimmer)]))

        #expect(session.needsOnboarding)
        #expect(session.onboardingReason == .missingProfile)
    }

    @Test func aMissingProfileIsAskedAgainAtTheNextLaunchNotRemembered() async {
        let defaults = isolatedDefaults()
        let first = AppSession(mode: .restoring, defaults: defaults, profileExists: { false })
        await first.follow(ScriptedAuthService(script: [.signedIn(swimmer)]))

        let relaunched = AppSession(mode: .restoring, defaults: defaults, profileExists: { true })
        await relaunched.follow(ScriptedAuthService(script: [.signedIn(swimmer)]))

        #expect(first.needsOnboarding)
        #expect(!relaunched.needsOnboarding)
    }

    @Test func aConfirmedNewAccountIsANewAccount() {
        let session = makeSession()
        session.apply(.signedIn(swimmer))

        session.beginOnboarding()

        #expect(session.onboardingReason == .newAccount)
    }

    @Test func aSignInWithAProfileSkipsOnboarding() async {
        let session = checkingSession { true }

        await session.follow(ScriptedAuthService(script: [.signedIn(swimmer)]))

        #expect(!session.needsOnboarding)
    }

    @Test func aFailedCheckChangesNothing() async {
        let session = checkingSession { throw Offline() }

        await session.follow(ScriptedAuthService(script: [.signedIn(swimmer)]))

        #expect(!session.needsOnboarding)
    }

    @Test func theBackendIsAskedOncePerSignIn() async {
        let calls = CallCount()
        let session = checkingSession {
            calls.value += 1
            return true
        }

        await session.follow(
            ScriptedAuthService(script: [.signedIn(swimmer), .signedIn(swimmer), .signedOut, .signedIn(swimmer)])
        )

        #expect(calls.value == 2)
    }
}
