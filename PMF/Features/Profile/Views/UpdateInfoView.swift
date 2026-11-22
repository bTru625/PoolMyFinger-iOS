//
//  UpdateInfoView.swift
//  PMF
//

import SwiftUI

/// Username and Password: change the username or the password. Two separate cards, each with its own
/// Save button, so people do one thing at a time. Signed in only.
struct UpdateInfoView: View {
    let viewModel: ProfileViewModel

    @State private var newUsername = ""
    @State private var usernameResult: Result = .none
    @State private var isSavingUsername = false

    @State private var currentPassword = ""
    @State private var newPassword = ""
    @State private var confirmPassword = ""
    @State private var passwordResult: Result = .none
    @State private var isSavingPassword = false

    /// What to show under a card's Save button.
    private enum Result: Equatable {
        case none
        case saved(String)
        case problem(String)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PMFSpacing.l) {
                usernameCard
                passwordCard
            }
            .padding(PMFSpacing.l)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Username and Password")
        .navigationBarTitleDisplayMode(.inline)
        .pmfScreenBackground()
    }

    // MARK: - Username

    private var usernameCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Change Username")
                .font(.headline)
                .foregroundStyle(PMFColor.text)
            if let username = viewModel.profile?.username {
                Text("Now: @\(username)")
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.textSecondary)
            }

            field {
                TextField("New username", text: $newUsername)
                    .textContentType(.username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
            }
            .onChange(of: newUsername) { _, _ in usernameResult = .none }

            Text("3 to 20 characters: letters, numbers, \"_\" and \".\". Friends find you by this exact name.")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)

            resultLabel(usernameResult)

            saveButton(
                "Save username",
                isSaving: isSavingUsername,
                isDisabled: newUsername.trimmingCharacters(in: .whitespaces).isEmpty
            ) {
                Task { await saveUsername() }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard(padding: PMFSpacing.l)
    }

    private func saveUsername() async {
        if let problem = AuthValidation.usernameProblem(newUsername) {
            usernameResult = .problem(problem)
            return
        }
        if AuthValidation.normalizedUsername(newUsername) == viewModel.profile?.username {
            usernameResult = .problem("That's already your username.")
            return
        }
        isSavingUsername = true
        defer { isSavingUsername = false }
        do {
            try await viewModel.changeUsername(to: newUsername)
            newUsername = ""
            usernameResult = .saved("Username updated.")
        } catch {
            usernameResult = .problem(message(for: error, fallback: "Couldn't update your username. Try again."))
        }
    }

    // MARK: - Password

    private var passwordCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Update Password")
                .font(.headline)
                .foregroundStyle(PMFColor.text)

            field {
                SecureField("Current password", text: $currentPassword)
                    .textContentType(.password)
            }
            field {
                SecureField("New password", text: $newPassword)
                    .textContentType(.newPassword)
            }
            field {
                SecureField("Confirm new password", text: $confirmPassword)
                    .textContentType(.newPassword)
                    .submitLabel(.done)
            }

            Text("At least \(AuthValidation.minimumPasswordLength) characters.")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)

            resultLabel(passwordResult)

            saveButton(
                "Save password",
                isSaving: isSavingPassword,
                isDisabled: currentPassword.isEmpty || newPassword.isEmpty || confirmPassword.isEmpty
            ) {
                Task { await savePassword() }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard(padding: PMFSpacing.l)
        .onChange(of: currentPassword) { _, _ in passwordResult = .none }
        .onChange(of: newPassword) { _, _ in passwordResult = .none }
        .onChange(of: confirmPassword) { _, _ in passwordResult = .none }
    }

    private func savePassword() async {
        if let problem = AuthValidation.passwordProblem(newPassword) {
            passwordResult = .problem(problem)
            return
        }
        guard newPassword == confirmPassword else {
            passwordResult = .problem("The new passwords don't match.")
            return
        }
        isSavingPassword = true
        defer { isSavingPassword = false }
        do {
            try await viewModel.changePassword(current: currentPassword, new: newPassword)
            currentPassword = ""
            newPassword = ""
            confirmPassword = ""
            passwordResult = .saved("Password updated.")
        } catch {
            passwordResult = .problem(message(for: error, fallback: "Couldn't update your password. Try again."))
        }
    }

    // MARK: - Pieces

    private func field<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(PMFSpacing.m)
            .background(PMFColor.tint, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
    }

    @ViewBuilder
    private func resultLabel(_ result: Result) -> some View {
        switch result {
        case .none:
            EmptyView()
        case .saved(let text):
            Label(text, systemImage: "checkmark.circle.fill")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.primary)
        case .problem(let text):
            Label(text, systemImage: "exclamationmark.circle")
                .font(PMFFont.secondary)
                .foregroundStyle(Color.red)
        }
    }

    private func saveButton(
        _ title: String,
        isSaving: Bool,
        isDisabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            if isSaving {
                ProgressView().tint(PMFColor.onPrimary)
            } else {
                Text(title)
            }
        }
        .buttonStyle(.pmfPrimary)
        .disabled(isDisabled || isSaving)
        .opacity(isDisabled ? 0.5 : 1)
    }

    private func message(for error: Error, fallback: String) -> String {
        (error as? LocalizedError)?.errorDescription ?? fallback
    }
}

#Preview {
    NavigationStack {
        UpdateInfoView(viewModel: ProfileViewModel())
    }
    .environment(AppSession(mode: .signedIn))
}
