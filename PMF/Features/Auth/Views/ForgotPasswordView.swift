//
//  ForgotPasswordView.swift
//  PMF
//

import SwiftUI

/// A5, step 1: the email to send a recovery code to.
struct ForgotPasswordView: View {
    @Bindable var model: AuthViewModel

    var body: some View {
        AuthScreen(title: "Reset your password",
                   subtitle: "We'll email you a \(AuthValidation.codeLength)-digit code to set a new one.") {
            AuthField(label: "Email", text: $model.email, kind: .email,
                      hint: model.emailIsValid ? nil : "Check the email address.")

            AuthMessage(error: model.errorMessage, notice: model.noticeMessage)

            AuthPrimaryButton(title: "Send code", isWorking: model.isWorking,
                              isEnabled: model.canSendResetCode) {
                await model.sendResetCode()
            }
        }
    }
}

/// A5, step 2: the code from the email, with Resend and a way back to fix the email.
struct ResetPasswordView: View {
    @Bindable var model: AuthViewModel

    var body: some View {
        AuthScreen(
            title: "Check your email",
            subtitle: "If \(AuthValidation.normalizedEmail(model.email)) has an account, "
                + "we sent it a \(AuthValidation.codeLength)-digit code."
        ) {
            AuthCodeField(code: $model.code)
                .onChange(of: model.code) { _, code in
                    // Continues on its own once the last digit is in (typed or pasted).
                    if AuthValidation.isCompleteCode(code) {
                        Task { await model.verifyResetCode() }
                    }
                }

            AuthMessage(error: model.errorMessage, notice: model.noticeMessage)

            AuthPrimaryButton(title: "Continue", isWorking: model.isWorking,
                              isEnabled: model.canVerifyResetCode) {
                await model.verifyResetCode()
            }

            VStack(spacing: PMFSpacing.m) {
                // Re-renders each second so the countdown stays current.
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let secondsLeft = model.resendSecondsLeft(at: context.date)
                    Button(secondsLeft > 0 ? "Resend code in \(secondsLeft) s" : "Resend code") {
                        Task { await model.resendResetCode() }
                    }
                    .disabled(secondsLeft > 0 || model.isWorking)
                }
                Button("Use a different email") { model.changeResetEmail() }
            }
            .font(PMFFont.secondary)
            .frame(maxWidth: .infinity)
        }
        .navigationBarBackButtonHidden(model.isWorking)
    }
}

/// A5, step 3: the new password. The code was accepted on step 2, so there's no going
/// back; Close signs out again (`AuthViewModel.close()`). A rejected password shows as a
/// toast, and the hint keeps its line, so the Save button never moves.
struct NewPasswordView: View {
    @Bindable var model: AuthViewModel

    var body: some View {
        AuthScreen(title: "Set a new password",
                   subtitle: "Choose a new password for \(AuthValidation.normalizedEmail(model.email)).") {
            AuthField(label: "New password", text: $model.newPassword, kind: .newPassword,
                      hint: model.newPasswordProblem, reservesHintSpace: true)
            AuthField(label: "Confirm new password", text: $model.confirmNewPassword,
                      kind: .newPassword, hint: model.confirmNewPasswordProblem,
                      reservesHintSpace: true)

            AuthPrimaryButton(title: "Save new password", isWorking: model.isWorking,
                              isEnabled: model.canSaveNewPassword) {
                await model.saveNewPassword()
            }
        }
        .navigationBarBackButtonHidden(true)
        .pmfToast(errorToast)
    }

    /// The last call's error as a toast. Dismissing the toast clears the error.
    private var errorToast: Binding<PMFToastMessage?> {
        Binding(
            get: { model.errorMessage.map(PMFToastMessage.error) },
            set: { model.errorMessage = $0?.text }
        )
    }
}

#Preview("Step 1") {
    NavigationStack {
        ForgotPasswordView(model: AuthViewModel(auth: PreviewAuthService()) {})
    }
}

#Preview("Step 2") {
    NavigationStack {
        ResetPasswordView(model: AuthViewModel(auth: PreviewAuthService()) {})
    }
}

#Preview("Step 3") {
    NavigationStack {
        NewPasswordView(model: AuthViewModel(auth: PreviewAuthService()) {})
    }
}
