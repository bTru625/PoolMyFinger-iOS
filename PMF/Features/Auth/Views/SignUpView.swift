//
//  SignUpView.swift
//  PMF
//

import SwiftUI

/// A2 Sign up: email and password. The username is chosen next, in onboarding.
struct SignUpView: View {
    @Bindable var model: AuthViewModel

    var body: some View {
        AuthScreen(title: "Create your account",
                   subtitle: "We'll email you a \(AuthValidation.codeLength)-digit code to confirm it's you.") {
            VStack(spacing: PMFSpacing.l) {
                AuthField(label: "Email", text: $model.email, kind: .email,
                          hint: model.emailIsValid ? nil : "Check the email address.")
                AuthField(label: "Password", text: $model.password, kind: .newPassword,
                          hint: model.passwordProblem)
            }

            AuthMessage(error: model.errorMessage, notice: model.noticeMessage)

            AuthPrimaryButton(title: "Create account", isWorking: model.isWorking,
                              isEnabled: model.canSignUp) {
                await model.signUp()
            }

            Button("Already have an account? Log in") { model.show(.logIn) }
                .font(PMFFont.secondary)
                .frame(maxWidth: .infinity)
        }
    }
}

#Preview {
    NavigationStack {
        SignUpView(model: AuthViewModel(auth: PreviewAuthService()) {})
    }
}
