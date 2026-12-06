//
//  DeleteAccountView.swift
//  PMF
//

import SwiftUI

/// P7. A warning, password re-entry, then immediate and permanent deletion of the account
/// and the user's data.
struct DeleteAccountView: View {
    let viewModel: ProfileViewModel
    @Environment(AppSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var password = ""
    @State private var isConfirming = false
    @State private var isDeleting = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PMFSpacing.l) {
                warningCard
                passwordCard
            }
            .padding(PMFSpacing.l)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Delete Account")
        .navigationBarTitleDisplayMode(.inline)
        .pmfScreenBackground()
        .alert("Delete your account?", isPresented: $isConfirming) {
            Button("Delete Account", role: .destructive) {
                Task { await deleteAccount() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your account and data will be deleted right away. This can't be undone.")
        }
    }

    private var warningCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Label("This can't be undone", systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundStyle(Color.red)
            Text("Deleting your account immediately and permanently removes:")
                .font(PMFFont.body)
                .foregroundStyle(PMFColor.text)
            VStack(alignment: .leading, spacing: PMFSpacing.s) {
                bullet("Your profile and username")
                bullet("Your planned swims")
                bullet("Your swim log, progress and goals")
                bullet("Your Swim Buddies and requests")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard(padding: PMFSpacing.l)
    }

    private var passwordCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Enter your password to continue")
                .font(.headline)
                .foregroundStyle(PMFColor.text)

            SecureField("Password", text: $password)
                .textContentType(.password)
                .submitLabel(.done)
                .onChange(of: password) { _, _ in errorMessage = nil }
                .padding(PMFSpacing.m)
                .background(PMFColor.tint, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))

            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.circle")
                    .font(PMFFont.secondary)
                    .foregroundStyle(Color.red)
            }

            Button(role: .destructive) {
                isConfirming = true
            } label: {
                Group {
                    if isDeleting {
                        ProgressView()
                    } else {
                        Text("Delete my account")
                    }
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, PMFSpacing.s)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: PMFRadius.button))
            .tint(.red)
            .disabled(password.isEmpty || isDeleting)
            .padding(.top, PMFSpacing.xs)
        }
        .pmfCard(padding: PMFSpacing.l)
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: PMFSpacing.s) {
            Text("•")
                .accessibilityHidden(true)
            Text(text)
        }
        .font(PMFFont.secondary)
        .foregroundStyle(PMFColor.textSecondary)
    }

    private func deleteAccount() async {
        isDeleting = true
        defer { isDeleting = false }
        do {
            try await viewModel.deleteAccount(password: password)
            password = ""
            dismiss()
            // TODO: (Auth) AuthViewModel should set this once auth is built.
            session.mode = .guest
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't delete your account. Try again."
        }
    }
}

#Preview {
    NavigationStack {
        DeleteAccountView(viewModel: ProfileViewModel())
    }
    .environment(AppSession(mode: .signedIn))
}
