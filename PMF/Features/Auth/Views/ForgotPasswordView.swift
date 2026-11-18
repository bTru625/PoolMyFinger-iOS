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

/// A5, step 2: the code from the email plus the new password.
struct ResetPasswordView: View {
    @Bindable var model: AuthViewModel

    var body: some View {
        AuthScreen(
            title: "Set a new password",
            subtitle: "If \(AuthValidation.normalizedEmail(model.email)) has an account, "
                + "we sent it a \(AuthValidation.codeLength)-digit code."
        ) {
            VStack(spacing: PMFSpacing.l) {
                AuthCodeField(code: $model.code)
                AuthField(label: "New password", text: $model.newPassword, kind: .newPassword,
                          hint: model.newPasswordProblem)
            }

            AuthMessage(error: model.errorMessage, notice: model.noticeMessage)

            AuthPrimaryButton(title: "Save new password", isWorking: model.isWorking,
                              isEnabled: model.canResetPassword) {
                await model.resetPassword()
            }
        }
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
