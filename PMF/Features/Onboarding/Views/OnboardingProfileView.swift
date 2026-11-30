//
//  OnboardingProfileView.swift
//  PMF
//

import SwiftUI

/// Step 1: name (optional) and username (required, unique).
struct OnboardingProfileView: View {
    @Bindable var model: OnboardingViewModel
    @FocusState private var focus: Field?

    private enum Field { case name, username }

    var body: some View {
        OnboardingPage(title: "Create your profile") {
            VStack(spacing: PMFSpacing.l) {
                PMFField(label: "Name", hint: model.nameProblem) {
                    TextField("Name", text: $model.name, prompt: Text("Optional"))
                        .textContentType(.name)
                        .textInputAutocapitalization(.words)
                        .submitLabel(.next)
                        .focused($focus, equals: .name)
                        .onSubmit { focus = .username }
                }
                PMFField(label: "Username", hint: model.usernameHint, reservesHintSpace: true) {
                    TextField("Username", text: $model.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .focused($focus, equals: .username)
                        .onSubmit { Task { await submit() } }
                }
                .onChange(of: model.username) { model.errorMessage = nil }

                if let message = model.errorMessage {
                    Label(message, systemImage: "exclamationmark.circle")
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.text)
                        .padding(PMFSpacing.m)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            PMFColor.accent2,
                            in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous)
                        )
                }
            }
        } actions: {
            Button {
                Task { await submit() }
            } label: {
                ZStack {
                    Text("Continue").opacity(model.isWorking ? 0 : 1)
                    if model.isWorking {
                        ProgressView().tint(PMFColor.onPrimary)
                    }
                }
            }
            .buttonStyle(.pmfPrimary)
            .disabled(!model.canContinueFromProfile)
            .opacity(model.canContinueFromProfile || model.isWorking ? 1 : 0.5)
            .accessibilityLabel(model.isWorking ? "Continue, working" : "Continue")
        }
    }

    private func submit() async {
        guard model.canContinueFromProfile else { return }
        // The page stays alive beside the next one, so drop the keyboard before moving on.
        focus = nil
        await model.continueFromProfile()
    }
}

#Preview("New account") {
    OnboardingProfileView(model: OnboardingViewModel(repository: PreviewOnboardingRepository()) {})
        .pmfScreenBackground()
}
