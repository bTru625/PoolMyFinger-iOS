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
        case signUp(email: String, password: String)
        case verifySignUpCode(email: String, code: String)
        case resendSignUpCode(email: String)
        case signIn(email: String, password: String)
        case sendPasswordResetCode(email: String)
        case signOut
        case verifyRecoveryCode(email: String, code: String)
        case setNewPassword(String)
        case signOutOtherDevices
    }

    var calls: [Call] = []
    var signUpOutcome: SignUpOutcome = .needsEmailCode
    var signInError: AuthFailure?
    var verifyError: AuthFailure?
    var recoveryCodeError: AuthFailure?
    /// Thrown by `setNewPassword`, then cleared, so the next try succeeds.
    var newPasswordError: AuthFailure?
    var signOutOtherDevicesError: AuthFailure?

    func states() -> AsyncStream<AuthState> { AsyncStream { $0.finish() } }

    func signUp(email: String, password: String) async throws -> SignUpOutcome {
        calls.append(.signUp(email: email, password: password))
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

    func signOut() async throws {
        calls.append(.signOut)
    }

    func sendPasswordResetCode(email: String) async throws {
        calls.append(.sendPasswordResetCode(email: email))
    }

    func verifyRecoveryCode(email: String, code: String) async throws {
        calls.append(.verifyRecoveryCode(email: email, code: code))
        if let recoveryCodeError { throw recoveryCodeError }
    }

    func setNewPassword(_ newPassword: String) async throws {
        calls.append(.setNewPassword(newPassword))
        if let error = newPasswordError {
            newPasswordError = nil
            throw error
        }
    }

    func signOutOtherDevices() async throws {
        calls.append(.signOutOtherDevices)
        if let signOutOtherDevicesError { throw signOutOtherDevicesError }
    }

    func accessToken() async throws -> String { "token" }
}

@MainActor
struct AuthViewModelTests {
    private let auth = FakeAuthService()
    /// A fixed "now", so the resend countdown is predictable.
    private let clock = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeModel(
        onNotice: @escaping (String) -> Void = { _ in },
        onAccountConfirmed: @escaping () -> Void = {},
        finishCount: @escaping () -> Void = {}
    ) -> AuthViewModel {
        let start = clock
        return AuthViewModel(
            auth: auth,
            now: { start },
            onNotice: onNotice,
            onAccountConfirmed: onAccountConfirmed,
            onFinish: finishCount
        )
    }

    private func fillSignUp(_ model: AuthViewModel) {
        model.email = " Swimmer@Example.com "
        model.password = "longenough"
    }

    // MARK: A2 Sign up

    @Test func signUpNeedsValidFields() {
        let model = makeModel()
        #expect(!model.canSignUp)

        fillSignUp(model)
        #expect(model.canSignUp)

        model.password = "short"
        #expect(!model.canSignUp)
    }

    @Test func signUpSendsCleanValuesAndOpensTheCodeScreen() async {
        let model = makeModel()
        fillSignUp(model)

        await model.signUp()

        #expect(auth.calls == [
            .signUp(email: "swimmer@example.com", password: "longenough"),
        ])
        #expect(model.path == [.confirmEmail])
        #expect(model.resendSecondsLeft(at: clock) == 60)
    }

    @Test func signUpWithoutConfirmationFinishes() async {
        auth.signUpOutcome = .signedIn
        var finished = false
        var confirmed = false
        let model = makeModel(onAccountConfirmed: { confirmed = true }, finishCount: { finished = true })
        fillSignUp(model)

        await model.signUp()

        #expect(finished)
        #expect(confirmed)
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

    @Test func confirmedEmailStartsOnboardingBeforeTheFlowCloses() async {
        var events: [String] = []
        let model = makeModel(
            onAccountConfirmed: { events.append("confirmed") },
            finishCount: { events.append("finished") }
        )
        model.email = "swimmer@example.com"
        model.code = "12345678"

        await model.confirmEmail()

        #expect(events == ["confirmed", "finished"])
    }

    @Test func wrongCodeDoesNotStartOnboarding() async {
        auth.verifyError = .invalidOrExpiredCode
        var confirmed = false
        let model = makeModel(onAccountConfirmed: { confirmed = true })
        model.email = "swimmer@example.com"
        model.code = "00000000"

        await model.confirmEmail()

        #expect(!confirmed)
    }

    @Test func loggingInDoesNotStartOnboarding() async {
        var confirmed = false
        let model = makeModel(onAccountConfirmed: { confirmed = true })
        model.email = "swimmer@example.com"
        model.password = "secret"

        await model.logIn()

        #expect(!confirmed)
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

    /// Step 1 done: on step 2 with the email filled in.
    private func openResetStep(_ model: AuthViewModel) async {
        model.email = "swimmer@example.com"
        model.show(.forgotPassword)
        await model.sendResetCode()
    }

    /// Steps 1 and 2 done: on step 3, the code accepted.
    private func openNewPasswordStep(_ model: AuthViewModel) async {
        await openResetStep(model)
        model.code = "87654321"
        await model.verifyResetCode()
    }

    @Test func eachStepOpensTheNext() async {
        let model = makeModel()

        await openResetStep(model)
        #expect(model.path == [.forgotPassword, .resetPassword])
        #expect(model.resendSecondsLeft(at: clock) == 60)

        model.code = "87654321"
        await model.verifyResetCode()

        #expect(model.path == [.forgotPassword, .resetPassword, .newPassword])
        #expect(model.recoveryCodeAccepted)
        #expect(auth.calls.last == .verifyRecoveryCode(email: "swimmer@example.com", code: "87654321"))
    }

    @Test func newPasswordFinishesSignsOutOtherDevicesAndNotifies() async {
        var finished = false
        var notices: [String] = []
        let model = makeModel(onNotice: { notices.append($0) }) { finished = true }
        await openNewPasswordStep(model)

        model.newPassword = "newlongpassword"
        model.confirmNewPassword = "newlongpassword"
        await model.saveNewPassword()

        #expect(auth.calls.suffix(2) == [.setNewPassword("newlongpassword"), .signOutOtherDevices])
        #expect(finished)
        #expect(notices == ["Password changed. Other devices were logged out."])
        #expect(model.newPassword.isEmpty)
        #expect(!model.recoveryCodeAccepted)
    }

    @Test func noticeDoesNotClaimOtherDevicesWhenThatFails() async {
        auth.signOutOtherDevicesError = .offline
        var notices: [String] = []
        let model = makeModel(onNotice: { notices.append($0) })
        await openNewPasswordStep(model)

        model.newPassword = "newlongpassword"
        model.confirmNewPassword = "newlongpassword"
        await model.saveNewPassword()

        #expect(notices == ["Password changed."])
        #expect(model.errorMessage == nil)
    }

    @Test func incompleteCodeIsNotSent() async {
        let model = makeModel()
        await openResetStep(model)
        model.code = "8765432"

        await model.verifyResetCode()

        #expect(auth.calls == [.sendPasswordResetCode(email: "swimmer@example.com")])
        #expect(model.path == [.forgotPassword, .resetPassword])
    }

    @Test func wrongResetCodeShowsAMessageAndStays() async {
        auth.recoveryCodeError = .invalidOrExpiredCode
        let model = makeModel()
        await openResetStep(model)
        model.code = "00000000"

        await model.verifyResetCode()

        #expect(!model.recoveryCodeAccepted)
        #expect(model.path == [.forgotPassword, .resetPassword])
        #expect(model.errorMessage == AuthFailure.invalidOrExpiredCode.message)
    }

    @Test func shortNewPasswordIsNotSent() async {
        let model = makeModel()
        await openNewPasswordStep(model)
        model.newPassword = "short"
        model.confirmNewPassword = "short"

        await model.saveNewPassword()

        #expect(!auth.calls.contains(.setNewPassword("short")))
    }

    @Test func mismatchedConfirmationIsNotSent() async {
        let model = makeModel()
        await openNewPasswordStep(model)
        model.newPassword = "newlongpassword"
        model.confirmNewPassword = "newlongpasswrod"

        #expect(model.confirmNewPasswordProblem == "The new passwords don't match.")
        #expect(!model.canSaveNewPassword)
        await model.saveNewPassword()

        #expect(!auth.calls.contains(.setNewPassword("newlongpassword")))
    }

    @Test func emptyConfirmationIsNotSent() async {
        let model = makeModel()
        await openNewPasswordStep(model)
        model.newPassword = "newlongpassword"

        #expect(!model.canSaveNewPassword)
    }

    @Test func confirmationIsClearedAfterAReset() async {
        let model = makeModel()
        await openNewPasswordStep(model)
        model.newPassword = "newlongpassword"
        model.confirmNewPassword = "newlongpassword"

        await model.saveNewPassword()

        #expect(model.confirmNewPassword.isEmpty)
    }

    @Test func newPasswordNeedsAnAcceptedCode() async {
        let model = makeModel()
        model.newPassword = "newlongpassword"

        await model.saveNewPassword()

        #expect(auth.calls.isEmpty)
    }

    @Test func rejectedPasswordIsRetriedWithoutTheCode() async {
        auth.newPasswordError = .samePassword
        var finished = false
        let model = makeModel { finished = true }
        await openNewPasswordStep(model)
        model.newPassword = "oldlongpassword"
        model.confirmNewPassword = "oldlongpassword"

        await model.saveNewPassword()

        #expect(!finished)
        #expect(model.path.last == .newPassword)
        #expect(model.errorMessage == AuthFailure.samePassword.message)

        model.newPassword = "brandnewpassword"
        model.confirmNewPassword = "brandnewpassword"
        await model.saveNewPassword()

        let codeChecks = auth.calls.filter {
            if case .verifyRecoveryCode = $0 { true } else { false }
        }
        #expect(codeChecks.count == 1)
        #expect(auth.calls.suffix(2) == [.setNewPassword("brandnewpassword"), .signOutOtherDevices])
        #expect(finished)
    }

    @Test func resendResetCodeWaitsForTheCooldown() async {
        let model = makeModel()
        await openResetStep(model)

        await model.resendResetCode()

        #expect(auth.calls == [.sendPasswordResetCode(email: "swimmer@example.com")])
    }

    @Test func resendResetCodeWorksAfterTheCooldown() async {
        var now = clock
        let model = AuthViewModel(auth: auth, now: { now }, onFinish: {})
        await openResetStep(model)
        model.code = "123"
        now = clock.addingTimeInterval(AuthViewModel.resendCooldown)

        await model.resendResetCode()

        #expect(auth.calls.count == 2)
        #expect(model.code.isEmpty)
        #expect(model.noticeMessage != nil)
    }

    @Test func differentEmailGoesBackToStepOneWithTheEmailKept() async {
        let model = makeModel()
        await openResetStep(model)
        model.code = "123"

        model.changeResetEmail()

        #expect(model.path == [.forgotPassword])
        #expect(model.email == "swimmer@example.com")
        #expect(model.code.isEmpty)
    }

    @Test func closingAfterTheCodeWasAcceptedSignsOut() async {
        var finished = false
        var notices: [String] = []
        let model = makeModel(onNotice: { notices.append($0) }) { finished = true }
        await openNewPasswordStep(model)

        await model.close()

        #expect(auth.calls.last == .signOut)
        #expect(!model.recoveryCodeAccepted)
        #expect(finished)
        #expect(notices.isEmpty)
    }

    @Test func closingBeforeAResetDoesNotSignOut() async {
        var finished = false
        let model = makeModel { finished = true }

        await model.close()

        #expect(finished)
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
