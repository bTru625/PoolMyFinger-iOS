//
//  SignInView.swift
//  PMF
//

import SwiftUI

/// A4 Log in: email and password.
struct SignInView: View {
    @Bindable var model: AuthViewModel

    var body: some View {
        AuthScreen(title: "Log in") {
            VStack(spacing: PMFSpacing.l) {
                AuthField(label: "Email", text: $model.email, kind: .email,
                          hint: model.emailIsValid ? nil : "Check the email address.")
                AuthField(label: "Password", text: $model.password, kind: .password)
            }

            Button("Forgot password?") { model.show(.forgotPassword) }
                .font(PMFFont.secondary)
                .frame(maxWidth: .infinity, alignment: .trailing)

            AuthMessage(error: model.errorMessage, notice: model.noticeMessage)

            AuthPrimaryButton(title: "Log in", isWorking: model.isWorking,
                              isEnabled: model.canLogIn) {
                await model.logIn()
            }

            Button("New here? Sign up") { model.show(.signUp) }
                .font(PMFFont.secondary)
                .frame(maxWidth: .infinity)
        }
    }
}

#Preview {
    NavigationStack {
        SignInView(model: AuthViewModel(auth: PreviewAuthService()) {})
    }
}
