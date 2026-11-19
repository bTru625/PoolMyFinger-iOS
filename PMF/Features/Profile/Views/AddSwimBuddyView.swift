//
//  AddSwimBuddyView.swift
//  PMF
//

import SwiftUI

/// P5. Add a Swim Buddy by exact username. There's no directory to browse; the other person
/// must accept the request.
struct AddSwimBuddyView: View {
    let viewModel: SwimBuddiesViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var username = ""
    @State private var isSending = false
    @State private var errorMessage: String?
    @State private var sentTo: String?
    @FocusState private var isFieldFocused: Bool

    private var canSend: Bool {
        !SwimBuddiesViewModel.normalizedUsername(username).isEmpty && !isSending
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PMFSpacing.l) {
                    if let sentTo {
                        sentConfirmation(sentTo)
                    } else {
                        form
                    }
                }
                .padding(PMFSpacing.l)
            }
            .navigationTitle("Add a Swim Buddy")
            .navigationBarTitleDisplayMode(.inline)
            .pmfScreenBackground()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if sentTo == nil {
                        Button("Cancel") { dismiss() }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if sentTo != nil {
                        Button("Done") { dismiss() }
                    }
                }
            }
            .onAppear { isFieldFocused = true }
        }
        .presentationDetents([.medium, .large])
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Enter their exact username. They'll get a request and need to accept it before you can plan swims together.")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)

            HStack(spacing: PMFSpacing.xs) {
                Text("@")
                    .foregroundStyle(PMFColor.textSecondary)
                    .accessibilityHidden(true)
                TextField("username", text: $username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.send)
                    .focused($isFieldFocused)
                    .onSubmit { if canSend { Task { await send() } } }
                    .onChange(of: username) { _, _ in errorMessage = nil }
                    .accessibilityLabel("Username")
            }
            .padding(PMFSpacing.m)
            .background(PMFColor.tint, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))

            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.circle")
                    .font(PMFFont.secondary)
                    .foregroundStyle(Color.red)
            }

            Button {
                Task { await send() }
            } label: {
                if isSending {
                    ProgressView()
                        .tint(PMFColor.onPrimary)
                } else {
                    Text("Send request")
                }
            }
            .buttonStyle(.pmfPrimary)
            .disabled(!canSend)
            .padding(.top, PMFSpacing.xs)
        }
        .pmfCard(padding: PMFSpacing.l)
    }

    private func sentConfirmation(_ username: String) -> some View {
        VStack(spacing: PMFSpacing.m) {
            Image(systemName: "paperplane.circle.fill")
                .font(.system(size: 48))
                .foregroundStyle(PMFColor.primary)
                .accessibilityHidden(true)
            Text("Request sent to @\(username)")
                .font(.headline)
                .foregroundStyle(PMFColor.text)
                .multilineTextAlignment(.center)
            Text("They'll appear in your Swim Buddies once they accept.")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .pmfCard()
    }

    private func send() async {
        isSending = true
        defer { isSending = false }
        do {
            let request = try await viewModel.sendRequest(to: username)
            sentTo = request.username
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't send the request. Try again."
        }
    }
}

#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            AddSwimBuddyView(viewModel: SwimBuddiesViewModel())
        }
}
