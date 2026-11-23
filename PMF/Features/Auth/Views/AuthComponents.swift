//
//  AuthComponents.swift
//  PMF
//
//  Building blocks shared by the A1–A5 screens.
//

import SwiftUI

/// Scrolling form layout for one auth screen: big title, short intro, then the content.
struct AuthScreen<Content: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PMFSpacing.xl) {
                VStack(alignment: .leading, spacing: PMFSpacing.s) {
                    Text(title)
                        .font(PMFFont.screenTitle)
                        .foregroundStyle(PMFColor.text)
                    if let subtitle {
                        Text(subtitle)
                            .font(PMFFont.body)
                            .foregroundStyle(PMFColor.textSecondary)
                    }
                }
                content
            }
            .padding(PMFSpacing.l)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .pmfScreenBackground()
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A labelled text or password field with an optional hint under it.
struct AuthField: View {
    enum Kind { case email, username, password, newPassword }

    let label: String
    @Binding var text: String
    let kind: Kind
    /// Shown under the field once the user has typed something.
    var hint: String?
    /// Keeps the hint's line even when there's no hint, so what's below doesn't move as
    /// the hint comes and goes.
    var reservesHintSpace = false

    var body: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.xs) {
            Text(label)
                .font(PMFFont.secondary.weight(.semibold))
                .foregroundStyle(PMFColor.text)
            input
                .font(PMFFont.body)
                .padding(PMFSpacing.m)
                .background(
                    PMFColor.surface,
                    in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous)
                        .strokeBorder(PMFColor.separator, lineWidth: 1)
                )
            if let hint, !text.isEmpty {
                Text(hint)
                    .font(.caption)
                    .foregroundStyle(PMFColor.textSecondary)
            } else if reservesHintSpace {
                Text(" ")
                    .font(.caption)
                    .accessibilityHidden(true)
            }
        }
    }

    @ViewBuilder private var input: some View {
        switch kind {
        case .email:
            TextField(label, text: $text, prompt: Text("you@example.com"))
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        case .username:
            TextField(label, text: $text)
                .textContentType(.username)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        case .password:
            SecureField(label, text: $text)
                .textContentType(.password)
        case .newPassword:
            SecureField(label, text: $text)
                .textContentType(.newPassword)
        }
    }
}

/// One box per digit of the email code. A single hidden text field takes the input, so
/// typing moves to the next box on its own, delete goes back, and pasting the whole code
/// (long-press > Paste, or the keyboard's "From Mail" suggestion) fills every box at once.
struct AuthCodeField: View {
    @Binding var code: String
    var length = AuthValidation.codeLength
    @FocusState private var isFocused: Bool

    var body: some View {
        ZStack {
            HStack(spacing: PMFSpacing.s) {
                ForEach(0..<length, id: \.self) { index in
                    box(at: index)
                }
            }
            .accessibilityHidden(true)

            // Invisible but full size, so taps and long-press (Paste) land on it.
            TextField("", text: $code)
                .textContentType(.oneTimeCode)
                .keyboardType(.numberPad)
                .focused($isFocused)
                .foregroundStyle(.clear)
                .tint(.clear)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityLabel("\(length)-digit code")
                .accessibilityValue(code.isEmpty ? "Empty" : code.map(String.init).joined(separator: " "))
        }
        .frame(height: 56)
        .onAppear { isFocused = true }
    }

    private func box(at index: Int) -> some View {
        let digits = Array(code)
        let digit = index < digits.count ? String(digits[index]) : ""
        // The box the next digit goes into (the last one once the code is complete).
        let isCurrent = isFocused && index == min(digits.count, length - 1)

        return Text(digit)
            .font(Font.title2.monospacedDigit().weight(.semibold))
            .foregroundStyle(PMFColor.text)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                PMFColor.surface,
                in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous)
                    .strokeBorder(isCurrent ? PMFColor.primary : PMFColor.separator,
                                  lineWidth: isCurrent ? 2 : 1)
            )
            .animation(.snappy(duration: 0.15), value: isCurrent)
    }
}

/// The screen's main button, with a spinner while a call is running.
struct AuthPrimaryButton: View {
    let title: String
    let isWorking: Bool
    let isEnabled: Bool
    let action: () async -> Void

    var body: some View {
        Button {
            Task { await action() }
        } label: {
            ZStack {
                Text(title).opacity(isWorking ? 0 : 1)
                if isWorking {
                    ProgressView().tint(PMFColor.onPrimary)
                }
            }
        }
        .buttonStyle(.pmfPrimary)
        .disabled(!isEnabled)
        .opacity(isEnabled || isWorking ? 1 : 0.5)
        .accessibilityLabel(isWorking ? "\(title), working" : title)
    }
}

/// Error (from the last call) or notice, shown above the main button.
struct AuthMessage: View {
    let error: String?
    let notice: String?

    var body: some View {
        if let error {
            Label(error, systemImage: "exclamationmark.circle")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.text)
                .padding(PMFSpacing.m)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    PMFColor.accent2,
                    in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous)
                )
        } else if let notice {
            Label(notice, systemImage: "envelope")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.text)
                .padding(PMFSpacing.m)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    PMFColor.tint,
                    in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous)
                )
        }
    }
}
