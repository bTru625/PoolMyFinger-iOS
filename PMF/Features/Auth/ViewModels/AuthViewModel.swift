//
//  AuthViewModel.swift
//  PMF
//
//  Drives screens A1 to A5 (CLAUDE.md section 6). The views only show its state and call
//  its actions; every call to Supabase goes through `AuthService`.
//

import Foundation
import Observation

@MainActor
@Observable
final class AuthViewModel {
    /// Screens pushed on top of the first one.
    enum Screen: Hashable {
        case signUp            // A2
        case confirmEmail      // A3
        case logIn             // A4
        case forgotPassword    // A5, step 1
        case resetPassword     // A5, step 2
    }

    /// Supabase lets a code email be re-sent once a minute.
    static let resendCooldown: TimeInterval = 60

    // MARK: State

    var path: [Screen] = []

    var email = ""
    var username = ""
    var password = ""
    var code = "" {
        didSet {
            let clean = AuthValidation.sanitizedCode(code)
            if clean != code { code = clean }
        }
    }
    var newPassword = ""

    /// A call is in flight: buttons show a spinner and don't fire twice.
    private(set) var isWorking = false
    /// Shown under the form after a failed call. Cleared by the next action.
    var errorMessage: String?
    /// Shown after a code was re-sent.
    private(set) var noticeMessage: String?
    /// When "Resend" becomes available again.
    private(set) var resendAvailableAt: Date?

    private let auth: any AuthService
    private let now: () -> Date
    /// Called when the flow is done: signed in, or the user chose guest mode.
    private let onFinish: () -> Void

    init(
        auth: any AuthService,
        now: @escaping () -> Date = Date.init,
        onFinish: @escaping () -> Void
    ) {
        self.auth = auth
        self.now = now
        self.onFinish = onFinish
    }

    // MARK: Field checks (drive the inline hints and enable the buttons)

    var emailIsValid: Bool { AuthValidation.isValidEmail(email) }
    var usernameProblem: String? { AuthValidation.usernameProblem(username) }
    var passwordProblem: String? { AuthValidation.passwordProblem(password) }
    var newPasswordProblem: String? { AuthValidation.passwordProblem(newPassword) }

    var canSignUp: Bool {
        !isWorking && emailIsValid && usernameProblem == nil && passwordProblem == nil
    }
    var canLogIn: Bool { !isWorking && emailIsValid && !password.isEmpty }
    var canConfirmEmail: Bool { !isWorking && AuthValidation.isCompleteCode(code) }
    var canSendResetCode: Bool { !isWorking && emailIsValid }
    var canResetPassword: Bool {
        !isWorking && AuthValidation.isCompleteCode(code) && newPasswordProblem == nil
    }

    /// Seconds left before "Resend" works again, 0 when it's available.
    func resendSecondsLeft(at date: Date) -> Int {
        guard let resendAvailableAt else { return 0 }
        return max(0, Int(resendAvailableAt.timeIntervalSince(date).rounded(.up)))
    }

    // MARK: Navigation

    func show(_ screen: Screen) {
        clearMessages()
        path.append(screen)
    }

    /// A1 / A3 "Skip for now, continue as guest".
    func continueAsGuest() {
        onFinish()
    }

    /// A3 "Wrong email?": back to A2 with the fields kept, to fix the address.
    func changeEmail() {
        clearMessages()
        code = ""
        if let index = path.lastIndex(of: .signUp) {
            path.removeSubrange((index + 1)...)
        } else {
            path = [.signUp]
        }
    }

    // MARK: Actions

    /// A2 "Create account".
    func signUp() async {
        guard canSignUp else { return }
        await perform {
            let outcome = try await auth.signUp(
                email: AuthValidation.normalizedEmail(email),
                password: password,
                username: AuthValidation.normalizedUsername(username)
            )
            switch outcome {
            case .needsEmailCode:
                code = ""
                startResendCooldown()
                path.append(.confirmEmail)
            case .signedIn:
                finishSignedIn()
            }
        }
    }

    /// A3 "Confirm".
    func confirmEmail() async {
        guard canConfirmEmail else { return }
        await perform {
            try await auth.verifySignUpCode(email: AuthValidation.normalizedEmail(email), code: code)
            finishSignedIn()
        }
    }

    /// A3 "Resend code".
    func resendCode() async {
        guard !isWorking, resendSecondsLeft(at: now()) == 0 else { return }
        await perform {
            try await auth.resendSignUpCode(email: AuthValidation.normalizedEmail(email))
            startResendCooldown()
            noticeMessage = "We sent a new code to \(AuthValidation.normalizedEmail(email))."
        }
    }

    /// A4 "Log in". An account that never confirmed its email goes to A3 with a fresh code.
    func logIn() async {
        guard canLogIn else { return }
        await perform {
            do {
                try await auth.signIn(email: AuthValidation.normalizedEmail(email), password: password)
                finishSignedIn()
            } catch AuthFailure.emailNotConfirmed {
                try await auth.resendSignUpCode(email: AuthValidation.normalizedEmail(email))
                code = ""
                startResendCooldown()
                noticeMessage = "Confirm your email first: we sent a code to "
                    + "\(AuthValidation.normalizedEmail(email))."
                path.append(.confirmEmail)
            }
        }
    }

    /// A5 step 1 "Send code".
    func sendResetCode() async {
        guard canSendResetCode else { return }
        await perform {
            try await auth.sendPasswordResetCode(email: AuthValidation.normalizedEmail(email))
            code = ""
            newPassword = ""
            path.append(.resetPassword)
        }
    }

    /// A5 step 2 "Save new password". Leaves the user signed in.
    func resetPassword() async {
        guard canResetPassword else { return }
        await perform {
            try await auth.resetPassword(
                email: AuthValidation.normalizedEmail(email),
                code: code,
                newPassword: newPassword
            )
            finishSignedIn()
        }
    }

    // MARK: Helpers

    private func perform(_ work: () async throws -> Void) async {
        clearMessages()
        isWorking = true
        defer { isWorking = false }
        do {
            try await work()
        } catch let failure as AuthFailure {
            errorMessage = failure.message
        } catch {
            errorMessage = AuthFailure.unknown(code: nil).message
        }
    }

    private func finishSignedIn() {
        password = ""
        newPassword = ""
        code = ""
        onFinish()
    }

    private func startResendCooldown() {
        resendAvailableAt = now().addingTimeInterval(Self.resendCooldown)
    }

    private func clearMessages() {
        errorMessage = nil
        noticeMessage = nil
    }
}

extension AuthFailure {
    /// What the screens say. Never reveals whether an email has an account, except at
    /// sign up where Supabase already says so.
    var message: String {
        switch self {
        case .invalidCredentials:
            "That email and password don't match. Check them and try again."
        case .emailNotConfirmed:
            "Confirm your email first. Check your inbox for the code."
        case .invalidOrExpiredCode:
            "That code is wrong or has expired. Check the latest email, or get a new code."
        case .weakPassword:
            "That password is too easy to guess. Try a longer one."
        case .emailAlreadyRegistered:
            "An account already uses this email. Log in instead."
        case .samePassword:
            "Choose a password different from your current one."
        case .tooManyAttempts:
            "Too many tries. Wait a minute, then try again."
        case .offline:
            "You're offline. Connect to the internet and try again."
        case .unknown:
            "Something went wrong. Try again in a moment."
        }
    }
}
