//
//  AuthViewModelTests.swift
//  PMFTests
//

import Foundation
import Testing
@testable import PMF

/// Records every call and fails the ones the test asks it to.
private final class FakeAuthService: AuthService, @unchecked Sendable {
    enum Call: Equatable {
        case signUp(email: String, password: String, username: String)
        case verifySignUpCode(email: String, code: String)
        case resendSignUpCode(email: String)
        case signIn(email: String, password: String)
        case sendPasswordResetCode(email: String)
        case resetPassword(email: String, code: String, newPassword: String)
    }

    var calls: [Call] = []
    var signUpOutcome: SignUpOutcome = .needsEmailCode
    var signInError: AuthFailure?
    var verifyError: AuthFailure?
    var resetError: AuthFailure?

    func states() -> AsyncStream<AuthState> { AsyncStream { $0.finish() } }

    func signUp(email: String, password: String, username: String) async throws -> SignUpOutcome {
        calls.append(.signUp(email: email, password: password, username: username))
        return signUpOutcome
    }

    func verifySignUpCode(email: String, code: String) async throws {
        calls.append(.verifySignUpCode(email: email, code: code))
        if let verifyError { throw verifyError }
    }

    func resendSignUpCode(email: String) async throws {
        calls.append(.resendSignUpCode(email: email))
    }

    func signIn(email: String, password: String) async throws {
        calls.append(.signIn(email: email, password: password))
        if let signInError { throw signInError }
    }

    func signOut() async throws {}

    func sendPasswordResetCode(email: String) async throws {
        calls.append(.sendPasswordResetCode(email: email))
    }

    func resetPassword(email: String, code: String, newPassword: String) async throws {
        calls.append(.resetPassword(email: email, code: code, newPassword: newPassword))
        if let resetError { throw resetError }
    }

    func accessToken() async throws -> String { "token" }
}

@MainActor
struct AuthViewModelTests {
    private let auth = FakeAuthService()
    /// A fixed "now", so the resend countdown is predictable.
    private let clock = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeModel(finishCount: @escaping () -> Void = {}) -> AuthViewModel {
        let start = clock
        return AuthViewModel(auth: auth, now: { start }, onFinish: finishCount)
    }

    private func fillSignUp(_ model: AuthViewModel) {
        model.email = " Swimmer@Example.com "
        model.username = "Lane_Swimmer"
        model.password = "longenough"
    }

    // MARK: A2 Sign up

    @Test func signUpNeedsValidFields() {
        let model = makeModel()
        #expect(!model.canSignUp)

        fillSignUp(model)
        #expect(model.canSignUp)

        model.username = "x"
        #expect(!model.canSignUp)
    }

    @Test func signUpSendsCleanValuesAndOpensTheCodeScreen() async {
        let model = makeModel()
        fillSignUp(model)

        await model.signUp()

        #expect(auth.calls == [
            .signUp(email: "swimmer@example.com", password: "longenough", username: "lane_swimmer"),
        ])
        #expect(model.path == [.confirmEmail])
        #expect(model.resendSecondsLeft(at: clock) == 60)
    }

    @Test func signUpWithoutConfirmationFinishes() async {
        auth.signUpOutcome = .signedIn
        var finished = false
        let model = makeModel { finished = true }
        fillSignUp(model)

        await model.signUp()

        #expect(finished)
        #expect(model.path.isEmpty)
    }

    // MARK: A3 Confirm email

    @Test func codeFieldKeepsEightDigits() {
        let model = makeModel()

        model.code = "1234 5678 90"

        #expect(model.code == "12345678")
        #expect(model.canConfirmEmail)
    }

    @Test func codeIsNotSentBeforeItsComplete() async {
        let model = makeModel()
        model.email = "swimmer@example.com"
        model.code = "1234567"

        await model.confirmEmail()

        #expect(auth.calls.isEmpty)
    }

    @Test func rightCodeFinishes() async {
        var finished = false
        let model = makeModel { finished = true }
        model.email = "swimmer@example.com"
        model.code = "12345678"

        await model.confirmEmail()

        #expect(auth.calls == [.verifySignUpCode(email: "swimmer@example.com", code: "12345678")])
        #expect(finished)
    }

    @Test func wrongCodeShowsAMessageAndStays() async {
        auth.verifyError = .invalidOrExpiredCode
        var finished = false
        let model = makeModel { finished = true }
        model.email = "swimmer@example.com"
        model.code = "00000000"

        await model.confirmEmail()

        #expect(!finished)
        #expect(model.errorMessage == AuthFailure.invalidOrExpiredCode.message)
        #expect(model.isWorking == false)
    }

    @Test func resendWaitsForTheCooldown() async {
        let model = makeModel()
        fillSignUp(model)
        await model.signUp()

        await model.resendCode()

        // Still inside the 60 s window, so nothing was re-sent.
        #expect(auth.calls.filter { if case .resendSignUpCode = $0 { true } else { false } }.isEmpty)
    }

    @Test func resendWorksWithoutACooldown() async {
        let model = makeModel()
        model.email = "swimmer@example.com"

        await model.resendCode()

        #expect(auth.calls == [.resendSignUpCode(email: "swimmer@example.com")])
        #expect(model.noticeMessage != nil)
    }

    @Test func wrongEmailGoesBackToSignUpWithTheFieldsKept() async {
        let model = makeModel()
        fillSignUp(model)
        model.show(.signUp)
        await model.signUp()
        model.code = "123"

        model.changeEmail()

        #expect(model.path == [.signUp])
        #expect(model.email == " Swimmer@Example.com ")
        #expect(model.code.isEmpty)
    }

    // MARK: A4 Log in

    @Test func logInFinishes() async {
        var finished = false
        let model = makeModel { finished = true }
        model.email = "swimmer@example.com"
        model.password = "secret"

        await model.logIn()

        #expect(auth.calls == [.signIn(email: "swimmer@example.com", password: "secret")])
        #expect(finished)
        #expect(model.password.isEmpty)
    }

    @Test func wrongPasswordShowsAMessage() async {
        auth.signInError = .invalidCredentials
        let model = makeModel()
        model.email = "swimmer@example.com"
        model.password = "wrong"

        await model.logIn()

        #expect(model.errorMessage == AuthFailure.invalidCredentials.message)
        #expect(model.path.isEmpty)
    }

    @Test func unconfirmedAccountGetsANewCode() async {
        auth.signInError = .emailNotConfirmed
        let model = makeModel()
        model.email = "swimmer@example.com"
        model.password = "secret"

        await model.logIn()

        #expect(auth.calls.last == .resendSignUpCode(email: "swimmer@example.com"))
        #expect(model.path == [.confirmEmail])
        #expect(model.errorMessage == nil)
    }

    // MARK: A5 Forgot password

    @Test func resetCodeThenNewPasswordFinishes() async {
        var finished = false
        let model = makeModel { finished = true }
        model.email = "swimmer@example.com"

        await model.sendResetCode()
        #expect(model.path == [.resetPassword])

        model.code = "87654321"
        model.newPassword = "newlongpassword"
        await model.resetPassword()

        #expect(auth.calls == [
            .sendPasswordResetCode(email: "swimmer@example.com"),
            .resetPassword(email: "swimmer@example.com", code: "87654321",
                           newPassword: "newlongpassword"),
        ])
        #expect(finished)
    }

    @Test func shortNewPasswordIsNotSent() async {
        let model = makeModel()
        model.email = "swimmer@example.com"
        model.code = "87654321"
        model.newPassword = "short"

        await model.resetPassword()

        #expect(auth.calls.isEmpty)
    }

    // MARK: Guest

    @Test func guestFinishesWithoutCallingSupabase() {
        var finished = false
        let model = makeModel { finished = true }

        model.continueAsGuest()

        #expect(finished)
        #expect(auth.calls.isEmpty)
    }
}
