//
//  ConfirmEmailView.swift
//  PMF
//

import SwiftUI

/// A3 Confirm email: the code from the email, Resend, "Wrong email?" and a way out to guest mode.
struct ConfirmEmailView: View {
    @Bindable var model: AuthViewModel

    var body: some View {
        AuthScreen(
            title: "Check your email",
            subtitle: "Enter the \(AuthValidation.codeLength)-digit code we sent to "
                + "\(AuthValidation.normalizedEmail(model.email))."
        ) {
            AuthCodeField(code: $model.code)
                .onChange(of: model.code) { _, code in
                    // Confirms on its own once the last digit is in (typed or pasted).
                    if AuthValidation.isCompleteCode(code) {
                        Task { await model.confirmEmail() }
                    }
                }

            AuthMessage(error: model.errorMessage, notice: model.noticeMessage)

            AuthPrimaryButton(title: "Confirm", isWorking: model.isWorking,
                              isEnabled: model.canConfirmEmail) {
                await model.confirmEmail()
            }

            VStack(spacing: PMFSpacing.m) {
                // Re-renders each second so the countdown stays current.
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let secondsLeft = model.resendSecondsLeft(at: context.date)
                    Button(secondsLeft > 0 ? "Resend code in \(secondsLeft) s" : "Resend code") {
                        Task { await model.resendCode() }
                    }
                    .disabled(secondsLeft > 0 || model.isWorking)
                }
                Button("Wrong email?") { model.changeEmail() }
                Button("Skip for now, continue as guest") { model.continueAsGuest() }
                    .foregroundStyle(PMFColor.textSecondary)
            }
            .font(PMFFont.secondary)
            .frame(maxWidth: .infinity)
        }
        .navigationBarBackButtonHidden(model.isWorking)
    }
}

#Preview {
    NavigationStack {
        ConfirmEmailView(model: {
            let model = AuthViewModel(auth: PreviewAuthService()) {}
            model.email = "swimmer@example.com"
            return model
        }())
    }
}
