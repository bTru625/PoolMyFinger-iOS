//
//  AuthFlowView.swift
//  PMF
//
//  The whole sign-in flow (A1–A5) in one navigation stack, shown full screen over the tabs.
//

import SwiftUI

struct AuthFlowView: View {
    /// Which screen the flow opens on.
    enum Start { case welcome, logIn, signUp }

    let start: Start
    @State private var model: AuthViewModel

    init(
        start: Start,
        auth: any AuthService,
        onNotice: @escaping (String) -> Void = { _ in },
        onAccountConfirmed: @escaping () -> Void = {},
        onFinish: @escaping () -> Void
    ) {
        self.start = start
        _model = State(initialValue: AuthViewModel(
            auth: auth,
            onNotice: onNotice,
            onAccountConfirmed: onAccountConfirmed,
            onFinish: onFinish
        ))
    }

    var body: some View {
        NavigationStack(path: $model.path) {
            root
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close", systemImage: "xmark") { Task { await model.close() } }
                    }
                }
                .navigationDestination(for: AuthViewModel.Screen.self) { screen in
                    switch screen {
                    case .signUp: SignUpView(model: model)
                    case .confirmEmail: ConfirmEmailView(model: model)
                    case .logIn: SignInView(model: model)
                    case .forgotPassword: ForgotPasswordView(model: model)
                    case .resetPassword: ResetPasswordView(model: model)
                    case .newPassword: NewPasswordView(model: model)
                    }
                }
        }
        .tint(PMFColor.primary)
        .interactiveDismissDisabled(model.isWorking)
    }

    @ViewBuilder private var root: some View {
        switch start {
        case .welcome: WelcomeView(model: model)
        case .logIn: SignInView(model: model)
        case .signUp: SignUpView(model: model)
        }
    }
}

#Preview("First launch") {
    AuthFlowView(start: .welcome, auth: PreviewAuthService()) {}
}

#Preview("Log in") {
    AuthFlowView(start: .logIn, auth: PreviewAuthService()) {}
}
