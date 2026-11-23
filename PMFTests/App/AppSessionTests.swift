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

    func signUp(email: String, password: String, username: String) async throws -> SignUpOutcome {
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
}
